set lazy
set quiet
set script-interpreter := ['bash', '-euo', 'pipefail']
set shell := ['bash', '-euo', 'pipefail', '-c']

SERVER_URL := env_var_or_default("MULTICA_SERVER_URL", "http://nas.homelab.internal:9400")
PROFILE := env_var_or_default("MULTICA_PROFILE", "nix-ops")
UNIT := "multica-daemon"

[private]
default:
    @just --list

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

[doc('Authenticate GitHub CLI as multica with a fine-grained PAT')]
[script]
gh-auth:
    daemon_path=$(systemctl show "{{ UNIT }}" --property Environment --value | tr ' ' '\n' | sed -n 's/^PATH=//p')
    path="/usr/local/share/mise/shims:${daemon_path:-/run/current-system/sw/bin:/usr/local/bin:/usr/bin:/bin}"
    read -rsp 'GitHub fine-grained personal access token: ' token </dev/tty
    printf '\n'
    if [[ -z "$token" ]]; then
      printf 'Token is required\n' >&2
      exit 1
    fi
    printf '%s\n' "$token" | sudo -u multica -H env PATH="$path" GH_PROMPT_DISABLED=1 \
      gh auth login --hostname github.com --git-protocol https --with-token
    sudo -u multica -H env PATH="$path" gh auth status --hostname github.com

[doc('Bootstrap GitHub CLI, Git credentials, and identity as multica')]
[script]
gh-bootstrap: gh-auth
    daemon_path=$(systemctl show "{{ UNIT }}" --property Environment --value | tr ' ' '\n' | sed -n 's/^PATH=//p')
    path="/usr/local/share/mise/shims:${daemon_path:-/run/current-system/sw/bin:/usr/local/bin:/usr/bin:/bin}"
    sudo -u multica -H env PATH="$path" gh auth setup-git --hostname github.com
    name=$(sudo -u multica -H env PATH="$path" gh api user --jq 'if .name == null or .name == "" then .login else .name end')
    email=$(sudo -u multica -H env PATH="$path" gh api user --jq '(.id | tostring) + "+" + .login + "@users.noreply.github.com"')
    sudo -u multica -H env PATH="$path" git config --global user.name "$name"
    sudo -u multica -H env PATH="$path" git config --global user.email "$email"
    sudo -u multica -H env PATH="$path" git config --global --get-regexp '^(user\.|credential\.)'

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
