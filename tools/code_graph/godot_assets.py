"""Godot files that are not scripts: shaders, scenes, resources and project.godot."""
from __future__ import annotations

import os
import posixpath
import re
from pathlib import Path

from gd_parse import GAME_DIR, res_to_repo_path
from gd_project import Project
from gd_registry import Registry
from graph_model import (ENCODING, SCORE_DIRECT, SCORE_REASONABLE, SCORE_STRONG, file_id, make_id,
                         walk_files)

PROJECT_FILE = f'{GAME_DIR}/project.godot'
# Editor plugins and the engine cache are not part of the game. Vendored code
# under game/art/vendor stays in: the game runs it.
EXCLUDED_GAME_DIRS = (f'{GAME_DIR}/addons', f'{GAME_DIR}/.godot')
ASSET_KINDS = {
    '.gdshader': 'shader',
    '.gdshaderinc': 'shader_include',
    '.tscn': 'scene',
    '.tres': 'resource',
}
SCRIPT_EXTENSION = '.gd'
# A shader parameter that no shader of the script declares is linked by name
# only while few shaders declare it; beyond that the name says nothing.
MAX_UNIFORM_CANDIDATES = 3

_COMMENT = re.compile(r'//[^\n]*|/\*.*?\*/', re.DOTALL)
_INCLUDE = re.compile(r'^[ \t]*#include[ \t]+"(res://[^"]+)"', re.MULTILINE)
_UNIFORM = re.compile(
    r'^[ \t]*(global[ \t]+|instance[ \t]+)?uniform[ \t]+\w+(?:\[\d*\])?[ \t]+(\w+)', re.MULTILINE)
_RES_PATH = re.compile(r'res://[\w./-]+')
_SHADER_PATH = re.compile(rb'res://[\w./-]+\.gdshader\b')
_SECTION = re.compile(r'^\[(\w+)\]', re.MULTILINE)
_SETTING = re.compile(r'^(\w+)=', re.MULTILINE)
SHADER_GLOBALS_SECTION = 'shader_globals'


def discover_game_files(repo_root: Path) -> dict[str, list[str]]:
    """Repo paths of the game's own files, by extension."""
    found: dict[str, list[str]] = {extension: [] for extension in (SCRIPT_EXTENSION, *ASSET_KINDS)}
    for path in walk_files(repo_root, GAME_DIR, EXCLUDED_GAME_DIRS):
        extension = os.path.splitext(path)[1]
        if extension in found:
            found[extension].append(path)
    return found


def _line_at(text: str, offset: int) -> int:
    return text.count('\n', 0, offset) + 1


def _blank_comments(text: str) -> str:
    """Remove shader comments but keep every newline, so offsets still give line numbers."""
    return _COMMENT.sub(lambda match: re.sub(r'[^\n]', ' ', match.group()), text)


class Assets:
    def __init__(self, project: Project, registry: Registry, files: dict[str, list[str]]) -> None:
        self.project = project
        self.builder = project.builder
        self.registry = registry
        self.files = files
        self.includes: dict[str, set[str]] = {}
        # Shader file -> {uniform name: line}, for local and for global uniforms.
        self.uniforms: dict[str, dict[str, int]] = {}
        self.global_uses: dict[str, dict[str, int]] = {}
        self.global_uniforms: dict[str, str] = {}

    def declare(self) -> None:
        """File nodes first: scripts and other assets link to them by path."""
        for extension, kind in ASSET_KINDS.items():
            for path in self.files[extension]:
                self._file_node(path, kind)
        if (self.project.repo_root / PROJECT_FILE).is_file():
            self._file_node(PROJECT_FILE, 'project')

    def _file_node(self, path: str, kind: str) -> None:
        node = self.builder.add_node(file_id(path), posixpath.basename(path), path, 1, kind)
        self.project.asset_ids[path] = node

    def _read(self, path: str) -> str:
        return (self.project.repo_root / path).read_text(encoding=ENCODING, errors='replace')

    def link(self) -> None:
        for extension in ('.gdshader', '.gdshaderinc'):
            for path in self.files[extension]:
                self._link_shader(path)
        for extension in ('.tscn', '.tres'):
            for path in self.files[extension]:
                self._link_paths(path, self._read(path), 'ext_resource')
        if PROJECT_FILE in self.project.asset_ids:
            self._link_project()
        for path, names in self.global_uses.items():
            for name, line in names.items():
                self.builder.add_edge(self.project.asset_ids[path], self.global_uniforms.get(name),
                                      'uses', path, line, context='global_uniform')
        self._link_shader_params()

    def _link_shader(self, path: str) -> None:
        text = _blank_comments(self._read(path))
        self.includes[path] = set()
        for match in _INCLUDE.finditer(text):
            target = res_to_repo_path(match.group(1))
            self.includes[path].add(target)
            self.builder.add_edge(self.project.asset_ids[path], self.project.asset_id(target),
                                  'imports_from', path, _line_at(text, match.start()), context='include')
        self.uniforms[path], self.global_uses[path] = {}, {}
        for match in _UNIFORM.finditer(text):
            is_global = (match.group(1) or '').startswith('global')
            table = self.global_uses if is_global else self.uniforms
            table[path].setdefault(match.group(2), _line_at(text, match.start()))

    def _link_paths(self, path: str, text: str, context: str) -> None:
        """Every `res://` path in a scene, resource or project file is a dependency."""
        for match in _RES_PATH.finditer(text):
            target = self.registry.file_node(res_to_repo_path(match.group()))
            self.builder.add_edge(self.project.asset_ids[path], target, 'imports_from', path,
                                  _line_at(text, match.start()), context=context)

    def _link_project(self) -> None:
        text = self._read(PROJECT_FILE)
        self._link_paths(PROJECT_FILE, text, 'project_setting')
        sections = list(_SECTION.finditer(text))
        for index, section in enumerate(sections):
            if section.group(1) != SHADER_GLOBALS_SECTION:
                continue
            end = sections[index + 1].start() if index + 1 < len(sections) else len(text)
            for setting in _SETTING.finditer(text, section.end(), end):
                name, line = setting.group(1), _line_at(text, setting.start())
                node = self.builder.add_node(make_id(PROJECT_FILE, 'shader_global', name),
                                             f'global uniform {name}', PROJECT_FILE, line, 'global_uniform')
                self.builder.add_edge(self.project.asset_ids[PROJECT_FILE], node, 'contains',
                                      PROJECT_FILE, line)
                self.global_uniforms[name] = node

    # ---------------------------------------------------------- shader parameters

    def _link_shader_params(self) -> None:
        """`set_shader_parameter("x", ..)` -> the uniform `x` of a shader the script uses."""
        reachable = {path: self._shaders_of(script) for path, script in self.project.scripts.items()}
        declaring: dict[str, list[str]] = {}
        for shader, names in self.uniforms.items():
            for name in names:
                declaring.setdefault(name, []).append(shader)
        for source, path, line, name, is_global in self.registry.shader_param_uses:
            if is_global:
                target = self.global_uniforms.get(name)
                if target is None:
                    self.builder.warnings.append(f'{path}:{line} global shader parameter "{name}" is not in project.godot')
                self.builder.add_edge(source, target, 'references', path, line, context='global_uniform')
                continue
            everywhere = declaring.get(name, [])
            own = [shader for shader in everywhere if shader in reachable[path]]
            if not everywhere:
                self.builder.warnings.append(f'{path}:{line} shader parameter "{name}" is declared in no shader')
            elif own:
                score = SCORE_DIRECT if len(own) == 1 else SCORE_STRONG
                for shader in own:
                    self.builder.add_edge(source, self._uniform_node(shader, name), 'references',
                                          path, line, score, 'shader_param')
            elif len(everywhere) <= MAX_UNIFORM_CANDIDATES:
                for shader in everywhere:
                    self.builder.add_edge(source, self._uniform_node(shader, name), 'references',
                                          path, line, SCORE_REASONABLE, 'shader_param')

    def _shaders_of(self, script) -> set[str]:
        """Shaders a script (or a script it inherits from) names, with their includes."""
        pending = []
        for ancestor in self.project.chain(script.root):
            pending += [res_to_repo_path(match.group().decode())
                        for match in _SHADER_PATH.finditer(ancestor.script.source)]
        seen: set[str] = set()
        while pending:
            shader = pending.pop()
            if shader not in seen:
                seen.add(shader)
                pending.extend(self.includes.get(shader, ()))
        return seen

    def _uniform_node(self, shader: str, name: str) -> str:
        line = self.uniforms[shader][name]
        node = self.builder.add_node(make_id(shader, 'uniform', name), f'uniform {name}', shader, line, 'uniform')
        self.builder.add_edge(self.project.asset_ids[shader], node, 'contains', shader, line)
        return node
