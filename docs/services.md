# Services

Operational notes per service, followed by the port registry.
Module sources live in `hosts/_modules/nixos/services/`.

## General

- All `pip3`-installed Python tooling is replaced by `pkgs.unstable.uv`.
- On `nix-ops`, DSH Web, Multica tasks and `soulwhisper` share `git`, `gh`,
  `curl`, `jq`, `yq` (Go), `rg`, `fd`, `python3`, `uv`, `just` and `prek`,
  plus `difft` (Difftastic) and `gitleaks` for review. This shares commands,
  not credentials, shell aliases or access to the host Nix daemon.
  The user's [Mise version of `prek`](mise.md) does not change the service PATHs.

## SmartX agent

- `modules.services."smartx-agent"` replaces `qemu-guest-agent` on SmartX VMs;
  `services.qemuGuest` must stay disabled (the module asserts this).
- The SMTX VMTools ISO must be mounted at `/mnt/iso`. The warmup step extracts
  the Linux payload into `/var/lib/smartx-agent` and exposes it at `/opt/svt`,
  which is where HCI reads `VERSION` and checks the agent process.
- HCI uploads and executes `guest_utils.1.0.0.sh` /
  `guest_get_static_data.1.0.0.sh` as `/bin/bash -c ...`. NixOS only provides
  `/bin/sh`; without a `/bin/bash` symlink every probe fails with ENOENT and
  HCI cannot collect the VM address. The module creates that symlink via
  tmpfiles. Its probes also expect the usual `ip`, `ifconfig`, `ps`, `lsblk`
  commands, which the unit PATH now provides.
- `ip-manager` links against libnm and expects NetworkManager. This host uses
  systemd-networkd, so platform-driven network changes may not work. The
  qemu-ga interface report still carries the addresses, but their config
  method is reported as `unknown`.

## EasyTier

- Servers run via systemd with a sops-provided config file; clients use the GUI.
- Client connect string: `-p tcp://{domain}:11010`.
- Port-forward: Firewall → NAT → Port Forward, Interface = WAN,
  Protocol = TCP/UDP, Destination = WAN net, Port = 11010,
  Redirect target = {Server}, Redirect port = 11010.
- Chosen over Tailscale for latency (Tailscale relay exceeded 2000 ms in tests).

## Netbox

- Add group `netbox` to the caddy user and disable `ProtectHome` in caddy.
- Run `netbox-manage migrate` after enabling/disabling plugins and after upgrades.
- Create the admin account with `netbox-manage createsuperuser`.

## Authelia

`modules.services.authelia` runs a loopback-only HTTP Basic verifier. It and
Caddy can run separately; neither starts or waits for the other. An empty
`domains` list denies all requests. There is no public Authelia site or shared
login cookie. See [Secrets & SOPS](secrets.md#authelia) for password rotation
and the SQLite recovery key.

## DSH Web and Tavern

`modules.services.dsh` requires both Caddy and Authelia to be enabled explicitly.
Point `dsh.noirprime.com` and `tavern.noirprime.com` at `nix-ops` in private
DNS. Caddy checks Cloudflare DNS-01 challenges through public resolvers so
the private zone does not hide the validation records.
HTTP redirects to HTTPS with the original path and query. Sign in as `admin`
with the host's `apps/default/auth` password. Caddy replaces client identity
headers with the verified user and strips the password before proxying HTTP
or WebSocket requests. An Authelia outage blocks both sites, not Caddy's
other routes or the separate health endpoint.

Only expose the proxy. Both backends bind to loopback but trust all proxy
addresses for debugging. **Any caller able to reach either backend can assert
`X-Dsh-User: admin` without a password.** This includes local agents and tools.
Do not forward the backend ports or treat the two sites as separate tenants.

`dsh-web.service` and `dsh-tavern.service` run native packages pinned to
[distribution releases](https://github.com/soulwhisper/dsh-containers/releases).
Web includes Market, editable skills, Mnemon, Caveman and RTK OSS. Tavern
manages its plugin set and offers corresponding source to signed-in users at
`/distribution/source.tar.gz`.

Web also includes [Mise for project tools](mise.md#dsh-web). Add other
Nix-managed commands through `modules.services.dsh.web.extraPackages`.
Neither the extra packages nor Web's Mise settings apply to Tavern.

Both services use the locked, non-login `dsh` account (UID/GID `2000:2000`).
Each has its own filesystem root, processes and temporary files. The host
account can access both state trees, `/var/lib/dsh/web` and `/var/lib/dsh/tavern`.
Their `data`, `workspace`, `cache`, `logs` and `backups` directories appear at
the matching top-level paths inside each service. Use **Add workspace** to
register `/workspace` for agents to create, edit and execute files. Keep
`/data/home` for settings and credentials.

Before an upgrade, stop the affected service and snapshot `data` and
`workspace` together. A NixOS generation rollback does not roll back state.
After a migration, restore the matching snapshot before starting older code.

## Proxy stacks

- `mosdns + sing-box`: best general-purpose stack, especially SOCKS5.
- `mihomo`: best for Kubernetes image pulling; SOCKS5 underperforms there.
- `dae`: unstable, breaks connections — rejected.

## Port registry

Fixed allocations should not change; ranges group services by function.

### Fixed

| Port | Service |
|---|---|
| 80, 443 | caddy |
| 64646 | caddy health |
| 53 | adguard |
| 514 | vector |
| 2022 | sftpgo (SSH) |
| 1080 | http proxy |
| 5432 | postgres |
| 8123 | home-assistant |
| 11010 | easytier |
| 51820 | wireguard |
| 60000–65000 | avahi |

### DNS stack

| Port | Service |
|---|---|
| 53 | adguard |

### Storage (9000–9099)

| Port | Service |
|---|---|
| 9000, 9001 | minio / garage / versitygw |
| 9003, 9004 | forgejo |
| 9091 | authelia (loopback) |

### Exporters (9100–9199)

| Port | Service |
|---|---|
| 9100 | prometheus (node) |
| 9101 | node-exporter |
| 9102 | zfs-exporter |
| 9103 | nut-exporter |
| 9104 | smartctl-exporter |
| 9105 | zrepl-exporter |

### System UIs (9200–9299)

| Port | Service |
|---|---|
| 9200 | adguard-ui |
| 9201 | proxy-ui |
| 9202 | sftpgo-ui |
| 9203 | meshcentral |
| 9204 | scrutiny-ui |

### Kubernetes infrastructure (9300–9499)

| Port | Service |
|---|---|
| 9300 | talos-api |
| 9400 | multica |

### Application development (9700–9799)

### Applications (9800–9999)

| Port | Service |
|---|---|
| 9801 | unifi-server |
| 9802 | netbox |
| 9803 | DSH Web (loopback) |
| 9804 | DSH Tavern (loopback) |
