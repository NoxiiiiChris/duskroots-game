# Duskroot — Sprite Fusion Migration & Autonomous Project Refactor

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../alpha-plan.md), [AGENTS.md](../../AGENTS.md) and
> [CLAUDE.md](../../CLAUDE.md) win; index: [archive/README.md](README.md).

## Purpose

This file is the authoritative migration specification for converting Duskroot to a **2D-sprite-driven 2.5D presentation** using Sprite Fusion as the central sprite-generation workflow.

The project must be **refactored in place**.

Do not create a parallel planning system, second documentation hierarchy, duplicate milestone tree, or alternate asset architecture.

---

# 1. Final Visual Architecture

Duskroot is **not** a traditional 3D game with 3D meshes for houses, trees, props and characters.

The target architecture is:

```text
2D SPRITE / ASSET CONTENT
placed in a spatially layered / perspective-aware scene
→ produces a Paper-Mario-like 2.5D depth effect
```

The visible world is built primarily from **2D assets**.

The depth impression comes from:

- placement
- layering
- scale
- perspective
- draw order
- depth sorting
- camera setup
- parallax where appropriate
- shadows / grounding where appropriate
- scene composition

The project should visually feel spatial without requiring the visible assets themselves to be 3D meshes.

---

# 2. No Real 3D Asset Pipeline as the Default

The previous assumption that the world should use true 3D geometry for:

- houses
- trees
- rocks
- props
- buildings
- environment objects
- characters
- mobs

is no longer authoritative.

The new default is:

```text
2D asset
→ placed in world space / layered scene
→ perceived depth through spatial composition
```

Real 3D geometry should only remain if a very specific gameplay or technical need already proves it necessary.

It must not remain merely because an older plan assumed it.

Any existing documentation that describes the world as fundamentally 3D must be reviewed and either:

- MIGRATE
- REPAIR
- DELETE

unless the referenced 3D behavior is still genuinely required.

---

# 3. Paper-Mario-Like Depth Principle

The visual goal is not flat UI layering.

The world should create a convincing spatial impression using 2D assets.

Conceptually:

```text
Camera
   ↓
Foreground Sprite Assets
   ↓
Character / Mob Sprite Layer
   ↓
Interactive Prop Sprite Assets
   ↓
Building / Tree / Environment Sprite Assets
   ↓
Ground / Terrain Presentation
```

Assets may exist in a scene with depth coordinates or equivalent ordering logic, but the **rendered content remains 2D sprite-based**.

The engine may use spatial transforms, depth values, sorting layers, Y-sorting, camera projection or scene-node placement to create the effect.

The exact Godot implementation must be derived from the current project architecture.

Do not invent a parallel rendering framework before inspecting the existing scene system.

---

# 3A. Four-Cardinal Direction Rule

The binding project-wide target uses only:

```text
N
S
E
W
```

Diagonal movement remains fully available and normalized. Visible facing and
animation resolve only to a cardinal state: the dominant absolute presentation-
axis component wins; an exact tie reuses the previous cardinal axis and applies
the current sign on that axis; if no prior facing exists, use the established
South default. Zero input preserves the last facing.

Do not require or generate diagonal clips or directional variants for future
acceptance. Static assets still receive no direction variants unless their
actual gameplay/camera behavior needs one. Existing active quality_v5 diagonal
assets remain unchanged until a separately authorized, tested migration; they
are current-state evidence, not a future production requirement.

---

# 4. Sprite Fusion Is the Central Asset-Generation Workflow

Sprite Fusion becomes the central production workflow for 2D visual assets where applicable.

This includes especially:

- player characters
- NPCs
- animals
- mobs
- bosses
- interactive props
- environmental props
- trees
- rocks
- furniture
- buildings
- decorative structures
- other sprite-based world assets

Not every asset requires the same Sprite Fusion operation.

The project must distinguish between:

## Directional Animated Entities

Examples:

- Rifthollow
- Fadenfuchs
- animals
- enemies

Typical flow:

```text
Reference
→ canonical sprite
→ Sprite Fusion
→ 4 cardinal directions
→ animation
→ Godot integration
```

## Static or Mostly Static World Assets

Examples:

- houses
- trees
- rocks
- signs
- props

Typical flow:

```text
Reference / design brief
→ Sprite Fusion generation or edit
→ perspective-consistent asset
→ optional directional / state variants
→ world placement
→ depth / layering integration
```

Do not force directional generation onto static assets that do not need it.

---

# 5. Blender / Meshy Character and World Pipeline Is Removed

The following production concepts are no longer part of the authoritative visual pipeline:

```text
Meshy character generation
Blender character modeling
Blender rigging
Blender MCP character animation
Constant interpolation
3D character bake
orthographic character rendering
3D-to-sprite baking
3D environment asset production as default
3D building production as default
3D tree production as default
3D prop production as default
3D source mesh as visual source of truth
```

These references must be removed from active project planning unless a specific technical exception is still required.

Do not preserve them as fallback pipelines.

Do not keep them as “maybe later” alternatives without concrete need.

---

# 6. Source of Truth

The visual source of truth for sprite-based assets becomes:

```text
Canonical Reference
+ Approved Sprite Asset
+ Variant / Direction Set where required
+ Animation Set where required
+ Sprite Fusion Generation Metadata where useful
+ Godot Placement / Integration Metadata
```

Not:

```text
3D Mesh
Rig
Blender Scene
```

---

# 7. World Asset Categories

The migration must classify visual assets by actual behavior.

## A. Animated Directional Entities

Examples:
- player
- NPCs
- animals
- mobs
- bosses

Possible requirements:
- 4 cardinal directions (North, South, East, West)
- animation sets
- collision
- interaction
- state machine integration

## B. Static Perspective Assets

Examples:
- houses
- trees
- rocks
- fences
- furniture
- signs

Possible requirements:
- one canonical perspective
- optional alternate side / state
- consistent anchor
- consistent depth placement
- collision footprint
- optional shadow

## C. Stateful World Assets

Examples:
- doors
- chests
- crops
- machines
- destructibles

Possible requirements:
- closed / open
- intact / damaged
- growth stages
- active / inactive
- animation only where useful

Do not over-generalize all asset types into one pipeline.

Reuse one Sprite Fusion adapter, but allow different production templates.

---

# 8. Sprite Fusion API Rule

Before implementation, inspect the current official Sprite Fusion documentation.

Use only currently documented capabilities.

Potentially relevant areas:

- Generate
- Edit
- Style Match
- direction generation, limited by this project to four cardinal outputs
- Animation
- Export
- asset retrieval
- metadata
- game-engine integration

Do not infer endpoint names from this document.

Do not use:

- guessed payloads
- undocumented endpoints
- browser scraping as API replacement
- reverse-engineered requests
- obsolete examples without verification

---

# 9. API Secret Handling

The Sprite Fusion API key is secret.

Never place it in:

- Git
- public docs
- Godot client code
- exported builds
- checked-in config

Use the existing secret-management pattern.

If none exists, use the smallest adequate mechanism:

```text
.env
.env.example
```

with:

```text
SPRITE_FUSION_API_KEY=
```

Ensure `.env` is ignored.

---

# 10. Existing Project Must Be Audited First

Before implementation, inspect the actual repository.

Identify:

- AGENTS.md / agent instructions
- README files
- architecture docs
- roadmaps
- plans
- milestones
- tasks
- TODOs
- status docs
- decision docs
- problem docs
- skills
- scripts
- tools
- configs
- asset docs
- sprite docs
- animation docs
- world-generation docs
- rendering docs
- Godot scene / asset integration docs
- legacy Blender / Meshy docs

The actual repository state is authoritative.

Do not assume that old conversation plans still match the repository.

---

# 11. Legacy Reference Classification

Every relevant legacy reference must be classified:

## KEEP
Still valid.

## MIGRATE
Concept remains, implementation changes.

## REPAIR
Mixed correct / incorrect content.

## DELETE
Dead, duplicate or obsolete content.

Important:
A document may contain both useful project knowledge and dead implementation details.

Do not delete valid content just because Blender or Meshy is mentioned somewhere inside it.

---

# 12. Remove Old 3D Assumptions

Search explicitly for references such as:

```text
3D world assets
3D buildings
3D trees
3D props
3D characters
Blender environment
Blender character
Meshy
rig
armature
weight painting
constant interpolation
orthographic render
sprite bake
3D-to-2D
3D source of truth
```

Also search for semantic equivalents discovered during the audit.

Update the project so that the default visual architecture is consistently understood as:

```text
2D sprite assets
placed with spatial depth
creating a 2.5D / Paper-Mario-like world impression
```

---

# 13. No Documentation Version Sprawl

Do not create:

```text
architecture_v2.md
architecture_new.md
architecture_final.md
sprite_pipeline_v3.md
```

Identify the authoritative file.

Update it.

Remove dead duplicates.

Git is the version history.

---

# 14. Repair Old Names and Entity References

Search for:

- old character names
- old mob names
- temporary codenames
- inconsistent spellings
- obsolete asset IDs
- obsolete paths
- discarded variants

Normalize toward one canonical naming scheme.

Apply corrections to:

- docs
- configs
- assets
- prompts
- plans
- skills
- metadata

Do not build an unnecessary alias layer unless runtime compatibility truly requires it.

---

# 15. Preserve the Existing Autonomous Project System

Do not create:

- another roadmap
- another milestone system
- another task registry
- another decision log
- another status layer
- another docs tree
- another orchestration framework

Find the existing authoritative planning architecture and integrate all migration work there.

---

# 16. Persist This Specification

During Plan Mode:

1. identify the existing canonical location for architecture / migration specifications
2. place this file there
3. link it from the existing top-level project / agent instructions
4. ensure future Codex sessions can discover it automatically

Do not create a new documentation hierarchy solely for this file.

Fallback only if no suitable location exists:

```text
docs/architecture/sprite_fusion_migration.md
```

---

# 17. Migrate Existing Skills

Review skills related to:

- sprite generation
- asset generation
- direction generation
- animation
- world asset generation
- sprite QA
- export
- Godot integration

Preserve useful skill identities where possible.

Replace obsolete internals.

Example:

Old:

```text
duskroot-animate
→ Blender
→ rig
→ render
```

New:

```text
duskroot-animate
→ approved source sprite
→ Sprite Fusion animation
→ normalize
→ Godot integration
```

Similarly, world-asset generation skills should move from “3D model generation” assumptions to “2D world sprite asset generation and placement” where applicable.

---

# 18. Central Sprite Fusion Adapter

Use one small central adapter.

Concept:

```text
Project Logic
→ Sprite Fusion Adapter
→ Sprite Fusion API
```

Responsibilities may include:

- auth
- request submission
- status handling
- result download
- metadata parsing
- normalized errors
- rate limits

Do not create many independent HTTP implementations.

Do not build an oversized SDK.

---

# 19. Reference-First Production

Sprite Fusion must not freely redesign existing entities.

Each entity should use its own canonical reference material.

Possible identity data:

- silhouette
- proportions
- face
- eyes
- cracks
- fur pattern
- markings
- accessories
- palette
- pixel density
- shading style
- outline behavior

Shared style is allowed.

Shared identity is not.

---

# 20. Rifthollow First

After architecture / docs / skills migration:

1. locate the canonical Rifthollow reference
2. confirm it is the current approved reference
3. generate the 4 cardinal directions through Sprite Fusion

Required directions:

```text
N
S
E
W
```

Do not build the full animation library first.

---

# 21. Rifthollow Direction Quality

All four directions must preserve:

- body proportions
- head shape
- face / eye identity
- white Rifthollow details
- cracks / markings
- base colors
- silhouette consistency
- correct rear view
- plausible side views

If one direction is wrong, repair that direction first.

Do not regenerate all four unless required.

---

# 22. Fox Second

After Rifthollow integration, process the existing canonical fox / Fadenfuchs.

The purpose is to ensure the pipeline also works for a quadruped.

Produce only North, South, East and West; diagonal movement later resolves to
those visible states through the same global rule.

Check especially:

- body length
- head orientation
- tail
- leg readability
- rear view
- side view
- direction consistency

Do not treat this as a regression test suite.

---

# 23. World Asset Migration

After the first entity pipeline is established, migrate world-asset documentation and production assumptions.

For world assets such as:

- houses
- trees
- rocks
- props
- structures

the target is:

```text
2D sprite asset
→ perspective-correct presentation
→ anchor / footprint metadata
→ world placement
→ depth sorting
→ collision / interaction where needed
```

Do not automatically generate directional variants.

Only generate variants when actual gameplay or camera behavior requires them.

---

# 24. Paper-Mario-Like Placement Rules

The world depth effect should come from placement, not from hidden 3D production assets.

The runtime may use:

- position in world coordinates
- layer or Z ordering
- Y sorting
- draw priority
- scaling
- occlusion handling
- parallax
- sprite anchors
- footprint metadata
- shadow decals / sprite shadows

The exact implementation must follow the existing Godot scene architecture.

Do not replace a functioning scene system merely to force a new abstract pattern.

---

# 25. Ground / Terrain Must Also Be Re-Evaluated

Any documentation that assumes the terrain must be true 3D geometry should be re-evaluated.

The target visual architecture should prefer a sprite / tile / layered solution where feasible.

However, do not break existing gameplay systems blindly.

Classify terrain behavior separately:

- purely visual
- collision
- height logic
- pathfinding
- farming interaction
- water
- slopes / elevation

If gameplay height data is needed, the game may still use logical height/depth data.

But the visible presentation should remain compatible with the 2D-sprite-driven 2.5D art direction.

Do not equate “logical depth” with “visible 3D mesh”.

---

# 26. Godot Integration

Inspect the current Godot implementation before making structural changes.

Preserve valid systems such as:

- character state machine
- movement logic
- AI
- combat logic
- interaction
- collision
- pathfinding
- animation state
- sprite anchors
- scene placement
- sorting

Sprite Fusion changes asset production.

The 2.5D migration changes presentation assumptions.

Neither automatically requires rewriting gameplay logic.

---

# 27. No Regression Test Suite

Do not create or retain a dedicated regression-test suite for this asset workflow.

Remove obsolete requirements such as:

```text
full sprite regression
historical snapshot regression
all-animation regression
rerun every previous milestone
```

when they belong only to the old pipeline.

Do not delete useful unrelated tests.

---

# 28. Maximum Two Tests Per Milestone

Each milestone is limited to:

```text
maximum 2 targeted completion tests
```

Choose the two highest-value tests.

Examples:

## API Integration
1. minimal valid API request
2. result retrieval and persistence

## Direction Generation
1. all required directions usable
2. identity consistency / import check

## World Asset Placement
1. asset placement / sorting correct
2. collision / interaction or visual integration correct

No extra “safety” tests.

---

# 29. No Test Loops

If both tests pass:

continue.

If one exposes a concrete defect:

1. identify root cause
2. fix precisely
3. rerun only that test

Do not create a broad retest phase.

---

# 30. Later-Discovered Defects

If a later milestone reveals an earlier defect:

- fix the responsible layer
- rerun the directly affected check
- continue

Do not rerun all historical milestones.

Do not start a regression cycle.

---

# 31. Fix Real Problems, Not Hypothetical Ones

Do not hunt speculative problems.

Fix:

- confirmed defects
- blockers
- architecture contradictions
- broken integrations

Do not create broad validation work without evidence.

---

# 32. Credit / Cost Discipline

Sprite Fusion calls may consume credits.

Therefore:

- no unnecessary variants
- no demo generations without purpose
- reuse approved results
- repair locally first
- estimate batch scope before large calls

---

# 33. Migration Order

Use the existing project planning system.

Map the migration roughly in this order:

```text
1. repository architecture audit
2. identify current authoritative project docs
3. classify legacy 3D / Blender / Meshy references
4. repair core architecture docs
5. remove dead / duplicate documentation
6. normalize names / entity references
7. migrate relevant skills to Sprite Fusion
8. implement central Sprite Fusion adapter
9. configure secure API access
10. identify canonical Rifthollow reference
11. generate Rifthollow 4 cardinal directions
12. integrate Rifthollow
13. identify canonical fox / Fadenfuchs
14. generate fox 4 cardinal directions
15. integrate fox
16. confirm minimal animation path
17. migrate world-asset production docs toward 2D sprite assets
18. confirm Paper-Mario-like world placement approach in Godot
19. remove now-unreferenced old 3D character/world production remnants
20. final documentation cleanup
```

Do not create a second milestone tree if existing milestones can be updated.

---

# 34. Plan Mode Is Mandatory

Before execution:

1. inspect the repository
2. inspect the autonomous planning system
3. inspect current asset state
4. inspect skills
5. inspect current Godot scene / sorting / placement architecture
6. inspect current official Sprite Fusion docs
7. identify actual unknowns

Then ask only high-value questions that cannot be answered from the repository or documentation.

Do not ask routine implementation questions.

---

# 35. Plan Requirements

The plan must:

- modify the existing system
- not create a second one
- classify KEEP / MIGRATE / REPAIR / DELETE
- identify the authoritative persistent location of this specification
- identify Rifthollow reference
- identify fox reference
- identify world asset migration impact
- identify current Godot placement / sorting architecture
- include skill migration
- include old 3D-reference cleanup
- include maximum two tests per milestone
- contain no regression-test phase
- proceed chronologically

---

# 36. Persistent Plan State

Use one authoritative persistent project plan.

It must contain:

- chronological checklist
- active item
- completed items
- blockers
- key decisions
- affected files
- next item
- current handoff

Do not create a separate plan database.

---

# 37. Session Rotation Protocol

After one chronological plan item is completed:

1. update the persistent project plan
2. mark item complete
3. summarize factual changes
4. record blockers
5. record exact next item
6. record required file paths / references
7. prepare a fresh-session handoff

If the environment supports spawning a fresh Codex session, use it.

If not, do not pretend it does.

Instead output a ready-to-use:

```text
NEXT SESSION START
```

prompt and stop cleanly.

---

# 38. Fresh Session Bootstrap

Every fresh session reads:

1. top-level project / agent instructions
2. this migration specification
3. authoritative project plan
4. latest handoff
5. only the relevant current milestone / task files

Then continue with the next incomplete chronological item.

Do not:

- restart planning
- redo completed work
- rerun prior tests
- re-audit the whole repository without reason
- reopen resolved decisions without new evidence

---

# 39. Handoff Format

Use:

```text
SESSION HANDOFF

Completed:
- ...

Changed:
- ...

Removed:
- ...

Current state:
- ...

Known blocker:
- ...

Tests used:
- X/2

Next chronological item:
- ...

Read first in next session:
- ...
```

Prefer one maintained handoff location.

Do not create:

```text
handoff_01.md
handoff_02.md
handoff_03.md
```

unless the existing project system explicitly requires it.

---

# 40. Autonomous Decision Rule

Ask the user only when:

- API key / login is missing
- a paid operation requires approval
- two canonical references cannot be resolved
- destructive action lacks safe recovery
- genuine product decision cannot be derived from project context

Routine implementation decisions are autonomous.

---

# 41. Milestone Reporting

At the end of each milestone report only:

```text
STATUS
CHANGED
REMOVED
BLOCKED
NEXT
TESTS: X/2
```

Keep it concise.

---

# 42. Definition of Success

The migration is complete when the active project consistently communicates:

## Visual Architecture

```text
Duskroot is a 2D-sprite-driven 2.5D game.

Depth is created through:
placement
sorting
layering
camera
scale
parallax
anchors
occlusion
scene composition

not through a default true-3D visible asset pipeline.
```

## Characters / Animals / Mobs

Produced through Sprite Fusion as 2D sprites.

## World Assets

Primarily produced as 2D sprite assets and spatially placed to create a Paper-Mario-like depth effect.

## Documentation

No active core architecture still claims that:

- houses must be true 3D meshes
- trees must be true 3D meshes
- characters require Blender rigs
- Meshy is the character source
- Blender Constant interpolation is required
- 3D character baking is the active solution

unless a very specific documented technical exception remains.

## Skills

Affected asset-generation skills use Sprite Fusion and the current 2D asset architecture.

## Testing

Maximum two targeted milestone tests.

No regression-test phase.

## Planning

No parallel planning / documentation architecture exists.

---

# 43. Final Repository Clarity Requirement

A fresh Codex session with no conversation history must be able to understand this immediately:

> Duskroot is a 2D-sprite-driven 2.5D game. Characters, animals, mobs, buildings, trees, props and other visible world assets are primarily represented as 2D sprites/assets. The impression of a spatial 3D world is created through placement, layering, depth sorting, camera behavior, scaling, anchors, occlusion and scene composition in a Paper-Mario-like presentation. Sprite Fusion is the central production workflow for these sprite assets. True 3D visible asset production is not the default architecture.

If active documentation contradicts this, the migration is incomplete.
