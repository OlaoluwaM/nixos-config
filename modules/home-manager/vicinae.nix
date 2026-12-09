{
  config,
  lib,
  inputs,
  pkgs,
  ...
}:

let
  cfg = config.local.vicinae;
  fonts = config.local.fonts;
  iconTheme = config.gtk.iconTheme.name;
  extensionPkgs = inputs.vicinae-extensions.packages.${pkgs.stdenv.hostPlatform.system};
  goldfish = pkgs.callPackage ../../pkgs/goldfish { };
in
{
  options.local.vicinae = {
    enable = lib.mkEnableOption "vicinae configuration";

    systemd.target = lib.mkOption {
      type = lib.types.str;
      default = "graphical-session.target";
      description = ''
        User systemd target that starts and stops the Vicinae service.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    # Vicinae follows the wallpaper-derived Matugen theme below instead of
    # Catppuccin's fixed palette.
    catppuccin.vicinae.enable = false;

    programs.vicinae = {
      enable = true;
      # Home Manager's module defaults to pkgs.vicinae, which trails upstream
      # by several minor versions (root search history landed in 0.24.0 and
      # nixpkgs still carries 0.23.2). The flake input tracks upstream's main
      # and is served from their cachix cache, so no local Qt build.
      package = inputs.vicinae.packages.${pkgs.stdenv.hostPlatform.system}.default;
      systemd = {
        enable = true;
        autoStart = true;
        target = cfg.systemd.target;
      };

      # useLayerShell
      settings = {
        font.normal = {
          family = fonts.mono.family;
          size = fonts.ui.size;
        };

        theme = {
          dark = {
            name = "matugen";
            icon_theme = iconTheme;
          };
          light.icon_theme = iconTheme;
        };

        launcher_window = {
          # Vicinae is a transient surface, so track the shell popup glass
          # opacity rather than the slightly more solid persistent bar.
          opacity = config.local.hyprland.desktopShell.glassOpacity;

          material = "blur";
          layer_shell = {
            enabled = true;
            # We had an issue with satty where taking a screenshot of vicinae would hog keyboard input so trying to "ESC" or "ENTER" while both satty and vicinae were active would not work as expected. We'd need to close vicinae before satty could get keyboard input again. This option only passes keyboard input to vicinae when it is in focus. This way if we have satty up, it can correctly take input without interference from vicinae.
            keyboard_interactivity = "on_demand";
          };
        };

        providers = {
          # Configuring extensions: https://docs.vicinae.com/nixos#configuring-extensions
          "@Osmagtor/vicinae-extension-simple-dictionary-0" = {
            preferences = {
              default_language = "en";
            };
          };
          "@dagimg-dot/vicinae-extension-wifi-commander-0" = {
            preferences = {
              network-cli-tool = "nmcli";
            };
          };
        };
      };

      extensions = [
        # Extensions can be found here: https://github.com/vicinaehq/extensions/tree/main/extensions
        extensionPkgs.kde-connect
        extensionPkgs.nix
        extensionPkgs.number-converter
        extensionPkgs.player-pilot
        extensionPkgs.protonvpn
        extensionPkgs.simple-bookmarks
        extensionPkgs.simple-dictionary
        extensionPkgs.supergenpass
        extensionPkgs.wifi-commander
      ];
    };

    # Home Manager sets QML2_IMPORT_PATH so apps can find the Qt plugins
    # the desktop uses to draw things like text fields and buttons.
    # Vicinae runs its own version of Qt. It once crashed when opening its
    # window because it loaded a plugin built for the desktop's version of Qt.
    # The two versions can change independently. Clear QML2_IMPORT_PATH so
    # Vicinae always uses its bundled plugins. Apps it starts directly inherit this change.
    systemd.user.services.vicinae.Service.UnsetEnvironment = [ "QML2_IMPORT_PATH" ];
  };
}
