{
  config,
  lib,
  unstable,
  ...
}:

let
  cfg = config.local.herdr;
in
{
  options.local.herdr = {
    enable = lib.mkEnableOption "herdr configuration";
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      unstable.herdr
      unstable.herdr-desktop
    ];
  };
}
