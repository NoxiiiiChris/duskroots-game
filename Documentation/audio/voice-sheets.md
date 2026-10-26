# Voice palette syllable sheets

Sources of the voice palette ([plan/voice-palette.md](../plan/voice-palette.md)), kept apart from the game's
catalogue (`sfx-master-plan.md`) so `tools/audio/import_sfx.py` never imports a sheet: each take is cut into
single syllables by `tools/audio/voice_slice.py`. Same row format as the catalogue (the generator's parser).

```bash
python3 tools/audio/elevenlabs_sfx.py --plan Documentation/audio/voice-sheets.md --out audio_review/voice_v1 --dry-run
```

## Pilot (user 2026-10-26): one sheet per style

| ID | Trigger | Var | Sec | Loop | Infl | Bus | Prio | Prompt |
|---|---|---|---|---|---|---|---|---|
| `sfx_vox_sheet_warm` | voice palette pilot: syllable sheet, warm and soft | 1 | 15 | no | 0.7 | SFX | P | A warm soft friendly voice of a small cartoon creature saying a list of separate short nonsense syllables one at a time, a short gap after each: ba, be, bi, bo, bu, da, de, di, do, du, ma, me, mi, mo, mu, na, ne, ni, no, nu, la, le, li, lo, lu, pa, po, ta, to, ka, ko. Mid pitch, gently breathy, cosy and calm, every syllable short, round and clearly audible, no real words, close-mic, dry, no music, no reverb |
| `sfx_vox_sheet_cute` | voice palette pilot: syllable sheet, bright and cute | 1 | 15 | no | 0.7 | SFX | P | A bright cute high-pitched voice of a tiny cartoon creature chirping a list of separate short nonsense syllables one at a time, a short gap after each: ba, be, bi, bo, bu, da, de, di, do, du, ma, me, mi, mo, mu, na, ne, ni, no, nu, la, le, li, lo, lu, pa, po, ta, to, ka, ko. Playful and bouncy, every syllable short, crisp and clearly audible, no real words, close-mic, dry, no music, no reverb |
| `sfx_vox_sheet_mystic` | voice palette pilot: syllable sheet, muted and mystic | 1 | 15 | no | 0.7 | SFX | P | A soft mysterious breathy voice of a small otherworldly being saying a list of separate short nonsense syllables one at a time, a short gap after each: ba, be, bi, bo, bu, da, de, di, do, du, ma, me, mi, mo, mu, na, ne, ni, no, nu, la, le, li, lo, lu, pa, po, ta, to, ka, ko. Half-whispered with a strange airy hollow colour, calm and secretive, every syllable short and clearly audible, no real words, close-mic, dry, no music, no reverb |

## Voices (user 2026-10-26): four base voices in the cute style, the narrator warm and mystic

The bright base voice is the pilot's `sfx_vox_sheet_cute`; the narrator's soft bed is the pilot's
`sfx_vox_sheet_mystic` hum.

| ID | Trigger | Var | Sec | Loop | Infl | Bus | Prio | Prompt |
|---|---|---|---|---|---|---|---|---|
| `sfx_vox_sheet_soft` | base voice "soft" (cute style): syllable sheet | 1 | 15 | no | 0.7 | SFX | P | A soft gentle cute voice of a small cartoon creature chirping a list of separate short nonsense syllables one at a time, a short gap after each: ba, be, bi, bo, bu, da, de, di, do, du, ma, me, mi, mo, mu, na, ne, ni, no, nu, la, le, li, lo, lu, pa, po, ta, to, ka, ko. Mid pitch, round and cosy, friendly, every syllable short, crisp and clearly audible, no real words, close-mic, dry, no music, no reverb |
| `sfx_vox_sheet_low` | base voice "low" (cute style): syllable sheet | 1 | 15 | no | 0.7 | SFX | P | A low round cute voice of a chubby little cartoon creature chirping a list of separate short nonsense syllables one at a time, a short gap after each: ba, be, bi, bo, bu, da, de, di, do, du, ma, me, mi, mo, mu, na, ne, ni, no, nu, la, le, li, lo, lu, pa, po, ta, to, ka, ko. Deeper pitch but still cute and friendly, bouncy, every syllable short, crisp and clearly audible, no real words, close-mic, dry, no music, no reverb |
| `sfx_vox_sheet_raspy` | base voice "raspy" (cute style): syllable sheet | 1 | 15 | no | 0.7 | SFX | P | A slightly raspy scratchy cute voice of a small cheeky cartoon creature chirping a list of separate short nonsense syllables one at a time, a short gap after each: ba, be, bi, bo, bu, da, de, di, do, du, ma, me, mi, mo, mu, na, ne, ni, no, nu, la, le, li, lo, lu, pa, po, ta, to, ka, ko. Mid pitch with a little grain in the voice, playful, every syllable short, crisp and clearly audible, no real words, close-mic, dry, no music, no reverb |
| `sfx_vox_sheet_narrator` | narrator voice (warm and mystic): syllable sheet | 1 | 15 | no | 0.7 | SFX | P | A warm calm mysterious storyteller voice saying separate short nonsense syllables one at a time, a clear pause after each: ba, be, bi, bo, bu, da, de, di, do, du, ma, me, mi, mo, mu, na, ne, ni, no, nu, la, le, li, lo, lu, pa, po, ta, to, ka, ko. Low-mid pitch, soft, breathy, faintly otherworldly, every syllable short and clearly audible, no real words, close-mic, dry, no reverb |
