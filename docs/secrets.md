# Secrets & SOPS

Secrets are encrypted with [sops-nix](https://github.com/Mic92/sops-nix) using age.
Encrypted files match `*.sops.yaml`; `.sops.yaml` at the repository root defines
creation rules and key paths.

## Workflow

```shell
# point sops at the age key (adjust path, see "Key placement")
export SOPS_AGE_KEY_FILE=keys.txt

# decrypt in place
sops --verbose -i -d secrets.sops.yaml

# encrypt in place
sops --verbose -i -e secrets.sops.yaml
```

## Key placement

age private keys are imported manually per machine:

| State | Path |
|---|---|
| macOS before migration | `/Users/<username>/Library/Application Support/sops/age/keys.txt` |
| macOS after migration | `/Users/<username>/.config/age/nix.key` |

## Conventions

- Scalar values contain no spaces and no quotes.
- Multi-line values are env files or tool config fragments; the consuming
  module reads them via `config.sops.secrets."<path>".path`.
- Placeholder syntax below: `{placeholder}`.

Full example covering all known keys:

```yaml
alerting:
  pushover:
    auth: |
      PUSHOVER_TOKEN={pushover-application-token}
      PUSHOVER_KEY={pushover-user-key}
apps:
  default:
    auth: { default-password }
  hermes:
    env: |
      HERMES_DASHBOARD_SESSION_TOEKN={hermes-session-token}
networking:
  cloudflare:
    auth: |
      CLOUDFLARE_EMAIL={cf-email}
      CLOUDFLARE_DNS_API_TOKEN={cf-dns-api-token} # permission: CF-API:ZONE:DNS:EDIT
  easytier:
    auth: |
      [[peer]]
      uri={easytier-peer}
      peer_public_key={easytier-peer-pubkey}
      [network_identity]
      network_name={easytier-network-name}
      network_secret={easytier-network-secret}
      [secure_mode]
      enabled=true
      local_private_key={easytier-local-prikey}
      local_public_key={easytier-local-pubkey}
storage:
  versitygw:
    auth: |
      ROOT_ACCESS_KEY={root_user}
      ROOT_SECRET_KEY={root_pass}
users:
  soulwhisper:
    password: { hashed-password }
```
