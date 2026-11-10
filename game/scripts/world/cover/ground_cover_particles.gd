class_name GroundCoverParticles
extends Node3D
## What the ground cover throws up (split out of GroundCoverField,
## 2026-11-10): the odd blade bit, drop, spark or grain at the feet of the
## actors that move through it (the existing CPU particle system, like the
## tree leaves), and the one burst of snow or sand a landing or a blow
## throws aside (PixelParticles, the world's pixel particle pool: its lumps
## land and lie). GroundCoverField names the actors and the sets they stand
## in.

## Particles: only above this speed, for at most this many actors.
const PARTICLE_SPEED := 0.6
const MAX_EMITTERS := 6
## Emitters sit this high over the feet and spray from a sphere of this
## radius, within this cone (degrees) round up.
const EMIT_LIFT := 0.08
const EMIT_RADIUS := 0.2
const EMIT_SPREAD := 55.0
## Particle kinds, each fed by the GroundCover.STYLES key of its name (its
## tones): per emitter amount, lifetime (s), launch speed range, gravity
## (m/s², negative rises), spin (degrees/s), texel size and whether it
## glows (unshaded).
## - bits: blade (snow: flake) bits that spin up and away;
## - drops: low splashes that fall fast (wet sets, user 2026-09-29 swamp);
## - sparks: slowly rising glowing motes (magic, user 2026-09-29);
## - grains: low sand grains that fall back at once (desert).
const PARTICLES := {
	"bits":{"amount":3,"seconds":0.8,"speed":Vector2(0.6,1.3),"gravity":3.2,"spin":180.0,"px":Vector2(1,2),"glow":false},
	"drops":{"amount":2,"seconds":0.5,"speed":Vector2(0.4,0.9),"gravity":6.0,"spin":0.0,"px":Vector2(1,2),"glow":false},
	"sparks":{"amount":2,"seconds":1.2,"speed":Vector2(0.3,0.6),"gravity":-0.4,"spin":0.0,"px":Vector2(1,1),"glow":true},
	"grains":{"amount":4,"seconds":0.45,"speed":Vector2(0.4,0.9),"gravity":5.0,"spin":0.0,"px":Vector2(1,1),"glow":false},
}
## A burst (a style's "burst" tones; snow, user 2026-09-29): the pixel
## particle preset it is thrown with.
const BURST_PRESET := "cover_burst"

var _emitters: Dictionary = {}       # instance id -> {PARTICLES kind -> CPUParticles3D}
static var _particle_meshes: Dictionary = {}   # "set|kind" -> QuadMesh

func _init() -> void:
	name = "Particles"

## Particles at the feet of a moving actor: blade bits (and a style's
## sparks) of the cover it walks in (`covered` set) and, on a wet set
## (`ground` set, wading through its pools too), the odd water or mud drop.
func follow(actor: Node3D, id: int, ground: String, covered: String) -> void:
	var pair: Dictionary = _emitters.get(id,{})
	var speed := 0.0
	if actor is CharacterBody3D: speed = Vector2((actor as CharacterBody3D).velocity.x,(actor as CharacterBody3D).velocity.z).length()
	var moving := speed>=PARTICLE_SPEED
	if not moving and pair.is_empty(): return
	var wanted := {}
	for kind: String in PARTICLES:
		var from_set := ground if kind=="drops" else covered
		wanted[kind] = from_set if moving and not from_set.is_empty() and GroundCover.style_of(from_set).has(kind) else ""
	if pair.is_empty():
		if wanted.values().all(func(value: String) -> bool: return value.is_empty()): return
		if _emitters.size()>=MAX_EMITTERS: return
		_emitters[id] = pair
	for kind: String in wanted:
		var emitter: CPUParticles3D = pair.get(kind)
		var from_set: String = wanted[kind]
		if emitter==null:
			if from_set.is_empty(): continue
			emitter = _make_emitter(kind)
			add_child(emitter)
			pair[kind] = emitter
		if not from_set.is_empty():
			var mesh := _particle_mesh(from_set,kind)
			if emitter.mesh!=mesh: emitter.mesh = mesh
		if not from_set.is_empty(): emitter.global_position = actor.global_position+Vector3(0.0,_lift(from_set),0.0)
		emitter.emitting = not from_set.is_empty()

## Frees the emitters of every actor that is not among `seen` (instance id
## -> true) any more.
func keep(seen: Dictionary) -> void:
	for id: int in _emitters.keys():
		if seen.has(id): continue
		for emitter: Node in (_emitters[id] as Dictionary).values(): emitter.queue_free()
		_emitters.erase(id)

## One burst of a set's "burst" tones thrown aside at `at`, from the
## world's pixel particle pool (none without one: a test, a tool); its
## lumps fall back onto `floor` (world y: the layer's surface there, which
## is a mesh and no body the pool could find).
func burst(at: Vector3, texture_set: String, floor: float) -> void:
	var falls := Footfalls.of(self)
	if falls==null or falls.particles==null: return
	var colours: Array = []
	for tone: Variant in GroundCover.style_of(texture_set).get("burst",[]): colours.append(Color.html(str(tone)))
	falls.particles.emit(BURST_PRESET,Vector3(at.x,maxf(at.y+_lift(texture_set),floor),at.z),colours,1.0,Vector3.ZERO,1.0,floor)

## How high over the feet a set's particles start: EMIT_LIFT, or the
## style's "particle_lift" (above a layer's surface: snow, sand).
static func _lift(texture_set: String) -> float:
	return float(GroundCover.style_of(texture_set).get("particle_lift",EMIT_LIFT))

## An emitter of one PARTICLES kind.
func _make_emitter(kind: String) -> CPUParticles3D:
	var spec: Dictionary = PARTICLES[kind]
	var emitter := CPUParticles3D.new()
	emitter.name = kind.capitalize()
	# Its engine material cannot cut it: it goes whole with the views (CutawayPieces).
	CutawayPieces.follow(emitter)
	emitter.amount = spec.amount
	emitter.lifetime = spec.seconds
	emitter.randomness = 1.0
	emitter.local_coords = false
	emitter.emitting = false
	emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	emitter.emission_sphere_radius = EMIT_RADIUS
	emitter.direction = Vector3.UP
	emitter.spread = EMIT_SPREAD
	emitter.initial_velocity_min = (spec.speed as Vector2).x
	emitter.initial_velocity_max = (spec.speed as Vector2).y
	emitter.gravity = Vector3(0.0,-float(spec.gravity),0.0)
	emitter.angular_velocity_min = -float(spec.spin)
	emitter.angular_velocity_max = float(spec.spin)
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return emitter

## A particle quad of one PARTICLES kind in a covered set's tones
## (GroundCover.STYLES entry of the kind's name; one tone per texel row, the
## props' pixel grid); glowing kinds are unshaded.
static func _particle_mesh(texture_set: String, kind: String) -> QuadMesh:
	var key := texture_set+"|"+kind
	if _particle_meshes.has(key): return _particle_meshes[key]
	var spec: Dictionary = PARTICLES[kind]
	var px: Vector2 = spec.px
	var tones: Array = GroundCover.style_of(texture_set)[kind]
	var image := Image.create(int(px.x),int(px.y),false,Image.FORMAT_RGBA8)
	for row in range(int(px.y)):
		for column in range(int(px.x)): image.set_pixel(column,row,Color.html(str(tones[mini(row,tones.size()-1)])))
	var bit := QuadMesh.new()
	bit.size = px/GroundCover.PX_PER_METRE
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = 0.5
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Glowing kinds ignore the light: full brightness day and night.
	if bool(spec.glow): material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bit.material = material
	_particle_meshes[key] = bit
	return bit
