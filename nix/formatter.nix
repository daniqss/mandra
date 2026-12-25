{pkgs, ...}:
pkgs.treefmt.withConfig {
  runtimeInputs = [pkgs.alejandra pkgs.kdePackages.qtdeclarative];
  settings = {
    tree-root-file = "flake.nix";
    on-unmatched = "debug";

    formatter.nix = {
      command = "alejandra";
      options = ["--quiet"];
      includes = ["*.nix"];
    };

    # picks up src/.qmlformat.ini
    formatter.qml = {
      command = "qmlformat";
      options = ["-i"];
      includes = ["*.qml"];
    };
  };
}
