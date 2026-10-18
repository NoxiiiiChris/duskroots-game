class_name LineSpell
extends ChargedSpell
## A charged line (the Rissentladung, spells.md §2): released, it pierces every
## creature within its width over its length, both by the share it was
## charged, and strikes as procedural rift lightning (SpellLightning; user
## 2026-10-17), a thick bolt whose ring runs out on the ground at its end and
## which kicks the camera by its share (user 2026-10-18). The line lies on the
## ground the figure stands on (a blow reaches one level).

## How hard the world answers it (Footfalls weight).
const WEIGHT := 0.6
## How far above and below its end the strike looks for the ground its ring
## runs out on (m; the end flies at hand height). None found: no ring.
const GROUND_ABOVE_M := 1.0
const GROUND_BELOW_M := 3.0

func release(magic: RiftToolMagic, _cast: Dictionary, release: Dictionary) -> void:
	var player: Node3D = magic.tool.app.player
	var share := float(release.share)
	var element := str(release.element)
	var from: Vector3 = release.from
	var to: Vector3 = from+(release.heading as Vector3)*spec.value("length_m")*share
	var ground := player.global_position.y
	var sprites := magic.sprites()
	magic.fx.end_charge()
	magic.fx.lightning(from,to,element,sprites.ground_at(to,GROUND_ABOVE_M,GROUND_BELOW_M) if sprites!=null else NAN)
	shake(magic,from,share)
	strike(magic,blow(magic,element,Vector3(from.x,ground,from.z),from.distance_to(to),{"line_to":Vector3(to.x,ground,to.z),
		"width":spec.value("width_m"),"damage":spec.value("damage")*share,"push":spec.push_for(element)*share,"weight":WEIGHT,"ground":false}))
