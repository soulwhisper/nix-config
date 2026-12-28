# Services

Operational notes per service, followed by the port registry.
Module sources live in `hosts/_modules/nixos/services/`.

## General

- All `pip3`-installed Python tooling is replaced by `pkgs.unstable.uv`.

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

## Caddy

Port 80 only returns a 301 redirect to the same host, path and query over
HTTPS. The HTTP detection endpoint is separate: `http://{host}:64646/health`.
Cloudflare DNS-01 issues certificates; address records are managed separately.

## DSH Web and Tavern

On `nix-ops`, Caddy serves `https://dsh.noirprime.com` and
`https://tavern.noirprime.com` on TCP 443. Point internal DNS at the host.
Sign in to either site as `admin` with the host's `apps/default/auth`
password. Caddy receives a runtime bcrypt hash, removes `Authorization` and
replaces `X-Dsh-User` on every request and WebSocket upgrade.

Web publishes `9803:3080` and Tavern publishes `9804:3080`. Keep both host
ports closed in the firewall. The backends trust all proxy addresses for
local debugging. Any process that can reach a backend can assert the `admin`
identity without the Caddy password.

Both rootless containers run as `dsh` (UID/GID `2000:2000`), a locked account
with no home directory, shell login or SSH access. Web mounts the contents of
`/var/lib/dsh/web` and Tavern mounts the contents of `/var/lib/dsh/tavern`.
Keep only the managed directories under each mount root. The containers see
separate files, but the shared host account can access both trees.

Use **Add workspace** to register `/workspace` in each instance. Agents and
their subprocesses can create, edit and run project files there. Keep
`/data/home` for user settings and credentials, not project files.

Before upgrading, stop the instance and snapshot its `data` and `workspace`
directories together. `cache`, `logs` and `backups` are not a recovery set.
Use the tested image digest; do not enable auto-update. To downgrade after a
storage migration, restore matching data and image together. A system
generation rollback alone does not revert application state.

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
| 64646 | caddy detection endpoint |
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
| 9803 | DSH Web (Caddy upstream and local debugging) |
| 9804 | DSH Tavern (Caddy upstream and local debugging) |
