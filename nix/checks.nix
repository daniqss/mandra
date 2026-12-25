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
}
