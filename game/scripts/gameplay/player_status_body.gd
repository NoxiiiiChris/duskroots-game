class_name PlayerStatusBody
extends RefCounted
## How status effects move the player body (fragment mobs, user go 2026-09-29
## for movement changes by effects): the speed factor, the stagger lock and
## the decaying shove. Read each physics step from the authority's
## StatusEffects; player.gd only asks this object.

## A shove at least this fast (m/s) turns the body to face its source and
## plays the knockback clip; a quiet one (a light blow's nudge) only moves it.
const SHOVE_MIN_SPEED := 1.0

var speed_scale := 1.0
var staggered := false
var push := Vector3.ZERO
## True for the one step in which a shove of SHOVE_MIN_SPEED or more began.
var shove_began := false
## The shove added to the velocity in the last step (removed before easing).
var applied := Vector3.ZERO
var _shoved := false

func read(running: StatusEffects) -> void:
	speed_scale = running.speed_scale() if running!=null else 1.0
	staggered = running!=null and running.staggered()
	push = running.push_velocity() if running!=null else Vector3.ZERO
	var shoved := running!=null and running.push_velocity(true).length()>=SHOVE_MIN_SPEED
	shove_began = shoved and not _shoved
	_shoved = shoved

## The eased part of a horizontal velocity: last step's shove removed along
## its direction, never more than is still there. A wall that stopped the
## shove, or a reset that zeroed the velocity, leaves no phantom counter-push.
func without_push(velocity: Vector2) -> Vector2:
	var shove := Vector2(applied.x,applied.z)
	if shove.length_squared()<=0.0: return velocity
	var along := shove.normalized()
	return velocity-along*clampf(velocity.dot(along),0.0,shove.length())

## The shove to add this step (none while airborne in a jump).
func step_push(jumping: bool) -> Vector3:
	applied = Vector3.ZERO if jumping else push
	return applied
