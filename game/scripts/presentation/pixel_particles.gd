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
## live in PRESETS (chunks, dust, place, sparkle, footstep, stomp, splash, embers,
## rime, ripple, wake, trail_ring, bow, displace, crust); new
## effects add a preset, not a new system.

const MAX_PARTICLES := 1536
const TEXEL := 1.0/32.0
const SHADER := preload("res://art/shaders/world/dr_world_pixel_particles.gdshader")
## count, speed [min, max], up [min, max], gravity (m/s², negative floats
## up), drag (1/s), life [min, max] s, size [min, max] texels, shade:
## brighten (+) or darken (-); optional: spread (share of the speed thrown
## in a random direction beside `direction`'s, default 1), jitter (m of
## random offset round the spawn point, default JITTER) and even (the
## random directions evenly spaced round the circle: a clean ring).
const PRESETS := {
	"chunks":{"count":10,"speed":[0.6,1.6],"up":[1.8,3.0],"gravity":9.0,"drag":0.6,"life":[0.45,0.8],"size":[2,3],"shade":0.0},
	"dust":{"count":6,"speed":[0.3,0.8],"up":[0.2,0.5],"gravity":-0.4,"drag":3.0,"life":[0.35,0.6],"size":[3,5],"shade":0.35},
	"place":{"count":8,"speed":[0.8,1.3],"up":[0.1,0.3],"gravity":1.0,"drag":4.0,"life":[0.25,0.45],"size":[2,4],"shade":0.25},
	"sparkle":{"count":14,"speed":[0.2,0.7],"up":[0.8,1.8],"gravity":-0.6,"drag":1.5,"life":[0.6,1.1],"size":[1,2],"shade":0.4},
	"footstep":{"count":3,"speed":[0.25,0.5],"up":[0.15,0.35],"gravity":0.6,"drag":4.0,"life":[0.22,0.38],"size":[2,3],"shade":0.2},
	# A heavy foot (Footfalls.HEAVY): earth thrown up and aside, falling back.
	"stomp":{"count":5,"speed":[0.5,1.3],"up":[0.6,1.5],"gravity":6.0,"drag":1.6,"life":[0.4,0.75],"size":[2,4],"shade":0.1},
	"splash":{"count":6,"speed":[0.3,0.7],"up":[0.8,1.4],"gravity":7.0,"drag":1.0,"life":[0.3,0.5],"size":[1,2],"shade":0.3},
	# Status feedback on the figure (fragment mobs 2026-09-29): burning embers rise, rime drifts down.
	"embers":{"count":3,"speed":[0.05,0.2],"up":[0.5,1.0],"gravity":-0.8,"drag":1.2,"life":[0.5,0.9],"size":[1,2],"shade":0.3},
	# Sparks struck off a hard thing (the Erzknacker's mandibles on its vein).
	"sparks":{"count":5,"speed":[0.6,1.6],"up":[0.6,1.6],"gravity":7.0,"drag":1.0,"life":[0.18,0.35],"size":[1,1],"shade":0.0},
	"rime":{"count":3,"speed":[0.1,0.3],"up":[0.1,0.3],"gravity":0.6,"drag":2.0,"life":[0.5,0.8],"size":[1,1],"shade":0.2},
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
}
## Random offset (m) round a burst's spawn point.
const JITTER := 0.12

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
## The height each particle was emitted at (its foot's, for the views).
var _ground := PackedFloat32Array()
var _random := RandomNumberGenerator.new()

func _ready() -> void:
	name = "PixelParticles"
	top_level = true
	for array: Variant in [_position,_velocity]: (array as Variant).resize(MAX_PARTICLES)
	for array: Variant in [_life,_span,_size,_gravity,_drag,_ground]: (array as Variant).resize(MAX_PARTICLES)
	_colour.resize(MAX_PARTICLES)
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
func emit(preset: String, at: Vector3, colours: Array, scale: float = 1.0, direction: Vector3 = Vector3.ZERO, strength: float = 1.0) -> void:
	var spec: Dictionary = PRESETS.get(preset,{})
	if spec.is_empty() or colours.is_empty(): return
	var count := maxi(1,roundi(float(spec.count)*scale))
	var phase := _random.randf()*TAU
	for i in range(count):
		if active>=MAX_PARTICLES: return
		var k := active
		active += 1
		var angle := phase+TAU*float(i)/float(count) if bool(spec.get("even",false)) else _random.randf()*TAU
		var speed := _random.randf_range(spec.speed[0],spec.speed[1])
		var flat := Vector3(cos(angle),0.0,sin(angle))*speed*float(spec.get("spread",1.0))+direction*speed
		var jitter := float(spec.get("jitter",JITTER))
		_ground[k] = at.y
		_position[k] = at+Vector3(_random.randf_range(-jitter,jitter),_random.randf_range(0.0,0.08) if jitter>=JITTER else 0.0,_random.randf_range(-jitter,jitter))
		_velocity[k] = flat+Vector3.UP*_random.randf_range(spec.up[0],spec.up[1])
		_span[k] = _random.randf_range(spec.life[0],spec.life[1])*strength
		_life[k] = _span[k]
		_size[k] = maxf(1.0,roundf(float(_random.randi_range(spec.size[0],spec.size[1]))*strength))
		_gravity[k] = float(spec.gravity)
		_drag[k] = float(spec.drag)
		var colour: Color = colours[_random.randi()%colours.size()]
		var shade := float(spec.shade)
		_colour[k] = colour.lightened(shade) if shade>=0.0 else colour.darkened(-shade)

func _process(delta: float) -> void:
	if active==0:
		multimesh.visible_instance_count = 0
		return
	var camera := get_viewport().get_camera_3d()
	var basis := camera.global_transform.basis if camera!=null else Basis.IDENTITY
	var k := 0
	while k<active:
		_life[k] -= delta
		if _life[k]<=0.0:
			_kill(k)
			continue
		var velocity := _velocity[k]
		velocity.y -= _gravity[k]*delta
		velocity *= maxf(0.0,1.0-_drag[k]*delta)
		_velocity[k] = velocity
		_position[k] += velocity*delta
		# Shrink in whole texels over the last half of the life.
		var left := _life[k]/_span[k]
		var texels := maxf(1.0,ceilf(_size[k]*minf(1.0,left*2.0)))
		var at := (_position[k]/TEXEL).floor()*TEXEL
		multimesh.set_instance_transform(k,Transform3D(basis.scaled(Vector3.ONE*texels*TEXEL),at))
		multimesh.set_instance_color(k,_colour[k])
		multimesh.set_instance_custom_data(k,Color(_ground[k],0.0,0.0,0.0))
		k += 1
	multimesh.visible_instance_count = active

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
	_ground[k] = _ground[active]
