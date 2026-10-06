"""Node and edge model of the Duskroot code graph, in Graphify's node-link schema.

Graphify parses Python and shell itself. Everything Godot-side (GDScript, shaders,
scenes, resources, data) and the document layer come from this package and are
merged into the same `graphify-out/graph.json`, so one set of `graphify` commands
queries all of it.
"""
from __future__ import annotations

import json
import os
import re
import unicodedata
from pathlib import Path

ENCODING = 'utf-8'
# Marker on every node and edge this package owns; a rebuild replaces exactly these.
EXTRACTOR = 'duskroot'
# Graphify's tier for our items. It merges 'semantic' nodes that share a label and
# file on its own, which would fight our ids, so everything we add is 'ast';
# what a model read from a document is marked with `READ_BY_MODEL` instead.
ORIGIN = 'ast'
READ_BY_MODEL = {'read_by': 'model'}

EXTRACTED = 'EXTRACTED'
INFERRED = 'INFERRED'
# Confidence scores on Graphify's rubric. Below 1.0 an edge counts as INFERRED.
SCORE_EXTRACTED = 1.0   # stated in the source
SCORE_DIRECT = 0.95     # one candidate left after following what the source names
SCORE_STRONG = 0.85     # a type taken from a uniquely named member; several candidates
SCORE_REASONABLE = 0.75  # matched by a unique name only
EDGE_WEIGHT = 1.0

# Graphify keeps one edge per node pair, in either direction; the higher rank
# survives. Relations that say more than "mentions" outrank `references`.
RELATION_RANK = {
    'inherits': 9,
    'supersedes': 9,
    'calls': 8,
    'requires': 8,
    'implements': 8,
    'indirect_call': 7,
    'imports_from': 6,
    'part_of': 6,
    'rationale_for': 6,
    'method': 5,
    'contains': 5,
    'uses': 4,
    'references': 3,
    'conceptually_related_to': 2,
}

_ID_NORMALISE_ROUNDS = 6
# Graphify drops the extension from the id of these files; we follow it so our
# ids for scripts, tools and documents match the ones it builds or expects.
_STEM_ID_EXTENSIONS = ('.gd', '.py', '.sh', '.md')


def normalize_id(text: str) -> str:
    """Graphify's id normalisation (graphify/ids.py), so ids line up with its own."""
    current = text
    for _ in range(_ID_NORMALISE_ROUNDS):
        folded = unicodedata.normalize('NFKC', current.casefold())
        if folded == current:
            break
        current = folded
    current = re.sub(r'[^\w]+', '_', current, flags=re.UNICODE)
    return re.sub(r'_+', '_', current).strip('_')


def make_id(*parts: str) -> str:
    return normalize_id('_'.join(part.strip('_.') for part in parts if part))


def file_id(path: str) -> str:
    """Id of a file node. Every type outside `_STEM_ID_EXTENSIONS` keeps its
    extension, because `x.gd` and `x.gdshader` sit side by side."""
    stem, extension = os.path.splitext(path)
    return make_id(stem) if extension in _STEM_ID_EXTENSIONS else make_id(path)


def walk_files(repo_root: Path, start: str, excluded_dirs: tuple[str, ...],
               excluded_names: tuple[str, ...] = ()):
    """Repo paths of all files under `start`, sorted, without the excluded directories."""
    for directory, subdirectories, names in os.walk(repo_root / start):
        relative = Path(directory).relative_to(repo_root).as_posix()
        relative = '' if relative == '.' else relative
        subdirectories[:] = sorted(
            name for name in subdirectories
            if name not in excluded_names
            and (f'{relative}/{name}' if relative else name) not in excluded_dirs)
        for name in sorted(names):
            yield f'{relative}/{name}' if relative else name


class GraphBuilder:
    """Collects our nodes and edges and merges them into Graphify's graph.json."""

    def __init__(self) -> None:
        self.nodes: dict[str, dict] = {}
        self.edges: dict[tuple[str, str], dict] = {}
        self.warnings: list[str] = []

    def add_node(self, node_id: str, label: str, source_file: str, line: int, kind: str,
                 file_type: str = 'code', **extra) -> str:
        existing = self.nodes.get(node_id)
        if existing is not None:
            if (existing['source_file'], existing['label']) != (source_file, label):
                self.warnings.append(
                    f'id clash {node_id}: {existing["source_file"]} {existing["label"]}'
                    f' vs {source_file} {label}')
            return node_id
        self.nodes[node_id] = {
            'id': node_id,
            'label': label,
            'file_type': file_type,
            'source_file': source_file,
            'source_location': f'L{line}',
            'kind': kind,
            '_origin': ORIGIN,
            '_extractor': EXTRACTOR,
            **extra,
        }
        return node_id

    def add_edge(self, source: str | None, target: str | None, relation: str, source_file: str,
                 line: int, score: float = SCORE_EXTRACTED, context: str | None = None,
                 **extra) -> None:
        if not source or not target or source == target:
            return
        edge = {
            'source': source,
            'target': target,
            'relation': relation,
            'confidence': EXTRACTED if score >= SCORE_EXTRACTED else INFERRED,
            'confidence_score': score,
            'weight': EDGE_WEIGHT,
            'source_file': source_file,
            'source_location': f'L{line}',
            '_origin': ORIGIN,
            '_extractor': EXTRACTOR,
            **extra,
        }
        if context:
            edge['context'] = context
        key = (source, target) if source <= target else (target, source)
        current = self.edges.get(key)
        if current is None or _strength(edge) > _strength(current):
            self.edges[key] = edge

    def merge_into(self, graph_path: Path) -> dict[str, int]:
        """Replace our previous items in graph.json with the collected ones."""
        graph = json.loads(graph_path.read_text(encoding=ENCODING))
        links_key = 'links' if 'links' in graph else 'edges'
        foreign_nodes = [node for node in graph['nodes'] if node.get('_extractor') != EXTRACTOR]
        foreign_links = [link for link in graph[links_key] if link.get('_extractor') != EXTRACTOR]
        foreign_ids = {node['id'] for node in foreign_nodes}
        # A node Graphify already owns (a Python file) keeps its entry.
        own_nodes = [node for node_id, node in self.nodes.items() if node_id not in foreign_ids]
        known = foreign_ids | self.nodes.keys()
        own_links = [edge for edge in self.edges.values()
                     if edge['source'] in known and edge['target'] in known]
        graph['nodes'] = foreign_nodes + own_nodes
        graph[links_key] = foreign_links + own_links
        temporary = graph_path.with_suffix('.json.tmp')
        temporary.write_text(json.dumps(graph, ensure_ascii=False), encoding=ENCODING)
        os.replace(temporary, graph_path)
        return {
            'nodes': len(own_nodes),
            'edges': len(own_links),
            'dropped_edges': len(self.edges) - len(own_links),
        }


def _strength(edge: dict) -> tuple[int, float]:
    return RELATION_RANK.get(edge['relation'], 0), edge['confidence_score']


def strip_own_items(graph_path: Path) -> None:
    """Remove our items, so Graphify's own update starts from its own nodes only."""
    if graph_path.exists():
        GraphBuilder().merge_into(graph_path)
