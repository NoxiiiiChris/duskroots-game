class_name AreaSlamSpell
extends SlamSpell
## A slam on an area ahead (Erdstoß, spells.md §2): the ground ahead rises and
## falls back, every creature in its reach is struck, knocked and staggers,
## and the ground dents there (WorldImpacts' dent, as the world actor: never on
## a plot). Earth spikes break out over the area (feel pass 2, user
## 2026-10-18: stone with veins of earth light, cracks in the ground under
## each cluster): a cluster in the middle and four round it a beat later, a
## wave outward, all in the caster's facing; the blow lands blow_delay_s after
## the contact frame, as the spikes rise.

func prepare(magic: RiftToolMagic, _element: String) -> void:
	magic.own_library(AreaSlamSpellFx.SPIKES_ROLE,AreaSlamSpellFx.SPIKES_ROOT)

func release(magic: RiftToolMagic, _cast: Dictionary, release: Dictionary) -> void:
	var player: Node3D = magic.tool.app.player
	var heading: Vector3 = release.heading
	var ahead: Vector3 = player.global_position+heading*spec.value("ahead_m")
	var centre := Vector3(ahead.x,player.global_position.y,ahead.z)
	var extra := {}
	var steps := roundi(spec.value("dent_m")/TerrainEdits.STEP_METRES)
	if steps>0: extra["dent"] = {"radius":minf(spec.value("reach_m"),WorldImpacts.DENT_MAX_RADIUS),"steps":steps}
	magic.fx.area_spikes(magic.sprites(),centre,heading)
	sound(magic,AreaSlamSpellFx.SLAM_SOUND,centre)
	var hit := slam.bind(magic,str(release.element),centre,spec.value("reach_m"),extra)
	if spec.value("blow_delay_s")>0.0: after(magic,spec.value("blow_delay_s"),hit)
	else: hit.call()
