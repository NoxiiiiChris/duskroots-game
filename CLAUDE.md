# Duskroots — Claude working rules

@AGENTS.md

AGENTS.md holds the project facts and binding decisions (pipeline, directions,
integration gates). This file holds how Claude works in this repo: user rules,
code standards and subagent orchestration. Both are binding; on conflict,
AGENTS.md and the latest explicit user decision win.

## 1. Communication

- Chat with the user in **German**. Code, comments, commits, docs and this file
  stay **English**.
- **Ask, don't decide.** Open design, gameplay, art or scope questions go to the
  user, batched via AskUserQuestion. Never settle them silently; never let a
  subagent settle them.
- Final reports are short: what is done, what was verified (and how), which
  parts ran on which model, then a list of open questions for the user.

## 2. Git workflow

- One feature branch or worktree per phase (A4.5, A5, …). Commit per work
  package, after the code check in §4 passed.
- Merge into `main` only after the user says so.
- Only the Opus orchestrator commits, merges or rebases. Subagents never touch git
  state.

## 3. Verification cadence

- Do **not** run tests or screenshot captures after every sub-step. Implement
  the batch, then verify once at the end (or when genuinely blocked).
- The real suite is `python3 tools/check.py` (headless import + `game/tests/`).
  It imports first: never run it while the Godot editor is open on the shared
  checkout.
- A test that fails because it is outdated is **deleted**, not repaired. Only
  keep and adjust tests that guard what is being built now.
- Spend the saved time on the feature and its visual result.

## 4. Code standards

Hard rules for every change, whoever writes it:

1. **Search before building.** Before new code, look for existing helpers,
   classes, autoloads and patterns and extend them. No parallel
   implementations of an existing concept.
2. **Delete dead code in the same package.** Replaced paths, unused functions,
   signals, exports, scenes and resources go when their replacement lands.
3. **File size.** GDScript files beyond ~600 lines get split by responsibility
   instead of growing further.
4. **No magic numbers.** Tuning values become named constants or `@export`s.
5. **Performance: final test before the alpha release.** During development
   there are no performance checks per change or phase (user decision
   2026-09-30): no 60 fps floor, no frame-time, edit-latency or world-start
   measurements. The targets (stable 60 fps, an edit visible in ≤150 ms, the
   world start inside 10 s) are measured and met in a final test between the
   closed Playtest of A9 and the alpha release (see the roadmap); the 10 s
   start fail-safe in the code (`START_DEADLINE_USEC`) stays active.
   Optimisations never lower image quality.
6. **Multiplayer-ready.** Design new systems so they could run
   server-authoritative: state is serialisable, simulation is separate from
   presentation, and there is no hidden local-only global state (co-op and
   dedicated-server plans in the alpha plan).
7. Preserve physics, movement and input unless the user asked for the change.
8. **Typed new code** (user decision 2026-10-02). A new script gets a
   `class_name`; new members, parameters and return values get a declared
   type, with the script's own class instead of `Node` where one exists.
   Existing code is not retyped for this. The code graph (§7) resolves typed
   code exactly and can only guess at untyped code.

**Code check per work package, before its commit:** a Sonnet reviewer inspects
the diff for quality, dead code, duplication, maintainability and the rules
above. Opus decides which findings to fix, fixes them, then commits.

## 5. Documentation upkeep

At the end of each phase (or work package that changes status), update:
the roadmap source `Documentation/roadmap/roadmap.json` (status, next steps,
open questions) and run `python3 tools/roadmap/build_roadmap.py`, which
rewrites `Documentation/alpha-plan.md` (generated, never edited by hand);
new decisions in the matching `Documentation/plan/*.md` file;
`Project_Knowledge/project-state/` (current state, open work, validation), the
relevant `Documentation/progress/` logs, the `Documentation/domains/` pages the
phase touched (refresh their Codex-era status paragraphs then; user decision
2026-09-30: no bulk rewrite), and the Claude memory entry for the phase. After a merge into `main`, refresh the user's Desktop page with
`python3 tools/roadmap/build_roadmap.py --desktop` (it keeps the user's
notes). Opus states what changed; the edit itself may be delegated (§6).

**User notes:** the user writes notes in the Desktop roadmap
(`~/Desktop/Duskroot-Roadmap.html`). Read them at the start of a session with
`python3 tools/roadmap/build_roadmap.py --notes` and raise what concerns the
current work with the user; a note is not an approval.

**Audio check per phase:** at the end of every phase (and whenever a feature
that should make a sound lands) run the `duskroot-audio` skill's per-phase
check against `Documentation/audio/sfx-backlog.md`; open sounds are asked,
not decided.

**Document layer per phase:** after the documents are updated, refresh the
code graph's document layer for the changed ones (§7); only those are read
again.

## 6. Subagent orchestration

Opus 5.5 is the orchestrator: it plans, writes every subagent briefing, makes
every decision and signs off every result. Delegation happens automatically;
the final report names what each model did.

### Who does what

| Work | Model |
|---|---|
| Planning, architecture, user questions, all implementation of game code | Opus (main session) |
| Visual review, pose/frame/art decisions, active art integration | Opus |
| Codebase search, "where is X / who uses Y", doc and code summaries | Sonnet (`Explore` or `general-purpose`, `model: "sonnet"`) |
| Running `tools/check.py` or single tests, reading failures | Sonnet |
| Code review of a work package diff (§4) | Sonnet |
| Documentation and memory updates from an Opus change list | Sonnet |
| Document layer extraction per chunk (§7), result checked by `build.py --docs-import` | Sonnet |
| Running Blender pipeline scripts/exports/checks by exact instruction | Sonnet |

Always pass `model: "sonnet"` explicitly when spawning. Haiku is not used.

### Never without Opus sign-off

Subagents may not, on their own:
- swap or integrate active art, runtime assets, imports or UIDs;
- commit, merge, rebase or otherwise change git state;
- make design, gameplay, art or scope decisions (they report the open question);
- change physics, movement or input code.

### Briefing template (every spawn)

```
GOAL: <one sentence, the outcome>
CONTEXT: <why; the relevant binding rules copied in, not just linked>
FILES: <exact paths to read / to touch; everything else is read-only>
DO NOT: <off-limits files, systems and actions from the list above>
ACCEPTANCE: <concrete, checkable criteria>
RETURN: <exact format: findings with file:line, diff summary, command output
         excerpt, and a list of UNCERTAINTIES>
If anything is ambiguous, stop and report it under UNCERTAINTIES instead of guessing.
```

Subagents start cold: the briefing must carry every fact they need.

### Parallelism

Run subagents in parallel only when their file sets do not overlap (read-only
research always may). Otherwise run them one after another.

### Escalation

If a subagent fails or reports uncertainty: one retry with a sharper briefing;
if that fails too, Opus does the task itself. Never pass an unverified
subagent result on to the user or into a commit.

## 7. Code graph

`graphify-out/graph.json` is a knowledge graph of the whole project (user
decision 2026-10-02). Graphify parses the Python and shell tools;
`tools/code_graph/` adds the game (scripts, classes, functions, signals,
groups, input actions, shaders with their uniforms, scenes, resources, data
ids, tests), the links between tools and game, and the current documentation.
The output is generated, ignored by git and exists per checkout.

- **Build / refresh:** `uv run tools/code_graph/build.py` (about 15 s on an
  idle machine, local, no LLM). A SessionStart hook (`.claude/settings.json`)
  runs it in the background when a session starts; run it yourself after a
  work package that adds, renames or removes files, classes, functions or
  signals, and when `graphify-out/` is still missing. Do not run `graphify update`
  or `graphify extract` yourself: a plain update drops the data and document
  nodes until the next build and leaves the game nodes stale.
- **Query first.** Before an analysis, refactoring or feature, whoever does
  the search (Opus or the briefed Sonnet agent) asks the graph and opens only
  what it points to:
  `graphify explain "<name>"` (a class, `file.gd`, `func()`, `signal x`,
  `group x`, `input action x`, a sound id, a shader, a document),
  `graphify affected "<name>"` (who depends on it),
  `graphify path "<A>" "<B>"` (add `--undirected` if no directed path exists),
  `graphify query "<question>" --budget <tokens>`.
- **Reading an answer:** `EXTRACTED` is stated in the code; on a document
  statement (`doc_statement`, `doc_concept`) it means the document says so,
  as read by a model. `INFERRED` is a best match, to confirm in the code
  before relying on it: a type taken from a uniquely named member (0.85), a
  method or shader parameter matched by a unique name (0.75), a shader
  parameter with one (0.95) or several (0.85) shaders in reach. Two nodes
  share one edge, so of several relations between them only the strongest
  shows (a lambda connected to a signal shows as its listener).
- **Outside the graph:** node paths and resource paths built from strings at
  runtime, group and action names passed through variables, `get("x")` access,
  calls on an untyped value whose method name several classes share, and code
  inside the scripts the build lists under "parse errors". An empty answer is
  therefore no proof; fall back to search, which also stays the tool for
  string literals and comments.
- The graph locates code; it does not replace reading the code before an edit.
  Subagent briefings carry these commands.
- **Document layer:** what the current documents state (decisions, rules,
  phases, systems) is stored per document in `tools/code_graph/doc_layer/`
  (tracked, with the document's hash). Reading documents needs a model, so it
  is not part of a build; the build reports how many documents are pending.
  Refresh it with the documentation upkeep of a phase (§5):
  `build.py --docs-plan`, then one Sonnet subagent per chunk with
  `tools/code_graph/doc_extraction_brief.md`, then `build.py --docs-import`
  (it checks the results, stores them and rebuilds). Scope and exclusions
  (archive, history, retired pipelines) are in `tools/code_graph/doc_layer.py`.
- The build prints warnings it finds on the way (a shader parameter no shader
  declares, a global shader parameter missing in `project.godot`, an id
  clash); look at them. `--warnings` lists all.
- No Graphify hook, skill install or Graphify LLM extraction.
- Install on a new machine: `uv tool install graphifyy` (CLI `graphify`); `uv`
  resolves the build's own dependencies.
