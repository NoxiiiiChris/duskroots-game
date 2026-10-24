class_name SpellFx
extends RefCounted
## One caster's presentation owner; each spell kind keeps its own effects.

var world: Node3D:
	set(value):
		if world!=value: hide_aim_preview()
		world = value
		if _sounds!=null: _sounds.world = value
		if _line!=null: _line.world = value
		if _shield!=null: _shield.world = value
		if _cone!=null: _cone.world = value
		if _ring!=null: _ring.world = value
		if _bolt!=null: _bolt.world = value
var _sounds: SpellSound
var _line: LineSpellFx
var _shield: ShieldSpellFx
var _cone: ConeSpellFx
var _ring: RingSpellFx
var _area_slam: AreaSlamSpellFx
var _bolt: BoltLaunchFx
var _aim_preview: SpellAimPreview
var _arc_preview: SpellArcPreview
## Created with the caster as before; the ring presenter consumes its draws.
var _seed: RandomNumberGenerator = RandomNumberGenerator.new()

## Read-through views of the nodes inspected by presentation tests.
var _crackle: SpellLightning:
	get: return _line._crackle if _line!=null else null
var _runes: MeshInstance3D:
	get: return _line._runes if _line!=null else null
var _shell: MeshInstance3D:
	get: return _shield._shell if _shield!=null else null
var _shell_arcs: SpellLightning:
	get: return _shield._shell_arcs if _shield!=null else null
var _tongue: AnimatedSprite3D:
	get: return _cone._tongue if _cone!=null else null
var _waves: Array[Dictionary]:
	get: return _ring._waves if _ring!=null else []

## How many charge runes glow at this share and least release share.
static func runes_lit(share: float, least: float) -> int:
	return LineSpellFx.runes_lit(share,least)

## A small rune ring on the ground where the chosen spell would land.
## The aim's ring at `point`, its segments lit by `ready` (how far the chosen
## spell has cooled down: all lit when it may be cast) on the face there
## (`normal`), and a thrown spell's dotted way there along `path` (none
## without one).
func aim_preview(point: Vector3, element: String, ready: float = 1.0, path: PackedVector3Array = PackedVector3Array(), normal: Vector3 = Vector3.UP) -> void:
	if _aim_preview==null: _aim_preview = SpellAimPreview.new()
	_aim_preview.show_at(world,point,element,ready,normal)
	if path.size()>=2:
		if _arc_preview==null: _arc_preview = SpellArcPreview.new()
		_arc_preview.show_on(world,path,element,ready)
	elif _arc_preview!=null: _arc_preview.clear()

func hide_aim_preview() -> void:
	if _aim_preview!=null: _aim_preview.clear()
	if _arc_preview!=null: _arc_preview.clear()

## A charge of `share` (0..1; a release gives `least` at least): lightning
## crackles round the hand at `hand`, the runes glow at the feet at `feet`.
func charge(hand: Vector3, feet: Vector3, share: float, least: float, element: String) -> void:
	_line_fx().charge(hand,feet,share,least,element)

func end_charge() -> void:
	if _line!=null: _line.end_charge()

## The discharge strikes from `from` to `to` as rift lightning, its ring on
## the `ground` height under `to` (NAN: none); its return stroke's signal
## (SpellLightning.struck; a null signal when nothing shows).
func lightning(from: Vector3, to: Vector3, element: String, ground: float = NAN) -> Signal:
	return _line_fx().lightning(from,to,element,ground)

## The bubble round the figure standing at `at`, facing `heading` (its break
## comes from there), in `element`'s colours while raised.
func shield(at: Vector3, element: String, heading: Vector3 = Vector3.FORWARD) -> void:
	_shield_fx().shield(at,element,heading)

## The bubble goes: at once when lowered; broken by a hit, it flashes and
## bursts away from the hit's side, splinters flying, sounding as it answered
## the hit (`answer`: SpellAuthority.GUARD_PARRY or GUARD_BLOCK; none when
## the pool ran dry). Its arcs stop either way.
func end_shield(broken: bool, answer: String = "") -> void:
	if _shield!=null: _shield.end_shield(broken,answer)

## Bruchwelle strikes `target` (on the ground) over a circle of `radius` m;
## `ground_at` (a point -> the ground's height under it, NAN over a gorge)
## sets its hail of bolts down on the ground inside the circle. Its strike's
## return stroke's signal (a null signal when nothing shows).
func break_wave(target: Vector3, radius: float, element: String, ground_at: Callable = Callable()) -> Signal:
	return _ring_fx().break_wave(target,radius,element,ground_at)

## Glutatem breathed from `hands` along `heading` for `delta` s more, drawn
## by `sprites`: the tongue licks at the hands, and on every beat the balls
## of the beat roll out, the clips in turn. Nothing shows while its library
## is not loaded.
func breath(sprites: SpellSprites, hands: Vector3, heading: Vector3, delta: float) -> void:
	_cone_fx().breath(sprites,hands,heading,delta)

## The breath stops: the tongue goes, its light too; the balls already rolling
## play out.
func end_breath() -> void:
	if _cone!=null: _cone.end_breath()

## Rift smoke at the discharge's ground contact, after its strike.
func line_smoke(sprites: SpellSprites, to: Vector3, ground: float, heading: Vector3) -> void:
	_line_fx().smoke(sprites,to,ground,heading)

## Dust on the rim as Bruchwelle's ring arrives there.
func ring_dust(sprites: SpellSprites, target: Vector3, radius: float, ground_at: Callable) -> void:
	_ring_fx().dust(sprites,target,radius,ground_at)

## A projectile's cast `cast_id` of `element` winds up, `share` of the way to
## its contact: its ring draws in round the hand (`hand`, `foot`: Callables ->
## Vector3). Every frame of the wind-up.
func bolt_charge(cast_id: int, element: String, hand: Callable, foot: Callable, share: float) -> void:
	_bolt_fx().charge(cast_id,element,hand,foot,share)

## The projectile of `cast_id` leaves the hand at `at` along `heading`: its
## launch kit (BoltLaunchFx; `ground_at`: a point -> the ground's height).
func bolt_launch(cast_id: int, element: String, at: Vector3, heading: Vector3, ground_at: Callable = Callable()) -> void:
	_bolt_fx().launch(cast_id,element,at,heading,ground_at)

## The wind-up of `cast_id` ends without a launch.
func bolt_cancel(cast_id: int) -> void:
	if _bolt!=null: _bolt.cancel(cast_id)

## Erdstoß's middle cluster and its ring, with their ground cracks.
func area_spikes(sprites: SpellSprites, centre: Vector3, heading: Vector3) -> void:
	if _area_slam==null: _area_slam = AreaSlamSpellFx.new()
	_area_slam.spikes(sprites,centre,heading)

## One frame: waves open and strike before the shield's break advances;
## nothing advances while a strong hit's picture holds in co-op (PictureHold).
func tick(delta: float) -> void:
	if PictureHold.held(world): return
	if _ring!=null: _ring.tick(delta)
	if _shield!=null: _shield.tick(delta)
	if _bolt!=null: _bolt.tick(delta)

## Everything still shown goes at once (the world closes, the tool rests).
func clear() -> void:
	hide_aim_preview()
	end_charge()
	if _cone!=null: _cone.clear()
	if _shield!=null: _shield.clear()
	if _ring!=null: _ring.clear()
	if _line!=null: _line.clear()
	if _bolt!=null: _bolt.clear()

## Shared sound service, with this owner's identity rather than a helper's.
func _sound_service() -> SpellSound:
	if _sounds==null:
		_sounds = SpellSound.new(get_instance_id())
		_sounds.world = world
	return _sounds

func _line_fx() -> LineSpellFx:
	if _line==null:
		_line = LineSpellFx.new(_sound_service())
		_line.world = world
	return _line

func _shield_fx() -> ShieldSpellFx:
	if _shield==null:
		_shield = ShieldSpellFx.new(_sound_service())
		_shield.world = world
	return _shield

func _cone_fx() -> ConeSpellFx:
	if _cone==null:
		_cone = ConeSpellFx.new(_sound_service())
		_cone.world = world
	return _cone

func _bolt_fx() -> BoltLaunchFx:
	if _bolt==null:
		_bolt = BoltLaunchFx.new()
		_bolt.world = world
	return _bolt

func _ring_fx() -> RingSpellFx:
	if _ring==null:
		_ring = RingSpellFx.new(_sound_service(),_seed)
		_ring.world = world
	return _ring
