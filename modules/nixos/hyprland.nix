{
  config,
  lib,
  pkgs,
  inputs,
  unstable,
  ...
}:
let
  cfg = config.local.hyprland;

  hyprlandPackages = import ../../lib/hyprland-source.nix { inherit inputs unstable pkgs; };
in
{
  options.local.hyprland = {
    enable = lib.mkEnableOption "Hyprland system configuration";
  };

  imports = [
    ./greet.nix
  ];

  config = lib.mkIf cfg.enable {

    # Enable the compositor package, the Hyprland session files, and
    # XWayland support for older apps that still speak X11.
    programs.hyprland = {
      enable = true;
      # Both from the same set, so the compositor and portal stay built against each other
      package = hyprlandPackages.hyprland;
      portalPackage = hyprlandPackages.xdg-desktop-portal-hyprland;
      xwayland = {
        enable = true;
      };
    };

    # Keep the system Mesa driver on stable so both Hyprland and the bar can use it. Unstable's driver needs a newer glibc than apps built on stable have. This should be resolved with nixos 26.11

    # Force XWayland apps to use Wayland to avoid some pixalation issues
    # Helps Chromium/Electron apps prefer Wayland behavior under NixOS.
    environment.sessionVariables = {
      NIXOS_OZONE_WL = "1";
    };

    # Nautilus and other GTK/GNOME apps store settings in dconf. GNOME enables this automatically. A standalone Hyprland session needs to set it explicitly.
    programs.dconf.enable = true;
    local.greet.enable = lib.mkDefault true;

    # Give hyprlock and the custom shell lock each a PAM service so either can verify your password.
    security.pam.services = {
      hyprlock = { };
      silere-lock = { };
    };

    # # Give the session up to 10 seconds to lock before suspend. If the shell hasn't confirmed the lock after 3 seconds, the script starts hyprlock. That wait plus the time hyprlock needs can exceed the default 5 seconds.
    services.logind.settings.Login.InhibitDelayMaxSec = 10;

    # Nautilus uses GVfs for trash, removable devices, and common virtual filesystems. GNOME enables this for us. For Hyprland we need to enable it explicitly.
    services.gvfs.enable = true;
    services.udisks2.enable = true;

    # The battery widget uses Quickshell.Services.UPower to read battery status from UPower over D-Bus. GNOME enables UPower automatically, but we enable it explicitly for Hyprland. Battery widget is hidden on the shell if this is not enabled
    services.upower.enable = true;

    # Enable BlueZ so our shell's Bluetooth widget and menu can find the hardware bluetooth controls through Quickshell.Bluetooth over D-Bus. Widget is hidden on the shell if this is not enabled
    hardware.bluetooth.enable = true;

    # Installs KDE Connect and opens its discovery/transfer port range
    # (1714-1764 TCP+UDP) in the firewall. Also see home-manager/hyprland/modules/session-services.nix;
    programs.kdeconnect.enable = true;

    xdg.portal = {
      extraPortals = with pkgs; [
        xdg-desktop-portal-gtk
      ];

      config.hyprland = {
        default = [
          "hyprland"
          "gtk"
        ];

        "org.freedesktop.impl.portal.Secret" = [
          "gnome-keyring"
        ];
      };
    };
  };
}
