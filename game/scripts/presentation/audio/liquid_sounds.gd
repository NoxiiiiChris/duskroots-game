class_name LiquidSounds
extends Node
## Liquid sounds of the world (A8, user 2026-09-30: lava and water in one
## system): positional loops at the nearest liquid around the local player,
## read from the terrain data the resident chunks already hold. Stream beds
## (`stream` cells), lake shores (lake water beside dry ground), waterfalls
## (the chunk bodies' "falls" from the mesher) and lava (TerrainAsh.live_lava;
## lava falls count as lava) each sound at their nearest few spots, at least
## SPACING apart; lava throws a bubble burst now and then. It rescans every
## SCAN_SECONDS and the loops' anchors glide to their new spots, so a loop
## never jumps. Presentation only: it reads GeneratedWorld, never changes it.
## Loops stop with the world (AudioDirector.stop_all_loops) and when this
## node leaves the tree. At home they sound muffled like the other outdoor
## ambience (AmbienceDirector.INDOOR_OUTSIDE_WEIGHT, user 2026-09-30): a
## change restarts them at the other level.

const SCAN_SECONDS := 0.5
## Cells (2 m) scanned around the player, as a radius.
const SCAN_CELLS := 12
## Per kind: the loop and how many spots sound at once.
const KINDS := {
	"stream": {"id":&"sfx_wx_stream","budget":2},
	"shore": {"id":&"sfx_wx_lake_shore","budget":1},
	"waterfall": {"id":&"sfx_wx_waterfall","budget":2},
	"lava": {"id":&"sfx_wx_lava_loop","budget":2},
}
## Cell kinds whose water is a lake's (TerracedWorldGenerator.Field.cell).
const LAKE_KINDS := ["water_shallow","water_deep"]
## Two spots of one kind sound at least this far apart (m).
const SPACING := 8.0
## Anchors glide to a new spot at this speed (m/s).
const GLIDE := 6.0
## A lava bubble burst every x..y seconds at a sounding lava spot, scattered
## this far around it (m).
const PLOP_ID := &"sfx_wx_lava_plop"
const PLOP_SECONDS := Vector2(1.5,4.0)
const PLOP_SCATTER := 1.5
const LOOP_PREFIX := "liquid_"
const SIDES: Array[Vector2i] = [Vector2i(0,-1),Vector2i(1,0),Vector2i(0,1),Vector2i(-1,0)]

var app: Node
var world: GeneratedWorld
## "kind/slot" -> anchor Node3D, its target spot and whether it sounds.
var _anchors := {}
var _targets := {}
var _sounding := {}
var _scan := 0.0
var _indoors := false
var _plop := 0.0
var _random := RandomNumberGenerator.new()

func configure(owner_app: Node, generated: GeneratedWorld) -> void:
	app = owner_app
	world = generated
	name = "LiquidSounds"

func _process(delta: float) -> void:
	var audio: AudioDirector = app.audio
	# Nothing sounds over the loading screen (the world start stops all loops).
	if audio==null or not app.world_ready or app.player==null or not is_instance_valid(app.player): return
	var indoors: bool = app.base!=null and app.base.at_home
	if indoors!=_indoors:
		_indoors = indoors
		for key: String in _sounding: audio.stop_loop(StringName(LOOP_PREFIX+key))
		_sounding.clear()
		_scan = 0.0
	_scan -= delta
	if _scan<=0.0:
		_scan = SCAN_SECONDS
		_rescan(audio,app.player.global_position)
	for key: String in _anchors:
		var anchor: Node3D = _anchors[key]
		anchor.global_position = anchor.global_position.move_toward(_targets[key],GLIDE*delta)
	_plops(audio,delta)

func _exit_tree() -> void:
	var audio := AudioDirector.of(self)
	if audio==null: return
	for key: String in _sounding: audio.stop_loop(StringName(LOOP_PREFIX+key))

func _rescan(audio: AudioDirector, at: Vector3) -> void:
	var spots := _spots(at)
	for kind: String in KINDS:
		var chosen := _nearest(spots[kind],at,int(KINDS[kind].budget))
		for slot in range(int(KINDS[kind].budget)):
			var key := "%s/%d" % [kind,slot]
			var loop_key := StringName(LOOP_PREFIX+key)
			if slot<chosen.size():
				if not _anchors.has(key):
					var anchor := Node3D.new()
					add_child(anchor)
					_anchors[key] = anchor
				_targets[key] = chosen[slot]
				# A silent anchor moves straight to its spot; a sounding one glides.
				if not audio.is_looping(loop_key):
					(_anchors[key] as Node3D).global_position = chosen[slot]
					audio.start_loop(loop_key,KINDS[kind].id,_anchors[key],linear_to_db(AmbienceDirector.INDOOR_OUTSIDE_WEIGHT) if _indoors else 0.0)
				_sounding[key] = true
			elif _sounding.has(key):
				audio.stop_loop(loop_key)
				_sounding.erase(key)

## Liquid spots around `at` per kind (resident chunks only). Each chunk's
## cells carry the ring around it, so a shore test stays inside one chunk's
## data; only liquid cells become spots.
func _spots(at: Vector3) -> Dictionary:
	var spots := {}
	for kind: String in KINDS: spots[kind] = []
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
			(spots[kind] as Array).append(Vector3((c.x+0.5)*metres,float(cell.get("level",0))*TerrainPresenter.STEP_METRES,(c.y+0.5)*metres))
		for fall: Dictionary in body.get_meta("falls",[]):
			(spots.lava if bool(fall.get("lava",false)) else spots.waterfall).append(body.to_global(fall.at))
	return spots

## Whether a lake cell borders dry ground.
static func _shore(cells: Dictionary, at: Vector2i) -> bool:
	for side: Vector2i in SIDES:
		var other: Dictionary = cells.get(at+side,{})
		if not other.is_empty() and str(other.get("kind",""))=="ground": return true
	return false

## Up to `budget` spots nearest to `at`, at least SPACING apart.
static func _nearest(spots: Array, at: Vector3, budget: int) -> Array:
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(at)<b.distance_squared_to(at))
	var chosen := []
	for spot: Vector3 in spots:
		if chosen.size()>=budget: break
		if chosen.all(func(other: Vector3) -> bool: return other.distance_to(spot)>=SPACING): chosen.append(spot)
	return chosen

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
func _plops(audio: AudioDirector, delta: float) -> void:
	_plop -= delta
	if _plop>0.0: return
	_plop = _random.randf_range(PLOP_SECONDS.x,PLOP_SECONDS.y)
	var lava := []
	for key: String in _sounding:
		if key.begins_with("lava/"): lava.append(_targets[key])
	if lava.is_empty(): return
	var spot: Vector3 = lava[_random.randi_range(0,lava.size()-1)]
	audio.play(PLOP_ID,spot+Vector3(_random.randf_range(-PLOP_SCATTER,PLOP_SCATTER),0.0,_random.randf_range(-PLOP_SCATTER,PLOP_SCATTER)))
