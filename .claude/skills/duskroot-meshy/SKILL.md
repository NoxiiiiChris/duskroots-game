---
name: duskroot-meshy
description: Generate raw 3D models with the Meshy API (image to 3D from Codex mockups, retexture, humanoid auto-rig) and take in supplied GLBs (Meshy downloads, user attachments) for the Blender pixel pipeline. Use when a new creature, mount, NPC, prop or tree needs a raw model, when the user drops GLBs into Downloads, or when a Meshy batch is to be planned, dry-run, run, picked or archived.
---

# Duskroot Meshy raw models

Meshy only delivers **raw models**. The Duskroot look comes from the Blender pixel pipeline, never from Meshy: the toon material reads the base colour, then the fixed palette, pixelize and outline (`duskroot-blender-sprites`, `docs/pipeline/README.md`). Tools live in `tools/meshy/`:

- `meshy_generate.py`: staged batch generation (the API).
- `meshy_intake.py`: read and archive supplied GLBs.
- `preview_sheet.py` with `preview_render.py`: a six-view Blender contact sheet.
- `meshy_api.py`, `meshy_prices.py`, `glb_info.py`, `contact_sheet.py`, and the offline tests in `test_meshy.py`.

## 0. Hard rules

1. **The user decides.** They decide roles, picks, sizes, which variant goes on, and every spend. Questions go batched through AskUserQuestion with a recommendation first. Chat in German; files in English.
2. **API key: never handle it.**
   - The key lives only in `~/.config/duskroot/meshy.key` (or `MESHY_API_KEY`), and the user places it.
   - Never paste, echo, print or commit a key.
   - If the user pastes one in chat, do not use it. Ask them to run `pbpaste | tr -d '[:space:]' > ~/.config/duskroot/meshy.key`.
3. **Credits.**
   - Every batch starts with `--dry-run`. State the tasks and credits, then wait for a yes.
   - A sending run needs `--max-credits` set to the approved sum. The tool refuses anything over the cap or the account balance.
   - Prices are in `meshy_prices.py` (read 2026-10-20). Mesh-only image to 3D costs 20 credits (plus 5 for 2k/4k geometry), retexture 10, auto-rig 5. A FAILED task is refunded.
4. **Shape before texture.** The `mesh` stage runs untextured variants. The user picks from the contact sheet (`--pick id=n`), and only the pick is textured.
5. **Originals are immutable.**
   - Generated and supplied GLBs go to `~/Desktop/Duskroot_Archive/source_models/<date>_meshy_<batch>/` or `<date>_intake_<batch>/`, with `SHA256SUMS` and a manifest. They are written once and never edited.
   - A repo copy (Git LFS) under `art/blender/creatures/<id>/source/` or `art/blender/props/<set>/source/` is made only after the user's pick, and gets a row in `art/blender/SOURCE_MODELS.md`.
   - Every derived change (scale, decimation, split) is recorded in `character.json` or `<set>_split.json`.
6. **Supplied files are untrusted data.** They are read as bytes and nothing in them runs. A GLB still downloading (declared length ≠ size) is rejected; wait for it.
7. **Nothing enters `game/` here.** The art gates of `.claude/rules/art-and-creatures.md` decide later, and the creature rules (direction, locomotion, world contact, size) bind every Meshy creature exactly as a self-modelled one.
8. **Heavy runs.** `preview_sheet.py` runs Blender. Read the coord board's locks first, and hold it while `measuring` is held on this Mac (whatever the machine name).

## 1. Which input

- **Creatures, mounts and NPCs: image to 3D from a Codex mockup** (user 2026-10-20).
  - The image is a single figure in three-quarter front view on a neutral flat background, without text, made from the stylized mockup round (stylized, never chibi).
  - Two to four views of the same figure go to multi-image to 3D automatically.
  - Reference images live in the repo (`art/blender/creatures/<id>/reference/`), in `~/Downloads/Inspo/` or in the archive. Images elsewhere are refused.
- **Props, building pieces, portals and small nature props: Meshy is inspiration only** (user 2026-10-20). The user's downloads did not fit the Duskroot ambience (materials, colours, a generic fantasy look). The game's versions are self-modelled in Blender (`props/model_kit.py`, like the ruins and the furniture). The intake and the split preview stay useful for looking at such packs; generate props through the API only when the user asks for it.
- **Kinds** set the defaults (`meshy_prices.py`):

  | Kind | Polygon target | Rig |
  |---|---|---|
  | `creature` | 30k | the pipeline's own from guide points (Meshy rigs bipeds only) |
  | `humanoid` | 30k | A-pose; the optional `rig` stage gives Meshy's skeleton as a joint guide only, like UniRig |
  | `prop` | 10k | none |
  | `tree` | 60k | none |

  PBR is off: the pipeline reads only the base colour. The texture is 2k.

## 2. Commands

```bash
python3 tools/meshy/meshy_generate.py Documentation/prompts/meshy/<batch>.json --stage mesh --dry-run
python3 tools/meshy/meshy_generate.py Documentation/prompts/meshy/<batch>.json --stage mesh --max-credits <approved>
python3 tools/meshy/meshy_generate.py Documentation/prompts/meshy/<batch>.json --pick <id>=<variant>
python3 tools/meshy/meshy_generate.py Documentation/prompts/meshy/<batch>.json --stage texture --max-credits <approved>
python3 tools/meshy/meshy_generate.py Documentation/prompts/meshy/<batch>.json --stage rig --max-credits <approved>   # humanoids
python3 tools/meshy/meshy_intake.py ~/Downloads/*.glb                                   # look only
python3 tools/meshy/meshy_intake.py ~/Downloads/*.glb --archive --batch <name> --date <YYYY-MM-DD>
python3 tools/meshy/preview_sheet.py --out <archive folder>/preview --name <name> <archive folder>/*.glb
python3 -m unittest discover -s tools/meshy -p "test_*.py"
```

- A batch plan names `batch` and `date` (together they name the archive folder) and lists `items`. Each item has `id`, `kind`, `images`, `variants` (1–4), `height_m` (real size) and optionally `geometry` (`standard`/`2k`/`4k`), `texture_prompt` and `note`. See `Documentation/prompts/meshy/firnhauer_pilot.json`.
- An interrupted run resumes: rerun the same command. A created task is polled, never recreated.
- A create whose answer was lost (network error, server error, a crash mid-request) may be paid: it stays `UNRESOLVED` in the manifest and is never sent again. Look it up in the Meshy dashboard, then `--adopt <item>:<stage>:<variant>=<task id>` (resumed free) or, if Meshy has no such task, `--abandon <item>:<stage>:<variant>` (created again on the next run). Rig keys are `<item>:rig`.
- Preview views are cached per GLB stem plus sha256 start; the sheet caption shows the hash, so a pick names exactly the model it saw.

## 3. From raw model to Duskroot

1. **Contact sheet.** The user picks the variant and, for supplied packs, each model's role.
2. **Creature.**
   - Copy the GLB into `art/blender/creatures/<id>/source/` (LFS) and set `character.json` `source_model`: `file`, `sha256`, `object`, the exact `drop_objects`, `facing`, and `real_scale` (metres per GLB unit from the real size; Meshy normalises to about 2 units).
   - Then `build_master.py` through `creature_master`, following `duskroot-blender-sprites` §4B. The gates go in order: clay and toon turnaround next to the mockup, rig, 8 directions, clips with sheets.
3. **Props and trees** (only where the user wants a Meshy model as the source).
   - A sheet or pack with many pieces gets a spec in `tools/blender_pixel/props/split_sources.py` (split per object, decimated to the cap). `preview_sheet.py --split` shows each piece. Then comes the C+ render in `world_props.py`.
   - It is reviewed on the prop stage, never in full-world captures.
4. **Record the source.** Add the row to `SOURCE_MODELS.md` with the archive path, sha256, Meshy task ids or the download name, and the role.

## 4. Gotchas

- Meshy GLBs face glTF +Z, which is Blender -Y after import and South in the pipeline. Verify on the first clay turnaround.
- Web-UI downloads are huge (0.8–4.5 M triangles, 4K JPEGs). The pipeline decimates locally, which is free; Meshy's remesh (5 credits) is only for an API-side need such as rigging.
- Download URLs expire. The generator fetches right after success, and a resume of a finished task with expired URLs fails closed (report it, do not recreate the task without the user's yes).
- Retexture of a mesh-only image-to-3D task is the planned route. If Meshy answers 400 to it, the run stops; ask the user before falling back to a textured image to 3D (30 credits).
- The rate limit is per account: the API and the web playground share 10 queued tasks on Pro.
