extends SceneTree
## Review captures for the two light fixes of a layered figure (library.json runtime `fx_no_shadow` and `light_lift_m`;
## docs/pipeline/README.md, "Coded pages in the game"): an Ancient, an Elemental or the Firnhauer's herd on its own test
## stage (not headless: it reads back frames), one sprite texel a screen pixel, held in the poses whose body or effects
## reach furthest below the foot row, by day and by night. Every shot is taken four times in one process with the
## clocks stopped: `plain` (the FX layer takes shadows, the body is not lifted), `fx` (the FX layer takes none), `lift`
## (the body's lit pass lifted) and `both`. Each is set on the bound materials as CreatureLookProfile sets it from the
## keys (the FX passes' shader, the body head pass's `light_lift`), so a released export stays untouched and a key can
## be judged before it is given or after. A figure of fire has no lift (its shaders take none).
##   Godot --path game --fixed-fps 60 --script res://tests/capture_layered_light.gd -- --figure=<sylvaroth|gaiathyr|earth|flame|firnhauer> --out=<folder> [--lift=<m>] [--lift-share=<0..1>] [--only=<shot,shot>] [--minutes=<minute,minute>]
## `--lift`: the lift tried; without it each figure's own (`light_lift_m`), else the furthest the sprite depth rule
## holds (its body radius over the view's cosine, in LIFT_STEP_M steps); `--lift-share`: that share of it.
## `--minutes`: the minutes of the day shot instead of noon and night (the sun's and the moon's height decide which
## shadows a lifted body falls into). An Ancient or an Elemental stands on the level
## ground nearest its stage's spot (a terrain step in front of it hides its legs, one behind it shades it: neither is
## the fault looked for) in a glade of its own, an Elemental without its stage's pillars; the herd stands as on its
## stage. Writes <folder>/<figure>_<shot>_<noon|night|mNNNN>_<variant>.png, <folder>/<figure>_overview.png and
## <folder>/<figure>.json (the shots, the lift, the variant its export is released as, the ground's levels round it).
## Windowed, with the coord lock `measuring`.

const VIEWPORT := Vector2i(1280,800)
const NOON := 720
const NIGHT := 1380
const SETTLE_FRAMES := 90
const MINUTE_FRAMES := 40
const POSE_FRAMES := 8
const VARIANT_FRAMES := 3
const START_WAIT_MSEC := 240000
const UNIT_WAIT_MSEC := 120000
const FPS := 60
const LIFT_STEP_M := 0.05
## Keeps a lift that lies on a step from falling to the step below (float division).
const LIFT_STEP_SLACK := 0.0001
## Variant -> [the FX layer takes no shadows, the body is lifted].
const VARIANTS := {"plain":[false,false],"fx":[true,false],"lift":[false,true],"both":[true,true]}
const ANCIENTS := ["sylvaroth","gaiathyr"]
const HERD := "firnhauer"
## Who keeps a library in a capture (CreatureLibraries).
const ROLE := "capture"
## Each figure's shots: name, clip, pose, facing; an Elemental's may name the poses of rock columns standing beside
## it; the herd's pose is a share of the clip's length (each animal shows its own pose of it, its stance without it).
const SHOTS := {
	"sylvaroth": [["stance_s","stance",0,"south"],["stance_se","stance",0,"south-east"],["stance_e","stance",0,"east"],["stance_w","stance",0,"west"],
		["walk_se","walk_heavy",16,"south-east"],["march_se","march",10,"south-east"],["charge_sw","charge",0,"south-west"],
		["calm_ne","calm",3,"north-east"],["emerge_s","emerge",3,"south"],["submerge_s","submerge",2,"south"],
		["roots_s","root_spikes",6,"south"],["primordial_s","attack_primordial",7,"south"],["roar_e","roar",5,"east"],
		["roar_s","roar",5,"south"],["swipe_se","swipe_combo",6,"south-east"]],
	"gaiathyr": [["stance_s","stance",0,"south"],["stance_se","stance",0,"south-east"],["stance_e","stance",0,"east"],
		["walk_se","walk_heavy",24,"south-east"],["combo_sw","fist_combo",20,"south-west"],["emerge_se","emerge",17,"south-east"],
		["shell_s","rock_shell_hold",0,"south"],["pillars_body_s","basalt_pillars",9,"south"],["pillars_s","basalt_pillars",32,"south"],
		["primordial_s","attack_primordial",30,"south"],["volley_s","crystal_volley",20,"south"],["boulder_s","boulder_throw",33,"south"],
		["roar_s","roar",22,"south"],["leap_s","tectonic_leap",25,"south"]],
	"earth": [["rest_w","rest",0,"west"],["rest_s","rest",0,"south"],["idle_s","idle",3,"south"],["slam_s","slam",12,"south"],
		["p2_slam_s","p2_slam",12,"south"],["shell_nw","shell",17,"north-west"],["shell_s","shell",17,"south"],
		["columns_s","columns",12,"south",[3,8]],["phase_s","phase_change",12,"south"],["death_w","death",8,"west"],
		["death_nw","death",13,"north-west"],["rush_n","rush",1,"north"],["fall_sw","fall_apart",9,"south-west"]],
	"flame": [["rest_w","rest",0,"west"],["rest_s","rest",0,"south"],["idle_s","idle",3,"south"],["slam_s","slam",9,"south"],
		["p2_slam_s","p2_slam",10,"south"],["trail_ne","trail",2,"north-east"],["rush_ne","rush",2,"north-east"],
		["phase_se","phase_change",10,"south-east"],["death_w","death",8,"west"],["death_n","death",10,"north"],
		["fall_sw","fall_apart",11,"south-west"]],
	"firnhauer": [["stance_s","stance",0.0,"south"],["stance_se","stance",0.0,"south-east"],["stance_e","stance",0.0,"east"],
		["stance_w","stance",0.0,"west"],["stance_n","stance",0.0,"north"],["walk_se","walk",0.5,"south-east"],
		["lying_s","lying",0.5,"south"],["lying_n","lying",0.5,"north"],["death_nw","death",0.65,"north-west"],
		["stomp_s","stomp",0.8,"south"],["frost_s","frost_breath",0.3,"south"],["spikes_s","ice_spikes",0.7,"south"],
		["shower_s","snow_shower",0.1,"south"]],
}
## Where a shot's rock columns stand from the figure (screen metres: right, down), and the ground probed round a
## figure: this many steps of this length every way, in body radii.
const COLUMN_SPOTS := [Vector2(-1.7,0.7),Vector2(1.7,0.7)]
const GROUND_STEPS := 6
const GROUND_REACH := 3.0
## The level ground is searched this many cells round the stage's spot; the overview shows this many times the view.
const FLAT_RINGS := 40
const OVERVIEW := 2.5
## Its glade (m): a tree's crown is drawn far above its foot, so one this far in front still covers the effects.
const GLADE_M := 16.0
## The herd: its juvenile and its calf stand this far screen-left and screen-right of the mother (m).
const JUVENILE_LEFT_M := 3.7
const CALF_RIGHT_M := 3.7
## The twin of each lit pass that takes shadows: what an FX layer without them is drawn with.
const NO_SHADOW_TWINS := {CreatureLookProfile.CRACK_SHADER:CreatureLookProfile.FX_SHADER,CreatureLookProfile.FIRE_SHADER:CreatureLookProfile.FIRE_FX_SHADER,
	CreatureLookProfile.FIRE_FRINGE_SHADER:CreatureLookProfile.FIRE_FX_FRINGE_SHADER}

var app: Node
var figure := ""
var directory := ""
var lift_asked := 0.0
var lift_share := 1.0
var minutes := PackedInt32Array([NOON,NIGHT])
var eye := Camera3D.new()
var look_at_point := Vector3.ZERO
## The figure measured (the herd's mother) and the herd's animals.
var actor: Creature
var herd: Array[FirnhauerActor] = []
var _columns: Array[GroundEffect] = []

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var only := PackedStringArray()
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--figure="): figure = argument.trim_prefix("--figure=")
		elif argument.begins_with("--out="): directory = argument.trim_prefix("--out=")
		elif argument.begins_with("--lift="): lift_asked = float(argument.trim_prefix("--lift="))
		elif argument.begins_with("--lift-share="): lift_share = clampf(float(argument.trim_prefix("--lift-share=")),0.0,1.0)
		elif argument.begins_with("--minutes="):
			minutes.clear()
			for minute: String in argument.trim_prefix("--minutes=").split(",",false): minutes.append(int(minute))
		elif argument.begins_with("--only="): only = argument.trim_prefix("--only=").split(",",false)
	if not SHOTS.has(figure) or directory.is_empty():
		push_error("--figure=<%s> and --out=<folder> are needed" % "|".join(SHOTS.keys()))
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(directory)
	root.size = VIEWPORT
	# A background window stops drawing on macOS: keep this one on top.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	var ancient := figure in ANCIENTS
	app.developer_stage = FirnhauerStage.ID if figure==HERD else (AncientStage.ID if ancient else ElementalStage.ID)
	if ancient: app.developer_ancient = figure
	app.open_world(null)
	var waiting := Time.get_ticks_msec()
	var from_stage := 0.0
	if figure==HERD: await _herd(waiting)
	else:
		# Level ground for the figure, kept free of props like the stage's own spot (before any chunk is admitted).
		var library: Variant = JSON.parse_string(FileAccess.get_file_as_string((AncientActor.data_root(figure) if ancient else ElementalActor.data_root(figure))+"library.json"))
		var world: GeneratedWorld = app.world_root
		var generator: TerracedWorldGenerator = world.runtime.generator
		var stage_spot := AncientStage.spot(app) if ancient else ElementalStage.spot(app)
		var reach := float(library.runtime.body_radius_m)*GROUND_REACH if library is Dictionary else GROUND_REACH
		var level := TerrainSpots.near(generator,stage_spot,FLAT_RINGS,ceili(reach/generator.cell_metres()),Vector3.ZERO,0.0,TerracedWorldGenerator.ANY_LEVEL,"")
		world.prop_field.clearings.append([level,GLADE_M])
		from_stage = Vector2(level.x-stage_spot.x,level.z-stage_spot.z).length()
		if not await _started(waiting): return
		if ancient:
			AncientStage.steady(app)
			actor = AncientActor.spawn(app,figure,level,"south")
		else:
			var loaded := [false]
			ElementalActor.when_loaded(app,figure,func() -> void: loaded[0] = true,self,ROLE)
			while not bool(loaded[0]) and Time.get_ticks_msec()-waiting<START_WAIT_MSEC: await process_frame
			if bool(loaded[0]) and not CreatureFrameLoader.failed_roots.has(ElementalActor.data_root(figure)): actor = ElementalActor.spawn(app,figure,level,"south")
			# It is shown as told: its fight, its hands' flights and its waking stay off.
			if actor!=null: actor.set_physics_process(false)
	if actor==null:
		push_error("No figure of "+figure)
		quit(1)
		return
	var data: Dictionary = actor.get("data")
	var runtime: Dictionary = data.runtime
	var released := "%s%s" % ["fx" if bool(runtime.get(CreatureLookProfile.FX_NO_SHADOW_KEY,false)) else "",("lift" if runtime.has(CreatureLookProfile.LIGHT_LIFT_KEY) else "")]
	released = {"":"plain","fxlift":"both"}.get(released,released)
	var layered: LayeredFigure = actor.get("look")
	var bound: Array = [layered.fx_look.passes[0].shader in NO_SHADOW_TWINS.values(),float(layered.body_look.passes[0].get_shader_parameter("light_lift"))>0.0]
	root.add_child(eye)
	eye.current = true
	RenderingServer.frame_pre_draw.connect(_mirror)
	var zoom := float(VIEWPORT.y)*float(data.pixel_size)
	_zoom(zoom)
	look_at_point = actor.global_position
	await _frames(SETTLE_FRAMES)
	var taken: Array = []
	for minute: int in minutes:
		app.session.world.state.minute = minute
		await _frames(MINUTE_FRAMES)
		if minute==minutes[0]:
			_zoom(zoom*OVERVIEW)
			await _frames(VARIANT_FRAMES)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_overview.png" % [directory,figure])
			_zoom(zoom)
		for shot: Array in SHOTS[figure]:
			if not only.is_empty() and not str(shot[0]) in only: continue
			if not data.timing_ms.has(str(shot[1])):
				push_warning("no clip %s to show" % str(shot[1]))
				continue
			await _pose(str(shot[1]),shot[2],str(shot[3]),shot[4] if shot.size()>4 else [])
			await _frames(POSE_FRAMES)
			Engine.time_scale = 0.0
			# The herd's crystals step by the wall clock (FirnhauerFigure): its presenting rests while the variants are shot.
			for animal: FirnhauerActor in herd: animal.set_process(false)
			for variant: String in VARIANTS:
				_try(bool(VARIANTS[variant][0]),bool(VARIANTS[variant][1]))
				await _frames(VARIANT_FRAMES)
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s/%s_%s_%s_%s.png" % [directory,figure,str(shot[0]),_tag(minute),variant])
			_try(bool(VARIANTS[released][0]),bool(VARIANTS[released][1]))
			for animal: FirnhauerActor in herd: animal.set_process(true)
			Engine.time_scale = 1.0
			for column: GroundEffect in _columns: column.queue_free()
			_columns.clear()
			if minute==minutes[0]: taken.append({"shot":shot[0],"clip":shot[1],"pose":shot[2],"facing":shot[3]})
	var radius := float(runtime.body_radius_m)
	var file := FileAccess.open("%s/%s.json" % [directory,figure],FileAccess.WRITE)
	file.store_string(JSON.stringify({"figure":figure,"released":released,"bound_as_released":bound==VARIANTS[released],"lift_m":_lift_of(layered),
		"lift_depth_rule_m":_depth_rule(radius),"body_radius_m":radius,"pixel_size":data.pixel_size,"frame_size":data.frame_size,"pivot":data.pivot,
		"viewport":[VIEWPORT.x,VIEWPORT.y],"ground":_ground(radius),"from_stage_spot_m":from_stage,"times":Array(minutes).map(_tag),"shots":taken},"\t"))
	file.close()
	print("LAYERED_LIGHT %s: %d shots, released as %s (bound so: %s), lift %.2f m (depth rule holds to %.2f m)" % [figure,taken.size(),released,
		bound==VARIANTS[released],_lift_of(layered),_depth_rule(radius)])
	quit(0)

## The stage's world is ready and begun, its player and HUD out of the picture; false (the run ends) after the wait.
func _started(waiting: int) -> bool:
	while not app.world_ready and Time.get_ticks_msec()-waiting<START_WAIT_MSEC: await process_frame
	if not app.world_ready:
		push_error("The stage did not start")
		quit(1)
		return false
	app.begin()
	app.session.time_frozen = true
	app.player.controls_enabled = false
	app.player.visible = false
	app.ui_layer.hide()
	for node: Variant in [app.hud,app.tool_hud,app.tool]:
		if node!=null:
			node.process_mode = Node.PROCESS_MODE_DISABLED
			node.visible = false
	return true

## The Firnhauer's stage with its three animals set apart and held still (capture_firnhauer_stage's picture).
func _herd(waiting: int) -> void:
	if not await _started(waiting): return
	var stage: FirnhauerStage = app.firnhauer_stage
	while (stage.mother==null or stage.calf==null or stage.juvenile==null) and Time.get_ticks_msec()-waiting<START_WAIT_MSEC: await process_frame
	if stage.mother==null or stage.calf==null or stage.juvenile==null: return
	stage.tours.clear()
	stage._label.visible = false
	var centre := stage.mother.global_position
	var beside := {stage.juvenile:Vector2(-JUVENILE_LEFT_M,0.0),stage.calf:Vector2(CALF_RIGHT_M,0.0),stage.mother:Vector2.ZERO}
	for animal: FirnhauerActor in beside:
		var at := centre+CardinalFacing.screen_to_world(beside[animal])
		animal.global_position = Vector3(at.x,centre.y,at.z)
		animal.contact.reset()
		animal.set_physics_process(false)
		herd.append(animal)
	actor = stage.mother

## Holds the figure in a pose; `columns`: the poses of rock columns left beside an Elemental (its ground effect).
func _pose(clip: String, pose: Variant, facing: String, columns: Array) -> void:
	if actor is AncientActor:
		var ancient := actor as AncientActor
		ancient.play(clip)
		ancient.face(facing)
		ancient.hold(int(pose))
		return
	if actor is FirnhauerActor:
		for animal: FirnhauerActor in herd:
			var own := clip if animal.data.timing_ms.has(clip) and await _held(animal,clip) else str(animal.data.runtime.rest_clip)
			var poses: int = (animal.data.timing_ms[own] as Array).size()
			animal.told_clip = own
			animal.told_pose = mini(int(float(poses)*float(pose)),poses-1)
			animal.facing = facing
			animal.walker.facing = facing
			animal._place_feet(animal.walker.heading())
		return
	var elemental := actor as ElementalActor
	elemental.phase = 2 if clip.begins_with(ElementalActor.PHASE_TWO) else 1
	elemental.state = "rest" if clip=="rest" else "ready"
	elemental.clip = clip
	elemental.pose = int(pose)
	elemental.facing = facing
	for index in range(columns.size()):
		var at := elemental.global_position+CardinalFacing.screen_to_world(COLUMN_SPOTS[index%COLUMN_SPOTS.size()])
		var column := GroundEffect.leave(elemental,ElementalArtsEarth.COLUMN_EFFECT,Vector3(at.x,elemental.contact.ground_y(at.x,at.z),at.z))
		if column==null: continue
		column.set_physics_process(false)
		column.pose = int(columns[index])
		column.look.present(column)
		_columns.append(column)

## An animal's load unit of `clip` is held (it asks), or false after the wait.
func _held(animal: FirnhauerActor, clip: String) -> bool:
	var waiting := Time.get_ticks_msec()
	while not animal.want(clip) and Time.get_ticks_msec()-waiting<UNIT_WAIT_MSEC: await process_frame
	return animal.want(clip)

## Every layered figure of the world (the figure, an Elemental's hands, its columns, the herd) as the keys would show
## it: its FX layer without shadows or with them, its body or layer lifted by its own lift or not.
func _try(no_shadow: bool, lifted: bool) -> void:
	for node: Node in app.world_root.find_children("*","Node3D",true,false):
		var layered := node as LayeredFigure
		if layered==null: continue
		if layered.fx_look!=null:
			for material: ShaderMaterial in layered.fx_look.passes:
				var taking: Variant = NO_SHADOW_TWINS.find_key(material.shader)
				if no_shadow and NO_SHADOW_TWINS.has(material.shader): material.shader = NO_SHADOW_TWINS[material.shader]
				elif not no_shadow and taking!=null: material.shader = taking
		if layered.body_look!=null: layered.body_look.passes[0].set_shader_parameter("light_lift",_lift_of(layered) if lifted else 0.0)

## The lift tried on a figure: the one asked for, else its export's own, else the furthest its depth rule holds;
## of the last two the share asked for.
func _lift_of(layered: LayeredFigure) -> float:
	if lift_asked>0.0: return lift_asked
	if layered.runtime.has(CreatureLookProfile.LIGHT_LIFT_KEY): return float(layered.runtime[CreatureLookProfile.LIGHT_LIFT_KEY])*lift_share
	return _depth_rule(float(layered.runtime.body_radius_m))*lift_share

## A minute of the day in a file's name.
func _tag(minute: int) -> String:
	return "noon" if minute==NOON else ("night" if minute==NIGHT else "m%04d" % minute)

## The furthest lift at which a body of `radius` still sorts on its upright plane (dr_sprite_depth), in LIFT_STEP_M steps.
func _depth_rule(radius: float) -> float:
	return floorf(radius/CardinalFacing.VIEW_COS/LIFT_STEP_M+LIFT_STEP_SLACK)*LIFT_STEP_M

## The ground's levels round the figure (m): the lowest and the highest within GROUND_REACH body radii.
func _ground(radius: float) -> Dictionary:
	var contact: ActorContact = actor.get("contact")
	var at := actor.global_position
	var low := INF
	var high := -INF
	var step := radius*GROUND_REACH/float(GROUND_STEPS)
	for x in range(-GROUND_STEPS,GROUND_STEPS+1):
		for z in range(-GROUND_STEPS,GROUND_STEPS+1):
			var level := contact.ground_y(at.x+float(x)*step,at.z+float(z)*step)
			low = minf(low,level)
			high = maxf(high,level)
	return {"feet_y":at.y,"lowest_y":low,"highest_y":high,"reach_m":radius*GROUND_REACH}

func _zoom(size: float) -> void:
	app.zoom_target = size
	app.camera.size = size

func _frames(count: int) -> void:
	for i in range(count): await _frame()

## One game frame; an occluded window is drawn by hand (macOS skips it).
func _frame() -> void:
	await process_frame
	if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false,1.0/FPS)

func _mirror() -> void:
	var camera: Camera3D = app.camera
	eye.projection = camera.projection
	eye.size = camera.size
	eye.near = camera.near
	eye.far = camera.far
	eye.environment = camera.environment
	eye.attributes = camera.attributes
	eye.global_transform = Transform3D(camera.global_transform.basis,look_at_point+app.CAMERA_OFFSET)
