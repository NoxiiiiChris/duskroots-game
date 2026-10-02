class_name AncientBlows
extends RefCounted
## What an Ancient's clips do to the world (library.json abilities: per clip
## and pose the blows dealt there; user 2026-10-01): each goes through
## WorldImpacts, the rule of every ability, where the sprite shows it. The
## blows of one volley (a line of spikes, a fan of thorns) meet each body
## once per clip.

var _actor: AncientActor
## volley -> the bodies it hit already in this clip.
var _volleys := {}

func _init(owner: AncientActor) -> void:
	_actor = owner

## A clip starts: its volleys begin anew.
func reset() -> void:
	_volleys.clear()

## Deals the blows of the pose the Ancient just reached.
func deal() -> void:
	var specs: Array = _actor.data.get("abilities",{}).get(_actor.clip,{}).get(str(_actor.pose),[])
	if specs.is_empty() or not _actor.shown: return
	var impacts := WorldImpacts.dealing(_actor)
	if impacts==null: return
	var ahead := CardinalFacing.screen_to_world(OctantFacing.screen_vector(_actor.facing))
	for spec: Dictionary in specs:
		var at := _actor.global_position+_actor.ground_offset(float(spec.get("left_m",0.0)),float(spec.get("forward_m",0.0)))
		at.y = _actor.contact.ground_y(at.x,at.z)
		var blow := {"at":at,"reach":float(spec.reach_m),"inner":float(spec.get("inner_m",0.0)),"forward":ahead,
			"arc_cos":cos(deg_to_rad(float(spec.arc_deg)*0.5)) if spec.has("arc_deg") else -1.0,
			"damage":float(spec.get("damage",0.0)),"push":float(spec.get("push",0.0)),"effects":spec.get("effects",[]),
			"weight":float(spec.get("weight",1.0)),"ground":bool(spec.get("ground",false)),"shake":float(spec.get("shake_m",0.0)),
			"source":_actor,"name":_actor.ancient_id}
		if spec.has("dent"): blow["dent"] = {"radius":float(spec.dent.radius_m),"steps":int(spec.dent.steps)}
		var volley: Array = _volleys.get(str(spec.get("volley","")),[])
		if spec.has("volley"): blow["spare"] = volley.duplicate()
		var report := impacts.strike(blow)
		if spec.has("volley"):
			volley.append_array(report.hit)
			if bool(report.player): volley.append(impacts.player)
			_volleys[str(spec.volley)] = volley
		_actor.struck.emit(blow,report)
