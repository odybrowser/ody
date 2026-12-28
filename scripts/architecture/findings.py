from __future__ import annotations

import textwrap
from dataclasses import dataclass

GUIDE = "docs/architecture/checks/README.md"
WIDTH = 96


@dataclass(frozen=True)
class Finding:
    path: str
    problem: str
    fix: str
    line: int = 0

    @property
    def place(self) -> str:
        return f"{self.path}:{self.line}" if self.line else self.path

    def text(self) -> str:
        lines = self.fix.splitlines()
        body = lines if len(lines) > 1 else textwrap.wrap(self.fix, WIDTH, break_on_hyphens=False)
        return "\n".join([f"{self.place}: {self.problem}"] + [f"    {line}" for line in body])

    def annotation(self) -> str:
        location = f"file={escaped(self.path, True)}" + (f",line={self.line}" if self.line else "")
        return f"::error {location},title=Architecture::{escaped(self.problem + ' ' + self.fix)}"


def escaped(text: str, property: bool = False) -> str:
    text = text.replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")
    return text.replace(":", "%3A").replace(",", "%2C") if property else text


def ordered(findings: list[Finding]) -> list[Finding]:
    return sorted(set(findings), key=lambda finding: (finding.path, finding.line, finding.problem))
