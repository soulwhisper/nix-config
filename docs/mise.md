# Mise system tools

NixOS enables `modules.mise` in `hosts/_modules/nixos/default.nix`. The module
writes `/etc/mise/config.toml` and prepares the root-owned
`/usr/local/share/mise` directory. Activation never downloads tools.

`modules.mise.systemTools` controls the tools selected at `latest`. Its default
set is:

- `antigravity-cli`
- `github:can1357/oh-my-pi`
- `github:rtk-ai/rtk`

On NixOS, `just bootstrap` excludes system tools from `mise up` and does not
auto-install them during `mise x`. Install them first so RTK and OMP are
available. Darwin continues to use `mise up` for the user configuration.
On both platforms, `programs.mise.mutableSettings` allows separate user-level
tools and test versions.

`soulwhisper` intentionally tracks `age` and `prek` at `latest` in Mise to
test newer releases and prepare migrations. Nix still provides `age` for SOPS
and a shared `prek` for the user and agents. Use `type -a age prek` to check
which versions your shell selects.

## DSH Web

Web runs `mise` with its own home and XDG directories. It does not mount
the host's Mise installs or activate shims at startup. In a workspace, review
the project's configuration before `mise trust`, then run `mise install` and
`mise exec -- {command}`. Changed project configuration needs fresh approval.
`mise exec` does not auto-install missing tools. These commands select tools
for the child process, not the pinned Node.js and pnpm that start DSH.

## Install system tools

Apply the NixOS configuration first, then run as your normal user:

```sh
just multica mise update
```

The recipe reads `[tools]` from `/etc/mise/config.toml`. It resolves each
latest release and runs `mise install --system '{tool}@{version}'` separately
for each missing version to avoid concurrent sudo prompts. A matching copy in
your home does not count as a system install. The recipe leaves user installs
and shims alone, refreshes system shims once after changes (even on partial
success), and verifies the system `latest` links.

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

Run `just multica mise update` again for all system tools, or select tools by
command name (`omp`, `agy`, `rtk`) or exact key from `[tools]`:

```sh
just multica mise update omp
just multica mise update agy github:rtk-ai/rtk
```

Unknown names stop the run before any installation. Repeated names and aliases
are processed once, and tools already at the latest system version are skipped.
A failed update does not stop the remaining tools, but the recipe exits nonzero.
If refreshing shims failed, retry `mise reshim --system`.

The recipe never restarts services. On a running Multica host, use
`just multica restart` when idle after upgrading a harness so Multica repeats
version and model discovery. The daemon's `--no-auto-update` applies to the
Multica CLI, not to these separately managed tools.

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
