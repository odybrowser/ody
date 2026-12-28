from __future__ import annotations

from collections import Counter
from pathlib import Path

from architecture.findings import Finding
from architecture.packages import Package, Target
from architecture.rules import FEATURES, built_feature
from architecture.tree import APP, MAC, entries, feature_folder, is_native, swift_files

MANIFEST = "ui/Package.swift"
THROUGH_FEATURE_MODULES = (
    f"Declare it with a line in featureModules in {MANIFEST}, which names the target, "
    f"leaves the folder out of OdyApplication and leaves {MAC}/ to Ody."
)


def check(root: Path, ui: Package) -> list[Finding]:
    native, application = ui.target("Ody"), ui.target("OdyApplication")
    if not native or not application:
        fix = "Restore both targets: the checks read their exclude lists."
        return [Finding(MANIFEST, "has no Ody or no OdyApplication target", fix)]
    targets = {built_feature(target): target for target in ui.targets if built_feature(target)}
    sources = swift_files(root, FEATURES)
    return (
        shared_entries(root, native, sources)
        + unlisted_sources(native, targets, sources)
        + application_entries(root, application, targets)
        + unlisted_mac_folders(root, application, targets)
        + feature_targets(root, application, targets)
    )


def shared_entries(root: Path, native: Target, sources: list[str]) -> list[Finding]:
    findings = []
    for entry, count in Counter(native.exclude).items():
        path = f"{APP}/{entry}"
        feature, name = feature_folder(path), entry.split("/", 2)[-1]
        listed = f'sharedFeatureSources["{feature}"] lists "{name}"'
        if not feature:
            problem, fix = f'Ody excludes "{entry}", which is no feature file', "Ody leaves out shared files only."
        elif count > 1:
            problem, fix = f"{listed} {count} times", "Keep one entry."
        elif not (root / path).is_file():
            problem = f"{listed}, and Features/{feature}/ has no such file"
            fix = "Remove the entry or correct it." + whereabouts(name, sources)
        elif is_native(path):
            problem = f"{listed}, a native file"
            fix = "Remove the entry. Ody leaves out every file the list names, so this one builds into no target."
        else:
            continue
        findings.append(Finding(MANIFEST, problem, fix))
    return findings


def whereabouts(name: str, sources: list[str]) -> str:
    found = [path for path in sources if path.endswith(f"/{name.split('/')[-1]}")]
    if not found:
        return ""
    if is_native(found[0]):
        return f" The file is at {found[0]}: a file under {MAC}/ is native and is not listed."
    return f' The file is at {found[0]}: list it under "{feature_folder(found[0])}".'


def unlisted_sources(native: Target, targets: dict[str, Target], sources: list[str]) -> list[Finding]:
    listed = {f"{APP}/{entry}" for entry in native.exclude}
    findings = []
    for path in sources:
        feature = feature_folder(path)
        under_mac = any(part.lower() == MAC.lower() for part in path.split("/"))
        if under_mac or path in listed or path == f"{FEATURES}/{feature}":
            continue
        name = path[len(f"{FEATURES}/{feature}/") :]
        owner = targets[feature].name if feature in targets else "OdyApplication"
        fix = (
            f'Add "{name}" to sharedFeatureSources["{feature}"] in {MANIFEST} so that it builds into {owner} '
            f"and not into Ody. If it needs AppKit, SwiftUI or ODK, move it to Features/{feature}/{MAC}/ instead."
        )
        findings.append(Finding(path, "is a portable file that sharedFeatureSources does not list", fix))
    return findings


def application_entries(root: Path, application: Target, targets: dict[str, Target]) -> list[Finding]:
    findings = []
    for entry, count in Counter(application.exclude).items():
        excludes = f'OdyApplication excludes "{entry}"'
        mac_folder = entry.count("/") == 1 and entry.endswith(f"/{MAC}")
        if count > 1:
            problem, fix = f"{excludes} {count} times", "Keep one entry in nativeFeatureFolders."
        elif not (root / FEATURES / entry).is_dir():
            problem = f"{excludes}, and Features/ has no such folder"
            fix = "Remove it from nativeFeatureFolders, or correct the name."
        elif not mac_folder and entry not in targets:
            problem = f"{excludes}, and no target builds that folder"
            fix = (
                f"OdyApplication leaves out a feature's {MAC}/ folder through nativeFeatureFolders, and a whole "
                "feature only when featureModules gives it a target. Remove the entry."
            )
        else:
            continue
        findings.append(Finding(MANIFEST, problem, fix))
    return findings


def unlisted_mac_folders(root: Path, application: Target, targets: dict[str, Target]) -> list[Finding]:
    return [
        Finding(
            f"{FEATURES}/{feature}/{MAC}",
            "is not in nativeFeatureFolders",
            f'Add "{feature}/{MAC}" to nativeFeatureFolders in {MANIFEST}. '
            "Without it OdyApplication compiles the folder as well as Ody.",
        )
        for feature in entries(root, FEATURES)
        if (root / FEATURES / feature / MAC).is_dir()
        and feature not in targets
        and f"{feature}/{MAC}" not in application.exclude
    ]


def feature_targets(root: Path, application: Target, targets: dict[str, Target]) -> list[Finding]:
    findings = []
    for feature, target in targets.items():
        if target.name != f"Ody{feature}":
            problem = f"{target.name} builds Features/{feature} and is not named for one feature folder"
        elif feature not in application.exclude:
            problem = f"{target.name} and OdyApplication both build Features/{feature}"
        elif (root / FEATURES / feature / MAC).is_dir() and MAC not in target.exclude:
            problem = f"{target.name} builds Features/{feature}/{MAC}, which belongs to Ody"
        else:
            continue
        findings.append(Finding(MANIFEST, problem, THROUGH_FEATURE_MODULES))
    return findings
