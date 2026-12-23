# flake.nix
{
  description = "C + zlib package and build shell with Nix Flakes";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-24.11";
  };

  outputs = { self, nixpkgs }:
    let
      supportedSystems = [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];
      forAllSystems = fn:
        nixpkgs.lib.genAttrs supportedSystems (system:
          fn nixpkgs.legacyPackages.${system}
        );
    in
    {
      # 1. Production package recipe (`nix build` / `nix run`)
      packages = forAllSystems (pkgs: {
        default = pkgs.stdenv.mkDerivation {
          pname = "zlib-demo";
          version = "0.1.0";
          src = ./.;

          nativeBuildInputs = [ pkgs.pkg-config ];
          buildInputs = [ pkgs.zlib ];

          buildPhase = ''
            runHook preBuild
            $CC main.c -lz -o zlib-demo
            runHook postBuild
          '';

          installPhase = ''
            runHook preInstall
            mkdir -p $out/bin
            cp zlib-demo $out/bin/
            runHook postInstall
          '';
        };
      });

      # 2. Interactive build & dev shell (`nix develop`)
      #    (Optional! If omitted, `nix develop` automatically opens the build shell of `packages.default`!)
      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          inputsFrom = [ self.packages.${pkgs.stdenv.hostPlatform.system}.default ];

          packages = with pkgs; [
            gdb
            clang-tools
          ];

          shellHook = ''
            echo "Flake build shell ready! Run 'gcc main.c -lz -o local-test' or 'runPhase buildPhase'."
          '';
        };
      });
    };
}
