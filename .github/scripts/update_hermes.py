#!/usr/bin/env python3
"""Update Hermes Agent's release pin and its locally packaged PyPI extras."""

from __future__ import annotations

import argparse
import base64
import hashlib
import json
import os
import re
import subprocess
from datetime import datetime
from pathlib import Path
from typing import Any
from urllib.request import Request, urlopen

ROOT = Path(__file__).resolve().parents[2]
HERMES_MODULE = ROOT / "hosts/_modules/nixos/services/hermes-agent/default.nix"
HERMES_FLAKE = ROOT / "flake.nix"
EXTRA_PACKAGES = {
    "hindsight-client": HERMES_MODULE.with_name("hindsight-client.nix"),
    "aiohttp-retry": HERMES_MODULE.with_name("aiohttp-retry.nix"),
}
VERSION_RE = re.compile(r"^\d+\.\d+\.\d+$")
SHA_RE = re.compile(r"^[0-9a-f]{40}$")
USER_AGENT = "soulwhisper-nix-config-hermes-updater"


def request_json(url: str) -> Any:
    headers = {"Accept": "application/json", "User-Agent": USER_AGENT}
    if url.startswith("https://api.github.com/") and os.environ.get("GH_TOKEN"):
        headers["Authorization"] = f"Bearer {os.environ['GH_TOKEN']}"
    with urlopen(Request(url, headers=headers), timeout=30) as response:
        return json.load(response)


def resolve_tag(tag: str) -> str:
    """Resolve annotated tags to their commit; accept lightweight tags too."""
    for suffix in ("^{}", ""):
        result = subprocess.run(
            [
                "git",
                "ls-remote",
                "https://github.com/NousResearch/hermes-agent",
                f"refs/tags/{tag}{suffix}",
            ],
            check=True,
            capture_output=True,
            text=True,
        )
        if result.stdout.strip():
            sha = result.stdout.split()[0].lower()
            if not SHA_RE.fullmatch(sha):
                raise RuntimeError(f"Unexpected Hermes tag object ID: {sha}")
            return sha
    raise RuntimeError(f"Hermes tag {tag} did not resolve to a commit")


def replace_regex(
    text: str, pattern: str, replacement, *, expected: int, label: str
) -> str:
    updated, count = re.subn(pattern, replacement, text, flags=re.MULTILINE)
    if count != expected:
        raise RuntimeError(f"{label}: expected {expected} replacement(s), got {count}")
    return updated


def current_version(text: str, path: Path) -> str:
    match = re.search(r'^\s*version = "([^"]+)";', text, flags=re.MULTILINE)
    if not match:
        raise RuntimeError(f"Cannot read the current version from {path}")
    return match.group(1)


def hermes_file_updates(
    module: str, flake: str, version: str, sha: str, epoch: int
) -> tuple[str, str]:
    module = replace_regex(
        module,
        r'^(\s*version = ")[^"]+(";)$',
        lambda m: f"{m.group(1)}{version}{m.group(2)}",
        expected=2,
        label="Hermes package/defaultText versions",
    )
    module = replace_regex(
        module,
        r'^(\s*rev = ")[^"]+(";)$',
        lambda m: f"{m.group(1)}{sha}{m.group(2)}",
        expected=1,
        label="Hermes revision",
    )
    module = replace_regex(
        module,
        r"^(\s*lastModified = )\d+(;)$",
        lambda m: f"{m.group(1)}{epoch}{m.group(2)}",
        expected=1,
        label="Hermes lastModified",
    )
    flake = replace_regex(
        flake,
        r"^(\s*# hermes-agent - .*pinned to the upstream )v\d+\.\d+\.\d+( tag\.)$",
        lambda m: f"{m.group(1)}v{version}{m.group(2)}",
        expected=1,
        label="Hermes flake description",
    )
    flake = replace_regex(
        flake,
        r"^(\s*# )v\d+\.\d+\.\d+( tag commit; tarball input keeps CI and local hashes identical\.)$",
        lambda m: f"{m.group(1)}v{version}{m.group(2)}",
        expected=1,
        label="Hermes tag comment",
    )
    flake = replace_regex(
        flake,
        r'^(\s*url = "tarball\+https://github\.com/NousResearch/hermes-agent/archive/)[^/]+(\.tar\.gz";)$',
        lambda m: f"{m.group(1)}{sha}{m.group(2)}",
        expected=1,
        label="Hermes flake URL",
    )
    return module, flake


def extra_file_updates(text: str, version: str, url: str, sri_hash: str) -> str:
    for label, pattern, value in (
        ("version", r'^(\s*version = ")[^"]+(";)$', version),
        ("source URL", r'^(\s*url = ")[^"]+(";)$', url),
        ("source hash", r'^(\s*hash = ")[^"]+(";)$', sri_hash),
    ):
        text = replace_regex(
            text,
            pattern,
            lambda m, value=value: f"{m.group(1)}{value}{m.group(2)}",
            expected=1,
            label=f"extra package {label}",
        )
    return text


def write_if_changed(path: Path, content: str, dry_run: bool) -> bool:
    if path.read_text() == content:
        return False
    if not dry_run:
        path.write_text(content)
    return True


def update_hermes(dry_run: bool) -> tuple[str | None, str, str]:
    release = request_json(
        "https://api.github.com/repos/NousResearch/hermes-agent/releases/latest"
    )
    tag = release["tag_name"]
    if not tag.startswith("v") or not VERSION_RE.fullmatch(tag[1:]):
        raise RuntimeError(f"Unexpected Hermes release tag: {tag}")
    version = tag[1:]
    sha = resolve_tag(tag)
    commit = request_json(
        f"https://api.github.com/repos/NousResearch/hermes-agent/commits/{sha}"
    )
    committed = commit["commit"]["committer"]["date"]
    committed_at = datetime.fromisoformat(committed.replace("Z", "+00:00"))
    epoch = int(committed_at.timestamp())

    module_text = HERMES_MODULE.read_text()
    current = current_version(module_text, HERMES_MODULE)
    module_text, flake_text = hermes_file_updates(
        module_text,
        HERMES_FLAKE.read_text(),
        version,
        sha,
        epoch,
    )
    changed = write_if_changed(HERMES_MODULE, module_text, dry_run)
    changed = write_if_changed(HERMES_FLAKE, flake_text, dry_run) or changed
    if not changed:
        return None, version, sha
    description = (
        f"Hermes Agent: {current} → {version}"
        if current != version
        else f"Hermes Agent: refresh {version} metadata"
    )
    return description, version, sha


def sdist_sha256(url: str) -> str:
    digest = hashlib.sha256()
    with urlopen(
        Request(url, headers={"User-Agent": USER_AGENT}), timeout=60
    ) as response:
        for chunk in iter(lambda: response.read(1024 * 1024), b""):
            digest.update(chunk)
    return "sha256-" + base64.b64encode(digest.digest()).decode("ascii")


def update_extra(package: str, path: Path, dry_run: bool) -> tuple[str | None, str]:
    text = path.read_text()
    current = current_version(text, path)
    metadata = request_json(f"https://pypi.org/pypi/{package}/json")
    latest = metadata["info"]["version"]
    if not VERSION_RE.fullmatch(latest):
        raise RuntimeError(f"Unexpected {package} version: {latest}")
    if current == latest:
        return None, latest

    filename = f"{package.replace('-', '_')}-{latest}.tar.gz"
    candidates = [
        item
        for item in metadata["urls"]
        if item["packagetype"] == "sdist"
        and item["filename"] == filename
        and not item["yanked"]
    ]
    if len(candidates) != 1:
        raise RuntimeError(
            f"Expected one non-yanked sdist for {filename}, got {len(candidates)}"
        )
    url = candidates[0]["url"]
    updated = extra_file_updates(text, latest, url, sdist_sha256(url))
    if write_if_changed(path, updated, dry_run):
        return f"{package}: {current} → {latest}", latest
    return None, latest


def emit_outputs(changed: bool, summary: str, versions: dict[str, str]) -> None:
    output = os.environ.get("GITHUB_OUTPUT")
    if not output:
        return
    with open(output, "a", encoding="utf-8") as handle:
        handle.write(f"changed={str(changed).lower()}\n")
        for name, value in versions.items():
            handle.write(f"{name}={value}\n")
        handle.write(
            f"summary<<HERMES_UPDATE_SUMMARY\n{summary}\nHERMES_UPDATE_SUMMARY\n"
        )


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--dry-run", action="store_true", help="Compute updates without writing files"
    )
    args = parser.parse_args()

    hermes_change, hermes_version, hermes_revision = update_hermes(args.dry_run)
    changes = [hermes_change] if hermes_change else []
    versions = {
        "hermes_version": hermes_version,
        "hermes_revision": hermes_revision,
    }
    for package, path in EXTRA_PACKAGES.items():
        change, latest = update_extra(package, path, args.dry_run)
        if change:
            changes.append(change)
        versions[f"{package.replace('-', '_')}_version"] = latest

    summary = "\n".join(f"- {change}" for change in changes)
    emit_outputs(bool(changes), summary, versions)
    if changes:
        print(summary)
        if args.dry_run:
            print("Dry run: no files written.")
    else:
        print("Hermes Agent and its local extra packages are already current.")


if __name__ == "__main__":
    main()
