"""Keep native dependency files and static CI references aligned with versions.yml."""

import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
HEADER = "# Generated from versions.yml by make sync-versions.\n"


def replace_values(path, updates):
    """Replace only the value following each unique line prefix."""
    content = (ROOT / path).read_text(encoding="utf-8")
    for prefix, value in updates.items():
        key = re.escape(prefix).replace(r"\ ", r"[ \t]+")
        pattern = rf"^([ \t]*{key}).+?(?=[ \t]+#|$)"
        content, count = re.subn(pattern, lambda m: m[1] + value, content, flags=re.M)
        if count != 1:
            sys.exit(f"{path}: expected one line starting with {prefix!r}")
    return content


def expected_files(versions):
    files = {}
    files["requirements.txt"] = HEADER + "".join(
        f"{name}=={version}\n" for name, version in versions["packages"].items()
    )
    files["ansible/requirements.yml"] = "---\n" + HEADER + "collections:\n" + "".join(
        f"  - name: {name}\n    version: {version}\n"
        for name, version in versions["collections"].items()
    )

    # GitHub needs the runner and action references before the setup steps run.
    workflow = ".github/workflows/ci.yml"
    refs = {"runs-on: ": versions["runners"]["controller"]}
    refs.update({f"- uses: {name}@": ref for name, ref in versions["actions"].items()})
    files[workflow] = replace_values(workflow, refs)

    packer = versions["packer"]
    plugins = "infrastructure/packer/versions.pkr.hcl"
    files[plugins] = replace_values(plugins, {
        "required_version = ": f'">= {packer["version"]}, < {packer["upper_bound"]}"',
        "version = ": f'"= {packer["proxmox"]}"',
    })

    debian = versions["debian"]["version"]
    iso = f"https://cdimage.debian.org/cdimage/archive/{debian}/amd64/iso-cd/debian-{debian}-amd64-netinst.iso"
    example = "infrastructure/packer/proxmox.pkrvars.hcl.example"
    files[example] = replace_values(example, {
        "iso_url = ": f'"{iso}"',
        "iso_sha512 = ": f'"{versions["debian"]["sha512"]}"',
    })
    compose = "applications/demo/compose.yml"
    files[compose] = replace_values(compose, {"image: nginx:": versions["images"]["nginx"]})
    return files


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=["check", "sync"])
    args = parser.parse_args()
    # JSON-compatible YAML keeps the bootstrap step free of third-party packages.
    manifest = (ROOT / "versions.yml").read_text(encoding="utf-8")
    versions = json.loads(manifest.removeprefix("---\n"))
    stale = []
    for name, expected in expected_files(versions).items():
        path = ROOT / name
        if path.exists() and path.read_text(encoding="utf-8") == expected:
            continue
        if args.command == "sync":
            path.write_text(expected, encoding="utf-8", newline="\n")
            print(f"Updated {name}")
        else:
            stale.append(name)
    if stale:
        sys.exit(f"Versions differ in {', '.join(stale)}. Run make sync-versions.")
    if args.command == "check":
        print(f'python={versions["python"]}')
        print(f'packer={versions["packer"]["version"]}')


if __name__ == "__main__":
    main()
