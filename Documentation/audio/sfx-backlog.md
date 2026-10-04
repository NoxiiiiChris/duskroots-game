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

Last check: 2026-10-03 (Gaiathyr phase 1, Blender master and clips: no new sound events and none wired; Gaiathyr's sounds come with phase 2, asked first, then generated). Before that, 2026-10-02 (plants for the bare biomes: no sound built; two open rows added, a plant rustle when a body walks through cover plants and an ember crackle at the glowing ash plants, user decision: both into the backlog, character and variation counts asked with the later audio package; stone steps on the ruin plaza: wired, no new sound, stone dust and no trudging on the paving; world props batch 1: the rune hum is generated, signed off and wired (one hum for all biomes); locomotion rework, shared foundation + Moosling: no new sound events; the Moosling's step `sfx_cr_moos_walk` plays on the foot set down every 0.3 m, the surface footfall falls with every foot; the hop turn and the sprint need no sounds of their own, user decision). Before that, 2026-10-01 (Sylvaroth on the Ancient test stage: 17 events generated, reviewed, imported and cued per pose; Rifthollow movement batch: wade step, swim stroke, tread, dissolve and assemble generated and wired, stagger, knockback, death and respawn keep their sounds).

## 1. Waiting for their feature

| Feature / phase | Sounds | Status | Notes |
|---|---|---|---|
| Weather W1–W5, W8 (§16.5) | `sfx_wx_thunder_near/far`, `sfx_wx_rain_heavy`, `sfx_wx_wind_gust`, `sfx_wx_snow_drift` | wire | Storm state → heavy rain; thunder delayed by distance (343 m/s, W4); gusts with the shared wind; snow and fog states in `AmbienceDirector.WEATHER_OUTDOOR` |
| W3/W7 lightning strikes | lightning strike on terrain/tree, charring crackle, fulgurite find | new | Strike through the edit authority → `WorldSounds` on `terrain_edited` |
| W8 fog | fog morning layer (muffled, damp stillness) | new | Ambience layer; maybe a low-pass on the Ambience bus while foggy |
| W5/W6 rain details | rain rings on water, drips from roofs after rain | new | Positional near water / houses |
| A4.8 caves (part 4, the former A4.6) | `sfx_cave_shallow/deep/drip/trickle/rumble/breath` | wire | Cave depth → ambience family; reverb bus effect in caves; footsteps get the cave reverb |
| A4.8 depth (gorges, sinkholes, craters) | gorge wind loop, sinkhole collapse, deep echo | new | Collapse through `terrain_edited`; gorge wind as an ambience layer by terrain depth |
| A5 co-op | player joined / left, chat message, command feedback, invite accepted | new | UI bus, warm style (§UI rule); remote players reuse footsteps/vox via replicated events; `WorldSounds` needs the edit position in results (today: local player position) |
| A5.5 map + compass | `sfx_map_*`; pin placed / removed | wire + new | Map open/close/reveal/table/compass already catalogued |
| A6 progression | energy tree unlock, element ability cast + impact per element (8), terrain reactions (ignite, freeze, grow, flood, …) | new | One family per element, matching the Ancient timbres (`sfx_mys_ancient_*`) |
| A7 creatures | catch throw / capture / success / fail, companion call / follow / field ability, `sfx_cr_fox_purr` | new + gen | Ranger-style catching; purr is prio L in the plan |
| A7 Dämmerkodex | `sfx_codex_*` | wire | Book open/close/page/tab/new entry catalogued |
| A7.5 villages + NPCs | `sfx_vox_talk_*` (gibberish per dialogue line, NPC base pitch), village ambience day/night, market bustle, trade confirm, NPC doors | wire + new | Gibberish per bubble: pick one take, pitch from the NPC id |
| Quests (if introduced) | `sfx_note_quest` | wire | |
| Crafting stations (workbench, furnace, cauldron) | `sfx_cft_*` | gen | Prio L rows exist; furnace/cauldron as anchored loops |
| Sylvaroth footfalls (test stage, branch `feature/actor-world-contact`) | `sfx_cr_sylv_step` plus the surface step sound | open question | Each foot set down now also plays the surface step sound (`sfx_step_<surface>`, +4 dB) under `sfx_cr_sylv_step`. Decided 2026-10-02 (user): these come later with the audio package; then ask character and variation counts for: heavy-step variants per surface, or a dedicated heavy footfall family |
| Creature strides and landings (every mob, branch `feature/actor-world-contact`) | the surface step sound (`sfx_step_<surface>`) under each creature's own step, `sfx_wx_splash_enter` | open question | Each creature stride now also plays the surface step sound 6 dB under the creature's own; a landing after a hop or fall plays it 4 dB louder; stepping into lake water plays `sfx_wx_splash_enter`. Decided 2026-10-02 (user): these come later with the audio package; then ask character and variation counts for: per-creature landing sounds, and a pond splash (ponds slow a body but do not trigger the splash yet) |
| Blows of the world-contact work (every ability, branch `feature/actor-world-contact`, WP3) | the surface step sound (`sfx_step_<surface>`, +4 dB for a heavy blow) and each creature's own attack cue; open: a prop rustle, an earth-break sound, a body thud, a lava sizzle | open question | Every ability is now a blow (`WorldImpacts`), seen and heard through `Footfalls`: it plays the existing surface step sound of the ground (+4 dB for a heavy one) and the creatures' own attack cues. A light blow's nudge on the player has no sound of its own (no cue, no dust; user 2026-10-02). Decided 2026-10-02 (user): these come later with the audio package; then ask character and variation counts for: a prop rustle when props rock, an earth-break sound for a dent, a body thud for a thrown creature's landing, a lava sizzle for sparks |
| Gaiathyr (Ancient 2; phase 1 approved 2026-10-03, in main) | his sound events (footfalls, body, attacks, effects, voice; the list is not set) | new | Come with phase 2, the game integration in its own session: the user is asked which sounds and how many variations, then they are generated, reviewed, imported and hooked (`duskroot-audio` skill). Phase 1 (the Blender master, clips and FX layer) adds no sound events and wires none |
| Ancients sun / moon / star (§14, teased later) | `sfx_mys_ancient_sun/moon/star` | gen | Prio L |
| Avatars (§17) | transform in / out per Ancient (8), avatar idle aura loop | new | After the alpha release (user 2026-09-30) |
| Lamps switchable | `sfx_bld_lamp_on/off`, `sfx_bld_crystal_lamp_on`; lantern crackle loop at night | wire + new | Only once lamps can be toggled |
| Furniture batch 3/4 | fireplace/stove crackle loop, well bucket, wheelbarrow | new | Anchored loops for fireplaces |
| Rift spots, remnants (A3 world) | `sfx_mys_rift_pulse`, `sfx_mys_remnant` | wire | Positional emitters for the nearest remnants/rift sites |
| Cover plants (world props batch 1 and the bare biomes' plants) | a rustle when the player or a creature walks through a plant (leafy for flowers, ferns and bushes; dry and brittle for the thorn bush and the seed stalks) | new | All cover plants are silent today (user 2026-10-02: into the backlog). Ask character and variation counts with the audio package, together with the open prop rustle of the blows (`WorldImpacts`) |
| Glowing ash plants (ember bloom, ember mushrooms) | a quiet ember crackle loop at the nearest glowing plant | new | User 2026-10-02: into the backlog. Would run through `SpotLoops` like the ruin hum (`RuinSounds`); the other glowing plants (frost fern, alpine and desert flower) stay silent unless asked |
| Volcanic props (glowing slag boulder, slag heap embers, spatter cone's vent; in main 2026-10-04) | quiet ember crackle (glowing slag), quiet vent hiss (spatter cone) | new | Decided 2026-10-04 (user: "Ja, leises Knistern + Zischen"); to generate (the user generates from prompts) and wire; would run through `SpotLoops` like the ruin hum and the ember crackle row above |
| Fireflies / butterflies / world props (queue 4) | soft night insect shimmer near fireflies, tree creak in wind | new | Only if the props arrive |
| U1–U3 transitions (§16.8) | one rift-transition cue (open / close), respawn rift pull | new | One shared cue for every transition (plan: one rift style) |
| Swimming (when deep water becomes swimmable) | dive, surface | new | Strokes (`sfx_step_swim`) and treading (`sfx_step_tread`) exist and are wired to the swim gait (2026-10-01); the mechanic is parked with the user |
| A9 closed Playtest | tutorial prompt, bug-report key confirm | new | UI bus, warm style |
| More music from the user | playlist per context (menu, day, night, biome, caves) | todo | `MusicDirector.PHASE_THEMES` becomes lists; music is the user's own |

## 2. Technical follow-ups

| Task | Status | Notes |
|---|---|---|
| Back sound keyed on the entry name (`MenuEntry`, `name.ends_with("Back")`) | todo | Set `press_sound = &"sfx_ui_back"` where Back entries are built |
| World-change sounds at the edit position | todo | Needed for co-op (A5): add a position to `terrain_edited` / `structures_changed` results |
| Equal-power ambience crossfade | todo | Linear weights dip ~6 dB mid-fade; switch to sqrt weights if audible |
| Export smoke test of the JSON catalogue | todo | One test export (A9 at the latest) to confirm `sfx_catalogue.json` ships on Windows/Linux/macOS |
| Level pass after longer play sessions | todo | Tune `SfxCatalogue.CATEGORY_MIX` with the user |
| Creature hurt/death/strike sounds for co-op (A5) | todo | `FragmentMob` plays them in its authority methods; remote puppets need them from state or the `WorldImpacts.landed` / `defeated` signals (the old `FragmentMob` `struck` signal is gone) |
| Liquid sounds after edits (A4.8 water model) | todo | `LiquidSounds` reads the generator's stream/lava cells, the chunks' "falls" and `TerrainAsh.live_lava`; when A4.8 lets water and lava follow edits, switch it to the A4.8 liquid query (the A4.8 session sends the API) |

## 3. Done

| Date | What |
|---|---|
| 2026-09-30 | 638 Playtest takes generated, reviewed and imported; AudioDirector, AmbienceDirector, WorldSounds, footsteps, rift tool, fusion, panels, building, player feedback, menus, Slime/Moosling/Fadenfuchs; time-of-day music; warm UI rework |
| 2026-09-30 | Fragment mobs phase: Glutkäfer, Eisschnepfe and Kiesel-Molch (`FragmentMob` state, impact, strike, hurt and death sounds via `CreatureVoice`), slag puddle loop, ingredient drop; status effects (start sounds, buff/debuff cues, burn loop in `StatusFeedback`); `LiquidSounds`: nearest stream, lake shore, waterfall and lava loops plus lava bubble bursts; volcano ambience runs through the ash biome |
| 2026-09-30 | User answers: liquid loops muffled at home like the outdoor ambience; the Eisschnepfe's dive rush starts with the dive |
| 2026-09-30 | Rifthollow clips (strike combo, sits, transitions, idles): the former "punch / sit / sleep clips" row is done. The strike plays `sfx_act_punch_swing` / `sfx_act_punch_hit_body` at the contact frame via `RiftTool._release_slash` (no `Player.attack_started` any more). 32 events / 96 takes generated (ElevenLabs, user sign-off 2026-09-30): `sfx_ply_sit_<surface>` and `sfx_ply_rise_<surface>` for grass, earth, stone, gravel, sand, snow, mud, wood, ash (water uses mud); `sfx_ply_skid_<surface>` for the same nine plus water (run_stop, run_turn); `sfx_bld_chair_sit` / `sfx_bld_chair_rise`; `sfx_vox_stretch`, `sfx_vox_shiver`; `idle_yawn` plays the existing `sfx_vox_yawn`. Hook: `Player.body_sound(kind)` -> `FootstepDust` plays by `GroundSurface` (`GroundSurface.body_id`) |
| 2026-10-01 | Sylvaroth (promo/dev test stage only): 17 events `sfx_cr_sylv_*` (step, breath in/out, creak, emerge, submerge, stir, resonance pulse, crystal pulse, roar, slam, swipe, roots, thorns, spores, hurt, calm), accent wood/stone/organic + mystic layer (user); 51 takes kept after the user's review (roar_03 "sounds like a cow" deleted, the thorns regenerated without whistling). Hook: character.json animation `cues` (frame semantic -> ids) -> library.json `cues`, played positionally by `AncientActor` on each pose change, its crystal pulse cues `sfx_cr_sylv_crystal`; the `cue` signal lets promo captures mark them |
| 2026-10-01 | `import_sfx.py` no longer rebuilds the catalogue from local takes only: it starts from the committed `sfx_catalogue.json` and provenance register, rebuilds only events that have local takes (a take deleted on purpose still leaves both files), keeps events without local takes untouched, drops events whose plan row is gone, and prints what it kept and dropped. A worktree that lacks other sessions' takes no longer loses their events (before: merged by hand as main + `sfx_cr_sylv_*`) |
| 2026-10-01 | Rifthollow movement batch: 5 events / 17 takes generated and imported directly (user decision 2026-10-01: no listening page for this batch, tested in the game): `sfx_step_wade` (gait wade at a lake shore, instead of the surface step), `sfx_step_swim` (per stride while swimming), `sfx_step_tread` (standing still while swimming), `sfx_ply_dissolve` and `sfx_ply_assemble` (`Player.body_event` -> `PlayerBodyFx`). Stagger, knockback, death and respawn keep `sfx_ply_stagger`, `sfx_ply_knockback`, `sfx_ply_death` / `sfx_vox_death` and `sfx_ply_respawn`. `Player.body_sound` is now `Player.body_event`; the body foley moved from `FootstepDust` to `PlayerBodyFx` |
| 2026-10-02 | Locomotion rework, shared foundation + Moosling: no new sound events. The Moosling's step (`sfx_cr_moos_walk`) is now played on the foot set down every 0.3 m of the way (`CreatureVoice.step`); the surface footfall falls with every foot through `ActorFeet`/`Footfalls`. User decision 2026-10-02: the hop turn and the sprint need no sounds of their own (the footfalls suffice) |
| 2026-10-02 | World props batch 1: the hum of the glowing ruin parts. One event `sfx_mys_ruin_hum` (15 s loop, one take, ElevenLabs; user decisions 2026-10-02: one neutral, warm hum for all biomes; take signed off the same day). `RuinSounds` plays it at the nearest glowing ruin piece (the rune gate, crystal pedestals: pieces in `RuinSites.GLOW_GROUP`) within 28 m of the player, 4 dB below the catalogue level, muffled at home like the other outdoor loops. `SpotLoops` is the shared base of `LiquidSounds` and `RuinSounds` (nearest spots, budget, gliding anchors) |
| 2026-10-02 | Stone steps on the ruin plaza (follow-up of world props batch 1, user 2026-10-02): `GroundSurface.at` answers stone on a world prop's paving (`GroundCoverProps.on_paving`; order: water, a structure plate or floor, paving, a built terrain material, the biome), so the steps and landings of the player and of every mob (`Footfalls`) and the player's sit, rise and skid sounds (`PlayerBodyFx`) take the existing stone family there. No new sound. Checked headless on the gate site in grass and in snow: stone on the whole paved disc, the biome's surface 1 m outside it, the ground's own surface again when the plaza is hidden. User decisions 2026-10-02 on what showed on the way: the puff under a foot is stone dust on the paving (`Footfalls.ground_colours`), and paving is never trudged (`WorldGait`: plain gait and full speed on the plaza in snow and swamp, for the player and mobs; checked in grass, snow and swamp) |
