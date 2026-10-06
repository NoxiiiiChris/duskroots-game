# Code graph

`graphify-out/graph.json` is a knowledge graph of the project (user decision
2026-10-02). Graphify (`graphifyy`, unmodified) parses the Python and shell
tools; this package adds the game (scripts, classes, functions, signals,
groups, input actions, shaders with their uniforms, scenes, resources, data
ids, tests), the links between tools and game, and the binding documents. The
output is generated, ignored by git and exists per checkout. Everything in a
build is deterministic and local: GDScript through tree-sitter, scenes,
resources and shaders through patterns, no language model.

## Build

`uv run tools/code_graph/build.py` (about 15 s). A SessionStart hook
(`.claude/settings.json`) runs it in the background; run it yourself after a
work package that adds, renames or removes files, classes, functions or
signals. Do not run `graphify update` or `graphify extract`: a plain update
drops the data and document nodes until the next build. The build prints the
warnings it finds (a shader parameter no shader declares, a global shader
parameter missing in `project.godot`, an id clash); `--warnings` lists all.

Install on a new machine: `uv tool install graphifyy` (CLI `graphify`); `uv`
resolves the build's own dependencies. No Graphify hook, skill, MCP server or
Graphify LLM extraction is used.

## Query

`graphify explain "<name>"` (a class, `file.gd`, `func()`, `signal x`,
`group x`, `input action x`, a sound id, a shader, a document),
`graphify affected "<name>"` (who depends on it),
`graphify path "<A>" "<B>"` (add `--undirected` if no directed path exists),
`graphify query "<question>" --budget <tokens>`.

The graph answers "who uses or depends on X". For string literals, comments
and files you already know, plain search is cheaper. Never load `graph.json`
or `GRAPH_REPORT.md` into a model's context. The graph locates code; it does
not replace reading the code before an edit.

## Reading an answer

`EXTRACTED` is stated in the code; on a document statement (`doc_statement`,
`doc_concept`) it means the document says so, as read by a model. `INFERRED`
is a best match, to confirm in the code before relying on it: a type taken
from a uniquely named member (0.85), a method or shader parameter matched by a
unique name (0.75), a shader parameter with one (0.95) or several (0.85)
shaders in reach. Two nodes share one edge, so of several relations between
them only the strongest shows (a lambda connected to a signal shows as its
listener).

Outside the graph: node paths and resource paths built from strings at
runtime, group and action names passed through variables, `get("x")` access,
calls on an untyped value whose method name several classes share, and code
inside the scripts the build lists under "parse errors". An empty answer is
therefore no proof.

## Document layer

What the binding documents state (decisions, rules, phases, systems) is stored
per document in `doc_layer/` (tracked, with the document's hash). Reading a
document needs a model, so the scope is small (user decision 2026-10-06):
`Documentation/plan/`, `Documentation/architecture.md` and
`docs/pipeline/README.md`; `doc_layer.py` holds the list. A changed document is
reported as pending and simply stays out of the graph until it is read again.

The layer is refreshed only when the user asks: `build.py --docs-plan`, then
the extraction per chunk with `doc_extraction_brief.md`, then
`build.py --docs-import` (it checks the results, stores them and rebuilds).
