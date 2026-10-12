class_name WindParticles
extends Node3D
## Switches the local emitters on near the view focus: the spray at waterfalls
## (WaterfallSpray) and the steam where lava meets water (MeetSteam); distant
## ones stay idle. The ambient drifting particles and the leaves of tree
## crowns are removed (user 2026-10-11) and return with the post-processing
## (A8.5). The name stays for its caller (GeneratedWorld).

const UPDATE_SECONDS := 0.75
## Emitter groups switched on near the focus -> their radius (m).
const LOCAL_EMITTERS := {WaterfallSpray.GROUP:WaterfallSpray.ACTIVE_METRES,MeetSteam.GROUP:MeetSteam.ACTIVE_METRES}

var world: GeneratedWorld
var _timer := 0.0

func configure(owner_world: GeneratedWorld, _props: WorldPropCatalog) -> void:
	world = owner_world

## The time of day no longer changes what this node does (kept for GeneratedWorld).
func set_night_factor(_value: float) -> void:
	pass

func _process(delta: float) -> void:
	if world==null: return
	_timer -= delta
	if _timer>0.0: return
	_timer = UPDATE_SECONDS
	update_local_emitters()

## Waterfalls and steam vents near the focus emit; distant ones stay idle.
func update_local_emitters() -> void:
	if not is_inside_tree(): return
	for group: String in LOCAL_EMITTERS:
		var limit := float(LOCAL_EMITTERS[group])*float(LOCAL_EMITTERS[group])
		for node: Node in get_tree().get_nodes_in_group(group):
			var emitter := node as CPUParticles3D
			if emitter==null: continue
			var offset := emitter.global_position-world.focus
			emitter.emitting = offset.x*offset.x+offset.z*offset.z<limit
