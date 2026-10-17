class_name AreaSlamSpell
extends SlamSpell
## A slam on an area ahead (Erdstoß, spells.md §2): the ground ahead rises and
## falls back, every creature in its reach is struck, knocked and staggers,
## and the ground dents there (WorldImpacts' dent, as the world actor: never on
## a plot).

func release(magic: RiftToolMagic, _cast: Dictionary, release: Dictionary) -> void:
	var player: Node3D = magic.tool.app.player
	var ahead: Vector3 = player.global_position+(release.heading as Vector3)*spec.value("ahead_m")
	var extra := {}
	var steps := roundi(spec.value("dent_m")/TerrainEdits.STEP_METRES)
	if steps>0: extra["dent"] = {"radius":minf(spec.value("reach_m"),WorldImpacts.DENT_MAX_RADIUS),"steps":steps}
	slam(magic,str(release.element),Vector3(ahead.x,player.global_position.y,ahead.z),spec.value("reach_m"),extra)
