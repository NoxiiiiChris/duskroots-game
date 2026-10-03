# Open work — 2026-10-02

The ordered plan with status, exit criteria and the open questions per phase
is the roadmap [alpha-plan.md](../../Documentation/alpha-plan.md) (the user's
page with notes: `~/Desktop/Duskroot-Roadmap.html`). This list only names
what is open right now.

- A4.8 depth, water and caves: in progress (session "Build phase A4.8 Depth
  and water"); cave mockup questions open.
- A4.9 the rest of the magic and ash biomes: next, mockups first.
- Then A5 co-op core, A5.5 map and compass, A6 progression, A7 creatures,
  A7.5 villages and NPCs, A8.5 visual finish, A9 closed Playtest (Spring
  2027), the final performance test, the alpha release.
- Tracks (lanes in the roadmap):
  - props and world art: the A4.5 remainders (furniture batch 2 and the new
    chest look, batches 3-4, world props, final UI art for the placeholder
    icons), basalt and slag props for A4.9, seating the 17 existing rock
    sprites that hang above the ground (A4.9, `contour_seat.py`, user
    2026-10-02), the replacement of the remaining
    tile-pack assets with own art before A9, ruins as Blender props;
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
    awaits the user's review; the other six Ancients follow one after another;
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
  2026-10-02 (`76d1353b`, branch `claude/charming-yalow-d31da3`); open, in this
  order: Rifthollow, Fadenfuchs, Kiesel-Molch, Glutkäfer, Eisschnepfe, Slime
  (per figure the user is asked how the rule reads for it); known limits: a
  gait pair without its own change clip goes through stop and start (Moosling:
  trot to flee), a way less than about 30 degrees off the facing does not
  curve, the mobs not reworked yet keep their per-direction pivot until their
  turn. Every future mob, character and Ancient is built to the locomotion quality rule and the world contact rule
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
- Gaiathyr (the second Ancient; phase 1 built 2026-10-02 on branch
  `claude/amazing-neumann-ff3c25`, not merged, not in the game): open are the
  user's review of the 39 clips and of the look, the start and stop lengths
  (starts 2.4 / 1.8 / 1.0 / 0.8 s, stops 2.4 / 1.8 / 1.2 / 1.2 s follow from the
  planted limbs; the 1.0 to 1.5 s first proposed is not reachable for the slow
  stride and the walk, to confirm with the user) and the merge (only with the
  user's OK). Then phase 2 in its own session: the runtime export,
  `AncientActor` on the test stage, ground contact, blows with test values and
  the sounds (asked, then generated; see the sound backlog); after it the
  documentation and the handover of Nerevyth
  ([docs/pipeline/README.md](../../docs/pipeline/README.md#gaiathyr-ancient-2-phase-1-built-2026-10-02-review-pending)).
- Carried over from A4.7, not decided: ruins as Blender props (mockups
  first), material warm-up at world start, starter reachability for A7.
- Performance: deferred to the final test between the closed Playtest and
  the alpha release
  ([performance.md](../../Documentation/progress/performance.md)).

Older open work (2026-09-23 and before): [history/2026-09-23/03-open-work.md](history/2026-09-23/03-open-work.md).
