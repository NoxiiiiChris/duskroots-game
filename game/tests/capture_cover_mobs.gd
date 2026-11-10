extends SceneTree
## Every mob in one biome's ground cover (review tool, not a test; A4.8
## part 4, user 2026-09-30: mobs are drawn right in deep snow and leave the
## same prints and pushes as the player): the real game at noon, started
## right in the biome (App.developer_spawn_biome; a climate the start cannot
## place the player in, like ash, is searched and hopped to). A row of
## creatures, entered into the world as MobDirector enters them with their
## minds off, stands in front of the player; the tool shoots them standing,
## leads them all about WALK_METRES up the screen by their own gait tables
## (GaitWalker.lead: their feet, hops and gaits make the prints and pushes,
## nothing is moved by hand) and shoots the trails they leave.
## COVER_KINDS=slime,fadenfuchs picks creatures (close-up when one).
## COVER_PAVING=1 lays a paved disc (GroundCoverProps.PAVED_GROUP, a ruin's
## plaza) across the middle of the walk: no cover grows on it and the trails
## break on it.
## COVER_SHIFT=<right>,<down> hops the stand that many metres along the
## screen first (clear ground beside a tree in the way of the walk).
## COVER_CELLS=rim,tile,slope,edge shoots the cells' review subjects named
## after the walk, each a crater pressed as a blow presses it
## (GroundCoverField.scar) in a close-up beside the player: its rim before
## the first creature's feet (rim), over the nearest corner of four of the
## trail's tiles (tile), on the steepest hill of the layer near the stand
## (slope), and with COVER_PAVING across the paving's edge, where the layer
## ends (edge). Prints do not close while these are shot.
## COVER_BLOWS=1 strikes the ground with BLOWS beside the player (a thrown
## lump, a dive, a slash, a stomp, through WorldImpacts) and shoots them the
## same way.
## COVER_PLAYER=1 has the player walk up the screen and across it by held
## input after that (its own feet and its furrow; user 2026-11-10: walking
## through snow must show at play distance) and shoots it at the game's
## default and nearest camera size and close, with the closing held.
## The trail's counts (GroundCoverTrail.stats: its ticks, the tiles written
## to the renderer and their time) are printed at the end.
## Usage: COVER_BIOME=snow [COVER_KINDS=slime] [COVER_PAVING=1] [COVER_SHIFT=-5,0] [COVER_CELLS=rim,tile] [COVER_PLAYER=1] [COVER_BLOWS=1] Godot --path game --script res://tests/capture_cover_mobs.gd
## Writes artifacts/cover-mobs/<biome>_<stand|walked>.png and, with
## COVER_CELLS, <biome>_cells_<rim|tile|slope|edge>.png, with COVER_PLAYER
## <biome>_player_<play|near|close>.png, with COVER_BLOWS
## <biome>_blows_<play|near|close>.png.

const CoverSpot := preload("res://tests/cover_spot.gd")
const SETTLE_FRAMES := 90
const ZOOM := 9.0
const CLOSE_ZOOM := 4.0
const NOON := 720
## Each creature and the gait of its own table it walks in (the Slime and
## the Eisschnepfe hop, the rest walk).
const GAITS := {"slime":SlimeMotion.GAIT_CALM,"fadenfuchs":Fadenfuchs.GAIT_WALK,"moosling":Moosling.GAIT_WANDER,
	"glutkaefer":Glutkaefer.GAIT_WALK,"eisschnepfe":Eisschnepfe.GAIT_HOP,"kieselmolch":Kieselmolch.GAIT_WALK}
## Health of a model: a fall or lava on the walk must not kill it.
const HEALTH := 1000.0
## Row across the screen (m between creatures), its distance in front of
## the player, and the walk up the screen (m).
const SPACING := 1.3
const AHEAD := 1.6
const WALK_METRES := 3.0
## The longest walk (s) before the tool shoots anyway, and the share of
## WALK_METRES a creature must have made, else it is named in a warning.
const WALK_MAX_SECONDS := 40.0
const WALK_MIN_SHARE := 0.5
## The paved disc: radius and thickness (m), colour, and how long the cover
## may take to regrow round it.
const PAVING_RADIUS := 1.2
const PAVING_THICKNESS := 0.02
const PAVING_COLOUR := Color(0.5,0.5,0.56)
const REGROW_SECONDS := 20.0
const MSEC_PER_SECOND := 1000.0
## The cells' subjects: a crater's radius (m), how far up and right of it on
## the screen the player stands (m), the time its matter takes to come to
## rest (s), and the search for the layer's steepest spot: its reach and
## stride (m), the directions tried, the run its depth is read over (m),
## how far the ground itself may differ over it (m) and the depth (m) from
## which the layer counts as a hill.
const CRATER_METRES := 0.45
const CRATER_STAND := Vector2(0.9,1.5)
const CRATER_SECONDS := 2.5
const SLOPE_REACH := 10.0
const SLOPE_STRIDE := 0.5
const SLOPE_DIRECTIONS := 16
const SLOPE_RUN := 0.5
const LEVEL_METRES := 0.01
const HILL_METRES := 0.2
## A subject's crater keeps this far (m) from what was pressed before it.
const CLEAR_METRES := 1.6
## The blows struck for COVER_BLOWS (Footfalls weights, m) and where from
## the player each lands (m to its right and down the screen): a thrown
## lump breaking, a light body's dive, the player's slash (an arc swept to
## the left), a heavy stomp.
const BLOWS: Array[Dictionary] = [
	{"weight":0.4,"reach":0.3,"at":Vector2(-1.6,-0.5)},
	{"weight":1.0,"reach":0.8,"at":Vector2(-3.6,-0.6)},
	{"weight":1.0,"reach":1.94,"arc":true,"at":Vector2(-3.4,1.6)},
	{"weight":3.0,"reach":1.2,"at":Vector2(-1.9,2.3)},
]
## The player's own walk (COVER_PLAYER): the held actions of its legs in
## turn and the physics ticks each is held.
const PLAYER_LEGS: Array[String] = ["move_up","move_right"]
const PLAYER_LEG_TICKS := 110
## The search outward from the paving for the layer: its reach and stride
## (m), and the depth (m) from which a subject's ground counts as layered.
const EDGE_REACH := 3.0
const EDGE_STRIDE := 0.1
const LAYER_METRES := 0.1

## One creature on its walk: led by its own GaitWalker, its mind off.
class Walk extends RefCounted:
	var kind := ""
	var body: Creature
	var walker: GaitWalker
	var gait := ""
	var start := Vector3.ZERO
	## Told to stand: it has made the way (less what its stop still makes).
	var stopped := false

var app: Node
var world: GeneratedWorld
var walks: Array[Walk] = []
var _begun_msec := 0
## Where the cells' subjects have pressed the ground so far (their craters
## and the player's landings beside them).
var _pressed: Array[Vector3] = []

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	_begun_msec = Time.get_ticks_msec()
	var biome := OS.get_environment("COVER_BIOME")
	if biome.is_empty(): biome = "snow"
	var picked := OS.get_environment("COVER_KINDS")
	var kinds: Array = GAITS.keys() if picked.is_empty() else Array(picked.split(","))
	for kind: String in kinds:
		if not GAITS.has(kind):
			push_error("Unknown creature '%s' (known: %s)" % [kind,str(GAITS.keys())])
			quit(1)
			return
	if not biome in TerracedWorldGenerator.BIOMES:
		push_error("'%s' is no climate of the generator (%s)" % [biome,str(TerracedWorldGenerator.BIOMES)])
		quit(1)
		return
	root.size = Vector2i(1280,800)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	var directory := ProjectSettings.globalize_path("res://../artifacts/cover-mobs")
	DirAccess.make_dir_recursive_absolute(directory)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	_stage("world start in "+biome)
	if not await CoverSpot.start_in(self,app,biome):
		push_error("The world did not get ready")
		quit(1)
		return
	world = app.world_root
	_stage("world ready")
	if not await _stand_in(biome):
		quit(1)
		return
	var shift := OS.get_environment("COVER_SHIFT").split(",")
	if shift.size()==2:
		var aside: Vector3 = CardinalFacing.screen_to_world(Vector2.RIGHT)*float(shift[0])+CardinalFacing.screen_to_world(Vector2.DOWN)*float(shift[1])
		_stage("stand shifted by %s m along the screen" % str(shift))
		await _travel(_ground(app.player.global_position+aside))
	app.session.time_frozen = true
	app.session.world.state.minute = NOON
	app.player.controls_enabled = false
	# The tool leads the walk: no stray mouse or key input reaches the game
	# (clicks into the window kept on top dug pits into a shot's ground,
	# 2026-11-10), and the rift tool with its crystal stays out of it.
	for node: Node in [app,app.tool]:
		node.set_process_input(false)
		node.set_process_unhandled_input(false)
	app.tool.process_mode = Node.PROCESS_MODE_DISABLED
	app.tool.visible = false
	for layer: Node in root.find_children("*","CanvasLayer",true,false): (layer as CanvasLayer).visible = false
	# Wild creatures stand still and out of the shot.
	for actor: Node in get_nodes_in_group(GroundCoverField.ACTOR_GROUP):
		if actor!=app.player:
			actor.process_mode = Node.PROCESS_MODE_DISABLED
			(actor as Node3D).visible = false
	var right := CardinalFacing.screen_to_world(Vector2.RIGHT)
	var down := CardinalFacing.screen_to_world(Vector2.DOWN)
	var feet: Vector3 = app.player.global_position
	for index in range(kinds.size()):
		var at: Vector3 = feet+down*AHEAD+right*SPACING*(index-(kinds.size()-1)*0.5)
		var walk := _walk_of(kinds[index],_ground(at))
		if walk==null:
			quit(1)
			return
		walks.append(walk)
	physics_frame.connect(_upkeep_slimes)
	var paved := not OS.get_environment("COVER_PAVING").is_empty()
	var paving := feet+down*(AHEAD-WALK_METRES*0.5)
	if paved: await _pave(paving)
	var zoom := CLOSE_ZOOM if kinds.size()==1 else ZOOM
	app.zoom_target = zoom
	app.camera.size = zoom
	# A lone creature stands in the middle of the shot.
	if kinds.size()==1: app.focus = walks[0].body.global_position
	var prefix := "%s/%s%s%s" % [directory,biome,"" if picked.is_empty() else "_"+picked.replace(",","_"),"_paving" if paved else ""]
	_stage("stand shot")
	await _shoot(prefix+"_stand.png")
	_stage("walk")
	var up := -down
	var done := false
	for tick in range(int(WALK_MAX_SECONDS*Engine.physics_ticks_per_second)):
		done = true
		for walk in walks:
			_march(walk,up)
			done = done and walk.stopped and walk.walker.resting()
		await physics_frame
		if done: break
	if not done: push_warning("The walk did not end within %.0f s" % WALK_MAX_SECONDS)
	for walk in walks:
		var made := (walk.body.global_position-walk.start).dot(up)
		print("%s walked %.2f m" % [walk.kind,made])
		if made<WALK_METRES*WALK_MIN_SHARE: push_warning("%s made only %.2f m of its %.1f m walk" % [walk.kind,made,WALK_METRES])
	# The trails stay in view: the camera keeps its spot.
	_stage("walked shot")
	await _shoot(prefix+"_walked.png")
	var subjects := OS.get_environment("COVER_CELLS").split(",",false)
	if not subjects.is_empty(): await _shoot_cells("%s/%s_cells" % [directory,biome],subjects,paving if paved else null)
	if not OS.get_environment("COVER_PLAYER").is_empty(): await _shoot_player("%s/%s_player" % [directory,biome])
	if not OS.get_environment("COVER_BLOWS").is_empty(): await _shoot_blows("%s/%s_blows" % [directory,biome])
	print("trail: %s" % str(GroundCover.trail().stats))
	quit(0)

## The player walks by held input, a leg up the screen and one across it,
## and is shot where it stops: at the game's own camera sizes and close.
func _shoot_player(prefix: String) -> void:
	_hold_closing()
	app.player.controls_enabled = true
	for action: String in PLAYER_LEGS:
		Input.action_press(action)
		for tick in range(PLAYER_LEG_TICKS): await physics_frame
		Input.action_release(action)
	app.player.controls_enabled = false
	var rest := Time.get_ticks_msec()+int(CRATER_SECONDS*MSEC_PER_SECOND)
	while Time.get_ticks_msec()<rest: await process_frame
	for view: Array in [["play",float(app.CAMERA_DEFAULT_SIZE)],["near",float(app.CAMERA_MIN_SIZE)],["close",ZOOM]]:
		app.zoom_target = view[1]
		app.camera.size = view[1]
		await _shoot("%s_%s.png" % [prefix,view[0]])

## The blows of BLOWS strike the ground in a row to the player's right, as
## WorldImpacts resolves them (the cover answers through Footfalls), and are
## shot at the game's own camera sizes and close.
func _shoot_blows(prefix: String) -> void:
	_hold_closing()
	var impacts := WorldImpacts.of(app.player)
	if impacts==null:
		push_warning("No world impacts: no blows")
		return
	var right := CardinalFacing.screen_to_world(Vector2.RIGHT)
	var down := CardinalFacing.screen_to_world(Vector2.DOWN)
	var feet: Vector3 = app.player.global_position
	for spec: Dictionary in BLOWS:
		var place: Vector2 = spec.at
		var blow := {"at":_ground(feet+right*place.x+down*place.y),"reach":spec.reach,"source":null,"name":"capture","mobs":false,"player":false,
			"weight":spec.weight,"ground":true}
		if bool(spec.get("arc",false)):
			blow["forward"] = -right
			blow["arc_cos"] = 0.0
		impacts.strike(blow)
	var rest := Time.get_ticks_msec()+int(CRATER_SECONDS*MSEC_PER_SECOND)
	while Time.get_ticks_msec()<rest: await process_frame
	for view: Array in [["play",float(app.CAMERA_DEFAULT_SIZE)],["near",float(app.CAMERA_MIN_SIZE)],["close",ZOOM]]:
		app.zoom_target = view[1]
		app.camera.size = view[1]
		await _shoot("%s_%s.png" % [prefix,view[0]])

## The layers' prints stay open from here on: a shot shows how a print is
## drawn, not how it closes (the trail closes a print's cells one by one
## from its first second on).
func _hold_closing() -> void:
	for texture_set: String in GroundCover.STYLES:
		if not GroundCover.has_layer(texture_set): continue
		GroundCover.trail().close_in(GroundCoverField.matter_of(GroundCover.style_of(texture_set)),0.0,0.0)

## The cells' review subjects named in `subjects` (see the head): a crater
## each, in a close-up. `paving` is the paved disc's centre, null without one.
func _shoot_cells(prefix: String, subjects: PackedStringArray, paving: Variant) -> void:
	var right := CardinalFacing.screen_to_world(Vector2.RIGHT)
	var down := CardinalFacing.screen_to_world(Vector2.DOWN)
	app.zoom_target = CLOSE_ZOOM
	app.camera.size = CLOSE_ZOOM
	_hold_closing()
	for subject: String in subjects:
		var at: Variant = null
		match subject:
			# Its far rim under the first creature's feet, its near rim before them.
			"rim": at = walks[0].body.global_position+down*CRATER_METRES
			"tile":
				# The corner four tiles of the trail meet in.
				var tile := float(GroundCoverTrailCells.TILE)
				var corner := TerrainTexel.centre((TerrainTexel.texel(walks[0].start.x,walks[0].start.z)/tile).round()*tile-Vector2(0.5,0.5))
				at = Vector3(corner.x,0.0,corner.y)
			"slope": at = _slope_near(walks[0].start,down,paving)
			"edge":
				if paving!=null: at = _paving_edge(paving,right)
			_: push_warning("COVER_CELLS knows no subject '%s'" % subject)
		if at==null: push_warning("No place for the subject '%s': not shot" % subject)
		else: await _crater("%s_%s.png" % [prefix,subject],at)

## The spot nearest to the paved disc at `paving`, outward along `right`,
## where the layer is LAYER_METRES deep: the layer's edge runs through a
## crater pressed there.
func _paving_edge(paving: Vector3, right: Vector3) -> Variant:
	for step in range(1,int(EDGE_REACH/EDGE_STRIDE)+1):
		var at := _ground(paving+right*(PAVING_RADIUS+step*EDGE_STRIDE))
		if _layer_depth(at)>=LAYER_METRES: return at
	return null

## How deep the built layer lies at `at` (m), 0 without one.
func _layer_depth(at: Vector3) -> float:
	return world.cover._builds.layer_depth(at.x,at.z)

## The player hops beside `at`, a blow presses a crater there and it is shot
## once its matter has come to rest.
func _crater(file: String, at: Vector3) -> void:
	var spot := _ground(at)
	var beside: Vector3 = CardinalFacing.screen_to_world(Vector2.RIGHT)*CRATER_STAND.x-CardinalFacing.screen_to_world(Vector2.DOWN)*CRATER_STAND.y
	_pressed.append(spot)
	_pressed.append(spot+beside)
	await _travel(_ground(spot+beside))
	if world.cover.cover_set(spot).is_empty(): push_warning("%s: no cover stands at %s, nothing is pressed" % [file.get_file(),str(spot)])
	world.cover.scar(spot,CRATER_METRES)
	_stage("crater at %s for %s" % [str(spot),file.get_file()])
	var rest := Time.get_ticks_msec()+int(CRATER_SECONDS*MSEC_PER_SECOND)
	while Time.get_ticks_msec()<rest: await process_frame
	await _shoot(file)

## The steepest spot of the layer on level ground round `around`: where
## its depth changes most over SLOPE_RUN m toward the camera (`down`; the
## layer's own hills, since a step of the ground is a rock face the layer
## ends at), the layer HILL_METRES deep on both sides (a hill's flank, not
## the layer running out at its edge) and CLEAR_METRES from what was pressed
## before and from the paving at `paving` (null: none); null without one
## within SLOPE_REACH.
func _slope_near(around: Vector3, down: Vector3, paving: Variant) -> Variant:
	var best: Variant = null
	var steepest := 0.0
	for ring in range(1,int(SLOPE_REACH/SLOPE_STRIDE)+1):
		for turn in range(SLOPE_DIRECTIONS):
			var far := _ground(around+Vector3.RIGHT.rotated(Vector3.UP,TAU*turn/SLOPE_DIRECTIONS)*ring*SLOPE_STRIDE)
			var near := _ground(far+down*SLOPE_RUN)
			var depths := Vector2(_layer_depth(far),_layer_depth(near))
			if absf(near.y-far.y)>LEVEL_METRES or minf(depths.x,depths.y)<HILL_METRES or absf(depths.x-depths.y)<=steepest: continue
			var middle := _ground((far+near)*0.5)
			if paving!=null and middle.distance_to(paving)<PAVING_RADIUS+CLEAR_METRES: continue
			if _pressed.any(func(spot: Vector3) -> bool: return spot.distance_to(middle)<CLEAR_METRES): continue
			steepest = absf(depths.x-depths.y)
			best = middle
	if best!=null: _stage("the layer's depth changes by %.2f m over %.1f m there" % [steepest,SLOPE_RUN])
	return best

## The player stands in `biome`'s climate: where the start put them, else on
## the nearest open ground of it (hopped to). False, with the reason, when
## the world has none within reach (never a shot of the wrong ground).
func _stand_in(biome: String) -> bool:
	var generator: TerracedWorldGenerator = world.runtime.generator
	var field := TerracedWorldGenerator.Field.new(generator)
	var here := CoverSpot.climate_at(field,app.player.position)
	if here==biome: return true
	_stage("the start stands in %s, not %s: looking for %s ground" % [here,biome,biome])
	var spot: Variant = CoverSpot.find_climate(generator,app.player.position,biome)
	if spot==null:
		push_error("No %s ground within %d cells of the start (it stands in %s)" % [biome,CoverSpot.CLIMATE_SEARCH_CELLS,here])
		return false
	_stage("hop to %s ground at %s" % [biome,str(spot)])
	await _travel(spot)
	here = CoverSpot.climate_at(field,app.player.position)
	if here!=biome:
		push_error("The hop to %s ground ended in %s at %s" % [biome,here,app.player.position])
		return false
	return true

## A creature entered into the world as MobDirector enters it, led by its own
## walker (standing: its mind waits), or null when it cannot be made.
func _walk_of(kind: String, at: Vector3) -> Walk:
	var body := _creature(kind,at)
	if body==null:
		push_error("%s could not be made" % kind)
		return null
	var walk := Walk.new()
	walk.kind = kind
	walk.body = body
	walk.gait = GAITS[kind]
	walk.walker = body.get("walker") as GaitWalker
	if walk.walker==null or not walk.walker.runtime.gaits.has(walk.gait):
		push_error("%s has no gait '%s' to walk in (its export brings no gait table)" % [kind,walk.gait])
		return null
	walk.start = body.global_position
	# The player is no obstacle on the way up the screen.
	body.add_collision_exception_with(app.player)
	# Led, a creature's own mind (wander, chase, attack) waits.
	walk.walker.lead(Vector3.ZERO,"")
	return walk

## A creature as its spawner builds it (the order of the place, configure and
## ActorContact.enter as there), or null.
func _creature(kind: String, at: Vector3) -> Creature:
	var entity := Entity.create("cover_"+kind,kind,1,"nature","wild",HEALTH)
	var ground: Callable = app.mobs.ground
	match kind:
		"slime":
			var slime := SlimeMotion.new()
			slime.collision_layer = PhysicsLayers.MOBS
			slime.collision_mask = PhysicsLayers.MOB_MASK
			ActorContact.enter(world,slime,at)
			var brain := SlimeBrain.new()
			brain.name = "Brain"
			slime.add_child(brain)
			if not brain.configure(slime,entity,"normal",app.player,ground,1):
				slime.queue_free()
				return null
			# Its brain only decides; the tool upkeeps its ground (_upkeep_slimes).
			brain.set_physics_process(false)
			slime.state = SlimeMotion.IDLE
			slime.render_pose()
			return slime
		"moosling":
			var moosling := Moosling.new()
			ActorContact.enter(world,moosling,at)
			moosling.configure(entity,app.player,ground,1)
			return moosling
		"fadenfuchs":
			var fox := Fadenfuchs.new()
			fox.configure(entity,app.player,ground,1)
			ActorContact.enter(world,fox,at)
			fox.home = at
			return fox
	var mob: FragmentMob = {"glutkaefer":Glutkaefer,"eisschnepfe":Eisschnepfe,"kieselmolch":Kieselmolch}[kind].new()
	entity.primary_element = AncientRegistry.fragment_element(kind)
	mob.configure(entity,app.player,ground,1,at)
	ActorContact.enter(world,mob,at)
	return mob

## One physics tick of a walk: up the screen in its gait, and told to stand
## once the way its stop still makes (GaitWalker.stop_reach) brings it to
## WALK_METRES.
func _march(walk: Walk, up: Vector3) -> void:
	if walk.stopped: return
	var made := (walk.body.global_position-walk.start).dot(up)
	walk.stopped = made+walk.walker.stop_reach(walk.gait)>=WALK_METRES
	if walk.stopped: walk.walker.lead(Vector3.ZERO,"")
	else: walk.walker.lead(up,walk.gait)

## What a Slime's brain does for its body every tick besides deciding: its
## ground and drops, the lift of its sprite and the pace wading leaves it
## (SlimeBrain._physics_process). The brain is off here, its hops are the
## slime's own (SlimeMotion).
func _upkeep_slimes() -> void:
	var delta := 1.0/Engine.physics_ticks_per_second
	for walk in walks:
		var slime := walk.body as SlimeMotion
		if slime==null: continue
		slime.contact.settle(delta,Vector3.ZERO,false)
		slime.ground_lift = slime.contact.lift()
		slime.pace = slime.contact.pace()

## A paved disc on the ground at a point, the cover regrown round it.
func _pave(at: Vector3) -> void:
	var paving := StaticBody3D.new()
	paving.collision_layer = 0
	paving.add_to_group(GroundCoverProps.PAVED_GROUP)
	var footprint := CollisionShape3D.new()
	footprint.name = GroundCoverProps.FOOTPRINT_PREFIX
	var shape := CylinderShape3D.new()
	shape.radius = PAVING_RADIUS
	footprint.shape = shape
	paving.add_child(footprint)
	var mesh := CylinderMesh.new()
	mesh.top_radius = PAVING_RADIUS
	mesh.bottom_radius = PAVING_RADIUS
	mesh.height = PAVING_THICKNESS
	var material := StandardMaterial3D.new()
	material.albedo_color = PAVING_COLOUR
	mesh.material = material
	var disc := MeshInstance3D.new()
	disc.mesh = mesh
	disc.position.y = PAVING_THICKNESS*0.5
	paving.add_child(disc)
	world.add_child(paving)
	paving.global_position = _ground(at)
	# The paving's own chunk and its neighbours regrow.
	var home := ChunkRuntimeCoordinator.coord_for_position(paving.global_position)
	for dy in range(-1,2):
		for dx in range(-1,2):
			var coord := ChunkCoord.create(home.x+dx,home.y+dy)
			var body: Variant = world.terrain.get(ChunkRuntimeCoordinator.key_for(coord))
			if body!=null: world.cover.queue(body,coord)
	var deadline := Time.get_ticks_msec()+int(REGROW_SECONDS*MSEC_PER_SECOND)
	while world.cover.has_queued() and Time.get_ticks_msec()<deadline: await process_frame
	if world.cover.has_queued(): push_warning("The cover round the paving did not finish regrowing")

## The terrain under a point (the feet stand on it, under snow or sand).
## Hops the player to `target` in CoverSpot's steps, but each hop lands on
## the ground under it and the way costs nothing: the fall is forgotten and
## the health kept full every tick (user 2026-10-29: on the way to the ash
## fields the figure fell off cliffs and into lava, died and was hopped again
## from its bed, on and on). Then the world's jobs, at most READY_SECONDS.
func _travel(target: Vector3) -> void:
	var vitals: PlayerVitalsState = app.session.world.player_vitals(app.session.actor_id)
	while Vector2(app.player.position.x-target.x,app.player.position.z-target.z).length()>0.5:
		var next: Vector3 = app.player.position.move_toward(Vector3(target.x,app.player.position.y,target.z),CoverSpot.HOP_METRES)
		var hit := world.terrain_ray(next.x,next.z)
		next.y = (hit.position.y if not hit.is_empty() else maxf(target.y,app.player.position.y))+CoverSpot.HOP_LIFT
		app.player.position = next
		app.player.velocity = Vector3.ZERO
		app.last_safe_position = next
		app.focus = next
		for i in range(CoverSpot.HOP_FRAMES):
			app.player.fall_watch.forget()
			if vitals!=null: vitals.health = vitals.health_max
			await physics_frame
	var deadline := Time.get_ticks_msec()+CoverSpot.READY_SECONDS*1000
	for i in range(CoverSpot.SETTLE_FRAMES): await process_frame
	while not world.jobs_idle() and Time.get_ticks_msec()<deadline: await process_frame
	app.player.fall_watch.forget()

func _ground(at: Vector3) -> Vector3:
	var hit := world.terrain_ray(at.x,at.z)
	return hit.position if not hit.is_empty() else at

func _shoot(file: String) -> void:
	for i in range(SETTLE_FRAMES): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(file)
	print("Captured ",file)

## A stage of the run with the seconds since its start (where a long run is).
func _stage(label: String) -> void:
	print("[%5.1f s] %s" % [float(Time.get_ticks_msec()-_begun_msec)/MSEC_PER_SECOND,label])
