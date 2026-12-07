{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.local.greet;
in
{
  options.local.greet = {
    enable = lib.mkEnableOption "Enable sysc-greet. Otherwise use regular greetd";
  };

  config = lib.mkIf config.local.hyprland.enable (
    lib.mkMerge [
      (lib.mkIf cfg.enable {
        # sysc-greet runs the login screen in its own Hyprland session.
        # After login, it uses hyprctl from the stable Hyprland package to close
        # the login screen. greetd then starts the selected desktop (Hyprland by default).
        services.sysc-greet = {
          enable = true;
          compositor = "hyprland"; # or "cagebreak", "sway", "mango", "hyprland" (0.55+)
        };

        systemd.tmpfiles.rules = [
          "d /var/lib/greeter/.cache/sysc-greet 0700 greeter greeter -"
          ''f /var/lib/greeter/.cache/sysc-greet/preferences 0600 greeter greeter - {"session":"Hyprland"}''
        ];

      })

      (lib.mkIf (!cfg.enable) {
        # When sysc-greet is disabled fallback to tuigreet.
        # We start-hyprland so Hyprland can restart in safe mode if it crashes.
        services.greetd = {
          enable = true;
          settings.default_session = {
            command = "${pkgs.tuigreet}/bin/tuigreet --time --cmd ${config.programs.hyprland.package}/bin/start-hyprland";
            user = "greeter";
          };
        };

        security.pam.services = {
          greetd.enableGnomeKeyring = true;
        };
      })
    ]
  );
}
