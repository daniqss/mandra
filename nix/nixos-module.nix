# nixos module, `self` is the mandra flake. what the locker and the greeter need from the system,
# the shell itself is set up by the home manager module
self: {
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (lib) mkOption types;

  cfg = config.programs.mandra;
  shared = import ./options.nix self {inherit lib pkgs;};

  hyprland = cfg.greeter.hyprland.package;

  systemd-cat = "${lib.getExe' config.systemd.package "systemd-cat"} --identifier=mandra-greeter";

  session = pkgs.writeShellScript "mandra-greeter-session" ''
    # in the store, so the greeter user never needs to read anyone's home
    export MANDRA_SETTINGS=${shared.settingsFile cfg.greeter.settings}

    # a greeter that breaks is tried again in the same hyprland. exiting instead would make greetd
    # start over each time and take the vt back from whoever is on another one fixing it.
    # systemd-cat because hyprland drops the output of what it starts, see `journalctl -t mandra-greeter`
    until ${systemd-cat} ${lib.getExe' cfg.package "mandra-greeter"}; do
      sleep 1
      # hyprland is gone and greetd is already bringing up another session
      ${lib.getExe' hyprland "hyprctl"} version >/dev/null || exit 1
    done

    # greetd starts the user's session once this one ends
    ${lib.getExe' hyprland "hyprctl"} dispatch 'hl.dsp.exit()'
  '';

  hyprlandConfig = pkgs.writeText "mandra-greeter-hyprland.lua" ''
    hl.config({
      animations = { enabled = false },
      xwayland = { enabled = false },
      misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        force_default_wallpaper = 0,
        -- a login screen has nobody to warn
        disable_xdg_env_checks = true,
        disable_hyprland_guiutils_check = true,
        disable_watchdog_warning = true,
        disable_scale_notification = true,
        enable_anr_dialog = false,
      },
      ecosystem = {
        no_update_news = true,
        no_donation_nag = true,
      },
    })

    -- monitors without a rule of their own
    hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

    hl.on("hyprland.start", function()
      hl.exec_cmd("${session}")
    end)

    -- programs.mandra.greeter.hyprland.extraConfig
    ${cfg.greeter.hyprland.extraConfig}
  '';

  # with a broken config hyprland falls back to emergency binds that open a terminal, which
  # nobody should get before logging in. so a mistake in extraConfig fails the build instead
  checkedConfig = pkgs.runCommand "mandra-greeter-hyprland-checked.lua" {} ''
    export HOME=$PWD XDG_RUNTIME_DIR=$PWD
    if ! ${lib.getExe hyprland} --verify-config --config ${hyprlandConfig} >log 2>&1; then
      cat log
      exit 1
    fi
    cp ${hyprlandConfig} $out
  '';

  # hyprland directly and not through start-hyprland: after a crash that one restarts it in safe
  # mode, a default config with binds to run programs and no greeter. here greetd restarts it.
  # - its output goes to the journal, it would show on the vt between the greeter and the session
  # - without the systemd target, the services of a desktop session don't start for the greeter
  greeterCommand = lib.concatStringsSep " " [
    "${pkgs.coreutils}/bin/env HYPRLAND_NO_SD_TARGET=1"
    systemd-cat
    "${lib.getExe hyprland} --config ${checkedConfig}"
  ];
in {
  options.programs.mandra = {
    inherit (shared) package;

    locker.enable = mkOption {
      type = types.bool;
      default = false;
      description = ''
        PAM service `mandra-locker`, which the lock screen checks passwords with. the locker
        itself is `programs.mandra.locker.enable` of the home manager module
      '';
    };

    greeter = {
      enable = mkOption {
        type = types.bool;
        default = false;
        description = ''
          login screen, run by greetd in its own minimal hyprland.

          it runs as the `greeter` user, which only sees the fonts installed system wide. the package
          brings the icons, but the text font (`fonts.mono`) has to be in `fonts.packages`
        '';
      };

      settings = shared.mkSettings ''
        settings of the login screen, same as `programs.mandra.settings` of the home manager module,
        whose value can be passed here as is to make both look the same. unset keys keep the shell's
        defaults.

        the `greeter` user can't read files in a home, so give `wallpaper` and `colorsFile` as nix
        paths, which end up in the store, and not as strings like "~/x.png"
      '';

      hyprland = {
        package = mkOption {
          type = types.package;
          default = config.programs.hyprland.package;
          defaultText = lib.literalExpression "config.programs.hyprland.package";
          description = "hyprland the login screen runs in, a version with lua configs";
        };

        extraConfig = mkOption {
          type = types.lines;
          default = "";
          example = ''
            hl.monitor({ output = "DP-1", mode = "2560x1440@144", position = "0x0", scale = 1 })
            hl.config({ input = { kb_layout = "es" } })
          '';
          description = ''
            lua added to the hyprland config of the login screen, for monitors and the keyboard
            layout. it's checked at build time
          '';
        };
      };
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.locker.enable {
      security.pam.services.mandra-locker = {};
    })

    (lib.mkIf cfg.greeter.enable {
      services.greetd = {
        enable = true;
        settings.default_session.command = greeterCommand;
      };

      # for the caches of quickshell and mesa, and the last user to log in. only the greeter
      # gets to read it, homes are 0700
      users.users.greeter = {
        home = "/var/lib/mandra-greeter";
        createHome = true;
      };
    })
  ];
}
