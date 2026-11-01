class_name BoltLaunchFx
extends RefCounted
## A projectile's launch at the hand (spells improvement plan, package 4a;
## user 2026-10-21/24). While its cast winds up a ring of the element's
## colours draws in round the hand in beat steps (the user picked it over
## motes and a forming core on stills, 2026-10-24). As the bolt leaves the
## hand a short light flashes there (through the shared FlashLimiter: steady
## and dimmed past it; the bolt's own launch clip is its sprite, BoltTrailFx),
## a puff of the element's smoke leaves the hand, the ground under it answers
## (dust in its colours, a splash on water) and the hand glows after, its
## light falling in beat steps. Its inputs carry no tool: a cast's id, its
## element, a hand and a foot provider and the share it wound up, so another
## player's casts can be shown the same way later (A5). Presentation only;
## one light per caster, one ring per cast winding up.

## The world's beat (s): the ring and the light step on it.
const BEAT_S := 0.1
## The ring: its radius from the wind-up's start to its end (m) and its band (m).
const RING_SHADER := preload("res://art/shaders/fx/dr_fx_hand_ring.gdshader")
const RING_FROM_M := 0.34
const RING_TO_M := 0.08
const RING_BAND_M := 0.05
const RING_TEXEL := 0.0158
## The hand's light: a flash as the bolt leaves (energy, range m) for
## FLASH_BEATS, then an after-glow from GLOW_ENERGY falling to nothing over
## GLOW_BEATS (dimmed after the stills, user 2026-10-24).
const FLASH_ENERGY := 1.4
const FLASH_RANGE_M := 2.0
const FLASH_BEATS := 1
const GLOW_ENERGY := 0.45
const GLOW_BEATS := 3
## Its falloff toward the range's edge (OmniLight3D.omni_attenuation, as the
## game's other glows): soft at its rim, never a lit disc (user 2026-10-24:
## a subtle soft-focus).
const LIGHT_ATTENUATION := 1.6
## The puff and the after-glow's motes (PixelParticles presets), the share
## the smoke darkens over its ramp.
const PUFF := "puff"
const GLOW_MOTES := "afterglow"
const SMOKE_DARKEN := 0.45
## The ground's answer under the hand: how far below it may lie (m), its
## preset by surface (GroundSurface), its scale.
const GROUND_BELOW_M := 1.8
const GROUND_PRESETS := {"water":"splash"}
const GROUND_PRESET := "dust"
const GROUND_SCALE := 0.8

var world: Node3D
## Casts winding up: id -> {element, hand, foot, share, shown (the share it
## shows, held to the beat), age, beat, ring, seen}.
var _charges: Dictionary = {}
## Ticks run (a charge not shown since the last one is over).
var _ticks := 0
var _light: OmniLight3D
## The hand light's beats left (its flash's, then its glow's), the time left
## in its beat, its brightness share (dimmed past the flash budget), where it
## glows and in whose colours.
var _beats_left := 0
var _beat_left := 0.0
var _dim := 1.0
var _glow_at := Vector3.ZERO
var _glow_element := ""

## A cast `cast_id` of `element` winds up, `share` of the way to its contact
## (0..1), its hand and its foot read from `hand` and `foot` (Callables ->
## Vector3). Call it every frame of the wind-up; a charge not shown for a
## tick goes by itself.
func charge(cast_id: int, element: String, hand: Callable, foot: Callable, share: float) -> void:
	if world==null or not hand.is_valid(): return
	var entry: Dictionary = _charges.get(cast_id,{})
	if entry.is_empty():
		entry = {"element":element,"hand":hand,"foot":foot,"share":0.0,"shown":0.0,"age":0.0,"beat":0,"ring":null}
		_charges[cast_id] = entry
		_show_ring(entry)
	entry.share = clampf(share,0.0,1.0)
	entry.seen = _ticks
	_place_ring(entry)

## The bolt of `cast_id` leaves the hand at `at` along `heading`: its charge
## goes, the light flashes (dimmed past the flash budget), its puff leaves the
## hand, the ground under it answers (`ground_at`: a point -> the ground's
## height there, NAN over a gap) and the hand glows after.
func launch(cast_id: int, element: String, at: Vector3, heading: Vector3, ground_at: Callable = Callable()) -> void:
	_end_charge(cast_id)
	if world==null: return
	var limiter := FlashLimiter.of(world)
	_dim = 1.0 if limiter==null or limiter.flash() else FlashLimiter.DIMMED
	_glow_at = at
	_glow_element = element
	_beats_left = FLASH_BEATS+GLOW_BEATS
	_beat_left = BEAT_S
	_light_now()
	var look := RiftFx.style(element)
	var particles := _particles()
	if particles!=null:
		var mid: Color = look.mid
		var edge: Color = look.edge
		particles.emit(PUFF,at,[mid,edge,edge.darkened(SMOKE_DARKEN)],1.0,-heading)
		_ground_answer(particles,at,ground_at)

## The wind-up of `cast_id` ends without a launch (dropped, refused): its
## charge goes.
func cancel(cast_id: int) -> void:
	_end_charge(cast_id)

## One frame: the rings by their share, a charge not shown since the last tick
## gone; the hand light steps down on the beat.
func tick(delta: float) -> void:
	for cast_id: int in _charges.keys():
		var entry: Dictionary = _charges[cast_id]
		# Not shown since the last tick, or its caster gone: over.
		if int(entry.get("seen",-1))<_ticks or not (entry.hand as Callable).is_valid():
			_end_charge(cast_id)
			continue
		# The ring draws in on the beat, never smoothly, and shows it in the
		# beat's own frame.
		entry.age = float(entry.age)+delta
		var beat := floori(float(entry.age)/BEAT_S)
		if beat!=int(entry.beat):
			entry.beat = beat
			entry.shown = entry.share
			_place_ring(entry)
	_ticks += 1
	if _beats_left<=0: return
	_beat_left -= delta
	while _beat_left<=0.0 and _beats_left>0:
		_beats_left -= 1
		_beat_left += BEAT_S
		_light_now()

## Everything goes at once (the world closes, the tool rests).
func clear() -> void:
	for cast_id: int in _charges.keys(): _end_charge(cast_id)
	_beats_left = 0
	if is_instance_valid(_light):
		EffectLights.want(_light,0.0)
		_light.queue_free()
	_light = null

## The charge's ring appears round the hand.
func _show_ring(entry: Dictionary) -> void:
	var ring := MeshInstance3D.new()
	ring.name = "HandRing"
	ring.top_level = true
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE*(RING_FROM_M+RING_BAND_M)*2.0
	ring.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = RING_SHADER
	var look := RiftFx.style(str(entry.element))
	material.set_shader_parameter("core",look.core)
	material.set_shader_parameter("mid",look.mid)
	material.set_shader_parameter("band",RING_BAND_M)
	material.set_shader_parameter("texel",RING_TEXEL)
	ring.material_override = material
	world.add_child(ring)
	entry.ring = ring

## The ring at the hand now, drawn in by the share it shows.
func _place_ring(entry: Dictionary) -> void:
	var ring: Variant = entry.ring
	if not is_instance_valid(ring): return
	var at: Vector3 = (entry.hand as Callable).call()
	var mesh := ring as MeshInstance3D
	mesh.global_position = at
	var material := mesh.material_override as ShaderMaterial
	material.set_shader_parameter("radius",lerpf(RING_FROM_M,RING_TO_M,float(entry.shown)))
	var foot: Callable = entry.foot
	material.set_shader_parameter("piece_foot",foot.call() if foot.is_valid() else at)

## The charge of `cast_id` goes, its ring freed.
func _end_charge(cast_id: int) -> void:
	var entry: Dictionary = _charges.get(cast_id,{})
	_charges.erase(cast_id)
	if entry.is_empty(): return
	var ring: Variant = entry.ring
	if is_instance_valid(ring): (ring as Node).queue_free()

## The hand light at its beat now: the flash, the glow falling in steps, then
## hidden; and the glow's motes on each glowing beat.
func _light_now() -> void:
	if world==null: return
	if not is_instance_valid(_light):
		_light = OmniLight3D.new()
		_light.name = "HandLight"
		_light.shadow_enabled = false
		_light.omni_attenuation = LIGHT_ATTENUATION
		_light.visible = false
		world.add_child(_light)
	_light.global_position = _glow_at
	_light.light_color = RiftFx.style(_glow_element).mid if not _glow_element.is_empty() else Color.WHITE
	if _beats_left<=0:
		EffectLights.want(_light,0.0)
		return
	var glowing := _beats_left<=GLOW_BEATS
	_light.omni_range = FLASH_RANGE_M
	var energy := GLOW_ENERGY*float(_beats_left)/float(GLOW_BEATS) if glowing else FLASH_ENERGY
	EffectLights.want(_light,energy*_dim)
	if glowing:
		var particles := _particles()
		var look := RiftFx.style(_glow_element)
		if particles!=null: particles.emit(GLOW_MOTES,_glow_at,[look.core,look.mid,look.edge])

## The ground under `at` answers the launch: dust in its colours, a splash on
## water; nothing over a gap or too far below.
func _ground_answer(particles: PixelParticles, at: Vector3, ground_at: Callable) -> void:
	if not ground_at.is_valid(): return
	var ground: float = ground_at.call(at)
	if is_nan(ground) or at.y-ground>GROUND_BELOW_M: return
	var spot := Vector3(at.x,ground,at.z)
	var surface := GroundSurface.at(world as GeneratedWorld,spot)
	var footfalls := Footfalls.of(world)
	var colours: Array = footfalls.ground_colours(spot) if footfalls!=null else []
	if colours.is_empty(): return
	particles.emit(str(GROUND_PRESETS.get(surface,GROUND_PRESET)),spot,colours,GROUND_SCALE)

## The world's particle pool (null outside the game).
func _particles() -> PixelParticles:
	var footfalls := Footfalls.of(world) if world!=null and world.is_inside_tree() else null
	return footfalls.particles if footfalls!=null else null
