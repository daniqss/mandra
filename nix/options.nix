# options shared by the home manager and the nixos module, `self` is the mandra flake
self: {
  lib,
  pkgs,
}: let
  inherit (lib) mkOption types;

  json = pkgs.formats.json {};

  # typed settings are null until set, null means "keep the shell's default"
  setting = type: description:
    mkOption {
      type = types.nullOr type;
      default = null;
      inherit description;
    };

  # a file the shell reads: a nix path (copied to the store), a package, or a string like "~/x.png"
  file = types.coercedTo types.path (p: "${p}") types.str;

  # drop unset settings so the file only carries what was configured
  prune = value:
    if builtins.isAttrs value
    then lib.filterAttrs (_: v: v != null && v != {}) (lib.mapAttrs (_: prune) value)
    else value;
in {
  package = mkOption {
    type = types.package;
    default = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
    defaultText = lib.literalExpression "mandra.packages.\${pkgs.stdenv.hostPlatform.system}.default";
    description = "the mandra package, quickshell wrapped with the shell and what it needs at runtime";
  };

  # settings.json with what `settings` configures
  settingsFile = settings: json.generate "mandra-settings.json" (prune settings);

  mkSettings = description:
    mkOption {
      default = {};
      example = lib.literalExpression ''
        {
          window = { gaps = 5; border = 2; rounding = 12; };
          fonts.mono = "JetBrainsMono Nerd Font";
          terminal = [ "foot" ];
          wallpaper = ./wallpaper.png;
        }
      '';
      inherit description;
      type = types.submodule {
        freeformType = json.type;

        options = {
          window = {
            gaps = setting types.ints.unsigned "gap between the windows and to the monitor edges, shell default 3";
            border = setting types.ints.unsigned "window border width, shell default 2";
            rounding = setting types.ints.unsigned "window corner radius, shell default 10";
          };

          fonts = {
            mono = setting types.str ''text font, shell default "CaskaydiaCove Nerd Font"'';
            cjk = setting types.str ''fallback font for cjk text, shell default "Noto Sans CJK JP"'';
            icons = setting types.str ''material symbols font for icons, shell default "Material Symbols Rounded"'';
            emoji = setting types.str ''emoji font, shell default "Noto Color Emoji"'';
          };

          terminal = setting (types.listOf types.str) ''command prefix the bar opens tuis (nmtui, btm) with, shell default [ "ghostty" "-e" ]'';

          emojiData = setting types.str "unicode emoji-test.txt for the emoji menu, the package provides one by default";

          colorsFile = setting file "material colors json (see the readme for its keys), shell default `$XDG_DATA_HOME/quickshell/mandra/colors.json`";

          wallpaper = setting file ''
            image the shell draws as the wallpaper on every screen. unset draws none, so another
            wallpaper program can be used. the shell never changes it at runtime, a new value applies live
          '';
        };
      };
    };
}
