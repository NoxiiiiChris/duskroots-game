class_name BoltTrailFx
extends RefCounted
## Bolts followed through their launch, aura, trail and ground impact.

## The impact libraries' eruption clip (their mark is runtime.mark_clip).
const HIT_CLIP := "hit"

## The aura stands this far behind the core, away from the camera, so the
## opaque core covers it (m).
const AURA_BEHIND_M := 0.03

## How much deeper than its flash height (runtime.hit_height_m) the ground
## may lie under a break for the impact and mark to show (m); deeper, over a
## gorge, only the bolt's particles show (user 2026-10-17).
const GROUND_SLACK_M := 1.3

var _sprites: SpellSprites
## Bolts followed: {bolt, root, impact, heading, aura, last, left, step,
## clips, next, broke (its handler on the bolt's retired)}.
var _bolts: Array[Dictionary] = []

func _init(sprites: SpellSprites) -> void:
	_sprites = sprites

## Sends `bolt` off (just fired along `heading`, its look the library
## `root`) and follows it until it breaks: its launch burst where it leaves
## the hand, its aura just behind the core, a puff of its trail every
## trail_step_m of its way, the forms in turn (user 2026-10-17), and where it
## breaks the impact and mark of the library `impact_root` on the ground
## below, when the ground lies near (over a gorge only its particles show).
func follow(bolt: MobProjectile, root: String, impact_root: String, heading: Vector3) -> void:
	var library := _sprites.library_of(root)
	if bolt==null or library.is_empty(): return
	var runtime: Dictionary = library.data.get("runtime",{})
	var clips: Array = runtime.get("trail_clips",[])
	var entry := {"bolt":bolt,"root":root,"impact":impact_root,"heading":heading,"aura":null,"last":bolt.global_position,
		"step":float(runtime.get("trail_step_m",0.0)),"clips":clips,"next":0}
	entry.left = entry.step
	var launch := str(runtime.get("launch_clip",""))
	if not launch.is_empty(): _sprites.play(root,launch,bolt.global_position,heading,SpellSprites.Depth.UPRIGHT)
	var aura := str(runtime.get("aura_clip",""))
	if not aura.is_empty():
		# Essential: no impact takes the sprite of an aura still flying.
		var sprite := _sprites.start_clip(root,aura,bolt.global_position,heading,SpellSprites.Depth.UPRIGHT,true,true)
		if sprite!=null: sprite.modulate.a = float(runtime.get("aura_alpha",1.0))
		entry.aura = sprite
	entry.broke = _broke.bind(entry)
	bolt.retired.connect(entry.broke,CONNECT_ONE_SHOT)
	_bolts.append(entry)

## Puffs along the way since the last frame, every `step` metres.
func _trail(entry: Dictionary, now: Vector3) -> void:
	var last: Vector3 = entry.last
	entry.last = now
	var step := float(entry.step)
	var clips: Array = entry.clips
	if step<=0.0 or clips.is_empty(): return
	var way := now-last
	var length := way.length()
	var left := float(entry.left)-length
	while left<=0.0:
		var at := now-way.normalized()*(-left) if length>0.0 else now
		_sprites.play(str(entry.root),str(clips[int(entry.next)%clips.size()]),at,entry.heading,SpellSprites.Depth.UPRIGHT,false)
		entry.next = int(entry.next)+1
		left += step
	entry.left = left

## The bolt of `entry` broke (MobProjectile.retired): its impact and its mark
## on the ground below the break.
func _broke(bolt: MobProjectile, entry: Dictionary) -> void:
	_end_follow(entry)
	var library := _sprites.library_of(str(entry.impact))
	if library.is_empty(): return
	var runtime: Dictionary = library.data.get("runtime",{})
	var at := bolt.global_position
	var ground := _sprites.ground_at(at,SpellSprites.GROUND_LIFT_M,float(runtime.get("hit_height_m",0.0))+GROUND_SLACK_M)
	if is_nan(ground): return
	var spot := Vector3(at.x,ground,at.z)
	_sprites.play(str(entry.impact),HIT_CLIP,spot,entry.heading,SpellSprites.Depth.GROUNDED)
	var mark := str(runtime.get("mark_clip",""))
	if not mark.is_empty(): _sprites.play(str(entry.impact),mark,spot,entry.heading,SpellSprites.Depth.FLAT)

func _end_follow(entry: Dictionary) -> void:
	_bolts.erase(entry)
	# A follow that ends without the break (the bolt freed or hidden) leaves no handler behind.
	var bolt: Variant = entry.bolt
	var broke: Callable = entry.get("broke",Callable())
	if broke.is_valid() and is_instance_valid(bolt) and (bolt as MobProjectile).retired.is_connected(broke): (bolt as MobProjectile).retired.disconnect(broke)
	# The handler holds the entry: let go of it, so neither keeps the other.
	entry.erase("broke")
	var aura: Variant = entry.aura
	if is_instance_valid(aura): _sprites.let_go(aura)
	entry.aura = null

## The point just behind a core, away from the camera.
func _behind() -> Vector3:
	var camera := _sprites.get_viewport().get_camera_3d() if _sprites.is_inside_tree() else null
	return -camera.global_basis.z*AURA_BEHIND_M if camera!=null else Vector3.ZERO

## Every aura follows its core; puffs fill the way since the last frame.
func tick() -> void:
	var behind := _behind()
	for entry: Dictionary in _bolts.duplicate():
		var bolt: Variant = entry.bolt
		if not is_instance_valid(bolt) or not (bolt as Node3D).visible:
			_end_follow(entry)
			continue
		var now: Vector3 = (bolt as Node3D).global_position
		var aura: Variant = entry.aura
		if is_instance_valid(aura):
			(aura as Node3D).global_position = now+behind
			_sprites.stand(aura,now+behind,SpellSprites.Depth.UPRIGHT)
		_trail(entry,now)

## Every follow lets go of its aura and its one-shot handler.
func clear() -> void:
	for entry: Dictionary in _bolts.duplicate(): _end_follow(entry)
