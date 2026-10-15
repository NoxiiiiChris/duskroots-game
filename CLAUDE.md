# Duskroots — working rules for Claude Code

Godot project `game/project.godot` with 2D-sprite-driven spatial 2.5D
presentation. The binding plan is the roadmap `Documentation/alpha-plan.md`
(generated from `Documentation/roadmap/roadmap.json`, never edited by hand);
decisions and specifications are in `Documentation/plan/`, the current state in
`STATE.md`. On conflict the latest explicit user decision wins.

## Commands

- Full suite: `python3 tools/check.py` (headless import + `game/tests/`), only on
  the user's instruction and once before the closed Playtest. It imports
  first: never run it while the Godot editor is open on the checkout.
- One test: `.tools/Godot.app/Contents/MacOS/Godot --path game --headless
  --script res://tests/<test>.gd` (after `--headless --editor --import --quit`
  when a class was added).
- Engine: `.tools/Godot.app` is Godot 4.6-stable built from source with the
  patches in `tools/perf/` (`python3 tools/perf/build_patched_godot.py`; the
  build lives in `~/godot-build`, the official 4.5.2 stays as
  `.tools/Godot-4.5.2.app`; `Documentation/plan/performance.md`, package 6e).
  Frame readings in a window only while the display is awake.
- Roadmap: `python3 tools/roadmap/build_roadmap.py` (`--check`, `--notes`,
  `--desktop` for the user's page `~/Desktop/Duskroot-Roadmap.html`).
- Code graph: `uv run tools/code_graph/build.py`.

## Communication

- Chat with the user in **German**. Code, comments, commits and docs are
  **English**.
- **Ask, don't decide.** Open design, gameplay, art or scope questions go to
  the user, batched via AskUserQuestion, never as prose and never settled by a
  subagent. Destructive or irreversible changes are asked first.
- Answers: a small task gets the result plus a short validation. Context and
  agent reports only for large or risky tasks.

## Hard rules

- **Git:** one branch or worktree per phase, a commit per work package. Merge
  into `main` only after the user says so. Several machines share the private
  GitHub remote `origin`: fetch and read the status before work, push the
  branch after every commit and `main` after every merge into it (no commit
  stays local only), one machine per branch at a time; never
  force-push, hard-reset, clean, rewrite history or tag without an explicit
  order (`Documentation/development/git-workflow.md`).
- **Preserve physics, movement and input** unless the user asked for the change.
- **Saves:** never overwrite, delete or silently migrate a player's saves;
  worlds the game can no longer load are listed and left untouched.
- **Approved assets** are never overwritten in place: a change is a new
  reviewed version with a dated backup outside `game/`.
- **World data:** no global float32 transforms as persistent world addresses;
  never reroll the overworld topology or an active dungeon run during
  streaming, revisit, reconnect or save/load.
- **Art integration fails closed.** Passing tests or a new skill do not
  authorize swapping active art; the gates are in
  `.claude/rules/art-and-creatures.md`. No duplicate Godot imports or UIDs, no
  bulk deletion of directories.
- **One asset path:** the Blender pixel pipeline (`docs/pipeline/README.md`,
  `tools/blender_pixel/`, player `rifthollow`). Sprite-Fusion, PixelLab and the
  2D part-based pipeline are archived; their documents are historical only.
- **Creatures:** the direction, locomotion quality and world contact rules bind
  every mob, Ancient and player character (same rules file).
- **No screen filter:** post-processing is rebuilt later as real
  post-processing, never as a UI overlay.
- **Nothing is deleted without a usage check** (graph or search). Dead code
  goes in the package that replaces it.
- **Security:** secrets stay outside the repository, external input is
  validated, and anything unclear fails closed.

## Code standards

1. Search before building: extend existing helpers, classes, autoloads and
   patterns; no parallel implementation of an existing concept.
2. GDScript files beyond ~600 lines are split by responsibility.
3. No magic numbers: tuning values are named constants or `@export`s.
4. Multiplayer-ready: serialisable state, simulation separate from
   presentation, no hidden local-only global state.
5. New code is typed: a new script gets a `class_name`; new members,
   parameters and return values get a declared type. Existing code is not
   retyped.
6. Performance is measured once, between the closed Playtest (A9) and the alpha
   release; no per-change checks. A world start has no deadline (user
   2026-10-09).
   Optimisations never lower image quality.

Before each commit, check the diff yourself against these rules and the hard
rules above.

## GodotPrompter

Before implementing or changing a Godot system (UI, shaders, tweens, input,
threads, saves, multiplayer and the like), check for a matching
`godot-prompter:*` skill and invoke it; subagents writing Godot code do the
same. The skill informs how something is built: the rules in this file and the
user's decisions win on conflict. State the pattern picked and the alternative
rejected in the result.

## Orchestration

The main session orchestrates: it splits the task, writes the briefings,
checks every result, makes the architecture and security decisions and writes
security-critical code itself. Roles (`.claude/agents/`):

- **explorer** (cheapest model): search, call sites, inventories, summaries;
  read-only.
- **implementer** (middle model): a clearly specified change in named files,
  with the affected tests.
- **reviewer** (middle model): a focused diff review against the briefing.
- **godot_auditor** (cheapest model): a read-only audit of one code area
  against the GodotPrompter skills the briefing names.
- **godot_verifier** (middle model): tries to refute each audit finding in the
  code; a finding counts only after this pass.

Rules:

- Delegate only a clearly bounded part with an unambiguous result. What fits
  into one pass of its own, the orchestrator does itself.
- Every briefing states the goal, the files, the limits (what is not touched),
  the acceptance criteria and the short output format.
- Subagents return condensed results, never raw files.
- The orchestrator checks every implementer result before it counts as done.
- Auth, secrets, data migrations and destructive operations are never
  delegated to a cheaper model. Subagents never commit or change git state,
  never integrate art or imports, never change physics, movement or input,
  and never make design decisions.
- Models are set in one place, the model map of the `workflow-core` mod
  (`~/mods/workflow-core/README.md`); it also limits parallel subagents to
  two and shows the usage per turn (`/workflow-usage` for the days).
- Parallel sessions on every machine coordinate through the mod
  `duskroot-coord`: read its board and claim the package's areas at the start,
  take the lock `measuring` for a measuring window, and never work around a
  refusal; ask that session or the user
  (`Documentation/development/git-workflow.md`, "Coordinating parallel sessions").

## Working lean

**Context.** Use a targeted search, a targeted read or a targeted graph query
instead of whole files or chains of documents. What was read in this session
is not loaded again.

**Tests.** While working, run the tests of the affected modules and a parse
check of the changed files; that is also all that runs before a commit, a PR
and a merge (user 2026-10-10: the full suite takes far too long). The full
suite runs only on the user's instruction and once before the closed Playtest
(A9). A bug fix gets a regression test. A test that fails because it
is outdated is deleted, not repaired. No runs or captures after sub-steps.

**Documentation.** Nothing is documented after sub-steps; interim state stays
in the chat. At the end of a larger section (feature done, milestone reached)
or on instruction, update in one pass, and only for real changes to
architecture, API, schema, setup or binding decisions:
`Documentation/roadmap/roadmap.json` (then run the roadmap build), the
matching `Documentation/plan/*.md`, `docs/pipeline/README.md` for pipeline
changes, and `STATE.md` (at most 60 lines). Progress logs, domain pages and
the graph's document layer are updated only when the user asks. After a merge
into `main`, refresh the user's page with `--desktop`.

**Phase start and end.** At the start of a phase read the user's notes with
`--notes` and raise what concerns the work; a note is not an approval. At the
end of a phase run the `duskroot-audio` skill's check against
`Documentation/audio/sfx-backlog.md`; open sounds are asked, not decided.

## Code graph

`graphify-out/` is a generated graph of game, tools and binding documents; a
SessionStart hook refreshes it. Rebuild after adding, renaming or removing
files, classes, functions or signals. Use it for "who uses or depends on X"
and the reach of a change (`graphify explain|affected "<name>"`,
`graphify path "<A>" "<B>"`, `graphify query "<question>" --budget <tokens>`);
use plain search for string literals, comments and files you already know.
Never read `graph.json` or `GRAPH_REPORT.md` into the context and never run
`graphify update` or `graphify extract`. An empty answer is no proof;
`INFERRED` edges are confirmed in the code.

## Load on demand

| Topic | File |
|---|---|
| Creature and art rules (loaded with matching files) | `.claude/rules/art-and-creatures.md` |
| Pipeline state and decisions | `docs/pipeline/README.md` |
| Git across machines, setting up a machine | `Documentation/development/` |
| Code graph details and the document layer | `tools/code_graph/README.md` |
| Retired setup (Codex era) | `.claude/archive/codex-legacy/` |
