extends SceneTree
## The looks the engine generates a shader for (GeneratedLooks), headless.
## A look that is missing from the catalogue compiles its shader at its first
## draw in play (67 to 107 ms a frame, read on 2026-10-13), so this fails for
## one that is:
##   * the engine's key properties exist on a material, every entry sets
##     properties a material has, and no two entries are one key;
##   * a sprite's inner material follows its flags, and one with flags the
##     catalogue does not hold is named with the entry to add;
##   * the warm-up draws every entry;
##   * the looks of the structure factory, of the particle builders and of
##     the prompt are held, a material's next pass is read, and nothing an
##     open world shows in WORLD_FRAMES frames is missing: every node that
##     comes into the tree is read a frame later, the whole tree now and then.

const CaptureStart := preload("res://tests/capture_start.gd")
const SEED := "1"
const WORLD_FRAMES := 600
## The tree is read this often while the world runs.
const READ_EVERY := 60
## Frames the audio server gets to release stopped streams before the exit.
const QUIET_FRAMES := 30

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	catalogue()
	sprites()
	builders()
	await world()
	print("GENERATED LOOKS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func catalogue() -> void:
	var plain := StandardMaterial3D.new()
	var missing := PackedStringArray()
	for property: StringName in GeneratedLooks.KEY_PROPERTIES:
		if plain.get(property)==null: missing.append(property)
	check(missing.is_empty(),"a material has every key property (%s)" % ", ".join(missing))
	var keys := {}
	var twice := PackedStringArray()
	var unset := PackedStringArray()
	for look: Dictionary in GeneratedLooks.LOOKS:
		var material := GeneratedLooks.build(look)
		var values: Dictionary = look.get("set",{})
		for property: String in values:
			if plain.get(property)==null or material.get(property)!=values[property]: unset.append("%s.%s" % [look.name,property])
		var key := GeneratedLooks.signature(material)+str(look.get("instanced",false))
		if keys.has(key): twice.append("%s = %s" % [look.name,keys[key]])
		keys[key] = look.name
	check(unset.is_empty(),"every entry sets properties a material has (%s)" % ", ".join(unset))
	check(twice.is_empty(),"no two entries are one key (%s)" % ", ".join(twice))
	check(GeneratedLooks.signature(plain)==GeneratedLooks.signature(StandardMaterial3D.new()),"two new materials are one key")
	var tinted := StandardMaterial3D.new()
	tinted.albedo_color = Color(0.2,0.4,0.6,0.5)
	tinted.roughness = 0.3
	tinted.albedo_texture = ImageTexture.create_from_image(Image.create(1,1,false,Image.FORMAT_RGBA8))
	check(GeneratedLooks.signature(tinted)==GeneratedLooks.signature(plain),"a colour, a float and a texture are no part of the key")
	var names: Array = RenderWarmup.collect().map(func(entry: Dictionary) -> String: return entry.name)
	var undrawn := GeneratedLooks.LOOKS.filter(func(look: Dictionary) -> bool: return not names.has("look: "+str(look.name)))
	check(undrawn.is_empty(),"the warm-up draws every entry (%d missing)" % undrawn.size())

func sprites() -> void:
	var sprite := Sprite3D.new()
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.no_depth_test = true
	sprite.shaded = false
	var inner := GeneratedLooks.of_sprite(sprite)
	check(inner.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED and inner.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA and inner.no_depth_test
		and inner.billboard_mode==BaseMaterial3D.BILLBOARD_ENABLED and inner.billboard_keep_scale and inner.vertex_color_use_as_albedo
		and inner.cull_mode==BaseMaterial3D.CULL_DISABLED,"a sprite's inner material follows its flags")
	check(GeneratedLooks.unknown_in(sprite).is_empty(),"a sprite with the prompt's flags is held")
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	check(GeneratedLooks.of_sprite(sprite).transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR,"a sprite that discards is an alpha scissor")
	sprite.fixed_size = true
	var named := GeneratedLooks.unknown_in(sprite)
	check(named.size()==1 and named[0].contains("\"fixed_size\":true"),"a sprite the catalogue does not hold is named with its entry (%s)" % str(named))
	var own := ShaderMaterial.new()
	sprite.material_override = own
	check(GeneratedLooks.unknown_in(sprite).is_empty(),"a sprite with a material of its own generates none")
	var second := StandardMaterial3D.new()
	second.grow = true
	own.next_pass = second
	named = GeneratedLooks.unknown_of(sprite)
	check(named.size()==1 and named[0].contains("\"grow\":true"),"a material's next pass is read (%s)" % str(named))
	sprite.free()

## A bare node that draws `material`, through a MultiMesh when `instanced`.
func _shown(material: Material, instanced: bool) -> GeometryInstance3D:
	var quad := QuadMesh.new()
	quad.material = material
	if not instanced:
		var mesh := MeshInstance3D.new()
		mesh.mesh = quad
		return mesh
	var multi := MultiMeshInstance3D.new()
	multi.multimesh = MultiMesh.new()
	multi.multimesh.mesh = quad
	return multi

func builders() -> void:
	var made := {
		"vertex colour":StructureLooks.vertex_colour(),"flat":StructureLooks.flat(Color.WHITE),"flat, see-through":StructureLooks.flat(Color(1,1,1,0.5)),
		"flat, unshaded":StructureLooks.flat(Color.WHITE,true),"flat, unshaded and see-through":StructureLooks.flat(Color(1,1,1,0.5),true),
		"glow":StructureLooks.glow(Color.WHITE),"line":StructureLooks.line_material(),"outline":StructureLooks.material("outline"),
		"glass":StructureLooks.material("glass"),"flat:808080":StructureLooks.material("flat:808080"),"glow:ffffff":StructureLooks.material("glow:ffffff"),
		"natural plate":StructureLooks.material("ntop:"+str(TerrainPresenter.TOP_SETS[0])),
	}
	var missing := PackedStringArray()
	for name: String in made:
		var node := _shown(made[name],false)
		for entry: String in GeneratedLooks.unknown_in(node): missing.append(name+" "+entry)
		node.free()
	for vapour: bool in [false,true]:
		var node := _shown(WaterfallSpray.particle(1.0,vapour).material,true)
		for entry: String in GeneratedLooks.unknown_in(node): missing.append("spray "+entry)
		node.free()
	var prompt := InteractPrompt.new()
	for entry: String in GeneratedLooks.unknown_in(prompt): missing.append("prompt "+entry)
	prompt.free()
	check(missing.is_empty(),"the structure factory's, the spray's and the prompt's looks are held (%d missing)" % missing.size())
	for entry: String in missing: print("NOT HELD: "+entry)

func world() -> void:
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.developer_seed = SEED
	app.open_world(null)
	check(await CaptureStart.wait_ready(self,app),"the world opens")
	app.begin()
	var missing := {}
	var added: Array[Node] = []
	node_added.connect(func(node: Node) -> void: added.append(node))
	for frame in range(WORLD_FRAMES):
		await process_frame
		for node: Node in added:
			if not is_instance_valid(node): continue
			for entry: String in GeneratedLooks.unknown_of(node): missing[entry.get_slice(": ",1)] = entry
		added.clear()
		if frame%READ_EVERY!=0: continue
		for entry: String in GeneratedLooks.unknown_in(root): missing[entry.get_slice(": ",1)] = entry
	check(missing.is_empty(),"nothing an open world shows is missing from the catalogue (%d missing)" % missing.size())
	for entry: String in missing.values(): print("NOT HELD: "+entry)
	# A stream still playing when the process ends is held by the audio
	# server, which the engine reports as an error (test_load_job).
	for player: Node in app.find_children("*","AudioStreamPlayer",true,false)+app.find_children("*","AudioStreamPlayer3D",true,false):
		player.call("stop")
	app.queue_free()
	for frame in range(QUIET_FRAMES): await process_frame
