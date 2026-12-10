# Documentation

Operating docs for this repository. Code lives in `hosts/`, `homes/`, and `lib/`;
this directory explains how to operate and reason about it.

| Document | Scope |
|---|---|
| [architecture.md](architecture.md) | Interactive flake architecture diagram and regeneration notes |
| [decisions.md](decisions.md) | Rejected/deprecated components and chosen alternatives |
| [macos-recovery.md](macos-recovery.md) | MacOS post-upgrade recovery |
| [mise.md](mise.md) | System tool installation, upgrades, user overrides, and migration cleanup |
| [multica-runtime.md](multica-runtime.md) | Multica runtime bootstrap, PAT lifecycle, and daemon operations |
| [secrets.md](secrets.md) | SOPS workflow, age-key placement, secret template conventions |
| [services.md](services.md) | Per-service operational notes and the port registry |
| [spec-desktop-support.md](spec-desktop-support.md) | Design spec for NixOS desktop support |
| [terminal.md](terminal.md) | Terminal environment: zellij, Ghostty, fonts, input method |

## Conventions

- One document per concern; new topics get a new file and an index row here.
- Commands assume the repository task runner (`just`) where one exists;
  raw `shell` blocks are copy-paste ready.
- Placeholder syntax in examples is `{placeholder}` unless the tool defines its own.
