{
  config,
  lib,
  unstable,
  ...
}:

let
  cfg = config.local.fzf;
  atuinControlsHistory = config.programs.atuin.enable;
in
{
  options.local.fzf = {
    enable = lib.mkEnableOption "fzf configuration";
  };

  config = lib.mkIf cfg.enable {
    catppuccin.fzf.enable = true;

    programs.fzf = {
      enable = true;
      package = unstable.fzf;
      enableZshIntegration = true;
      historyWidget.command = if atuinControlsHistory then "" else null;
      defaultOptions = [ "--multi" ];
    };
  };
}
