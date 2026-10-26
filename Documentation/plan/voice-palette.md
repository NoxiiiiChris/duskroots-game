# Alpha plan — Voice palette

The figures' voices for speech bubbles (user 2026-10-26: "a whole palette of
sounds, as in Animal Crossing, to breathe life into the game"). A speaking
figure reads its bubble's text aloud in syllables of its own made-up voice,
letter by letter, while the text types into a bubble that grows with it.
Built on the speech bubbles (`speech-bubbles.md`) on branch
`feature/voice-palette`. Every decision here was given by the user; open
details are asked, not decided.

## 1. Decisions (user, 2026-10-26)

| Topic | Decision |
|---|---|
| Way of speaking | **Syllables like Animal Crossing**: a palette of short syllables per voice; a bubble's text is read letter by letter, fast and pitched, so the rhythm and length of the real words are heard, never words themselves |
| Source | **Generated syllables** (ElevenLabs, `duskroot-audio`): organic like the voices already in the game; a pilot first, credits named by a dry run before every batch, a listening page for the sign-off |
| Speakers | **The player figure** (its tool messages in the bubble and its emotes), the **NPCs** (the system is built for them now, used from A7.5) and the **narrator** (tutorial). Creatures keep their own sounds; the rift tool has no voice |
| Text | **Typewriter**: the letters appear one after another in time with the voice, and the **bubble grows with the text** as it is typed (user: livelier) |
| Character | The pilot compared **three styles**: warm and soft, bright and cute, muted and mystic. After listening (2026-10-26): the **four base voices are all bright and cute**; warm and mystic make the **narrator** |
| Narrator | A **narrator voice** of its own for the tutorial (user 2026-10-26): **warm and mystic**, newly made with clean syllables, the mystic pilot's hum a soft bed under it. Its place in the system is built now, its texts come with the tutorial |
| Voices | **Four base voices** (for example bright, warm, deep, raspy) **plus a pitch**: every player and NPC takes one type and a pitch of its own |
| Player's voice | **Chosen in the settings** (Audio: voice type and pitch, with a sample); in co-op the others hear the choice |
| Emotes | A **short call from the palette**: one to three syllables of the speaker's own voice with the mood's melody (a question rises, a broken heart falls). It replaces the gibberish phrases of 2026-10-25 (`emotes.json` `voice`) |
| Volume | A **slider of its own, "Voices"** beside Master, Music, Ambience, Effects and Interface (`audio.md` §9; 0 = off) |
| Repetition | Every new message speaks; the **same message again shortly after** (each click on "Not enough material") stays silent, its text still shows |

## 2. Production (packages V1 and V2)

- **Syllable sheets**: per voice one generated take that speaks a list of
  distinct short syllables (consonant + vowel) one by one with clear pauses.
  `tools/audio/voice_slice.py` cuts it at the pauses into single syllables,
  trims and levels them; the sheet itself never enters the game.
- **Pilot (V1)**: one sheet per style (three takes), sliced, on a listening
  page that also plays sample sentences in both languages read by each
  style. The user picks the style (or a mix per base voice).
- **Voices (V2)**: the four base voices in the cute style (the pilot's cute
  sheet is the bright one) and the narrator (warm and mystic), each a sheet,
  sliced, signed off on the listening page ("Alle freigegeben",
  2026-10-26), then shipped by `tools/audio/voice_ship.py --version 1` as
  `game/assets/runtime/audio/voices/v1/<voice>/syl_NN.ogg` (bright 44, soft
  24, low 51, raspy 39, narrator 13 syllables; the narrator's bed is the
  mystic pilot's hum, 0.3 to 6.3 s of its sheet), the palette
  `game/data/audio/voices.json`, the license register
  `Documentation/audio/voice-provenance.json` (sheet, prompt, model, where
  each syllable sat, hashes; its own file, as `import_sfx.py` rewrites
  `sfx-provenance.json` from the sound catalogue alone) and the dated
  backup `~/Desktop/Duskroot_Archive/2026-10-26_voices_v1/` (the sheets and
  the cut syllables). A shipped version is never written again: a change
  is a new version folder.
- Prompts follow `duskroot-audio` §0: audible content, close and dry, no
  reverb (Godot adds it), never "quiet" or "silence".

## 3. Runtime (packages V3 to V5)

| Part | What it does |
|---|---|
| `VoicePalette` | Reads `voices.json`: per base voice its syllables; the letter map (each letter of either language to one syllable slot, vowels to open syllables; umlauts and ß to their base letters; digits and signs silent; a space a short rest) |
| `VoiceSpeaker` (presentation) | Plays a text's syllables at the typewriter's pace on the `Voices` bus: the speaker's base pitch, a small jitter per syllable from a seed of speaker and text (the same line always sounds the same), a sentence melody (`?` rises at the end, `!` a little louder and higher, `…` falls and slows). An emote's call: its syllable count and contour from `emotes.json` |
| `WorldBubble` | Types the text in time with the speaker and grows its 9-slice body with the typed text (line by line, whole texels); a bubble without a voice types at the same pace silently |
| Settings | The `Voices` slider and bus; the player's voice type and pitch with a sample; serialised with the player's identity for co-op (A5) |
| NPCs | `VoiceSpeaker.of(npc).configure(voice, pitch, true)` gives a villager its voice, heard from where it stands; `OverheadBubbles.say` then reads its barks aloud (A7.5, `villages-and-npcs.md`) |

The pace, the jitter, the contours and the repeat window are named
constants, tuned on the pilot.

### Built (V3, 2026-10-26)

- `VoicePalette` reads `voices.json` once and leaves a voice with a bad
  kind, no syllables or a file that does not load out (said once), so a
  speaker with an unknown voice stays silent. Letters a to z take slot
  `(index * 7 + 3) mod count`; umlauts, ß and accents read as their base
  letter.
- `VoiceLine` is the schedule both sides share: per character when it shows,
  per letter its syllable, pitch, level and length; 16 letters a second, a
  space 0.8 steps, a sign of `,.;:!?…–-` 2 steps; jitter ±4 %, `?` rises 8 %
  per syllable over the last three, `!` 5 % higher and at full level (a line
  at 0.85), a trailing `…` falls 6 % and slows 1.25 times; an emote's call
  is one syllable per factor of its contour, 1.4 steps apart. All as on the
  listening page.
- `VoiceSpeaker` (a node on the speaking figure) plays a line on one
  `AudioStreamPolyphonic` player on the `Voices` bus: each syllable cut after
  0.8 of its step plus 30 ms (the page's envelope), syllables more than
  150 ms late (a pause, a hitch) skipped, the narrator's bed under its line
  at 0.22, swelling in over 0.3 s and out over 0.6 s. Pattern picked: one
  polyphonic player per speaker, its own bus; rejected: a pool shared with
  the effects (`AudioDirector`), which a fast line would drain, and a mixed
  `AudioStreamGenerator` (sample-exact, but a GDScript loop per sample).
  Syllables start on the frame they are due (up to a frame late).
- `WorldBubble` types after its pop, a beat showing the letters it speaks,
  and grows: as wide as its widest typed line, a line higher as a line
  begins (the top rises, the tail stays). Then it stands its seconds (a tool
  message `RiftTool.MESSAGE_SECONDS`). `BubbleArt` fills a body's middle at
  once, as a growing bubble builds a body each beat.
- `OverheadBubbles.say` reads a text aloud through the figure's
  `VoiceSpeaker` (none: it types silently); the same text within 4 s
  (`REPEAT_SECONDS`) is silent and shows whole, or keeps standing while it
  still shows. An emote's call starts with its glyph's first grow step;
  creatures have no `VoiceSpeaker` and keep their own sounds.
- `emotes.json` `call` replaces `voice` (the gibberish takes of
  2026-10-25): the wheel's eight and surprise, broken heart and sweat have a
  call; dots, anger and idea stay silent.
- Settings: `audio/voices_volume` drives the `Voices` bus
  (`AudioSettingsAdapter`, after Interface); `audio/player_voice` (bright,
  soft, low, raspy) and `audio/player_pitch` (0.8 to 1.6, default 1.2) are
  a `VoiceChoice` (`VoiceSettingsAdapter`) the session keeps as
  `player_voice` and gives the player's figure; a new voice speaks a sample
  at once, a button speaks it for a new pitch. `VoiceChoice.to_dict` /
  `from_dict` carry it with the player's identity in A5.
- Tests: `test_voice_palette.gd` (suite `voice-palette-tests`),
  `tools/audio/test_voice_ship.py`.

## 4. Open

- The narrator's look on screen (its own bubble or a panel) with the tutorial.
- Pace (letters per second) and the melody's strength, on the pilot: built
  with the listening page's values (16 letters a second, pitch 1.2), to be
  heard in the game.
- Credits per batch: named by the dry run, each batch only after a yes.
