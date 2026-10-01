# Current state

2026-09-12 R4 remains `Partially Implemented`: isolated immutable
`r4-chunk-generation-request-envelope-v1` binds only Ledger.started tickets to
public Generator-v1 identity, with complete Ledger and generator snapshots.
Focused2 and sole aggregate PASS. All17 prior R4 contracts/sources/UIDs/goldens frozen.
Accepted private Ledger validation is LOCAL, never historical authenticity or wire/save authority.
No generator execution, workers, Manager or production effect.
[Archived contract and evidence](../../archive/rebaseline/R4-chunk-generation-request-envelope-v1.md).

Status: `Partially Implemented`

The next R4 work package is the complete visible slice from Seed through
generation/admission/ChunkManager to rendered terrain and safe player start.
The existing isolated request contracts do not constitute a visible world, and
R4 must not be split into further autonomous micro-contract sessions.

R1 launches `game/scripts/world/world_root.gd`: one neutral 52×48 collision
surface, spawn (0,0.1,5) and bounded local traversal. Valley construction and
fixture composition were removed. R1 verification is in
[the handoff](../../archive/rebaseline/R1-clean-shell.md).
R3 adds typed `WorldSeed`, config, signed `ChunkCoord`, `WorldAddress`,
surfaces/connectors/semantic tile descriptors, canonical chunk data and a
bounded token/ready-state lifecycle interface. Focused 186 assertions PASS;
[R3 handoff](../../archive/rebaseline/R3-world-substrate.md) defines limits and evidence.
Production generation attachment, resolver assets, queue/streaming, mutations and
actual origin rebasing remain Planned. An isolated reference-3D/mandatory-2D render spike is
Partially Implemented. Continuous player traversal passes; Compatibility
shadow-receiver pixel tests fail, while explicit Forward+/Mobile diagnostics
pass. Full backend/visual acceptance remains open. No production world content
was introduced.
Local curve math and a neutral-plane vertex/sprite test now exist as pure
presentation. They do not implement generation, rebasing or a physically
curved world. [Scope](../../archive/rebaseline/R3-curve-presentation.md).
The binding target is high-quality 2D pixel art in isometric spatial 2.5D;
Blender models and the reference-3D spike remain diagnostic/reference evidence
only. Visible Rift-energy tools, magic and effects follow the same 2D default;
logical height, collision, navigation, lighting and invisible proxies remain
valid spatial infrastructure.

The seed-based world-selection contract is `Planned` after R4. Its immutable
seed is the only source of per-world variation; preview globes are not
generation input or simulated terrain.
