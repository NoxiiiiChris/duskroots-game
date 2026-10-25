class_name LiquidRipples
extends RefCounted
## The wave sources LiquidWake keeps for the water's surface (W0 "reactive
## water", user 2026-10-24): rings that run out from where a body or a blow
## stirred the water, and the bodies standing in it this frame (their
## waterline). publish() hands them to the global shader texture TEXTURE (two
## texels a source, layout in liquid_waves.gdshaderinc) and its clock CLOCK
## (project.godot [shader_globals]); the one water surface, the floating
## leaves and the water plants draw the waves from them. A ring is a few
## numbers, not a simulated grid: the shader sums the rings' crest trains,
## so waves overlap and run out where the water ends.
##
## Presentation only: it drives nothing, and nothing of it is sent or saved.

## Ring slots (the oldest ring gives way) and body slots (the first bodies
## of a frame; LiquidWake follows the player first).
const RINGS := 24
const BODIES := 8
## How long (s) a ring runs (liquid_waves.gdshaderinc LIQUID_WAVE_LIFE).
const RING_LIFE := 3.0
const TEXELS_PER_SOURCE := 2
const FLOATS_PER_TEXEL := 4
## Floats a ring slot keeps: x, z, start, amplitude, wavelength.
const RING_FLOATS := 5
## The kind a source's second texel carries in its green channel.
const KIND_RING := 0.0
const KIND_BODY := 1.0
const TEXTURE := &"liquid_waves"
const CLOCK := &"liquid_waves_now"

## Scales every ring's amplitude (the look's strength; 1 the chosen one).
var strength := 1.0
## Per ring slot: x, z, start (s), amplitude (m) and wavelength (m).
var _rings := PackedFloat32Array()
var _next := 0
## This frame's bodies: (x, z, radius m).
var _bodies: Array[Vector3] = []
var _texture: ImageTexture

func _init() -> void:
	_rings.resize(RINGS*RING_FLOATS)
	_rings.fill(0.0)

## The sources' clock (s): the same for every ring, read by the shaders
## through CLOCK.
static func clock() -> float:
	return Time.get_ticks_msec()/1000.0

## A ring of `amplitude` m and `wavelength` m starting at `at` at time `now`.
func ring(at: Vector3, amplitude: float, wavelength: float, now: float) -> void:
	var base := _next*RING_FLOATS
	_rings[base] = at.x
	_rings[base+1] = at.z
	_rings[base+2] = now
	_rings[base+3] = amplitude*strength
	_rings[base+4] = wavelength
	_next = (_next+1)%RINGS

## A body of `radius` m standing in the water at `at` this frame (ignored
## once BODIES stand).
func body(at: Vector3, radius: float) -> void:
	if _bodies.size()<BODIES: _bodies.append(Vector3(at.x,at.z,radius))

## Forgets the last frame's bodies (LiquidWake calls it before following).
func begin() -> void:
	_bodies.clear()

## The rings still running at `now` (tests and debugging).
func running(now: float) -> int:
	var count := 0
	for i in RINGS:
		if _rings[i*RING_FLOATS+3]>0.0 and now-_rings[i*RING_FLOATS+2]<=RING_LIFE: count += 1
	return count

## The sources as the shaders read them: RINGS then BODIES sources of two
## RGBA float texels in one row.
func image() -> Image:
	var data := PackedFloat32Array()
	data.resize((RINGS+BODIES)*TEXELS_PER_SOURCE*FLOATS_PER_TEXEL)
	data.fill(0.0)
	for i in RINGS:
		var at := i*TEXELS_PER_SOURCE*FLOATS_PER_TEXEL
		for k in FLOATS_PER_TEXEL: data[at+k] = _rings[i*RING_FLOATS+k]
		data[at+FLOATS_PER_TEXEL] = _rings[i*RING_FLOATS+FLOATS_PER_TEXEL]
		data[at+FLOATS_PER_TEXEL+1] = KIND_RING
	for j in _bodies.size():
		var at := (RINGS+j)*TEXELS_PER_SOURCE*FLOATS_PER_TEXEL
		data[at] = _bodies[j].x
		data[at+1] = _bodies[j].y
		data[at+2] = _bodies[j].z
		data[at+FLOATS_PER_TEXEL+1] = KIND_BODY
	return Image.create_from_data((RINGS+BODIES)*TEXELS_PER_SOURCE,1,false,Image.FORMAT_RGBAF,data.to_byte_array())

## Hands the sources and the clock at `now` to the shaders. The texture is
## bound on every publish: another space (a cave's world) binds its own
## while it is shown, and the world shown again takes the global back.
func publish(now: float) -> void:
	var picture := image()
	if _texture==null: _texture = ImageTexture.create_from_image(picture)
	else: _texture.update(picture)
	_bind(TEXTURE,_texture)
	_bind(CLOCK,now)

## The texture publish() binds (tests).
func texture() -> ImageTexture:
	return _texture

## Sets the global shader parameter `parameter` (a test records it: the
## headless renderer keeps no globals).
func _bind(parameter: StringName, value: Variant) -> void:
	RenderingServer.global_shader_parameter_set(parameter,value)
