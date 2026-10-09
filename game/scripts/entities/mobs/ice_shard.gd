class_name IceShard
extends Node3D
## A crystal feather flung by the Eisschnepfe's Eissplitter-Salve (user
## 2026-10-08/09): it flies straight from the bird to the spot on the ground
## it was aimed at, hits only the player (other creatures do not stop it) and
## shatters where it strikes. The blow and the ground's answer go through
## WorldImpacts; its look is the feather cut from the bird's Blender model
## (runtime creatures/eisschnepfe_shard), its trail and its shatter rime
## particles of the one particle engine.

const DATA_ROOT := "res://assets/runtime/creatures/eisschnepfe_shard/v1/"
const CLIP := "fly"
## The frame pixel of the shard's middle (the profile's frame anchor).
const ANCHOR := Vector2(48.0,64.0)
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
## A shard that never arrives (no ground under it) is gone after this long (s).
const MAX_SECONDS := 3.0
const SHATTER_SOUND := &"sfx_cr_snipe_shard_hit"

var source: Node3D
var damage := 0.0
var effects: Array = []
var blow_name := ""
var target := Vector3.ZERO
var velocity := Vector3.ZERO
var age := 0.0
var trail_in := 0.0
var visual := AnimatedSprite3D.new()

## Whether the shard's runtime export exists (the salvo fails closed without it).
static func available() -> bool:
	return FragmentMob.library_exists(DATA_ROOT)

## Sets it flying from `from` to `to` (world points; add it to the tree
## first). `by` deals the blow of `amount` with `status` (StatusEffects
## entries) under the name `as_name`; `size` scales its look.
func launch(by: Node3D, from: Vector3, to: Vector3, amount: float, status: Array, as_name: String, size: float = 1.0) -> void:
	source = by
	damage = amount
	effects = status
	blow_name = as_name
	target = to
	global_position = from
	velocity = (to-from).normalized()*SPEED
	var library: Dictionary = FragmentMob._library(DATA_ROOT)
	if library.frames==null: return
	visual.sprite_frames = library.frames
	visual.pixel_size = Eisschnepfe.PIXEL_SIZE*size
	visual.scale = CardinalFacing.UPRIGHT_SCALE
	visual.centered = false
	visual.offset = Vector2(-ANCHOR.x,-(float(library.data.frame_size[1])-ANCHOR.y))
	visual.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	visual.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	visual.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	visual.shaded = false
	add_child(visual)
	visual.play(CLIP+"_"+OctantFacing.from_world(Vector3(velocity.x,0.0,velocity.z),"south"))

func _physics_process(delta: float) -> void:
	age += delta
	var left := target-global_position
	var step := velocity*delta
	var arrives := step.length()>=left.length() or age>=MAX_SECONDS
	global_position = target if arrives else global_position+step
	trail_in -= delta
	if trail_in<=0.0:
		trail_in = TRAIL_EVERY
		_rime(1.0,1.0)
	if _meets_player():
		_shatter(true)
	elif arrives:
		_shatter(false)

## The player stands in its way: close on the ground plane, and it is down
## at the player's height.
func _meets_player() -> bool:
	var impacts := WorldImpacts.of(self)
	if impacts==null or not is_instance_valid(impacts.player): return false
	var to: Vector3 = impacts.player.global_position-global_position
	return Vector2(to.x,to.z).length()<=HIT_REACH and -to.y>=0.0 and -to.y<=HIT_HEIGHT

## It breaks: on the player (the blow) or on the ground (the ground answers).
func _shatter(on_player: bool) -> void:
	var impacts := WorldImpacts.of(self)
	if impacts!=null:
		var at := impacts.player.global_position if on_player else global_position
		var blow := {"at":at,"reach":HIT_REACH if on_player else SHATTER_REACH,"source":source if is_instance_valid(source) else null,
			"name":blow_name,"mobs":false,"player":on_player,"weight":SHATTER_WEIGHT,"ground":not on_player}
		if on_player:
			blow["damage"] = damage
			blow["effects"] = effects
		impacts.strike(blow)
	_rime(SHATTER_SCALE,SHATTER_STRENGTH)
	var audio := AudioDirector.of(self)
	if audio!=null: audio.play(SHATTER_SOUND,global_position)
	queue_free()

func _rime(amount: float, strength: float) -> void:
	var footfalls := Footfalls.of(self)
	if footfalls!=null and footfalls.particles!=null: footfalls.particles.emit(RIME,global_position,RIME_COLOURS,amount,-velocity.normalized(),strength)
