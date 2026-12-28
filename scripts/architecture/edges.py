from __future__ import annotations

from pathlib import Path

from architecture import advice
from architecture.findings import Finding
from architecture.graph import Graph
from architecture.packages import Target
from architecture.rules import PLATFORM_IMPORTS, PORTABLE_SYSTEM_MODULES, RULES_FILE, Rule, rule_for
from architecture.swift_imports import Import, imports


class Edges:
    def __init__(self, graph: Graph, target: Target, rule: Rule) -> None:
        self.graph, self.target, self.rule = graph, target, rule
        self.name = target.name
        self.manifest = graph.manifest(target)
        self.allowed = graph.allowed(target, rule)
        self.declared = graph.declared(target)
        self.used: set[str] = set()
        self.excused: set[tuple[str, str]] = set()

    def forbidden(self, module: str) -> str:
        return advice.forbidden(self.target, self.rule, module, self.graph.reaches(module, self.name))

    def imported(self, path: str, found: Import) -> list[Finding]:
        module = found.module
        self.used.add(module)
        findings = []
        if found.exported:
            fix = f"No module re-exports another. Import {module} plainly, in each file that names its types."
            findings.append(Finding(path, f"{self.name} re-exports {module} with @_exported", fix, found.line))
        if module == self.name:
            findings.append(Finding(path, f"{self.name} imports itself", "Remove the import.", found.line))
        elif module in self.graph.internal or module in self.graph.external:
            findings += self.known(path, found)
        elif self.rule.portable and module not in PORTABLE_SYSTEM_MODULES:
            findings += self.platform(path, found)
        return findings

    def known(self, path: str, found: Import) -> list[Finding]:
        module = found.module
        if module not in self.allowed:
            problem = f"{self.name} imports {module}, which it may not reach"
            return [Finding(path, problem, self.forbidden(module), found.line)]
        if module not in self.declared:
            fix = (
                f"Add {module} to the dependencies of {self.name} in {self.manifest}. "
                "A module that arrives through another target is not a declared edge."
            )
            return [Finding(path, f"{self.name} imports {module} without declaring it", fix, found.line)]
        return []

    def platform(self, path: str, found: Import) -> list[Finding]:
        if any(excuse.path == path and excuse.module == found.module for excuse in PLATFORM_IMPORTS):
            self.excused.add((path, found.module))
            return []
        guard = f" under #if {found.condition}" if found.conditions else ""
        problem = f"{self.name} is portable and imports {found.module}{guard}"
        return [Finding(path, problem, advice.platform(path, found.module, bool(found.conditions)), found.line)]

    def dependencies(self) -> list[Finding]:
        findings = []
        products = [(product.name, self.graph.modules(product)) for product in self.target.products]
        for name, modules in [(name, (name,)) for name in self.target.targets] + products:
            refused = sorted(set(modules) - self.allowed)
            if refused:
                provides = "" if refused == [name] else f", which provides {' and '.join(refused)}"
                problem = f"{self.name} depends on {name}{provides}, which it may not reach"
                findings.append(Finding(self.manifest, problem, self.forbidden(refused[0])))
            elif self.target.sources and not set(modules) & self.used:
                problem = f"{self.name} declares {name} and none of its files imports it"
                fix = f"Remove {name} from the dependencies of {self.name}, or import it where its types are named."
                findings.append(Finding(self.manifest, problem, fix))
        return findings


def check(root: Path, graph: Graph) -> list[Finding]:
    findings: list[Finding] = []
    excused: set[tuple[str, str]] = set()
    for target in graph.targets:
        rule = rule_for(target)
        if rule is None:
            findings.append(unruled(graph, target))
            continue
        edges = Edges(graph, target, rule)
        for path in target.sources:
            for found in imports((root / path).read_text(encoding="utf-8")):
                findings += edges.imported(path, found)
        findings += edges.dependencies()
        excused |= edges.excused
    return findings + stale_exceptions(excused)


def unruled(graph: Graph, target: Target) -> Finding:
    fix = (
        f"Decide what {target.name} may depend on, then add it to RULES in {RULES_FILE} "
        f"and to the map in {advice.TARGET_MAP}."
    )
    return Finding(graph.manifest(target), f"{target.name} is a target with no dependency rule", fix)


def stale_exceptions(excused: set[tuple[str, str]]) -> list[Finding]:
    return [
        Finding(
            RULES_FILE,
            f"PLATFORM_IMPORTS excuses {excuse.module} in {excuse.path}, where portable code no longer imports it",
            "Remove the exception.",
        )
        for excuse in PLATFORM_IMPORTS
        if (excuse.path, excuse.module) not in excused
    ]
