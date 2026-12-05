{
  config,
  lib,
  pkgs,
  inputs,
  unstable,
  ...
}:

# Beginner orientation:
#
# This module owns the compositor config itself: monitors, env vars, input,
# general/decoration/animation settings, curves, and window rules -- the
# `wayland.windowManager.hyprland` block. It does NOT own key chords:
# keybindings.nix merges its own `settings.bind` list into this same option
# tree from outside, so the two modules combine into one hyprland.lua without
# either needing to import the other.
let
  cfg = config.local.hyprland;
  theme = config.local.theme.colors;
  stripHash = s: lib.removePrefix "#" s;
in
{
  config = lib.mkIf cfg.enable {
    # The same package modules/nixos/hyprland.nix installs (both read
    # lib/hyprland-source.nix), shared with the helper scripts through the commands
    # tree (see commands.nix).
    local.hyprland.commands.hyprlandPackage =
      (import ../../../../lib/hyprland-source.nix { inherit inputs unstable pkgs; }).hyprland;

    wayland.windowManager.hyprland = {
      enable = true;

      # The NixOS module already installs Hyprland and its portal package. Home
      # Manager's wayland.windowManager.hyprland.package docs say to set this
      # to null when the NixOS module installs Hyprland:
      # https://nix-community.github.io/home-manager/options.xhtml#opt-wayland.windowManager.hyprland.package
      #
      # Home Manager owns the user config and hyprland-session.target here. The
      # NixOS Hyprland module owns both portal packages, so disable Home
      # Manager's duplicate portal contribution as well.
      package = null;
      portalPackage = null;

      # Hyprland 0.55+ and Home Manager 26.05 support Lua config generation.
      # Keep this explicit so the profile writes ~/.config/hypr/hyprland.lua
      # regardless of future Home Manager default changes.
      configType = "lua";

      # Hyprland (0.57+) runs the session target itself: at startup it imports
      # DISPLAY, WAYLAND_DISPLAY, HYPRLAND_INSTANCE_SIGNATURE,
      # XDG_CURRENT_DESKTOP, PATH and XDG_DATA_DIRS into the systemd user
      # manager and starts hyprland-session.target, and on exit it stops
      # graphical-session.target. Home Manager's integration did the same job
      # from a hyprland.start hook, which now fires after Hyprland's own start
      # and stop/start-cycled the target, so every session service started
      # twice per login. Off here; default.nix links upstream's target unit
      # and puts the variables Hyprland doesn't import (XDG_SESSION_TYPE,
      # XDG_SESSION_DESKTOP, WALLPAPERS_DIR) in environment.d, where the user
      # manager has them before anything starts.
      systemd.enable = false;

      settings = {
        # Enable switching workspaces with a three finger swipe
        gesture = {
          fingers = 3;
          direction = "horizontal";
          action = "workspace";
        };

        # Monitor rule. Blank monitor name means "apply to all monitors".
        # preferred = use the monitor's preferred resolution/refresh rate.
        # auto = let Hyprland choose the position. 1 = scale factor.
        monitor = {
          output = "";
          mode = "preferred";
          position = "auto";
          scale = "auto";
        };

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

        # No hyprland.shutdown handler stopping the session target: since
        # 0.57, a Hyprland that started hyprland-session.target itself stops
        # graphical-session.target on exit, and upstream's target is BindsTo=
        # that, so the session services stop with it. Hyprland skips both
        # halves under HYPRLAND_NO_SD_TARGET or when launched by systemd
        # (MANAGERPID set); neither applies to the greetd launch here, but
        # either would need the handler and Home Manager's integration back.
        config = {
          debug = {
            disable_logs = false;
          };

          input = {
            kb_layout = "us";
            follow_mouse = 1;
            touchpad = {
              natural_scroll = true;
              # GNOME's clickfinger model instead of corner areas: a
              # two-finger tap/click is right-click, three fingers middle.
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
            force_zero_scaling = true; # Have XWayland apps scale correctly under Wayland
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
            # Hyprland keeps the session locked when a lock client dies, but
            # without this it refuses every new client, and the dead lock is
            # unrecoverable. The hypr-shell-lock wrapper (commands.nix) relies on
            # it to hand a failed lock to hyprlock.
            allow_session_lock_restore = true;
          };
        };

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

        # Blur behind every shell layer surface (bar, menu, calendar,
        # quickactions, osd, notifications, traymenu). The shell paints these
        # translucently (bar via barOpacity, popups via the fork's
        # glassSurfaces mode), but without a layerrule Hyprland's blur only
        # applies to windows, so translucency alone just dims the surface
        # instead of frosting it. One prefix regex instead of a rule per
        # namespace so future shell surfaces inherit the glass automatically.
        # Hyprland FULL-matches rule regexes (regex_match, not search), so the
        # pattern must consume the whole namespace -- a bare "^galene-" prefix
        # silently matches nothing.
        # ignore_alpha keeps the blur from haloing the fully transparent
        # regions around rounded corners and floating margins -- pixels at or
        # below the threshold are left unblurred.
        layer_rule = [
          {
            match.namespace = "^galene-.*$";
            blur = true;
            ignore_alpha = 0.2;
          }
          {
            # Vicinae is a layer-shell surface, so regular window blur does
            # not cover it. Match the shell's blur threshold so its Matugen-
            # tinted translucent background reads as the same frosted glass.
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
          # No float rule for wifitui's terminal window (wifiEditCommand still
          # launches it with a local.wifitui_tile class for targeting): a centered
          # float covered the whole workspace, and live use preferred it
          # tiling like any other window.
        ];
      };
    };
  };
}
