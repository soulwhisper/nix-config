# Hermes agent updates

Prefer `.github/workflows/update-hermes.yaml` for routine updates. It updates
the flake input and local Python extras, builds and smoke-tests the package,
and opens a PR for manual merge. It does not deploy.

## Coordinated state

Keep these values on the same upstream revision:

- `flake.nix`: `inputs.hermes-agent.url` uses `archive/<sha>.tar.gz`.
- `hosts/_modules/nixos/services/hermes-agent/default.nix`: the wrapper's
  `version`, `rev`, and `lastModified` display stamp.
- `flake.lock`: regenerate with `nix flake update hermes-agent`; never hand-edit.
- Local `hindsight-client` and `aiohttp-retry` pins: use the dedicated updater
  so the package and smoke checks stay coordinated.

Keep upstream's locked nixpkgs. Its package carries a patchelf patch that does
not apply to the repository's older patchelf; do not force the repository
nixpkgs input into the Hermes package.

## One-off manual path

```bash
tag=$(gh api repos/NousResearch/hermes-agent/releases/latest --jq .tag_name)
sha=$(git ls-remote https://github.com/NousResearch/hermes-agent "refs/tags/$tag^{}" | cut -f1)
epoch=$(date -u -d "$(gh api "repos/NousResearch/hermes-agent/commits/$sha" --jq .commit.committer.date)" +%s)

# Update the URL and wrapper constants with $tag/${tag#v}, $sha, and $epoch.
nix flake update hermes-agent
out=$(nix build --no-link --print-out-paths \
  .#nixosConfigurations.nix-ops.config.modules.services.hermes-agent.package)
"$out/bin/hermes" --version
```

Check that the version output contains the expected release and the first eight
characters of the full upstream revision. Run the workflow's Python import and
version checks for `hindsight_client`, `hindsight_client_api`, and
`aiohttp_retry` when those extras change.

## Authentication secret

Webapp basic auth uses the bundled `dashboard_auth/basic` provider. On
`nix-ops`, `modules.services.hermes-agent.authFile` receives the path for
`sops.secrets."apps/default/auth"` and the gateway reads it through an
`EnvironmentFile`. The declaration's `restartUnits` restarts
`hermes-gateway.service` after activation. Rotate the value with
`sops hosts/nix-ops/secrets.sops.yaml`; plaintext never enters the Nix store.
