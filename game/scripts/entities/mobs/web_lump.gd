class_name WebLump
extends MobProjectile
## The lump of web a Hohlspinne throws (user 2026-10-09/10): a wound ball of
## thread with a trailing strand (runtime creatures/hohlspinne_lump), thrown
## in an arc to where the player stood, hitting only the player
## (MobProjectile) and slowing whoever it catches. Always silk pale, whatever
## the rift's element (user). All values are test values.

const DATA_ROOT := "res://assets/runtime/creatures/hohlspinne_lump/v1/"
const SPEED := 7.0
const ARC := 0.8
const HIT_REACH := 0.4
const HIT_HEIGHT := 1.5
const BREAK_WEIGHT := 0.2
const BREAK_REACH := 0.3
const DAMAGE := 5.0
## Caught, the player is this much slower for this long (StatusEffects
## "webbed"; user 2026-10-11: much slower, for 3 s).
const EFFECT := "webbed"
const SLOW := 0.6
const SLOW_SECONDS := 3.0
## Strands it sheds in flight and where it bursts (PixelParticles preset, colours).
const STRANDS := "footstep"
const TRAIL_EVERY := 0.1
const BREAK_SCALE := 3.0
const BREAK_STRENGTH := 1.5
const SILK_COLOURS: Array[Color] = [Color8(232,222,196),Color8(178,170,150),Color8(135,129,114)]

func _init() -> void:
	data_root = DATA_ROOT
	pixel_size = Hohlspinne.PIXEL_SIZE
	speed = SPEED
	arc = ARC
	hit_reach = HIT_REACH
	hit_height = HIT_HEIGHT
	break_weight = BREAK_WEIGHT
	break_reach = BREAK_REACH
	particle = STRANDS
	particle_colours = SILK_COLOURS
	trail_every = TRAIL_EVERY
	break_scale = BREAK_SCALE
	break_strength = BREAK_STRENGTH

## Whether the lump's runtime export exists (the throw fails closed without it).
static func available() -> bool:
	return FragmentMob.library_exists(DATA_ROOT)

## What it does to the player it catches (StatusEffects entries).
static func caught() -> Array:
	return [{"id":EFFECT,"duration":SLOW_SECONDS,"magnitude":SLOW}]
