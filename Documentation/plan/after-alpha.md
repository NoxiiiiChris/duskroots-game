# Alpha plan — The frame after the alpha release

The frame for riding, farming, companion equipment and the avatars, which
all come after the alpha release, decided by the user in the concept
workshop of 2026-10-18 ("only the frame") and checked by Codex
`gpt-6.1-sol` before it was written down. Only the frame is decided here;
every package gets its own question round when it is planned. What comes
after the alpha release is listed in the roadmap's stage "After the alpha
release" ([alpha-plan.md](../alpha-plan.md)).

## 1. Decisions (user, 2026-10-18)

| Topic | Decision |
|---|---|
| Order | **Riding and the new creatures come first** after the alpha release: the mount package with the twelve creatures and the flying mounts ([new-creatures-brief.md](../domains/entities/new-creatures-brief.md)); the rest of the list follows. Chosen over the resonance system with the avatars, farming, and the dungeons with the other elementals |
| Mounts are companions | **The active companion carries the rider**: a player rides their active companion when its kind is rideable (the grown Firnhauer, the Altkeiler, the Schlickschnapper, the Schlackwühler and the five flying mounts), so riding and a fighting companion exclude each other ([taming.md](taming.md): one active companion). Chosen over a mount called beside the companion and a riding system without caught creatures |
| Flying mounts | **Rare in the wild and hard to catch**: the Moossegler, Nebelwal, Schwelkäfer, Splitterkolibri and Schwebschild live rarely at high places of their element and are caught with Ranger loops like other creatures, the hardest catches of the game. Chosen over a gift of the Ancients and raising them from young |
| Companion equipment | **Imprints instead of items** (this settles the tension of [taming.md](taming.md) "equipment after the alpha release" with "no items, no slots", [resources.md §5](resources.md)): equipment, for instance a saddle or a harness, is a state of the companion like its level, had for matter at the companion care ([villages-and-npcs.md](villages-and-npcs.md)) or at the rift core, and shown as an overlay layer on the creature. Chosen over real equipment items and looks only |
| Riding art (user 2026-10-27) | **Depth image and seat anchor**, so a mount's clips are rendered once: every frame of a rideable kind exports a depth image (from the data pass, no extra render) and a seat anchor per clip, direction and pose (position, depth, pitch, roll, measured on the master like the hand anchors); the game lays saddle and rider at the anchor and draws the mount's pixels in front of them over them, and a tilt picks a pose, never a rotated sprite. The rider's riding poses are rendered **at the mount's density**, so rider and mount are one picture of equal pixels. Chosen over a fixed front mask, riders rendered per mount with the mount as holdout, an anchor alone, and the rider at its own density. **The rider moves by pose classes from the seat's data** (user 2026-10-27, on the Firnhauer's proof): per mount frame the game picks one of a few riding poses, leaned with the seat's pitch, swayed with its roll (both in the rider's own facing) and stretched or sunk in as the seat falls or rises, in steps as fine as the mount moves (5 x 5 x 3); chosen over rider clips per gait. Built first on the Firnhauer ([new-creatures-brief.md](../domains/entities/new-creatures-brief.md), `docs/pipeline/README.md`) |
| The saddle (user 2026-10-27) | **The saddle imprint unlocks riding and lets the rider act in the saddle**: without it a rideable companion is not ridden; with it the rider turns, aims and casts independent of the mount's facing. Its look is **a sprite of its own at the seat anchor** (rendered per direction and tilt step, covered by the depth image), so a mount's own frames stay as approved. Chosen over a saddle layer rendered into every mount clip, a speed bonus and a look only |
| Farming | **Beds with seed matter, and the residents' products**: seeds are a matter from plants (no items), set into beds on the plot (the raised beds of furniture batch 4, [base-and-housing.md §7.2](base-and-housing.md)); crops grow over game days and give matter when harvested (food, fibres, new plant matters); residents help (loosening beds, bringing water, [taming.md §1.3](taming.md)) and give products (frost down from frost creatures, fibres from the Moosling); it all runs only while the plot is simulated. Chosen over transplanting wild plants and beds alone |
| The harvest | **Whoever harvests gets it**, as with wild fruit; on a plot only its owner and trusted players can harvest; a resident's products go to the resident's owner. Chosen over everything going to the plot's owner |
| Avatars | **The frame of [avatars.md §17](avatars.md) stays**; its open points are asked at build time (§17.5) |

## 2. Binding for the build

- Every package of this frame keeps host authority, the headless server,
  serialisable state and the save rules (CLAUDE.md,
  [coop-and-servers.md](coop-and-servers.md)): imprints, crops and products
  are host state, and their overlays and looks decide nothing.
- An imprint is the companion's own state, saved with it
  ([taming.md §2](taming.md)), never a slot or a carried object; riding
  needs the saddle imprint, which comes with the mount package, which comes
  first.
- Every rideable kind is rendered with the riding art above from its first
  export (depth image and seat anchor in every clip); a rider or saddle pose
  set is rendered once per mount kind at its density, never the mount again.
- Crops are per-bed state on the plot and products per-resident state;
  harvesting and collecting are atomic host intents like every matter gain.

## 3. Open (asked in their package)

The mount package: controls, speeds, how flight meets streaming, co-op and
what a mount does in a fight (as the brief says), and what a catch does
while riding (a catch makes the new creature the active companion); the
saddle's design per mount, its tilt steps and the rider's pose classes.
Which other imprints exist and what they do. Farming: the crops and their matters, the
seasons' role (the game has seasons of 28 days), and how a bed's jump to
06:00 counts for growth. Fishing with the rift thread
([taming.md](taming.md)).
