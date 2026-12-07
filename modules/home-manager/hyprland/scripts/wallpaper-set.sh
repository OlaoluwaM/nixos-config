# shellcheck shell=bash

# Usage: wallpaper-set <image-path>
#
# Updates, in order: the live desktop background (awww), the shell's
# matugen-derived theme, the stable path the lock screens read, and the
# wallpaper sample the shell's adaptive glass follows. A failure before the
# stable path moves puts the previous wallpaper and theme back and says why in
# a notification; the stable path moves last of the three so that a failure
# never leaves the lock screen out of step with the desktop.

if [ "$#" -ne 1 ]; then
	echo "usage: wallpaper-set <image-path>" >&2
	exit 1
fi

src="$1"
stable="$HYPR_WALLPAPER_PATH"
stable_dir="$(dirname -- "$stable")"
tmp=""
link_tmp=""
shown=0
themed=0

cleanup() {
	if [ -n "$tmp" ]; then
		rm -f -- "$tmp"
	fi
	if [ -n "$link_tmp" ]; then
		rm -f -- "$link_tmp"
	fi
}
trap cleanup EXIT

fail() {
	local reason="$1" summary="Wallpaper not changed"
	trap - TERM INT HUP
	if [ "$shown" = 1 ] && [ ! -e "$stable" ]; then
		summary="Wallpaper change failed"
		reason="$reason. There was no previous wallpaper to go back to."
	fi
	if [ "$shown" = 1 ] && [ -e "$stable" ]; then
		if ! awww img "$stable" --transition-type grow --transition-duration 2 --transition-fps 60; then
			reason="$reason. Restoring the previous wallpaper also failed."
		fi
	fi
	if [ "$themed" = 1 ] && [ -e "$stable" ]; then
		if ! matugen image "$stable" --source-color-index 0 -q; then
			reason="$reason. Restoring the previous colors also failed."
		fi
	fi
	notify-send --app-name=Wallpaper --urgency=critical "$summary" "$reason" || true
	echo "wallpaper-set: $reason" >&2
	exit 1
}

run() {
	local what="$1" err
	shift
	if ! err="$("$@" 2>&1 >/dev/null)"; then
		fail "$what${err:+: ${err##*$'\n'}}"
	fi
}

trap 'fail "Stopped before it finished"' TERM INT HUP

if [ ! -f "$src" ] || [ ! -r "$src" ]; then
	fail "Not a readable file: $src"
fi

case "$(file -b -L --mime-type -- "$src")" in
image/jpeg) ext=jpg ;;
image/png | image/apng) ext=png ;;
image/webp) ext=webp ;;
image/bmp | image/x-ms-bmp) ext=bmp ;;
*) fail "Not a JPEG, PNG, WebP or BMP image: $src" ;;
esac

target="$(basename -- "$stable").$ext"

# Copy into a temporary file in the same directory as the stable path, renamed
# into place once the desktop and theme have taken the image. Rename is atomic
# on the same filesystem, so hyprlock never observes a partially written file.
# The copy keeps the source's bytes and takes its extension from them, never
# from the source's name: a few wallpapers named .png carry JPEG bytes. The
# stable path itself is a symlink to that copy, swapped by a second rename, so
# every reader keeps one fixed path while the file keeps its true extension.
tmp="$(mktemp "$stable_dir/.wallpaper-set.XXXXXX")" || fail "Could not create a file in $stable_dir"
run "Could not copy the image to $stable_dir" cp -- "$src" "$tmp"

run "awww could not show the image" awww img "$src" --transition-type grow --transition-duration 2 --transition-fps 60
shown=1

themed=1
run "matugen could not build colors from the image" matugen image "$src" --source-color-index 0 -q

previous="$(readlink -- "$stable" || true)"
run "Could not save the image for the lock screen" mv -f "$tmp" "$stable_dir/$target"
tmp=""

link_tmp="$stable_dir/.wallpaper-set.$$.link"
if ! err="$({ ln -sfn -- "$target" "$link_tmp" && mv -fT "$link_tmp" "$stable"; } 2>&1)"; then
	if [ "$previous" != "$target" ]; then
		rm -f -- "$stable_dir/$target"
		fail "Could not point $stable at the new image${err:+: ${err##*$'\n'}}"
	fi
	echo "wallpaper-set: could not refresh the link $stable, which already points at $target" >&2
fi
trap - TERM INT HUP

current="$(readlink -- "$stable" || true)"
for old in jpg png webp bmp; do
	if [ "$(basename -- "$stable").$old" != "$current" ]; then
		rm -f -- "$stable.$old" || echo "wallpaper-set: could not remove $stable.$old" >&2
	fi
done

# One region of the fitted frame as a JSON object: mean luminance, standard
# deviation (how busy it is) and its one-pixel tone. Every magick call is
# checked by hand because `set -e` is off inside a function called under `||`.
sample_region() {
	local fit="$1" gravity="$2" crop="$3"
	local stats tone
	stats="$(magick "$fit" -gravity "$gravity" -crop "$crop" +repage -colorspace Gray \
		-format '%[fx:mean] %[fx:standard_deviation]' info:)" || return 1
	tone="$(magick "$fit" -gravity "$gravity" -crop "$crop" +repage -scale '1x1!' \
		-format '%[hex:u.p{0,0}]' info:)" || return 1
	case "$stats $tone" in
	[0-9.]*\ [0-9.]*\ [0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]) ;;
	*) return 1 ;;
	esac
	printf '{"luminance":%s,"noise":%s,"tone":"#%s"}' "${stats% *}" "${stats#* }" "$tone"
}

# A region that also records its brightest tenth. A pane spanning a bright sky
# and a dark field has a middling mean, yet its text is only as legible as the
# brightest part it covers. The 32x32 cells stand in for the compositor's blur,
# so one bright pixel cannot count as a bright area.
sample_peak_region() {
	local fit="$1" gravity="$2" crop="$3"
	local region peak
	region="$(sample_region "$fit" "$gravity" "$crop")" || return 1
	peak="$(magick "$fit" -gravity "$gravity" -crop "$crop" +repage +gravity -colorspace Gray \
		-scale '32x32!' -crop 32x1 +repage +append -sort-pixels \
		-format '%[fx:p{921,0}.intensity]' info:)" || return 1
	case "$peak" in
	[0-9.]*) ;;
	*) return 1 ;;
	esac
	printf '%s,"peak":%s}' "${region%\}}" "$peak"
}

# The shell's adaptive glass (fork ADRs 0004 and 0005) follows a sample of the
# wallpaper: the strip under a top bar, the strip under a bottom bar, the whole
# picture, and the corner the menu opens into under either bar, measured on the
# image cover-fitted to the focused monitor the way awww shows it. The sample
# goes to the shell's own config directory, beside the settings it already
# watches, through the same tmp-and-rename the stable path uses so the shell
# never reads a half-written file.
sample_glass() {
	local image="$1"
	local out_dir="${XDG_CONFIG_HOME:-$HOME/.config}/galene"
	local size scale width height menu_w menu_h fit top bottom field menu_top menu_bottom tmp_json
	# The focused monitor's mode and scale. A compositor that is not answering
	# falls back to the panel this profile ships on, which only skews the crops.
	size="$(hyprctl monitors -j 2>/dev/null \
		| jq -r 'first(.[] | select(.focused)) | "\(.width)x\(.height)@\(.scale)"' 2>/dev/null)" || size=""
	case "$size" in
	[1-9]*x[1-9]*@[0-9]*) ;;
	*) size="2560x1600@1.6" ;;
	esac
	scale="${size#*@}"
	size="${size%@*}"
	width="${size%x*}"
	height="${size#*x}"
	# The menu opens under the workspaces widget, which leads this profile's
	# left bar zone, so it hugs the left edge: its compact width (400 logical
	# px) by its height cap (72% of the screen). Both are the fork's
	# MenuWindow constants; a moved launcher or a retuned panel moves them.
	menu_w="$(jq -n --argjson s "$scale" --argjson w "$width" '[400 * $s, $w] | min | floor')" || return 1
	menu_h="$(jq -n --argjson h "$height" '$h * 0.72 | floor')" || return 1
	fit="$(mktemp "${TMPDIR:-/tmp}/wallpaper-set.XXXXXX.miff")" || return 1
	# The source, not the stable copy: magick reads by content, so a mislabelled
	# file samples fine, and the first frame covers animated formats.
	if ! magick "${image}[0]" -alpha off -resize "${width}x${height}^" -gravity Center \
		-extent "${width}x${height}" +repage "$fit"; then
		rm -f "$fit"
		return 1
	fi
	top="$(sample_region "$fit" North "${width}x64+0+0")" || { rm -f "$fit"; return 1; }
	bottom="$(sample_region "$fit" South "${width}x64+0+0")" || { rm -f "$fit"; return 1; }
	field="$(sample_region "$fit" NorthWest "${width}x${height}+0+0")" || { rm -f "$fit"; return 1; }
	menu_top="$(sample_peak_region "$fit" NorthWest "${menu_w}x${menu_h}+0+0")" || { rm -f "$fit"; return 1; }
	menu_bottom="$(sample_peak_region "$fit" SouthWest "${menu_w}x${menu_h}+0+0")" || { rm -f "$fit"; return 1; }
	rm -f "$fit"
	mkdir -p "$out_dir" || return 1
	tmp_json="$(mktemp "$out_dir/.glass.XXXXXX.json")" || return 1
	if ! printf '{"version":1,"source":%s,"top":%s,"bottom":%s,"field":%s,"menuTop":%s,"menuBottom":%s}\n' \
		"$(jq -Rn --arg s "$image" '$s')" "$top" "$bottom" "$field" "$menu_top" "$menu_bottom" > "$tmp_json"; then
		rm -f "$tmp_json"
		return 1
	fi
	mv -f "$tmp_json" "$out_dir/glass.json"
}

# Last, and never fatal: the retint above is what the lock screen and the
# palette depend on, so a sampling failure must not abort it. The shell keeps
# its previous sample, the same failure mode a stale palette already has.
if ! sample_glass "$src"; then
	echo "wallpaper-set: glass sample failed; the shell keeps its last sample" >&2
	notify-send --app-name=Wallpaper "Glass not updated" \
		"The wallpaper changed, but sampling it failed. The shell's glass keeps the previous wallpaper's values." || true
fi
