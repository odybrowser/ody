from __future__ import annotations

import json
import os
import subprocess
import tempfile
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass
from pathlib import Path

XCODE = "/Applications/Xcode.app/Contents/Developer"
LONGEST_LINE = 240


@dataclass(frozen=True)
class Product:
    name: str
    package: str


@dataclass(frozen=True)
class Target:
    name: str
    package: str
    directory: str
    targets: tuple[str, ...]
    products: tuple[Product, ...]
    exclude: tuple[str, ...]
    resources: tuple[str, ...]
    sources: tuple[str, ...]


@dataclass(frozen=True)
class Package:
    name: str
    targets: tuple[Target, ...]
    products: dict[str, tuple[str, ...]]
    failure: str = ""

    @property
    def evaluated(self) -> bool:
        return bool(self.targets)

    @property
    def manifest(self) -> str:
        return f"{self.name}/Package.swift"

    def target(self, name: str) -> Target | None:
        return next((target for target in self.targets if target.name == name), None)


def load(root: Path, names: tuple[str, ...]) -> dict[str, Package]:
    with tempfile.TemporaryDirectory() as scratch, ThreadPoolExecutor() as pool:
        jobs = {
            (name, command): pool.submit(swift_package, root / name, Path(scratch) / f"{name}-{command}", command)
            for name in names
            for command in ("dump-package", "describe")
        }
        results = {key: job.result() for key, job in jobs.items()}
    return {name: package(name, results[name, "dump-package"], results[name, "describe"], root) for name in names}


def swift_package(directory: Path, scratch: Path, command: str) -> tuple[dict, str]:
    arguments = ["swift", "package", "--package-path", str(directory), "--scratch-path", str(scratch), command]
    environment = dict(os.environ)
    if os.path.isdir(XCODE):
        environment.setdefault("DEVELOPER_DIR", XCODE)
    done = subprocess.run(
        arguments + (["--type", "json"] if command == "describe" else []),
        capture_output=True,
        text=True,
        env=environment,
    )
    if done.returncode != 0:
        return {}, done.stderr.strip() or done.stdout.strip()
    try:
        return json.loads(done.stdout), ""
    except ValueError:
        return {}, f"swift package {command} printed no JSON:\n{done.stdout.strip()}\n{done.stderr.strip()}"


def package(name: str, dumped: tuple[dict, str], described: tuple[dict, str], root: Path) -> Package:
    manifest, failure = dumped
    if failure:
        return Package(name, (), {}, relative(failure, root))
    sources = {target["name"]: target for target in described[0].get("targets", [])}
    names = {target["name"] for target in manifest["targets"]}
    targets = tuple(
        target(name, declared, sources.get(declared["name"], {}), names) for declared in manifest["targets"]
    )
    products = {product["name"]: tuple(product["targets"]) for product in manifest["products"]}
    return Package(name, targets, products, relative(described[1], root))


def target(package: str, declared: dict, described: dict, names: set[str]) -> Target:
    directory = f"{package}/{declared.get('path') or 'Sources/' + declared['name']}"
    targets: list[str] = []
    products: list[Product] = []
    for dependency in declared["dependencies"]:
        (kind, values), = dependency.items()
        if kind == "target" or (kind == "byName" and values[0] in names):
            targets.append(values[0])
        else:
            products.append(Product(values[0], (values[1] or values[0]).lower() if kind == "product" else ""))
    return Target(
        name=declared["name"],
        package=package,
        directory=directory,
        targets=tuple(targets),
        products=tuple(products),
        exclude=tuple(declared["exclude"]),
        resources=tuple(resource["path"] for resource in declared["resources"]),
        sources=tuple(f"{directory}/{source}" for source in described.get("sources", [])),
    )


def relative(text: str, root: Path) -> str:
    text = text.replace(f"{root}/", "").replace(f"{os.path.realpath(root)}/", "")
    return "\n".join(line if len(line) <= LONGEST_LINE else f"{line[:LONGEST_LINE]}..." for line in text.splitlines())
