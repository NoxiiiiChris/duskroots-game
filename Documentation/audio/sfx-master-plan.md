# Duskroots SFX master plan (v1, 2026-09-30)

Single source of truth for every sound effect of Duskroots. Open sounds per
feature live in [sfx-backlog.md](sfx-backlog.md); the reproducible workflow
is the `duskroot-audio` skill (`.claude/skills/duskroot-audio/SKILL.md`). The generator
`tools/audio/elevenlabs_sfx.py` reads the tables below directly (one row = one
event, `Var` = number of generations), so prompts are edited here only.

Sources change against plan/audio.md §9 (CC0 + code synthesis): effects are now
generated with the **ElevenLabs Sound Effects API** (user decision
2026-09-30). Music stays outside this plan.

## 1. Decisions (user interview, 2026-09-30)

| Topic | Decision |
|---|---|
| Sound identity | **Hybrid**: world and nature organic-realistic; UI and mystery slightly synthetic and "unreal" |
| Footsteps | **Ten surfaces**: grass, earth/forest floor, stone, gravel/scree, sand, snow, swamp/mud, shallow water, wood (plates, stairs), ash (volcano) |
| Ambience | Per biome (meadow/mixed forest, swamp, magic, snow, desert, volcano) a **day and a night loop plus a dusk layer** that mixes in the creeping unease at sunset |
| Weather and water | **Everything**: light/heavy rain, soft wind and gusts, thunder, snow drift, streams, waterfall, lake shore, lava |
| Actions | **Full list**: digging, hoe, sowing, watering, harvesting, chopping, mining, pickup, punch; **placing** per material group; **fusion** is the current crafting (altar panel); workbench/furnace/cauldron are planned (later) |
| Rift tool | **Hybrid**: lasso glassy-magical, reshaping earthy with a short eerie tail |
| Building | **Per material** (wood / stone / metal) |
| UI character | **Warm and muffled** (user 2026-09-30, crystal/glass version hurt the ears): wood, felt, leather, soft stone, low-mid tones; no glass, metal or high frequencies; import adds a low-pass |
| UI scope | Base UI, artefact panels (core stele, rune chest, fusion altar), Dämmerkodex, map + compass |
| Notifications | **Two families**: warm for progress, cold/foreign for mystery, and mystery carries a **distant voice** |
| Unease | **Place + night**: almost never by day, noticeable at night, stronger at rift spots, in the magic biome and in caves |
| Creatures | Rifthollow (player and NPCs), Slime, Moosling, Fadenfuchs, fragment mobs (Glutkäfer, Eisschnepfe, Kiesel-Molch) |
| Voices | Organic; the **Moosling is a friendly fragment**; every being gets its **own Duskroot accent matching its character** (see §4.8) |
| Rifthollow voice | **Gibberish speech** (syllable babble per speech bubble) plus effort sounds; pitch varied per NPC |
| Mystery | Rift pulse and traces, one Ancient timbre per element, night stingers, caves (A4.8) |
| Combat/feedback | **Full set**: punch, hurt, death/respawn, low HP, buff/debuff, status effects, energy, sleep |
| Variations | **Tiered**: footsteps 6–8, actions 4, UI 2–3, creatures 3–4, voices 6+, ambience 1 loop |
| Prompt style | **Mixed**: foley-technical for world/actions, atmospheric for mystery/ambience |
| Lengths | One-shots 0.3–2 s, stingers 2–5 s, ambience/weather loops **15 s** (user 2026-09-30, cost), except the 30 s pilot `sfx_amb_meadow_dusk` with the API loop mode; generated **dry**, reverb comes from Godot |
| Scope | Complete catalogue, priority **P** = needed for the closed Playtest (A9) and so for the alpha release, **L** = later |

## 2. Technical spec

**Generation (ElevenLabs Sound Effects API).**
- Endpoint `POST /v1/sound-generation`, model `eleven_text_to_sound_v2`.
- `Sec` → `duration_seconds` (API minimum 0.5 s: shorter one-shots are
  generated at 0.5 s and trimmed on import).
- `Infl` → `prompt_influence`: 0.6 foley (close to the text, reproducible),
  0.3 atmosphere (more freedom).
- `Loop` → `loop: true` for seamless ambience/weather loops.
- Every variation is its own generation of the same prompt; the API varies
  the result per call.
- Prompts describe audible content, never low loudness: words like "quiet",
  "faint", "silence" produced a near-silent loop in the pilot (max −50 dB).
  Ambience prompts say "clearly audible … full and present"; the level is set
  in Godot.
- Raw output goes to `audio_review/sfx_v1/<id>/<id>_NN.mp3` (outside `game/`)
  with a `manifest.json` (prompt, parameters, date, sha256) as license proof
  for the A8 license register. Nothing enters `game/` without review.

**Godot integration (A8, after review).**
- Buses as in plan/audio.md §9: Master / Music / **Ambience** / **SFX** / **UI**.
  Voices and creatures run on SFX.
- Variations: `AudioStreamRandomizer` per event; pitch jitter ±5 % (UI ±2 %,
  voices ±8 % plus a fixed per-NPC base pitch), volume jitter ±1.5 dB, no
  immediate repeats.
- Formats: one-shots as 44.1 kHz WAV (trimmed, 5 ms fade-in/out), loops as
  OGG Vorbis with loop enabled.
- Levels: one-shots peak −1 dBFS after trimming, loops normalised to
  about −24 LUFS, UI about 3 dB below world actions.
- Space: world sounds are 3D-positioned (`AudioStreamPlayer3D`); caves,
  rooms and cellars add reverb via bus effects or `Area3D` reverb buses.
- Unease: night stingers and distant voices are driven by a director
  (day ≈ 0, night + rift/magic/cave higher), not baked into loops.

## 3. Naming

`sfx_<category>_<subject>_<event>`; files `<id>_NN.<ext>`. Categories:
`step`, `amb`, `wx` (weather/water), `act` (actions/tools), `rift`, `fus`
(fusion), `bld` (building/furniture), `cft` (planned crafting), `ui`,
`codex`, `map`, `note` (notifications), `ply` (player feedback/status),
`vox` (Rifthollow voice), `cr` (creatures), `mys` (mystery), `cave`,
`prop` (props a body passes), `spl` (spells).

## 4. Catalogue

Columns: **ID** · **Trigger** · **Var** (variations) · **Sec** (generation
length) · **Loop** · **Infl** (prompt influence) · **Bus** · **Prio** ·
**Prompt** (ElevenLabs, English).

### 4.1 Footsteps (player; NPCs reuse them with lower volume)

| ID | Trigger | Var | Sec | Loop | Infl | Bus | Prio | Prompt |
|---|---|---|---|---|---|---|---|---|
| `sfx_step_grass` | step on grass | 8 | 0.5 | no | 0.6 | SFX | P | Single footstep of a small person in soft leather boots on short dry grass, gentle swish, close-mic, dry, no reverb, isolated game foley |
| `sfx_step_earth` | step on earth / forest floor | 8 | 0.5 | no | 0.6 | SFX | P | Single soft footstep in leather boots on packed forest soil with a few dry leaves and twigs, close-mic, dry, no reverb, isolated game foley |
| `sfx_step_stone` | step on stone / rock ground | 8 | 0.5 | no | 0.6 | SFX | P | Single footstep in leather boots on solid flat stone, light gritty scuff, close-mic, dry, no reverb, isolated game foley |
| `sfx_step_gravel` | step on gravel / scree | 8 | 0.5 | no | 0.6 | SFX | P | Single footstep in leather boots on loose gravel and small scree stones, crunchy shift, close-mic, dry, no reverb, isolated game foley |
| `sfx_step_sand` | step on sand | 8 | 0.5 | no | 0.6 | SFX | P | Single soft footstep sinking into dry desert sand, fine grainy hiss, close-mic, dry, no reverb, isolated game foley |
| `sfx_step_snow` | step on snow | 8 | 0.5 | no | 0.6 | SFX | P | Single footstep crunching into fresh cold powder snow, tight squeaky crunch, close-mic, dry, no reverb, isolated game foley |
| `sfx_step_mud` | step in swamp / mud | 8 | 0.5 | no | 0.6 | SFX | P | Single footstep in wet swamp mud, soft suck and squelch as the boot lifts, close-mic, dry, no reverb, isolated game foley |
| `sfx_step_water` | step in shallow water | 8 | 0.5 | no | 0.6 | SFX | P | Single footstep splashing through ankle-deep calm water, small splash and drip, close-mic, dry, no reverb, isolated game foley |
| `sfx_step_wade` | step wading at a lake shore (gait wade) | 6 | 0.7 | no | 0.6 | SFX | P | Single heavy step wading through knee-deep calm lake water, a leg lifted out and plunged back in, full deep splash and slosh with drips, close-mic, dry, no reverb, isolated game foley |
| `sfx_step_swim` | swimming stroke (gait swim, per stride) | 4 | 0.9 | no | 0.6 | SFX | P | One breaststroke swimming stroke in calm lake water, arms sweeping through the surface with a smooth watery swoosh and a gentle splash, close-mic, dry, no reverb, isolated game foley |
| `sfx_step_tread` | treading water (gait swim, standing still) | 3 | 0.9 | no | 0.6 | SFX | P | A swimmer treading water in a calm lake, hands sculling at the surface with soft sloshing and lapping, close-mic, dry, no reverb, isolated game foley |
| `sfx_step_wood` | step on wood plates, floors, stairs | 8 | 0.5 | no | 0.6 | SFX | P | Single footstep in leather boots on old wooden floor planks, hollow knock with a faint creak, close-mic, dry, no reverb, isolated game foley |
| `sfx_step_ash` | step on ash field / slag | 8 | 0.5 | no | 0.6 | SFX | P | Single footstep on volcanic ash and brittle slag, soft powdery crunch with tiny cinder crackle, close-mic, dry, no reverb, isolated game foley |
| `sfx_step_ladder` | climbing a ladder, per rung | 4 | 0.5 | no | 0.6 | SFX | P | Single hand and boot grabbing a wooden ladder rung, short wooden knock and creak, close-mic, dry, no reverb, isolated game foley |

### 4.2 Ambience (loops; the dusk layer fades in at sunset over day/night)

| ID | Trigger | Var | Sec | Loop | Infl | Bus | Prio | Prompt |
|---|---|---|---|---|---|---|---|---|
| `sfx_amb_meadow_day` | meadow / mixed forest, day | 1 | 15 | yes | 0.3 | Ambience | P | Mixed forest meadow on a mild day, clearly audible breeze moving through leaves, songbirds chirping at mid distance, steady insect hum, rich full nature soundscape, no music, no voices |
| `sfx_amb_meadow_night` | meadow / mixed forest, night | 1 | 15 | yes | 0.3 | Ambience | P | Mixed forest at night, clearly audible chorus of crickets, wind moving through the treetops, an owl hooting now and then, rich full night soundscape, no music, no voices |
| `sfx_amb_meadow_dusk` | meadow dusk layer | 1 | 15 | yes | 0.3 | Ambience | P | Forest at dusk, clearly audible evening soundscape: last blackbirds singing, first crickets starting, a hollow wind swelling through the trees, a low uneasy tonal drone underneath, mysterious, full and present, no music, no voices |
| `sfx_amb_swamp_day` | swamp, day | 1 | 15 | yes | 0.3 | Ambience | P | Humid swamp by day, clearly audible frogs croaking, buzzing insects, bubbles rising in still water, reeds rustling in the wind, rich full soundscape, no music, no voices |
| `sfx_amb_swamp_night` | swamp, night | 1 | 15 | yes | 0.3 | Ambience | P | Swamp at night, loud dense frog chorus, deep bubbling mud, dripping water, heavy damp atmosphere, eerie, rich full soundscape, no music, no voices |
| `sfx_amb_swamp_dusk` | swamp dusk layer | 1 | 15 | yes | 0.3 | Ambience | P | Swamp at dusk, clearly audible frogs croaking slower, deep gurgles and bubbles from murky water, a low droning hum over the marsh, creeping unease, full and present, no music, no voices |
| `sfx_amb_magic_day` | magic biome, day | 1 | 15 | yes | 0.3 | Ambience | P | Enchanted glade by day, clearly audible breeze, glassy shimmering tones drifting through the air, crystal leaves chiming in the wind, dreamy and magical, rich full soundscape, no music, no voices |
| `sfx_amb_magic_night` | magic biome, night | 1 | 15 | yes | 0.3 | Ambience | P | Enchanted forest at night, clearly audible glowing hum, crystalline pings around the listener, breathing wind through strange trees, beautiful and otherworldly, rich full soundscape, no music, no voices |
| `sfx_amb_magic_dusk` | magic biome dusk layer | 1 | 15 | yes | 0.3 | Ambience | P | Enchanted forest at dusk, clearly audible crystal tones slowly detuning, a hollow resonance swelling and receding, wind through glass-like leaves, mysterious and uncanny, full and present, no music, no voices |
| `sfx_amb_snow_day` | snow biome, day | 1 | 15 | yes | 0.3 | Ambience | P | Snowy mountain field by day, clearly audible steady cold wind blowing over snow, ice crystals ticking and hissing, wide cold atmosphere, full soundscape, no music, no voices |
| `sfx_amb_snow_night` | snow biome, night | 1 | 15 | yes | 0.3 | Ambience | P | Frozen tundra at night, clearly audible howling wind, ice creaking and cracking now and then, vast cold atmosphere, full soundscape, no music, no voices |
| `sfx_amb_snow_dusk` | snow biome dusk layer | 1 | 15 | yes | 0.3 | Ambience | P | Frozen plain at dusk, clearly audible whistling wind over snow, a hollow resonant tone hanging in the cold air, ice creaking, lonely and uneasy, full and present, no music, no voices |
| `sfx_amb_desert_day` | desert, day | 1 | 15 | yes | 0.3 | Ambience | P | Hot desert by day, clearly audible dry wind carrying sand over dunes, insects clicking, heat haze atmosphere, full soundscape, no music, no voices |
| `sfx_amb_desert_night` | desert, night | 1 | 15 | yes | 0.3 | Ambience | P | Desert at night, clearly audible cool wind over dunes, crickets chirping, sand trickling and hissing, wide open atmosphere, full soundscape, no music, no voices |
| `sfx_amb_desert_dusk` | desert dusk layer | 1 | 15 | yes | 0.3 | Ambience | P | Desert at dusk, clearly audible wind shifting over dunes, a low moaning resonance rolling in from far away, sand hissing, eerie, full and present, no music, no voices |
| `sfx_amb_volcano_day` | volcano / ash fields, day | 1 | 15 | yes | 0.3 | Ambience | P | Volcanic ash field, clearly audible deep rumble of the earth, hissing steam vents, crackling cooling slag, hot wind, full soundscape, no music, no voices |
| `sfx_amb_volcano_night` | volcano / ash fields, night | 1 | 15 | yes | 0.3 | Ambience | P | Volcanic wasteland at night, clearly audible bubbling magma, deep subterranean groans, ember crackle, oppressive heat, full soundscape, no music, no voices |
| `sfx_amb_volcano_dusk` | volcano dusk layer | 1 | 15 | yes | 0.3 | Ambience | P | Volcanic field at dusk, clearly audible rumble swelling and receding like slow breathing, metallic ringing in the heat, hissing vents, ominous, full and present, no music, no voices |
| `sfx_amb_room` | indoors (rooms, floors) | 1 | 15 | yes | 0.3 | Ambience | P | Small wooden cabin interior, clearly audible wind outside against the walls, timber creaking, a crackling hearth in the corner, cosy room tone, no music, no voices |
| `sfx_amb_cellar` | cellar | 1 | 15 | yes | 0.3 | Ambience | P | Underground earthen cellar, clearly audible damp room tone, water dripping now and then, muffled footsteps and wind from the world above, no music, no voices |
| `sfx_amb_gorge_wind_loop` | deep gorge or crater (A4.8 depth: an ambience layer by the terrain's depth round the listener, user 2026-10-29: wide and hollow) | 1 | 15 | yes | 0.3 | Ambience | P | Wind drawing through a deep narrow rock gorge, clearly audible hollow whistling airflow rising and falling between high stone walls, wide and open, full and present, no music, no voices |
| `sfx_amb_deep_echo` | rare accent in deep gorges and craters (A4.8 depth, user 2026-10-29) | 2 | 4 | no | 0.3 | Ambience | P | A single stone falling far down a deep chasm, hollow knocks bouncing off the rock walls and rolling away into the depth, wide and open, no music, no voices |

### 4.3 Weather and water

| ID | Trigger | Var | Sec | Loop | Infl | Bus | Prio | Prompt |
|---|---|---|---|---|---|---|---|---|
| `sfx_wx_rain_light` | light rain | 1 | 15 | yes | 0.3 | Ambience | P | Light steady rain falling on grass and leaves, soft patter, calm, no thunder, no music |
| `sfx_wx_rain_heavy` | heavy rain | 1 | 15 | yes | 0.3 | Ambience | P | Heavy rain pouring on a forest, dense roar of drops on leaves and ground, puddles splashing, no thunder, no music |
| `sfx_wx_rain_roof` | rain heard indoors | 1 | 15 | yes | 0.3 | Ambience | P | Rain drumming on a wooden roof heard from inside a small cabin, muffled and cosy, no thunder, no music |
| `sfx_wx_wind_soft` | wind layer | 1 | 15 | yes | 0.3 | Ambience | P | Soft steady wind moving through open land and tall grass, gentle rise and fall, no music |
| `sfx_wx_wind_gust` | wind gust (shared wind) | 4 | 3 | no | 0.4 | Ambience | P | A single strong gust of wind sweeping through trees, leaves rushing, swelling and fading out |
| `sfx_wx_thunder_near` | near lightning strike | 3 | 4 | no | 0.5 | SFX | P | Very close lightning strike, sharp explosive crack followed by a heavy rolling thunder boom |
| `sfx_wx_thunder_far` | distant thunder | 3 | 6 | no | 0.4 | Ambience | P | Distant thunder rolling slowly across the sky, low deep rumble, no rain |
| `sfx_wx_snow_drift` | snowfall / blizzard | 1 | 15 | yes | 0.3 | Ambience | P | Blizzard of drifting snow, howling cold wind with fine snow hissing over the ground, no music |
| `sfx_wx_stream` | stream / brook (3D) | 1 | 15 | yes | 0.4 | Ambience | P | Small clear mountain brook, water bubbling and trickling over stones, steady and close, no music |
| `sfx_wx_waterfall` | waterfall (3D) | 1 | 15 | yes | 0.4 | Ambience | P | Waterfall crashing into a pool, powerful continuous roar with splashing spray, no music |
| `sfx_wx_lake_shore` | lake shore (3D) | 1 | 15 | yes | 0.4 | Ambience | P | Calm lake shore, gentle small waves lapping against pebbles, quiet and peaceful, no music |
| `sfx_wx_lava_loop` | lava pool (3D) | 1 | 15 | yes | 0.4 | Ambience | P | Pool of molten lava, thick slow bubbling and popping, low hot hiss, no music |
| `sfx_wx_lava_plop` | lava bubble burst | 3 | 1 | no | 0.6 | SFX | P | Single thick molten lava bubble bursting with a heavy wet plop and a short sizzle, dry, isolated |
| `sfx_wx_vent_loop` | a lava vent's hiss (3D spot loop: a boss room's lava vents, the spatter cone) | 1 | 15 | yes | 0.4 | Ambience | L | A small lava vent in rock, clearly audible steady hot hiss with slow thick bubbling and an occasional soft pop, full and present, no music, no voices |
| `sfx_wx_splash_enter` | player enters deep water | 4 | 1 | no | 0.6 | SFX | P | A small person stepping into deep water, medium splash with water swirling around the legs, dry, isolated |
| `sfx_wx_splash_big` | a body lands in water from a height (A4.8 fall, player and mobs, 3D; user 2026-10-29: bodily, dry) | 3 | 1.2 | no | 0.6 | SFX | P | A person plunging into a deep lake from a height, a deep heavy low-pitched splash with a full body of water closing over, rounded and full, soft high end, close-mic, dry, isolated game foley |
| `sfx_wx_steam_hiss_loop` | lava meets water (A4.8 water look, 3D spot loop at the meeting points; user 2026-10-29: natural and wet) | 1 | 15 | yes | 0.4 | Ambience | P | Hot rock steaming where molten lava meets cold water, clearly audible steady hissing steam with sharp crackles and small sizzling bursts, full and present, no music, no voices |
| `sfx_wx_fill_in` | water runs into a dug pit (A4.8 water look: a fill starts, 3D) | 2 | 1.5 | no | 0.5 | SFX | P | Water pouring over an earth edge into a small pit, a deep rounded gush settling into a low gurgling flow, natural and wet, soft high end, close-mic, dry, isolated |
| `sfx_wx_drain_out` | water drains away (A4.8 water look: a drain starts, 3D) | 2 | 1.5 | no | 0.5 | SFX | P | Water draining out of a pool through gravel, a deep low gurgle and sucking flow that bubbles away, natural and wet, rounded, soft high end, close-mic, dry, isolated |

### 4.4 Actions and tools

| ID | Trigger | Var | Sec | Loop | Infl | Bus | Prio | Prompt |
|---|---|---|---|---|---|---|---|---|
| `sfx_act_dig_earth` | digging earth | 4 | 0.8 | no | 0.6 | SFX | P | Metal spade digging into moist soil, crunchy thrust and dirt tossed aside, close-mic, dry, isolated game foley |
| `sfx_act_dig_stone` | digging stone | 4 | 0.8 | no | 0.6 | SFX | P | Iron pick striking into rock, sharp chip with small stones crumbling off, close-mic, dry, isolated game foley |
| `sfx_act_hoe` | hoeing a field | 4 | 0.6 | no | 0.6 | SFX | P | Garden hoe chopping and dragging through loose farm soil, short scrape, close-mic, dry, isolated game foley |
| `sfx_act_sow` | sowing seeds | 4 | 0.6 | no | 0.6 | SFX | P | Handful of small seeds scattered onto soft soil with a light pat of the hand, delicate, close-mic, dry, isolated game foley |
| `sfx_act_water` | watering plants | 3 | 1.5 | no | 0.6 | SFX | P | Watering can pouring a short stream of water onto soil and leaves, gentle splash, close-mic, dry, isolated game foley |
| `sfx_act_harvest` | harvesting a plant | 4 | 0.6 | no | 0.6 | SFX | P | Pulling a root vegetable out of the ground, leafy rustle and soft soil pop, close-mic, dry, isolated game foley |
| `sfx_act_chop` | chopping wood | 4 | 0.6 | no | 0.6 | SFX | P | Hand axe biting into a tree trunk, solid woody chop with a small splinter crack, close-mic, dry, isolated game foley |
| `sfx_act_tree_fall` | tree falls | 2 | 3 | no | 0.5 | SFX | P | A small tree cracking at the base, creaking, then falling and crashing into bushes with leaves rustling |
| `sfx_act_mine` | mining a rock | 4 | 0.6 | no | 0.6 | SFX | P | Pickaxe hitting a large boulder, bright stony clank with gravel spray, close-mic, dry, isolated game foley |
| `sfx_act_rock_break` | rock breaks apart | 3 | 1.2 | no | 0.6 | SFX | P | Boulder cracking and breaking into chunks that tumble onto the ground, close-mic, dry, isolated game foley |
| `sfx_act_fall_land_light` | a body lands after a fall that staggers (A4.8 fall damage, player and mobs, 3D; user 2026-10-29: bodily, dry) | 4 | 0.8 | no | 0.6 | SFX | P | A small person landing heavily on packed earth and gravel after a fall, a solid body thud with a short scuff of dirt and a puff of dust, close-mic, dry, isolated game foley |
| `sfx_act_fall_land_hard` | a fall that throws the body down or kills (A4.8 fall damage, player and mobs, 3D) | 4 | 1 | no | 0.6 | SFX | P | A body slamming onto rocky ground after a high fall, a heavy deep thud with a crunch of gravel and loose stones scattering, close-mic, dry, isolated game foley |
| `sfx_act_fall_snow_thud` | a body lands from a height in a snow layer (A4.8 fall, 3D) | 3 | 0.8 | no | 0.6 | SFX | P | A body dropping into deep powder snow from a height, a deep dull heavy whump with soft snow settling around it, low and rounded, soft high end, close-mic, dry, isolated game foley |
| `sfx_act_ground_collapse` | ground caves in (A4.8 depth, 3D; user 2026-10-29: a break from above opens the ceiling of a tunnel or a cave) | 3 | 2.5 | no | 0.5 | SFX | P | Ground caving in, earth and rocks breaking away and tumbling down into a deep pit, rolling rubble and gravel pouring after, wide and hollow, no music |
| `sfx_act_crystal_break` | a crystal piece shatters (a boss room's amber and pale crystals) | 3 | 1.2 | no | 0.6 | SFX | L | A cluster of thick resinous crystal cracking and shattering into shards that clink onto stone, a short warm ringing tail, close-mic, dry, isolated game foley |
| `sfx_act_obsidian_break` | an obsidian shard snaps (boss room) | 3 | 1 | no | 0.6 | SFX | L | A slab of black volcanic glass snapping with a sharp brittle crack, glassy fragments skittering over rock, close-mic, dry, isolated game foley |
| `sfx_act_ember_break` | a lava vent or a cooled lava crust breaks (boss room) | 3 | 1.2 | no | 0.6 | SFX | L | A crust of cooled lava cracking open with a dry rocky crunch, a short hot hiss and a few popping embers, close-mic, dry, isolated game foley |
| `sfx_act_pickup` | matter flies into the memory | 4 | 0.5 | no | 0.5 | SFX | P | Tiny soft magical suck and pop as a small object is absorbed, with a faint crystal glint, very short, dry |
| `sfx_act_punch_swing` | punch, air | 4 | 0.5 | no | 0.6 | SFX | P | Quick short swoosh of a fist punching through air, light cloth rustle, close-mic, dry, isolated |
| `sfx_act_punch_hit_body` | punch hits a creature | 4 | 0.5 | no | 0.6 | SFX | P | Fist punch landing on a small creature, soft meaty thump, cartoonish but grounded, close-mic, dry, isolated |
| `sfx_act_punch_hit_object` | punch hits an object | 4 | 0.5 | no | 0.6 | SFX | P | Fist knocking hard against wood and stone, dull short thud, close-mic, dry, isolated |

### 4.5 Rift tool, placing and fusion

| ID | Trigger | Var | Sec | Loop | Infl | Bus | Prio | Prompt |
|---|---|---|---|---|---|---|---|---|
| `sfx_rift_lasso_loop` | drawing the lasso | 1 | 6 | yes | 0.4 | SFX | P | Continuous delicate glassy magical hum, like a wet finger on a crystal glass rim, softly shimmering, steady, no music |
| `sfx_rift_lasso_close` | lasso closes / confirms | 3 | 0.8 | no | 0.5 | SFX | P | Short bright crystalline chime snapping shut, glassy magical click with a soft shimmer tail, dry |
| `sfx_rift_raise` | terrain raised / shaped | 4 | 1.5 | no | 0.4 | SFX | P | Earth and rock rising from the ground, deep grinding rumble and crumbling soil, ending in a short eerie hollow reverse whoosh |
| `sfx_rift_dissolve` | terrain dissolved / lowered | 4 | 1.5 | no | 0.4 | SFX | P | Soil and stone dissolving into dust, grainy sinking crumble pulled downward, ending in a faint eerie inhaled whisper tone |
| `sfx_rift_water_scoop` | scooping water (dissolve on a lake) | 3 | 1 | no | 0.5 | SFX | P | Water being drawn up by magic, liquid slurp rising in pitch with a light crystalline sparkle, dry |
| `sfx_rift_energy_empty` | rift energy empty | 2 | 0.8 | no | 0.5 | SFX | P | Magical power fizzling out, a crystal tone dropping in pitch and choking to a dull sputter, dry |
| `sfx_rift_place_soft` | placing earth, sand, snow, clay | 4 | 0.6 | no | 0.6 | SFX | P | Packed block of soil pressed firmly into place, soft thick thud with a grainy settle, close-mic, dry, isolated |
| `sfx_rift_place_hard` | placing stone, brick, cobble | 4 | 0.6 | no | 0.6 | SFX | P | Heavy stone block set down onto stone, solid knock with gritty scrape, close-mic, dry, isolated |
| `sfx_rift_place_wood` | placing wood, planks | 4 | 0.6 | no | 0.6 | SFX | P | Wooden block dropped firmly onto wooden planks, clear loud hollow knock with a short rattle, close-mic, dry, isolated |
| `sfx_rift_place_glass` | placing glass, ice, crystal | 4 | 0.6 | no | 0.6 | SFX | P | Thick glass block set down carefully, clear glassy clink with a soft ring, close-mic, dry, isolated |
| `sfx_fus_crucible_fill` | ingredient into a crucible | 3 | 0.7 | no | 0.5 | UI | P | Small handful of material dropped into a stone crucible, grainy pour with a soft crystal ping, dry |
| `sfx_fus_ready_breath` | both crucibles filled | 1 | 2 | no | 0.3 | UI | P | A slow soft magical breath rising from an ancient stone altar, low warm hum swelling and settling, dry |
| `sfx_fus_hold_loop` | holding fuse (continuous) | 1 | 6 | yes | 0.4 | UI | P | Steady low magical altar hum with molten glow, a soft pulsing resonance like heated crystal, continuous, no music |
| `sfx_fus_result` | one fusion result (≈ 5/s) | 4 | 0.5 | no | 0.6 | UI | P | Tiny bright crystalline tick with a soft glow pop, very short, dry |
| `sfx_fus_discovery` | new recipe discovered | 2 | 2.5 | no | 0.4 | UI | P | Warm magical discovery chime, ascending crystal tones blooming with a soft stone resonance, rewarding, no melody loop |
| `sfx_fus_wrong_pair` | wrong pair ("nothing happens") | 2 | 0.8 | no | 0.5 | UI | P | Dull hollow stone knock with a fizzling crystal tone that fades to nothing, anticlimactic, dry |

### 4.6 Building and furniture

| ID | Trigger | Var | Sec | Loop | Infl | Bus | Prio | Prompt |
|---|---|---|---|---|---|---|---|---|
| `sfx_bld_plate_wood` | wooden plate / floor placed | 3 | 0.8 | no | 0.6 | SFX | P | Wooden floor plank panel dropped into place and knocked in, hollow woody thud, close-mic, dry, isolated |
| `sfx_bld_plate_stone` | stone plate / floor placed | 3 | 0.8 | no | 0.6 | SFX | P | Flat stone slab laid down on the ground, heavy grinding thunk, close-mic, dry, isolated |
| `sfx_bld_plate_metal` | metal plate placed | 3 | 0.8 | no | 0.6 | SFX | P | Metal sheet panel set down and locked in, dull clang with a short rattle, close-mic, dry, isolated |
| `sfx_bld_wall_wood` | wooden wall placed | 3 | 0.8 | no | 0.6 | SFX | P | Wooden wall section pushed upright and hammered in, two quick woody knocks, close-mic, dry, isolated |
| `sfx_bld_wall_stone` | stone wall placed | 3 | 0.8 | no | 0.6 | SFX | P | Stone wall block stacked onto masonry, heavy scrape and settle, close-mic, dry, isolated |
| `sfx_bld_wall_metal` | metal wall placed | 3 | 0.8 | no | 0.6 | SFX | P | Metal wall panel clamped into a frame, resonant clank and latch click, close-mic, dry, isolated |
| `sfx_bld_remove_wood` | wooden piece removed | 3 | 1 | no | 0.6 | SFX | P | Wooden structure pried apart and collapsing, splintering crack and planks clattering, close-mic, dry, isolated |
| `sfx_bld_remove_stone` | stone piece removed | 3 | 1 | no | 0.6 | SFX | P | Stone wall section knocked down, blocks tumbling with gritty dust, close-mic, dry, isolated |
| `sfx_bld_remove_metal` | metal piece removed | 3 | 1 | no | 0.6 | SFX | P | Metal panel wrenched loose and dropped, clanging bang and rattle, close-mic, dry, isolated |
| `sfx_bld_door_wood_open` | wooden door opens | 3 | 1 | no | 0.6 | SFX | P | Old wooden cabin door opening, latch click and a short creaky hinge swing, close-mic, dry, isolated |
| `sfx_bld_door_wood_close` | wooden door closes | 3 | 0.8 | no | 0.6 | SFX | P | Old wooden cabin door swinging shut, soft thump and latch click, close-mic, dry, isolated |
| `sfx_bld_door_stone_open` | stone door opens | 2 | 1.5 | no | 0.6 | SFX | P | Heavy stone door grinding open, rough scraping stone on stone, close-mic, dry, isolated |
| `sfx_bld_door_stone_close` | stone door closes | 2 | 1.2 | no | 0.6 | SFX | P | Heavy stone door grinding shut with a deep final thud, close-mic, dry, isolated |
| `sfx_bld_chest_open` | world chest opens | 3 | 1 | no | 0.6 | SFX | P | Wooden chest with iron bands opening, metal latch unclasp and a creaky rounded lid lifting, close-mic, dry, isolated |
| `sfx_bld_chest_close` | world chest closes | 3 | 0.8 | no | 0.6 | SFX | P | Wooden chest with iron bands closing, lid thump and metal latch clack, close-mic, dry, isolated |
| `sfx_bld_furniture_wood` | wooden furniture placed | 3 | 0.7 | no | 0.6 | SFX | P | Wooden table or shelf set down on a floor, solid woody knock with a short scrape, close-mic, dry, isolated |
| `sfx_bld_furniture_stone` | stone furniture placed | 3 | 0.7 | no | 0.6 | SFX | P | Stone furniture piece set down heavily, low gritty thunk, close-mic, dry, isolated |
| `sfx_bld_furniture_soft` | bed, rug, cloth placed | 3 | 0.7 | no | 0.6 | SFX | P | Soft bed mattress and blanket dropped into place, muffled fabric flump, close-mic, dry, isolated |
| `sfx_bld_invalid` | invalid placement | 2 | 0.5 | no | 0.6 | UI | P | Short muted stone knock with a low dull buzz, gentle negative feedback, dry |
| `sfx_bld_lamp_on` | lamp / lantern lit | 3 | 0.8 | no | 0.6 | SFX | P | Oil lantern being lit, small flint strike and a soft whoosh of a flame catching, close-mic, dry, isolated |
| `sfx_bld_lamp_off` | lamp / lantern out | 2 | 0.6 | no | 0.6 | SFX | P | Small lantern flame snuffed out, soft puff and faint metal lid click, close-mic, dry, isolated |
| `sfx_bld_crystal_lamp_on` | element crystal lamp on | 2 | 1 | no | 0.4 | SFX | P | A crystal lamp awakening, soft rising glassy hum and a gentle chime of light, dry |
| `sfx_bld_bed_use` | lying down in bed | 2 | 1.5 | no | 0.6 | SFX | P | A person lying down in a wooden bed, frame creak and blanket rustle, close-mic, dry, isolated |
| `sfx_bld_chair_sit` | sitting down on a chair | 3 | 0.8 | no | 0.6 | SFX | P | A small person sitting down on a wooden chair, the seat creaks under the weight with a short woody groan, close-mic, dry, no reverb, isolated game foley |
| `sfx_bld_chair_rise` | getting up from a chair | 3 | 0.7 | no | 0.6 | SFX | P | A small person getting up from a wooden chair, a short relieved creak of the seat, close-mic, dry, no reverb, isolated game foley |
| `sfx_cft_workbench` | workbench crafting | 4 | 1.5 | no | 0.6 | SFX | L | Crafting at a wooden workbench, quick sawing, hammer taps and wood pieces shifting, close-mic, dry, isolated |
| `sfx_cft_furnace_loop` | furnace running | 1 | 15 | yes | 0.4 | SFX | L | Small stone furnace burning, steady roaring fire with crackles and soft bellows breathing, no music |
| `sfx_cft_cauldron_loop` | cauldron brewing | 1 | 15 | yes | 0.4 | SFX | L | Iron cauldron brewing over a fire, thick bubbling liquid with occasional magical fizz, no music |
| `sfx_cft_done` | station craft finished | 2 | 1.2 | no | 0.5 | UI | L | Satisfying craft finished sound, a final hammer tap then a warm short crystal chime, dry |

### 4.7 UI, Dämmerkodex, map, notifications

| ID | Trigger | Var | Sec | Loop | Infl | Bus | Prio | Prompt |
|---|---|---|---|---|---|---|---|---|
| `sfx_ui_hover` | hover | 3 | 0.5 | no | 0.6 | UI | P | Very short soft tap of a fingertip on a felt-covered wooden board, gentle muffled tick, clearly audible, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_click` | confirm / click | 3 | 0.5 | no | 0.6 | UI | P | Short soft click of a small wooden button pressed into leather, muffled round thock, clearly audible, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_back` | back / cancel | 2 | 0.5 | no | 0.6 | UI | P | Short soft low knock of a wooden block set down on cloth, slightly lower and duller than a click, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_menu_open` | menu opens | 2 | 0.8 | no | 0.5 | UI | P | Heavy book-like stone tablet opening, soft low slide with a warm muffled wooden thump at the end, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_menu_close` | menu closes | 2 | 0.7 | no | 0.5 | UI | P | Soft low slide of a stone tablet closing with a gentle muffled thump on felt, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_tab` | tab switch | 3 | 0.5 | no | 0.6 | UI | P | Quick soft page-like shuffle of thick paper and a tiny wooden tap, muffled, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_slider` | slider step | 2 | 0.5 | no | 0.6 | UI | P | Deep soft tick of a wooden peg pressed into a padded board, very short low tock, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_error` | error / not possible | 2 | 0.5 | no | 0.6 | UI | P | Two soft low dull knocks on a wooden table, gentle negative feedback, muffled, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_pause` | pause in / out | 2 | 1 | no | 0.4 | UI | P | Soft low warm breath of air settling into stillness with a deep muffled wooden tone, calm, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_save` | game saved | 2 | 1.2 | no | 0.5 | UI | P | Calm warm low tone of a soft wooden mallet on a padded frame drum, gentle and reassuring, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_core_open` | core stele unfolds | 2 | 1 | no | 0.4 | UI | P | Ancient slate stele unfolding, soft low stone plates shifting and a warm deep hum, muffled, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_core_close` | core stele folds | 2 | 0.8 | no | 0.4 | UI | P | Stone plates softly folding back together with a warm deep hum fading out, muffled, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_core_upgrade` | core stage ring upgraded | 2 | 2 | no | 0.4 | UI | P | Stone ring locking into place with a deep soft grind, then a warm low rising hum like a soft wooden flute swell, rewarding, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_chest_open` | rune chest panel opens | 2 | 0.8 | no | 0.5 | UI | P | Soft wooden casket lid lifting on leather hinges, low creak and gentle thump, muffled, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_chest_close` | rune chest panel closes | 2 | 0.7 | no | 0.5 | UI | P | Soft wooden casket lid closing onto felt, gentle low thump, muffled, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_store` | store into a chest | 3 | 0.5 | no | 0.6 | UI | P | Small soft object placed into a cloth-lined wooden slot, short muffled pat, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_take` | take from a chest | 3 | 0.5 | no | 0.6 | UI | P | Small soft object lifted out of a cloth-lined wooden slot, short muffled slide and pat, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_quick_store` | quick-store all | 2 | 1 | no | 0.5 | UI | P | Quick soft cascade of small objects dropping into cloth-lined wooden slots, muffled pats ending in a low wooden tap, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_fusion_open` | fusion altar opens | 2 | 1 | no | 0.4 | UI | P | Ancient stone altar awakening, two stone bowls grinding softly into place and a warm low hum rising, muffled, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_fusion_close` | fusion altar closes | 2 | 0.8 | no | 0.4 | UI | P | Stone altar going dormant, bowls settling softly and a warm low hum fading, muffled, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_count_tick` | numbers count up | 2 | 0.5 | no | 0.6 | UI | P | Tiny soft muffled wooden tick, very short, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_wheel_tick` | mode wheel: an entry turned | 4 | 0.5 | no | 0.6 | UI | P | One deep soft detent of a thick wooden dial turning one notch against a padded leather stop, very short low dull tock like a knuckle on a felt-covered block, clearly audible, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_wheel_mode` | mode wheel: mode switched | 2 | 0.6 | no | 0.6 | UI | P | A heavy wooden dial thrown over to its next position, a short leather creak and a full muffled wooden clack, clearly audible, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_wheel_layer` | mode wheel: layer switched | 2 | 0.5 | no | 0.6 | UI | P | A small wooden slide pushed one step along a leather track, short soft brush and a light muffled tap, clearly audible, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_wheel_refuse` | mode wheel: a locked mode or entry | 2 | 0.5 | no | 0.6 | UI | P | A wooden dial held back by its catch, one short dull blocked knock that does not turn, clearly audible, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_weave_open` | Rissgeflecht opens (roots stir under the figure) | 2 | 1.2 | no | 0.4 | UI | P | Old roots stirring awake in deep soil, a slow wooden creak and loose earth settling around them, clearly audible, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_weave_close` | Rissgeflecht closes | 2 | 0.9 | no | 0.4 | UI | P | Roots settling back into soil, a short soft wooden creak and a hush of crumbling earth, clearly audible, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_weave_take` | a stage set on a node | 3 | 0.8 | no | 0.6 | UI | P | A thick living root knot pulled tight, one firm woody creak ending in a soft low thump of packed earth, clearly audible, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_weave_refund` | a stage taken back | 3 | 0.7 | no | 0.6 | UI | P | A root knot loosening, a soft woody release and a short trickle of dry soil, clearly audible, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_weave_grow` | a root grows to a node (six beats) | 2 | 0.8 | no | 0.5 | UI | P | A young root pushing slowly through dense damp clay, a low fibrous groan and soft muffled shoves of heavy earth in quick steps, clearly audible, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_weave_turn` | the detail panel turns to its other side | 2 | 0.8 | no | 0.5 | UI | P | A heavy slate tablet pivoting on a stone pin, a low dull grinding rumble and a soft heavy settle, clearly audible, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_ui_weave_scroll` | moving between the stops (tree, deep, detail) | 2 | 0.7 | no | 0.5 | UI | P | One soft heavy shove of damp earth sliding downward past thick roots, a low muffled slump of soil, clearly audible, warm and rounded, low-mid tone, no glass, no metal, no crystal, no high frequencies, dry |
| `sfx_codex_open` | Dämmerkodex opens | 2 | 1.5 | no | 0.5 | UI | P | Heavy old leather-bound book opening, thick cover creak and pages fanning, close-mic, dry |
| `sfx_codex_close` | Dämmerkodex closes | 2 | 1 | no | 0.5 | UI | P | Heavy old book closing with a soft leather thump, close-mic, dry |
| `sfx_codex_page` | page turn | 6 | 0.7 | no | 0.6 | UI | P | Single thick parchment page turning in an old book, crisp paper flip, close-mic, dry |
| `sfx_codex_tab` | chapter tab jump | 3 | 1 | no | 0.5 | UI | P | Several old book pages flipping quickly then settling, close-mic, dry |
| `sfx_codex_new_entry` | new codex entry | 2 | 2 | no | 0.4 | UI | P | Quill scratching a few quick strokes on parchment followed by a warm soft magical glow chime, dry |
| `sfx_map_open` | map opens | 2 | 1 | no | 0.5 | UI | P | Old parchment map unrolled and spread flat, crisp paper rustle, close-mic, dry |
| `sfx_map_close` | map closes | 2 | 0.8 | no | 0.5 | UI | P | Parchment map rolled up quickly, paper rustle, close-mic, dry |
| `sfx_map_reveal` | new area revealed | 3 | 1.5 | no | 0.4 | UI | P | Ink spreading across parchment with a soft magical shimmer, gentle discovery, dry |
| `sfx_map_table` | map table used | 2 | 1.2 | no | 0.5 | UI | P | Hands sliding across a wooden map table, parchment shift and a small brass marker placed, close-mic, dry |
| `sfx_map_compass_arrow` | compass edge arrow appears | 2 | 0.6 | no | 0.5 | UI | P | Small brass compass needle swinging and settling with a tiny click, dry |
| `sfx_note_xp` | XP gained (warm) | 3 | 0.8 | no | 0.5 | UI | P | Small warm glowing chime, soft ascending sparkle, rewarding and gentle, dry |
| `sfx_note_discovery` | discovery (warm) | 2 | 2 | no | 0.4 | UI | P | Warm discovery chime, a soft wooden mallet on crystal bars rising in two notes with a gentle glow, dry |
| `sfx_note_level_up` | level / stage up (warm) | 2 | 3 | no | 0.4 | UI | P | Warm triumphant but calm magical swell, bright crystal bloom with a soft deep stone resonance underneath, dry |
| `sfx_note_quest` | quest / goal update (warm) | 2 | 1.5 | no | 0.5 | UI | P | Soft parchment flick followed by a small warm bell tone, dry |
| `sfx_note_mystery` | mystery notification (cold) | 3 | 3 | no | 0.3 | UI | P | Cold distant low bell tone with a reversed shimmer and a faint far-away human voice whispering unintelligibly, eerie |
| `sfx_note_ancient_teaser` | Ancient teaser (cold) | 2 | 5 | no | 0.3 | UI | P | Deep ancient resonance rising from the earth, a cold hollow tone with a distant choir-like breath and a far voice murmuring, mysterious |

### 4.8 Player feedback and status

| ID | Trigger | Var | Sec | Loop | Infl | Bus | Prio | Prompt |
|---|---|---|---|---|---|---|---|---|
| `sfx_ply_hurt_hit` | player takes a hit (impact) | 4 | 0.5 | no | 0.6 | SFX | P | Blunt hit on a small person wearing leather, short thud with cloth impact, close-mic, dry, isolated |
| `sfx_ply_low_hp_loop` | low health | 1 | 6 | yes | 0.4 | SFX | P | Slow muffled heartbeat, soft and deep, steady, dry, no music |
| `sfx_ply_death` | player dies | 2 | 3 | no | 0.3 | SFX | P | World sound collapsing into a low muffled rumble with a fading crystal tone, sad and quiet |
| `sfx_ply_respawn` | respawn at the bed | 2 | 2.5 | no | 0.4 | SFX | P | Gentle magical reappearance, soft rising shimmer and a warm breath of air forming, calm |
| `sfx_ply_dissolve` | figure dissolves into rift pixels after the collapse | 2 | 1.2 | no | 0.4 | SFX | P | A small body crumbling apart into many tiny sparkling grains that scatter upward, grainy fizzing crumble with a warm rounded shimmer rising and thinning out, dry |
| `sfx_ply_assemble` | figure assembles from rift pixels on respawn | 2 | 1.2 | no | 0.4 | SFX | P | Many tiny sparkling grains rushing inward and snapping together into a solid shape, grainy swirl gathering fast into a warm rounded soft thump, dry |
| `sfx_ply_buff_on` | buff gained | 2 | 1 | no | 0.5 | SFX | P | Warm uplifting magical shimmer rising quickly, short, dry |
| `sfx_ply_buff_off` | buff ends | 2 | 0.8 | no | 0.5 | SFX | P | Warm magical shimmer softly fading downward, short, dry |
| `sfx_ply_debuff_on` | debuff gained | 2 | 1 | no | 0.5 | SFX | P | Dull dark magical pulse with a descending murky tone, short, dry |
| `sfx_ply_burn_loop` | burning | 1 | 4 | yes | 0.5 | SFX | P | Small flames crackling close on cloth, steady fire sizzle, dry, no music |
| `sfx_ply_chilled` | chilled / slowed | 3 | 1 | no | 0.5 | SFX | P | Frost spreading quickly over cloth, crackling ice crystals forming with a cold hiss, dry |
| `sfx_ply_stagger` | staggered | 3 | 0.8 | no | 0.5 | SFX | P | Ground jolt with a heavy thump and a brief dizzy ringing tone, dry |
| `sfx_ply_knockback` | knocked back | 3 | 0.8 | no | 0.6 | SFX | P | Body thrown back and skidding on dirt, heavy impact then a short scrape, close-mic, dry |
| `sfx_ply_energy_empty` | energy empty | 2 | 1 | no | 0.5 | SFX | P | Tired exhale with a dull fading low tone, running out of strength, dry |
| `sfx_ply_rested` | wakes up rested | 2 | 2 | no | 0.4 | SFX | P | Fresh morning feeling, soft birdsong glimmer and a warm bright chime, calm, dry |
| `sfx_ply_sit_grass` | sitting down on grass (ground, rest, edge) | 3 | 0.6 | no | 0.6 | SFX | P | A small person in soft leather clothes sitting down onto short dry grass, soft cloth rustle and a light body thump on the ground, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_sit_earth` | sitting down on earth (ground, rest, edge) | 3 | 0.6 | no | 0.6 | SFX | P | A small person in soft leather clothes sitting down onto packed forest soil with a few dry leaves, soft cloth rustle and a light body thump on the ground, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_sit_stone` | sitting down on stone (ground, rest, edge) | 3 | 0.6 | no | 0.6 | SFX | P | A small person in soft leather clothes sitting down onto solid flat stone, soft cloth rustle and a light body thump on the ground, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_sit_gravel` | sitting down on gravel (ground, rest, edge) | 3 | 0.6 | no | 0.6 | SFX | P | A small person in soft leather clothes sitting down onto loose gravel and small scree stones, soft cloth rustle and a light body thump on the ground, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_sit_sand` | sitting down on sand (ground, rest, edge) | 3 | 0.6 | no | 0.6 | SFX | P | A small person in soft leather clothes sitting down onto dry desert sand, soft cloth rustle and a light body thump on the ground, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_sit_snow` | sitting down on snow (ground, rest, edge) | 3 | 0.6 | no | 0.6 | SFX | P | A small person in soft leather clothes sitting down onto fresh cold powder snow, soft cloth rustle and a light body thump on the ground, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_sit_mud` | sitting down on mud (ground, rest, edge) | 3 | 0.6 | no | 0.6 | SFX | P | A small person in soft leather clothes sitting down onto wet swamp mud, soft cloth rustle and a light body thump on the ground, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_sit_wood` | sitting down on wood (ground, rest, edge) | 3 | 0.6 | no | 0.6 | SFX | P | A small person in soft leather clothes sitting down onto old wooden floor planks, soft cloth rustle and a light body thump on the ground, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_sit_ash` | sitting down on ash (ground, rest, edge) | 3 | 0.6 | no | 0.6 | SFX | P | A small person in soft leather clothes sitting down onto volcanic ash and brittle slag, soft cloth rustle and a light body thump on the ground, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_rise_grass` | standing up from grass | 3 | 0.6 | no | 0.6 | SFX | P | A small person in soft leather clothes pushing up off short dry grass and standing, cloth rustle and a short scuff of the hands and boots, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_rise_earth` | standing up from earth | 3 | 0.6 | no | 0.6 | SFX | P | A small person in soft leather clothes pushing up off packed forest soil with a few dry leaves and standing, cloth rustle and a short scuff of the hands and boots, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_rise_stone` | standing up from stone | 3 | 0.6 | no | 0.6 | SFX | P | A small person in soft leather clothes pushing up off solid flat stone and standing, cloth rustle and a short scuff of the hands and boots, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_rise_gravel` | standing up from gravel | 3 | 0.6 | no | 0.6 | SFX | P | A small person in soft leather clothes pushing up off loose gravel and small scree stones and standing, cloth rustle and a short scuff of the hands and boots, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_rise_sand` | standing up from sand | 3 | 0.6 | no | 0.6 | SFX | P | A small person in soft leather clothes pushing up off dry desert sand and standing, cloth rustle and a short scuff of the hands and boots, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_rise_snow` | standing up from snow | 3 | 0.6 | no | 0.6 | SFX | P | A small person in soft leather clothes pushing up off fresh cold powder snow and standing, cloth rustle and a short scuff of the hands and boots, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_rise_mud` | standing up from mud | 3 | 0.6 | no | 0.6 | SFX | P | A small person in soft leather clothes pushing up off wet swamp mud and standing, cloth rustle and a short scuff of the hands and boots, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_rise_wood` | standing up from wood | 3 | 0.6 | no | 0.6 | SFX | P | A small person in soft leather clothes pushing up off old wooden floor planks and standing, cloth rustle and a short scuff of the hands and boots, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_rise_ash` | standing up from ash | 3 | 0.6 | no | 0.6 | SFX | P | A small person in soft leather clothes pushing up off volcanic ash and brittle slag and standing, cloth rustle and a short scuff of the hands and boots, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_skid_grass` | braking from a sprint / run turn on grass | 3 | 0.6 | no | 0.6 | SFX | P | Leather boots skidding to a stop on short dry grass, a short sliding scrape that stops abruptly, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_skid_earth` | braking from a sprint / run turn on earth | 3 | 0.6 | no | 0.6 | SFX | P | Leather boots skidding to a stop on packed forest soil with a few dry leaves, a short sliding scrape that stops abruptly, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_skid_stone` | braking from a sprint / run turn on stone | 3 | 0.6 | no | 0.6 | SFX | P | Leather boots skidding to a stop on solid flat stone, a short sliding scrape that stops abruptly, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_skid_gravel` | braking from a sprint / run turn on gravel | 3 | 0.6 | no | 0.6 | SFX | P | Leather boots skidding to a stop on loose gravel and small scree stones, a short sliding scrape that stops abruptly, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_skid_sand` | braking from a sprint / run turn on sand | 3 | 0.6 | no | 0.6 | SFX | P | Leather boots skidding to a stop on dry desert sand, a short sliding scrape that stops abruptly, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_skid_snow` | braking from a sprint / run turn on snow | 3 | 0.6 | no | 0.6 | SFX | P | Leather boots skidding to a stop on fresh cold powder snow, a short sliding scrape that stops abruptly, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_skid_mud` | braking from a sprint / run turn on mud | 3 | 0.6 | no | 0.6 | SFX | P | Leather boots skidding to a stop on wet swamp mud, a short sliding scrape that stops abruptly, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_skid_wood` | braking from a sprint / run turn on wood | 3 | 0.6 | no | 0.6 | SFX | P | Leather boots skidding to a stop on old wooden floor planks, a short sliding scrape that stops abruptly, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_skid_ash` | braking from a sprint / run turn on ash | 3 | 0.6 | no | 0.6 | SFX | P | Leather boots skidding to a stop on volcanic ash and brittle slag, a short sliding scrape that stops abruptly, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_skid_water` | braking from a sprint / run turn on water | 3 | 0.6 | no | 0.6 | SFX | P | Leather boots splashing to a stop through ankle-deep calm water, a short sliding scrape that stops abruptly, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_ledge_grab` | the hands catch a ledge (pull-up grab, PlayerLedge) | 4 | 0.5 | no | 0.6 | SFX | P | Two hands in soft leather slapping onto a rough stone ledge and gripping it, a short firm smack with a little grit, close-mic, dry, no reverb, isolated game foley |
| `sfx_ply_ledge_pull` | the body pulls itself up the edge (pull-up pull) | 4 | 0.8 | no | 0.6 | SFX | P | A small person hauling the body up over a rough stone edge, leather clothes stretching and creaking, boots scraping the rock face, close-mic, dry, no voice, no reverb, isolated game foley |
| `sfx_ply_glide_open` | the glide opens: the umbrella of rift threads spans up from the hands (GlideLightning's opening; user 2026-10-27: rift electric and air, at the figure) | 4 | 1 | no | 0.5 | SFX | P | An umbrella of crackling electric energy snapping open above a person, a soft deep whoomp of air catching under it, warm crackling arcs spreading outward over a deep humming buzz, warm, no glass, no crystal, no high-pitched tones, short, close, dry, isolated game sound effect |
| `sfx_ply_glide_loop` | the glide holds under its umbrella (loop at the gliding figure) | 1 | 15 | yes | 0.4 | SFX | P | Continuous soft wind rushing past a person gliding slowly through the air under an umbrella of electric energy, a steady deep warm humming buzz with sparse soft crackling arcs, clearly audible, full and present, no music, no voices, warm, no glass, no crystal, no high-pitched tones |
| `sfx_ply_glide_close` | the glide ends: its umbrella tears into sparks | 4 | 1 | no | 0.5 | SFX | P | An electric energy canopy tearing apart in the air, a deep crackling rip of low warm arcs breaking apart into soft low sizzles that fade away, a deep muffled electric pop, low-mid tone, warm and rounded, no glass, no crystal, no high-pitched tones, no hiss, short, dry, isolated game sound effect |
| `sfx_ply_fall_wind_loop` | the player's fall after about 1 s (A4.8 fall, loop while it lasts) | 1 | 15 | yes | 0.4 | SFX | P | Rushing air past the ears of a falling person, clearly audible steady whooshing wind with clothing fluttering hard, full and present, no music, no voices |
| `sfx_ply_wings_open` | the rift wings open for a flight (PlayerFlight; GlideLightning's opening with the look "wings"; user 2026-10-29: own wing sounds, rift electric and air, at the figure) | 4 | 1 | no | 0.5 | SFX | P | A pair of large wings made of crackling electric energy unfurling wide from a person's arms, a strong deep whoosh of air spreading outward, warm crackling arcs over a deep humming buzz, warm, deep and muffled, no hiss, no airy high frequencies, no sharp crackle, no glass, no crystal, no high-pitched tones, short, close, dry, isolated game sound effect |
| `sfx_ply_wings_loop` | the rift wings hold the flying figure (loop at the figure while the wings are out) | 1 | 15 | yes | 0.4 | SFX | P | Continuous wind rushing past a person flying on large wings of electric energy, a steady deep warm humming buzz with sparse soft crackling arcs, clearly audible, full and present, no music, no voices, warm, no glass, no crystal, no high-pitched tones |
| `sfx_ply_wings_close` | the rift wings tear into sparks (the flight ends or the wings fold) | 4 | 1 | no | 0.5 | SFX | P | Large wings of electric energy tearing apart in the air, a deep crackling rip of low warm arcs breaking into soft low sizzles that fade away, a deep muffled electric pop, low-mid tone, warm and rounded, deep and muffled, no hiss, no airy high frequencies, no sharp crackle, no glass, no crystal, no high-pitched tones, no hiss, short, dry, isolated game sound effect |
| `sfx_ply_wings_beat` | one wing beat lifts the flying figure (each paid beat, PlayerFlight) | 6 | 0.6 | no | 0.5 | SFX | P | One powerful downstroke of large wings made of electric energy, a deep heavy whoosh of air pushed downward with a short burst of warm crackling arcs, low-mid tone, warm and rounded, deep and muffled, no hiss, no airy high frequencies, no sharp crackle, no glass, no crystal, no high-pitched tones, short, close, dry, isolated game sound effect |
| `sfx_ply_wings_fold` | the dive key held: the wings fold in and the figure dives (user 2026-10-29 after the second play test) | 4 | 0.6 | no | 0.5 | SFX | P | Large wings of electric energy folding in tight against a body, a quick swish of air sweeping inward and a low warm crackle sinking into a deep hum, low-mid tone, warm and rounded, deep and muffled, no hiss, no airy high frequencies, no sharp crackle, no glass, no crystal, no high-pitched tones, short, close, dry, isolated game sound effect |
| `sfx_ply_wings_land` | the flying figure lands on spread wings (the flare and touch-down) | 4 | 0.8 | no | 0.5 | SFX | P | A person landing on the ground under braking wings of electric energy, a deep whoosh of air flaring forward, a soft thud of boots on earth and a warm crackling arc fading out, low-mid tone, warm and rounded, deep and muffled, no hiss, no airy high frequencies, no sharp crackle, no glass, no crystal, no high-pitched tones, short, close, dry, isolated game sound effect |
| `sfx_ply_ledge_knee` | a knee onto the edge, then standing up (pull-up mantle) | 4 | 0.6 | no | 0.6 | SFX | P | A knee in soft leather trousers landing on a flat stone edge with a dull short thud and a small grit scrape, then a light boot step, close-mic, dry, no reverb, isolated game foley |

### 4.9 Rifthollow voice (player and NPCs; pitch per NPC)

Gibberish = unintelligible syllables, never real words. NPCs pick a fixed
base pitch; the player uses the neutral set.

| ID | Trigger | Var | Sec | Loop | Infl | Bus | Prio | Prompt |
|---|---|---|---|---|---|---|---|---|
| `sfx_vox_talk_neutral` | speech bubble, neutral | 8 | 1.2 | no | 0.5 | SFX | P | Soft gentle gibberish speech, a small humanoid mumbling a few quick unintelligible syllables, friendly and calm, no real words, close-mic, dry |
| `sfx_vox_talk_happy` | speech bubble, happy | 6 | 1.2 | no | 0.5 | SFX | P | Cheerful bouncy gibberish speech, a small humanoid chattering quick unintelligible syllables with a smile, no real words, close-mic, dry |
| `sfx_vox_talk_question` | speech bubble, question | 6 | 1.2 | no | 0.5 | SFX | P | Curious gibberish speech rising at the end like a question, small humanoid, unintelligible syllables, no real words, close-mic, dry |
| `sfx_vox_talk_worried` | speech bubble, sad / worried | 6 | 1.2 | no | 0.5 | SFX | P | Quiet worried gibberish murmur, a small humanoid speaking slow unintelligible syllables, falling tone, no real words, close-mic, dry |
| `sfx_vox_talk_surprised` | speech bubble, surprised | 4 | 0.8 | no | 0.5 | SFX | P | Short surprised gibberish exclamation, small humanoid gasping two unintelligible syllables, no real words, close-mic, dry |
| `sfx_vox_effort` | exertion (dig, chop, punch) | 6 | 0.5 | no | 0.5 | SFX | P | Short soft effort grunt of a small young adventurer swinging a tool, breathy, close-mic, dry, isolated |
| `sfx_vox_hurt` | pain | 6 | 0.5 | no | 0.5 | SFX | P | Short pained gasp of a small young adventurer getting hit, not too dramatic, close-mic, dry, isolated |
| `sfx_vox_death` | death | 2 | 1.5 | no | 0.5 | SFX | P | Soft fading groan of a small young adventurer collapsing, gentle not gory, close-mic, dry, isolated |
| `sfx_vox_yawn` | going to sleep / tired | 3 | 2 | no | 0.5 | SFX | P | Long relaxed yawn of a small young adventurer, close-mic, dry, isolated |
| `sfx_vox_sigh` | idle sigh | 3 | 1.2 | no | 0.5 | SFX | P | Soft content sigh of a small young adventurer, close-mic, dry, isolated |
| `sfx_vox_stretch` | idle stretch | 3 | 1.2 | no | 0.5 | SFX | P | Cartoon character stretching after a rest, a short effortful hnngh through the teeth then a relaxed breath out, playful video game voice, no real words, close-mic, dry, isolated |
| `sfx_vox_shiver` | idle shiver in the cold | 3 | 1.2 | no | 0.5 | SFX | P | A small young adventurer shivering in the cold, chattering teeth and a shaky brrr, no real words, close-mic, dry, isolated |
| `sfx_vox_laugh` | laugh | 4 | 1.2 | no | 0.5 | SFX | P | Short warm giggle of a small friendly humanoid, playful, close-mic, dry, isolated |

### 4.10 Creatures (with each being's own Duskroot accent)

| Being | Accent (why) |
|---|---|
| Slime | a faint dewy glassy ring inside the goo (simple, cute) |
| Moosling | friendly fragment of nature: mossy rustle plus a soft hollow wooden-flute breath |
| Fadenfuchs | wild fox with a faint taut thread vibration, like a plucked string, on its sounds |
| Glutkäfer | flame fragment: ember crackle and a hot sizzle under every sound |
| Eisschnepfe | frost fragment: crystal ice chimes and a cold hiss in its calls and wings |
| Kiesel-Molch | earth fragment: pebble rattle and a deep stony resonance |
| Sylvaroth (Ancient of nature, promo stage only) | user 2026-09-30: a mix of wood, stone and organic sounds with a mystic layer: creaking timber, grinding stone, moss and leaves, breath like wind through a hollow trunk; a deep resonant nature hum under the big moments |
| Gaiathyr (Ancient of earth, promo stage only) | user 2026-10-04: stone with a deep voice: grinding rock, rumbling earth and rubble, a deep mineral hum and a warm low crystal ring on the glowing moments (core, crystals); roar and breath carry a deep throaty animal voice under the stone |
| Fish (all kinds, living water) | real freshwater sounds, wet and small, close and dry: splashes, bubbles, a snap; no voices (user 2026-10-27: natural and wet) |

| ID | Trigger | Var | Sec | Loop | Infl | Bus | Prio | Prompt |
|---|---|---|---|---|---|---|---|---|
| `sfx_cr_slime_hop` | slime jumps | 4 | 0.5 | no | 0.6 | SFX | P | Small jelly slime springing up, wet bouncy squish with a faint dewy glassy ring, cute, close-mic, dry, isolated |
| `sfx_cr_slime_land` | slime lands | 4 | 0.5 | no | 0.6 | SFX | P | Small jelly slime landing on the ground, soft wet splat and wobble, faint glassy ring, close-mic, dry, isolated |
| `sfx_cr_slime_idle` | slime idle wobble | 3 | 1 | no | 0.5 | SFX | P | Small jelly slime wobbling in place, gentle gloopy jiggle with a tiny glassy shimmer, cute, dry, isolated |
| `sfx_cr_slime_hurt` | slime hit | 3 | 0.5 | no | 0.6 | SFX | P | Small jelly slime hit, squishy splat with a tiny high squeak, close-mic, dry, isolated |
| `sfx_cr_slime_death` | slime dies | 2 | 1 | no | 0.6 | SFX | P | Small jelly slime bursting into droplets, wet pop and a fading glassy ring, close-mic, dry, isolated |
| `sfx_cr_slime_spit_swell` | slime swells before it spits | 3 | 1 | no | 0.6 | SFX | P | Small jelly slime swelling up with air, rising wet gurgle and a stretching rubbery creak that builds for one second, a dewy glassy ring inside the goo, close-mic, dry, isolated |
| `sfx_cr_slime_spit` | slime flings its lump of gel | 4 | 0.5 | no | 0.6 | SFX | P | Small jelly slime spitting out a lump of goo, sharp wet pop and a short gooey whoosh, tiny glassy ring, close-mic, dry, isolated |
| `sfx_cr_slime_lump_hit` | gel lump bursts where it lands | 4 | 0.5 | no | 0.6 | SFX | P | Lump of thick jelly splatting on the ground, short wet smack with flying droplets, tiny glassy ring, close-mic, dry, isolated |
| `sfx_cr_slime_bubble` | idle variant: a bubble pops at the tip | 3 | 0.5 | no | 0.5 | SFX | P | Single thick bubble rising through jelly and popping at the top, round gloopy blip and a tiny glassy plink, cute, close-mic, dry, isolated |
| `sfx_cr_slime_leaf` | sprout form lands (its leaves shake) | 3 | 0.5 | no | 0.5 | SFX | P | Small tuft of fresh leaves shaking once as a jelly body lands, short soft leafy rustle with a little wet wobble, close-mic, dry, isolated |
| `sfx_cr_slime_sizzle` | magma form lands | 3 | 0.5 | no | 0.5 | SFX | P | Hot crusted lump of magma touching the ground, short sharp sizzle with a dull stony thud and a few ember crackles, close-mic, dry, isolated |
| `sfx_cr_slime_duck` | puddle form runs flat under a blow | 3 | 0.5 | no | 0.5 | SFX | P | Jelly blob suddenly flattening into a puddle, quick wet slurp and a flat watery splat, tiny glassy ring, close-mic, dry, isolated |
| `sfx_cr_moos_idle` | Moosling idle murmur | 4 | 1.2 | no | 0.5 | SFX | P | Tiny friendly moss creature murmuring softly, warm little coo with a hollow wooden flute breath and leaf rustle, cute, close-mic, dry |
| `sfx_cr_moos_happy` | Moosling happy | 3 | 1 | no | 0.5 | SFX | P | Tiny friendly moss creature chirping happily, soft bright trill with a hollow wooden flute tone, cute, close-mic, dry |
| `sfx_cr_moos_walk` | Moosling steps | 4 | 0.5 | no | 0.6 | SFX | P | Tiny soft mossy footsteps pattering on the ground with leafy rustle, close-mic, dry, isolated |
| `sfx_cr_moos_startle` | Moosling startled | 3 | 0.7 | no | 0.5 | SFX | P | Tiny moss creature startled, quick squeak and a sharp puff of rustling leaves, cute, close-mic, dry |
| `sfx_cr_moos_hurt` | Moosling hit | 3 | 0.5 | no | 0.5 | SFX | P | Tiny moss creature hurt, soft whimpering peep with a crumple of moss, close-mic, dry |
| `sfx_cr_fox_sniff` | Fadenfuchs sniffs | 3 | 1 | no | 0.6 | SFX | P | Small wild fox sniffing the ground in quick short snuffles, close-mic, dry, isolated |
| `sfx_cr_fox_step` | Fadenfuchs pawsteps | 6 | 0.5 | no | 0.6 | SFX | P | Light fox paws trotting on forest ground, soft padded steps, close-mic, dry, isolated |
| `sfx_cr_fox_idle` | Fadenfuchs idle call | 3 | 1 | no | 0.5 | SFX | P | Small wild fox giving a soft short yip with a faint plucked-string vibration in the tail of the sound, close-mic, dry |
| `sfx_cr_fox_hiss` | Fadenfuchs threatens | 3 | 1 | no | 0.5 | SFX | P | Small wild fox hissing and chattering defensively, sharp and tense, faint taut string buzz, close-mic, dry |
| `sfx_cr_fox_flee` | Fadenfuchs flees | 3 | 0.8 | no | 0.6 | SFX | P | Fox bolting away through undergrowth, quick scrabbling paws and leaves rushing, close-mic, dry |
| `sfx_cr_fox_hurt` | Fadenfuchs hit | 3 | 0.6 | no | 0.5 | SFX | P | Small fox yelping in pain, short sharp cry, close-mic, dry |
| `sfx_cr_fox_purr` | tamed Fadenfuchs content | 2 | 2 | no | 0.5 | SFX | L | Tame fox making a soft content chuffing purr with a gentle humming string resonance, close-mic, dry |
| `sfx_cr_glut_skitter` | Glutkäfer runs | 4 | 1 | no | 0.6 | SFX | P | Large beetle with hard shell skittering fast over ash and slag, clicking legs with faint ember crackle, close-mic, dry |
| `sfx_cr_glut_scratch` | Glutkäfer scratches the ground | 3 | 1 | no | 0.6 | SFX | P | Armored beetle scraping volcanic ground with its pincers, gritty scratch and small cinders crackling, close-mic, dry |
| `sfx_cr_glut_aggro` | Glutkäfer hisses (aggro) | 3 | 1.2 | no | 0.5 | SFX | P | Armored fire beetle hissing aggressively, rattling shell plates and a rising hot sizzle, close-mic, dry |
| `sfx_cr_glut_stab` | Glutsporn pincer attack | 4 | 0.6 | no | 0.6 | SFX | P | Quick pincer snap and stab from an armored beetle, hard chitin clack with a hot ember spark, close-mic, dry |
| `sfx_cr_glut_spit` | Magma-Ausschüttung | 2 | 1.5 | no | 0.5 | SFX | P | Beetle wing cases lifting then spitting a gob of molten slag, wet molten splat and burning sizzle, close-mic, dry |
| `sfx_cr_glut_puddle_loop` | burning slag puddle (4 s) | 1 | 4 | yes | 0.5 | SFX | P | Small puddle of burning slag, steady low sizzle and ember crackle, dry, no music |
| `sfx_cr_glut_hurt` | Glutkäfer hit | 3 | 0.5 | no | 0.6 | SFX | P | Armored beetle struck, hard shell crack with a shrill chitter and ember burst, close-mic, dry |
| `sfx_cr_glut_death` | Glutkäfer dies | 2 | 1.5 | no | 0.5 | SFX | P | Armored fire beetle collapsing, shell plates crumbling into cooling slag with a dying hiss, close-mic, dry |
| `sfx_cr_glut_vent` | Glutkäfer airs its wing cases (idle variant) | 3 | 1.1 | no | 0.6 | SFX | P | Armored beetle opening its hard wing cases, two short dry rattling flutters of chitin plates, then the plates clacking shut, a small ember crackle underneath, close-mic, dry |
| `sfx_cr_glut_groom` | Glutkäfer cleans a fore claw (idle variant) | 3 | 1.5 | no | 0.6 | SFX | P | Armored beetle nibbling its claw with hard mandibles, two short runs of dry chitin clicks and scrapes, a small ember crackle underneath, close-mic, dry |
| `sfx_cr_glut_sense` | Glutkäfer scents the air (idle variant) | 3 | 1.2 | no | 0.6 | SFX | P | Armored beetle probing the air, a short dry chittering trill and a few separate mandible taps, hard chitin, a small ember crackle underneath, close-mic, dry |
| `sfx_cr_glut_fidget` | Glutkäfer shifts its feet on the spot (idle variant) | 3 | 0.6 | no | 0.6 | SFX | P | Armored beetle shifting on the spot, four quick hard leg clicks on slag and a short shell creak, close-mic, dry |
| `sfx_cr_glut_turn` | Glutkäfer turns in quick steps (fight) | 3 | 0.5 | no | 0.6 | SFX | P | Armored beetle spinning round fast on six legs, a hasty burst of hard clicking legs scrabbling over ash and slag, close-mic, dry |
| `sfx_cr_snipe_glide` | Eisschnepfe glides | 3 | 2 | no | 0.4 | SFX | P | Bird of prey gliding silently overhead, soft air rush with faint tinkling ice crystals, dry |
| `sfx_cr_snipe_perch` | Eisschnepfe on a ledge (idle) | 2 | 1 | no | 0.5 | SFX | P | Crystal-feathered bird shifting on an icy ledge, faint crackle of frost and tiny glassy chimes, close-mic, dry |
| `sfx_cr_snipe_shriek` | Eisschnepfe dive cry | 3 | 1 | no | 0.5 | SFX | P | Sharp piercing cry of a hunting raptor, cold and glassy with an icy hiss, close-mic, dry |
| `sfx_cr_snipe_dive` | Sturzflug-Stoß | 3 | 1 | no | 0.5 | SFX | P | Raptor diving fast at 45 degrees, rising whistling air rush ending in a sharp icy strike, dry |
| `sfx_cr_snipe_wing` | Frostfieder-Hieb | 3 | 0.8 | no | 0.5 | SFX | P | Powerful wing beat scattering sharp ice shards, whoosh and tinkling crystal spray, close-mic, dry |
| `sfx_cr_snipe_hurt` | Eisschnepfe hit | 3 | 0.5 | no | 0.5 | SFX | P | Crystal bird struck, short glassy squawk and cracking ice feathers, close-mic, dry |
| `sfx_cr_snipe_death` | Eisschnepfe dies | 2 | 1.5 | no | 0.5 | SFX | P | Crystal-feathered bird shattering into ice fragments that tinkle to the ground, close-mic, dry |
| `sfx_cr_snipe_flap` | Eisschnepfe wing beat (flap, climb, hover) | 4 | 0.5 | no | 0.5 | SFX | P | Single strong wing beat of a large bird of prey with crystal feathers, one deep whoosh of air with a light glassy rustle of ice feathers, close-mic, dry |
| `sfx_cr_snipe_takeoff` | Eisschnepfe takes off | 3 | 0.8 | no | 0.5 | SFX | P | Crystal-feathered raptor launching off an icy ledge, a scrape of claws on ice, then two heavy wing beats with tinkling ice feathers, close-mic, dry |
| `sfx_cr_snipe_land` | Eisschnepfe lands | 3 | 0.8 | no | 0.5 | SFX | P | Crystal-feathered raptor braking with spread wings and touching down, a flutter of air, claws clicking on frozen stone, feathers folding with a glassy rustle, close-mic, dry |
| `sfx_cr_snipe_call` | Eisschnepfe calls in flight (variant) | 3 | 1.2 | no | 0.5 | SFX | P | Long cold call of a raptor circling overhead, clear glassy tone falling in pitch with an icy shimmer, dry |
| `sfx_cr_snipe_shiver` | Eisschnepfe shivers its feathers in flight (variant) | 2 | 0.8 | no | 0.5 | SFX | P | A shiver running through crystal feathers in flight, quick rattling cascade of small ice crystals chiming against each other, close-mic, dry |
| `sfx_cr_snipe_preen` | Eisschnepfe preens (perch variant) | 2 | 1.2 | no | 0.5 | SFX | P | Bird drawing its beak through crystal feathers, scraping strokes with small glassy clicks, close-mic, dry |
| `sfx_cr_snipe_shake` | Eisschnepfe shakes the rime off (perch variant) | 2 | 0.8 | no | 0.5 | SFX | P | Bird shaking frost off its body, brisk rattling flutter of ice feathers and a sprinkle of tiny ice grains falling, close-mic, dry |
| `sfx_cr_snipe_stretch` | Eisschnepfe stretches a wing (perch variant) | 2 | 1.2 | no | 0.5 | SFX | P | Bird stretching one wing wide, slow creak of ice and feathers fanning open with glassy ticks, then folding back, close-mic, dry |
| `sfx_cr_snipe_listen` | Eisschnepfe listens (perch variant) | 2 | 0.8 | no | 0.5 | SFX | P | Alert bird raising its head, two short curious glassy chirps with a tiny frost crackle, close-mic, dry |
| `sfx_cr_snipe_turn` | Eisschnepfe turns with a hop (startled) | 2 | 0.5 | no | 0.5 | SFX | P | Startled bird hopping round on the spot, a quick burst of fluttering wings and claws scrabbling on ice, close-mic, dry |
| `sfx_cr_snipe_salvo_charge` | Eissplitter-Salve telegraph | 3 | 0.8 | no | 0.5 | SFX | P | Crystal feathers fanning out and charging with frost, rising glassy ringing and crackling ice building in tension, close-mic, dry |
| `sfx_cr_snipe_salvo` | Eissplitter-Salve fling | 3 | 0.6 | no | 0.5 | SFX | P | Wings whipping forward and flinging sharp ice shards, hard whoosh with a volley of thin whistling crystal darts, close-mic, dry |
| `sfx_cr_snipe_shard_hit` | Eissplitter shard shatters | 4 | 0.5 | no | 0.5 | SFX | P | Small ice shard shattering on impact, sharp brittle crack and a short sprinkle of tinkling fragments, close-mic, dry |
| `sfx_cr_newt_creep` | Kiesel-Molch creeps | 4 | 1 | no | 0.6 | SFX | P | Heavy stone-armored newt creeping over rocks, slow scraping claws and pebbles rattling on its back, close-mic, dry |
| `sfx_cr_newt_graze` | Kiesel-Molch grazes moss | 3 | 1.2 | no | 0.6 | SFX | P | Lizard nibbling moss off a rock, soft tearing and slow chewing, close-mic, dry |
| `sfx_cr_newt_curl` | curls into a boulder | 2 | 1 | no | 0.5 | SFX | P | Stone-armored creature curling into a ball, grinding stone plates locking together with a deep thunk, close-mic, dry |
| `sfx_cr_newt_uncurl` | uncurls | 2 | 1 | no | 0.5 | SFX | P | Stone-armored creature unrolling, plates grinding apart and pebbles trickling off, close-mic, dry |
| `sfx_cr_newt_charge` | Granit-Rammstoß wind-up and run | 3 | 1.2 | no | 0.5 | SFX | P | Heavy stone creature scraping the ground with its paws then charging, rumbling footfalls and rattling pebbles, dry |
| `sfx_cr_newt_ram` | ram impact | 3 | 0.6 | no | 0.6 | SFX | P | Stone skull ramming into a body, heavy rocky thud with a gravel burst, close-mic, dry |
| `sfx_cr_newt_stomp` | Bodenerdbeben | 3 | 1.2 | no | 0.5 | SFX | P | Heavy stone creature stomping both front legs, deep ground thump with a short rumbling tremor, dry |
| `sfx_cr_newt_hurt` | Kiesel-Molch hit | 3 | 0.5 | no | 0.5 | SFX | P | Stone-armored newt struck, rocky clack and a low grumbling croak, close-mic, dry |
| `sfx_cr_newt_death` | Kiesel-Molch dies | 2 | 1.5 | no | 0.5 | SFX | P | Stone-armored newt collapsing into a pile of pebbles and granite plates, settling rumble, close-mic, dry |
| `sfx_cr_drop_ingredient` | element ingredient drops | 3 | 0.8 | no | 0.5 | SFX | P | A small glowing magical shard falling to the ground, bright crystalline tinkle with a soft shimmer, dry |
| `sfx_cr_sylv_step` | Sylvaroth footstep (walk, charge, turn, stagger, kneel) | 6 | 1.2 | no | 0.6 | SFX | L | Colossal footstep of a giant creature made of ancient wood and stone landing on forest ground, deep heavy thud, creaking timber and a short earthy rumble, close-mic, dry, isolated |
| `sfx_cr_sylv_breath_in` | Sylvaroth inhales (idle, wind-ups) | 3 | 1.5 | no | 0.5 | SFX | L | Enormous ancient tree creature inhaling slowly, deep hollow breath drawn in like wind through a hollow trunk, creak of wood and rustling moss, close-mic, dry |
| `sfx_cr_sylv_breath_out` | Sylvaroth exhales (idle) | 3 | 2 | no | 0.5 | SFX | L | Enormous ancient tree creature exhaling slowly, long deep hollow breath like wind leaving a hollow trunk, leaf rustle and a low wooden groan, close-mic, dry |
| `sfx_cr_sylv_creak` | Sylvaroth shifts its weight (idle, turn, wind-ups) | 4 | 1.2 | no | 0.6 | SFX | L | Giant body of living wood and stone shifting its weight, deep timber creak, grinding stone joints and moss rustle, close-mic, dry, isolated |
| `sfx_cr_sylv_emerge` | Sylvaroth rises out of the ground (emerge) | 3 | 4 | no | 0.4 | SFX | L | A colossal ancient forest being rising out of the earth, ground splitting open, roots tearing, soil and stones tumbling, deep rising rumble with a mysterious low resonant hum, dry |
| `sfx_cr_sylv_submerge` | Sylvaroth sinks into the roots (submerge) | 2 | 3 | no | 0.4 | SFX | L | A colossal ancient forest being sinking back into the earth, soil churning and closing, roots creaking and pulling down, deep fading rumble with a mysterious low hum, dry |
| `sfx_cr_sylv_stir` | Sylvaroth stirs awake (resonance awaken) | 2 | 2 | no | 0.4 | SFX | L | Ancient giant of wood and stone stirring awake, long deep groan of old timber, stone grinding, moss and leaves shaking loose, mysterious, dry |
| `sfx_cr_sylv_pulse` | Sylvaroth's resonance pulse (resonance awaken) | 3 | 2.5 | no | 0.3 | SFX | L | Deep mystic nature resonance pulse bursting from a glowing heart crystal, a warm low thrum swelling like a heartbeat of the forest, rushing leaves, vast and mysterious |
| `sfx_cr_sylv_crystal` | chest crystal pulses under the soil (promo, before he rises) | 2 | 1.5 | no | 0.3 | SFX | L | Single deep resonant pulse of a glowing green crystal buried in the earth, warm low thrum with an organic hum, mysterious |
| `sfx_cr_sylv_roar` | Sylvaroth roars | 2 | 3 | no | 0.4 | SFX | L | Colossal ancient forest guardian roaring, deep bellowing groan of creaking wood and rumbling stone, a gust of wind and swirling leaves, mysterious resonant undertone, dry |
| `sfx_cr_sylv_slam` | ground slam impact (primordial attack, root-spike stomp) | 3 | 2.5 | no | 0.5 | SFX | L | Massive fists of stone and wood slamming into the ground, earth-shattering boom, rocks cracking, soil bursting outward, rumbling shockwave with a low resonant hum, dry |
| `sfx_cr_sylv_swipe` | paw swipe (swipe combo) | 4 | 1 | no | 0.6 | SFX | L | Huge arm of wood and moss sweeping through the air, heavy low whoosh, rustling leaves and a magical shimmer at the end, close-mic, dry, isolated |
| `sfx_cr_sylv_roots` | root spikes burst from the ground | 4 | 1.2 | no | 0.5 | SFX | L | Thick sharp roots bursting up through the ground, cracking wood, splintering and soil exploding upward, close-mic, dry, isolated |
| `sfx_cr_sylv_thorns` | thorn volley fired | 3 | 1.5 | no | 0.5 | SFX | L | Volley of large wooden thorns fired at once, sharp woody crack and the snap of bending timber, then a dense burst of low heavy swooshes and soft rustling as the thorns cut away through the air, dry |
| `sfx_cr_sylv_spores` | spore cloud drifts (thorn volley) | 2 | 2 | no | 0.4 | SFX | L | Cloud of glowing spores puffing out and drifting, airy whoosh with a gentle shimmering rustle, mysterious, dry |
| `sfx_cr_sylv_hurt` | Sylvaroth hit (hit react, stagger) | 3 | 1 | no | 0.5 | SFX | L | Giant creature of wood and stone struck hard, deep wooden crack and a pained rumbling groan, bark splintering, close-mic, dry |
| `sfx_cr_sylv_calm` | Sylvaroth calmed: kneels and bows (end of the fight) | 2 | 4 | no | 0.3 | SFX | L | Ancient forest giant sighing deeply and settling down, a long wooden groan fading out, leaves drifting down, a gentle mysterious resonance slowly dying away |
| `sfx_cr_gaia_step_fist` | Gaiathyr sets a fist down (every clip; played where the limb lands) | 4 | 1.2 | no | 0.6 | SFX | L | Colossal stone fist of a giant rock creature landing on the ground as it knuckle-walks, very deep heavy thud, rock grinding on earth and a short low rumble, close-mic, dry, isolated |
| `sfx_cr_gaia_step_foot` | Gaiathyr sets a foot down (every clip; played where the limb lands) | 4 | 1.0 | no | 0.6 | SFX | L | Short pillar-like stone foot of a giant rock creature stomping down, deep compact thud with gravel crunching underneath, close-mic, dry, isolated |
| `sfx_cr_gaia_breath_in` | Gaiathyr inhales (idle, wind-ups) | 5 | 1.5 | no | 0.5 | SFX | L | Enormous stone creature inhaling slowly, deep throaty animal breath drawn in through a cavernous rock chest, low guttural rumble with fine gravel trickling, close-mic, dry |
| `sfx_cr_gaia_breath_out` | Gaiathyr exhales (idle) | 5 | 2 | no | 0.5 | SFX | L | Enormous stone creature exhaling slowly, long deep throaty animal breath out with a guttural growling undertone, rock plates settling, close-mic, dry |
| `sfx_cr_gaia_grind` | Gaiathyr shifts his weight (idle, starts, turns, wind-ups) | 3 | 1.2 | no | 0.6 | SFX | L | Giant body of solid rock shifting its weight, heavy boulders grinding against each other, deep stone scrape and small pebbles falling, close-mic, dry, isolated |
| `sfx_cr_gaia_emerge` | Gaiathyr breaks out of the ground (emerge) | 3 | 4 | no | 0.4 | SFX | L | A colossal stone giant breaking out of the earth, bedrock cracking and splitting open, boulders heaving and tumbling, deep rising earthquake rumble with a low mineral hum, dry |
| `sfx_cr_gaia_submerge` | Gaiathyr sinks into the ground (submerge) | 3 | 3 | no | 0.4 | SFX | L | A colossal stone giant sinking back into the earth, the ground opening and grinding shut over it, rocks sliding and settling, deep fading rumble with a low mineral hum, dry |
| `sfx_cr_gaia_stir` | Gaiathyr stirs awake (resonance awaken) | 3 | 2 | no | 0.4 | SFX | L | Ancient stone colossus stirring awake, long deep grinding of rock joints, a low throaty growl rising from inside, dust and pebbles shaking loose, dry |
| `sfx_cr_gaia_pulse` | Gaiathyr's resonance pulse (resonance awaken) | 3 | 2.5 | no | 0.3 | SFX | L | Deep resonance pulse bursting from a glowing amber core inside a rock giant, a warm low thrum swelling like a heartbeat of the earth, with a deep ringing crystal tone and pebbles lifting off the ground, vast |
| `sfx_cr_gaia_core` | chest core pulses under the ground (promo, before he rises) | 3 | 1.5 | no | 0.3 | SFX | L | Single deep resonant pulse of a glowing amber crystal core buried in bedrock, warm low thrum with a deep mineral ring, full and present |
| `sfx_cr_gaia_roar` | Gaiathyr roars (with a quake) | 5 | 3 | no | 0.4 | SFX | L | Colossal stone beast roaring, very deep throaty animal bellow with a guttural growl, like a rockslide with a voice, the ground quaking and stones rattling, dry |
| `sfx_cr_gaia_slam` | two-fist slam and leap landing (primordial attack, tectonic leap) | 3 | 2.5 | no | 0.5 | SFX | L | Two massive stone fists slamming into the ground together, earth-shattering boom, bedrock cracking, slabs of ground bursting upward, heavy rumbling shockwave, dry |
| `sfx_cr_gaia_fist` | single fist blow (fist combo, the ram of the basalt pillars) | 3 | 1.2 | no | 0.6 | SFX | L | Huge stone fist punching hard into the ground, sharp heavy rock impact, the ground cracking in a star and debris scattering, close-mic, dry, isolated |
| `sfx_cr_gaia_pillars` | basalt columns break out of the ground | 3 | 1.5 | no | 0.5 | SFX | L | Thick hexagonal basalt columns bursting up through the ground, hard stone cracking, rock scraping against rock as they rise and rubble spilling at their feet, close-mic, dry, isolated |
| `sfx_cr_gaia_boulder_tear` | Gaiathyr tears a boulder out of the ground (boulder throw) | 3 | 2 | no | 0.5 | SFX | L | Giant stone hands tearing a huge boulder out of the earth, soil ripping, rock breaking free with a deep crack, dirt and stones raining down, close-mic, dry |
| `sfx_cr_gaia_boulder_land` | the thrown boulder lands and shatters | 3 | 2 | no | 0.5 | SFX | L | Huge thrown boulder crashing onto the ground and shattering, heavy stone impact, rock fragments bursting and tumbling away, dry, isolated |
| `sfx_cr_gaia_shards` | crystal volley fired from his crest | 3 | 1.5 | no | 0.5 | SFX | L | Volley of large crystal shards launched at once from a rock crest, sharp mineral crack and a deep ringing crystal tone, then a burst of heavy swooshes through the air, dry |
| `sfx_cr_gaia_shards_land` | crystal shards strike the ground | 3 | 1.2 | no | 0.5 | SFX | L | Several heavy crystal shards stabbing into the ground one after another, hard stony impacts with a short low crystal ring, close-mic, dry, isolated |
| `sfx_cr_gaia_drum` | Gaiathyr beats his chest (chest drum) | 3 | 1.2 | no | 0.6 | SFX | L | Two huge boulders struck hard together once, loud sharp rock-on-rock knock with a clear mid-range clack and a deep booming body, like a giant stone fist pounding a rock chest, full and present, close-mic, dry, isolated |
| `sfx_cr_gaia_shell_close` | rock shell closes: slabs of ground thrust up round him | 3 | 2 | no | 0.5 | SFX | L | Great slabs of rock thrusting up out of the ground and closing together into a shell, heavy stone scraping, deep thuds as they lock, gravel pouring off, dry |
| `sfx_cr_gaia_shell_open` | rock shell opens: the slabs sink back | 3 | 2 | no | 0.5 | SFX | L | Great slabs of rock sinking back into the ground, heavy stone grinding downward, the earth closing with a low rumble and settling dust, dry |
| `sfx_cr_gaia_leap` | Gaiathyr pushes off for the tectonic leap | 3 | 1.2 | no | 0.5 | SFX | L | Giant stone creature launching itself off the ground, explosive push-off thud, rock cracking under its fists and feet, a heavy rush of air, close-mic, dry, isolated |
| `sfx_cr_gaia_hurt` | Gaiathyr hit (hit react, stagger) | 5 | 1 | no | 0.5 | SFX | L | Giant stone creature struck hard, sharp crack of rock chipping and a short deep throaty grunt of pain, stone chips scattering, close-mic, dry |
| `sfx_cr_gaia_calm` | Gaiathyr calmed: sinks down and bows (end of the fight) | 5 | 4 | no | 0.3 | SFX | L | Ancient stone giant letting out a long deep throaty sigh and settling down onto the ground, rock joints grinding to rest, a low mineral hum slowly dying away |

Earth elemental, the Geröllwächter (user 2026-10-10: grinding stone and rubble, a deep growl as its voice, a bright
resinous ring for its amber; no animal sound). Cued by `ElementalActor.sound` (`sfx_cr_elem_<element>_<event>`):

| ID | Trigger | Var | Sec | Loop | Infl | Bus | Prio | Prompt |
|---|---|---|---|---|---|---|---|---|
| `sfx_cr_elem_earth_assemble` | the heap puts itself together (assemble, 2.1 s) | 3 | 2.5 | no | 0.6 | SFX | L | A heap of heavy rocks grinding and rising off the ground one after another, stones clacking into place, a swirling rush of dust and gravel building up, ending in a low rocky growl, close-mic, dry, isolated |
| `sfx_cr_elem_earth_fall_apart` | it falls back into a heap (fall_apart, 1.6 s) | 3 | 2.0 | no | 0.6 | SFX | L | A whirl of dust dying down while heavy rocks drop one by one onto a pile, stones thudding and clattering on stone, gravel trickling out, close-mic, dry, isolated |
| `sfx_cr_elem_earth_whirl_loop` | its whirl turns while it is up (loop at the figure) | 1 | 15 | yes | 0.4 | SFX | L | Clearly audible steady whirl of dust and gravel grinding round and round, pebbles rattling and sand hissing in a circling rush with a low stony rumble, full and present, no music, no voices |
| `sfx_cr_elem_earth_hurt` | a hit lands on it | 4 | 0.8 | no | 0.6 | SFX | L | A hard blow cracking against a boulder, stone chips flying off, a short low rocky grunt, close-mic, dry, isolated |
| `sfx_cr_elem_earth_phase_change` | below half health it rears up (phase_change, 1.6 s) | 3 | 2.5 | no | 0.6 | SFX | L | A rock creature sagging with a slow stony groan, then rearing up with a deep grinding roar of rocks, its dust whirl surging wider, amber crystals ringing with a bright resinous chime, close-mic, dry, isolated |
| `sfx_cr_elem_earth_death` | its stones burst apart and rain down (death, 1.7 s) | 3 | 2.5 | no | 0.6 | SFX | L | A boulder creature bursting apart with a sharp rocky crack, stones raining down and thudding onto the ground in a wide heap, a last bright resinous crystal ring fading, gravel settling, close-mic, dry, isolated |
| `sfx_cr_elem_earth_blow_throw` | the fist is thrown (blow, launch pose) | 4 | 0.8 | no | 0.6 | SFX | L | A heavy stone fist hurled through the air, a short deep whoosh with a gritty rattle of pebbles, close-mic, dry, isolated |
| `sfx_cr_elem_earth_blow_hit` | the thrown fist strikes the ground | 4 | 1.2 | no | 0.6 | SFX | L | A heavy stone fist smashing into rocky ground, deep compact thud, stone cracking and chips scattering, close-mic, dry, isolated |
| `sfx_cr_elem_earth_fist_pull` | the stuck fist works itself loose | 3 | 1.0 | no | 0.6 | SFX | L | A stone fist wrenched out of cracked rock, grinding twist, a pop of loosened stones and gravel falling back, close-mic, dry, isolated |
| `sfx_cr_elem_earth_blow_catch` | the hand comes back to the body | 3 | 0.7 | no | 0.6 | SFX | L | A heavy rock caught and locked back into place, short solid stone clack with a dull thump, close-mic, dry, isolated |
| `sfx_cr_elem_earth_slam_hit` | both fists come down (ground slam) | 4 | 1.8 | no | 0.6 | SFX | L | Two massive stone fists slamming the ground together, earth-shaking boom, rock splitting, a ring of rubble and dust bursting outward, close-mic, dry, isolated |
| `sfx_cr_elem_earth_rush_start` | it gathers itself for the whirl rush | 3 | 1.6 | no | 0.6 | SFX | L | A dust whirl winding up fast and tearing forward, gravel roaring and rocks grinding as a heavy mass rams ahead, close-mic, dry, isolated |
| `sfx_cr_elem_earth_rush_hit` | the rush rams somebody | 3 | 0.8 | no | 0.6 | SFX | L | A heavy mass of rock ramming into a body, blunt hard thud with a spray of gravel, close-mic, dry, isolated |
| `sfx_cr_elem_earth_throw` | the splinters leave its hand (splinter throw) | 3 | 0.8 | no | 0.6 | SFX | L | Three sharp crystal shards flung through the air, quick triple whoosh with a bright resinous glassy ring, close-mic, dry, isolated |
| `sfx_cr_elem_earth_splinter_hit` | a splinter hits | 4 | 0.6 | no | 0.6 | SFX | L | A sharp amber crystal shard striking and shattering, bright brittle crack with tiny fragments tinkling on stone, close-mic, dry, isolated |
| `sfx_cr_elem_earth_columns_start` | it digs into the ground and heaves (rock columns) | 3 | 1.4 | no | 0.6 | SFX | L | A stone hand digging into rock and heaving upward, deep grinding scrape, the ground groaning and cracking open, close-mic, dry, isolated |
| `sfx_cr_elem_earth_column_hit` | one rock column breaks out of the ground | 4 | 1.0 | no | 0.6 | SFX | L | A rock column bursting up out of stone ground, sharp crack and a deep upward thrust of grinding rock, rubble scattering at its foot, close-mic, dry, isolated |
| `sfx_cr_elem_earth_shell_start` | it pulls its stones tight (stone shell) | 3 | 1.4 | no | 0.6 | SFX | L | Slabs of rock torn up from the ground and pulled tight round a body, grinding stone closing in and locking with heavy clacks, close-mic, dry, isolated |
| `sfx_cr_elem_earth_shell_hit` | the shell bursts outward as a ring | 3 | 1.6 | no | 0.6 | SFX | L | A shell of rock slabs bursting outward in all directions, explosive stony crack, slabs flying and crashing down in a ring, a bright resinous crystal ring on top, close-mic, dry, isolated |
| `sfx_cr_elem_flame_assemble` | the ember bed flares up into the figure (assemble, 2.1 s) | 3 | 2.5 | no | 0.6 | SFX | L | A low bed of embers bursting into flame, fire leaping up tongue after tongue with sharp whooshes, a rising howling firestorm wind tearing upward, ending in a high roaring shriek of flame, close-mic, dry, isolated |
| `sfx_cr_elem_flame_fall_apart` | it sinks back into its ember bed (fall_apart, 1.6 s) | 3 | 2.0 | no | 0.6 | SFX | L | A howling whirl of fire dying down, flames collapsing with soft whumps and falling to a bed of crackling embers, the wind thinning out, close-mic, dry, isolated |
| `sfx_cr_elem_flame_whirl_loop` | its whirl of fire turns while it is up (loop at the figure) | 1 | 15 | yes | 0.4 | SFX | L | Clearly audible steady howling firestorm, a tight whirl of flame roaring round and round with a high windy tearing whistle and constant crackle, full and present, no music, no voices |
| `sfx_cr_elem_flame_hurt` | a hit lands on it | 4 | 0.8 | no | 0.6 | SFX | L | A blow tearing through a body of flame, a sharp gust ripping fire apart with a spit of sparks and a short high hiss, close-mic, dry, isolated |
| `sfx_cr_elem_flame_phase_change` | below half health it rears up (phase_change, 1.6 s) | 3 | 2.5 | no | 0.6 | SFX | L | A fire creature guttering low with a sinking moan of flame, then rearing up with a violent howling roar as its firestorm surges wider, a burst of sparks and tearing wind, close-mic, dry, isolated |
| `sfx_cr_elem_flame_death` | its flames burst apart and die down (death, 1.7 s) | 3 | 2.5 | no | 0.6 | SFX | L | A firestorm bursting apart with a sharp explosive whoosh, flames torn to shreds by a last high howl of wind, sparks raining down and embers hissing out, close-mic, dry, isolated |
| `sfx_cr_elem_flame_blow_throw` | the fist of fire is thrown (blow, launch pose) | 4 | 0.8 | no | 0.6 | SFX | L | A ball of fire hurled through the air, a fast tearing whoosh with a high howling edge and fluttering flame, close-mic, dry, isolated |
| `sfx_cr_elem_flame_blow_hit` | the thrown fist strikes the ground | 4 | 1.2 | no | 0.6 | SFX | L | A fist of fire slamming into stone ground, a hard flaring whump, flames bursting sideways and sparks scattering over rock, close-mic, dry, isolated |
| `sfx_cr_elem_flame_fist_pull` | the stuck fist works itself loose | 3 | 1.0 | no | 0.6 | SFX | L | A lump of fire tearing itself loose from scorched rock, a sucking roar of flame and a pop of sparks, close-mic, dry, isolated |
| `sfx_cr_elem_flame_blow_catch` | the hand comes back to the body | 3 | 0.7 | no | 0.6 | SFX | L | A flame snapping back into a larger fire, a short quick whoosh and a soft flaring thump, close-mic, dry, isolated |
| `sfx_cr_elem_flame_slam_hit` | both fists come down (ground slam) | 4 | 1.8 | no | 0.6 | SFX | L | Two fists of fire slamming the ground together, a heavy explosive whump, a wave of flame roaring outward along the ground with a howling gust and a rain of sparks, close-mic, dry, isolated |
| `sfx_cr_elem_flame_rush_start` | it gathers itself for the whirl rush | 3 | 1.6 | no | 0.6 | SFX | L | A firestorm winding up fast and tearing forward, flames screaming in a high windy howl as a mass of fire rams ahead, close-mic, dry, isolated |
| `sfx_cr_elem_flame_rush_hit` | the rush rams somebody | 3 | 0.8 | no | 0.6 | SFX | L | A rushing mass of fire ramming into a body, a hard gusting whump with a burst of flame and sparks, close-mic, dry, isolated |
| `sfx_cr_elem_flame_throw` | the fireballs leave its hand (shared ranged attack) | 3 | 0.8 | no | 0.6 | SFX | L | Three small fireballs flung through the air one after another, quick triple tearing whoosh with fluttering flame tails, close-mic, dry, isolated |
| `sfx_cr_elem_flame_splinter_hit` | a fireball hits | 4 | 0.6 | no | 0.6 | SFX | L | A small fireball bursting on impact, a short sharp flare with a puff of flame and a spit of sparks, close-mic, dry, isolated |
| `sfx_cr_elem_flame_ember_rain_start` | it gathers fire and flings it up (ember rain) | 3 | 1.4 | no | 0.6 | SFX | L | Fire scooped up and flung high into the air, a rising roaring whoosh that tears upward into a thin howl, embers hissing away overhead, close-mic, dry, isolated |
| `sfx_cr_elem_flame_ember_hit` | one ember comes down on its marked spot | 4 | 1.0 | no | 0.6 | SFX | L | A glowing ember falling from above with a short descending whistle and bursting on stone, a flaring splat of molten slag, sparks and a sizzle, close-mic, dry, isolated |
| `sfx_cr_elem_flame_trail_start` | it bends low and begins to circle (fire trail) | 3 | 1.4 | no | 0.6 | SFX | L | A whirl of fire dropping low and racing off in a circle, a howling rush of flame sweeping past and setting the ground alight with a long tearing roar, close-mic, dry, isolated |
| `sfx_cr_elem_flame_trail_hit` | somebody crosses the burning ring | 3 | 0.7 | no | 0.6 | SFX | L | A body bursting through a wall of flame, a quick flaring whoosh and a sharp sizzling scorch, close-mic, dry, isolated |

Fish (stage 1 "living water", F2-F7; user 2026-10-27: natural and wet, all four families now; a scale's drop keeps `sfx_cr_drop_ingredient`):

| ID | Trigger | Var | Sec | Loop | Infl | Bus | Prio | Prompt |
|---|---|---|---|---|---|---|---|---|
| `sfx_cr_fish_splash` | a jumper leaves the water and comes back into it (FishLook splash) | 3 | 0.6 | no | 0.6 | SFX | P | A small freshwater fish leaping out of a calm lake and slapping back into it, a light quick splash with a few droplets, wet and rounded, low-mid weight, not harsh, no hiss, close-mic, dry, isolated |
| `sfx_cr_fish_vanish` | a defeated fish vanishes in a ring and bubbles | 3 | 0.8 | no | 0.6 | SFX | P | A small burst of air bubbles rising and breaking at a calm water surface, a bubbling gurgle ending in a round wet plop, close-mic, dry, isolated |
| `sfx_cr_fish_snap` | a predator snaps and eats a fish | 3 | 0.6 | no | 0.6 | SFX | P | A large pike snapping its jaws shut on a small fish just under the water surface, a quick muffled wet clap and a short gulping swallow, rounded, low-mid weight, not harsh, no hiss, close-mic, dry, isolated |
| `sfx_cr_fish_burst` | a school bursts apart (a blow into the water, a hunter near) | 3 | 0.6 | no | 0.5 | SFX | P | A school of small fish darting apart in shallow water, a quick soft fluttering swish of many tails under the water and a scatter of small muffled splashes, rounded, low-mid weight, not harsh, no hiss, close-mic, dry, isolated |
| `sfx_cr_fish_rest_loop` | a bottom fish resting on the bed (4 s loop) | 1 | 4 | yes | 0.4 | SFX | P | Small air bubbles rising now and then from a fish resting on a lake bed, clearly audible gentle bubbling and tiny plops, full and present, no music, no voices |

### 4.11 Mystery, Ancients, night and caves

| ID | Trigger | Var | Sec | Loop | Infl | Bus | Prio | Prompt |
|---|---|---|---|---|---|---|---|---|
| `sfx_mys_rift_pulse` | rift spot pulse (3D) | 3 | 3 | no | 0.3 | Ambience | P | Deep slow magical pulse from a tear in the world, low throbbing resonance with a warped glassy shimmer, eerie |
| `sfx_mys_trace_hush` | near a trace (silence cue) | 2 | 4 | no | 0.3 | Ambience | P | Nature sounds abruptly dampening into a hush, then a clearly audible high thin ringing tone and a soft low hum, uncanny stillness |
| `sfx_mys_remnant` | remnant crackle | 3 | 1.5 | no | 0.4 | SFX | P | Faint crackling of residual magic, tiny electric-like crystal sparks fizzing and fading, dry |
| `sfx_mys_ruin_hum` | glowing ruin runes and crystals (3D; one hum for all biomes, user 2026-10-02) | 1 | 15 | yes | 0.3 | Ambience | P | Continuous warm low resonant hum of ancient glowing rune stones, clearly audible steady soft drone with a gentle slow pulse, rounded low-mid tone, calm and soothing, full and present, no glass, no shimmer, no high frequencies, no music, no voices |
| `sfx_mys_distant_voice` | distant voice (night / rift) | 6 | 3 | no | 0.3 | Ambience | P | A clearly audible human voice whispering unintelligible words, sounding far away across a forest, carried and smeared by the wind, eerie |
| `sfx_mys_night_branch` | night stinger: branch snaps | 4 | 1 | no | 0.5 | Ambience | P | A single dry branch snapping somewhere in a dark forest, distant, followed by silence |
| `sfx_mys_night_call` | night stinger: far call | 3 | 3 | no | 0.3 | Ambience | P | A strange lonely animal call far away in the night, hollow and unidentifiable, eerie |
| `sfx_mys_ancient_nature` | Ancient resonance: nature | 2 | 5 | no | 0.3 | Ambience | P | Ancient nature spirit resonance, deep wooden hum with rustling leaves and slow breathing wind, vast and mysterious |
| `sfx_mys_ancient_earth` | Ancient resonance: earth | 2 | 5 | no | 0.3 | Ambience | P | Ancient earth spirit resonance, very deep stone rumble with grinding rock and a hollow cavern tone, vast and mysterious |
| `sfx_mys_ancient_water` | Ancient resonance: water | 2 | 5 | no | 0.3 | Ambience | P | Ancient water spirit resonance, deep underwater tone with slow flowing currents and glassy droplets, vast and mysterious |
| `sfx_mys_ancient_flame` | Ancient resonance: flame | 2 | 5 | no | 0.3 | Ambience | P | Ancient fire spirit resonance, low roaring ember breath with crackling heat and a warm deep drone, vast and mysterious |
| `sfx_mys_ancient_frost` | Ancient resonance: frost | 2 | 5 | no | 0.3 | Ambience | P | Ancient frost spirit resonance, cold crystalline drone with creaking ice and a thin howling wind, vast and mysterious |
| `sfx_mys_ancient_sun` | Ancient resonance: sun | 2 | 5 | no | 0.3 | Ambience | L | Ancient sun spirit resonance, radiant warm golden drone with shimmering bright overtones, vast and mysterious |
| `sfx_mys_ancient_moon` | Ancient resonance: moon | 2 | 5 | no | 0.3 | Ambience | L | Ancient moon spirit resonance, silvery cool hum with slow tidal swells and soft distant chimes, vast and mysterious |
| `sfx_mys_ancient_star` | Ancient resonance: star | 2 | 5 | no | 0.3 | Ambience | L | Ancient star spirit resonance, sparkling high crystalline twinkles over a deep cosmic drone, vast and mysterious |
| `sfx_cave_shallow` | cave ambience, near entrance | 1 | 15 | yes | 0.3 | Ambience | P | Shallow cave near the entrance, clearly audible wind blowing in from outside, water drips echoing, hollow stony resonance, full soundscape, no music, no voices |
| `sfx_cave_deep` | cave ambience, deep | 1 | 15 | yes | 0.3 | Ambience | P | Deep underground cave, clearly audible water drips echoing through chambers, low rumble of rock, hollow airflow, uneasy, full soundscape, no music, no voices |
| `sfx_cave_drip` | single water drip (3D) | 6 | 0.8 | no | 0.6 | Ambience | P | Single water drop falling into a small pool in a cave, clear plink, dry, isolated |
| `sfx_cave_trickle` | stones trickle down | 3 | 1.5 | no | 0.5 | Ambience | P | Small stones and grit trickling down a rock wall in a cave, dry, isolated |
| `sfx_cave_rumble` | deep cave rumble | 2 | 4 | no | 0.3 | Ambience | P | Deep distant rumble moving through rock underground, ominous and slow |
| `sfx_cave_breath` | cave "breathes" (unease) | 2 | 4 | no | 0.3 | Ambience | P | Low slow airflow through a dark cave passage like a giant breathing, hollow and eerie |
| `sfx_cave_boss_seal_wake` | a boss room's seal flares as its warden's fight begins | 2 | 1.5 | no | 0.5 | SFX | L | A deep stone resonance swelling up with a rush of rift energy, a low humming flare that settles into a steady glow, dry |
| `sfx_cave_boss_seal_fade` | the seal goes dark (its warden calmed) | 2 | 1.5 | no | 0.4 | SFX | L | A low humming tone of rift energy winding down and fading into a soft stony settle, calm and final, dry |
| `sfx_cave_boss_shrine_loop` | a boss room's shrine while its warden is ready (3D spot loop) | 1 | 15 | yes | 0.3 | Ambience | L | A small stone shrine holding a steady low humming tone of rift energy with a slow soft pulse, clearly audible, full and present, no music, no voices |
| `sfx_cave_crystal_loop` | a glowing crystal's ring (3D spot loop: a cave's crystals, a boss room's amber and pale crystals) | 1 | 15 | yes | 0.3 | Ambience | L | A glowing crystal cluster in a cave, clearly audible soft sustained resonant ringing with a slow shimmering swell, warm and calm, full and present, no music, no voices |

### 4.12 Props a body passes (user 2026-10-09: natural, dry, close)

Played by `PropTouches` when a moving body touches a prop.

| ID | Trigger | Var | Sec | Loop | Infl | Bus | Prio | Prompt |
|---|---|---|---|---|---|---|---|---|
| `sfx_prop_rustle_reed` | a body walks or swims through reeds and water plants | 4 | 0.6 | no | 0.6 | SFX | P | A person brushing past tall dry reeds and cattail stalks at a lake shore, stiff stalks swishing and clacking lightly against each other, close-mic, dry, no reverb, isolated game foley |
| `sfx_prop_rustle_bush` | a body pushes through a bush | 4 | 0.7 | no | 0.6 | SFX | P | A person pushing through a dense leafy bush, full rustle of many leaves and thin twigs bending and springing back, close-mic, dry, no reverb, isolated game foley |
| `sfx_prop_rustle_leafy` | a body walks through a leafy cover plant (flowers, ferns) | 4 | 0.5 | no | 0.6 | SFX | P | A leg brushing through a small fern and soft flower stems, short gentle swish of fresh green leaves, close-mic, dry, no reverb, isolated game foley |
| `sfx_prop_rustle_dry` | a body walks through a dry cover plant (thorn bush, seed stalks) | 4 | 0.5 | no | 0.6 | SFX | P | A leg brushing through brittle dry stalks and withered twigs, short crisp papery crackle and scrape, close-mic, dry, no reverb, isolated game foley |
| `sfx_prop_bump_tree` | a body runs into a tree | 3 | 0.7 | no | 0.6 | SFX | P | A small person bumping a shoulder into a tree trunk, dull soft wooden thud followed by a short shiver of leaves above, close-mic, dry, no reverb, isolated game foley |
| `sfx_prop_bump_cactus` | a body runs into a cactus | 3 | 0.6 | no | 0.6 | SFX | P | A small person bumping into a thick fleshy cactus, dull hollow watery thump with a light scratch of spines on leather, close-mic, dry, no reverb, isolated game foley |
| `sfx_prop_leaf_plop` | floating leaves are pushed aside | 3 | 0.5 | no | 0.6 | SFX | P | A floating lily pad pushed aside on calm pond water, single small soft plop and a tiny lapping ripple, close-mic, dry, no reverb, isolated game foley |

### 4.13 Spells (spells v1, user 2026-10-18)

The six spells of v1 (Documentation/plan/spells.md). The rift spells
(Rissentladung, Rissschild, Bruchwelle) sound electric: a deep hum, crackling
arcs and thunder (user 2026-10-18: the first, crystalline takes "scratched like
glass"; no glass or crystal in the rift prompts); fire is a deep roar, never a
hiss (the first flame takes were too shrill). The
element spells have a family per element (the bolt's cast and break per
element, Glutatem's fire, Erdstoß's earth). Bruchwelle's rim dissolving keeps
the rift tool's own `sfx_rift_dissolve`; an empty pool keeps
`sfx_rift_energy_empty`. Played by the spells' presentation (SpellFx and the
spell kinds) through `AudioDirector`, in the world at the spell.

| ID | Trigger | Var | Sec | Loop | Infl | Bus | Prio | Prompt |
|---|---|---|---|---|---|---|---|---|
| `sfx_spl_discharge_charge` | the Rissentladung charges (loop while held) | 1 | 6 | yes | 0.4 | SFX | P | Continuous building electric charge, deep humming buzz and low crackling arcs swelling with power, warm and heavy, no glass, no crystal, no high-pitched scratching, clearly audible, full and present, no music, no voices |
| `sfx_spl_discharge_rune` | a charge rune lights up at the feet | 3 | 0.5 | no | 0.5 | SFX | P | Short deep electric pulse, a single low spark snap with a soft warm thump, no glass, no high-pitched tones, very short, close-mic, dry, isolated |
| `sfx_spl_discharge_full` | the charge is full (an accent the instant the last rune lights) | 2 | 0.6 | no | 0.5 | SFX | P | Sharp punchy electric snap the instant a charge is full, a short crackling burst of sparks with a deep heavy thump, immediate attack, warm and powerful, no glass, no crystal, no high-pitched tones, very short, close-mic, dry, isolated |
| `sfx_spl_discharge_riser` | the Rissentladung charges: a riser over the charge's second (charge_s 1.0) beside the loop, ending in the full accent | 3 | 1 | no | 0.4 | SFX | P | Rising electric charge-up over one second, deep humming buzz climbing steadily in pitch and intensity with crackling arcs building to a peak at the very end, warm and heavy, no glass, no crystal, no high-pitched scratching, clearly audible, full and present, dry |
| `sfx_spl_discharge_release` | the Rissentladung strikes | 4 | 1.5 | no | 0.5 | SFX | P | Powerful lightning bolt fired from a hand, heavy electric crack and deep rumbling thunder boom, crackling arcs, warm and powerful, no glass, no crystal, no high-pitched scratching, dry |
| `sfx_spl_shield_raise` | the Rissschild is raised | 3 | 0.8 | no | 0.5 | SFX | P | Electric energy sphere forming around a person, deep humming buzz swelling up with soft crackling arcs, warm, no glass, no crystal, no high-pitched tones, short, dry |
| `sfx_spl_shield_loop` | the Rissschild is held (loop) | 1 | 6 | yes | 0.4 | SFX | P | Steady deep humming electric energy shield, low resonant buzz with soft crackling arcs around the listener, warm, no glass, no crystal, no high-pitched tones, continuous, clearly audible, full and present, no music, no voices |
| `sfx_spl_shield_parry` | the shield parries a hit | 3 | 0.8 | no | 0.5 | SFX | P | Perfectly timed parry on an energy shield, punchy electric snap with a deep resonant clang, warm, no glass, no high-pitched ringing, short, dry |
| `sfx_spl_shield_block` | the shield blocks a hit | 3 | 0.7 | no | 0.5 | SFX | P | Heavy blow striking an electric energy shield, deep crackling thud with a low resonant hum, warm, no glass, no high-pitched tones, short, dry |
| `sfx_spl_shield_break` | the shield breaks | 3 | 1 | no | 0.5 | SFX | P | Electric energy shield bursting apart, deep crackling boom with sparks fizzling out, warm, no glass, no crystal, no high-pitched tones, short, dry |
| `sfx_spl_wave_strike` | Bruchwelle strikes from above | 4 | 2 | no | 0.5 | SFX | P | Huge lightning bolt slamming down into the ground, explosive electric crack and deep thunder boom, a heavy shockwave rumbling outward, warm and powerful, no glass, no crystal, no high-pitched scratching, dry |
| `sfx_spl_wave_hail` | a hail bolt of Bruchwelle strikes | 4 | 0.6 | no | 0.5 | SFX | P | Small lightning strike hitting the ground, short punchy electric snap with a low thump, no glass, no high-pitched tones, dry |
| `sfx_spl_lightning_leader` | a rift strike's leader grows, before its return stroke (Rissentladung, Bruchwelle's strike; the strike's own sound comes with the return stroke, user 2026-10-23) | 4 | 0.5 | no | 0.5 | SFX | P | Short deep electric crackle rising the instant before a lightning strike, low buzzing static charge with soft popping sparks building toward a crack, warm and heavy, low-mid tone, no hiss, no glass, no crystal, no high-pitched tones, very short, close-mic, dry, isolated |
| `sfx_spl_bolt_flame_cast` | element bolt of flame leaves the hand | 4 | 0.7 | no | 0.5 | SFX | P | Fireball hurled from a hand, deep roaring whoosh of flame with low rumbling crackle, warm, no hiss, no high-pitched tones, short, dry |
| `sfx_spl_bolt_flame_hit` | element bolt of flame breaks | 4 | 0.8 | no | 0.5 | SFX | P | Fireball bursting on impact, deep explosive whump of flame with low crackling embers, warm, no hiss, no high-pitched tones, short, dry |
| `sfx_spl_bolt_frost_cast` | element bolt of frost leaves the hand | 4 | 0.7 | no | 0.5 | SFX | P | Ice shard hurled from a hand, cold hissing whoosh with crisp crystal ice chimes, short, dry |
| `sfx_spl_bolt_frost_hit` | element bolt of frost breaks | 4 | 0.8 | no | 0.5 | SFX | P | Ice shard shattering on impact, sharp crystalline crack and tinkling ice fragments, short, dry |
| `sfx_spl_bolt_water_cast` | element bolt of water leaves the hand | 4 | 0.7 | no | 0.5 | SFX | P | Orb of water hurled from a hand, rushing liquid whoosh with a bubbling gurgle, short, dry |
| `sfx_spl_bolt_water_hit` | element bolt of water breaks | 4 | 0.8 | no | 0.5 | SFX | P | Orb of water bursting on impact, heavy watery splash and spraying droplets, short, dry |
| `sfx_spl_bolt_earth_cast` | element bolt of earth leaves the hand | 4 | 0.7 | no | 0.5 | SFX | P | Chunk of rock hurled from a hand, heavy grinding whoosh of stone with a deep earthy rumble, short, dry |
| `sfx_spl_bolt_earth_hit` | element bolt of earth breaks | 4 | 0.8 | no | 0.5 | SFX | P | Chunk of rock smashing on impact, solid stony crunch with gravel scattering and a deep thud, short, dry |
| `sfx_spl_bolt_nature_cast` | element bolt of nature leaves the hand | 4 | 0.7 | no | 0.5 | SFX | P | Bolt of living wood and leaves hurled from a hand, leafy whoosh with a soft hollow wooden flute breath, short, dry |
| `sfx_spl_bolt_nature_hit` | element bolt of nature breaks | 4 | 0.8 | no | 0.5 | SFX | P | Bolt of wood and leaves bursting on impact, snapping twigs and a burst of rustling leaves with a wooden knock, short, dry |
| `sfx_spl_bolt_sun_cast` | element bolt of sun leaves the hand | 4 | 0.7 | no | 0.5 | SFX | P | Bolt of radiant sunlight hurled from a hand, warm bright humming whoosh with a golden shimmer, short, dry |
| `sfx_spl_bolt_sun_hit` | element bolt of sun breaks | 4 | 0.8 | no | 0.5 | SFX | P | Bolt of sunlight bursting on impact, bright radiant flare with a warm ringing shimmer, short, dry |
| `sfx_spl_bolt_moon_cast` | element bolt of moon leaves the hand | 4 | 0.7 | no | 0.5 | SFX | P | Bolt of pale moonlight hurled from a hand, cold silvery whoosh with an ethereal hollow hum, short, dry |
| `sfx_spl_bolt_moon_hit` | element bolt of moon breaks | 4 | 0.8 | no | 0.5 | SFX | P | Bolt of moonlight bursting on impact, cold silvery pulse breaking into a ghostly shimmer, short, dry |
| `sfx_spl_bolt_star_cast` | element bolt of star leaves the hand | 4 | 0.7 | no | 0.5 | SFX | P | Bolt of starlight hurled from a hand, twinkling cosmic sparkle whoosh with a bright glassy ring, short, dry |
| `sfx_spl_bolt_star_hit` | element bolt of star breaks | 4 | 0.8 | no | 0.5 | SFX | P | Bolt of starlight bursting on impact, starburst of tinkling sparkles with a resonant cosmic ring, short, dry |
| `sfx_spl_bolt_flame_muzzle` | the element bolt of flame bursts from the hand: the launch's muzzle bang under its cast whoosh (spells improvement plan, package 4a; user 2026-10-23) | 4 | 0.5 | no | 0.5 | SFX | P | Fireball bursting from a hand, a short punchy deep whump of flame with a low crackle, warm, no hiss, no high-pitched tones, very short, close-mic, dry, isolated |
| `sfx_spl_bolt_frost_muzzle` | the element bolt of frost bursts from the hand: the launch's muzzle bang under its cast whoosh (spells improvement plan, package 4a; user 2026-10-23) | 4 | 0.5 | no | 0.5 | SFX | P | Ice shard snapping off a hand, a short punchy cold crack with a deep thump under a crisp icy pop, clearly audible, full and present, very short, close-mic, dry, isolated |
| `sfx_spl_bolt_water_muzzle` | the element bolt of water bursts from the hand: the launch's muzzle bang under its cast whoosh (spells improvement plan, package 4a; user 2026-10-23) | 4 | 0.5 | no | 0.5 | SFX | P | Orb of water bursting off a hand, a short punchy deep liquid pop with a heavy wet thump, clearly audible, full and present, very short, close-mic, dry, isolated |
| `sfx_spl_bolt_earth_muzzle` | the element bolt of earth bursts from the hand: the launch's muzzle bang under its cast whoosh (spells improvement plan, package 4a; user 2026-10-23) | 4 | 0.5 | no | 0.5 | SFX | P | Chunk of rock flung off a hand, a short punchy deep stony thud with a gravel crunch, very short, close-mic, dry, isolated |
| `sfx_spl_bolt_nature_muzzle` | the element bolt of nature bursts from the hand: the launch's muzzle bang under its cast whoosh (spells improvement plan, package 4a; user 2026-10-23) | 4 | 0.5 | no | 0.5 | SFX | P | Bolt of wood and leaves flung off a hand, a short punchy wooden knock with a snap of twigs and a leafy burst, very short, close-mic, dry, isolated |
| `sfx_spl_bolt_sun_muzzle` | the element bolt of sun bursts from the hand: the launch's muzzle bang under its cast whoosh (spells improvement plan, package 4a; user 2026-10-23) | 4 | 0.5 | no | 0.5 | SFX | P | Bolt of sunlight bursting off a hand, a short punchy warm whump of bright energy with a deep low thump and a brief golden shimmer, clearly audible, full and present, very short, close-mic, dry, isolated |
| `sfx_spl_bolt_moon_muzzle` | the element bolt of moon bursts from the hand: the launch's muzzle bang under its cast whoosh (spells improvement plan, package 4a; user 2026-10-23) | 4 | 0.5 | no | 0.5 | SFX | P | Bolt of moonlight bursting off a hand, a short punchy deep pulse of cool energy with a hollow low thump and a brief silvery shimmer, clearly audible, full and present, very short, close-mic, dry, isolated |
| `sfx_spl_bolt_star_muzzle` | the element bolt of star bursts from the hand: the launch's muzzle bang under its cast whoosh (spells improvement plan, package 4a; user 2026-10-23) | 4 | 0.5 | no | 0.5 | SFX | P | Bolt of starlight bursting off a hand, a short punchy pop of cosmic energy with a deep low thump and a brief sparkling ring, clearly audible, full and present, very short, close-mic, dry, isolated |
| `sfx_spl_breath_start` | Glutatem ignites | 3 | 0.8 | no | 0.5 | SFX | P | Burst of fire igniting from cupped hands, deep roaring whoosh of flame swelling up, warm, no hiss, no high-pitched tones, short, dry |
| `sfx_spl_breath_loop` | Glutatem is breathed (loop) | 1 | 6 | yes | 0.4 | SFX | P | Continuous deep roaring stream of fire blasting from the hands, low rumbling flames and warm crackling embers, no hiss, no high-pitched tones, clearly audible, full and present, no music, no voices |
| `sfx_spl_breath_end` | Glutatem ends | 2 | 0.8 | no | 0.5 | SFX | P | Stream of fire dying out, deep flames sputtering down into a low smoky rumble, warm, no hiss, no high-pitched tones, short, dry |
| `sfx_spl_thrust_slam` | Erdstoß strikes | 4 | 1.5 | no | 0.5 | SFX | P | Fist slamming the ground, earth spikes bursting up out of the soil, heavy rock crunch and gravel scattering, deep rumbling thud with a warm low crystal ring, dry |
| `sfx_spl_refuse_loading` | a spell is refused: its look still loads (user 2026-10-21: a sound per refusal, rift fizzle) | 2 | 0.6 | no | 0.5 | SFX | P | Rift energy trying to start and stuttering, a short deep humming sputter that does not catch, low uneven electric crackles, warm, no glass, no crystal, no high-pitched tones, very short, close-mic, dry, isolated |
| `sfx_spl_refuse_in_flight` | a spell is refused: every projectile of its pool is in flight | 2 | 0.5 | no | 0.5 | SFX | P | An empty magic hand closing on nothing, a short deep hollow thud with a low muffled electric pop, bass-heavy and soft-edged, nothing released, warm, no glass, no crystal, no high-pitched tones, very short, close-mic, dry, isolated |
| `sfx_spl_refuse_busy` | a spell is refused: the body is busy (jumping, falling, striking, staggered) | 2 | 0.5 | no | 0.5 | SFX | P | Rift energy pushed back into the hand, a short muffled electric thump that stops dead, deep and dull, warm, no glass, no crystal, no high-pitched tones, very short, close-mic, dry, isolated |
| `sfx_spl_refuse_cooldown` | a spell is refused: it is still cooling down | 2 | 0.6 | no | 0.5 | SFX | P | Spent rift energy running down, a short deep bass hum sagging in pitch into a low muffled sputter, dull and heavy, warm, no glass, no crystal, no high-pitched tones, very short, close-mic, dry, isolated |

### 4.14 Ults (spell variants & ultimates, user 2026-10-18)

The Dragon-Storm (Documentation/plan/ults.md): a head of lightning five
caster heights tall forms in a storm, roars, rushes along the ground and
bites, the impact bursts and bolts rise from the ground round it, leaping on
to creatures near them; a thunderclap rolls over the whole scene at the
impact (user 2026-10-23). Its family is the rift spells' (a deep hum, crackling
arcs, thunder; no glass, no crystal), bigger and heavier; the roar is a
dragon's voice under thunder and electric discharge (user 2026-10-18: all
seven rows then, the thunder's row 2026-10-23, "Drachenstimme + Donner"). While its moment slows the world,
the world sounds muffled and lower and the ult's own sounds stay clear (user
2026-10-18). Played by its look (BeastLook) through `AudioDirector`, in the
world where each part happens; the rush loop rides with the head.

| ID | Trigger | Var | Sec | Loop | Infl | Bus | Prio | Prompt |
|---|---|---|---|---|---|---|---|---|
| `sfx_spl_storm_form` | the Dragon-Storm forms in its storm (about 1.7 s of real time in the slow motion) | 3 | 2 | no | 0.4 | SFX | P | Lightning storm gathering into a huge shape over two seconds, deep thunder rumble rising, heavy humming electric buzz climbing in power with crackling arcs and a lightning crack from above, building to a peak, warm and heavy, no glass, no crystal, no high-pitched scratching, clearly audible, full and present, dry |
| `sfx_spl_storm_roar` | the formed head roars | 3 | 2.5 | no | 0.5 | SFX | P | A colossal dragon roars, a deep monstrous dragon roar layered with rumbling thunder and violent crackling electric discharge, huge and menacing, warm and heavy, no glass, no crystal, no high-pitched scratching, dry |
| `sfx_spl_storm_rush` | the head rushes along the ground (loop while it flies) | 1 | 6 | yes | 0.4 | SFX | P | A huge serpent of lightning rushing through the air, continuous roaring electric surge, deep humming buzz with rushing crackle and rolling thunder, warm and heavy, no glass, no crystal, no high-pitched scratching, continuous, clearly audible, full and present, no music, no voices |
| `sfx_spl_storm_bite` | the jaws bite shut at the target | 3 | 0.8 | no | 0.5 | SFX | P | Giant jaws of lightning snapping shut, a heavy deep electric snap with a crunching thunder clap, immediate attack, warm and powerful, no glass, no crystal, no high-pitched tones, short, dry |
| `sfx_spl_storm_burst` | the impact bursts (flash, dome, pillar, shockwave) | 4 | 3 | no | 0.5 | SFX | P | Massive lightning explosion, an enormous electric detonation with a deep thunder boom, a shockwave rumbling outward and crackling discharge dying away, warm and powerful, no glass, no crystal, no high-pitched scratching, dry |
| `sfx_spl_storm_thunder` | the impact's thunderclap, heard over the whole scene with the burst (not positional) | 4 | 3 | no | 0.5 | SFX | P | A huge thunderclap right overhead, a sharp splitting crack of thunder exploding into a deep heavy boom, then a long rolling rumble of thunder rolling away over two seconds, warm and powerful, no glass, no crystal, no high-pitched scratching, clearly audible, full and present, dry |
| `sfx_spl_storm_rise` | a bolt rises from the ground round the impact | 4 | 1 | no | 0.5 | SFX | P | Lightning bolt bursting up out of the ground, a deep heavy thunder thump with a low rumbling electric crackle, warm and dark, no glass, no crystal, no sizzle, no high-pitched tones, short, dry |
| `sfx_spl_storm_chain` | lightning leaps on from a rising bolt to a creature | 4 | 0.6 | no | 0.5 | SFX | P | Lightning arc jumping to a target, a short deep electric crackle with a low thump, warm and dark, no glass, no crystal, no sizzle, no high-pitched tones, very short, dry |

## 5. Generation workflow

1. Put the API key in `ELEVENLABS_API_KEY` or in `~/.config/duskroot/elevenlabs.key`
   (never inside the project).
2. Dry run: `python3 tools/audio/elevenlabs_sfx.py --dry-run` (counts
   generations and seconds per selection).
3. Pilot batch for sound review, e.g. `--only sfx_step_grass,sfx_ui_click,sfx_cr_moos_idle`.
4. Full batch by priority: `--prio P`, later `--prio L`. Existing files are
   skipped, so runs resume safely.
5. Review: `python3 tools/audio/review_page.py [--only …]` writes the
   listening page `audio_review/sfx_v1/index.html` and flags silent and
   bright takes; rejected takes are deleted and regenerated, prompts are
   tuned here first.
6. Import into `game/` only after the user's sign-off (all 638 Playtest
   takes approved 2026-09-30): `python3 tools/audio/import_sfx.py`
   (needs `brew install vorbis-tools`). One-shots: silence trimmed, 5 ms
   fades, mono, peak −1 dBFS; loops: untouched length, stereo, −24 LUFS.
   OGG Vorbis q6 to `game/assets/runtime/audio/sfx/<id>/`, runtime
   catalogue `game/data/audio/sfx_catalogue.json`, license register
   `Documentation/audio/sfx-provenance.json` (prompt, model, date, source
   and game hashes per file). Both files are updated from their committed
   state: only events with takes in the local `audio_review/` are rebuilt,
   events without local takes keep their entries, and events whose plan
   row is gone are dropped.

## 6. Runtime system (A8, 2026-09-30)

All in `game/scripts/presentation/audio/`, presentation only (no saved or
synced state; a server never needs it). Formats and paths are identical on
Windows, Linux and macOS (OGG/MP3, lower-case names, JSON loaded through the
resource system).

| Part | Role |
|---|---|
| `SfxCatalogue` | Reads the catalogue; one `AudioStreamRandomizer` per event (no-repeat) with per-category gain, pitch and volume jitter (`CATEGORY_MIX`); loops play their take with `loop = true` |
| `AudioDirector` (`app.audio`) | `play(id)` non-positional, `play(id, position)` positional; `start_loop(key, id, anchor)` / `stop_loop(key)`; pooled players (12 flat, 24 positional), max 4 voices and 40 ms repeat guard per event; listener on the player, turned with the camera; unknown ids warn once. Nodes without an app reference use `AudioDirector.of(node)` |
| `AmbienceDirector` (`app.ambience`) | Target weights per loop from biome family, night factor (day/night crossfade, dusk layer peaking mid-fade), weather (cloudy → wind, rain → rain or snow drift, rain on the roof indoors), indoors (room tone, outside at 25 %); eased at 0.5/s; night and magic-biome stingers 14–22 m away |
| `MusicDirector` (`app.music`) | Title theme and time-of-day music (plan/audio.md §9) |
| `WorldSounds` | Listens to `terrain_edited` / `structures_changed`: raise + placement family, dissolve, swap, water scoop, dissolved props, pieces, plates, removal, doors |
| `GroundSurface` | Surface under a position (water, plate/floor, a world prop's paving = stone, built material, biome) → `sfx_step_<surface>` |
| `CreatureVoice` | State-change, step and idle sounds for wandering creatures (Moosling, Fadenfuchs) |
| `SpotLoops` | Positional loops at the nearest spots around the local player (budget per kind, spacing, gliding anchors, muffled at home); base of `LiquidSounds` (streams, lake shores, waterfalls, lava) and `RuinSounds` (the hum at the nearest glowing ruin piece, `sfx_mys_ruin_hum`) |

Hooks: footsteps, landing and wading (`FootstepDust`), rift tool (lasso
loop, confirm/refusal, energy, slash and hits, undo/redo,
discoveries, lore), artefact panels (open/close per artefact, store/take/
quick-store, core upgrade), fusion (crucibles, ready breath, hold loop,
results, discovery, wrong pair), bed/sleep/wake, respawn, ladder rungs,
hurt/death, low-health heartbeat, XP/level-up (HUD), menus (hover, click,
back, options, sliders, pause, save, load error), trace hush, Slime
(hop/land/hurt/death).

Not wired yet (no game system on this branch): status effects, crafting
stations, fragment mobs (sounds exist, mobs live on `feature/fragment-mobs`),
thunder, streams/waterfalls/lava, caves, codex/map UI, quests, lamps on/off,
rift-spot pulse loops.
