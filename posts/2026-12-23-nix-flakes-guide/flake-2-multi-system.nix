# flake.nix (Works on Linux x86/ARM + macOS Intel/Apple Silicon)
{
  description = "Cross-platform team dev environment";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-24.11";
  };

  outputs = { self, nixpkgs }:
    let
      supportedSystems = [
        "x86_64-linux"    # 64-bit Intel/AMD Linux (and WSL2)
        "aarch64-linux"   # 64-bit ARM Linux
        "x86_64-darwin"   # Intel macOS
        "aarch64-darwin"  # Apple Silicon macOS (M1/M2/M3/M4)
      ];

      forAllSystems = fn:
        nixpkgs.lib.genAttrs supportedSystems (system:
          fn nixpkgs.legacyPackages.${system}
        );
    in
    {
      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages = with pkgs; [
            nodejs_22
            python3
            jq
            kubectl
          ];

          shellHook = ''
            echo "Dev shell ready! Node $(node --version)"
          '';
        };
      });
    };
}
