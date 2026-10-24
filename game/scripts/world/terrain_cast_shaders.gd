class_name TerrainCastShaders
extends RefCounted
## The ground's shaders in two forms (2026-10-13). Every ground shader
## discards through the cutaway as its first statement, in the sun's shadow
## passes too, and a shadow program that holds a discard cost 6.3 of the
## 11.8 ms of a frame: the discard being there, not its test (behind a
## uniform that is off it still cost 5.4 ms). So the shader files leave the
## cutaway out of the shadow passes (CUTAWAY_APPLIES, cutaway.gdshaderinc),
## and each has a twin that keeps it there (CUT_IN_SHADOWS). While no cut,
## view or raster is on (CutawayGlobals) no fragment is discarded and the
## files' form casts the same shadow; when one comes on, every ground
## material takes its twin, so what is cut away casts nothing, as before.
##
## This device's picture only, never world state. Main thread only: the
## ground's materials are made when a chunk is shown, never on a worker.

## The ground's shaders (RenderWarmup draws their twins too, so the first
## cut does not compile on sight), and since A4.8 part 8 the blocks' and
## plates' (StructureLooks), which discard the same way.
const SOURCES: Array[String] = [
	"res://scripts/world/terrain_top.gdshader",
	"res://scripts/world/terrain_material_top.gdshader",
	"res://scripts/world/terrain_side.gdshader",
	"res://scripts/world/terrain_cliff.gdshader",
	"res://scripts/world/terrain_ice.gdshader",
	"res://scripts/world/terrain_lava.gdshader",
	"res://art/shaders/world/dr_world_structure.gdshader",
	"res://art/shaders/world/dr_world_structure_glass.gdshader",
	"res://art/shaders/world/dr_world_structure_flat.gdshader",
]
## A twin is its file's code with this define after the head.
const HEAD := "shader_type spatial;"
const DEFINE := "#define CUT_IN_SHADOWS"
## The list of held materials is cleared of freed ones when a cut comes on or
## goes off, and whenever it has grown to this many times its last live size.
const PRUNE_GROWTH := 2
const PRUNE_FLOOR := 256

## A shader as its file holds it -> its twin.
static var _twins := {}
## The ground's materials: [WeakRef of the material, its shader as the file holds it].
static var _held: Array[Array] = []
static var _prune_at := PRUNE_FLOOR
## Whether the ground's materials hold the twins now.
static var cut := false
## What the cutaway asks for, and whether a load shows the other form for
## the moment (the two never write over each other: `cut` is their sum).
static var _asked := false
static var _other := false

## Gives `material` the shader `source` (as its file holds it): a ground
## shader in the form the cutaway asks for now, kept in step from here on;
## any other shader as it is.
static func give(material: ShaderMaterial, source: Shader) -> void:
	if source==null or not SOURCES.has(source.resource_path):
		material.shader = source
		return
	material.shader = twin(source) if cut else source
	_held.append([weakref(material),source])
	if _held.size()>=_prune_at: _refresh()

## The form of `source` that keeps the cutaway in the shadow passes.
static func twin(source: Shader) -> Shader:
	var found: Shader = _twins.get(source)
	if found==null:
		found = Shader.new()
		found.code = source.code.replace(HEAD,HEAD+"\n"+DEFINE)
		_twins[source] = found
	return found

## The shader of a ground material as its file holds it (null: not held).
static func source_of(material: ShaderMaterial) -> Shader:
	if material==null: return null
	for entry: Array in _held:
		if (entry[0] as WeakRef).get_ref()==material: return entry[1]
	return null

## A cut, a view or the raster came on (the twins) or all went off.
static func cut_in_shadows(on: bool) -> void:
	_asked = on
	_settle()

## A load draws the ground in the form the cutaway does not ask for (its
## twins, as a rule), so that form's programs exist before a cut first
## switches to it in play; `false` gives the asked form back.
static func show_other(on: bool) -> void:
	_other = on
	_settle()

static func _settle() -> void:
	var wanted := _asked!=_other
	if wanted==cut: return
	cut = wanted
	_refresh()

## Every live material in the form `cut` asks for; the freed ones dropped.
static func _refresh() -> void:
	var live: Array[Array] = []
	for entry: Array in _held:
		var material := (entry[0] as WeakRef).get_ref() as ShaderMaterial
		if material==null: continue
		var wanted: Shader = twin(entry[1]) if cut else entry[1]
		if material.shader!=wanted: material.shader = wanted
		live.append(entry)
	_held = live
	_prune_at = maxi(PRUNE_FLOOR,live.size()*PRUNE_GROWTH)
