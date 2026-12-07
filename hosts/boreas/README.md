# Boreas

Notes for `boreas`, an ASUS ROG Zephyrus laptop (model GU604VI).

## ROG Control Center

`asusd` is a system service from the [asusctl](https://github.com/OpenGamingCollective/asusctl) project. It controls these ASUS-specific features: power profiles, fans, keyboard lighting, and the battery charge limit. ROG Control Center is its graphical app.

NixOS starts the app in the system tray when you sign in to GNOME or Hyprland. To open its window, press the ROG key, open **ROG Control Center** from the app launcher, or run `rog-control-center`. Closing the window leaves the tray app running. **Quit App** exits the app, and `asusd` keeps managing the hardware.

The app is good for trying a setting. To keep one across rebuilds, put it in the matching file in [`asusd/`](asusd/) and rebuild.

What each page does on Boreas:

- **System Control**: shows temperatures, fan speeds, and the power profile. A power profile (Quiet, Balanced, or Performance) trades speed for heat, fan noise, and battery life. A battery policy in [`default.nix`](default.nix) picks the profile from the charge level:

  | Power state | Profile |
  | --- | --- |
  | Plugged in, or on battery above 65% | Performance |
  | On battery, 36% to 65% | Balanced |
  | On battery, 35% and below | Quiet |

  The policy runs every three minutes and whenever power is plugged in or unplugged. It changes the profile only when the laptop moves into a different row of that table, so a profile you pick by hand stays until the next move. You can also press F5 to cycle profiles.
- **Keyboard Aura**: keyboard lighting. Permanent settings go in [`aura_19b6.ron`](asusd/aura_19b6.ron).
- **Fan Curves**: see the next section.
- **GPU Configuration**: firmware options for the graphics card. Some changes need a reboot. They are stored in the laptop's firmware, not in this repo, so they persist across NixOS rebuilds.
- **Battery Info**: battery health, charge, and power use. Charging stops at 80% to slow battery wear. The limit is set in [`asusd.ron`](asusd/asusd.ron).
- **App Settings**: leave **Start app on system startup** off. NixOS already starts the tray app.

### Fan curves

A fan curve maps temperature to fan speed. Boreas has three fans (CPU, GPU, and middle), and each fan has a separate curve for each power profile.

The **Enabled** box does not turn a fan on or off. When it is off, the laptop's firmware controls that fan automatically. When it is on, `asusd` replaces the firmware's control with the curve in the graph, for that one fan in that one profile. If that profile is active, the curve applies immediately. The graph shows the stored curve either way.

Every box is off in this repo, so the firmware controls all three fans. To use a custom curve permanently, set it in [`fan_curves.ron`](asusd/fan_curves.ron). **Factory Default (all fans)** restores the factory curves for the selected profile.

References: [fan curve format](https://github.com/OpenGamingCollective/asusctl/blob/6.3.11/MANUAL.md#fan-curves) · [fan control code](https://github.com/OpenGamingCollective/asusctl/blob/6.3.11/asusd/src/ctrl_fancurves.rs)

## Bootloader

Boreas boots with systemd-boot on UEFI firmware. Its boot menu also has a Memtest86 entry for testing memory. Both are set in [`default.nix`](default.nix).
