extends SceneTree
## The looks of blocks and plates (A4.8 part 8, package 5, build-rework.md
## §2.8, §2.9), headless:
##   * every material key of StructureLooks is a ShaderMaterial of the
##     structure shaders with the look of the StandardMaterial3D it replaced
##     (pattern, pack tile, tint, the natural plates' scale, glass, the
##     unshaded outline and glow), made once per key;
##   * the structure shaders discard per fragment behind CUTAWAY_APPLIES and
##     the lit ones take the cave memory's grey; the discard holds the cave's
##     cut, the depth and tunnel views and the Riss-Sog's raster, but not the
##     home's own cut (a cellar's too), which stays CPU geometry with its caps
##     (StructureCutaway.cut_top);
##   * TerrainCastShaders holds the materials: their twins come with a cut
##     and go with it;
##   * the warm-up draws each structure shader and its twin, no generated look
##     is kept for them, and a chunk's merged mesh holds none;
##   * package 5b: a core and an echo go with the cuts as one piece by their
##     foot (CutawayPieces), and a cave remembers finds and built furniture:
##     the lit world pieces (but a creature's parts) and the prop sprites
##     take the memory's grey.

const SURFACE := "res://art/shaders/world/dr_world_structure.gdshader"
const GLASS := "res://art/shaders/world/dr_world_structure_glass.gdshader"
const FLAT := "res://art/shaders/world/dr_world_structure_flat.gdshader"
const INCLUDE := "res://art/shaders/world/dr_world_structure.gdshaderinc"
const TWIN_SUFFIX := " (cut in the shadow passes)"
## A cave cut over some floor (world y, m) for the twins' check.
const SOME_CUT := 5.0
## A piece's level (steps) and how far under its foot a cave's cut lies (m).
const PIECE_LEVEL := 40
const CUT_BELOW_FOOT := 0.5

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
	_keys()
	_shaders()
	_twins()
	_warmup()
	_mesh()
	_memory()
	await _pieces()
	print("BUILD LOOKS TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## The shader file a structure material holds, "" when TerrainCastShaders
## does not hold it.
static func _source(material: Material) -> String:
	var held := TerrainCastShaders.source_of(material as ShaderMaterial)
	return held.resource_path if held!=null else ""

func _keys() -> void:
	var top := StructureLooks.material("top:stone") as ShaderMaterial
	check(_source(top)==SURFACE,"a block's top is drawn by the lit structure shader: %s" % _source(top))
	check(top.get_shader_parameter(&"albedo_texture") is Texture2D and top.get_shader_parameter(&"albedo")==null,"its pack tile, untinted")
	check(StructureLooks.material("top:stone")==top,"one material per key")
	var side := StructureLooks.material("side:planks") as ShaderMaterial
	check(_source(side)==SURFACE and side.get_shader_parameter(&"albedo_texture")==MaterialLooks.pattern("planks","side"),"a side shows the material's 16 px pattern")
	var see := StructureLooks.material("top:glass") as ShaderMaterial
	var opacity := float(MaterialLooks.OPACITY["glass"])
	check(_source(see)==GLASS and is_equal_approx((see.get_shader_parameter(&"albedo") as Color).a,opacity),"a see-through material is blended at its opacity")
	var pane := StructureLooks.material("glass") as ShaderMaterial
	check(_source(pane)==GLASS and pane.get_shader_parameter(&"albedo")==StructureLooks.GLASS,"a window's pane is glass")
	var flat := StructureLooks.material("flat:808080") as ShaderMaterial
	check(_source(flat)==SURFACE and flat.get_shader_parameter(&"albedo")==Color("808080") and flat.get_shader_parameter(&"albedo_texture")==null,"a flat colour is lit, without a texture")
	var glow := StructureLooks.material("glow:ffd890") as ShaderMaterial
	check(_source(glow)==FLAT and glow.get_shader_parameter(&"albedo")==Color("ffd890"),"a lamp's shade glows unshaded")
	var outline := StructureLooks.material("outline") as ShaderMaterial
	check(_source(outline)==FLAT and outline.get_shader_parameter(&"albedo")==StructureLooks.NAVY,"the outline is unshaded navy")
	var texture_set := str(TerrainPresenter.TOP_SETS[0])
	var natural_top := StructureLooks.material("ntop:"+texture_set) as ShaderMaterial
	var top_scale := TerrainEdits.COLUMN_METRES/TerrainPresenter.TOP_TILE_METRES
	check(_source(natural_top)==SURFACE and natural_top.get_shader_parameter(&"uv1_scale")==Vector2(top_scale,top_scale),"a natural plate's top keeps the terrain's scale")
	check(natural_top.get_shader_parameter(&"albedo_texture") is Texture2D,"and its biome's pack top")
	var tone := Color("a0c080")
	var natural_side := StructureLooks.material("nside:"+TerrainPresenter._side_set(texture_set)+":"+tone.to_html(false)) as ShaderMaterial
	var side_scale := TerrainEdits.COLUMN_METRES/TerrainPresenter.CELL_METRES
	check(natural_side.get_shader_parameter(&"uv1_scale")==Vector2(side_scale,side_scale),"a natural plate's side keeps the cliff's scale")
	check((natural_side.get_shader_parameter(&"albedo") as Color).is_equal_approx(tone.darkened(0.08)),"its biome tone, darkened on the side")

func _shaders() -> void:
	var include := FileAccess.get_file_as_string(INCLUDE)
	check(include.contains("#include \"res://art/shaders/world/cutaway.gdshaderinc\"") and include.contains("#include \"res://art/shaders/world/cave_memory.gdshaderinc\""),
		"the structure include takes the cutaway's and the memory's")
	var start := include.find("bool structure_discards(")
	var discard := include.substr(start,include.find("\n}",start)-start)
	check(start>=0 and discard.contains("cave_cut") and discard.contains("cutaway_view_discards("),
		"the discard holds the cave's cut, the depth and tunnel views and the Riss-Sog's raster")
	for home: String in ["cutaway_rect","cutaway_near_row","cutaway_near_col","cutaway_outer","cutaway_in_cut(","cutaway_hides(","cutaway_discards("]:
		check(not discard.contains(home),"the home's own cut stays CPU geometry: the discard leaves %s alone" % home)
	for path: String in [SURFACE,GLASS,FLAT]:
		var code := (load(path) as Shader).code
		check(code.begins_with(TerrainCastShaders.HEAD),"%s starts with the head its twin's define follows" % path)
		check(code.contains("CUTAWAY_APPLIES && structure_discards("),"%s discards per fragment behind CUTAWAY_APPLIES" % path)
		check(code.contains("cave_memory_emission(")==(path!=FLAT),"%s takes the memory's grey when it is lit" % path)
		check(TerrainCastShaders.SOURCES.has(path),"%s is one of TerrainCastShaders' sources" % path)
	check((load(GLASS) as Shader).code.contains("ALPHA = "),"glass is blended")
	check((load(FLAT) as Shader).code.contains("render_mode unshaded"),"the outline and the glow are unshaded")

## Sets a global and settles at once, as the frame's draw would.
func _put(name: StringName, value: Variant) -> void:
	CutawayGlobals.put(name,value)
	CutawayGlobals.settle()

func _twins() -> void:
	var made: Array[ShaderMaterial] = []
	for key: String in ["top:stone","top:glass","outline"]: made.append(StructureLooks.material(key) as ShaderMaterial)
	_put(CutawayGlobals.CAVE_CUT,SOME_CUT)
	for material: ShaderMaterial in made:
		var source := TerrainCastShaders.source_of(material)
		check(source!=null and material.shader==TerrainCastShaders.twin(source),"a cut gives %s its twin" % _source(material))
	var later := StructureLooks.material("side:cobblestone") as ShaderMaterial
	check(later.shader==TerrainCastShaders.twin(load(SURFACE) as Shader),"a material made while something is cut starts with its twin")
	_put(CutawayGlobals.CAVE_CUT,DepthCutaway.CAVE_OFF)
	made.append(later)
	for material: ShaderMaterial in made:
		check(material.shader==TerrainCastShaders.source_of(material),"with the cut off %s holds its file's form" % _source(material))

func _warmup() -> void:
	var names := {}
	for entry: Dictionary in RenderWarmup.collect(): names[str(entry.name)] = true
	for path: String in [SURFACE,GLASS,FLAT]:
		check(names.has(path) and names.has(path+TWIN_SUFFIX),"the warm-up draws %s and its twin" % path)
	for look: Dictionary in GeneratedLooks.LOOKS:
		check(not str(look.name).begins_with("structure"),"no generated look is kept for the structures: %s" % look.name)

func _mesh() -> void:
	var boxes := StructureBoxes.new()
	boxes.box(Vector3.ZERO,Vector3(0.5,0.5,0.5),"top:stone","side:stone")
	boxes.box(Vector3(1.0,0.0,0.0),Vector3(1.5,0.5,0.5),"glass","glass")
	boxes.box(Vector3(2.0,0.0,0.0),Vector3(2.5,0.5,0.5),"glow:ffd890","flat:6a4a30")
	boxes.strip(Vector2.ZERO,Vector2(0.5,0.0),0.504,PlateLook.OUTLINE_WIDTH,Vector2(0.25,0.25))
	var mesh := boxes.commit()
	var node := MeshInstance3D.new()
	node.mesh = mesh
	check(GeneratedLooks.unknown_in(node).is_empty(),"a chunk's merged mesh holds no generated look")
	var sources := {}
	for index in range(mesh.get_surface_count()): sources[_source(mesh.surface_get_material(index))] = true
	check(sources.keys().all(func(path: String) -> bool: return path in [SURFACE,GLASS,FLAT]) and sources.size()==3,"every surface is drawn by a structure shader: %s" % [sources.keys()])
	node.free()

func _memory() -> void:
	var lit := FileAccess.get_file_as_string(WorldPieces.LIT.resource_path)
	check(lit.contains("cave_memory.gdshaderinc") and lit.contains("if (!sog_only) EMISSION = cave_memory_emission("),"a lit world piece (a find) takes the memory's grey, a creature's part does not")
	var props := FileAccess.get_file_as_string(WorldPropScatter.WIND_SHADER)
	check(props.contains("cave_memory.gdshaderinc") and props.contains("EMISSION += cave_memory_emission("),"a prop sprite (built furniture) takes the memory's grey")

## A piece's value as the structure layer holds it.
static func _value(kind: String, data: Dictionary) -> Dictionary:
	return {"id":"%s:1:%d:1" % [kind,PIECE_LEVEL],"kind":kind,"column":Vector2i.ONE,"level":PIECE_LEVEL,"rot":0,"owner":"tester","data":data}

func _pieces() -> void:
	var presenter := StructurePresenter.new()
	var pieces := StructurePieces.new()
	pieces.view = presenter
	var holder := Node3D.new()
	root.add_child(holder)
	var body := StaticBody3D.new()
	holder.add_child(body)
	var base := Vector3(TerrainEdits.COLUMN_METRES,float(PIECE_LEVEL)*TerrainEdits.STEP_METRES,TerrainEdits.COLUMN_METRES)
	pieces._core(holder,body,_value("core",{"stage":2,"paid":{},"distrust":[]}),base)
	pieces._echo(holder,_value("echo",{"matter":{"stone":3}}),base)
	for name: String in ["Core","Echo"]:
		var node := holder.get_node(name) as Node3D
		check(node!=null and node.has_meta(CutawayPieces.FOLLOWED_META),"a %s goes with the cuts as one piece" % name)
	var plinth: MeshInstance3D = null
	for child: Node in holder.get_node("Core").get_children():
		if child is MeshInstance3D and plinth==null: plinth = child
	await process_frame
	CutawayGlobals.put(CutawayGlobals.CAVE_CUT,base.y-CUT_BELOW_FOOT)
	CutawayPieces.tick()
	check(plinth!=null and plinth.layers==0,"its plinth is hidden while its foot lies above the cave's cut")
	CutawayGlobals.put(CutawayGlobals.CAVE_CUT,DepthCutaway.CAVE_OFF)
	CutawayPieces.tick()
	check(plinth!=null and plinth.layers!=0,"and shows again with the cut off")
	holder.queue_free()
	presenter.free()
