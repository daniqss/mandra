{
  self,
  pkgs,
  ...
}: let
  inherit (pkgs.stdenv.hostPlatform) system;
in {
  inherit (self.packages.${system}) mandra;

  # every nix and qml file has to parse and already be formatted
  formatting = self.formatter.${system}.check self;

  # and lint clean, see src/.qmllint.ini
  lint = pkgs.callPackage ./lint.nix {};
}
