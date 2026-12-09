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

  # Every configured font role. Used to build named-family fallback aliases so
  # that requests for a preferred family by name still resolve when that family
  # is not installed.
  fontRoles = [
    cfg.ui
    cfg.document
    cfg.mono
    cfg.shell
  ];

  # A preferred family can be shared by several roles (document and shell use
  # SF Pro Display), so collapse to one alias per family and merge those roles'
  # fallback lists de-duplicated in fontRoles order. When roles
  # disagree (document wants serif fallbacks), the earlier role's chain wins.
  aliasFamilies = lib.unique (map (role: role.family) fontRoles);
  fallbacksFor =
    family:
    lib.unique (
      lib.concatMap (role: role.fallbacks) (lib.filter (role: role.family == family) fontRoles)
    );

  # One <alias> that makes fontconfig fall back to our fallback families whenever
  # a preferred family (e.g. SF Pro Display, Berkeley Mono) is requested by name
  # but is not installed. <accept> places the fallbacks right after the family
  # the app asked for, so the preferred font still wins whenever it is
  # installed. The binding has to be strong: under fontconfig 2.18 the weak
  # alias stopped holding Symbols Nerd Font near the top (it sorted 1417th for
  # Berkeley Mono, behind every installed mono Nerd Font). This covers every app that requests these families by name
  # (hyprlock, GTK, the shell bar), not just the generic serif/sans/monospace
  # aliases handled by defaultFonts.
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

  # The shell requests "JetBrainsMono Nerd Font" by name for its default
  # bar font; this profile deliberately substitutes its own mono stack
  # instead of shipping a second Nerd Font alongside Berkeley Mono. Reuse the
  # same alias machinery as namedFamilyFallbacks above, keyed on
  # the exact name the shell asks for rather than one of the local.fonts
  # roles. "Symbols Nerd Font" is appended after Berkeley Mono so the
  # private-use-area glyphs the shell's Nerd-Font icons rely on still
  # render -- Berkeley Mono itself carries none of them, and the symbols-only
  # package is installed in home.packages below.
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
      family = "Berkeley Mono";
      name = "Berkeley Mono Medium";
      size = 10;
      fallbacks = [
        # Symbols leads so Nerd-Font icon codepoints (the shell bar, terminal
        # prompts) resolve here at full size. Several installed fonts cover
        # that private-use area and fontconfig's unguided pick was Cascadia
        # Code NF, whose icons are drawn at half the ink (57px vs 116px for
        # the U+F1EB wifi glyph at pointsize 100). Symbols matches the Nerd
        # patched-font size exactly, and carries no regular text glyphs, so
        # ordinary fallback still lands on Noto/DejaVu below.
        "Symbols Nerd Font"
        "Noto Sans Mono"
        "DejaVu Sans Mono"
      ];
      description = "Monospace";
    };

    shell = fontOption {
      family = "SF Pro Display";
      name = "SF Pro Display Medium";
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
      # The shell lock screen's default face (lockFontFamily in desktop-shell.nix).
      # It asks for plain "JetBrains Mono", which no alias here touches, so the
      # real family has to be installed; the "JetBrainsMono Nerd Font" name
      # below stays aliased to Berkeley Mono for the bar.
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
      # font degrades to Noto/DejaVu instead of an undefined substitution.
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
