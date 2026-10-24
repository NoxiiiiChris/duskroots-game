class_name LineSpell
extends ChargedSpell
## A charged line (the Rissentladung, spells.md §2): released, it pierces every
## creature within its width over its length, both by the share it was
## charged, and strikes as procedural rift lightning (SpellLightning; user
## 2026-10-17). The line lies on the ground the figure stands on (a blow
## reaches one level).

## How hard the world answers it (Footfalls weight).
const WEIGHT := 0.6

func release(magic: RiftToolMagic, _cast: Dictionary, release: Dictionary) -> void:
	var player: Node3D = magic.tool.app.player
	var share := float(release.share)
	var element := str(release.element)
	var from: Vector3 = release.from
	var to: Vector3 = from+(release.heading as Vector3)*spec.value("length_m")*share
	magic.fx.end_charge()
	magic.fx.lightning(from,to,element)
	var ground := player.global_position.y
	strike(magic,blow(magic,element,Vector3(from.x,ground,from.z),from.distance_to(to),{"line_to":Vector3(to.x,ground,to.z),
		"width":spec.value("width_m"),"damage":spec.value("damage")*share,"push":spec.push_for(element)*share,"weight":WEIGHT,"ground":false}))
