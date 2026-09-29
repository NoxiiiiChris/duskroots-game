# Duskroot TikTok clips (Remotion)

Portrait promo clips (1080x1920, 60 fps), one composition per clip and language:
`Terraform-EN/DE` (clip 01, effects and tension) and `Codex-EN/DE` (clip 02, the
Dämmerkodex, quiet and mystic). User decisions: on-screen text in English and
German, devlog framing, the call to action is "follow".

Setup: `npm install` in this folder. `public/fonts/PixelifySans.ttf` is the
game's font (`game/art/fonts/`) and `public/brand/duskroot_logo.png` is
`game/art/references/game_style/main_logo.png`; `src/brand.ts` holds the
palette, the end card text and the video size.

## Footage (git-ignored, reproducible)

`public/footage/` is not committed.

**Terraform:** capture the scripted scene in the real game (PNG frames and
`events.json` with the frame of each beat). Close the Godot editor on the same
checkout first:

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path game --fixed-fps 60 \
  --script res://tests/capture_promo_clip.gd -- terraform spot=222,-102
```

Frames land in `artifacts/promo/terraform/`; copy the folder to
`public/footage/terraform/`. Add `stride=20` for a quick framing check.

**Codex:**

1. Build the book: `python3 tools/blender_pixel/ui/dusk_codex/build.py`.
2. Serve it and accept uploads:
   `python3 promo/tiktok/tools/codex_capture_server.py build/codex artifacts/promo/codex 8779`.
3. Open `http://localhost:8779/review.html`, wait for the frames to load, and
   paste `tools/codex_export.js` into the console.
4. Run `python3 promo/tiktok/tools/codex_footage.py artifacts/promo/codex`.
   It copies the frames and tints the glow masks.

## Preview and render

```bash
npx remotion studio
npx remotion render Terraform-EN out/Duskroot_Terraform_EN.mp4
```

Captions follow the beats in `events.json` and in the clips' step lists, so a
recapture with a different tempo keeps them in sync. The effects use WebGL,
which `remotion.config.ts` enables.

Remotion is free for individuals and teams of up to three people.
