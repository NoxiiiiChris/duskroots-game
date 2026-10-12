class_name MobProjectile
extends Node3D
## A thing a creature flings at the player (the Eisschnepfe's IceShard, the
## Slime's GelLump): it flies from where it was flung to the spot on the
## ground it was aimed at, straight or in a throw's arc, hits only the player
## (other creatures do not stop it) and breaks where it strikes. The blow and
## the ground's answer go through WorldImpacts; its look is a small figure of
## the Blender pipeline (a runtime export with the clip `fly`), its trail and
## its break particles of the one particle engine. A kind sets its values in
## _init and may dress the sprite (_dress).

const CLIP := "fly"
## The frame pixel of its middle (the profile's frame anchor).
const ANCHOR := Vector2(48.0,64.0)
## One that never arrives (no ground under it) is gone after this long (s).
const MAX_SECONDS := 3.0
## A throw's height over the share of its way made: PARABOLA*share*(1-share) is 1 at the middle.
const PARABOLA := 4.0
## What it sheds in flight: the particle preset's own count and strength.
const TRAIL_AMOUNT := 1.0
const TRAIL_STRENGTH := 1.0

## Its runtime export and the world metres a texel of it shows (times its size).
var data_root := ""
var pixel_size := 0.01
## The clip of its export it shows in flight.
var clip := CLIP
## Its pace (m/s) and the apex of its throw above the straight way (m; 0: it flies straight).
var speed := 9.0
var arc := 0.0
## It strikes a player this close to it (m, on the ground plane) while it is
## no higher than this above the player's feet.
var hit_reach := 0.35
var hit_height := 1.5
## How the ground answers where it breaks (Footfalls weight, m).
var break_weight := 0.4
var break_reach := 0.3
## What it sheds in flight every so many seconds and where it breaks
## (PixelParticles preset, colours, the break's scale and strength).
var particle := ""
var particle_colours: Array[Color] = []
var trail_every := 0.05
var break_scale := 4.0
var break_strength := 3.0
var break_sound := &""
## The element of its blow ("": none).
var element := ""

var source: Node3D
var damage := 0.0
var effects: Array = []
var blow_name := ""
var origin := Vector3.ZERO
var target := Vector3.ZERO
var velocity := Vector3.ZERO
var age := 0.0
var trail_in := 0.0
var visual: AnimatedSprite3D

## Sets it flying from `from` to `to` (world points; add it to the tree
## first). `by` deals the blow of `amount` with `status` (StatusEffects
## entries) under the name `as_name`; `size` scales its look.
func launch(by: Node3D, from: Vector3, to: Vector3, amount: float, status: Array, as_name: String, size: float = 1.0) -> void:
	source = by
	damage = amount
	effects = status
	blow_name = as_name
	origin = from
	target = to
	global_position = from
	velocity = (to-from).normalized()*speed
	var library: Dictionary = FragmentMob._library(data_root)
	if library.frames==null: return
	visual = AnimatedSprite3D.new()
	visual.sprite_frames = library.frames
	visual.pixel_size = pixel_size*size
	visual.scale = CardinalFacing.UPRIGHT_SCALE
	visual.centered = false
	visual.offset = Vector2(-ANCHOR.x,-(float(library.data.frame_size[1])-ANCHOR.y))
	visual.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	visual.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	visual.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	visual.shaded = false
	add_child(visual)
	visual.play(clip+"_"+OctantFacing.from_world(Vector3(velocity.x,0.0,velocity.z),"south"))
	_dress(library.data)

## A kind's own look on the sprite (a material); `data` is its library.json.
func _dress(_data: Dictionary) -> void:
	pass

func _physics_process(delta: float) -> void:
	age += delta
	var seconds := origin.distance_to(target)/maxf(speed,0.001)
	var share := age/seconds if seconds>0.0 else 1.0
	var arrives := share>=1.0 or age>=MAX_SECONDS
	share = minf(share,1.0)
	global_position = origin.lerp(target,share)+Vector3.UP*arc*PARABOLA*share*(1.0-share)
	trail_in -= delta
	if trail_in<=0.0:
		trail_in = trail_every
		_shed(TRAIL_AMOUNT,TRAIL_STRENGTH)
	if _meets_player():
		_break(true)
	elif arrives:
		_break(false)

## The player stands in its way: close on the ground plane, and it is down
## at the player's height.
func _meets_player() -> bool:
	var impacts := WorldImpacts.of(self)
	if impacts==null or not is_instance_valid(impacts.player): return false
	var to: Vector3 = impacts.player.global_position-global_position
	return Vector2(to.x,to.z).length()<=hit_reach and -to.y>=0.0 and -to.y<=hit_height

## It breaks: on the player (the blow) or on the ground (the ground answers).
func _break(on_player: bool) -> void:
	var impacts := WorldImpacts.of(self)
	if impacts!=null:
		var at := impacts.player.global_position if on_player else global_position
		var blow := {"at":at,"reach":hit_reach if on_player else break_reach,"source":source if is_instance_valid(source) else null,
			"name":blow_name,"mobs":false,"player":on_player,"weight":break_weight,"ground":not on_player}
		if not element.is_empty(): blow["element"] = element
		if on_player:
			blow["damage"] = damage
			blow["effects"] = effects
		impacts.strike(blow)
	_shed(break_scale,break_strength)
	var audio := AudioDirector.of(self)
	if audio!=null and break_sound!=&"": audio.play(break_sound,global_position)
	queue_free()

func _shed(amount: float, strength: float) -> void:
	var footfalls := Footfalls.of(self)
	if particle.is_empty() or footfalls==null or footfalls.particles==null: return
	footfalls.particles.emit(particle,global_position,particle_colours,amount,-velocity.normalized(),strength)
