from __future__ import annotations

import os
from pathlib import Path

from architecture.rules import FEATURES

SOURCES = "ui/Sources"
APP = "ui/Sources/Ody"
RESOURCES = "ui/Sources/Ody/Resources"
MAC = "macOS"


def entries(root: Path, directory: str) -> list[str]:
    path = root / directory
    return sorted(name for name in os.listdir(path) if not name.startswith(".")) if path.is_dir() else []


def files(root: Path, directory: str) -> list[str]:
    found: list[str] = []
    for folder, folders, names in os.walk(root / directory):
        folders[:] = sorted(name for name in folders if not name.startswith("."))
        relative = Path(folder).relative_to(root).as_posix()
        found += [f"{relative}/{name}" for name in sorted(names) if not name.startswith(".")]
    return found


def folders(root: Path, directory: str) -> list[str]:
    found: list[str] = []
    for folder, names, _ in os.walk(root / directory):
        names[:] = sorted(name for name in names if not name.startswith("."))
        relative = Path(folder).relative_to(root).as_posix()
        found += [f"{relative}/{name}" for name in names]
    return found


def swift_files(root: Path, directory: str) -> list[str]:
    return [path for path in files(root, directory) if path.endswith(".swift")]


def feature_folder(path: str) -> str:
    return path[len(FEATURES) + 1 :].split("/")[0] if path.startswith(f"{FEATURES}/") else ""


def is_native(path: str) -> bool:
    feature = feature_folder(path)
    return bool(feature) and path.startswith(f"{FEATURES}/{feature}/{MAC}/")
