class_name PixelParticles
extends Node3D
## Reusable pixel-art particle engine (A3 feedback 2026-09-26, look "pixel
## chunks + dust"): one pooled MultiMesh of camera-facing square quads,
## simulated on the CPU (a few hundred live particles cost well under 1 ms).
## Sizes are whole texels (1/32 m) and shrink in steps; positions snap to the
## texel grid, so particles read as pixel art. Opaque, unshaded, no shadows:
## no sorting, cheap in the Compatibility renderer. Each particle goes with
## the cave view and the Riss-Sog as one piece with the ground it rose from
## (SHADER; user 2026-10-16): its custom data holds the height it was
## emitted at.
## Use: emit(preset, position, colours[, amount scale, direction]). Presets
## live in PRESETS (chunks, dust, place, sparkle, footstep, cover_burst, stomp, splash, embers,
## rime, ripple, wake, trail_ring, bow, displace, crust, puff, afterglow, wisp);
## new effects add a preset, not a new system. Spell presets step
## their look on the world's beat (spells improvement plan, user 2026-10-21:
## motion smooth, colour, size and fade stepped on the 100 ms beat).

const MAX_PARTICLES := 1536
const TEXEL := 1.0/32.0
const SHADER := preload("res://art/shaders/world/dr_world_pixel_particles.gdshader")
## count, speed [min, max], up [min, max], gravity (m/s², negative floats
## up), drag (1/s), life [min, max] s, size [min, max] texels, shade:
## brighten (+) or darken (-); optional: spread (share of the speed thrown
## in a random direction beside `direction`'s, default 1), jitter (m of
## random offset round the spawn point, default JITTER), even (the
## random directions evenly spaced round the circle: a clean ring), steps
## (size and colour change only on the beat, BEAT_S, counted from its birth),
## ramp (the colours are a ramp it steps through over its life in their
## order, first, middle, last, instead of one picked at random; shaded each)
## and bounce (it lands on the ground under its burst and hops back with this
## share of its fall's speed, 0 to lie where it lands; without it a particle
## never lands: liquids fall on into the water).
const PRESETS := {
	"chunks":{"count":10,"speed":[0.6,1.6],"up":[1.8,3.0],"gravity":9.0,"drag":0.6,"life":[0.45,0.8],"size":[2,3],"shade":0.0,"bounce":0.45},
	"dust":{"count":6,"speed":[0.3,0.8],"up":[0.2,0.5],"gravity":-0.4,"drag":3.0,"life":[0.35,0.6],"size":[3,5],"shade":0.35},
	"place":{"count":8,"speed":[0.8,1.3],"up":[0.1,0.3],"gravity":1.0,"drag":4.0,"life":[0.25,0.45],"size":[2,4],"shade":0.25,"bounce":0.0},
	"sparkle":{"count":14,"speed":[0.2,0.7],"up":[0.8,1.8],"gravity":-0.6,"drag":1.5,"life":[0.6,1.1],"size":[1,2],"shade":0.4},
	"footstep":{"count":3,"speed":[0.25,0.5],"up":[0.15,0.35],"gravity":0.6,"drag":4.0,"life":[0.22,0.38],"size":[2,3],"shade":0.2,"bounce":0.0},
	# What a ground layer throws aside where something lands or strikes it
	# (GroundCoverParticles.burst; snow, user 2026-09-29): lumps up and out
	# that fall back and lie where they land.
	"cover_burst":{"count":16,"speed":[0.5,1.8],"up":[1.0,2.2],"gravity":6.0,"drag":0.8,"life":[0.5,0.7],"size":[2,2],"shade":0.0,"bounce":0.0},
	# A heavy foot (Footfalls.HEAVY): earth thrown up and aside, falling back.
	"stomp":{"count":5,"speed":[0.5,1.3],"up":[0.6,1.5],"gravity":6.0,"drag":1.6,"life":[0.4,0.75],"size":[2,4],"shade":0.1,"bounce":0.3},
	"splash":{"count":6,"speed":[0.3,0.7],"up":[0.8,1.4],"gravity":7.0,"drag":1.0,"life":[0.3,0.5],"size":[1,2],"shade":0.3},
	# Status feedback on the figure (fragment mobs 2026-09-29): burning embers rise, rime drifts down.
	"embers":{"count":3,"speed":[0.05,0.2],"up":[0.5,1.0],"gravity":-0.8,"drag":1.2,"life":[0.5,0.9],"size":[1,2],"shade":0.3},
	# Sparks struck off a hard thing (the Erzknacker's mandibles on its vein).
	"sparks":{"count":5,"speed":[0.6,1.6],"up":[0.6,1.6],"gravity":7.0,"drag":1.0,"life":[0.18,0.35],"size":[1,1],"shade":0.0,"bounce":0.4},
	"rime":{"count":3,"speed":[0.1,0.3],"up":[0.1,0.3],"gravity":0.6,"drag":2.0,"life":[0.5,0.8],"size":[1,1],"shade":0.2,"bounce":0.0},
	# Water rings round wading and swimming legs (user 2026-09-30): flat, outward, no lift.
	"ripple":{"count":14,"speed":[0.75,0.85],"up":[0.0,0.0],"gravity":0.0,"drag":2.2,"life":[0.45,0.6],"size":[1,1],"shade":0.35},
	# A body moving through liquid (LiquidWake, user 2026-10-07): the two
	# arms of its V-shaped wake (one particle each, its velocity exactly the
	# given direction: speed 1, no spread, no jitter, so the arms are
	# straight lines), the bow wave ahead of it, the water it displaces
	# thrown aside, a dark crust in lava.
	"wake":{"count":1,"speed":[0.88,1.12],"up":[0.0,0.0],"gravity":0.0,"drag":0.5,"life":[1.1,1.4],"size":[2,3],"shade":0.0,"spread":0.1,"jitter":0.02},
	# Rings a body leaves behind it in water, expanding where they were set.
	"trail_ring":{"count":18,"speed":[0.36,0.4],"up":[0.0,0.0],"gravity":0.0,"drag":0.9,"life":[0.9,1.1],"size":[1,1],"shade":0.3,"jitter":0.0,"even":true},
	"bow":{"count":1,"speed":[1.0,1.0],"up":[0.0,0.0],"gravity":0.0,"drag":2.5,"life":[0.35,0.45],"size":[1,2],"shade":0.1,"spread":0.0,"jitter":0.0},
	"displace":{"count":1,"speed":[0.9,1.1],"up":[0.5,0.9],"gravity":6.0,"drag":1.5,"life":[0.25,0.4],"size":[1,2],"shade":0.15,"spread":0.15,"jitter":0.02},
	"crust":{"count":3,"speed":[0.0,0.03],"up":[0.0,0.0],"gravity":0.0,"drag":4.0,"life":[2.0,3.0],"size":[2,3],"shade":0.0,"jitter":0.08},
	# A spell's launch (spells improvement package 4a): the puff it leaves the
	# hand with, the motes of the hand's after-glow; each steps its colour and
	# size on the beat.
	"puff":{"count":6,"speed":[0.25,0.6],"up":[0.15,0.4],"gravity":-0.3,"drag":3.0,"life":[0.3,0.5],"size":[2,4],"shade":0.0,"jitter":0.06,"steps":true,"ramp":true},
	"afterglow":{"count":3,"speed":[0.05,0.15],"up":[0.1,0.3],"gravity":-0.4,"drag":1.5,"life":[0.3,0.5],"size":[1,1],"shade":0.3,"jitter":0.05,"steps":true,"ramp":true},
	# The smoke, steam or dust a bolt draws behind it (bolt v2 sustain, user
	# 2026-10-25): a few puffs left where it flew, rising slowly and drifting
	# back, stepping through their ramp on the beat.
	"wisp":{"count":1,"speed":[0.05,0.15],"up":[0.15,0.35],"gravity":-0.5,"drag":2.5,"life":[0.45,0.8],"size":[3,5],"shade":0.0,"jitter":0.04,"steps":true,"ramp":true},
	# Bubbles breaking at the surface over a defeated fish (fish F6, user
	# 2026-10-27): a few small ones bobbing up and gone, on the beat.
	"bubbles":{"count":6,"speed":[0.05,0.2],"up":[0.3,0.6],"gravity":1.5,"drag":2.0,"life":[0.35,0.6],"size":[1,2],"shade":0.3,"jitter":0.1,"steps":true},
	# The glide's rift lightning (GlideLightning, user 2026-10-27): a spark
	# trickling down from its rim or its wings' trailing edge, and the sparks
	# it tears into when it closes; each steps through its ramp on the beat.
	"glide_drip":{"count":1,"speed":[0.05,0.2],"up":[0.0,0.1],"gravity":2.5,"drag":1.5,"life":[0.4,0.7],"size":[1,1],"shade":0.3,"jitter":0.03,"steps":true,"ramp":true},
	"glide_tear":{"count":7,"speed":[0.3,1.0],"up":[0.1,0.5],"gravity":3.0,"drag":1.6,"life":[0.3,0.55],"size":[1,1],"shade":0.2,"jitter":0.05,"steps":true,"ramp":true},
}
## Random offset (m) round a burst's spawn point.
const JITTER := 0.12
## The world's beat (s), and a ramp's steps: past these shares of a life its
## middle colour, then its last.
const BEAT_S := 0.1
const RAMP_MIDDLE := 1.0/3.0
const RAMP_LAST := 2.0/3.0
## A particle's flags: it steps on the beat, it walks a ramp.
const STEPS := 1
const RAMP := 2
## A landing preset's floor: the ground under its burst (FLOOR_MASK, one ray
## from FLOOR_ABOVE_M over the point down to FLOOR_BELOW_M under it; none in
## reach and it falls on as before). It hops at most MAX_BOUNCES times,
## keeping BOUNCE_SLIDE of its speed along the ground on each, a hop slower
## than REST_SPEED (m/s) ends them, and lying it rolls out under ROLL_DRAG
## (1/s) (user 2026-10-24: several hops, then rolling out).
const FLOOR_MASK := PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES
const FLOOR_ABOVE_M := 0.3
const FLOOR_BELOW_M := 4.0
const MAX_BOUNCES := 3
const BOUNCE_SLIDE := 0.7
const REST_SPEED := 0.25
const ROLL_DRAG := 6.0

var multimesh: MultiMesh
var active := 0
var _position := PackedVector3Array()
var _velocity := PackedVector3Array()
var _life := PackedFloat32Array()
var _span := PackedFloat32Array()
var _size := PackedFloat32Array()
var _gravity := PackedFloat32Array()
var _drag := PackedFloat32Array()
var _colour := PackedColorArray()
## A ramp's middle and last colours, and each particle's flags (STEPS, RAMP).
var _colour_middle := PackedColorArray()
var _colour_last := PackedColorArray()
var _flags := PackedByteArray()
## The height each particle was emitted at (its foot's, for the views): its
## floor's where it has one.
var _ground := PackedFloat32Array()
## Each particle's floor (NAN: none), its bounce and its hops left.
var _floor := PackedFloat32Array()
var _bounce := PackedFloat32Array()
var _hops := PackedByteArray()
var _random := RandomNumberGenerator.new()

func _ready() -> void:
	name = "PixelParticles"
	top_level = true
	for array: Variant in [_position,_velocity]: (array as Variant).resize(MAX_PARTICLES)
	for array: Variant in [_life,_span,_size,_gravity,_drag,_ground,_floor,_bounce]: (array as Variant).resize(MAX_PARTICLES)
	for array: Variant in [_colour,_colour_middle,_colour_last]: (array as Variant).resize(MAX_PARTICLES)
	_flags.resize(MAX_PARTICLES)
	_hops.resize(MAX_PARTICLES)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	multimesh.mesh = quad
	multimesh.instance_count = MAX_PARTICLES
	multimesh.visible_instance_count = 0
	var look := ShaderMaterial.new()
	look.shader = SHADER
	quad.material = look
	var node := MultiMeshInstance3D.new()
	node.name = "Pool"
	node.multimesh = multimesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Particles fly around the whole world: never cull the pool by its AABB.
	node.custom_aabb = AABB(Vector3(-1e5,-1e3,-1e5),Vector3(2e5,2e3,2e5))
	add_child(node)

## Spawns one preset burst at `at`. `colours` are picked at random per
## particle; `scale` multiplies the count; `direction` biases the spread;
## `strength` scales the particles' life and size (at least one texel).
func emit(preset: String, at: Vector3, colours: Array, scale: float = 1.0, direction: Vector3 = Vector3.ZERO, strength: float = 1.0, floor: float = NAN) -> void:
	var spec: Dictionary = PRESETS.get(preset,{})
	if spec.is_empty() or colours.is_empty(): return
	var count := maxi(1,roundi(float(spec.count)*scale))
	var phase := _random.randf()*TAU
	# A landing preset's floor: the one given (what lies on the ground and
	# is no body: a ground layer's surface), else the ground under it.
	var landing := NAN
	if spec.has("bounce"): landing = floor if not is_nan(floor) else _floor_under(at)
	for i in range(count):
		if active>=MAX_PARTICLES: return
		var k := active
		active += 1
		var angle := phase+TAU*float(i)/float(count) if bool(spec.get("even",false)) else _random.randf()*TAU
		var speed := _random.randf_range(spec.speed[0],spec.speed[1])
		var flat := Vector3(cos(angle),0.0,sin(angle))*speed*float(spec.get("spread",1.0))+direction*speed
		var jitter := float(spec.get("jitter",JITTER))
		_ground[k] = at.y if is_nan(landing) else landing
		_floor[k] = landing
		_bounce[k] = float(spec.get("bounce",0.0))
		_hops[k] = MAX_BOUNCES
		_position[k] = at+Vector3(_random.randf_range(-jitter,jitter),_random.randf_range(0.0,0.08) if jitter>=JITTER else 0.0,_random.randf_range(-jitter,jitter))
		_velocity[k] = flat+Vector3.UP*_random.randf_range(spec.up[0],spec.up[1])
		_span[k] = _random.randf_range(spec.life[0],spec.life[1])*strength
		_life[k] = _span[k]
		_size[k] = maxf(1.0,roundf(float(_random.randi_range(spec.size[0],spec.size[1]))*strength))
		_gravity[k] = float(spec.gravity)
		_drag[k] = float(spec.drag)
		var shade := float(spec.shade)
		var ramp := bool(spec.get("ramp",false))
		_flags[k] = (STEPS if bool(spec.get("steps",false)) else 0)|(RAMP if ramp else 0)
		var colour: Color = colours[0] if ramp else colours[_random.randi()%colours.size()]
		_colour[k] = _shaded(colour,shade)
		if ramp:
			_colour_middle[k] = _shaded(colours[mini(1,colours.size()-1)],shade)
			_colour_last[k] = _shaded(colours[colours.size()-1],shade)

func _process(delta: float) -> void:
	if active==0:
		multimesh.visible_instance_count = 0
		return
	var camera := get_viewport().get_camera_3d()
	var basis := camera.global_transform.basis if camera!=null else Basis.IDENTITY
	# A strong hit's picture holds in co-op (PictureHold): what is out stands
	# still, what comes out meanwhile shows where it starts.
	var step := 0.0 if PictureHold.held(self) else delta
	var k := 0
	while k<active:
		_life[k] -= step
		if _life[k]<=0.0:
			_kill(k)
			continue
		var velocity := _velocity[k]
		velocity.y -= _gravity[k]*step
		velocity *= maxf(0.0,1.0-_drag[k]*step)
		var position := _position[k]+velocity*step
		if not is_nan(_floor[k]) and position.y<=_floor[k] and velocity.y<=0.0:
			position.y = _floor[k]
			velocity = _land(k,velocity,step)
		_velocity[k] = velocity
		_position[k] = position
		# Shrink in whole texels over the last half of the life; a stepped
		# particle's look follows its age in whole beats.
		var left := _left_of(k)
		var texels := maxf(1.0,ceilf(_size[k]*minf(1.0,left*2.0)))
		var at := (_position[k]/TEXEL).floor()*TEXEL
		multimesh.set_instance_transform(k,Transform3D(basis.scaled(Vector3.ONE*texels*TEXEL),at))
		multimesh.set_instance_color(k,_colour_of(k,left))
		multimesh.set_instance_custom_data(k,Color(_ground[k],0.0,0.0,0.0))
		k += 1
	multimesh.visible_instance_count = active

## The share of particle `k`'s life left (a stepped one's in whole beats).
func _left_of(k: int) -> float:
	var age := _span[k]-_life[k]
	if _flags[k]&STEPS: age = floorf(age/BEAT_S)*BEAT_S
	return 1.0-age/_span[k]

## Particle `k`'s colour with `left` of its life left: a ramp's step, else its own.
func _colour_of(k: int, left: float) -> Color:
	if not _flags[k]&RAMP: return _colour[k]
	var walked := 1.0-left
	if walked>=RAMP_LAST: return _colour_last[k]
	if walked>=RAMP_MIDDLE: return _colour_middle[k]
	return _colour[k]

## Particle `k` meets its floor moving at `velocity`: it hops back up by its
## bounce while it has hops and the hop is fast enough, else it lies and rolls
## out.
func _land(k: int, velocity: Vector3, delta: float) -> Vector3:
	var hop := -velocity.y*_bounce[k]
	if _hops[k]>0 and hop>=REST_SPEED:
		_hops[k] -= 1
		return Vector3(velocity.x*BOUNCE_SLIDE,hop,velocity.z*BOUNCE_SLIDE)
	_hops[k] = 0
	return Vector3(velocity.x,0.0,velocity.z)*maxf(0.0,1.0-ROLL_DRAG*delta)

## The ground's height under `at` (FLOOR_MASK), NAN with none in reach or
## outside a world.
func _floor_under(at: Vector3) -> float:
	if not is_inside_tree(): return NAN
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*FLOOR_ABOVE_M,at+Vector3.DOWN*FLOOR_BELOW_M,FLOOR_MASK))
	return float((hit.position as Vector3).y) if not hit.is_empty() else NAN

## Swap-remove: the last live particle takes slot `k`.
func _kill(k: int) -> void:
	active -= 1
	if k==active: return
	_position[k] = _position[active]
	_velocity[k] = _velocity[active]
	_life[k] = _life[active]
	_span[k] = _span[active]
	_size[k] = _size[active]
	_gravity[k] = _gravity[active]
	_drag[k] = _drag[active]
	_colour[k] = _colour[active]
	_colour_middle[k] = _colour_middle[active]
	_colour_last[k] = _colour_last[active]
	_flags[k] = _flags[active]
	_ground[k] = _ground[active]
	_floor[k] = _floor[active]
	_bounce[k] = _bounce[active]
	_hops[k] = _hops[active]

## `colour` brightened (+) or darkened (-) by `shade`.
static func _shaded(colour: Color, shade: float) -> Color:
	return colour.lightened(shade) if shade>=0.0 else colour.darkened(-shade)
