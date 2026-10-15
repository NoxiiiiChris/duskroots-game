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
