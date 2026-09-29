# Duskroot TikTok clips (Remotion)

Portrait promo clips (1080x1920, 60 fps), one composition per clip and language:
`Waterfall-EN/DE` (clip 03, cozy night) and `Moosling-EN/DE` (clip 04, meet the
Moosling). Clips 01 and 02 are archived outside the project
(`~/Desktop/Duskroot_Archive/2026-09-29_tiktok_promo_clips_01_02.zip`).

## Binding rules (user 2026-09-29)

- Every clip in German and English; book pages (Dämmerkodex) in the clip's
  language.
- No HUD, no world UI labels, flashlight off, rift tool away; mobs only when a
  clip is about one (the capture enforces all of it).
- End card: only the logo and the localised alpha date ("Spring 2027" /
  "Frühjahr 2027").
- Videos ship **silent**: sound is made outside. Every clip folder gets a
  music prompt, ElevenLabs sound-effect prompts, a description and hashtags.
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
  --script res://tests/capture_promo_clip.gd -- moosling
```

Frames land in `artifacts/promo/<clip>/`; copy the folder to
`public/footage/<clip>/`. Add `stride=30` for a quick framing check. The
waterfall clip needs the A4.7 stream network (capture from a checkout of that
branch).

The Moosling clip's concealed Dämmerkodex card is rendered per language with
the clip's findings:

```bash
DUSK_CODEX_LANG=en DUSK_CODEX_PROGRESS=$PWD/promo/tiktok/tools/codex_progress_moosling.json \
  python3 tools/blender_pixel/ui/dusk_codex/cards.py
cp build/codex/cards/ancients_sylvaroth_0.png promo/tiktok/public/footage/moosling/sylvaroth_card_en.png
```

## Preview and render

```bash
npx remotion studio
npx remotion render Moosling-EN out/Duskroot_Moosling_EN.mp4
```

Captions and camera moves follow the beats in `events.json`, so a recapture
with a different tempo stays in sync. The effects (vignette, saturation) use
WebGL, which `remotion.config.ts` enables.

Remotion is free for individuals and teams of up to three people.
