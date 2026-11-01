# Alpha plan — Speech and emote bubbles

Pixel bubbles over figures in the HUD style (track B of the UI plan of
2026-10-24): the rift tool's hints and messages over the player figure, mob
reactions and player emotes (co-op ready); the interact prompt's small
bubble of 2026-10-24 was taken back on 2026-10-26. Built on branch
`feature/speech-bubbles`. Every decision here was
given by the user; open details are asked, not decided.

The look is taken from a third-party reference sheet (192 x 208 px, 16 px
cells: glyphs in three grow steps with and without a bubble, six empty
bubble sizes), kept outside the repository. It is a reference only: nothing
of it is copied, traced or shipped; the art is rebuilt in the Blender pixel
pipeline.

## 1. Decisions (user, 2026-10-24 and 2026-10-25)

| Topic | Decision |
|---|---|
| Uses | (1) the mode wheel's name hints and the rift tool's messages, shown as a bubble **over the player figure**, no longer in the HUD; (2) mob reactions; (3) player emotes, co-op ready; (4) the interact prompt: its key icon sat **inside a small bubble**; taken back 2026-10-26 (user: a rift or an animal does not speak), the key shows **alone** over every thing and animal again |
| Look | **HUD style**: dark body, light pixel outline, teal accent, coloured glyphs (palette in §3) |
| Build | **Blender pixel pipeline** (`docs/pipeline/README.md`, `tools/blender_pixel/`): the text bubble's body as a **9-slice** (stretchable for text, tail centred below) plus a **fixed 16 px emote bubble**; every glyph in **three grow steps**, loop frames for Zzz, note and dots; packed sheet + manifest JSON. The art is shipped only after the user approves the review sheet, as a new `game/assets/runtime/ui/bubbles/v1/` |
| Emote set | Reaction: `!`, `?`, `!?`, `…`. Feeling: heart, broken heart, anger vein, sweat drop. State: Zzz, music note, idea crystal. Social: thumb up, thumb down, greeting (sun / moon) |
| Player input | **V tapped** waves as today (`emote_wave`); **V held** past `EmoteWheel.HOLD_SECONDS` opens a small HUD-style emote wheel, **releasing V picks** the entry under the cursor or stick |
| Mob triggers | Perception (`!` on spotting the player, `?` on losing the track), rest (Zzz while sleeping or in night rest), taming and affection (heart / broken heart, e.g. the Moosling), fight and flight (anger at an attack's start, sweat when fleeing hurt) |
| Hint content | The hint bubble shows **only the new name**: the mode after a mode switch (`Bauen`), the layer after a layer switch (`Form`); no list of all names, no key icon. *Superseded 2026-10-25: the hint stays in the HUD (see "Fewer bubbles")* |
| Font | Text bubbles use **Pixelify** (the lore and world font, `DuskrootTypography.LORE_*`), mixed case, set on whole texels |
| Emote wheel | **One ring of 8 places**: `!`, `?`, heart, thumb up, thumb down, greeting, note, Zzz (clockwise from the top). The other emotes stay mob reactions |
| Greeting | **One emote** `greet`: the sun by day, the moon by night, after the world clock |
| Languages | Every text in German and English: bubble texts are measured per language, the emote names live in `data/localization/ui.json` |
| Art (2026-10-25) | The review sheet is **approved**: shipped as `game/assets/runtime/ui/bubbles/v1/` with a dated backup |
| Fewer bubbles (2026-10-25) | Bubbles for everything were too much: the **mode and layer hint** after a switch and **every discovery** (new material, new shape, a learned piece, a recipe, a find) go **back to the HUD** as before. In the bubble stay the rift tool's other messages, the interact key, player emotes and all four creature triggers |
| Sounds (2026-10-25) | Bubbles **appear silently** (hints, messages, reactions, the prompt); a player's emote speaks with the figure's **existing gibberish voice by mood** (`emotes.json` `voice`); the emote wheel uses the **mode wheel's** tick and mode sounds. Nothing generated. Since 2026-10-26 the figure reads its bubbles in its own syllable voice and calls its emotes (`emotes.json` `call`, [voice-palette.md](voice-palette.md)) |

## 2. Emote ids

`game/data/ui/emotes.json` is the one table; code never names a glyph that
is not in it (an unknown id is refused and noted once: fails closed).

| Id | Group | Glyph art | Loop | In the wheel |
|---|---|---|---|---|
| `alert` | reaction | `!` | – | slot 0 |
| `question` | reaction | `?` | – | slot 1 |
| `surprise` | reaction | `!?` | – | – |
| `dots` | reaction | `…` (one, two, three dots) | yes | – |
| `heart` | feeling | heart | – | slot 2 |
| `heartbreak` | feeling | broken heart | – | – |
| `anger` | feeling | anger vein | – | – |
| `sweat` | feeling | sweat drop | – | – |
| `sleep` | state | Zzz | yes | slot 7 |
| `note` | state | music note | yes | slot 6 |
| `idea` | state | idea crystal | – | – |
| `thumb_up` | social | thumb up | – | slot 3 |
| `thumb_down` | social | thumb down | – | slot 4 |
| `greet` | social | sun by day, moon by night (two glyphs) | – | slot 5 |

Fifteen glyphs (the greeting has two), each in grow steps `0`, `1`, `2`
(small, middle, full); `dots`, `sleep` and `note` add loop frames played on
the beat while they show.

## 3. Art (B1)

- **Pixel grid**: one bubble texel is `WorldBubble.PIXEL_SIZE` metres, the
  same as the interact prompt (`InteractPrompt.PIXEL_SIZE`, 0.042 m), snapped
  to whole screen pixels under the game camera (`DamageNumbers.texel_metres`).
- **Emote bubble**: a fixed 16 x 16 px cell: the body and the tail centred
  below it; a glyph's full step fits the body's inner field.
- **Text bubble**: a 9-slice body (corner, edge and centre pieces) whose edges
  and centre repeat, and the tail as its own piece centred under the bottom
  edge. The same body held the interact prompt's key icon (B4) until
  2026-10-26.
- **Palette**: taken from the HUD's shipped parts (`hud/v2`, `bars/v1`): the
  body in the plaque's dark navy, the outline light (the HUD's paper tone),
  the line between them the HUD's near-black, a teal rim inside the body;
  each glyph keeps its own colours (heart red, sweat and broken heart blue,
  sun gold, crystal teal, `!` and `?` the HUD's light paper with the teal).
- **Pipeline**: `tools/blender_pixel/bubbles/` builds every shape as geometry
  in Blender (extruded and bevelled curves under one fixed orthographic front
  camera and the toon light), renders a supersampled albedo and light pass
  through the shared render rig, and posts it with the shared Pillow steps
  (`pixelpost`: binary alpha, majority downsample, palette snap, outline,
  orphan clean-up). Output: `build/bubbles/` (frames, the packed sheet,
  `manifest.json`) and the review sheet `build/bubbles/review.png` (every
  glyph in the emote bubble, the 9-slice with sample texts, at 1x, 2x and 3x
  on a world and a HUD background).
- **Gate**: the review sheet goes to the user. Nothing is integrated before
  the approval; approved art goes to `game/assets/runtime/ui/bubbles/v1/`
  (sheet, manifest), with a dated backup outside `game/`.

## 4. Runtime (B2–B6)

| Part | What it does |
|---|---|
| `BubbleArt` | Reads `res://assets/runtime/ui/bubbles/v1/manifest.json` and its sheet once: glyph frames, the emote bubble, the 9-slice pieces. Missing or broken art makes it **unavailable**: no bubble is drawn (fails closed), said once |
| `WorldBubble` (Node3D) | One billboard bubble, modelled on `InteractPrompt`: texel-snapped size, a beat-stepped pop (the prompt's `POP_STEPS` for the body, the glyph's grow steps one per beat), a texel's bob on the beat, loop frames on the beat. Shows either a glyph in the emote bubble or Pixelify text in the 9-slice body (wrapped to at most `TEXT_LINES` lines of `TEXT_WIDTH` texels). It closes with the pop steps reversed |
| `OverheadBubbles` (Node3D) | One per actor, over its head: **one bubble per head**. A request replaces the shown bubble when its priority is at least the shown one's (§5); a lower one is dropped. Head height: the player's from `StatusFeedback` (the stun stars' height), a creature's from its kind (`Creature.head_height()`: the height its health bar uses, handed over by `MobBars.show_creature`, else its collision shape's top). A creature's reaction starts only while its head is in the camera's view |
| Messages (B3) | `RiftTool.say(text, to_bubble)` counts its messages; `ModeWheelHud` sends each one to the player's bubbles for `RiftTool.MESSAGE_SECONDS` and stops drawing it. A discovery is said with `to_bubble` false and stays in the HUD, as do the mode and layer hint and the matter flashes (user 2026-10-25). Where the bubble art is unavailable the HUD keeps drawing every message (it is never lost) |
| Interact prompt (B4) | Built 2026-10-24 (`InteractPrompt` drew the 9-slice body round its key icon), removed 2026-10-26 on the user's word: the key shows alone, with its bob and press |
| Mob reactions (B5) | `Creature.react(emote_id)` on the creature base: refused for an unknown id and inside the creature's cooldown for that emote (§6), else it emits `reacted(emote_id)`; the creature's `OverheadBubbles` show it. One-line hooks at the kinds' transitions (§5). Guarded for every mob, Elemental and Ancient by a guard test |
| Player emotes (B6) | `EmoteWheel` (HUD control in the mode wheel's style, 8 places). A pick becomes an `EmoteEvent {actor_id, emote_id, tick}` (serialisable, validated) that goes through the session: `DuskrootSession.send_emote()` applies it locally today and is the one place an RPC goes in A5; `apply_emote()` validates it and shows it on that actor's bubbles. Simulation (the event, its checks) stays apart from presentation (the bubble) |

## 5. Triggers and priority

Priority: **hint > player emote > mob reaction** (`OverheadBubbles.HINT`,
`EMOTE`, `REACTION`). A tool message counts as a hint. A request of the same
priority replaces the shown bubble (the newest wins).

| Trigger | Emote | Where |
|---|---|---|
| Rift tool message (not a discovery) | text: the message | `RiftTool.say()` → `ModeWheelHud` |
| Player picks in the wheel | the picked emote | `EmoteWheel` → `EmoteEvent` |
| Creature spots the player | `alert` | the kind's perception gained (B5 inventory) |
| Creature loses the player's track | `question` | the kind's chase dropped (not on the player's death) |
| Creature sleeps or rests at night | `sleep` (again after its cooldown while it rests) | the kind's rest state |
| Taming succeeds, petting | `heart` | the kind's taming (Moosling) |
| Taming refused or failed | `heartbreak` | the kind's taming |
| Creature starts an attack | `anger` | the kind's attack start (once per fight through the cooldown) |
| Creature flees hurt | `sweat` | the kind's flight after a blow |

Where each kind calls `react` (B5; a hook may call every tick, the cooldown
gates it):

| Kind | Spots | Lost | Rest | Taming | Attack | Flees hurt |
|---|---|---|---|---|---|---|
| Slime (`SlimeBrain`) | `_give_chase` | chase given up (two ways) | while asleep | – | lunge, spit | – |
| Moosling | wary or curious | back to idle | – | trust reaches the need: heart; `tame()` heart, refused near it: broken heart | – | a blow |
| Fadenfuchs | wary or curious | back to idle | while sleeping (rest loop) | – (later) | – | a blow |
| Fragment mobs (`FragmentMob.set_state` and a `reactions` table per kind; out of a recoil only fleeing shows) | Glutkäfer alert, Eisschnepfe alert, Hohlspinne hunt / descend / wall leap, Erzknacker threaten | Glutkäfer and Hohlspinne home, Eisschnepfe circle, Kiesel-Molch and Erzknacker calming down (a line each) | Hohlspinne rest (and while resting) | – | bite, spit, dive, shards, frost feather, stomp, wind-up, slam, strike, web | Eisschnepfe retreat, Hohlspinne back off, Glimmfalter flee |
| Elementals (`ElementalActor`) | assembling (the player enters) | leaving | – (a heap, no sleep) | – | an attack chosen | – |
| Ancients | – (scripted stage actors) | | | | | |

Their head height: the one each kind hands `MobBars.show_creature` (its
bar's), else the top of its collision shape (`Creature.head_height`).

## 6. Timing and cooldowns

Named constants (code) or per-emote values (`emotes.json`):

| Value | Default | Where |
|---|---|---|
| Hint shown | `ModeWheel.HINT_SECONDS` (1.2 s) | unchanged |
| Message shown | `RiftTool.MESSAGE_SECONDS` (1.6 s) | unchanged |
| Emote shown | per emote, `seconds` (2.0 s; loops 3.0 s) | `emotes.json` |
| Creature cooldown per emote | per emote, `cooldown` (6 s; `sleep` 8 s; `anger` 12 s) | `emotes.json` |
| Creature gap after any reaction | `Creature.REACT_GAP_SECONDS` (1.0 s) | code |
| Player emote repeat gap | `EmoteEvent.REPEAT_TICKS` (one second of physics frames) | code |
| Wheel hold threshold | `EmoteWheel.HOLD_SECONDS` (0.3 s) | code |

## 7. Godot patterns (GodotPrompter)

| Skill | Picked | Rejected, and why |
|---|---|---|
| hud-system | World-space billboards (`Sprite3D`, `Label3D`) as the interact prompt and the damage numbers already are: texel-snapped pixel art at the figure, drawn after the world's see-through layers | A screen-space `Control` projected each frame (the `MobBars` way): its native 9-slice is tempting, but it leaves the world's texel grid and would be a second way to place things over heads next to the prompt |
| 3d-essentials | Unshaded billboards of binary-alpha art drawn blended, no depth test, no shadow, their order fixed by render priority (body, glyph, text): the interact prompt's look, which the shader catalogue already holds (`GeneratedLooks`); the 9-slice is composed once per size on the CPU into a cached `ImageTexture` | Alpha scissor (opaque pass: the render priority would no longer order body and glyph, and a new look to compile), a `SubViewport` per bubble (a render target each), a `NinePatchRect` in a viewport texture |
| input-handling | `emote_wave` stays one rebindable action, read as press and release events in `App._unhandled_input`; the hold time decides tap (wave) or wheel | Polling `Input.is_action_pressed` each frame (misses a short tap under load); a second action for the wheel (one more binding to learn) |
| multiplayer-sync | A player emote is a discrete, validated **event** (`EmoteEvent`) sent once on a reliable channel later | Synchronising a "current emote" property with `MultiplayerSynchronizer` (a one-shot would be missed or repeated between snapshots) |

## 8. Open

- The emote wheel's gamepad button, with the open pad question of A5.5.
- Other players' bubbles (A5): `DuskrootSession.apply_emote` takes their
  events; their bodies' bubbles come with the remote bodies.
- NPC barks in bubbles (A7.5, `villages-and-npcs.md`) reuse `OverheadBubbles`.
- Speaking bubbles (user 2026-10-26): the text types in and the bubble grows
  with it while the figure reads it in its syllable voice;
  [voice-palette.md](voice-palette.md).
