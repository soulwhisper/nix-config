set lazy
set quiet
set script-interpreter := ['bash', '-euo', 'pipefail']
set shell := ['bash', '-euo', 'pipefail', '-c']

SERVER_URL := env_var_or_default("MULTICA_SERVER_URL", "http://nas.homelab.internal:9400")
PROFILE := env_var_or_default("MULTICA_PROFILE", "nix-ops")
UNIT := "multica-daemon"

[private]
default:
    @just --list {{module_path()}}

[doc('Install or update system tools: just multica mise update [omp agy rtk]')]
[arg('ACTION', pattern='update')]
[positional-arguments]
mise ACTION *TOOLS:
    python3 ../scripts/mise_tools.py "$@"

[doc('Bootstrap the nix-ops runtime with a PAT and workspace')]
[script]
bootstrap WORKSPACE:
    sudo -u multica -H env MULTICA_SERVER_URL="{{ SERVER_URL }}" \
      multica --profile "{{ PROFILE }}" login --token
    sudo -u multica -H env MULTICA_SERVER_URL="{{ SERVER_URL }}" \
      multica --profile "{{ PROFILE }}" workspace switch "{{ WORKSPACE }}"
    sudo test -f /var/lib/multica-runtime/.multica/profiles/{{ PROFILE }}/config.json
    sudo systemctl start "{{ UNIT }}"

[doc('Interactively configure harnesses as multica; defaults to omp and agy')]
[script]
harness *TOOLS:
    tools=({{ if TOOLS == "" { "omp agy" } else { TOOLS } }})
    daemon_path=$(systemctl show "{{ UNIT }}" --property Environment --value | tr ' ' '\n' | sed -n 's/^PATH=//p')
    path="/usr/local/share/mise/shims:${daemon_path:-/run/current-system/sw/bin:/usr/local/bin:/usr/bin:/bin}"
    for tool in "${tools[@]}"; do
      printf '\n==> Bootstrap %s as multica\n' "$tool"
      sudo -u multica -H env PATH="$path" sh -c 'cd "$HOME" && exec "$1"' _ "$tool"
    done

[doc('Run gh auth as multica; requires a fine-grained PAT')]
[script]
github *ARGS:
    daemon_path=$(systemctl show "{{ UNIT }}" --property Environment --value | tr ' ' '\n' | sed -n 's/^PATH=//p')
    path="/usr/local/share/mise/shims:${daemon_path:-/run/current-system/sw/bin:/usr/local/bin:/usr/bin:/bin}"
    printf 'GitHub authentication requires a fine-grained personal access token.\n'
    sudo -u multica -H env PATH="$path" gh auth {{ ARGS }}

[doc('Show OMP and Antigravity model catalogs as multica')]
[script]
models:
    daemon_path=$(systemctl show "{{ UNIT }}" --property Environment --value | tr ' ' '\n' | sed -n 's/^PATH=//p')
    path="/usr/local/share/mise/shims:${daemon_path:-/run/current-system/sw/bin:/usr/local/bin:/usr/bin:/bin}"
    status=0
    for tool in omp agy; do
      printf '\n==> %s models\n' "$tool"
      if ! sudo -u multica -H env PATH="$path" sh -c 'cd "$HOME" && exec "$1" models' _ "$tool"; then
        status=1
      fi
    done
    exit "$status"

[doc('Start the Multica runtime daemon')]
[script]
start:
    sudo systemctl start "{{ UNIT }}"

[doc('Stop the Multica runtime daemon')]
[script]
stop:
    sudo systemctl stop "{{ UNIT }}"

[doc('Restart the Multica runtime daemon')]
[script]
restart:
    sudo systemctl restart "{{ UNIT }}"

[doc('Show systemd and Multica runtime status')]
[script]
status:
    systemctl status "{{ UNIT }}" --no-pager
    sudo -u multica -H env MULTICA_SERVER_URL="{{ SERVER_URL }}" \
      multica --profile "{{ PROFILE }}" daemon status

[doc('Show Multica daemon logs; extra args go to journalctl')]
[script]
logs *ARGS:
    journalctl -u "{{ UNIT }}" {{ ARGS }}
