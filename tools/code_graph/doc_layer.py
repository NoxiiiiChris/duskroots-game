"""The document layer: what the current documentation says, as graph nodes.

Reading documents needs a language model, so it is not part of a normal build.
Sonnet subagents extract each document once (see doc_extraction_brief.md); the
checked result lives in `doc_layer/<document path>.json` with the document's
hash, is tracked in git, and every build merges the entries that still match
their document. A changed document is reported as pending until it is re-read.
"""
from __future__ import annotations

import hashlib
import json
import shutil
from pathlib import Path

from crosslinks import Crosslinks
from gd_parse import GAME_DIR
from gd_project import Project
from graph_model import (ENCODING, EXTRACTED, INFERRED, READ_BY_MODEL, SCORE_EXTRACTED, SCORE_STRONG,
                         GraphBuilder, file_id, make_id, walk_files)

LAYER_DIR = 'tools/code_graph/doc_layer'
STAGING_DIR = 'graphify-out/doc_staging'
BRIEF_PATH = 'tools/code_graph/doc_extraction_brief.md'
DOCUMENT_EXTENSION = '.md'
LAYER_EXTENSION = '.json'
PLAN_PATTERN, RESULT_PATTERN = '*.todo.json', '*.result.json'
# One subagent reads about this much; a longer document gets a chunk of its own.
CHUNK_WORDS = 14_000
# Directories whose Markdown is not current project documentation: retired or
# historical documents (AGENTS.md: "historical evidence only"), third-party
# files, other checkouts, generated output.
EXCLUDED_DOC_DIRS = (
    '.git', '.claude', '.tools', 'MCPs', 'Claude outputs', 'graphify-out', 'build', 'artifacts',
    'audio_review', 'visuals_v2_review', 'concept-art', 'promo',
    'Documentation/archive',
    # PixelLab and Sprite-Fusion era contracts, image-generation prompts and the
    # 2026-09-12 audit: not needed for programming (user decision 2026-10-02).
    'Documentation/asset-pipeline', 'Documentation/prompts', 'Documentation/audits',
    'Project_Knowledge/project-state/history',
    'Project_Knowledge/project-state/snapshots',
    # game/art/README.md: 2d is legacy runtime art, 3d is retained diagnostic evidence.
    f'{GAME_DIR}/.godot', f'{GAME_DIR}/addons', f'{GAME_DIR}/assets', f'{GAME_DIR}/art/2d',
    f'{GAME_DIR}/art/3d', f'{GAME_DIR}/art/vendor',
)
EXCLUDED_DIR_NAMES = ('node_modules', '__pycache__')
# Codex-era documents, not maintained since 2026-09-23, and this tool's own brief.
EXCLUDED_FILES = (
    'Duskroots_Technical_Design_Paper.md',
    'Farming_Game_Master_Prompt.md',
    'Documentation/ai-development-contract.md',
    BRIEF_PATH,
)
NODE_KINDS = ('decision', 'rule', 'phase', 'system', 'feature', 'entity', 'tool', 'asset',
              'open_question')
# Decisions and rules are Graphify 'rationale' nodes, everything else a 'concept'.
RATIONALE_KINDS = ('decision', 'rule')
RELATIONS = ('part_of', 'requires', 'supersedes', 'rationale_for', 'implements', 'references',
             'conceptually_related_to')
CONFIDENCES = (EXTRACTED, INFERRED)
MAX_LABEL_LENGTH = 120
MAX_NOTE_LENGTH = 300
CLASS_PREFIX, CODE_PREFIX, DOC_PREFIX = 'class:', 'code:', 'doc:'


def documents_in_scope(repo_root: Path) -> list[str]:
    return [path for path in walk_files(repo_root, '', EXCLUDED_DOC_DIRS, EXCLUDED_DIR_NAMES)
            if path.endswith(DOCUMENT_EXTENSION) and path not in EXCLUDED_FILES]


def _sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def _layer_file(repo_root: Path, document: str) -> Path:
    return repo_root / LAYER_DIR / f'{document}{LAYER_EXTENSION}'


def _valid_entry(repo_root: Path, document: str) -> dict | None:
    """The stored extraction of a document, if it was made from the current text.
    An unreadable file (a merge conflict) leaves the document pending."""
    try:
        entry = json.loads(_layer_file(repo_root, document).read_text(encoding=ENCODING))
    except (OSError, ValueError):
        return None
    if not isinstance(entry, dict) or entry.get('sha256') != _sha256(repo_root / document):
        return None
    return entry


def pending_documents(repo_root: Path) -> list[str]:
    return [document for document in documents_in_scope(repo_root)
            if _valid_entry(repo_root, document) is None]


# ---------------------------------------------------------------- extraction plan

def write_plan(repo_root: Path, project: Project) -> list[dict]:
    """Split the pending documents into chunks for the extraction subagents."""
    staging = repo_root / STAGING_DIR
    if any(staging.glob(RESULT_PATTERN)):
        raise SystemExit(f'{STAGING_DIR} holds results that are not imported: run --docs-import, '
                         'or delete the folder to discard them')
    shutil.rmtree(staging, ignore_errors=True)
    staging.mkdir(parents=True)
    (staging / 'known_classes.txt').write_text('\n'.join(sorted(project.classes)) + '\n',
                                               encoding=ENCODING)
    chunks: list[list[dict]] = []
    words_in_chunk = 0
    for document in pending_documents(repo_root):
        words = len((repo_root / document).read_text(encoding=ENCODING, errors='replace').split())
        if not chunks or words_in_chunk + words > CHUNK_WORDS:
            chunks.append([])
            words_in_chunk = 0
        # The hash of the text the subagent will read: a document edited before
        # the import must stay pending.
        chunks[-1].append({'path': document, 'words': words,
                           'sha256': _sha256(repo_root / document)})
        words_in_chunk += words
    plans = []
    for number, chunk in enumerate(chunks, 1):
        plan = {
            'chunk': number,
            'of': len(chunks),
            'brief': str(repo_root / BRIEF_PATH),
            'known_classes': str(staging / 'known_classes.txt'),
            'result_path': str(staging / f'chunk_{number:02d}.result.json'),
            'documents': chunk,
        }
        (staging / f'chunk_{number:02d}.todo.json').write_text(json.dumps(plan, indent=1),
                                                               encoding=ENCODING)
        plans.append(plan)
    return plans


# ------------------------------------------------------------------------ import

def import_results(repo_root: Path) -> tuple[int, list[str]]:
    """Check the subagents' results and store them per document. Returns (stored, problems)."""
    scope = set(documents_in_scope(repo_root))
    staging = repo_root / STAGING_DIR
    problems: list[str] = []
    planned: dict[str, str] = {}
    for plan_file in sorted(staging.glob(PLAN_PATTERN)):
        for document in _documents_of(plan_file, problems):
            if isinstance(document.get('path'), str) and isinstance(document.get('sha256'), str):
                planned[document['path']] = document['sha256']
    stored = 0
    for result_file in sorted(staging.glob(RESULT_PATTERN)):
        for entry in _documents_of(result_file, problems):
            source = entry.get('source')
            if source not in scope or source not in planned:
                problems.append(f'{result_file.name}: document {source!r} is not planned or out of scope')
                continue
            line_count = len((repo_root / source).read_text(encoding=ENCODING,
                                                            errors='replace').splitlines())
            _repair_entry(entry, line_count)
            errors = _entry_errors(entry)
            if errors:
                problems += [f'{source}: {error}' for error in errors]
                continue
            layer_file = _layer_file(repo_root, source)
            layer_file.parent.mkdir(parents=True, exist_ok=True)
            layer_file.write_text(json.dumps({
                'source': source,
                'sha256': planned[source],
                'summary': entry['summary'],
                'nodes': [_only(node, ('label', 'kind', 'line', 'note')) for node in entry['nodes']],
                'edges': [_only(edge, ('from', 'to', 'relation', 'confidence', 'line'))
                          for edge in entry['edges']],
            }, indent=1, ensure_ascii=False) + '\n', encoding=ENCODING)
            stored += 1
    _drop_orphans(repo_root, scope)
    if not problems:
        shutil.rmtree(staging, ignore_errors=True)
    return stored, problems


def _documents_of(staging_file: Path, problems: list[str]) -> list[dict]:
    """The `documents` list of a plan or result file; a malformed file is a problem, not a crash."""
    try:
        documents = json.loads(staging_file.read_text(encoding=ENCODING))['documents']
    except (OSError, ValueError, KeyError, TypeError) as error:
        problems.append(f'{staging_file.name}: unreadable ({error})')
        return []
    if not isinstance(documents, list):
        problems.append(f'{staging_file.name}: "documents" is not a list')
        return []
    return [document for document in documents if isinstance(document, dict)]


def _only(item: dict, keys: tuple[str, ...]) -> dict:
    return {key: item[key] for key in keys if key in item}


def _repair_entry(entry: dict, line_count: int) -> None:
    """Fix what costs nothing to fix, so a long note or a line just past the end
    of a document does not send the whole document back to a model."""
    for item in [*_dicts(entry.get('nodes')), *_dicts(entry.get('edges'))]:
        note = item.get('note')
        if isinstance(note, str) and len(note) > MAX_NOTE_LENGTH:
            item['note'] = note[:MAX_NOTE_LENGTH - 1].rstrip() + '…'
        if _is_line(item.get('line')) and item['line'] > line_count:
            item['line'] = max(line_count, 1)


def _dicts(items) -> list[dict]:
    return [item for item in items if isinstance(item, dict)] if isinstance(items, list) else []


def _is_line(line) -> bool:
    return isinstance(line, int) and not isinstance(line, bool) and line >= 1


def _entry_errors(entry: dict) -> list[str]:
    errors: list[str] = []
    if not isinstance(entry.get('summary'), str) or not entry['summary'].strip():
        errors.append('summary missing')
    nodes, edges = entry.get('nodes'), entry.get('edges')
    if not isinstance(nodes, list) or not isinstance(edges, list):
        return errors + ['nodes and edges must be lists']
    for node in nodes:
        label = node.get('label') if isinstance(node, dict) else None
        if not isinstance(label, str) or not 0 < len(label) <= MAX_LABEL_LENGTH:
            errors.append(f'node label invalid: {label!r}')
        elif node.get('kind') not in NODE_KINDS:
            errors.append(f'node {label!r}: kind {node.get("kind")!r}')
        elif not _is_line(node.get('line')):
            errors.append(f'node {label!r}: line {node.get("line")!r}')
        elif not isinstance(node.get('note', ''), str):
            errors.append(f'node {label!r}: note is not text')
    for edge in edges:
        if not isinstance(edge, dict) or not all(isinstance(edge.get(key), str) and edge[key]
                                                 for key in ('from', 'to')):
            errors.append(f'edge endpoints invalid: {edge!r}')
        elif edge.get('relation') not in RELATIONS:
            errors.append(f'edge {edge["from"]!r} -> {edge["to"]!r}: relation {edge.get("relation")!r}')
        elif edge.get('confidence') not in CONFIDENCES:
            errors.append(f'edge {edge["from"]!r} -> {edge["to"]!r}: confidence {edge.get("confidence")!r}')
        elif not _is_line(edge.get('line')):
            errors.append(f'edge {edge["from"]!r} -> {edge["to"]!r}: line {edge.get("line")!r}')
    return errors


def _drop_orphans(repo_root: Path, scope: set[str]) -> None:
    """A stored extraction whose document left the scope has no place in the graph."""
    layer_root = repo_root / LAYER_DIR
    for layer_file in layer_root.rglob(f'*{LAYER_EXTENSION}'):
        document = layer_file.relative_to(layer_root).as_posix()[:-len(LAYER_EXTENSION)]
        if document not in scope:
            layer_file.unlink()


# ------------------------------------------------------------------------- merge

def merge_layer(builder: GraphBuilder, project: Project, crosslinks: Crosslinks) -> dict[str, int]:
    """Add every stored extraction that still matches its document to the graph."""
    repo_root = project.repo_root
    documents = documents_in_scope(repo_root)
    entries = {document: entry for document in documents
               if (entry := _valid_entry(repo_root, document)) is not None}
    concepts: dict[str, str] = {}
    for document, entry in entries.items():
        doc_node = file_id(document)
        builder.nodes[doc_node]['summary'] = entry['summary']
        for node in entry['nodes']:
            label = node['label']
            if label in project.classes:
                # A class named in a document links the document to the class itself.
                target = project.anchor_id(project.classes[label])
            else:
                # The label is the identity: the first document (by path) is the node's home.
                target = make_id('concept', label)
                if target not in builder.nodes:
                    builder.add_node(
                        target, label, document, node['line'], node['kind'],
                        file_type='rationale' if node['kind'] in RATIONALE_KINDS else 'concept',
                        note=node.get('note', ''), **READ_BY_MODEL)
                concepts[label.casefold()] = target
            builder.add_edge(doc_node, target, 'references', document, node['line'],
                             context='doc_concept', **READ_BY_MODEL)

    def resolve(endpoint: str) -> str | None:
        if endpoint.startswith(CLASS_PREFIX):
            cls = project.classes.get(endpoint[len(CLASS_PREFIX):])
            return project.anchor_id(cls) if cls is not None else None
        if endpoint.startswith(CODE_PREFIX):
            return crosslinks.resolve_path(endpoint[len(CODE_PREFIX):])
        if endpoint.startswith(DOC_PREFIX):
            path = endpoint[len(DOC_PREFIX):]
            return file_id(path) if path in documents else None
        cls = project.classes.get(endpoint)
        return project.anchor_id(cls) if cls is not None else concepts.get(endpoint.casefold())

    dropped = 0
    for document, entry in entries.items():
        for edge in entry['edges']:
            source, target = resolve(edge['from']), resolve(edge['to'])
            if source is None or target is None:
                dropped += 1
                continue
            # EXTRACTED here means the document says it, as read by a model.
            score = SCORE_EXTRACTED if edge['confidence'] == EXTRACTED else SCORE_STRONG
            builder.add_edge(source, target, edge['relation'], document, edge['line'], score,
                             'doc_statement', **READ_BY_MODEL)
    return {'documents': len(documents), 'in_layer': len(entries),
            'pending': len(documents) - len(entries), 'unresolved_edges': dropped}
