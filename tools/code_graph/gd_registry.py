"""Nodes for things code refers to by name or path: groups, input actions, data files and ids."""
from __future__ import annotations

import json
import posixpath
import re

from gd_parse import line_of, literal_text, res_to_repo_path
from gd_project import Project
from graph_model import ENCODING, file_id, make_id

# A script that registers input actions; its dictionary constants are keyed by action name.
_ACTION_REGISTRATION = b'InputMap.add_action'
_JSON_PATH = re.compile(rb'res://[\w./-]+\.json')
# A JSON file is an id catalogue when it is a large object of objects whose keys
# look like identifiers (`sfx_ui_hover`, `MENU_PLAY`); short words would match prose.
CATALOGUE_MIN_KEYS = 20
_CATALOGUE_KEY = re.compile(r'[A-Za-z][A-Za-z0-9]*(?:_[A-Za-z0-9]+)+')
_JSON_KEY_LINE = re.compile(r'^\s*"([^"]+)"\s*:')


class Registry:
    def __init__(self, project: Project) -> None:
        self.project = project
        self.builder = project.builder
        self.actions: dict[str, str] = {}
        self.groups: dict[str, str] = {}
        self._groups_defined: set[str] = set()
        # Catalogue key -> (data file, line of the key).
        self.catalogue_keys: dict[str, tuple[str, int]] = {}
        # (source node, script path, line, uniform name, is_global)
        self.shader_param_uses: list[tuple[str, str, int, str, bool]] = []

    def prepare(self) -> None:
        """Everything a function body may refer to must exist before pass 2 runs."""
        for script in self.project.scripts.values():
            if _ACTION_REGISTRATION in script.source:
                self._declare_actions(script)
            for match in _JSON_PATH.finditer(script.source):
                self.file_node(res_to_repo_path(match.group().decode()))

    def _declare_actions(self, script) -> None:
        anchor = self.project.anchor_id(script.root)
        for const in script.root.consts.values():
            if const.value is None or const.value.type != 'dictionary':
                continue
            for pair in const.value.named_children:
                name = literal_text(script, pair.named_children[0]) if pair.named_children else None
                if not name or name in self.actions:
                    continue
                node = self.builder.add_node(make_id('input_action', name), f'input action {name}',
                                             script.path, line_of(pair), 'input_action')
                self.builder.add_edge(anchor, node, 'contains', script.path, line_of(pair))
                self.actions[name] = node

    def action_id(self, name: str | None) -> str | None:
        return self.actions.get(name) if name else None

    def group_id(self, name: str, path: str, line: int, defined: bool) -> str:
        """Node of a scene-tree group; the constant that names it is its home."""
        node_id = make_id('node_group', name)
        if name not in self.groups:
            self.groups[name] = self.builder.add_node(node_id, f'group {name}', path, line, 'group')
        elif defined and name not in self._groups_defined:
            self.builder.nodes[node_id].update(source_file=path, source_location=f'L{line}')
        if defined:
            self._groups_defined.add(name)
        return node_id

    def shader_param_use(self, source: str, path: str, line: int, uniform: str, is_global: bool) -> None:
        self.shader_param_uses.append((source, path, line, uniform, is_global))

    def file_node(self, repo_path: str) -> str | None:
        """Node id of a file: a script, a declared asset, or a JSON data file (made on demand)."""
        known = self.project.asset_id(repo_path)
        # A path that leaves the repository (`res://../../x.json`) is never a node.
        if known is not None or not repo_path.endswith('.json') or repo_path.startswith(('..', '/')):
            return known
        absolute = self.project.repo_root / repo_path
        if not absolute.is_file():
            return None
        node = self.builder.add_node(file_id(repo_path), posixpath.basename(repo_path), repo_path, 1, 'data')
        self.project.asset_ids[repo_path] = node
        self._read_catalogue(repo_path, absolute.read_text(encoding=ENCODING, errors='replace'))
        return node

    def _read_catalogue(self, repo_path: str, text: str) -> None:
        try:
            data = json.loads(text)
        except ValueError:
            return
        if not isinstance(data, dict) or len(data) < CATALOGUE_MIN_KEYS:
            return
        if not all(isinstance(value, dict) for value in data.values()):
            return
        lines: dict[str, int] = {}
        for number, line in enumerate(text.splitlines(), 1):
            match = _JSON_KEY_LINE.match(line)
            if match:
                lines.setdefault(match.group(1), number)
        for key in data:
            if _CATALOGUE_KEY.fullmatch(key):
                self.catalogue_keys.setdefault(key, (repo_path, lines.get(key, 1)))

    def data_id(self, text: str) -> str | None:
        """Node of a catalogue entry (a sound id, a translation key) named by a string in code."""
        entry = self.catalogue_keys.get(text)
        if entry is None:
            return None
        path, line = entry
        node = self.builder.add_node(make_id(path, text), text, path, line, 'data_id')
        self.builder.add_edge(self.project.asset_ids[path], node, 'contains', path, line)
        return node
