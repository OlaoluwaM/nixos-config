{
  config,
  lib,
  unstable,
  ...
}:

let
  cfg = config.local.ghostty;
in
{
  options.local.ghostty = {
    enable = lib.mkEnableOption "ghostty configuration";
  };

  config = lib.mkIf cfg.enable {
    catppuccin.ghostty.enable = true;

    programs.ghostty = {
      enable = true;
      package = unstable.ghostty;

      settings = {
        font-family = "OpenMono Nerd";
        font-size = 10;
        background-opacity = 0.75;
        background-blur = true;
        window-padding-x = 12;
        window-padding-y = 15;
        window-padding-balance = true;
        window-theme = "ghostty";
        gtk-toolbar-style = "flat";
        gtk-wide-tabs = false;
        gtk-tabs-location = "bottom";
        copy-on-select = "both";

        # Some key-remapping to align a bit with what I'm used to in kitty
        keybind = [
          "ctrl+shift+enter=new_split:auto"
          "ctrl+shift+w=close_surface"
          "ctrl+shift+z=toggle_split_zoom"
          "ctrl+shift+l=equalize_splits"
          "ctrl+shift+equal=increase_font_size:2"
          "ctrl+shift+plus=increase_font_size:2"
          "ctrl+shift+minus=decrease_font_size:2"
          "ctrl+shift+backspace=reset_font_size"
        ];
      };
    };
  };
}
