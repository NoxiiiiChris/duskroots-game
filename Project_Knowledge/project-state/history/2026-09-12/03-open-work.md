# Deprecated historical record — archived 2026-09-12

This is the superseded contents of [03-open-work.md](../../03-open-work.md).
Do not use historical “current/latest” claims as present runtime evidence.
Relative Markdown links have been rebased; the original text and old results
are retained for traceability. See [archive policy](README.md).

---

# Open work

## R3 curve production integration remains open

The [local curve diagnostic](../../../../Documentation/archive/rebaseline/R3-curve-presentation.md)
now validates a flat near field, actual terrain-vertex bending and upright
sprite foot offsets. Production focus ownership, far picking, wide foundations,
curved shadow receivers/casters, smooth zoom, raster/rebase phase and combined
post-process still need explicit contracts and evidence. No curve is active in
the clean bootstrap; do not infer R3/M2 acceptance or art-production permission.

## R3 raster candidate integration remains open

The explicit `WorldPixelProjection` candidate and GPU probe now demonstrate
stable 32-PPM integer-scale diagonal sampling. Do not silently replace the
preserved smooth follow/zoom camera. Combined lighting, post-process, curve,
zoom transitions and ownership of pixel phase across rebases remain open.
Reject unrepresentable local poses; the later presentation/rebase adapter must
retain a safe pose or rebase before use. This does not release the post-R3
production-asset gate. [Evidence](../../../../Documentation/archive/rebaseline/R3-render-backend-decision.md).

## World-asset production — Planned after accepted R3 contract

The [world-asset programme](../../../../Documentation/asset-pipeline/world-asset-production.md)
requires at least 500 unique accepted semantic IDs, excluding variants and
unreviewed legacy art. First accept 100 across four review batches of at most
25, with technical, visual/Godot and explicit human acceptance; only then create
`duskroot-world-assets` through Skill-Creator. Generation uses verified GPT
Image 2.0 provenance; static-sprite environmental shaders remain visual-only,
bounded, offscreen-aware and reduced-motion capable. No production job, skill
creation or promotion has begun. R4 engineering must not wait for this line or
reintroduce population/inventory. Real-3D Rift tools/magic remain the exception.

## Mandatory clean-world transition

R0/R1/R2 are `Implemented`; R3 is next. See [R2 handoff](../../../../Documentation/archive/rebaseline/R2-no-inventory.md).
Populated-world constructors/fixtures and legacy inventory/farming are removed.
Remaining transition work is R3 typed substrate/render spike and R4 terrain/streaming.

R0-R4 in
[`Documentation/rebaseline-clean-world-plan.md`](../../../../Documentation/archive/rebaseline-clean-world-plan.md)
now precede normal product work. Required outcomes: preserve quality_v5 player,
body-rift glow and HQ-v3 HUD; remove populated valley structures/signs/plots/
props and all main-world non-player fixtures; completely remove the current
inventory/shared-storage implementation and its save/network/test coupling;
establish a clean `WorldRoot`; then implement deterministic global-coordinate
hierarchical semantic terrain with bounded chunk streaming and origin rebasing.
Perlin remains an environmental input. Every phase reads the previous
phase's logs and ends with documentation, validation and a dead-code audit.

## Character sprite generation — paused

The rejected PixelLab v1 candidate remains rejected and further PixelLab body
variants remain paused. The user explicitly resumed local Default-part
correction and integration on 2026-09-10: authored breathing and individual
left/right strikes are now active in `quality_v5`. Do not restore the old
no-Punch/transform-only assumption. New variants still require all-eight-view
review and explicit activation; see the [integration contract](../../../../Documentation/domains/characters/animation-integration.md).

Before future NPCs, monsters, animals or items are added, define category-
specific schemas, prompts and validators. Do not reuse the character validator
implicitly. The active quality_v5 player is the preserved runtime baseline;
any remaining sprite-pixel corrections are user-managed and do not block the
R0-R4 engineering transition. Audit old catalog call sites before removing any
compatibility file. The current aggregate passes; keep it green when a proven
dead compatibility file is eventually retired.

## New concept rebaseline

- Architecture v2: implement signed `WorldAddress`, multi-surface/connectors,
  semantic tile catalogue/resolver and deterministic independent random domains.
- Complete the reversible M2 reference-3D versus mandatory visible-2D/spatial-
  2.5D spike. Fix observed lighting/alignment defects; qualify high-quality
  2D pixel art independently of diagnostic bakes. Blender is reference only;
  3D is not a production environment alternative. Preserve the user-confirmed
  real-3D energy-tool/magic exception.
- Implement persistent rift portals and recurring per-visit runs with exact
  pending/active resume and idempotent claims.

M0 is `Partially Implemented` for the Rifthollow RPG direction. The species name
and discovery-led narrative boundary are fixed. Remaining concept work includes
character history, cultures, moon/stars mythology and rift-energy vocabulary.
The former objective route is absent from the prototype. See
`Duskroots_Technical_Design_Paper.md`, `Documentation/domains/` and
`Documentation/issues/open-issues.md`.

## Seed-based world selection — planned post-R4

After R4 acceptance, add a local-world catalogue around `WorldDescriptor`:
stable `world_id`, immutable seed, display name, generator version, creation
time and preview version. It creates random worlds, validates custom seeds,
loads existing worlds and requires deletion confirmation without touching
protected rebaseline or legacy saves. Preview globes are deterministic,
presentation-only seed views. PixelPlanets provenance, MIT notice, pinned commit,
project-renderer compilation and bounded preview cost are prerequisites.
Multiplayer catalogue/host/join/discovery remains `Planned` until M7.

Follow the new-design milestone order. Product M1 is `Partially Implemented`:
directional idle/walk/run/jump/sprint_jump/sit/sleep/punch, body-rift glow and the HUD framework
are implemented, while `PlayerVitalsState`, stamina rules, rift-energy gameplay,
personal progression and the first shader-generated 3D energy tool remain
`Planned`. The previous local farming foundation does not close new-design M2.

Open production work includes: connect presentation NPCs/animals to domain
behavior, add the missing manifest assets when supplied, add dedicated plant/water/harvest/emote clips and directional variants;
revalidate the completed Moosling animation task
`01a08cb9-77ff-79b0-b43b-3b33a21db9d9`, then integrate it only as a later
deterministic roaming mob after the world substrate is accepted;
add combat hit/damage rules after the implemented single-strike hooks; add localization
keys, rebinding and accessibility validation;
add audio; and replace per-prop meshes with measured instancing where profiling
justifies it.

After that pass: ENet 2–4 peer authority, replicated state, reconnect/error
handling, content systems, peaceful event validation and release QA remain open.

The full slice acceptance matrix is in `Tests/README.md` and remains open.

Deferred Duskroot style work is explicitly tracked in
`Project_Knowledge/ideas/duskroot-light-isolation/README.md`: normal maps,
cel/outline shading, volumetric fog/God Rays, Fog-of-War, storms, eerie nights,
panic treatment, animal fear and enemies.

Sprite hardening now validates atlas rectangles/playback metadata and applies
the manifest pivot. Test placements are isolated from the reusable actor. The
DR Blender namespace pass has been run through the available Blender 5.1.1 CLI
path and all current GLB files were reimported by Godot. Formal artistic review,
placement in a future generated-world or settlement template and target-
hardware profiling remain open; these exports are available for later
integration and are not silently treated as final level placement. See
`Documentation/coordination-status.md`.

The active local Default revision is in
`game/assets/runtime/characters/duskroot_default/quality_v5/`; its complete
parts and placements are preserved under `game/assets/source/` with `.gdignore`.
Dedicated farming-action art and new species/body variants remain open.

Historical note: the 2026-09-07 direct-to-manifest attempt remains
`Deprecated` evidence under `artifacts/duskroot-character-animations/`. It no
longer describes current runtime capability: dedicated directional run, jump,
sit and sleep clips and their state transitions now pass. New candidates must
use `Documentation/asset-pipeline/README.md`.

Historical note: inventory overflow/focus was hardened with a bounded scrolling item list,
fixed Close/status controls and focus restoration after transfers. Fine crops
reuse the matching harvest icons. Shift-click now transfers up to one authored stack through the existing
authority validation. That entire UI/domain path is now `Deprecated`; category,
sorting and quick-stack work must not continue before R2 removes it. Direct `.blend` import is
disabled; use Claude's documented GLB exports once their integration contract
is available.

Shared sleep readiness is implemented in the domain and exercised with 2–4
actors. M7 must bind trusted network presence/disconnects and replicate this
transient readiness to player UI; these tests are not ENet session acceptance.
