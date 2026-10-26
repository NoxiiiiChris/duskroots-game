class_name ElementalArtsEarth
extends ElementalArts
## Earth's two attacks (user 2026-10-09/10): a row of rock columns breaks out
## of the ground toward the player (far), and the stone shell: it pulls its
## stones tight, hardly vulnerable, and bursts them outward as a ring (near).

## Rock columns: how many by phase, the first this far ahead (m), their
## spacing (m) and the delay between two (s). A row runs straight at where the
## player stood, or follows the player (each column turns at most
## COLUMN_BEND_DEG toward them): picked at random in both phases (user).
const COLUMNS := {1:5,2:7}
const COLUMN_FIRST_M := 1.5
const COLUMN_GAP_M := 1.4
const COLUMN_DELAY_S := 0.15
const COLUMN_BEND_DEG := 25.0
const COLUMN_FOLLOW_CHANCE := 0.5
## Stone shell: while pulled tight it takes this share of a hit's damage
## (user: 80 % less) and neither flinches nor is thrown; the burst's ring.
const SHELL_SHARE := 0.2
const SHELL_DAMAGE := 30.0
const SHELL_REACH := 3.0
const SHELL_PUSH := 8.0
const SHELL_WEIGHT := 3.0
const SHELL_SHAKE_M := 5.0
const SHELL_GUARDED := ["pull","hold"]
const SHELL_FLASH_POSE := 11
## Each column is this ground effect (game/data/effects).
const COLUMN_EFFECT := "elemental_column"

## The columns still to break out: the row's next spot, direction and timer.
var row_left := 0
var row_at := Vector3.ZERO
var row_along := Vector3.ZERO
var row_follows := false
var row_wait := 0.0
## The row's columns share whom they hit (each body once a row).
var _row := GroundEffectGroup.new()

func near() -> String:
	return "shell"

func far() -> String:
	return "columns"

func plain() -> Array:
	return ["columns","shell"]

func two_handed() -> Array:
	return ["columns"]

func flash_poses() -> Dictionary:
	return {"shell":SHELL_FLASH_POSE}

func hit_share(attack: String, plain_clip: String, pose: int) -> float:
	return SHELL_SHARE if attack=="shell" and shelled(plain_clip,pose) else 1.0

## Pulled tight inside its shell (the clip's pull and hold phases).
func shelled(plain_clip: String, pose: int) -> bool:
	if plain_clip!="shell": return false
	var phases: Dictionary = actor.data.phases[plain_clip]
	for part: String in SHELL_GUARDED:
		if pose>=int(phases[part][0]) and pose<=int(phases[part][1]): return true
	return false

func step(delta: float) -> void:
	if row_left<=0: return
	row_wait -= delta
	while row_left>0 and row_wait<=0.0:
		row_wait += COLUMN_DELAY_S
		_next_column()

func on_pose(attack: String, plain_clip: String, pose: int) -> void:
	var phases: Dictionary = actor.data.phases.get(plain_clip,{})
	match attack:
		"columns":
			if pose==int(phases.heave[0]): _start_row()
		"shell":
			if pose==int(phases.burst[0]):
				actor.strike({"at":actor.global_position,"reach":SHELL_REACH,"damage":SHELL_DAMAGE,"push":SHELL_PUSH,
					"weight":SHELL_WEIGHT,"ground":true,"shake":SHELL_SHAKE_M},"shell")

func stop() -> void:
	row_left = 0

func _start_row() -> void:
	var aim := actor.target_point()-actor.global_position
	aim.y = 0.0
	row_along = aim.normalized() if aim.length_squared()>0.0001 else actor.ahead()
	row_at = actor.global_position+row_along*COLUMN_FIRST_M
	row_left = int(COLUMNS[actor.phase])
	row_follows = fight.random.randf()<COLUMN_FOLLOW_CHANCE
	row_wait = 0.0
	_row = GroundEffectGroup.new(group_id("columns"))

func _next_column() -> void:
	row_left -= 1
	var at := Vector3(row_at.x,actor.contact.ground_y(row_at.x,row_at.z),row_at.z)
	GroundEffect.leave(actor,COLUMN_EFFECT,at,{GroundEffect.GROUP:_row})
	if row_follows:
		var wanted := actor.target_point()-row_at
		wanted.y = 0.0
		if wanted.length_squared()>0.0001:
			var bend := deg_to_rad(COLUMN_BEND_DEG)
			row_along = row_along.rotated(Vector3.UP,clampf(row_along.signed_angle_to(wanted.normalized(),Vector3.UP),-bend,bend)).normalized()
	row_at += row_along*COLUMN_GAP_M

func as_data() -> Dictionary:
	return {"row_left":row_left,"row_at":[row_at.x,row_at.y,row_at.z],"row_along":[row_along.x,row_along.z],
		"row_follows":row_follows,"row_wait":row_wait}

func valid_data(saved: Variant) -> bool:
	if not saved is Dictionary: return false
	var row: Dictionary = saved
	if not ElementalState.whole(row.get("row_left"),0,int(COLUMNS[2])) or not row.get("row_follows") is bool or not ElementalState.number(row.get("row_wait")): return false
	if not ElementalState.is_point(row.get("row_at")): return false
	return row.get("row_along") is Array and (row.row_along as Array).size()==2 and (row.row_along as Array).all(func(item: Variant) -> bool: return ElementalState.number(item))

func restore(saved: Dictionary) -> void:
	row_left = int(saved.row_left)
	row_at = ElementalState.point(saved.row_at)
	row_along = Vector3(float(saved.row_along[0]),0.0,float(saved.row_along[1]))
	row_follows = bool(saved.row_follows)
	row_wait = float(saved.row_wait)
