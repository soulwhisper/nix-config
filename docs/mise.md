# Mise system tools

NixOS enables `modules.mise` in `hosts/_modules/nixos/default.nix`. The module
writes `/etc/mise/config.toml` and prepares the root-owned
`/usr/local/share/mise` directory. Activation never downloads tools.

`modules.mise.systemTools` controls the tools selected at `latest`. Its default
set is:

- `antigravity-cli`
- `github:can1357/oh-my-pi`
- `github:rtk-ai/rtk`

On NixOS, Home Manager leaves these tools to the system installation. Darwin
keeps them in the user configuration. On both platforms,
`programs.mise.mutableSettings` allows separate user-level tools and test
versions.

## Install system tools

Apply the NixOS configuration first, then run each installation separately as
the normal user. Separate invocations avoid concurrent sudo publish steps.

```sh
mise install --system 'github:can1357/oh-my-pi@latest'
mise install --system 'antigravity-cli@latest'
mise install --system 'github:rtk-ai/rtk@latest'
mise reshim --system
```

Mise downloads and verifies each tool as the user, then invokes sudo to publish
it under `/usr/local/share/mise`. Do not run the whole installer with `sudo`;
that can leave root-owned files in the user's home.

System shims support Mise-aware shells and scripts. The Multica daemon instead
uses the versioned installations' `latest` binary paths directly, so project
configuration cannot select a different harness version.

Verify the resolved paths and versions:

```sh
mise which omp
mise which agy
mise which rtk

/usr/local/share/mise/shims/omp --version
/usr/local/share/mise/shims/agy --version
/usr/local/share/mise/shims/rtk --version
```

For Multica-specific harness authentication and model verification, use
`just multica harness` and `just multica models`; see
[Multica runtime bootstrap](multica-runtime.md#bootstrap).

## Upgrade system tools

Refresh individual tools with the same `mise install --system` commands, or use
`mise upgrade` after reviewing the selected versions. Mise keeps system installs
in the system directory.

Restart `multica-daemon` after upgrading a harness so Multica repeats version
and model discovery. The daemon's `--no-auto-update` applies to the Multica CLI,
not to these separately managed tools.

## Test a user-level version

Keep `MISE_DATA_DIR`, cache, and state at their per-user defaults. A project or
global override installs into the user's home without modifying the system
copy:

```sh
mise use 'github:can1357/oh-my-pi@19.4.9'
# Or, for the interactive user globally:
mise use --global 'github:can1357/oh-my-pi@19.4.9'
```

Remove the override after testing to return to the system version. Do not place
user test tools in `/usr/local/share/mise`.

## Clean up migrated user copies

First confirm that the system paths and versions work. Do not use
`mise uninstall` for this cleanup: once the system copies are active, it can
select `/usr/local/share/mise` instead of the old user copies.

Check for leftovers under the user's own directories:

```sh
for path in \
  "$HOME/.local/share/mise/installs/github-can1357-oh-my-pi" \
  "$HOME/.local/share/mise/installs/antigravity-cli" \
  "$HOME/.local/share/mise/installs/github-rtk-ai-rtk" \
  "$HOME/.local/share/mise/downloads/github-can1357-oh-my-pi" \
  "$HOME/.local/share/mise/downloads/antigravity-cli" \
  "$HOME/.local/share/mise/downloads/github-rtk-ai-rtk"
do
  [ ! -e "$path" ] || printf '%s\n' "$path"
done
```

If any remain, stop all Mise installers and remove only those exact user paths.
`rm -rI` asks for confirmation before recursively removing each directory:

```sh
rm -rI -- \
  "$HOME/.local/share/mise/installs/github-can1357-oh-my-pi" \
  "$HOME/.local/share/mise/installs/antigravity-cli" \
  "$HOME/.local/share/mise/installs/github-rtk-ai-rtk" \
  "$HOME/.local/share/mise/downloads/github-can1357-oh-my-pi" \
  "$HOME/.local/share/mise/downloads/antigravity-cli" \
  "$HOME/.local/share/mise/downloads/github-rtk-ai-rtk"

rm -f -- \
  "$HOME/.local/share/mise/shims/omp" \
  "$HOME/.local/share/mise/shims/agy" \
  "$HOME/.local/share/mise/shims/antigravity" \
  "$HOME/.local/share/mise/shims/rtk"
mise reshim
```

Never substitute `/usr/local/share/mise` into these cleanup commands, and do not
delete the entire Mise data, cache, or system installation directory.

NixOS generation rollback does not remove or restore system Mise tools. Keep a
previous system version installed until the new one passes verification.
