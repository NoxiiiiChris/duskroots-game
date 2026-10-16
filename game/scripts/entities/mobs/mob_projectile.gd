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
## Whom it can hit (spells v1, Documentation/plan/spells.md §7.1): the player
## (every mob's projectile, unchanged) or creatures (a spell's bolt; a
## parried projectile later). One side only: a creature's projectile never
## strikes creatures, a spell never strikes its caster.
enum Hits {PLAYER, CREATURES}
var hits := Hits.PLAYER
## The push of its blow on what it hits (m/s; 0: its blow carries none).
var push := 0.0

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
## Its look (CreatureLook, for a kind moved onto it: CreatureLook.KINDS);
## null: the old look (_dress).
var creature_look: CreatureLook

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
	# A pooled one flies again from the start.
	age = 0.0
	trail_in = 0.0
	var library: Dictionary = FragmentMob._library(data_root)
	if library.frames==null: return
	if visual==null:
		visual = AnimatedSprite3D.new()
		add_child(visual)
	if creature_look!=null or CreatureLook.serves(str(library.data.get("character",""))):
		_look(library,size)
		return
	visual.sprite_frames = library.frames
	visual.pixel_size = pixel_size*size
	visual.scale = CardinalFacing.UPRIGHT_SCALE
	visual.centered = false
	visual.offset = Vector2(-ANCHOR.x,-(float(library.data.frame_size[1])-ANCHOR.y))
	visual.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	visual.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	visual.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	visual.shaded = false
	visual.play(clip+"_"+OctantFacing.from_world(Vector3(velocity.x,0.0,velocity.z),"south"))
	_dress(library.data)

## Its look part (creature look package 1): bound once, a pooled relaunch
## shows the library again on the same sprite in this individual's style.
func _look(library: Dictionary, size: float) -> void:
	if creature_look==null:
		creature_look = CreatureLook.new(_look_profile())
		_look_style(creature_look.style)
		if not creature_look.bind(self,visual,library,pixel_size*size,_look_depth()):
			visual.visible = false
			return
	else:
		creature_look.rebind(library)
		visual.pixel_size = pixel_size*size
		_look_style(creature_look.style)
		creature_look.restyle()
	visual.visible = true
	visual.play(clip+"_"+OctantFacing.from_world(Vector3(velocity.x,0.0,velocity.z),"south"))
	_looked(library.data)

## A kind's look profile (CreatureLook): unlit, the frame's own colours as
## the sprite's built-in look showed them, at its anchor.
func _look_profile() -> CreatureLookProfile:
	return CreatureLookProfile.flung(CreatureLookProfile.Shading.UNLIT,ANCHOR)

## The depth radius its look's shaders sort by (m).
func _look_depth() -> float:
	return 0.0

## A kind's own values for its look, set before it is bound or shown again (a tint).
func _look_style(_style: CreatureLookStyle) -> void:
	pass

## What a kind does once its look is shown (its particles' colours); `data`
## is its library.json.
func _looked(_data: Dictionary) -> void:
	pass

## A kind's own look on the sprite with the old look (a material); `data` is
## its library.json. Temporary, with the old look.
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
	_finish_break()

## It breaks on the creature `body` (the creatures' side): the blow lands on
## that body only, whatever stands beside it.
func _break_on_body(body: Node3D) -> void:
	var impacts := WorldImpacts.of(self)
	if impacts!=null:
		# It lands where the projectile is (the push leads away from there) and
		# on that body only, not on whoever stands beside it.
		var blow := {"at":global_position,"reach":hit_reach,"source":source if is_instance_valid(source) else null,"name":blow_name,
			"mobs":true,"player":false,"sure":[body],"only":[body],"weight":break_weight,"ground":false,"damage":damage,"effects":effects,"status_mobs":true}
		if push>0.0: blow["push"] = push
		if not element.is_empty(): blow["element"] = element
		impacts.strike(blow)
	_finish_break()

## The first creature its way from `from` to `to` meets (the creatures'
## side), or null: the body whose edge comes within `hit_reach` of the
## swept segment on the ground plane at a height it can strike, nearest to
## `from`. A swept segment, so it cannot pass a body between two ticks.
func _first_creature(from: Vector3, to: Vector3) -> Node3D:
	var way := Vector2(to.x-from.x,to.z-from.z)
	var length_sq := way.length_squared()
	var best: Node3D = null
	var best_share := INF
	for node: Node in get_tree().get_nodes_in_group(ActorContact.GROUP):
		var body := node as Node3D
		if body==null or body==source or body.is_queued_for_deletion() or not body.is_visible_in_tree(): continue
		if body.has_method("spared_by") and body.spared_by(source): continue
		var offset := Vector2(body.global_position.x-from.x,body.global_position.z-from.z)
		var share := clampf(offset.dot(way)/length_sq,0.0,1.0) if length_sq>0.0 else 0.0
		var reach := hit_reach+float(body.get_meta(ActorContact.RADIUS_META,0.0))
		if (offset-way*share).length()>reach: continue
		# A flier's body stands on the ground under its picture (FragmentMob.altitude).
		var lifted: Variant = body.get("altitude")
		var above := lerpf(from.y,to.y,share)-body.global_position.y-(float(lifted) if lifted is float else 0.0)
		if above<-hit_reach or above>hit_height: continue
		if share<best_share:
			best_share = share
			best = body
	return best

## What every break does after its blow: the particles, the sound, and it is gone.
func _finish_break() -> void:
	_shed(break_scale,break_strength)
	var audio := AudioDirector.of(self)
	if audio!=null and break_sound!=&"": audio.play(break_sound,global_position)
	_retire()

## It leaves the world (a pooled kind goes back to its pool instead).
func _retire() -> void:
	queue_free()

func _shed(amount: float, strength: float) -> void:
	var footfalls := Footfalls.of(self)
	if particle.is_empty() or footfalls==null or footfalls.particles==null: return
	footfalls.particles.emit(particle,global_position,particle_colours,amount,-velocity.normalized(),strength)
