extends SceneTree
## Cliff drops and fall damage review (A4.8 review tool, not a test): the
## real game at noon on grass with its HUD. A brick tower is raised beside
## the player in four heights; the figure walks off its top, and its fall,
## its landing and what that costs are shot every SHOT_EVERY physics
## frames:
##   hurt     5 m: an eighth of the health, the hurt gesture;
##   stagger  7 m: over a third of it, the figure staggers;
##   tumble   9 m: more than half of it, the figure goes down and gets up;
##   death    13 m: the whole health.
## Then a row of damage numbers: on a creature (neutral, flame, frost) to
## the figure's left, on the player, and a second later the healing.
## Usage: Godot --path game --script res://tests/capture_cliff_drops.gd
## Writes artifacts/cliff-drops/<shot>_<nn>.png (1280x800).
## With START_PATIENT set in the environment the world may take longer than
## its start deadline to load (a busy machine; the user's word per session).

const CoverSpot := preload("res://tests/cover_spot.gd")
const BIOME := "grass"
const ZOOM := 16.0
const NOON := 720
## The tower: this many columns from the player, half its side (columns);
## an edit raises it by at most RAISE steps.
const TOWER_OUT := Vector2i(-10,0)
const TOWER_HALF := 3
## The tower's site is searched this many columns round the player (inside
## the edit's reach), with this many free columns round the tower.
const SITE_REACH := 14
const SITE_MARGIN := 3
const RAISE := 16
const MATERIAL := "stone_brick"
## The falls: [shot, height (steps)].
const FALLS := [["hurt",20],["stagger",28],["tumble",36],["death",52]]
## Physics frames between two shots and of one fall's whole run; the move
## key is held until the figure is EDGE_DROP (m) below the tower's top.
const SHOT_EVERY := 6
const RUN_FRAMES := 300
const SETTLE_FRAMES := 60
const EDGE_DROP := 0.3
## The numbers row: [element, on the player, healing], this far apart (m)
## and above the ground.
const NUMBERS := [["",false,false],["flame",false,false],["frost",false,false],["",true,false],["",true,true]]
## The numbers on a creature stand to the left of the player's own.
const CREATURE_NUMBERS := 3
const NUMBER_GAP := 1.4
const NUMBER_HEAD := 2.3
const NUMBER_AMOUNT := 38.0
## Shots of the row: the healing shows a second later (its bundle).
const NUMBER_SHOTS := 20
## Longest patient wait for the world (s).
const PATIENT_SECONDS := 600

var app: Node
var world: GeneratedWorld
var serial := 0
var directory := ""

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(1280,800)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	directory = ProjectSettings.globalize_path("res://../artifacts/cliff-drops")
	DirAccess.make_dir_recursive_absolute(directory)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	if not await _start():
		push_error("The world did not get ready")
		quit(1)
		return
	world = app.world_root
	app.session.time_frozen = true
	app.session.world.state.minute = NOON
	for actor: Node in get_nodes_in_group(GroundCoverField.ACTOR_GROUP):
		if actor!=app.player: actor.process_mode = Node.PROCESS_MODE_DISABLED
	app.zoom_target = ZOOM
	app.camera.size = ZOOM
	# The stage's tower is free: no matter, no rift energy.
	world.authority.cost_check = func(_intent: Dictionary, _planned: Dictionary, _matter: Dictionary) -> String: return ""
	var home := TerrainEdits.column_at(app.player.position.x,app.player.position.z)
	var centre := _site(home)
	var ground := world.authority.height(centre)
	print("tower at ",centre," from the player at ",home,", ground ",ground)
	var raised := 0
	for fall: Array in FALLS:
		while raised<int(fall[1]):
			raised = mini(raised+RAISE,int(fall[1]))
			_raise(centre,ground+raised)
			while not world.jobs_idle(): await process_frame
		await _fall(str(fall[0]),centre,ground+raised)
	await _numbers()
	quit(0)

## Starts the world in BIOME as CoverSpot.start_in does. Patient
## (START_PATIENT): the world's start deadline is pushed back while it
## loads, for at most PATIENT_SECONDS.
func _start() -> bool:
	if OS.get_environment("START_PATIENT").is_empty(): return await CoverSpot.start_in(self,app,BIOME)
	app.developer_spawn_biome = BIOME
	app.begin()
	var deadline := Time.get_ticks_msec()+PATIENT_SECONDS*1000
	while Time.get_ticks_msec()<deadline and not (app.world_ready and (app.world_root as GeneratedWorld).jobs_idle()):
		if app.world_root is GeneratedWorld: (app.world_root as GeneratedWorld).started_usec = Time.get_ticks_usec()
		await process_frame
	return app.world_ready and (app.world_root as GeneratedWorld).status=="READY"

## The nearest tower site round `home` within the edit's reach: level
## ground free of props, with a free strip beside it to land on.
func _site(home: Vector2i) -> Vector2i:
	for ring in range(TOWER_HALF+2,SITE_REACH):
		for z in range(-ring,ring+1):
			for x in range(-ring,ring+1):
				if maxi(absi(x),absi(z))!=ring: continue
				var centre := home+Vector2i(x,z)
				var level := world.authority.height(centre)
				var free := true
				for dz in range(-TOWER_HALF-SITE_MARGIN,TOWER_HALF+SITE_MARGIN):
					for dx in range(-TOWER_HALF-SITE_MARGIN,TOWER_HALF+SITE_MARGIN):
						var column := centre+Vector2i(dx,dz)
						if world.authority.height(column)!=level or world.authority.blocked.call(column): free = false
				if free: return centre
	return home+TOWER_OUT

## Raises the tower's columns to `level`.
func _raise(centre: Vector2i, level: int) -> void:
	var targets := []
	for z in range(-TOWER_HALF,TOWER_HALF):
		for x in range(-TOWER_HALF,TOWER_HALF): targets.append([centre.x+x,centre.y+z,level])
	serial += 1
	var result: Dictionary = world.submit_edit({"intent_id":"cliff_drops:%d" % serial,"actor":"local","op":"set","center":[centre.x,centre.y],"size":1,
		"style":"hard","base_revision":world.authority.revision(),"targets":targets,"fit":"fill","material":MATERIAL})
	print("tower to ",level,": ",result.ok," ",result.get("reason","")," changed ",(result.get("changed",[]) as Array).size()," height now ",world.authority.height(centre))

## The figure stands on the tower, walks off it toward the camera's right
## and is shot until its landing has played out; then it goes home, off the
## tower's ground.
func _fall(shot: String, centre: Vector2i, level: int) -> void:
	var home: Vector3 = app.player.position
	(app.session.world as DuskrootWorld).rest("local")
	app.player.reset_local_animation_state()
	var top := Vector2(centre)*TerrainEdits.COLUMN_METRES
	var height := float(level)*TerrainEdits.STEP_METRES
	app.player.position = Vector3(top.x,height,top.y)
	app.player.velocity = Vector3.ZERO
	app.last_safe_position = app.player.position
	for i in range(SETTLE_FRAMES): await physics_frame
	var vitals: PlayerVitalsState = app.session.world.player_vitals("local")
	print("%s: on the tower at %s, health %.0f" % [shot,app.player.position,vitals.health])
	Input.action_press("move_right")
	var began := Engine.get_physics_frames()
	var walking := true
	var shots := 0
	while Engine.get_physics_frames()-began<RUN_FRAMES:
		await physics_frame
		if walking and app.player.position.y<height-EDGE_DROP:
			walking = false
			Input.action_release("move_right")
		if int(Engine.get_physics_frames()-began)>=shots*SHOT_EVERY:
			await _shoot("%s_%02d" % [shot,shots])
			shots += 1
	Input.action_release("move_right")
	print("%s: landed at %s, health %.0f" % [shot,app.player.position,vitals.health])
	app.player.reset_local_animation_state()
	app.player.position = home
	app.player.velocity = Vector3.ZERO
	app.last_safe_position = home
	for i in range(SETTLE_FRAMES): await physics_frame

## One number of every kind in a row beside the player.
func _numbers() -> void:
	(app.session.world as DuskrootWorld).rest("local")
	for i in range(SETTLE_FRAMES*4): await physics_frame
	var numbers := DamageNumbers.of(app)
	var right := CardinalFacing.screen_to_world(Vector2.RIGHT)
	for index in range(NUMBERS.size()):
		var kind: Array = NUMBERS[index]
		var target: Node3D = app.player
		if not kind[1]:
			target = Node3D.new()
			root.add_child(target)
			target.global_position = app.player.global_position+right*NUMBER_GAP*float(index-CREATURE_NUMBERS)
		if kind[2]: numbers.heal(target,NUMBER_HEAD,NUMBER_AMOUNT)
		else: numbers.hurt(target,NUMBER_HEAD,NUMBER_AMOUNT,str(kind[0]),bool(kind[1]))
	for frame in range(SHOT_EVERY*NUMBER_SHOTS):
		await physics_frame
		if frame%SHOT_EVERY==0: await _shoot("numbers_%02d" % (frame/SHOT_EVERY))

func _shoot(shot: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [directory,shot])
