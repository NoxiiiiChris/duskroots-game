extends SceneTree
## The ground's shaders in the sun's shadow passes (TerrainCastShaders,
## CutawayGlobals, 2026-10-13): every ground shader file leaves the cutaway
## out of the shadow passes and has a twin that keeps it there; the ground's
## materials hold the files' form while no cut, view or raster is on and the
## twins as soon as one is, each of the cutaway's globals counts, and freed
## materials are forgotten.

const CUT_GLOBAL := &"cave_cut"

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

## Sets a global and settles at once, as the frame's draw would.
func _put(name: StringName, value: Variant) -> void:
	CutawayGlobals.put(name,value)
	CutawayGlobals.settle()

## Every global back to its off value.
func _all_off() -> void:
	for rect: StringName in CutawayGlobals.RECTS: CutawayGlobals.put(rect,Vector4.ZERO)
	CutawayGlobals.put(CutawayGlobals.CAVE_CUT,DepthCutaway.CAVE_OFF)
	CutawayGlobals.put(CutawayGlobals.VIEW_BAND,Vector4.ZERO)
	CutawayGlobals.put(CutawayGlobals.RIFT_SOG,Vector4.ZERO)
	CutawayGlobals.settle()

func run() -> void:
	# The ground's discard (cutaway_discards) or the blocks' (structure_discards).
	var behind := RegEx.create_from_string("CUTAWAY_APPLIES && [a-z_]+_discards\\(")
	for path: String in TerrainCastShaders.SOURCES:
		var source := load(path) as Shader
		check(source!=null,"%s loads" % path)
		if source==null: continue
		check(behind.search(source.code)!=null,"%s cuts through CUTAWAY_APPLIES" % path)
		var twin := TerrainCastShaders.twin(source)
		check(twin!=source and twin.code!=source.code and twin.code.contains(TerrainCastShaders.DEFINE),"%s has a twin with the define" % path)
		check(TerrainCastShaders.twin(source)==twin,"%s's twin is made once" % path)
	var include := FileAccess.get_file_as_string("res://art/shaders/world/cutaway.gdshaderinc")
	check(include.contains("#ifdef CUT_IN_SHADOWS") and include.contains("#define CUTAWAY_APPLIES (!IN_SHADOW_PASS)"),"the include leaves the cutaway out of the shadow passes unless the twin's define is set")

	_all_off()
	check(not CutawayGlobals.active and not TerrainCastShaders.cut,"nothing is cut at the start")
	var top := load(TerrainCastShaders.SOURCES[0]) as Shader
	var side := load(TerrainCastShaders.SOURCES[2]) as Shader
	var first := ShaderMaterial.new()
	TerrainCastShaders.give(first,top)
	check(first.shader==top,"a ground material holds the file's form while nothing is cut")
	check(TerrainCastShaders.source_of(first)==top,"a held material's file form is known")
	check(TerrainCastShaders.source_of(ShaderMaterial.new())==null,"a material that is not the ground's is not held")

	_put(CUT_GLOBAL,5.0)
	check(CutawayGlobals.active and TerrainCastShaders.cut,"the cave view is a cut")
	check(first.shader==TerrainCastShaders.twin(top),"a cut gives the held material its twin")
	var second := ShaderMaterial.new()
	TerrainCastShaders.give(second,side)
	check(second.shader==TerrainCastShaders.twin(side),"a material made while something is cut starts with its twin")
	check(TerrainCastShaders.source_of(second)==side,"its file form is still known")
	_put(CUT_GLOBAL,DepthCutaway.CAVE_OFF)
	check(not CutawayGlobals.active and first.shader==top and second.shader==side,"with the cut off both hold the files' form again")

	# Each global on its own, as the shader reads it (cutaway_discards).
	for rect: StringName in CutawayGlobals.RECTS:
		_put(rect,Vector4(2.0,2.0,6.0,6.0))
		check(CutawayGlobals.active,"%s with an area is a cut" % rect)
		_put(rect,Vector4(2.0,2.0,2.0,6.0))
		check(not CutawayGlobals.active,"%s without a width is none" % rect)
		_put(rect,Vector4.ZERO)
	_put(CutawayGlobals.VIEW_BAND,Vector4(1.0,1.0,3.0,8.0))
	check(CutawayGlobals.active,"the depth view's band is a cut")
	_put(CutawayGlobals.VIEW_BAND,Vector4(1.0,1.0,3.0,-2.0))
	check(CutawayGlobals.active,"the tunnel view's band (a negative reach) is a cut")
	_put(CutawayGlobals.VIEW_BAND,Vector4(1.0,1.0,3.0,0.0))
	check(not CutawayGlobals.active,"a band without a reach is none")
	_put(CutawayGlobals.RIFT_SOG,Vector4(1.0,1.0,4.0,6.0))
	check(CutawayGlobals.active,"the Riss-Sog's raster is a cut")
	_put(CutawayGlobals.RIFT_SOG,Vector4(1.0,1.0,4.0,0.0))
	check(not CutawayGlobals.active,"a raster without a band is none")
	_put(&"cutaway_floor",3.0)
	_put(&"cutaway_ceiling",6.0)
	_put(&"cutaway_view_floor",2.0)
	check(not CutawayGlobals.active,"the heights alone cut nothing")
	# Two at once: the cut stays until the last one is off.
	_put(CUT_GLOBAL,5.0)
	_put(CutawayGlobals.RIFT_SOG,Vector4(1.0,1.0,4.0,6.0))
	_put(CUT_GLOBAL,DepthCutaway.CAVE_OFF)
	check(CutawayGlobals.active and first.shader==TerrainCastShaders.twin(top),"one of two cuts going off leaves the twins")
	# One view going off and another coming on between two frames (the cave's
	# cut off, the tunnel's band on): the ground's materials are not touched.
	_all_off()
	_put(CUT_GLOBAL,5.0)
	var held_twin := first.shader
	CutawayGlobals.put(CUT_GLOBAL,DepthCutaway.CAVE_OFF)
	check(CutawayGlobals.active and first.shader==held_twin,"a global set alone changes nothing before the frame settles")
	CutawayGlobals.put(CutawayGlobals.VIEW_BAND,Vector4(1.0,1.0,3.0,-2.0))
	CutawayGlobals.settle()
	check(CutawayGlobals.active and first.shader==held_twin,"off and on between two frames keeps the twins")
	_put(CutawayGlobals.RIFT_SOG,Vector4(1.0,1.0,4.0,6.0))
	_all_off()
	check(not CutawayGlobals.active and first.shader==top,"all off: the files' form")

	# Freed materials are forgotten at the next change.
	var before := TerrainCastShaders._held.size()
	for index in range(8): TerrainCastShaders.give(ShaderMaterial.new(),top)
	check(TerrainCastShaders._held.size()==before+8,"materials given are held")
	_put(CUT_GLOBAL,5.0)
	check(TerrainCastShaders._held.size()==before,"freed materials are dropped when a cut comes on")
	_all_off()
	# The list is also cleared when it has grown, without any cut.
	for index in range(TerrainCastShaders.PRUNE_FLOOR*2): TerrainCastShaders.give(ShaderMaterial.new(),top)
	check(TerrainCastShaders._held.size()<TerrainCastShaders.PRUNE_FLOOR,"a grown list drops its freed materials on its own")
	check(first.shader==top and second.shader==side and TerrainCastShaders.source_of(first)==top,"the live ones stay held")
	print("TERRAIN CAST SHADERS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)
