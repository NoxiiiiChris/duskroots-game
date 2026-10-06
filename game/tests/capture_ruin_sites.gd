extends SceneTree
## Ruin review captures (world props batch 1, a review tool, not a test):
## the real app at fixed times of day.
##   world (default): per seed, the ruin sites and scattered groups round the
##     spawn as RuinSites places them (counts, biomes, layouts), then the
##     nearest site of each layout and the nearest groups in the game.
##   --stage=<biome>: the world starts in the biome; each site layout is
##     composed in turn on the nearest level spot (site turn 0), with the
##     player in front of it and, for the gate, under its lintel; prints the
##     gate's collision probe (its passage must be free, its legs solid). A
##     biome the world does not generate yet (magic) is shown on the spawn's
##     ground, like capture_cover_props.gd.
## Usage: Godot --path game --script res://tests/capture_ruin_sites.gd -- [seed,seed,...] [--stage=<biome>] [--stats]
## Writes artifacts/ruin-sites/<seed or biome>_<name>_<time>.png (1280x800).

const CoverSpot := preload("res://tests/cover_spot.gd")
const DEFAULT_SEEDS := ["1"]
## Survey reach round the spawn: landmark regions and chunk rings.
const REGIONS := 5
const CHUNK_RINGS := 20
const GROUP_SHOTS := 3
const READY_FRAMES := 1200
const SETTLE_FRAMES := 90
## Camera sizes: the game's default zoom, and a site filling the frame.
const WORLD_ZOOM := 21.0
const STAGE_ZOOM := 18.0
## Shots: [name, minute of the day].
const TIMES := [["day",600],["evening",1020],["night",1320]]
## The player stands this far in front of (toward the camera from) a centre.
const STAND_OFF := 4.0
## Stage spot search round the spawn (m) and its step.
const SPOT_REACH := 200
const SPOT_STEP := 4.0
const SPOT_FROM := 14.0
## The stage's ground is one level within the first of these radii (m) that
## finds a spot (the last: the plaza just fits).
const SPOT_RADII := [5.0,RuinSites.PLAZA_RADIUS]
## Collision probe: height (m), reach along the screen depth (m), the prop
## layer.
const PROBE_HEIGHT := 1.0
const PROBE_REACH := 2.5
const PROP_LAYER := 2
## The gate site and its gate piece by name; the player stands behind the
## gate this far beyond it (m).
const GATE := "gate"
const BEHIND := 1.4

var app: Node
var world: GeneratedWorld
var directory := ""

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var seeds: Array = DEFAULT_SEEDS
	var stage := ""
	var stats := false
	for argument: String in OS.get_cmdline_user_args():
		if argument=="--stats": stats = true
		elif argument.begins_with("--stage="): stage = argument.trim_prefix("--stage=")
		elif not argument.begins_with("--"): seeds = argument.split(",")
	root.size = Vector2i(1280,800)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	directory = ProjectSettings.globalize_path("res://../artifacts/ruin-sites")
	DirAccess.make_dir_recursive_absolute(directory)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	if not stage.is_empty():
		await _stage(stage)
		quit(0)
		return
	for seed_text: String in seeds:
		app.developer_seed = seed_text
		app.open_world(null)
		for i in range(READY_FRAMES):
			await process_frame
			if app.world_ready: break
		app.begin()
		_freeze()
		print("seed %s: world ready after %.0f ms" % [seed_text,world.ready_msec])
		var spots := _survey(seed_text)
		if stats: continue
		for name: String in spots:
			await CoverSpot.go(self,app,_stand(spots[name]))
			print("  %s: standing ruin pieces %s" % [name,_standing(spots[name])])
			await _shots("%s_%s" % [seed_text,name],WORLD_ZOOM)
			print("  %s: hum loop %s" % [name,"on" if app.audio.is_looping(StringName(RuinSounds.LOOP_PREFIX+SpotLoops.slot_key(RuinSounds.HUM,0))) else "off"])
	quit(0)

func _freeze() -> void:
	world = app.world_root
	app.session.time_frozen = true
	app.player.controls_enabled = false
	for layer: Node in root.find_children("*","CanvasLayer",true,false): (layer as CanvasLayer).visible = false

## The sites and groups round the spawn; where the nearest of each stands.
func _survey(seed_text: String) -> Dictionary:
	var generator := world.runtime.generator
	var seed: WorldSeed = world.runtime.seed
	var field := TerracedWorldGenerator.Field.new(generator)
	var spawn := Vector2(WorldRoot.SPAWN.x,WorldRoot.SPAWN.z)
	var span := TerrainLandmarks.REGION_CELLS*generator.cell_metres()
	var home := Vector2i((spawn/span).floor())
	var best := {}
	var centres := 0
	var built := 0
	var slowest := 0.0
	for dy in range(-REGIONS,REGIONS+1):
		for dx in range(-REGIONS,REGIONS+1):
			var centre: Variant = TerrainLandmarks.ruin_centre(generator,home+Vector2i(dx,dy))
			if centre==null: continue
			centres += 1
			var started := Time.get_ticks_usec()
			var site := RuinSites.site_at(seed,field,world.props,centre)
			slowest = maxf(slowest,(Time.get_ticks_usec()-started)/1000.0)
			if site.is_empty(): continue
			built += 1
			var name: String = RuinSites.SITES[site.layout].name
			var at: Vector2 = site.at
			print("  site %s (%s, turn %d) at %s, shifted %.0f m, %.0f m from the spawn" % [name,site.biome,site.turn,at,at.distance_to(centre),spawn.distance_to(at)])
			if not best.has(name) or spawn.distance_to(at)<spawn.distance_to(best[name]): best[name] = at
	print("seed %s: %d ruin centres in %d regions, %d sites stand (slowest search %.1f ms)" % [seed_text,centres,(2*REGIONS+1)*(2*REGIONS+1),built,slowest])
	var groups: Array[Vector2] = []
	var home_chunk := ChunkRuntimeCoordinator.coord_for_position(WorldRoot.SPAWN)
	for dy in range(-CHUNK_RINGS,CHUNK_RINGS+1):
		for dx in range(-CHUNK_RINGS,CHUNK_RINGS+1):
			var coord := ChunkCoord.create(home_chunk.x+dx,home_chunk.y+dy)
			if coord==null or not RuinSites.sites_near(seed,field,world.props,coord).is_empty(): continue
			var pieces := RuinSites.pieces(seed,field,world.props,coord)
			if pieces.is_empty(): continue
			groups.append(Vector2(pieces[0].x,pieces[0].z))
			print("  group (%s) at %s" % [pieces[0].biome,groups.back()])
	var side := (2*CHUNK_RINGS+1)*RuinSites.CHUNK
	print("seed %s: %d groups on %.0f x %.0f m (one per %.0f m square)" % [seed_text,groups.size(),side,side,side/sqrt(maxf(1.0,groups.size()))])
	groups.sort_custom(func(a: Vector2, b: Vector2) -> bool: return spawn.distance_to(a)<spawn.distance_to(b))
	for index in range(mini(GROUP_SHOTS,groups.size())): best["group%d" % index] = groups[index]
	return best

## Each layout on the nearest level spot of the biome.
func _stage(biome: String) -> void:
	if not await CoverSpot.start_in(self,app,biome):
		push_error("The world did not get ready")
		return
	_freeze()
	print("%s: world ready after %.0f ms" % [biome,world.ready_msec])
	var field := TerracedWorldGenerator.Field.new(world.runtime.generator)
	var ground := biome if biome in TerracedWorldGenerator.BIOMES else field.climate(floori(app.player.position.x/field.metres),floori(app.player.position.z/field.metres))
	var centre: Variant = _level_spot(field,ground)
	if centre==null:
		push_error("No level %s spot" % ground)
		return
	await CoverSpot.go(self,app,_stand(centre))
	if ground!=biome:
		print("No %s ground generated: review stage on %s" % [biome,ground])
		CoverSpot.show_as(root,world.cover.cover_set(app.player.position),GroundCover.cover_id(biome))
	for index in range(RuinSites.SITES.size()):
		var pieces: Array[Dictionary] = []
		RuinSites.compose(pieces,world.runtime.seed,field,world.props,RuinSites.SITES[index].pieces,centre,0,biome,"stage",Rect2(centre,Vector2.ZERO).grow(SPOT_REACH))
		var nodes := await _build(pieces,centre)
		var name := "%s_%s" % [biome,RuinSites.SITES[index].name]
		print("%s: %d of %d pieces stand" % [name,nodes.size(),pieces.size()])
		await _shots(name,STAGE_ZOOM)
		if RuinSites.SITES[index].name==GATE:
			_probe(centre,pieces)
			# Under the lintel, then behind the gate (seen through it).
			for shot: Array in [["under",_gate()],["behind",_gate()+Vector2(0.0,-BEHIND)]]:
				_put(centre+_flat(shot[1]))
				await _shot("%s_%s" % [name,shot[0]],TIMES[0][1],STAGE_ZOOM)
			_put(centre+_flat(Vector2(0.0,STAND_OFF)))
		for node: Node3D in nodes:
			node.get_parent().remove_child(node)
			node.free()

## Builds the pieces on their chunks' ground (as WorldPropField does), hides
## the scatter RuinSites keeps clear of them and rebuilds the cover.
func _build(pieces: Array[Dictionary], centre: Vector2) -> Array[Node3D]:
	var nodes: Array[Node3D] = []
	var bodies := {}
	for piece: Dictionary in pieces:
		var hit := world.terrain_ray(piece.x,piece.z)
		if hit.is_empty() or not world.is_open_ground(piece.x,piece.z): continue
		var node := WorldPropScatter.build(piece,hit.position.y)
		(hit.collider as Node).add_child(node)
		nodes.append(node)
		bodies[hit.collider] = true
	var sites: Array[Vector2] = [centre]
	for body: Node in world.terrain.values():
		for child: Node in body.get_children():
			if not child.has_meta("prop_id") or child in nodes: continue
			var at := (child as Node3D).global_position
			if RuinSites.keeps_clear(sites,pieces,at.x,at.z,str(world.props.by_id(str(child.get_meta("prop_id"))).get("category",""))=="tree"):
				(child as Node3D).visible = false
				if child is CollisionObject3D: (child as CollisionObject3D).collision_layer = 0
				bodies[body] = true
	for body: StaticBody3D in bodies:
		var coord := ChunkStreamingPlan._coord_from_key(str(body.get_meta("chunk_key")),ChunkRuntimeCoordinator.WORLD)
		world.cover.queue(body,coord)
		world.cover.queue_neighbours(coord)
	while not world.jobs_idle(): await process_frame
	return nodes

## Nearest spot of the biome where a whole gate site stands (level, paved).
func _level_spot(field: TerracedWorldGenerator.Field, biome: String) -> Variant:
	var from := Vector2(app.player.position.x,app.player.position.z)
	for level: float in SPOT_RADII:
		var radius := SPOT_FROM
		while radius<SPOT_REACH:
			for i in range(int(TAU*radius/SPOT_STEP)):
				var at := from+Vector2.from_angle(i*SPOT_STEP/radius)*radius
				if field.climate(floori(at.x/field.metres),floori(at.y/field.metres))==biome and RuinSites.level(field,at,level): return at
			radius += SPOT_STEP
	return null

## The gate's passage is free and its first leg solid (rays along the screen
## depth at PROBE_HEIGHT; the leg stands where the gate's first collider does).
func _probe(centre: Vector2, pieces: Array[Dictionary]) -> void:
	var space := world.get_world_3d().direct_space_state
	var result := {}
	var gates := pieces.filter(func(piece: Dictionary) -> bool: return str(piece.prop.id).begins_with("ruin_"+GATE))
	if gates.is_empty():
		push_error("No gate piece to probe")
		return
	for probe: Array in [["passage",0.0],["leg",gates[0].prop.colliders[0].offset.x]]:
		var from := centre+_flat(_gate()+Vector2(float(probe[1]),PROBE_REACH))
		var to := centre+_flat(_gate()+Vector2(float(probe[1]),-PROBE_REACH))
		var height: float = app.player.position.y+PROBE_HEIGHT
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(from.x,height,from.y),Vector3(to.x,height,to.y),PROP_LAYER))
		result[probe[0]] = "blocked" if not hit.is_empty() else "free"
	print("gate collision probe: ",result," (expected passage free, leg blocked)")

func _shots(name: String, zoom: float) -> void:
	for time: Array in TIMES: await _shot(name+"_"+str(time[0]),time[1],zoom)

func _shot(name: String, minute: int, zoom: float) -> void:
	app.session.world.state.minute = minute
	app.zoom_target = zoom
	app.camera.size = zoom
	for i in range(SETTLE_FRAMES): await process_frame
	await RenderingServer.frame_post_draw
	var path := "%s/%s.png" % [directory,name]
	root.get_texture().get_image().save_png(path)
	print("Captured ",path)

## The gate's offset in its site (screen frame, m).
func _gate() -> Vector2:
	var site: Dictionary = RuinSites.SITES.filter(func(entry: Dictionary) -> bool: return entry.name==GATE)[0]
	var piece: Array = site.pieces.filter(func(entry: Array) -> bool: return entry[0]==GATE)[0]
	return Vector2(float(piece[1]),float(piece[2]))

## Ruin pieces standing within a site's reach of `centre`.
func _standing(centre: Vector2) -> Array:
	var result := []
	for body: Node in world.terrain.values():
		for child: Node in body.get_children():
			var id := str(child.get_meta("prop_id",""))
			var at := (child as Node3D).global_position if child is Node3D else Vector3.INF
			if id.begins_with("ruin_") and Vector2(at.x,at.z).distance_to(centre)<RuinSites.REACH: result.append(id)
	return result

func _put(at: Vector2) -> void:
	var hit := world.terrain_ray(at.x,at.y)
	app.player.position = Vector3(at.x,hit.position.y if not hit.is_empty() else app.player.position.y,at.y)
	app.player.velocity = Vector3.ZERO

## A screen-frame offset (x right, z toward the camera) on the ground.
func _flat(screen: Vector2) -> Vector2:
	var offset := CardinalFacing.screen_to_world(screen)
	return Vector2(offset.x,offset.z)

func _stand(centre: Vector2) -> Vector3:
	var at := centre+_flat(Vector2(0.0,STAND_OFF))
	var cell := Vector2i((at/world.runtime.generator.cell_metres()).floor())
	return Vector3(at.x,float(world.runtime.generator.cell(cell.x,cell.y).level)*TerracedWorldGenerator.STEP_METRES,at.y)
