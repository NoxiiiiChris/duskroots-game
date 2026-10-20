class_name BeastLook
extends Node3D
## What a beast ult's run shows (ults, Documentation/plan/ults.md): its
## LightningBeast tells it each moment and it stages them, presentation only.
## The head (FigureLightning) forms in its storm while the cast forms, roars,
## rushes with its body back along the way it flew to the caster's hand and
## its trail glowing out, bites; the impact (BeastBurst) flashes, raises its
## dome and pillar, sends its shockwave and cracks out, the rising bolts and
## the chain's leaps strike from it, and the ground under it is charred for
## burn_s (BurnMark). The world answers with dust, debris, sparks and the rift
## smoke; the view kicks; at the burst the world stops for a hit stop when
## nobody plays along (UltTempo), else the picture holds.
## Nothing here decides a hit; a run that ends winds its look down, and what
## it leaves (the trail, the cracks) glows out on its own.

## The figure's height per caster height comes from the spec
## (LightningBeast.height_of); the caster's hand is this high over its feet.
const HAND_M := 1.0
## Dust at the burst: a ring of puffs at this share of its radius, how many,
## their scale and strength; debris and sparks at its middle.
const DUST_RING := 0.7
const DUST_PUFFS := 12
const DUST_SCALE := 3.0
const DUST_STRENGTH := 1.6
const CHUNKS_SCALE := 3.0
const CHUNKS_STRENGTH := 2.2
const SPARKS_SCALE := 4.0
const SPARKS_STRENGTH := 2.5
## Dust where a bolt rises and where the chain strikes.
const RISE_DUST_SCALE := 1.5
## The rift smoke's flipbook clip at the burst (the Rissentladung's).
const SMOKE_CLIP := LineSpellFx.SMOKE_CLIP

var figure: FigureLightning
var burst_shown: BeastBurst
var _spec: SpellSpec
var _sprites: SpellSprites
var _heading := Vector3.RIGHT
## The way the head flew (head first), for its body and trail.
var _way := PackedVector3Array()
var _way_ground := PackedFloat32Array()

## The head of `beast_spec` forms at `at` facing `heading`, `share` formed
## (it is made on the first call of a cast).
func form(beast_spec: SpellSpec, at: Vector3, heading: Vector3, share: float, hand: Vector3, feet: Vector3) -> void:
	_spec = beast_spec
	if figure==null or not is_instance_valid(figure) or figure.phase!=FigureLightning.Phase.FORMING:
		var beast_figure := BeastFigure.of(_figure_id())
		if beast_figure==null: return
		figure = FigureLightning.forming_at(self,beast_figure,_height(),at,heading)
	figure.show_forming(at,heading,share,hand,feet)

## The run is let loose from `from` facing `heading`: the head roars there.
func launch(beast_spec: SpellSpec, from: Vector3, heading: Vector3, sprites: SpellSprites, _cast_id: int) -> void:
	_spec = beast_spec
	_sprites = sprites
	_heading = heading
	_way = PackedVector3Array()
	_way_ground = PackedFloat32Array()
	if figure==null or not is_instance_valid(figure):
		var beast_figure := BeastFigure.of(_figure_id())
		if beast_figure==null: return
		figure = FigureLightning.forming_at(self,beast_figure,_height(),from,heading)
		figure.show_forming(from,heading,1.0,from,from)
	figure.roar()

## The roar is over: it rushes.
func roared() -> void:
	pass

## The head is at `at` facing `heading` over `ground`; while it rushes its
## way grows and its body runs back to the hand of the caster at `caster_at`.
func rush(at: Vector3, heading: Vector3, ground: Vector3, rushing: bool, caster_at: Vector3) -> void:
	if figure==null or not is_instance_valid(figure) or not rushing: return
	_heading = heading
	if _way.is_empty() or _way[0].distance_to(at)>=SerpentBody.STEP_M*0.5:
		_way.insert(0,at)
		_way_ground.insert(0,ground.y)
	var way := _way.duplicate()
	way.append(caster_at+Vector3.UP*HAND_M)
	var under := _way_ground.duplicate()
	under.append(caster_at.y)
	figure.show_rush(at,heading,ground,way,under)

## It reached its target: it bites.
func bite() -> void:
	if figure!=null and is_instance_valid(figure): figure.bite()

## The burst at `at` (the ground where it bit) out to `radius`, its cracks
## running to `spots`; the world stops for `hit_stop` s (solo) or the picture holds.
func burst(at: Vector3, radius: float, spots: PackedVector3Array, cast_id: int, hit_stop: float) -> void:
	var bite := at+Vector3.UP*LightningBeast.LEAP_FROM_M
	if figure!=null and is_instance_valid(figure):
		bite = figure.bite_point()
		figure.release()
	burst_shown = BeastBurst.at(self,bite,at.y,radius,spots)
	if _spec!=null and _spec.value("burn_s")>0.0: BurnMark.at(self,at,_spec.value("burn_radius_m"),_spec.value("burn_s"))
	var tempo := UltTempo.of(self)
	if tempo==null or not tempo.hit_stop(cast_id,hit_stop):
		burst_shown.freeze(hit_stop)
		if figure!=null and is_instance_valid(figure): figure.freeze(hit_stop)
	_world_answers(at,radius)

## Bolt `index` rises at `spot`.
func rise(_index: int, spot: Vector3) -> void:
	if burst_shown==null or not is_instance_valid(burst_shown): return
	burst_shown.rise(spot)
	_puff("dust",spot,RISE_DUST_SCALE,1.0,Vector3.ZERO)

## The chain leaps from `from` to `to`.
func chain(from: Vector3, to: Vector3) -> void:
	if burst_shown==null or not is_instance_valid(burst_shown): return
	burst_shown.chain(from,to)
	_puff("sparks",to,1.0,SPARKS_STRENGTH,Vector3.ZERO)

## The run is over: what it left glows out by itself.
func finish() -> void:
	if figure!=null and is_instance_valid(figure) and figure.phase!=FigureLightning.Phase.GONE: figure.release()
	if burst_shown!=null and is_instance_valid(burst_shown): burst_shown.close()
	figure = null
	burst_shown = null

## A forming that ended unreleased: what showed goes at once.
func clear() -> void:
	if figure!=null and is_instance_valid(figure): figure.stop()
	figure = null

## Its world went: everything it shows (the head, the burst, the rising and
## leaping strikes, the burn) goes at once.
func drop() -> void:
	for child: Node in get_children():
		if child is SpellLightning: (child as SpellLightning).stop()
		elif child is BurnMark: child.queue_free()
	figure = null
	burst_shown = null

## Where the figure stands (its box's corners) and the impact's ground round
## the bite, for the caster's camera (UltFraming; the pillar and the sky's
## bolts reach into the sky on purpose and are not among them).
func frame_points() -> PackedVector3Array:
	var points := PackedVector3Array()
	if figure!=null and is_instance_valid(figure) and figure.phase!=FigureLightning.Phase.GONE: points.append_array(figure.corners())
	if burst_shown!=null and is_instance_valid(burst_shown) and burst_shown.showing():
		var ground := burst_shown.foot
		for way: Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]: points.append(ground+way*burst_shown.radius)
	return points

## Dust rolls out in a ring, debris and sparks fly from the middle, the rift
## smoke bursts.
func _world_answers(at: Vector3, radius: float) -> void:
	for puff in range(DUST_PUFFS):
		var out := Vector3.RIGHT.rotated(Vector3.UP,TAU*float(puff)/float(DUST_PUFFS))
		_puff("dust",at+out*radius*DUST_RING,DUST_SCALE,DUST_STRENGTH,out)
	_puff("chunks",at,CHUNKS_SCALE,CHUNKS_STRENGTH,Vector3.ZERO)
	_puff("sparks",at+Vector3.UP,SPARKS_SCALE,SPARKS_STRENGTH,Vector3.ZERO)
	if _sprites!=null and is_instance_valid(_sprites): _sprites.play(LineSpellFx.SMOKE_ROOT,SMOKE_CLIP,at,_heading,SpellSprites.Depth.GROUNDED,false)

func _puff(preset: String, at: Vector3, scale: float, strength: float, direction: Vector3) -> void:
	var footfalls := Footfalls.of(self)
	if footfalls==null or footfalls.particles==null: return
	var look := FigureLightning.LOOK
	footfalls.particles.emit(preset,at,[look.core,look.mid,look.edge],scale,direction,strength)

func _figure_id() -> String:
	return _spec.text("figure") if _spec!=null else ""

func _height() -> float:
	return LightningBeast.height_of(_spec) if _spec!=null else LightningBeast.CASTER_READS_M
