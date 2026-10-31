extends SceneTree
## The fish's swimming body (fish F2, creatures.md §8.1c; user 2026-10-24/25),
## headless in the real app on SwimStage (a lake 2 m deep, a basin with a
## ramp up to wading water), its mind replaced by wishes set each tick:
##   * every form of every kind is dressed and swims (FishSwim on its
##     export's swim table, its kind in kinds.json and fish.json);
##   * each band holds its share of the water column (surface, middle,
##     bottom), resting lies just over the bed;
##   * its poses change on the world's 100 ms beat, it glides at its clip's
##     pace, turns an octant per turn clip and never leaves the water: at the
##     bank it takes no stroke on; a sprinting Frosthecht looks as far ahead
##     as it needs to stop and is never stranded;
##   * up a ramp into wading water its belly stays clear of the bed and its
##     back breaks the surface;
##   * it dives under a swimming player, never shoving into it; head-on at a
##     body standing in water too shallow to dive under it turns away and
##     never closes past the body's edge;
##   * a jumper leaps its arc, its belly one body length over the surface
##     and no higher (regression: the first tick in the air rose without
##     gravity), leaving and entering the water with a splash each; a fish
##     of another kind does not leap; at a flat bank closer than its whole
##     leap it does not leap, just beyond its leap ends with its snout in the
##     water; it does not leap over a dry strip between two waters nor toward
##     a body within its reach of its way, and where the water is gone under it in
##     flight it falls to the ground instead of diving into the air
##     (regressions, user 2026-10-29);
##   * on dry ground it is stranded and still;
##   * a fish freed frees its swim and its leap (regression, Codex
##     2026-10-29: the two held each other);
##   * two points of one 0.5 m terrain column on either side of an edge under
##     water: its kept surface does not carry the deep side's bed over to the
##     shallow side (regression, Codex 2026-10-26);
##   * its look (F5): the water's colour by its depth and its pixels below
##     FishLook.LIMIT_M cut (the shader parameters of every pass), a glowing
##     form's light dimmed by the share and dark below the limit, of a school
##     only the first member's, all of them in the one budget of effect
##     lights (EffectLights.MAX_LIGHTS at most), the next one's when the
##     first is gone (regression); a leap's splash and a ripple are wired.
##
## Run with `--fixed-fps 30` (one physics tick per frame).

const STAGE_APP := "res://tests/fixtures/swim_stage_app.gd"
const STAGE := "res://tests/fixtures/swim_stage.gd"
const WAIT_FRAMES := 4000
const WAIT_MSEC := 90000
const QUIET_FRAMES := 30
const QUIET_MSEC := 600
## The physics rate (project.godot physics/common; PhysicsRate).
const FPS := 30
## The kinds the checks use: one of each band, a resting one, a jumper and
## one big enough to wade with its back out on the ramp.
const SURFACE_KIND := "fish_rudd"
const MIDDLE_KIND := "fish_trout"
const BOTTOM_KIND := "fish_wels"
const WADER_KIND := "fish_carp"
## The fastest sprinter (the Frosthecht, 4.8 m/s).
const SPRINTER_KIND := "fish_pike"
## Ticks a fish is given (10 s, 15 s, 3 s, 2 s) to settle into its band, to
## swim across the lake, to evade, to leap.
const SETTLE_TICKS := 10*FPS
const SWIM_TICKS := 15*FPS
const EVADE_TICKS := 3*FPS
const LEAP_TICKS := 2*FPS
## Ticks a fish is given (2 s, 10 s) to turn to its way while hovering, and
## to meet a body head-on.
const TURN_TICKS := 2*FPS
const HEAD_ON_TICKS := 10*FPS
## Tolerances: a height (m), a pace's share, ticks of a beat (the 100 ms beat
## one tick either side).
const HEIGHT_TOLERANCE := 0.03
const PACE_SHARE := 0.15
const BEAT_TICKS := Vector2i(2,4)
## The beat (ms) and the world's water level on the stage.
const BEAT_MS := 100.0
const SURFACE := 0.0
## How high a jump's belly must come (share of a body length); a jumper's
## depth when it is asked to leap (m).
const LEAP_SHARE := 0.9
const LEAP_DEPTH := -0.2
## The bank is looked for in steps of this (m); the near spot lies this share
## of a whole leap from it, the far one this far beyond a whole leap (m).
const EDGE_STEP := 0.01
const NEAR_SHARE := 0.75
const LEAP_MARGIN := 0.05
## The leap's way (regressions): a dry strip this share of the way to where
## it comes down, its size along the way (wider than its way's reading step)
## and across it (m); a body this far
## past where its snout ends (m); the dry spot it is moved over in flight (m).
const DRY_SHARE := 0.5
const DRY_STRIP := Vector2(0.06,2.0)
const BODY_PAST := 0.3
const DRY_SPOT := Vector3(4.0,1.0,4.0)
## The wader starts this far into the basin along its shallowest step (m).
const WADE_FROM := 0.6
## The look's kinds (a glowing one, a glowing school), how deep its fish are
## held above and below the limit (m), the members of its school, the ticks
## for the look to show (0.5 s) and its tolerance.
const GLOW_KIND := "fish_trout"
const GLOW_SCHOOL_KIND := "fish_cave_tetra"
const SHALLOW_M := 0.5
const DEEP_M := 1.6
const SCHOOL_LIT := 3
const LOOK_TICKS := FPS/2
## Glowing fish past the effect lights' budget.
const BUDGET_EXTRA := 4
const LOOK_TOLERANCE := 0.02
## The edge under water: a block this high under the surface (m), its edge
## through the middle of a terrain column, the two points this far to either
## side of it (m).
const EDGE_UNDER_M := 0.05
const EDGE_BLOCK := Vector3(1.0,1.0,1.0)
const EDGE_SIDE := 0.1
## The sprinter starts this far east of the lake's west edge (m).
const SPRINT_FROM := 0.8
## The head-on fish starts this far north of the shelf, the bare mob stands
## this far onto it (m); the mob's radius and height (m).
const HEAD_ON_FROM := 2.0
const SHELF_IN := 0.25
const MOB_RADIUS := 0.3
const MOB_HEIGHT := 1.2

var checks := 0
var failures := 0
var app: Node
var _stage: GDScript

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	await _start()
	if failures==0:
		await _check_every_form()
		await _check_bands()
		await _check_stroke()
		await _check_bank_sprint()
		await _check_wading()
		await _check_evade()
		await _check_head_on()
		await _check_leap()
		await _check_leap_bank()
		await _check_leap_way()
		await _check_stranded()
		await _check_freed()
		await _check_column_edge()
		await _check_look()
	await _end()

func _start() -> void:
	_stage = load(STAGE)
	app = Node3D.new()
	app.set_script(load(STAGE_APP))
	root.add_child(app)
	await process_frame
	check(str(app.catalogue_root).begins_with("user://duskroot_test_runs"),"a test run never uses the player's worlds")
	app.begin()
	var waited := Time.get_ticks_msec()
	for frame in range(WAIT_FRAMES):
		await process_frame
		if app.started or Time.get_ticks_msec()-waited>WAIT_MSEC: break
	check(app.world_ready and app.started and app.world_root.get_script()==_stage,"the stage is open and play has started")
	_park_player()

func _end() -> void:
	if app!=null:
		for player: Node in app.find_children("*","AudioStreamPlayer",true,false)+app.find_children("*","AudioStreamPlayer3D",true,false):
			player.call("stop")
		app.queue_free()
	app = null
	_stage = null
	var quiet_from := Time.get_ticks_msec()
	var frame := 0
	while frame<QUIET_FRAMES or Time.get_ticks_msec()-quiet_from<QUIET_MSEC:
		frame += 1
		await process_frame
	print("FISH SWIM TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

# --- the checks -------------------------------------------------------------------

## Every form of every kind is dressed and swims.
func _check_every_form() -> void:
	var lake := SwimStage.lake_rect()
	var at = Vector3(lake.get_center().x,-1.0,lake.get_center().y)
	var dressed := 0
	var forms := 0
	for kind: String in _kinds():
		var first: Dictionary = Creature.library_of(Fish.root_of(kind,"")).get("data",{})
		for form: String in (first.get("forms",{}) as Dictionary):
			forms += 1
			var fish: Variant = _fish(kind,form,at)
			await physics_frame
			await physics_frame
			if fish!=null and fish.swim!=null and fish.visual.sprite_frames!=null and fish.visual.sprite_frames.has_animation(fish.shown_clip()+"_"+fish.facing): dressed += 1
			else: check(false,"%s %s is dressed and swims" % [kind,form])
			FishFixture.remove(fish)
	check(forms>0 and dressed==forms,"every form of every kind is dressed and swims (%d of %d)" % [dressed,forms])

## Each band holds its share of the water column; resting lies over the bed.
func _check_bands() -> void:
	var lake := SwimStage.lake_rect()
	var c := lake.get_center()
	var surface: Variant = _fish(SURFACE_KIND,"",Vector3(c.x-1.0,-1.0,c.y-1.0))
	var middle: Variant = _fish(MIDDLE_KIND,"",Vector3(c.x+1.0,-1.0,c.y-1.0))
	var bottom: Variant = _fish(BOTTOM_KIND,"",Vector3(c.x,-1.0,c.y+1.0))
	await _ticks(SETTLE_TICKS)
	for fish: Variant in [surface,middle,bottom]:
		var water = fish.swim.column(fish.global_position)
		var want = fish.swim.band_y(water,FishSwim.BAND_MIDDLE)
		var band: Array = Fish.band_of(str(fish.traits.band))
		check(absf(fish.global_position.y-want)<=HEIGHT_TOLERANCE,"%s keeps to the %s band (y %.3f, wanted %.3f)" % [fish.kind,fish.traits.band,fish.global_position.y,want])
		var share = (water.x-fish.global_position.y)/(water.x-water.y)
		check(share>=float(band[0])-0.05 and share<=float(band[1])+0.05,"%s swims at %.2f of the column, inside its band %s" % [fish.kind,share,band])
	bottom.wanted_mode = FishSwim.REST
	await _ticks(SETTLE_TICKS/2)
	var bed = bottom.swim.column(bottom.global_position).y
	check(bottom.shown_clip()==FishSwim.REST and absf(bottom.global_position.y-(bed+bottom.swim.belly()+FishSwim.BELLY_CLEARANCE))<=HEIGHT_TOLERANCE,"resting, %s lies just over the bed (y %.3f)" % [bottom.kind,bottom.global_position.y])
	for fish: Variant in [surface,middle,bottom]: FishFixture.remove(fish)

## Swimming east across the lake: poses on the beat, the clip's pace, turns an
## octant per turn clip, at the bank no stroke on and never out of the water.
func _check_stroke() -> void:
	var lake := SwimStage.lake_rect()
	var fish: Variant = _fish(MIDDLE_KIND,"",Vector3(lake.position.x+0.6,-1.0,lake.get_center().y))
	fish.wanted_mode = FishSwim.SWIM
	fish.wanted_way = Vector3.RIGHT
	var turned := 0
	var turns_clean := true
	var facing = fish.facing
	var last_change := -1
	var last_pose := -1
	var last_clip := ""
	var beats_clean := true
	var swim_m := 0.0
	var swim_ticks := 0
	var always_in := true
	var blocked := false
	await physics_frame
	for tick in range(SWIM_TICKS):
		var before = fish.global_position
		await physics_frame
		if fish.facing!=facing:
			turned += 1
			if absi(OctantFacing.steps(facing,fish.facing))!=1: turns_clean = false
			facing = fish.facing
		if fish.shown_clip()==last_clip and fish.swim.loops.pose!=last_pose:
			if last_change>=0 and (tick-last_change<BEAT_TICKS.x or tick-last_change>BEAT_TICKS.y): beats_clean = false
			last_change = tick
		elif fish.shown_clip()!=last_clip: last_change = tick
		last_pose = fish.swim.loops.pose
		last_clip = fish.shown_clip()
		if fish.shown_clip()==FishSwim.SWIM and not fish.swim.blocked:
			swim_m += Vector2(fish.global_position.x-before.x,fish.global_position.z-before.z).length()
			swim_ticks += 1
		if not fish.swim.takes(fish.global_position) or not lake.has_point(Vector2(fish.global_position.x,fish.global_position.z)): always_in = false
		if fish.swim.blocked: blocked = true
	check(turned>=1 and turns_clean,"it turns toward its way an octant per turn clip (%d turns)" % turned)
	check(beats_clean,"its poses change on the world's beat")
	var pace := swim_m/(float(swim_ticks)/FPS) if swim_ticks>0 else 0.0
	check(swim_ticks>FPS and absf(pace-fish.swim.pace_of(FishSwim.SWIM))<=fish.swim.pace_of(FishSwim.SWIM)*PACE_SHARE,"it glides at its swim clip's pace (%.2f m/s, clip %.2f)" % [pace,fish.swim.pace_of(FishSwim.SWIM)])
	check(blocked and always_in,"at the bank it takes no stroke on and never leaves the water (%s)" % fish.global_position)
	FishFixture.remove(fish)

## A Frosthecht sprinting east across the lake: it looks as far ahead as it
## needs to stop, is never stranded and its snout never leaves the water.
func _check_bank_sprint() -> void:
	var lake := SwimStage.lake_rect()
	var fish: Variant = _fish(SPRINTER_KIND,"",Vector3(lake.position.x+SPRINT_FROM,-1.0,lake.get_center().y))
	fish.wanted_way = Vector3.RIGHT
	await _ticks(TURN_TICKS)
	fish.wanted_mode = FishSwim.SPRINT
	var noted := [0]
	fish.swim.stranded.connect(func(_at: Vector3) -> void: noted[0] += 1)
	var fastest := 0.0
	var always_in := true
	for tick in range(SWIM_TICKS):
		await physics_frame
		fastest = maxf(fastest,Vector2(fish.velocity.x,fish.velocity.z).length())
		var snout = fish.global_position+fish.swim.forward()*fish.swim.length()*0.5
		if not fish.swim.takes(snout) or not lake.has_point(Vector2(snout.x,snout.z)): always_in = false
	check(fastest>fish.swim.pace_of(FishSwim.SWIM),"the Frosthecht sprints at the bank (%.2f m/s)" % fastest)
	check(always_in and noted[0]==0 and not fish.swim.aground and fish.swim.blocked,"it stops in time: never stranded, its snout never out of the water (%s)" % fish.global_position)
	FishFixture.remove(fish)

## Up the basin's ramp into wading water: belly clear of the bed, at the
## water's end no stroke on; along its shallowest step the back breaks the
## surface.
func _check_wading() -> void:
	var basin := SwimStage.basin_rect()
	var deep := Vector3(basin.position.x+float(SwimStage.RAMP+2)*TerrainEdits.COLUMN_METRES,-1.0,basin.get_center().y)
	var fish: Variant = _fish(WADER_KIND,"",deep)
	fish.wanted_mode = FishSwim.SWIM
	fish.wanted_way = Vector3.LEFT
	var worst := INF
	var worst_at := Vector3.ZERO
	for tick in range(SWIM_TICKS):
		await physics_frame
		var water = fish.swim.column(fish.global_position)
		if is_nan(water.x): continue
		var gap = fish.global_position.y-fish.swim.belly()-water.y
		if gap<worst:
			worst = gap
			worst_at = fish.global_position
	check(worst>=FishSwim.BELLY_CLEARANCE-HEIGHT_TOLERANCE,"up the ramp its belly stays clear of the bed (least gap %.3f m at %s)" % [worst,worst_at])
	check(fish.global_position.x>=basin.position.x and fish.swim.blocked,"where the water ends it takes no stroke on (%s)" % fish.global_position)
	FishFixture.remove(fish)
	# Along the ramp's shallowest step (its belly just clears the bed there).
	var shallow := Vector3(basin.position.x+TerrainEdits.COLUMN_METRES*0.5,0.0,basin.position.y+WADE_FROM)
	var wader: Variant = _fish(WADER_KIND,"",shallow)
	wader.wanted_mode = FishSwim.SWIM
	wader.wanted_way = Vector3.BACK
	var surfaced := [0]
	wader.swim.broke_surface.connect(func(_at: Vector3) -> void: surfaced[0] += 1)
	var back_out := false
	worst = INF
	for tick in range(SWIM_TICKS/2):
		await physics_frame
		var water = wader.swim.column(wader.global_position)
		if is_nan(water.x): continue
		worst = minf(worst,wader.global_position.y-wader.swim.belly()-water.y)
		if wader.global_position.y+wader.swim.back()>water.x: back_out = true
	check(back_out and surfaced[0]>0,"in wading water its back breaks the surface (%d ripples)" % surfaced[0])
	check(worst>=FishSwim.BELLY_CLEARANCE-HEIGHT_TOLERANCE,"there its belly stays clear of the bed (least gap %.3f m)" % worst)
	FishFixture.remove(wader)

## A swimming player: the fish dives under it, never into it.
func _check_evade() -> void:
	var lake := SwimStage.lake_rect()
	var c := lake.get_center()
	app.player.global_position = Vector3(c.x,SURFACE,c.y)
	await _ticks(EVADE_TICKS)
	var feet: float = app.player.global_position.y
	check(app.player.swim.active,"the player swims in the lake (feet %.2f)" % feet)
	var fish: Variant = _fish(MIDDLE_KIND,"",Vector3(c.x+0.4,feet,c.y))
	await _ticks(EVADE_TICKS)
	var under = feet-FishSwim.EVADE_GAP-fish.swim.back()
	check(fish.global_position.y<=under+HEIGHT_TOLERANCE,"it dives under the swimming player (y %.3f, feet %.3f)" % [fish.global_position.y,feet])
	FishFixture.remove(fish)
	_park_player()

## Head-on at a bare mob standing on the basin's shelf (water too shallow to
## dive under): it turns away and never closes past the mob's edge.
func _check_head_on() -> void:
	var shelf := SwimStage.shelf_rect()
	var fish: Variant = _fish(MIDDLE_KIND,"",Vector3(shelf.get_center().x,-1.0,shelf.position.y-HEAD_ON_FROM))
	fish.wanted_way = Vector3.BACK
	await _ticks(TURN_TICKS)
	var heading = fish.swim.forward()
	var spot := Vector3(fish.global_position.x,SURFACE,shelf.position.y+SHELF_IN)
	var bed = fish.swim.column(spot).y
	check(heading.is_equal_approx(Vector3.BACK) and fish.swim.takes(spot) and bed>fish.swim.column(fish.global_position).y,"it faces a mob on the shelf, in shallower water than its own (bed %.2f m)" % bed)
	var mob := _bare_mob(Vector3(spot.x,bed,spot.z))
	fish.wanted_mode = FishSwim.SWIM
	fish.wanted_way = heading
	var nearest := INF
	var turned := false
	for tick in range(HEAD_ON_TICKS):
		await physics_frame
		nearest = minf(nearest,Vector2(fish.global_position.x-spot.x,fish.global_position.z-spot.z).length())
		if not fish.swim.forward().is_equal_approx(heading): turned = true
	var edge = MOB_RADIUS+fish.swim.length()*0.5
	check(turned and nearest<=fish.swim.length()+MOB_RADIUS,"head-on it comes within its reach and turns away (nearest %.3f m)" % nearest)
	check(nearest>=edge-HEIGHT_TOLERANCE,"it never closes past the mob's edge (nearest %.3f m, edge %.3f m)" % [nearest,edge])
	mob.queue_free()
	FishFixture.remove(fish)

## A jumper leaps its arc with a splash out and in; another kind does not.
func _check_leap() -> void:
	var lake := SwimStage.lake_rect()
	var c := lake.get_center()
	var fish: Variant = _fish(MIDDLE_KIND,"",Vector3(c.x-1.0,LEAP_DEPTH,c.y))
	fish.wanted_mode = FishSwim.SWIM
	await _ticks(2)
	var events := {"out":-1,"in":-1}
	fish.swim.left_water.connect(func(_at: Vector3) -> void: events.out = Engine.get_physics_frames())
	fish.swim.entered_water.connect(func(_at: Vector3) -> void: events["in"] = Engine.get_physics_frames())
	check(fish.swim.leap(),"near the surface a jumper may leap")
	var top := -INF
	var poses := {}
	for tick in range(LEAP_TICKS):
		await physics_frame
		top = maxf(top,fish.global_position.y-fish.swim.belly())
		if fish.shown_clip()==FishSwim.JUMP_CLIP: poses[fish.visual.frame] = true
	var air := float(int(events["in"])-int(events.out))/FPS
	check(int(events.out)>=0 and int(events["in"])>int(events.out),"it leaves the water and comes back into it (a splash each)")
	check(top>=SURFACE+fish.swim.length()*LEAP_SHARE,"its belly comes one body length over the surface (%.3f m)" % top)
	check(top<=SURFACE+fish.swim.length()*FishSwim.JUMP_LENGTHS+HEIGHT_TOLERANCE,"and no higher (%.3f m, body %.3f m)" % [top,fish.swim.length()])
	check(absf(air-fish.swim.leaping.air_seconds())<=2.0/FPS,"its time in the air is its arc's (%.2f s, %.2f s)" % [air,fish.swim.leaping.air_seconds()])
	check(poses.size()>=4 and fish.swim.jump==FishSwim.Jump.NONE,"it shows its jump's phases and swims on (poses %s)" % [poses.keys()])
	FishFixture.remove(fish)
	var other: Variant = _fish(BOTTOM_KIND,"",Vector3(c.x+1.0,LEAP_DEPTH,c.y))
	await _ticks(2)
	check(not other.swim.leap(),"a fish of a kind that does not leap does not")
	FishFixture.remove(other)

## A jumper facing the lake's flat east bank: closer than its whole leap it
## does not leap; just beyond, its leap ends with its snout in the water.
func _check_leap_bank() -> void:
	var lake := SwimStage.lake_rect()
	var z := lake.get_center().y
	var fish: Variant = _fish(MIDDLE_KIND,"",Vector3(lake.get_center().x,LEAP_DEPTH,z))
	fish.wanted_way = Vector3.RIGHT
	await _ticks(TURN_TICKS)
	var edge = lake.get_center().x
	while fish.swim.takes(Vector3(edge+EDGE_STEP,SURFACE,z)): edge += EDGE_STEP
	var reach = fish.swim.jump_travel()+fish.swim.length()*0.5
	fish.global_position = Vector3(edge-reach*NEAR_SHARE,LEAP_DEPTH,z)
	await physics_frame
	check(fish.swim.forward().is_equal_approx(Vector3.RIGHT) and not fish.swim.leap(),"closer to the bank than its whole leap it does not leap (%.2f m from the edge, leap %.2f m)" % [edge-fish.global_position.x,reach])
	fish.global_position = Vector3(edge-reach-LEAP_MARGIN,LEAP_DEPTH,z)
	await physics_frame
	var noted := [0]
	fish.swim.stranded.connect(func(_at: Vector3) -> void: noted[0] += 1)
	check(fish.swim.leap(),"just beyond its whole leap it leaps")
	await _ticks(LEAP_TICKS)
	var snout = fish.global_position+fish.swim.forward()*fish.swim.length()*0.5
	check(fish.swim.jump==FishSwim.Jump.NONE and noted[0]==0 and fish.swim.takes(fish.global_position) and fish.swim.takes(snout),"its leap ends with its snout in the water (%s, edge x %.2f)" % [fish.global_position,edge])
	FishFixture.remove(fish)

## Its leap's way (regressions, user 2026-10-29): no leap over a dry strip
## between its place and where it comes down (both in water), nor toward a body
## within its reach of its way; with the water gone under it in flight it
## falls to the ground and lies there, without a splash in the air.
func _check_leap_way() -> void:
	var lake := SwimStage.lake_rect()
	var c := lake.get_center()
	var fish: Variant = _fish(MIDDLE_KIND,"",Vector3(c.x-1.0,LEAP_DEPTH,c.y))
	fish.wanted_way = Vector3.RIGHT
	fish.wanted_height = LEAP_DEPTH
	await _ticks(TURN_TICKS)
	fish.wanted_way = Vector3.ZERO
	await _ticks(2)
	var at = fish.global_position
	var ahead = fish.swim.forward()
	var entry_s := float(fish.data.timing_ms[FishSwim.JUMP_CLIP][int(fish.swim.table.jump.entry)])/1000.0
	var down = fish.swim.jump_travel()-fish.swim.pace_of(FishSwim.JUMP_CLIP)*entry_s
	check(ahead.is_equal_approx(Vector3.RIGHT) and fish.swim.can_jump(),"in open water it may leap")
	var strip := Vector2(at.x+down*DRY_SHARE,at.z)
	app.world_root.dry = Rect2(strip-DRY_STRIP*0.5,DRY_STRIP)
	check(fish.swim.takes(at+ahead*down) and not fish.swim.can_jump(),"not over a dry strip between its place and where it comes down")
	app.world_root.dry = Rect2()
	var mob := _bare_mob(at+ahead*(fish.swim.jump_travel()+fish.swim.length()*0.5+BODY_PAST))
	await _ticks(2)
	check(not fish.swim.can_jump(),"not toward a body within its reach of its way")
	mob.queue_free()
	await _ticks(2)
	var splashes := [0]
	fish.swim.entered_water.connect(func(_at: Vector3) -> void: splashes[0] += 1)
	check(fish.swim.leap(),"with its way clear it leaps")
	for tick in range(LEAP_TICKS):
		await physics_frame
		if fish.swim.jump==FishSwim.Jump.AIR: break
	fish.global_position = DRY_SPOT
	await _ticks(LEAP_TICKS)
	check(splashes[0]==0 and fish.swim.jump==FishSwim.Jump.NONE and fish.swim.aground and absf(fish.global_position.y-fish.swim.belly())<=HEIGHT_TOLERANCE,"with the water gone under it in flight it falls to the ground and lies there, no splash in the air (y %.3f)" % fish.global_position.y)
	FishFixture.remove(fish)

## On dry ground it is stranded and still.
func _check_stranded() -> void:
	var fish: Variant = _fish(MIDDLE_KIND,"",Vector3(4.0,0.2,4.0))
	var noted := [0]
	fish.swim.stranded.connect(func(_at: Vector3) -> void: noted[0] += 1)
	var start = fish.global_position
	await _ticks(SETTLE_TICKS/10)
	check(noted[0]==1 and fish.swim.aground and fish.global_position.distance_to(start)<HEIGHT_TOLERANCE,"on dry ground it is stranded and still")
	FishFixture.remove(fish)

## A fish freed frees its swim and its leap (regression, Codex 2026-10-29).
func _check_freed() -> void:
	var fish: Variant = _fish(MIDDLE_KIND,"",Vector3(SwimStage.lake_rect().get_center().x,-1.0,SwimStage.lake_rect().get_center().y))
	await _ticks(2)
	var swim: WeakRef = weakref(fish.swim)
	var leap: WeakRef = weakref(fish.swim.leaping)
	FishFixture.remove(fish)
	fish = null
	await _ticks(2)
	check(swim.get_ref()==null and leap.get_ref()==null,"a fish freed frees its swim and its leap")

## Its look under water: the colour by its depth, the cut, the light.
func _check_look() -> void:
	var lake := SwimStage.lake_rect()
	var c := lake.get_center()
	# The camera looks at the lake (the light is dark far off the view).
	app.player.global_position = Vector3(lake.position.x-1.0,0.0,c.y)
	await _ticks(LOOK_TICKS)
	var shallow: Variant = _held(GLOW_KIND,Vector3(c.x-1.0,-1.0,c.y-1.0),SHALLOW_M)
	var deep: Variant = _held(GLOW_KIND,Vector3(c.x+1.0,-1.0,c.y+1.0),DEEP_M)
	await _ticks(LOOK_TICKS)
	var share = lerpf(FishLook.SURFACE_MIX,FishLook.LIMIT_MIX,SHALLOW_M/FishLook.LIMIT_M)
	# What it shows (the flock draws this; a node's own sprite wears it in its
	# passes, a body's template passes are the whole export's).
	var shown: Vector3 = shallow.look.shown
	var passes_ok: bool = is_equal_approx(shown.x,SURFACE) and absf(shown.y-share)<=LOOK_TOLERANCE and is_equal_approx(shown.z,SURFACE-FishLook.LIMIT_M)
	for material: ShaderMaterial in shallow.creature_look.passes if shallow is Fish else []:
		passes_ok = passes_ok and is_equal_approx(float(material.get_shader_parameter(FishLook.WATER_LINE)),SURFACE) \
			and absf(float(material.get_shader_parameter(FishLook.WATER_MIX))-share)<=LOOK_TOLERANCE \
			and is_equal_approx(float(material.get_shader_parameter(FishLook.DEPTH_CUT)),SURFACE-FishLook.LIMIT_M)
	check(passes_ok and not shallow.creature_look.passes.is_empty(),"under water it takes the water's colour by its depth and is cut below the limit (share %.2f)" % share)
	check(shallow.look.light!=null and shallow.look.light.visible and absf(shallow.look.light.light_energy-FishLook.LIGHT_ENERGY*(1.0-share))<=LOOK_TOLERANCE,"a glowing form's light is lit, dimmed by the same share")
	check(deep.look.light!=null and not deep.look.light.visible,"below the limit its light is dark")
	check(shallow.swim.left_water.is_connected(shallow.look._splash) and shallow.swim.entered_water.is_connected(shallow.look._splash) and shallow.swim.broke_surface.is_connected(shallow.look._ripple),"a leap's splash and a ripple are wired")
	FishFixture.remove(shallow)
	FishFixture.remove(deep)
	# Of a school only its first member lights.
	var spawner := FishSpawner.new()
	spawner.player = app.player
	app.world_root.add_child(spawner)
	var members := []
	for index in range(SCHOOL_LIT):
		members.append({"spawn_id":"fish@look:0:%d" % index,"x":c.x-0.6+0.6*float(index),"z":c.y,"size":1.0})
	var school := spawner.spawn_group("look",{"id":"fish@look:0","kind":GLOW_SCHOOL_KIND,"form":str((Fish.traits_of(GLOW_SCHOOL_KIND).forms as Array)[0]),"members":members})
	await _ticks(LOOK_TICKS)
	var lit := school.filter(func(fish: Variant) -> bool: return fish.look.light!=null and fish.look.light.visible).size()
	check(school.size()==SCHOOL_LIT and lit==1,"of a school only one member lights (%d of %d)" % [lit,school.size()])
	# Its first member gone while the school flees (no member roams to drop
	# it): the next one lights at once (regression, user 2026-10-29).
	for fish: Variant in school: fish.mind.hear(fish.global_position+Vector3.RIGHT)
	await physics_frame
	FishFixture.remove(school[0])
	await _ticks(LOOK_TICKS)
	var after := school.slice(1).filter(func(fish: Variant) -> bool: return fish.look.light!=null and fish.look.light.visible).size()
	check(after==1 and school[1].mind.state==FishBrain.Mind.FLEE,"its first member gone, the next one lights (%d)" % after)
	spawner.clear()
	spawner.queue_free()
	# More glowing fish than the budget holds: no more lights show than it allows.
	var many := []
	for index in range(EffectLights.MAX_LIGHTS+BUDGET_EXTRA):
		many.append(_held(GLOW_KIND,Vector3(lake.position.x+0.4+0.4*float(index%8),-1.0,lake.position.y+0.8+0.8*float(index/8)),SHALLOW_M))
	await _ticks(LOOK_TICKS)
	var showing := many.filter(func(fish: Variant) -> bool: return fish.look.light.visible).size()
	check(showing==EffectLights.MAX_LIGHTS and EffectLights.shown()<=EffectLights.MAX_LIGHTS,"glowing fish light through the one budget of effect lights (%d of %d shown)" % [showing,many.size()])
	for fish: Variant in many: FishFixture.remove(fish)
	_park_player()

## A fish of `kind` held `depth` under the surface at `at` (its mind off).
func _held(kind: String, at: Vector3, depth: float) -> Variant:
	var fish: Variant = _fish(kind,"",at)
	fish.wanted_height = SURFACE-depth
	fish.global_position.y = SURFACE-depth
	return fish

## An edge under water inside one terrain column: the deep side takes the
## fish, the shallow side read right after it (the column's surface kept)
## does not.
func _check_column_edge() -> void:
	var lake := SwimStage.lake_rect()
	var c := lake.get_center()
	var column := TerrainEdits.column_at(c.x,c.y)
	var middle := (Vector2(column)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
	var block := StaticBody3D.new()
	block.collision_layer = PhysicsLayers.GROUND
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = EDGE_BLOCK
	block.add_child(shape)
	block.position = Vector3(middle.x+EDGE_BLOCK.x*0.5,SURFACE-EDGE_UNDER_M-EDGE_BLOCK.y*0.5,middle.y)
	app.world_root.add_child(block)
	var fish: Variant = _fish(MIDDLE_KIND,"",Vector3(c.x-3.0,-1.0,c.y))
	await _ticks(2)
	var deep := Vector3(middle.x-EDGE_SIDE,SURFACE,middle.y)
	var shallow := Vector3(middle.x+EDGE_SIDE,SURFACE,middle.y)
	var same := TerrainEdits.column_at(deep.x,deep.z)==TerrainEdits.column_at(shallow.x,shallow.z)
	var takes_deep = fish.swim._deep_enough(fish.swim._water_at(deep))
	var takes_shallow = fish.swim._deep_enough(fish.swim._water_at(shallow))
	check(same and takes_deep and not takes_shallow,"an edge under water inside one terrain column: the deep side takes it (%s), the shallow side does not (%s)" % [takes_deep,takes_shallow])
	FishFixture.remove(fish)
	block.queue_free()
	await _ticks(2)

# --- helpers --------------------------------------------------------------------

func _kinds() -> Array:
	var table := JSON.parse_string(FileAccess.get_file_as_string(Fish.TABLE_PATH)) as Dictionary
	return (table.kinds as Dictionary).keys()

## A fish of `kind` (its first form for "") at `at`, placed before it comes
## into the world.
func _fish(kind: String, form: String, at: Vector3) -> Variant:
	return FishFixture.make(app.world_root,kind,form,app.player,at)

## A bare mob at `at`: a body of the actors' group with its radius and a
## capsule, nothing else.
func _bare_mob(at: Vector3) -> Node3D:
	var mob := Node3D.new()
	mob.name = "BareMob"
	mob.add_to_group(ActorContact.GROUP)
	mob.set_meta(ActorContact.RADIUS_META,MOB_RADIUS)
	var capsule := CapsuleShape3D.new()
	capsule.radius = MOB_RADIUS
	capsule.height = MOB_HEIGHT
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = MOB_HEIGHT*0.5
	mob.add_child(shape)
	mob.position = at
	app.world_root.add_child(mob)
	return mob

func _ticks(count: int) -> void:
	for tick in range(count): await physics_frame

## The player stands far off on dry ground.
func _park_player() -> void:
	app.player.global_position = Vector3(56.0,0.0,56.0)
