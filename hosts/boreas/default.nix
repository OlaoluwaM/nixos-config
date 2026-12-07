# Nixos System configuration file for boreas (Asus ROG Zephyrus M16 2023)
# Use this to configure your system environment (it replaces /etc/nixos/configuration.nix)
# Based off: https://github.com/Misterio77/nix-starter-configs/blob/main/minimal/nixos/configuration.nix
{
  config,
  unstable,
  hostConfig,
  pkgs,
  lib,
  ...
}:
let
  inherit (hostConfig)
    username
    userFullName
    ;

  waitForStatusNotifier = pkgs.writeShellApplication {
    name = "wait-for-status-notifier";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.systemd
    ];
    text = builtins.readFile ./scripts/wait-for-status-notifier.sh;
  };

in
{
  # You can import other NixOS modules here
  imports = [
    # Import your generated (nixos-generate-config) hardware configuration
    ./hardware-configuration.nix
    ../../modules/nixos/desktop.nix
    ../../modules/nixos/gc.nix
    ../../modules/nixos/custom-firewall-config.nix
  ];

  nixpkgs = {
    # Configure your nixpkgs instance
    config = {
      # Disable if you don't want unfree packages
      allowUnfree = true;
    };
  };

  local.gc.enable = true;

  nix = {
    settings = {
      # Enable flakes and new 'nix' command
      experimental-features = [
        "nix-command"
        "flakes"
      ];

      # Disable global registry
      flake-registry = "";

      # Vicinae is built from its own flake input, which Hydra never builds;
      # upstream publishes binaries to this cachix instead. Without it every
      # `nix flake update vicinae` costs a local Qt compile.
      extra-substituters = [
        "https://vicinae.cachix.org"
      ];

      extra-trusted-public-keys = [
        "vicinae.cachix.org-1:1kDrfienkGHPYbkpNj1mWTr7Fm1+zcenzgTizIcI3oc="
      ];
    };

    # Disable channels
    channel.enable = false;
  };

  # Bootloader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # Enable memtest
  boot.loader.systemd-boot.memtest86.enable = true;

  # Using LTS because later kernel versions don't seem to work with the nvidia driver versions I have set
  boot.kernelPackages = pkgs.linuxPackages;

  # Literal value because this configuration is explicitly for a host called "boreas"
  networking.hostName = "boreas";

  # Enable networking
  networking.networkmanager.enable = true;

  # Set your time zone.
  # mkDefault so automatic-timezoned, which sets this to null, can take over when enabled.
  time.timeZone = lib.mkDefault "America/Chicago";

  # Follow the system time zone from geolocation (geoclue via BeaconDB, from nearby
  # Wi-Fi networks). The shell's TimeZoneWatch picks up each switch live.
  services.automatic-timezoned.enable = true;

  # Select internationalisation properties.
  i18n.defaultLocale = "en_US.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "en_US.UTF-8";
    LC_IDENTIFICATION = "en_US.UTF-8";
    LC_MEASUREMENT = "en_US.UTF-8";
    LC_MONETARY = "en_US.UTF-8";
    LC_NAME = "en_US.UTF-8";
    LC_NUMERIC = "en_US.UTF-8";
    LC_PAPER = "en_US.UTF-8";
    LC_TELEPHONE = "en_US.UTF-8";
    LC_TIME = "en_US.UTF-8";
  };

  local.desktop.profile = hostConfig.desktopProfile;

  # Enable CUPS to print documents.
  services.printing.enable = true;

  # Enable sound with pipewire.
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;

    # Keep Bluetooth headsets in the mode selected in the shell's Sound settings.
    # Otherwise, WirePlumber can switch from high-quality playback to lower-quality
    # call audio automatically when an app opens the headset microphone.
    wireplumber.extraConfig."51-bluetooth-manual-profile" = {
      "wireplumber.settings" = {
        "bluetooth.autoswitch-to-headset-profile" = false;
      };
    };
  };

  services.flatpak.enable = true;

  # NOTE: You can configure your system-wide user settings (groups, etc), add more users as needed.
  users.users = {
    # You can add more user entries here if you want to. They'll all need to follow the same schema as this one
    ${username} = {
      # You can set an initial password for your user.
      # If you do, you can skip setting a root password by passing '--no-root-passwd' to nixos-install.
      # Be sure to change it (using passwd) after rebooting!
      # initialPassword = "correcthorsebatterystaple";

      isNormalUser = true;
      description = userFullName;
      openssh.authorizedKeys.keys = [
        # Add your SSH public key(s) here, if you plan on using SSH to connect
      ];

      # NOTE: Be sure to add any other groups you need (such as networkmanager, audio, docker, etc)
      extraGroups = [
        "wheel"
        "networkmanager"
        "docker"
        "libvirtd"
      ];
      shell = pkgs.zsh;
    };
  };

  # Install Firefox
  programs.firefox.enable = true;

  # Install ZSH
  programs.zsh.enable = true;

  # Some Linux programs expect to find the dynamic linker at a path NixOS
  # doesn't provide by default. nix-ld lets those programs start without
  # patching them, as long as the shared libraries they need are available.
  programs.nix-ld.enable = true;

  # Enable AppImage support. This is needed for some applications that are distributed as AppImages
  programs.appimage.enable = true;

  # Enable docker with CDI support for the NVIDIA container toolkit.
  virtualisation.docker = {
    enable = true;
    daemon.settings.features = {
      cdi = true;
    };
  };

  # Setup docker with nvidia & nvidia-container-toolkit.
  hardware.nvidia-container-toolkit = {
    enable = true;
  };

  # Use nvidia proprietary drivers
  hardware.nvidia = {
    open = false;
    modesetting.enable = true;
    package = config.boot.kernelPackages.nvidiaPackages.production;
    # Enable nvidia-powerd service for improved GPU power consumption
    dynamicBoost.enable = true;
  };

  # The Intel GPU drives the laptop screen and can encode screen recordings
  # without waking the NVIDIA GPU. The laptop profile already includes this
  # driver. We list it here to document what the recorder uses.
  hardware.graphics.extraPackages = [ pkgs.intel-media-driver ];

  # The recorder uses gsr-kms-server to capture the screen directly.
  # Home Manager can install the recorder. This NixOS option grants the
  # helper the permission it needs (CAP_SYS_ADMIN), so the recorder itself
  # can run as your regular user.
  programs.gpu-screen-recorder.enable = true;

  # List system-wide packages. To search, run:
  # $ nix search wget
  environment.systemPackages = with pkgs; [
    vim # Do not forget to add an editor to edit configuration.nix! The Nano editor is installed by default.
    wget
    curl
  ];

  # Enable virt-manager
  programs.virt-manager.enable = true;
  virtualisation.libvirtd.enable = true;

  environment = {
    # Necessary as described here: https://nix-community.github.io/home-manager/options.xhtml#opt-programs.zsh.enableCompletion
    pathsToLink = [ "/share/zsh" ];

    # https://discourse.nixos.org/t/how-to-add-a-dir-to-my-systems-or-users-path/19488
    localBinInPath = true;
  };

  # supergfxctl is deprecated; asusctl/asusd now owns ASUS firmware controls. Force this
  # off because older nixpkgs asusd modules may still enable supergfxd by default.
  # see: https://github.com/NixOS/nixpkgs/pull/517986
  services.supergfxd.enable = false;

  # asusd owns the ASUS platform profile and its linked CPU EPP. Running a
  # second profile daemon could conflict.
  services.power-profiles-daemon.enable = false;

  # Let the NVIDIA GPU sleep when nothing is using it, even on the charger.
  # TLP normally keeps the PCIe devices it manages powered on while plugged in.
  # "auto" lets those devices sleep until they are needed again.
  services.tlp.settings = {
    RUNTIME_PM_ON_AC = "auto";

    # Lets asusd hold responsibility over these instead of tlp. Stock tlp
    # writes the platform profile and CPU energy preference on every AC/battery
    # transition. This is also done by asusd through profile the
    # battery-profile-threshold script. So, an empty value makes tlp skip the
    # setting and avoids conflict between the two services.
    PLATFORM_PROFILE_ON_AC = "";
    PLATFORM_PROFILE_ON_BAT = "";
    CPU_ENERGY_PERF_POLICY_ON_AC = "";
    CPU_ENERGY_PERF_POLICY_ON_BAT = "";
  };

  # asusd manages ASUS laptop hardware that a QEMU VM doesn't expose.
  # Skip starting asusd when systemd detects that we're in a VM or container.
  systemd.services.asusd.unitConfig.ConditionVirtualization = false;

  # Start ROG Control Center in the background at login on GNOME and Hyprland.
  # After login to GNOME or Hyprland, wait until the desktop can show tray
  # icons before starting ROG Control Center in the background. The app only
  # tries to add its icon once, so if it starts too early, the icon never appears.
  systemd.user.services.rog-control-center = {
    description = "ROG Control Center";
    wantedBy = [
      "graphical-session.target"
      "hyprland-session.target"
    ];
    partOf = [
      "graphical-session.target"
      "hyprland-session.target"
    ];
    after = [
      "graphical-session.target"
      "hyprland-session.target"
    ];

    serviceConfig = {
      ExecStartPre = "${waitForStatusNotifier}/bin/wait-for-status-notifier";
      ExecStart = "${config.services.asusd.package}/bin/rog-control-center --autostart --background";
      Restart = "on-failure";
      RestartSec = 2;
    };
  };

  # Setup asusctl and rog-control-center (https://asus-linux.org/guides/nixos/)
  services = {
    asusd = {
      enable = true;
      package = unstable.asusctl;

      # Hardware defaults captured from this GU604VI. Custom curves stay
      # disabled, so the embedded controller keeps automatic fan control.
      fanCurvesConfig.source = ./asusd/fan_curves.ron;

      # Product ID 19b6 is the GU604VI keyboard Aura controller.
      auraConfigs."19b6".source = ./asusd/aura_19b6.ron;

      asusdConfig.source = ./asusd/asusd.ron;
    };
  };

  # Use Performance when plugged in or running on a high battery charge.
  # As the battery drains, switch to Balanced at 65% and Quiet at 35%.
  # Check every three minutes and whenever the charger is plugged in or removed.
  # A profile picked by hand stays active until the power source or battery
  # range changes. This avoids waking the NVIDIA GPU on every check.
  systemd.services.battery-profile-threshold =
    let
      serviceUnitDependencies = [
        "asusd.service"
      ];
    in
    {
      description = "Select ASUS platform profile based on battery threshold";

      # `wants` asks systemd to start asusd. `after` makes the battery profile
      # service wait for that startup attempt to finish. If systemd skips asusd
      # in a VM, the battery profile service can still run and check for a battery.
      after = serviceUnitDependencies;
      wants = serviceUnitDependencies;

      path = [
        pkgs.coreutils
        config.services.asusd.package
        pkgs.systemd
      ];

      # Remember the last power source and battery range between checks so the
      # next check can leave a manually chosen profile alone. Rebooting clears
      # this file, so the first check selects a profile again.
      serviceConfig = {
        Type = "oneshot";
        RuntimeDirectory = "battery-profile-threshold";
        RuntimeDirectoryPreserve = "yes";
      };

      script = builtins.readFile ./scripts/battery-profile-threshold.sh;
    };

  systemd.timers.battery-profile-threshold = {
    description = "Periodically select power profile from battery threshold";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "1min";
      OnUnitActiveSec = "3min";
      Unit = "battery-profile-threshold.service";
    };
  };

  # Check the power profile as soon as the charger is plugged in or unplugged.
  # Linux reports both actions as changes to the same power adapter, so this
  # rule asks systemd to run the battery check on each change. `--no-block`
  # lets udev continue handling device events while the check runs.
  services.udev.extraRules = ''
    SUBSYSTEM=="power_supply", ACTION=="change", ATTR{type}=="Mains", RUN+="${pkgs.systemd}/bin/systemctl start --no-block battery-profile-threshold.service"
  '';

  # https://nixos.wiki/wiki/FAQ/When_do_I_update_stateVersion
  system.stateVersion = "26.05";
}
