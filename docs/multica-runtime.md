# Multica runtime

`nix-ops` runs only the Multica execution runtime. The Web/API service and
PostgreSQL database remain on the Synology NAS.

The `multica-daemon.service` system unit starts at boot after the runtime profile
has been bootstrapped. It uses the dedicated `multica` system account, keeps its
state under `/var/lib/multica-runtime`, and opens no inbound firewall ports.
Oh-My-Pi (`omp`), Antigravity (`agy`), and RTK (`rtk`) are provided by the
system-wide Mise installation under `/usr/local/share/mise`. The initial
host-wide concurrency limit is two runs.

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

Before bootstrapping the runtime, install the configured system tools with
`mise install --system` as described in [Mise system tools](mise.md). The daemon
executes their `latest` binaries directly and does not require system shims.

1. Sign in to Multica and create a token under **Settings → API Token**.
2. On `nix-ops`, bootstrap the runtime with the workspace slug:

   ```sh
   just multica bootstrap {workspace}
   ```

   The recipe securely prompts for the token, selects the workspace, verifies the
   profile without reading it, and starts the daemon.

3. Check the daemon and the server-side runtime registration:

   ```sh
   just multica status
   just multica logs -b
   ```

   The Multica **Runtimes** page should show `nix-ops` online with the expected
   OMP and Antigravity runtimes. Create an agent on the appropriate runtime and
   assign a non-destructive test issue.

The unit is enabled but remains skipped while the profile file is absent. After
the one-time bootstrap, it starts automatically on later boots.

## Operations

- Use `just multica start`, `stop`, `restart`, or `status` for service control;
  use `just multica logs -f` to follow logs.
- The runtime PAT renews automatically near expiry. Revocation or a failed
  renewal requires repeating `multica login --token`; then restart the unit.
- Restart `multica-daemon` after upgrading or adding a system Mise harness so
  tool discovery runs again. Add other Nix-managed tools through
  `modules.services.multica-runtime.extraPackages`; do not create a separate
  toolchain in the runtime home.
- Upgrade the CLI through the Nix package and host rebuild. The service uses
  `--no-auto-update`; do not enable a second updater.
- Every run inherits the daemon account's permissions. Use worktree execution,
  scoped repository credentials, and a separate VM for untrusted workloads.
- Verify a task continues after closing the browser, then restart the daemon and
  confirm that the runtime reconnects and recovers unfinished work.
