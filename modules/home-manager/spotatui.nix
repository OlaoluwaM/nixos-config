{
  config,
  lib,
  unstable,
  ...
}:

let
  cfg = config.local.spotatui;

  spotatuiPackage = unstable.spotatui;

  spotatuiFrontend = unstable.buildNpmPackage {
    pname = "spotatui-gui-frontend";
    version = spotatuiPackage.version;
    src = "${spotatuiPackage.src}/gui";
    npmDepsHash = "sha256-nDmcnajHRX5KROr+IH55bDKssg/9chZRY6PkTWwilKQ=";
    installPhase = ''
      runHook preInstall

      cp -r dist $out

      runHook postInstall
    '';
  };

  spotatuiTui =
    (spotatuiPackage.override {
      withAiDj = true;
    }).overrideAttrs
      (old: {
        cargoBuildFeatures = (lib.remove "telemetry" old.cargoBuildFeatures) ++ [
          "all-sources"
        ];
        buildInputs = (old.buildInputs or [ ]) ++ [ unstable.aws-lc ];
      });

  spotatuiDesktop = unstable.rustPlatform.buildRustPackage (finalAttrs: {
    pname = "spotatui-desktop";
    version = spotatuiPackage.version;
    src = spotatuiPackage.src;

    cargoRoot = "desktop";
    buildAndTestSubdir = finalAttrs.cargoRoot;
    cargoHash = "sha256-X4i04N7rY7IfJbaVExYBHh/2D4JOpDK8pgD4CGDwjGQ=";

    postPatch = ''
      cp -r ${spotatuiFrontend} gui/dist
      substituteInPlace desktop/Cargo.toml --replace-fail '"telemetry",' ""
    '';

    nativeBuildInputs = [
      unstable.cargo-tauri.hook
      unstable.pkg-config
      unstable.rustPlatform.bindgenHook
      unstable.wrapGAppsHook3
    ];

    buildInputs = [
      unstable.alsa-lib
      unstable.aws-lc
      unstable.glib-networking
      unstable.openssl
      unstable.pipewire
      unstable.webkitgtk_4_1
    ];

    passthru.frontend = spotatuiFrontend;

    meta.mainProgram = "spotatui-desktop";
  });
in
{
  options.local.spotatui = {
    enable = lib.mkEnableOption "spotatui configuration";
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      spotatuiTui
      spotatuiDesktop
    ];
  };
}
