# Duskroots project guidance

Godot project: `game/project.godot`; project scope is this Farming directory (currently no Git repository). Follow the user's supplied Global Codex Operating Base. Load only relevant domain documentation. Do not modify unrelated active work. Root `README.md`, `Documentation/domains/`, and `Project_Knowledge/project-state/README.md` provide navigation; historical statuses are not fresh runtime evidence.

**Binding product plan (2026-09-24): [Documentation/alpha-plan.md](Documentation/alpha-plan.md)** — first Steam Playtest, phases A1-A9, many points still to be asked of the user (§13). Sprite-Fusion items 12-20 are shelved.

Canonical supplied Sprite-Fusion migration specification: [Documentation/sprite-fusion-migration.md](Documentation/sprite-fusion-migration.md). Its ordered execution remains in the existing [clean-world plan](Documentation/rebaseline-clean-world-plan.md); persistence of the specification does not itself authorize architecture, runtime, asset, provider or promotion changes.

Binding presentation decision: [Documentation/architecture.md](Documentation/architecture.md#binding-sprite-driven-presentation-architecture--2026-09-20) with domain consequences in [art and presentation decisions](Documentation/domains/art-and-presentation/decisions.md). Duskroots targets 2D-sprite-driven spatial 2.5D presentation; this accepted documentation decision is not runtime or asset implementation. The clean-world plan owns the remaining ordered migration.

## Character animation skills

Use the project-local skills in `.agents/skills/`:

- `duskroot-animate`: create/adjust clips from existing complete parts.
- `duskroot-animation-qa`: technical/visual review and targeted defect repair.
- `duskroot-character-variant`: new proportions/design and variant-specific rig references.
- `duskroot-animation-integrate`: checked export, dated backup, and authorized integration/restore.

Start at [animation-pipeline overview](docs/animation-pipeline/README.md). Shared standard and defect catalogue: [standard.md](docs/animation-pipeline/standard.md). Reference status/hash registry: [reference-register.json](docs/animation-pipeline/reference-register.json). Executable canonical helpers: `tools/animation_pipeline/`. No duplicated standards in individual skills.

Use accepted original breathing output for its documented motion purpose; newest/active assets are not automatically approved references. Historical session requests are evidence, never new execution permission. Work from stable hashed snapshots; never run historical make_sources over completed parts. Choose and document an individual frame count for each animation from its motion phases and duration; there is no universal eight-frame default. Explicit user counts win. Only existing requested directions; no unchecked mirroring.

Binding direction target (2026-09-21): future direction-dependent player, character, creature, mob, tool and effect presentation uses only North, South, East and West. Diagonal movement remains normalized and resolves visibly through the documented facing rule (held keys: last pressed key wins; analog/mobs: dominant axis with hysteresis — architecture amendment 2026-09-23). Do not require diagonal clips or variants. Preserve the active `duskroot_default`/`quality_v5` eight-direction assets unchanged until a separately authorized, tested migration; diagonal-file removal additionally requires zero-reference proof and verified external backup. Chronological item 7 owns skill-contract migration to this rule.

Before integration: fresh technical PASS, individually resolved visual REVIEWs, original-size/NN/playback evidence for every required direction, exact hashes, authorized scope, and a verified dated backup outside `game/`. Preserve physics, movement, input, existing clips and the one-click alternating-hand attack contract. Do not introduce duplicate Godot resource imports/UIDs or bulk-delete directories. Any changed input invalidates its review. A new skill or passing headless tests does not authorize swapping active art.

This non-Git checkout needs special discovery: open new tasks at the saved Farming root or use `tools/codex-duskroot.sh` from any working directory. Relative `.agents` links also support starts in `game/` and `game/scripts/`; actual App-Server probes are recorded in [environment.md](docs/animation-pipeline/environment.md). Resolve a skill's real path before resolving its shared links.
