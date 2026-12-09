# Multica runtime

`nix-ops` runs only the Multica execution runtime. The Web/API service and
PostgreSQL database remain on the Synology NAS.

The `multica-daemon.service` system unit starts at boot after the runtime profile
has been bootstrapped. It uses the dedicated `multica` system account, keeps its
state under `/var/lib/multica-runtime`, and opens no inbound firewall ports.
Oh-My-Pi (`omp`) and Antigravity (`agy`) are available to the daemon by default.
The initial host-wide concurrency limit is two runs.

The default API endpoint is `http://nas.homelab.internal:8080`; override
`modules.services.multica-runtime.serverUrl` if the server is behind an HTTPS
proxy. Use a URL reachable from `nix-ops`, never the NAS loopback address.

## Bootstrap

1. Sign in to Multica and create a token under **Settings → API Token**.
2. On `nix-ops`, run the token login as the runtime account. The CLI prompts for
   the token without putting it in shell arguments or history:

   ```sh
   sudo -u multica -H env MULTICA_SERVER_URL=http://nas.homelab.internal:8080 \
     multica --profile nix-ops login --token
   ```

3. Select the workspace that owns this runtime:

   ```sh
   sudo -u multica -H env MULTICA_SERVER_URL=http://nas.homelab.internal:8080 \
     multica --profile nix-ops workspace switch {workspace}
   ```

4. Confirm the profile exists without reading its contents, then start the unit:

   ```sh
   sudo test -f /var/lib/multica-runtime/.multica/profiles/nix-ops/config.json
   systemctl start multica-daemon
   ```

5. Check the daemon and the server-side runtime registration:

   ```sh
   systemctl status multica-daemon
   journalctl -u multica-daemon -b
   sudo -u multica -H env MULTICA_SERVER_URL=http://nas.homelab.internal:8080 \
     multica --profile nix-ops daemon status
   ```

   The Multica **Runtimes** page should show `nix-ops` online with the expected
   OMP and Antigravity runtimes. Create an agent on the appropriate runtime and
   assign a non-destructive test issue.

The unit is enabled but remains skipped while the profile file is absent. After
the one-time bootstrap, it starts automatically on later boots.

## Operations

- The runtime PAT renews automatically near expiry. Revocation or a failed
  renewal requires repeating `multica login --token`; then restart the unit.
- Restart `multica-daemon` after adding another harness so tool discovery runs
  again.
- Upgrade the CLI through the Nix package and host rebuild. The service uses
  `--no-auto-update`; do not enable a second updater.
- Every run inherits the daemon account's permissions. Use worktree execution,
  scoped repository credentials, and a separate VM for untrusted workloads.
- Verify a task continues after closing the browser, then restart the daemon and
  confirm that the runtime reconnects and recovers unfinished work.
