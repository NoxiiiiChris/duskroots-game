# Duskroot TikTok clips (Remotion)

Portrait promo clips (1080x1920, 60 fps), one composition per clip and language:
`Waterfall-EN/DE` (clip 03, cozy night), `Rifthollow-EN/DE` (clip 05, a
narrated cinematic trailer: the Rifthollow's origin saga and a Sylvaroth teaser;
delivered and closed), `Sylvaroth-EN/DE` (clip 06, the Warden of Roots
introduced in one performance on the Ancients' test stage) and `RubbleWarden-EN/DE`
(clip 07, a devlog mini clip cut from the earth elemental's test fight). Delivered clips are archived outside
the project with their scripts once posted (`~/Desktop/Duskroot_Archive/`:
`2026-09-29_tiktok_promo_clips_01_02.zip`, `2026-09-30_tiktok_promo_clip_04.zip`).

## Binding rules (user 2026-09-29)

- Every clip in German and English; book pages (Dämmerkodex) in the clip's
  language.
- No HUD, no world UI labels, flashlight off, rift tool away; mobs only when a
  clip is about one (the capture enforces all of it).
- End card: only the logo and the localised date of the closed Playtest
  ("Spring 2027" / "Frühjahr 2027"; user 2026-09-30: Spring 2027 is the
  private closed Playtest, the alpha release follows it; the profile is to read
  "Closed Playtest: Spring 2027"; the end card text itself stays as it is).
- Videos ship **silent** unless the user asks for sound in a clip: then it is
  made here (clip 05: narrator, the user's own music, trailer sounds). Silent
  clips get a music prompt and ElevenLabs sound-effect prompts in their folder;
  every clip gets a description and hashtags.
- Captures only after the user's release; music is never generated (only the
  user's own pieces from `game/assets/runtime/audio/music/`).
- Delivered clips are never edited again.

Setup: `npm install` in this folder. `public/fonts/PixelifySans.ttf` is the
game's font (`game/art/fonts/`) and `public/brand/duskroot_logo.png` is
`game/art/references/game_style/main_logo.png`; `src/brand.ts` holds the
palette, the release date and the video size.

## Footage (git-ignored, reproducible)

Capture the scripted scene in the real game (PNG frames and `events.json`
with the frame of each beat and, for clips that need it, a per-frame screen
track). Close the Godot editor on the same checkout first:

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path game --fixed-fps 60 \
  --script res://tests/capture_promo_clip.gd -- waterfall
```

Frames land in `artifacts/promo/<clip>/`; copy the folder to
`public/footage/<clip>/`. Add `stride=30` for a quick framing check. The
waterfall clip needs the A4.7 connected water (commit `eeb117e9` or later,
seed 1): capture from a checkout of that state.

Book pages or cards (Dämmerkodex) for a clip are rendered per language with
`DUSK_CODEX_LANG=en|de` and the clip's findings in `DUSK_CODEX_PROGRESS`
(`tools/blender_pixel/ui/dusk_codex/cards.py`).

## Narration, sounds and music (clip 05)

- Narrator: `narrator.json` (the channel's voice, chosen by the user). A
  narration script (`narration/<clip>.json`, one line per beat, `en` and `de`)
  is voiced with `python3 tools/audio/elevenlabs_voice.py
  promo/tiktok/narration/rifthollow.json --out promo/tiktok/public/narration/rifthollow`
  (about one credit per character; `--dry-run` counts first), then measured with
  `python3 tools/narration_timing.py public/narration/rifthollow` (line lengths
  and pauses: the edit times every scene and cut to the read of each language).
- Trailer sounds: rows in `sfx/<clip>.md` (the game catalogue's format), made
  with `python3 tools/audio/elevenlabs_sfx.py --plan promo/tiktok/sfx/clip05.md
  --out promo/tiktok/public/sfx/clip05`. Game sounds and music come through the
  link `public/game_audio` (-> `game/assets/runtime/audio`).
- Force runes for the finale: `python3 tools/rune_glyphs.py`.
- Shots: `capture_promo_clip.gd -- rifthollow shot=<name>` (see
  `tests/promo/promo_rifthollow.gd` SHOTS), each copied to
  `public/footage/rifthollow_<name>/`. The Sylvaroth teaser uses his pilot frames
  (`public/footage/sylvaroth_pilot/`) until his game integration lands.

## Clip 06 "Sylvaroth" (user 2026-10-02)

- One scripted performance on the Ancients' test stage, only the Ancient in the
  picture (`tests/promo/promo_sylvaroth.gd`): his heart under the soil, rising,
  awakening, a walk, his wrath (five clips), calmed, sinking back. The same
  performance is recorded once per camera:
  `capture_promo_clip.gd -- sylvaroth shot=vista|hero|chest`; link each pass
  instead of copying it (`ln -s ../../../../artifacts/promo/sylvaroth_<camera>
  public/footage/sylvaroth_<camera>`, about 6.5 GB per pass).
- `src/clips/sylvaroth/plan.ts` cuts between the cameras along the performance;
  the narration (`narration/sylvaroth.json`, takes in
  `public/narration/sylvaroth/`) sets how long each calm stretch lasts. His
  rising and his wrath have no narration.
- Sound rule of this clip (user): nothing may clash with the narrator and his
  own sounds must be heard. No ambience bed; his game sounds sit on the cues the
  capture recorded (`cue:<id>` in `events.json`) and are turned down while a
  line is spoken; the user's track `public/music/rifthollow_descent.mp3` lies
  under the middle of the clip. Render with a lift and the limiter:
  `CRF=18 tools/render_chunked.sh Sylvaroth-DE <out.mp4> <frames> 5`.

## Clip 07 "Rubble Warden" (user 2026-10-10)

- A devlog mini clip, light on purpose: it introduces the idea of the cave mini boss (it
  rests as a heap, puts itself together, fights with free hands, has two phases) and is
  not a trailer. Silent, with a music prompt and sound prompts in its folder.
- Footage: the one unbroken test fight, `capture_promo_clip.gd -- elemental`
  (`tests/promo/promo_elemental.gd`), copied or linked to `public/footage/elemental/`.
  The take is delivered raw as `Geroellwaechter_Testkampf.mp4`. The warden fights by
  itself, so a new take fights differently: the cuts and views in
  `src/clips/rubblewarden/plan.ts` are source frames of this take, and a recapture
  means a new cut.
- The figure is small in the frame, so every cut is a punch-in by a whole number (2x or
  3x, nearest-neighbour) around a footage point, and the shake moves in whole footage
  pixels. Hits come from the `cue:` events of the take.
- Render: `npx remotion render RubbleWarden-DE out/Duskroot_Geroellwaechter_DE.mp4
  --muted --crf=14` (and `-EN`).

## Preview and render

```bash
npx remotion studio
npx remotion render Waterfall-EN out/Duskroot_Waterfall_EN.mp4
```

Captions and camera moves follow the beats in `events.json`, so a recapture
with a different tempo stays in sync. The effects (vignette, saturation) use
WebGL, which `remotion.config.ts` enables.

Remotion is free for individuals and teams of up to three people.
