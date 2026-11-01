# Alpha plan — Audio

Decisions and specifications of §9 of the former single-file alpha
plan (split on 2026-09-30; section numbers kept, so references such as
"alpha-plan §9.x" still resolve here). Order, status and open questions:
the [roadmap](../alpha-plan.md). Every decision here was given by the user;
open details are asked, not decided.

## 9. Audio

- Style: **calm, magical** music (soft ambient/folk, lots of space, dreamy at
  night) plus UI, ambience and effect sounds.
- Sources: **sound effects from the ElevenLabs Sound Effects API** (user
  decision 2026-09-30; catalogue, prompts and generator in
  [audio/sfx-master-plan.md](../audio/sfx-master-plan.md), per-take manifest as
  license proof); **CC0 libraries** (license proof per file) and
  **code-synthesised sounds** remain allowed; no AI music service for now.
- **Title theme** (user, 2026-09-30): "A Chapter Of Cold Ink", composed by
  the user (full rights; `game/assets/runtime/audio/music/a_chapter_of_cold_ink.mp3`,
  sha256 `286c0c68…`). Title menu: plays, rests 12 s, plays again. In the
  world: subtle, first after 3–6 min, then every 10–20 min, 10 dB below the
  title, 8 s fade-in; fades out on world start (`MusicDirector`). Own music
  volume slider in the audio settings.
- **Time-of-day music** (user, 2026-09-30, both composed by the user): in
  the world the piece follows the clock: morning 06:00–10:00 "Sun Dappled
  Glade", day 10:00–17:00 "Midday at the Hollow Creek", dusk and night the
  title theme. Crossing dusk or dawn while a piece plays crossfades (8 s)
  into the next phase's piece; morning → day lets the morning piece finish.
  Frequency and level as above. More pieces from the user later.
- Volume sliders for Master (with mute), Music, Ambience, Effects and
  Interface.
- **Sound effects in the game** (user sign-off 2026-09-30: all 638 Playtest
  takes): import pipeline, `AudioDirector`, `AmbienceDirector`, world and
  creature hooks; architecture and open hooks in
  [audio/sfx-master-plan.md §6](../audio/sfx-master-plan.md).
- **Day length** (user 2026-09-30): a game day lasts **20 real minutes**
  (was 6); mob respawn stays 2 real minutes.
- **Codex (CLI) as second implementer** (e.g. synthesis tools or the audio
  system), Claude reviews; bus layout Master/Music/Ambience/SFX/UI behind the
  existing audio settings.
- **Voice palette** (user 2026-10-26): figures read their speech bubbles
  in generated syllables of their own voice, letter by letter like Animal
  Crossing, four base voices plus a pitch, a "Voices" slider; plan and
  decisions in [voice-palette.md](voice-palette.md).
- **Props a body passes** (user 2026-10-09): natural, dry, close foley;
  rustles in four takes, knocks and the plop in three (`sfx_prop_*`);
  plants under water stay silent.
