# Open work — 2026-10-03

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
  - Ancients: the teasers, models last; the TikTok clip 05 shot on the stage
    (only the Ancient visible) after the user's release; the other seven
    Ancients after that;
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
  Rifthollow is done and approved 2026-10-03 on branch
  `claude/practical-vaughan-4f0ada`, its merge into main awaits the user's OK;
  open, in this order: Fadenfuchs (next, in a fresh session), Kiesel-Molch,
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
- Carried over from A4.7, not decided: ruins as Blender props (mockups
  first), material warm-up at world start, starter reachability for A7.
- Performance: deferred to the final test between the closed Playtest and
  the alpha release
  ([performance.md](../../Documentation/progress/performance.md)).

Older open work (2026-09-23 and before): [history/2026-09-23/03-open-work.md](history/2026-09-23/03-open-work.md).
