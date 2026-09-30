# Duskroots sound backlog (open list)

Long-term list of sounds the game still needs. **Every phase that adds a
feature checks this list** with the `duskroot-audio` skill
(`.claude/skills/duskroot-audio/SKILL.md`): new rows are added, finished
rows move to "Done". The catalogue itself (ids, prompts) stays in
[sfx-master-plan.md](sfx-master-plan.md); this file only tracks what is
missing and why.

Status:
- **wire**: takes exist in the game catalogue, only the hook is missing.
- **gen**: the row exists in the master plan (prio L), takes still need generating.
- **new**: needs a new master-plan row (prompt), generation, review, import and a hook.
- **todo**: a technical task, no new audio.

Last check: 2026-09-30 (fragment mobs phase end: mob, status-effect, lava and water sounds wired).

## 1. Waiting for their feature

| Feature / phase | Sounds | Status | Notes |
|---|---|---|---|
| Weather W1–W5, W8 (§16.5) | `sfx_wx_thunder_near/far`, `sfx_wx_rain_heavy`, `sfx_wx_wind_gust`, `sfx_wx_snow_drift` | wire | Storm state → heavy rain; thunder delayed by distance (343 m/s, W4); gusts with the shared wind; snow and fog states in `AmbienceDirector.WEATHER_OUTDOOR` |
| W3/W7 lightning strikes | lightning strike on terrain/tree, charring crackle, fulgurite find | new | Strike through the edit authority → `WorldSounds` on `terrain_edited` |
| W8 fog | fog morning layer (muffled, damp stillness) | new | Ambience layer; maybe a low-pass on the Ambience bus while foggy |
| W5/W6 rain details | rain rings on water, drips from roofs after rain | new | Positional near water / houses |
| A4.6 caves | `sfx_cave_shallow/deep/drip/trickle/rumble/breath` | wire | Cave depth → ambience family; reverb bus effect in caves; footsteps get the cave reverb |
| A4.8 depth (gorges, sinkholes, craters) | gorge wind loop, sinkhole collapse, deep echo | new | Collapse through `terrain_edited`; gorge wind as an ambience layer by terrain depth |
| A5 co-op | player joined / left, chat message, command feedback, invite accepted | new | UI bus, warm style (§UI rule); remote players reuse footsteps/vox via replicated events; `WorldSounds` needs the edit position in results (today: local player position) |
| A5.5 map + compass | `sfx_map_*`; pin placed / removed | wire + new | Map open/close/reveal/table/compass already catalogued |
| A6 progression | energy tree unlock, element ability cast + impact per element (8), terrain reactions (ignite, freeze, grow, flood, …) | new | One family per element, matching the Ancient timbres (`sfx_mys_ancient_*`) |
| A7 creatures | catch throw / capture / success / fail, companion call / follow / field ability, `sfx_cr_fox_purr` | new + gen | Ranger-style catching; purr is prio L in the plan |
| A7 Dämmerkodex | `sfx_codex_*` | wire | Book open/close/page/tab/new entry catalogued |
| A7.5 villages + NPCs | `sfx_vox_talk_*` (gibberish per dialogue line, NPC base pitch), village ambience day/night, market bustle, trade confirm, NPC doors | wire + new | Gibberish per bubble: pick one take, pitch from the NPC id |
| Quests (if introduced) | `sfx_note_quest` | wire | |
| Crafting stations (workbench, furnace, cauldron) | `sfx_cft_*` | gen | Prio L rows exist; furnace/cauldron as anchored loops |
| Ancients sun / moon / star (§14, teased later) | `sfx_mys_ancient_sun/moon/star` | gen | Prio L |
| Avatars (§17) | transform in / out per Ancient (8), avatar idle aura loop | new | After the Playtest |
| Rifthollow punch / sit / sleep clips | `sfx_act_punch_*` for the real punch, sit down / stand up | wire + new | Punch hooks via `Player.attack_started`; today the fight slash uses the punch sounds |
| Lamps switchable | `sfx_bld_lamp_on/off`, `sfx_bld_crystal_lamp_on`; lantern crackle loop at night | wire + new | Only once lamps can be toggled |
| Furniture batch 3/4 | fireplace/stove crackle loop, well bucket, wheelbarrow, chair sit | new | Anchored loops for fireplaces |
| Rift spots, remnants (A3 world) | `sfx_mys_rift_pulse`, `sfx_mys_remnant` | wire | Positional emitters for the nearest remnants/rift sites |
| Fireflies / butterflies / world props (queue 4) | soft night insect shimmer near fireflies, tree creak in wind | new | Only if the props arrive |
| U1–U3 transitions (§16.8) | one rift-transition cue (open / close), respawn rift pull | new | One shared cue for every transition (plan: one rift style) |
| Swimming (if deep water becomes swimmable) | swim strokes, dive, surface | new | Not planned yet |
| A9 Playtest | tutorial prompt, bug-report key confirm | new | UI bus, warm style |
| More music from the user | playlist per context (menu, day, night, biome, caves) | todo | `MusicDirector.PHASE_THEMES` becomes lists; music is the user's own |

## 2. Technical follow-ups

| Task | Status | Notes |
|---|---|---|
| Back sound keyed on the entry name (`MenuEntry`, `name.ends_with("Back")`) | todo | Set `press_sound = &"sfx_ui_back"` where Back entries are built |
| World-change sounds at the edit position | todo | Needed for co-op (A5): add a position to `terrain_edited` / `structures_changed` results |
| Equal-power ambience crossfade | todo | Linear weights dip ~6 dB mid-fade; switch to sqrt weights if audible |
| Export smoke test of the JSON catalogue | todo | One test export (A9 at the latest) to confirm `sfx_catalogue.json` ships on Windows/Linux/macOS |
| Level pass after longer play sessions | todo | Tune `SfxCatalogue.CATEGORY_MIX` with the user |
| Liquid loops indoors | todo | Ask the user: muffle `LiquidSounds` like the outdoor ambience layers (`AmbienceDirector` INDOOR_OUTSIDE_WEIGHT) while at home? |
| Creature hurt/death/strike sounds for co-op (A5) | todo | `FragmentMob` plays them in its authority methods; remote puppets need them from state or the `struck`/`defeated` signals |
| Liquid sounds after edits (A4.8 water model) | todo | `LiquidSounds` reads the generator's stream/lava cells, the chunks' "falls" and `TerrainAsh.live_lava`; when A4.8 lets water and lava follow edits, switch it to the A4.8 liquid query (the A4.8 session sends the API) |

## 3. Done

| Date | What |
|---|---|
| 2026-09-30 | 638 Playtest takes generated, reviewed and imported; AudioDirector, AmbienceDirector, WorldSounds, footsteps, rift tool, fusion, panels, building, player feedback, menus, Slime/Moosling/Fadenfuchs; time-of-day music; warm UI rework |
| 2026-09-30 | Fragment mobs phase: Glutkäfer, Eisschnepfe and Kiesel-Molch (`FragmentMob` state, impact, strike, hurt and death sounds via `CreatureVoice`), slag puddle loop, ingredient drop; status effects (start sounds, buff/debuff cues, burn loop in `StatusFeedback`); `LiquidSounds`: nearest stream, lake shore, waterfall and lava loops plus lava bubble bursts; volcano ambience runs through the ash biome |
