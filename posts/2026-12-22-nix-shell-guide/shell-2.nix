# shell.nix
{ pkgs ? import <nixpkgs> {} }:

pkgs.mkShell {
  packages = with pkgs; [ kubectl ];

  APP_ENV = "local-dev";
  KUBECONFIG = "${toString ./.}/.kube/config";
}