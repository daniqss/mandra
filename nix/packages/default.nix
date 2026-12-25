{pkgs, ...}: rec {
  mandra = pkgs.callPackage ./mandra.nix {};
  default = mandra;
}
