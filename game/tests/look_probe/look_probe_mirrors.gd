class_name LookProbeMirrors
extends Node3D
## Mirror twins (visual-finish.md §16.6 R1, §16.11): every caster (the
## figure, a creature, a prop) whose flipped image reaches visible water or
## ice gets a twin (dr_probe_mirror.gdshader) hanging from the mirror image
## of its feet, clipped to the water map and to what the scene shows of the
## water, tinted, darkened and broken by the ripples. Only casters whose
## image falls on the map's water or ice get one (the budget R1 asks for).
## Every value from the variant.

const MIRROR_SHADER := preload("res://art/shaders/probe/dr_probe_mirror.gdshader")
## Drawn after the water (priority 0) and before the probe's veils (mist,
## rain: VEIL_PRIORITY).
const PRIORITY := 1
const VEIL_PRIORITY := 2
## Samples down the image (shares of its height) and across it (shares of
## its width) where it is looked for on the water map.
const DOWN := [0.0,0.25,0.5,0.75,1.0]
const ACROSS := [-0.4,0.0,0.4]
## A view this flat counts as this steep (the sine of its downward slope).
const FLATTEST_VIEW := 0.05
## The twin's box reaches this far round its image (m), so it is not culled.
const CULL_MARGIN := 1.0
## The prop material's parameters of its own light (world_prop_wind).
const OWN_LIGHT: Array[String] = ["crystal_tex","has_crystal","crystal_tint","crystal_glow","glow_tex","has_glow","glow_strength"]

var twins: Array[MeshInstance3D] = []
## The twin of a caster marked "bolt" (LookProbeStorm.caster), or null.
var bolt_twin: MeshInstance3D

## Lays the twins of `casters` (LookProbeStage.casters' dictionaries; a
## figure's carries "figure" true) in water at `plane` m (and on ice at
## `ice_plane` m) as the map of `water` shows it; `camera` the view, `ambient`
## the props' ambient light, `look` the variant.
func lay(casters: Array[Dictionary], water: LookProbeWater, plane: float, ice_plane: float, camera: Camera3D, ambient: Color, look: Dictionary) -> void:
	for twin: MeshInstance3D in twins: twin.queue_free()
	twins.clear()
	bolt_twin = null
	if not bool(look.mirrors) or water==null or water.map==null: return
	var forward := -camera.global_transform.basis.z
	var up := camera.global_transform.basis.y
	var right := camera.global_transform.basis.x
	for caster: Dictionary in casters:
		for on_ice: bool in [false,true]:
			var level := ice_plane if on_ice else plane
			if not _reaches(caster,level,on_ice,water,forward,up,right): continue
			_twin(caster,level,on_ice,ambient,look)

## Whether the flipped image of `caster` falls on the map's water (or ice):
## each sample of the image is followed along the view to the mirror's plane.
func _reaches(caster: Dictionary, level: float, on_ice: bool, water: LookProbeWater, forward: Vector3, up: Vector3, right: Vector3) -> bool:
	var foot: Vector3 = caster.foot
	if foot.y<level: return false
	var size: Vector2 = caster.size_m
	var anchor: Vector2 = caster.anchor_uv
	var mirrored := Vector3(foot.x,2.0*level-foot.y,foot.z)
	for down: float in DOWN:
		for across: float in ACROSS:
			var point := mirrored-up*size.y*anchor.y*down+right*size.x*across
			var back := (level-point.y)/maxf(-forward.y,FLATTEST_VIEW)
			var hit := point-forward*back
			var found: Variant = water.map_texel(Vector2(hit.x,hit.z))
			if found==null: continue
			var texel: Color = found
			if (texel.b if on_ice else texel.r)>=0.5: return true
	return false

func _twin(caster: Dictionary, level: float, on_ice: bool, ambient: Color, look: Dictionary) -> void:
	var foot: Vector3 = caster.foot
	var size: Vector2 = caster.size_m
	var twin := MeshInstance3D.new()
	twin.name = "MirrorTwin"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	twin.mesh = quad
	twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	twin.extra_cull_margin = (foot.y-level)*2.0+size.y+CULL_MARGIN
	var material := ShaderMaterial.new()
	material.shader = MIRROR_SHADER
	material.render_priority = PRIORITY
	material.set_shader_parameter("card",caster.texture)
	material.set_shader_parameter("foot",foot)
	material.set_shader_parameter("card_size",size)
	material.set_shader_parameter("anchor",caster.anchor_uv)
	material.set_shader_parameter("flip",bool(caster.flip))
	material.set_shader_parameter("plane",level)
	material.set_shader_parameter("on_ice",on_ice)
	material.set_shader_parameter("clip_above",float(look.ice_clip) if on_ice else -float(look.mirror_clip))
	material.set_shader_parameter("figure",bool(caster.get("figure",false)))
	material.set_shader_parameter("ambient",Vector3(ambient.r,ambient.g,ambient.b))
	material.set_shader_parameter("strength",float(look.ice_mirror) if on_ice else float(look.mirror_strength))
	material.set_shader_parameter("fade",float(look.mirror_fade))
	var tint: Color = look.ice_tint if on_ice else look.mirror_tint
	material.set_shader_parameter("tint",tint)
	material.set_shader_parameter("darkness",float(look.mirror_darkness))
	material.set_shader_parameter("ripple_px",0.0 if on_ice else float(look.mirror_ripple_px))
	material.set_shader_parameter("ripple_rows",float(look.mirror_ripple_rows))
	material.set_shader_parameter("soft",float(look.ice_soft) if on_ice else 0.0)
	# What glows on the prop glows in its image (its own material's texels).
	var own: ShaderMaterial = caster.get("material") as ShaderMaterial
	if own!=null:
		for parameter: String in OWN_LIGHT:
			var value: Variant = own.get_shader_parameter(parameter)
			if value!=null: material.set_shader_parameter(parameter,value)
	twin.material_override = material
	add_child(twin)
	twin.global_position = foot
	twins.append(twin)
	if bool(caster.get("bolt",false)): bolt_twin = twin
