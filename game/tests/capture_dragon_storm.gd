extends SceneTree
## Stills of the Dragon-Storm's look (ults, Documentation/plan/ults.md) for
## the user's review, as the real lightning's stills were (user 2026-10-18):
## the head forming in its storm, roaring, rushing in four directions with
## its serpent's body and trail (its 3D build seen from the side, the front,
## three quarters and behind), biting shut, the impact after it (flash, dome,
## pillar, shockwave, cracks, the bolts rising from the cracks' ends, the
## chain to creatures near them, the smouldering burn) and a close-up, in the
## game's camera over a plain ground with the caster and Erzknackers for
## scale; with DRAGON_SEQUENCE set also the whole ult as frames on the world's
## beat for a moving review; with DRAGON_FRAMING set only the framing
## variants in the game's own camera (user 2026-10-20: the whole spell in the
## picture), f_<variant>_<moment>.png, and a line per still of how far the
## figure leaves the picture (DRAGON_FRAMING_SIZE: another zoom than the
## default, the picture's height in m). Presentation only: no world, no simulation, no
## particles (they need a world's Footfalls). Saves PNGs to the folder in the
## environment variable DRAGON_STILLS. Needs a window.

const FIGURE := "dragon_head"
## The caster reads about this tall (size rule: the Rifthollow frame of 3.4 m
## reads ~1.75 m) and the head is four caster heights (user 2026-10-20: five
## left it out of the picture).
const CASTER_READS_M := 1.75
const HEIGHTS := 4.0
const CAMERA_OFFSET := Vector3(22,22,22)
const CAMERA_SIZE := 24.0
const CLOSE_SIZE := 12.0
const SIZE := Vector2i(1600,900)
const GROUND := Color8(62,96,48)
const GROUND_DARK := Color8(46,74,40)
const CASTER_FRAME := "res://assets/runtime/characters/rifthollow/v6/animations/cast_charge_hold/%s/frame_00.png"
const CASTER_PIXEL := 3.4/192.0
const CASTER_FEET_ROW := 150.0
const TARGET_FRAME := "res://assets/runtime/creatures/erzknacker/v1/idle/%s/frame_00.png"
const TARGET_PIXEL := 0.0079
const TARGET_FEET_ROW := 212.0
## Ways in the world as the camera (looking from +x+y+z) shows them: the
## screen's right, toward the viewer, three quarters, away.
const RIGHT := Vector3(0.70710678,0.0,-0.70710678)
const TOWARD_VIEWER := Vector3(0.70710678,0.0,0.70710678)
const THREE_QUARTERS := Vector3(1.0,0.0,0.0)
const AWAY := Vector3(-0.70710678,0.0,-0.70710678)
## The octant names of the sprites' directions, counter-clockwise from east
## (north is -z).
const OCTANTS: Array[String] = ["east","north-east","north","north-west","west","south-west","south","south-east"]
const HAND := Vector3(0.0,1.0,0.0)
const FLY_M := 0.4
## Where things stand: the target this far ahead (m), a second creature for
## the chain beside it (m, along the screen), the head forming this far ahead
## and this high, rushing at this distance in the stills.
const TARGET_AT_M := 13.0
const SECOND_AT := Vector3(2.5,0.0,4.0)
const FORMING_AHEAD_M := 9.0
const FORMING_LIFT_M := 1.8
const RUSH_AT_M := 9.5
## The run's start values the stills follow: six rising bolts in the burst's
## radius (m), the first this long after the impact, then one every so often
## (s); the chain leaps from the second and fourth.
const RISE_COUNT := 6
const RISE_RADIUS_M := 3.5
const RISE_FROM_S := 0.3
const RISE_EVERY_S := 0.2
const CHAIN_FROM: Array[int] = [1,3]
## Beats timed for the cost of a rushing beat; a moment into the head's life
## for the stills (its sway and its snaking body show).
const BENCH_BEATS := 20
const LIFE_S := 0.7
## The moving review: its target this far (m) and its beats forming,
## rushing and after the impact.
const SEQ_TARGET_M := 17.0
## How far above the ground the camera looks (m): the head forms high.
const SEQ_LIFT_M := 3.0
const SEQ_FORMING_BEATS := 6
const SEQ_RUSH_BEATS := 9
const SEQ_IMPACT_BEATS := 30
## The spell's look values the stills follow: the world's light taken while
## it forms, the burn's radius (m) and time (s).
const STORM_DARK := 0.45
const BURN_RADIUS_M := 2.6
const BURN_S := 12.0
## The game's camera (App): its picture height at the default zoom (m) and
## where it looks (the figure's feet, this far screen-up of them).
const GAME_CAMERA_SIZE := 21.0
const GAME_FOCUS := Vector3(0.0,0.0,-1.0)
## Framing variants: the figure's height (caster heights), where it forms
## (BeastSpell: ahead and over the caster, shares of its height) and whether
## the camera draws back to show all of it.
const FRAMINGS := {
	"a_now":{"heights":5.0,"ahead":1.03,"lift":0.2,"draw_back":false},
	"b_smaller":{"heights":3.0,"ahead":1.03,"lift":0.2,"draw_back":false},
	"c_closer":{"heights":5.0,"ahead":0.4,"lift":0.0,"draw_back":false},
	"d_draw_back":{"heights":5.0,"ahead":1.03,"lift":0.2,"draw_back":true},
	"e_chosen":{"heights":4.0,"ahead":1.03,"lift":0.2,"draw_back":true},
}
## The framing's target: this far up the screen (m on the ground: the upper
## part of the picture, where a cursor may point), its share of the way
## rushed in the rush still; the bands stay in this long for a still (ms).
const FRAMING_TARGET_M := 12.0
const FRAMING_RUSH_SHARE := 0.7
const BANDS_HOLD_MS := 60000

var stills := ""
var world: Node3D
var camera: Camera3D
var figure: BeastFigure
var shown: Array[Node] = []
var environment_shown: Environment
var sun_shown: DirectionalLight3D

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	stills = OS.get_environment("DRAGON_STILLS")
	DisplayServer.window_set_size(SIZE)
	root.size = SIZE
	figure = BeastFigure.of(FIGURE)
	if figure==null:
		push_error("capture_dragon_storm: no figure %s" % FIGURE)
		quit(1)
		return
	_set_scene()
	if not OS.get_environment("DRAGON_FRAMING").is_empty():
		await _framing()
		quit(0)
		return
	var height := CASTER_READS_M*HEIGHTS
	var caster := Vector3.ZERO
	var forming_at := caster+RIGHT*FORMING_AHEAD_M+Vector3.UP*FORMING_LIFT_M

	# 1: forming in its storm, half (jaw shut) and whole (open); then the roar.
	for share: float in [0.45,1.0]:
		_stage(caster,RIGHT,TARGET_AT_M)
		var head := _held_head(forming_at,height,RIGHT)
		for beat in range(4):
			head._advance(FigureLightning.BEAT_S)
			head.show_forming(forming_at,RIGHT,share*float(beat+1)/4.0,_hand(caster,RIGHT),caster)
			head._jump()
		await _save("1_forming_%d.png" % roundi(share*100.0))
		if share>=1.0:
			# The world dims while it forms (WorldLightDip, the spell's storm_dark).
			var energy := sun_shown.light_energy
			var ambient := environment_shown.ambient_light_energy
			var colours := [sun_shown.light_color,environment_shown.ambient_light_color,environment_shown.background_color]
			var dip := WorldLightDip.new()
			dip._dips[&"capture"] = {"kept":1.0-STORM_DARK,"goal":1.0-STORM_DARK,"until_ms":0}
			dip.apply(environment_shown,sun_shown)
			dip.free()
			await _save("1_forming_dark.png")
			sun_shown.light_energy = energy
			environment_shown.ambient_light_energy = ambient
			sun_shown.light_color = colours[0]
			environment_shown.ambient_light_color = colours[1]
			environment_shown.background_color = colours[2]
		if share>=1.0:
			head.roar()
			head._advance(FigureLightning.BEAT_S)
			head._jump()
			await _save("1_roar.png")
		_clear()

	# 2: rushing low over the ground in four directions, its body and trail behind.
	var ways := {"2a_rush_side":RIGHT,"2b_rush_toward":TOWARD_VIEWER,"2c_rush_three_quarters":THREE_QUARTERS,"2d_rush_away":AWAY}
	for file: String in ways:
		var way: Vector3 = ways[file]
		var head := _rush(caster,way,height)
		if file=="2a_rush_side": _bench(head)
		await _save(file+".png")
		if file=="2c_rush_three_quarters":
			_look(head.anchor+Vector3.UP*3.5-way*2.0,CLOSE_SIZE)
			await _save("5_closeup.png")
		_clear()

	# 3: the bite at the target: it dives and shuts in two stepped beats,
	# drawing itself into the bite in the second.
	var target := caster+RIGHT*TARGET_AT_M
	for age: float in [0.0,0.1]:
		_stage(caster,RIGHT,TARGET_AT_M)
		var biting := _arrived(target,height,RIGHT)
		biting.bite()
		biting._bite_age = age
		biting._jump()
		await _save("3_bite_%d.png" % roundi(age*100.0))
		_clear()

	# 4: the impact: the flash, dome and pillar (beat 0), dark with the
	# shockwave (beat 1), the new flash with the cracks (beat 2), the bolts
	# rising and the chain leaping (0.7 s), the burn smouldering (3 s).
	for age: float in [0.0,0.1,0.2,0.7,3.0]:
		_stage(caster,RIGHT,TARGET_AT_M)
		var arrived := _arrived(target,height,RIGHT)
		var bite := arrived.bite_point()
		shown.erase(arrived)
		arrived.free()
		var spots := _spots(target,RIGHT)
		var burst := _impact(bite,spots)
		burst._age = age
		burst._jump()
		var burn := BurnMark.at(world,target,BURN_RADIUS_M,BURN_S)
		burn.set_process(false)
		burn._process(age)
		shown.append(burn)
		if age>RISE_FROM_S and age<1.0:
			for index in range(3): _held(burst.rise(spots[index]),0.1*float(2-index))
			var leap_from: Vector3 = spots[CHAIN_FROM[0]]+Vector3.UP*1.2
			_held(burst.chain(leap_from,target+Vector3.UP*0.8),0.0)
			_held(burst.chain(target+Vector3.UP*0.8,target+_screen(SECOND_AT)+Vector3.UP*0.8),0.0)
		await _save("4_impact_%d.png" % roundi(age*100.0))
		_clear()
	if not OS.get_environment("DRAGON_SEQUENCE").is_empty(): await _sequence(caster,height)
	quit(0)

## Each framing variant in the game's camera, facing up the screen (the
## worst case: the figure stands up the picture): formed, rushing at a target
## in the picture's upper part, biting it.
func _framing() -> void:
	var caster := Vector3.ZERO
	var way := AWAY
	var target := caster+way*FRAMING_TARGET_M
	var zoom := float(OS.get_environment("DRAGON_FRAMING_SIZE")) if OS.get_environment("DRAGON_FRAMING_SIZE").is_valid_float() else GAME_CAMERA_SIZE
	for variant: String in FRAMINGS:
		var framing: Dictionary = FRAMINGS[variant]
		var height := CASTER_READS_M*float(framing.heights)
		var forming_at := caster+way*height*float(framing.ahead)+Vector3.UP*height*float(framing.lift)
		for moment: String in ["forming","rush","bite"]:
			_stage(caster,way,FRAMING_TARGET_M)
			var head: FigureLightning
			match moment:
				"forming":
					head = _held_head(forming_at,height,way)
					head.show_forming(forming_at,way,1.0,_hand(caster,way),caster)
					head._jump()
				"rush":
					head = _rush_from(caster,way,height,forming_at,target+Vector3.UP*FLY_M-way*0.6,FRAMING_RUSH_SHARE)
				"bite":
					head = _arrived(target,height,way)
					head.bite()
					head._bite_age = FigureLightning.BEAT_S
					head._jump()
			var points: Array[Vector3] = _figure_corners(head)
			points.append_array([caster,caster+Vector3.UP*CASTER_READS_M,target])
			var focus := caster+GAME_FOCUS
			var size := zoom
			var visible := 1.0
			if bool(framing.draw_back):
				# The game's own framing (UltFraming) between the cinema bands.
				visible = 1.0-2.0*UltCinema.BAR_SHARE
				_bands(true)
				var fit := UltFraming.keep(PackedVector3Array(points),zoom,_camera_axis(Vector3.RIGHT),_camera_axis(Vector3.UP),focus,float(SIZE.x)/float(SIZE.y),visible)
				focus += fit[1]
				size = fit[0]
			_look(focus,size)
			print("capture_dragon_storm: %s %s: camera %.1f m, the figure leaves the picture by %.1f m" % [variant,moment,size,_outside(points,visible)])
			await _save("f_%s_%s.png" % [variant,moment])
			_bands(false)
			_clear()

## A head rushing from `from` to `to` (the caster at `caster` facing `way`),
## `share` of the way flown, its body behind it back to the hand.
func _rush_from(caster: Vector3, way: Vector3, height: float, from: Vector3, to: Vector3, share: float) -> FigureLightning:
	var head := _held_head(from,height,way)
	head._age = LIFE_S
	var trail := PackedVector3Array()
	var ground := PackedFloat32Array()
	for step in range(12):
		var along := share*float(step+1)/12.0
		var at := from.lerp(to,along)
		at.y = lerpf(from.y,to.y,minf(along*2.0,1.0))
		trail.insert(0,at)
		ground.insert(0,0.0)
		var back := trail.duplicate()
		back.append(_hand(caster,way))
		var under := ground.duplicate()
		under.append(0.0)
		head._advance(FigureLightning.BEAT_S*0.5)
		head.show_rush(at,way,Vector3(at.x,0.0,at.z),back,under)
	_bright(head)
	return head

## The corners of the box round the figure's lines as `head` stands (world;
## its storm's sky bolts and the burst's pillar reach into the sky on purpose).
func _figure_corners(head: FigureLightning) -> Array[Vector3]:
	var low := Vector3.INF
	var high := -Vector3.INF
	for line: PackedVector3Array in head.figure.lines:
		for point: Vector3 in line:
			low = low.min(point)
			high = high.max(point)
	var frame := FigureLightning.axes(head.heading,head.size_m)
	var corners: Array[Vector3] = []
	for corner in range(8):
		var point := Vector3(high.x if corner&1 else low.x,high.y if corner&2 else low.y,high.z if corner&4 else low.z)
		corners.append(head.anchor+FigureLightning._local(frame,head._alive(point)))
	return corners

## The cinema bands in (as an ult's moment shows them) or gone.
func _bands(shown_in: bool) -> void:
	var cinema := UltCinema.of(world)
	if cinema==null: return
	cinema._share = 1.0 if shown_in else 0.0
	cinema._goal = cinema._share
	cinema._until_ms = Time.get_ticks_msec()+BANDS_HOLD_MS
	cinema._draw_bands()

## How far the farthest of `points` lies outside the camera's picture (m, 0
## inside), `visible` of its height shown (between the cinema bands).
func _outside(points: Array[Vector3], visible: float) -> float:
	var right := camera.global_basis.x
	var up := camera.global_basis.y
	var half := Vector2(camera.size*float(SIZE.x)/float(SIZE.y),camera.size*visible)*0.5
	var focus := camera.global_position-CAMERA_OFFSET
	var worst := 0.0
	for point: Vector3 in points:
		var on := Vector2((point-focus).dot(right),(point-focus).dot(up))
		worst = maxf(worst,maxf(absf(on.x)-half.x,absf(on.y)-half.y))
	return worst

## The game camera's axis `axis` (its right or its up) in the world.
func _camera_axis(axis: Vector3) -> Vector3:
	return Basis.looking_at(-CAMERA_OFFSET,Vector3.UP)*axis

## The whole ult as frames on the world's beat (seq_NN.png): forming in its
## storm (the jaw opening), the roar, rushing at the target with its body and
## trail, biting shut, the impact, the bolts rising from the cracks' ends and
## the chain leaping, the burn smouldering. Times are the build's start
## values (forming 0.6 s), presentation only.
func _sequence(caster: Vector3, height: float) -> void:
	var way := THREE_QUARTERS
	var target := caster+way*SEQ_TARGET_M
	_stage(caster,way,SEQ_TARGET_M)
	_look(caster+way*SEQ_TARGET_M*0.5+Vector3.UP*SEQ_LIFT_M,CAMERA_SIZE)
	var frame := 0
	var forming_at := caster+way*FORMING_AHEAD_M+Vector3.UP*FORMING_LIFT_M
	var head := _held_head(forming_at,height,way)
	for beat in range(SEQ_FORMING_BEATS):
		head._advance(FigureLightning.BEAT_S)
		head.show_forming(forming_at,way,float(beat+1)/SEQ_FORMING_BEATS,_hand(caster,way),caster)
		head._jump()
		frame = await _frame(frame)
	head.roar()
	for beat in range(FigureLightning.ROAR_BEATS):
		head._advance(FigureLightning.BEAT_S)
		head._jump()
		frame = await _frame(frame)
	var end := target+Vector3.UP*FLY_M-way*0.6
	var trail := PackedVector3Array()
	var ground := PackedFloat32Array()
	for beat in range(SEQ_RUSH_BEATS):
		head._advance(FigureLightning.BEAT_S)
		var share := float(beat+1)/SEQ_RUSH_BEATS
		var at := forming_at.lerp(end,share)
		at.y = lerpf(forming_at.y,end.y,minf(share*2.0,1.0))
		trail.insert(0,at)
		ground.insert(0,0.0)
		var back := trail.duplicate()
		back.append(_hand(caster,way))
		var under := ground.duplicate()
		under.append(0.0)
		head.show_rush(at,way,Vector3(at.x,0.0,at.z),back,under)
		head._jump()
		frame = await _frame(frame)
	head.bite()
	for beat in range(FigureLightning.BITE_BEATS):
		head._advance(FigureLightning.BEAT_S)
		head._jump()
		frame = await _frame(frame)
	var bite := head.bite_point()
	head.release()
	var spots := _spots(target,way)
	var burst := _impact(bite,spots)
	var strikes: Array[SpellLightning] = []
	var second := target+_screen(SECOND_AT)
	for beat in range(SEQ_IMPACT_BEATS):
		burst._age = float(beat)*FigureLightning.BEAT_S
		burst._beat_left = 0.0
		burst._jump()
		head._advance(FigureLightning.BEAT_S)
		head._jump()
		var due := 0 if burst._age<RISE_FROM_S else floori((burst._age-RISE_FROM_S)/RISE_EVERY_S+0.001)+1
		while strikes.size()<mini(due,RISE_COUNT) and _rises(strikes)<RISE_COUNT:
			var index := _rises(strikes)
			var bolt := burst.rise(spots[index])
			bolt.set_meta("rise",true)
			strikes.append(bolt)
			if index in CHAIN_FROM:
				strikes.append(burst.chain(spots[index]+Vector3.UP*1.2,target+Vector3.UP*0.8))
				strikes.append(burst.chain(target+Vector3.UP*0.8,second+Vector3.UP*0.8))
		for bolt: SpellLightning in strikes:
			if not bolt.is_inside_tree() or not bolt.visible: continue
			bolt.set_process(false)
			bolt._left -= FigureLightning.BEAT_S
			if bolt._left<=0.0:
				bolt.visible = false
				continue
			bolt._beat_left = 0.0
			bolt._jump()
		frame = await _frame(frame)
	for bolt: SpellLightning in strikes: shown.append(bolt)
	_clear()

func _rises(strikes: Array[SpellLightning]) -> int:
	var count := 0
	for bolt: SpellLightning in strikes:
		if bolt.has_meta("rise"): count += 1
	return count

func _frame(frame: int) -> int:
	await _save("seq_%02d.png" % frame)
	return frame+1

func _set_scene() -> void:
	world = Node3D.new()
	root.add_child(world)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	world.add_child(camera)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment_shown = environment.environment
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = GROUND_DARK
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(0.55,0.55,0.6)
	world.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 0.7
	sun_shown = sun
	world.add_child(sun)
	sun.look_at_from_position(Vector3(4,10,6),Vector3.ZERO,Vector3.UP)
	_ground(Vector3.ZERO,90.0,GROUND)
	for patch in range(11):
		_ground(Vector3(-18.0+patch*4.3,0.01,9.0-patch*2.7),2.2,GROUND_DARK)

## A screen offset (x right, z toward the viewer) as a world way.
func _screen(offset: Vector3) -> Vector3:
	return RIGHT*offset.x+TOWARD_VIEWER*offset.z

## The caster at `at` facing `way`, two Erzknackers ahead of it (`ahead` m,
## the second beside the first), the camera on them.
func _stage(at: Vector3, way: Vector3, ahead: float) -> void:
	_sprite(CASTER_FRAME % _octant(way),CASTER_PIXEL,at,Vector2(0.0,CASTER_FEET_ROW-96.0))
	_sprite(TARGET_FRAME % _octant(-way),TARGET_PIXEL,at+way*ahead,Vector2(0.0,TARGET_FEET_ROW-128.0))
	_sprite(TARGET_FRAME % _octant(-way),TARGET_PIXEL,at+way*ahead+_screen(SECOND_AT),Vector2(0.0,TARGET_FEET_ROW-128.0))
	_look(at+way*5.5+Vector3.UP*SEQ_LIFT_M,CAMERA_SIZE)

## A head of its own at `at` facing `way`, its clock driven here.
func _held_head(at: Vector3, height: float, way: Vector3) -> FigureLightning:
	var head := FigureLightning.forming_at(world,figure,height,at,way)
	head.set_process(false)
	shown.append(head)
	return head

## A head rushing along `way` from the caster at `caster`: it flew from where
## it formed, laying its trail, its body behind it back to the hand.
func _rush(caster: Vector3, way: Vector3, height: float) -> FigureLightning:
	_stage(caster,way,TARGET_AT_M)
	var from := caster+way*FORMING_AHEAD_M*0.6+Vector3.UP*FORMING_LIFT_M
	var to := caster+way*RUSH_AT_M+Vector3.UP*FLY_M
	var side := way.cross(Vector3.UP).normalized()
	var head := _held_head(from,height,way)
	head._age = LIFE_S
	var trail := PackedVector3Array()
	var ground := PackedFloat32Array()
	for step in range(12):
		var share := float(step+1)/12.0
		var at := from.lerp(to,share)+side*sin(PI*share)*0.8
		at.y = lerpf(from.y,to.y,minf(share*2.0,1.0))
		trail.insert(0,at)
		ground.insert(0,0.0)
		var back := trail.duplicate()
		back.append(_hand(caster,way))
		var under := ground.duplicate()
		under.append(0.0)
		head._advance(FigureLightning.BEAT_S*0.5)
		head.show_rush(at,way,Vector3(at.x,0.0,at.z),back,under)
	_bright(head)
	return head

## A head arrived at `target` along `way`, still.
func _arrived(target: Vector3, height: float, way: Vector3) -> FigureLightning:
	var at := target+Vector3.UP*FLY_M-way*0.6
	var head := _held_head(at,height,way)
	head.show_rush(at,way,Vector3(at.x,0.0,at.z),PackedVector3Array(),PackedFloat32Array())
	return head

## The impact at `bite` over flat ground, its cracks running to `spots`, still.
func _impact(bite: Vector3, spots: PackedVector3Array) -> BeastBurst:
	var burst := BeastBurst.at(world,bite,0.0,RISE_RADIUS_M,spots)
	burst.set_process(false)
	shown.append(burst)
	return burst

## The rising bolts' spots round `target` (the run's sunflower pattern, turned
## by its heading).
func _spots(target: Vector3, way: Vector3) -> PackedVector3Array:
	var spots := PackedVector3Array()
	for index in range(RISE_COUNT):
		spots.append(target+way.rotated(Vector3.UP,float(index)*2.39996323)*RISE_RADIUS_M*sqrt((float(index)+0.5)/RISE_COUNT))
	return spots

## A strike shown `age` s into its life, still.
func _held(bolt: SpellLightning, age: float) -> void:
	bolt.set_process(false)
	bolt._left = SpellLightning.STRIKE_SECONDS-age
	bolt._beat_left = 0.0
	bolt._jump()
	shown.append(bolt)

## What a rushing beat costs on this machine (the build is on the main thread).
func _bench(head: FigureLightning) -> void:
	var started := Time.get_ticks_usec()
	for beat in range(BENCH_BEATS): head._jump()
	var head_vertices: int = head.mesh.surface_get_array_len(Mesh.ARRAY_VERTEX) if head.mesh!=null else 0
	var body_vertices: int = head._body.mesh.surface_get_array_len(Mesh.ARRAY_VERTEX) if head._body.mesh!=null else 0
	print("capture_dragon_storm: a rush beat: %d head + %d body vertices, %.2f ms" % [head_vertices,body_vertices,float(Time.get_ticks_usec()-started)/BENCH_BEATS/1000.0])
	_bright(head)

## The still shows a bright beat (a rushing head is dim on a few).
func _bright(head: FigureLightning) -> void:
	head._jump()
	for retry in range(BENCH_BEATS):
		if head._shade>=1.0: break
		head._jump()

## The caster's hand facing `way`.
func _hand(caster: Vector3, way: Vector3) -> Vector3:
	return caster+HAND+way*0.35

## The sprite direction of the world way `way`.
func _octant(way: Vector3) -> String:
	var angle := atan2(-way.z,way.x)
	return OCTANTS[posmod(roundi(angle/(PI*0.25)),8)]

func _look(at: Vector3, size: float) -> void:
	camera.size = size
	camera.look_at_from_position(at+CAMERA_OFFSET,at,Vector3.UP)

func _clear() -> void:
	for node: Node in shown:
		if is_instance_valid(node): node.queue_free()
	shown.clear()

func _ground(at: Vector3, size: float, colour: Color) -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(size,size)
	ground.mesh = plane
	var soil := StandardMaterial3D.new()
	soil.albedo_color = colour
	ground.material_override = soil
	ground.position = at
	world.add_child(ground)

func _sprite(path: String, pixel: float, at: Vector3, offset: Vector2) -> void:
	var texture := load(path) as Texture2D
	if texture==null:
		push_warning("capture_dragon_storm: no frame %s" % path)
		return
	var sprite := Sprite3D.new()
	sprite.texture = texture
	sprite.pixel_size = pixel
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = false
	sprite.offset = offset
	sprite.position = at
	world.add_child(sprite)
	shown.append(sprite)

func _save(file: String) -> void:
	for wait in range(3): await process_frame
	await RenderingServer.frame_post_draw
	if stills.is_empty(): return
	root.get_viewport().get_texture().get_image().save_png(stills.path_join(file))
