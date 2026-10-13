"""Who calls a function in a macOS `sample` file: the chains of callers above every place the
function stands in one thread's call graph, with the samples under it there.

`sample_tree.py` reads a thread from a root down; this reads from a function up, for the
question "what led to this shader compile, this buffer upload, this wait".

Usage: python3 sample_callers.py <sample file> <part of the function's name> [--thread=<part>]
       [--up=<n callers shown>] [--least=<samples>] [--skip=<part,part,...>]
"""
from __future__ import annotations

import re
import sys

THREAD = "Main Thread"
UP = 9
LEAST = 3
NAME_LIMIT = 96
# Callers that say nothing (the script VM's own frames, variant calls) are left out of a chain.
SKIP = ("GDScriptFunction::call", "Variant::callp", "Object::callp", "GDScriptInstance::callp", "Callable::callp", "void call_with",
        "MethodBindT", "Object::_notification", "Node::_notification", "Object::notification", "GDScript::callp", "CallableCustom",
        "Variant::call(", "_gdvirtual", "Object::emit_signalp", "Object::emit_signal")
ROW = re.compile(r"^([ +!:|]*)(\d+) (.+?)(?:  \(in [^)]*\))?(?: \+ [\d,]+)?(?:  \[0x[0-9a-fx,]+\])?\s*$")
HEAD = re.compile(r"^ +(\d+) Thread_[0-9a-f]+")
END = ("Total number in stack", "Sort by top of stack")


def chains_of(path: str, thread: str, wanted: str) -> dict[tuple[str, ...], int]:
    """Caller chain (outermost first, the function last) -> samples, for the outermost matches."""
    found: dict[tuple[str, ...], int] = {}
    stack: list[tuple[int, str]] = []
    inside = False
    # While inside a match, deeper rows belong to it and are not counted again.
    matched_at = -1
    for line in open(path, encoding="utf-8", errors="replace"):
        if line.startswith(END):
            break
        if HEAD.match(line):
            inside = thread in line
            stack = []
            matched_at = -1
            continue
        row = ROW.match(line.rstrip("\n")) if inside else None
        if not row:
            continue
        indent = len(row.group(1))
        while stack and stack[-1][0] >= indent:
            stack.pop()
        if matched_at >= 0 and indent <= matched_at:
            matched_at = -1
        name = row.group(3).strip()
        stack.append((indent, name))
        if matched_at < 0 and wanted in name:
            matched_at = indent
            chain = tuple(entry[1] for entry in stack)
            found[chain] = found.get(chain, 0) + int(row.group(2))
    return found


if __name__ == "__main__":
    options = {"thread": THREAD, "up": str(UP), "least": str(LEAST), "skip": ""}
    names: list[str] = []
    for argument in sys.argv[1:]:
        if argument.startswith("--"):
            key, _, value = argument[2:].partition("=")
            options[key] = value
        else:
            names.append(argument)
    if len(names) != 2:
        print(__doc__)
        sys.exit(2)
    skip = SKIP + tuple(part for part in options["skip"].split(",") if part)
    chains = chains_of(names[0], options["thread"], names[1])
    # The same callers reached through other call sites are one chain here.
    merged: dict[tuple[str, ...], int] = {}
    for chain, samples in chains.items():
        callers = [name for name in chain[:-1] if not name.startswith(skip)]
        key = tuple(callers[-int(options["up"]):]) + (chain[-1],)
        merged[key] = merged.get(key, 0) + samples
    print("%s under \"%s\": %d samples in %d chains" % (options["thread"], names[1], sum(merged.values()), len(merged)))
    for chain, samples in sorted(merged.items(), key=lambda pair: -pair[1]):
        if samples < int(options["least"]):
            continue
        print("%6d  %s" % (samples, " > ".join(name[:NAME_LIMIT] for name in chain)))
