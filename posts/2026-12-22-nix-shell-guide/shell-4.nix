# shell.nix
{ pkgs ? import <nixpkgs> {} }:

let
  # Script 1: "check-cluster" command
  checkCluster = pkgs.writeShellScriptBin "check-cluster" ''
    echo "Checking Kubernetes nodes and non-running pods..."
    kubectl get nodes
    kubectl get pods -A --field-selector=status.phase!=Running
  '';

  # Script 2: "fmt-json" command (accepts file argument $1)
  formatJson = pkgs.writeShellScriptBin "fmt-json" ''
    jq . "$1"
  '';
in
pkgs.mkShell {
  packages = with pkgs; [
    kubectl
    jq
    checkCluster   # <- Makes `check-cluster` available in terminal
    formatJson     # <- Makes `fmt-json` available in terminal
  ];
}