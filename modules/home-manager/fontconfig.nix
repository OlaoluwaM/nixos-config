{
  config,
  lib,
  pkgs,
  ...
}:

# Inspired by https://codeberg.org/SeniorMatthew/nixos/src/branch/main/modules
let
  cfg = config.local.fonts;

  fontOption =
    {
      family,
      name ? family,
      size,
      fallbacks,
      description,
    }:
    {
      family = lib.mkOption {
        type = lib.types.str;
        default = family;
        description = "${description} font family.";
      };

      name = lib.mkOption {
        type = lib.types.str;
        default = name;
        description = "${description} font name, including style when needed.";
      };

      size = lib.mkOption {
        type = lib.types.int;
        default = size;
        description = "${description} font size.";
      };

      fallbacks = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = fallbacks;
        description = "Fallback families for ${lib.toLower description} text.";
      };
    };

  # Every configured font role.
  fontRoles = [
    cfg.ui
    cfg.document
    cfg.mono
    cfg.shell
  ];

  # When several roles use the same font family, give that family one list
  # of fallback fonts. Combine the lists in fontRoles order and keep only
  # the first occurrence of each fallback font.
  aliasFamilies = lib.unique (map (role: role.family) fontRoles);
  fallbacksFor =
    family:
    lib.unique (
      lib.concatMap (role: role.fallbacks) (lib.filter (role: role.family == family) fontRoles)
    );

  # When an app asks for a font by name, put its fallback fonts immediately
  # after it. For example, OpenMono can supply the text and Symbols Nerd Font
  # can supply icons that OpenMono lacks. A strong binding gives these
  # fallbacks priority over other fonts Fontconfig might choose.
  familyAlias =
    family: fallbacks:
    lib.concatStringsSep "\n" (
      [
        "  <alias binding=\"strong\">"
        "    <family>${family}</family>"
        "    <accept>"
      ]
      ++ map (f: "      <family>${f}</family>") fallbacks
      ++ [
        "    </accept>"
        "  </alias>"
      ]
    );

  namedFamilyFallbacks = lib.concatMapStringsSep "\n" (
    family: familyAlias family (fallbacksFor family)
  ) aliasFamilies;

  # If an app requests "JetBrainsMono Nerd Font", use the configured
  # monospace font and Symbols Nerd Font as fallbacks.
  jetbrainsMonoNerdFontFallback = familyAlias "JetBrainsMono Nerd Font" [
    cfg.mono.family
    "Symbols Nerd Font"
  ];
in
{
  options.local.fonts = {
    ui = fontOption {
      family = "SF Pro Display";
      name = "SF Pro Display Medium";
      size = 10;
      fallbacks = [
        "Noto Sans"
        "DejaVu Sans"
      ];
      description = "Interface";
    };

    document = fontOption {
      family = "SF Pro Display";
      name = "SF Pro Display Medium";
      size = 10;
      fallbacks = [
        "Noto Serif"
        "DejaVu Serif"
      ];
      description = "Document";
    };

    mono = fontOption {
      family = "OpenMono";
      name = "OpenMono Medium";
      size = 10;
      fallbacks = [
        # Try Symbols Nerd Font first when the monospace font is missing an icon.
        # This keeps icons such as Wi-Fi from appearing too small in terminal prompts.
        # Noto Sans Mono and DejaVu Sans Mono provide fallbacks for regular text.
        "Symbols Nerd Font"
        "Noto Sans Mono"
        "DejaVu Sans Mono"
      ];
      description = "Monospace";
    };

    shell = fontOption {
      family = "OpenMono";
      name = "OpenMono Medium";
      size = 13;
      fallbacks = [
        "Noto Sans"
        "DejaVu Sans"
      ];
      description = "Shell";
    };
  };

  config = {
    home.packages = with pkgs; [
      noto-fonts
      dejavu_fonts
      noto-fonts-color-emoji
      jetbrains-mono
      # The icon font for the desktop shell
      nerd-fonts.symbols-only
    ];

    fonts.fontconfig = {
      enable = true;
      defaultFonts = {
        serif = [ cfg.document.family ] ++ cfg.document.fallbacks;
        sansSerif = [ cfg.ui.family ] ++ cfg.ui.fallbacks;
        monospace = [ cfg.mono.family ] ++ cfg.mono.fallbacks;
        emoji = [ "Noto Color Emoji" ];
      };

      # Bind each preferred family to its fallback chain so a missing preferred
      # font degrades to a fallback instead of an undefined substitution.
      configFile.named-family-fallbacks = {
        enable = true;
        priority = 51;
        label = "named-family-fallbacks";
        text = ''
          <?xml version="1.0"?>
          <!DOCTYPE fontconfig SYSTEM "fonts.dtd">
          <fontconfig>
          ${namedFamilyFallbacks}
          ${jetbrainsMonoNerdFontFallback}
          </fontconfig>
        '';
      };

      configFile.berkeley-mono-spacing = {
        enable = true;
        priority = 50;
        label = "berkeley-mono-spacing";
        text = ''
          <?xml version="1.0"?>
          <!DOCTYPE fontconfig SYSTEM "fonts.dtd">
          <fontconfig>
            <match target="scan">
              <test name="family">
                <string>Berkeley Mono</string>
              </test>
              <edit name="spacing" mode="assign">
                <int>100</int>
              </edit>
            </match>

            <match target="scan">
              <test name="family">
                <string>Berkeley Mono Variable</string>
              </test>
              <edit name="spacing" mode="assign">
                <int>100</int>
              </edit>
            </match>
          </fontconfig>
        '';
      };
    };
  };
}
