# Archive — retired documents

Retired plans, specifications, prompts and logs (user decisions 2026-09-30). They are
historical evidence only and never override [AGENTS.md](../../AGENTS.md),
[CLAUDE.md](../../CLAUDE.md), the roadmap [alpha-plan.md](../alpha-plan.md) or a
newer current-state page. Their relative links were rebased when they moved;
links to files that no longer exist stay dead. Several are written in German.

| Document | What it was | Replaced by |
|---|---|---|
| [alpha-plan-2026-09-30.md](alpha-plan-2026-09-30.md) | The single-file alpha plan, 2026-09-24 to 2026-09-30 | The roadmap [alpha-plan.md](../alpha-plan.md) (generated from `roadmap/roadmap.json`) and the decisions in [plan/](../plan/) |
| [rebaseline-clean-world-plan.md](rebaseline-clean-world-plan.md) | Codex-era R0-R4 clean-world plan, the Sprite-Fusion checklist and the M0-M8 order | The alpha plan since 2026-09-24, now the roadmap |
| [milestones.md](milestones.md) | M0-M8 milestone scope and acceptance | The roadmap's phases; M0-M8 is no longer used (user 2026-09-30) |
| [sprite-fusion-migration.md](sprite-fusion-migration.md) | Supplied Sprite-Fusion 2.5D migration specification | The Blender pixel pipeline ([docs/pipeline/](../../docs/pipeline/README.md)); Sprite-Fusion was archived on 2026-09-24 |
| [execution.md](execution.md) | Codex execution record, 2026-09-05 to 2026-09-08 | The phase logs in [Documentation/progress/](../progress/README.md) |
| [coordination-status.md](coordination-status.md) | Codex/Claude record of the 3D environment workstream (2026-09-06) | The Blender pixel pipeline |
| [session-rotation-protocol.md](session-rotation-protocol.md) | Codex single-writer session rotation for the former non-Git checkout | Branches and worktrees (CLAUDE.md §2) |
| [character-animation-masterprompt.md](character-animation-masterprompt.md) | Reusable prompt for the legacy eight-direction manifest animation workflow | The Blender pixel pipeline |
| [duskroot-character-animation-prompt.md](duskroot-character-animation-prompt.md) | Codex prompt for direct-to-manifest 2D character animation | The Blender pixel pipeline |
| [claude-code-duskroot-character-walk.md](claude-code-duskroot-character-walk.md) | Task for the missing walk directions of the old `duskroot_default` player | The Rifthollow player (Blender pixel pipeline) |
| [claude-code-3d-assets-goal.md](claude-code-3d-assets-goal.md) | Blender/GLB brief for buildings and props | The Blender pixel pipeline and the props track of the roadmap |
| [duskroots-asset-generation-masterprompt.md](duskroots-asset-generation-masterprompt.md) | PixelLab-era asset-generation masterprompt | The Blender pixel pipeline |
| [architecture-v2-migration-matrix.md](architecture-v2-migration-matrix.md) | Traceability of the external Architecture v2 package to R0-R4 and M0-M8, with 37 acceptance IDs | The roadmap and the plan files |
| [rebaseline/](rebaseline/) | R0-R4 contracts and evidence, the Sprite-Fusion baseline and inventory, the 2026-09-12 handoff | The alpha phases A1-A4.7 (terrain, rift tool, structures) |
| [domains/](domains/) | The former per-domain `milestones.md` files (M0-M8 status per domain) | The roadmap's phases; each domain keeps its `current-state.md` |
| [progress/](progress/) | Codex-era changelog (to 2026-09-12), milestone log and validation log (to 2026-09-23), session handoffs (to 2026-09-25) | The phase logs in [Documentation/progress/](../progress/README.md) and the development log |
| [Tests-README.md](Tests-README.md) | Codex-era validation strategy and test matrix (`Tests/README.md`) | `tools/check.py`, `game/tests/` and the tests each phase adds (CLAUDE.md §3) |
| [duskroots-full-development-goal.md](duskroots-full-development-goal.md) | Codex goal prompt up to M8 | The roadmap |
| [session-retrieval-clean-world-rebaseline.md](session-retrieval-clean-world-rebaseline.md) | Codex lookup of the clean-world specification session | — |

Older state pages are archived separately under
[Project_Knowledge/project-state/history/](../../Project_Knowledge/project-state/history/);
the Codex-era project-state pages 01, 02, 04, 05, 07 and 08 are in
[history/2026-09-23/](../../Project_Knowledge/project-state/history/2026-09-23/README.md).
The unreferenced root `idle_south_spritesheet.png` (row AST-08 of the
[Sprite-Fusion inventory](rebaseline/sprite-fusion-migration-inventory-2026-09-20.md):
DELETE) was deleted on 2026-09-30; a dated copy is in
`~/Desktop/Duskroot_Archive/2026-09-30_idle_south_spritesheet.png`.

Archived on 2026-10-06 with the setup cleanup: the Codex-era
[technical design paper](Duskroots_Technical_Design_Paper.md) and
[master prompt](Farming_Game_Master_Prompt.md), formerly in the repository
root. The former `AGENTS.md`, the AI development contract and the Codex
launcher are in `.claude/archive/codex-legacy/`.
