# Decisions

- R2 replaces obsolete tests with strict runtime-source/InputMap/UI/schema
  absence, minimal authority/clock, save safety and bounded ENet loopback
  coverage. Capture runners write a `latest` location and phase archives are
  explicit, preventing later regression runs overwriting prior phase evidence.

- R1 moves wall/occlusion test fixtures into isolated test-created colliders,
  preserving blocked-motion coverage without production houses. Source/tree
  absence, real traversal and captures jointly prove the clean-world boundary.

- R0 uses explicit-input SHA-256 snapshots outside Godot imports. Restore must
  target a new external directory and verify before/after copy; never overwrite
  user saves or the live project wholesale. Fresh register failure supersedes
  historical PASS without changing approval hashes or sprite pixels.

- Test behavior and failure cases, not implementation details.
- Separate source inspection, automated checks, builds, visual acceptance and
  live multiplayer acceptance.
- No milestone closes without validation evidence and updated records.
- Every implementation phase ends with a scoped dead-code/call-site audit.
  Focused tests, diagnosis and one justified rerun share 15 minutes per runtime
  slice; a complete phase gate has 45 minutes. Run a whole-project regression
  only at phase completion, shared runtime integration or a central save/
  authority change. Obsolete tests are replaced by new-contract tests, not
  weakened to pass.
- On budget expiry, record `FAIL`, `BLOCKED` or `NOT_RUN` and continue unless a
  genuine security, save, startup or data-integrity failure exists.
- Every runtime slice requires visible/startable evidence; pure contracts,
  hashes and documentation do not count as visible progress.
- Animation-tool validation is reported independently from active-asset/runtime
  acceptance. Hash/metadata checks and portable playback cannot certify every
  pose, world stride, state transition or human art judgment.
- Architecture-v2 keeps stable requirement IDs: `GEN-*`, `SAVE-*`, `HEIGHT-*`,
  `LIGHT-*`, `ART-*`, `TERRAIN-*`, `DOC-*`, `DUN-*` and `PERF-*`.
- Validation outcomes are `PASS`, `FAIL`, `NOT_RUN` or `BLOCKED`; future tests
  remain `Planned`. Static, runtime, visual and target-hardware evidence are not
  interchangeable.
- Asset counts use accepted unique semantic registry IDs only. Technical raster
  PASS, agent visual review, human acceptance, runtime integration and gameplay
  acceptance remain distinct evidence layers.
