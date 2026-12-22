# shell.nix
{ pkgs ? import <nixpkgs> {} }:

pkgs.mkShell {
  packages = with pkgs; [
    nodejs_22
    jq
  ];

  # Runs automatically on startup when you enter nix-shell
  shellHook = ''
    mkdir -p ./logs
    [ -f .env ] && set -a && source .env && set +a

    echo "==================================="
    echo " Dev Shell Ready!"
    echo " Node version: $(node --version)"
    echo "==================================="
  '';
}