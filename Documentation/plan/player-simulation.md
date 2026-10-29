# Player simulation plan: ready for co-op without a change in feel

**Removed on 2026-10-13** (user: "Dieses Animation lab, welches über f6 zu
erreichen ist, wird restlos entfernt. Ebenfalls dieses komplette debug
menu."): the Animation Lab and with it the body's showcase state
(`showcase_active`, `showcase_clip`, `PlayerScriptedMoves.open_showcase` /
`close_showcase`) and its check in `test_scripted_moves`. The golden record
was compared unchanged first (every row and transition equal); its head
then lost the flag's name. What this page says of the showcase below is the
state of 2026-10-10.

State of 2026-10-10. Branch `feature/player-simulation` (worktree
`.claude/worktrees/player-simulation`), from `main` at `4f246f70f`.
**Built on that branch on 2026-10-10: P0 to P6 and P8; of P7 only the
written list.** Each package's "As built" note says what differs from the
plan. The user played the branch and released the merge into `main` the
same day; `main` (the rift passage, Rifthollow runtime v5) was merged into
the branch first, and the golden record's head rewritten for v5 with the
user's release (every row and transition unchanged). Source: the code audit of 2026-10-09
(`Claude outputs/audit-2026-10-09.md` in the main checkout, areas gameplay,
presentation-core, architecture, Codex B). The plan was checked against the
code by Codex (CLI, read-only) on 2026-10-10; its corrections are worked in
and the lines below were read again (they are the lines of `4f246f70f`;
the packages have moved them). P1 settled that the body's movement repeats
exactly in a headless run with `--fixed-fps 60`.

## 1. Goal and limits

Goal: the player body, the actor identity and the authority tick are shaped
so that A5 (co-op core) can add a second player without rewriting them, and
`player.gd` meets the 600-line rule.

Binding limits:

- **The feel of movement does not change.** Physics, movement and input are
  only restructured; every package that touches them proves an equal
  trajectory (P1) and passes the focused checks its section names. This plan
  needs the user's explicit release for touching movement and input code; it
  is asked once at the start.
- **The co-op movement decision stands** (`Documentation/plan/coop-and-servers.md`,
  user 2026-09-28): the client moves at once with unchanged movement and
  physics, the server checks plausibility. A remote player's body is never
  simulated from input; nothing here builds prediction, server-side movement
  or the plausibility check.
- **Saves.** The save format keys the player as `"local"`
  (`duskroot_session.gd:75-81` accepts exactly one player with that key).
  This plan changes no save key, writes no converted save back and migrates
  nothing. One thing it only reports to the user, never settles:
  `save_schema.gd:13-31` already converts schemas 6 and 7 on load. The
  world migration is settled (`coop-and-servers.md` §10.2, user
  2026-10-14): only on command, after a verified backup, never silently.
- Not in scope: transport, Steam, replication protocol and timing, the
  remote body's contacts, chat, the respawn screen, the rift tool's own
  input (a local tool whose effects already go through authority intents;
  its input priority must stay as it is, `rift_tool.gd:212-236`).
- Existing code is not retyped; new code is typed and gets a `class_name`.

## 2. What is in the way (verified)

| # | Finding | Where |
|---|---|---|
| F1 | The body polls the global `Input` in its movement tick and for the sprint wish | `gameplay/player.gd:887`, `:595-596` |
| F2 | The base polls `Input` for leaving a bed, a seat and a ladder and for climbing; the ladder reads a just-pressed jump | `gameplay/base_controller.gd:353`, `:426`, `:463`, `:484` |
| F3 | Jump and sit arrive as events: direct calls from the app's `_unhandled_input` | `presentation/app.gd:481-523` (`:505`, `:523`) |
| F4 | The actor id is the literal `"local"` 64 times in 20 files under `game/scripts`. The uses differ in kind: the authority creates the player (`duskroot_world.gd:29-35`), the transport's host id (`duskroot_transport.gd:43-55`), the save check (`duskroot_session.gd:75-81`, `:303-305`), tool and base intents, UI lookups, position lookup (`app.gd:331-337`), damage (`world_impacts.gd:40`, `:144-158`, one stored player `:52-63`, `:94-99`) | `grep -rn '"local"' game/scripts` |
| F5 | The authority's work for the player runs in a presentation node that needs `app`: clock, position report, autosave and day change in `_process` (`:112-128`), and stamina, effects, lava damage and the timing of defeat in `_physics_process` (`:175-203`). Saving flushes terrain edits through `app.spaces` (`:265-293`) | `presentation/duskroot_session.gd` |
| F6 | The body's physics is switched by three other files and by the body itself for scripted moves; its controls by three files; the app also disables processing as a whole for the pause | physics: `app.gd:248`, `:452`; `world_spaces.gd:254`, `:311`; `base_controller.gd:248`, `:265`, `:275`; `player.gd:702`, `:731`. Controls: `app.gd:249`, `:763`, `:804`; `world_spaces.gd:255`, `:283`; `artefact_panel.gd:98`, `:109`. Pause: `app.gd:280-285` |
| F7 | The body's condition is about twenty booleans with several writers. Some are phases that exclude each other (jump wind-up, jump, landing; fall, fall landing; step hop, step land), others combine and have other owners (sitting, scripted, showcase, action lock, wedged, the status body's shove and stagger, fate, tumble). `PlayerStrike` writes `action_locked` and the velocity and clears the lock in its cancel window | `player.gd:123-168`, `:622`, `:691`; `player_strike.gd:49-65`, `:69-95` |
| F8 | `player.gd` has 1105 lines; `_physics_process` runs from line 883 to 1032 and its order matters: strike before the movement block, shove after easing, then collisions, fall, sprite priority | `player.gd:883-1032` (order: `:894-925`, `:943-1018`) |
| F9 | The body has no headless motion test; 22 capture scripts set its position themselves, which proves nothing about movement | `game/tests/capture*.gd` |
| F10 | The save boundary returns localised text from the authority side: the migration (`save_schema.gd:15`, `:29`) and the save system's errors (`save_system.gd:19-42`, `:108-109`). Validation itself returns a bool | as named |

What already fits: the authority `DuskrootWorld` takes a `player_id` in
every call and has `add_player`; `DuskrootTransport` maps peers to actors;
the helpers `PlayerStride`, `PlayerClips`, `PlayerSeat`, `PlayerFate`,
`PlayerTumble`, `PlayerFall`, `PlayerAirPoses`, `PlayerStrike` show the
extraction pattern.

## 3. Packages

One commit each; per package the affected suites, the trajectory check and
the focused checks named. The full suite runs once at the end of the plan.

### P0. Release and coordination

Ask the user in one batch (section 4). Read the sessions list for work on
`player.gd`, `app.gd`, `duskroot_session.gd`, `base_controller.gd`: the
movement package (swim, ledge pull-up, glide; planned before A5), the menu
codex (A4.95) and `feature/perf-streaming` touch some of them.

### P1. Trajectory test (the net under everything else)

`game/tests/test_player_motion.gd`, headless.

Stage, cheapest first: fixed colliders (flat ground, a step within the
step-up height, a ledge, a wall) and a small `WorldRoot` subclass that
answers gait and water level explicitly (a bare `WorldRoot` gives gait `""`
and water `NAN`, `world_root.gd:41-49`). The body needs a scene tree and a
physics world (capsule, rays, `move_and_slide`: `player.gd:195-209`,
`:315-329`, `:943-948`), `read_ground(world)` in the app's cadence
(`app.gd:418-434`) and its real assets, because clip phases and speeds come
from `AssetCatalog` (`player.gd:228-270`, `:544-546`, `:857-864`,
`:1050-1068`). The project has no autoloads. A generated-world case is added
only for behaviour this stage cannot show, and is named as such.

Sequences, per physics tick: walk the eight directions, sprint, stop, jump
standing and running, sprint jump, walk off the ledge (light and heavy
fall), step up, sit and stand, run into the wall, a strike while moving.

Input before P2: held movement and sprint through `Input.action_press`
and `action_release`; **jump and sit as events**, delivered where the app
handles them (an `InputEventAction` through the viewport, or a call of the
app's handler at the same point of the frame), because polling presses do
not reach `app.gd`'s `_unhandled_input`.

Record: spawn, tick count, tick rate, collision shapes and asset version in
the fixture's head; per tick the position, velocity, `facing`, the phase
flags and the clip name; the transitions as their own list. A tolerance per
field.

Acceptance:
- Two runs of the unchanged code give the same record. If they do not, say
  so and narrow the record (positions at marked ticks, the order of
  transitions) until they do; report what was narrowed.
- The golden record is kept in `game/tests/fixtures/`. It proves repeatable
  behaviour on this stage, not equality with live play; the play test at the
  end of the plan stays necessary.

As built (2026-10-10): `game/tests/test_player_motion.gd` on the stage
`tests/fixtures/motion_stage.gd`, in the real app (`motion_stage_app.gd`),
28 sequences, 3700 ticks, 326 transitions; the golden record is
`tests/fixtures/player_motion_golden.json`. Two records of the unchanged
code were byte-equal; nothing was narrowed. The run needs
`--fixed-fps 60` (one physics tick per frame, so the sprite's clips step
with the body); the test measures the frames and fails without it. Since
the global physics rate is 30 Hz (user 2026-10-27, `PhysicsRate`,
`performance.md` §10) the player's body steps twice in a tick
(`PhysicsRate.player_steps`, user 2026-10-27: its movement stays the
released one), and the record is compared with the developer switch back to
60 ticks (`-- --physics-60`): it proves the body's steps unchanged. The
clip layer's random idle variants get a fixed seed. A strike is started
on the body (the stage has no rift tool); the stage has no base either:
`tests/test_scripted_moves.gd` covers bed, ladder, panel, menu, respawn
and the showcase on a test world. A deliberately shifted record (2 mm in
one row) fails the test.

### P2. The player's intent

Pattern (godot-prompter `input-handling`, `player-controller`): input is
gathered in one place and handed on as data; rejected: the body polling
`Input` (today), and a signal per action (the order inside a tick becomes
implicit).

The tick contract, written down before any code:
1. Event edges (jump, sit) are collected when they arrive; an edge between
   two physics ticks is queued once, repeats are ignored.
2. At the start of a physics tick the held movement and sprint are sampled
   once into one immutable `PlayerIntent` together with the queued edges.
3. That same intent serves, in today's order, the session's sprint charge
   (`duskroot_session.gd:184`), the base (`base_controller.gd`) and the
   body. The ladder's just-pressed jump (`:463`) reads the edge of this tick.
4. Edges are consumed once, at the end of the tick, whether or not anything
   used them (today a press that nothing accepts is lost as well; confirm
   this in the code before fixing the rule).
5. The rift tool's input priority is unchanged (the sit and chord handling
   of `rift_tool.gd:212-236` still decides first).

Parts: `PlayerIntent` (typed data), `LocalPlayerInput` (the only reader of
movement input on this machine), the body, the base and the session reading
the intent.

Acceptance: no `Input.` in `player.gd`, no movement or jump `Input.` in
`base_controller.gd`; the golden record of P1 is unchanged when the test
feeds the same sequences through the event adapter; a focused check that a
jump pressed on a ladder still leaves it.

As built (2026-10-10), three points differ from the contract above, each
to keep today's behaviour:
- The base runs per drawn frame (`base_controller.gd` `_process`), not per
  physics tick. It reads the held movement and the jump key's press through
  `LocalPlayerInput.move()` and `jump_just_pressed()` at its own moment, as
  before; it does not read the tick's intent (an intent would miss a press
  in a frame with two ticks).
- Presses are not merged: two presses between two ticks were two calls
  before (two sit presses sit down and stand up), so the queue keeps both.
- The presses act at the start of the next physics tick instead of at the
  moment of the event: at most one tick (16 ms) later. Within one frame a
  press and a tool click now resolve in tick order, not in event order.
`LocalPlayerInput` is a child of the body it feeds and runs before every
other node's physics tick; the session's sprint charge reads the intent
through `Player.wants_sprint()`.

### P3. The actor id from one source

First an inventory in this document: each of the 64 uses with its kind
(authority setup, transport, save check, intent, UI lookup, body lookup,
damage). Then:

- The body carries the actor id it was given (`Player.actor_id`); the id of
  this machine's actor comes from the session. In A5 it will come from the
  authenticated session binding; here it is still the single player.
- Gameplay and presentation code asks the body or the session instead of
  writing the literal; `WorldImpacts` damages the actor of the body it hit.
- Left as they are and listed as A5's work: the authority creating
  `"local"`, the transport's host id, the save check and every saved key.

Acceptance: the inventory names every remaining literal and why it stays;
`test_load_job`, `test_cave_travel` and the suites of the touched panels
pass; a save written before the package loads byte-equal state after it.

Inventory as built (2026-10-10; 67 uses in 21 files at the start, counting
`WorldImpacts.LOCAL` and the two id prefixes `"local:..."`).

One source: `DuskrootSession.actor_id` (a single player's is
`DuskrootSession.SOLO_ACTOR`). The app gives it to the body
(`Player.actor_id`); the rift tool asks `RiftTool.actor()`.

| Kind | Where | Now |
|---|---|---|
| Authority setup | `duskroot_world.gd:34` creates the player | literal stays (A5) |
| Transport | `duskroot_transport.gd:54` host id | literal stays (A5) |
| Save check | `duskroot_session.gd` `open` and `load_session`: exactly one player keyed `"local"` | literal stays: it is the saved key |
| The source | `duskroot_session.gd` `SOLO_ACTOR` | the one new literal |
| Session's own calls (16) | position report, entity, effects, vitals, sprint charge, stamina, lava, fall damage, rest, new world's element, hurt and heal numbers | `actor_id` |
| Tool and base intents (12) | `rift_tool.gd`, `rift_tool_stroke.gd`, `base_controller.gd` (intent actor and id prefix, undo) | `RiftTool.actor()`, `app.player.actor_id` |
| Tool lookups (10) | `rift_tool*.gd` (matter, chest stock, plot, core owner, energy, level), `mode_wheel_hud.gd` | `RiftTool.actor()` |
| Base (7) | defeat, echo, bed, respawn core, home regen, rest, all asleep | `app.player.actor_id` |
| UI lookups (13) | `fusion_panel.gd`, `core_panel.gd`, `chest_panel.gd`, `duskroot_hud.gd`, `animation_showcase.gd` | `app.session.actor_id`, the HUD its body's |
| Body lookup (2) | `app.gd` edit authority's actor position, trace reading | the body's `actor_id` |
| Damage (4) | `world_impacts.gd` (the const `LOCAL` is gone) | the actor of the body it hit |
| Mobs (4) | `slag_puddle.gd` (the body in it), `mob_director.gd`, `fragment_spawner.gd` (drops) | the body's `actor_id`; drops go to `MobDirector.credited_actor()` |

Still single-player, for A5: a drop is credited to the one player the mob
director knows, not to who fought; `WorldImpacts` and `SlagPuddle` know one
body; `BaseController._all_asleep` compares with this machine's actor.

### P4. Owners for the body's stillness

Two independent sets of reasons on the body, because blocking input still
lets gravity, status and animation run (`player.gd:883-1032`) while
suspending physics stops all of it:

- **input blocked** (menu, a panel, loading, between spaces) replaces the
  `controls_enabled` writes;
- **physics suspended** (loading until the ground is verified, between
  spaces, respawn, a scripted move) replaces the `set_physics_process` calls,
  the body's own in scripted moves included.

Each writer of F6 keeps its moment and gets a named reason; overlapping
reasons release independently. Reset and teleport are stated per reason. The
pause through `process_mode` (`app.gd:280-285`) stays as it is.

Acceptance: no direct write of either from outside the body; the golden
record is unchanged; focused checks for a panel opened while moving
(`artefact_panel.gd`), travel between spaces (`test_cave_travel`), a bed and
a ladder (scripted moves), the loading start.

As built (2026-10-10): `PlayerStillness` (`player_stillness.gd`) holds both
sets; its head lists every reason with its owner and its span.
`Player.controls_enabled` is read-only for the game and keeps a setter for
stage scripts (captures). Two behaviours changed, both where two owners
overlapped and the last writer used to win:
- A panel left open under the pause menu still blocks the input after
  "resume", until it closes (before, resuming handed the controls back
  with the panel open).
- A death during a scripted move (on a ladder, in a bed) now ends the
  scripted hold with the reset; without a bed or a core the body's physics
  stayed off before.

### P5. The body's condition, written down and then tidied

No single mode value: the flags do not all exclude each other (F7).

1. Classify every flag in this document: phase of jump, phase of fall, phase
   of step, or an independent condition with its owner.
2. Write the transitions and the interruptions as invariants with their
   code lines: what a strike cancels, what a hurt or a shove interrupts,
   what a reset clears (`reset_local_animation_state`, `player.gd:742`),
   which conditions may hold together.
3. Only then give each group of excluding phases one value (pattern,
   godot-prompter `state-machine`: enum-based inside the helper that owns
   the phase; rejected: node-based states, which hide the data and add tree
   work for one body). Independent conditions stay flags.

Acceptance: the golden record is unchanged; one focused check per written
invariant that can be driven on the stage (strike cancel, hurt during a
landing, reset during a jump).

As built (2026-10-10). Functions are named instead of lines, which P6 moves.

Classification:

| Flag | Kind | Owner |
|---|---|---|
| `jump_active`, `jump_windup`, `jump_landing` | phase of jump: `PlayerPhases.Jump` NONE, WINDUP, AIR, LANDING (`jump_phase`) | the body's tick and `start_jump`; `PlayerAirPoses.jump` ends the landing |
| `fall_active`, `fall_landing` | phase of fall: `PlayerPhases.Fall` NONE, FALLING, LANDING (`fall_phase`) | `update_fall_state`; `PlayerAirPoses.fall` ends the landing |
| `step_hop_active`, `step_land_active` | phase of step: `PlayerPhases.Step` NONE, HOP, LAND (`step_phase`) | `step_up` and the tick; `PlayerAirPoses.step` ends the settle |
| `fall_heavy`, `jump_state`, `jump_motion`, the timers | data of a phase, no condition | with their phase |
| `sitting` | independent | `toggle_sit`, `PlayerSeat` |
| `scripted` | independent | `begin_scripted` .. `end_scripted` (BaseController) |
| `showcase_active` | independent | the animation showcase |
| `action_locked` | independent, three writers | a tool action's clip, `PlayerStrike`, a scripted move |
| `strike.active` | independent | `PlayerStrike` |
| `wedged`, `move_input` | derived every tick | the tick |
| stagger, shove, speed factor | independent | `PlayerStatusBody`, read from the authority's effects |
| fate (death, arrival), tumble | independent | `PlayerFate`, `PlayerTumble` |
| input blocked, physics held | independent | `PlayerStillness` (P4) |

The old flag names stay as read-only views of the phase values; nothing
writes them.

Invariants (each with a focused check where the stage can drive it):

1. Within a group the phases exclude each other by construction. The three
   groups are not one value: a jump may start in a fall's landing or on a
   step, and both hold until `update_fall_state` of the same tick clears
   the fall (a jump or a hop ends a ledge fall; clearing a running fall also
   clears the step, as before).
2. A jump is refused while the input is blocked, the action is locked, the
   body sits, the showcase is open, the body is staggered, a jump phase
   runs, the cooldown runs, or the body is not grounded (`start_jump`).
3. A strike starts only on the floor, in no phase, not sitting, not
   scripted, not staggered. It holds the body (action lock, no ground
   speed) until its cancel frame; from there held movement or the next
   strike ends it, and a jump or a sit that takes the sprite ends it too.
   Checked: the hold against a held key and a jump, the cancel by
   movement, the end by a jump.
4. A hurt is a gesture over the figure: it changes no phase and does not
   show while a phase, a sit or a lock owns the sprite. A shove adds to the
   velocity after the easing; a stagger blocks movement and a new jump but
   ends no phase. Checked: a hurt during a landing.
5. Sitting needs the floor and no jump phase; movement stands up; a tool
   action, a scripted move and a tumble end it. Never together with a
   phase after a tick (checked on every tick of the record).
6. A reset (`reset_local_animation_state`) ends every phase, the sit, the
   scripted move and its hold, the showcase, the lock, the strike, fate and
   tumble, and zeroes the velocity; the body then falls as any body in the
   air. Checked: a reset during a jump.
7. Opening the showcase ends every phase, the sit and the strike and stops
   the body; a tumble ends a jump's landing and the fall phases.

### P6. Split `player.gd` by responsibility

Before each extraction, name in the commit what the part reads and writes
and where it sits in the tick's order (F8). Presentation first, movement
last:

1. glow, rift light and element particles (about lines 347-540)
2. contact shadow and occlusion outline (315-345)
3. idle breathing (866-881)
4. scripted moves and the animation showcase (691-793; the base drives the
   body while its physics is off, `base_controller.gd:346-384`, `:459-500`)
5. fall (1070-1105, into `PlayerFall`)
6. step up and step hop (823-858)
7. jump (642-662 and its part of the tick, 1050-1066; it uses the current
   velocity, `desired_motion`, clip phases and stamina)

Acceptance per extraction: the golden record is unchanged, plus the focused
check of the part moved (a bed and a ladder for 4, the showcase opening and
closing for 4, a strike for 7). At the end `player.gd` is under 600 lines
and `_physics_process` is a short ordered list of steps. The capture
scripts get a parse check; that only shows they still load.

As built (2026-10-10): `player.gd` has 589 lines. Its tick is the ordered
list written above `_physics_process` (held input, ground speed, the
jump's crouch and gravity, the move, what the move did, the figure); the
longer steps are private functions of the body in that order.

| Part | Now in | The body keeps |
|---|---|---|
| glow, rift light, element particles | `PlayerGlow` (`player.glow`) | `apply_element`, `element` |
| sprite build, outline, ground shadow, depth radius, breathing (items 2, 3) | `PlayerFigure` (`player.figure`) | `visual`, `contact_shadow`, `set_cover_height`, `set_figure_dissolve` (used by name from outside) |
| scripted moves, showcase | `PlayerScriptedMoves` (`player.moves`) | the flags `scripted`, `showcase_active`, `showcase_clip` |
| ledge fall's phases | `PlayerFall.update` (`player.fall_watch`) | the fall's values, `reset_fall_state` (it also ends the step) |
| step up, step hop, the wedge check | `PlayerStep` (`player.steps`) | `wedged`, the step's values, `grounded()` |
| jump | `PlayerJump` (`player.jump`) | the jump's values |

The helpers follow the existing pattern: the body owns the state, a helper
holds the logic of one responsibility. Every extraction was checked
against the golden record on its own; the scripted move suite covers the
bed, the ladder and the showcase. All 154 scripts under the game's
gameplay, presentation and stage folders load (a parse check only).

### P7. Interfaces for A5, no behaviour

Only what A5 needs to start, and only if the user wants it here (section 4):

- `Player.motion_snapshot()`: the data another machine needs to show this
  body (position, facing, the phase values of P5, clip and its phase, gait,
  water level). Sent, never saved.
- A written list for A5 of what a remote body cannot derive itself because
  it does not move through physics (floor and wall state, real velocity,
  step results, the fall signal: `player.gd:943-974`; foot placement
  `:1038-1044`) and so must arrive as events or be derived visually, and of
  the single-player assumptions that remain (`WorldImpacts`' one player,
  `app.gd:331-337`).

The remote body itself, its interpolation, delay and error bounds, its
contacts and the wire format are A5.

Decided 2026-10-10 (user): P7's code (`motion_snapshot`) is A5's; only the
list is written here.

What a remote body cannot derive itself, because it does not move through
physics, and so must arrive as an event or be derived from what is shown:
- floor and wall state (`is_on_floor`, `is_on_wall`) and `wedged`
  (`PlayerStep.update_wedged`): the local tick reads them from this tick's
  slide contacts;
- the real velocity (`get_real_velocity` in `_move`), which picks walk or
  run and feeds the stride's pace;
- the step's result (`PlayerStep.climb`: a lift or a hop) and the jump's
  and the fall's phase changes (`PlayerJump`, `PlayerFall.update`); the
  three phase values of P5 are the natural content of a snapshot;
- the fall's report (`fell`, `PlayerFall.watch`): fall damage is charged on
  the falling machine and must not be charged again from a copy;
- foot placement (`_place_feet`): it reads `grounded()` and the body's
  height as the floor under the feet.

Single-player assumptions that remain:
- `WorldImpacts` and `SlagPuddle` know one body; a mob's drop goes to the
  one player the director knows (`MobDirector.credited_actor`);
- the app's edit authority answers one actor's position
  (`App._configure_edit_authority`);
- `BaseController._all_asleep` compares with this machine's actor only;
- the session feeds `AuthorityPlayerTick` one actor, and it performs the
  save itself (a scene-free save needs a persistence interface for the
  terrain and structure flushes of `WorldSpaces.flush_all`);
- `DuskrootSession.actor_id` is the constant `SOLO_ACTOR`; the authority
  still creates `"local"`, the transport still names its host `"local"`,
  and the save check accepts exactly one player with that key.

### P8. The authority's player tick behind an interface

Narrow on purpose:

- A typed object without scene access that advances the authority clock,
  takes the actors' positions, runs the day change, applies stamina,
  effects and lava damage per actor and decides **that a save is due**.
  The order against the body's movement tick is today's and is written down.
- `DuskrootSession` keeps the presentation (HUD, atmosphere, music,
  ambience, weather particles), feeds the object and performs the save,
  because saving flushes terrain edits through `app.spaces`. A scene-free
  save needs a persistence interface for those flushes: listed for A5, not
  built here.
- The save boundary returns codes and the menu translates them (F10), in
  the migration and in the save system alike, without changing what is
  written or when.

Acceptance: a headless test ticks the object without an `App` and sees the
clock, the effects and the save-due decision; `test_load_job` passes; saved
files are byte-equal before and after for the same play.

As built (2026-10-10): `AuthorityPlayerTick`
(`scripts/gameplay/authority_player_tick.gd`) holds the clock, the day
change, the sprint charge, effects and lava per actor, the wait between
defeat and respawn and the autosave's time; its head states the order.
`DuskrootSession` feeds it one actor and keeps the presentation, the
body's reset on a new day and the save. The save system and the schema
answer `{ok, code, detail}` and know no language; `SaveMessages`
(`scripts/presentation/save_messages.gd`) gives every code its text.
`tests/test_authority_tick.gd` ticks the object without an app;
`tests/test_save_identity.gd` plays the authority directly and through the
tick object: both write the bytes of the golden save, which the code
before P3 wrote.

## 4. Questions for the user (one batch, before P1)

1. Release to restructure movement and input code under the trajectory test.
2. Order against the movement package (swim, pull-up, glide): this plan
   first (the package then lands in the split files), or P1 to P4 now and P5
   and P6 after the package.
3. Whether P7 and P8 belong here or to A5.
4. Who releases a new golden record when a wanted change of movement comes
   later, and how it is noted.
5. The save contradiction of section 1 (conversion on load today, automatic
   migration planned for servers, silent migration forbidden): which rule
   holds. This plan touches none of it either way.

Answers (user, 2026-10-10): 1 released. 2 this plan first. 3 P8 here, P7
to A5 (only its list here). 4 a new golden record is written only after
the user accepted the changed movement in a play test; date and reason go
into the commit and into the record's head. 5 decided with A5; until then
nothing changes.

## 5. Risks, ranked

1. **The feel changes** through P2's sampling and event timing, P4's
   reasons or P5's phase values (jump, ladder, strike, acceleration). Guard:
   P1 and the focused checks, and a play test by the user at the end.
2. **False co-op readiness.** This plan removes obstacles; it does not make
   a second player work. P7 says what is still single-player.
3. **Save integrity** where the actor id and P8 meet the load conversion.
   Guard: byte-equal saves in P3 and P8, no key changes.
4. **Green checks that mislead.** The stage is not the live world; scripted
   moves, the tool's chord and sit handling and the showcase have their own
   checks, and the play test stays.
5. Shared files (`app.gd`, `duskroot_session.gd`) are also touched by the
   menu codex and the performance branch: rebase early, keep packages small.

## 6. Not to do

Change a save key or write back a loaded conversion; replace `"local"`
wholesale without the inventory; persist the body's phases; build a single
mode value over conditions that combine; treat capture pictures or a parse
check as proof of movement.
