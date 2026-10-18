# Alpha plan — Taming and companions

Decisions on catching, companions and residents from the concept workshop of
2026-10-17 (the user, in question rounds with options and sketches, checked
by Codex `gpt-6.1-sol` before they were written down). They build on
[creatures.md §8](creatures.md#8-creatures) (Ranger-style catching with
element, one active companion, field abilities, base residents, collection,
juveniles) and phase A7 of the [roadmap](../alpha-plan.md). Every decision
here was given by the user; values marked as start values are proposals, and
open details are asked, not decided.

Related: [combat.md](combat.md) (guards, companions never attack players,
co-op loot), [progression.md §6.3](progression.md) (XP, element abilities,
"builds stay, nature heals"), the Rissgeflecht's Bind branch
(`tools/blender_pixel/ui/energy_tree/branches/bind.json`: Feste Schlinge,
Schnelle Bindung, Ruhige Hand, Starkes Band, Feldgabe, Lockruf),
[rift-tool.md §4.2](rift-tool.md) (the mode Binden, locked until A7),
[base-and-housing.md §7](base-and-housing.md) (plot, furnishing, protection),
[resources.md §5](resources.md) (matter, no items),
[new-creatures-brief.md](../domains/entities/new-creatures-brief.md) (the
creatures after the alpha release).

## 1. Decisions (user, 2026-10-17)

### 1.1 Catching

| Topic | Decision |
|---|---|
| Catchable in the Alpha | **All of the Alpha's kinds except bosses**: the Moosling, the Fadenfuchs (juveniles too), the slimes (every form), the three fragment creatures (Glutkäfer, Eisschnepfe, Kiesel-Molch) and the three cave creatures (Hohlspinne, Glimmfalter, Erzknacker). Elementals and Ancients never. The rules of the new creatures after the alpha release stay their own (the Rankenschlund never, of the Firnhauer only the calf). **Rift creatures** ([story.md](story.md)) cannot be caught: they hold no form |
| One way | **Loops for all**, the Moosling too. Trust becomes a help: a trusting creature holds still and its loops get easier. Today's trust taming of the Moosling (E after trust, `moosling.gd`) is replaced |
| Loops | **The Ranger rule with the guard**: in the mode Binden the player draws loops round the creature, and each closed loop fills its bond; the creature attacks the energy line, and a touch breaks the running loop; the number of loops depends on kind and level. A **broken guard** ([combat.md](combat.md)) makes the next loops count double; health plays no part, nothing must be weakened. These are the base rules: the Bind branch's nodes soften them as the prototype has it (Feste Schlinge: the line survives one, then two touches, at last only attacks break it; Ruhige Hand: creatures notice the player later, kinds already bound no longer flee, hostile ones attack the line more slowly) |
| Cost and failure | **Rift energy per loop**; a broken line loses that loop's energy and lowers the bond a little; peaceful creatures flee after three breaks, hostile ones fight harder; nothing else is lost |
| Bond display | **A ring on the ground** round the creature, one segment per loop (sketch A); it reads in the iso view and needs no health bar |
| The line | **A rift thread with sparks** (sketch B): a bright energy thread with a glow that crackles where a creature hits it, kept apart from the building lasso |
| After a catch | The new creature becomes the **active companion**; the previous one goes to the catcher's plot (creatures.md §8: stored, never released by a catch) |
| Where a creature was caught | Its spawn place stays empty for a while (like after a defeat), then a **new individual with an identity of its own** appears there; the caught one stays unique and the world does not empty |
| Starter | The world places a **Moosling group near the start** (start value: within 150 m, on grass or forest); this answers A7's open point "starter reachability" |
| Co-op catching | **One at a time.** The right to a creature starts with a player's **first closed loop** and ends when that player draws no loop for 10 s, moves more than 20 m away, falls or loses the connection (start values); then the bond fades and anyone may begin |

### 1.2 Companions

| Topic | Decision |
|---|---|
| Leading | **Autonomous plus the mode Binden**: the companion follows and fights what the player attacks or what attacks the player; in the mode Binden, beside the loop, the entries **Follow, Stay, Attack target and Field ability** command it. No new menu |
| Field abilities | **Each kind a passive and an active one**: the active one is triggered in the mode Binden. The user's examples: Glimmfalter light, the Erzknacker senses ore, the Kiesel-Molch breaks rock, the Fadenfuchs follows traces. Each kind's pair is set with its package; the node Feldgabe strengthens them |
| Gifts that change the world | **Like the owner's own tool**: a field ability that removes ground or props works as its owner's dissolve: lasting, the matter goes to the owner, plot protection and trust apply, and it costs energy as dissolving does. The companion only takes work off the player |
| At 0 health | **Exhausted, never dead** (as `EnduringVitals` today): the companion pulls back behind the player, takes no damage and recovers after a while; food heals it at once |
| Tamed hostile kinds | **Allies without a night form**: companions and residents keep their day form at night and may enter plots (wild hostile creatures avoid plots); a released creature is wild again and follows the normal rules |
| Extras | **Names** (validated like player names, [coop-and-servers.md §10.3](coop-and-servers.md); shown at the bar and in the Dämmerkodex), **release** at the rift core (asked first, not undoable), **petting** (E on the own companion: a short clip, heart pixels, a little trust), **tricks** on command (sit, turn; with A5's emote wheel). After the alpha release: **equipment** for companions, the user's own addition; it touches the rule "no items, no slots" ([resources.md §5](resources.md)) and is designed then |

### 1.3 Residents and the plot

| Topic | Decision |
|---|---|
| Where stored creatures live | **Visibly on the catcher's plot**: they roam and rest there; outside only the active companion goes along; a stored creature is swapped in at the rift core |
| Homes | **One home per resident**: every resident needs a fitting home on the plot, a new furnishing piece per way of life (nest, burrow, pond, ember hollow, snow den); the homes limit the residents. From A7.5 the villages' companion care teaches them, known from the start until then (user 2026-10-18, [villages-and-npcs.md §3](villages-and-npcs.md)) |
| Without a home | **It waits in the tool**: a creature without a free home (no plot yet, or its home or the core removed) waits in the rift tool without a body in the world, at most three (start value); with every waiting place taken, a new catch is refused with a note. A gift needs a free home or waiting place at the receiver. No creature is ever lost |
| What residents do | **Their passive field ability on the plot** (Glimmfalter light the base, the Erzknacker shows ore nearby); production (loosening beds, bringing water) comes after the alpha release with farming |
| While the owner is away | Residents act and grow **only while their plot is simulated** (a player nearby); otherwise they rest, like the world in its idle pause |
| Ownership in co-op | **Personal, can be given**: a companion belongs to its catcher (personal like level and matter); every player has one active; a stored creature can be given to a co-op partner at the own rift core |

### 1.4 Food and juveniles

| Topic | Decision |
|---|---|
| Food | **A new matter "Futter"** in the matter memory. In the Alpha it comes from **plants**: berry bushes, seed grass, mushrooms and water plants carry fruit that is **harvested, the plant stays**, and the fruit grows back (start value: one game day); dissolving the plant itself removes it for good like other props (wood, fibre). Water plants are only harvested. The input that harvests is set with its package |
| Fishing | **With the rift thread, after the alpha release**: the thread is cast into water, a short pulling game follows, and the catch becomes food. Until then food comes from plants |
| What food does | Juveniles grow by **experience, time and feeding** (new-creatures-brief.md); food also builds **trust** in a wild creature (it holds stiller, the loops get easier) and **heals** an exhausted companion at once |

## 2. Binding for the build

- **Authority.** Catching runs on the host: loops are intents, the host
  checks each loop's geometry round the creature and decides the bond, the
  breaks, the energy, the right of the catching player and the result.
  Companions' commands, field abilities, exhaustion and recovery, feeding,
  growth and the residents' passive effects are host state too, independent
  of sprites and clips (CLAUDE.md code standard 4; creature-architecture.md
  §4).
- **Saved state.** Companions and residents are per-player state saved with
  the world: owner, kind, identity, name, home, waiting place and a
  juvenile's growth. The single companion slot of today's save becomes a
  list; the schema change is asked when it is built, never migrated
  silently. Residents are owned entities kept with the world, unlike wild
  creatures, which rebuild from their seed when a chunk unloads; a caught
  spawn place gets a new identity when it fills again, so no wild copy of a
  caught creature appears.
- **Transient state.** A wild creature's trust, the bond of a running catch
  and the right to it are host state that is never saved.
- **Homes** are structure pieces on the plot (the furnishing ring, with the
  protection and trust rules of furniture). Removing a home or the core
  sends its residents to the waiting places.
- **Food** is a matter (`MaterialRegistry`); harvested fruit is per-plant
  state that grows back and is kept apart from dissolving, which removes a
  plant for good as today.
- **Names** are validated on the host like player names.
- **Performance.** Residents and companions enter through the shared body
  entry and the creature libraries' lifetime ([performance.md](performance.md)
  section 8); a plot full of residents is read once in the final performance
  test like every scene.

## 3. Open (asked in their package)

Values: loops per kind and level, energy per loop, the trust and growth
rates, the fruit's regrowth, the waiting places, the right's limits. Each
kind's passive and active field ability, its home's look and cost, and
which plants carry food (with the creature and prop packages). The input
that harvests and the gamepad mapping of the Binden entries. The
Dämmerkodex texts and the chapter "Gefährten". Fishing and companion
equipment after the alpha release; the equipment's frame (imprints instead
of items) and riding the active companion are in
[after-alpha.md](after-alpha.md) (user 2026-10-18).
