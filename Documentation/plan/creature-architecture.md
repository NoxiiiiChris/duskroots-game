# Creature architecture: one base entity, one base brain (DRAFT for the user's decision)

Draft of 2026-10-15 (performance session local_a6e14de4), on the user's word
of that day: every mob inherits from one main entity class and one main brain
class and is then built individually; the structure is like Minecraft's, it
tells the kind of mob apart (passive, neutral, hostile, boss and so on), and
capabilities such as interactable, attackable and stats are built cleanly
into it. The user chose "first a draft, then decide": this document goes to
Codex for a refutation and then to the user. Nothing here is built.

Labels: READ (from the code, with anchors), INFERRED. The inventory behind it
is an explorer's read of 2026-10-15 (every creature class, HEAD 68c3dce81).

## 1. Where the creatures stand (READ)

| Kind | Class (lines) | Base | Brain | Damage model |
|---|---|---|---|---|
| Glutkaefer, Kieselmolch, Eisschnepfe, Erzknacker, Hohlspinne, Glimmfalter | subclasses of `FragmentMob` (640) | CharacterBody3D | inside the body: string states, `_enter_<s>`/`_tick_<s>` by name (`fragment_mob.gd:316-322`) | `Entity` record, `take_hit` (`:357-370`) |
| Moosling | `moosling.gd` (438) | CharacterBody3D | inside: enum IDLE/WANDER/CURIOUS/WARY/FOLLOW, `_think` (`:268-342`) | none; `knocked` (`:238-240`) |
| Fadenfuchs | `fadenfuchs.gd` (554) | CharacterBody3D | inside: enum IDLE/WANDER/CURIOUS/WARY/REST/POUNCE (`:275-349`) | none; `knocked` (`:246-249`) |
| Slime | `SlimeMotion` (569) + `SlimeBrain` (418) | CharacterBody3D + Node | separate (`slime_brain.gd`): enum IDLE/WANDER/CHASE/RETURN/DEAD/ASLEEP | in the brain (`:172-186`) |
| Ancients (Sylvaroth, Gaiathyr) | `AncientActor` (604) | CharacterBody3D | none: scripted presence (`play`, `walk_to`, cues) | none (`take_hit` returns 0, `:250-254`) |
| Earth Elemental | `ElementalActor` (603) + `ElementalFight` | CharacterBody3D | string states like FragmentMob (`:326-332`) + `ElementalFight.choose` | `Entity`, phase two at 50 % |
| Projectiles (IceShard, GelLump, RockSplinter, WebLump) | `MobProjectile` (136) | Node3D | none | deal a blow |

The same code stands in several of them (READ, the explorer's "shared
candidates"): body setup (groups, layer/mask, capsule, cover metas) in six
files; `ActorContact` + `Footfalls` in six (built in `configure` in one, in
`_ready` in the others); sprite presentation (billboard, nearest, alpha cut,
pivot) in four; the crack and halo shader pair preloaded in four; shadows
in five; the per-frame `_process` (lift, frame, tint) in four; the ground
movement wrapper (steer, move, guard, pace, settle) in three; lava gating in
five; fall damage twice; hit intake in six shapes; death and corpse in three;
blows to `WorldImpacts` in four; five sound routes; state dispatch by name
twice; four clip clocks; two walk machines; four library cache styles; the
same xorshift64 random roll with two different output maps
(`fragment_mob.gd:476-480` against `moosling.gd:242-246`,
`fadenfuchs.gd:251-255`, `slime_brain.gd:162-167`).

No creature has a golden record (READ: the creature tests assert ranges,
sequences and invariants; goldens exist for the world, the player and save
identity). A proof that a rebuild changed nothing needs a per-tick trace of
each kind recorded before it.

## 2. The proposal

### 2.1 `Creature`, the base entity (extends CharacterBody3D)

Everything a creature's body does the same way, once:

- **Body:** layer and mask from its category, capsule from its data, groups
  and ground-cover metas, `ActorContact` and `Footfalls` built in one place
  and at one time, entry through `ActorContact.enter`, `PlacementWatch`
  through the contact.
- **Look:** the sprite (billboard, nearest, alpha cut, pivot), the crack and
  halo materials, sun and contact shadows, the per-frame update (lift, frame,
  tint), its library taken through one accessor that owns it
  (`CreatureLibraries`).
- **World rules:** lava gating, fall damage, knockback, the blow to
  `WorldImpacts`, facing by `OctantFacing`.
- **Life:** `Stats` (below), hit intake by one `take_hit`, death, corpse and
  `defeated`, sounds by one route.
- **Data:** a `CreatureSpec` resource per kind (category, stats,
  capabilities, library root, sizes, sounds), so a new kind is data plus
  its own brain and its own clips.

### 2.2 `CreatureBrain`, the base brain (a Node child of the creature)

The decision logic, apart from the body (as the Slime is today):

- a state machine with the existing pattern (string states,
  `_enter_<s>`, `_tick_<s>`, `_end_<s>` by name);
- perception: the player's distance and haste, noise heard, the home, the
  ground probe;
- its own seeded random roll (the kind's present output map kept, see 3);
- the category's default behaviour, overridden by each kind (below).

The body runs the brain's tick at one fixed place in its own physics tick,
so the order of body and brain is one order for every kind.

### 2.3 Categories, like Minecraft's

| Category | Default behaviour | Today (INFERRED from the code, for the user to confirm) |
|---|---|---|
| Passive | never attacks; flees or keeps away when hurt or rushed | Moosling, Fadenfuchs, Glimmfalter |
| Neutral | ignores the player until hurt or provoked, then fights | Kieselmolch, Erzknacker (angered by mining its vein) |
| Hostile | seeks the player inside its range and attacks | Glutkaefer, Hohlspinne, Eisschnepfe (hunts), Slime (by element and time?) |
| Boss | scripted phases, a health bar of its own, drops | Elementals |
| Scripted figure | no brain of its own: driven by scenes (stages, events) | Ancients today |
| Companion | follows and helps the player | the tamed Moosling |

### 2.4 Capabilities (composed, not inherited)

Small parts a `CreatureSpec` switches on, each with one place in the code:
`Attackable` (takes hits, health, health bar, damage numbers),
`Interactable` (a prompt and an action: tame, pet, talk later),
`Tameable` (trust, taming, following), `Stats` (health, damage, speed,
resistances and immunities by element; today the `Entity` record and each
class's `damage_factor`), `Drops` (what it leaves), `Flier` (the
`FragmentFlight`), `Swarm`, `Thrower` (what it flings), `GroundSets` (an
Ancient's soils, `AncientGround`).

## 3. Risks and what must hold

- "Nothing a creature does may change": every kind gets a golden trace
  before its move (a fixed seed, scripted player positions, N ticks:
  position, state, clip, pose, health), and the move is done when the trace
  is equal. The random roll keeps each kind's present output map until the
  user decides to unify it (unifying changes outcomes).
- One kind at a time, each in its own commit with its trace: FragmentMob's
  six (already one base), then Moosling and Fadenfuchs, then the Slime
  (body and brain already apart), then the Elemental, the Ancients last
  (scripted, no brain).
- Tick order and timing: `configure` against `_ready`, the brain's turn
  inside the body's tick; FragmentMob's `set_state` in `_ready` before its
  subclasses' own `_ready` code (READ, `fragment_mob.gd:222`; Eisschnepfe
  and Glimmfalter build their flight later).
- Lighter at run time (INFERRED, not measured): one code path for the look
  and the contact; a later step could update every creature's look from one
  system instead of each node's `_process`. Measured first, built only if a
  reading shows it.

## 4. Codex's read o (2026-10-15, `-m gpt-6.1-sol`) and what it changes

Codex would not release the draft as it stands: it unifies paths whose
sameness is not shown. Each point checked in the code here:

- **Hits pick their route by method** (READ `world_impacts.gd:104-113,
  162-168`): a body with `take_hit` takes a hit, one without is `knocked`
  (the Moosling and the fox startle and are pushed, `moosling.gd:244-246`).
  A `take_hit` every creature inherits changes that choice. So "reacts to a
  hit", "takes damage" and "can be pushed" are three capabilities, and none
  is inherited by default.
- **Tick orders differ by kind and must stay** (READ `slime_motion.gd:567-569`,
  `slime_brain.gd:306-327`, `moosling.gd:261-270`, `elemental_actor.gd:300-308`):
  the Slime's brain is a child node that ticks before its body, the Moosling
  decides inside its body's tick, the Elemental ticks state, clip, fight,
  hands, contact. "One order for every kind" (2.2) is struck: each kind keeps
  its order; a brain is ticked where its kind decides today, never twice.
- **The look is partly simulation** (READ `fragment_mob.gd:599-616`,
  `fadenfuchs.gd:413-425`, `ancient_actor.gd:340-376`): a clip's progress
  changes states, moves, random draws and blows. A shared look must not take
  these clocks over; a headless server needs a simulation clock with the same
  event boundaries, and the look reads from it.
- **No contract for construction, activation and teardown yet** (READ
  `fragment_mob.gd:214-222`, `mob_director.gd:295-315,392-409`,
  `fragment_spawner.gd:217-228`): placement, `configure`, entering the tree
  and the wiring of signals and bars come in different orders. Moving them
  to "one place, one time" can shift first random draws, homes and signals.
- **Random draws: seed, count and order, not only the output map** (READ
  `fragment_mob.gd:483-487`, `moosling.gd:248-252`, `slime_brain.gd:144,
  162-167`; the Elemental's fight and drops read an id from
  `get_instance_id()`, `elemental_actor.gd:200-203,521-538`): a new node can
  change an Elemental's draws already. A stable identity is a step of its
  own that changes behaviour, for the user to decide.
- **A golden trace is needed, not enough**: it records inputs and world
  queries, the physics and render order, the random state, timers, speed,
  facing, the contact's state and the ordered events (hits, projectiles,
  drops, signals, sounds, world changes), over scenarios with a hit that
  interrupts, death, falls and lava, swarms and groups, phases, an Ancient's
  commands, and a world left and come back to; a trace proves its scenarios
  only.
- **A thin base and composed parts** (READ `actor_contact.gd:1-11`,
  `elemental_fight.gd:1-7`): `CharacterBody3D` as the physics adapter, a thin
  `Creature` with movement, contact, life rules and look as parts (most of
  them exist), rather than one body that holds everything. A brain that is
  ticked explicitly can be a `RefCounted`; a node is no safety in itself.
  Ancients need a command driver (stages, events), not an autonomous state
  machine. Projectiles stay actors of their own.
- **Traits, not one category** (READ `creature-architecture.md` 2.3,
  `moosling.gd:228-240`): the categories mix aggression, a boss's role,
  control and the companion's allegiance, and collision masks differ by
  actor and state. An immutable `CreatureSpec` holds separate traits; what
  changes (owner, faction, state) is the instance's; a trait never switches
  behaviour or physics by itself.
- **`Stats` is no second truth** (READ `entity.gd:29-53,136-141`,
  `elemental_actor.gd:583-599`): `Entity` holds ids, revisions and component
  markers, no health; the Elemental restores only its dead heap. Versioned
  state and restore contracts (random state, phases, hands, projectiles,
  stable ids) are missing, and the server decides AI, hits, taming and drops
  (`coop-and-servers.md`): a local trace proves no authority.
- **Start small**: the Moosling's decision state and `_think` behind a brain
  at its present call point (`moosling.gd:268`), body, states, motion, look
  and wiring left as they are, compared on the extended trace before and
  after; the shared base only after that, its parts under the ~600-line rule.
- Struck: the runtime gain of section 3 (nothing was measured).

## 5. The user's decisions (2026-10-15, AskUserQuestion)

1. The shape: the thin base with composed parts (section 4): a slim
   `Creature` (`CharacterBody3D`) and parts for movement, contact, life rules
   and look; the brain is ticked where its kind decides today; Ancients get a
   command driver.
2. Kinds are told apart by separate traits in the `CreatureSpec`:
   aggression (passive, neutral, hostile), role (boss), control (its own or
   scripted), allegiance (wild or companion). They describe and switch
   nothing by themselves; "reacts to a hit", "takes damage", "can be
   pushed", interactable and stats are parts of their own. Each kind's
   values are confirmed with its package.
3. The start: every kind in turn (no pilot): the six FragmentMobs, then the
   Moosling and the fox, the Slime, the Elemental, the Ancients last, each
   kind with its own extended trace (section 4) and its own commit.
4. Kept (binding rules, unchanged unless the user decides otherwise): each
   kind's random draws (seed, count, order) and its tick order; a stable
   identity for the Elementals' draws is a step of its own.

Still open, asked with the first package: each kind's trait values.

## 6. The look part, `CreatureLook`, and one frame format for every kind (user 2026-10-16)

The user's aim (2026-10-16): the sprite-sheet system scalable and the same for
every creature, so a new mob is added cleanly, "not something of its own for
each mob". It becomes the **look** part of section 5 (thin base, composed
parts). Its pilot, the Slime's sheets and the one texel reader, is built on
`feature/sheets-6s` (package 6s; `Documentation/handover/package-6s-sprite-sheets.md`
section 0).

### 6.1 Where the kinds stand (READ, explorer inventory 2026-10-16, HEAD 4cde31362)

- **Frame builders, four:** `FragmentMob.build_library` (the six fragment
  mobs, the Slime, the projectiles; the only one that reads sheets),
  `Moosling.build_library`, `Fadenfuchs.build_sprite_set` (splits clips into
  enter/loop by `frame_maps`), `AncientLook.build_library`/`_add_strip`,
  `fx_frames_of`, `layer_frames_of` (Ancients and Elemental pieces: strips of
  cropped `AtlasTexture`s, frame 320-384, FX canvas 640-768).
- **Frame formats, three:** a PNG a frame (fragment mobs, Moosling, fox,
  projectiles), cropped strips (Ancients, Elementals), `SheetFrame` cells
  (the Slime, sheets switched off by default).
- **Hand-over to the shaders, three timings:** on a frame change (fragment
  mobs, RockSplinter, Ancients' `_show_texture`, the Slime's `FrameReader`),
  every `_process` (Moosling, fox, GelLump), per tick from a leader
  (Elemental pieces); none for the unshaded IceShard and WebLump.
- **Shaders:** crack glow + halo (fragment mobs, Moosling, fox, Ancients,
  earth Elemental, RockSplinter crack only), palette ramp + halo (Slime,
  GelLump), fire glow + fringe (flame Elemental); texel arithmetic in the
  halo, the ramp's waves, `dr_creature_fire.gdshaderinc` and `dr_column_rows`
  (the Ancients' FX ground depth). Only the ramp and the halo read through
  `dr_frame_texel` today.
- **Shared already:** `SpriteSunShadow` on every body, `ContactShadow`
  (Ancients through `ActorFeet`), `CreatureFrameLoader` builders and
  `CreatureLibraries` ownership, `KeyRamp` swaps, `element_tint`.
- **Must be kept:** the look is partly simulation (section 4): clip progress,
  library events, `clip_weight`, `animation_finished` (Moosling, fox) and
  `height_px` per frame stay with each kind; pose-driven kinds (Slime,
  Ancients, Elementals) keep `render_pose`/`present`/`show_part`; the FX
  layer's ground-depth sorting, the fire uniforms and the fringe pass, the
  Elemental stage's walk over the pass chain.

### 6.2 The design (draft, to be read by Codex before it is built)

1. **One export format.** Every creature export ships `library.json` and its
   pages (`sheets.json`, `sheets/page_N.png`) from one packer
   (`tools/blender_pixel/creature_sheets.py`), body clips, layers, FX and
   ground sets alike. The Ancients' and Elementals' strips are repacked into
   it: a new reviewed version of approved assets, with a dated backup outside
   `game/`, the packer's pixel check and a window A/B (user 2026-10-16: one
   format for all). The single frames stay beside the pages as the source.
2. **One library builder.** One builder turns an export into its
   `SpriteFrames` of `SheetFrame`s (or of single frames where a kind has no
   pages yet, or the global switch is off): body clips, layers, FX and
   ground sets, owned through `CreatureLibraries`, loaded by
   `CreatureFrameLoader`. A kind's clip maps (the fox's enter/loop split)
   become data in its `library.json`, not code. The four builders above are
   replaced kind by kind and deleted with the kind that last needs them.
3. **One look part, `CreatureLook`.** A composed part of `Creature`
   (section 5): it builds the sprite(s) (body; FX and layers where the data
   names them), the materials from the kind's look data in its `CreatureSpec`
   (shader set: crack/halo, ramp/halo, fire/fringe; colours, ramps, glow,
   `KeyRamp`, depth mode), a `FrameReader` per sprite, the sun shadow with
   `read_frames` and its guard, the contact shadow. It never owns a clock:
   it is told which clip and pose to show (`show(clip, pose)`) or follows the
   sprite a kind plays; events and clip progress stay where each kind reads
   them today.
4. **One shader contract.** Every creature shader reads its frame through
   `dr_frame_texel.gdshaderinc` (crack glow, halo, ramp, fire glow, fringe,
   `dr_column_rows`, the twin), always on (the sampler path goes with the
   last kind). `CreatureSheets.READERS` and the packer's `SHEET_READERS` go
   too: a kind reads sheets when its look is `CreatureLook`. A source test
   (as the builders' guard in `test_creature_frame_loader.gd`) refuses
   creature code that hands a frame to a shader outside `CreatureLook`.
5. **One gate for every kind.** `test_creature_sheets.gd` over every export
   with pages (each page cell equals its frame, imports, margins against the
   widest halo and FX reach); `capture_sheet_compare.gd` for any kind
   (`--kind`), sheets against frames in one run (passes of different runs
   differ where the shaders' `TIME` moves).

### 6.3 Order and gates (user 2026-10-16)

- Kind by kind in the order of section 5: the six fragment mobs and the
  projectiles, Moosling and fox, the Slime (already on the reader), the
  Elementals, the Ancients last. The player stays outside (its own pipeline,
  `sprite_texture`), the projectiles come with their libraries.
- Each kind: (a) onto `CreatureLook` with its golden trace (section 4) and a
  window A/B against its old look in one run; (b) its pages packed, the
  pixel test, a window A/B sheets against frames; (c) its sheets switched on
  **only on the user's word for that kind**; a global switch stays as an
  emergency stop.
- The first package builds `CreatureLook`, the one builder and the shader
  contract with the six fragment mobs as its first users; the Slime moves
  onto it when its turn comes.

### 6.4 Open (for Codex's read and the first package)

- Whether one `CreatureLook` can serve the Elemental's pieces (a leader shows
  every piece per tick) without changing their order of draws and lights
  (`EffectLights`).
- The FX layer's ground depth reads columns of the strip today
  (`dr_column_rows` with the strip's texel size); on pages it must read the
  cell's columns only.
- Frame sizes above 96 (Eisschnepfe 320, Ancients 384, FX 768) give more
  pages; the GPU's page size limit (2048) stays.
- The guard of 6s (`SpriteSunShadow._guard`) stays until the source test of
  6.2.4 holds every kind.

### 6.5 Codex's read p (2026-10-16, `~/godot-build/readings/2026-10-16-look/codex_look_out.md`)

The direction holds; 6.2 is not yet a contract that keeps behaviour. Checked
by this session in the code (READ): the fire's noise counts texels of the
strip (`dr_creature_fire.gdshaderinc:62`, `texel_size` = the strip's), so a
repack moves the flicker pattern with identical RGBA; IceShard and WebLump
draw with the sprite's built-in material (`mob_projectile.gd:83`), which
cannot show a `SheetFrame`; `capture_sheet_compare.gd` quits with 0 also
when shots differ (`:104`). Codex's further points, not all re-read here:

- **Playback is simulation:** event time by `speed_scale`, clip end by
  `is_playing()`, movement weights by `visual.frame`, `animation_finished`
  with random draws (fox, Moosling). The look observes the sprite a kind
  plays; it takes over no playback, signal or speed.
- **Call sites stay:** no look tick of its own; each kind calls its look
  where it presents today (Slime in `advance`, Ancients in `_process`,
  Elemental columns and splinters in their physics ticks), keeping lift ->
  sprite -> twin -> contact shadow.
- **New nodes can shift later Elementals' draws** (`get_instance_id()` in
  the entity id): compare more than one actor.
- **`EffectLights` order:** no blanket re-registering of wishes each frame.
- **Instance looks** (`KeyRamp` after the base dress, RockSplinter's ramp
  from the ground, `KeyRamp.clear`): the look holds mutable instance values
  and resets them fully on a change; materials are never shared between
  individuals.
- **Ground sets** are swapped at `present()` only; loading, building and
  holding stay separate (`CreatureFrameLoader`, `CreatureLibraries`, the
  Ancients' separate keys); pages are packed per ownership unit.
- **The pilot's fallback gap:** a missing page fails in the loader, a cell
  that does not fit falls back to single frames loaded synchronously on the
  main thread; the choice of backend must be fixed before loading, for the
  whole job.
- **Interface:** `show(clip, pose)` is too small; the look needs (1) bind
  (library + look profile, take over a playing sprite or build channels),
  (2) `present(state)` per channel (frame, visibility, transform, instance
  style, light and glow, wanted ground set; no time, no events), (3) release
  and rebind (readers, lights, ownership). Fire cards (procedural quads)
  are a channel without frames.
- **Shaders:** the halo's `texel_size` is always 1/canvas; `dr_column_rows`
  must count canvas rows through the bounded reader (FX canvas 640/768), in
  a frame-bound scan of its own, not in the include the player and the
  procedural FX share; all three fire passes get the same frame and the same
  effect coordinates; old cropped strips need an adapter or stay on the old
  path until their repack.
- **Format additions:** named channels (body, layers, FX; ground/`own`),
  canvas, pivot and role per channel, explicit empty poses and missing
  channels, source clip and pose per played pose (the fox), ownership units
  and page dependencies, a versioned contract with content identity, and
  where needed the old effect coordinates. Events, cues and `visible_px`
  stay in `library.json`. The Ancients' single frames come from
  `build/sprites/...` at export: the repack names its exact sources.
- **Bruchsicher:** a release state per kind and verified output (off by
  default) replaces `READERS`; the whole material chain is validated before
  a `SheetFrame` is bound; a shader that cannot read needs a known loaded
  fallback, not only a warning; diagnosis once per export and generation;
  gates find new exports by themselves and fail on a picture difference;
  separate comparisons old look -> new look and frames -> pages; streaming
  cases (cold start, failure, release while loading, re-entry, several
  owners).
- **Smallest first package (Codex):** the contract (channels, style,
  material chain, load result) with small fixtures for the hard cases;
  `CreatureLook` for the body path with sheets off; the shared builder on
  the existing single frames; the six fragment kinds one by one (trace, A/B,
  commit) and the projectiles with their makers; packing and release per
  kind only after that. Fire, strips and Ancients in their later packages,
  expressible by the contract from the start.

### 6.6 The user's decisions after read p (2026-10-16, AskUserQuestion)

1. **Fire keeps its pattern exactly:** every frame carries its old effect
   coordinates (the strip texel its canvas began on), so the flicker stays
   bit-identical after the repack; no new review of the flame for this.
2. **The emergency stop acts at the next load** of a kind's library (a
   restart or streaming), not live.
3. **The first package is Codex's cut (6.5, last point):** the contract
   with fixtures; `CreatureLook` for the body path with sheets off; the
   shared builder on today's single frames; the six fragment kinds one by
   one (trace, window A/B, commit) and the projectiles with their makers;
   packing and release per kind afterwards, each on the user's word.

### 6.7 Package 1 as built (2026-10-16/17, branch `claude/compassionate-booth-b12b33`)

- **Contract** (`game/scripts/presentation/creature_look/look_contract.gd`):
  named channels (body, layer, FX; own ground or ground sets; procedural
  channels without poses), poses (a frame, an explicit empty pose, a source
  pose of another clip, the old effect coordinates), the channels' version
  (`look_schema`), one backend chosen before loading and kept for the whole
  job (a job that chose sheets keeps them whatever the switch says; the
  switch acts at the next load), the material chain check before a sheet's
  frame is bound. A library.json of today is one body channel. Not yet
  expressed: content identity, ownership units and page dependencies.
- **Look part:** `CreatureLookProfile` (a kind: shader set crack+halo, crack,
  ramp or unlit, constants, shadows, anchor), `CreatureLookStyle` (an
  individual: tint, key ramp, uniforms; applied whole, a value no longer held
  goes back to the shader's default; a key ramp only once dressed),
  `CreatureLookState` and `CreatureLook` (bind takes over the sprite a kind
  plays; present keeps lift -> sprite -> twin -> contact shadow and swaps
  ground sets there only, keeping the kind's playback; release/rebind; no
  clock, events, playback or effect lights).
- **One builder** (`CreatureLibraryBuilder`): frame for frame what
  `FragmentMob.build_library` built on single frames (test); used by
  `FragmentMob.build_library` and `CreatureFrameLoader` (the loader keeps
  the backend chosen at the request; a build that fails is FAILED, never
  adopted).
- **Shaders:** `dr_creature_crack_glow` reads through `dr_frame_texel` (the
  sampler path stays for kinds not moved); `dr_creature_unlit` is the
  sprite's built-in unshaded look reading the frame (IceShard, WebLump).
- **Moved:** the six fragment kinds and the four things flung (FragmentMob,
  MobProjectile with GelLump, RockSplinter, IceShard, WebLump), each with a
  golden trace old look vs CreatureLook identical (`--fixed-fps 60`, the old
  look run twice identical) and the window A/B of 2026-10-17: old look,
  CreatureLook and old look again identical in all 156 shots (26 groups,
  fit, game zoom and one screen pixel a texel, day and night; reading
  `~/godot-build/readings/2026-10-17-look/`). The old look, its switch and
  the two comparison tools were deleted after that (git history:
  `tests/trace_creature_look.gd`, `tests/capture_creature_look.gd` at
  eae5b8495, for the next kinds' comparisons).
- **Found:** the old look handed a frame to its shaders in the owner's
  `_process`, one render frame after the sprite's own clock moved on (the
  sprite is the owner's child; INFERRED from the trace's counts);
  CreatureLook hands it on the sprite's signal.
- **Gates:** `capture_sheet_compare.gd` exits 1 on a difference;
  `test_creature_sheets.gd` finds exports with a sheets table by itself.
- **Codex** read q and its recheck (2026-10-17) found failed builds adopted,
  ground swaps outside present, a style not reset whole, the sheet job tied
  to the live switch, unchecked durations and effect coordinates left
  behind; all fixed with tests. Its P1, later objects' instance ids moved by
  the look's own objects, led to the user's decision below.

### 6.8 The user's decisions of 2026-10-17 (AskUserQuestion)

1. **Seeds no other object can move, at once:** a slag puddle's picture seed
   is its place in whole centimetres (this package); the Elemental's entity
   id, and with it its fight and drop draws, comes from its spawn id or its
   element and spawn point in whole centimetres (spawn-sites session,
   `feature/a48-cave-spawn-sites`). This changes those draws once.
2. **The thin `Creature` base next, then the kinds:** the next package builds
   the base with its parts (look, contact, life rules; the brain ticked where
   each kind decides today) and makes `FragmentMob` its first child with its
   golden trace; Moosling, fox, Slime, Elemental and Ancients follow, each
   onto base and look in one step.
3. **Data-driven projectiles in that base package:** one projectile class,
   each kind of thing flung a `ProjectileSpec` in data (export, look
   profile, flight, particles, sound, colouring rule: the thrower's
   element, the ground at the start, fixed; status on a hit); a creature's
   attack names a spec id, and throwing goes one shared way instead of the
   spawners' handlers. Golden trace before/after; the throws' random draws
   stay.

## 7. Package 2: the thin `Creature` base and data-driven projectiles (draft, 2026-10-17)

The user's decisions 6.8.2 and 6.8.3. Draft to be read by Codex before it is
built; open points go to the user.

### 7.1 Where it stands (READ)

- Six bodies extend `CharacterBody3D` side by side: `FragmentMob` (six kinds
  inherit it), `Moosling`, `Fadenfuchs`, `SlimeMotion`, `ElementalActor`,
  `AncientActor`; each holds its own entity, contact, look, state and life
  rules. Shared parts exist: `ActorContact`, `Footfalls`, `WorldImpacts`,
  `CreatureLook`, `CreatureLibraries`.
- Things flung: `MobProjectile` and a subclass per kind (`GelLump`,
  `IceShard`, `WebLump`, `RockSplinter`; `ElementBolt` of the spells branch),
  the subclasses only setting values plus three rules: the thrower's element
  tint (GelLump), the ground's colour at the start (RockSplinter), a status on
  a hit (WebLump `caught`). Throwing is a signal per kind (`shards_flung`,
  `splinters_flung`, `lump_thrown`, the Slime's `spat`) caught by a handler
  per kind in `FragmentSpawner` / `MobDirector`, each finding the ground below
  its target (`terrain_ray`) and making and launching its projectile.
- The Glutkaefer's `spat` makes a `SlagPuddle` on the ground at once (no
  flight): a ground effect, not a thing flung.

### 7.2 The design

1. **`Creature` (`extends CharacterBody3D`), thin:** the members every kind
   has and the parts it is made of: `spec: CreatureSpec` (immutable traits),
   `entity`, `contact: ActorContact`, `look: CreatureLook`, `facing`, `home`,
   `altitude`. It owns no tick, no state machine, no `take_hit` (hit route by
   method stays a capability: reacts to a hit, takes damage, can be pushed),
   no random draws. Kinds keep their tick order and their construction order
   (`configure` -> placed -> `add_child` -> `_ready`); the base's helpers are
   called where the kind does that work today.
2. **`CreatureSpec` (immutable Resource or RefCounted from data):** the kind's
   separate traits (aggression passive/neutral/hostile, role, control own/
   scripted, allegiance wild/companion), its look profile and the projectile
   spec ids its attacks name. Traits describe and switch nothing by
   themselves (section 5).
3. **`FragmentMob extends Creature`:** first child; everything that is the
   fragment mobs' own (state machine, clips and events, stride, blows, hit
   and life rules) stays in it. Golden trace before/after per kind (the
   comparison tool from eae5b8495 brought back for the base: old body vs new
   body is a refactor without a runtime switch, so the trace compares the
   recorded run of the commit before with the one after).
4. **`ProjectileSpec` (data, `game/data/projectiles/<id>.json`):** export root,
   pixel size, look profile (shading, depth radius), flight (speed, arc, hit
   reach and height), break (weight, reach, particle preset and colours,
   scale, strength, sound), element, colouring rule (`fixed`,
   `thrower_element`, `ground_at_start`), forms (RockSplinter's three clips by
   index), the default damage and status on a hit (overridable by the
   throw). One `MobProjectile` class reads it; the four mob subclasses go.
5. **One throw path:** a creature (and the Slime until it moves) asks to
   throw: `Creature.fling(spec_id, from, targets, amount, effects)` emits one
   signal `flung(thrower, spec_id, from, targets, amount, effects)`; one
   handler (`Flinging`, used by `FragmentSpawner` and `MobDirector`) finds
   each target's ground and makes and launches the projectile from its spec,
   in the order the handlers do today (create, add, launch, per target). The
   mob still never touches the world itself.
6. **Kept:** each kind's random draws (seed, count, order) and tick order;
   the throws' targets as each mind computes them today; the projectiles'
   flight and hits (the trace's projectile lines).

### 7.3 The user's answers and Codex's read s (2026-10-17)

User (AskUserQuestion): the six fragment kinds' traits as proposed
(hostile: Glutkaefer, Eisschnepfe, Hohlspinne; neutral: Kiesel-Molch,
Erzknacker; passive: Glimmfalter; no role, own control, wild); the
`ElementBolt` becomes a spec in this package too; the Slime's spit goes the
shared throw path now; specs are JSON in `game/data/projectiles/`.

Codex's read s (`~/godot-build/readings/2026-10-17-look/codex_s_out.md`),
checked here; what changes in 7.2:

- **The base holds less** (READ: the Slime keeps entity and contact in its
  brain, an Ancient has no entity, health or home, Elemental and Ancient wear
  `AncientLook`, only fragment mobs have `altitude`): `Creature` holds the
  body, `facing`, `spec` and optional part accessors (look, contact, entity
  where a kind has them); life rules, home, flight, brain or command driver,
  the concrete look and hit rules stay composed per kind. Nothing is built
  eagerly: the kind calls the base's helpers where it does that work today
  (the fragment mobs: look -> shape -> contact -> Footfalls -> fall damage ->
  stride -> first state; the Hohlspinne's thread before).
- **Throwing keeps each kind's moment and order:** the mind keeps where it
  samples its target and rolls its draws (the Eisschnepfe's availability
  gate before its roll, the Erzknacker's eleven draws before the handler's
  gate); the one throw signal carries the resolved launch: spec id, from,
  targets, amount, status, blow name, size, element or tint, form index.
  The handler keeps each spec's ground query (from the target's height plus
  headroom, or from the top; the miss fallback), per target ray -> make ->
  add -> launch, the projectiles' parents (spawner, director) and their
  clean-up paths (a world left, a director cleared).
- **The ElementBolt is no value case** (READ: a level flight along its
  heading, a solid ray, a swept creature hit, a range; pooled by
  `RiftToolMagic`, retired not freed): the spec names a flight model
  (`arc_to_target`, `level_sweep`), the hit side, the solid mask, range and
  push; acquiring and retiring stay its caster's (the pool, `SpellAuthority`,
  library ownership), only the launch is shared. Done with the spells
  session, which owns those files.
- **Spec fields made exact:** trail interval, the full look profile, the
  colouring recipe (the Slime's ramp and drop shades; the ground key ramp with
  its face tone and light step; fixed), the damage element rule apart from
  the colour (IceShard, WebLump and RockSplinter deal none of the thrower's
  element today), `webbed` with its duration and magnitude, and what a throw
  may override.
- **Proof without a switch:** a harness fixed on the baseline commit first,
  through the real spawn, throw and clean-up paths (FragmentSpawner and
  MobDirector handlers on a stub world), recording ordered queries, draws,
  signals and results; fresh processes A/A and B/B before A/B, physics 60,
  `--fixed-fps 60`, loads synchronous, the first difference reported hard.
- **Not normalised away:** the Elemental's id still comes from
  `get_instance_id()` on this branch; its stable id is the spawn-sites
  session's (6.8.1) and is merged before any comparison that holds an
  Elemental.
- **Correction to section 4:** the Slime's brain is a child of its motion
  without another priority, so the motion ticks first, then the brain (READ
  `mob_director.gd:462`, the engine sorts parents first); kept as it is.
- **Multiplayer:** specs and states by versioned id, nodes and callables bound
  locally only, unknown data refused.

### 7.4 Package 2 as built (2026-10-17/18, branch `claude/compassionate-booth-b12b33`)

- **`Creature`** (`game/scripts/entities/creature/creature.gd`, extends
  `CharacterBody3D`): body, `facing`, the kind's `spec` and the parts'
  accessors (`creature_look`, `contact`, `entity`); no tick, state machine,
  `take_hit` or random draws. `fling(launch)` hands a resolved
  `ProjectileLaunch` on (`flung`), refused when the kind does not name the
  spec or has no known kind. `FragmentMob` is its first child; a kind
  missing from `kinds.json` fails closed.
- **`CreatureSpec`** (`game/data/creatures/kinds.json`): the six fragment
  kinds' traits as the user confirmed (7.3) and the projectiles each throws.
- **`ProjectileSpec`** (`game/data/projectiles/<id>.json`: `ice_shard`,
  `rock_splinter`, `web_lump`, `gel_lump`, `element_bolt`): export (one per
  element with `{element}` in its root), look, flight model (`arc_to_target`
  or `level_sweep`), hit side (`player`, `creatures`), ground query (none
  for a level flight), pooled, light, trail (one particle or one per element
  with a `fallback`; colours listed or `element_style`), break, colouring
  rule, damage element, status on a hit. Broken data is refused whole: an
  unknown model, side, particle preset or colouring, a level flight that
  hits the player or asks the ground, a non-bool `pooled`, light values not
  positive. One `MobProjectile` class flies every spec; IceShard,
  RockSplinter, WebLump, GelLump and ElementBolt are gone.
- **One throw path** (`Flinging.throw`): per target the spec's ground query,
  made, added under the spawner or director, launched, in the old handlers'
  order; a spec without its export throws nothing and asks no ground. Each
  mind keeps where it samples its target and rolls its draws.
- **The spell's bolt** (`MobProjectile.fly` / `_sweep` / `_glow` /
  `_retire`, signal `retired`): `BoltSpell.launch_for` builds the shot from
  the spell (speed, range, reach, height, damage, riders, push);
  `BoltSpell` keeps its pool (`RiftToolMagic.bolts: Array[MobProjectile]`),
  acquiring, library ownership and retiring stay the caster's; a pooled bolt
  hides, stops and darkens instead of being freed.
- **Proof:** `tests/trace_creatures.gd` (`--record` / `--compare`,
  `--fixed-fps 60`) identical before and after: the fragment kinds, swarm,
  Slime, the provoked salvo and spit (baseline 416478fe6), and the bolt
  scenario against a recording made on the old `ElementBolt`; before a
  bolt's first shot the trace logs only the pool's state (a resting bolt
  held the old class's defaults, now its spec's; both are overwritten when
  it flies). Readings: `~/godot-build/readings/2026-10-17-look/`.
- **Codex** reads s (design), t (package) and u/v (the bolt move) fixed: a
  Slime without its spit spec does not try, a creature of no known kind does
  not throw, a form its export lacks fails closed, the spec checks above.
- **Next:** the other kinds onto the base and the look part, one at a time
  with trace and A/B (Moosling, Fadenfuchs, Slime, Elemental, Ancients).

## 8. Package 3: the Moosling and the Fadenfuchs onto base and look (draft, 2026-10-18)

The user's word (2026-10-18, relayed by the 6s session): the chain goes on
until every kind is through `CreatureLook` and the base, then into `main`.
Traits (AskUserQuestion, 2026-10-18): both kinds passive, no role, own
control; allegiance `wild` for the kind, a tamed Moosling's companionship
stays on its entity (faction `player_companion`, saved as today).

### 8.1 Where they stand (READ)

- `Moosling` (475 lines) and `Fadenfuchs` (594) extend `CharacterBody3D`,
  each with its own `entity`, `contact`, `facing`, `visual`, crack + halo
  materials, `SpriteSunShadow.attach`, `ContactShadow`, and a per-`_process`
  hand-over of `get_frame_texture(animation, frame)` and the element tint to
  both passes.
- Libraries: the Moosling's own `build_library` (static `_library` /
  `_frames`, one root); the fox's `build_sprite_set` per root (adult,
  juvenile) splitting a clip with `phases.enter` and `phases.loop` (in its
  library.json) into `<clip>_enter` / `<clip>_loop` animations and a
  `frame_maps` part -> [clip, source indices] the feet, heights and air
  frames read. Both registered as `CreatureFrameLoader` builders by
  `MobDirector`.
- Simulation reads the look: `walker.pose` sets `visual.frame`, rest clips
  play at their own pace, `animation_finished` ends the tame jump, the fox's
  pounce and rest phases, `height_px` lifts the sprite, `feet_m` per source
  frame places the feet.

### 8.2 The design (after Codex's read w, 2026-10-18)

Codex's read w (`~/godot-build/readings/2026-10-17-look/codex_w_out.md`)
corrected the draft; what holds is folded in here.

1. **Both extend `Creature`** with specs `moosling` and `fadenfuchs` in
   `kinds.json` (the user's traits, no throws). `entity`, `contact`,
   `facing` move up to the base as with `FragmentMob`; `take_hit`,
   `EnduringVitals`, taming, the minds, the gaits and every random draw and
   tick stay in the kind, in their order (the Moosling is configured after
   it enters the tree, the fox before: kept). A tamed companion's save
   (`{spawn_id, element}`, faction, revision) and its library ownership
   under `COMPANION_ROLE` stay as they are.
2. **Libraries through the one builder.** `CreatureLibraryBuilder` learns
   the enter/loop split from data the exports already hold: a clip with
   `phases.<clip>.enter` and `.loop` becomes the parts `<clip>_enter`
   (one-shot) and `<clip>_loop` (looping), each with its source frames and
   their own durations from `timing_ms`; the load result carries
   `frame_maps` (part -> [clip, source indices]; every other clip maps to
   itself). Empty or out-of-range indices refuse the library. No export
   changes. The Moosling's `build_library`, the fox's `build_sprite_set` and
   `SpriteSet` go with their users (the director's builder entries, the
   loader test, which gains full parity checks for the Moosling, the adult
   and the juvenile fox). A migrated root's result passes
   `LookContract.loaded` before it is adopted; a failed one is FAILED and
   neither a wild spawn nor a companion restore builds in its place.
3. **Look through `CreatureLook`**, each kind's values as today:
   the Moosling the crack shader's own colour and strength and halo radius
   2; the fox `THREAD_COLOUR` on both passes, the shader's strength, halo
   radius 1; the halo's texel size from the frame size (1/112, 1/128); depth
   radius `BODY_RADIUS` (fox: `body_radius`, the juvenile's
   `variant_scale` applied only where it is today); `data.pixel_size` as
   is; the contact shadow at today's size. The element tint is read where
   `_process` reads it today and handed to the style only when it changed.
   `present` is called where `_process` presents (lift -> sprite -> twin ->
   contact shadow).
4. **The frame hand-over** moves to the sprite's frame change (FrameReader),
   as package 1 did for the fragment kinds: today a clip the sprite plays by
   itself is handed one render frame late (the owner's `_process` runs
   before its child sprite advances). Package 1's window A/B showed no
   difference on stills; the trace does not log the bound texture (it would
   show exactly this lag), the window A/B proves the picture.
5. **Proof, built first on the old code:** the golden trace gains the
   Moosling (calm approach, trust, taming, following; a hectic player and
   two blows) and the fox, adult and juvenile (rests with their enter, loop
   and backwards exit, a pounce, a hectic player, a step down with its air
   and landing frames), spawned as the director spawns them, with a player
   stub that can sprint and a ground with a step. Per tick: the mind
   (state, timer, trust, rest phase, pounce, rng), the walker (clip, pose),
   the part and its source frame, air and landing, lift, feet, the sprite
   (animation, frame, progress, playing speed incl. backwards) and the
   passes' values (crack colour, tint, depth and halo radius, texel size).
   A/A on the commit before, identical after each kind moved.
6. **Order:** trace (A/A) -> builder with the split and its tests ->
   Moosling -> fox (adult, juvenile) -> window A/B old vs new in one run
   (a temporary switch, removed once it passed, as in 6.7) -> old builders
   deleted.
7. **Not in this package:** sheets (6.3 b/c, the user's word per kind), the
   fox's taming.

### 8.3 As built (2026-10-18, branch `claude/compassionate-booth-b12b33`)

- **Trace first** (aa310b0c4, 33b1d5dd5): `tests/trace_creatures.gd` gained
  the Moosling (calm approach, trust, taming, following; a sprinting player
  and two blows) and the fox (adult rests, pounces and wanders; a provoked
  flight over a step down; the juvenile's sleep with its backwards exit; a
  hop up a rise), spawned as `MobDirector` spawns them, with a player stub
  that can sprint. A beast's passes are logged by their effective values (an
  unset one by its shader's own default; the body pass's texel size only
  where a column scan reads it). Recorded A/A on the old kinds, identical
  (`~/godot-build/readings/2026-10-17-look/baseline_pkg3.txt`, 37409 lines).
- **Builder** (33b1d5dd5): `LookContract.parts_of` / `part_errors` /
  `frame_maps`: a clip split by its library.json phases (only the fox's sit
  and sleep today) builds as `<clip>_enter` (once) and `<clip>_loop`
  (looping) with their own frames' durations; a split naming no frames of
  its clip is refused; the load result carries `frame_maps`. Every other
  export builds as before; on the sheets backend a part is no sheet clip
  and fails closed (the fox has no sheets yet). Proven pixel for pixel
  against both old builders before they went.
- **Moosling** (8cab6e50b) and **fox** (23f2c5770) extend `Creature` (kinds
  `moosling`, `fadenfuchs` in kinds.json) and wear `CreatureLook`:
  Moosling crack shader defaults and halo radius 2; fox `THREAD_COLOUR`,
  halo radius 1, its scaled body radius and contact shadow; presented where
  `_process` presented; the frame handed on the sprite's own signal. Their
  libraries live in the shared store (`FragmentMob._library`, as the
  Slime's and the projectiles'); the director's own builder entries,
  `Moosling.build_library` and `Fadenfuchs.SpriteSet` / `build_sprite_set`
  are gone, so a failed build is FAILED before adoption and an unloaded
  library leaves an inert body. Trace identical (the Moosling apart from the
  raw `halo_radius` it never set: the shader default 2.0 in both).
- **Window A/B** (`tests/capture_beast_look.gd`): the old look rebuilt from
  f6eacacf4's code (its builders' frames, sprite values, materials, sun
  twin without the frame reader, contact shadow) against CreatureLook, old
  again, in one run with the clocks stopped: PASS on 2026-10-18, all 72
  shots identical in all three passes (the Moosling, the adult and the
  juvenile fox, four parts each in two poses, facings and elements; fit,
  game zoom and one screen pixel a texel; day and night; log
  `~/godot-build/readings/2026-10-17-look/capture_beast_look.log`).
- **Codex** reads w (design) and x (diff): crack colour and halo radius per
  kind, the loader's check for these roots, the A/B's independence from the
  migrated values and a kind without shots failing the gate, the guard
  lists' dead builder names; all fixed.
- **Follow-up:** the shared library store lives in `FragmentMob`; it belongs
  on `Creature` once the next kinds need it.

## 9. Package 4: the Slime onto base and look (draft, 2026-10-18)

The user's answers (AskUserQuestion, 2026-10-18): the kind's traits as
today (hostile, no role, own control, wild, throws `gel_lump`); body and
brain stay split, but cleanly part of the creature system; the shared
library store moves onto `Creature` in this package. (A suspected wrong
halo texel size was asked too; the trace showed the frame reader sets it
from the frame, 1/96: nothing to fix.)

### 9.1 Where it stands (READ)

- `SlimeMotion` (569 lines, extends `CharacterBody3D`): body, sprite and
  motion (hops by `GaitWalker`, its own clips on its own time: lunges, spit,
  idle variants, hurt, duck, sleep, death and the fall of one killed in the
  air), its own `facing`, a palette ramp material (`eye_material`) with a
  `FrameReader`, `SpriteSunShadow`, `ContactShadow`, size classes
  (`set_body_scale`: pixel size, capsule, depth radius, contact shadow,
  cover metas), `render_pose` from the physics tick (animation and pose
  set, the sprite paused, lift, twin, contact shadow, `element_tint` and
  `flash` on the body pass every call).
- `SlimeBrain` (424 lines, a `Node` child of the body, configured by
  `MobDirector._spawn_slime` / `CaveResidents` after the body entered the
  tree): the mind, `entity`, `contact` (ActorContact), size class, the
  group, habitat and clock, every random draw (one xorshift `rng_state`).
  The body's `_physics_process` runs before the brain's (tree order).
- `SlimeForm` per element: its own export folder (`v4_<form>`) or the plain
  frames, the glow band on the body pass (`glow_lo/hi`, colour, ember,
  flow), a halo pass of `dr_creature_crack_halo` (`halo_source` band or
  silhouette, radius, strength, `band_lo/hi`, `element_tint` = the form's
  glow colour, not the element tint; `texel_size` handed by the frame
  reader from the frame's size), a real `OmniLight3D` near the camera.
- The body is dressed twice: in `_ready` as the plain Slime, again when the
  brain sets its element. Every export of the Slime shares the palette
  ramp, frame size 96, pivot [48, 72] and pixel size, so the second dress
  overwrites everything the first set.
- The sprite stands `centered` with `offset (0, 24)`: the same rectangle as
  the pivot [48, 72] with `centered = false`.

### 9.2 The design

1. **Library store onto `Creature`** (first, own commit): `_libraries`,
   `library_of(root)` (was `FragmentMob._library`), `library_exists`,
   `adopt_library`, `build_library` and `_drop` move to `Creature`; every
   caller (kinds, `SlimeForm`, `MobProjectile`, `SpellSprites`, loader,
   spawner, projectile specs, tests) reads there. A pure move: trace
   identical.
2. **`SlimeMotion extends Creature`**, spec `slime` in `kinds.json`.
   `facing`, `entity` and `contact` are the base's: the brain's `configure`
   puts the record and the `ActorContact` it makes on its body, and reads
   them through its body (`entity` / `contact` on the brain become
   read-only accessors, so the director, the bars and the tests are
   unchanged). The brain stays a composed part: a `Node` child wired by
   `configure`, ticking after the body; its draws, their order and the
   body's tick are untouched. A body whose spec is missing or whose
   library cannot be shown is inert (its and its brain's processing off;
   the director only spawns after the library is loaded, so this is the
   fail-closed path only).
3. **Look through `CreatureLook`, one profile per form** (built and cached
   made by `SlimeForm` at each dress, never changed after binding):
   shading `RAMP`, the body
   setup = the export's palette ramp (`SlimeMotion.set_ramp`) plus the
   form's glow band (or none: `NO_GLOW`); a halo pass where the form has
   one. `CreatureLookProfile` gains `halo_setup` ((material, data) -> void,
   unset: no such pass): a second pass of the halo shader set up by the
   form (source, radius, strength, band, its glow colour; `texel_size`
   from the reader as today), chained and handed the frame by the look's
   reader like the crack halo.
4. **Individual values on the body pass only.** `CreatureLookStyle` gains
   `body_uniforms` (set on pass 0 alone, cleared like `uniforms` when no
   longer held): the Slime's `element_tint` (the form's halo keeps its own
   colour) and `flash` (restyled only when it changed; today it is set
   every tick to the same value). `depth_radius` follows the size class on
   every pass through `uniforms` (today `_apply_body` and `SlimeForm.fit`
   set it on both).
5. **The second dress** keeps the sprite, its shadows and its reader:
   `CreatureLook.rebind(library, profile)` with a profile builds the new
   pass chain (the old passes leave the reader), applies the style and
   shows the library; without a profile it stays as today. The form's
   light stays the form's (the look registers no lights).
6. **Presenting stays where it is** (`render_pose`, called from the physics
   tick, `begin` and the dress): the kind sets animation and pose and
   pauses the sprite, then `present` with lift = the hop's height + the
   contact's lift; the pivot from the export (`creature_look.pivot`)
   reproduces the old rectangle. The death fall keeps setting only the
   sprite's height (the twin follows by its own `_process`, the contact
   shadow does not today; noted below, not changed). `ContactShadow.follow`
   treats a negative lift as 0, so `present`'s clamp changes nothing.
7. **Proof, built first on the old code:** the trace's Slime line gains its
   sprite (animation, pose, lift, pixel size, offset), the passes'
   effective values (ramp, glow band, tint, flash, depth radius, halo
   source, radius, strength, band, texel size), the contact shadow, the
   form's light and body radius, and new scenarios: a magma Slime in a
   fight (lunges, a blow's flash, its embers), a puddle Slime ducking, a
   leaf Slime lying down at night and woken, a sun Slime (silhouette halo,
   light), a small and a large one, one killed in the air. A/A on the
   commit before, identical after each step.
8. **Window A/B** (`tests/capture_slime_look.gd`, after
   `capture_beast_look.gd`): the old look rebuilt from the code before the
   move against `CreatureLook` and old again in one run, clocks stopped,
   every form in two poses, facings, size classes, a flash, day and night;
   on the user's word with the lock `measuring`.
9. **Order:** trace (A/A) -> store onto `Creature` -> profile, style and
   rebind extensions with their tests -> the Slime moved -> window A/B.
10. **Noted, not changed here** (the user decides): the contact shadow of
    a Slime killed in the air keeps the size it had where it died until it
    lands; a lunge's event is emitted twice when a tick's float sum ends
    less than `TIME_EPS` short of it (`_advance_own`: the next tick's first
    step lands exactly on it again), so a flame Slime leaves two ember
    puddles per landing and `impact` / `active_start` fire twice (seen in
    the trace on the old code). The double marker is fixed in package 5
    (9.4, user 2026-10-18); the shadow stays as it is.

### 9.3 Codex's read y and what it changes (2026-10-18, `~/godot-build/readings/2026-10-18-slime/codex_y_out.md`)

The core holds (thin base without `take_hit`, `ActorContact.of` by meta,
the bars handed the record, body before brain, the draws, the spit's
release-time aim). Folded in:

1. **Fail closed at configure:** `SlimeBrain.configure` returns false when
   its body could not be dressed (no spec, no showable library) before it
   makes a contact, plays the spawn or is registered; `MobDirector` and
   `CaveResidents` then free the body and spawn nothing.
2. **The library store** keeps one dictionary on `Creature` and registers
   `Callable(Creature, "_drop")` from both insertion paths (built on use,
   adopted); the inherited unqualified `_library` calls (`FragmentMob`,
   `Glutkaefer`, `Erzknacker`) move too; workers stay on the pure builder,
   adoption on the main thread; the loader tests move with it.
3. **Sprite flags:** `CreatureLookProfile.alpha_cut` (default discard, as
   every kind so far); the Slime's profile keeps it disabled as today.
   `centered` + offset becomes the pivot: the same rectangle, logged as
   `get_item_rect()`.
4. **`body_uniforms`** keep their own record of what they set (pass 0
   only); the Slime leaves `style.tint` and the present's tint unset, so
   the halo keeps its form colour.
5. **`rebind` with a profile** builds and checks the new chain (the sheets
   check as in `bind`) before it is shown, takes the old passes out of the
   reader, adds every new one (handed the current frame at once), applies
   the style; a failure leaves the old look and is reported.
6. **Accessors kept** for the consumers: `eye_material`, `sun_shadow`,
   `contact_shadow` (`GroundCoverField` reads it), `form.halo_material`,
   refreshed after each rebind; `facing` inherited, not redeclared.
7. **No cached profiles:** `SlimeForm` makes its profile at each dress from
   its row; light, its timer and the materials stay individual.
8. **Trace:** shader identity per pass, alpha cut, the twin's visibility,
   the contact shadow's material (fade), the light's attenuation and
   shadow flag, contact hits wired as the director wires them; each case
   checks that what it is for happened (a duck, a sleep and its waking, a
   death in the air, a lit light, a lit death) or the run fails. The
   reader check compares a sheet frame's page (sheets stay off for the
   Slime).
9. **Window A/B:** the old look rebuilt independently from the code before
   the move (flags, reader, twin, contact shadow, light), old/new/old,
   every form, a missing case fails.

### 9.4 As built (2026-10-18, branch `claude/compassionate-booth-b12b33`)

- **Trace first** (39a0a044f): a Slime's line logs its mind, body and look
  (every pass by shader with its effective values and whether it reads the
  frame shown, alpha cut, the drawn rectangle, the twin, the contact shadow
  and its fade, the form's light); seven new cases (magma fight and
  embers, puddle ducking, leaf asleep and woken, sun and large star with
  their light, small moon, earth killed in the air), each failing the run
  unless what it is for happened. Recorded A/A on the old code, identical
  (`~/godot-build/readings/2026-10-18-slime/baseline_pkg4.txt`, 52384
  lines).
- **Store** (bba9d163b): `Creature._libraries`, `library_of`,
  `library_exists`, `build_library`, `adopt_library`, `_drop`; every caller
  moved, `FragmentMob` holds none (590 lines). Trace identical.
- **The Slime** (83a67f002, 13e606ec3): as 9.2/9.3. Beyond the draft: the
  spit goes the one throw way (`SlimeBrain._spit` builds the launch, the
  body flings it, `MobDirector._on_slime_flung` throws it; `kinds.json`
  names `gel_lump`, so an unnamed throw is refused). Codex's read z
  (`codex_z_out.md`): an inert Slime keeps its sprite as a hidden child; a
  body uniform no longer held falls back to what every pass holds; an
  unlit body's ring takes the depth radius. Trace identical; tests: slime
  gaits 173, look contract 125, sheets 109, habitat 31, projectile spec
  56, cave spawn sites 4619, loader 103.
- **Window A/B** (`tests/capture_slime_look.gd`): the old look rebuilt from
  39a0a044f's code (old recipe frames from each form's folder, centred
  sprite with its offset and no alpha cut, ramp and halo materials of its
  own, the twin reading the frames, the contact shadow at its size class)
  against CreatureLook, old again, clocks stopped: PASS on 2026-10-18, all
  48 shots identical in all three passes (the eight forms, two Slimes each
  in two clips, poses, facings and size classes, one flashing, lights lit;
  fit, game zoom and one screen pixel a texel; day and night; log
  `~/godot-build/readings/2026-10-18-slime/capture_slime_look.log`).
- **Package 5, the double lunge marker** (9.2.10, its own fix on the user's
  word of 2026-10-18): every event of the Slime's library sits on a pose's
  end, and at 60 Hz a tick's float sum can end 1e-13 short of it; the old
  `is_equal_approx` test fired the event there, and the next tick's step
  onto the pose's end fired it again (the stepping takes a pose's end
  unfiltered). `SlimeMotion._advance_own` now fires an event in the one
  step that crosses `moment - TIME_EPS`, the boundaries' own epsilon, so
  each event fires once a play, on the same tick as its first emission
  before. Codex's read (`codex_marker_out.md`): holds (once a play, the
  60 Hz ticks 24/36/42/48/66 and 30/60 kept, no consumer wants the
  duplicate); folded in: an event at a play's start (0 to `TIME_EPS`,
  none of the exports has one) fires with its first step instead of never,
  and the test checks the tick. Regression test `test_slime_gaits.gd`
  `_events_once` (the lunges and the spit at the trace's 60 Hz, on the
  tick that reaches each event, and with steps ending 1e-9 ms and 1e-4 ms
  short of each event; a copy with events at a lunge's start; on the old
  code 21 of its checks fail, among them a doubled `release`, the
  spit thrown twice): 199 checks.
  Trace on purpose changed and explained line by line against
  `baseline_pkg4.txt` (`pkg5_diff.txt`): 87 duplicate markers gone (29
  lunges, `active_start`, `impact`, `active_end` each), the second ember
  puddle of the 5 magma landings gone (its ground query and 455 `embers`
  lines without it), nothing else; A/A identical, and identical again on
  the code after Codex's read. New baseline
  `~/godot-build/readings/2026-10-18-slime/baseline_pkg5.txt` (52292 lines).
- **Next:** the Elementals (pieces led per tick by a leader), then the
  Ancients.

## 10. Package 6: the Elementals onto base and look (draft, 2026-10-20)

The user's order (2026-10-18): the Elementals next, then the Ancients; the
branch goes into `main` only when every kind is through. Behaviour and
picture stay identical; what changes them is asked and built on its own.

### 10.1 Where they stand (READ, branch at 4d5a6b612)

- **`ElementalActor`** (647 lines, extends `CharacterBody3D`): body, its
  own `entity`, `contact`, `facing`; a stepped clock on the physics tick
  (`_step_clip` at the 100 ms beat), the states (`_enter_`/`_tick_`/`_end_`),
  `take_hit` / `take_steady` / `fist_hit`, `strike` through `WorldImpacts`,
  sounds, drops, `as_data` / `restore`. Its draws: `ElementalFight.random`
  seeded by `hash(entity_id)` (the spawn id or element and place in whole
  centimetres, 6.8.1), the blow's side, the drops by the same seed. Its
  physics tick runs the state, the clip, the fight, the hands, the contact;
  its `_process` lifts and presents the look and the hands.
- **Look: `AncientLook`** (the node "Look", shared with the Ancients): a
  body and an FX sprite on the **cropped strips** of a layered export
  (library.json schema 3, `layout` `layered_strips`, `crop_margin` 3): each
  pose an `AtlasTexture` of its strip's cell whose margin restores the
  canvas (body 384, FX 768 with `fx.offset`); the glow chain crack + halo
  (earth) or fire + halo + fringe (flame, `runtime.fire_heats`); the FX
  layer's ground depth (`ground_depth`, `depth_bias`, `column_scan`); the
  chest light; the sun twin on the body (no frame reader). Each present
  hands every pass the cell (`frame_texture`, the sampler path) and the
  **strip's** texel size; crack glow and halo strength follow the glow per
  present. One ground set (`stone`) for both elements.
- **Library:** in `AncientLook`'s own store (body, the default ground set,
  the layers `hand_l`, `hand_r`), loaded ahead by `AncientLook.announce`
  (`ElementalActor.when_loaded`), owned under the role `figure`.
- **Pieces:** `ElementalPiece extends AncientLook` (top level, its own
  light through `EffectLights`): the hands (a layer and its FX, led by the
  actor's `_process` through `ElementalHands.present`: over the body the
  body clip's layer, free its own clips), the earth's columns and both
  elements' splinters (FX only, led by their own physics ticks). Embers,
  puddles and the ground fire are shader fire (`ElementalFireCard`:
  procedural quads, no frames; spells v1 holds that file).
- **The strips and the one texel reader:** `FrameReader` /
  `SpriteAnimationSystem.read_frame` take a frame drawn on its whole canvas
  (a texture of its own or a `SheetFrame`). A cropped `AtlasTexture` draws a
  quad of its region only and its UV are the strip's, so read through
  `dr_frame_texel` it fetches wrong texels; the fire's flicker counts the
  strip's texels (6.5). The halo's ring is clipped to the cell's quad today
  (the crop margin, 3, is wider than its radius, 1).
- **Who reads it:** `CaveResidents` (spawns the warden through `spawn`,
  loads through `when_loaded`), `ElementalStage` (F9 walks the passes by
  `AncientLook.FIRE_SHADER`), `MobBars` (a boss bar), spells
  (`AncientLook.FIRE_SHADER` / `FIRE_FRINGE_SHADER` for the flame impact),
  tests (`test_elemental`, `test_elemental_flame`,
  `test_creature_frame_loader`, `test_cave_spawn_sites`,
  `measure_figure_library`, `capture_elemental_stage`).

### 10.2 The design

1. **`ElementalActor extends Creature`**, spec `elemental` in
   `kinds.json` (one kind for every element, as the Slime; traits asked).
   `entity`, `contact`, `facing` are the base's. `take_hit`,
   `take_steady`, `fist_hit`, the clock, the states, the fight and its arts,
   the hands' simulation, every random draw and the tick order stay as they
   are. A body whose spec is missing or whose library cannot be shown is
   inert, as one without layers is today.
2. **The library through the one builder.** `LookContract.channels_of`
   reads a `layered_strips` export as channels: `body` (frame_size, pivot),
   `fx` (fx.canvas_size, pivot + fx.offset, the strips of its default
   ground set, the only set an Elemental has), and one `layer` channel per
   `layers.names` (frame_size, pivot, only the clips that show it). A new
   pose kind, a **cell of a strip** (`{"strip": path, "cell": [x, ox, oy,
   w, h]}`), is built as today's cropped `AtlasTexture`
   (`SpriteAnimationSystem.cropped_frame`), each strip loaded once; an
   empty cell is an explicit empty pose; `frame_paths` names each strip
   once. The library lives in `Creature`'s store, owned under `figure`,
   loaded by `CreatureFrameLoader`'s default builder (`when_loaded` keeps
   its signature; no `AncientLook.announce` for an Elemental's root). On
   the sheets backend a strips export fails closed (it has no pages).
   `AncientLook` keeps its own path for the Ancients (package 7).
3. **Strips through the reader, as they are drawn today:** a frame that is a
   cell of a strip (`AtlasTexture`) is handed on the sampler path
   (`frame_reader` off, `frame_texture` the cell, `texel_size` the strip's),
   one rule in `read_frame` / `FrameReader` for every sprite and twin. It is
   AncientLook's `_show_texture` by construction and goes when the strips
   are repacked (6.2.1).
4. **One `CreatureLook` per channel.** `CreatureLook` gains `channel`
   (default `body`): it binds that channel's frames, canvas, pivot and
   effect coordinates, and `present(state)` serves that channel.
   `CreatureLookProfile` gains the shading `FIRE` (fire glow + halo +
   fringe, the fire uniforms from `runtime.fire_heats`, the same shader
   resources as `AncientLook`'s constants so the stage's F9 and the spells
   still find them) and `pass_setup` (a kind's constants on every pass:
   `texel_world`, the ground depth, depth bias, column scan).
   `CreatureLookState` gains `pass_values` (uniforms per pass for this
   present, set when they change: crack glow on the head, halo strength on
   the halo).
5. **`ElementalFigure`** (new, the node "Look", in place of `AncientLook`
   for the Elemental): the body and FX sprites, each bound by its
   `CreatureLook` (the body with its sun twin, the FX without one and
   casting no shadow), and the chest light; `present(clip, facing, pose,
   shown, glow, pulse)` as `AncientLook.present`; the actor lifts the node
   as today. **`ElementalPiece extends ElementalFigure`**: a layer channel
   and the FX channel at its own place, its light through `EffectLights` in
   today's order; `show_part` / `hide_part` unchanged for its leaders (the
   actor for the hands, the columns and splinters for themselves).
   Accessors kept: `look`, `visual`, `fx_visual`, `light`.
6. **Kept as they are:** the fire cards, embers, puddles, the ground fire,
   splinters and columns as actors of their own; `EffectLights`' wishes.
7. **The split due** (`elemental_actor.gd` 647 lines): the glow and flash
   go to the figure, the drops (`drops`, the crediting) to `ElementalDrops`.
8. **Proof, built first on the old code:** `tests/trace_creatures.gd` gains
   Elemental cases (earth and flame) on a small physical world (a floor and
   pillars, as the stage), spawned as `CaveResidents` spawns the warden,
   with a player stub that walks in: rest, assemble, every attack (the blow
   with its free fist: flight, strike, sticking, a hit on it, pull, return,
   catch; slam; rush; throw; the columns and the shell; the ember rain and
   the trail), a flinch, the second phase, the player leaving (home, fall
   apart, whole again), death and the dead heap, a dead one restored. Per
   tick: its mind (state and time, phase, clip, pose and its time, the
   flinch wait, leaving, the fight's clock, pause, attacks, last, rush and
   random state, the hands' `as_data`), its body (position, velocity,
   facing, health, collision mask, contact air and lift), its look (each
   sprite's animation, frame, visibility, place, drawn rectangle, pixel
   size; the frame's strip and region; every pass by shader with its
   effective values; the twin; the chest light), each piece (place,
   sprites, passes, light and its wish), the effect actors, blows, cues and
   drops. Each case fails the run unless what it is for happened. A/A on the
   commit before the move; every older case identical to
   `baseline_pkg5.txt`.
9. **Window A/B** (`tests/capture_elemental_look.gd`, after
   `capture_slime_look.gd`): the old look rebuilt from `AncientLook` (still
   in the tree) and the old piece code against the new, old again, in one
   run with the clocks stopped: both elements, body clips in both phases,
   poses and facings, the FX layer, the hands over the body and free, a
   column, a splinter, glow and flash, the lights; fit, game zoom and one
   screen pixel a texel; day and night; under the lock `measuring`.
10. **Order:** trace (A/A) -> contract and builder (strip channels, the
    cell pose, the loader) with tests -> the reader's strip rule with tests
    -> a look per channel, `FIRE`, `pass_setup`, `pass_values` with tests ->
    figure and piece -> the actor onto `Creature`, the split -> trace
    identical -> window A/B -> docs.
11. **Not in this package:** the strips' repack into the one format (pages,
    effect coordinates; with the Ancients' repack, on the user's word),
    sheets, splinters or embers as `ProjectileSpec`s (a change of
    behaviour).

### 10.3 Codex's read and what it changes (2026-10-20, `~/godot-build/readings/2026-10-20-elementals/codex_design_out.md`)

The core holds (point 3 is sound for the strips' cells: an `AtlasTexture`
hands its strip, its quad and UV are the cell's; the twin through the
reader then samples the strip as the built-in twin did). Folded in:

1. **The fire passes cannot be handed frames:** `dr_creature_fire_glow` and
   `dr_creature_fire_fringe` sample directly and declare no `frame_reader`,
   so `FrameReader.add` refuses them. `dr_creature_fire.gdshaderinc` reads
   through `dr_frame_texel` (off: the sampler as before, so the spells'
   flame impact, which sets its frame itself, is unchanged).
2. **`read_frame` and `FrameReader` change together** for a strip's cell
   (the reader's texel size is the strip's, not the canvas'); ordinary
   frames and `SheetFrame`s keep their path; an atlas-less or null frame
   hands nothing; `test_frame_reader` gains the cell and the transitions
   between kinds of frames.
3. **Lift once:** the actor lifts the figure and a piece places itself as
   today; their looks present with lift 0. The FX sprite casts no shadow,
   set explicitly. Pivots are applied at bind and after a rebind (body and
   layers `(-192, -92)`, FX `(-384, -284)` for both exports).
4. **The profile reproduces the whole old chain:** tint, crack colour,
   `crack_white` 0, depth radius, ground depth, depth bias, column scan,
   `texel_world` on every pass, halo radius, the fire arrays, in the chain
   order lit -> halo (-> fringe).
5. **Glow:** the body's crack glow and halo strength carry the pulse, the
   pieces' the glow alone; the chest light keeps its own height and energy.
   `pass_values` are replayed after a rebind.
6. **The loader:** `frame_paths_of` reads the channels of any export the
   contract reads (today only one naming `channels`), and both
   announcements go (`ElementalActor.when_loaded`, `CaveResidents`); the
   FX channel takes each clip's strip in the default ground set, or its
   own key where it tears none; a strip a cell names that is missing fails
   the build, a cell outside its strip too.
7. **Release:** `AncientLook._drop` no longer calls `ElementalPiece._drop`;
   the guards and the tests that read the Elemental through `AncientLook`
   move (`test_creature_frame_loader`, `test_elemental`,
   `test_elemental_flame`, `measure_figure_library`).
8. **Trace:** `TraceImpacts` answers an Elemental's blow as `WorldImpacts`
   would for the player (its reach rule), so rams, volleys and splinters
   meet the player; the Elemental's lines are taken after its presentation
   and the light budget of the same frame (a node processed last), by
   stable labels; frames are logged by what they sample (strip, region,
   margin; empty), defaults read through includes, the twin by what it
   casts.
9. **Window A/B:** the old side keeps the shaders and helpers of the
   commit before the move (frozen copies where this package changes them),
   and covers empty poses, several fire times and occlusion.

### 10.4 The user's answers (2026-10-20, AskUserQuestion)

1. **Traits:** one kind `elemental` for every element: hostile, role boss
   (its boss bar as today), own control, wild; it throws
   `elemental_splinter` (point 3).
2. **The strips stay in this package** (the bridge of 10.2.3), and they go
   into the one system of the other mobs **together with the Ancients**
   ("muss dann gemeinsam mit den Ancients in das gleiche System wie die
   bisherigen Mobs eingebaut werden"): package 7 repacks both.
3. **The splinters become a `ProjectileSpec` now, by the rules of every
   mob's projectile:** they hit the player only (no other creature any
   more), the Rissschild blocks or parries them (parried, one flies back and
   hits creatures), they break through `WorldImpacts` as every projectile;
   their flight (9 m/s, 12 m, along the ground, sinking to the picture's
   height), damage 16, the flame's burn, light, picture and hit sound stay.
   The trace changes there on purpose and is explained line by line.
4. **The ember rain stays an effect**, and gets a clean system that later
   mobs extend ("muss dann aber auch ein sauberes, erweiterbares System für
   spätere Mobs bekommen"): drafted in 10.6, asked before it is built.
5. **The window A/B** takes the lock `measuring` itself, announced to all.
6. **Ground effects (10.6), the user's answers:** the four of the Elementals
   (ember, column, puddle, ground fire) **and the slag puddles of the
   Glutkäfer and the magma Slime** (SlagPuddle) go into the one system; it is
   **its own package 6b**, right after this one and before the Ancients;
   the effects' blows hit **as today per effect** (the ember and the column
   the player and creatures, the ground fire the player only).

### 10.5 The splinter as a `ProjectileSpec` (draft, after 10.4.3)

1. **Spec `elemental_splinter`** (`game/data/projectiles/`): the thrower's
   export (`root` with `{element}`: the Elemental's library, held under its
   `figure` role), look `glow` on its `fx` channel (the export's own glow
   profile of 10.2.4 at glow 1.0, the channel's pivot), form `splinter`
   (its looping clip, played by the sprite at its library's 100 ms beats),
   flight `level_ground` (speed 9, range 12, hit reach 0.18 to the player's
   edge, settling from the height it is let go at to its picture's height,
   `runtime.splinter_height_m`, over 2 m), hits `player`, ground query
   `none`, light from the export (its glow colour and range, 0.45 of its
   energy, at the picture's height), no trail, a break of weight 0.3,
   element and status from the thrower (the flame's burn), damage 16, push 3
   along its way, the hit heard as its thrower's voice event `splinter_hit`.
2. **`level_ground` in `MobProjectile`:** each physics step it moves along
   its heading, follows the ground below (MobFooting) and keeps its height
   settling as today; what is solid at its height (props, cliffs, pieces)
   breaks it; the player within reach on its level meets it
   (`_meet_player`: the Rissschild's block or parry, else the blow); a
   parried one flies straight back at its thrower on the creatures' side
   (`reflect`, as every projectile). Its sprite is lifted by the picture's
   rise as today's piece. New spec vocabulary, refused whole when wrong:
   the model, `look.channel`, `look.shading` `glow`, `light.from_export`,
   `hit.push`, `hit.voice`, a trail of none.
3. **One throw path:** `ElementalFight._throw` keeps its aim and fan and
   flings one `ProjectileLaunch` (the three targets along their headings,
   the hand's height); `ElementalActor.spawn` hands its `flung` to
   `Flinging.throw` under the actor's parent; a level spec flies (`fly`) per
   target without a ground query. `kinds.json` names `elemental_splinter`.
   `ElementalSplinter` goes.
4. **Trace:** the splinter's lines change on purpose (a projectile's line
   instead of the piece's; no hit on a creature, a break through
   `WorldImpacts`, the blow at the player's place); everything else stays
   identical, explained line by line.

### 10.6 Ground effects: one data-driven system (draft, after 10.4.4)

What a creature leaves or calls up on the ground at a spot, as data, played
by one actor class, placed through one path, so a later mob adds a spec
instead of a class.

1. **`GroundEffectSpec`** (`game/data/effects/<id>.json`, schema 1,
   immutable, refused whole when wrong):
   - **timeline:** a clip of its owner's export (its beats and named
     phases: the ember's mark and burst, the column's rise and stand) or
     seconds (the puddle's 6 s and its fade, the ground fire's 5 s and its
     five burning-down beats);
   - **blows:** at a phase's beat (the burst, the break-out) or recurring
     while it lasts (the ground fire's crossing), each with reach, damage,
     push, weight, shake, ground, whom it hits as today (the ember and the
     column the player and creatures, the ground fire the player only), a
     spare shared by its group (the column row's volley, the ring's second);
   - **leaves:** another effect at its spot at a phase (the ember's puddle);
   - **hazard:** a lingering area (the slag rule: burn, slow, refresh,
     radius), SlagPuddle's rule as data;
   - **look:** `frames` (a clip of the owner's FX channel through
     CreatureLook: the column), `fire` (ElementalFireCard as it is: its
     effect, rect per phase, parameters from the timeline) or `slag`
     (SlagPuddle's generated picture);
   - **light:** gains per phase or beat, height, colour, range and energy
     from the owner's export, shared lights in a group (one in three of a
     ring), all through `EffectLights` as today;
   - **sound:** its owner's voice events, or a catalogue loop (the sizzle).
2. **`GroundEffect`**, one actor for every spec: placed before it enters
   (`ActorContact.enter`) under its owner's parent by one path
   (`GroundEffects.leave(owner, spec_id, at, group)`), ticking on the
   physics step, striking through its owner's blow rules where it has them
   (an Elemental's `strike`: its spared fists, its burn, its cues) and
   `WorldImpacts` otherwise, drawn by its look.
3. **Moved:** the Elementals' ember, column, puddle and ground fire become
   specs; `ElementalEmber`, `ElementalColumn`, `ElementalPuddle`,
   `ElementalGroundFire` go; the arts call the one path. Behaviour and
   picture identical: trace identical, the column in the window A/B; the
   fire cards stay the code they are (spells v1's file).
4. **Open for the user:** which effects (the four of the Elementals; also
   the slag puddles of the Glutkäfer and the magma Slime), when (in this
   package before the window A/B, or a package of its own before the
   Ancients), whom the effects' blows hit (as today per effect, or the
   player only like the projectiles).

### 10.7 As built (2026-10-20, branch `claude/compassionate-booth-b12b33`)

- **Trace first** (2c1984a8b): `tests/trace_elementals.gd` traces the earth
  and the flame warden on a floor with the stage's pillars (spawned as
  `CaveResidents` spawns a warden): at rest, woken, a stretch of their own
  choices in every distance band, each attack once more in each phase (the
  blow with its free fist and a hit on it, slam, rush, throw, the element's
  two), a flinch, the shell's guarded hit, the second phase, the player
  leaving (home, fall apart, whole again), slain, a restored heap; their
  lines are taken after the frame's presentation and light budget (a node
  processed last), frames logged by what they sample (strip, region,
  margin), an empty pose by what it plays only, a shader without the texel
  reader as reading with it off. `TraceImpacts` answers an Elemental's blow
  by the player reach rule. A/A identical on the old code, every older case
  byte-identical to `baseline_pkg5.txt`; baseline
  `~/godot-build/readings/2026-10-20-elementals/baseline_pkg6.txt` (156738
  lines).
- **The move:** `LookContract.layered` / `layered_channels` read a
  `layered_strips` export (schema 3) as its channels (body, its effects in
  their default ground set, one layer channel per hand), each pose a
  `strip`'s `cell`; `CreatureLibraryBuilder._cell` builds it as the old
  cropped `AtlasTexture`, a missing strip or a cell outside its strip or
  canvas fails the build; `CreatureFrameLoader.frame_paths_of` names each
  strip once; `SpriteAnimationSystem.read_frame` and `FrameReader._hand`
  hand a strip's cell on the sampler path in the strip's texels (an
  atlas-less one nothing); the fire shaders read through `dr_frame_texel`
  (off: as before). `CreatureLook` binds a `channel` (frames, canvas, pivot,
  effect coordinates; the bound channel kept) and sets a
  `CreatureLookState`'s `pass_values` at each present;
  `CreatureLookProfile.layered` (crack + halo, or `FIRE`: fire + halo +
  fringe with the heats) with `pass_setup` (ground depth, depth bias,
  column scan, texel scale on every pass) and `crack_white` 0;
  `CreatureLook.picture_rise` (was `ElementalPiece.rise`).
  `ElementalActor extends Creature` (kind `elemental`: hostile, boss, own,
  wild), its library from `Creature.library_of`, inert when its kind or
  library cannot be shown; `ElementalFigure` (the node "Look": body and FX
  looks, the chest light, the glow and flash of a pose) and
  `ElementalPiece extends ElementalFigure` (a layer and the effects, or the
  effects alone without a part sprite); `ElementalDrops` (600 lines left in
  the actor); `AncientLook._drop` without the piece cache; `CaveResidents`
  and `when_loaded` ask the loader's default builder.
- **Proof:** the trace identical to the baseline for every kind (the
  Elementals and all older cases); tests: look contract 146, frame reader
  21, frame loader 99, elemental 98, elemental flame 62, cave spawn sites
  4619, spell sprites 53. Codex's diff read (`codex_c_out.md`) and its
  verdict folded in (a parried splinter's height, wall before player, the
  FX sprite's shadow through the profile's `casts_shadow`, a sourced cell, a
  missing direction of a strips export fails closed). Commit 6ba389214.
- **Step B, the splinter a mob's projectile** (10.5, the user's rules
  10.4.3): spec `elemental_splinter` (`level_ground`: along the ground,
  settling to `runtime.splinter_height_m`, what is solid at its height
  first, the player within 0.18 m of its edge on its level; its export's
  glow look on the effects channel, its light from the export at 0.45, hit
  push 3 along its way, its thrower's voice `splinter_hit`); `MobProjectile`
  `skim` / `_skim` (a parried one flies back from where it is seen),
  `Flinging` throws a ground flight per element without a ground query (a
  level sweep, the bolt, stays its caster's), `ProjectileLaunch.height`,
  `ElementalFight._throw` flings one launch of three, `ElementalActor.spawn`
  hands its `flung` to `Flinging`, `kinds.json` names the spec, a spec's
  trail optional; `ElementalSplinter` gone. Trace changed on purpose and
  explained (`pkg6_b_diff.txt`): identical up to the first splinter and in
  every older case; the 730 splinter lines are 730 projectile lines with
  the same path (heading from the target's direction: at most 1e-5 m apart),
  light and pass values (the same six), the clip played on the sprite's own
  clock (a tick's phase); the 4 player hits are blows at the player's place,
  8 more blows are the breaks on the ground through `WorldImpacts` (before:
  a footfall), the 4 `struck` of the actor are gone, the 4 hit sounds stay.
  A/A identical; new baseline `baseline_pkg6_b.txt` (156742 lines). Tests:
  projectile spec 75, elemental 98, elemental flame 62.
- **Window A/B** (`tests/capture_elemental_look.gd`): the old look rebuilt
  from `AncientLook` (still the Ancients') on its own library build, the
  old piece's `show_part` and the old glow, flash and rise formulas, the
  fire passes in the shaders of 2c1984a8b (frozen in
  `tests/look_ab/elemental_old`), against the new look, old again, clocks
  stopped, each scene at a fire time of its own: both elements in six scenes
  (hovering, a second phase's slam and dying in a burst's flash, putting
  itself together from an empty effects pose, a heap at rest, a slain heap),
  each with a hand over the body, a free fist, the column (earth) and a
  splinter (the projectile against the old piece); fit, game zoom and a
  texel a pixel, day and night. With the column's and the splinter's lights
  lit, single pixels round by one step from pass to pass in the earth scenes
  (the old look against itself too, at fixed pixels per run; the renderer's
  order of lights), one of them between the new look and both old passes;
  with those lights dark (`--no-effect-lights`; their values are the
  trace's): PASS on 2026-10-20 under the lock `measuring`, all 72 shots
  identical in all three passes (log
  `~/godot-build/readings/2026-10-20-elementals/capture_elemental_look_pass.log`).
- **Next:** package 6b (ground effects, 10.4.6), then package 7 (the
  Ancients, with the strips' repack of both, 10.4.2).

## 11. Package 6b: ground effects as one data-driven system (draft, 2026-10-21)

The user's order (2026-10-20, 10.4.4 and 10.4.6): what a creature leaves or
calls up on the ground becomes data played by one actor class and placed
through one path, so a later mob adds a spec instead of a class: the
Elementals' ember, column, puddle and ground fire and the slag puddles of the
Glutkaefer and the magma Slime. The blows hit as today per effect; behaviour
and picture stay identical (trace identical, window A/B). Section 10.6 is the
first sketch; this section replaces it.

### 11.1 Where they stand (READ, branch at 66cdd3c99)

Five classes, each its own actor with its own clock, blow, light and picture:

- **`ElementalEmber`** (80 lines): placed by `ElementalArtsFlame._next_ember`
  (`mark`: `ActorContact.enter` under its owner's parent). Clock: the owner's
  clip `ember`, 100 ms beats on the physics delta, every crossed beat handled;
  it is freed when its pose reaches the clip's pose count (checked before the
  beat's event). The owner is checked first each tick (gone: freed). At
  `phases.ember.burst[0]`: the owner's `strike` (attack `ember`: reach 0.9,
  damage 24, push 4, weight 2, ground, shake 2; the owner adds source, name,
  its element, its burn, its spared fists, the cue `ember_hit`, `struck`),
  then an `ElementalPuddle` at its spot (reach 0.9, 6 s). Look: an
  `ElementalFireCard` `EMBER`, set once with `burst`, `reach` (in texels) and
  `seed` (`fposmod(x*13.1+z*7.7, 100)` of its place); presented at placing and
  after each tick: `stage` = pose, the rect by phase (mark; the fall in the
  4 beats before the burst; the burst), light gain 0.25 before the burst,
  `[1.0, 0.7, 0.4, 0.2]` from it, then 0.
- **`ElementalColumn`** (67): placed by `ElementalArtsEarth._next_column`
  (`raise(actor, at, row_volley)`). Clock: the only_fx clip `column` as the
  ember's. At `phases.column.rise[0]`: the owner's `strike` (attack `column`:
  reach 0.6, damage 26, the owner's element, push 6, weight 2, ground,
  shake 3, `spare` a copy of the row's volley); then the hit bodies, and the
  player when hit, join the volley: one Array the arts hold for the row,
  shared by identity. Look: an `ElementalPiece` of the owner's library (the
  effects alone), `show_part(place, 0, "", "column", "south", pose, glow 1,
  gain)` at placing and after each tick, the gain `[0.55, 0.7, 0.6, 0.75]` by
  the absolute pose mod 4 while `rise[0] <= pose <= stand[1]`, else 0; its
  light 0.9 m up. Its tick reads the owner's data before any check: with the
  owner freed (the warden on `CaveResidents.clear`) every tick errors.
- **`ElementalPuddle`** (`extends SlagPuddle`, 56): placed by the ember
  (`configure(owner.player, WorldImpacts.of(owner).authority, 0.9, 6.0)`,
  then `ActorContact.enter`). SlagPuddle's rule, sizzle and lifetime; the slag
  sprite painted and hidden. Look: an `ElementalFireCard` `PUDDLE`, its rect
  from the reach (card margin 1.1, flame room 0.4 m), `reach` and `seed` as
  the ember's, `layer` = (puddles left so far in the run mod 8) * 0.002 (a
  static count); presented in `_process`: `stage` = beat of its age,
  `cooling` 0, in the last 0.6 s the beats into it + 1 capped at 6; gain
  `[0.5, 0.6, 0.5, 0.4]` by beat times (1 - cooling/6). It needs nothing of
  its owner once placed.
- **`ElementalGroundFire`** (91): placed by `ElementalArtsFlame.tick` every
  0.8 m of the whirl (`light(actor, at, along, ring)`). The ring: one
  Dictionary the arts make at the trail's start, holding `until` (the owner's
  fight clock from which it may burn again), `laid` (stretches so far),
  `last` (the last stretch's spot), `arc` (texels so far) and `seed` (by the
  first stretch's place); a stretch lights when `laid % 3 == 1` (range 1.5x);
  its segment runs from `last` (the first: 0.8 m back along `along`). Clock:
  age in seconds on the physics delta; freed with its owner or at 5 s plus 5
  beats. Each tick while age < 5 s and the owner's `fight.clock >= until`:
  the owner's `strike` (attack `trail`: reach 0.55, damage 18, mobs false,
  `probe`: only when the player (reach plus body radius, its level) or a
  bystander is within: `_somebody_in` asks for bystanders even for mobs
  false), and when the report says the player was met `until = clock + 1`.
  Presented at placing and after each tick: `wall` 85 texels, after 5 s a
  step lower each beat over 5 beats; gain `[0.45, 0.6, 0.5, 0.65]` by beat
  when lit and not burning down, else 0.
- **`SlagPuddle`** (146): placed by `FragmentSpawner._on_spat` (added, then
  set on the ground under the spit spot, `CutawayPieces.follow`,
  `configure(director.player, director.authority)` after it entered, then the
  spawner's own splat through `WorldImpacts`: reach 1.1, source the mob,
  player and mobs false, element flame, weight 1.5, ground) and by
  `MobDirector._on_slime_marker` (configured before it enters: reach
  0.5 x body scale, 2 s, burn share 0.6; added, set on the ground,
  `CutawayPieces.follow`). Its rule on the physics tick: age; freed at its
  seconds; the sizzle loop stops 0.6 s before; `refresh_in` counts down and
  at <= 0 a player within its radius (flat) on its level (`MobFooting.CLIMB`)
  gets `burn` (0.5 s, 6.5 x share) and `slag` (0.5 s, slow 0.4) from the
  authority, `refresh_in` 0.25. Its picture: a 36-texel image seeded by its
  place in whole centimetres (painted deferred, after it is placed), a flat
  sprite 0.03 m up; in `_process` a stepped pulse (3 steps, 1.5 Hz) and the
  fade of its last 0.6 s. No light. The sizzle loop from `_ready` on.
  `FragmentSpawner.clear` and `MobDirector.clear` free it.
- **Who reads them:** `trace_elementals.gd` (by class), `trace_creatures.gd`
  (slag puddles under the director by place only; the Glutkaefer never spits
  in the trace; no authority, so the slag rule runs in no trace),
  `test_elemental` (columns, their lights), `test_elemental_flame` (the
  ember's timing, embers, puddles, the ring's lights and joins),
  `test_creature_look_contract` (the slag seed), `capture_elemental_stage`
  (completion), `capture_elemental_look` (the column and the old piece), the
  two `clear()`s. `ElementalFireCard` is also spells v1's (`create_with`, the
  breath).

### 11.2 The design

Pattern (GodotPrompter `resource-pattern`): the spec is JSON read into an
immutable RefCounted, read once per id, shared, refused whole when wrong, as
`ProjectileSpec` and `CreatureSpec`; rejected: a `.tres` Resource with
`@export`s (a second data format beside the project's JSON specs; a `.tres`
can carry script). Logic in the actor, data in the spec, the mutable state of
one attack's effects in a group object, never on the shared spec. Codex's
read b: a fixed set of playback modes with their numbers in data and explicit
group state; no general timeline or expression language (asked, 11.4.1).

1. **`GroundEffectSpec`** (`game/data/effects/<id>.json`, schema 1; specs
   `elemental_ember`, `elemental_column`, `elemental_puddle`,
   `elemental_ground_fire`, `slag_puddle`, `slime_embers`):
   - **`clock`**: `clip` (the owner's export clip `clip`: its pose count
     from `timing_ms`, its phases from `phases`; `beat_ms` 100; every crossed
     beat handled in order; it ends when its pose reaches the count, checked
     before that beat's events) or `seconds` (age on the physics delta:
     `seconds`, plus `end_beats` beats of `beat_ms` it burns down after them
     (the ground fire), or `fade_s`, the last seconds inside them it fades
     (the puddles)).
   - **`events`**: an ordered list, each at `start` (once placed) or at a
     phase's edge (`{"phase": "burst", "edge": 0}`: the pose
     `phases[phase][edge]`), doing a `blow` or a `leave` (another spec at its
     spot; its spec must exist and be refused with it when not). Events of
     one beat run in list order (the ember: the blow, then the puddle).
   - **`crossing`**: a blow each physics tick while age < its `until_s` and
     its cooldown is over; the cooldown (`spare_s`) is the group's (one
     crossing of the ring is one hit), counted on the owner's clock
     (`clock: "owner"`: the Elemental's `fight.clock`, through a method the
     owner offers; a spec naming it is refused on an owner without one) and
     set only when the report says the player was met.
   - **a blow**: reach, damage, push, weight, shake, ground, player and mobs
     (default true, as `WorldImpacts`), probe, element (`owner`, a named one,
     or none), the attack's label, `spare: "group"` (the group's volley as a
     copy, then its hits and the player join it), and `via`: `owner` (the
     owner's `strike(blow, attack)`: its source, name, burn, spared fists,
     probe, cue, `struck`; refused on an owner without `strike`) or `world`
     (`WorldImpacts` with the owner as the source: the slag's splat).
   - **`hazard`**: a lingering area as one named rule, `slag` (radius,
     burn DPS, slow, refresh 0.5 s renewed at half, its level by
     `MobFooting.CLIMB`, the status source `slag_puddle`), with `share` (the
     slime's 0.6); the player and the authority are resolved once at placing.
   - **`look`**, one of three modes: `frames` (the owner's figure piece:
     clip, facing, glow, light height; today an `ElementalPiece`, effects
     alone), `fire` (an `ElementalFireCard` with a named program, `ember`,
     `puddle` or `trail`: the card's setup and its values per present, the
     numbers in data, the formula in code) or `slag` (the generated picture,
     its numbers in data, its pulse and fade). And `present`: `tick` (at
     placing and after each physics tick: ember, column, ground fire) or
     `frame` (in `_process`: the puddles), as today: EffectLights ranks the
     first positive wish, and the trace reads after the frame.
   - **`light`**: gains (a list), indexed by `pose` or `beat`, cycling or
     not (past the list: 0), a window (from one phase edge to another,
     inclusive) with a gain outside it before and after, dark while burning
     down, dimmed by the fade (`cooling`), a share in the group (`every`,
     `slot`, `range` factor: separate lights, one in three lit); colour,
     range and energy from the owner's export as today; through
     `EffectLights`. The slag specs have none (asked, 11.4.3).
   - **`sound`**: a catalogue loop anchored to it (the sizzle) and the time
     before its end it stops; the blows' sounds are the owner's cues.
   - **`owner`**: `ends_with` (freed on the first tick its owner is gone:
     ember, ground fire, and the column, whose tick errors today; a fix with
     a regression test, by the fail-safe rule) or `outlives` (the puddles).
   - **`cutaway`**: whether it goes whole with the cave view and the
     Riss-Sog (`CutawayPieces.follow`): the slag specs yes, the Elementals'
     no, as today (asked, 11.4.2).
2. **`GroundEffect`** (`extends Node3D`), one actor for every spec: its
   spec, owner, group, scale (the slime's body), clock (pose, pose time,
   age), its look part and its light share. Its physics tick in today's
   order: the owner check (`ends_with`), the clock (per crossed beat: the end,
   then that beat's events), the time's end, the crossing, the hazard, the
   sizzle's stop, then the `tick` look; `_process` presents a `frame` look
   and the slag picture's pulse and fade. `as_data()` (spec id, place, clock,
   scale, the group's id) keeps it serialisable for a host; nothing in the
   simulation reads the look.
3. **`GroundEffectGroup`** (RefCounted): the state one attack's effects
   share, made by the attack and handed to each: `volley` (the row's hit
   bodies), `until` (the crossing's cooldown), `laid`, `last`, `arc`, `seed`
   (the ring's segments and its one seed); `as_data()`. Each field is set
   and read as today's Array and Dictionary were.
4. **The one path:** `GroundEffect.leave(owner, spec_id, at, options)`
   (`at` the ground point the caller found, as today: the owner's contact or
   the world ray; `options`: `group`, `from` (a segment's start when the
   group has none), `scale`). The spec must be one the owner's kind names
   (`CreatureSpec.leaves` in `kinds.json`, as `throws`; an effect's own
   `leave` needs no kind) and must suit the owner (`via: owner`, `clock:
   owner`, a `frames` or `fire` look need an Elemental today); otherwise
   refused, said once, nothing placed. Placed under the owner's parent before
   it enters (`ActorContact.enter`; the slag puddles too, which were added
   and then moved: the picture's seed is read after it entered either way),
   followed by the cutaway when its spec says so, its player and authority
   taken from `WorldImpacts.of(owner)` (the director's are the same in the
   game and in the trace), its `start` events, then the first `tick` look.
5. **Moved:** `ElementalArtsEarth` and `ElementalArtsFlame` make a
   `GroundEffectGroup` where they made the volley and the ring and call the
   one path; the ember's puddle is its `leave` event; `FragmentSpawner._on_spat`
   and `MobDirector._on_slime_marker` call the one path (the splat becomes the
   `slag_puddle` spec's `start` blow; `SlimeBrain.EMBER_*` move into
   `slime_embers`, the body scale stays the call's); both `clear()`s free
   `GroundEffect`s. `ElementalEmber`, `ElementalColumn`, `ElementalPuddle`,
   `ElementalGroundFire` and `SlagPuddle` go. `ElementalFireCard` stays the
   code it is (spells v1's). Files: `game/scripts/entities/effects/`
   (`ground_effect.gd`, `ground_effect_spec.gd`, `ground_effect_group.gd`,
   `ground_fire_look.gd` with the three programs, `slag_look.gd`).
6. **Proof, built first on the old code:**
   - **Trace (A/A on the commit before the move):** the effect lines of
     `trace_elementals.gd` read through one adapter by a stable label
     (`ember`, `column`, `puddle`, `ground_fire`; the old classes now, the
     spec ids after the move) with today's fields, plus the group's state
     (the row's volley, the ring's `until`, `laid`, `last`, `arc`, `seed`)
     and each puddle's rule (age, seconds, radius, share, `refresh_in`); a
     `TraceAuthority` (a `DuskrootWorld` recording `apply_effect`) on the
     impacts and the director, so the slag rule runs and is logged (the foe
     gets an `actor_id`); a sound stub recording the sizzle's start and stop;
     `trace_creatures.gd` gains a provoked Glutkaefer that spits (wounded
     below half, the player in its spit range) and logs every slag puddle
     (place, age, seconds, radius, share, `refresh_in`, the sprite's size,
     lift, modulate and the picture's hash, the loop). Every older line
     stays; new baseline `baseline_pkg6b.txt`.
   - **After the move:** the trace identical to it; tests: a new
     `test_ground_effect.gd` (spec reading and refusals, the clocks' edges,
     the burst before the leave, the group's share and cooldown, the owner's
     lifetime with the column's fix as a regression, the kind's `leaves`, the
     slag seed by place, moved from `test_creature_look_contract`);
     `test_elemental`, `test_elemental_flame`, `capture_elemental_stage` and
     `capture_elemental_look` read effects by spec id.
   - **Window A/B** (`tests/capture_ground_effects_look.gd`, after
     `capture_elemental_look.gd`): the five old classes frozen as scripts
     without `class_name` (`tests/look_ab/ground_effects_old/`) against the
     new, old again, in one run, clocks stopped at chosen poses and ages: the
     ember marked, falling, bursting and after; the column rising, standing,
     crumbling; a puddle at a beat and cooling, overlapping puddles (layers);
     a ring (joins, the lit share, burning down); the Glutkaefer's slag and a
     small slime's embers (picture, a pulse step, the fade); fit, game zoom,
     a texel a pixel; day and night; the effect lights lit and dark (6's
     rounding of lit lights); under the lock `measuring`.
7. **Order:** trace extended and A/A (commit) -> spec, group, actor, looks,
   the path with their tests -> the callers moved, the old classes gone ->
   trace identical -> window A/B -> docs (this section, STATE.md).
8. **Not in this package:** what 11.4.2 and 11.4.3 decide for later, whom
   the blows hit, the slag's picture as shader fire, the hazard for every
   player of a host (today the local one), package 7.

### 11.3 Codex's read d and what it changes (2026-10-21, `~/godot-build/readings/2026-10-21-ground-effects/codex_d_out.md`)

It holds what 11.2 answers of read b (accumulated beats, the end before the
beat's event, burst before puddle, the column's inclusive window and absolute
cycle, the group's identity, the ring's seed and cooldown clock, frame versus
tick presentation, the puddles' own lifetime, the probe quirk). Folded in:

1. **The slag's tick keeps its order:** age, its end, the sizzle's stop,
   `refresh_in` counted down (also without an authority or player, left
   negative while nobody stands in it), then the rule. Generally: each
   model's tick is today's sequence, not a common one reordered (11.2.2).
2. **Placement, an explained exception:** a slag puddle is placed before it
   enters (the spawn rule, `ActorContact.enter`); before, the Glutkaefer's
   was added at the spawner's origin, started its sizzle there and was moved
   in the same frame. The picture (its seed read after it is placed) and the
   trace's rays are unchanged; the loop starts at its place.
3. **The column's owner, an explained exception:** it ends with its owner
   (today every tick errors once the owner is freed); a regression test.
4. **The vocabulary says what each value is counted from:** the ember's
   light by the pose minus its burst (a list, not cycling, 0.25 before), the
   column's by the absolute pose mod 4 inside `rise[0]..stand[1]`, the
   puddle's by the beat of its age dimmed by `cooling` (its first cooling
   beat already one heat cooler), the ring's share by the count laid before
   it; a segment's ends and arc are the stretch's own snapshot at placing
   (the ring keeps only `last`, `arc`, `seed`), its arc in texels of the 3D
   distance, the first from the call's `from`; the puddles' layers are one
   count over all Elemental puddles of the run, at creation (a presentation
   counter, outside the simulation); the slime's scale multiplies the radius
   and the sprite's size only; a frame look draws nothing before its first
   frame; the seeds (`fposmod(x*13.1+z*7.7, 100)`, the slag's hash of its
   place in whole centimetres and its draw order) stay the code's. Codex's
   six candidate specs are the starting point.
5. **Context:** the player and the authority are taken from
   `WorldImpacts.of(owner)` as one rule; the app configures impacts and
   director with the same ones (`app.gd`), the trace too. Without impacts
   the hazard is inert (as with a null authority today); a test.
6. **Validation:** unknown keys refused, finite numbers in their ranges,
   the phases a spec names checked against the owner's clip at placing
   (refused, said once), incompatible combinations (a `crossing` needs a
   seconds clock, `spare: group` a group), a `leave` chain without a cycle.
7. **Serialisable, JSON-safe:** `as_data()` names the owner and the bodies
   of a volley by entity id (the player as such), a group by an id from its
   owner's entity id and attack, the clock, scale, the hazard's
   `refresh_in`, a segment's snapshot; restoring effects is A5's (nothing
   restores them today).
8. **Proof, sharper:** the big traces change only where they must (the
   effect lines through one adapter that names no effect class, so the same
   trace file runs on the commit before and after; every blow line gains its
   source, weight, ground and target flags, the old part of each line
   projected and compared with `baseline_pkg6_b.txt` before the extended A/A
   becomes the baseline). A third part, `tests/trace_ground_effects.gd`
   (preloaded by `trace_creatures.gd` like the Elementals', which is at 742
   lines already), with its stubs only inside its own scenarios: a recording
   authority, a recording sound director (every public call of
   `AudioDirector`, instance keys normalised), an impacts stub that reports
   chosen creatures and the player as hit; the Glutkaefer's spit through its
   spawner (it must spit once, one splat, one puddle, the foe kept inside:
   the refreshes); then effects placed directly by a real Elemental through
   a driver that loads the old classes by path where they exist and the one
   path otherwise: two columns of one row and one of another (shared and
   separate volleys, a creature and the player hit), two rings with
   overlapping stretches, an ember and its puddle, puddle layers of two
   owners, the slag's edges (radius, level, leaving and coming back, the
   refresh's timing, the end), the slime's scale, an owner freed under an
   ember and a ring; the sizzle's start, stop and exit. Statuses the
   authority accepts are a test's (`test_ground_effect`), not the trace's.
9. **Window A/B, wider:** the frozen old scripts (no `class_name`, a test
   fixture: an exception to the typed-code rule) bind each other by path (the
   ember its puddle, the puddle its slag); the layer count is set to the same
   value before each pass; besides the stopped poses a few consecutive frames
   per effect, a camera turn and an occluder, more lights than the budget's
   six (EffectLights orders a wish anew when it comes back after a dark
   stretch), the cave cut and the Riss-Sog as today.
10. **Simpler alternative (asked, 11.4.1):** four whole behaviour modes
    (clip burst and leave, clip volley, ring crossing, slag hazard) with typed
    parameter blocks instead of composable parts.

### 11.4 The user's answers (2026-10-21, AskUserQuestion)

1. **Composable parts** (clock, events, crossing, hazard, look, light) with
   their numbers in data: a later mob's effect is a spec combining them; only
   a new kind of part is code (11.2 as drafted, with 11.3).
2. **The cave cut:** 6b stays identical; right after it, every ground
   effect follows the cave cut and the Riss-Sog (a switch per spec, the
   Elementals' turned on), a step of its own with its own window A/B.
3. **A real light for the slag puddles** after 6b (the Glutkaefer's and the
   magma Slime's, in the shared budget, stepped like their glow), a step of
   its own with its own window A/B.
4. **The slag's picture as shader fire** later (like the Elemental's
   puddle), a step of its own with a look review; 6b changes no picture.
5. **The order** (2026-10-23): the cave cut (2) and the slag's light (3)
   right after 6b, then package 7 (the Ancients with the strips' repack),
   then the slag's shader fire (4).

### 11.5 As built (2026-10-21, branch `claude/compassionate-booth-b12b33`)

- **Trace first** (5b2251ffb): the effect lines of both traces read through
  one adapter that names no effect class (`tests/trace_ground_effects.gd`:
  the old classes by path, the specs by id), so the same trace file runs
  before and after the move; "+ " lines add each blow's other fields (source,
  attack, weight, ground, targets, spared bodies, status), the groups' state
  (a row's volley, a ring's cooldown, count, last spot, arc, seed), the
  puddles' rule and every slag puddle (place, age, radius, share, refresh,
  its sprite and picture hash). Three new cases after every older one, with
  a recording authority and sound director inside them only: the
  Glutkaefer's spit through its spawner (one spit, one splat, one puddle, the
  player kept inside, beyond its edge, at it, above it), a large flame
  Slime's embers (the slime gone once they lie), and the Elementals' effects
  placed directly (two columns of one row and one of another with a creature
  and the player hit, two rings crossed by the player, embers and puddles of
  two owners, an owner freed under an ember and a stretch). Projected onto
  `baseline_pkg6_b.txt` the old part is identical; A/A identical; baseline
  `~/godot-build/readings/2026-10-21-ground-effects/baseline_pkg6b.txt`
  (195822 lines).
- **The system** (`game/scripts/entities/effects/`): `GroundEffectSpec`
  (`game/data/effects/<id>.json`, schema 1, read once, read-only, refused
  whole: unknown keys, numbers out of range, parts that do not fit the
  clock, a `leave` chain that comes back); `GroundEffect` (one actor: the
  clip or seconds clock in each model's old order, events, crossing, the
  slag hazard, sound loop, owner lifetime, `as_data`: its owner's id kept
  after the owner is gone, its group by its id, a stretch's segment as laid);
  `GroundEffectGroup` (an id the same on every host: an attack names it by
  its owner, the attack and the fight's count, `ElementalArts.group_id`,
  else its first effect's owner, spec and the owner's count of such groups,
  `Creature.effect_groups`; volley, cooldown, count,
  last spot, arc, seed); the looks
  `GroundFramesLook` (an Elemental's piece), `GroundFireLook` (the card's
  programs `ember`, `puddle`, `trail`; the puddles' layer count) and
  `GroundSlagLook` (the generated picture, pulse, fade). One path,
  `GroundEffect.leave(owner, spec_id, at, {group, from, scale})`: the kind
  must name the spec (`kinds.json` `leaves`, `CreatureSpec.leaves_spec`),
  the owner must suit it (its clip and phases, its own `strike`, its
  `effect_clock`, an Elemental for a frames or fire look), placed under the
  owner's parent before it enters. Specs: `elemental_ember`,
  `elemental_column`, `elemental_puddle`, `elemental_ground_fire`,
  `slag_puddle` (its splat a start event dealt in the world), `slime_embers`
  (the slime's size scales its reach and picture).
- **Moved:** the arts make a group per row and ring and call the one path;
  `FragmentSpawner._on_spat` and `MobDirector._on_slime_marker` too; both
  `clear()`s free `GroundEffect`s; `SlimeBrain.EMBER_*` live in the spec;
  `ElementalActor.effect_clock`. `ElementalEmber`, `ElementalColumn`,
  `ElementalPuddle`, `ElementalGroundFire` and `SlagPuddle` are gone.
- **Proof:** the trace identical to the baseline but for the explained
  exception (11.3.2): the sizzle of the Glutkaefer's slag and of a Slime's
  embers starts at the puddle's place instead of its spawner's origin, the
  Glutkaefer's after the ground ray (`pkg6b_diff.txt`: 3 blocks of 195822
  lines). Tests: ground effect 64 (new; the slag seed moved there from the
  look contract), elemental 98, elemental flame 62, projectile spec 75, cave
  spawn sites 4603.
- **Window A/B** (2026-10-23, `tests/capture_ground_effects_look.gd`; the
  five old classes frozen in `tests/look_ab/ground_effects_old/` as 5b2251f
  had them, without `class_name`, bound to each other by path): six groups
  built afresh per pass, in rows of four with the player behind (embers at
  five poses round the burst, columns at five phase edges, puddles at a beat,
  the next and cooling with two overlapping, a ring of eight stretches behind
  a pillar, the Glutkaefer's slag at three ages and a large flame Slime's
  embers, eight lit effects for the budget's six), by day and by night, at
  the fitting scale, the game's zoom and one screen pixel a texel, the
  effects' lights lit: all 36 shots pixel-identical across the old classes,
  `GroundEffect` and the old classes again (PASS). In one run before, the
  first old pass differed from itself in one floor texel by one green step
  (night, embers; `GroundEffect` equal to the second old pass); the repeat
  was identical.

### 11.6 Step 1: every ground effect with the views (2026-10-23)

- **The user's answers** (AskUserQuestion): the Elementals' four effects go
  whole with the cuts (the cave's cut, a home's cut, the tunnel's window) as
  a creature does; on the Riss-Sog they keep their shaders' raster as their
  owner does (the slag, without a shader of its own, still goes whole beyond
  the middle); a light the views hide gives its place in the effects' light
  budget up.
- **As built:** the four specs `cutaway: true`.
  `CutawayPieces.follow(node, ground, own_sog)`: a followed piece whose own
  shaders thin it on the Riss-Sog goes whole by the cut only.
  `GroundEffectLook.thins_on_sog()` tells it (the fire card's and the
  piece's shaders: yes; the slag's picture: no); the follow comes after the
  effect's begin, where its look exists (presentation only, no simulation
  reads it). `EffectLights` gives a light without a render layer no place
  (every light in its budget: the creatures' effects, their projectiles and
  the spells; when the cut lifts, it lights again from the budget's next
  decision, a frame later). The effects' lights on the Riss-Sog stay as their owner's.
- **Proof:** the golden trace byte-identical to 6b's (`step1_a.txt` =
  `new_2.txt`, 195821 lines). Tests: ground effect 94 (+30: each effect with
  the cave's cut and beyond the Riss-Sog's middle, a hidden light's place),
  cave view leftovers 66 (+3: a followed piece with its own raster),
  elemental 98, elemental flame 62, spell bolt 69. Window A/B PASS, 60 shots:
  the 36 with the views off and 12 with the Riss-Sog across each group
  identical across the old classes, `GroundEffect` and the old classes again;
  12 with the cave's cut over every other effect raised a level, the old
  classes the same as themselves, `GroundEffect` without the Elementals'
  raised effects and their light, the slag's unchanged (it went with the cut
  before).

### 11.7 Step 2: a real light for the slag puddles (2026-10-23)

- **The user's answers** (AskUserQuestion): smaller than the Elemental's
  puddle (0.4 to 0.5 a pulse step, about 2.5 m), the slag's glow orange
  (255, 140, 50), a Slime's embers' reach growing with the slime's size;
  stepped like the glow (11.4.3). The values approved on the window A/B's
  pictures.
- **As built:** a slag picture's light is its own (no export to take it
  from): the spec's `light` names `colour`, `range` (at size 1) and
  `energy`, the look its `light_height`; refused when a slag light lacks
  them or a frames or fire look names them (its owner's export's). The new
  index `pulse` counts the gains by the picture's pulse step
  (`GroundSlagLook.pulse_step`, the picture's own formula; a gain for each
  step unless they cycle), `dim_fade`
  dims it with the picture's fade (`GroundEffect.fade`). `GroundSlagLook`
  makes the light (no shadow, range times the owner's size) and wants it
  through `EffectLights` each frame. `slag_puddle`: gains 0.4, 0.45, 0.5,
  0.5, 2.5 m at 0.3 m; `slime_embers` the same at 1.2 m.
- **Proof:** the golden trace byte-identical to step 1's (`step2_a.txt`;
  the light is presentation, the trace counts effect lights in the
  Elementals' cases only). Tests: ground effect 107 (+13: the values, five
  refusals, a light of its own and a fire look's export light read, the
  light's colour, reach, pulse step, half at half its fade, dark and out of
  the budget at its end, a large Slime's reach). A reviewer subagent read
  the diff (pass; its test points taken in).
  Window A/B with the effects' lights dark PASS (the slag's picture the old
  one in all 10 shots; 50 identical, the Elementals' 10 cave-cut shots as in
  step 1); with them lit the slag's 10 shots differ by its light, kept for
  the review. Lit, single pixels round a step by the lights' order in any
  pass, the old classes against themselves too (the embers', as in
  package 6): the dark run is the gate.

## 12. The sheet system: a release per export (2026-10-21)

The user (2026-10-21): the mobs' move into the sheet system is to be
finished. Plan and Codex's read: the side-session notes
`sheet-system-plan.md` and `codex-sheet-plan-read.md`; this section keeps
what binds.

### 12.1 The user's answers (2026-10-21, AskUserQuestion)

1. **A window A/B releases a kind:** identical in all three passes (sheets,
   frames, sheets again) is the release, the Elementals and Ancients after
   their repack too; the user gets the counts, no single review.
2. **The emergency stop is a project setting** (`duskroot/creatures/sheets`,
   developers only), acting at the next load of a library.
3. **The spells chain migrates `SpellSprites` itself**; the sampler path in
   `read_frame` stays until the spells read through the texel reader.
4. **Order:** S1 the release, S2 pack, compare and release the CreatureLook
   kinds, S3 package 7 (the Ancients onto CreatureLook, the strips of
   Elementals and Ancients repacked as new export versions, the bridge
   removed), S4 the merge on the user's word.

### 12.2 S1 as built (9195b07ae)

- `CreatureSheets.READERS` and the packer's `SHEET_READERS` went (6.5,
  Codex p). An export is read from its sheets only with a row in
  `game/data/creatures/sheet_release.json` that pins the sha256 of its
  `sheets.json` (every page's sha256 and every cell) and of its
  `library.json`; a re-pack or a changed library reads the single frames,
  noted once, and `test_creature_sheets.gd` fails until it is released
  again. Hashed once per export and process, under a mutex (a loader's
  worker may ask).
- The release is decided once per load job (`LookContract.backend`); the
  builder and the loader's page list read the table of the job's choice.
- `CreatureSheets.trial`: tests and tools read a candidate's sheets before
  its release; no game script may set it, switch or reset (a source test).
- The sheet channel maps every pose to the cell of the frame it names, so
  split clips (the fox's sit and sleep) and source poses build on pages; a
  pose without a cell fails the build.
- Packer: every export may be packed, `--under creatures|ancients|spells`,
  `--release GATE` writes the row after its own pixel check; layered strips
  are refused (package 7). The gate checks every packed export under the
  three runtime folders (the spells' 17 too).

### 12.3 S2 as built (eb36d4ca7, 467044256)

- `capture_sheet_compare.gd --kind=<id>`: any fragment mob, the Moosling,
  the fox (adult, juvenile) or a thing flung by its spec; each group
  spawned afresh per pass on libraries of that pass's backend, the
  candidates on trial; a pass showing another backend, a clipped shot or a
  kind without a shot fails; every split part is a group of its own; one
  screen pixel a texel of the kind's own sprite. The Slime's texel layout
  is shot in six views of nine and fails on a clipped one.
- Packed beside the approved frames, which stay untouched as the source
  (13 exports, 47 pages, imports pinned lossless): the four projectile
  exports, the six fragment mobs, the Moosling and both foxes; the Slime's
  pages of 6s kept.
- Window A/B 2026-10-21 (re-run on the tool as reviewed), effect lights
  lit: every shot identical in all three passes. Projectiles 6 shots each;
  fragment mobs and the Moosling 4 groups, 24 shots each; the foxes 8
  groups, 48 shots each (the four split parts among them); the Slime 54
  slimes of every form in 16 shots. Released: 21 exports.
- Read in the Slime's run (one run, labelled): its eight forms built on
  the main thread in 24-34 ms each and 165 MB of texture memory from
  pages, 226-739 ms each and 495 MB from single frames.
- Tests that assumed single frames: the look contract's builder check runs
  on frames and its no-table case uses another export's table; the loader
  compares sheet frames by page, cell and canvas.
- Found by the review: every spawn on sheets took the shadow twin's heal
  path (two warnings, a second FrameReader), because the look attached the
  twin before its own reader. The look now hands its passes the frame
  first and the twin reads through its reader from its attach (467044256,
  with a test).
- Codex was at its usage limit for eb36d4ca7: committed with the gate
  skipped on the user's word, a reviewer subagent read the diff (holds).

### 12.4 Left

- S3, package 7, built 2026-10-24 (13.6 to 13.9; after the ground effects'
  cave cut and slag light, user 2026-10-23): the Ancients onto CreatureLook; the strips of the Elementals
  (and `elemental_splinter`'s root) and the Ancients repacked as new export
  versions with layered channels on pages and every frame's old effect
  coordinates (6.6.1), a dated backup outside `game/`; loader
  registration, ownership and page dependencies per unit for the Ancients'
  ground sets; `dr_column_rows` (also in `dr_creature_fire.gdshaderinc`)
  through the bounded reader; the bridge (Pose.CELL, cropped frames) and
  the frozen shaders in `tests/look_ab` go; then their release.
- The spells' migration (spells chain); then the sampler path in
  `read_frame` goes. Done: the spells read through the reader since
  `f1c7de22b`, the shaders' sampler branch went on 2026-10-25 (13.10).
- The review's coverage note: a kind's A/B shows up to four of its clips
  (and every split part), two poses and two facings; the pixel test checks
  every frame of every packed export.
- S4, done: in `main` since 2026-10-24 (`acb3f695e`), every kind through
  (13.12).

## 13. Package 7: the Ancients onto base and look, the strips onto pages (2026-10-23, built 2026-10-24)

The last kinds: the Ancients (Sylvaroth v2, Gaiathyr v1) onto `Creature`
and `CreatureLook`, and the layered strips of the Ancients and the
Elementals into the one page format (10.4.2, 12.4). Built after the ground
effects' cave cut and the slag's light (user 2026-10-23).

### 13.1 Where they stand (READ, explorer inventory, branch at 929a6b707)

- **AncientActor** (623 lines, over the guideline) extends
  `CharacterBody3D`, not `Creature`; no kind in `kinds.json`. It drives
  `AncientLook` (432 lines) from `_process` (lift, then `present`).
- **AncientLook** keeps a library store of its own (`_libraries`, beside
  `Creature._libraries`), builds a body channel and an FX channel of cropped
  strip cells (`cropped_frame`), registers custom loader builders for the
  base and for each ground set (`root#set:<ground>`, owner roles `figure`
  and `ground:<g>`; Gaiathyr's sets 489 MB of textures each), swaps only the
  FX sprite's frames to the wanted set, hands frames on the sampler path
  (`_show_texture`: strip texels, no `frame_reader`), crack glow + halo on
  both sprites, FX passes with `ground_depth` and `column_scan`, a chest
  light (hidden at no energy, main's fix), a sun twin copying frames (not
  reading them), contact shadows through `ActorFeet`. No layers.
- **Exports** (schema 3, layered strips, 8 directions; a strip a clip and
  direction, a cell `[x, at_x, at_y, w, h]`): Sylvaroth 224 body + 280 FX
  strips (47 MB), Gaiathyr 312 + 656 (131 MB), five ground sets each; the
  Elementals 344/376 body, 192/256 FX (stone only), 736/808 layer strips
  (hands). Cells are 3 texels apart and keep 3 transparent texels round
  their figure (`crop_margin` 3, measured on 2,696 body cells), except where
  the export cut them at the canvas: some Ancient FX cells have none at the
  canvas's sides, some Elemental body cells one or two at its top (Codex's
  read, 13.4).
- **The single frames are gone:** the build's intermediate frames
  (`build/sprites/`) are not on disk; the strips are the only copy. Their
  Blender sources and `provenance.json` (sha256 of every strip) are.
- **The bridge draws a cell as a quad of its region** (`AtlasTexture` with
  a margin) in the strip's UV. Measured in 6s (2026-10-16): a cropped quad's
  shadow twin rasterises differently from a full-canvas frame, and its float
  UVs pick the neighbouring texel at texel edges below one screen pixel a
  texel. So strips (cropped) against pages (full canvas) cannot be
  identical by construction.
- **Fire counts strip texels:** `dr_creature_heat` takes `floor(uv /
  texel_size)` in the strip (the flame Elemental; the spells' flame impact
  has its own pair). No export carries effect coordinates yet
  (`effect_origin` is in the contract, 6.6.1, without data).
- **`dr_column_rows`** (`dr_sprite_depth.gdshaderinc:92`) samples the bound
  texture with raw UVs: on a page it would count the page's texels at canvas
  positions (also via `dr_creature_fire.gdshaderinc:78`).
- **Other readers:** `elemental_splinter.json` (the Elemental export's FX
  channel, root pinned to `/v1/`); `spell_sprites.gd` and
  `dr_fx_spell_sprite` (raw sampling, the spells chain's, 12.1.3);
  `capture_elemental_look.gd` with `tests/look_ab/elemental_old`.
- **No golden trace of an Ancient exists**; the Ancient captures drive
  gaits and blows, no test does.

### 13.2 The design (draft)

**7a. The Ancients onto base and look (no picture change).**
- `AncientActor extends Creature`, kind `ancient` in `kinds.json` (traits:
  13.3), split by responsibility under 600 lines (body and gaits, fight and
  blows, the look's driving).
- `AncientLook` goes: `CreatureLook` per channel (body; FX with the ground
  sets through `hold_ground`/`drop_ground`, swapped at `present` only, as
  6.5 asks), `CreatureLookProfile.layered` (crack + halo; FX with ground
  depth and column scan), the chest light kept by the actor (a light is not
  the look's, 6.7), the twin reading frames (467044256's order).
- One library store (`Creature.library_of`); the loader keeps the units
  (base, `#set:<ground>`) and their owner roles; `AncientGround` stays the
  set's owner.
- Proof: a golden trace `trace_ancients.gd` recorded on the old code
  (idle, gaits, a blow volley, a hit, ground set swaps, the light), the same
  after; window A/B old look (AncientLook frozen in `tests/look_ab`) against
  CreatureLook in one run, identical.

**7b. Strips through the texel reader (the one picture change).**
- A strip's cell becomes a `SheetFrame` whose page is the strip (region =
  the cell, `at` = its place on the canvas): drawn on the full canvas and
  read through `dr_frame_texel` like every other kind; the `AtlasTexture`
  path in `read_frame`, `FrameReader._hand` and `cropped_frame` stay only
  for the spells (12.1.3; superseded by 13.9: the spells never used it).
- Every pose of a fire export carries its effect coordinates: the strip
  texel its canvas began on (`x - at_x`, `-at_y`); `dr_creature_heat` adds
  them, so the flicker counts the same texels as before (6.6.1).
- `dr_column_rows` gets a reader twin for creature shaders: it walks canvas
  rows through the bounded reader (cell bounds read as transparent, as the
  strip's gap did); the raw one stays for the spells.
- Proof: tests per shader (heat and column rows on a strip cell and on its
  `SheetFrame` equal); trace unchanged but for the frame's identity; window
  A/B old (cropped) against new (full canvas) for the Elementals and both
  Ancients with a difference picture per shot; expected differences only
  where 6s measured them (the twin's raster, texel edges): the user's look
  decision (13.3).

**7c. The strips repacked into pages (identical by construction).**
- The packer reads a layered export: every cell of the body, of each layer
  and of each FX ground set, cut from its strip with MARGIN round the
  figure (the strips' 6 transparent texels cover it), packed per ownership
  unit: the base (body, layers, the default ground's FX) and each further
  ground set its own table, so a set's pages load and drop with its unit.
  The pixel check rebuilds every cell from its page against its strip.
- New export versions (Elementals v2, Sylvaroth v3, Gaiathyr v2):
  `library.json` in the contract's channel format with the effect
  coordinates and the pages, no strips; the old version folder stays the
  source the pixel test reads (13.3), with a dated backup outside `game/`.
  `VERSIONS`, the Elementals' root and `elemental_splinter.json` move.
- Proof: window A/B strips (7b's look) against pages per kind, identical in
  all three passes: the release rows (12.1.1).

**7d. The bridge goes.** `Pose.CELL`, `layered_channels`' strip poses, the
builder's `_cell` and the frozen shaders in `tests/look_ab` go once nothing
reads strips; the sampler path in `read_frame` waits for the spells (as
built in 13.9: the strips stay, the cropped path went by its use).

### 13.3 Open (for Codex's read and the user; answered in 13.5)

1. 7b's picture change (cropped quads to full canvas) for the Elementals
   and the Ancients: the user sees the difference pictures, or the 6s
   finding counts as accepted.
2. The old strip folders after the repack: kept in `game/` as the pages'
   source (unread by the game, left out of the export), or moved to the
   dated backup outside `game/` (the pixel test then reads the backup or
   the strips' sha256 only).
3. The Ancients' traits in `kinds.json` (aggression hostile/neutral/
   passive, role boss or none).

### 13.4 Codex's read and what it changes (2026-10-23, `~/godot-build/readings/2026-10-23-package7-codex_out.md`)

The order 7a -> 7b -> 7c -> 7d holds; a strip's cell as a `SheetFrame` on
the strip holds; `effect_origin = (x - at_x, -at_y)` keeps the fire's whole
texel coordinates once `dr_creature_heat` adds it. What the draft lacks:

1. **(P1) The emergency stop needs a source:** with pages only, a kind
   switched off or with a page missing has no frames to read. A repacked
   export keeps a loadable fallback (its strips, read as in 7b) with its
   mapping, shipped with the game, until the user decides otherwise.
2. **Several tables a folder are a contract of their own:** unit, channel
   and ground per table, canvas and pivot per channel, unique pose ids,
   empty and source poses, page dependencies, effect origins; `holds` pins
   every table of a released export; `backend` and the loader choose per
   job and unit; an FX shared across sets names its dependency.
3. **The loader's migration is a work package:** the Ancients' custom
   builders skip the shared result check; a set may arrive before its base.
   One unit result with the error check, adoption by generation, waiting
   sets and separate releases; no further ground's pages with the base.
4. **Margins:** the packer rebuilds every cell on its own canvas, pads it
   and handles cells at the canvas edge and empty poses (its refusal of
   both today does not fit layered exports).
5. **Column scan:** the reader twin's step, centring and bounds are tested
   against the strip scan for every caller (crack, halo, fire depth), not
   assumed equal.
6. **7b's differences are not only 6s's:** nearest filter and the alpha
   cut of 0.5 stay; the halo at cell bounds, the FX's depth and the larger
   quad's bounds (light pairing, culling) can change too; the difference
   pictures cover them; 6s is no release.
7. **Ground sets:** `CreatureLook` falls back to its own frames when a set
   is missing, `AncientLook` keeps the set it wears; the look keeps worn and
   wanted apart and swaps frames, pose and metadata at `present` at once;
   ownership stays with the actor through `AncientGround`.
8. **Transform contract (7a):** the actor lifts the look's parent today and
   `visual.position.y` stays 0 (GroundCoverField reads it); the chest light
   keeps its world place with the lift; lift -> pose -> twin order kept;
   `ActorFeet` in its physics tick, no extra contact shadow.
9. **Proof:** the golden trace takes both Ancients, gait start, loop and
   stop, turns, blocks, teleport and hold, cue and signal order, volley
   de-duplication, light, heavy and held-off hits, feet and cover, hidden
   pulses and late ground swaps; streaming cases (cold load, failure,
   release while loading, re-entry, several owners); the sheets gate learns
   layers, FX, ground sets and the splinter; changed baseline shaders frozen
   with their includes.
10. **Before 7d:** `spell_sprites.gd` and `elemental_fire_card.gd` read
    `AncientLook`'s constants, `ground_frames_look.gd` and the Elementals'
    hands and pieces read the exports; the spells keep the sampler path,
    which does not keep `cropped_frame` or `Pose.CELL`: cleanup by use.
11. **A strip's sha256 is no pixel source:** the pixel test needs the strips
    themselves or verified cell digests.
12. **Traits:** every trait needs a value (aggression, role, control,
    allegiance); `take_spec("ancient")` called; `facing`/`contact` not
    redeclared.

### 13.5 The user's answers (2026-10-23, AskUserQuestion)

1. **7b's picture change is shown:** the comparison and difference
   pictures old (cropped) against new (full canvas) per kind go to the
   user; 7b goes in only on the user's word.
2. **The strips stay in the game:** the old version folders stay in
   `game/` and ship, the source of the emergency stop and of the pixel test
   (13.4.1, 13.4.11); a dated backup outside `game/` besides.
3. **The Ancients' traits:** `aggression` neutral, `role` boss, `control`
   own, `allegiance` wild.

### 13.6 7a as built (adf8508c2, 2026-10-24)

- `AncientActor extends Creature` (kind `ancient`; `facing`, `contact`
  the base's, `entity` null), inert when its kind or library cannot be
  shown. The walk moved into `AncientWalk` (phase, way, gait and strides,
  stepped by the actor's clock; the actor 623 -> 438 lines; `start_clip`
  and `gain_of` its interface). `AncientLook` is gone: `LayeredFigure`
  (from `ElementalFigure`: body and FX looks, the light, glow and pulse;
  a light without energy hidden) with `ElementalFigure` (its glow and
  flash) and `AncientFigure` (worn and wanted ground set kept apart, the
  FX look holds the worn set's frames until another is worn, the swap at
  present) on it. The lift stays on the figure node (`visual.position.y`
  0), the light a child of the figure, lift -> pose -> twin kept.
- One library store: a further ground set is a load unit of the one
  builder (`LookContract.set_key`, `channels_of(key)` names its effects
  channel in that set, `unit_channel`; `Creature.held_library`); the
  loader has no custom builders, every unit takes the result check;
  `AncientGround` owns its sets as before and builds one on use through
  `Creature.library_of(key)` where the loader has no threads.
- The fire constants are read from `CreatureLookProfile` (the spells'
  flame impact, the fire card); `AncientLook` frozen in
  `tests/look_ab/ancient_old` for the window A/Bs.
- Proof: `tests/trace_ancients.gd` (13.4.9: both Ancients, a cold load
  through a loader answering a fixed number of ticks later, hidden pulses,
  light, heavy and held-off hits, hold and freeze, every gait with turns,
  start, loop and stop, a path, a block, teleports, every blow clip with
  its volleys meeting a bystander and the player once, the travel clip,
  speed and glow, a late set swap, a second owner, a set released while
  loading and asked again, a failed set, the submersion) recorded on the
  old code, A/A identical, identical after: 337,635 lines with every older
  kind (`~/godot-build/readings/2026-10-23-package7/baseline_pkg7a.txt`).
  Window A/B `tests/capture_ancient_look.gd`: 108 shots identical in all
  three passes. The one change, the user's answer of 2026-10-23: at an
  empty body pose the old sun twin kept casting the last frame it showed
  (its mesh kept, the cell atlas-less), the new one casts nothing (a check
  in `test_ancient_ground`); that scene is compared with the old twin's
  casting off. Codex's first verdict (split the scene) folded in, then
  pass.

### 13.7 7b as built (589826759, 2026-10-24)

- A strip's cell is a `SheetFrame` on its strip (builder `_cell`): drawn
  on the canvas, read through `dr_frame_texel`. Every strip pose carries
  `effect_origin` (x - at_x, -at_y), handed by `CreatureLook` to the
  passes that take it; the fire counts its noise texels by
  `dr_creature_heat_texel` (reader on: the canvas texel plus the origin;
  off: the strip's, as the spells hand it). `dr_frame_column_rows` scans
  canvas rows through the reader (cell bounds transparent); crack glow,
  halo and fire depth take it with the reader on, the strip scan off.
- Proof: trace identical but for `frame_reader` and `texel_size` in 8,888
  lines (frames written as the strip cells they stand for);
  `tests/test_frame_twins.gd` on the GPU: rows and noise texels equal at
  every texel of 104 cells of the four exports, canvas edges included (a
  wrong origin fails it); `test_elemental_flame` checks the fire passes'
  origin. Window A/B old (cropped) against new for both Ancients and both
  Elementals: differences at texel edges at one screen pixel a texel (up
  to 6,524 of 1,024,000 pixels), the twin's raster and the earth slam's
  dust over its column (the old drew stripes there); shown to the user
  (`artifacts/review-7b/`) and approved on 2026-10-23.

### 13.8 7c as built (029df35da, 2026-10-24)

- `tools/blender_pixel/layered_sheets.py` (`creature_sheets.py
  --layered-to`): a layered export is packed as a new version beside it,
  Sylvaroth v3, Gaiathyr v2, the Elementals v2. Its `library.json` is the
  source's with its version and `strips`, the source folder its poses'
  strips lie in (they stay in `game/` and ship: the emergency stop's
  frames and the pixel source, user 2026-10-23); a table per load unit
  (`sheets.json` the base, `sheets_set_<ground>.json` each further set,
  the clips that tear no ground copied into each set so a set names no
  page of another unit), schema 2: each strip cell (its path below the
  strips folder and its x) -> its page cell, the strip cell's size and
  place, MARGIN round it, identical cells once. The packer rebuilds every
  cell from its page against its strip. Kept as the layered layout
  rather than written as `channels`: the figures, pieces and stages read
  `body`, `fx` and `layers`; the effect coordinates follow from the cells.
- `CreatureSheets.table(key)` per unit (its file, schema 2, its unit),
  a release row pins every unit's table (`tables`); `LookContract.
  strips_of`; the builder reads a released unit's cells from its pages
  (`_layered_pages`, `_page_cell`, fails closed on a missing cell or page),
  the same poses, sources and empty poses as on strips. `VERSIONS` and
  `elemental_splinter`'s root moved; the dated backup of the source
  folders: `~/Desktop/Duskroot_Archive/2026-10-23_layered_strips_before_package7c.zip`.
- Read from the textures' sizes (RGBA8, not measured in the game): the
  pages take 7 to 21 % less texture memory than the strips (Gaiathyr's
  base 1,517 MB of pages against 1,642 MB of strips, a set 427 against
  504; Sylvaroth's base 250 against 317).
- Proof: `test_creature_sheets` reads every unit of the four from its
  pages and its strips on the imported textures, pixel for pixel equal
  (imports lossless, 3D detection off); window A/B
  `tests/capture_layered_sheets.gd` (pages, strips, pages; both Ancients
  in their nine scenes and ground sets, both Elementals with hands,
  column and splinter, the pieces lit as the game lights them, only the
  shown side in the light budget): after Codex's review (the game zoom was
  read after the previous framing, the pieces' lights were dark) with the
  effect lights dark 156 shots identical in all three passes; lit, 154
  identical and 2 earth shots 4 pixels off in the pages pass against
  itself as against the strips (the renderer's order of lights, as in the
  Elementals' A/B of 2026-10-20); then released. The trace on the released pages: identical
  but for where a frame's texels lie (52,263 lines) and 14 lines where two
  pixel-identical cells share one page region (the trace's "same").

### 13.9 7d as built (2026-10-24)

- The bridge goes by its use (13.4.10): no creature frame is a cropped
  `AtlasTexture` since 7b, and `SpellSprites` hands its frames itself
  (it never called `read_frame`). `SpriteAnimationSystem.read_frame` and
  `FrameReader` hand a cropped cell nothing (fails closed);
  `cropped_frame` is gone; the frozen old looks and shaders
  (`tests/look_ab/ancient_old`, `tests/look_ab/elemental_old`) and their
  two A/B tools (`capture_ancient_look.gd`, `capture_elemental_look.gd`,
  git history at 029df35da) went with them; the Ancients' scenes live on
  in `capture_layered_sheets.gd`, the layered exports' gate.
- Kept: `Pose.CELL`, the strips' channels and the builder's `_cell` (a
  `SheetFrame` on its strip): the strips are the frames read without a
  release or with the emergency stop (13.5.2); the shaders' sampler
  branch (`frame_reader` off) for the spells' own frames.
- Proof: trace identical to 7c's on the released pages; frame reader,
  look contract and sheets tests.

### 13.10 Left

- The spells chain moves `SpellSprites` onto the texel reader itself
  (12.1.3); the shaders' sampler branch goes then. Built 2026-10-25
  (`fix/frame-reader-sampler-branch`): the spells read through the reader
  since `f1c7de22b` (28 libraries released). The usage check found every
  frame the game draws on these shaders handed by `FrameReader` (CreatureLook,
  the shadow twin, SpellSprites); off only where no frame was handed (a
  resting pooled sprite, the warm-up's draws), and in three tools.
  `dr_frame_read` now reads an empty frame with `frame_reader` off (fails
  closed: nothing drawn, no white quad from an unhinted sampler); the column
  scans (`dr_frame_column_rows`, none without a frame) and the fire's noise
  texel read through the reader only; `dr_column_rows` and the `texel_size`
  uniforms only the sampler took (crack glow, fire, spell sprite) went, the
  halo keeps its own. The old looks of `capture_beast_look.gd` and
  `capture_slime_look.gd` are handed their frames by a `FrameReader` of
  their own; `test_frame_twins.gd` and its probe went (their sampler side
  is gone). Proof: the window A/B tools run with `--fixed-fps 60` on the
  change and on the six shader files as before it, 1188 pictures identical
  byte for byte in every channel (the Slime's, Moosling's and fox's sheets,
  the 28 spell libraries, the flame Elemental's pages, both old looks),
  each run identical in its own three passes; the touched modules' tests
  green (readings `~/godot-build/readings/2026-10-25-frame-reader/`, `fa`
  and `fb`). Two traps found on the way: without a fixed frame step two
  processes of the same code differ (`Engine.time_scale = 0` freezes the
  shaders' `TIME` wherever the load left it: up to 53 steps on the Slime's
  glow, 144 on the flame), so a before/after across processes needs it;
  and `Image.getbbox` on an RGBA difference reads its alpha only, so a
  comparison of pictures compares their bytes (Codex's finding).
- Found on the way, not package 7's: `test_spawn_place` passes again on
  `main` (47 checks, 2026-10-25; the Hohlspinne asks the null-safe
  `GeneratedWorld.near_built_light` since W0). `test_ground_effect` parses
  again since the spells chain's stub fix (707bdcea8); its deferred `_paint`
  error from `ground_slag_look.gd` (step 2: a slag puddle freed before its
  picture was painted is no argument a deferred call can convert) is fixed:
  `GroundSlagLook._paint` takes a `WeakRef` (2026-10-25; the test runs
  107/0 without an engine error, the suite's error check is its guard).
- The slag's picture as shader fire (11.4.4; after package 7 by the order
  of 11.4.5): open, its own package later with a look review (user
  2026-10-25: not part of the creature chain's close-out).
- S4, done: the merge into main on the user's word (`acb3f695e`,
  2026-10-24).

### 13.11 After package 7 (2026-10-24)

- Codex's owed read of 7c and 7d found one blocker: a layered release row
  whose `tables` named only some of its units held, so a further ground
  set's table loaded unpinned. `CreatureSheets.holds` now asks for every
  unit the export's library names (`CreatureSheets.units`, the packer's
  rule), and `table` refuses a unit the library does not name (4d8d44dda).
  Its other point (pages and imports checked at run time) was withdrawn: the
  sheet system checks them before a release and in the test, for every
  export.
- The split due (`elemental_actor.gd` 606 lines, user 2026-10-24): its way
  through its chamber is `ElementalWay` (the move on its level with the
  slide, the whirl's footfalls, the ground probe, whether the player is in
  its chamber), as `AncientWalk` and `FragmentStride` are; the actor keeps
  its states and the weights they move it by (555 lines). Golden trace
  identical.

### 13.12 Every kind through (checked on `main` at 4a9592284, 2026-10-25)

- Every creature class is a `Creature`: `FragmentMob` (Glutkaefer,
  Kieselmolch, Eisschnepfe, Hohlspinne, Glimmfalter, Erzknacker),
  `Moosling`, `Fadenfuchs`, the Slime (`SlimeMotion`), `ElementalActor` and
  `AncientActor`; only the player's body is a `CharacterBody3D` of its own.
  Each of the eleven kinds in `kinds.json` has its traits.
- Every export version the game reads has its release row
  (`sheet_release.json`: 25 creature rows, the Ancients' and Elementals'
  new versions among them, beside the spells chain's 28); the layered
  exports' strips stay as the emergency stop's frames (13.5).
- No old Ancient or Elemental look is left: `AncientLook` went with 7a, the
  frozen Ancient and Elemental looks and their two A/B tools with 7d (two
  comments name `AncientLook` as history). The A/B tools of earlier
  packages keep their frozen old sides (`capture_beast_look.gd`,
  `capture_slime_look.gd`, `tests/look_ab/ground_effects_old`).
- After the merge: the three creature tests in the suite (`e5f1f43c7`), the
  nine missing `.uid` files (`ae754ec8c`).
- Not this package's: the fish (living water F1, 30 exports,
  `creatures.md` §8.1c) are the fish chain's, their sheets released with F2b
  (2026-10-25, all 13 kinds on the user's word after the window A/B).
- Left: 13.10 (the sampler branch built 2026-10-25; the slag's shader fire
  its own package later).

