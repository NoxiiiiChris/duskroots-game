class_name PhysicsRate
extends RefCounted
## The global physics rate and how the actors are drawn between its ticks
## (user 2026-10-27, after 3 fps near fish: 30 ticks a second with Godot's
## physics interpolation; project.godot `physics/common`). Only the actors
## are interpolated: the player, every creature (ActorContact.enter) and the
## projectiles, each with its branch. The rest of the app (the world, the
## camera, the HUD, the effects) is placed each frame as before: its branch
## is off (`apply`). What follows an actor each frame reads where the actor
## is drawn (`Node3D.get_global_transform_interpolated`), not its tick pose
## (it is drawn up to a tick behind it); a jump (a teleport, a walker's pose
## step) is drawn at once (`Node.reset_physics_interpolation`).

## The developer switch back to 60 ticks without interpolation (a reading's
## comparison, the play test's A/B).
const OLD_SWITCH := "--physics-60"
const OLD_TICKS := 60
## The player's body steps this often a second whatever the physics rate
## (user 2026-10-27: its movement stays as released at 60 Hz; it costs
## little): `player_steps` steps in each physics tick.
const PLAYER_TICKS := 60

## Whether this run uses the old rate (the developer switch).
static var old := OLD_SWITCH in OS.get_cmdline_user_args()

## `app`'s branch is placed each frame, not interpolated (the actors in it
## switch themselves on); the developer switch sets the old rate.
static func apply(app: Node) -> void:
	app.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if not old: return
	Engine.physics_ticks_per_second = OLD_TICKS
	app.get_tree().physics_interpolation = false

## `node` and its branch are drawn between their last two ticks (set before
## it enters the tree: it starts where it stands).
static func actor(node: Node) -> void:
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON

## The player's steps in one physics tick (2 at 30 Hz, 1 at 60 Hz).
static func player_steps() -> int:
	return maxi(1,PLAYER_TICKS/Engine.physics_ticks_per_second)
