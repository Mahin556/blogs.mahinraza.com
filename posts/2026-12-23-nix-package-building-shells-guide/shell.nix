# shell.nix
{ pkgs ? import <nixpkgs> {} }:

let
  myPackage = import ./default.nix { inherit pkgs; };
in
pkgs.mkShell {
  # Automatically inherits nativeBuildInputs + buildInputs from default.nix!
  inputsFrom = [ myPackage ];

  # Extra tools ONLY for interactive local development
  packages = with pkgs; [
    gdb
    clang-tools
  ];

  shellHook = ''
    echo "Build shell ready for ${myPackage.pname}-${myPackage.version}!"
  '';
}
