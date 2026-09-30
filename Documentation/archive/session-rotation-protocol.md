# Codex session-rotation protocol

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../alpha-plan.md), [AGENTS.md](../../AGENTS.md) and
> [CLAUDE.md](../../CLAUDE.md) win; index: [archive/README.md](README.md).

Status: `Implemented` as a development-process contract. It does not imply any
gameplay milestone completion.

## Purpose

Long-running implementation is split across fresh Codex tasks to reduce stale
context and unsupported assumptions. Repository documents and current source are
the handoff truth; chat history is secondary evidence only.

## Single-writer rule

Exactly one Codex task may modify this non-Git checkout at a time. A successor
must not edit files, generate assets or run mutating tools until the predecessor
has produced a final handoff and stopped. If predecessor state is `active`,
unknown or contradictory, the successor remains read-only and records the
blocker instead of guessing. Read-only inspection may continue.

User-approved isolation clarification (2026-09-21): independent work may run in
a separate, explicit candidate/working copy when it cannot write through shared
paths or symlinks into this checkout, canonical documentation, active assets,
runtime files or common checkpoints. Such work cannot promote status, activate
assets or merge itself. One released writer serializes any later integration
into the shared checkout after fresh baseline reconciliation and scoped
evidence. This is parallel candidate preparation, not multiple writers in the
same non-Git project and not a second roadmap/task database.

## Rotation cadence

Rotate at the earliest applicable boundary:

1. completion, blocking or explicit pause of an R-phase or M-milestone;
2. completion of one substantial visible slice or at most three tightly related
   slices that share the same runtime path;
3. four hours of active work in one task;
4. context compaction that leaves evidence or scope uncertain;
5. before beginning a materially different domain.

Do not rotate during an atomic edit, backup/restore, test run or documentation
commit. Finish or safely abort that operation first. Create exactly one
successor; never fan out multiple writers.

Do not create a session for every schema, helper or micro-contract. Those are
implemented inside the owning visible slice. Rotation reduces stale context;
it must not create orchestration overhead that exceeds implementation work.

## Periodic plan-health audit

Count completed writer sessions in `progress/session-handoffs.md`. After every
8–10 completed sessions, the next successor performs one bounded audit before
its implementation slice:

- compare canonical plans with current source, project status, milestones and
  unresolved issues;
- find contradictory phase gates, stale statuses, circular dependencies and
  blockers that no longer apply;
- update only the owning source-of-truth documents and log the result;
- run no aggregate or broad runtime test solely for this audit;
- continue the planned visible slice in the same session unless a genuine
  security, save, startup or data-integrity conflict blocks it.

The audit target is 30 minutes and does not become a new autonomous milestone.
Record the handoff sequence number and the next audit window so successors do
not guess or run it repeatedly.

## Mandatory predecessor handoff

Before rotation, update the affected domain documents and the project-state,
issue, milestone, development and validation records. Append one entry to
[`progress/session-handoffs.md`](../progress/session-handoffs.md) containing:

- predecessor task ID and successor task ID when known;
- active Goal and exact phase/milestone;
- `Implemented`, `Partially Implemented`, `Planned`, `Blocked`, `Unknown` and
  `Deprecated` boundaries;
- changed files and protected files confirmed unchanged;
- tests/checks with exact results and evidence paths;
- tests and reviews not run;
- open issues, regressions, risks and rollback/checkpoint location;
- exact next smallest safe work package and its entry/exit criteria;
- confirmation that no command or file mutation remains active.

The predecessor then sends a final response and performs no more repository
mutations. It must stop the rotation-scoped Goal: mark it complete only when
that objective is achieved and blocked only when the Goal rules genuinely
allow it. Never leave an active Goal or automatic continuation behind. If an
older broad Goal cannot truthfully be completed or blocked, end and externally
archive the task after the handoff and record the unfinished broad objective;
the successor receives a new bounded Goal rather than inheriting it.

## Mandatory successor bootstrap

After the predecessor is stopped and the single-writer gate passes, the
successor must set an explicit Goal before implementation. The Goal is scoped
only through the next rotation boundary, not to indefinite full-project work.
It then reads,
in order: `AGENTS.md`, root `README.md`, `Documentation/README.md`, the master
prompt, technical paper, AI contract, clean-world plan, architecture migration
matrix, current project-state pages, open issues, latest milestone/development/
validation logs, latest session handoff and only affected domain documents.

It validates the claimed baseline against current source and focused checks.
Historical test totals, predecessor prose and a green aggregate are not proof of
unrun visual, multiplayer, target-hardware, export or human-approval gates.
After validation it continues only the next documented work package.

## Autonomous successor creation

At a rotation boundary, use the Codex task-management capability to create one
fresh task in the saved `Farming` project, local environment. Its prompt must:

- instruct it to set a rotation-scoped Goal immediately after the single-writer
  entry gate passes;
- identify the predecessor task and latest handoff entry;
- restate the single-writer entry gate;
- link the canonical documents rather than copying their full contents;
- name the exact next work package, acceptance criteria and known blockers;
- preserve player/HUD/assets/saves and all current phase boundaries;
- carry this rotation protocol forward unchanged.

If task creation is unavailable, write a complete ready-to-copy successor prompt
into the handoff, stop and request manual creation. Never silently continue in a
stale task past the rotation boundary.

## Documentation acceptance

A rotation is complete only when the predecessor handoff, canonical status,
issues, milestone log and validation log agree; the successor has a Goal; and
only one task is authorized to write. Session creation alone is not progress on
the game.

The predecessor's Goal and any attached continuation/heartbeat must be stopped
before the successor becomes the writer. The successor closes its own scoped
Goal before creating the following task, so old sessions cannot continue trying
to execute an obsolete project-wide objective.
