"""GDScript pass 1: parse every script and collect what it declares.

Pass 2 (`gd_resolve.py`) needs the declarations of all scripts before it can
resolve a call or a type, so parsing and resolving are separate steps.
"""
from __future__ import annotations

import posixpath
from dataclasses import dataclass, field
from pathlib import Path

import tree_sitter_gdscript
from tree_sitter import Language, Node, Parser

RES_PREFIX = 'res://'
# `res://` is the Godot project directory, relative to the repository root.
GAME_DIR = 'game'

_PARSER = Parser(Language(tree_sitter_gdscript.language()))


def res_to_repo_path(res_path: str) -> str:
    """`res://scripts/x.gd` -> `game/scripts/x.gd`; `res://../tools/x` -> `tools/x`."""
    return posixpath.normpath(posixpath.join(GAME_DIR, res_path[len(RES_PREFIX):]))


@dataclass
class ConstFacts:
    name: str
    line: int
    value: Node | None
    # 'preload' (text = repo path), 'string' (text = the string) or 'other'.
    kind: str = 'other'
    text: str | None = None


@dataclass
class FuncFacts:
    name: str
    line: int
    owner: 'ClassFacts'
    node: Node
    params: dict[str, str | None] = field(default_factory=dict)
    return_type: str | None = None


@dataclass
class ClassFacts:
    """A script (its top-level class) or an inner class of one."""
    script: 'ScriptFile'
    name: str | None
    line: int
    outer: 'ClassFacts | None' = None
    extends: str | None = None
    extends_path: str | None = None
    funcs: dict[str, FuncFacts] = field(default_factory=dict)
    signals: dict[str, int] = field(default_factory=dict)
    consts: dict[str, ConstFacts] = field(default_factory=dict)
    # Member name -> (declared type text or None, value node or None).
    members: dict[str, tuple[str | None, Node | None]] = field(default_factory=dict)
    inner: dict[str, 'ClassFacts'] = field(default_factory=dict)
    # Class-level statements (members, constants) that pass 2 walks for references.
    statements: list[Node] = field(default_factory=list)

    @property
    def path(self) -> str:
        return self.script.path


@dataclass
class ScriptFile:
    path: str
    source: bytes
    root: ClassFacts = None  # type: ignore[assignment]
    parse_errors: int = 0

    def text(self, node: Node) -> str:
        return self.source[node.start_byte:node.end_byte].decode('utf-8', 'replace')


def literal_text(script: ScriptFile, node: Node | None) -> str | None:
    """The value of a string or StringName literal, else None."""
    if node is None or node.type not in ('string', 'string_name'):
        return None
    text = script.text(node)
    text = text.removeprefix('&')
    for quote in ('"""', "'''", '"', "'"):
        if text.startswith(quote) and text.endswith(quote) and len(text) >= 2 * len(quote):
            return text[len(quote):-len(quote)]
    return None


def line_of(node: Node) -> int:
    return node.start_point[0] + 1


def parse_script(repo_root: Path, path: str) -> ScriptFile:
    script = ScriptFile(path=path, source=(repo_root / path).read_bytes())
    tree = _PARSER.parse(script.source)
    script.parse_errors = _count_errors(tree.root_node)
    script.root = ClassFacts(script=script, name=None, line=1)
    _read_class_body(script, script.root, tree.root_node)
    return script


def _count_errors(root: Node) -> int:
    count, stack = 0, [root]
    while stack:
        node = stack.pop()
        if node.type == 'ERROR' or node.is_missing:
            count += 1
        stack.extend(node.children)
    return count


def _read_class_body(script: ScriptFile, cls: ClassFacts, body: Node) -> None:
    for statement in body.named_children:
        kind = statement.type
        if kind == 'class_name_statement':
            cls.name = script.text(statement.child_by_field_name('name'))
            cls.line = line_of(statement)
        elif kind == 'extends_statement':
            _read_extends(script, cls, statement)
        elif kind == 'signal_statement':
            cls.signals[script.text(statement.child_by_field_name('name'))] = line_of(statement)
        elif kind == 'const_statement':
            const = _read_const(script, statement)
            cls.consts[const.name] = const
            cls.statements.append(statement)
        elif kind == 'variable_statement':
            name = script.text(statement.child_by_field_name('name'))
            type_node = statement.child_by_field_name('type')
            declared = script.text(type_node) if type_node is not None and type_node.type == 'type' else None
            cls.members[name] = (declared, statement.child_by_field_name('value'))
            cls.statements.append(statement)
        elif kind in ('function_definition', 'constructor_definition'):
            func = _read_func(script, cls, statement)
            cls.funcs[func.name] = func
        elif kind == 'class_definition':
            inner = ClassFacts(script=script, name=script.text(statement.child_by_field_name('name')),
                               line=line_of(statement), outer=cls)
            extends = statement.child_by_field_name('extends')
            if extends is not None:
                _read_extends(script, inner, extends)
            inner_body = statement.child_by_field_name('body')
            if inner_body is not None:
                _read_class_body(script, inner, inner_body)
            cls.inner[inner.name] = inner


def _read_extends(script: ScriptFile, cls: ClassFacts, statement: Node) -> None:
    for child in statement.named_children:
        path = literal_text(script, child)
        if path is not None and path.startswith(RES_PREFIX):
            cls.extends_path = res_to_repo_path(path)
        elif child.type == 'type':
            cls.extends = script.text(child)


def _read_const(script: ScriptFile, statement: Node) -> ConstFacts:
    value = statement.child_by_field_name('value')
    const = ConstFacts(name=script.text(statement.child_by_field_name('name')),
                       line=line_of(statement), value=value)
    text = literal_text(script, value)
    if text is not None:
        const.kind, const.text = 'string', text
    elif value is not None and value.type == 'call':
        callee = value.named_children[0] if value.named_children else None
        arguments = value.child_by_field_name('arguments')
        path = literal_text(script, arguments.named_children[0]) if (
            arguments is not None and arguments.named_children) else None
        if callee is not None and script.text(callee) == 'preload' and path and path.startswith(RES_PREFIX):
            const.kind, const.text = 'preload', res_to_repo_path(path)
    return const


def _read_func(script: ScriptFile, cls: ClassFacts, statement: Node) -> FuncFacts:
    name_node = statement.child_by_field_name('name')
    func = FuncFacts(name=script.text(name_node) if name_node is not None else '_init',
                     line=line_of(statement), owner=cls, node=statement)
    func.params = read_params(script, statement.child_by_field_name('parameters'))
    return_type = statement.child_by_field_name('return_type')
    if return_type is not None:
        func.return_type = script.text(return_type)
    return func


def read_params(script: ScriptFile, parameters: Node | None) -> dict[str, str | None]:
    """Parameter name -> declared type text (None when untyped)."""
    params: dict[str, str | None] = {}
    if parameters is None:
        return params
    for parameter in parameters.named_children:
        if parameter.type == 'identifier':
            params[script.text(parameter)] = None
            continue
        names = [child for child in parameter.named_children if child.type == 'identifier']
        if not names:
            continue
        type_node = parameter.child_by_field_name('type')
        declared = script.text(type_node) if type_node is not None and type_node.type == 'type' else None
        params[script.text(names[0])] = declared
    return params
