extends SceneTree
## Bodies, view and light in a tunnel (A4.8 tunnels, package 2; world.md
## §3.2 row "Tunnels"), headless on the generator, the terrain edit
## authority, the mesher's collision and a bare GeneratedWorld (never in the
## tree). A mesa is raised on flat ground and a corridor dug into its face:
##   * the ground under a body is the corridor's floor in it and the mesa's
##     top on the land above it (TerrainHollows.ground_below, WorldGround,
##     HousingRooms.floor_at), and what lies on the land above is not where
##     a body in the corridor stands (gait, water, lava, cover, step sound);
##   * on the mesher's collision a mob's footing probe and the ground ray
##     from a body's head height meet the corridor's floor, the ray from
##     the sky the mesa's top;
##   * a death echo dropped in the corridor lies on its floor;
##   * a blow in the corridor leaves the land above it as it was;
##   * the way to the open air grows along the corridor, a closed chamber
##     has none, and the dark follows it (TunnelDepth);
##   * the tunnel view opens round a figure in the corridor (a window along
##     the view line), stays shut on the land above and in a cave, and
##     closes again outside.

const SEED := "1"
const ACTOR := "digger"
## The mesa: MESA x MESA_ROWS columns, raised twice by RAISE steps.
const MESA := 24
const MESA_ROWS := 12
const RAISE := 16
const MARGIN := 4
const SEARCH := 16
## The corners tried in each chunk (columns).
const CORNERS := [4,12,20]
## The corridor: two columns wide (rows ROW, ROW + 1), LENGTH columns into
## the west face; the closed chamber's corner inside the mesa and its side.
const ROW := 6
const LENGTH := 20
const CHAMBER := Vector2i(4,1)
const CHAMBER_SIDE := 3
const EDIT_MARGIN := ChunkRuntimeCoordinator.EDIT_MARGIN
const STEP := TerrainEdits.STEP_METRES
const COLUMN := TerrainEdits.COLUMN_METRES
const HEIGHT := TerrainHollows.HEIGHT
const NEAR := 0.01
const TICK := 100
## Frames the view is followed until it stands open or shut.
const FRAMES := 60
const DELTA := 1.0/60.0
## Physics frames until a new body collides.
const PHYSICS_FRAMES := 3

var checks := 0
var failures := 0
var generator: TerracedWorldGenerator
var natural: TerrainNaturalField
var _clock := 0
var _ids := 0
## Where the digger stands (intents reach 10 m from there).
var _stand := Vector3.ZERO

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	generator = TerracedWorldGenerator.create(WorldSeed.create(SEED),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	natural = TerrainNaturalField.create(generator)
	_statics()
	var origin := _site()
	check(origin!=Vector2i.MAX,"Seed %s: flat dry ground for the mesa" % SEED)
	if origin!=Vector2i.MAX: await _tunnel(origin)
	print("TUNNEL BODY TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _statics() -> void:
	var two := PackedInt32Array([0,10,12,22])
	check(TerrainHollows.ground_below(two,40,0)==0 and TerrainHollows.ground_below(two,40,9)==0,"A body in the lower hollow stands over its floor")
	check(TerrainHollows.ground_below(two,40,12)==12 and TerrainHollows.ground_below(two,40,21)==12,"A body in the upper hollow stands over its floor")
	check(TerrainHollows.ground_below(two,40,40)==40 and TerrainHollows.ground_below(two,40,22)==40,"A body above the hollows stands over the land's top")
	check(is_zero_approx(TunnelDepth.darkness(TunnelDepth.DAY_METRES)) and is_equal_approx(TunnelDepth.darkness(TunnelDepth.DARK_METRES),1.0),"Daylight to DAY_METRES, the cave's dark from DARK_METRES")

func _site() -> Vector2i:
	for ring in range(SEARCH+1):
		for cy in range(-ring,ring+1):
			for cx in range(-ring,ring+1):
				if maxi(absi(cx),absi(cy))!=ring: continue
				for at: int in CORNERS:
					var corner := Vector2i(cx,cy)*TerrainEdits.CHUNK_COLUMNS+Vector2i(at,at)
					if _flat(corner): return corner
	return Vector2i.MAX

func _flat(corner: Vector2i) -> bool:
	var level := natural.column(corner).x
	for dy in range(-MARGIN,MESA_ROWS+MARGIN):
		for dx in range(-MARGIN,MESA+MARGIN):
			var value := natural.column(corner+Vector2i(dx,dy))
			if value.x!=level or value.y!=TerrainEdits.NO_WATER: return false
	return true

func _tick() -> int:
	_clock += TICK
	return _clock

func _submit(authority: TerrainEditAuthority, op: String, targets: Array, extra: Dictionary = {}) -> Dictionary:
	_ids += 1
	_stand = _feet(Vector2i(int(targets[targets.size()/2][0]),int(targets[targets.size()/2][1])),0)
	var intent := {"intent_id":"t%d" % _ids,"actor":ACTOR,"op":op,"center":[targets[0][0],targets[0][1]],"size":1,"style":"hard",
		"base_revision":authority.revision(),"targets":targets}
	intent.merge(extra)
	return authority.submit(intent)

static func _feet(column: Vector2i, step: int) -> Vector3:
	return Vector3((column.x+0.5)*COLUMN,float(step)*STEP,(column.y+0.5)*COLUMN)

func _tunnel(origin: Vector2i) -> void:
	var world := GeneratedWorld.new()
	var authority := TerrainEditAuthority.create(world.edits,natural)
	authority.actor_position = func(_actor: String) -> Variant: return _stand
	_stand = _feet(origin+Vector2i(MESA/2,MESA_ROWS/2),0)
	authority.gate.clock = _tick
	world.authority = authority
	world.ground = WorldGround.create(world)
	world.builds = StructureAuthority.create(world.structures,authority)
	var base := natural.column(origin).x
	var top := base+RAISE*2
	for pass_index in range(2):
		_ids += 1
		authority.submit({"intent_id":"m%d" % _ids,"actor":ACTOR,"op":"raise","center":[origin.x,origin.y],"size":1,"style":"hard",
			"base_revision":authority.revision(),"shape":"rect","to":[origin.x+MESA-1,origin.y+MESA_ROWS-1],"steps":RAISE})
	var targets := []
	for dx in range(LENGTH):
		for dz in [ROW,ROW+1]: targets.append([origin.x+dx,origin.y+dz,base])
	check(authority.height(origin)==top and _submit(authority,TerrainHollowOps.OP,targets).ok,"The mesa stands and the corridor is dug")
	var inside := origin+Vector2i(LENGTH/2,ROW)
	var in_tunnel := _feet(inside,base)
	var on_top := _feet(inside,top)
	var before := _feet(origin+Vector2i(-2,ROW),base)
	# Ground queries.
	check(world.ground.roofed(in_tunnel) and world.ground.hollow_at(in_tunnel)==PackedInt32Array([base,base+HEIGHT]),"A body in the corridor stands in its hollow")
	check(world.ground.roofed(in_tunnel+Vector3.UP*1.0) and world.ground.roofed(in_tunnel+Vector3.DOWN*0.1),"So does one jumping in it or settled a little into its floor")
	check(not world.ground.roofed(on_top) and not world.ground.roofed(before),"A body on the mesa or before the mouth stands in none")
	var held := authority.hollows.spans(inside)
	check(TerrainHollows.ground_below(held,top,base)==base and TerrainHollows.ground_below(held,top,top)==top,"The ground under a body: the corridor's floor in it, the mesa's top above it")
	check(HousingRooms.floor_at(world.builds,in_tunnel)==base and HousingRooms.floor_at(world.builds,on_top)==top,"The floor a figure stands on, in the corridor and above it")
	check(WorldGait.at(world,in_tunnel)=="" and is_nan(WorldGait.water_level(world,in_tunnel)) and is_nan(WorldGait.lava_level(world,in_tunnel)) and not world.ground.lava_at(in_tunnel),
		"The corridor's floor is plain dry ground")
	check(GroundSurface.at(world,in_tunnel) in GroundSurface.MATERIAL_SURFACE.values(),"A step in the corridor sounds like the material its floor is cut into")
	# A death echo lies on the corridor's floor.
	var echo := world.builds.supply.drop_echo(ACTOR,in_tunnel,{"earth":1})
	check(int(echo.get("level",-1))==base,"A death echo dropped in the corridor lies on its floor")
	check(int(world.builds.supply.drop_echo(ACTOR,on_top,{"earth":1}).get("level",-1))==top,"One dropped on the mesa lies on its top")
	await _collision(authority,in_tunnel,base,top)
	_light(authority,origin,base,top)
	await _view(authority,inside,in_tunnel,on_top,base)
	world.builds.plate_ops.auth = null
	world.builds.supply.auth = null
	world.free()

## The mesher's collision as a body in the tree: footing and rays.
func _collision(authority: TerrainEditAuthority, in_tunnel: Vector3, base: int, top: int) -> void:
	var chunk := TerrainEdits.chunk_of(TerrainEdits.column_at(in_tunnel.x,in_tunnel.z))
	var water := {"columns":{},"dry":{},"meets":{}}
	water[TerrainContourMesher.HOLLOWS] = authority.hollows.window(chunk,EDIT_MARGIN)
	var ring := generator.cells_around(ChunkCoord.create(chunk.x,chunk.y),3)
	var mesh := TerrainContourMesher.mesh(ring,chunk.x*8,chunk.y*8,generator.edge_seed(),authority.edits.window(chunk,EDIT_MARGIN),[],water)
	var body := StaticBody3D.new()
	body.collision_layer = PhysicsLayers.GROUND
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces((mesh.floor as PackedVector3Array)+(mesh.steps as PackedVector3Array)+(mesh.walls as PackedVector3Array))
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	root.add_child(body)
	for i in range(PHYSICS_FRAMES): await physics_frame
	var state := root.get_world_3d().direct_space_state
	var floor_y := float(base)*STEP
	var top_y := float(top)*STEP
	var footing := MobFooting.probe(state,in_tunnel.x,in_tunnel.z,floor_y)
	check(footing.has("position") and absf((footing.position as Vector3).y-floor_y)<NEAR,"A mob in the corridor stands on its floor")
	var above := MobFooting.probe(state,in_tunnel.x,in_tunnel.z,top_y)
	check(above.has("position") and absf((above.position as Vector3).y-top_y)<NEAR,"A mob on the mesa above it stands on the top")
	var head := state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(in_tunnel.x,floor_y+MobFooting.HEADROOM,in_tunnel.z),Vector3(in_tunnel.x,MobFooting.RAY_FLOOR,in_tunnel.z),PhysicsLayers.GROUND))
	check(not head.is_empty() and absf((head.position as Vector3).y-floor_y)<NEAR,"The ground ray from a body's head height meets the corridor's floor")
	var sky := state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(in_tunnel.x,GeneratedWorld.RAY_TOP,in_tunnel.z),Vector3(in_tunnel.x,MobFooting.RAY_FLOOR,in_tunnel.z),PhysicsLayers.GROUND))
	check(not sky.is_empty() and absf((sky.position as Vector3).y-top_y)<NEAR,"The ground ray from the sky meets the mesa's top")
	body.queue_free()

func _light(authority: TerrainEditAuthority, origin: Vector2i, base: int, top: int) -> void:
	var span := PackedInt32Array([base,base+HEIGHT])
	var mouth := TunnelDepth.to_open_air(authority,origin+Vector2i(0,ROW),span)
	var deep := TunnelDepth.to_open_air(authority,origin+Vector2i(LENGTH-1,ROW),span)
	check(is_equal_approx(mouth,COLUMN),"The mouth's first column lies one column from the open air")
	check(is_equal_approx(deep,minf(float(LENGTH)*COLUMN,TunnelDepth.DARK_METRES)),"The corridor's end lies its whole length from it (at most the dark's reach)")
	check(is_zero_approx(TunnelDepth.darkness(mouth)) and is_equal_approx(TunnelDepth.darkness(deep),1.0),"Daylight at the mouth, the cave's dark at the end")
	var targets := []
	for dz in range(CHAMBER_SIDE):
		for dx in range(CHAMBER_SIDE): targets.append([origin.x+CHAMBER.x+dx,origin.y+CHAMBER.y+dz,base])
	check(_submit(authority,TerrainHollowOps.OP,targets).ok,"A closed chamber is dug")
	check(is_equal_approx(TunnelDepth.to_open_air(authority,origin+CHAMBER,span),TunnelDepth.DARK_METRES),"A closed chamber has no way to the open air")
	# A shaft broken through onto the corridor's end is open air.
	var shaft := origin+Vector2i(LENGTH-1,ROW)
	check(_submit(authority,"set",[[shaft.x,shaft.y,base+HEIGHT+1]],{"fit":"cut"}).ok and authority.height(shaft)==base,"A shaft breaks through onto the corridor's end")
	check(is_equal_approx(TunnelDepth.to_open_air(authority,shaft+Vector2i(-2,0),span),COLUMN*2.0),"The shaft is open air for the corridor beside it")
	check(authority.height(origin+Vector2i(LENGTH/2,ROW))==top,"The land over the corridor is as it was")

func _view(authority: TerrainEditAuthority, inside: Vector2i, in_tunnel: Vector3, on_top: Vector3, base: int) -> void:
	var cutaway := DepthCutaway.new()
	cutaway.authority = authority
	for i in range(FRAMES): cutaway.follow(inside,base,false,in_tunnel,DELTA)
	var band: Vector4 = cutaway.view.get("band",Vector4.ZERO)
	check(band.w<0.0 and is_equal_approx(band.z,DepthCutaway.TUNNEL_METRES) and is_equal_approx(float(cutaway.view.floor),float(base)*STEP),"The tunnel view stands open round a figure in the corridor")
	var cut := float(base)*STEP+DepthCutaway.CAVE_CUT_METRES
	check(cutaway.hides(in_tunnel+Vector3.UP*(DepthCutaway.CAVE_CUT_METRES+0.5)),"The roof over the figure is hidden")
	check(not cutaway.hides(in_tunnel+Vector3.UP*1.0),"What stands under the cut stays")
	var away := Vector3(DepthCutaway.TOWARD.x,0.0,DepthCutaway.TOWARD.y).normalized()
	var rise := 4.0
	var along := in_tunnel+away*(rise/DepthCutaway.VIEW_RISE)+Vector3.UP*(DepthCutaway.CAVE_CUT_METRES+rise)
	check(cutaway.hides(along),"Ground on the view line to the figure is hidden however high it stands")
	check(not cutaway.hides(in_tunnel+Vector3(DepthCutaway.TUNNEL_METRES+1.0,cut,0.0)+Vector3.UP*0.1) and not cutaway.hides(in_tunnel-away*(rise/DepthCutaway.VIEW_RISE)+Vector3.UP*(DepthCutaway.CAVE_CUT_METRES+rise)),
		"The land beside the window and behind the figure stays")
	check(cutaway.tunnel_dark>0.0,"Deep in the corridor the dark closes in")
	for i in range(FRAMES): cutaway.follow(inside,base+RAISE*2,false,on_top,DELTA)
	check(cutaway.view.is_empty() and is_zero_approx(cutaway.tunnel_dark),"On the land above the corridor the view is shut and the day back")
	var cave := DepthCutaway.new()
	cave.authority = authority
	cave.cave = true
	for i in range(FRAMES): cave.follow(inside,base,false,in_tunnel,DELTA)
	check(cave.view.has("cut") and is_equal_approx(float(cave.view.cut),cut) and is_zero_approx(cave.tunnel_dark),"A cave keeps its own view in a tunnel")
	cutaway.forget()
	await process_frame
