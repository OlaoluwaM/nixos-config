{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.local.hyprland;
  commands = cfg.commands;

  # When you choose Restart, Shut Down, or Log Out in Vicinae, this script
  # asks the desktop shell to start its countdown. The shell carries out the
  # action. If the request fails or times out, the script reports the problem.
  powerRequestScript = pkgs.writeShellApplication {
    name = "hypr-shell-power-request";
    runtimeInputs = [
      commands.quickshellPackage
      pkgs.coreutils

      # Provides hyprctl so Hyprland can display errors if notify-send fails or times out.
      commands.hyprlandPackage
      pkgs.libnotify
    ];
    # Target the same packaged shell.qml that the shell service starts.
    runtimeEnv.DESKTOP_SHELL_QML = "${commands.desktopShellPackage}/share/desktop-shell/shell.qml";
    text = builtins.readFile ../scripts/hypr-shell-power-request.sh;
  };

  powerRequest = action: {
    # The shell's countdown is the confirmation for these commands.
    confirm = false;
    customProgram = lib.escapeShellArgs [
      (lib.getExe powerRequestScript)
      action
    ];
  };
in
{
  config = lib.mkIf cfg.enable {
    programs.vicinae.settings.providers.power.entrypoints = {
      reboot.preferences = powerRequest "reboot";
      "power-off".preferences = powerRequest "poweroff";
      logout.preferences = powerRequest "logout";
    };
  };
}
