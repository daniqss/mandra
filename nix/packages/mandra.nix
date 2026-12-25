{
  lib,
  stdenvNoCC,
  symlinkJoin,
  makeWrapper,
  quickshell,
  kdePackages,
  # icons and fonts the shell draws with
  adwaita-icon-theme,
  morewaita-icon-theme,
  material-symbols,
  material-icons,
  unicode-emoji,
  # programs the shell runs
  bottom,
  cava,
  cliphist,
  iproute2,
  libnotify,
  networkmanager,
  pipewire,
  wl-clipboard,
}: let
  assets = symlinkJoin {
    name = "mandra-assets";
    paths = [adwaita-icon-theme morewaita-icon-theme material-symbols material-icons];
  };
  runtimePrograms = [bottom cava cliphist iproute2 libnotify networkmanager pipewire wl-clipboard];
in
  stdenvNoCC.mkDerivation {
    pname = "mandra";
    version = "0.1.0";

    src = lib.fileset.toSource {
      root = ../../src;
      fileset = lib.fileset.difference ../../src (lib.fileset.maybeMissing ../../src/.qmlls.ini);
    };

    nativeBuildInputs = [makeWrapper];

    dontConfigure = true;
    dontBuild = true;

    # the config lives in share/mandra, icon themes and fonts are linked into share
    # so installing the package (e.g. home.packages) makes them visible to the session too
    installPhase = ''
      runHook preInstall

      mkdir -p $out/share/mandra
      cp -r . $out/share/mandra
      ln -s ${assets}/share/icons $out/share/icons
      ln -s ${assets}/share/fonts $out/share/fonts

      # every quickshell subcommand works through it (mandra ipc call ..., mandra log, ...).
      # MANDRA_CONFIG is only for the dev shell, which points it at the checkout
      makeWrapper ${lib.getExe quickshell} $out/bin/mandra \
        --add-flags '--path "''${MANDRA_CONFIG:-'"$out"'/share/mandra}"' \
        --set-default QS_EMOJI_DATA ${unicode-emoji}/share/unicode/emoji/emoji-test.txt \
        --suffix XDG_DATA_DIRS : ${assets}/share \
        --prefix QT_PLUGIN_PATH : ${kdePackages.qtimageformats}/${kdePackages.qtbase.qtPluginPrefix} \
        --suffix PATH : ${lib.makeBinPath runtimePrograms}

      runHook postInstall
    '';

    meta = {
      description = "A quickshell desktop shell for hyprland";
      platforms = lib.platforms.linux;
      mainProgram = "mandra";
    };
  }
