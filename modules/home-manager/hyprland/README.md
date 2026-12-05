# Hyprland Desktop

This folder builds the Hyprland desktop.

Hyprland is the program that draws and moves windows. This kind of program is
called a compositor. The desktop also uses:

- The desktop shell for the bar, menus, popups, and wallpaper picker.
- Vicinae for the app launcher, clipboard history, and Alt+Tab window
  switcher.
- An available hyprshell switcher module, currently disabled while Vicinae is
  being evaluated for Alt+Tab.
- hyprlock for the lock screen.
- hypridle for lock, screen-off, and sleep timers.
- sunsetr for warmer screen colors at night.

Set `desktopProfile = "hyprland"` for the host in `flake.nix` to turn this
desktop on.

## File Map

Each file has one main job:

- `modules/nixos/hyprland.nix` sets up Hyprland, the login screen, Bluetooth,
  KDE Connect, file access services, and helpers that let apps share the screen
  and choose files.
- `default.nix` joins the Home Manager files together. It also sets shared
  apps, file defaults, and the desktop session group.
- `modules/commands.nix` packages shared helper scripts and shares their paths
  with the other files.
- `modules/compositor.nix` controls screens, the mouse, the keyboard, window
  rules, borders, blur, and animations.
- `modules/dynamic-workspaces.nix` closes gaps in workspace numbers and lets
  you swipe past the last workspace to create an empty one.
- `modules/keybindings.nix` holds the normal keyboard and mouse shortcuts.
- `modules/power.nix` routes Vicinae power commands through the shell countdown.
- `modules/hyprlock.nix` controls the lock screen.
- `modules/hypridle.nix` controls what happens when the computer is left alone.
- `modules/hyprshell.nix` packages and starts the dedicated Alt+Tab switcher;
  its import is currently commented out in `default.nix`.
- `modules/sunsetr.nix` installs sunsetr and starts it with the session; the
  shell's Night Light card owns its schedule and temperature.
- `modules/session-services.nix` starts the media idle blocker, Caffeine, and
  the KDE Connect tray icon.
- `modules/desktop-shell.nix` packages and starts the desktop shell. It also sends the
  default shell settings into the package.
- `modules/wallpaper.nix` joins awww, Matugen, and hyprlock into one wallpaper
  system.
- `modules/zathura.nix` configures the PDF viewer and its Matugen glass theme.
- `scripts/` holds the Bash code used by the helper commands.
- `../vicinae.nix` sets up Vicinae and starts it with this desktop.
- `../antiburn.nix` installs Antiburn and configures background startup for
  the selected desktop when `local.antiburn.enable` is enabled.
- `../deja-dup.nix` starts the Flatpak backup scheduler with this desktop.

## Where Hyprland Comes From

`lib/hyprland-source.nix` (at the repo root) decides where Hyprland and its
screen-share portal come from. The NixOS module and the Home Manager profile
both read it. Today
it is `unstable` (nixos-unstable). Changing its last line to `pkgs` (stable
nixpkgs) moves the whole desktop to that source, because each source uses the
same package names.

Hyprland is not pinned to a version. It moves whenever `nixpkgs-unstable` is
updated, including a `nix flake update` run for other packages, and that can
bring a minor release as well as a patch. After such an update, check
`hyprland.version` and test lock, idle, the bar, and screen-sharing.

Workspace sharing (screen-share a whole workspace) needs
`xdg-desktop-portal-hyprland` 1.5.0 or later. nixos-unstable ships it, so no
override is needed.

Hyprland builds against nixos-unstable, but the system keeps the stable mesa
driver. The unstable driver needs a newer glibc than stable programs have, so
apps like the bar could not use it (`modules/nixos/hyprland.nix`). Helper scripts
get `hyprctl` from the same package through
`local.hyprland.commands.hyprlandPackage`.

## How Login Works

```text
greetd -> tuigreet -> Hyprland -> hyprland-session.target
```

`greetd` runs the login screen. `tuigreet` asks for the user name and password.
It then starts Hyprland.

Hyprland starts `hyprland-session.target` by itself. A target is a named group
of background programs. This target starts and stops the desktop programs
together. When Hyprland exits, it stops `graphical-session.target`, and this
target stops with it.

`default.nix` defines the target itself, as a copy of the one Hyprland ships,
so it does not depend on where a Hyprland package puts its files. Home
Manager's own Hyprland session setup is turned off, because it would start the
target a second time.

Hyprland copies only some environment variables to the background programs.
`default.nix` puts the others (`XDG_SESSION_TYPE`, `XDG_SESSION_DESKTOP`, and
`WALLPAPERS_DIR`) in `~/.config/environment.d/`. Changes to these values take
effect at the next login.

The group includes the shell, Vicinae, wallpaper services, idle tools, KDE
Connect icon, and keyring.

When Antiburn is enabled, the shared `../antiburn.nix` module adds
`antiburn.service` to this group. Under GNOME, the same module creates an
XDG autostart entry instead. Both launch the Nix AppImage wrapper with
`--background`. Keep Antiburn's own "Launch at login" setting disabled so
Home Manager owns its startup configuration.

When Déjà Dup is enabled, `deja-dup-monitor.service` also starts with the
session. It runs the Flatpak's scheduler without opening the app window.
This supplies login startup because the configured Hyprland portals lack
the Background interface. Déjà Dup keeps control of the backup schedule.

This desktop does not use UWSM.

## Keyboard Shortcuts

Most shortcuts live in `modules/keybindings.nix`. That file also makes the
list shown by the shell, so the real shortcuts and the shown shortcuts come
from the same place.

- Press `Super+/` to open the shortcut list.
- Press `Super+Shift+W` to open the wallpaper picker.
- Press `Super+Space`, or tap `Super`, to open Vicinae.
- Press `Alt+Tab` to switch windows.

`modules/keybindings.nix` maps `Alt+Tab` to Vicinae's searchable window list.
The former hyprshell module remains in the tree, with its import commented out
in `default.nix` for an easy rollback.

## Helper Scripts

The files in `scripts/` are pieces of Bash code. Home Manager wraps each file
with `pkgs.writeShellApplication`. The wrapper adds Bash safety settings and
makes the programs that each script needs available.

- `hypr-shell-screenshot` takes an area, screen, or window screenshot.
- `hypr-shell-record` records an area, screen, or window.
- `hypr-shell-caffeine` turns Caffeine on or off so the computer can stay
  awake.
- `hypr-shell-power-request` asks the shell to show its power countdown for
  Vicinae and reports failed requests.
- `wallpaper-set` applies one image to the desktop, shell colors, lock
  screen, and the shell's glass sample.
- `hypr-shell-lock` starts the lock screen. hypridle runs it for idle, `Super+L`
  and sleep, and the shell menu's Lock entries run it directly (or ask
  `loginctl lock-session` while the profile has no `hypr-shell-lock`, as after a
  rollback). It makes sure that only one lock runs at a time.

## Power Commands

Vicinae's Reboot, Power Off, and Log Out commands request the shell's 60-second
countdown over IPC through `modules/power.nix`. The countdown replaces Vicinae's
confirmation prompt. Cancelling it runs no power action; confirming or waiting
for it to finish runs the shell's session-end helper and patched `hyprshutdown`.
An unavailable shell or a refused request does not end the session. IPC waits
at most five seconds before timing out (with one further second to force-stop
the client). A timeout cannot cancel a request already delivered; the countdown
may still start. Failure feedback falls back to Hyprland's notification when
the shell's notification server cannot respond. A second accepted request
replaces the action and starts a new 60-second countdown. Lock, suspend, and
hibernate keep Vicinae's default behavior.

This integration requires a Galene revision that exposes the `power` IPC
target. Commit and push the Galene change, then re-lock the `galene` input
before deploying this configuration.

## Lock, Screen-Off, and Sleep

hypridle watches for keyboard and mouse use.

- After 10 minutes with no use, it locks the session.
- After 11 minutes, it turns the screens off.
- After 15 minutes, it puts the computer to sleep.

Waking up starts the timers again from zero, so a computer that wakes up by
itself with nobody there goes back to sleep after another 15 minutes.

Video or audio playback can block these timers. Caffeine can also block them
until the user turns it off.

Every lock goes through the `hypr-shell-lock` script: the timers, `Super+L`,
sleep, and the shell menu's Lock entries. `local.hyprland.lockScreen` picks
the lock screen it starts:

- `"hyprlock"` (the default) starts hyprlock.
- `"follow-shell"` starts the desktop shell's lock screen. If that lock does
  not come up within 3 seconds, or stops before you unlock, hyprlock takes
  over. The session stays locked.

To go back to hyprlock, set `local.hyprland.lockScreen = "hyprlock";` and
rebuild.

### Debugging the lock

Each lock writes to the journal under one tag:

```sh
# Every lock, step by step
journalctl --user -t hypr-shell-lock

# Only the problems, such as each fallback to hyprlock
journalctl --user -t hypr-shell-lock -p warning

# The requests that came through hypridle (idle, Super+L, sleep)
journalctl --user -u hypridle.service
```

The shell's lock writes all its lines at one priority. Use `-g WARN` to see
only its warnings. To see its debug lines, run
`systemctl --user set-environment QT_LOGGING_RULES="galene.lock.debug=true"`,
then restart hypridle and lock with `Super+L`. The menu's Lock starts the
lock through Hyprland, in Hyprland's environment, which that setting does not
reach.

## Wallpapers

The wallpaper picker reads `$WALLPAPERS_DIR`. If that value is not set, it
uses `~/Pictures/wallpapers`.

When an image is picked, `wallpaper-set <image-path>` does this:

1. It checks that the image can be read.
2. It gives the image to awww. awww uses a two-second `grow` animation at 60
   frames per second.
3. It copies the image, without converting it, to
   `~/.config/hypr/wallpapers/current.<ext>`, where the extension (`jpg`,
   `png`, `webp` or `bmp`) comes from the image's content, not its name. It then
   points the symlink `~/.config/hypr/wallpapers/current` at that copy, for
   hyprlock and the shell's lock screen. Other formats are refused before
   anything changes.
4. It gives the image to Matugen. Matugen builds the dark `SchemeContent`
   colors used by the desktop shell.
5. It samples the image for the shell's adaptive glass: mean luminance,
   texture and tone for the strip under a top bar, the strip under a bottom
   bar, the whole picture, and the corner the menu opens into under either
   bar (that corner also records its brightest tenth), measured after
   cover-fitting the image to the focused monitor. The result goes to
   `~/.config/galene/glass.json`.
   This step runs last and never fails the script; a bad sample leaves the
   shell on its previous one.

Home Manager creates the PNG the first time if it does not exist. It does not
replace a wallpaper that is already there. At login, the restore service gives
this saved image back to awww.

Home Manager also builds Matugen's config and links it to
`~/.config/matugen/config.toml`. Matugen caching stays off because Matugen
would still rebuild the `SchemeContent` colors used here. The cache would add
files without making this wallpaper path faster.

The picker can be opened with `Super+Shift+W`. It can also be found as
`Wallpapers` in Vicinae.

Zathura also uses Matugen's dark `SchemeTonalSpot` palette. Home Manager
generates its initial colors from the saved wallpaper, and `wallpaper-set`
updates them on later picks. A Matugen post-hook reloads the configuration
of each running Zathura instance through D-Bus, so open PDFs update without
restarting the viewer. You can also run `:source` inside Zathura to reload
its configuration manually.
Its shared `on_primary` viewer background uses 85% opacity. The PDF page
background is clear so it adds no rectangular tint over the viewer, while
`primary` text stays opaque. Document hues and embedded image colors remain
enabled. Matugen writes
`~/.config/zathura/matugen-colors`, which the Home Manager configuration
includes after its fallback colors.

To improve Zathura's legibility, increase `set_alpha` on the Matugen
template's `set default-bg` line in `modules/zathura.nix`. Try `0.90` for
less wallpaper interference; `1.0` makes the background fully opaque.
Lower values show more frost. Keep `recolor-lightcolor` at alpha `0.0` so
the page does not regain a separate rectangular tint. The `viewerBackground`
variable near the top of the module only controls the fallback palette.

Apply the Home Manager configuration to install the changed template and
regenerate the palette. Run `:source` in an already-open Zathura window to
load it. Later wallpaper picks regenerate and reload the palette automatically.

The Zathura package carries a small thumbnail transparency patch so cached
page previews keep their alpha during palette changes. Its build checks
compare thumbnail compositing with full-page compositing for transparent,
translucent, and opaque pixels.

## Other Desktop Support

- Nautilus opens folders.
- Loupe opens images.
- Papers opens PDF files.
- VLC opens video files.
- Gapless opens audio files.
- udiskie mounts removable drives and shows notices.
- GNOME Keyring stores app secrets.
- Hyprland and GTK helpers let apps share the screen and choose files.

## Checks

Run these commands from the repository root:

```sh
shellcheck -s bash modules/home-manager/hyprland/scripts/*.sh

nix build .#homeConfigurations."olaolu@boreas".activationPackage --no-link
```

## Guides

- [Home Manager Hyprland module](https://github.com/nix-community/home-manager/blob/release-26.05/modules/services/window-managers/hyprland.nix)
- [Hyprland wiki](https://wiki.hypr.land/)
- [Vicinae docs](https://docs.vicinae.com/)
- [Satty](https://github.com/Satty-org/Satty)
- [hyprshell](https://github.com/H3rmt/hyprshell)
