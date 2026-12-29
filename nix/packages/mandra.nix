{
  lib,
  stdenvNoCC,
  symlinkJoin,
  makeWrapper,
  quickshell,
  kdePackages,
  # fonts the shell draws with. icons come from the session's icon theme
  material-symbols,
  material-icons,
  unicode-emoji,
  # programs the shell runs
  bottom,
  cava,
  cliphist,
  getent,
  iproute2,
  libnotify,
  networkmanager,
  pipewire,
  wl-clipboard,
}: let
  fonts = symlinkJoin {
    name = "mandra-fonts";
    paths = [material-symbols material-icons];
  };
  runtimePrograms = [bottom cava cliphist getent iproute2 libnotify networkmanager pipewire wl-clipboard];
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

    # the config lives in share/mandra, the fonts are linked into share
    # so installing the package (e.g. home.packages) makes them visible to the session too
    installPhase = ''
      runHook preInstall

      mkdir -p $out/share/mandra
      cp -r . $out/share/mandra
      ln -s ${fonts}/share/fonts $out/share/fonts

      # one wrapper per entry point, all in the same config dir. every quickshell subcommand
      # works through them (mandra ipc call ..., mandra log, ...).
      # MANDRA_CONFIG is only for the dev shell, which points it at the checkout
      wrapEntry() {
        makeWrapper ${lib.getExe quickshell} "$out/bin/$1" \
          --add-flags '--path "''${MANDRA_CONFIG:-'"$out"'/share/mandra}/'"$2"'"' \
          --set-default QS_EMOJI_DATA ${unicode-emoji}/share/unicode/emoji/emoji-test.txt \
          --suffix XDG_DATA_DIRS : ${fonts}/share \
          --prefix QT_PLUGIN_PATH : ${kdePackages.qtimageformats}/${kdePackages.qtbase.qtPluginPrefix} \
          --suffix PATH : ${lib.makeBinPath runtimePrograms}
      }
      wrapEntry mandra shell.qml
      wrapEntry mandra-locker locker.qml
      wrapEntry mandra-greeter greeter.qml

      runHook postInstall
    '';

    meta = {
      description = "A quickshell desktop shell for hyprland";
      platforms = lib.platforms.linux;
      mainProgram = "mandra";
    };
  }
