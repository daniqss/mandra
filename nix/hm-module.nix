# home manager module, `self` is the mandra flake
self: {
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (lib) mkOption types;

  cfg = config.programs.mandra;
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

  settingsFile = json.generate "mandra-settings.json" (prune cfg.settings);
  settingsPath = "${config.xdg.configHome}/mandra/settings.json";
in {
  options.programs.mandra = {
    enable = lib.mkEnableOption "mandra, a quickshell desktop shell";

    package = mkOption {
      type = types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
      defaultText = lib.literalExpression "mandra.packages.\${pkgs.stdenv.hostPlatform.system}.default";
      description = "the mandra package, quickshell wrapped with the shell and what it needs at runtime";
    };

    settings = mkOption {
      default = {};
      example = lib.literalExpression ''
        {
          window = { gaps = 5; border = 2; rounding = 12; };
          fonts.mono = "JetBrainsMono Nerd Font";
          terminal = [ "foot" ];
          wallpaper = ./wallpaper.png;
        }
      '';
      description = ''
        written to `$XDG_CONFIG_HOME/mandra/settings.json`, which the running shell
        watches and applies without a restart. unset keys keep the shell's defaults.
      '';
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

    iconTheme = mkOption {
      default = null;
      example = lib.literalExpression ''
        { name = "Papirus-Dark"; package = pkgs.papirus-icon-theme; }
      '';
      description = ''
        icon theme the shell looks app icons up in, through quickshell's `QS_ICON_THEME`.
        null leaves it to qt, the platform theme's (e.g. qt6ct) or the default one
      '';
      type = types.nullOr (types.submodule {
        options = {
          name = mkOption {
            type = types.str;
            description = "name of the theme, its directory under share/icons";
          };
          package = mkOption {
            type = types.nullOr types.package;
            default = null;
            description = "package with the theme, installed with the shell. null when it's already installed";
          };
        };
      });
    };

    systemd = {
      enable = mkOption {
        type = types.bool;
        default = true;
        description = "start mandra with the graphical session through a systemd user service";
      };

      target = mkOption {
        type = types.str;
        default = config.wayland.systemd.target;
        defaultText = lib.literalExpression "config.wayland.systemd.target";
        example = "hyprland-session.target";
        description = "systemd target that starts mandra";
      };
    };
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    {
      assertions = [(lib.hm.assertions.assertPlatform "programs.mandra" pkgs lib.platforms.linux)];

      home.packages = [cfg.package] ++ lib.optional (cfg.iconTheme.package or null != null) cfg.iconTheme.package;

      # a real file instead of a link into the store: the shell watches the file it
      # resolves to, so a link swapped on switch would go unnoticed, a rewrite doesn't
      home.activation.mandraSettings = lib.hm.dag.entryAfter ["linkGeneration"] ''
        if ! ${pkgs.diffutils}/bin/cmp -s ${settingsFile} "${settingsPath}"; then
          run mkdir -p "${dirOf settingsPath}"
          [ -L "${settingsPath}" ] && run rm "${settingsPath}"
          run cp --no-preserve=mode ${settingsFile} "${settingsPath}"
        fi
      '';
    }

    (lib.mkIf cfg.systemd.enable {
      systemd.user.services.mandra = {
        Unit = {
          Description = "mandra desktop shell";
          Documentation = "https://github.com/daniqss/mandra";
          PartOf = [cfg.systemd.target];
          After = [cfg.systemd.target];
          # settings apply live, only a new package or icon theme needs a restart
          X-Restart-Triggers = [cfg.package] ++ lib.optional (cfg.iconTheme != null) cfg.iconTheme.name;
        };

        Service = {
          ExecStart = lib.getExe cfg.package;
          Restart = "on-failure";
          Environment = lib.optional (cfg.iconTheme != null) "QS_ICON_THEME=${cfg.iconTheme.name}";
        };

        Install.WantedBy = [cfg.systemd.target];
      };
    })
  ]);
}
