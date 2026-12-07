{
  config,
  lib,
  unstable,
  ...
}:

let
  cfg = config.local.spotatui;

  spotatuiPackage = unstable.spotatui;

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
in
{
  options.local.spotatui = {
    enable = lib.mkEnableOption "spotatui configuration";
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      spotatuiTui
    ];
  };
}
