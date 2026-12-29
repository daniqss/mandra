{
  description = "mandra, a Quickshell desktop shell for Hyprland";

  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.zst";
  };

  outputs = {
    self,
    nixpkgs,
  }: let
    eachSystem = f:
      nixpkgs.lib.genAttrs ["x86_64-linux" "aarch64-linux"]
      (system:
        f {
          inherit self;
          pkgs = import nixpkgs {inherit system;};
        });
  in {
    packages = eachSystem (import ./nix/packages);
    devShells = eachSystem (import ./nix/devshells);
    formatter = eachSystem (import ./nix/formatter.nix);
    checks = eachSystem (import ./nix/checks.nix);

    homeManagerModules.default = import ./nix/hm-module.nix self;
    homeModules.default = self.homeManagerModules.default;

    nixosModules.default = import ./nix/nixos-module.nix self;
  };
}
