# flake.nix
{
  description = "Stable tools + bleeding-edge CLI from unstable";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-24.11";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";
  };

  outputs = { self, nixpkgs, nixpkgs-unstable }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      unstablePkgs = nixpkgs-unstable.legacyPackages.${system};
    in
    {
      devShells.${system}.default = pkgs.mkShell {
        packages = [
          pkgs.nodejs_22          # From stable nixos-24.11
          pkgs.kubectl            # From stable nixos-24.11
          unstablePkgs.lazygit    # Latest release from nixos-unstable!
        ];
      };
    };
}
