class_name LookProbeShine
extends RefCounted
## The rim light and the glints of the look probe (visual-finish.md §16.3
## item 10, §16.6 R5, §16.11), for both scenes: the globals of
## dr_probe_rim.gdshaderinc and dr_probe_glint.gdshaderinc from the
## variant, and the stone and crystal props marked for their glints
## (world_prop_wind's probe_stone).

## Catalogue ids holding these are stone (their grey texels glint when
## wet) or crystal (they glitter all over); world_prop_wind's probe_stone.
const STONE_IDS: Array[String] = ["rock","basalt","boulder"]
const CRYSTAL_IDS: Array[String] = ["crystal"]
const STONE_MARK := 1.0
const CRYSTAL_MARK := 2.0

## Sets the variant's rim and glints (`look`: rim_figure, rim_prop,
## rim_width, rim_moon, glint_stone, glint_crystal, glint_ice, glint_rift,
## glint_tilt, glint_power, glint_cut, glint_twinkle; `wet` the ground's
## wetness, which the wet stone's glints follow) and marks the stone and
## the crystals among `props` (their catalogue entries in `prop_data`).
static func apply(look: Dictionary, wet: float, props: Array[Node3D], prop_data: Array[Dictionary]) -> void:
	LookProbeLook.set_global("probe_rim",Vector4(float(look.rim_figure),float(look.rim_prop),float(look.rim_width),float(look.rim_moon)))
	LookProbeLook.set_global("probe_glint",Vector4(float(look.glint_stone)*wet,float(look.glint_crystal),float(look.glint_ice),float(look.glint_rift)))
	LookProbeLook.set_global("probe_glint_shape",Vector4(float(look.glint_tilt),float(look.glint_power),float(look.glint_cut),float(look.glint_twinkle)))
	for i in range(mini(props.size(),prop_data.size())):
		var id := str(prop_data[i].get("id",""))
		var mark := 0.0
		if CRYSTAL_IDS.any(func(part: String) -> bool: return id.contains(part)): mark = CRYSTAL_MARK
		elif STONE_IDS.any(func(part: String) -> bool: return id.contains(part)): mark = STONE_MARK
		if mark<=0.0: continue
		var sprite := props[i].get_child(0) as MeshInstance3D
		var material := sprite.material_override as ShaderMaterial if sprite!=null else null
		if material!=null: material.set_shader_parameter("probe_stone",mark)
