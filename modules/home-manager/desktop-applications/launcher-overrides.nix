{
  config,
  lib,
  pkgs,
  unstable,
  ...
}:
let
  # Keep this override launcher-scoped. Exporting GTK_THEME as a session
  # variable would force the theme on every GTK application which may result in visual issues
  gtkThemeEnv = "${lib.getExe' pkgs.coreutils "env"} GTK_THEME=Adwaita:dark";

  # This function allows us to preserve each package's upstream desktop metadata and patch only selected
  # lines. Home Manager merges home.packages into one profile, so hiPrio makes
  # this small derivation win the filename collision with the original entry.
  # The original application package must still be listed in home.packages.
  overrideDesktopEntry =
    {
      package,
      desktopFile,
      replacements,
    }:
    lib.hiPrio (
      # `--replace-fail` stops the build when upstream changes an expected
      # source line, instead of silently dropping the override.
      pkgs.runCommand "${desktopFile}-override" { } ''
        install -Dm644 \
          "${package}/share/applications/${desktopFile}" \
          "$out/share/applications/${desktopFile}"
        ${lib.concatMapStringsSep "\n" (replacement: ''
          substituteInPlace "$out/share/applications/${desktopFile}" \
            --replace-fail ${lib.escapeShellArg replacement.from} \
            ${lib.escapeShellArg replacement.to}
        '') replacements}
      ''
    );

  enteAuthDesktopEntry = overrideDesktopEntry {
    package = pkgs.ente-auth;
    desktopFile = "io.ente.auth.desktop";
    replacements = [
      {
        from = "Exec=enteauth";
        to = "Exec=${gtkThemeEnv} enteauth";
      }
    ];
  };

  # code.desktop contains the main launcher and the New Empty Window action.
  # The separate code-url-handler.desktop entry does not need this GTK override.
  vscodeDesktopEntry = overrideDesktopEntry {
    package = unstable.vscode;
    desktopFile = "code.desktop";
    replacements = [
      {
        from = "Exec=code %F";
        to = "Exec=${gtkThemeEnv} code %F";
      }
      # Desktop actions have independent Exec lines.
      {
        from = "Exec=code --new-window %F";
        to = "Exec=${gtkThemeEnv} code --new-window %F";
      }
    ];
  };

  protonMailDesktopEntry = overrideDesktopEntry {
    package = unstable.protonmail-desktop;
    desktopFile = "proton-mail.desktop";
    replacements = [
      {
        from = "Exec=proton-mail %U";
        to = "Exec=${gtkThemeEnv} proton-mail %U";
      }
      # Proton Mail registers this protocol at startup. Declaring it here keeps
      # xdg-settings from replacing the profile-linked entry with a local copy that is unmanaged by home-manager.
      {
        from = "MimeType=x-scheme-handler/mailto;";
        to = "MimeType=x-scheme-handler/proton-inbox;x-scheme-handler/mailto;";
      }
    ];
  };

  slackDesktopEntry = overrideDesktopEntry {
    package = pkgs.slack;
    desktopFile = "slack.desktop";
    replacements = [
      {
        from = "Exec=${lib.getExe' pkgs.slack "slack"} -s %U";
        to = "Exec=${gtkThemeEnv} ${lib.getExe' pkgs.slack "slack"} -s %U";
      }
    ];
  };
in
{
  config = lib.mkIf (config.local.desktop.profile != "none") {
    home.packages = [
      enteAuthDesktopEntry
      protonMailDesktopEntry
      slackDesktopEntry
      vscodeDesktopEntry
    ];
  };
}
