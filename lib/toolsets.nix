{ pkgs }:
let
  # Keep the user's installation owners separate: Home Manager programs already
  # install their own packages, while services need the binaries on PATH.
  system = with pkgs; [
    git
    curl
    python3
    unstable.uv
  ];
  programs = { inherit (pkgs) fd gh ripgrep; };
  utilities = with pkgs; [
    jq
    yq-go
  ];
  tasks = with pkgs.unstable; [
    just
    prek
  ];
  review = with pkgs.unstable; [
    difftastic
    gitleaks
  ];
in
{
  inherit
    system
    programs
    utilities
    tasks
    review
    ;
  agentPackages = system ++ builtins.attrValues programs ++ utilities ++ tasks ++ review;
}
