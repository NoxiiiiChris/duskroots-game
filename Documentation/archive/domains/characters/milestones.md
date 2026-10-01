# Milestones

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../../alpha-plan.md), [AGENTS.md](../../../../AGENTS.md) and
> [CLAUDE.md](../../../../CLAUDE.md) win; index: [archive/README.md](../../README.md).

- M0: define species identity, silhouettes, naming criteria and personality model.
- M1: implement one controllable Rifthollow with movement, rifts and animation.
- Sprite-Fusion mapping (`Planned` production work): items 10–13 use the
  complete normal Idle/South PNG as the canonical Rifthollow input, never body
  parts, produce only North/South/East/West, and keep
  `duskroot_default`/`quality_v5` active until separately authorized acceptance
  and integration. Diagonal movement remains normalized and resolves to those
  cardinal states. Every later clip keeps an individual
  motion-derived frame count, timing, phase and loop decision; only item 17's
  explicit minimal Idle is fixed at four frames.
- Item 7 skill contract (`Implemented` documentation only): the four existing
  animation/variant skill entries route future candidates through full-sprite
  four-cardinal sources, individual clip plans and separate QA/human/integration
  gates. The item-8 adapter and a reviewed new candidate remain `Planned`.
- R1/M2: preserve the character in the clean bootstrap world and later bind it
  to the chunk substrate; do not require authored village content.
- M7: replicate authoritative movement and personal identity in co-op.
- M4: integrate Moosling as `friendly_animal` / `player_companion` through the
  existing registry/importer after accepted world and technical/runtime gates;
  its v3 art baseline is already user accepted. Implement trust, one active
  companion and exploration/farm-help/healing branches; K.O. presentation waits
  for its dedicated clip. [Candidate and entity contract](../../../domains/characters/moosling-integration-contract.md).
  No hostile behavior is authorized by the animation source task.
- M6: integrate accepted Slime-v2 through the common Entity/Mob foundation as
  the first hostile reference mob; no animation regeneration and no initial loot.

M1 character-animation checkpoint (`Implemented` current-state evidence): runnable character scene,
real input, visible body rifts, reviewed eight-direction idle/walk/run/jump/sprint_jump/sleep/punch clips and retained sit poses
and validated code-driven transitions. The body-rift glow shader is also
`Implemented`. Those retained files do not define the new four-cardinal target.

Asset-system checkpoint (2026-09-08): the character contract, loader, validator
and Asset Lab review/generator UI are `Implemented`; real player loading and the
fail-closed in-memory key boundary are tested. One v1 live candidate was
rejected. A corrected generated variant remains optional `Planned` user art;
quality_v5 is the engineering baseline and sprite revision cannot block M1.
Product M1 remains `Partially Implemented` because vitals/rift-energy state,
personal progression and the first sprite-driven Rift-energy tool are not
implemented.
