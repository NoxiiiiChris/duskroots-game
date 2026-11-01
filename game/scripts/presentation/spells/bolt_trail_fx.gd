class_name BoltTrailFx
extends RefCounted
## Bolts followed through their launch, aura, sparks and ground impact.

## The impact libraries' eruption clip (their mark is runtime.mark_clip).
const HIT_CLIP := "hit"

## The aura stands this far behind the core, away from the camera, so the
## opaque core covers it (m).
const AURA_BEHIND_M := 0.03

## How much deeper than its flash height (runtime.hit_height_m) the ground
## may lie under a break for the impact and mark to show (m); deeper, over a
## gorge, only the bolt's particles show (user 2026-10-17).
const GROUND_SLACK_M := 1.3

## The sparks' spread (bolt v2, user 2026-10-18): the n-th spark's share of
## its spacing range (runtime spark_step_m) and of its side offset (up to
## spark_side_m either side of the way) is the fractional part of n times
## these, an evenly spread fixed sequence (no random draw: the same in every
## co-op view).
const SPACING_SPREAD := 0.618034
const SIDE_SPREAD := 0.754878

var _sprites: SpellSprites
## Bolts followed: {bolt, root, impact, heading, across, aura, last, left,
## spacing ([least, most] m), side, clips, next, pierces, broke and pierce
## (its handlers on the bolt's retired and pierced)}.
var _bolts: Array[Dictionary] = []

func _init(sprites: SpellSprites) -> void:
	_sprites = sprites

## Sends `bolt` off (just fired along `heading`, its look the library
## `root`) and follows it until it breaks: its launch burst where it leaves
## the hand, its aura just behind the core, loose sparks set down along its
## way (spark_clips in turn, spark_step_m apart, up to spark_side_m beside
## it; bolt v2, user 2026-10-18), a spark where it pierces a creature (its
## hit marker is the caster's HitMarks; user 2026-10-21), and where it breaks
## the impact and mark of the library `impact_root` on the ground below,
## when the ground lies near (over a gorge only its particles show).
func follow(bolt: MobProjectile, root: String, impact_root: String, heading: Vector3) -> void:
	var library := _sprites.library_of(root)
	if bolt==null or library.is_empty(): return
	var runtime: Dictionary = library.data.get("runtime",{})
	var spacing: Array = runtime.get("spark_step_m",[])
	var flat := Vector3(heading.x,0.0,heading.z)
	var entry := {"bolt":bolt,"root":root,"impact":impact_root,"heading":heading,"aura":null,"last":bolt.global_position,
		"spacing":spacing if spacing.size()==2 else [0.0,0.0],"side":float(runtime.get("spark_side_m",0.0)),
		"across":flat.cross(Vector3.UP).normalized() if flat.length_squared()>0.000001 else Vector3.ZERO,
		"clips":runtime.get("spark_clips",[]),"next":0,"pierces":0}
	entry.left = spark_spacing(entry.spacing,0)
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
	entry.pierce = _pierced.bind(entry)
	bolt.pierced.connect(entry.pierce)
	_bolts.append(entry)

## The way before spark `index` (m): its share of `spacing` ([least, most]).
static func spark_spacing(spacing: Array, index: int) -> float:
	return lerpf(float(spacing[0]),float(spacing[1]),fposmod(index*SPACING_SPREAD,1.0))

## How far beside the way spark `index` lies (m, either side, up to `side`).
static func spark_side(side: float, index: int) -> float:
	return side*(2.0*fposmod(index*SIDE_SPREAD,1.0)-1.0)

## Sparks along the way since the last frame, each where its spacing ends.
func _trail(entry: Dictionary, now: Vector3) -> void:
	var last: Vector3 = entry.last
	entry.last = now
	var clips: Array = entry.clips
	var spacing: Array = entry.spacing
	if clips.is_empty() or minf(float(spacing[0]),float(spacing[1]))<=0.0: return
	var way := now-last
	var length := way.length()
	var left := float(entry.left)-length
	var across: Vector3 = entry.across
	while left<=0.0:
		var index := int(entry.next)
		var at := now-way.normalized()*(-left) if length>0.0 else now
		_sprites.play(str(entry.root),str(clips[index%clips.size()]),at+across*spark_side(float(entry.side),index),entry.heading,SpellSprites.Depth.UPRIGHT,false)
		entry.next = index+1
		left += spark_spacing(spacing,index+1)
	entry.left = left

## The bolt of `entry` pierced `_body` where it is now: a spark there (one
## of its spark clips in turn; essential, so a full pool gives way to it).
func _pierced(bolt: MobProjectile, _body: Node3D, entry: Dictionary) -> void:
	var clips: Array = entry.clips
	if clips.is_empty(): return
	_sprites.play(str(entry.root),str(clips[int(entry.pierces)%clips.size()]),bolt.global_position,entry.heading,SpellSprites.Depth.UPRIGHT)
	entry.pierces = int(entry.pierces)+1

## The bolt of `entry` broke (MobProjectile.retired): its impact and its mark
## on the ground below the break.
func _broke(bolt: MobProjectile, entry: Dictionary) -> void:
	# The last stretch of its way, flown since the last frame, gets its sparks.
	_trail(entry,bolt.global_position)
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
	var pierce: Callable = entry.get("pierce",Callable())
	if pierce.is_valid() and is_instance_valid(bolt) and (bolt as MobProjectile).pierced.is_connected(pierce): (bolt as MobProjectile).pierced.disconnect(pierce)
	# The handlers hold the entry: let go of them, so neither keeps the other.
	entry.erase("broke")
	entry.erase("pierce")
	var aura: Variant = entry.aura
	if is_instance_valid(aura): _sprites.let_go(aura)
	entry.aura = null

## The point just behind a core, away from the camera.
func _behind() -> Vector3:
	var camera := _sprites.get_viewport().get_camera_3d() if _sprites.is_inside_tree() else null
	return -camera.global_basis.z*AURA_BEHIND_M if camera!=null else Vector3.ZERO

## Every aura follows its core; sparks fill the way since the last frame.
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
