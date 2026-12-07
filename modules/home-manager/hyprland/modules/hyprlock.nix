{
  config,
  lib,
  ...
}:

let
  cfg = config.local.hyprland;
  fonts = config.local.fonts;
in
{
  config = lib.mkIf cfg.enable {
    # hyprlock is this profile’s default lock screen. If you choose the shell's
    # lock screen, hyprlock serves as its fallback.
    #
    # This file controls how hyprlock looks. It shows the time, date, and
    # password field over a darkened, blurred copy of your wallpaper.
    programs.hyprlock = {
      enable = true;

      settings = {
        general = {
          # Hide the mouse cursor while locked.
          hide_cursor = true;
          immediate_render = true;

          # Show the error message for five seconds after a failed unlock attempt.
          fail_timeout = 5000;
        };

        background = [
          {
            # path to hyprlock background wallpaper
            path = cfg.wallpaper;

            # Background blur settings
            blur_size = 8;
            blur_passes = 4;
            brightness = 0.42;
            contrast = 0.9;
            vibrancy = 0.2;
            vibrancy_darkness = 0.2;

            # Fallback background color
            color = "rgb(000000)";
          }
        ];

        input-field = [
          {
            # Empty monitor means "show this on all monitors".
            monitor = "";

            # We place the input field just below center, closing toward the clock so the whole
            # composition reads as one centered cluster rather than a clock
            # zone and an auth zone (positions live-tuned with hyprlock -c).
            size = "380, 56";
            position = "0, -115";
            halign = "center";
            valign = "center";

            # Give the password field a faint white tint and no border. The blurred
            # wallpaper shows through, giving the field a frosted-glass look.
            outline_thickness = 0;
            inner_color = "rgba(ffffff30)";
            font_color = "rgba(ffffffff)";

            swap_font_color = true;
            check_color = "rgba(ffffffff)";
            fail_color = "rgba(ffffffff)";
            font_family = fonts.shell.family;

            # Password dots are centered in the input field.
            dots_center = true;
            fade_on_empty = false;
            placeholder_text = "Enter Password";
            check_text = "Authenticating...";

            # $FAIL is hyprlock's backend-agnostic failure message. $PAMFAIL
            # can be empty when no PAM-specific string accompanies a failure.
            fail_text = "$FAIL";

            # Rounded rectangle, not a pill
            rounding = 12;
            shadow_passes = 2;
            shadow_size = 4;
            shadow_color = "rgba(000000cc)";
          }
        ];

        label = [
          {
            # Show a large, bold clock above the center of the lock screen, like GNOME.
            # Select the bold font by name with font_family.
            monitor = "";
            text = "$TIME";
            color = "rgba(ffffffff)";
            font_size = 150;
            font_family = "${fonts.shell.family} Bold";
            position = "0, 165";
            halign = "center";
            valign = "center";
            shadow_passes = 4;
            shadow_size = 6;
            shadow_color = "rgba(000000e6)";
          }
          {
            # Have the date sit beneath the clock, GNOME-style.
            monitor = "";
            text = "cmd[update:60000] date '+%A, %B %-d'";
            color = "rgba(ffffffe6)";
            font_size = 26;
            font_family = fonts.shell.family;
            position = "0, 25";
            halign = "center";
            valign = "center";
            shadow_passes = 4;
            shadow_size = 5;
            shadow_color = "rgba(000000e6)";
          }
        ];
      };
    };
  };
}
