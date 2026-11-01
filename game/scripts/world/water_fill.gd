class_name WaterFill
extends Node
## The fill animation of edit water (A4.8; user 2026-09-30: the water takes
## its settled state at once and is shown filling in over one to two
## seconds). After an edit the water model tells what it changed
## (TerrainWater.before, dry_before); plan() turns that into the fresh
## columns, column -> Vector2(delay (s), rise (m)):
##   * a course's water runs in from where it came, along its columns'
##     distance from the source (the column value's w), at least
##     FRONT_SPEED columns a second and all of it within FRONT_SECONDS;
##   * a pool rises as one surface from the bottom of its pit (its lowest
##     ground, or the level it stood at before), and the dry columns round
##     it sink with it, so its outline's corners go along;
##   * a stream bed that gets its generated water back fills at once;
##   * a tunnel's liquid (TerrainWater.below) runs in and rises the same way
##     on its column, where the open top's water there did not change.
## Water already there (a lake, a generated stream the course follows) does
## not fill again, but a pit dug into it does. A chunk whose new mesh shows
## fresh columns gets a
## WaterFill child (attach): per-chunk copies of its liquid materials that
## read a mask of those columns (terrain_water_fill.gdshaderinc), advanced
## every frame and dropped once the last column has risen. Water that the
## update took away drains the same way backwards (user 2026-10-04):
## drained() names its columns, drain() keeps the old mesh's liquid surfaces
## on them for the time they sink and thin out. Presentation only: the
## state is the model's, the same on every peer. A new fill and a drain each
## sound once where their water runs in or away (_sound).

const NAME := "WaterFill"
const DRAIN_NAME := "WaterDrain"
## The front's least speed (columns per second) and its longest run (s); the
## time one column takes to rise (s).
const FRONT_SPEED := 24.0
const FRONT_SECONDS := 1.0
const RISE_SECONDS := 0.6
## The highest rise the mask holds (m): the deepest dug ground.
const MAX_RISE := -TerrainEdits.MIN_HEIGHT*TerrainEdits.STEP_METRES
## The liquid surfaces (TerrainPresenter.SHADERS) that fill.
const KINDS := ["water","stream","lava"]
## The sounds of a fill that starts and of a drain that starts.
const FILL_SOUND := &"sfx_wx_fill_in"
const DRAIN_SOUND := &"sfx_wx_drain_out"

var _visual: MeshInstance3D
var _surfaces: Array[int] = []
var _copies: Array[ShaderMaterial] = []
var _time := 0.0
var _duration := 0.0
var _plan := {}
## A draining animation's own copy of the old liquid surfaces.
var _temporary: MeshInstance3D

## The fresh columns of the water model's last update (see above).
static func plan(water: TerrainWater) -> Dictionary:
	var result := {}
	if water==null: return result
	# column -> its fresh liquid (Vector4i).
	var fresh := {}
	# Pools (keys: _fresh) -> {base: lowest level it rises from, columns}.
	var pools := {}
	for column: Vector2i in water.before:
		var now: Variant = water.columns.get(column)
		if now==null: continue
		var value: Vector4i = now
		var old: Variant = water.before[column]
		if old!=null:
			if (old as Vector4i).x>=value.x: continue
		elif _natural(water,column,true) and not (value.z&TerrainWater.FLAG_POOL!=0 and water.dug(column)): continue
		_fresh(fresh,pools,column,value,old,true)
	for place: Vector3i in water.below_before:
		var now: Variant = water.below.get(place)
		var column := Vector2i(place.x,place.y)
		var old: Variant = water.below_before[place]
		if now==null or fresh.has(column) or water.before.has(column) or (old!=null and (old as Vector4i).x>=(now as Vector4i).x): continue
		_fresh(fresh,pools,column,now,old,false)
	if not fresh.is_empty():
		var low := TerrainWater.HIGH
		var high := -TerrainWater.HIGH
		for column: Vector2i in fresh:
			low = mini(low,(fresh[column] as Vector4i).w)
			high = maxi(high,(fresh[column] as Vector4i).w)
		var speed := maxf(FRONT_SPEED,float(high-low)/FRONT_SECONDS)
		for column: Vector2i in fresh: result[column] = Vector2(float((fresh[column] as Vector4i).w-low)/speed,0.0)
	for key: Vector4i in pools:
		var rise := float(key.x-int(pools[key].base))*TerrainEdits.STEP_METRES
		for column: Vector2i in pools[key].columns:
			var delay: float = (result[column] as Vector2).x
			result[column] = Vector2(delay,rise)
			if key.w==0: continue
			for dy in range(-1,2):
				for dx in range(-1,2):
					var shore := column+Vector2i(dx,dy)
					if result.has(shore) or water.columns.has(shore) or _natural(water,shore,false): continue
					result[shore] = Vector2(delay,rise)
	for cell: Vector2i in water.dry_before:
		if not bool(water.dry_before[cell]) or water.dry.has(cell): continue
		for y in range(TerrainWater.CELL_COLUMNS):
			for x in range(TerrainWater.CELL_COLUMNS):
				var column := cell*TerrainWater.CELL_COLUMNS+Vector2i(x,y)
				if not result.has(column): result[column] = Vector2.ZERO
	return result

## Notes a fresh column's liquid in `fresh` and, for a pool, in `pools`
## (keyed Vector4i(level, distance, lava flag, 1 on an open top: its dry
## shore sinks with it; a tunnel's walls do not)).
static func _fresh(fresh: Dictionary, pools: Dictionary, column: Vector2i, value: Vector4i, old: Variant, top: bool) -> void:
	fresh[column] = value
	if value.z&TerrainWater.FLAG_POOL==0: return
	var key := Vector4i(value.x,value.w,value.z&TerrainWater.FLAG_LAVA,1 if top else 0)
	var base: int = (old as Vector4i).x if old!=null else value.y
	if not pools.has(key): pools[key] = {"base":base,"columns":[]}
	pools[key].base = mini(int(pools[key].base),base)
	(pools[key].columns as Array).append(column)

## The columns whose water the last update took away or lowered, column ->
## Vector2(0, the height (m) it sinks by): the model's water that is gone
## or stands lower, and the stream beds that lost their generated water.
static func drained(water: TerrainWater) -> Dictionary:
	var result := {}
	if water==null: return result
	for column: Vector2i in water.before:
		var old: Variant = water.before[column]
		if old==null: continue
		var was: Vector4i = old
		var now: Variant = water.columns.get(column)
		if now!=null and (now as Vector4i).x>=was.x: continue
		result[column] = Vector2(0.0,float(was.x-((now as Vector4i).x if now!=null else was.y))*TerrainEdits.STEP_METRES)
	for place: Vector3i in water.below_before:
		var old: Variant = water.below_before[place]
		var column := Vector2i(place.x,place.y)
		if old==null or result.has(column) or water.before.has(column): continue
		var was: Vector4i = old
		var now: Variant = water.below.get(place)
		if now!=null and (now as Vector4i).x>=was.x: continue
		result[column] = Vector2(0.0,float(was.x-((now as Vector4i).x if now!=null else was.y))*TerrainEdits.STEP_METRES)
	for cell: Vector2i in water.dry_before:
		if bool(water.dry_before[cell]) or not water.dry.has(cell): continue
		for y in range(TerrainWater.CELL_COLUMNS):
			for x in range(TerrainWater.CELL_COLUMNS):
				var column := cell*TerrainWater.CELL_COLUMNS+Vector2i(x,y)
				if not result.has(column): result[column] = Vector2.ZERO
	return result

## Whether natural water (a lake, a generated stream or its basin) stood on
## the column before the update (`then`) or stands there now.
static func _natural(water: TerrainWater, column: Vector2i, then: bool) -> bool:
	if water.lake_level(column)!=TerrainEdits.NO_WATER: return true
	var cell := TerrainWater.cell_of(column)
	if water.field.stream_info(cell.x,cell.y).is_empty(): return false
	return not bool(water.dry_before.get(cell,water.dry.has(cell))) if then else not water.dry.has(cell)

## Animates the fresh columns of `plan` that lie in `body`'s chunk (its
## first column `origin`) on the liquid surfaces of its new GroundMesh;
## nothing when it shows none of them. `running` is what stop() returned
## for the mesh before: without new columns that animation goes on where it
## was, with them it starts again together with them.
static func attach(body: StaticBody3D, origin: Vector2i, plan: Dictionary, running: Dictionary = {}) -> void:
	var fresh := plan
	var started := 0.0 if not plan.is_empty() else float(running.get("time",0.0))
	if not running.is_empty():
		plan = plan.duplicate()
		plan.merge(running.plan)
	if plan.is_empty(): return
	var mask := _mask(origin,plan)
	if mask.is_empty(): return
	var visual := body.get_node("GroundMesh") as MeshInstance3D
	var fill := WaterFill.new()
	fill.name = NAME
	fill._visual = visual
	fill._plan = plan
	fill._time = started
	fill._duration = float(mask.last)+RISE_SECONDS
	for index in range(visual.mesh.get_surface_count()):
		var material := visual.mesh.surface_get_material(index) as ShaderMaterial
		if material==null or not _fills(material): continue
		var copy := _copy(material,mask.texture,origin,started,false)
		visual.set_surface_override_material(index,copy)
		fill._surfaces.append(index)
		fill._copies.append(copy)
	if fill._copies.is_empty():
		fill.free()
		return
	body.add_child(fill)
	# Only fresh columns start a fill; an animation that goes on is silent.
	_sound(body,FILL_SOUND,visual.mesh,fill._surfaces,fresh)

## Lets the water on the columns of `plan` (drained) in `body`'s chunk drain
## away: called before the chunk's mesh is replaced, it keeps the old
## mesh's liquid surfaces on those columns until they have sunk.
static func drain(body: StaticBody3D, origin: Vector2i, plan: Dictionary) -> void:
	if plan.is_empty(): return
	var mask := _mask(origin,plan)
	if mask.is_empty(): return
	var old := (body.get_node("GroundMesh") as MeshInstance3D).mesh
	var mesh := ArrayMesh.new()
	var fill := WaterFill.new()
	fill.name = DRAIN_NAME
	fill._duration = float(mask.last)+RISE_SECONDS
	for index in range(old.get_surface_count()):
		var material := old.surface_get_material(index) as ShaderMaterial
		if material==null or not _fills(material): continue
		mesh.add_surface_from_arrays(old.surface_get_primitive_type(index),old.surface_get_arrays(index))
		var copy := _copy(material,mask.texture,origin,0.0,true)
		mesh.surface_set_material(mesh.get_surface_count()-1,copy)
		fill._copies.append(copy)
	if fill._copies.is_empty():
		fill.free()
		return
	fill._temporary = MeshInstance3D.new()
	fill._temporary.mesh = mesh
	fill._temporary.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fill.add_child(fill._temporary)
	body.add_child(fill)
	_sound(body,DRAIN_SOUND,mesh,range(mesh.get_surface_count()),plan)

## Plays `sound` once at the middle of the surfaces `indices` of `mesh` (a
## chunk's, its vertices in world space) over the columns of `columns`; silent
## outside the game (`body` finds the audio) and where no such surface lies.
static func _sound(body: StaticBody3D, sound: StringName, mesh: Mesh, indices: Array, columns: Dictionary) -> void:
	var audio := AudioDirector.of(body)
	if audio==null or columns.is_empty(): return
	var sum := Vector3.ZERO
	var count := 0
	for index: int in indices:
		var vertices: PackedVector3Array = mesh.surface_get_arrays(index)[Mesh.ARRAY_VERTEX]
		for vertex: Vector3 in vertices:
			if not columns.has(TerrainEdits.column_at(vertex.x,vertex.z)): continue
			sum += vertex
			count += 1
	if count>0: audio.play(sound,sum/float(count))

## The mask of a chunk's columns in `plan` ({texture, last (the longest
## delay)}); empty when the chunk holds none.
static func _mask(origin: Vector2i, plan: Dictionary) -> Dictionary:
	var size := TerrainEdits.CHUNK_COLUMNS
	var image := Image.create(size,size,false,Image.FORMAT_RGBA8)
	var last := -1.0
	for y in range(size):
		for x in range(size):
			var entry: Variant = plan.get(origin+Vector2i(x,y))
			if entry==null: continue
			var value: Vector2 = entry
			image.set_pixel(x,y,Color(clampf(value.x/FRONT_SECONDS,0.0,1.0),clampf(value.y/MAX_RISE,0.0,1.0),1.0,1.0))
			last = maxf(last,value.x)
	return {} if last<0.0 else {"texture":ImageTexture.create_from_image(image),"last":last}

## A liquid material's copy that fills in (or drains away) the mask's columns.
static func _copy(material: ShaderMaterial, mask: Texture2D, origin: Vector2i, started: float, drains: bool) -> ShaderMaterial:
	var copy := material.duplicate() as ShaderMaterial
	# A ground material's copy follows the cutaway like the one it was made of.
	var held := TerrainCastShaders.source_of(material)
	if held!=null: TerrainCastShaders.give(copy,held)
	copy.set_shader_parameter("fill_active",true)
	copy.set_shader_parameter("fill_drain",drains)
	copy.set_shader_parameter("fill_mask",mask)
	copy.set_shader_parameter("fill_origin",Vector2(origin)*TerrainEdits.COLUMN_METRES)
	copy.set_shader_parameter("fill_metres",float(TerrainEdits.CHUNK_COLUMNS)*TerrainEdits.COLUMN_METRES)
	copy.set_shader_parameter("fill_max_delay",FRONT_SECONDS)
	copy.set_shader_parameter("fill_max_rise",MAX_RISE)
	copy.set_shader_parameter("fill_rise_seconds",RISE_SECONDS)
	copy.set_shader_parameter("fill_time",started)
	return copy

## Ends `body`'s running animation (before its mesh is replaced: the copies
## belong to the old surfaces). Returns {plan, time} for attach() to go on
## with on the new mesh; empty when none ran.
static func stop(body: StaticBody3D) -> Dictionary:
	var fill := body.get_node_or_null(NAME) as WaterFill
	if fill==null: return {}
	var running := {} if fill._copies.is_empty() else {"plan":fill._plan,"time":fill._time}
	fill._finish()
	body.remove_child(fill)
	fill.queue_free()
	return running

static func _fills(material: ShaderMaterial) -> bool:
	# A ground material may hold its shader's twin (TerrainCastShaders).
	var held := TerrainCastShaders.source_of(material)
	var shader := held if held!=null else material.shader
	for kind: String in KINDS:
		if shader==TerrainPresenter.shader(kind): return true
	return false

## Shows the animation `seconds` in (a review tool holds it, with its
## processing off, and shoots its stages).
func seek(seconds: float) -> void:
	_time = seconds
	for copy: ShaderMaterial in _copies: copy.set_shader_parameter("fill_time",_time)

func _process(delta: float) -> void:
	seek(_time+delta)
	if _time<_duration: return
	_finish()
	queue_free()

func _finish() -> void:
	if not is_instance_valid(_visual): return
	for index: int in _surfaces:
		if index<_visual.get_surface_override_material_count(): _visual.set_surface_override_material(index,null)
	_copies.clear()
	_surfaces.clear()
