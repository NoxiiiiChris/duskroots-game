class_name PlayerGlow
extends RefCounted
## The glow of the player's figure, moved out of player.gd (2026-10-10,
## player simulation plan P6): the night glow overlay over the sprite, the
## rift's own light on the world, the slow pulse of both and the element
## accents (colour and motes). Presentation only: it reads the figure's
## sprite and its dissolve and writes nothing the body's movement reads.
## The body calls `process` every frame and `sync_geometry` at the end of
## its physics tick; the sprite's frame changes call `sync_sprite`.

const WHITE_GLOW_SHADER := preload("res://art/shaders/character/dr_character_white_glow.gdshader")
# Live-tunable presentation of the night glow. The animation lab writes these;
# nothing else does, and they never leave memory.
const DEFAULTS := {
	"radius": 3.0,
	# Aura reach around the rift cracks only (texels); the outline keeps "radius".
	"rift_radius": 1.0,
	"strength": 2.35,
	"bloom": 0.55,
	"softness": 0.45,
	"light_power": 1.0,
	"core_tint": 1.0,
	"body_tint": 0.0,
	"body_depth": 0.30,
	"daylight_tint": 0.0,
	"colour": Color(0.92,0.97,1.0),
	"body_colour": Color(0.06,0.06,0.08)
}
const RIFT_LIGHT_ENERGY := 0.62
## Element accents (ENTITY-002): the cracks carry the element colour in daylight
## too; the black body never changes.
const ELEMENT_DAYLIGHT_TINT := 0.55
## Drift of the subtle element particles per element (gravity, m/s^2).
const ELEMENT_DRIFT := {"flame":Vector3(0,0.45,0),"sun":Vector3(0,0.35,0),
	"frost":Vector3(0,-0.25,0),"earth":Vector3(0,-0.3,0),"moon":Vector3(0,-0.1,0),
	"nature":Vector3(0.15,-0.12,0.1),"water":Vector3(0.25,-0.08,-0.15),"star":Vector3(0,0.12,0)}
const RIFT_LIGHT_RANGE := 5.0
## Underground the glow is the figure's only light (user 2026-10-09: it
## reaches about 7 m in a cave): its range and energy gain in full dark.
const CAVE_LIGHT_RANGE := 7.0
const CAVE_LIGHT_GAIN := 2.4
# Two slow, incommensurable sines. A single one reads as a mechanical loop; this
# pair only repeats visibly after roughly two minutes.
const PULSE_PRIMARY_HZ := 0.21
const PULSE_SECONDARY_HZ := 0.077
const PULSE_DEPTH := 0.16
const PULSE_LIGHT_GAIN := 1.35
const PULSE_LIGHT_LAG := 0.12

## The owning player (player.gd has no class_name, so it stays untyped).
var player
var overlay: AnimatedSprite3D
var material: ShaderMaterial
## Extra energy-line brightness while the rift hand is looked at (idle_hand).
var flare := 0.0
## Primary element shown by the accents; set from the PlayerEntity only.
var element := ""
var element_particles: CPUParticles3D
var depth := 0.0
var night_factor := 0.0
var tuning := DEFAULTS.duplicate(true)
var light: OmniLight3D
var elapsed := 0.0
var pulse := 1.0
# Development override so the animation lab can inspect the night glow at any
# hour. Negative means "off"; the atmosphere keeps full authority.
var night_preview := -1.0

func _init(owner: CharacterBody3D) -> void:
	player = owner

## The rift's light, a child of the body.
func build_light() -> void:
	# Deliberately a sibling of PlayerLight rather than part of it: the warm
	# CharacterLight halo stays switched off for the farmer, while the rift emits
	# its own cool light that follows the glow colour and the same pulse.
	light = OmniLight3D.new()
	light.name = "RiftNightLight"
	light.position = Vector3(0,1.15,0)
	light.omni_range = RIFT_LIGHT_RANGE
	light.omni_attenuation = 1.8
	light.shadow_enabled = false
	light.light_specular = 0.0
	light.light_bake_mode = Light3D.BAKE_DISABLED
	light.light_energy = 0.0
	light.visible = false
	player.add_child(light)

func build_overlay() -> void:
	material = ShaderMaterial.new()
	material.shader = WHITE_GLOW_SHADER
	material.render_priority = 1
	material.set_shader_parameter("depth_radius",player.SPRITE_DEPTH_RADIUS)
	overlay = AnimatedSprite3D.new()
	overlay.name = "WhiteNightGlow"
	overlay.sprite_frames = player.visual.sprite_frames
	overlay.no_depth_test = false
	overlay.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	overlay.material_override = material
	overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	overlay.visible = false
	player.add_child(overlay)
	sync_geometry()
	apply_tuning()

# The player owns the tunables, not the development panel, so they survive the
# panel being rebuilt or never opened at all. sync_sprite() writes a
# disjoint set of uniforms, so per-frame syncing can never clobber these.
func apply_tuning() -> void:
	if material!=null:
		var colour: Color = tuning.colour
		var body: Color = tuning.body_colour
		material.set_shader_parameter("glow_radius",float(tuning.radius))
		material.set_shader_parameter("rift_radius",float(tuning.get("rift_radius",tuning.radius)))
		material.set_shader_parameter("glow_strength",float(tuning.strength))
		material.set_shader_parameter("bloom_strength",float(tuning.bloom))
		material.set_shader_parameter("glow_softness",float(tuning.softness))
		material.set_shader_parameter("light_power",float(tuning.light_power))
		material.set_shader_parameter("core_tint",float(tuning.core_tint))
		material.set_shader_parameter("body_tint",float(tuning.body_tint))
		material.set_shader_parameter("body_depth",float(tuning.body_depth))
		material.set_shader_parameter("daylight_tint",float(tuning.daylight_tint))
		material.set_shader_parameter("glow_colour",Vector3(colour.r,colour.g,colour.b))
		material.set_shader_parameter("body_colour",Vector3(body.r,body.g,body.b))
	if overlay!=null:
		overlay.visible = overlay_wanted()
	if light!=null:
		# Pull the world light towards white so a saturated pick lights the ground
		# rather than flooding it with one flat hue.
		light.light_color = (tuning.colour as Color).lerp(Color.WHITE,0.25)

# The overlay also carries the colour overrides, so it has to stay on whenever
# a tint is meant to show outside the night window.
func overlay_wanted() -> bool:
	if player.figure_dissolve>0.0: return false
	if night_factor>0.01:
		return true
	return float(tuning.daylight_tint)>0.01 and (float(tuning.body_tint)>0.01 or float(tuning.core_tint)>0.01)

## Applies the PlayerEntity's element to the presentation (never the reverse).
func apply_element(element_id: String) -> void:
	var palette := ElementMatrix.palette(element_id)
	if palette.is_empty() or element_id==element: return
	element = element_id
	tuning.colour = palette.glow
	tuning.daylight_tint = ELEMENT_DAYLIGHT_TINT
	apply_tuning()
	_build_element_particles(element_id)

## A few slow, glowing motes around the body in the element's colour.
func _build_element_particles(element_id: String) -> void:
	if element_particles!=null:
		element_particles.queue_free()
	element_particles = CPUParticles3D.new()
	element_particles.name = "ElementParticles"
	element_particles.amount = 6
	element_particles.lifetime = 2.4
	element_particles.randomness = 1.0
	element_particles.local_coords = false
	element_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	element_particles.emission_sphere_radius = 0.42
	element_particles.position = Vector3(0,1.1,0)
	element_particles.direction = Vector3.UP
	element_particles.spread = 180.0
	element_particles.initial_velocity_min = 0.02
	element_particles.initial_velocity_max = 0.12
	element_particles.gravity = ELEMENT_DRIFT.get(element_id,Vector3.ZERO)
	var curve := Curve.new()
	curve.add_point(Vector2(0.0,0.0))
	curve.add_point(Vector2(0.2,1.0))
	curve.add_point(Vector2(0.75,1.0))
	curve.add_point(Vector2(1.0,0.0))
	element_particles.scale_amount_curve = curve
	var quad := QuadMesh.new()
	# Two texels of the character sprite: a pixel-sized mote.
	quad.size = Vector2.ONE*maxf(player.visual.pixel_size*2.0,0.03) if player.visual!=null else Vector2.ONE*0.03
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = ElementMatrix.PARTICLES.get(element_id,Color.WHITE)
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	quad.material = material
	element_particles.mesh = quad
	element_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	player.add_child(element_particles)

func set_tuning(key: String, value: Variant) -> void:
	if not tuning.has(key):
		return
	tuning[key] = value
	apply_tuning()

func reset_tuning() -> void:
	tuning = DEFAULTS.duplicate(true)
	apply_tuning()

# A breath, not a blink: flattened troughs and rounded crests.
func pulse_value(at: float) -> float:
	var wave := sin(at*TAU*PULSE_PRIMARY_HZ)*0.68+sin(at*TAU*PULSE_SECONDARY_HZ+1.7)*0.32
	wave = wave*(0.75+0.25*absf(wave))
	return 1.0+wave*PULSE_DEPTH

func process(delta: float) -> void:
	elapsed += delta
	pulse = pulse_value(elapsed)*(1.0+flare)
	if material!=null:
		material.set_shader_parameter("glow_pulse",pulse)
	update_light()

func update_light() -> void:
	if light==null:
		return
	# smoothstep keeps the ground dark through dusk; the raw night factor would
	# already be pooling light under the farmer in the late afternoon.
	var shaped := smoothstep(0.18,0.90,night_factor)
	light.visible = shaped>0.002
	# The light trails the sprite a little so the world reads as lit by the
	# character instead of the two blinking in lockstep.
	var light_pulse := 1.0+(pulse_value(elapsed-PULSE_LIGHT_LAG)-1.0)*PULSE_LIGHT_GAIN
	light.light_energy = RIFT_LIGHT_ENERGY*float(tuning.light_power)*shaped*light_pulse*lerpf(1.0,CAVE_LIGHT_GAIN,depth)

# This is an overlay, never a second interpretation of the authored sprite.
# Copy every geometric Sprite3D property so both billboards share the exact
# anchor, scale and camera-facing plane. Do not add a depth offset here: that
# would make the glow appear parallel-shifted along the map.
func sync_geometry() -> void:
	if overlay==null or player.visual==null:
		return
	overlay.position = player.visual.position
	overlay.rotation = player.visual.rotation
	overlay.scale = player.visual.scale
	overlay.pixel_size = player.visual.pixel_size
	overlay.offset = player.visual.offset
	overlay.centered = player.visual.centered
	overlay.flip_h = player.visual.flip_h
	overlay.flip_v = player.visual.flip_v
	overlay.billboard = player.visual.billboard
	overlay.texture_filter = player.visual.texture_filter

func sync_sprite() -> void:
	if not player.visual_assets_ready or material==null or overlay==null or player.visual==null or player.visual.sprite_frames==null:
		return
	if not player.visual.sprite_frames.has_animation(player.visual.animation) or player.visual.frame>=player.visual.sprite_frames.get_frame_count(player.visual.animation):
		return
	var frame_texture := player.visual.sprite_frames.get_frame_texture(player.visual.animation,player.visual.frame) as Texture2D
	if frame_texture==null:
		return
	overlay.animation = player.visual.animation
	overlay.set_frame_and_progress(player.visual.frame,player.visual.frame_progress)
	sync_geometry()
	overlay.visible = overlay_wanted()
	material.set_shader_parameter("sprite_texture",frame_texture)
	var size := frame_texture.get_size()
	if size.x>0 and size.y>0:
		material.set_shader_parameter("texel_size",Vector2(1.0/size.x,1.0/size.y))
	material.set_shader_parameter("night_factor",night_factor)

## How far underground the figure stands (0 open sky .. 1 a cave): the
## glow's light reaches further and stronger there.
func set_depth(value: float) -> void:
	depth = clampf(value,0.0,1.0)
	if light!=null: light.omni_range = lerpf(RIFT_LIGHT_RANGE,CAVE_LIGHT_RANGE,depth)
	update_light()

func set_night_factor(value: float) -> void:
	night_factor = clampf(value,0.0,1.0)
	# The atmosphere keeps calling this every frame, so the lab cannot simply set
	# the factor once. It parks an override here instead, disabled by default.
	if night_preview>=0.0:
		night_factor = clampf(night_preview,0.0,1.0)
	if material!=null:
		material.set_shader_parameter("night_factor",night_factor)
	if overlay!=null:
		overlay.visible = overlay_wanted()
	update_light()

# Pass a negative value to hand authority back to the atmosphere, which
# reasserts the real night factor on its next frame.
func set_night_preview(value: float) -> void:
	night_preview = value
	set_night_factor(night_factor)

## The overlay shows or hides with the night, the tints and the dissolve.
func refresh_visibility() -> void:
	if overlay!=null: overlay.visible = overlay_wanted()
