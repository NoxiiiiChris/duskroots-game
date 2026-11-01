extends SceneTree
## PixelParticles' spell options (spells improvement plan, packages 4a and
## 4b; user 2026-10-21: motion smooth, colour, size and fade stepped on the
## 100 ms beat; 2026-10-24: what falls hops several times, then rolls out),
## headless:
##   * a preset without them looks as before: one colour picked from the
##     given ones, its size shrinking with its life frame by frame;
##   * a stepped preset changes its size and colour only on the beat, counted
##     from its birth;
##   * a ramp walks its colours in their order: first, middle, last;
##   * a landing preset hops on its floor, never below it, at most
##     MAX_BOUNCES times, then lies and rolls out; without ground in reach it
##     falls on as before; a liquid never lands; its floor is the ground under
##     its burst;
##   * a particle taken out moves the last one into its slot with all of it.

const FRAME := 1.0/60.0
const AT := Vector3(1.0,2.0,3.0)
const COLOURS: Array[Color] = [Color(1.0,0.2,0.1),Color(0.2,1.0,0.1),Color(0.1,0.2,1.0)]
## A watched particle's life (s), how long it is watched landing (s), and the
## ground slab the floor is found on (its top at 0).
const LONG_LIFE := 10.0
const WATCH_S := 3.0
const SLAB := Vector3(4.0,1.0,4.0)

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	var particles := PixelParticles.new()
	root.add_child(particles)
	_check_plain(particles)
	_check_steps(particles)
	_check_bounce(particles)
	await _check_floor(particles)
	_check_kill(particles)
	particles.free()
	print("PIXEL PARTICLES TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

## Every particle out of the pool.
func _empty(particles: PixelParticles) -> void:
	while particles.active>0: particles._kill(0)

func _check_plain(particles: PixelParticles) -> void:
	particles.emit("dust",AT,COLOURS)
	var shade := float(PixelParticles.PRESETS.dust.shade)
	var shaded := COLOURS.map(func(colour: Color) -> Color: return PixelParticles._shaded(colour,shade))
	var first := particles._colour_of(0,1.0)
	var lefts_follow := true
	for frame in range(5):
		particles._process(FRAME)
		lefts_follow = lefts_follow and is_equal_approx(particles._left_of(0),particles._life[0]/particles._span[0])
	check(particles._flags[0]==0 and shaded.has(first) and particles._colour_of(0,0.1)==first and lefts_follow,
		"a preset without the options keeps one colour and shrinks with its life frame by frame")
	_empty(particles)

func _check_steps(particles: PixelParticles) -> void:
	particles.emit("puff",AT,COLOURS)
	var shade := float(PixelParticles.PRESETS.puff.shade)
	var looks: Array = []
	var ages: Array = []
	while particles.active>0 and particles._life[0]>FRAME:
		looks.append([particles._left_of(0),particles._colour_of(0,particles._left_of(0))])
		ages.append(particles._span[0]-particles._life[0])
		particles._process(FRAME)
	var on_beat := true
	for index in range(1,looks.size()):
		var changed: bool = looks[index]!=looks[index-1]
		var beat_passed := floori(float(ages[index])/PixelParticles.BEAT_S)!=floori(float(ages[index-1])/PixelParticles.BEAT_S)
		on_beat = on_beat and (not changed or beat_passed)
	var walked: Array = looks.map(func(look: Array) -> Color: return look[1])
	var ramp: Array = [PixelParticles._shaded(COLOURS[0],shade),PixelParticles._shaded(COLOURS[1],shade),PixelParticles._shaded(COLOURS[2],shade)]
	var in_order: bool = walked.size()>0 and walked[0]==ramp[0] and walked.has(ramp[1]) and walked[walked.size()-1]==ramp[2] and walked.find(ramp[1])<walked.find(ramp[2])
	check(looks.size()>3 and on_beat,"a stepped preset changes its size and colour only on the beat")
	check(in_order,"a ramp walks its colours in their order: first, middle, last")
	_empty(particles)

func _check_bounce(particles: PixelParticles) -> void:
	particles.emit("chunks",AT,COLOURS,1.0/float(PixelParticles.PRESETS.chunks.count))
	check(particles.active==1 and is_nan(particles._floor[0]),"without ground in reach a landing preset falls on as before")
	# Its floor where it was emitted, a long life to watch it land.
	particles._floor[0] = AT.y
	particles._life[0] = LONG_LIFE
	particles._span[0] = LONG_LIFE
	var lowest := INF
	var hops := 0
	while particles.active>0 and particles._life[0]>LONG_LIFE-WATCH_S:
		var before := particles._velocity[0].y
		particles._process(FRAME)
		lowest = minf(lowest,particles._position[0].y)
		if before<0.0 and particles._velocity[0].y>0.0: hops += 1
	var lying := particles._velocity[0]
	check(lowest>=AT.y-0.001 and hops>=1 and hops<=PixelParticles.MAX_BOUNCES,"a landing preset hops on its floor, never below it (%d hops)" % hops)
	check(is_equal_approx(particles._position[0].y,AT.y) and lying.y==0.0 and Vector2(lying.x,lying.z).length()<0.01,"after its hops it lies and rolls out")
	_empty(particles)
	particles.emit("splash",AT,COLOURS)
	check(is_nan(particles._floor[0]),"a liquid never lands: it falls on into the water")
	_empty(particles)

func _check_floor(particles: PixelParticles) -> void:
	var slab := StaticBody3D.new()
	slab.collision_layer = PhysicsLayers.GROUND
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = SLAB
	shape.shape = box
	slab.add_child(shape)
	slab.position = Vector3(AT.x,-SLAB.y*0.5,AT.z)
	root.add_child(slab)
	await physics_frame
	await physics_frame
	particles.emit("chunks",Vector3(AT.x,0.5,AT.z),COLOURS,1.0/float(PixelParticles.PRESETS.chunks.count))
	check(particles.active==1 and is_equal_approx(particles._floor[0],0.0) and is_equal_approx(particles._ground[0],0.0),"its floor is the ground under its burst")
	_empty(particles)
	slab.free()

func _check_kill(particles: PixelParticles) -> void:
	particles.emit("dust",AT,[COLOURS[0]],1.0/float(PixelParticles.PRESETS.dust.count))
	particles.emit("puff",AT,COLOURS,1.0/float(PixelParticles.PRESETS.puff.count))
	var middle := particles._colour_middle[1]
	particles._kill(0)
	check(particles.active==1 and particles._flags[0]==(PixelParticles.STEPS|PixelParticles.RAMP) and particles._colour_middle[0]==middle,
		"a particle taken out moves the last one into its slot with its steps and its ramp")
	_empty(particles)
	particles.emit("dust",AT,[COLOURS[0]],1.0/float(PixelParticles.PRESETS.dust.count))
	particles.emit("chunks",AT,COLOURS,1.0/float(PixelParticles.PRESETS.chunks.count))
	particles._floor[1] = AT.y
	particles._hops[1] = 1
	particles._kill(0)
	check(particles.active==1 and particles._floor[0]==AT.y and particles._hops[0]==1 and is_equal_approx(particles._bounce[0],float(PixelParticles.PRESETS.chunks.bounce)),
		"and with its floor, its bounce and its hops left")
	_empty(particles)
