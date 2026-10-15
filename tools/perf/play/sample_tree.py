"""Reduces a call graph of macOS's `sample <pid> <seconds> 1 -file <file>` to one thread's tree.

`sample` stops the process once a millisecond and notes every thread's stack, waiting or not:
a thread's share of samples under a function is wall time there, and what it waits in (a
semaphore, a sleep, the buffer swap) shows as such. GDScript functions are not named (they
all read as the script VM's call); the engine's own functions and the system's are.

Prints the tree under the functions whose name holds ROOT in the thread whose title holds
THREAD (the same function called from several places is one), down to DEPTH levels, with
every function that has at least LEAST percent of the root's samples; "self" is the part of
a function's samples that none of its callees holds. With --flat the functions under the
root by their own samples instead (where the time is spent, whoever called), the first FLAT.

Usage: python3 sample_tree.py <sample file> [--thread=<part>] [--root=<part>] [--depth=<n>]
       [--least=<percent>] [--flat[=<n>]]
"""
from __future__ import annotations

import re
import sys

THREAD = "Main Thread"
ROOT = "Main::iteration"
DEPTH = 6
LEAST = 2.0
FLAT = 30
NAME_LIMIT = 110
# A line of the call graph: tree marks, the samples, the function, then its binary and address.
ROW = re.compile(r"^([ +!:|]*)(\d+) (.+?)(?:  \(in [^)]*\))?(?: \+ [\d,]+)?(?:  \[0x[0-9a-fx,]+\])?\s*$")
HEAD = re.compile(r"^ +(\d+) Thread_[0-9a-f]+")
# The end of the call graph in a sample file.
END = ("Total number in stack", "Sort by top of stack")


class Call:
    """A function at one place of the tree: its samples and its callees by name."""

    def __init__(self, name: str) -> None:
        self.name = name
        self.samples = 0
        self.callees: dict[str, Call] = {}

    def callee(self, name: str) -> Call:
        if name not in self.callees:
            self.callees[name] = Call(name)
        return self.callees[name]

    def own(self) -> int:
        return self.samples - sum(call.samples for call in self.callees.values())

    def take(self, other: Call) -> None:
        """Adds another place's samples and callees to this one."""
        self.samples += other.samples
        for name, call in other.callees.items():
            self.callee(name).take(call)


def thread_of(path: str, thread: str) -> Call:
    """The thread's call graph, the same function under one caller merged."""
    top = Call(thread)
    # The callers of the row being read: (indent, call).
    stack: list[tuple[int, Call]] = []
    inside = False
    for line in open(path, encoding="utf-8", errors="replace"):
        if line.startswith(END):
            break
        if HEAD.match(line):
            inside = thread in line
            stack = []
            continue
        found = ROW.match(line.rstrip("\n")) if inside else None
        if not found:
            continue
        indent = len(found.group(1))
        while stack and stack[-1][0] >= indent:
            stack.pop()
        call = (stack[-1][1] if stack else top).callee(found.group(3).strip())
        call.samples += int(found.group(2))
        stack.append((indent, call))
    top.samples = sum(call.samples for call in top.callees.values())
    return top


def under(call: Call, root: str, found: Call) -> None:
    """Merges into `found` every outermost function below `call` whose name holds `root`."""
    for callee in call.callees.values():
        if root in callee.name:
            found.take(callee)
        else:
            under(callee, root, found)


def print_tree(call: Call, total: int, level: int, depth: int, least: float) -> None:
    if level > depth or 100.0 * call.samples / total < least:
        return
    print("%s%5.1f%% %s (self %.1f%%)" % ("  " * level, 100.0 * call.samples / total, call.name[:NAME_LIMIT], 100.0 * call.own() / total))
    for callee in sorted(call.callees.values(), key=lambda entry: -entry.samples):
        print_tree(callee, total, level + 1, depth, least)


def gather_own(call: Call, own: dict[str, int]) -> None:
    own[call.name] = own.get(call.name, 0) + call.own()
    for callee in call.callees.values():
        gather_own(callee, own)


if __name__ == "__main__":
    options = {"thread": THREAD, "root": ROOT, "depth": str(DEPTH), "least": str(LEAST), "flat": ""}
    names: list[str] = []
    for argument in sys.argv[1:]:
        if argument.startswith("--"):
            key, _, value = argument[2:].partition("=")
            options[key] = value if value else str(FLAT)
        else:
            names.append(argument)
    if len(names) != 1:
        print(__doc__)
        sys.exit(2)
    whole = thread_of(names[0], options["thread"])
    graph = Call(options["root"])
    under(whole, options["root"], graph)
    if graph.samples == 0:
        print("no function holding \"%s\" in a thread holding \"%s\"" % (options["root"], options["thread"]))
        sys.exit(1)
    print("%s under %s: %d of the thread's %d samples" % (options["thread"], options["root"], graph.samples, whole.samples))
    if options["flat"]:
        flat: dict[str, int] = {}
        gather_own(graph, flat)
        for name, samples in sorted(flat.items(), key=lambda pair: -pair[1])[:int(options["flat"])]:
            print("%5.1f%% %s" % (100.0 * samples / graph.samples, name[:NAME_LIMIT + 20]))
    else:
        print_tree(graph, graph.samples, 0, int(options["depth"]), float(options["least"]))
