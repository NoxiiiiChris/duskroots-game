# Open work — 2026-10-03

The ordered plan with status, exit criteria and the open questions per phase
is the roadmap [alpha-plan.md](../../Documentation/alpha-plan.md) (the user's
page with notes: `~/Desktop/Duskroot-Roadmap.html`). This list only names
what is open right now.

- A4.8 depth, water and caves: in progress (session "Build phase A4.8 Depth
  and water"); cave mockup questions open.
- A4.9 the rest of the magic and ash biomes: next, mockups first.
- World props batch 1 (ruins and nature fillers): in main since 2026-10-02.
  Follow-up done 2026-10-04: the existing rocks are recoloured to the ruins'
  stone (see the rock recolour bullet below). Stone steps on the plaza are
  done (2026-10-02), with stone dust under the feet and no trudging on the
  paving in snow and swamp (user 2026-10-02).
- Plants for the bare biomes (stone, snow, desert, ash): in main since
  2026-10-04. Follow-ups, not started: the plant rustle and the ember crackle
  (sound backlog).
- Basalt and slag props for the ash fields (volcanic set, `volc_*`, 21
  sprites, 2026-10-03/04): in main since 2026-10-04 (fast-forward on the
  user's word; package commits eac800dd1 and 6c8e2e1c8; backup bundle
  `~/Desktop/Duskroot_Archive/2026-10-04_main_before_volcanic_set.bundle`).
  Decided 2026-10-04: dissolved basalt columns yield the material basalt
  (catalogue field `matter`, read by `MaterialRegistry.prop_yield`; slag and
  all other rocks keep yielding stone); glowing slag gets a quiet ember
  crackle and the spatter cone a quiet vent hiss (decided, not generated and
  not wired yet, sound backlog). Prop stage size check done 2026-10-04 (game
  start released): the seven props read at factor 1.00 (the cone 1.01), all ok,
  the embers glow at night (`artifacts/prop-stage/volcanic_day.png`,
  `volcanic_night.png`, `volcanic_sizes.txt`). Open: the cover check and the
  in-game look in a real world. Decided 2026-10-04: basalt columns stay in the
  ash fields only ("Nur in der Asche"; the open point is closed).
- Basalt rock set for the ash fields' cliffs (a terrain change, commit
  4169300a9): merged into main 2026-10-04 by fast-forward ("Gleich, nach Doku +
  Gedächtnis"; backup bundle
  `~/Desktop/Duskroot_Archive/2026-10-04_main_before_basalt_cliffs.bundle`).
  The natural cliff walls of the ash fields take rock set 6 "basalt"
  (`TerrainCliffRelief.ROCK["ash"] = 6`, a seventh `ROCK_TONES` row, scale 1.5
  like the mountain set; before, ash walls used the mountain stone set). User
  decisions 2026-10-04 on the mockups: "A: Blockform" (the column form and the
  glowing joints, "Nein", were built switchable and deleted). Ledges of ash
  cliffs no longer show green moss: new cover set 9 "ash ground". The cliff
  stage tool gains `--ash`. Checked on the cliff stage only (geometry and
  collision unchanged); open: the look in a real world (no game start
  released). The user handed a terrain generation requirement to the A4.8
  water look session; that session knows about this cliff change.
- Old rocks in the ruins' stone tone (rock recolour, 2026-10-04): merged into
  main 2026-10-04 with the whole branch state ("Passt, jetzt in main", "Ja,
  alles in main"; fast-forward; main had moved with the Rifthollow locomotion
  rework, so main was merged into the branch
  `claude/reverent-stonebraker-7154da` first, merge commit 54b208d96; package
  commit 0205b69d0; backup of the old sprites
  `~/Desktop/Duskroot_Archive/2026-10-04_rocks_before_recolour/`; backup bundle
  of the old main (7469c1d3f) `~/Desktop/Duskroot_Archive/2026-10-04_main_before_rock_tones.bundle`). User
  decision on a mockup: "C: voller Ruinen-Ton" where the ruins are blue-grey:
  `bp_rock_*` and the stone of `bp_crystal_*_snow` take the ruins' stone
  (`RUIN_STONE` (100, 114, 148) in `world_props.py`) under the caps moss, swamp
  and snow; sand and bare keep the game's stone tones. 127 sprites rebuilt,
  colour only. Magic rocks and flame crystals (commit 18dfb4be1, merged into
  main 2026-10-04; user 2026-10-04 "Ja, mit violettem Moos" on
  the mockup `artifacts/rock-recolour/mockup_rocks_magic_v1.png`): the magic
  biome's rocks get their own sprites, `bp_rock_{02,20,25}_magic` and
  `bp_crystal_*_magic` (13 registry entries, 39 sprite files), in the ruins'
  blue-grey stone with the violet moss cap (`CAPS["magic"]`, (98, 80, 163)); the
  `*_bare` entries lose the magic biome; weights unchanged; the nine bare
  crystal rocks with a mask carry `crystal_elements` `ash: flame` (user
  2026-10-02), so the ash fields' prisms take the flame element. Registry 1120
  props, catalogue loads headless with 0 errors, seat check none hangs; tool
  rules (partial builds write fresh category weights, `RETIRED = [44]`) in
  `docs/pipeline/README.md`. Open: the in-game look (no game start released).
  The basalt rock set for the ash cliffs followed the same day (see the
  bullet above). The props queue is paused on the user's word ("Pause",
  2026-10-04); open items: the `ground_cover.gd` split, the magic cover check,
  the slag sounds (to generate and wire), the world checks (cover checks of the
  berry bush and the volcanic props, in-game look of the trees, the rocks' new
  tones and the basalt cliffs, the groves after A4.8) and the
  `bp_rock_05_bare` re-run.
- Then A5 co-op core, A5.5 map and compass, A6 progression, A7 creatures,
  A7.5 villages and NPCs, A8.5 visual finish, A9 closed Playtest (Spring
  2027), the final performance test, the alpha release.
- Tracks (lanes in the roadmap):
  - props and world art: the A4.5 remainders (furniture batch 2 and the new
    chest look, batches 3-4, world props, final UI art for the placeholder
    icons), basalt and slag props for A4.9 (built as the volcanic set, in
    main since 2026-10-04, see the bullet above; the basalt rock set for the ash
    cliffs is built and in main since 2026-10-04, a terrain change), seating the 17 existing rock
    sprites (seated 2026-10-02 by a seat step in `world_props.py`, 0 hang, in
    main since 2026-10-02; the prop stage size check passed with factor
    1.00; the stone cover check ran with 48 of 50 passing: `bp_bush_44` fails
    as expected and is being replaced, `bp_rock_05_bare`, untouched, measured
    0 % foot, which looks like a measuring fault and awaits a single re-run
    the user has not released; the owed paving capture ran and is fine), the
    tree rework (A4.9, user 2026-10-02: ten trees, `bp_tree_00`, `01`, `02`,
    `03`, `04`, `08`, `09`, `10`, `17`, `18`, re-rendered with a new crown
    look, approved and checked on the prop stage with factor 1.00-1.02; the
    woodland set is built and in main since 2026-10-02: 17
    self-modelled models (conifers, broadleaf trees, birch, egg and weeping
    tree, palm, bare trees, charred stumps, berry bushes), three turns each
    (0, 120, 240 degrees, never mirrored; user 2026-10-02), 51 sprites `wood_*`,
    `bp_tree_05`, `15`, `16` and `bp_bush_44` replaced, checked without a game
    start only (seat check 45 of 51 seated, 6 to check, 0 hang); prop stage
    size check of the 17 models passed (factor 1.01 to 1.05); the remaining
    GLB trees stay unturned (user 2026-10-02: their models have a front only);
    forest composition (groves) is in main since 2026-10-03 (fast-forward
    to 5eaceda1 on the user's word): trees stand in groves with clearings, per biome decided by
    the user on mockups, one main species per stand, active only in new
    worlds (`WorldDescriptor.GENERATOR_VERSION >= 4`, so dormant until the
    A4.8 branch is merged; density stays as in the mockup, user 2026-10-03,
    looked at again once A4.8 is in); open: the in-world look of the groves
    (after the A4.8 merge or with a released capture), the cover checks of the berry
    bush, a look at the new trees in the game and the `bp_rock_05_bare`
    re-run (starts not released), then (basalt and slag props and the basalt
    rock set for ash cliffs: built, see above) the `ground_cover.gd` split and the magic cover check (the magic
    biome's own rocks, the flame crystals and the rock recolour are merged into
    main 2026-10-04); the audit
    and decisions are in `prop-and-ground-decisions.md`), the replacement
    of the remaining tile-pack assets with own art before A9;
  - ground cover: the ash-field cover (A4.9);
  - creatures and animation: a gamepad binding for the wave emote (key V
    today; later an emote wheel), whether a sleep clip comes (the dead
    sleeping state was removed), the creature re-render for A7;
  - audio: the check at every phase end (open questions for the blows of the
    world-contact work: a prop rustle when props rock, an earth-break sound
    for a dent, a body thud for a thrown creature's landing, a lava sizzle for
    sparks; see the sound backlog); more music from the user;
  - Ancients: Sylvaroth is complete and the TikTok clips 05 and 06 are
    delivered (merged into main 2026-10-02, `556a5708`); Gaiathyr phase 1
    (Blender master) is approved (2026-10-03) and in main, his phase 2 (game
    integration, sounds) is next; the other six Ancients follow one after
    another;
  - promo: clip 03 waits for the user's capture release.
- World contact and locomotion quality (user 2026-10-01; branch
  `feature/actor-world-contact`, merged into main 2026-10-02): WP1 (Sylvaroth locomotion,
  per-foot contact) is committed (`5c11aed1`), WP2 (the shared world contact
  of every mob, `ActorContact`) is committed (`949b9180`, `main` merged in,
  `31414518`) and WP3 (abilities act on the world, `WorldImpacts`: damage and
  knockback, cover and props, terrain, water and lava; Ancients on the test
  stage only) is built on top, reviewed and committed on the branch
  (2026-10-02); all three are merged into main 2026-10-02. Locomotion rework package (user 2026-10-02) in progress, worked figure
  by figure, each figure in its own session with its own questions, review and
  approval: the shared foundation and the Moosling are done and approved
  2026-10-02 (`76d1353b`, branch `claude/charming-yalow-d31da3`); the
  Rifthollow is done, approved 2026-10-03 and merged into main 2026-10-04
  (open choice 2026-10-04: 4 or 6 poses for the walk, the run and the
  trudge, both in runtime v3, switched in the Animation Lab, the user picks
  in the game and the losing set is deleted; still to see in the user's play test: trudging on snow and the swim
  gait's rest after the code review's fix; no game tests before the user
  releases that play test, user 2026-10-04);
  the Fadenfuchs (runtime v2) is done and approved by the user 2026-10-04
  (branch `claude/great-mclaren-a7a115`, not yet merged into main; no Godot
  window in that package by user decision, so still to see in the user's
  play test: the walk in the generated world, the trot on wander legs, the
  pounce's stepped leap, the hop turn out of a rest, landings on steps, the
  one pivot against the old standing position; open audio question to the
  user: own sounds for the fox's hop turn and its gallop, today its step
  sound by distance and the surface's footfall per paw);
  open, in this order: Kiesel-Molch (next, in a fresh session),
  Glutkäfer, Eisschnepfe, Slime (per figure the user is asked how the rule
  reads for it); known limits: a
  gait pair without its own change clip goes through stop and start (Moosling:
  trot to flee), a way less than about 30 degrees off the facing does not
  curve, the mobs not reworked yet keep their per-direction pivot until their
  turn; Rifthollow: trudging was not seen in the game (the snow did not load
  in time on the busy machine; its clips pass every plan check), a standing
  foot moves 29 mm per step on diagonals (sprites rendered at 25 degrees, the
  physics walks the true diagonal), no true walk at 1.9 m/s (a float of about
  50 ms between two steps, the legs are short). Every future mob, character and Ancient is built to the locomotion quality rule and the world contact rule
  from its first version
  ([creatures.md §8.2](../../Documentation/plan/creatures.md)).
  Open points of WP2 (known limits): ponds slow a body but do not count as
  water for the splash (the same as for the player); Moosling and Fadenfuchs
  cannot burn; `MobFooting.HEADROOM` (1.0 m) still assumes mobs no taller than
  the large slime (the 6 m Ancient would pass under a plate); mobs do not
  collide with each other; mobs without jump clips hop with their walk clip.
  Open points of WP3 (known limits): a creature hurt by another creature does
  not fight back (mobs only know the player as a target; offered 2026-10-02,
  not chosen); with a bystander right beside the player a circle blow (stomp,
  wing beat) finds no free side and the creature keeps circling; the slag
  puddle still affects only the player; ponds do not splash; no knockback clip for mobs (they fly
  in their current pose; the fox shows its fall frames from its clip's
  `min_height`); the Ancient does not react to hits while walking; water has
  no ripple shader for blows (particles only); Sylvaroth's blow numbers are
  test values (his fight is designed with the encounter).
  Other open points: a 45 degree facing snap at a walk's start when the way is
  one octant off (no 45 degree turn clip yet); charge has no start or stop
  clips; Sylvaroth's idle, emerge and attacks keep their approved slower beats
  (the user decides later); `CameraTremor` has no settings entry yet
  (accessibility).
- Gaiathyr (the second Ancient; phase 1 approved by the user 2026-10-03 and in
  main; phase 2, the game integration and the 24 sounds, built 2026-10-04 on
  branch `claude/peaceful-shaw-dea9e4`, merged into main 2026-10-04): next
  phase 3 in its own session (state table, canon row, handover of
  Nerevyth). Open points: `ancient_actor.gd` is at 590 lines (split
  with the next addition); the export weighs 127 MB in git; heavy-step variants
  per surface come later with the audio package
  ([docs/pipeline/README.md](../../docs/pipeline/README.md#gaiathyr-ancient-2-phase-1-approved-2026-10-03)).
- Carried over from A4.7, not decided: material warm-up at world start,
  starter reachability for A7 (the ruins as Blender props are built, see the
  world props batch 1 item above).
- Performance: deferred to the final test between the closed Playtest and
  the alpha release
  ([performance.md](../../Documentation/progress/performance.md)).

Older open work (2026-09-23 and before): [history/2026-09-23/03-open-work.md](history/2026-09-23/03-open-work.md).
