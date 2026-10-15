class_name CreatureVoice
extends RefCounted
## Sounds of a wandering creature (A8), driven from its animation update:
## a sound when its behaviour state changes (startle, curiosity, …), paw
## steps by distance travelled and an occasional idle call (an empty step or
## idle id: none). Every step also falls on the ground it lands on
## (Footfalls: the surface's sound under the creature's own, a puff in the
## ground's colours or a splash; user 2026-10-01). A creature with known feet
## (ActorFeet) steps by them instead (step()) and passes no ground speed.
## The creature keeps its AI; this only listens.

## state name -> sound id (or an Array of ids) on entering that state.
var state_sounds: Dictionary
var step_id: StringName
var stride_m: float
var idle_id: StringName
var idle_states: PackedStringArray
var idle_min_s: float
var idle_max_s: float
## The creature's footfall weight (Footfalls: 1 is the Rifthollow).
var weight := 0.5
## Its cry when a blow takes health (empty: none; user 2026-10-15).
var hurt_id := &""

var _state := ""
var _travel := 0.0
var _idle_wait := 0.0

func _init(sounds: Dictionary, step: StringName, stride: float, idle: StringName, idle_in: PackedStringArray, idle_min: float, idle_max: float) -> void:
	state_sounds = sounds
	step_id = step
	stride_m = stride
	idle_id = idle
	idle_states = idle_in
	idle_min_s = idle_min
	idle_max_s = idle_max
	_idle_wait = randf_range(idle_min,idle_max)

## The creature's own step sound for a foot set down at `at` (ActorFeet
## lands it on the ground: the surface's sound, the puff, the print).
func step(body: Node3D, at: Vector3) -> void:
	var audio := AudioDirector.of(body)
	if audio!=null and not step_id.is_empty(): audio.play(step_id,at)

## The cry of a blow that took health, where the creature stands (its
## take_hit calls it; a blow that took nothing stays silent).
func hurt(body: Node3D) -> void:
	var audio := AudioDirector.of(body)
	if audio!=null and not hurt_id.is_empty(): audio.play(hurt_id,body.global_position)

func update(body: Node3D, state: String, ground_speed: float, delta: float) -> void:
	var audio := AudioDirector.of(body)
	if audio==null: return
	if state!=_state:
		if not _state.is_empty() and state_sounds.has(state):
			var sounds: Variant = state_sounds[state]
			for id: StringName in (sounds if sounds is Array else [sounds]): audio.play(id,body.global_position)
		_state = state
	if not step_id.is_empty(): _travel += ground_speed*delta
	if not step_id.is_empty() and stride_m>0.0 and _travel>=stride_m:
		_travel = 0.0
		audio.play(step_id,body.global_position)
		var falls := Footfalls.of(body)
		var heading := (body as CharacterBody3D).velocity if body is CharacterBody3D else Vector3.ZERO
		if falls!=null: falls.land(body.global_position,weight,0.0,Vector3(heading.x,0.0,heading.z),Footfalls.CREATURE_STEP_DB)
	if not idle_id.is_empty() and state in idle_states:
		_idle_wait -= delta
		if _idle_wait<=0.0:
			_idle_wait = randf_range(idle_min_s,idle_max_s)
			audio.play(idle_id,body.global_position)
