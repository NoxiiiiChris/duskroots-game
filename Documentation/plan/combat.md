# Alpha plan — Combat

Decisions on combat from the concept workshop of 2026-10-17 (the user, in
question rounds with options and sketches, checked by Codex `gpt-6.1-sol`
before they were written down). Order, status and open questions: the
[roadmap](../alpha-plan.md). Every decision here was given by the user;
values marked as start values are proposals for the A6 balancing, and open
details are asked, not decided.

Related: [progression.md §6.1](progression.md#61-energy-tree-design-user-2026-10-01-design-session-built-in-a6)
(the fight system: focus forms as styles with a main role, Rissschild,
roles and weaknesses, combos, spell slots), Spells v1
(`Documentation/plan/spells.md` on `feature/spells-v1`), [rift-tool.md §4](rift-tool.md)
(the floating focus, the mode wheel), [creature-architecture.md](creature-architecture.md)
(traits and parts), [ability-icons.md §10-11](ability-icons.md) (HUD, creature
bars), [base-and-housing.md §7](base-and-housing.md) (death, echo, respawn,
lights, plot protection), [coop-and-servers.md](coop-and-servers.md) (authority).

## 1. Decisions (user, 2026-10-17)

### 1.1 Frame

| Topic | Decision |
|---|---|
| Weight | Combat is the **second pillar** of the Alpha: building and exploring stay the core; combat guards exploring, catching and the caves, and bosses are the high points. Depth comes from the focus forms, spells and combos, not from many enemy kinds |
| Danger | **By place, stronger at night**: a creature's level rises with the distance from the world's start, with cave depth and in rare biomes, so exploring is progress; the level shows on the creature bar |
| Night | **Night forms and rift creatures** (the user's own answer). Only kinds that fight get a **night form**: such a creature turns into it at dusk and back in the morning (start: one level higher, glowing eyes, more eager to attack). Peaceful creatures (Moosling, Fadenfuchs, Glimmfalter) and the rest rules stay (the leaf slime sleeps at night). **Rift creatures** appear at rifts at night. Lamp light keeps both away (4 m, base-and-housing.md §7.2). What rift creatures are, how they look and how many kinds the Alpha gets is decided in the story and creature topics |
| Players hitting players | **PvP only as a server switch**, off by default: attacks and spells never hit other players or their companions, and area spells act on creatures and terrain only. The switch (`server.toml`) comes **after the alpha release**; the server package of A9 stays as planned. Its rules are fixed now: **no PvP on plots**, companions never attack players, and a player defeated by a player leaves the normal matter echo |
| Difficulty | **Chosen per world**: Relaxed, Normal or Demanding when a world is made; it changes the creatures' damage and the share of the matter echo (start values with the A6 balancing). A dedicated server sets it in `server.toml`; afterwards only an admin command changes it |

### 1.2 Guard, roles and elements

| Topic | Decision |
|---|---|
| Weakness | **Breaking the guard.** Every creature that fights (the hostile and neutral kinds) has a **guard** that only its **weak role** wears down. **Every attack carries a role** (§6.1: melee, ranged, area, control): a focus form's chain carries the form's main role, every spell its own, so anything with the weak role counts (area, for example: the Wucht chain, Bruchwelle, Erdstoß). The user's examples: area breaks armour (the Erzknacker), ranged brings fliers down (the Eisschnepfe), control binds swift creatures, melee strikes cores at close range (the elementals). A broken guard makes the creature stagger and take more damage for a short time; then the guard refills. **Hits of the other roles damage health as usual**: the guard makes no fight slower, its break is the reward. Peaceful creatures have no guard. Each kind's guard and weak role are set with its package |
| Element weight | **Noticeable**: an element strong against the target deals about **+25 %**, a weak one about **−20 %** (`ElementMatrix` v2); creatures of a pure element (fragment creatures, elementals) are immune to their own element. Start values; the guard stays the role's business |
| Guard display | **A band under the creature bar** (sketch 1A): it empties with hits of the weak role, breaks with a flash at zero while the creature staggers, and refills. Only creatures with a guard show it |
| Weakness display | **After discovery** (sketch 3A): a small disc at the bar shows a rune question mark until the first break (or the Dämmerkodex entry), then the weak role's symbol. Stored per player like the other findings |
| Telegraphs | **Clear**: every heavy creature attack has a readable wind-up pose, and areas show a ground mark first (like the elementals' ember rain) |

### 1.3 The player's attacks

| Topic | Decision |
|---|---|
| Fists and rift blade | **Today's attack is split.** The user (2026-10-17): "Der heutige Angriff ist kein wirklicher Faustschlag, sondern viel mehr ein Mix aus Klingeneffekt und Schlaganimation. Das muss getrennt werden. Der Klingeneffekt gehört überarbeitet und dann mit einer echten Riftklinge zusammengeführt. Die Schlagcombi soll dann wirklich Nahkampf sein, mit echten 'Punch'-Effekten." Today `PlayerStrike` plays alternating strike clips and releases `RiftToolFight`'s element slash at the contact frame. It becomes two things: the **fists** (Rissschlag), real melee with real punch effects while the focus rests, and the **rift blade**, the form Klinge: the reworked blade effect joined to a real rift blade. The mode Kampf gets **five entries**: the fists and the four forms, in which the focus becomes the weapon. The fists are there from the start. This brings back the punch that A2 retired (rift-tool.md §4.1, row Fight) |
| Fists | **Melee without an element**: physical damage that no immunity stops; the element stays with the forms and the spells |
| Costs | **Fists free, forms cost rift energy** (as today's slash: 80 per pool); with an empty pool the player still fights with the fists |
| When | **A combat package of its own, soon**: after Spells v1 and before A6, the fists' combo with punch effects and the reworked rift blade as the form Klinge (Klinge is open "from the start", §6.1) |
| Attack chains | **In rhythm**: three strikes, the third is the finisher. A click inside the next strike's window keeps the chain; too early or too late breaks it and the chain starts again. Every focus form has its own tempo (Klinge fast, Wucht heavy and slow), and the fists have a chain of their own |
| Rhythm display | **A glint on the focus crystal** with a bright tone in the window (sketch 2C): seen and heard |
| Finisher | **A finisher socket per focus form**, four sockets **beside** the two to four spell slots (§6.1). Only instant spells of the form Stoß fit (nothing held, charged or channelled). The finisher casts the socketed spell and pays its cost; without enough energy it strikes without the spell. The fists have no socket |
| Stamina | **A dodge step**: a short step (start value about 2 m) in the moving direction, away from the target without input; its first moments are invulnerable, then the figure is briefly open. It costs stamina; sprint and sprint jump keep theirs. A new clip and a new movement: choosing it is the user's go for both (CLAUDE.md, physics, movement and input) |

### 1.4 Spells in a fight

| Topic | Decision |
|---|---|
| Spell variants | **The rift spells change with the focus form**: the three spells of pure rift energy (Rissentladung, Rissschild, Bruchwelle) take the active form's shape (Klinge a line, Wucht a circle, Faden a bond, Splitter a fan); the element spells (element bolt, Glutatem, Erdstoß) keep their shape and change only with the element (the imprint of §6.1 applies to every spell) |
| Rissschild by form | **Only the parry's answer changes**: the protection stays as in Spells v1 (all round, one hit, then it breaks); the form decides what a parry does: Klinge strikes back, Wucht pushes away in a wave, Faden binds the attacker, Splitter throws projectiles back in a fan. With the fists and in Magie, the parry of Spells v1 applies |
| Right click in Kampf | **Holds the Rissschild** in every form; raising it at the right moment is the parry (rift-tool.md §4.2 left right click free in Kampf, "decided with the fight system") |
| Spells in a fight | **Keys 1 to 4 in Kampf** cast the four equipped spells directly (the number keys are free); the gamepad's mapping is agreed with the user when it is built (the pad has no free buttons left). Magie stays the mode for element abilities and spells outside fights |
| Dodge key | **Alt and pad B** (rebindable); outside Kampf, B still cancels strokes and closes panels |
| Pad aiming | **The right stick**, which already moves the tool's reticle (rift-tool.md §4.1, row Controller; `RiftToolAim`), aims strikes and spells; without input a **soft aim assist** turns toward the nearest creature in the facing direction instead of resting in front |

### 1.5 Co-op

| Topic | Decision |
|---|---|
| XP and loot | **Everyone gets everything**: whoever took part gets the full combat XP and **the same drop** the creature rolls today (fixed per individual, credited to each), so no random draw is added. Taking part: a hit in the last 30 s and standing within 30 m (start values) |
| Falling | **Revive**: a defeated player lies on the ground for a while (start value 15 s), takes no damage there, and creatures turn away. A partner holding E revives them with little health and no echo. The defeat becomes final when the time runs out, the player gives up, the connection drops or every player nearby is down; only then is the echo taken and the respawn follows. Answers "being revived" of A5's respawn-screen question |

## 2. Binding for the build

- **Authority.** Every combat outcome is decided on the host and is
  serialisable state: hits, guards and staggers, chain steps, the dodge's
  invulnerable window, downed and revived players, XP and loot
  ([coop-and-servers.md §10.1](coop-and-servers.md): combat stays fully
  server-authoritative). The dodge itself is movement: the client moves at
  once and the server checks it like any movement (§10.1, §10.2).
- **Simulation before the picture.** A strike's contact and cancel times,
  the rhythm windows and the dodge's invulnerable window come from
  simulation data that a headless host can read; the clips follow them.
  Today `PlayerStrike` reads its contact and cancel frames from the running
  clip and fails without sprite frames (`player_strike.gd`), which the
  combat package changes (CLAUDE.md code standard 4;
  creature-architecture.md §4, "the look is partly simulation").
- **Guard.** A creature's guard (value, broken, refill) lives as long as its
  health: replicated by the host, and gone when a living creature is rebuilt
  from its seed after its chunk unloads (`FragmentSpawner.on_evicted`), so it
  needs no saved state. The weak role is a value of the kind's
  `CreatureSpec`; taking guard damage is a part of its own, like "reacts to
  a hit", "takes damage" and "can be pushed" (creature-architecture.md §5).
- **Immunity** keeps today's rule: an immune creature shrugs the hit off (no
  damage, push or hurt reaction, `FragmentMob.take_hit`); the fists' physical
  damage is never immune.
- **Chains.** The client shows the window and sends each strike as an
  intent; the host checks it against the window with an allowance for
  latency, specified with A5's tick rules.
- **Loot** adds no random draw: each participant is credited the one
  deterministic drop (creature-architecture.md §5 keeps every kind's draws).
- **Falling.** Today `DuskrootWorld.defeat` takes the echo and restores the
  player at once; with the revive it runs at the final defeat.
- **Danger by place.** A creature's level is a deterministic function of its
  place (distance from the world's start, depth, biome), computed by the
  host; it adds no persistent world data.
- **Difficulty** is a world setting, saved with the world (or read from
  `server.toml`), never migrated silently.
- **Weakness discoveries** are personal findings stored with the
  Dämmerkodex findings (A7); the player record's schema change is asked when
  it is built (progression.md §6.2: the record has exactly five keys).
- **Protection.** Every spell variant keeps its base spell's protection
  rules: no combat damage to builds, and dissolving on a plot only for the
  trusted (base-and-housing.md §7.1, row Protection).
- **PvP** has no hit path between players before the switch exists.

## 3. Open (asked in their package)

Values: damage, guard sizes and refill, window widths, dodge distance and
invulnerability, costs, level curves by place, the night bonus, difficulty
factors, the revive time, the participation limits. Each kind's guard and
weak role, and which kinds get a night form (with its creature package). The
chains' clips per form and for the fists, the punch effects and the rift
blade's look (art gate). The pad mapping of keys 1 to 4. The rift creatures
(story topic and creature packages), boss fights (topic "Dungeons & Bosse"),
the companions' part in fights (taming topic).

## 4. Other sessions' files

Spells v1 (`spells.md`) and the mode wheel (`rift-tool.md` §4.2) are held by
other sessions; the decisions above that change them were sent to those
sessions as information on 2026-10-17: right click holds the shield in
Kampf, keys 1 to 4, the rift spells' form variants and the Rissschild's
parry answers, the element weight and immunity, no hits between players,
the finisher sockets, Kampf's five entries, the dodge key, the aim assist,
and the protection rule for the terrain spells.
