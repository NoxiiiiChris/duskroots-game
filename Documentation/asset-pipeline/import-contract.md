# Import and registry contract

## Explicitly authorized local Default revisions

The local `quality_v5` integration is distinct from vendor candidate promotion.
It reuses the existing stable ID and source identity after the user explicitly
requested activation. `tools/import_character_motion.py` validates the review
record, frame hashes, backup registry and absent version destinations before
copying runtime PNGs and `.gdignore` authoring parts. Original files and UID
sidecars remain preserved outside Godot. Optional `frame_durations_ms` are
positive, finite, one per frame, and retained by aliases; the builder accepts
up to 128 clips. [Review, paths, timing and restore contract](../domains/characters/animation-integration.md).

Vendor candidates below retain their separate staging and promotion gates.

## Registry entry

`game/assets/registry/assets.json` is schema version 1. Each entry is keyed as
`<category>:<stable-id>` and records:

- stable `id`, `category` and owning `domain`;
- `status`: `legacy`, `staging`, `approved` or `rejected`;
- `runtime_compatible` and storage `format`;
- frame width/height and anchor where applicable;
- canonical directions and named clips;
- frame paths, FPS and loop behavior;
- immutable style-profile ID and version;
- binding body-preset and optional multi-view reference-set IDs;
- provider operation, source-character, generated-character and job provenance.

New production output uses individual PNG sequences. Atlas and atlas-region
formats remain supported only for legacy compatibility and future controlled
imports.

## Path boundary

The Godot contract accepts paths only under the root belonging to the status:

| Status | Permitted root |
|---|---|
| `legacy` | `res://art/2d/` or `res://assets/runtime/legacy/` |
| `staging` | `res://assets/staging/` |
| `approved` | `res://assets/runtime/` |
| `rejected` | no runtime path |

Absolute paths, traversal, URI-like relative values and paths outside the
declared root fail closed. ZIP extraction accepts only `.png` and `.json` files
and resolves every member below the candidate extraction directory before
writing it.

## Canonical candidate layout

```text
game/assets/staging/<candidate-id>/
├── request.json
├── balance-before.json       # live runs only
├── jobs.json                 # live runs only
├── pixellab-export.zip       # live runs only
├── export/                   # safe extracted vendor response
├── candidate.json
├── validation.json
└── frames/
    └── <state>/<direction>/frame_NNN.png
```

A dry run writes only `request.json` and does not appear as a previewable
candidate. Imported candidates remain `staging` until explicitly promoted.
The first-slice export contains 8 idle rotation frames and 8 frames for each of
3 animations in every direction: 200 normalized PNGs total. Direction lookup
must walk parent folders until it finds the canonical direction; the filename
`frame_NNN.png` is never interpreted as a failed final direction result.

## Promotion

Promotion revalidates the candidate, copies only normalized frames to
`game/assets/runtime/characters/<asset-id>/<version>/`, rewrites registry paths,
records the reviewer and marks the staging record approved. Character promotion
fails closed unless both `--rear-head-reviewed` and `--body-preset-reviewed`
are supplied; the two acknowledgements and UTC review time are retained in
`candidate.json`. `--activate` is a separate opt-in and changes only
`active_assets.player`; stable gameplay/save IDs are not renamed.

Rejecting a candidate changes its staging status and records a reason, reviewer
and UTC review time. It does not delete source, jobs or frames. Rejected records
are excluded from runtime and the normal Asset Lab candidate list.

### Recoverable publication — 2026-09-12

`tools/pixellab/promotion.py` serializes cooperating CLI promote/reject/legacy-
import writers using an OS-owned advisory lock. Normalized reviewed frame
hashes, original/resulting candidate and registry bytes, reviewer/activation
arguments and a unique stage owner are bound in
`game/assets/registry/.promotion-pending.json` before publication starts.

Frames are copied with verified bytes into a unique hidden stage beside the
destination, then the complete directory is renamed into its immutable version
path. Approved candidate metadata precedes **the registry replacement, the
runtime-visible commit point**. A receipt at
`staging/<candidate-id>/promotion-receipt.json` is retained before removing the
pending journal. This is recoverable multi-file publication, not one atomic
filesystem transaction; intermediate states must be interpreted with the journal.

On interruption, repeat the **same** promote command with identical candidate,
reviewer, review flags and activation choice. Fresh technical validation still
runs. Only journal-bound before/after bytes and hashes are accepted; recovery
does not overwrite changed sources, a changed registry or a foreign runtime
directory. An exact completed retry is a no-op for registry/candidate/runtime.
Unexpected changes require manual review of journal/receipt and backups; do
not delete the journal or runtime directory to bypass the safety checks.
Pending work blocks other CLI publications/rejections/imports until resolved.

Only reserved incomplete atomic-write temporaries inside the unique journal-
owned stage are discarded during recovery. User assets/source files are never
deleted. Adjacent `.png.import` metadata created by Godot is allowed only for
the expected images; it is not reviewed art. Symlink paths are rejected.
Replacing the currently selected stable asset ID also requires `--activate`,
even when the registry selector string would stay unchanged.

Files are fsynced; directory fsync is used on POSIX. Tested local macOS evidence
includes injected write/rename failures and an actual process exit after the
commit point, followed by recovery. Windows lock/durability behavior, power-cut
and network-filesystem qualification remain NOT_RUN. Noncooperating external
editors must be idle; advisory locking is not an OS-wide compare-and-swap.
Reviewer identity weakness CQ-02 remains open; this change does not supply
human approval or authorize a real promotion. [Evidence](promotion-recovery.md).

## Legacy import

`registry import-legacy` reads the old manifest without modifying old art. It
preserves IDs, formats, directions, animation metadata and source provenance,
then marks every migrated record `legacy`. Missing reserved sheets remain
registered but `runtime_compatible: false`. Re-running the import preserves
non-legacy registry entries.
