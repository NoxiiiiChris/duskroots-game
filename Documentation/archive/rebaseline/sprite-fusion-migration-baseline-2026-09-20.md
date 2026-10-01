# Sprite-Fusion migration baseline — 2026-09-20

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Status: `Implemented` for chronological migration item 1 only.

This checkpoint reconciles repository reality before the Sprite-Fusion
migration changes architecture, providers, assets or runtime behavior. It is
evidence for the existing
[clean-world plan](../rebaseline-clean-world-plan.md), not a second roadmap.

## Writer and task state

- Reconciled by task `01a0bdff-66a2-7050-88e3-df31070ca209` as the sole
  modifying writer.
- Previous R4 task `01a09747-4039-79b1-831f-f6def6c0d295` is no longer an
  active writer. Its task state is `notLoaded`; its final turn stopped on a
  usage limit before documentation, aggregate validation and handoff closure.
- No background worker, test process or additional modifying task was found.
- R0, R1 and R2 remain `Implemented`. R3 and R4 remain
  `Partially Implemented`.

## Reconciled R4 source truth

The checkout contains an opt-in nine-chunk technical terrain prototype. Normal
startup still creates `BootstrapWorld`; `game/scenes/generated_world.tscn` is a
separate diagnostic scene. Its banner explicitly identifies temporary 3D
terrain and denies pixel-art/R3 acceptance. It is therefore migration input,
not a generated production world or an accepted presentation architecture.

The retained external checkpoint is:

`/Users/christiandreger/Desktop/Duskroot_Backups/r4-visible-slice-20260912-230952/`

Its terminal evidence is:

| Attempt | Result | Evidence boundary |
|---|---|---|
| Independent oracle | `PASS`, exit 0 | Fixture/data reconstruction only. |
| Godot import and renamed-source import | `PASS`, exit 0 | Parse/import only. |
| Focus 1 | terminated, exit -15 | Source/name/oracle failures; not acceptance. |
| Focus 2 | `FAIL`, exit 1, 117 checks / 5 failures | `FAILED_FALLBACK`, no live chunks, safety reset. |
| Graphics 1 | `FAIL`, exit 1, 138 checks / 9 failures | Nine chunks reached `READY` and two captures exist, but visible/collision triangle assertions failed. |
| Post-graphics correction | source changed, `NOT_RUN` | Exact-array comparison correction was recorded but never rerun. |
| Aggregate | `NOT_RUN` | The task ended before the planned aggregate. |

The prior pre-aggregate static audit passed preservation and scope checks, but
it cannot replace the missing focused/graphical/aggregate acceptance. No
current milestone status is promoted by this source.

## Frozen active character and reference inputs

Hashes use SHA-256. Directory hashes are produced from project-root-relative,
lexically sorted file paths and file hashes:

```text
find <directory> -type f -print0 | LC_ALL=C sort -z |
  xargs -0 shasum -a 256 | shasum -a 256
```

| Input | Frozen value |
|---|---|
| Active player registry selector | `active_assets.player = duskroot_default` |
| `game/assets/registry/assets.json` | `5b5157ab038c49dcafddf063643d319faf4fc28b32c7772e34187fec402f973c` |
| Active `quality_v5` runtime tree | `753d38700dbf98c221984f23942c1d85268162a68f32f640099df070e03d5ddb` — 520 PNG, 520 `.import`, 1 JSON |
| `quality_v5` source tree | `407935bf2acf343825d325e7cc4c2e8fb1956e56180d7329edfdee2204e4d0f8` — 2,792 PNG, 34 JSON, 22 Python, 3 Markdown, 1 `.gdignore` |
| Character reference register | `7221e24c0e6dcaf8a5f0f56f5c3a49f51f258804b9a10a6795c01806a9a24baf` |
| Canonical Rifthollow Sprite-Fusion input | `game/art/references/character/Idle/rotations/south.png` |
| Canonical Rifthollow input SHA-256 | `d78792b4b247913258ccaa47c0e84dd6f2271e7532b7225b9d072e41004b0cfc` |
| Input interpretation | Complete normal Idle/South sprite; never the separated body parts. |

The active `quality_v5` runtime, registry selector and canonical Rifthollow
reference were read only. This checkpoint grants no replacement, promotion or
animation-generation permission.

## Frozen technical-slice source hashes

| Path | SHA-256 |
|---|---|
| `game/scripts/presentation/app.gd` | `cf15904b4b68bcb1bf7303ec23975c7333a6928b45237f2f1111a29b1dfd2a55` |
| `game/scenes/main.tscn` | `cf90311dd1a8af8abf461e3d7529de5060924f333350d3a5286665e62837b45f` |
| `game/scripts/world/world_root.gd` | `6b0b2018abd391a891eef20af17d9faf8e9a7b24b6b080813f67cd5866d8685f` |
| `game/scenes/generated_world.tscn` | `c5750a4b9d3d326a42c5376d84a0742596583320cbdb14bb6c0c0139d6ab055d` |
| `game/scripts/presentation/generated_world_scene.gd` | `5ac44355e8d92a2028c26c59903963e5cab21391c31a61321a24fbb512378c8f` |
| `game/scripts/world/generated_world.gd` | `ab81035ad66ea09d74a05863b9c7ee76ee25a930108ddce0a8e99b39b5f5a33d` |
| `game/scripts/world/chunk_runtime_coordinator.gd` | `5cc9b857001e79477eb17b5014edc678d6cf6c098ad53ec53c6a24fb3b3669ca` |
| `game/scripts/world/world_generation_result_batch.gd` | `2f571b2612a28ef148cfa2dca8392026eb4e4483e202392d0fc22029b2a0c8c2` |
| `game/scripts/world/terrain_presenter.gd` | `b6b179cd631aeceded6d60c0d0a7c1c355f6e5f9cffa2cc097b0ba35d1948864` |
| `game/tests/test_generated_world.gd` | `441184802d6f5b3183a8bee46a1b92489741e4e0f728fd3af7ad805fb8084afc` |
| `game/tests/fixtures/generated_world_v1.json` | `8a1f434530ae68b5a3e1f821a15cbdf88c6bbfc02a0a2386c33bc67c2c0d0401` |
| `tools/world_generation/generated_world_oracle.py` | `a1b624af2804adf4012780ea88dd13145b3c75efb3956aecfcb97299a3b67ab3` |
| `tools/check.py` | `d11429e6b56d31618f68659b342004f194da783cceae449892ded51bbcd92333` |

The six new `.gd.uid` files remain present and unique. Their continued
existence does not imply runtime or visual acceptance.

## Changes and limits

- No Godot runtime, gameplay, asset, registry, skill or provider code changed.
- No Sprite-Fusion, PixelLab or other external API was called.
- No paid generation, promotion, deletion or backup mutation occurred.
- Historical R4 failures were inspected, not rerun.
- The exact next chronological item is item 2: place the supplied migration
  specification at `Documentation/sprite-fusion-migration.md` and link it from
  the existing project routers.
