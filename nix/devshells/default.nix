# runs mandra from the checkout for hot reload, with qmlls, nixd and treefmt for the editor.
# the service comes back on exit.
{
  self,
  pkgs,
  ...
}: let
  inherit (pkgs.stdenv.hostPlatform) system;
in {
  default = pkgs.mkShell {
    packages = [
      self.packages.${system}.mandra
      pkgs.kdePackages.qtdeclarative
      self.formatter.${system}
      pkgs.nixd
    ];

    shellHook = ''
      src="$(git rev-parse --show-toplevel)/src"
      # quickshell only writes the qmlls config when this file exists
      [ -e "$src/.qmlls.ini" ] || touch "$src/.qmlls.ini"

      # running from the checkout, mandra ipc and friends follow it too
      export MANDRA_CONFIG="$src"

      if systemctl --user --quiet is-active mandra 2>/dev/null; then
        systemctl --user stop mandra
        trap 'systemctl --user start mandra' EXIT
      fi

      echo "run mandra to start the shell from the checkout🐉🐉"
    '';
  };
}
