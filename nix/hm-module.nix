# home manager module, `self` is the mandra flake
self: {
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (lib) mkOption types;

  cfg = config.programs.mandra;
  shared = import ./options.nix self {inherit lib pkgs;};

  settingsFile = shared.settingsFile cfg.settings;
  settingsPath = "${config.xdg.configHome}/mandra/settings.json";
in {
  options.programs.mandra = {
    enable = lib.mkEnableOption "mandra, a quickshell desktop shell";

    inherit (shared) package;

    settings = shared.mkSettings ''
      written to `$XDG_CONFIG_HOME/mandra/settings.json`, which the running shell
      watches and applies without a restart. unset keys keep the shell's defaults.
    '';

    locker.enable = mkOption {
      type = types.bool;
      default = false;
      description = ''
        lock screen as the systemd user service `mandra-locker`. nothing starts it on its own, bind
        `systemctl --user start mandra-locker` to a key or an idle daemon. starting it while it's
        already locked does nothing, so there's no need for `pidof x || x`.

        it needs the `mandra-locker` PAM service, which `programs.mandra.locker.enable` of the nixos
        module adds: without it no password unlocks the session. hyprland needs:

        - `misc.allow_session_lock_restore = true`, or it won't let the restarted locker take the
          lock over after a crash
        - `hl.layer_rule({ match = { namespace = "quickshell:locker" }, no_anim = true })`, so the
          unlock slide isn't mixed with the compositor's fade
      '';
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

    (lib.mkIf cfg.locker.enable {
      # no Install section, it only runs when asked to
      systemd.user.services.mandra-locker = {
        Unit = {
          Description = "mandra lock screen";
          Documentation = "https://github.com/daniqss/mandra";
          PartOf = [cfg.systemd.target];
          After = [cfg.systemd.target];
          # the session stays locked with nothing to unlock it if the locker goes away,
          # so never give up on restarting it
          StartLimitIntervalSec = 0;
          # and a switch leaves a running one alone, the next lock uses the new version
          X-SwitchMethod = "keep-old";
        };

        Service = {
          Type = "simple";
          ExecStart = lib.getExe' cfg.package "mandra-locker";
          Restart = "on-failure";
          RestartSec = 1;
        };
      };
    })
  ]);
}
