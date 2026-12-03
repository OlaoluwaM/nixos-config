{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.local.hyprland;
in
{
  config = lib.mkIf cfg.enable {
    systemd.user.services = {

      # Service to watch PipeWire, the desktop's audio and video system. While media is playing, we ask hypridle, the idle timer, to leave the session (Hyprland) unlocked. Restart the watcher if it fails.
      hypr-shell-media-idle-inhibit = {
        Unit = {
          Description = "Inhibit idle while PipeWire media is playing";
          PartOf = [ config.wayland.systemd.target ];
        };

        Install.WantedBy = [ config.wayland.systemd.target ];

        Service = {
          ExecStart = "${pkgs.wayland-pipewire-idle-inhibit}/bin/wayland-pipewire-idle-inhibit";
          Restart = "on-failure";
        };
      };

      # Caffeine starts this service to block automatic idle actions like screen locking. Turning Caffeine off or logging out stops the service and releases the block.
      hypr-shell-caffeine = {
        Unit = {
          Description = "Manual Hyprland idle inhibitor";
          PartOf = [ config.wayland.systemd.target ];
        };

        Service = {
          ExecStart = "${pkgs.systemd}/bin/systemd-inhibit --what=idle --who=HyprShell --why=Manual-caffeine-mode --mode=block ${pkgs.coreutils}/bin/sleep infinity";
        };
      };

      # Start KDE Connect's tray icon when you log into Hyprland.
      kdeconnect-indicator = {
        Unit = {
          Description = "KDE Connect tray indicator";
          PartOf = [ config.wayland.systemd.target ];
          After = [ config.wayland.systemd.target ];
        };

        Install.WantedBy = [ config.wayland.systemd.target ];

        Service = {
          ExecStart = "${pkgs.kdePackages.kdeconnect-kde}/bin/kdeconnect-indicator";
          Restart = "on-failure";
        };
      };

      # Forward Hyprland session logs into the journal for durability across sessions
      hyprland-logs-to-journal = {
        Unit = {
          Description = "Forward Hyprland logs to the systemd journal";
          PartOf = [ config.wayland.systemd.target ];
          After = [ config.wayland.systemd.target ];
        };

        Install.WantedBy = [ config.wayland.systemd.target ];

        Service = {
          ExecStart = "${pkgs.coreutils}/bin/tail -n +1 -F %t/hypr/\${HYPRLAND_INSTANCE_SIGNATURE}/hyprland.log";
          StandardOutput = "journal";
          SyslogIdentifier = "hyprland-logs-to-journal"; # This way the service can be id'd properly, not just as '[tail]'
          Restart = "on-failure";
        };
      };
    };
  };
}
