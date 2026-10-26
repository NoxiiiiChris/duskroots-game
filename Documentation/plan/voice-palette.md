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
  sliced, signed off on the listening page, then shipped as a new
  `game/assets/runtime/audio/voices/v1/` (OGG syllables + `voices.json`), with
  the license register (`sfx-provenance.json`) and a dated backup.
- Prompts follow `duskroot-audio` §0: audible content, close and dry, no
  reverb (Godot adds it), never "quiet" or "silence".

## 3. Runtime (packages V3 to V5)

| Part | What it does |
|---|---|
| `VoicePalette` | Reads `voices.json`: per base voice its syllables; the letter map (each letter of either language to one syllable slot, vowels to open syllables; umlauts and ß to their base letters; digits and signs silent; a space a short rest) |
| `VoiceSpeaker` (presentation) | Plays a text's syllables at the typewriter's pace on the `Voices` bus: the speaker's base pitch, a small jitter per syllable from a seed of speaker and text (the same line always sounds the same), a sentence melody (`?` rises at the end, `!` a little louder and higher, `…` falls and slows). An emote's call: its syllable count and contour from `emotes.json` |
| `WorldBubble` | Types the text in time with the speaker and grows its 9-slice body with the typed text (line by line, whole texels); a bubble without a voice types at the same pace silently |
| Settings | The `Voices` slider and bus; the player's voice type and pitch with a sample; serialised with the player's identity for co-op (A5) |
| NPCs | `VoiceSpeaker.speak(text, voice)` is the entry the villagers' barks use in A7.5 (`villages-and-npcs.md`) |

The pace, the jitter, the contours and the repeat window are named
constants, tuned on the pilot.

## 4. Open

- The narrator's look on screen (its own bubble or a panel) with the tutorial.
- Pace (letters per second) and the melody's strength, on the pilot.
- Credits per batch: named by the dry run, each batch only after a yes.
