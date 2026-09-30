# Clip 05 "The Rifthollow": trailer sound effects

Trailer-only sounds for the Remotion edit (not game events), generated with
`tools/audio/elevenlabs_sfx.py --plan promo/tiktok/sfx/clip05.md --out promo/tiktok/public/sfx/clip05`.
Row format and prompt rules as in `Documentation/audio/sfx-master-plan.md` (§2, §4).
Game sounds (ambience, steps, sits, rift pulse, waterfall) come from
`game/assets/runtime/audio/sfx/`; Sylvaroth's own sounds come with his game integration.

| Event | Trigger | Var | Sec | Loop | Infl | Bus | Prio | Prompt |
|---|---|---|---|---|---|---|---|---|
| `sfx_promo_rift_open` | cold open: the rift line tears across the black | 2 | 3 | no | 0.4 | SFX | P | Deep tearing crackle of glowing energy splitting the ground open, a rising electric hum over a low sub bass swell, cinematic, clearly audible, no music, no voices |
| `sfx_promo_rift_exhale` | the rift breathes out, the Rifthollow appears | 2 | 3 | no | 0.4 | SFX | P | A huge soft exhale of air rushing out of the earth, breathy wide whoosh with a warm low hum underneath, cinematic, clearly audible, no music, no voices |
| `sfx_promo_trailer_hit` | title word and the final beat | 2 | 4 | no | 0.5 | SFX | P | Cinematic trailer impact, one deep boom with a long low rumbling tail, powerful sub bass, full and present, no music, no voices |
| `sfx_promo_riser` | build-up before the Sylvaroth teaser | 2 | 5 | no | 0.4 | SFX | P | Cinematic tension riser, an airy whoosh and a low drone slowly swelling louder and stopping abruptly at the peak, no music, no voices |
| `sfx_promo_heartbeat` | darkness before Sylvaroth, the crystal pulses | 2 | 8 | no | 0.6 | SFX | P | Slow deep heartbeat, two heavy muffled thumps per beat at about 50 beats per minute, resonant and woody, clearly audible, full and present, no music, no voices |
| `sfx_promo_ground_tremor` | night grove: the ground shakes, roots stir | 2 | 5 | no | 0.35 | SFX | P | Earth tremor in a forest at night, deep rumbling ground, creaking roots and rustling leaves, small pebbles rattling, clearly audible, no music, no voices |
| `sfx_promo_whoosh` | location cross-fades | 3 | 1.5 | no | 0.5 | SFX | P | Soft cinematic transition whoosh, an airy swoosh passing close by, smooth and warm, no music, no voices |
| `sfx_promo_fireflies_scatter` | fireflies scatter when the ground shakes | 2 | 2 | no | 0.5 | SFX | P | A flurry of tiny wings fluttering away at once with leaves rustling, night forest, close, no music, no voices |
| `sfx_promo_rune_glow` | the eight force runes light up | 2 | 3 | no | 0.4 | SFX | P | Low warm resonant hum swelling up like glowing stone, soft woody tone with a breath of air, warm and rounded, no glass, no bells, no music, no voices |
