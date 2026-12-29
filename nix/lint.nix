# runs qmllint over every qml file, failing on any warning.
# quickshell resolves `qs.*` imports through a vfs it builds at runtime, so the same layout is
# recreated here: each directory of src becomes a `qs.<path>` module with a synthesized qmldir
{
  lib,
  runCommand,
  quickshell,
  kdePackages,
}: let
  src = lib.fileset.toSource {
    root = ../src;
    fileset = lib.fileset.difference ../src (lib.fileset.maybeMissing ../src/.qmlls.ini);
  };
  qmlPath = pkg: "${pkg}/lib/qt-6/qml";
  importPaths = map qmlPath [quickshell kdePackages.qtdeclarative kdePackages.qtwayland];
in
  runCommand "mandra-lint" {
    nativeBuildInputs = [kdePackages.qtdeclarative];
    LANG = "C.UTF-8";
  } ''
    vfs=$PWD/vfs
    mkdir -p $vfs
    cp -r ${src} $vfs/qs
    chmod -R u+w $vfs

    find $vfs/qs -type d | while read -r dir; do
      rel=''${dir#$vfs/}
      echo "module ''${rel//\//.}" > $dir/qmldir
      for file in $dir/*.qml; do
        [ -e "$file" ] || continue
        name=$(basename "$file" .qml)
        if grep -q '^pragma Singleton' "$file"; then
          echo "singleton $name 1.0 $name.qml" >> $dir/qmldir
        else
          echo "$name 1.0 $name.qml" >> $dir/qmldir
        fi
      done
    done

    # absolute paths, relative ones make qmllint miss the synthesized qmldirs
    qmllint --max-warnings 0 ${lib.concatMapStringsSep " " (p: "-I ${p}") (["$vfs"] ++ importPaths)} \
      $(find $vfs/qs -name '*.qml' | sort)

    touch $out
  ''
