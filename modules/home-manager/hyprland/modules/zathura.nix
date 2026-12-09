{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.local.hyprland;
  theme = config.local.theme.colors;

  # Keep page previews transparent so the background doesn't flash black
  # while Zathura redraws a page.
  zathuraCore = pkgs.zathuraPkgs.zathura_core.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./zathura-thumbnail-transparency.patch ];
    doCheck = true;
    postCheck = (old.postCheck or "") + ''
      ${lib.getExe pkgs.python3} ${../tests/zathura-thumbnail-transparency.py} \
        "$NIX_BUILD_TOP/$sourceRoot/zathura/page-widget.c"
    '';
  });

  # Fallback colors before the first Matugen palette is generated.
  viewerBackground = "rgba(0, 0, 0, 0.80)";

  # Use neutral near-white for document text to improve reading contrast.
  pageForeground = "#f5f5f5";

  # Use a dark background for the input bar, its suggestions, and pages while they load.
  controlBackground = "rgba(0, 0, 0, 0.78)";
  transparentBackground = "rgba(0, 0, 0, 0)";
in
{
  config = lib.mkIf cfg.enable {
    programs.zathura = {
      enable = true;

      # Keep PDF rendering independent of Papers' Poppler/GTK path.
      package = pkgs.zathura.override {
        useMupdf = true;
        zathura_core = zathuraCore;
      };

      options = {
        "adjust-open" = "best-fit";
        "selection-clipboard" = "clipboard";
        guioptions = "s"; # Show the statusbar by default. The inputbar can always be shown when needed.

        # Zathura makes white page backgrounds transparent and turns black text
        # near-white. Hyprland can then blur the wallpaper behind the page
        # while the text stays fully opaque.
        recolor = true;
        "recolor-lightcolor" = transparentBackground;
        "recolor-darkcolor" = pageForeground;
        "recolor-keephue" = true;
        # Keep the original colors of embedded images when recoloring the page.
        "recolor-reverse-video" = true;

        # The page is transparent, so the same background color shows through
        # the page and around its edges
        "default-bg" = viewerBackground;
        "default-fg" = theme.text;
        "inputbar-bg" = controlBackground;
        "inputbar-fg" = theme.text;
        "completion-bg" = controlBackground;
        "completion-fg" = theme.text;
        "render-loading-bg" = controlBackground;
        "render-loading-fg" = theme.text;
      };

      # Custom keybindings. If you want to restore the default bindings for something, just remove the custom binding from here
      mappings = {
        "<C-g>" = "search forward";
        "<C-G>" = "search backward";
        n = "navigate next";
        p = "navigate previous";
        e = ''exec "papers --page-index=$PAGE '$FILE'"'';
      };
    };

    # Adapted from InioX/matugen-themes/templates/zathura-colors.
    # Matugen uses this template to generate Zathura's colors from the wallpaper.
    # Zathura uses the colors above until a generated palette is available.
    #
    # If the wallpaper makes text hard to read, increase default-bg's opacity
    # toward 1.0. Keep recolor-lightcolor at 0.0 so the same background shows
    # through the page and around its edges.
    xdg.configFile."matugen/templates/zathura-colors".text = ''
      set default-bg "{{colors.on_primary.default.rgba | set_alpha: 0.70}}"
      set default-fg "{{colors.primary.default.hex}}"
      set recolor-lightcolor "{{colors.on_primary.default.rgba | set_alpha: 0.0}}"
      set recolor-darkcolor "{{colors.primary.default.hex}}"
      set statusbar-bg "{{colors.on_primary.default.hex}}"
      set statusbar-fg "{{colors.primary.default.hex}}"
      set inputbar-bg "{{colors.on_primary.default.hex}}"
      set inputbar-fg "{{colors.primary.default.hex}}"
      set completion-bg "{{colors.on_primary.default.hex}}"
      set completion-fg "{{colors.primary.default.hex}}"
      set completion-highlight-bg "{{colors.primary.default.hex}}"
      set completion-highlight-fg "{{colors.on_primary.default.hex}}"
      set render-loading-bg "{{colors.on_primary.default.hex}}"
      set render-loading-fg "{{colors.primary.default.hex}}"
      set notification-bg "{{colors.on_primary.default.hex}}"
      set notification-fg "{{colors.primary.default.hex}}"
      set notification-error-bg "{{colors.on_error.default.hex}}"
      set notification-error-fg "{{colors.error.default.hex}}"
      set notification-warning-bg "{{colors.primary_fixed.default.hex}}"
      set notification-warning-fg "{{colors.error_container.default.hex}}"
      set highlight-color "{{colors.primary_fixed.default.rgba | set_alpha: 0.5}}"
      set highlight-active-color "{{colors.primary_fixed_dim.default.rgba | set_alpha: 0.5}}"
    '';

    # Load Matugen's colors after the fallback colors. When a color is set
    # twice, Zathura uses the last value it reads.
    xdg.configFile."zathura/zathurarc".text = lib.mkAfter ''
      include matugen-colors
    '';

    # GTK4 workaround for giving zathura (and some of its other windows) that frosted glass look
    gtk.gtk4.extraCss = ''
      window#zathura {
        backdrop-filter: blur(10px);
      }

      window#zathura popover > contents {
        background-color: ${controlBackground};
      }
    '';
  };
}
