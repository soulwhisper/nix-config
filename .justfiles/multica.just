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
