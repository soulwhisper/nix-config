set lazy
set quiet
set script-interpreter := ['bash', '-euo', 'pipefail']
set shell := ['bash', '-euo', 'pipefail', '-c']

ROOT_DIR := invocation_directory()

[private]
default:
  @just --list {{module_path()}}

[doc('Initialize nix-darwin configuration, HOST required')]
[script]
init HOST:
  sudo --preserve-env=http_proxy,https_proxy,no_proxy nix --extra-experimental-features 'nix-command flakes' run github:nix-darwin/nix-darwin/nix-darwin-26.11#darwin-rebuild -- switch --flake "{{ROOT_DIR}}/#{{HOST}}"

[doc('Build nix-darwin configuration, HOST required')]
[script]
build HOST:
  sudo darwin-rebuild build --flake "{{ROOT_DIR}}/#{{HOST}}"
  sudo nvd diff /run/current-system result

[doc('Switch nix-darwin configuration, HOST required')]
[script]
switch HOST:
  sudo --preserve-env=http_proxy,https_proxy,no_proxy darwin-rebuild switch --flake "{{ROOT_DIR}}/#{{HOST}}"
