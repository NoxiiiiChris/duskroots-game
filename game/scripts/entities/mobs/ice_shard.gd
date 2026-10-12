class_name IceShard
extends MobProjectile
## A crystal feather flung by the Eisschnepfe's Eissplitter-Salve (user
## 2026-10-08/09): it flies straight from the bird to the spot on the ground
## it was aimed at, hits only the player (other creatures do not stop it) and
## shatters where it strikes (MobProjectile). Its look is the feather cut from the bird's Blender model
## (runtime creatures/eisschnepfe_shard), its trail and its shatter rime
## particles of the one particle engine.

const DATA_ROOT := "res://assets/runtime/creatures/eisschnepfe_shard/v1/"
const SPEED := 9.0
## It strikes a player this close to it (m, on the ground plane) while it is
## no higher than this above the player's feet.
const HIT_REACH := 0.35
const HIT_HEIGHT := 1.5
## How the ground answers where it shatters (Footfalls weight, m).
const SHATTER_WEIGHT := 0.4
const SHATTER_REACH := 0.3
## Rime it sheds in flight every so many seconds and where it shatters
## (PixelParticles preset, its scale and strength).
const RIME := "rime"
const TRAIL_EVERY := 0.05
const SHATTER_SCALE := 4.0
const SHATTER_STRENGTH := 3.0
const RIME_COLOURS: Array[Color] = [Color8(211,252,254),Color8(119,216,246),Color8(67,128,193)]
const SHATTER_SOUND := &"sfx_cr_snipe_shard_hit"

func _init() -> void:
	data_root = DATA_ROOT
	pixel_size = Eisschnepfe.PIXEL_SIZE
	speed = SPEED
	hit_reach = HIT_REACH
	hit_height = HIT_HEIGHT
	break_weight = SHATTER_WEIGHT
	break_reach = SHATTER_REACH
	particle = RIME
	particle_colours = RIME_COLOURS
	trail_every = TRAIL_EVERY
	break_scale = SHATTER_SCALE
	break_strength = SHATTER_STRENGTH
	break_sound = SHATTER_SOUND

## Whether the shard's runtime export exists (the salvo fails closed without it).
static func available() -> bool:
	return FragmentMob.library_exists(DATA_ROOT)
