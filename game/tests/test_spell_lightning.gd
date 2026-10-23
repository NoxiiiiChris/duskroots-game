extends SceneTree
## Spells v1 and the spells improvement plan (package 3), headless: the rift
## lightning (SpellLightning, LightningLook, FlashGate, LightningRibbons):
##   * real lightning (user 2026-10-18): a fractal path from its start to its
##     end, no piece longer than SEGMENT_M (and its fine jags), keeping its
##     way; forks and fibrils dimmer than the bolt; it flickers (a dark beat,
##     then a new flash on a new path); a ring on the ground only with a
##     ground under its end, out at its full radius on a beat while its band
##     still shows, also through a hitch of 200 ms frames (Codex 2026-10-18: it
##     had faded before it got there; the beats followed the frames, not the
##     time);
##   * the look picked on 2026-10-23 (LightningLook, spells improvement
##     package 3): a strike's leader grows dim and thin, short of its end and
##     without its ring, before its return stroke flashes whole along the same
##     way; its strike's time (its ring, Bruchwelle's cut) starts after the
##     leader; a flash lingers one dark beat as an after-image of its trunk;
##     a later flash keeps its trunk while its forks crawl; past the shared
##     flash budget every strike (lit or not, Bruchwelle's hail) shows steady:
##     dimmed apart from its width, no dark beat (a flash after a dark beat is
##     asked for before it), its light never out; a crackle's small arcs never
##     count (user 2026-10-23); a strike's sound waits for its return stroke
##     (`struck`); after a hitch
##     a beat planned before it is planned anew for the time now; a
##     path already cut into short pieces (a figure's teeth) stays straight;
##     the bands are at least the look's pixels wide on screen;
##   * each beat is planned and built over the frames before it shows (the
##     performance contact 2026-10-21): a strike made in play builds nothing
##     in its frame; the ribbons take a strip's own half widths when it
##     brings them, else run from its start's width to its end's (the ults'
##     figures).

const FRAME := 1.0/60.0
## How far off its straight line a strike may stray (share of its length; the
## look of 2026-10-23 strayed up to 0.26 in 20000 draws, about 0.11 typically).
const STRAY_SHARE := 0.35
## A figure's teeth: points, each this far on and up or down (m), every piece
## shorter than SpellLightning.SEGMENT_M.
const TEETH := 12
const TOOTH_M := Vector2(0.2,0.12)
## An orthographic view this many metres high (the game's default zoom).
const VIEW_M := 21.0
## How many beats a crackle past the flash budget is watched; when in a
## strike's own time (s) a hitch comes, its second beat planned, not shown.
const STEADY_BEATS := 12
const HITCH_AT_S := 0.12
## How far the clock may run on while a strike is made (ms).
const SHOW_SLACK_MS := 20

var checks := 0
var failures := 0
var world: Node3D

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	world = Node3D.new()
	root.add_child(world)
	_check_bolt()
	_check_look()
	world.free()
	await process_frame
	print("SPELL LIGHTNING TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _strikes() -> Array:
	return world.get_children().filter(func(node: Node) -> bool: return node is SpellLightning and not node.is_queued_for_deletion())

## How near to `centre` the mesh of `bolt` comes (m; a crackle's mesh stands
## round its point).
func _nearest(bolt: SpellLightning, centre: Vector3) -> float:
	var nearest := INF
	for point: Vector3 in (bolt.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]: nearest = minf(nearest,(bolt.global_transform*point).distance_to(centre))
	return nearest

func _check_bolt() -> void:
	var from := Vector3(0.0,1.0,0.0)
	var to := Vector3(6.0,1.0,2.0)
	var look := LightningLook.standard()
	# A fresh limiter, so these strikes' flashes are granted whole.
	FlashLimiter.of(world).free()
	var grounded := SpellLightning.strike(world,from,to,"star",0.0)
	var floating := SpellLightning.strike(world,from,to,"star")
	# Made in play, a strike is only planned; its first beat shows in the frame after.
	check(grounded.mesh==null and grounded._coming.planned,"a strike made in play builds nothing in its frame, its first beat only planned")
	grounded._process(FRAME)
	floating._process(FRAME)
	# The leader (user 2026-10-23, look B): dim and thin, short of its end, no ring yet.
	check(look.lead_s()>0.0 and not _kinds(grounded).has(float(SpellLightning.Strip.RING)) and _brightest(grounded)<=SpellLightning.LEADER_BRIGHT+0.001
		and _nearest(grounded,to)>SpellLightning.MAIN_WIDTH*look.halo_reach,"a strike's leader grows first: dim, short of its end, without its ring")
	var path: PackedVector3Array = floating._bolts[0].points
	_past_leader(grounded)
	_past_leader(floating)
	check((floating._bolts[0].points as PackedVector3Array)==path and is_equal_approx(_brightest(floating),1.0)
		and is_equal_approx(float(floating._material.get_shader_parameter("life")),1.0) and is_equal_approx(float(floating._material.get_shader_parameter("dim")),1.0),
		"then its return stroke flashes whole along the leader's way")
	check(_kinds(grounded).has(float(SpellLightning.Strip.RING)),"with ground under its end, its ring runs out there")
	check(not _kinds(floating).has(float(SpellLightning.Strip.RING)),"without, no ring")
	var longest := 0.0
	var stray := 0.0
	for index in range(path.size()-1): longest = maxf(longest,path[index].distance_to(path[index+1]))
	for point: Vector3 in path: stray = maxf(stray,Geometry3D.get_closest_point_to_segment(point,from,to).distance_to(point))
	check(path[0].is_equal_approx(from) and path[path.size()-1].is_equal_approx(to) and longest<=SpellLightning.SEGMENT_M+2.0*look.micro_jag_m+0.001
		and path.size()>=ceili(from.distance_to(to)/SpellLightning.SEGMENT_M),"a fractal path from its start to its end, jagged in short pieces")
	check(stray<from.distance_to(to)*STRAY_SHARE,"which keeps its way (%.2f m off the line at most)" % stray)
	var dimmer := floating._bolts.filter(func(strip: Dictionary) -> bool: return float(strip.bright)<1.0)
	check(floating._bolts.size()>1 and dimmer.size()==floating._bolts.size()-1,"forks and fibrils branch off it, every one dimmer than the bolt")
	var lives: Array[float] = []
	var firsts: Array = []
	var trunks: Array = []
	var offshoots: Array = []
	var kinds: Array = []
	for frame in range(ceili(SpellLightning.STRIKE_SECONDS/FRAME)):
		var before: Mesh = floating.mesh
		floating._process(FRAME)
		if floating.is_queued_for_deletion(): break
		if floating.mesh==before: continue
		lives.append(float(floating._material.get_shader_parameter("life")))
		firsts.append((floating._bolts[0].points as PackedVector3Array)[1])
		trunks.append(floating._bolts[0].points)
		offshoots.append(floating._bolts.slice(1).map(func(strip: Dictionary) -> PackedVector3Array: return strip.points))
		kinds.append(_kinds(floating))
	var dark := lives.find(0.0)
	check(dark>=0 and dark+2<lives.size() and lives[dark+1]>0.0 and not (firsts[dark+1] as Vector3).is_equal_approx(path[1]),"it flickers: a dark beat, then a new flash on a new path")
	check(dark>=0 and kinds[dark]==[float(SpellLightning.Strip.AFTER)] and not (kinds[dark+1] as Array).has(float(SpellLightning.Strip.AFTER)),
		"the flash lingers through the dark beat as an after-image of its trunk, gone by the next")
	check(dark>=0 and dark+2<lives.size() and lives[dark+2]>0.0 and trunks[dark+2]==trunks[dark+1] and offshoots[dark+2]!=offshoots[dark+1],
		"a flash after a flash keeps its trunk while its forks crawl")
	grounded.free()
	floating.free()
	# The ring on the beats the strike shows: out at full radius while its band still shows.
	var ring := SpellLightning.strike(world,from,to,"star",0.0,3.0)
	var smallest := 0.5*SpellLightning.TEXEL/(SpellLightning.RING_WIDTH*0.5)
	var full_and_seen := false
	var beats := 0
	var first_full := -1.0
	var gone := -1.0
	for frame in range(ceili((look.lead_s()+SpellLightning.STRIKE_SECONDS)/FRAME)+2):
		var before: Mesh = ring.mesh
		ring._process(FRAME)
		if ring.is_queued_for_deletion():
			gone = (frame+1)*FRAME
			break
		# A step of its leader is no beat of the strike yet.
		if ring.mesh==before or ring._left>SpellLightning.STRIKE_SECONDS: continue
		beats += 1
		var life := float(ring._material.get_shader_parameter("ring_life"))
		if _ring_radius(ring,to)>=3.0-0.001 and life>=smallest: full_and_seen = true
		if _ring_radius(ring,to)>=3.0-0.001 and first_full<0.0: first_full = (frame+1)*FRAME
	check(beats>=SpellLightning.STROBE.size(),"a beat every %.1f s after the leader, none lost to the frames' rounding (%d)" % [SpellLightning.BEAT_S,beats])
	check(absf(gone-look.lead_s()-SpellLightning.STRIKE_SECONDS)<=FRAME+0.001,"the strike's time starts after its leader (gone at %.2f s)" % gone)
	check(full_and_seen,"its ring is out at the full radius on a beat while its band still shows")
	# Count run 2026-10-18: Bruchwelle's rim is cut as its ring gets there, out of the release frame.
	check(first_full>0.0 and absf(first_full-SpellLightning.ring_out_s())<=FRAME+0.001,
		"Bruchwelle cuts its rim as the ring gets there (%.2f s), not in the release frame (ring out at %.2f s)" % [SpellLightning.ring_out_s(),first_full])
	ring.free()
	var hitch := SpellLightning.strike(world,from,to,"star",0.0,3.0)
	var seen_through := false
	for frame in range(10):
		hitch._process(SpellLightning.BEAT_S*2.0)
		if hitch.is_queued_for_deletion(): break
		if _ring_radius(hitch,to)>=3.0-0.001 and float(hitch._material.get_shader_parameter("ring_life"))>=smallest: seen_through = true
	check(seen_through,"through a hitch of %.1f s frames too" % (SpellLightning.BEAT_S*2.0))
	hitch.free()
	# A hitch after regular frames, its next beat planned before it: that beat
	# is planned anew for the time now (Codex 2026-10-23).
	var late := SpellLightning.strike(world,from,to,"star",0.0,3.0)
	while late._left>SpellLightning.STRIKE_SECONDS-HITCH_AT_S: late._process(FRAME)
	var planned := late._coming.planned
	late._process(SpellLightning.BEAT_S*2.0)
	var due := clampf((SpellLightning.STRIKE_SECONDS-late._left)/SpellLightning.RING_RUN_S,0.0,1.0)
	check(planned and _ring_radius(late,to)>=lerpf(SpellLightning.RING_RADIUS.x,3.0,due)-0.001,
		"after a hitch its ring stands where its time has it, not where the beat planned before had it")
	late.free()

## The look's limits (user 2026-10-23): the shared flash budget, a figure's
## straight teeth (FigureLightning cuts its teeth ahead), the bands' size on
## screen.
func _check_look() -> void:
	var from := Vector3(0.0,1.0,0.0)
	var to := Vector3(6.0,1.0,2.0)
	# Past the shared budget every lightning, lit or not (a hail bolt), shows
	# steady: dimmed apart from its width, no dark beat, its light never out
	# (Codex 2026-10-23).
	FlashLimiter.of(world).free()
	var limiter := FlashLimiter.of(world)
	_spend(limiter,FlashLimiter.MAX_FLASHES)
	var lit := SpellLightning.strike(world,from,to,"star")
	var unlit := SpellLightning.strike(world,from,to,"star",NAN,SpellLightning.RING_RADIUS.y,false)
	var whole_life := 2+SpellLightning.STROBE.size()
	check(_steady_through(lit)>=whole_life and _steady_through(unlit)>=whole_life,
		"past the shared flash budget a strike, lit or not (a hail bolt), shows steady: dimmed, no dark beat, its light never out")
	var teeth := PackedVector3Array()
	for index in range(TEETH): teeth.append(Vector3(float(index)*TOOTH_M.x,TOOTH_M.y if index%2==1 else 0.0,0.0))
	check(lit._fractal(teeth,Vector3.BACK,SpellLightning.SEGMENT_M)==teeth,"a path already cut into pieces no longer than its segment (a figure's teeth) stays straight")
	lit.free()
	unlit.free()
	# Its first flash granted, the one after its dark beat not: asked before the
	# dark beat, the dark beat goes and it stays steady.
	FlashLimiter.of(world).free()
	limiter = FlashLimiter.of(world)
	_spend(limiter,FlashLimiter.MAX_FLASHES-1)
	var once := SpellLightning.strike(world,from,to,"star")
	_past_leader(once)
	var whole := is_equal_approx(float(once._material.get_shader_parameter("dim")),1.0)
	check(whole and _steady_through(once)>=SpellLightning.STROBE.size()-1,"granted its first flash only, it flashes whole once, then stays steady instead of going dark")
	once.free()
	# Its sound goes with its return stroke, once (user 2026-10-23).
	var heard := [0]
	var sounding := SpellLightning.strike(world,from,to,"star")
	sounding.struck.connect(func() -> void: heard[0] += 1)
	var early: int = heard[0]
	_past_leader(sounding)
	var on_stroke: int = heard[0]
	while not sounding.is_queued_for_deletion(): sounding._process(FRAME)
	check(early==0 and on_stroke==1 and heard[0]==1,"a strike's `struck` comes with its return stroke, once, never with its leader")
	sounding.free()
	# A first frame late past its leader onto its dark beat: no sound until a
	# beat flashes (Codex 2026-10-23).
	FlashLimiter.of(world).free()
	var late_heard := [0]
	var late_start := SpellLightning.strike(world,from,to,"star")
	late_start.struck.connect(func() -> void: late_heard[0] += 1)
	late_start._process(SpellLightning.BEAT_S*2.0)
	var on_dark: int = late_heard[0]
	var dark_life := float(late_start._material.get_shader_parameter("life"))
	while late_heard[0]==0 and not late_start.is_queued_for_deletion(): late_start._process(FRAME)
	check(on_dark==0 and is_zero_approx(dark_life) and late_heard[0]==1,"a strike whose first frame lands on its dark beat sounds with its next flash, not before")
	late_start.free()
	# A strike reserves its first flash for its return stroke, not for when it asks.
	FlashLimiter.of(world).free()
	var asked := Time.get_ticks_msec()
	var timed := SpellLightning.strike(world,from,to,"star")
	var shows: Array = FlashLimiter.of(world)._shows.values()
	check(shows.size()==1 and absi(int(shows[0])-asked-roundi(LightningLook.standard().lead_s()*FlashGate.MSEC))<=SHOW_SLACK_MS,
		"a strike reserves its first flash for the moment its return stroke shows")
	timed.free()
	limiter = FlashLimiter.of(world)
	limiter.off = true
	# A crackle's small arcs never count (user 2026-10-23): with flashes off it
	# crackles on whole, the budget untouched.
	var reserved := limiter._shows.size()
	var arcs := SpellLightning.crackling(world,from,"star")
	var whole_arcs := true
	for frame in range(ceili(float(STEADY_BEATS)*SpellLightning.BEAT_S/FRAME)):
		arcs._process(FRAME)
		whole_arcs = whole_arcs and is_equal_approx(float(arcs._material.get_shader_parameter("dim")),1.0)
	check(whole_arcs and limiter._shows.size()==reserved,"a crackle's small arcs never ask the flash budget: with flashes off they crackle on whole")
	arcs.free()
	var fx := SpellFx.new()
	fx.world = world
	fx.break_wave(Vector3(-3.0,0.0,4.0),3.0,"flame")
	for tick in range(ceili(RingSpellFx.WAVE_SECONDS/FRAME)+1): fx.tick(FRAME)
	var wave := _strikes()
	check(wave.size()==RingSpellFx.WAVE_BOLTS+1 and wave.all(func(bolt: SpellLightning) -> bool: return _steady_through(bolt)>=whole_life),
		"with flashes off Bruchwelle's strike and its whole hail stay steady")
	fx.clear()
	limiter.off = false
	# The ribbons' width contract, shared with the ults' figures.
	var line := PackedVector3Array([Vector3.ZERO,Vector3.RIGHT,Vector3.RIGHT*2.0])
	var plain := {"points":line,"from":0.2,"to":0.1,"kind":SpellLightning.Strip.BOLT,"bright":1.0,"wavers":false}
	var given := plain.duplicate()
	given.wavers = true
	given[LightningRibbons.HALVES] = PackedFloat32Array([0.3,0.05,0.2])
	check(_close(_ribbon_halves(given),[0.3,0.3,0.05,0.05,0.2,0.2]) and _close(_ribbon_halves(plain),[0.1,0.1,0.075,0.075,0.05,0.05]),
		"the ribbons take a strip's own half widths when it brings them, else run from its start's to its end's (the figures' strips)")
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = VIEW_M
	world.add_child(camera)
	camera.current = true
	var shown := SpellLightning.strike(world,from,to,"star")
	var pixels := DamageNumbers.pixels_per_metre(root)
	var band := LightningLook.standard().band_px
	var texel := float(shown._material.get_shader_parameter("texel"))
	check(is_equal_approx(texel,maxf(SpellLightning.TEXEL,band/pixels) if pixels>0.0 else SpellLightning.TEXEL),
		"its bands are at least the look's %.0f px wide on screen (%.4f m at %.1f px a metre)" % [band,texel,pixels])
	shown.free()
	camera.free()

## How many beats `bolt` shows steady (past the flash budget: dimmed, never
## dark, its light never out) from its first bright one on, over its life (a
## strike) or `beats` beats (a crackle); -1 when one is not.
func _steady_through(bolt: SpellLightning, beats: int = -1) -> int:
	var frames := ceili((LightningLook.standard().lead_s()+SpellLightning.STRIKE_SECONDS)/FRAME)+2 if beats<0 else ceili(float(beats)*SpellLightning.BEAT_S/FRAME)+1
	var shown := 0
	for frame in range(frames):
		var before: Mesh = bolt.mesh
		bolt._process(FRAME)
		if bolt.is_queued_for_deletion(): break
		if bolt.mesh==before: continue
		var life := float(bolt._material.get_shader_parameter("life"))
		if shown==0 and life<=0.0: continue
		if life<=0.0 or not is_equal_approx(float(bolt._material.get_shader_parameter("dim")),FlashLimiter.DIMMED) or (bolt.light!=null and bolt.light.light_energy<=0.0): return -1
		shown += 1
	return shown

## `moments` flash moments spent in the last beats before now (each its own,
## a beat apart), so a strike's flash ahead makes a moment of its own.
func _spend(limiter: FlashLimiter, moments: int) -> void:
	var now := Time.get_ticks_msec()
	for index in range(moments): limiter.flash(now-(index+1)*FlashLimiter.GROUP_MS)

## Frames of the strike `bolt` until its leader has grown and its return
## stroke flashes.
func _past_leader(bolt: SpellLightning) -> void:
	while not bolt._flashing and not bolt.is_queued_for_deletion(): bolt._process(FRAME)

## How far a strike's ring stands from `centre` now (m, to its band's middle).
func _ring_radius(bolt: SpellLightning, centre: Vector3) -> float:
	var arrays := (bolt.mesh as ArrayMesh).surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var kinds: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var outer := 0.0
	for index in range(points.size()):
		if kinds[index].x==float(SpellLightning.Strip.RING):
			var at := bolt.global_transform*points[index]
			outer = maxf(outer,Vector2(at.x-centre.x,at.z-centre.z).length())
	return outer-SpellLightning.RING_WIDTH*0.5

## The half widths (UV2.y) of the ribbon LightningRibbons builds of `strip`,
## two vertices a point.
func _ribbon_halves(strip: Dictionary) -> Array:
	var halves := []
	var mesh := LightningRibbons.build([strip],Vector3.BACK,Vector3.ZERO,RandomNumberGenerator.new())
	for uv: Vector2 in mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]: halves.append(uv.y)
	return halves

## Whether `values` are `wanted`, each about.
func _close(values: Array, wanted: Array) -> bool:
	if values.size()!=wanted.size(): return false
	for index in range(values.size()):
		if not is_equal_approx(float(values[index]),float(wanted[index])): return false
	return true

## The brightest strip in a strike's mesh (COLOR.a: its share before the strobe).
func _brightest(bolt: SpellLightning) -> float:
	var brightest := 0.0
	var mesh := bolt.mesh as ArrayMesh
	if mesh==null or mesh.get_surface_count()==0: return brightest
	for colour: Color in mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]: brightest = maxf(brightest,colour.a)
	return brightest

## The strip kinds (UV2.x) of a strike's mesh.
func _kinds(bolt: SpellLightning) -> Array:
	var kinds := []
	var mesh := bolt.mesh as ArrayMesh
	if mesh==null or mesh.get_surface_count()==0: return kinds
	for uv: Vector2 in mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]:
		if not kinds.has(uv.x): kinds.append(uv.x)
	return kinds
