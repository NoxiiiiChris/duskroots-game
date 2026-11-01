# Alpha plan — Spells v1 (projectiles and cast animations)

The first playable spells, built to test and develop combat while the
performance work runs. Started 2026-10-16 on the user's references
(`~/Downloads/Inspo/vfx/`: pixel spell orbs with trails and impact sequences;
`~/Downloads/Free/`: free-to-use bursts, swirls and smoke in nine colour rows,
used as reference for shapes, timing and frame counts). Every decision here
was given by the user; values marked *start* are proposals to be confirmed on
the playtest, open details are asked, not decided.

Related: progression.md §6.1 (Rissgeflecht, spell forms and slots),
rift-tool.md §4.2 (mode wheel: Magie with the layers Zauber and Element),
creature-architecture.md (projectiles stay actors of their own, hit-route
cautions), ability-icons.md (spell icons).

## 1. Decisions (user, 2026-10-16)

| Topic | Decision |
|---|---|
| Spell set v1 | A new **element bolt** (form Stoß) plus five existing spells of the Rissgeflecht: **Rissentladung**, **Erdstoß**, **Rissschild**, **Glutatem**, **Bruchwelle** |
| Bolt look | **An own core per element** (flame, frost, water, earth, nature, sun, moon, star), not one recoloured core |
| Production | **Hybrid**: cores, impacts and earth spikes are Blender flipbooks; trails and sparks are pixel particles; light goes through the light budgets. Codex makes concept sheets only |
| Look rule | **Split**: element projectiles are Blender flipbooks (like the mobs' projectiles); pure rift energy (Rissentladung, Rissschild, the cast flare, Bruchwelle's ring) stays real 3D geometry with pixel-quantised shaders as in `RiftFx` |
| Cast clips | **Three archetypes plus a hold walk**, 8 directions, stepped key poses (§4) |
| Movement | **Per spell** as data (`move`: root, slow, free); start values in §3 approved as proposed |
| Triggering | The mode **Magie** with the layers **Zauber** (+ Element) as planned in the mode wheel, unlocked by a **developer setting** until A6 opens it |
| Element-bound spells | The same developer setting allows **all six spells** and switching the bolt's element; afterwards the Rissgeflecht's rules apply |
| Bolt concepts | **Candidate 2** of round 1 (`~/Downloads/Inspo/spells/2026-10-16_codex_spells_A_r1_c2.png`: coarser, clearer pixels that read at the real size) is the template for the eight Blender cores |
| Impact concepts | The direction of sheet B (`..._B_r1_c1.png`) fits; **borrow from the elementals** (§5) |
| Creature status | **Built in v1**: one status receiver for every creature kind on the `StatusEffects` model, so riders and staggers work on mobs (§7.1) |
| Bruchwelle's matter | **Credited** like the dissolve tool's; the spell's cost replaces the dissolve energy (no double charge) |
| Quality | **No polygon limit in Blender**: everything there is pre-rendered, the runtime cost is the flipbook texture. At runtime as cheap as possible **without lowering image quality** |

### 1.1 Decisions of the feel passes and playtests (user, 2026-10-17/18)

| Topic | Decision |
|---|---|
| Technique per spell | **A mix**: fire and earth are Blender flipbooks composed by the game; lightning and the shield stay geometry with layered glow |
| Rissentladung | **Real lightning**: a fractal path with forks and fibrils, a narrow white heart in a glow, flash, dark, new flash (stills approved) |
| Charged spells | **Five rune segments at the feet** light up in turn, the first at the least share a release gives, all flash when full |
| Rissschild | **A whole sphere** round the figure floating just above the ground, lightning veins on it, **arcs crackling out and a shimmer** behind the figure (rift distortion) |
| Bruchwelle | **A pressure wave** opening over the circle plus **a hail of bolts** inside it, a strike from above with its ground ring, dust at the rim |
| Erdstoß | **New spikes** (stone with veins of earth light) plus **more weight**: cracks, dust, the dent |
| Glutatem | **Flame tongues** at the hands and **fire balls** that roll out and cool to smoke; fine for level 1, it grows with spell levels later |
| Camera | **Shake** for Erdstoß, Bruchwelle and the Rissentladung (`shake` per spell, CameraTremor) |
| Projectile rules | Projectile spells aim at the **3D point** under the cursor (they reach lower levels) and **pierce everyone in their way**, each after the nearest taking less (`pierce_falloff`); the Rissentladung now, the bolt with its v2 |
| Aim | Every aiming spell takes the cursor **at the release**, not at the first click; the Rissentladung **ends at the first wall or terrain**; the bolt and the Rissentladung show where they land: **the build crystal floats over the impact, a rune ring lies under it** and shows through ground cover; both go with the impact |
| Values | Rissentladung cooldown **1.2 s**; Glutatem holds **as long as rift energy pays** (no longest hold) |
| Bruchwelle's ground | Its rim is cut **as the ring arrives**, out of the release frame (count run) |
| Sounds | Every spell sounds: rift spells **electric** (deep hum, crackle, thunder; no glass), element spells **a family per element**; loops **follow** what they sound for (the charge rises with a riser, the shield swells with its arcs, the breath with its fire) |
| Developer switch | The switch also makes spells **free** (cooldowns stay) |
| Bolt v2 | **Waits for CreatureLook in main** (comet tail, aim down from a ledge, piercing): spells v1 stays open until then |
| Variants and ultimates | An **own package after spells v1** (`feature/spells-ults`, first ult Dragon-Storm), for players and bosses |
| Structure | The spell system **extends cleanly, no monolithic classes** (§7) |

### 1.2 Decisions of the improvement plan and the bolt v2 (user, 2026-10-21 to 2026-10-25)

| Topic | Decision |
|---|---|
| Bolt flight | **Real gravity**: the launch is solved so a **flat arc** (the low root) meets the 3D point aimed at; out of reach the point is clamped to the greatest reach along the aim. Speed and gravity **per element** as data: earth 11 m/s and 12 m/s², water, frost and nature 14 and 8, flame 16 and 4, sun, moon and star 14 and 2 (2026-10-24). It ends at its range or on the first solid, no time cap |
| Blocked arc | An arc that would graze an edge or a wall on its way **lifts to the lowest arc that clears it**; aimed at the wall itself it strikes the wall (2026-10-24) |
| Pierce | Every creature on the arc is struck in the order met, each after the first `pierce_falloff` 0.4 less (100, 60, 36 %); **a spark and a hit marker** on each, the full impact at the end |
| Earth | The Erdbrocken **hops once and rolls 1.5 m**, striking on its way |
| Bolt v2 look | The comet-tail cores approved on in-game stills (2026-10-24); the spec's particle trail stays beside the loose sparks |
| Sustain | A wisp of smoke (flame), steam (frost, water) or dust (earth), none in nature, sun, moon and star; **three motes** orbiting just outside the core (0.26 m, a turn in 0.5 s, one or two texels on the beat); a contact shadow on the ground, under which standing cover darkens as under a creature (2026-10-25) |
| Names | A name per element: Glutkugel (Ember Orb), Frostsplitter, Wasserperle, Erdbrocken, Rankensame, Sonnenfunke, Mondsichel, Sternsplitter; the id `element_bolt` stays |
| Aim | The creature **under the cursor by its drawn figure**, with a few pixels of snap, kept while the cursor stays near it (a sticky hover, 2026-10-24); the same pick for hover, the ult's lock and the hit marker; a wall aims at the point on its face |
| Preview | The bolt shows its **dotted arc** and the ring where it lands, from the trace its flight takes. The ring **lies on the face the spell meets** (ground or wall), cut at an edge, nothing standing over it, no flicker, never running onto a ledge, the ground before a wall or grass; what covers it shows a plainly translucent ring (2026-10-24/25) |
| Launch | A ring drawing in round the hand, the muzzle bang, a puff, the hand's after-glow and soft light, the camera's kick, the figure's optical recoil, the ground's answer |
| Lightning | Wilder kinks, a living width, leader and return stroke, crawling forks; a pixel core with a soft halo and an after-image in the lightning shader (Dragon-Storm inherits it) |
| Flashes, hit stop | One flash limiter (at most 3 a second) for every blow's flash, dimmed past it; a short hit stop (`hit_stop_s` 0.1) on the full discharge, Erdstoß, Bruchwelle's strike and the shield's parry; in co-op the picture holds instead (`PictureHold`) |
| Particles | They move smoothly; colour and size step on the 100 ms beat; falling ones hop up to three times and roll out |
| Base | One resolver gives each cast its spell's values (`SpellResolver`; bonuses from A6); `combat.json` stays the one source |

## 2. Spell set v1

Ids are the file names of the Rissgeflecht source
(`tools/blender_pixel/ui/energy_tree/spells/`); the bolt is new
(`element_bolt`). Costs are a share of the rift-energy pool, written as casts
per full pool like the slash (`RiftToolFight.SLASHES_PER_POOL` = 80).

| Spell | Form | Combat effect in v1 | Start values (proposal) |
|---|---|---|---|
| Element bolt | Stoß | A projectile under gravity on the flat arc to the 3D point aimed at, piercing every creature on it (§1.2), element hit | 40 casts per pool · cooldown 0.3 s · damage 14 · 14 m/s, 8 m/s² (per element §1.2) · range 9 m · hit reach 0.3 m · push 2 (earth 4) · pierce falloff 0.4 · shake 1.5 |
| Rissentladung | Stoß | Hold 1 s, release: a line toward the 3D point aimed at, over 8 m by the share charged (user 2026-10-17, was 5 m), ending at the first wall or terrain; it pierces every creature on it, each after the nearest taking 25 % less (the Klinge variant; the other focus forms come with A6) | 10 per pool · cooldown 1.2 s · damage 45 · line width 0.6 m · push 6 · pierce falloff 0.25 |
| Rissschild | Aura | Held: catches one hit or projectile. Raised at the last moment (parry window): throws the attacker back, sends a projectile back | held: 8 per pool per second · parry window 0.2 s from raising · parry push 8 |
| Glutatem | Stoß (area) | Channel as long as rift energy pays: a cone in front of the figure, ticks damage and burn | 20 per pool per second · cone 3 m, 60° · tick 0.25 s, 6 damage + 1 `burn` stack |
| Erdstoß | Stoß (area) | Slam: the ground rises in front, creatures are knocked over, the ground dents (`blow.dent`) | 12 per pool · cooldown 3 s · 2 m area 1.5 m ahead · damage 30 · `stagger` 0.8 s |
| Bruchwelle | Stoß (area) | Slam at the target point (within 7 m, so the whole ring lies in the tool's 10 m reach, user 2026-10-17): every creature in the 3 m circle is struck and staggers, only the circle's rim dissolves one step of ground (user 2026-10-17), at the spell's cost, its matter credited | 12 per pool · cooldown 4 s · damage 18 · `stagger` 0.6 s |

**Element riders of the bolt** (start, to confirm): flame `burn` 1 stack,
frost `chilled`, water `wet`, nature `poisoned` 1 stack, earth a heavier push;
sun, moon and star keep no rider until A6 (their forms are provisional).
Riders use `StatusEffects.DEFS`; the simulation draws no random numbers.

**Built in package 6** (2026-10-17): Erdstoß's blow and dent, Bruchwelle's
circle and its rim dissolved through a normal cut intent whose energy the
spell pays (a one-use grant bound to that intent id,
`SpellAuthority.grant_dissolve`/`take_dissolve`, retired after the
submission; rim columns only at the target's level, never a roof over a
tunnel; plots stay protected: the rim is a player's cut intent, so
TerrainEditAuthority skips every column of a foreign plot or under a piece or
a prop through `StructureAuthority.terrain_locked`, base-and-housing.md §7.1;
Erdstoß's dent goes as the world actor, which touches no plot at all),
Glutatem as a held cone (a pulse every tick_s counted on the actor
tick, the last pulses due still land, it cools down however it ends). Since
the count run (2026-10-18) Bruchwelle's rim cut waits until its ring gets
there (`RingSpell.CUT_DELAY_S`): the terrain submit had been most of the
release frame.

**Not in v1** (a later package of its own): Erdstoß raising a wall, Glutatem
burning vegetation and hardening clay, Rissentladung's variants per focus
form, spell levels and ingredients.

## 3. Movement per spell (approved start values)

| Spell | While casting | Release |
|---|---|---|
| Element bolt | root for the flick (about 0.25 s, like the slash) | — |
| Rissentladung | slow walk while charging | root |
| Rissschild | slow walk while held | root (parry) |
| Glutatem | slow walk while breathing | — |
| Erdstoß, Bruchwelle | root | root |

`slow` needs the hold walk clip. Walking slowly the body goes exactly the
hold walk's planned pace (the export's `runtime.gaits.cast_hold_walk.speed_mps`,
1.0 m/s, over the walk speed), so the feet stay planted (user 2026-10-17: the
spell follows the gait); the spell's `slow_scale` (0.53) stands in where no
hold walk is planned. Early release of a charge: a weaker, shorter shot by
the share charged (`min_share` at least, paid at the release); the Rissschild
catches hits from every side, one hit, then breaks; while charging the figure
turns in steps toward the aim (user 2026-10-16).

**Release aim (user 2026-10-18):** the element bolt, Rissentladung and
Bruchwelle follow the cursor until the body's contact frame, including the
charge release clip after letting go. Their release carries that frame's
`aim`; Bruchwelle clamps it to its target range. Rissentladung ends at the
first solid terrain or structure on its line (GROUND|STRUCTURES); its visible
strike and piercing blow share that endpoint. Creatures still take its
`pierce_falloff` and never shorten the line.

Only the bolt and Rissentladung show an impact preview in Magie: a small
rune ring in the cast element's `RiftFx.style` tones (the charge runes with
every segment lit, smaller), the build crystal floating over it; while the
spell cools down its segments light up in turn. The ring lies on the face the
spell meets: the ground, or a wall where it strikes one (user 2026-10-24). It
is projected (a box round the impact, its up axis the face's normal, the ring
drawn only on what lies within `FACE_BAND_M`, 0.2 m, under one step, of the
face and faces its way; user 2026-10-25) and drawn a second time, plainly
translucent, over what covers it, only in the sectors whose rim a probe finds
on the face: it is cut at an edge and never stands over it. The line's reach
follows its charge share (at least `min_share`, also before charging); the
bolt's ring and dotted arc come from the very trace its flight takes, the
lift over an edge included, so preview and hit agree. No preview without a
valid cursor or a face under the impact, on another chosen spell, outside
Magie, or after contact while the body recovers.

## 4. Cast clips (Blender pixel pipeline, player `rifthollow`)

One body clip serves many spells; the element effect sits separately at the
hand. All clips in 8 directions, stepped key poses, no copied or rotated
frames; contact and cancel frames go into `clip_phases`
(`game/assets/registry/assets.json`, `characters:rifthollow`).

| Clip | Used by | Shape |
|---|---|---|
| `cast_flick_left`, `cast_flick_right` | element bolt | one-hand thrust, alternating hands like the strike: anticipation, release (contact), follow-through, recovery (cancel); about the strike's length |
| `cast_charge_in`, `cast_charge_hold` (loop), `cast_charge_release` | Rissentladung, Rissschild (guard pose, release = parry), Glutatem (channel) | two-hand push |
| `cast_slam` | Erdstoß, Bruchwelle | overhead to the ground, contact at the impact |
| `cast_hold_walk` (loop) | every `slow` phase | slow walk with the hands held forward, feet synced to the speed (locomotion quality rule) |

**Hand anchors** (new in the pipeline): per clip, direction and runtime frame
the pixel position of the left and right hand, projected from the bones in the
render camera and exported beside `clip_phases`. Godot places the hand flare
and the projectile's launch point there. Format and check are documented in
`docs/pipeline/README.md` by the clip package.

## 5. Effect layers per spell

As built in the feel passes (user 2026-10-18; §1.1). Rift energy is geometry
with pixel-quantised shaders, element effects are Blender flipbooks played by
`SpellSprites`; every effect has its presenter (§7).

| Spell | Cast (hand, feet) | Flight / body | Hit |
|---|---|---|---|
| Element bolt | a ring drawing in round the hand, the launch burst, muzzle bang, puff, after-glow and a soft hand light (`BoltLaunchFx`) | **comet-tail core per element** on its export's pivot (`bolt_<element>/v2`), a half-transparent aura behind it, loose sparks along its way, the spec's particle trail, a wisp of smoke, steam or dust, three orbiting motes, its contact shadow and light (`ProjectileSustain`); a spark where it pierces | impact flipbook and a ground mark per element (`impact_<element>`; the flame's mark burns with a light); the earth's core hops and rolls first |
| Rissentladung | lightning crackling at the hand, **five rune segments at the feet** (`dr_fx_charge_runes`), its loop rising with a riser | **real lightning** (`SpellLightning`: fractal path, forks, fibrils, strobe; `dr_fx_rift_lightning`), its own light | a ring running out on the ground, sparks and dust, **rift smoke** (`rift_smoke/v1`) |
| Rissschild | — | **a sphere round the figure** in two passes (far side with a heat shimmer, near side with lightning veins; `dr_fx_rift_bubble`), arcs crackling out of it, a light | block or parry: it flashes and bursts away from the hit's side with splinters |
| Glutatem | — | **flame tongues** at the hands and **fire balls** rolling out (`glutatem/v1`, the flame elemental's fire pair), a light | the cone's pulses, `burn` |
| Erdstoß | — | **spike clusters** (`erdstoss_spikes/v2`): the middle, a ring a beat later, cracks under each | the blow, the dent, the camera's kick |
| Bruchwelle | — | **a strike from above** with its ring, **a pressure wave** (`dr_fx_rift_dome`) and **a hail of five bolts** inside the circle | dust at the rim (`break_dust/v1`) as the ring gets there, the rim's cut, the camera's kick |

Every spell visual goes with the cave and home cuts, the depth views and the
Riss-Sog by the ground under it (`piece_discards` in its shader with its foot,
or `CutawayPieces` for sprites without a cut of their own; user 2026-10-16).

**Production of the flipbooks**: modelled or simulated in Blender at any
detail, rendered from the game camera's angle at the pixel size of the
runtime, in the element's colours (the `RiftFx.STYLES` core/mid/edge and the
approved icon ramps `tools/ability_icons/ramps.json`), and exported through
the existing effect path of the creature export: clips marked `only_fx` in a
library (`tools/blender_pixel/creature_export.py`), as the earth elemental's
rock column and amber splinter are, at the world's 100 ms beat. Each element
has its own core, so the colour is rendered, not mapped at runtime. Review on
the prop-only stage, then the art gate.

**Borrowed from the elementals** (user 2026-10-16): an impact plays in phases
like the rock column (`elemental_column.gd`: crack, rise, stand, crumble)
instead of one burst; an area spell marks its spot first like the ember rain
(`elemental_ember.gd`: a ring tightening round where it lands), which suits
Bruchwelle's target and Erdstoß's front; fire is shader fire
(`ElementalFireCard`); an impact may leave a short ground mark that fades
(scorch, rime, puddle, scattered pebbles) like the slag puddle
(`elemental_puddle.gd`); glowing parts light the ground while they stand
(the column's amber crystals). The elementals' pulse ring stays theirs
(user rule): the spells get their own.

## 6. Runtime technique (GL Compatibility)

- **Particles**: only `PixelParticles` (one pooled CPU MultiMesh, texel grid,
  opaque, unshaded); new effects add presets (the bolt's trail per element,
  `puff`, `afterglow`, `wisp`), not systems. No GPUParticles: the
  Compatibility renderer has no pipeline precompilation, and the project's
  warm-up covers shaders it can draw ahead.
- **Flipbooks**: `SpellSprites`, a pool of `AnimatedSprite3D` per world
  (at most 96) reading creature-format libraries through `CreatureFrameLoader`
  (packed sheets, each spell row released in `sheet_release.json`, read
  through `FrameReader` and `dr_fx_spell_sprite.gdshaderinc`, failing closed);
  unshaded with the sprite depth rule (`dr_fx_spell_sprite`: upright,
  grounded at its base, flat on the ground); the flame's libraries wear the
  flame elemental's fire pair. The aura is its own project shader
  (`dr_fx_spell_aura`), warmed with the others. Sheets against frames:
  `tests/capture_spell_sheet_compare.gd`.
- **Rift energy**: own shaders under `game/art/shaders/fx/`:
  `dr_fx_rift_lightning` (premultiplied ribbons), the bubble include with its
  wrappers (shield far and near, Bruchwelle's dome) and the runes include with
  its wrappers (the charge runes; the impact ring's projection,
  `dr_fx_aim_runes_decal`, a box that finds the surface from the depth
  texture as the burn mark does; its ghost pass, plainly translucent: no
  see-through dithering, user 2026-10-21); the arc preview's dots
  (`dr_fx_aim_arc`).
- **Light**: creature-side and spell effect lights only through
  `EffectLights.want()` (at most 6 at once); a blow's flash through
  `WorldGlows` (its own pool of 4). What glows gives real light.
- **Pools**: projectiles come from a fixed pool per kind, no instancing per
  cast.
- **Warm-up**: new shaders live under `game/art/shaders/`, so
  `RenderWarmup` draws them while loading; target: no shader compile during a
  fight (checked by the performance contact's count run).
- **Pixel look**: stepped frame rates, texel-snapped positions, no blur.

## 7. Code architecture

Pattern (GodotPrompter `ability-system` read): **data in JSON, behaviour in
components, hits through the existing blow route.** Rejected: ability
`Resource`s carrying `activate()` logic and a gameplay-tag container, because
the spells already have a JSON source and behaviour inside resources breaks
"simulation apart from presentation" and serialisable multiplayer state.

- **Data**: `game/data/spells/combat.json`, keyed by spell id: cost (casts per
  pool), cooldown, cast archetype, `move` per phase, damage, reach, speed,
  status riders, and per kind the values it cannot work without
  (`SpellSpec.REQUIRED`). A test checks every id against the Rissgeflecht
  source; the bolt is the one core spell beside them and gets its tree entry
  with the Rissgeflecht's own work (the tree source is that session's).
  `SpellBook` loads it into typed `SpellSpec`s; names are `SPELL_<ID>` texts.
- **Developer switch**: the setting `general/dev_spells`
  (`SpellsDevSettingsAdapter`) reaches the host's `DuskrootSession`, which
  hands it to `SpellAuthority.unlocked` of every world it opens; the wheel
  reads it there (one source).
- **Body**: `PlayerCast`, built like `PlayerStrike`: phases in, hold, release,
  recover; contact and cancel from `clip_phases`; `root` through
  `action_locked` like the strike, `slow` through a speed factor (with the
  charge spells); a missing clip fails
  closed.
- **Simulation**: `SpellAuthority` spends rift energy
  (`DuskrootWorld.spend_rift_energy`), keeps cooldowns and deals blows through
  `WorldImpacts.strike` (element, push, dent, effects). A cast is a
  serialisable event {spell, origin, target, tick}; a projectile's flight
  follows from origin, target and speed alone; randomness only in the
  presentation.
- **Bolt flight**: the `ballistic` flight of its ProjectileSpec
  (`game/data/projectiles/element_bolt.json`). `BallisticPath` is pure and
  static (the launch velocity on the low root, the reach clamp, position and
  velocity at a time, the pieces); `BallisticFlight` is one flight: `aimed`,
  `cleared` (a grazing arc lifted to the lowest that clears), `advance`
  (0.25 m pieces: what is solid first, then every creature met, in order,
  with its falloff share; hops and the roll), `trace` (the same without a
  blow, for the preview); a flight past three times its path ends (fail-safe).
  Speed, gravity, hops and roll come per element through `SpellSpec.for_element`.
- **Projectiles**: `MobProjectile` has a hit side (the player, or creatures)
  instead of a parallel class. The bolt is a `MobProjectile` made from the
  spec `element_bolt`, pooled by its caster (`magic.bolts`), its core per
  element through CreatureLook. What it carries in flight is its spec's
  `sustain` block (`ProjectileSustainSpec`, refused whole when wrong), shown
  by its `ProjectileSustain` part; its shadow takes a free slot of the cover's
  actor shadows (`GroundCoverField.SHADOW_GROUP`: shadow only, no push).
- **Presentation** (user 2026-10-18: extends cleanly, no monolithic classes):
  one `SpellFx` per caster owns a presenter per kind under
  `presentation/spells/` (`LineSpellFx`, `ShieldSpellFx`, `ConeSpellFx`,
  `RingSpellFx`, `AreaSlamSpellFx`), made on first use; each owns its nodes,
  sounds and tuning. `SpellSound` holds only the playback and loop mechanics
  (keys carry the caster's id), `SpellBubbleMesh` the bubble mesh and its
  passes. `SpellSprites` keeps the pool, playback and burning marks; its
  `BoltTrailFx` follows bolts (aura, sparks, the pierce spark, the impact),
  `BoltLaunchFx` makes their launch; `SpellAimPreview` and `SpellArcPreview`
  draw the ring and the dotted arc. Kinds keep gameplay and library preparation and
  reach their presenter only through `magic.fx`. A new kind adds its class
  (SpellKinds) and, when it shows something new, its presenter.
- **Aim**: `CombatAim` picks the creature under the cursor by its drawn
  figure (its frame's cell, `SNAP_PX` 6, a kept hover within `KEEP_PX` 12),
  else the point on a wall's face or the ground; hover, the ult's lock and
  the hit marker (`HitMarks`) share the pick. `SpellQueries` owns the solid
  and ground rays and the bolt's way (`bolt_way`: its flight's `cleared` and
  `trace`); `SpellSprites.ground_at` delegates to it. `Spell` defaults
  `tracks_release_aim()`, `has_impact_preview()`, `aims_at_ground()` and
  `impact(...)` ({point, normal, path}); `LineSpell` shares one endpoint path
  between preview and release. `SpellAuthority.charge_share` reads the
  pending kind's share rule, including a frozen charge. `SpellFx` lazily owns
  one `SpellAimPreview` and one `SpellArcPreview` per caster and clears them
  on hide, drop and clear.
- **Resolved values**: a cast keeps its spell's values as resolved for its
  caster (`SpellResolver`, pure; `SpellAuthority.spec_for(actor, spell_id)`,
  and per cast `spec_of(cast)`, `kind_of(cast)`), so a flight reads its own
  values, not the book's.
- **Sounds**: 32 events `sfx_spl_*` (sfx-master-plan §4.13, category `spl`);
  each presenter owns its ids and loop tuning, `AudioDirector` gives a loop a
  fade-in, a start in its take and a shape (`shape_loop`) and lets it fade
  where it stood when its anchor goes.
- **Release refusals**: an early refusal (no such cast, non-finite input, far
  from the actor, a kind that is lowered rather than released, an invalid aim)
  keeps the cast pending: a corrected release may follow, a held shield is
  lowered; the caster drops a dead one through its kind
  (`RiftToolMagic._release`). A refusal by the kind's settlement (the charge
  cannot pay at its release: `REFUSED_ENERGY`) is final and ends the cast;
  nothing was paid.
- **Rissschild**: one hook in `WorldImpacts._hit_player` (block, parry) and one
  in `MobProjectile` (send back). This touches the hit route: a Codex second
  opinion before it is built, and the creature-architecture cautions (hit
  route, tick orders) bind.
- **Wheel and HUD**: `ModeWheel.LAYERS[MAGIC]` = Zauber, Element; unlocked by
  the developer setting (`settings_schema.gd`); `test_mode_wheel` follows.
  Entries are the spell icons of `AbilityIcons` v4; the bolt's own icon comes
  through the `duskroot-icons` skill (asked). Left click (pad: the attack
  button) casts in Magie, holding charges or holds; the cooldown shows on the
  wheel entry, the cost on the existing rift-energy vial.

### 7.1 Constraints from the second reading (Codex, 2026-10-16, checked in the code)

Codex read this spec against the code (read-only); the findings below were
checked by the main session and bind the build.

- **Authority**: a cast is {id, actor, spell, element, origin, target, at
  (the world's elapsed time)}; the host checks unlock, cost, cooldown and
  target (`SpellAuthority.begin`). The release at the contact frame is its
  own authoritative step (`SpellAuthority.release`: once per cast, from near
  where the actor stands, level heading); the spell follows that release,
  never the body's live state. Hold, cancel, the shield's state and a
  projectile's state are authoritative state, not presentation
  (`duskroot_world.gd:248-303` mutates without a network check today).
- **Spell blows** set `source` = the player and `player` = false like the
  slash (`rift_tool_fight.gd`); the blow's `player` flag says who may be hit,
  not who struck.
- **Creature status (built in package 4)**: one receiver in `ActorContact`
  (`status`, `take_effects`, `status_pace`): a body takes status only when it
  has its own damage-over-time rule (`take_steady`; Ancients have none and
  take none), none of an element it is immune to (`damage_factor`); its pace
  follows the slow, a stagger holds it (Elementals read `status_pace` in
  `move`), damage over time goes through `take_steady` (an Elemental's shell
  shares it like a blow); the tick runs once per physics frame. Only blows
  marked `status_mobs` (spells, what a spell sends back) set it, and only
  where the hit itself landed: the mobs' own blows stay as they were.
- **Shield, one decision**: in `_hit_player`, after the authority check and
  before damage, decide pass, block or parry once and use the shield up
  atomically; skip only the player's consequences, keep creatures, the dent
  and `landed`; keep `report.player` as the contact flag (the elemental's ram
  reads it, `elemental_fight.gd:142-146`) and add the result beside it.
- **Shield and projectiles, one resolution**: `MobProjectile` resolves its
  contact once and hands its context to the shared shield decision; a parry
  resets the flight (origin, target, age, velocity), makes the defender its
  source and switches its hit side, and returns from that tick (no second hit,
  no arrival break). The counter push of a melee parry is its own bounded push
  on a valid attacker after the original blow; the blow dictionary is not
  rewritten.
- **Existing mob projectiles keep their behaviour**: the default hit side
  stays the player. Regressions per kind pin flight time and arc, height and
  distance limits, the player hit before arrival, exactly one hit or break,
  unhurt creatures, a harmless ground landing, and their riders (ice chill, gel
  element and effects, rock shape, web slow).
- **Bolt collision**: `bystanders()` is no projectile collision (it drops
  fliers, sorts by nothing); the bolt and a reflected projectile sweep their
  segment (`MobProjectile._first_creature`: first along the way, a flier at
  its `altitude`), what is solid shortens the segment first, and the blow
  lands from where the projectile is on that body only (`only`, `sure`).
  Rissentladung's line of constant width is a new blow shape beside circle
  and arc.
- **Root and slow**: root is a `CAST` input reason (`block_input`), never
  `hold_physics` (it stops the whole body tick, gravity and the cast's own
  progress). Slow is a cast speed factor (neutral 1) on the wanted motion
  only, before the existing easing, beside the terrain and status factors;
  push, jump and gravity untouched; no misused `chilled`. Owning an action and
  rooting the body are separate (`action_locked` zeroes motion,
  `player.gd:448`).
- **PlayerCast** is an explicit presentation owner (stride and overlays must
  not overwrite it, `player_clips.gd`), runs its contact and parry windows on
  the simulation tick, checks clip and phases **before** paying and has no
  instant-hit fallback (the slash pays first and fires at once without a clip,
  `rift_tool_fight.gd:50-63`). Cooldowns and channel costs tick on the fixed
  simulation tick.
- **Determinism**: pools are built at one fixed point; the elementals seed
  from `get_instance_id()` (`elemental_actor.gd:206-208`), so new nodes are
  checked against existing seeds and no RNG call moves. Particle randomness
  (own RNG, `pixel_particles.gd`) never decides a hit.
- **Bruchwelle's ground**: `strike()` dents but does not dissolve; the dissolve
  path charges energy and credits matter (`rift_tool_matter.gd:52-61`). The
  spell extends the terrain authority on purpose: its own cost replaces the
  dissolve energy (no double charge), never through `WORLD_ACTOR`, which skips
  costs.
- **Lights**: `EffectLights` caps its own wishes at 6, `WorldGlows` switches 4
  flashes and the cursor on its own: up to 10 effect lights against the
  engine's 8 per object. Spell lights go through `EffectLights`; a shared
  selection or a reservation for `WorldGlows` is agreed with the performance
  contact before package 7.
- **Warm-up**: a new spatial shader is found by folder but drawn as a default
  material on a quad; the flipbook and shield materials per element are added
  to the warm-up explicitly. "No compile in a fight" holds only after the
  count run.
- **Pools**: a pool has a contract (prepared once when Magie is first
  prepared, activated and reset fully, deactivated), runs dry before paying,
  and stays apart from the mob projectiles; their regressions stand in
  `test_spell_bolt` (each of the four kinds). A death, a tumble or a scripted
  move ends a running cast like the strike. Trails respect the shared 1536
  particles (rate and life bounded).
- **Wheel**: `LAYERS` alone unlocks nothing (`mode_wheel.gd:16,72-73`;
  `RiftToolWheel.sync` replaces every list); the setting goes through the
  rules, the filling and the cast access, with tests for on and off.

## 8. Packages

Branch `feature/spells-v1` (the clips on a branch of their own), a commit per
package, pushed after each; merge into `main` only on the user's word.

| # | Package | Gate |
|---|---|---|
| 1 | This spec; Codex concept sheets for the eight bolt cores and the impact; Codex second opinion on the spec and the shield hook | user picks the concepts |
| 2 | Cast clips + hand anchors (own session) | art gate per clip |
| 3 | Effect clips (8 cores, impacts per element, earth spikes, ground marks) as `only_fx` clips of a spell effect library | art gate on the prop stage |
| 4 | Core code + the bolt end to end (SpellBook, PlayerCast, SpellCaster, the creature status receiver, projectile hit side, Zauber layer behind the setting, particle presets) | tests of the touched modules |
| 5 | Rissentladung + Rissschild | tests, Codex on the hook |
| 6 | Erdstoß + Bruchwelle + Glutatem (fight parts) | tests |
| 7 | Feel pass with the user (hit stop, shake, knockback), count run by the performance contact, audio check, docs | user's playtest |

**State (2026-10-20):** packages 1 to 6 done. Package 7: two feel passes and
the QOL round played and approved (§1.1); count run 2026-10-18 (one compile in
play, the aura look, fixed; the held shield costs nothing measurable; the
break wave's release peak moved out of its frame); audio done (32 events,
approved); the restructure into presenters done.

**State (2026-10-25):** the improvement plan's packages 1 to 5 (base and
resolver, aim and lock, flash limiter and lightning, launch kit, limiter
wiring and hit stop) and the bolt v2 (sheets, look, ballistic flight with
pierce, the dotted arc, the earth's hop and roll, the aim fixes, the ring on
the face, the sustain) are built, played and approved (§1.2); the
Dragon-Storm ult branch is merged in (ults.md); all of it in `main` since
2026-10-25 (f8628191c). Count run on that commit (2026-10-25): no compile and
no first bind in play; frame median 16.7 ms, p99 18.5-19.3 ms; the only frames
over 33.3 ms were the Dragon-Storm's burst (its first beat built in the
burst's physics tick); rapid bolt fire busy p99 about 9-10 ms; the aim preview
0.2-0.85 ms a frame; Erdstoß and Bruchwelle as on 2026-10-18 (the terrain
edits'); lights at the budget of 6 and the engine's 8 a mesh, without room.
Fixed (fix/spells-perf, user 2026-10-25): the burst is made ahead at the bite
and built over its `bite_s` (`BeastBurst.ahead`, `burst_now`; headless its
call 17.7-18.3 -> 1.1-1.2 ms), the figure's first beat shows `PHASE_LEAD_S`
after the press, built over the frames between, and the preview keeps its
impact while its inputs stay (`SpellImpactCache`, asked anew after 0.2 s at
the latest).

## 9. Open (asked in their package)

Spell levels (Glutatem grows with them); further variants and ultimates
(ults.md); the bolt's ground behaviour per element (fire puddle, rime patch,
splash ring, thorn vines) on the GroundEffect system with the creature chain;
the hit marker's outline in CreatureLook's frame shader; "flash off" (A9); the
pad binding for holding (LT as the right button's twin, build rework); the
bolt's icon; riders of sun, moon and star (A6).
