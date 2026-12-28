#!/usr/bin/env python3
from __future__ import annotations

import os
import shutil
import sys
from pathlib import Path

from architecture import edges, layout, manifest_lists, membership
from architecture.findings import GUIDE, Finding, ordered
from architecture.graph import Graph
from architecture.packages import Package, load

ROOT = Path(__file__).resolve().parents[1]
PACKAGES = ("ui", "odk")


def main() -> int:
    if not shutil.which("swift"):
        print("architecture: swift is not on PATH. Install Xcode or a Swift 6 toolchain.", file=sys.stderr)
        return 2
    packages = load(ROOT, PACKAGES)
    findings = [unreadable(package) for package in packages.values() if package.failure]
    if packages["ui"].evaluated:
        findings += layout.check(ROOT, packages["ui"]) + manifest_lists.check(ROOT, packages["ui"])
    if not any(package.failure for package in packages.values()):
        findings += membership.check(ROOT, packages, {finding.path for finding in findings})
        findings += edges.check(ROOT, Graph(packages))
    return report(ordered(findings), packages)


def unreadable(package: Package) -> Finding:
    if not package.evaluated:
        return Finding(package.manifest, "SwiftPM cannot evaluate the manifest", package.failure)
    problem = "SwiftPM cannot give every source file to one target"
    pending = "Dependencies and imports are checked once the placement findings are fixed."
    return Finding(package.manifest, problem, f"{package.failure}\n{pending}")


def report(findings: list[Finding], packages: dict[str, Package]) -> int:
    targets = sum(len(package.targets) for package in packages.values())
    files = sum(len(target.sources) for package in packages.values() for target in package.targets)
    if not findings:
        print(f"architecture: {targets} targets and {files} Swift files checked, no violation")
        return 0
    for finding in findings:
        print(finding.text(), end="\n\n")
        if os.environ.get("GITHUB_ACTIONS") == "true":
            print(finding.annotation())
    print(f"architecture: {len(findings)} violation{'s' if len(findings) > 1 else ''}. {GUIDE} explains each rule.")
    return 1


if __name__ == "__main__":
    sys.exit(main())
