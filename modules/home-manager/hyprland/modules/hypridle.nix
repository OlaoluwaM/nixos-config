{
  config,
  lib,
  pkgs,
  unstable,
  ...
}:

let
  cfg = config.local.hyprland;
  dpms =
    action:
    "${lib.getExe' cfg.commands.hyprlandPackage "hyprctl"} dispatch 'hl.dsp.dpms({ action = \"${action}\" })'";
in
{
  config = lib.mkIf cfg.enable {
    # Home Manager runs hypridle in the background during your Hyprland session.
    # It tracks time since your last input, locks the session after 10 minutes,
    # turns off the displays after 11 minutes, and suspends the computer after 15.
    services.hypridle = {
      enable = true;

      # Use hypridle from nixpkgs-unstable for a fix included in 0.1.8.
      # In 0.1.7, if an app made several requests to keep the session awake
      # and then quit, hypridle could keep honoring those requests. The screen
      # could stay unlocked and the laptop could miss its automatic suspend.
      package = unstable.hypridle;

      settings = {
        general = {
          # Command hypridle runs when it receives a request to lock the session.
          lock_cmd = lib.getExe cfg.commands.lockScript;

          # Command hypridle runs before sleep. It requests a session lock and turns off displays
          before_sleep_cmd = "${pkgs.systemd}/bin/loginctl lock-session && ${dpms "disable"}";

          # On wake, ask Hyprland to turn on the displays and reset its idle timers.
          # This lets the laptop suspend again if it wakes without anyone using it.
          # If Hyprland logs a failure to turn on a display, hypr-dpms-resume
          # turns that display off and on again.
          after_sleep_cmd = "${dpms "enable"}; ${lib.getExe' cfg.commands.hyprlandPackage "hyprctl"} dispatch 'hl.dsp.force_idle(0)'; ${lib.getExe cfg.commands.dpmsResumeScript}";

          # Before sleep, hypridle asks our custom script to start the lock screen (the shell's or hyprlock). Now, because starting the lock screen may take a moment, mode 3 allows us to tell hypridle to wait (for up to 10 seconds) for Hyprland to confirm the desktop is locked.
          inhibit_sleep = 3;

          # Let apps pause hypridle’s automatic screen lock, display power-off, and
          # suspend while you watch a video or share your screen. Turning on Caffeine
          # lets you pause those same actions manually.
          ignore_dbus_inhibit = false;
          ignore_systemd_inhibit = false;
          ignore_wayland_inhibit = false;
        };

        # Each listener sets an idle timeout and the command to run when it expires.
        # A listener can also run a command when you use the computer again.
        listener = [
          {
            timeout = 600;
            on-timeout = "${pkgs.systemd}/bin/loginctl lock-session";
          }
          {
            timeout = 660;
            on-timeout = dpms "disable";
            on-resume = dpms "enable";
          }
          {
            timeout = 900;
            on-timeout = "${pkgs.systemd}/bin/systemctl suspend";
          }
        ];
      };
    };
  };
}
