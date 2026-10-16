class_name GelLump
extends MobProjectile
## The lump of gel a Slime spits (user 2026-10-09, its second attack): thrown
## in a low arc to the spot its foe stood on, it bursts there or on the
## player (MobProjectile). Its look is a lump of the Slime's own gel from its
## Blender master (runtime creatures/slime_lump), coloured by the Slime's
## element through the same palette ramp; its trail and its burst are drops
## in that colour.

const DATA_ROOT := "res://assets/runtime/creatures/slime_lump/v1/"
const RAMP_SHADER := preload("res://art/shaders/character/dr_creature_palette_ramp.gdshader")
## Test values (user 2026-10-09): its pace (m/s), the apex of its throw (m).
const SPEED := 7.0
const ARC := 0.9
const HIT_REACH := 0.4
const HIT_HEIGHT := 1.5
## How the ground answers where it bursts (Footfalls weight, m).
const BURST_WEIGHT := 0.3
const BURST_REACH := 0.35
## The drops it sheds and bursts into (PixelParticles preset, scale, strength).
const DROPS := "splash"
const TRAIL_EVERY := 0.09
const BURST_SCALE := 2.5
const BURST_STRENGTH := 1.6
## The drops' shades of its tint: lit, plain, dark.
const DROP_SHADES: Array[float] = [1.35,1.0,0.6]
const BURST_SOUND := &"sfx_cr_slime_lump_hit"
## Depth radius of the sprite (dr_sprite_depth): a lump is small.
const DEPTH_RADIUS := 0.08

## The Slime's element colour (Entity.ELEMENT_TINTS); set before launch.
var tint := Color.WHITE
var material := ShaderMaterial.new()

func _init() -> void:
	data_root = DATA_ROOT
	pixel_size = SlimeMotion.PIXEL_SIZE
	speed = SPEED
	arc = ARC
	hit_reach = HIT_REACH
	hit_height = HIT_HEIGHT
	break_weight = BURST_WEIGHT
	break_reach = BURST_REACH
	particle = DROPS
	trail_every = TRAIL_EVERY
	break_scale = BURST_SCALE
	break_strength = BURST_STRENGTH
	break_sound = BURST_SOUND

## Whether the lump's runtime export exists (the spit fails closed without it).
static func available() -> bool:
	return FragmentMob.library_exists(DATA_ROOT)

## Its look (CreatureLook): the Slime's palette ramp in its element's tint.
func _look_profile() -> CreatureLookProfile:
	var profile := CreatureLookProfile.flung(CreatureLookProfile.Shading.RAMP,ANCHOR)
	profile.body_setup = Callable(SlimeMotion,"set_ramp")
	return profile

func _look_depth() -> float:
	return DEPTH_RADIUS

func _look_style(style: CreatureLookStyle) -> void:
	style.tint = tint

func _looked(_data: Dictionary) -> void:
	material = creature_look.passes[0]
	_drops()

## Its drops in its tint's shades.
func _drops() -> void:
	particle_colours.assign(DROP_SHADES.map(func(shade: float) -> Color: return Color(tint.r*shade,tint.g*shade,tint.b*shade).clamp()))

func _dress(data: Dictionary) -> void:
	_drops()
	material.shader = RAMP_SHADER
	SlimeMotion.set_ramp(material,data)
	material.set_shader_parameter("element_tint",tint)
	material.set_shader_parameter("depth_radius",DEPTH_RADIUS)
	visual.material_override = material
	_show_frame()

func _process(_delta: float) -> void:
	if creature_look==null: _show_frame()

## The ramp shader reads the frame shown as its own texture.
func _show_frame() -> void:
	if visual==null or visual.sprite_frames==null or not visual.sprite_frames.has_animation(visual.animation): return
	material.set_shader_parameter("frame_texture",visual.sprite_frames.get_frame_texture(visual.animation,visual.frame))
