{
  config,
  inputs,
  lib,
  pkgs,
  unstable,
  ...
}:

# Nix interface for our Hyprland shell
let
  cfg = config.local.hyprland;
  sc = cfg.desktopShell;
  hyprlandSessionTarget = config.wayland.systemd.target;
  quickshellPackage = inputs.quickshell.packages.${pkgs.stdenv.hostPlatform.system}.default;

  # Function from nix value -> QML safe value
  qml = builtins.toJSON;

  # Terminal launch command template for the shell popups like the wifi
  terminalLaunch = class: command: "ghostty --class=${class} -e ${command}";

  # Generate shell defaults from nix.
  # Changing a setting at runtime overrides its default.
  generatedDefaultsQml = pkgs.writeText "GeneratedDefaults.qml" ''
    pragma Singleton

    // Machine generated. Do not hand edit. See the desktop-shell.nix file if you
    // wish to make changes

    import QtQuick
    import Quickshell

    Singleton {
        id: root

        readonly property bool   barFloating:         ${qml sc.barFloating}
        readonly property string barPosition:         ${qml sc.barPosition}
        readonly property int    barGap:              ${qml sc.barGap}
        readonly property int    barRadius:           ${qml sc.barRadius}
        readonly property real   barWidth:            ${qml sc.barWidth}
        readonly property bool   barFitGaps:          ${qml sc.barFitGaps}
        readonly property int    barHeight:           ${qml sc.barHeight}
        readonly property int    barIconSize:         ${qml sc.barIconSize}
        readonly property bool   barShadow:           ${qml sc.barShadow}
        readonly property bool   barBorderVisible:    ${qml sc.barBorderVisible}
        readonly property bool   barShowMedia:        ${qml sc.barShowMedia}
        readonly property bool   barShowClock:        ${qml sc.barShowClock}
        readonly property bool   barShowNetwork:      ${qml sc.barShowNetwork}
        readonly property bool   barShowBluetooth:    ${qml sc.barShowBluetooth}
        readonly property bool   barShowBattery:      ${qml sc.barShowBattery}
        readonly property bool   barShowVolume:       ${qml sc.barShowVolume}
        readonly property bool   barShowBrightness:   ${qml sc.barShowBrightness}
        readonly property string barWidgetOrderLeft:  ${qml sc.barWidgetOrderLeft}
        readonly property string barWidgetOrderCenter: ${qml sc.barWidgetOrderCenter}
        readonly property string barWidgetOrderRight: ${qml sc.barWidgetOrderRight}
        readonly property bool   barWidgetOrderLocked: ${qml sc.barWidgetOrderLocked}
        readonly property string caffeineUnit:        ${qml sc.caffeineUnit}
        readonly property string caffeinePresets:     ${qml sc.caffeinePresets}
        readonly property string dndPresets:          ${qml sc.dndPresets}
        readonly property string dndBypassApps:       ${qml sc.dndBypassApps}
        readonly property int    notifMaxVisible:     ${qml sc.notifMaxVisible}
        readonly property bool   notifHistoryPersistent: ${qml sc.notifHistoryPersistent}
        readonly property int    notifHistoryLimit:   ${qml sc.notifHistoryLimit}
        readonly property bool   mediaRemoteArt:      ${qml sc.mediaRemoteArt}
        readonly property string wifiEditCommand:     ${qml sc.wifiEditCommand}
        readonly property string btEditCommand:       ${qml sc.btEditCommand}
        readonly property string systemMonitorCommand: ${qml sc.systemMonitorCommand}
        readonly property bool   barShowCaffeine:     ${qml sc.barShowCaffeine}
        readonly property bool   trayWidget:          ${qml sc.trayWidget}
        readonly property bool   neutralTheme:        ${qml sc.neutralTheme}
        readonly property string baseTone:            ${qml sc.baseTone}
        readonly property string matugenAccentRole:   ${qml sc.matugenAccentRole}
        readonly property string matugenDepth:        ${qml sc.matugenDepth}
        readonly property string fontFamily:          ${qml sc.fontFamily}
        readonly property real   uiScale:             ${qml sc.uiScale}
        readonly property bool   clock12h:            ${qml sc.clock12h}
        readonly property string calendarWeekStart:   ${qml sc.calendarWeekStart}
        readonly property bool   calendarWeekNumbers: ${qml sc.calendarWeekNumbers}
        readonly property bool   showSeconds:         ${qml sc.showSeconds}
        readonly property bool   osdEnabled:          ${qml sc.osdEnabled}
        readonly property int    osdTimeout:          ${qml sc.osdTimeout}
        readonly property bool   glassSurfaces:       ${qml sc.glassSurfaces}
        readonly property real   glassOpacity:        ${qml sc.glassOpacity}
        readonly property bool   glassAdaptive:       ${qml sc.glassAdaptive}
        readonly property real   barOpacity:          ${qml sc.barOpacity}
        readonly property bool   popupMatchBarOpacity: ${qml sc.popupMatchBarOpacity}
        readonly property bool   wsDynamic:           ${qml sc.wsDynamic}
        readonly property int    tempHotThreshold:    ${qml sc.tempHotThreshold}
        readonly property int    cpuHotPercent:       ${qml sc.cpuHotPercent}
        readonly property int    memHotPercent:       ${qml sc.memHotPercent}
        readonly property string recordingStateFile:  ${qml sc.recordingStateFile}
        readonly property string recordingStopCommand: ${qml sc.recordingStopCommand}
        readonly property string keybindsFile:        ${qml sc.keybindsFile}
        readonly property string wallpaperCommand:     ${qml sc.wallpaperCommand}
        readonly property string wallpapersDir:        ${qml sc.wallpapersDir}
        readonly property string lockFontFamily:       ${qml sc.lockFontFamily}
        readonly property bool   lockPowerButton:      ${qml sc.lockPowerButton}
        readonly property string lockWallpaper:        ${qml sc.lockWallpaper}
        readonly property string lockCommand:          ${qml sc.lockCommand}
    }
  '';

  # Package our nix generated shell defaults file into the shell so it reads them at startup.
  desktopShellSrc = pkgs.stdenvNoCC.mkDerivation {
    pname = "desktop-shell";
    version = inputs.galene.shortRev or "unknown";
    src = inputs.galene;

    dontConfigure = true;
    dontBuild = true;

    installPhase = ''
      runHook preInstall

      dest="$out/share/desktop-shell"
      install -dm755 "$dest"
      cp -a shell.qml lock.qml config modules services assets matugen scripts "$dest/"

      # Overwrite the fork's checked-in GeneratedDefaults.qml with the
      # Nix-rendered one.
      rm -f "$dest/config/GeneratedDefaults.qml"
      install -m644 ${generatedDefaultsQml} "$dest/config/GeneratedDefaults.qml"

      runHook postInstall
    '';
  };

  # Put the tools needs to run on its PATH so it can find them by name.
  desktopShellPath =
    lib.makeBinPath [
      pkgs.bash
      pkgs.brightnessctl
      pkgs.coreutils
      pkgs.inotify-tools # inotifywait: for the Screenshot, Recording and TimeZoneWatch watchers
      pkgs.libnotify # notify-send
      pkgs.systemd # systemctl, loginctl, busctl
      unstable.sunsetr # NightLight.qml's status, get and set calls; same package as the unit in sunsetr.nix
    ]
    # Add the system bin directory to the shell's path so it can use the system installed hyprctl to talk to the system installed Hyprland without pulling in another Hyprland.
    + ":/run/current-system/sw/bin"
    # Add the user profile's bin directory so the shell can find and launch apps
    # like Ghostty and wifitui. The shell hides the menu entry if it can't find them.
    + ":${config.home.profileDirectory}/bin";

  migrateShellState = pkgs.writeShellApplication {
    name = "desktop-shell-migrate-state";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      config_home="''${XDG_CONFIG_HOME:-$HOME/.config}"

      if [ -e "$config_home/silere-shell" ] && [ ! -e "$config_home/galene" ]; then
        mv -n "$config_home/silere-shell" "$config_home/galene"
      fi

      if [ -e "$config_home/matugen/silere-shell.json" ] && [ ! -e "$config_home/matugen/galene.json" ]; then
        mv -n "$config_home/matugen/silere-shell.json" "$config_home/matugen/galene.json"
      fi
    '';
  };
in
{
  options.local.hyprland.desktopShell = {
    # -- Bar surface & geometry -------------------------------------------
    barFloating = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Leave space between the bar and the screen edge.";
    };

    barPosition = lib.mkOption {
      type = lib.types.enum [
        "top"
        "bottom"
      ];
      default = "top";
      description = "Screen edge where the bar appears.";
    };

    barGap = lib.mkOption {
      type = lib.types.ints.between 0 24;
      default = 4;
      description = "Gap in pixels between the floating bar and the screen edge.";
    };

    barRadius = lib.mkOption {
      type = lib.types.ints.between 0 22;
      default = 9;
      description = "Bar corner radius in pixels.";
    };

    barWidth = lib.mkOption {
      type = lib.types.numbers.between 0.5 1.0;
      default = 0.90;
      description = "Bar width as a fraction of the screen width.";
    };

    barFitGaps = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Align the floating bar with the outer edges of tiled windows.";
    };

    barHeight = lib.mkOption {
      type = lib.types.ints.between 24 60;
      default = 36;
      description = "Bar height in pixels.";
    };

    barIconSize = lib.mkOption {
      type = lib.types.ints.between 10 20;
      default = 12;
      description = "Bar icon size in pixels.";
    };

    barShadow = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Show a shadow behind the bar.";
    };

    barBorderVisible = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Show the bar border.";
    };

    # -- Bar widgets --------------------------------------------------------
    barShowMedia = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Show what's playing on the bar.";
    };

    barShowClock = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Show the clock on the bar.";
    };

    barShowNetwork = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Show network status on the bar.";
    };

    barShowBluetooth = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Show Bluetooth status on the bar.";
    };

    barShowBattery = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Show battery status on the bar.";
    };

    barShowVolume = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Show the volume widget on the bar.";
    };

    barShowBrightness = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Show the brightness widget on the bar.";
    };

    barWidgetOrderLeft = lib.mkOption {
      type = lib.types.strMatching "^[a-zA-Z]*(,[a-zA-Z]+)*$";
      default = "workspaces,vitals,media";
      description = "Comma-separated widget names in display order for the left side of the bar.";
    };

    barWidgetOrderCenter = lib.mkOption {
      type = lib.types.strMatching "^[a-zA-Z]*(,[a-zA-Z]+)*$";
      default = "";
      description = "Comma-separated widget names in display order for the center of the bar.";
    };

    barWidgetOrderRight = lib.mkOption {
      type = lib.types.strMatching "^[a-zA-Z]*(,[a-zA-Z]+)*$";
      default = "tray,recording,privacy,traypopup,caffeine,dnd,network,bluetooth,volume,brightness,battery,clock,airplane";
      description = "Comma-separated widget names in display order for the right side of the bar.";
    };

    barWidgetOrderLocked = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Prevent changes to the bar widget order in Settings.";
    };

    caffeineUnit = lib.mkOption {
      type = lib.types.strMatching "^[A-Za-z0-9_.@:-]*$";
      default = "hypr-shell-caffeine.service";
      description = "Systemd user service that keeps the session awake while Caffeine is on.";
    };

    caffeinePresets = lib.mkOption {
      type = lib.types.strMatching "^[0-9]+(,[0-9]+)*$";
      default = "15,30,60,0";
      description = "Caffeine durations in minutes, separated by commas. Use 0 to keep it on until turned off.";
    };

    dndPresets = lib.mkOption {
      type = lib.types.strMatching "^[0-9]+(,[0-9]+)*$";
      default = "15,30,60,0";
      description = "Do Not Disturb durations in minutes, separated by commas. Use 0 to keep it on until turned off.";
    };

    dndBypassApps = lib.mkOption {
      type = lib.types.strMatching "[^[:cntrl:]]{0,512}";
      default = "galene,Hypr Shell";
      description = "Comma-separated names of apps that can show notifications during Do Not Disturb.";
    };

    notifMaxVisible = lib.mkOption {
      type = lib.types.ints.between 0 20;
      default = 4;
      description = "Maximum number of notification popups shown at once.";
    };

    notifHistoryPersistent = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Keep notification history when the shell restarts.";
    };

    notifHistoryLimit = lib.mkOption {
      type = lib.types.ints.between 5 100;
      default = 50;
      description = "Maximum number of notifications to keep in history.";
    };

    mediaRemoteArt = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Load cover art from HTTPS links provided by media players.";
    };

    barShowCaffeine = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Show the Caffeine indicator on the bar while the session is kept awake.";
    };

    wifiEditCommand = lib.mkOption {
      type = lib.types.str;
      default = terminalLaunch "local.wifitui_tile" "wifitui --theme=${config.xdg.configHome}/wifitui/theme.toml";
      description = "Command to run when you click 'Edit connection…' in the Wi-Fi panel.";
    };

    btEditCommand = lib.mkOption {
      type = lib.types.str;
      default = terminalLaunch "local.bluetui_tile" "bluetui";
      description = "Command to run when you click 'Open Bluetooth manager…' in the Bluetooth panel.";
    };

    systemMonitorCommand = lib.mkOption {
      type = lib.types.str;
      default = terminalLaunch "local.btm_tile" "btm --default_widget_type {widget} --expanded";
      description = "Command to run when you click a system monitor tile. The shell replaces {widget} with the selected metric.";
    };

    keybindsFile = lib.mkOption {
      type = lib.types.str;
      default = "${config.xdg.dataHome}/desktop-shell/keybinds.json";
      description = "Path to the JSON file that lists keyboard shortcuts for the shortcut viewer.";
    };

    wallpaperCommand = lib.mkOption {
      type = lib.types.str;
      default = "${cfg.commands.wallpaperSetScript}/bin/wallpaper-set";
      description = "Command to apply the selected wallpaper. The shell passes the image path as an argument.";
    };

    wallpapersDir = lib.mkOption {
      type = lib.types.str;
      default = cfg.commands.wallpapersDir;
      description = "Absolute path to the folder the wallpaper picker searches from.";
    };

    wsDynamic = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Show occupied workspaces and one empty workspace at the end of the bar's workspace list.";
    };

    recordingStateFile = lib.mkOption {
      type = lib.types.str;
      default = "/run/user/1000/hypr-shell/recording";
      description = "Path to the file that exists while a screen recording is active.";
    };

    recordingStopCommand = lib.mkOption {
      type = lib.types.str;
      default = "${cfg.commands.screenrecordScript}/bin/hypr-shell-record stop";
      description = "Command to run when you click the bar's recording indicator to stop recording.";
    };

    # -- Vitals thresholds ---------------------------------------------------
    tempHotThreshold = lib.mkOption {
      type = lib.types.ints.between 50 105;
      default = 70;
      description = "CPU temperature in degrees Celsius that triggers the bar's temperature warning.";
    };

    cpuHotPercent = lib.mkOption {
      type = lib.types.ints.between 30 100;
      default = 70;
      description = "CPU usage percentage that triggers the bar's CPU warning.";
    };

    memHotPercent = lib.mkOption {
      type = lib.types.ints.between 30 100;
      default = 70;
      description = "Memory usage percentage that triggers the bar's memory warning.";
    };

    glassSurfaces = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Give popups and menu panels a frosted glass background tinted by the wallpaper.";
    };

    glassOpacity = lib.mkOption {
      type = lib.types.numbers.between 0.5 0.95;
      default = 0.60;
      description = "Opacity of glass popups and menu panels. Lower values make them more transparent.";
    };

    glassAdaptive = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Adjust glass opacity to the brightness of the wallpaper.";
    };

    barOpacity = lib.mkOption {
      type = lib.types.numbers.between 0.4 1.0;
      default = 0.64;
      description = "Opacity of the bar background. Lower values make it more transparent.";
    };

    popupMatchBarOpacity = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Match popups attached to the bar to its opacity when glass mode is off.";
    };

    trayWidget = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Show system tray icons directly on the bar.";
    };

    # -- Theme ---------------------------------------------------------------
    neutralTheme = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Use a fixed neutral accent color.";
    };

    baseTone = lib.mkOption {
      type = lib.types.enum [
        "black"
        "charcoal"
        "graphite"
      ];
      default = "black";
      description = "Base color for the shell's backgrounds.";
    };

    matugenAccentRole = lib.mkOption {
      type = lib.types.enum [
        "primary"
        "secondary"
        "tertiary"
      ];
      default = "primary";
      description = "Color from the wallpaper palette to use as the shell accent.";
    };

    matugenDepth = lib.mkOption {
      type = lib.types.enum [
        "none"
        "deep"
        "deeper"
      ];
      default = "deep";
      description = "How strongly the wallpaper color tints the shell's backgrounds.";
    };

    # -- Typography & scale ---------------------------------------------------
    fontFamily = lib.mkOption {
      type = lib.types.addCheck lib.types.str (
        v: builtins.stringLength v <= 128 && builtins.match ".*[\n\t\r].*" v == null
      );
      default = config.local.fonts.mono.family;
      description = "Font family for the shell interface.";
    };

    uiScale = lib.mkOption {
      type = lib.types.numbers.between 0.8 1.15;
      default = 1.0;
      description = "Scale factor for the shell interface.";
    };

    # -- Clock ----------------------------------------------------------------
    clock12h = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Show the clock in 12-hour time.";
    };

    showSeconds = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Show seconds on the clock.";
    };

    calendarWeekStart = lib.mkOption {
      type = lib.types.enum [
        "monday"
        "sunday"
        "locale"
      ];
      default = "sunday";
      description = "First day of the calendar week. Use 'locale' to follow the system setting.";
    };

    calendarWeekNumbers = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Show ISO week numbers in the calendar.";
    };

    # -- OSD -------------------------------------------------------------------
    osdEnabled = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Show an on-screen indicator when volume or brightness changes.";
    };

    osdTimeout = lib.mkOption {
      type = lib.types.ints.between 500 10000;
      default = 2000;
      description = "Time in milliseconds before the volume or brightness indicator disappears.";
    };

    # -- Lock screen -----------------------------------------------------------
    lockFontFamily = lib.mkOption {
      type = lib.types.addCheck lib.types.str (
        v: builtins.stringLength v <= 128 && builtins.match ".*[\n\t\r].*" v == null
      );
      default = "JetBrains Mono";
      description = "Font family for the lock screen.";
    };

    lockPowerButton = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Show the power button on the lock screen.";
    };

    lockWallpaper = lib.mkOption {
      type = lib.types.str;
      default = cfg.wallpaper;
      description = "Path to the image blurred behind the lock screen.";
    };

    lockCommand = lib.mkOption {
      type = lib.types.str;
      default =
        let
          wrapper = "${config.home.profileDirectory}/bin/hypr-shell-lock";
        in
        "[ -x ${wrapper} ] && exec ${wrapper}; exec ${pkgs.systemd}/bin/loginctl lock-session";
      description = "Command to run when you choose Lock from the menu. An empty value uses the shell's built-in command.";
    };
  };

  config = lib.mkIf cfg.enable {
    local.hyprland.commands = {
      inherit quickshellPackage desktopShellPath;
      desktopShellPackage = desktopShellSrc;
    };

    home.packages = [
      quickshellPackage

      # Install the custom shell lock script in the user profile so the menu's Lock action can run it.
      cfg.commands.lockScript

      # Qt runtime support the QML shell needs to render under Wayland.
      pkgs.qt6.qtwayland
      pkgs.qt6.qtdeclarative
      pkgs.qt6.qtsvg
      pkgs.qt6.qtimageformats
      pkgs.libsForQt5.qtwayland
    ];

    systemd.user.services.desktop-shell = {
      Unit = {
        Description = "Quickshell desktop shell";
        # Without this ordering, systemd is free to start the shell before
        # Hyprland is up, which burns the unit's restart budget on early, unrecoverable failures.
        After = [ hyprlandSessionTarget ];
        PartOf = [ hyprlandSessionTarget ];
      };

      Install.WantedBy = [ hyprlandSessionTarget ];

      Service = {
        ExecStartPre = "-${lib.getExe migrateShellState}";
        # Suppress two frequent warnings that the shell can't act on.
        # Use --log-rules so you can still enable debug logs with systemctl --user set-environment.
        ExecStart = "${lib.getExe' quickshellPackage "qs"} --log-rules \"quickshell.dbus.properties.warning=false;qt.qpa.wayland.textinput.warning=false\" -p ${desktopShellSrc}/share/desktop-shell/shell.qml";
        Restart = "on-failure";
        Environment = [ "PATH=${desktopShellPath}" ];
      };
    };
  };
}
