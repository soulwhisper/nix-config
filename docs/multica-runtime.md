# Multica runtime

`nix-ops` runs only the Multica execution runtime. The Web/API service and
PostgreSQL database remain on the Synology NAS.

The `multica-daemon.service` system unit starts at boot after the runtime profile
has been bootstrapped. It uses the dedicated `multica` system account, keeps its
state under `/var/lib/multica-runtime`, and opens no inbound firewall ports.
Oh-My-Pi (`omp`), Antigravity (`agy`), and RTK (`rtk`) are provided by the
system-wide Mise installation under `/usr/local/share/mise`. The initial
host-wide concurrency limit is two runs.

Both harnesses inherit the [shared development and review commands](services.md#general)
from the daemon. The daemon uses the three system Mise installs directly;
it does not put `mise` or its shims on the task PATH. OMP shell built-ins
are not a substitute for executables that project scripts need.

The default API endpoint is `http://nas.homelab.internal:9400`; override
`modules.services.multica-runtime.serverUrl` if the server is behind an HTTPS
proxy. Use a URL reachable from `nix-ops`, never the NAS loopback address.

The CLI profile defaults to `nix-ops`; change
`modules.services.multica-runtime.profile` when another persistent identity is
required. The just recipes accept matching `MULTICA_SERVER_URL` and
`MULTICA_PROFILE` environment overrides.

The runtime account uses a `nologin` shell, while the bootstrap commands execute
through `sudo` without starting a login shell. Systemd hides other users' home
directories. GitHub and Forgejo access is HTTPS-only: the runtime receives no
OpenSSH client, personal SSH keys, or SSH agent.

## Bootstrap

Before bootstrapping the runtime, run `just multica mise update` as your normal
user to install the [Mise system tools](mise.md). The daemon executes their
`latest` binaries directly and does not require system shims.

### 1. Create the Multica account and workspace

Open `http://nas.homelab.internal:9401` in a browser and register with an email
address. When SMTP is not configured, the verification code is printed in the
backend container log rather than emailed. Complete sign-in and create the
workspace before creating a token under **Settings → API Token**.

For SMTP delivery, enable authenticated SMTP for the sender and permit
account/password authentication inside TLS. Multica tries `AUTH PLAIN` first
and falls back to `AUTH LOGIN` only when the server reports that PLAIN is
unsupported. `SMTP_USERNAME` must be authorized to send as `SMTP_FROM_EMAIL`;
use a provider-issued client authorization code instead of the account password
when required. OAuth2-only providers, including Outlook.com, are not suitable
SMTP senders. This does not prevent using an Outlook address as the Multica
login recipient. An SMTP `535` response means rejected credentials or missing
account or send-as permission, not a TLS compatibility problem.

### 2. Configure each harness as the runtime user

Run the interactive harness setup on `nix-ops`:

```sh
just multica harness
```

The recipe defaults to OMP and then Antigravity. Complete each tool's own
provider login and model setup. It executes through `sudo` without a login
shell, changes to `/var/lib/multica-runtime`, and does not read the operator's
repository or HOME configuration. Configure one tool explicitly, or bootstrap a
future harness by command name:

```sh
just multica harness omp
just multica harness agy
just multica harness <command>
```

OMP stores its independent configuration under
`/var/lib/multica-runtime/.omp/agent`; Antigravity uses
`/var/lib/multica-runtime/.config/antigravity`. Do not copy the operator's
`agent.db`, OAuth databases, session history, device identities, or complete
HOME directories. Provider credentials belong to the runtime account and must
be configured separately.

### 3. Verify model discovery

```sh
just multica models
```

Both catalogs must be non-empty. An empty catalog means authentication or
provider setup is incomplete; fix that before creating agents or Mika. Multica
must also report the models on its **Runtimes** page.

### 4. Connect the runtime

On `nix-ops`, bootstrap the runtime with the workspace slug:

```sh
just multica bootstrap {workspace}
```

The recipe securely prompts for the token, selects the workspace, verifies the
profile without reading it, and starts the daemon. The unit is enabled but
remains skipped while the profile file is absent; after this one-time bootstrap,
it starts automatically on later boots.

### 5. Verify the complete path

```sh
just multica status
just multica logs -b
```

The Multica **Runtimes** page should show `nix-ops` online with non-empty OMP and
Antigravity model catalogs. Create an agent on the appropriate runtime and assign
a non-destructive test issue.

## Add a harness later

1. Add its Mise backend to `modules.mise.systemTools`, switch the host, then run
   `just multica mise update {tool}` with its configured backend name.
2. Add its direct `latest` binary directory to the daemon PATH in
   `hosts/_modules/nixos/services/multica-runtime/default.nix`, and set the
   corresponding `MULTICA_<PREFIX>_PATH` when Multica supports one. Do not make
   the daemon resolve tools through project Mise configuration.
3. Run `just multica harness <command>` to configure that harness as the
   `multica` user.
4. Restart `multica-daemon` and confirm the new runtime and its models appear in
   Multica.

## Authenticate GitHub CLI

Run `just multica github login` and provide a fine-grained GitHub personal
access token when GitHub CLI prompts for it. The recipe prints this requirement
and passes all arguments to `gh auth` unchanged as the `multica` user. Use
`just multica github status` to inspect the current authentication state. It
does not set Git identities or other defaults.

Limit the token to the required repositories and permissions. The authentication
covers GitHub only; configure Forgejo HTTPS credentials separately. GitHub App
integration is not used because its OAuth callback and public webhook
requirements do not fit this LAN-only instance.

## Operations

- Use `just multica start`, `stop`, `restart`, or `status` for service control;
  use `just multica logs -f` to follow logs.
- The runtime PAT renews automatically near expiry. Revocation or a failed
  renewal requires repeating `multica login --token`; then restart the unit.
- Run `just multica mise update` for all system tools or, for example,
  `just multica mise update omp agy` for both harnesses. The recipe does not
  restart the daemon. After a harness changes, run `just multica restart` when
  idle, then check `just multica status` and `just multica models`.
- Add other Nix-managed tools through `modules.services.multica-runtime.extraPackages`;
  do not create a separate toolchain in the runtime home.
- Upgrade the CLI through the Nix package and host rebuild. The service uses
  `--no-auto-update`; do not enable a second updater.
- Every run inherits the daemon account's permissions. Use worktree execution,
  scoped repository credentials, and a separate VM for untrusted workloads.
- Verify a task continues after closing the browser, then restart the daemon and
  confirm that the runtime reconnects and recovers unfinished work.
