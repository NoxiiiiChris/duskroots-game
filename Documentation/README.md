# Duskroots documentation

Start with [CLAUDE.md](../CLAUDE.md) (project facts, binding rules and working
rules) and [STATE.md](../STATE.md), then the roadmap. Load only the
documents the current work needs.

## Plan

- [alpha-plan.md](alpha-plan.md): the roadmap with the order, status, exit
  criteria and open questions of every phase. Generated from
  [roadmap/roadmap.json](roadmap/roadmap.json) by
  `tools/roadmap/build_roadmap.py`; never edit it by hand.
- [plan/](plan/): the decisions and specifications behind the roadmap, one
  file per area; the section numbers of the former single-file plan are kept:
  [world](plan/world.md) §3, [rift tool](plan/rift-tool.md) §4,
  [resources](plan/resources.md) §5, [progression](plan/progression.md) §6,
  [base and housing](plan/base-and-housing.md) §7,
  [creatures](plan/creatures.md) §8, [audio](plan/audio.md) §9,
  [co-op and servers](plan/coop-and-servers.md) §10,
  [Ancients](plan/ancients.md) §14, [QOL](plan/qol.md) §15,
  [visual finish](plan/visual-finish.md) §16, [avatars](plan/avatars.md) §17.

## Reference

- [architecture.md](architecture.md): the binding sprite-driven 2.5D
  presentation decision (2026-09-20) and the risk register; parts still
  describe the Codex-era runtime.
- [art-direction.md](art-direction.md): art and UI direction.
- [domains/](domains/README.md): purpose, boundaries, current state, known
  issues and decisions per domain.
- [audio/](audio/sfx-master-plan.md): the sound plan, the
  [backlog](audio/sfx-backlog.md) and the provenance of every take.
- [progress/](progress/README.md): the phase logs and the development log.
- [development/](development/git-workflow.md): Git across machines (GitHub
  remote, branches, changing machines) and
  [setting up a machine](development/new-machine-setup.md).
- [issues/](issues/README.md): the issue register.
- [../docs/pipeline/](../docs/pipeline/README.md): the Blender pixel pipeline
  for characters, creatures and props.
- [asset-pipeline/](asset-pipeline/README.md): the asset registry and import
  contracts (written in the PixelLab era; the registry is still read at
  runtime).
- Prompts of the alpha phases: [rift-tool UI](prompts/gpt-image-2-rift-tool-ui.md),
  [Ancient trace props](prompts/meshy-ancient-trace-props.md).

## Codex era

Kept in place, not maintained since 2026-09-23. They never override
CLAUDE.md or the roadmap.

- Archived on 2026-10-06: the
  [technical design paper](archive/Duskroots_Technical_Design_Paper.md), the
  [master prompt](archive/Farming_Game_Master_Prompt.md) and the AI development
  contract with the former `AGENTS.md`
  (`.claude/archive/codex-legacy/`).
- [Source-quality audit](audits/2026-09-12-code-quality.md) of 2026-09-12.
- Also from that time: the [MCP setup](../MCPs/README.md), the
  [art layout](../game/art/README.md), the
  [concept art](../concept-art/README.md) and the
  [light and isolation ideas](../Project_Knowledge/ideas/duskroot-light-isolation/README.md).

## Archive

[archive/](archive/README.md): retired plans, specifications, prompts and
logs (user decisions 2026-09-30): the former single-file alpha plan, the
R0-R4 clean-world plan with its evidence, M0-M8 with the former per-domain
milestones, the Architecture v2 matrix, the Sprite-Fusion migration, the
Codex-era logs and test strategy, and the old character and asset prompts.

## Status vocabulary

Historical statements remain historical evidence. They never override a newer
current-state file, explicit `Deprecated` classification or live
source/runtime evidence. Only `Implemented`, `Partially Implemented`,
`Planned`, `Blocked`, `Unknown` and `Deprecated` are valid active status
values in the domain and state documents; the roadmap's phases use their own
statuses (done, in progress, next, planned, absorbed).
