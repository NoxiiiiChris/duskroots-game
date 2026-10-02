#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.10"
# dependencies = ["tree-sitter>=0.23,<0.26", "tree-sitter-gdscript>=6,<7"]
# ///
"""Build the Duskroot code graph in graphify-out/.

Graphify parses the Python and shell tools; this package adds the game
(GDScript, shaders, scenes, resources, data, tests), the links between the
two and the document layer, then lets Graphify cluster the result.

Usage:
  uv run tools/code_graph/build.py                build or refresh the graph (local, no LLM)
  uv run tools/code_graph/build.py --docs-plan    plan the extraction of changed documents
  uv run tools/code_graph/build.py --docs-import  check and store the subagents' results
Query: graphify query "..." | explain "..." | affected "..." | path "A" "B"
"""
from __future__ import annotations

import argparse
import json
import shutil
import subprocess
from collections import Counter
from pathlib import Path

import doc_layer
from crosslinks import Crosslinks
from gd_project import Project
from gd_registry import Registry
from gd_resolve import Resolver
from godot_assets import SCRIPT_EXTENSION, Assets, discover_game_files
from graph_model import ENCODING, EXTRACTED, EXTRACTOR, GraphBuilder, strip_own_items

REPO_ROOT = Path(__file__).resolve().parents[2]
GRAPH_PATH = REPO_ROOT / 'graphify-out' / 'graph.json'
GRAPHIFY = 'graphify'
# Warnings are a by-product (a shader parameter no shader declares, an id clash);
# the summary shows the first few, --warnings shows all.
SUMMARY_WARNINGS = 12


def run_graphify(*arguments: str) -> None:
    result = subprocess.run([GRAPHIFY, *arguments], cwd=REPO_ROOT, capture_output=True, text=True)
    if result.returncode != 0:
        raise SystemExit(f'graphify {" ".join(arguments)} failed:\n{result.stdout}{result.stderr}')


def load_project(builder: GraphBuilder) -> tuple[Project, dict[str, list[str]]]:
    files = discover_game_files(REPO_ROOT)
    project = Project(REPO_ROOT, builder)
    project.load(files[SCRIPT_EXTENSION])
    return project, files


def build_game_graph(builder: GraphBuilder) -> tuple[Project, dict[str, int]]:
    project, files = load_project(builder)
    project.declare_nodes()
    registry = Registry(project)
    assets = Assets(project, registry, files)
    assets.declare()
    registry.prepare()
    Resolver(project, registry).run()
    assets.link()
    foreign = [node for node in json.loads(GRAPH_PATH.read_text(encoding=ENCODING))['nodes']
               if node.get('_extractor') != EXTRACTOR]
    crosslinks = Crosslinks(project, registry, foreign)
    crosslinks.link_tools()
    crosslinks.link_documents(doc_layer.documents_in_scope(REPO_ROOT))
    return project, doc_layer.merge_layer(builder, project, crosslinks)


def summarise(builder: GraphBuilder, project: Project, merged: dict[str, int],
              documents: dict[str, int], all_warnings: bool) -> None:
    kinds = Counter(node['kind'] for node in builder.nodes.values())
    relations = Counter(edge['relation'] for edge in builder.edges.values())
    inferred = sum(edge['confidence'] != EXTRACTED for edge in builder.edges.values())
    broken = sorted(path for path, script in project.scripts.items() if script.parse_errors)
    print(f'CODE GRAPH: {merged["nodes"]} nodes and {merged["edges"]} edges ({inferred} inferred) '
          f'merged into {GRAPH_PATH.relative_to(REPO_ROOT)}')
    print('  nodes: ' + ', '.join(f'{count} {kind}' for kind, count in kinds.most_common()))
    print('  edges: ' + ', '.join(f'{count} {relation}' for relation, count in relations.most_common()))
    print(f'  documents: {documents["in_layer"]} of {documents["documents"]} in the document layer, '
          f'{documents["pending"]} pending (--docs-plan), '
          f'{documents["unresolved_edges"]} statements without a known target')
    if merged['dropped_edges']:
        print(f'  {merged["dropped_edges"]} edges dropped: an endpoint is in no graph')
    if broken:
        print(f'  parse errors in {len(broken)} scripts (parsed around them): ' + ', '.join(broken))
    warnings = list(dict.fromkeys(builder.warnings))
    shown = warnings if all_warnings else warnings[:SUMMARY_WARNINGS]
    for warning in shown:
        print(f'  warning: {warning}')
    if len(warnings) > len(shown):
        print(f'  ... {len(warnings) - len(shown)} more warnings (--warnings shows all)')


def build(all_warnings: bool) -> None:
    if shutil.which(GRAPHIFY) is None:
        raise SystemExit('graphify is not installed: uv tool install graphifyy')
    previous = GRAPH_PATH.read_bytes() if GRAPH_PATH.exists() else None
    try:
        # Graphify first, on its own nodes only; --force lets a smaller graph through
        # (deleted code), --no-cluster because clustering runs once at the end.
        strip_own_items(GRAPH_PATH)
        run_graphify('update', '.', '--force', '--no-cluster')
        builder = GraphBuilder()
        project, documents = build_game_graph(builder)
        merged = builder.merge_into(GRAPH_PATH)
        run_graphify('cluster-only', '.', '--no-label')
    except BaseException:
        # A failed build must not leave a graph that looks fine but lacks the game.
        if previous is not None:
            GRAPH_PATH.write_bytes(previous)
        raise
    summarise(builder, project, merged, documents, all_warnings)


def plan_documents() -> None:
    project, _ = load_project(GraphBuilder())
    plans = doc_layer.write_plan(REPO_ROOT, project)
    total = sum(document['words'] for plan in plans for document in plan['documents'])
    print(f'DOCUMENT PLAN: {sum(len(plan["documents"]) for plan in plans)} pending documents, '
          f'{total} words, {len(plans)} chunks in {doc_layer.STAGING_DIR}/')
    for plan in plans:
        words = sum(document['words'] for document in plan['documents'])
        print(f'  chunk {plan["chunk"]:02d}: {len(plan["documents"])} documents, {words} words')
    print(f'Brief for the extraction subagents: {doc_layer.BRIEF_PATH}')


def import_documents() -> None:
    stored, problems = doc_layer.import_results(REPO_ROOT)
    print(f'DOCUMENT IMPORT: {stored} documents stored in {doc_layer.LAYER_DIR}/, '
          f'{len(doc_layer.pending_documents(REPO_ROOT))} still pending, {len(problems)} problems')
    for problem in problems:
        print(f'  problem: {problem}')


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    parser.add_argument('--warnings', action='store_true', help='print every warning')
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--docs-plan', action='store_true',
                      help='write the extraction plan for documents that changed')
    mode.add_argument('--docs-import', action='store_true',
                      help='check and store the extraction results, then rebuild')
    arguments = parser.parse_args()
    if arguments.docs_plan:
        plan_documents()
        return
    if arguments.docs_import:
        import_documents()
    build(arguments.warnings)


if __name__ == '__main__':
    main()
