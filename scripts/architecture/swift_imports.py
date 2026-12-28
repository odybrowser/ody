from __future__ import annotations

from dataclasses import dataclass

from architecture.swift_tokens import Token, tokens

MODIFIERS = {"public", "package", "internal", "fileprivate", "private"}
KINDS = {"typealias", "struct", "class", "enum", "protocol", "let", "var", "func"}
OPEN_CONTEXT = {"(", ",", "[", ".", ":"}
STATEMENT_END = {";", "{", "}"}


@dataclass(frozen=True)
class Import:
    module: str
    line: int
    attributes: tuple[str, ...] = ()
    conditions: tuple[str, ...] = ()

    @property
    def exported(self) -> bool:
        return "_exported" in self.attributes

    @property
    def condition(self) -> str:
        return " && ".join(self.conditions)


def imports(source: str) -> list[Import]:
    stream = list(tokens(source))
    found: list[Import] = []
    branches: list[list[str]] = []
    for index, token in enumerate(stream):
        if token.text == "#if":
            branches.append([condition(source, token)])
        elif token.text == "#elseif" and branches:
            branches[-1].append(condition(source, token))
        elif token.text == "#else" and branches:
            branches[-1].append(f"!({' || '.join(branches[-1])})")
        elif token.text == "#endif" and branches:
            branches.pop()
        elif token.text == "import":
            module = imported_module(stream, index)
            attributes = leading_attributes(stream, index)
            if module and attributes is not None:
                found.append(Import(module, token.line, attributes, tuple(branch[-1] for branch in branches)))
    return found


def condition(source: str, directive: Token) -> str:
    start = directive.start + len(directive.text)
    end = source.find("\n", start)
    return source[start : end if end >= 0 else len(source)].split("//")[0].strip()


def imported_module(stream: list[Token], index: int) -> str:
    following = [token.text for token in stream[index + 1 : index + 3]]
    if len(following) == 2 and following[0] in KINDS and unescaped(following[1]).isidentifier():
        following = following[1:]
    return unescaped(following[0]) if following and unescaped(following[0]).isidentifier() else ""


def unescaped(name: str) -> str:
    return name[1:-1] if len(name) > 2 and name[0] == name[-1] == "`" else name


def leading_attributes(stream: list[Token], index: int) -> tuple[str, ...] | None:
    attributes: list[str] = []
    first = index
    while first > 0:
        previous = stream[first - 1].text
        if previous in MODIFIERS:
            first -= 1
        elif previous == ")" and is_attribute(stream, group_start(stream, first - 1) - 1):
            first = group_start(stream, first - 1)
        elif is_attribute(stream, first - 1):
            attributes.append(previous)
            first -= 2
        else:
            break
    if first == 0:
        return tuple(attributes)
    before = stream[first - 1]
    starts_statement = before.line < stream[first].line or before.text in STATEMENT_END
    return tuple(attributes) if starts_statement and before.text not in OPEN_CONTEXT else None


def is_attribute(stream: list[Token], name: int) -> bool:
    return name >= 1 and stream[name].text.isidentifier() and stream[name - 1].text == "@"


def group_start(stream: list[Token], closing: int) -> int:
    depth = 0
    for index in range(closing, -1, -1):
        depth += {")": 1, "(": -1}.get(stream[index].text, 0)
        if depth == 0:
            return index
    return -1
