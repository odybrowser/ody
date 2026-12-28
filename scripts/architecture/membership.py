from __future__ import annotations

from pathlib import Path

from architecture.findings import Finding
from architecture.packages import Package
from architecture.rules import built_feature
from architecture.tree import MAC, feature_folder, is_native, swift_files

MANIFEST = "ui/Package.swift"


def check(root: Path, packages: dict[str, Package], reported: set[str]) -> list[Finding]:
    findings = []
    for package in packages.values():
        owners: dict[str, list[str]] = {}
        for target in package.targets:
            for source in target.sources:
                owners.setdefault(source, []).append(target.name)
        features = {built_feature(target): target.name for target in package.targets if built_feature(target)}
        for path in swift_files(root, f"{package.name}/Sources"):
            if path not in reported:
                findings += misplaced(path, owners.get(path, []), features, package.name)
    return findings


def misplaced(path: str, owners: list[str], features: dict[str, str], package: str) -> list[Finding]:
    feature = feature_folder(path)
    expected = "Ody" if is_native(path) else features.get(feature, "OdyApplication")
    describe = f"`swift package --package-path {package} describe` shows what SwiftPM assigned."
    if not owners:
        return [Finding(path, "builds into no target", orphan(path, feature, describe))]
    if len(owners) > 1:
        problem = f"builds into {' and '.join(sorted(owners))}"
        return [Finding(path, problem, f"A file belongs to one target. {describe}")]
    if feature and owners[0] != expected:
        problem = f"builds into {owners[0]}, and its folder belongs to {expected}"
        return [Finding(path, problem, remedy(path, feature))]
    return []


def orphan(path: str, feature: str, describe: str) -> str:
    if is_native(path):
        return f"Ody leaves out the files sharedFeatureSources names. Take this one out of the list in {MANIFEST}."
    if feature:
        return (
            f"OdyApplication leaves out Features/{feature}/ and no feature target builds it. "
            f"Take the folder out of the exclude list in {MANIFEST}, or give it a line in featureModules."
        )
    return f"Move it under a target's folder, or declare its target. {describe}"


def remedy(path: str, feature: str) -> str:
    if is_native(path):
        return (
            f'Add "{feature}/{MAC}" to nativeFeatureFolders in {MANIFEST} '
            "and take the file out of sharedFeatureSources."
        )
    return (
        f'List the file in sharedFeatureSources["{feature}"] in {MANIFEST}, '
        f"or move it to Features/{feature}/{MAC}/ if it needs the Mac."
    )
