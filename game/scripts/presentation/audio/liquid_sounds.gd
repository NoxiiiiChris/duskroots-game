class_name LiquidSounds
extends SpotLoops
## Liquid sounds of the world (A8, user 2026-09-30: lava and water in one
## system): positional loops (SpotLoops) at the nearest liquid around the
## local player, read from the terrain data the resident chunks already
## hold and from the water model of the edits (TerrainWater, A4.8). Stream
## beds (`stream` cells; a bed the edits dried is silent), the model's
## courses (diverted streams, lava led away; a pit full of lava too, still
## water is silent), lake shores (lake water beside dry ground), waterfalls
## (the chunk bodies' "falls" from the mesher) and lava
## (TerrainAsh.live_lava; lava falls count as lava) and the steam where lava
## meets water (the chunk bodies' "meets", MeetSteam.points) each sound at
## their nearest few spots; lava throws a bubble burst now and then.

## Cells (2 m) scanned around the player, as a radius.
const SCAN_CELLS := 12
## Per kind: the loop and how many spots sound at once.
const KINDS := {
	"stream": {"id":&"sfx_wx_stream","budget":2},
	"shore": {"id":&"sfx_wx_lake_shore","budget":1},
	"waterfall": {"id":&"sfx_wx_waterfall","budget":2},
	"lava": {"id":&"sfx_wx_lava_loop","budget":2},
	"steam": {"id":&"sfx_wx_steam_hiss_loop","budget":1},
}
## Cell kinds whose water is a lake's (TerracedWorldGenerator.Field.cell).
const LAKE_KINDS := ["water_shallow","water_deep"]
## A lava bubble burst every x..y seconds at a sounding lava spot, scattered
## this far around it (m).
const PLOP_ID := &"sfx_wx_lava_plop"
const PLOP_SECONDS := Vector2(1.5,4.0)
const PLOP_SCATTER := 1.5
const LOOP_PREFIX := "liquid_"
const SIDES: Array[Vector2i] = [Vector2i(0,-1),Vector2i(1,0),Vector2i(0,1),Vector2i(-1,0)]

var world: GeneratedWorld
var _plop := 0.0
var _random := RandomNumberGenerator.new()

func _init() -> void:
	name = "LiquidSounds"

func kinds() -> Dictionary:
	return KINDS

func loop_prefix() -> String:
	return LOOP_PREFIX

## Liquid spots around `at` per kind (resident chunks only). Each chunk's
## cells carry the ring around it, so a shore test stays inside one chunk's
## data; only liquid cells become spots.
func spots(at: Vector3) -> Dictionary:
	var found := {}
	for kind: String in KINDS: found[kind] = []
	var metres := TerrainPresenter.CELL_METRES
	var home := Vector2i(floori(at.x/metres),floori(at.z/metres))
	for body: Node3D in _bodies_around(at):
		var cells: Dictionary = body.get_meta("cells",{})
		for c: Vector2i in cells:
			var cell: Dictionary = cells[c]
			var kind := ""
			if cell.has("lava"): kind = "lava"
			elif cell.has("stream"): kind = "stream"
			elif str(cell.get("kind","")) in LAKE_KINDS: kind = "shore"
			if kind.is_empty() or maxi(absi(c.x-home.x),absi(c.y-home.y))>SCAN_CELLS: continue
			if (kind=="lava" and not TerrainAsh.live_lava(world,cell)) or (kind=="shore" and not _shore(cells,c)): continue
			if kind=="stream" and world.water!=null and world.water.dry.has(c): continue
			(found[kind] as Array).append(Vector3((c.x+0.5)*metres,float(cell.get("level",0))*TerrainPresenter.STEP_METRES,(c.y+0.5)*metres))
		for fall: Dictionary in body.get_meta("falls",[]):
			(found.lava if bool(fall.get("lava",false)) else found.waterfall).append(body.to_global(fall.at))
		# A meeting point of two chunks' windows may be listed twice: spots sound SPACING apart.
		for point: Vector3 in MeetSteam.points(body.get_meta("meets",{})):
			if maxi(absi(floori(point.x/metres)-home.x),absi(floori(point.z/metres)-home.y))<=SCAN_CELLS: (found.steam as Array).append(point)
	_courses(home,found)
	return found

## The water model's liquid within SCAN_CELLS of the cell `home` into
## `found`: one spot per 2 m cell, at its surface, a stream where water
## flows, lava where lava flows or stands (a filled pit).
func _courses(home: Vector2i, found: Dictionary) -> void:
	if world.water==null or world.water.columns.is_empty(): return
	var metres := TerrainPresenter.CELL_METRES
	# Cells the scan of the generated water found sound already.
	var seen := {"stream":{},"lava":{}}
	for kind: String in seen:
		for spot: Vector3 in found[kind]: seen[kind][Vector2i(floori(spot.x/metres),floori(spot.z/metres))] = true
	for column: Vector2i in world.water.columns:
		var value: Vector4i = world.water.columns[column]
		var lava := value.z&TerrainWater.FLAG_LAVA!=0
		if value.z&TerrainWater.FLAG_POOL and not lava: continue
		var cell := TerrainWater.cell_of(column)
		var kind := "lava" if lava else "stream"
		if seen[kind].has(cell) or maxi(absi(cell.x-home.x),absi(cell.y-home.y))>SCAN_CELLS: continue
		seen[kind][cell] = true
		(found[kind] as Array).append(Vector3((cell.x+0.5)*metres,float(value.x)*TerrainPresenter.STEP_METRES,(cell.y+0.5)*metres))

## Whether a lake cell borders dry ground.
static func _shore(cells: Dictionary, at: Vector2i) -> bool:
	for side: Vector2i in SIDES:
		var other: Dictionary = cells.get(at+side,{})
		if not other.is_empty() and str(other.get("kind",""))=="ground": return true
	return false

## The resident chunk bodies within SCAN_CELLS of `at`.
func _bodies_around(at: Vector3) -> Array[Node3D]:
	var result: Array[Node3D] = []
	var reach := Vector3.ONE*SCAN_CELLS*TerrainPresenter.CELL_METRES
	var low := ChunkRuntimeCoordinator.coord_for_position(at-reach)
	var high := ChunkRuntimeCoordinator.coord_for_position(at+reach)
	for y in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			var body: Node3D = world.terrain.get(ChunkRuntimeCoordinator.key_for(ChunkCoord.create(x,y)))
			if body!=null and is_instance_valid(body): result.append(body)
	return result

## Now and then a bubble bursts at a sounding lava spot.
func extras(audio: AudioDirector, delta: float) -> void:
	_plop -= delta
	if _plop>0.0: return
	_plop = _random.randf_range(PLOP_SECONDS.x,PLOP_SECONDS.y)
	var lava := []
	for key: String in _sounding:
		if key.begins_with("lava/"): lava.append(_targets[key])
	if lava.is_empty(): return
	var spot: Vector3 = lava[_random.randi_range(0,lava.size()-1)]
	audio.play(PLOP_ID,spot+Vector3(_random.randf_range(-PLOP_SCATTER,PLOP_SCATTER),0.0,_random.randf_range(-PLOP_SCATTER,PLOP_SCATTER)))
