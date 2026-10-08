extends SceneTree
## Depth form review (A4.8 review tool, not a test): per seed, the depth form
## sites (TerrainDepths) in the regions around the spawn (counts per kind and
## style), then the real game at noon in front of the nearest form of each
## kind and style (gorge, desert canyon, sunken lane, swamp channel, crater
## with and without a lake, sinkhole, mountain lake with and without an
## outflow; round forms framed from their near half) and at the nearest deep
## natural lake (its stepped bed), plus a shot on the floor of the nearest
## mountain gorge, and beside the nearest pond of the desert (an oasis) and
## of the snow (frozen). A player sent back to the spawn (a fall, a burn)
## goes again; health is refilled before each shot.
## --looks=<file.json> ({"name": {uniform: value, ...}, ...}; a list of 2 to
## 4 numbers is a vector or a colour) shoots every spot once as shipped and
## once per look of the lake water (terrain_water.gdshader uniforms).
## --view-pairs shoots every spot once more with the depth view off
## (DepthCutaway, user 2026-10-08: before and after).
## Usage: Godot --path game --script res://tests/capture_depths.gd -- [seed,seed,...] [--stats] [--only=name,name] [--looks=file.json] [--view-pairs]
## Writes artifacts/depths/seed_<seed>_<form>[_<look>|_view_off].png (1280x800).

const CaptureStart := preload("res://tests/capture_start.gd")

const CoverSpot := preload("res://tests/cover_spot.gd")
const DEFAULT_SEEDS := ["1","2","3"]
const REGIONS := 3
const SETTLE_FRAMES := 360
const NOON := 720
## Camera size per shot kind (m) and how far beyond a round form's rim the
## player stands, toward the camera (m).
const ZOOMS := {"gorge":30.0,"round":26.0,"lake_bed":24.0,"floor":16.0,"pond":12.0}
const STAND_OFF := 4.0
## Craters are framed from this share of their radius toward the camera,
## sinkholes and mountain lakes from this far (m) beyond their rim.
const ROUND_STAND := 0.6
const RIM_STAND := 3.0
## Tries to reach a spot, and how near (m) the player must still be after
## settling.
const ARRIVE_TRIES := 3
const ARRIVED_METRES := 2.0
## Deep natural lakes: searched within this many cells of the spawn, at
## least this many steps deep.
const LAKE_SEARCH := 200
const LAKE_DEEP_STEPS := 6
## Climates whose nearest pond is shot (CoverSpot.find_pond).
const POND_BIOMES := ["desert","snow"]
## Frames a look gets before its shot.
const LOOK_FRAMES := 8

## The lake water uniforms the last look set.
var _look: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var seeds: Array = DEFAULT_SEEDS
	var stats := false
	var pairs := false
	var only := PackedStringArray()
	# "" is the water as shipped.
	var looks := {"":{}}
	for argument: String in OS.get_cmdline_user_args():
		if argument=="--stats": stats = true
		elif argument=="--view-pairs": pairs = true
		elif argument.begins_with("--only="): only = argument.trim_prefix("--only=").split(",")
		elif argument.begins_with("--looks="):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(argument.trim_prefix("--looks=")))
			if parsed is Dictionary: looks.merge(parsed)
			else: push_error("No look variants in "+argument)
		elif not argument.begins_with("--"): seeds = argument.split(",")
	var app: Node = null
	var directory := ProjectSettings.globalize_path("res://../artifacts/depths")
	if not stats:
		root.size = Vector2i(1280,800)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
		DirAccess.make_dir_recursive_absolute(directory)
		app = load("res://scenes/main.tscn").instantiate()
		root.add_child(app)
		await process_frame
	for seed_text: String in seeds:
		var generator := TerracedWorldGenerator.create(WorldSeed.create(seed_text),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
		var spots := _survey(seed_text,generator)
		if not only.is_empty():
			for name: String in spots.keys(): if not only.has(name): spots.erase(name)
		if stats: continue
		app.developer_seed = seed_text
		app.open_world(null)
		if not await CaptureStart.wait_ready(self,app):
			print("seed %s: world fell back: %s" % [seed_text,app.world_root.failure])
			quit(1)
			return
		print("seed %s: world ready after %.0f ms" % [seed_text,app.world_root.ready_msec])
		app.begin()
		app.session.time_frozen = true
		app.session.world.state.minute = NOON
		for name: String in spots:
			var spot: Array = spots[name]
			var target: Vector3 = spot[0]
			# A fall or a burn can send the player back to the spawn: go again.
			for attempt in range(ARRIVE_TRIES):
				await CoverSpot.go(self,app,target)
				var vitals: PlayerVitalsState = app.session.world.player_vitals("local")
				vitals.health = vitals.health_max
				app.zoom_target = spot[1]
				app.camera.size = spot[1]
				for i in range(SETTLE_FRAMES): await process_frame
				if Vector2(app.player.position.x-target.x,app.player.position.z-target.z).length()<=ARRIVED_METRES: break
				print("  %s: player left the spot (now %s), again" % [name,app.player.position])
			for look: String in looks:
				_show(looks[look])
				for i in range(LOOK_FRAMES): await process_frame
				await RenderingServer.frame_post_draw
				var path := "%s/seed_%s_%s%s.png" % [directory,seed_text,name.replace(":","_"),"" if look=="" else "_"+look]
				root.get_texture().get_image().save_png(path)
				print("Captured ",path," at ",spot[0]," (player at ",app.player.position,")")
			_show({})
			if pairs:
				RenderingServer.global_shader_parameter_set("cutaway_view_band",Vector4.ZERO)
				for i in range(LOOK_FRAMES): await process_frame
				await RenderingServer.frame_post_draw
				var off := "%s/seed_%s_%s_view_off.png" % [directory,seed_text,name.replace(":","_")]
				root.get_texture().get_image().save_png(off)
				print("Captured ",off," (depth view was ",app.world_root.structure_view.depth_view.view,")")
	quit(0)

## Shows the lake water with `look`'s uniforms (the shared material of
## TerrainPresenter); the uniforms of the look before return to their
## shipped values.
func _show(look: Dictionary) -> void:
	var material := TerrainPresenter.pool_material("water")
	for parameter: String in _look: material.set_shader_parameter(parameter,null)
	_look.clear()
	for parameter: String in look:
		var value: Variant = look[parameter]
		if value is Array:
			match (value as Array).size():
				2: value = Vector2(value[0],value[1])
				3: value = Color(value[0],value[1],value[2])
				4: value = Vector4(value[0],value[1],value[2],value[3])
		material.set_shader_parameter(parameter,value)
		_look.append(parameter)

## Forms around the spawn: name -> [stand point, camera size].
func _survey(seed_text: String, generator: TerracedWorldGenerator) -> Dictionary:
	var depths := generator.depth_sites()
	var field := TerracedWorldGenerator.Field.new(generator)
	var spawn := Vector2(WorldRoot.SPAWN.x,WorldRoot.SPAWN.z)
	var toward3 := CardinalFacing.screen_to_world(Vector2.DOWN)
	var toward := Vector2(toward3.x,toward3.z).normalized()
	var counts := {}
	var best := {}
	var started := Time.get_ticks_usec()
	for ry in range(-REGIONS,REGIONS+1):
		for rx in range(-REGIONS,REGIONS+1):
			var site := depths.site(generator,Vector2i(rx,ry))
			var name := _name(site)
			counts[name] = int(counts.get(name,0))+1
			if int(site.kind)==TerrainDepths.NONE: continue
			var distance := (site.centre as Vector2).distance_to(spawn)
			if best.has(name) and distance>=float(best[name][2]): continue
			if int(site.kind)==TerrainDepths.GORGE:
				var deep := _deepest(field,site)
				var stand: Vector2 = deep[0]
				best[name] = [_at(field,stand+toward*STAND_OFF*2.0),ZOOMS.gorge,distance]
				print("  %s at %s: deepest cut %d steps" % [name,site.centre,int(deep[1])])
				if str(site.style)=="gorge": best["floor"] = [_at(field,stand),ZOOMS.floor,distance]
			else:
				# Craters from inside their bowl; sinkholes and lakes from the rim
				# (the shaft and the water have no floor to stand on).
				var reach := float(site.radius)*ROUND_STAND if int(site.kind)==TerrainDepths.CRATER else float(site.extent)+RIM_STAND
				best[name] = [_at(field,(site.centre as Vector2)+toward*reach),ZOOMS.round,distance]
	var lake: Variant = _deep_lake(field,spawn)
	if lake!=null: best["lake_bed"] = [lake,ZOOMS.lake_bed,Vector2(lake.x,lake.z).distance_to(spawn)]
	for biome: String in POND_BIOMES:
		var pond: Variant = CoverSpot.find_pond(generator,WorldRoot.SPAWN,biome)
		if pond!=null: best["pond_"+biome] = [pond,ZOOMS.pond,Vector2(pond.x,pond.z).distance_to(spawn)]
	print("seed %s: sites %s in %.0f ms" % [seed_text,counts,(Time.get_ticks_usec()-started)/1000.0])
	var result := {}
	for name: String in best:
		result[name] = [best[name][0],best[name][1]]
		print("  %s: stand at %s (%.0f m)" % [name,best[name][0],float(best[name][2])])
	return result

static func _name(site: Dictionary) -> String:
	var kind := int(site.kind)
	var name: String = TerrainDepths.KIND_NAMES[kind]
	match kind:
		TerrainDepths.GORGE: name += "_"+str(site.style)
		TerrainDepths.CRATER: name += "_lake" if int(site.lake)!=TerrainDepths.NO_TABLE else "_dry"
		TerrainDepths.LAKE: name += "_outflow" if site.outflow!=Vector2.ZERO else "_closed"
	return name

## The path point of a gorge with the deepest cut: [point, depth steps].
static func _deepest(field: TerracedWorldGenerator.Field, site: Dictionary) -> Array:
	var points: PackedVector2Array = site.points
	var lengths: PackedFloat32Array = site.lengths
	var floors: PackedInt32Array = site.floors
	var best := [TerrainDepthGorge.along(points,lengths,lengths[-1]*0.5),-1]
	for k in range(floors.size()):
		var point := TerrainDepthGorge.along(points,lengths,minf(float(k)*float(site.sample),lengths[-1]))
		var depth := field.base_level(floori(point.x/field.metres),floori(point.y/field.metres))-floors[k]
		if depth>int(best[1]): best = [point,depth]
	return best

## A stand point at the terrain's level there.
static func _at(field: TerracedWorldGenerator.Field, point: Vector2) -> Vector3:
	var cell := Vector2i(floori(point.x/field.metres),floori(point.y/field.metres))
	return Vector3(point.x,float(maxi(field.level(cell.x,cell.y),field.water_table(cell.x,cell.y)))*TerracedWorldGenerator.STEP_METRES,point.y)

## The dry shore beside the nearest natural lake at least LAKE_DEEP_STEPS
## deep, or null.
static func _deep_lake(field: TerracedWorldGenerator.Field, spawn: Vector2) -> Variant:
	var centre := Vector2i(floori(spawn.x/field.metres),floori(spawn.y/field.metres))
	for ring in range(1,LAKE_SEARCH):
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var at := centre+Vector2i(dx,dy)
				if not field.lake_ground(at.x,at.y) or field.water_table(at.x,at.y)-field.terrain_level(at.x,at.y)<LAKE_DEEP_STEPS: continue
				# Walk toward the camera to the shore.
				var toward3 := CardinalFacing.screen_to_world(Vector2.DOWN)
				var step := Vector2i(roundi(toward3.x),roundi(toward3.z))
				var shore := at
				for i in range(40):
					if not field.is_water(shore.x,shore.y): break
					shore += step
				return _at(field,(Vector2(shore)+Vector2(0.5,0.5))*field.metres)
	return null

