"""Links across languages: Python tools <-> game files, and documents -> code."""
from __future__ import annotations

import posixpath
import re
from pathlib import Path

from gd_parse import GAME_DIR, RES_PREFIX, res_to_repo_path
from gd_project import Project
from gd_registry import Registry
from graph_model import ENCODING, file_id

TOOL_EXTENSIONS = ('.py', '.sh')
_GAME_PATH = re.compile(rf'(?:res://|{GAME_DIR}/)[\w./-]+\.(?:gd|gdshaderinc|gdshader|tscn|tres|json)\b')
_TOOL_PATH = re.compile(r'\btools/[\w./-]+\.(?:py|sh)\b')
_CODE_PATH = re.compile(r'(?:res://)?[\w./-]+\.(?:gdshaderinc|gdshader|gd|py|sh|tscn|tres)\b')
_BACKTICKED_NAME = re.compile(r'`([A-Z]\w+)(?:\.\w+)*(?:\(\))?`')


class Crosslinks:
    def __init__(self, project: Project, registry: Registry, foreign_nodes: list[dict]) -> None:
        self.project = project
        self.builder = project.builder
        self.registry = registry
        self.repo_root: Path = project.repo_root
        # File nodes Graphify built itself (Python, shell), by repo path.
        self.tool_files = {node['source_file']: node['id'] for node in foreign_nodes
                           if node.get('source_file', '').endswith(TOOL_EXTENSIONS)
                           and node['id'] == file_id(node['source_file'])}
        self._by_basename: dict[str, set[str]] = {}
        for path in [*project.scripts, *project.asset_ids, *self.tool_files]:
            self._by_basename.setdefault(posixpath.basename(path), set()).add(path)

    def _target(self, path: str) -> str | None:
        return self.tool_files.get(path) or self.registry.file_node(path)

    def link_tools(self) -> None:
        """A game path in a tool, or a tool path in a script, is a dependency worth seeing."""
        for path, node in self.tool_files.items():
            for line, mention in self._mentions(path, _GAME_PATH):
                repo_path = res_to_repo_path(mention) if mention.startswith(RES_PREFIX) else mention
                self.builder.add_edge(node, self._target(repo_path), 'references', path, line,
                                      context='path_mention')
        for script in self.project.scripts.values():
            anchor = self.project.anchor_id(script.root)
            for line, mention in self._mentions(script.path, _TOOL_PATH):
                self.builder.add_edge(anchor, self.tool_files.get(mention), 'references',
                                      script.path, line, context='path_mention')

    def link_documents(self, documents: list[str]) -> None:
        """Each document gets a node and an edge to every file or class it names."""
        for path in documents:
            node = self.builder.add_node(file_id(path), posixpath.basename(path), path, 1,
                                         'document', file_type='document')
            for line, mention in self._mentions(path, _CODE_PATH):
                self.builder.add_edge(node, self.resolve_path(mention), 'references', path, line,
                                      context='doc_mention')
            for line, name in self._mentions(path, _BACKTICKED_NAME, group=1):
                cls = self.project.classes.get(name)
                if cls is not None:
                    self.builder.add_edge(node, self.project.anchor_id(cls), 'references', path,
                                          line, context='doc_mention')

    def _mentions(self, path: str, pattern: re.Pattern, group: int = 0):
        text = (self.repo_root / path).read_text(encoding=ENCODING, errors='replace')
        for number, line in enumerate(text.splitlines(), 1):
            for match in pattern.finditer(line):
                yield number, match.group(group)

    def resolve_path(self, mention: str) -> str | None:
        """A path as documents write it: from the repo root, from `game/`, or a bare file name."""
        if mention.startswith(RES_PREFIX):
            return self._target(res_to_repo_path(mention))
        mention = mention.lstrip('./')
        for candidate in (mention, posixpath.join(GAME_DIR, mention)):
            target = self._target(candidate)
            if target is not None:
                return target
        matches = self._by_basename.get(mention, ()) if '/' not in mention else ()
        return self._target(next(iter(matches))) if len(matches) == 1 else None
