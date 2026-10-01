# Open work — 2026-10-01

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
    icons), basalt and slag props for A4.9, the replacement of the remaining
    tile-pack assets with own art before A9, ruins as Blender props;
  - ground cover: the ash-field cover (A4.9);
  - creatures and animation: a gamepad binding for the wave emote (key V
    today; later an emote wheel), whether a sleep clip comes (the dead
    sleeping state was removed), the creature re-render for A7;
  - audio: the check at every phase end; more music from the user;
  - Ancients: the teasers, models last; Sylvaroth's stage integration awaits
    the merge OK, then the TikTok clip 05 shot on the stage (only the Ancient
    visible); the other seven Ancients after that;
  - promo: clip 03 waits for the user's capture release.
- World contact and locomotion quality (user 2026-10-01; package 1 is built on
  `feature/actor-world-contact`, not merged): WP2 the shared world contact for
  the player and every existing mob (ground, collision, edits, surface sound
  and particles, water and lava, steps and falls, companion teleport only at a
  far distance) with a pixel-identity check of every approved character; WP3
  abilities acting on the world (Ancients on the test stage only); then the
  same locomotion quality for the other seven Ancients and for all mobs and
  characters ([creatures.md §8.2](../../Documentation/plan/creatures.md)).
  Open points: a 45 degree facing snap at a walk's start when the way is one
  octant off (no 45 degree turn clip yet); charge has no start or stop clips;
  Sylvaroth's idle, emerge and attacks keep their approved slower beats (the
  user decides later); `CameraTremor` has no settings entry yet
  (accessibility).
- Carried over from A4.7, not decided: ruins as Blender props (mockups
  first), material warm-up at world start, starter reachability for A7.
- Performance: deferred to the final test between the closed Playtest and
  the alpha release
  ([performance.md](../../Documentation/progress/performance.md)).

Older open work (2026-09-23 and before): [history/2026-09-23/03-open-work.md](history/2026-09-23/03-open-work.md).
