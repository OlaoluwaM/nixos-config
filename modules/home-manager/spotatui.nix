{
  config,
  lib,
  unstable,
  ...
}:

let
  cfg = config.local.spotatui;
  spotatuiPackage =
    (unstable.spotatui.override {
      withAiDj = true;
    }).overrideAttrs
      (old: {
        buildFeatures = (lib.remove "telemetry" old.buildFeatures) ++ [
          "gui"
          "all-sources"
        ];
      });
in
{
  options.local.spotatui = {
    enable = lib.mkEnableOption "spotatui configuration";
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      spotatuiPackage
    ];
  };
}
