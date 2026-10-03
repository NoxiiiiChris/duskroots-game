class_name RuinSounds
extends SpotLoops
## The hum of the glowing ruin parts (user 2026-10-01: a quiet hum at the
## rune glyphs and pedestal crystals; 2026-10-02: one hum for all biomes): a
## positional loop (SpotLoops) at the nearest glowing ruin piece around the
## local player. WorldPropField puts those pieces in RuinSites.GLOW_GROUP.

## The hum sounds at pieces within this reach of the player (m).
const REACH := 28.0
## The loop, one spot at a time, this much below the catalogue's level (dB).
const HUM := "hum"
const KINDS := {HUM: {"id":&"sfx_mys_ruin_hum","budget":1,"db":-4.0}}
const LOOP_PREFIX := "ruin_"

func _init() -> void:
	name = "RuinSounds"

func kinds() -> Dictionary:
	return KINDS

func loop_prefix() -> String:
	return LOOP_PREFIX

func spots(at: Vector3) -> Dictionary:
	var found: Array[Vector3] = []
	for piece: Node3D in get_tree().get_nodes_in_group(RuinSites.GLOW_GROUP):
		# A piece of a chunk evicted this frame is on its way out.
		if not piece.is_queued_for_deletion() and piece.global_position.distance_to(at)<=REACH: found.append(piece.global_position)
	return {HUM: found}
