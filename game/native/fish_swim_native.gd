extends FishSwim
## FishSwim with its computing parts in C++ (FishSwimCore, native/fish_swim;
## Documentation/plan/performance.md §10, user 2026-10-29: a prototype for a
## measurement, logic only): the evasion's reach and fronts, the way, the
## look ahead's point, the glide with its hold-off, the bank's hold and the
## aim. The reads (bed rays, surface reads), the beat, a leap, a snap, the
## bed after the move and the signals stay FishSwim's GDScript. Without the
## gathered bodies (`--no-fish-levers`) it swims as FishSwim.
## No class_name and in a folder the editor does not scan (.gdignore): it
## names FishSwimCore, which exists only on a machine that built and listed
## the extension; FishNative loads it only then.

## The bench's A/B in one run (bench_fish --fish-native-ab): false runs
## FishSwim's own step.
static var on := true
## No player to keep clear of.
const FAR := Vector3(INF,0.0,INF)

var core := FishSwimCore.new()
## The size the core was given its body for (NAN: none yet).
var _sized := NAN

## One physics step as FishSwim.step, its maths in the core.
func step(delta: float) -> void:
	if not on or not levers:
		super(delta)
		return
	if delta<=0.0: return
	if size!=_sized: _configure()
	var t := Time.get_ticks_usec() if profiling else 0
	var at := fish.global_position
	var water := _here(at)
	surface = water.x
	if profiling: t = lap(&"here",t)
	if jump!=Jump.NONE:
		leaping.step(delta,water)
		if profiling: lap(&"jump",t)
		return
	if is_nan(water.x) or water.x-water.y<belly():
		if not aground: stranded.emit(at)
		aground = true
		fish.velocity = Vector3.ZERO
		loops.play(delta,HOVER)
		return
	aground = false
	if snapping:
		_snap(delta)
		if profiling: lap(&"snap",t)
		return
	var mode := fish.wanted_mode if loops.table.modes.has(fish.wanted_mode) else HOVER
	_evade_core(at,water)
	if profiling: t = lap(&"evade",t)
	loops.play(delta,mode,core.way(fish.wanted_way))
	if profiling: t = lap(&"loops",t)
	# The water ahead and where its bank's hold looks are read here, at the
	# points the core names (none: it holds its place, its glide is still).
	var heading := forward()
	var pace := pace_of(loops.clip)
	var probe := core.ahead(at,heading,fish.velocity,pace,delta)
	var seen := _water_at(probe) if not is_nan(probe.x) else Vector2.ZERO
	if profiling: t = lap(&"ahead",t)
	var hold := core.glide(at,heading,fish.velocity,pace,seen,delta)
	var kept := _water_at(hold) if not is_nan(hold.x) else Vector2.ZERO
	if profiling: t = lap(&"keep_in",t)
	fish.velocity = core.velocity(at,water,kept,fish.wanted_height,fish.wanted_depth,mode==REST,delta)
	blocked = core.is_blocked()
	if profiling: t = lap(&"aim",t)
	fish.slide()
	if profiling: t = lap(&"move_and_slide",t)
	var now_at := fish.global_position
	if Vector2(now_at.x-at.x,now_at.z-at.z).length()>STILL_STEP: _keep_bed(now_at,_bed_at(now_at,water.x))
	var bed := _bed_here.z
	if not is_nan(bed): fish.global_position.y = maxf(now_at.y,bed+belly()+BELLY_CLEARANCE)
	_show_surface(water)
	if profiling: lap(&"after",t)

## FishSwim._evade with its maths in the core: the gathered bodies' reach
## there; each body within it is read here (seen, its height, the bed under
## it) and handed in.
func _evade_core(at: Vector3, water: Vector2) -> void:
	var inside := fish.node.is_inside_tree()
	var bodies: Array = _actors(fish.node.get_tree()) if inside else []
	if profiling: evade_bodies += bodies.size()+1
	var player := fish.player
	var count := core.evade(at,water.y,_places if inside else PackedFloat32Array(),player.global_position if is_instance_valid(player) else FAR)
	for candidate in range(count):
		var index := core.candidate(candidate)
		var other: Variant = bodies[index] if index<bodies.size() else player
		if not is_instance_valid(other): continue
		var near := other as Node3D
		if near==null or near==fish.node: continue
		var radius: float = PlayerScript.BODY_RADIUS if near==player else float(near.get_meta(ActorContact.RADIUS_META,0.0))
		if not core.within(at,near.global_position,radius): continue
		if profiling: evade_near += 1
		# A hidden body is not there (ActorContact.occupants).
		if not near.is_visible_in_tree(): continue
		var span := _span(near)
		# Clear above it already.
		if at.y-belly()>span.y: continue
		core.add_body(at,near.global_position,radius,span.x,column(near.global_position).y,forward())

## Its body and FishSwim's rules for the core, for its size.
func _configure() -> void:
	_sized = size
	var band: Array = Fish.band_of(str(body.band))
	core.configure({"length":length(),"back":back(),"belly":belly(),"band_top":float(band[0]),"band_bottom":float(band[1]),
		"swim_pace":pace_of(SWIM),"player_radius":PlayerScript.BODY_RADIUS,"belly_clearance":BELLY_CLEARANCE,
		"surface_margin":SURFACE_MARGIN,"ahead_m":AHEAD_M,"acceleration":ACCELERATION,"rise_share":RISE_SHARE,
		"evade_gap":EVADE_GAP,"dive_slack":DIVE_SLACK,"still_speed":STILL_SPEED,"gather_slack":GATHER_SLACK_M})
