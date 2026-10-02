"""Index of all parsed scripts: declaration nodes, and the lookups pass 2 resolves with."""
from __future__ import annotations

import os
import posixpath
import re
from collections import defaultdict
from dataclasses import dataclass
from pathlib import Path

from gd_parse import GAME_DIR, ClassFacts, ConstFacts, FuncFacts, ScriptFile, parse_script
from graph_model import GraphBuilder, file_id, make_id

TESTS_DIR = f'{GAME_DIR}/tests/'
# Role of a script under game/tests, by file name prefix (first match wins).
_TEST_ROLES = (('test_', 'test'), ('capture_', 'capture_tool'), ('bench_', 'benchmark'))
_FIXTURES_DIR = 'fixtures/'
_TYPE_NAME = re.compile(r'[A-Za-z_]\w*(?:\.[A-Za-z_]\w*)*')


@dataclass(frozen=True)
class Builtin:
    """An engine type (or an engine singleton used statically)."""
    name: str


@dataclass(frozen=True)
class SignalRef:
    owner: ClassFacts
    name: str


class Project:
    def __init__(self, repo_root: Path, builder: GraphBuilder) -> None:
        self.repo_root = repo_root
        self.builder = builder
        self.scripts: dict[str, ScriptFile] = {}
        self.classes: dict[str, ClassFacts] = {}
        self.funcs_by_name: dict[str, list[FuncFacts]] = defaultdict(list)
        self.signals_by_name: dict[str, list[ClassFacts]] = defaultdict(list)
        # Member name -> the one user class every typed declaration of that name has.
        self.member_class_by_name: dict[str, ClassFacts] = {}
        # Repo path -> node id of every non-script file node (shader, scene, data ...).
        self.asset_ids: dict[str, str] = {}
        # Engine base types that scripts extend: a value typed like this may carry
        # a script, so a method on it is not proof of an engine method.
        self.scriptable_bases: set[str] = {'Node', 'Object', 'Variant'}
        self._ids: dict[object, str] = {}
        self._taken_ids: set[str] = set()
        self._parents: dict[int, ClassFacts | None] = {}

    # ------------------------------------------------------------------ loading

    def load(self, paths: list[str]) -> None:
        """Parse the scripts and build the by-name indexes resolution falls back on."""
        for path in paths:
            script = parse_script(self.repo_root, path)
            self.scripts[path] = script
            if script.root.name:
                self.classes[script.root.name] = script.root
            # `rift_tool.gd` with a function `matter` must not take the id of `rift_tool_matter.gd`.
            self._taken_ids.add(file_id(path))
        for cls in self.all_classes():
            for func in cls.funcs.values():
                self.funcs_by_name[func.name].append(func)
            for name in cls.signals:
                self.signals_by_name[name].append(cls)
            if cls.extends and self.parent(cls) is None:
                self.scriptable_bases.add(cls.extends)
        declared: dict[str, list] = defaultdict(list)
        for cls in self.all_classes():
            for name in cls.members:
                member_type = self.member_type(cls, name)
                if member_type is not None:
                    declared[name].append(member_type)
        # `target: WorldAddress` in one class and `target: Node3D` in another say
        # nothing about an untyped `x.target`; untyped declarations do not count.
        for name, types in declared.items():
            if isinstance(types[0], ClassFacts) and all(other is types[0] for other in types):
                self.member_class_by_name[name] = types[0]

    def all_classes(self):
        for script in self.scripts.values():
            yield from self._classes_of(script)

    def family(self, cls: ClassFacts) -> list[ClassFacts]:
        """`cls`, its ancestors and every class that inherits from it."""
        ancestors = list(self.chain(cls))
        descendants = [other for other in self.all_classes()
                       if other is not cls and any(link is cls for link in self.chain(other))]
        return ancestors + descendants

    # -------------------------------------------------------------------- nodes

    def declare_nodes(self) -> None:
        """One node per script, class, function and signal, plus containment and inheritance."""
        builder = self.builder
        for script in self.scripts.values():
            path = script.path
            builder.add_node(file_id(path), posixpath.basename(path), path, 1, 'script',
                             **_role(path))
            for cls in self._classes_of(script):
                anchor = self.anchor_id(cls)
                if anchor != file_id(path):
                    # `_callable` and `_callable_class` are Graphify's own markers for
                    # nodes that calls can target.
                    builder.add_node(anchor, self.class_label(cls), path, cls.line, 'class',
                                     _callable_class=True, extends=cls.extends or cls.extends_path or '')
                    owner = self.anchor_id(cls.outer) if cls.outer else file_id(path)
                    builder.add_edge(owner, anchor, 'contains', path, cls.line)
                for func in cls.funcs.values():
                    builder.add_node(self.func_id(func), self.func_label(func), path, func.line,
                                     'function', _callable=True)
                    builder.add_edge(anchor, self.func_id(func), 'method', path, func.line)
                for name, line in cls.signals.items():
                    builder.add_node(self.signal_id(cls, name), f'signal {name}', path, line, 'signal')
                    builder.add_edge(anchor, self.signal_id(cls, name), 'contains', path, line)
        for cls in self.all_classes():
            parent = self.parent(cls)
            if parent is not None:
                builder.add_edge(self.anchor_id(cls), self.anchor_id(parent), 'inherits',
                                 cls.path, cls.line)

    def _classes_of(self, script: ScriptFile):
        stack = [script.root]
        while stack:
            cls = stack.pop()
            yield cls
            stack.extend(cls.inner.values())

    def class_label(self, cls: ClassFacts) -> str:
        root = cls.script.root.name
        return '.'.join(([root] if root else []) + _inner_names(cls))

    def func_label(self, func: FuncFacts) -> str:
        return '.'.join(_inner_names(func.owner) + [func.name]) + '()'

    def anchor_id(self, cls: ClassFacts) -> str:
        """The node other code points at: the class node, or the file for a class-less script."""
        if cls.outer is None and not cls.name:
            return file_id(cls.path)
        root = cls.script.root.name
        return self._unique(id(cls), 'class', ([root] if root else []) + _inner_names(cls), cls.path)

    def func_id(self, func: FuncFacts) -> str:
        return self._unique(id(func), 'func', _inner_names(func.owner) + [func.name], func.owner.path)

    def signal_id(self, cls: ClassFacts, name: str) -> str:
        return self._unique((id(cls), name), 'signal', _inner_names(cls) + ['signal', name], cls.path)

    def _unique(self, key, kind: str, names: list[str], path: str) -> str:
        """Stable id; a class, a function and a signal of one script may share a casefolded name."""
        if key not in self._ids:
            base = make_id(_stem(path), *names)
            self._ids[key] = base if base not in self._taken_ids else f'{base}_{kind}'
            self._taken_ids.add(self._ids[key])
        return self._ids[key]

    # ------------------------------------------------------------------ lookups

    def asset_id(self, repo_path: str) -> str | None:
        if repo_path in self.scripts:
            return file_id(repo_path)
        return self.asset_ids.get(repo_path)

    def parent(self, cls: ClassFacts) -> ClassFacts | None:
        key = id(cls)
        if key not in self._parents:
            self._parents[key] = None  # guards against a cyclic extends
            parent = None
            if cls.extends_path and cls.extends_path in self.scripts:
                parent = self.scripts[cls.extends_path].root
            elif cls.extends:
                parent = self.resolve_class(cls.extends, cls.outer or cls, with_ancestors=False)
            self._parents[key] = parent if parent is not cls else None
        return self._parents[key]

    def chain(self, cls: ClassFacts):
        seen: set[int] = set()
        while cls is not None and id(cls) not in seen:
            seen.add(id(cls))
            yield cls
            cls = self.parent(cls)

    def find_func(self, cls: ClassFacts, name: str) -> FuncFacts | None:
        for ancestor in self.chain(cls):
            if name in ancestor.funcs:
                return ancestor.funcs[name]
        return None

    def find_signal(self, cls: ClassFacts, name: str) -> SignalRef | None:
        for ancestor in self.chain(cls):
            if name in ancestor.signals:
                return SignalRef(ancestor, name)
        return None

    def find_const(self, cls: ClassFacts, name: str) -> tuple[ConstFacts, ClassFacts] | None:
        scope = cls
        while scope is not None:
            for ancestor in self.chain(scope):
                if name in ancestor.consts:
                    return ancestor.consts[name], ancestor
            scope = scope.outer
        return None

    def has_member(self, cls: ClassFacts, name: str) -> bool:
        return any(name in ancestor.members for ancestor in self.chain(cls))

    def member_type(self, cls: ClassFacts, name: str):
        for ancestor in self.chain(cls):
            if name not in ancestor.members:
                continue
            declared, value = ancestor.members[name]
            if declared:
                return self.resolve_type(declared, ancestor)
            return self._constructed_type(ancestor, value)
        return None

    def _constructed_type(self, cls: ClassFacts, value):
        """Type of `X.new()`, the only initialiser shape worth reading without a walk."""
        if value is None or value.type != 'attribute' or len(value.named_children) != 2:
            return None
        base, call = value.named_children
        if base.type != 'identifier' or call.type != 'attribute_call' or not call.named_children:
            return None
        if cls.script.text(call.named_children[0]) != 'new':
            return None
        return self.resolve_type(cls.script.text(base), cls)

    def resolve_type(self, text: str | None, ctx: ClassFacts):
        """A type annotation -> user class, engine type, or None when there is none."""
        if not text:
            return None
        head = text.split('[', 1)[0].strip()
        if not _TYPE_NAME.fullmatch(head):
            return None
        return self.resolve_class(head, ctx) or Builtin(head)

    def type_names(self, text: str) -> list[str]:
        """Every (dotted) type name in an annotation such as `Dictionary[String, Foo]`."""
        return _TYPE_NAME.findall(text)

    def resolve_class(self, dotted: str, ctx: ClassFacts, with_ancestors: bool = True) -> ClassFacts | None:
        """A (dotted) class name as seen from `ctx`: inner class, preload alias or global class."""
        first, *rest = dotted.split('.')
        cls = self._resolve_name(first, ctx, with_ancestors)
        for segment in rest:
            if cls is None:
                return None
            cls = self.member_class(cls, segment)
        return cls

    def _resolve_name(self, name: str, ctx: ClassFacts, with_ancestors: bool) -> ClassFacts | None:
        scope = ctx
        while scope is not None:
            for ancestor in (self.chain(scope) if with_ancestors else (scope,)):
                found = self.member_class(ancestor, name, inherited=False)
                if found is not None:
                    return found
            scope = scope.outer
        return self.classes.get(name)

    def member_class(self, cls: ClassFacts, name: str, inherited: bool = True) -> ClassFacts | None:
        """An inner class or a preloaded script alias of `cls`."""
        for ancestor in (self.chain(cls) if inherited else (cls,)):
            if name in ancestor.inner:
                return ancestor.inner[name]
            const = ancestor.consts.get(name)
            if const is not None and const.kind == 'preload' and const.text in self.scripts:
                return self.scripts[const.text].root
        return None


def _stem(path: str) -> str:
    return os.path.splitext(path)[0]


def _inner_names(cls: ClassFacts) -> list[str]:
    """Names of the inner classes that enclose `cls`, outermost first (the script itself excluded)."""
    names: list[str] = []
    while cls.outer is not None:
        names.append(cls.name or '')
        cls = cls.outer
    return names[::-1]


def _role(path: str) -> dict[str, str]:
    if not path.startswith(TESTS_DIR):
        return {}
    relative = path[len(TESTS_DIR):]
    if relative.startswith(_FIXTURES_DIR):
        return {'role': 'fixture'}
    for prefix, role in _TEST_ROLES:
        if posixpath.basename(path).startswith(prefix):
            return {'role': role}
    return {'role': 'test_helper'}
