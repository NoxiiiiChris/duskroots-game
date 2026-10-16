# Git workflow across machines

How Duskroots is developed on several machines through one private GitHub
repository. Decided by the user on 2026-10-14; the rules in
[CLAUDE.md](../../CLAUDE.md) stay binding and win on conflict. Setting up a
machine: [new-machine-setup.md](new-machine-setup.md).

## Machines and remote

| Machine | Role |
|---|---|
| macOS (main machine) | Godot editor, art, Blender pipeline, scenes, client work, most Claude sessions |
| Linux home server (Debian VM on Proxmox/Unraid) | Claude Code under the same rules as on the Mac, headless builds and tests, later the dedicated server and long runs |
| Windows (later) | client compatibility and tests; documented, not set up yet |

- Remote `origin`: the private GitHub repository
  `git@github.com:NoxiiiiChris/duskroots-game.git`, reached over SSH, default
  branch `main`. First push 2026-10-14.
- On GitHub: `main` and every branch with work not yet in `main`. Branches
  already merged stay local.
- Git LFS holds every `.blend` and `.glb` (`.gitattributes`). Earlier versions
  stay plain blobs; the history is never rewritten.

## Conventions

- Branches: `feature/<name>` for a phase or package, `research/<name>` for
  experiments. One branch per phase or package, one commit per work package.
- Worktrees live in `.claude/worktrees/<name>` (ignored).
- Commit messages: `Area: what changed` (for example
  `Performance: the evening's readings ...`), plus the co-author line of the
  tool that wrote the commit.
- Merges into `main` happen only after the user says so. No direct work on
  `main` beyond that.
- Never: force-push, `git reset --hard`, `git clean`, `git checkout -- .`,
  `git restore .`, history rewrites, tags or releases without an explicit
  order of the user.

## Start of work

1. `git status`: what is uncommitted, and whose is it? Uncommitted changes of
   someone else are never committed, stashed or discarded.
2. `git fetch --prune`.
3. Compare the branch with its remote: `git status -sb` shows ahead and
   behind.
4. Update only from a clean tree: `git pull --ff-only` on `main`,
   `git pull --rebase` on your own branch while its commits are not on the
   remote yet. A divergence that neither resolves is reported, not forced.
5. New work gets a new branch (or worktree) from the updated `main`.

## End of work

1. Run the tests of the affected modules and a parse check of the changed
   files (CLAUDE.md, "Working lean"); the full suite only on the user's word.
2. Read `git diff` yourself against CLAUDE.md.
3. Stage only the files of the task, by name.
4. No secrets, builds, saves or caches in the diff.
5. Commit, then push the branch: `git push -u origin <branch>`. After a
   merge into `main` (on the user's word), push `main` too. No commit stays
   on one machine only.
6. Check: `git status -sb` shows no ahead or behind.

## Changing machines

- Machine A commits and pushes everything before machine B starts on the same
  branch. Machine B fetches and pulls first.
- A branch is worked on by one machine and one session at a time. Parallel
  sessions use parallel branches.
- The same uncommitted state is never edited on two machines.
- Conflicts are explained from their cause and resolved with the user, never
  by overwriting one side. A conflict in an LFS file (`.blend`, `.glb`) is a
  choice of one version, asked of the user.

## Successor sessions share the worktree

A worktree costs 1.5 GB (checkout) to 2.3 GB (with the Godot cache), and new
ones ran the disk full (user decision of 2026-10-16):

- A successor session that continues the same package or phase on the same
  branch works in its predecessor's worktree: start it with `start_session`
  and `use_worktree: false` from inside that worktree.
  `hand_off_to_session` always cuts a new worktree and is not used for this.
- Before the start the predecessor commits and pushes; once the successor
  runs, the predecessor writes nothing more (one session per branch and
  folder at a time).
- The predecessor is archived only after the whole chain is done: a
  successor in its worktree is archived with it, and the shared worktree may
  go with them. Such a successor cannot be detached in the sidebar either; the
  chain moves as one.
- A new package with its own branch still gets its own worktree.

## Coordinating parallel sessions

Every session on every machine runs the mod `duskroot-coord`
(`~/mods/duskroot-coord`, user decisions of 2026-10-15). It keeps a shared
board on the branch `coord` of the remote: which session holds which branch,
files and areas, the locks on shared resources, and messages between
sessions. Before an edit, a commit, a merge into `main`, a push or a Godot or
heavy run it checks the board and refuses a conflict with the other
session's key, machine and reason.

- At the start of a work package: read the board
  (`mcp__duskroot-coord__board`) and claim the areas the package will change
  (`mcp__duskroot-coord__claim`). The first edit of a file claims it as well.
- A refusal is never worked around: ask the other session
  (`mcp__duskroot-coord__send`) or the user. Only the user allows an
  exception (`/coord-allow <glob or branch>`) or breaks a lock (`/coord-break`).
- A measuring window takes the lock `measuring` (`mcp__duskroot-coord__lock`);
  while it is held, other sessions' Godot and heavy runs on that machine are
  refused. A merge into `main` takes `merge-main` by itself; the push of `main`
  frees it.
- `STATE.md`, `Documentation/roadmap/roadmap.json` and
  `Documentation/alpha-plan.md` are shared documents: never blocked, an edit
  only names the other sessions that edit them too.
- When the store cannot be reached, new claims are refused (fails closed);
  `/coord-offline` is the user's way to work on with the last known board.
- A session that stops renewing (closed, crashed, asleep) blocks nothing after
  6 minutes; a branch merged into `main` releases its files by itself.

## What stays outside Git

Ignored by `.gitignore`: Godot caches (`.godot/`), `build/` and other export
output, logs, local saves, editor files, `.env`, keys, the production
`server.toml` (only `server.example.toml` is committed), `.mcp.json` and
Claude Code's machine-local state (`.claude/worktrees/`,
`.claude/settings.local.json`).

Not in the repository at all, so each machine needs its own copy or setup:

- secrets (the ElevenLabs key in `~/.config`, SSH keys, later the Steam Web
  API key);
- the engine build `.tools/Godot.app` (built by
  `tools/perf/build_patched_godot.py`);
- Claude Code's user-level setup: the project memory under
  `~/.claude/projects/`, the mods in `~/mods/` (`duskroot-guard`,
  `workflow-core` with the model map and the limit of two parallel
  subagents), the GodotPrompter and Codex plugins and the Codex CLI.
