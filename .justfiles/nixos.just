set lazy
set quiet
set script-interpreter := ['bash', '-euo', 'pipefail']
set shell := ['bash', '-euo', 'pipefail', '-c']

ROOT_DIR := invocation_directory()

[private]
default:
  @just --list {{module_path()}}

[doc('Build nixos configuration, HOST required')]
[script]
build HOST:
  nix-shell -p nixos-rebuild --run "nixos-rebuild build --flake {{ROOT_DIR}}/.#{{HOST}}"

[doc('Switch nixos configuration, HOST required')]
[script]
switch HOST:
  nix-shell -p nixos-rebuild --run "sudo nixos-rebuild switch --flake {{ROOT_DIR}}/.#{{HOST}}"
