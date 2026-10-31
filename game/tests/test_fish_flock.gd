extends SceneTree
## The fish flock (fish-manager.md package 2; user 2026-10-29), headless in
## the real app on SwimStage (which gets its flock here: the stage has no
## terrain authority, so the app gives it none of the world's nodes):
##   * a fish of a sheet export is drawn by its export's herd: its sprite
##     hidden, its looks presented by the flock each tick, not each frame;
##   * each tick a herd hands the MultiMesh what each fish's sprite would
##     show: its place (its body's tick place with its sprite's), its frame's
##     page origin and cell, its pivot, its pixel size, FishLook's water
##     values and its depth radius;
##   * a fish that leaves is drawn no more and the others keep their own
##     values; a herd grows past its first room; a hidden fish is not drawn;
##   * a middle fish (SimTiers) moving: every frame between its ticks the
##     flock draws it where SimTiers eases its sprite (regression, Codex
##     2026-10-29: a tick's place alone stepped it);
##   * with the switch off a node fish keeps its sprite, a data fish is not
##     drawn;
##   * the render warm-up draws the flock's two shaders instanced (their
##     MultiMesh program compiled before the reveal, not at a first fish in
##     play; regression 2026-10-29).
## The picture itself is compared with the sprites' by capture_fish_flock.gd
## (windowed). Run with `--fixed-fps 120` (four frames a physics tick). On the
## data path (a body's FishPicture is what the flock reads) and, with
## `-- --fish-nodes`, on the node path.

const STAGE_APP := "res://tests/fixtures/swim_stage_app.gd"
const WAIT_FRAMES := 4000
const WAIT_MSEC := 90000
const KIND := "fish_trout"
const OTHER_KIND := "fish_rudd"
const TICKS := 6
const TOLERANCE := 0.0001
## The middle fish: its kind, the player this far from it (m: past
## SimTiers.NEAR_M, within MIDDLE_M), the frames it is followed for.
const MIDDLE_KIND := "fish_perch"
const MIDDLE_AWAY := Vector3(30.0,0.0,20.0)
const MIDDLE_FRAMES := 48
const CAMERA_FRAMES := 480
## The middle fish starts this far into the lake from its west edge (m) and
## must move this far while it is followed (m).
const MIDDLE_FROM := 0.4
const MIDDLE_MOVE := 0.05

## Reads, each frame after SimTiers eased the pictures, where the sprite of
## `fish` is and where its flock draws it at this frame's interpolation. A
## node's sprite is eased by SimTiers; a body has none, the same line is read
## from its placement.
class Sampler extends Node:
	var fish: Variant
	var flock: FishFlock
	var worst := 0.0
	var frames := 0
	## Where its sprite was first and last seen while followed.
	var first := Vector3(NAN,NAN,NAN)
	var last := Vector3.ZERO
	## The interpolation fractions seen (more than one: frames between ticks).
	var fractions := {}
	func _init() -> void:
		process_priority = 1000
	func _eased(f: float) -> Vector3:
		if fish is Fish: return fish.visual.global_position
		var placed: SimTiers.Placement = fish.sim_tier
		var since := float(Engine.get_physics_frames()-placed.ticked)
		return placed.from.lerp(fish.global_position,clampf((since+f)/float(SimTiers.MIDDLE_EVERY),0.0,1.0))+fish.visual.position
	func _process(_delta: float) -> void:
		if not FishSpawner.alive(fish) or fish.sim_tier==null or fish.sim_tier.tier!=SimTiers.Tier.MIDDLE: return
		for herd: FishFlock.Herd in flock.herds():
			if not herd.fish.has(fish) or herd.shown!=1: continue
			var f := Engine.get_physics_interpolation_fraction()
			fractions[snappedf(f,0.01)] = true
			var from := Vector3(herd.drawn_previous[3],herd.drawn_previous[7],herd.drawn_previous[11])
			var to := Vector3(herd.current[3],herd.current[7],herd.current[11])
			worst = maxf(worst,from.lerp(to,f).distance_to(_eased(f)))
			if is_nan(first.x): first = _eased(f)
			last = _eased(f)
			frames += 1

var checks := 0
var failures := 0
var app: Node
var flock: FishFlock

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	app = Node3D.new()
	app.set_script(load(STAGE_APP))
	root.add_child(app)
	await process_frame
	app.begin()
	var waited := Time.get_ticks_msec()
	for frame in range(WAIT_FRAMES):
		await process_frame
		if app.started or Time.get_ticks_msec()-waited>WAIT_MSEC: break
	check(app.started and FishFlock.enabled,"the stage is open and the flock is on")
	flock = FishFlock.create()
	app.world_root.add_child(flock)
	if failures==0:
		await _check_drawn()
		await _check_grows()
		await _check_middle()
		_check_sprites_kept()
		check(FishFlock.BODY_SHADER.resource_path in RenderWarmup.INSTANCED and FishFlock.HALO_SHADER.resource_path in RenderWarmup.INSTANCED,"the warm-up draws the flock's shaders instanced")
	print("FISH FLOCK TESTS: %d checks, %d failures" % [checks,failures])
	app.queue_free()
	await process_frame
	quit(1 if failures else 0)

## Two exports' fish in their herds, their values each tick, one leaving,
## one hidden.
func _check_drawn() -> void:
	var fish: Array = []
	for index in range(3): fish.append(_fish(KIND,Vector3(-0.6+0.6*float(index),-0.6,0.0)))
	fish.append(_fish(OTHER_KIND,Vector3(0.0,-0.3,0.8)))
	for one: Variant in fish:
		one.wanted_mode = FishSwim.SWIM
		one.wanted_way = Vector3.RIGHT
	for tick in range(TICKS): await physics_frame
	check(flock.drawn()==4 and flock.herds().size()==2,"four fish of two exports in two herds (%d, %d)" % [flock.drawn(),flock.herds().size()])
	check(fish.all(func(one: Variant) -> bool: return one.flock==flock and (one is FishBody or (not one.visual.visible and not one.is_processing()))),"each is drawn by the flock: its sprite hidden, no frame of its own")
	_check_values("each tick")
	FishFixture.remove(fish[0])
	fish.remove_at(0)
	for tick in range(2): await physics_frame
	check(flock.drawn()==3,"a fish that leaves is drawn no more (%d)" % flock.drawn())
	_check_values("after one left")
	_show(fish[0],false)
	await physics_frame
	await physics_frame
	var shown := 0
	for herd: FishFlock.Herd in flock.herds(): shown += herd.shown
	check(shown==2,"a hidden fish is not drawn (%d shown)" % shown)
	_show(fish[0],true)
	for one: Variant in fish: FishFixture.remove(one)
	for tick in range(2): await physics_frame

## A herd's room doubles past its first.
func _check_grows() -> void:
	var fish: Array = []
	for index in range(FishFlock.FIRST_ROOM+2): fish.append(_fish(KIND,Vector3(-1.5+0.15*float(index),-0.8,-0.5)))
	for tick in range(TICKS): await physics_frame
	var herd := _herd_of(fish[0])
	check(herd!=null and herd.room==FishFlock.FIRST_ROOM*2 and herd.shown==fish.size(),"a herd grows past its first room (room %d, %d shown)" % [herd.room if herd!=null else -1,herd.shown if herd!=null else -1])
	_check_values("in a grown herd")
	for one: Variant in fish: FishFixture.remove(one)
	for tick in range(2): await physics_frame

## A middle fish swimming: drawn every frame where SimTiers eases its sprite.
func _check_middle() -> void:
	SimTiers.enabled = true
	var tiers := SimTiers.create(func() -> Array: return [app.player.global_position])
	app.world_root.add_child(tiers)
	# Into the world as the spawner brings a fish (it joins the tiers there).
	var c := SwimStage.lake_rect().get_center()
	var at := Vector3(SwimStage.lake_rect().position.x+MIDDLE_FROM,-0.6,c.y)
	var one: Variant
	if FishSpawner.data_path: one = FishFixture.make(app.world_root,MIDDLE_KIND,"",app.player,at)
	else:
		one = Fish.new()
		one.configure(MIDDLE_KIND,"",app.player)
		ActorContact.enter(app.world_root,one,at)
	one.wanted_height = -0.6
	one.wanted_mode = FishSwim.SWIM
	one.wanted_way = Vector3.RIGHT
	app.player.global_position = one.global_position+MIDDLE_AWAY
	# The game's camera follows the player away (the fish off its picture).
	for frame in range(CAMERA_FRAMES): await process_frame
	var sampler := Sampler.new()
	sampler.fish = one
	sampler.flock = flock
	root.add_child(sampler)
	for frame in range(MIDDLE_FRAMES): await process_frame
	check(sampler.fractions.size()>1,"frames between its ticks are drawn (%d fractions; run with --fixed-fps 120)" % sampler.fractions.size())
	var moved := sampler.first.distance_to(sampler.last) if not is_nan(sampler.first.x) else 0.0
	check(sampler.frames>=MIDDLE_FRAMES/2 and moved>=MIDDLE_MOVE and sampler.worst<=TOLERANCE,"a middle fish swimming is drawn every frame where SimTiers eases its sprite (%d frames, %.2f m, worst %.5f m)" % [sampler.frames,moved,sampler.worst])
	sampler.queue_free()
	FishFixture.remove(one)
	tiers.queue_free()
	SimTiers.enabled = false
	app.player.global_position = Vector3.ZERO
	await physics_frame

## With the switch off a node fish keeps its sprite and a body is not drawn.
func _check_sprites_kept() -> void:
	FishFlock.enabled = false
	var drawn := flock.drawn()
	var one: Variant = _fish(KIND,Vector3(1.0,-0.6,-0.8))
	FishFlock.enabled = true
	check(one.flock==null and flock.drawn()==drawn and (one is FishBody or (one.visual.visible and one.is_processing())),"with the switch off a node fish keeps its sprite, a data fish is not drawn")
	FishFixture.remove(one)

## Hides or shows `one`: a node, or a body's picture.
func _show(one: Variant, shown: bool) -> void:
	if one is FishBody: one.picture.visible = shown
	else: one.visible = shown

## Every drawn fish's values as its sprite would show them.
func _check_values(when: String) -> void:
	var wrong := ""
	for herd: FishFlock.Herd in flock.herds():
		var column := 0
		for one: Variant in herd.fish:
			if not FishSpawner.alive(one) or not one.is_visible_in_tree(): continue
			var place: Transform3D = (one.global_transform if one is Fish else Transform3D(Basis.IDENTITY,one.global_position))*one.visual.transform
			var at := column*FishFlock.TRANSFORM
			var origin := Vector3(herd.current[at+3],herd.current[at+7],herd.current[at+11])
			var frame := one.visual.sprite_frames.get_frame_texture(one.visual.animation,one.visual.frame) as SheetFrame
			var row0 := herd.image.get_pixel(column,0)
			var row1 := herd.image.get_pixel(column,1)
			var row2 := herd.image.get_pixel(column,2)
			var row3 := herd.image.get_pixel(column,3)
			var want0 := Color(frame.region.position.x-frame.at.x,frame.region.position.y-frame.at.y,frame.at.x,frame.at.y)
			var want1 := Color(frame.region.size.x,frame.region.size.y,one.visual.offset.x,one.visual.offset.y)
			var water: Vector3 = one.look.shown
			var want2 := Color(one.visual.pixel_size,water.x,water.y,water.z)
			var radius := float(one.creature_look.passes[0].get_shader_parameter(&"depth_radius")) if one is Fish else float(one.picture.depth_radius)
			if origin.distance_to(place.origin)>TOLERANCE: wrong = "%s: place %s, not %s" % [one.kind,origin,place.origin]
			elif not row0.is_equal_approx(want0) or not row1.is_equal_approx(want1): wrong = "%s: cell %s %s, not %s %s" % [one.kind,row0,row1,want0,want1]
			elif not row2.is_equal_approx(want2) or absf(row3.r-radius)>TOLERANCE: wrong = "%s: water %s depth %.3f, not %s %.3f" % [one.kind,row2,row3.r,want2,radius]
			column += 1
	check(wrong.is_empty(),"%s each fish's place, frame, pivot, size, water and depth radius are its sprite's (%s)" % [when,wrong])

func _herd_of(one: Variant) -> FishFlock.Herd:
	for herd: FishFlock.Herd in flock.herds():
		if herd.fish.has(one): return herd
	return null

## A fish of `kind` at `at` from the lake's middle.
func _fish(kind: String, at: Vector3) -> Variant:
	var c := SwimStage.lake_rect().get_center()
	var one: Variant = FishFixture.make(app.world_root,kind,"",app.player,Vector3(c.x+at.x,at.y,c.y+at.z))
	one.wanted_height = at.y
	return one
