from __future__ import annotations

from pathlib import Path

from architecture.findings import Finding
from architecture.packages import Package
from architecture.rules import FEATURES
from architecture.tree import APP, MAC, RESOURCES, SOURCES, entries, files, folders

MANIFEST = "ui/Package.swift"
OWNING_FEATURE = (
    "Move it into the feature that owns it, under ui/Sources/Ody/Features/<Feature>/ for portable code "
    f"or <Feature>/{MAC}/ for Mac code. A new feature gets a folder of its own."
)
MAC_FOLDER = (
    f"Only Features/<Feature>/{MAC}/ builds into Ody. Name the folder {MAC} and keep it directly inside "
    "the feature folder, or SwiftPM compiles its files as portable code."
)
RESOURCE = (
    f"Keep resources in {RESOURCES}/ and declare them on Ody in {MANIFEST}. A portable rule takes the bytes "
    f"from a file in its {MAC}/ folder, as Tabs/{MAC}/TidyTitleRules+Bundled.swift does."
)


def check(root: Path, ui: Package) -> list[Finding]:
    return outside_features(root) + mac_folders(root) + other_files(root) + resources(root, ui)


def outside_features(root: Path) -> list[Finding]:
    stray = [f"{APP}/{name}" for name in entries(root, APP) if f"{APP}/{name}" not in (FEATURES, RESOURCES)]
    stray += [f"{FEATURES}/{name}" for name in entries(root, FEATURES) if (root / FEATURES / name).is_file()]
    return [Finding(path, "is outside every feature folder", OWNING_FEATURE) for path in stray]


def mac_folders(root: Path) -> list[Finding]:
    return [
        Finding(path, f"is not a feature's {MAC}/ folder", MAC_FOLDER)
        for path in folders(root, FEATURES)
        if path.split("/")[-1].lower() == MAC.lower() and path[len(FEATURES) + 1 :].split("/")[1:] != [MAC]
    ]


def other_files(root: Path) -> list[Finding]:
    return [
        Finding(path, "is not a Swift source, so no target builds it", RESOURCE)
        for path in files(root, SOURCES)
        if not path.endswith(".swift") and not path.startswith(f"{RESOURCES}/")
    ]


def resources(root: Path, ui: Package) -> list[Finding]:
    native = ui.target("Ody")
    declared = [f"{APP}/{path}" for path in native.resources] if native else []
    findings = [
        Finding(MANIFEST, f"Ody declares the resource {path}, which is not there", "Remove it or restore the file.")
        for path in declared
        if not (root / path).exists()
    ]
    for name in entries(root, RESOURCES):
        path = f"{RESOURCES}/{name}"
        if not any(path == resource or path.startswith(f"{resource}/") for resource in declared):
            fix = (
                f'Add .copy("Resources/{name}") to Ody\'s resources in {MANIFEST}, or remove the file. '
                "An undeclared file is not copied into the app."
            )
            findings.append(Finding(path, "is not a declared resource", fix))
    return findings
