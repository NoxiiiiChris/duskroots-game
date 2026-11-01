class_name ConeSpell
extends HeldSpell
## A breathed cone (Glutatem, spells.md §2): while held, flame tongues lick
## at the hands and fire balls roll out along the aim (SpellFx.breath, feel
## pass 2's flipbooks, user 2026-10-18), and every tick_s a pulse strikes
## everything in the cone in front of the figure. The pulses are counted on
## the actor's tick by the authority (each handed out once, also those due
## when it ended) and dealt here. It is cast only once its flipbooks are
## loaded (no breath without its look).

## How hard the world answers a pulse (Footfalls weight), and the sparks off
## the fire's tip (PixelParticles preset, scale).
const WEIGHT := 0.2
const SPARKS := "sparks"
const SPARK_SCALE := 1.5
## Who owns the breath's flipbooks (ConeSpellFx.BREATH_ROOT).
const BREATH_ROLE := "spell_breath"

func ready(magic: RiftToolMagic, _element: String) -> bool:
	return magic.library_ready(BREATH_ROLE,ConeSpellFx.BREATH_ROOT)

func prepare(magic: RiftToolMagic, _element: String) -> void:
	magic.own_library(BREATH_ROLE,ConeSpellFx.BREATH_ROOT)

func tick_cast(spells: SpellAuthority, world: DuskrootWorld, actor: String, cast: Dictionary, delta: float) -> bool:
	# Paid first: a tick the pool cannot pay brings no pulse.
	if not paid(spells,world,actor,delta): return false
	cast.pulse_left = float(cast.get("pulse_left",spec.value("tick_s")))-delta
	while float(cast.pulse_left)<=0.0:
		cast.pulses = int(cast.get("pulses",0))+1
		cast.pulse_left = float(cast.pulse_left)+spec.value("tick_s")
	return within_hold(cast)

func hold_frame(magic: RiftToolMagic, cast: Dictionary, delta: float) -> void:
	_breathe_due(magic,cast)
	var body = magic.body()
	magic.fx.breath(magic.sprites(),body.hand_point(),body.heading,delta)

func let_go(magic: RiftToolMagic, cast: Dictionary) -> bool:
	_breathe_due(magic,cast)
	return super.let_go(magic,cast)

func ended(magic: RiftToolMagic, cast: Dictionary, how: End) -> void:
	_breathe_due(magic,cast,how)
	magic.body().finish()
	magic.fx.end_breath()

## The pulses of `cast_id` that land now, each handed out once: let go or out
## of breath, the last ones due still land; dropped, they are taken and none
## lands.
func landing(spells: SpellAuthority, actor: String, cast_id: int, how: End) -> int:
	var due := spells.take_pulses(actor,cast_id)
	return 0 if how==End.DROPPED else due

func _breathe_due(magic: RiftToolMagic, cast: Dictionary, how: End = End.LET_GO) -> void:
	var spells := magic.authority()
	if spells==null: return
	for pulse in range(landing(spells,magic.tool.actor(),int(cast.id),how)): _breathe(magic,str(cast.element),magic.body().heading)

## One pulse: everything in the cone in front of the figure.
func _breathe(magic: RiftToolMagic, element: String, heading: Vector3) -> void:
	var player: Node3D = magic.tool.app.player
	strike(magic,blow(magic,element,player.global_position,spec.value("reach_m"),{"forward":heading,
		"arc_cos":cos(deg_to_rad(spec.value("arc_deg")*0.5)),"push":0.0,"weight":WEIGHT,"ground":false}))
	burst(magic,player.global_position+heading*spec.value("reach_m")+Vector3.UP*PlayerCast.HAND_M,element,SPARKS,SPARK_SCALE)
