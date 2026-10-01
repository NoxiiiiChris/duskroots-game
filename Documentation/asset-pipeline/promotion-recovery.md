# CQ-01 recoverable promotion — 2026-09-12

Status: `Implemented` for the cooperating local CLI publication contract;
platform/power-loss qualification `Unknown`. No active asset was promoted.

## Source and behavioral change

The [Sol audit](../audits/2026-09-12-code-quality.md) found three independent
persistent mutations with no retry protocol. The new
[publication module](../../tools/pixellab/promotion.py) supplies a journal,
OS-owned writer lock, immutable hash-verified runtime stage, explicit registry
commit point and retained receipt. CLI promotion delegates to it; reject and
legacy-import share the lock and refuse pending transactions. Existing review
flags, fresh validator and separate activation choice remain required.

The module never substitutes a new transaction for interrupted work. Changed
review/activation arguments, source/metadata/registry bytes, unexpected runtime
content and symlink paths fail closed. Original active selection and unrelated
registry records survive nonactivating promotion. Replacing the selected stable
ID requires explicit activation; no active art was exercised by this test.

## Verification scope

Final focused suite: **18 tests PASS**. Earlier integrated asset/aggregate run
has 26 Python PASS plus 62 focused asset / 6,149 aggregate Godot PASS; it loaded
before the last guard/test. Final combined 27-test rerun is deliberately left
to the successor under [session rotation](../archive/rebaseline/session-handoff-2026-09-12.md).

`tools/pixellab/test_promotion.py` uses isolated synthetic repositories with 200
valid 32px RGBA PNGs, 32 directional clips and the real candidate validator.
Synthetic repeated frames are test data, not artistic approval or production
animation. Coverage includes:

- failures before and after journal, owner marker, frame, candidate, registry
  and receipt writes, followed by identical retry;
- runtime-directory rename and journal-cleanup failures;
- actual child-process `os._exit(73)` immediately after registry commit,
  proving lock release and fresh-process recovery on the test host;
- source mutation during/after copy, metadata/registry/runtime tampering,
  existing foreign directories, changed reviewer/activation and symlink refusal;
- concurrent writer rejection, pending rejection/import exclusion,
  completed retry, CRLF input bytes, Godot import sidecars and owned partial
  atomic-write temporary recovery.

No exception test or green aggregate implies machine power-cut durability,
Windows/network-filesystem support or an adversarial external writer proof.
The journal is a local development record, not authenticated human approval.
Never clear it automatically after a mismatch. Operational recovery is in
[the import contract](import-contract.md#recoverable-publication--2026-09-12).

## Preservation and recovery of this code change

Pre-edit CLI and both runner files are preserved under
`/Users/christiandreger/Desktop/Duskroot_Backups/cq01-promotion-20260912.JcfpML/`.
The helper/test are additions. Active registry/styles and all protected
player/source/HUD/shader/project files were compared against the prior verified
checkpoint: **3,962 hashes unchanged**. No production journal or lock was created;
no real vendor request, active candidate promotion, user-save access or source
asset deletion occurred.

No new subagent or animation/export skill was used: this is publication-tool
engineering, not character authoring/integration. The only removed source line
was the now-unused `shutil` import in the changed CLI; unrelated dead-code
candidates remain untouched.
