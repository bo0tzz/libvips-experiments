#!/usr/bin/env python3
"""add.py <index dir> <index url> <file.crate>...

Adds each crate to a sparse cargo index. A version that is already there with other contents is refused, whatever
its build metadata: lockfiles pin the checksum, and cargo treats 0.1.0+a and 0.1.0+b as the same version.
"""
import hashlib
import json
import sys
import tarfile
import tomllib
from pathlib import Path

CRATES_IO = "https://github.com/rust-lang/crates.io-index"


def index_path(name: str) -> Path:
    if len(name) <= 2:
        return Path(str(len(name)), name)
    if len(name) == 3:
        return Path("3", name[0], name)
    return Path(name[:2], name[2:4], name)


def dependencies(manifest: dict, index_url: str):
    tables = [(None, manifest)] + list(manifest.get("target", {}).items())
    for target, table in tables:
        for kind, key in (("normal", "dependencies"), ("dev", "dev-dependencies"), ("build", "build-dependencies")):
            for name, spec in table.get(key, {}).items():
                spec = {"version": spec} if isinstance(spec, str) else spec
                registry = spec.get("registry-index", CRATES_IO)
                yield {
                    "name": name,
                    "req": spec["version"],
                    "features": spec.get("features", []),
                    "optional": spec.get("optional", False),
                    "default_features": spec.get("default-features", True),
                    "target": target,
                    "kind": kind,
                    "registry": None if registry == index_url else registry,
                    "package": spec.get("package"),
                }


def main() -> None:
    index, index_url, *crates = sys.argv[1:]
    for crate in map(Path, crates):
        with tarfile.open(crate) as archive:
            member = next(m for m in archive.getmembers() if m.name.count("/") == 1 and m.name.endswith("/Cargo.toml"))
            manifest = tomllib.load(archive.extractfile(member))
        package = manifest["package"]
        entry = {
            "name": package["name"],
            "vers": package["version"],
            "deps": list(dependencies(manifest, index_url)),
            "cksum": hashlib.sha256(crate.read_bytes()).hexdigest(),
            "features": manifest.get("features", {}),
            "yanked": False,
            "links": package.get("links"),
            "v": 2,
        }
        path = Path(index) / index_path(package["name"])
        path.parent.mkdir(parents=True, exist_ok=True)
        published = [json.loads(line) for line in path.read_text().splitlines()] if path.exists() else []
        core = entry["vers"].split("+")[0]
        same = [other for other in published if other["vers"].split("+")[0] == core]
        if same and same[0]["cksum"] == entry["cksum"]:
            continue
        if same:
            sys.exit(f"{package['name']} {core} is already published with other contents")
        with path.open("a") as file:
            file.write(json.dumps(entry, separators=(",", ":")) + "\n")
        print(f"{package['name']} {entry['vers']} {entry['cksum'][:16]}")


if __name__ == "__main__":
    main()
