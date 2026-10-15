class_name GeneratedLooks
extends RefCounted
## The looks the engine generates a shader for: every StandardMaterial3D, and
## the materials inside Sprite3D, AnimatedSprite3D and Label3D. A catalogue
## of them, so RenderWarmup can draw each before a world is revealed, and a
## checker that finds one the catalogue does not hold.
##
## Why (read on 2026-10-13, runs e1 to e4): with the project's shader files
## warmed, every shader still compiled in a walk was one of these, at its
## first draw, 67 to 107 ms a frame. The engine shares a generated shader by
## a key of the material's modes, features and flags (no texture, colour or
## float is part of it: BaseMaterial3D::_compute_key) and frees it with its
## last user. So one material a key, held for the app's life (RenderWarmup
## keeps them), is that key's shader, for every material and sprite alike:
## a sprite's and a label's inner material is a StandardMaterial3D set up
## from the node's flags (BaseMaterial3D::get_material_for_2d), mirrored
## here in `for_2d`.
##
## A look that is not in LOOKS compiles on sight. `unknown_in` names it with
## the entry to add; test_generated_looks runs it over an open world. It
## reads what a node holds when it is asked: a material given later, a
## native material of a node kind it does not know (CSG) and geometry drawn
## past the scene tree are not seen, so the proof stays a run with the
## engine's compile print.
## This device's presentation only. Main thread only.

## What a generated shader is keyed by beside its feature and flag bits
## (BaseMaterial3D::_compute_key, Godot 4.6).
const KEY_PROPERTIES: Array[StringName] = [&"transparency",&"alpha_antialiasing_mode",&"blend_mode",&"cull_mode",&"depth_draw_mode",
	&"depth_test",&"shading_mode",&"diffuse_mode",&"specular_mode",&"roughness_texture_channel",&"emission_operator",&"detail_blend_mode",
	&"detail_uv_layer",&"texture_filter",&"billboard_mode",&"heightmap_deep_parallax",&"grow",&"proximity_fade_enabled",&"distance_fade_mode",
	&"stencil_mode",&"stencil_flags",&"stencil_compare",&"stencil_reference"]

## A chain of next passes is followed this far (a chain can close a ring).
const PASS_LIMIT := 8

const UNSHADED := BaseMaterial3D.SHADING_MODE_UNSHADED
const BLEND := BaseMaterial3D.TRANSPARENCY_ALPHA
const SCISSOR := BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
const BOTH_SIDES := BaseMaterial3D.CULL_DISABLED
const NEAREST := BaseMaterial3D.TEXTURE_FILTER_NEAREST
const FACE := BaseMaterial3D.BILLBOARD_ENABLED
const FACE_Y := BaseMaterial3D.BILLBOARD_FIXED_Y
const PARTICLE := BaseMaterial3D.BILLBOARD_PARTICLES

## The catalogue. `set`: the properties that differ from a new
## StandardMaterial3D (what `describe` prints); `instanced`: drawn through a
## MultiMesh or particles (its own program variant); `sprite`: the flags of a
## Sprite3D, AnimatedSprite3D or Label3D instead (`for_2d`'s arguments by name).
const LOOKS: Array[Dictionary] = [
	{"name":"plain","set":{}},
	{"name":"vertex colour","set":{"vertex_color_use_as_albedo":true,"cull_mode":BOTH_SIDES}},
	{"name":"flat","set":{"cull_mode":BOTH_SIDES}},
	{"name":"flat, see-through","set":{"transparency":BLEND,"cull_mode":BOTH_SIDES}},
	{"name":"glow","set":{"shading_mode":UNSHADED,"cull_mode":BOTH_SIDES}},
	{"name":"line","set":{"shading_mode":UNSHADED,"transparency":BLEND,"cull_mode":BOTH_SIDES}},
	# Also the natural plates: a material repeats its texture unless told not to.
	{"name":"structure surface","set":{"texture_filter":NEAREST,"cull_mode":BOTH_SIDES}},
	{"name":"structure outline","set":{"shading_mode":UNSHADED,"texture_filter":NEAREST,"cull_mode":BOTH_SIDES}},
	{"name":"structure glass","set":{"transparency":BLEND,"texture_filter":NEAREST,"cull_mode":BOTH_SIDES}},
	{"name":"ground nest and decal","set":{"transparency":SCISSOR,"texture_filter":NEAREST,"cull_mode":BOTH_SIDES}},
	{"name":"paving prop","set":{"transparency":SCISSOR,"texture_filter":NEAREST}},
	{"name":"rift ghost","set":{"shading_mode":UNSHADED,"vertex_color_use_as_albedo":true,"transparency":BLEND,"cull_mode":BOTH_SIDES}},
	{"name":"rift ghost, seen through","set":{"shading_mode":UNSHADED,"vertex_color_use_as_albedo":true,"transparency":BLEND,"cull_mode":BOTH_SIDES,"no_depth_test":true}},
	{"name":"remnant rune","set":{"shading_mode":UNSHADED,"transparency":SCISSOR,"texture_filter":NEAREST}},
	{"name":"web thread","set":{"shading_mode":UNSHADED}},
	{"name":"pixel particles","instanced":true,"set":{"shading_mode":UNSHADED,"vertex_color_use_as_albedo":true,"cull_mode":BOTH_SIDES}},
	{"name":"cover particles","instanced":true,"set":{"transparency":SCISSOR,"texture_filter":NEAREST,"billboard_mode":PARTICLE,"vertex_color_use_as_albedo":true,"cull_mode":BOTH_SIDES}},
	{"name":"cover sparks","instanced":true,"set":{"shading_mode":UNSHADED,"transparency":SCISSOR,"texture_filter":NEAREST,"billboard_mode":PARTICLE,"vertex_color_use_as_albedo":true,"cull_mode":BOTH_SIDES}},
	{"name":"element motes","instanced":true,"set":{"shading_mode":UNSHADED,"texture_filter":NEAREST,"billboard_mode":PARTICLE}},
	{"name":"waterfall spray","instanced":true,"set":{"shading_mode":UNSHADED,"vertex_color_use_as_albedo":true,"texture_filter":NEAREST,"billboard_mode":PARTICLE,"cull_mode":BOTH_SIDES}},
	{"name":"meeting steam","instanced":true,"set":{"transparency":BLEND,"vertex_color_use_as_albedo":true,"texture_filter":NEAREST,"billboard_mode":PARTICLE,"cull_mode":BOTH_SIDES}},
	{"name":"prompt icon and damage number","sprite":{"transparency":BLEND,"billboard":FACE,"no_depth_test":true,"filter":NEAREST}},
	{"name":"shard sprite and stun star","sprite":{"transparency":SCISSOR,"billboard":FACE,"filter":NEAREST}},
	{"name":"cave shard without light","sprite":{"shaded":true,"transparency":SCISSOR,"billboard":FACE,"filter":NEAREST}},
	{"name":"slag puddle","sprite":{"transparency":BLEND,"filter":NEAREST}},
	{"name":"projectile","sprite":{"transparency":SCISSOR,"billboard":FACE_Y,"filter":NEAREST}},
	{"name":"sprite's sun shadow","sprite":{"transparency":SCISSOR,"filter":NEAREST}},
	{"name":"prompt label","sprite":{"transparency":BLEND,"billboard":FACE,"no_depth_test":true}},
	{"name":"cave sign","sprite":{"shaded":true,"transparency":BLEND,"billboard":FACE,"no_depth_test":true}},
]

## The catalogue's materials, built once and held: [{name, material, instanced}].
static var _built: Array[Dictionary] = []
## signature -> the look's name, for the checker.
static var _known := {}

## The catalogue as RenderWarmup's entries.
static func entries() -> Array[Dictionary]:
	if _built.is_empty():
		for look: Dictionary in LOOKS:
			var material := build(look)
			var instanced := bool(look.get("instanced",false))
			_built.append({"name":"look: "+str(look.name),"material":material,"instanced":instanced})
			_known[_use(material,instanced)] = str(look.name)
	return _built

## A catalogue entry's material.
static func build(look: Dictionary) -> StandardMaterial3D:
	if look.has("sprite"):
		var flags: Dictionary = look.sprite
		return for_2d(bool(flags.get("shaded",false)),int(flags.get("transparency",BaseMaterial3D.TRANSPARENCY_DISABLED)),bool(flags.get("double_sided",true)),
			int(flags.get("billboard",BaseMaterial3D.BILLBOARD_DISABLED)),bool(flags.get("msdf",false)),bool(flags.get("no_depth_test",false)),
			bool(flags.get("fixed_size",false)),int(flags.get("filter",BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)),
			int(flags.get("alpha_antialiasing",BaseMaterial3D.ALPHA_ANTIALIASING_OFF)),false)
	var material := StandardMaterial3D.new()
	var values: Dictionary = look.get("set",{})
	for property: String in values: material.set(property,values[property])
	return material

## The material the engine sets up inside a sprite or label with these flags
## (BaseMaterial3D::get_material_for_2d, statement for statement).
static func for_2d(shaded: bool, transparency: int, double_sided: bool, billboard: int, msdf: bool, no_depth: bool, fixed_size: bool,
		filter: int, alpha_antialiasing: int, repeat: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if shaded else BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = transparency as BaseMaterial3D.Transparency
	material.cull_mode = BaseMaterial3D.CULL_DISABLED if double_sided else BaseMaterial3D.CULL_BACK
	material.vertex_color_is_srgb = true
	material.vertex_color_use_as_albedo = true
	material.albedo_texture_msdf = msdf
	material.no_depth_test = no_depth
	material.fixed_size = fixed_size
	material.texture_repeat = repeat
	material.alpha_antialiasing_mode = alpha_antialiasing as BaseMaterial3D.AlphaAntiAliasing
	material.texture_filter = filter as BaseMaterial3D.TextureFilter
	if billboard==BaseMaterial3D.BILLBOARD_ENABLED or billboard==BaseMaterial3D.BILLBOARD_FIXED_Y:
		material.billboard_keep_scale = true
		material.billboard_mode = billboard as BaseMaterial3D.BillboardMode
	return material

## A material's key as text: equal for two materials that share a shader.
static func signature(material: BaseMaterial3D) -> String:
	var parts := PackedStringArray(["orm" if material is ORMMaterial3D else "std"])
	for property: StringName in KEY_PROPERTIES: parts.append(str(int(material.get(property))))
	var bits := ""
	for feature in range(BaseMaterial3D.FEATURE_MAX): bits += "1" if material.get_feature(feature) else "0"
	bits += "/"
	for flag in range(BaseMaterial3D.FLAG_MAX): bits += "1" if material.get_flag(flag) else "0"
	parts.append(bits)
	return ",".join(parts)

static func _use(material: BaseMaterial3D, instanced: bool) -> String:
	return signature(material)+(" instanced" if instanced else "")

## A material as a catalogue entry's `set`: what differs from a new one.
static func describe(material: BaseMaterial3D) -> String:
	var plain := StandardMaterial3D.new()
	var differs := PackedStringArray()
	for property: Dictionary in material.get_property_list():
		var key := StringName(property.name)
		if property.type!=TYPE_BOOL and not KEY_PROPERTIES.has(key): continue
		if material.get(key)!=plain.get(key): differs.append("\"%s\":%s" % [key,str(material.get(key))])
	return "{%s}" % ",".join(differs)

## The inner material of a sprite as it stands (SpriteBase3D::draw_texture_rect);
## a region that leaves its texture takes the repeating one, not looked at here.
static func of_sprite(sprite: SpriteBase3D) -> StandardMaterial3D:
	var transparency := BaseMaterial3D.TRANSPARENCY_DISABLED
	if sprite.transparent: transparency = _cut(sprite.alpha_cut)
	return for_2d(sprite.shaded,transparency,sprite.double_sided,sprite.billboard,false,sprite.no_depth_test,sprite.fixed_size,
		sprite.texture_filter,sprite.alpha_antialiasing_mode,false)

## The inner material of a label's glyphs in its own font (a fallback font of
## another kind draws its glyphs with another one).
static func of_label(label: Label3D) -> StandardMaterial3D:
	var font := label.font
	while font is FontVariation: font = (font as FontVariation).base_font
	var msdf := font is FontFile and (font as FontFile).multichannel_signed_distance_field
	return for_2d(label.shaded,_cut(label.alpha_cut),label.double_sided,label.billboard,msdf,label.no_depth_test,label.fixed_size,
		label.texture_filter,label.alpha_antialiasing_mode,false)

static func _cut(mode: int) -> BaseMaterial3D.Transparency:
	match mode:
		SpriteBase3D.ALPHA_CUT_DISCARD: return BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS: return BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		SpriteBase3D.ALPHA_CUT_HASH: return BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
	return BaseMaterial3D.TRANSPARENCY_ALPHA

## The generated looks below `root` that the catalogue does not hold, each
## once, as "<node path>: <the entry to add>".
static func unknown_in(root: Node) -> PackedStringArray:
	entries()
	var found := {}
	_walk(root,found,true)
	return PackedStringArray(found.values())

## The same for `node` alone, without what is below it.
static func unknown_of(node: Node) -> PackedStringArray:
	entries()
	var found := {}
	_walk(node,found,false)
	return PackedStringArray(found.values())

static func _walk(node: Node, found: Dictionary, deep: bool) -> void:
	for use: Array in _uses(node):
		var material := use[0] as BaseMaterial3D
		var instanced := bool(use[1])
		var key := _use(material,instanced)
		if _known.has(key) or found.has(key): continue
		found[key] = "%s (%s): \"set\":%s%s" % [node.get_path() if node.is_inside_tree() else NodePath(node.name),node.get_class(),describe(material),
			",\"instanced\":true" if instanced else ""]
	if not deep: return
	for child: Node in node.get_children(): _walk(child,found,true)

## The generated materials a node draws with: [[material, instanced], ...].
static func _uses(node: Node) -> Array[Array]:
	var uses: Array[Array] = []
	var drawn := node as GeometryInstance3D
	if drawn==null: return uses
	var instanced := node is MultiMeshInstance3D or node is CPUParticles3D or node is GPUParticles3D
	_passes(drawn.material_overlay,instanced,uses)
	if drawn.material_override!=null:
		_passes(drawn.material_override,instanced,uses)
		return uses
	if node is SpriteBase3D: uses.append([of_sprite(node as SpriteBase3D),false])
	elif node is Label3D: uses.append([of_label(node as Label3D),false])
	elif node is MeshInstance3D:
		var shown := node as MeshInstance3D
		for surface in range(shown.mesh.get_surface_count() if shown.mesh!=null else 0):
			var material := shown.get_surface_override_material(surface)
			if material==null: material = shown.mesh.surface_get_material(surface)
			_passes(material,false,uses)
	else:
		var meshes: Array[Mesh] = []
		if node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh!=null: meshes.append((node as MultiMeshInstance3D).multimesh.mesh)
		elif node is CPUParticles3D: meshes.append((node as CPUParticles3D).mesh)
		elif node is GPUParticles3D:
			for index in range((node as GPUParticles3D).draw_passes): meshes.append((node as GPUParticles3D).get_draw_pass_mesh(index))
		for mesh: Mesh in meshes:
			for surface in range(mesh.get_surface_count() if mesh!=null else 0):
				_passes(mesh.surface_get_material(surface),true,uses)
	return uses

## A material and its next passes: the generated ones among them.
static func _passes(material: Material, instanced: bool, uses: Array[Array]) -> void:
	var seen := 0
	while material!=null and seen<PASS_LIMIT:
		if material is BaseMaterial3D: uses.append([material,instanced])
		material = material.next_pass
		seen += 1
