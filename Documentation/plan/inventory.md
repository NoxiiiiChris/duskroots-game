# Alpha plan — Inventory (A4.81)

Decision record and build plan of phase A4.81. Order and status: the
[roadmap](../alpha-plan.md). Every decision here was given by the user
(godot-grill rounds of 2026-10-31 through AskUserQuestion, on the decisions of
2026-10-27); points marked *derived* were laid before the user as a list and
confirmed the same day. Clickable concept: `tools/ui_concepts/inventory/`
(v4, released by the user 2026-10-31).

**This record supersedes** [resources.md](resources.md) §5 ("no items, no slots,
no carried objects", uncapped amounts in the tool),
[qol.md](qol.md) ("fitted to the no-inventory design") and the chest row of
[base-and-housing.md](base-and-housing.md) ("material store ... no items, no
slots"). What those sections say about knowledge, discovery, recipes, sources
and rates still holds; only how amounts are carried changes.

## 1. Decisions

### 1.1 Inventory, stacks, hotbar

| Topic | Decision |
|---|---|
| Size | **24 slots** in a grid of **8 × 3**, **fixed in the Alpha**; the data allows growth, decided after the Alpha |
| Stacks | Raw materials **999**, shapes **99**, pieces and furniture **20** |
| What takes a slot | All 53 materials, essence and water included, shapes, pieces, furniture, food and fish catches (*derived*). **Elements stay energy**, not items. Waiting creatures stay in the tool (taming.md) |
| Hotbar | **8 places on keys 1–8**, a place is a **reference**: it remembers the combination ("Stein · Treppe"), shows the total, stays at 0 dimmed, takes no slot. Supersedes the plan's wording "takes from the hotbar slot" |
| When it counts | **Only in Bauen**; the digits do nothing in the other modes; the wheel turns the places like the band today. **Graben is a fixed place before the eight** and takes none of them. The mode wheel keeps the modes |
| Pick block | Middle click, pad LB+Y: selects the combination if it is on the hotbar, else writes it into the active place; works at amount 0 (dimmed, placing is then refused); unknown materials are refused as today |
| Knowledge | `MatterMemory` keeps what is known (materials, recipes, shapes, lore); amounts move to slots |
| Start of a world | As today (*derived*) |
| Comfort in the first build | Dragging, splitting (right click), merging, **sort**, **shift-click** between bag and chest, **store matching** (replaces the quick-store that keeps 20). Not built: locking slots |
| Opening | **One key: I**; pad Back opens it, holding Back toggles the grid as today (*derived*). F, G and L3 become free |
| The world | Keeps running while the screen is open, like today's panels |

### 1.2 Making things

| Topic | Decision |
|---|---|
| What is made | **Raw material builds** full blocks and lasso strokes as today (2 units per cell). **Shapes, pieces and furniture are made first**, then placed |
| Where | **Anywhere, in the inventory screen.** Crafting and fusion are one part of it; the separate fusion screen goes |
| Costs | **Today's costs**: half 1, stair and slope 2, the pieces and furniture of `StructureAuthority`. The 25 fusion recipes and discovery by combining stay as they are |
| No room | **Refused** in red with its reason, nothing used: the player stands at the panel on purpose |

### 1.3 Breaking, full bag, death

| Topic | Decision |
|---|---|
| Breaking a made part | **The part itself comes back**, nothing lost. A carved shape gives what is left of it as raw material |
| Core, chest (*derived*) | A core returns the part "Risskern" plus its stage costs as raw material. A chest returns itself and its contents |
| Full bag | Everything that does not fit goes to a **found pile (Fundhaufen)** at the spot, built on the echo: anyone may take it, it decays after 1 game day. Breaking never stalls. Also for loot, fish, finds and Ctrl+Z. Taking from a pile or an echo takes what fits, the rest stays (*derived*) |
| Death | **10 % of each stack, rounded down**, goes to the echo: a single part is never lost. Hotbar references and special items stay |

### 1.4 Chests, co-op, special items

| Topic | Decision |
|---|---|
| Chest | **24 slots**, one kind, the same 8 × 3 grid and stack sizes; more storage means more chests |
| Paying | Placing and crafting pay **first from the bag, then from chests on the own plot**; there the hotbar shows the sum of both. Trade and giving pay the same way (*derived*) |
| Ownership | **Per player**, every change decided by the host. Chests shared as today, giving as a small panel with the chest's controls (resources.md §5.2). Echoes and piles are anyone's |
| Keys and story items | **A section of their own ("Besonderes")**: no slot, never lost, never in an echo or pile, not given away. Settles the open point of underworld.md (locked ruins with keys) against resources.md:11 |

### 1.5 Look

| Topic | Decision |
|---|---|
| Layout | One screen: **bag and hotbar always left, right side switches** between crafting, special items and the open chest |
| Style | **Translucent, so the inventory does not get in the way** (user 2026-10-31). No plate: dark glass, a fine **bronze thread** ("A", sheet N2) with the studs and diamonds set again on whole texels, the wheel's chain of sockets as the hotbar, the discs of the atlas. Icons and numbers first; a name appears as plain text without a frame in the panel's bottom line (a framed tooltip was rejected earlier) |
| Glass | Three layers, in true opacity steps, never a raster or dither: **glass 38 %** (default), an **empty compartment 20 %** on top, a **filled one 50 %**. Empty compartments show their rim at half strength |
| Pixelated glass | Behind the panel the world is a **mosaic of 8-pixel blocks**, read only under the panel. It calms a busy ground without going soft. Not a screen filter in the sense of the rule on post-processing: nothing is drawn over the world outside the panel |
| Opacity | **A player setting** (Graphics, group HUD), default 38 % |
| Text | Every text carries the game's dark outline: on bright ground the contrast comes from the outline, not from the glass |
| Motion | Opens in the artefact panels' hard frames |

Why these numbers (computed 2026-10-31, `#cec8b2` on a veil of `#0e1523`, WCAG
ratio 4.5:1 without outline): snow needs 71 %, desert 67 %, bright grass 55 %,
the 95th-percentile pixel of a grass capture 52 %. A glass that thin cannot
carry text alone, hence the outline, the denser wells and the setting. Sources:
[Xbox accessibility guideline 102](https://devdocs.xbox.com/gaming/accessibility/xbox-accessibility-guidelines/102)
(measure against the lowest-contrast part of the background; let players set
the backing's opacity), [NN/g on glassmorphism](https://www.nngroup.com/articles/glassmorphism/)
(a calmed background helps, small text is the weak spot), the
[Godot docs on screen-reading shaders](https://docs.godotengine.org/en/4.5/tutorials/shaders/screen-reading_shaders.html).

## 2. Build plan

Built only after the concept's release (given 2026-10-31), one commit per work
package, Codex gate, push. The packages' tests run per package; the full suite
stays on the user's word and before A9.

### I1 Data

- `ItemRegistry` over `MaterialRegistry` and `BuildCatalogue`: item ids
  `mat:<id>`, `shape:<form>:<material>`, `piece:<kind>`, `furn:<kind>`,
  `key:<id>`; kind, stack size, name, disc. Constant data like its two sources.
- `Inventory`: typed, serialisable, validates what it reads and fails closed;
  `add` returns the leftover, `take`, `count`; one change signal per operation.
  Owned by `DuskrootWorld` per player, next to `MatterMemory`, which loses its
  amounts for new worlds.
- **Two separate gates:** `STATE_SCHEMA` 11 (`duskroot_world.gd:13`) and
  `GENERATOR_VERSION` 7 (`world_descriptor.gd:22`). Earlier worlds use the
  existing path: listed as unsupported and never written, no migration
  (hard rule on saves). Tests prove that a v6 world's files stay byte-identical.

### I2 Intents

- Through `IntentGate`, co-op-ready: move, split, merge, sort, store matching,
  chest transfer, hotbar set, craft, fuse, give.
- One payment: bag, then chests on the own plot, on copies, written together or
  not at all (replaces the amount-only settlement of `world_undo.gd:100` and
  `structure_supply.gd:173-185`). Every refused intent leaves the state
  identical; tested per intent.
- Breaking returns parts (`structure_authority.gd` `_remove`,
  `structure_plate_ops.gd:144-159`); undo works on item deltas; overflow to the
  pile. Terrain strokes keep "builds as much as possible".
- Every source of amounts moves over: dissolving, props, finds, fragment and
  fish and elemental drops, fusion, core stages, trade hooks.

### I3 UI

- `InventoryScreen`, an `ArtefactPanel` on the tool layer; `InventoryGlass`:
  a `BackBufferCopy` of the viewport before the panel and a canvas shader
  reading `hint_screen_texture` with `filter_nearest` and UVs snapped to the
  8-pixel blocks, tint and opacity as uniforms. Pattern picked over a
  mipmap blur: blur goes soft against the pixel art, and Compatibility's mipmap
  chain would have to be proven first. Alternative kept: plain tint, if the
  read proves too dear in the one performance test. The glass is drawn only
  while the screen is open.
- The rims enter `assets/runtime/ui/inventory/v1` through
  `tools/ability_icons/inventory_parts.py` on `parts_export` (index, hashes,
  dated backup) **after the user's review in the game**; art integration
  fails closed.
- The hotbar on the tool layer replaces the band in Bauen; keys `hotbar_1`–`8`,
  `inventory` rebindable (input changes requested by the user; movement and
  physics untouched). Setting in the HUD group, as `HudScaleSettingsAdapter`
  binds sizes today.

### I4 Chests and piles

- Structure region codec v4: a chest is `{slots: [...]}`, echo and pile are
  stack lists with `expires`; `StructureSupply` over stacks. Keeps
  `may_build` as the rule for taking.

### I5 Old ways out

After a usage check (graph and search): the matter list on G and L3, the band's
catalogue entries, `FusionPanel` as a screen, the chest's strip of the player's
matter, wheel persistence of the band, amount refunds. Tests moved with them; a
test that is outdated is deleted.

### I6 Phase end

Docs (`resources.md`, `taming.md`, `villages-and-npcs.md`, the persistence ADR
where they name amounts, `base-and-housing.md`'s doc drift: 2 units per cell,
chest rows), the audio check against `sfx-backlog.md` (open sounds are asked),
merge on the user's word.

## 3. Exit criteria

- Old worlds stay listed and are never written; the new world version saves and
  loads exact, the hotbar included.
- Headless tests of the registry and every intent; a refused or failed intent
  rolled back whole.
- Glass, thread and text readable on snow, desert, grass and at night in the
  game, reviewed by the user at real size.
- The user's play test of inventory, hotbar, crafting and chests.
