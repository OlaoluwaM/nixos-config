{
  config,
  lib,
  unstable,
  ...
}:

let
  cfg = config.local.hyprland;
  sunsetrPackage = unstable.sunsetr;
  sessionTarget = config.wayland.systemd.target;
in
{
  config = lib.mkIf cfg.enable {
    home.packages = [ sunsetrPackage ];

    # Edit sunsetr.toml in your dotfiles to keep Night Light settings across
    # installations. For warm colors without dimming, set night_gamma = 100 there.
    # Changes made with `sunsetr set` replace the file link with a local copy.
    # Each machine keeps its coordinates in ~/.config/sunsetr/geo.toml.
    xdg.configFile."sunsetr/sunsetr.toml" = lib.mkIf config.local.dotfiles.enable {
      source = config.lib.file.mkOutOfStoreSymlink "${config.local.dotfiles.dotsPath}/sunsetr/sunsetr.toml";
    };

    # We create this unit to start sunsetr automatically when the Hyprland session starts
    systemd.user.services.sunsetr = {
      Unit = {
        Description = "sunsetr - night light for the Hyprland session";
        After = [ sessionTarget ];
        PartOf = [ sessionTarget ];
        ConditionEnvironment = "WAYLAND_DISPLAY";
      };

      Install.WantedBy = [ sessionTarget ];

      Service = {
        ExecStart = "${sunsetrPackage}/bin/sunsetr";
        Restart = "on-failure";
        RestartSec = 10;
      };
    };
  };
}
