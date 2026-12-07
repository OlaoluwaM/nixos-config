{
  config,
  lib,
  ...
}:
let
  cfg = config.local.desktop;

  enableDesktop = cfg.profile != "none";
in
{
  imports = [
    ./gnome.nix
    ./hyprland.nix
  ];

  options.local.desktop = {
    profile = lib.mkOption {
      type = lib.types.enum [
        "gnome"
        "hyprland"
        "none"
      ];
      default = "gnome";
      example = "hyprland";
      description = ''
        Desktop profile to enable for this host.

        Use "gnome" for the full GNOME desktop, "hyprland" for the Hyprland
        Wayland compositor, and "none" for systems without a local graphical
        session.
      '';
    };
  };

  config = lib.mkMerge [
    (lib.mkIf enableDesktop {
      security.polkit.enable = true;

      services.gnome.gnome-keyring.enable = true;
      programs.seahorse.enable = true;
    })

    # Keep these settings outside the conditional so the "none" profile
    # explicitly disables both desktops.
    {
      local.gnome.enable = cfg.profile == "gnome";
      local.hyprland.enable = cfg.profile == "hyprland";
    }
  ];
}
