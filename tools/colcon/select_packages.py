#!/usr/bin/env python3
"""Select workspace packages by name and expand their workspace dependencies.

Prints one ``name:path`` line per selected package, sorted by name.

A query selects every package whose name contains it. Without queries, every
package is selected. Packages inside a directory marked with COLCON_IGNORE,
AMENT_IGNORE or CATKIN_IGNORE are left out.

The image build searches two directories, src/ and the sources imported from
deps.repos, so that a device gets only the dependencies its packages need.

Only package.xml files are read, so this also works on a source tree that has
been stripped down to its manifests (see docker/Dockerfile).
"""

from __future__ import annotations

import argparse
import os
import sys
from xml.etree import ElementTree

IGNORE_MARKERS = ("COLCON_IGNORE", "AMENT_IGNORE", "CATKIN_IGNORE")
DEPENDENCY_TAGS = (
    "depend",
    "buildtool_depend",
    "build_depend",
    "build_export_depend",
    "exec_depend",
    "test_depend",
)


def find_packages(src_dir: str) -> dict[str, tuple[str, set[str]]]:
    """Map package name to (path, names of everything it depends on)."""
    packages: dict[str, tuple[str, set[str]]] = {}
    if not os.path.isdir(src_dir):
        return packages
    for root, dirs, files in os.walk(src_dir):
        if any(marker in files for marker in IGNORE_MARKERS):
            dirs.clear()
            continue
        dirs[:] = sorted(d for d in dirs if not d.startswith("."))
        if "package.xml" not in files:
            continue
        # A package does not contain other packages.
        dirs.clear()
        try:
            manifest = ElementTree.parse(os.path.join(root, "package.xml")).getroot()
        except ElementTree.ParseError as error:
            sys.exit(f"error: {os.path.join(root, 'package.xml')}: {error}")
        name = (manifest.findtext("name") or "").strip()
        if not name:
            sys.exit(f"error: {os.path.join(root, 'package.xml')} has no <name>")
        depends = {
            (element.text or "").strip()
            for tag in DEPENDENCY_TAGS
            for element in manifest.findall(tag)
        }
        packages[name] = (root, depends)
    return packages


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("queries", nargs="*", help="package name substrings")
    parser.add_argument(
        "--src",
        action="append",
        help="source directory (default: src). Repeat to search several; a "
        "package found in more than one is taken from the first",
    )
    parser.add_argument(
        "--no-deps",
        action="store_true",
        help="do not add the workspace packages the selection depends on",
    )
    parser.add_argument(
        "--strict",
        action="store_true",
        help="fail when a query matches no package",
    )
    args = parser.parse_args()

    sources = args.src or ["src"]
    packages: dict[str, tuple[str, set[str]]] = {}
    for source in sources:
        for name, package in find_packages(source).items():
            packages.setdefault(name, package)
    queries = [query.lower() for query in args.queries]

    selected: set[str] = set()
    unmatched: list[str] = []
    if not queries:
        selected = set(packages)
    for query in queries:
        matches = {name for name in packages if query in name.lower()}
        if not matches:
            unmatched.append(query)
        selected |= matches

    if unmatched:
        message = f"no package in {', '.join(sources)} matches: {' '.join(unmatched)}"
        if args.strict:
            sys.exit(f"error: {message}")
        print(f"warning: {message}", file=sys.stderr)

    if not args.no_deps:
        pending = set(selected)
        while pending:
            name = pending.pop()
            for dependency in packages[name][1]:
                if dependency in packages and dependency not in selected:
                    selected.add(dependency)
                    pending.add(dependency)

    for name in sorted(selected):
        print(f"{name}:{packages[name][0]}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
