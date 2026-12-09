"""Static package check for Quiet Horizon.

Reads the ignore list from .pkgmeta and the files listed in the TOC, then
prints what the packager would ship and fails if a TOC-listed file is
missing or would be left out of the package. Standard library only.

Usage (from the repository root or anywhere):
    py scripts/check_package.py
"""
from __future__ import annotations

import fnmatch
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
# Never part of a package, whatever .pkgmeta says.
ALWAYS_SKIPPED = {".git", ".release"}


def read_pkgmeta(path: Path) -> tuple[str | None, list[str]]:
    """Minimal reader for the keys used here: package-as and ignore."""
    package_as = None
    ignores: list[str] = []
    in_ignore = False
    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.split("#", 1)[0].rstrip()
        if not line.strip():
            continue
        if not raw.startswith((" ", "\t", "-")):
            in_ignore = False
            key, _, value = line.partition(":")
            key, value = key.strip(), value.strip()
            if key == "package-as":
                package_as = value.strip("'\"")
            elif key == "ignore":
                in_ignore = True
            continue
        item = line.strip()
        if in_ignore and item.startswith("-"):
            ignores.append(item[1:].strip().strip("'\"").rstrip("/"))
    return package_as, ignores


def read_toc(path: Path) -> tuple[dict[str, str], list[str]]:
    meta: dict[str, str] = {}
    files: list[str] = []
    for raw in path.read_text(encoding="utf-8-sig").splitlines():
        line = raw.strip()
        if not line:
            continue
        m = re.match(r"^##\s*([^:]+):\s*(.*)$", line)
        if m:
            meta[m.group(1).strip()] = m.group(2).strip()
        elif not line.startswith("#"):
            files.append(line.replace("\\", "/"))
    return meta, files


def ignored(rel: str, patterns: list[str]) -> bool:
    parts = rel.split("/")
    for pattern in patterns:
        # A pattern matches the path itself or any parent directory of it.
        for i in range(1, len(parts) + 1):
            if fnmatch.fnmatchcase("/".join(parts[:i]), pattern):
                return True
    return False


def candidate_files() -> list[str]:
    """Tracked plus untracked-but-not-ignored files, as the packager sees a checkout."""
    try:
        out = subprocess.run(
            ["git", "ls-files", "--cached", "--others", "--exclude-standard"],
            cwd=ROOT, capture_output=True, text=True, check=True,
        ).stdout
        files = [f for f in out.splitlines() if f and (ROOT / f).is_file()]
    except (OSError, subprocess.CalledProcessError):
        files = [p.relative_to(ROOT).as_posix() for p in ROOT.rglob("*") if p.is_file()]
    return sorted(f for f in files if f.split("/", 1)[0] not in ALWAYS_SKIPPED)


def main() -> int:
    pkgmeta = ROOT / ".pkgmeta"
    if not pkgmeta.is_file():
        print("FAIL .pkgmeta not found")
        return 1
    package_as, patterns = read_pkgmeta(pkgmeta)
    tocs = sorted(ROOT.glob("*.toc"))
    if not tocs:
        print("FAIL no .toc file at the repository root")
        return 1

    errors: list[str] = []
    print(f"package-as: {package_as}")
    print(f"ignore: {', '.join(patterns) or '(none)'}")
    for toc in tocs:
        stem = toc.stem.split("_", 1)[0]
        if package_as and stem != package_as:
            errors.append(f"{toc.name} does not match package-as {package_as}")

    shipped = [f for f in candidate_files() if not ignored(f, patterns)]
    print(f"\nWould ship ({len(shipped)} files) under {package_as or ROOT.name}/:")
    for f in shipped:
        print(f"  {f}")

    for toc in tocs:
        meta, files = read_toc(toc)
        print(f"\n{toc.name}: Interface {meta.get('Interface', '?')}, Version {meta.get('Version', '?')}, {len(files)} files")
        if ignored(toc.name, patterns):
            errors.append(f"{toc.name} is ignored by .pkgmeta")
        for f in files:
            if not (ROOT / f).is_file():
                errors.append(f"{toc.name} lists {f}, which does not exist")
            elif f not in shipped:
                errors.append(f"{toc.name} lists {f}, which .pkgmeta leaves out")
        listed = set(files)
        unlisted = [f for f in shipped if f.endswith(".lua") and f not in listed]
        for f in unlisted:
            print(f"  note: {f} ships but is not listed in {toc.name}")

    if errors:
        print()
        for e in errors:
            print(f"FAIL {e}")
        return 1
    print("\nOK every TOC-listed file exists and ships")
    return 0


if __name__ == "__main__":
    sys.exit(main())
