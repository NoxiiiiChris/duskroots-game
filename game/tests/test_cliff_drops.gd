extends SceneTree
## Cliff drops (A4.8, user 2026-10-01 and 2026-10-08), headless:
##   * the mesher: a cliff's wall ends at its top, its rail stands above it
##     on the side the cliff drops toward, and over deep water it is closed;
##   * dug steps are judged alone, the same in all four directions; a dug
##     pit from CLIFF_LEVELS deep is a wall with its rail toward the pit;
##   * deep water's lids stand to the top of the world;
##   * the rail holds a body only from below (CliffRails.hold): a walker
##     drops off a cliff and does not get up a railed step, nor through the
##     corner of two rails;
##   * a mob does not walk off a cliff, a shove knocks it over the edge
##     (ActorContact) and it comes down with its drop;
##   * what a fall costs (FallDamage): nothing below 4 m, evenly more up to
##     the whole health at 12 m, half in snow, nothing in water.

const PlayerScript := preload("res://scripts/gameplay/player.gd")
const SEED := 1
const CHUNKS := 2
## The plateau: its cells and its level (steps).
const PLATEAU := Rect2i(2,2,4,4)
const PLATEAU_LEVEL := 16
## Dug stairs run out from this column in all four directions: the first
## dug column, how many, their half width (columns) and the steps each one
## goes down.
const STAIRS := Vector2i(40,40)
const STAIR_FROM := 2
const STAIR_COUNT := 6
const STAIR_HALF := 1
const STAIR_DOWN := 2
## The dug pit: its middle column, half side (columns) and depth (steps).
const PIT := Vector2i(40,12)
const PIT_HALF := 1
const PIT_STEPS := 8
const REVISION := 1
## A deep water cell for the closed rail, and a wall point west of it.
const DEEP_CELL := Vector2i(13,13)
## The hand-made railed step far from the terrain: its line (x), the high
## floor (m) on its west, half the stage's size.
const STEP_X := 100.0
const STEP_HIGH := 0.75
const STEP_HALF := 10.0
## The corner of two rails far from both: its apex, the low sides of the
## two rails (120 degrees apart: a wedge a body cannot slide out of), how
## far from the apex the walker starts.
const CORNER := Vector3(140.0,0.0,0.0)
const CORNER_SIDES: Array[Vector3] = [Vector3(1.0,0.0,0.0),Vector3(-0.5,0.0,0.8660254)]
const CORNER_START := 3.0
const WALKER_HEIGHT := 1.6
const MOB_RADIUS := 0.3
const MOB_HEIGHT := 0.8
## The physics rate (project.godot physics/common; PhysicsRate).
const FPS := 30
## The steps of a walk (4 s) and how often a walker jumps (every half second).
const FRAMES := 4*FPS
const DELTA := 1.0/FPS
const JUMP_EVERY := FPS/2
const SHOVE := 6.0
const MATCH := 0.01
## A rail's side is the nearest of the four: within 45 degrees of its wall's
## low side (cosine, with a margin).
const NEAREST_SIDE := 0.7
## How far (m) to each side of a rail the ground is read for its low side;
## at most one rail in UNREAD_SHARE may show no fall there (a corner's sliver).
const SIDE_PROBE := 0.08
const UNREAD_SHARE := 10

var checks := 0
var failures := 0
var _drops: Array[float] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	var cells := _cells()
	var edits := _edits()
	var built := {}
	for cy in range(CHUNKS):
		for cx in range(CHUNKS):
			var data := TerrainContourMesher.mesh(cells,cx*8,cy*8,SEED,edits.window(Vector2i(cx,cy),ChunkRuntimeCoordinator.EDIT_MARGIN))
			built[Vector2i(cx,cy)] = data
			root.add_child(_chunk(data,cells,Vector2i(cx,cy)))
	_check_plateau(built[Vector2i(0,0)],cells)
	_check_stairs(built[Vector2i(1,1)])
	_check_pit(built[Vector2i(1,0)])
	_check_deep(cells)
	_check_fall_damage()
	root.add_child(_railed_step())
	root.add_child(_corner())
	await _check_walkers()
	await _check_corner()
	await _check_mob()
	print("CLIFF DROP TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

# --- The stage -------------------------------------------------------------

func _cells() -> Dictionary:
	var cells := {}
	for y in range(CHUNKS*8):
		for x in range(CHUNKS*8):
			cells[Vector2i(x,y)] = {"level":PLATEAU_LEVEL if PLATEAU.has_point(Vector2i(x,y)) else 0,"kind":"ground","biome":"grass"}
	return cells

func _edits() -> TerrainEdits:
	var edits := TerrainEdits.new()
	for direction: Vector2i in [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.DOWN,Vector2i.UP]:
		var side := Vector2i(direction.y,direction.x)
		for k in range(STAIR_COUNT):
			for w in range(-STAIR_HALF,STAIR_HALF+1):
				edits.set_column(STAIRS+direction*(STAIR_FROM+k)+side*w,Vector3i(-STAIR_DOWN*(k+1),TerrainEdits.HARD,TerrainEdits.NO_WATER),REVISION)
	for z in range(-PIT_HALF,PIT_HALF+1):
		for x in range(-PIT_HALF,PIT_HALF+1):
			edits.set_column(PIT+Vector2i(x,z),Vector3i(-PIT_STEPS,TerrainEdits.HARD,TerrainEdits.NO_WATER),REVISION)
	return edits

## A chunk's body as the streaming world builds it.
func _chunk(data: Dictionary, cells: Dictionary, at: Vector2i) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = PhysicsLayers.GROUND
	body.collision_mask = 0
	# A copy: the built body lets its merged faces go (TerrainMeshData), the
	# checks read the mesher's own.
	body.set_meta("mesh_data",data.duplicate())
	body.set_meta("cells",cells)
	body.set_meta("chunk_key","overworld/%d,%d" % [at.x,at.y])
	for part in range(TerrainPresenter.FLOOR_PARTS): TerrainPresenter.attach_floor(body,part)
	TerrainPresenter.attach_sides(body)
	return body

## A step of STEP_HIGH with a rail above it: low ground east of STEP_X.
func _railed_step() -> Node3D:
	var stage := Node3D.new()
	var low := Vector3(STEP_X,0.0,-STEP_HALF)
	var high := Vector3(STEP_X,STEP_HIGH,-STEP_HALF)
	var along := Vector3(0,0,2.0*STEP_HALF)
	var east := Vector3(STEP_HALF,0,0)
	var floors := _quad(low,low+east,low+east+along,low+along)
	floors.append_array(_quad(high-east,high,high+along,high-east+along))
	stage.add_child(_body(floors,PhysicsLayers.GROUND))
	stage.add_child(_body(_quad(low,high,high+along,low+along),PhysicsLayers.CLIFFS))
	var top := high+Vector3.UP*TerrainContourWalls.RAIL
	var rail := _body(_quad(high,top,top+along,high+along),PhysicsLayers.CLIFF_RAILS)
	rail.set_meta(CliffRails.SIDE_META,CliffRails.SIDES[CliffRails.side_of(Vector2.RIGHT)])
	stage.add_child(rail)
	return stage

## Two rails from the ground up that cross at CORNER, on level ground.
func _corner() -> Node3D:
	var stage := Node3D.new()
	var reach := Vector3(STEP_HALF,0,STEP_HALF)
	stage.add_child(_body(_quad(CORNER-reach,CORNER+Vector3(reach.x,0,-reach.z),CORNER+reach,CORNER+Vector3(-reach.x,0,reach.z)),PhysicsLayers.GROUND))
	for low: Vector3 in CORNER_SIDES:
		var along := Vector3(-low.z,0.0,low.x)*STEP_HALF
		var top := Vector3.UP*(WALKER_HEIGHT+TerrainContourWalls.RAIL)
		var rail := _body(_quad(CORNER-along,CORNER-along+top,CORNER+along+top,CORNER+along),PhysicsLayers.CLIFF_RAILS)
		rail.set_meta(CliffRails.SIDE_META,CliffRails.SIDES[CliffRails.side_of(Vector2(low.x,low.z))])
		stage.add_child(rail)
	return stage

static func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> PackedVector3Array:
	return PackedVector3Array([a,b,c,a,c,d])

static func _body(faces: PackedVector3Array, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision = true
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	return body

func _figure(at: Vector3, radius: float, height: float, mask: int) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.collision_layer = PhysicsLayers.MOBS
	body.collision_mask = mask
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = height
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = height*0.5
	body.add_child(shape)
	body.position = at
	root.add_child(body)
	return body

# --- The mesher ------------------------------------------------------------

## [[a, b (ground points), bottom, top], ...] of a face list (two triangles
## per wall).
static func _walls(faces: PackedVector3Array) -> Array:
	var result := []
	for first in range(0,faces.size()-5,6):
		var a := Vector2(faces[first].x,faces[first].z)
		var b := a
		var bottom := faces[first].y
		var top := bottom
		for index in range(first,first+6):
			var corner := faces[index]
			bottom = minf(bottom,corner.y)
			top = maxf(top,corner.y)
			var at := Vector2(corner.x,corner.z)
			if at.distance_to(a)>MATCH: b = at
		result.append([a,b,bottom,top])
	return result

func _check_plateau(data: Dictionary, cells: Dictionary) -> void:
	var top := float(PLATEAU_LEVEL)*TerrainEdits.STEP_METRES
	var walls := _walls(data.walls)
	var over := 0
	for wall: Array in walls:
		if float(wall[3])>top+MATCH: over += 1
	check(not walls.is_empty() and over==0,"A cliff's wall ends at its top (%d of %d stand above it)" % [over,walls.size()])
	var field := TerrainContourMesher.create(cells,SEED).fields
	var rails := 0
	var misplaced := 0
	var unread := 0
	for side in range(CliffRails.SIDES.size()):
		for rail: Array in _walls(data.rails[side]):
			rails += 1
			# The wall's low side: across its line, toward the lower ground.
			var along: Vector2 = (rail[1] as Vector2)-(rail[0] as Vector2)
			var across := Vector2(-along.y,along.x).normalized()
			var mid := ((rail[0] as Vector2)+(rail[1] as Vector2))*0.5
			var fall := int(field.evaluate(mid-across*SIDE_PROBE)[TerrainSample.LEVEL])-int(field.evaluate(mid+across*SIDE_PROBE)[TerrainSample.LEVEL])
			var above := is_equal_approx(float(rail[2]),top) and is_equal_approx(float(rail[3]),top+TerrainContourWalls.RAIL)
			if fall==0: unread += 1
			elif not above or CliffRails.SIDES[side].dot(Vector3(across.x,0.0,across.y))*signf(float(fall))<NEAREST_SIDE: misplaced += 1
	check(rails>0 and misplaced==0 and unread*UNREAD_SHARE<rails,"A cliff's rail stands above its top on the side it drops toward (%d of %d do not, %d unread)" % [misplaced,rails,unread])
	check((data.rails[CliffRails.CLOSED] as PackedVector3Array).is_empty(),"A cliff over dry ground has no closed rail")

func _check_stairs(data: Dictionary) -> void:
	var steps := _walls(data.steps)
	var blocking := _walls(data.walls)
	for side in range(CliffRails.SETS): blocking.append_array(_walls(data.rails[side]))
	for direction: Vector2i in [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.DOWN,Vector2i.UP]:
		var climbable := 0
		var walled := 0
		for k in range(STAIR_COUNT):
			climbable += _across(steps,direction,k)
			walled += _across(blocking,direction,k)
		check(climbable>=STAIR_COUNT and walled==0,"Dug stairs toward %s are steps (%d step faces, %d wall or rail faces)" % [direction,climbable,walled])

## The faces of `walls` on the line between dug stair columns k-1 and k of
## the stairs toward `direction`, inside the stairs' width.
func _across(walls: Array, direction: Vector2i, k: int) -> int:
	var side := Vector2(absf(direction.y),absf(direction.x))
	var along := Vector2(absf(direction.x),absf(direction.y))
	var column := Vector2(STAIRS+direction*(STAIR_FROM+k))
	var line := (column.dot(along)+(0.0 if direction.x+direction.y>0 else 1.0))*TerrainEdits.COLUMN_METRES
	var middle := (Vector2(STAIRS).dot(side)+0.5)*TerrainEdits.COLUMN_METRES
	var half := (float(STAIR_HALF)+0.5)*TerrainEdits.COLUMN_METRES+MATCH
	var count := 0
	for wall: Array in walls:
		var inside := true
		for end: Vector2 in [wall[0],wall[1]]:
			if absf(end.dot(along)-line)>MATCH or absf(end.dot(side)-middle)>half: inside = false
		if inside: count += 1
	return count

func _check_pit(data: Dictionary) -> void:
	var east := float(PIT.x+PIT_HALF+1)*TerrainEdits.COLUMN_METRES
	var walls := 0
	for wall: Array in _walls(data.walls):
		if absf((wall[0] as Vector2).x-east)<MATCH and absf((wall[1] as Vector2).x-east)<MATCH: walls += 1
	var toward := 0
	var away := 0
	for side in range(CliffRails.SIDES.size()):
		for rail: Array in _walls(data.rails[side]):
			if absf((rail[0] as Vector2).x-east)>MATCH or absf((rail[1] as Vector2).x-east)>MATCH: continue
			if CliffRails.SIDES[side]==Vector3.LEFT: toward += 1
			else: away += 1
	check(walls>0 and toward>0 and away==0,"A dug pit of %.1f m is a wall with its rail toward the pit (%d walls, %d rails toward, %d away)" % [float(PIT_STEPS)*TerrainEdits.STEP_METRES,walls,toward,away])

func _check_deep(cells: Dictionary) -> void:
	var wet := cells.duplicate(true)
	wet[DEEP_CELL] = {"level":-8,"kind":"water_deep","biome":"grass","water":0}
	var mesher := TerrainContourMesher.create(wet,SEED)
	var shore := Vector2(float(DEEP_CELL.x)*TerrainPresenter.CELL_METRES-0.1,(float(DEEP_CELL.y)+0.5)*TerrainPresenter.CELL_METRES)
	check(TerrainContourWalls.deep_below(mesher,shore,Vector2.RIGHT),"A drop that ends in deep water keeps its rail closed")
	check(not TerrainContourWalls.deep_below(mesher,shore,Vector2.LEFT),"A drop onto dry ground beside deep water is open")
	var highest := -INF
	var lids: PackedVector3Array = TerrainPresenter._deep_lids(wet,8,8)
	for corner: Vector3 in lids: highest = maxf(highest,corner.y)
	check(not lids.is_empty() and is_equal_approx(highest,TerrainPresenter.DEEP_BLOCK_TOP),"Deep water's lids stand to the top of the world")

func _check_fall_damage() -> void:
	var hard := FallDamage.Ground.HARD
	check(FallDamage.share(FallDamage.SAFE_METRES,hard)==0.0 and FallDamage.share(1.0,hard)==0.0,"A fall of up to %.0f m costs nothing" % FallDamage.SAFE_METRES)
	var middle := (FallDamage.SAFE_METRES+FallDamage.LETHAL_METRES)*0.5
	check(is_equal_approx(FallDamage.share(middle,hard),0.5),"Half way to the lethal height costs half the health")
	check(FallDamage.share(FallDamage.LETHAL_METRES,hard)==1.0 and FallDamage.share(FallDamage.LETHAL_METRES*2.0,hard)==1.0,"From %.0f m a fall costs the whole health" % FallDamage.LETHAL_METRES)
	check(is_equal_approx(FallDamage.share(middle,FallDamage.Ground.SNOW),0.5*FallDamage.SNOW_SHARE),"A snow layer halves a fall")
	check(FallDamage.share(FallDamage.LETHAL_METRES*2.0,FallDamage.Ground.WATER)==0.0,"Water takes the whole fall")
	check(FallDamage.share(NAN,hard)==0.0 and FallDamage.ground_at(null,Vector3.ZERO)==hard,"No height costs nothing, no world is hard ground")
	check(FallDamage.kick(FallDamage.KICK_FROM_METRES*0.5)==0.0 and FallDamage.kick(FallDamage.LETHAL_METRES)>FallDamage.kick(FallDamage.SAFE_METRES),"The landing's jolt grows with the fall and spares a short one")
	check(is_equal_approx(FallDamage.points(null,Vector3.ZERO,middle,80.0),40.0),"The damage is a share of the body's full health")

# --- Bodies ----------------------------------------------------------------

## Walks `body` along `heading` (m/s) for FRAMES steps as the player does
## (gravity, a jump every JUMP_EVERY steps when `jumps`); returns its
## greatest height.
func _walk(body: CharacterBody3D, heading: Vector3, jumps: bool, held: bool) -> float:
	var highest := body.position.y
	for frame in range(FRAMES):
		await physics_frame
		body.velocity.x = heading.x
		body.velocity.z = heading.z
		if not body.is_on_floor(): body.velocity.y -= PlayerScript.GRAVITY*DELTA
		elif jumps and frame%JUMP_EVERY==0: body.velocity.y = PlayerJump.VELOCITY
		else: body.velocity.y = 0.0
		if held: body.velocity = CliffRails.hold(body,body.velocity,DELTA)
		body.move_and_slide()
		highest = maxf(highest,body.position.y)
	return highest

func _check_walkers() -> void:
	var mask := PhysicsLayers.GROUND|PhysicsLayers.CLIFFS
	var top := float(PLATEAU_LEVEL)*TerrainEdits.STEP_METRES
	var centre := (Vector2(PLATEAU.position)+Vector2(PLATEAU.size)*0.5)*TerrainPresenter.CELL_METRES
	var edge := float(PLATEAU.end.x)*TerrainPresenter.CELL_METRES
	var run := Vector3(PlayerScript.RUN_SPEED,0.0,0.0)
	var dropper := _figure(Vector3(centre.x,top,centre.y),PlayerScript.BODY_RADIUS,WALKER_HEIGHT,mask)
	await _walk(dropper,run,false,true)
	check(dropper.position.x>edge+PlayerScript.BODY_RADIUS and dropper.position.y<MATCH*10.0,"A walker drops off a cliff (ends at x %.2f, y %.2f; the edge is at %.1f)" % [dropper.position.x,dropper.position.y,edge])
	var jumper := _figure(Vector3(STEP_X+2.0,0.0,0.0),PlayerScript.BODY_RADIUS,WALKER_HEIGHT,mask)
	await _walk(jumper,-run,true,true)
	check(jumper.position.x>STEP_X+PlayerScript.BODY_RADIUS*0.5,"A railed step holds a jumping walker from below (ends at x %.2f, y %.2f)" % [jumper.position.x,jumper.position.y])
	var free := _figure(Vector3(STEP_X+2.0,0.0,4.0),PlayerScript.BODY_RADIUS,WALKER_HEIGHT,mask)
	await _walk(free,-run,true,false)
	check(free.position.x<STEP_X,"Without its rail the same step is jumped (ends at x %.2f, y %.2f)" % [free.position.x,free.position.y])
	var leaver := _figure(Vector3(STEP_X-2.0,STEP_HIGH,-4.0),PlayerScript.BODY_RADIUS,WALKER_HEIGHT,mask)
	await _walk(leaver,run*0.5,false,true)
	check(leaver.position.x>STEP_X+PlayerScript.BODY_RADIUS and leaver.position.y<MATCH*10.0,"The rail lets a walker through from above (ends at x %.2f, y %.2f)" % [leaver.position.x,leaver.position.y])

## A walker below both rails of the corner runs into its apex.
func _check_corner() -> void:
	var into := -(CORNER_SIDES[0]+CORNER_SIDES[1]).normalized()
	var walker := _figure(CORNER-into*CORNER_START,PlayerScript.BODY_RADIUS,WALKER_HEIGHT,PhysicsLayers.GROUND|PhysicsLayers.CLIFFS)
	await _walk(walker,into*PlayerScript.RUN_SPEED,true,true)
	var inside := true
	for low: Vector3 in CORNER_SIDES:
		if (walker.position-CORNER).dot(low)<=0.0: inside = false
	check(inside and walker.position.distance_to(CORNER)<CORNER_START*0.5,"The corner of two rails holds a walker from below (ends at %s)" % walker.position)

func _check_mob() -> void:
	var mob := _figure(Vector3(STEP_X-1.0,STEP_HIGH,6.0),MOB_RADIUS,MOB_HEIGHT,PhysicsLayers.MOB_MASK)
	var probe := func(x: float, z: float, from_y: float) -> Dictionary:
		return MobFooting.probe(mob.get_world_3d().direct_space_state,x,z,from_y,[mob.get_rid()])
	var contact := ActorContact.new(mob,MOB_RADIUS,probe)
	contact.touched_down.connect(func(drop: float, _hopped: bool) -> void: _drops.append(drop))
	for frame in range(FRAMES/2):
		await physics_frame
		mob.velocity = Vector3(1.0,0.0,0.0)
		mob.move_and_slide()
		contact.settle(DELTA)
	check(mob.position.x<STEP_X and absf(mob.position.y-STEP_HIGH)<MATCH,"A mob does not walk off a cliff (ends at x %.2f, y %.2f)" % [mob.position.x,mob.position.y])
	check(not CliffRails.blocks(mob,Vector3(MOB_RADIUS,0.0,0.0)) and contact.walk_mask()==PhysicsLayers.MOB_MASK,"From above the rail holds no motion; a walking mob's mask has the rails")
	contact.launch(Vector3(SHOVE,0.0,0.0))
	check(contact.walk_mask()&PhysicsLayers.CLIFF_RAILS==0 and mob.collision_mask&PhysicsLayers.CLIFF_RAILS==0,"A shove opens the rails, also for a mob that sets its mask as it goes")
	for frame in range(FRAMES/2):
		await physics_frame
		mob.velocity = Vector3.ZERO
		mob.move_and_slide()
		contact.settle(DELTA)
	check(mob.position.x>STEP_X and mob.position.y<MATCH,"A shove knocks a mob over the edge (ends at x %.2f, y %.2f)" % [mob.position.x,mob.position.y])
	check(_drops.size()==1 and absf(_drops[0]-STEP_HIGH)<MATCH,"The mob comes down with its drop (%s)" % [_drops])
	check(mob.collision_mask&PhysicsLayers.CLIFF_RAILS!=0 and contact.walk_mask()==PhysicsLayers.MOB_MASK,"The rails hold the mob again once it has landed")
	mob.position = Vector3(STEP_X+MOB_RADIUS*1.5,0.0,6.0)
	check(CliffRails.blocks(mob,Vector3(-MOB_RADIUS,0.0,0.0)),"From below the rail holds a motion toward it (a step up under it)")
