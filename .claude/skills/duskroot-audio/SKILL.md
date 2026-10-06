---
name: duskroot-audio
description: Plan, generate (ElevenLabs Sound Effects API), review, import and wire Duskroot sound effects, and run the per-phase audio check against the sound backlog. Use whenever a phase or feature adds something that should make a sound, when the user asks for new/changed SFX, ambience or music integration, for level/mix tuning, or at the end of every phase (audio backlog check).
---

# Duskroot audio (A8 workflow)

Sources of truth (read before acting):
- `Documentation/audio/sfx-master-plan.md`: decisions (§1), technical spec (§2), naming (§3), **the catalogue** (§4, one table row = one event, the generator parses it), workflow (§5), runtime architecture (§6).
- `Documentation/audio/sfx-backlog.md`: open sounds per feature/phase, technical follow-ups, done log.
- `Documentation/plan/audio.md` §9: binding audio decisions (sources, title theme, time-of-day music, day length). The roadmap `Documentation/alpha-plan.md` is generated from `Documentation/roadmap/roadmap.json`; never edit it by hand.
- Tools in `tools/audio/`: `elevenlabs_sfx.py` (generate), `review_page.py` (listening page + level/brightness flags), `import_sfx.py` (into the game).
- Runtime in `game/scripts/presentation/audio/` (`AudioDirector`, `AmbienceDirector`, `MusicDirector`, `WorldSounds`, `GroundSurface`, `CreatureVoice`, `SfxCatalogue`).

## 0. Hard rules

1. **The user decides.** New sounds, their character, variation counts, what gets wired and every merge are the user's call: batch questions with AskUserQuestion, concrete options, a recommendation first. Chat in German, files in English.
2. **API keys: never handle them.** The key lives only in `~/.config/duskroot/elevenlabs.key` (or `ELEVENLABS_API_KEY`), placed by the user. Never paste, type, echo or commit a key; if the user pastes one in chat, do not use it; ask them to write the file themselves (`pbpaste | tr -d '[:space:]' > ~/.config/duskroot/elevenlabs.key`) and check only that the file changed (hash comparison, never print it).
3. **Credits:** ≈ 10 credits per generated second (measured 2026-09-30; the docs say 40). Before any batch, run a dry run and state takes, seconds and credits; get a yes for anything beyond a small pilot. A quota error stops the run cleanly; rerunning resumes.
4. **Prompts:** English, describe *audible content*; never "quiet", "faint", "silence" (they produced near-silent takes). Loops say "clearly audible … full and present, no music, no voices". Foley rows are close-mic and dry; atmosphere rows descriptive. Reverb comes from Godot, never from the prompt.
5. **UI sounds are warm and muffled** (user 2026-09-30: the glass/crystal version hurt the ears): wood, felt, leather, soft stone, low-mid tones; every UI prompt ends with "warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry". `import_sfx.py` low-passes `sfx_ui_*` at 5 kHz. Regenerate UI takes that `review_page.py` flags as bright.
6. **Nothing enters `game/` before the user's sign-off** on the listening page. Rejected takes are deleted completely (user 2026-09-30), not kept.
7. **Cross-platform** (Windows, Linux, macOS): OGG/MP3 only, lower-case file names, catalogue loaded through the resource system, no platform APIs. `oggenc` (`brew install vorbis-tools`) and ffmpeg are dev tools only.
8. **Code rules (CLAUDE.md, Code standards) apply to hooks:** search before building (use the directors, never a new player system), no magic numbers, presentation only (sounds follow events, never drive simulation), physics/movement/input untouched (a hook is one sound call), multiplayer-ready (prefer world signals/results over local tool state).
9. **Music is the user's own composition.** Never generate music; integrate only tracks the user hands over (copy with sha256 check to `game/assets/runtime/audio/music/`, lower-case names).

## 1. Per-phase audio check (every phase end, and when a feature lands)

1. Read `sfx-backlog.md` and the phase's features (the phase's entry in the roadmap, the branch diff, the phase handover).
2. For each feature that is now in the game, list its events: what the player does, what reacts, what loops. Compare with the catalogue (`grep '^| \`sfx_' Documentation/audio/sfx-master-plan.md`) and the backlog.
3. Classify every event: **wire** (takes exist, hook missing), **gen** (row exists, prio L, no takes), **new** (needs a row), **todo** (technical).
4. Ask the user with AskUserQuestion which events to do now, the character of new families (offer 2–3 styles) and variation counts (tiered default: steps 6–8, actions 4, UI 2–3, creatures 3–4, voices 6+, loops 1).
5. Update `sfx-backlog.md` (new rows, "Last check" date, done log) even if nothing is built now.

## 2. Add or change catalogue rows

- Row format (the generator parses it; exactly 9 cells, no `|` inside cells):
  `| \`sfx_<category>_<subject>_<event>\` | trigger | Var | Sec | yes/no | Infl | Ambience/SFX/UI | P/L | Prompt |`
- Categories and their mix live in `SfxCatalogue.CATEGORY_MIX` (step, act, rift, fus, bld, cft, ui, codex, map, note, ply, vox, cr, mys, wx, amb, cave). A new category needs a mix entry (gain, pitch, volume jitter).
- Lengths: one-shots 0.5–2 s (API minimum 0.5 s; import trims), stingers 2–5 s, loops 15 s with `yes`. Infl 0.6 foley, 0.3–0.4 atmosphere.
- Creature sounds carry the being's own accent (§4.10 table); vox is gibberish, never real words.

## 3. Generate and review

```bash
python3 tools/audio/elevenlabs_sfx.py --only <ids/prefixes> --dry-run
python3 tools/audio/elevenlabs_sfx.py --only <ids/prefixes> [--max-takes 2]
python3 tools/audio/review_page.py --only <ids/prefixes>
```
- Pilot first for a new family (`--max-takes 2`), then the full batch.
- `review_page.py` prints flagged takes (silent, bright) and writes `audio_review/sfx_v1/index.html`; hand the user `open "<repo>/audio_review/sfx_v1/index.html"`. Fix flagged takes before showing: sharpen the prompt in the plan, delete the take, regenerate.
- Changing a prompt: edit the plan row, delete that event's takes (`rm audio_review/sfx_v1/<id>/*.mp3`), regenerate; the manifest records the prompt per take.

## 4. Import (after the user's sign-off)

```bash
python3 tools/audio/import_sfx.py            # changed takes only; --force re-encodes all local takes
.tools/Godot.app/Contents/MacOS/Godot --headless --import --path game
```
- It updates `game/data/audio/sfx_catalogue.json` and `Documentation/audio/sfx-provenance.json` (license register), starting from the committed files: `audio_review/` is gitignored and local to a checkout, so only events with local takes are rebuilt; events without local takes (imported by another session or worktree) keep their committed entries. Safe to run in any worktree; no hand-merging of the two files.
- An event with local takes is rebuilt from exactly those takes: deleting a rejected take and re-importing drops it from both files (the run lists it under "dropped"). Then delete its OGG and `.import` in `game/assets/runtime/audio/sfx/<id>/` by hand. Removing an event completely means removing its plan row.
- Read the summary: "kept" counts events without local takes, "dropped" must only name takes you removed on purpose, "plan row changed" names kept events whose bus/loop/prio differ from the plan (re-import them in the checkout that has their takes).
- Commit both files with the OGG files and their `.import` files.
- Never run a headless import while the Godot editor has the same checkout open.

## 5. Wire the hook

| Situation | Use |
|---|---|
| Non-positional (UI, own-player feedback, notifications) | `app.audio.play(&"id")` |
| In the world | `app.audio.play(&"id", position)` (culled beyond 42 m) |
| Continuous while a state lasts | `app.audio.start_loop(&"key", &"id"[, anchor])` / `stop_loop(&"key")`; sync from a state each frame (`is_looping`) rather than scattering start/stop |
| Node without `app` | `AudioDirector.of(self)` (null-safe; returns null outside the game) |
| Terrain / structure changes | extend `WorldSounds` (listens to `terrain_edited`, `structures_changed`) |
| Wandering creature | a `CreatureVoice` (state sounds, steps by distance, idle calls) updated from its animation step |
| Hopping/marker creature | play on height transitions or motion markers (see `SlimeMotion`) |
| Ambience layer (biome, weather, indoors, caves) | extend `AmbienceDirector` tables (`BIOME_FAMILY`, `WEATHER_*`) |
| Footstep surface | `GroundSurface` tables (`MATERIAL_SURFACE`, `BIOME_SURFACE`) |
| Music | `MusicDirector` (`PHASE_THEMES`, title/world modes, crossfades) |
| Menu widgets | `MenuEntry.press_sound`, `MenuOption`, `MenuStyle.slider` already sound |

Loops must stop when the world closes (`AudioDirector.stop_all_loops()` runs in `close_world` and on world start).

## 6. Verify, review, commit

1. Headless check (scratch script under `game/tests/_scratch_*.gd`, deleted afterwards): load `res://scenes/main.tscn`, `app.begin()`, wait for `app.started`, assert the new ids build (`app.audio.catalogue.stream(id) != null`), trigger the hook or emit the signal, check players/loops. Parse-check every changed script (`load(path).can_instantiate()`).
2. Check the diff yourself against the code standards and hard rules of CLAUDE.md and fix what you find.
3. Launch the game for the user when they want to listen: `.tools/Godot.app/Contents/MacOS/Godot --path game` in the background.
4. Commit per work package on the phase branch (stage only own paths; never another session's changes); merge only on the user's word (via a temporary worktree when the checkout is dirty).
5. Update `sfx-backlog.md` (done log), the master plan if rows changed, `Documentation/plan/audio.md` §9 for new binding decisions (the audio track in `Documentation/roadmap/roadmap.json` for status changes, then `python3 tools/roadmap/build_roadmap.py`), and the A8 memory entry.

## 7. Final report (German, short)

What was generated/imported/wired, what was verified and how, credits used, which model did what, open questions (levels, new families, merge).
