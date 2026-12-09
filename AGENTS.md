# AGENTS.md

## Scope and discovery

This file applies to the entire flakes-based NixOS, nix-darwin, and
home-manager repository. Read `docs/README.md`, `flake.nix`, and the matching
host/module sources before acting. Use `just --list` and `.justfiles/` for the
current recipes; do not rely on remembered hosts, options, or package names.

Read [nix-system](.omp/skills/nix-system/SKILL.md) for system builds,
activation, secrets, Hermes updates, and filename-encoding work. Its
`references/` directory owns the long operational procedures.

## Repository map

| Path | Role |
| --- | --- |
| `flake.nix` | Inputs, package overlays, host configurations, local packages, and aggregate `ciSystems` outputs. |
| `lib/mkSystem.nix` | Canonical NixOS/Darwin builders and integrated home-manager composition. |
| `hosts/_modules/common/` | OS-independent system defaults. |
| `hosts/_modules/nixos/`, `hosts/_modules/darwin/` | Shared OS-specific modules. |
| `hosts/<hostname>/` | Host-specific imports and overrides. Builders compose common → OS-shared → host-specific modules. |
| `homes/_modules/` | Shared home-manager modules. |
| `homes/soulwhisper/` | Integrated user configuration, secrets, and per-host home modules under `hosts/`. |
| `pkgs/` | Local packages and nvfetcher configuration. |
| `bootstrap/` | Initial OS installation path, distinct from the development-oriented `just bootstrap` recipe. |
| `docs/` | Operational documentation; `docs/README.md` is its index. |
| `.github/` | Build, dependency-update, and package-update automation. |
| `.omp/skills/` | Repository-specific agent skills. |

## Change conventions

1. Evaluation is read-only. For a change, first state scope, effect, risk,
   verification, and rollback; after explicit approval, implement on a focused
   branch and open a PR. The human reviews and merges it.
2. Put shared behavior in the appropriate `_modules` tree and host-specific
   overrides in `hosts/<hostname>/` or `homes/soulwhisper/hosts/`. Reuse
   existing `modules.*` options and the `pkgs.unstable` overlay.
3. Do not hand-edit `flake.lock` or nvfetcher-generated sources. Use the
   relevant flake input or `pkgs/nvfetcher.toml` workflow.
4. Keep comments about current invariants and module trade-offs, not historical
   narratives. Match nearby Nix formatting and module structure.
5. Add one document per concern and index it in `docs/README.md`. Update
   `docs/services.md` for port changes and `docs/decisions.md` for rejected or
   replaced approaches.
6. For structural changes, update `docs/_assets/architecture.json`; generated
   PNG/HTML diagrams are outputs, not source.
7. Use UTF-8, LF, two-space indentation, final newlines, and `{placeholder}` in
   documentation unless a tool defines another syntax.

## Build and activation

```shell
just nixos build {HOST}
just nixos switch {HOST}

just darwin init {HOST}
just darwin build {HOST}
just darwin switch {HOST}
```

- Darwin `build` includes `nvd diff /run/current-system result`. NixOS has no
  automatic diff recipe; review the built closure separately before switching.
- Activation requires a successful build, reviewed diff, stated generation
  rollback, and explicit confirmation. Verify the original service or user
  path afterward; exit status alone is not proof.
- NixOS currently has no init, remote-deployment, rollback, or dry-run recipe.
  Surface that gap instead of silently improvising a host operation.
- home-manager is integrated into system builds; there is no standalone
  home-manager switch workflow.
- `just cleanup` deletes generations and collects garbage. Run it only with
  specific authorization.

## Secrets

- `.sops.yaml` and the host/home modules own SOPS and age rules. Edit encrypted
  files with `sops <file>`; never leave repository files decrypted in place.
- Never print or copy decrypted values into logs, diffs, Nix expressions, or
  documentation. Diffs of encrypted files may contain ciphertext only.
- Pass `config.sops.secrets.<name>.path` to consumers. Never use
  `builtins.readFile` or another interpolation that places a secret in the Nix
  store.
- Distinguish system-level from home-manager SOPS contexts and use their actual
  `path` values rather than assuming one runtime directory.
- Activate every consuming host through its `just ... switch` recipe after an
  authorized rotation, and restart services that cache the value.

## Validation

Use the narrowest checks covering the changed inputs:

- **Documentation or skill files only:** run `prek run --files <changed-files>`
  and check frontmatter, relative links, final newlines, and code fences. Do not
  build or activate a host.
- **Nix/configuration changes:** run `just lint` and build each affected host
  with its `just ... build` recipe. Use `nix build .#{PACKAGE}` for a local
  package when that is the affected surface.
- **Hermes updates:** follow the dedicated update workflow's package build,
  version/revision checks, and Python import checks.
- **PRs:** inspect checks for the exact head. The Nix build matrix is
  path-filtered; skipped or unrun checks are not successful builds.

`just lint` is the canonical full-repository lint command. Never use
`just ... switch` or `just cleanup` as validation.

## Project skill layout

Keep `.omp/skills/nix-system/SKILL.md` short and retrieval-focused. Put detailed
procedures in its own `references/`, link them relatively, and keep any future
scripts or assets inside the same skill directory. No skill registry or
manifest currently exists.
