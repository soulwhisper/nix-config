"""Keep NixOS system installs separate from the operator's Mise upgrades."""

import json
import os
import subprocess
import sys
import tomllib
from pathlib import Path
from tempfile import TemporaryDirectory

CONFIG = Path(os.getenv("MISE_SYSTEM_CONFIG_DIR", "/etc/mise")) / "config.toml"
DATA = Path(os.getenv("MISE_SYSTEM_DATA_DIR", "/usr/local/share/mise"))
INSTALLS = Path(os.getenv("MISE_SYSTEM_INSTALLS_DIR", DATA / "installs"))
ALIASES = {
    "omp": "github:can1357/oh-my-pi",
    "agy": "antigravity-cli",
    "rtk": "github:rtk-ai/rtk",
}


def system_directories():
    # Ask Mise for the on-disk names rather than guessing from backend IDs.
    listing = subprocess.check_output(
        ["mise", "ls", "--installed", "--json", "--quiet"],
        env={**os.environ, "MISE_OFFLINE": "1"},
    )
    directories = {}
    for tool, versions in json.loads(listing).items():
        for version in versions:
            directory = Path(version["install_path"]).parent
            if directory.parent == INSTALLS:
                directories[tool] = directory
                break
    return directories


def current_version(directory):
    if directory and (directory / "latest").is_dir():
        return (directory / "latest").resolve().name
    return "missing"


def update(tools, names):
    selected = dict.fromkeys(ALIASES.get(name, name) for name in names) or tools
    for tool in selected:
        if tool not in tools:
            sys.exit(f"Unknown system tool: {tool} (see {CONFIG})")
        if tools[tool] != "latest":
            sys.exit(f"{tool} is not configured at latest in {CONFIG}")

    installed = system_directories()
    changed = {}
    failed = False
    results = {}
    for tool in selected:
        directory = installed.get(tool)
        current = current_version(directory)
        try:
            version = subprocess.check_output(
                ["mise", "latest", tool], text=True
            ).strip()
            if not version:
                raise ValueError("no release found")
            if current == version:
                results[tool] = f"Skipped {tool}: already at {version}"
                continue
            if directory and (directory / version).is_dir():
                raise ValueError(
                    f"{version} already installed; check {directory}/latest"
                )

            # Publish only the version we checked, one sudo operation at a time.
            subprocess.run(
                ["mise", "install", "--system", f"{tool}@{version}"], check=True
            )
            changed[tool] = (current, version)
        except (subprocess.CalledProcessError, ValueError) as error:
            failed = True
            results[tool] = f"Failed {tool} (current: {current}): {error}"

    restart = False
    if changed:
        if subprocess.run(["mise", "reshim", "--system"]).returncode:
            failed = True
            print(
                "Failed to refresh shims; retry `mise reshim --system`.",
                file=sys.stderr,
            )
        # Multica follows the system latest links, not the operator's active tools.
        installed_after = system_directories()
        for tool, (old, version) in changed.items():
            if current_version(installed_after.get(tool)) != version:
                failed = True
                results[tool] = f"Failed {tool}: expected system latest at {version}"
                continue
            results[tool] = f"Updated {tool}: {old} -> {version}"
            if tool in (ALIASES["omp"], ALIASES["agy"]):
                restart = True

    for tool in selected:
        print(results[tool])
    if restart:
        print("If Multica is running, run `just multica restart` when idle.")
    return int(failed)


def main():
    with CONFIG.open("rb") as config:
        tools = tomllib.load(config).get("tools", {})
    match sys.argv[1:]:
        case ["bootstrap"]:
            args = ["mise", "up"]
            for tool in tools:
                args.extend(["--exclude", tool])
            os.execvp("mise", args)
        case ["update", *names]:
            if not tools:
                sys.exit(f"No system tools configured in {CONFIG}")
            # A matching user install otherwise satisfies even `install --system`.
            # Keep the operator's shims intact while hiding those installs from Mise.
            with TemporaryDirectory(prefix="mise-system-") as tmp:
                os.environ["MISE_INSTALLS_DIR"] = f"{tmp}/installs"
                os.environ["MISE_SHIMS_DIR"] = f"{tmp}/shims"
                return update(tools, names)
        case _:
            sys.exit("Usage: just multica mise update [TOOLS...]")


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, tomllib.TOMLDecodeError, subprocess.CalledProcessError) as error:
        sys.exit(f"Mise: {error}")
