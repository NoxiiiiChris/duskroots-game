class_name PlayerStatusBody
extends RefCounted
## How status effects move the player body (fragment mobs, user go 2026-09-29
## for movement changes by effects): the speed factor, the stagger lock, the
## decaying shove and the stagger sway of the figure. Read each physics step
## from the authority's StatusEffects; player.gd only asks this object.

## Stagger sway of the figure: a sideways shift in whole texels, stepped.
const SWAY_TEXELS := 2.0
const SWAY_HZ := 3.0

var speed_scale := 1.0
var staggered := false
var push := Vector3.ZERO
## The shove added to the velocity in the last step (removed before easing).
var applied := Vector3.ZERO
var _sway_time := 0.0

func read(running: StatusEffects) -> void:
	speed_scale = running.speed_scale() if running!=null else 1.0
	staggered = running!=null and running.staggered()
	push = running.push_velocity() if running!=null else Vector3.ZERO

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

## Sideways sway (m along `right`) while staggered, in whole texels.
func sway(delta: float, texel: float, right: Vector3) -> Vector3:
	_sway_time = _sway_time+delta if staggered else 0.0
	if not staggered: return Vector3.ZERO
	return right*roundf(sin(_sway_time*TAU*SWAY_HZ)*SWAY_TEXELS)*texel
