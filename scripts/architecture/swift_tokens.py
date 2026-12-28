from __future__ import annotations

from collections.abc import Iterator
from dataclasses import dataclass


@dataclass(frozen=True)
class Token:
    line: int
    text: str
    start: int


def tokens(source: str) -> Iterator[Token]:
    position, line, end = 0, 1, len(source)
    while position < end:
        character = source[position]
        if character == "\n":
            line += 1
            position += 1
        elif character.isspace():
            position += 1
        elif source.startswith("//", position):
            newline = source.find("\n", position)
            position = end if newline < 0 else newline
        elif source.startswith("/*", position):
            position, line = after_comment(source, position, line)
        elif starts_string(source, position):
            yield Token(line, '""', position)
            position, line = after_string(source, position, line)
        elif starts_regex(source, position):
            yield Token(line, '""', position)
            position, line = after_regex(source, position, line)
        elif character == "`":
            closing = source.find("`", position + 1)
            closing = end - 1 if closing < 0 else closing
            yield Token(line, source[position : closing + 1], position)
            position = closing + 1
        elif starts_word(source, position):
            finish = position + 1
            while finish < end and (source[finish].isalnum() or source[finish] == "_"):
                finish += 1
            yield Token(line, source[position:finish], position)
            position = finish
        else:
            yield Token(line, character, position)
            position += 1


def starts_word(source: str, position: int) -> bool:
    directive = source[position] == "#" and source[position + 1 : position + 2].isalpha()
    return source[position].isalpha() or source[position] == "_" or directive


def hashes_at(source: str, position: int) -> int:
    count = 0
    while source[position + count : position + count + 1] == "#":
        count += 1
    return count


def starts_string(source: str, position: int) -> bool:
    opening = position + hashes_at(source, position)
    return source[opening : opening + 1] == '"'


def starts_regex(source: str, position: int) -> bool:
    hashes = hashes_at(source, position)
    return hashes > 0 and source[position + hashes : position + hashes + 1] == "/"


def after_regex(source: str, position: int, line: int) -> tuple[int, int]:
    closing = "/" + "#" * hashes_at(source, position)
    end = source.find(closing, position + len(closing))
    end = len(source) if end < 0 else end + len(closing)
    return end, line + source.count("\n", position, end)


def after_comment(source: str, position: int, line: int) -> tuple[int, int]:
    depth = 0
    while position < len(source):
        if source.startswith("/*", position):
            depth += 1
            position += 2
        elif source.startswith("*/", position):
            depth -= 1
            position += 2
            if depth == 0:
                break
        else:
            line += source[position] == "\n"
            position += 1
    return position, line


def after_string(source: str, position: int, line: int) -> tuple[int, int]:
    hashes = hashes_at(source, position)
    position += hashes
    quote = '"""' if source.startswith('"""', position) else '"'
    position += len(quote)
    closing, escape = quote + "#" * hashes, "\\" + "#" * hashes
    while position < len(source):
        if source.startswith(closing, position):
            return position + len(closing), line
        if source.startswith(escape, position):
            position += len(escape)
            if source[position : position + 1] == "(":
                position, line = after_interpolation(source, position, line)
            elif source[position : position + 1] != "\n":
                position += 1
        elif source[position] == "\n":
            if quote == '"':
                return position, line
            line += 1
            position += 1
        else:
            position += 1
    return position, line


def after_interpolation(source: str, position: int, line: int) -> tuple[int, int]:
    depth = 0
    while position < len(source):
        character = source[position]
        if starts_string(source, position):
            position, line = after_string(source, position, line)
            continue
        if character == "(":
            depth += 1
        elif character == ")":
            depth -= 1
            if depth == 0:
                return position + 1, line
        line += character == "\n"
        position += 1
    return position, line
