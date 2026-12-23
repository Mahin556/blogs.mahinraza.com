# default.nix
{ pkgs ? import <nixpkgs> {} }:

pkgs.stdenv.mkDerivation {
  pname = "zlib-demo";
  version = "0.1.0";

  src = ./.;

  # Build-time tools (stdenv already includes gcc and make automatically!)
  nativeBuildInputs = [
    pkgs.pkg-config
  ];

  # Linked C libraries & headers
  buildInputs = [
    pkgs.zlib
  ];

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
}
