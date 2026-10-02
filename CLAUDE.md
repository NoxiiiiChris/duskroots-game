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

## 7. Code graph (Graphify, trial)

Trial since 2026-10-02 (user decision): a local Graphify knowledge graph of the
**Python and shell tools** (`tools/`, `game/art/3d/tools/`). Scope is set in
`.graphifyignore`; the output `graphify-out/` is generated, ignored by git and
exists per checkout.

- **Not in the graph:** GDScript, shaders, scenes, resources, JSON data and
  all documentation (Graphify has no GDScript grammar). For game code keep
  using search and Sonnet `Explore` agents; an empty graph answer says nothing
  about game code.
- **Before** an analysis, refactoring or feature that touches the Python tools,
  whoever does the search (Opus or the briefed Sonnet agent) queries the graph
  first and opens only the files it points to:
  `graphify query "<question>"`, `graphify explain "<file or symbol>"`,
  `graphify affected "<file or symbol>"` (who depends on it),
  `graphify path "<A>" "<B>"` (add `--undirected` if no directed path exists).
- **Build / refresh:** `graphify update .` (about 10 s, local AST, no LLM
  calls). Run it when `graphify-out/` is missing (fresh worktree) or when
  `git rev-parse --short=8 HEAD` differs from "Built from commit" in
  `graphify-out/GRAPH_REPORT.md`, and after changing Python tools. After
  deleting code use `graphify update . --force`, otherwise the smaller graph
  is not written.
- The graph locates code; it does not replace reading the code before an edit.
  Subagent briefings for Python-tool work carry these commands.
- No Graphify hook, skill install or doc/image extraction (they cost tokens or
  nudge on game code); widening the scope is the user's decision.
- Install on a new machine: `uv tool install graphifyy` (CLI `graphify`).
