# NixOS Setup

This repo holds my full Nixos configuration for all my machines. The layout is based on this minimal [Nix starter config](https://github.com/Misterio77/nix-starter-configs).

## Repo layout

- [`flake.nix`](flake.nix): inputs, and the entry points for the NixOS system and the standalone Home Manager configuration. Though I also have home-manager running as a nixos module so I only need on build command.
- [`hosts/`](hosts/): settings for each machine, including their hardware configurations. Each machine has its own folder there. Machine-specific notes live in that folder's README, for example [`hosts/boreas/README.md`](hosts/boreas/README.md) for ROG Control Center on Boreas.
- [`home/`](home/): User configurations.
- [`modules/`](modules/): reusable pieces, split into modules for `nixos/` (system) and modules for `home-manager/` (user).
- [`pkgs/`](pkgs/): Custom derivations for applications not available in Nixpkgs.
- [`scripts/`](scripts/): Install and maintenance scripts.

## First install

These steps assume NixOS is already installed on the machine. Clone this repo into `~/nixos-config`, then run the first-install script with the machine's host name. In the commands below, replace `<hostname>` with the name of the machine's folder in [`hosts/`](hosts/):

```bash
git clone https://github.com/OlaoluwaM/nixos-config.git ~/nixos-config
cd ~/nixos-config
./scripts/fresh-install-first-rebuild-switch.sh <hostname>
```

The script does two things:

1. **Checks the hardware configuration.** `hosts/<hostname>/hardware-configuration.nix` tells NixOS which disks and filesystems to mount and which kernel modules to load. The NixOS installer writes its own version of this file for the current install, so the copy in this repo may be out of date on a new machine. The script generates a fresh one and compares it with the repo's copy. If only formatting or comments differ, it changes nothing. Otherwise, it shows a diff and asks before replacing the file. If you answer no, the script stops and does not rebuild.
2. **Rebuilds the system.** It runs `nixos-rebuild switch`, which builds the system from this repo and activates it. Home Manager runs as part of the NixOS build, so this one command also applies the user configuration and installs the `home-manager` command.

## Apply changes

After editing any file, run the following command from `~/nixos-config` to apply both the system and user configuration:

```bash
sudo nixos-rebuild switch --flake '.#<hostname>'
```

`--flake '.#<hostname>'` means "the configuration named `<hostname>` in the flake in this folder". `switch` builds the new system and activates it right away. NixOS keeps each build as a numbered generation. If a change breaks something, pick an older generation from the boot menu.

Running programs keep their old environment variables, so changes to session variables reach only new logins. Log out and back in to pick them up.

### Hyprland and Mesa updates

Hyprland is the desktop compositor (the program that draws windows and handles input). Mesa provides the graphics drivers. When either one changes, use `boot` in place of `switch`, then reboot:

```bash
sudo nixos-rebuild boot --flake '.#<hostname>'
```

The running Hyprland keeps its old binary until it restarts, but it reloads its config file as soon as the file changes. A `switch` would hand the new config to the old binary. `boot` builds the new system and makes it the default for the next boot without activating it now. The reboot then starts the new desktop and its config together.

### Applying only the user configuration

To apply only one user's Home Manager configuration, without `sudo`, replace `<user>` with that user's login name:

```bash
home-manager switch -b hm-standalone-backup --flake '.#<user>@<hostname>'
```

This uses the standalone `homeConfigurations` entry named `<user>@<hostname>` in `flake.nix`. That entry must exist for the pair you name. Home Manager refuses to overwrite a file it doesn't manage yet. `-b hm-standalone-backup` tells it to rename that file with this suffix and continue.

## Package sources

This config gets most of its software from [Nixpkgs](https://github.com/NixOS/nixpkgs). Nixpkgs is one Git repository with several branches. This repo uses two of them:

- **Stable**: The current NixOS stable release. May lag a bit. It gets security and bug fixes, and avoids breaking changes. Most packages come from here.
- **Unstable** (`nixos-unstable`): a rolling branch with the newest package versions. It can change or break at any time.

Each Home Manager release branch targets one Nixpkgs release, so this repo uses Home Manager's `release-26.05` branch. In [flake.nix](flake.nix), `home-manager.inputs.nixpkgs.follows = "nixpkgs"` makes Home Manager use this repo's stable Nixpkgs in place of its own copy. NixOS and Home Manager then build from the same package set.

Unstable is a separate flake input, `nixpkgs-unstable`. `flake.nix` imports it once and passes it to every module as an argument named `unstable`. A module that wants a newer version of one package asks for it by name, for example `unstable.neovim-unwrapped`. Everything else stays on stable.

This keeps the base system predictable while still allowing newer versions where wanted. `flake.lock` records the exact commit of every input, so rebuilds use the same versions until someone runs `nix flake update`.

### Moving Home Manager to unstable

To run Home Manager from its development branch, change two lines in `flake.nix`:

1. Set `home-manager.url` to `github:nix-community/home-manager/master`.
2. Change `home-manager.inputs.nixpkgs.follows` from `"nixpkgs"` to `"nixpkgs-unstable"`.

Make both changes together, because Home Manager's `master` branch expects unstable Nixpkgs. For a fully unstable setup, also make the standalone `homeConfigurations` entry in `flake.nix` take its `pkgs` from `nixpkgs-unstable`.

## Troubleshooting

### Issues with booting

If the system fails to boot after a fresh install, check the hardware configuration and the bootloader separately.

**Hardware configuration.** If `hardware-configuration.nix` describes a different install (for example, the disk IDs changed after a reinstall), NixOS can't find its filesystems. Pick an earlier generation from the boot menu, such as the one the NixOS installer created. Then compare the repo's copy with the hardware and rebuild:

```bash
cd ~/nixos-config
./scripts/regenerate-hardware-configuration.sh <hostname>
sudo nixos-rebuild switch --flake '.#<hostname>'
```

The script works the same way as step 1 of [First install](#first-install). It shows any differences and asks before saving them.

**Bootloader.** Each machine sets its bootloader in `hosts/<hostname>/default.nix`. The boot menu lists every NixOS generation. systemd-boot needs UEFI firmware, so a machine that boots in legacy BIOS mode needs GRUB in its place.

## TODOs

- [ ] Move host-specific pieces such as the NVIDIA configuration into separate modules.
- [ ] Split the user's Home Manager configuration into smaller modules.
- [ ] Review documentation and comments for accuracy and clarity.
- [x] Add flake command aliases for NixOS and Home Manager.
- [x] Split the GNOME Home Manager configuration into smaller modules.
- [x] Split the Hyprland Home Manager configuration into smaller modules.
- [x] Remove the old Hyprland QML and legacy desktop shell code.
