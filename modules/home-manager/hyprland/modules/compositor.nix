{
  config,
  lib,
  pkgs,
  inputs,
  unstable,
  ...
}:

# This file configures Hyprland’s monitors, input devices, environment
# variables, window appearance, animations, and window rules.
# Keyboard shortcuts live in keybindings.nix.
#
# Home Manager combines settings from both files into
# ~/.config/hypr/hyprland.lua, the configuration file Hyprland reads.
let
  cfg = config.local.hyprland;
  theme = config.local.theme.colors;
  stripHash = s: lib.removePrefix "#" s;
in
{
  config = lib.mkIf cfg.enable {
    # Use the system’s Hyprland package so helper scripts get the same
    # version of hyprctl, the command they use to talk to Hyprland.
    local.hyprland.commands.hyprlandPackage =
      (import ../../../../lib/hyprland-source.nix { inherit inputs unstable pkgs; }).hyprland;

    wayland.windowManager.hyprland = {
      enable = true;

      # NixOS installs Hyprland and its portal together. Set both values to
      # null so Home Manager uses the system installation and only writes
      # the Hyprland settings for this user.
      # See https://nix-community.github.io/home-manager/options/home-manager/wayland.html#opt-wayland.windowManager.hyprland.package
      package = null;
      portalPackage = null;

      # Hyprland 0.57 dropped support for the old Hyprlang config format.
      # Set the format explicitly so Home Manager always generates hyprland.lua.
      configType = "lua";

      /**
        Since 0.57, Hyprland starts hyprland-session.target at login. This target groups the background services that run with the desktop. Home Manager’s startup hook would stop and start the target again, causing those services to start twice, so we disable it.

        On exit, Hyprland stops graphical-session.target. This also stops hyprland-session.target and its services, so no shutdown hook is needed.
      */
      systemd.enable = false;

      settings = {
        # Enable switching workspaces with a three finger swipe
        gesture = {
          fingers = 3;
          direction = "horizontal";
          action = "workspace";
        };

        /**
          A blank "output" makes this rule the default for monitors without their own rule. It's essentially saying:

            "Use the monitor’s preferred resolution and refresh rate. Let Hyprland place it in the desktop layout and choose a scale based on the screen's pixel density."
        */
        monitor = {
          output = "";
          mode = "preferred";
          position = "auto";
          scale = "auto";
        };

        # Set environment variables for the Hyprland session and the programs it launches.
        env = [
          {
            _args = [
              "XDG_CURRENT_DESKTOP"
              "Hyprland"
            ];
          }
          {
            _args = [
              "XDG_SESSION_DESKTOP"
              "Hyprland"
            ];
          }
          {
            _args = [
              "NIXOS_OZONE_WL"
              "1"
            ];
          }
        ];

        config = {

          # Useful for debugging
          debug = {
            disable_logs = false;
          };

          input = {
            kb_layout = "us";
            follow_mouse = 1;
            touchpad = {
              natural_scroll = true;
              # Press the touchpad with one finger for a left click, two for a right click, or three for a middle click. Just like in Gnome
              clickfinger_behavior = true;
            };
          };

          general = {
            gaps_in = 4;
            gaps_out = 8;
            border_size = 2;
            "col.active_border" = "rgb(${stripHash theme.primary})";
            "col.inactive_border" = "rgb(${stripHash theme.outline})";
            layout = "dwindle";
          };

          xwayland = {
            # To have XWayland apps scale correctly under Wayland
            force_zero_scaling = true;
          };

          decoration = {
            rounding = 14;
            rounding_power = 3.5;

            dim_inactive = true;
            dim_strength = 0.3;

            # Set through trial and error. Requires a lot of tweaking. Only change if necessary
            # and even then, accompany with a reason
            blur = {
              enabled = true;
              variant = "kawase";

              size = 8;
              passes = 4;

              brightness = 1;
              noise = 0.025;

              vibrancy = 0.4;
              vibrancy_darkness = 0.55;

              popups = true;
            };

            # Didn't like the shadow look
            shadow.enabled = false;
          };

          animations = {
            enabled = true;
          };

          dwindle = {
            preserve_split = true;
          };

          misc = {
            disable_hyprland_logo = true;
            disable_splash_rendering = true;
            focus_on_activate = true;
            # If the shell’s lock screen crashes, Hyprland keeps the session locked. hypr-shell-lock starts hyprlock as a fallback. This setting lets hyprlock take over so you can unlock the session normally.
            allow_session_lock_restore = true;
          };
        };

        # Blur the background behind all shell surfaces: bar, menus, and other desktop surfaces.
        # The pattern matches any surface whose namespace starts with our shell's name.
        # Skip blur where the surface is 20% opaque or less to avoid a blurry halo
        # around rounded corners and transparent margins.
        layer_rule = [
          {
            match.namespace = "^galene-.*$";
            blur = true;
            ignore_alpha = 0.2;
          }
          {
            # Vicinae’s launcher sits on a layer (a stacking level) called "vicinae", so the "galene-" rule above wouldn't apply to it. So create a new rule just for the launcher to give it the same blur settings as Galene’s menus.
            match.namespace = "^(vicinae)$";
            blur = true;
            ignore_alpha = 0.2;
          }
        ];

        window_rule = [
          {
            match.class = "^(vicinae)$";
            float = true;
          }
          {
            match.class = "^(vicinae)$";
            center = true;
          }
          {
            match.class = "^(vicinae)$";
            size = "42% 48%";
          }
          {
            match.class = "^(mission-center)$";
            float = true;
          }
          {
            match.class = "^(code|Code|codium|VSCodium)$";
            opacity = "0.85 override 0.77 override 1.0 override";
          }
          {
            match.class = "^(obsidian|md.obsidian.Obsidian)$";
            opacity = "0.85 override 0.77 override 1.0 override";
          }
          {
            match.class = "^(spotify|Spotify)$";
            opacity = "0.90 override 0.85 override 1.0 override";
          }
        ];

        # Define a timing curve named easeOut for window animations, fades, and workspace transitions. They start quickly and slow down near the end.
        curve = {
          _args = [
            "easeOut"
            {
              type = "bezier";
              points = [
                [
                  0.22
                  1
                ]
                [
                  0.36
                  1
                ]
              ];
            }
          ];
        };

        animation = [
          {
            leaf = "windows";
            enabled = true;
            speed = 3;
            bezier = "easeOut";
          }
          {
            leaf = "border";
            enabled = true;
            speed = 4;
            bezier = "default";
          }
          {
            leaf = "fade";
            enabled = true;
            speed = 3;
            bezier = "easeOut";
          }
          {
            leaf = "workspaces";
            enabled = true;
            speed = 3;
            bezier = "easeOut";
          }
        ];
      };
    };
  };
}
