---
name: nix-system
description: >
  Use whenever work involves NixOS or nix-darwin hosts, home-manager, flakes,
  rebuilding or switching systems, generations, SOPS/age secrets, or
  Chinese/GBK filename issues. Trigger on "rebuild", "switch", "update the
  flake", "add a module", "add an env var/secret", "GBK/Chinese filename",
  "重建", "切换系统", "更新 flake", "添加模块", "密钥", "GBK 文件名", or a
  configured hostname.
---

# Nix system operations (nix-config)

Flake managing NixOS, nix-darwin, and integrated home-manager. A wrong `switch`
can disrupt the operator's machine; build and review before activation.

## Discover and compose

```bash
ls hosts/ homes/
cat flake.nix
just --list
```

Host-specific configuration lives in `hosts/<hostname>/`; shared modules live in
`hosts/_modules/` and `homes/_modules/`. `lib/mkSystem.nix` composes common,
OS-shared, host-specific, and integrated home-manager modules. Discover actual
hosts and options instead of hardcoding them from memory.

## Build and switch

Use the owning recipes in `.justfiles/nixos.just` and `.justfiles/darwin.just`:

- `just nixos build|switch {HOST}`
- `just darwin init|build|switch {HOST}`
- `just lint` for the full prek suite

Darwin build includes an `nvd` closure diff. NixOS build does not; inspect the
closure separately before activation.

Before any switch, build, review the diff, state the generation rollback, and
obtain explicit confirmation. After activation, verify the original service or
user-facing path. home-manager is integrated; do not invent a standalone
home-manager switch workflow.

## Current tooling boundaries

- NixOS has only local `build` and `switch` recipes. There is no NixOS `init`,
  remote deployment, rollback, or dry-run recipe.
- If one of those operations is needed, name the gap and propose a recipe change
  instead of silently running an ad-hoc host mutation.
- `just cleanup` deletes generations and collects garbage; it requires specific
  authorization.

## Safety routing

- Keep secrets SOPS-encrypted and never print plaintext. Pass secret paths to
  consumers; never interpolate secret contents into the Nix store.
- Filename diagnosis is read-only. In-place UTF-8 normalization is required for
  an authorized GBK/GB18030 filename task, but detection alone does not approve
  renames.
- Evaluation is read-only. Other system changes follow proposal, approval,
  focused branch, build, and PR; the human merges.

## References

| Task | Reference |
| --- | --- |
| Update Hermes, its flake input, display stamp, and Python extras | [Hermes agent](references/hermes-agent.md) |
| Diagnose or authorized normalization of GBK/GB18030 filenames | [Filename encoding](references/filename-encoding.md) |
| Add, consume, rotate, and verify sops-nix secrets | [Secrets](references/secrets.md) |
