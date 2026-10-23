class_name BeastSpell
extends UltimateSpell
## A beast ult (ults, Documentation/plan/ults.md; user 2026-10-18: the
## Dragon-Storm): a figure of lightning (its data's `figure`, four caster
## heights: user 2026-10-20, five left it out of the picture) forms above and
## in front of its caster in a storm, roars, hunts
## the creature nearest the point aimed at, piercing every creature on its way
## with falling damage, bites shut at its target and bursts there (area
## damage, knock-back, a stagger, a flat dent in the ground), and then bolts
## rise from the ground round it, each leaping on to creatures near it.
##
## Its run is a LightningBeast from the caster's pool (one, made when the
## spell is first prepared, under the tool's world), simulated on the host's
## physics tick (BeastFlight) and shown by its BeastLook; the blows go through
## WorldImpacts and fill no ult meter. Without its figure the spell is
## refused (art fails closed).

## Beasts of a caster's pool: one ult runs at a time.
const POOL := 1
## The rift smoke bursting at its impact (the Rissentladung's flipbook), owned
## while the tool may cast it.
const SMOKE_ROLE := "ult_smoke"
## Where it forms: this far ahead of its caster and this high (shares of its
## height), the caster's hand meanwhile (m over the feet, m ahead of them).
const FORM_AHEAD := 1.03
const FORM_LIFT := 0.2

func blocked(magic: RiftToolMagic, element: String) -> String:
	if not BeastFigure.available(spec.text("figure")): return DuskrootLocale.t("SPELL_NO_ART")
	return super.blocked(magic,element)

func ready(magic: RiftToolMagic, _element: String) -> bool:
	return magic.beasts.any(func(beast: LightningBeast) -> bool: return is_instance_valid(beast) and beast.idle())

func prepare(magic: RiftToolMagic, _element: String) -> void:
	if magic.beasts.size()<POOL or not is_instance_valid(magic.beasts[0]): _fill_pool(magic)
	magic.own_library(SMOKE_ROLE,LineSpellFx.SMOKE_ROOT)

## The head forms where it will roar, the caster's hand and feet feeding it.
func form_frame(magic: RiftToolMagic, cast: Dictionary, share: float) -> void:
	var beast := _beast(magic)
	if beast==null: return
	var player: Node3D = magic.tool.app.player
	beast.form(int(cast.id),spec,forming_point(spec,player.global_position,magic.body().heading),magic.body().heading,share,magic.body().hand_point(),player.global_position)

## It is let loose on what the aim picks at the release (CombatAim: the
## creature under the pointer, else its point; RiftToolMagic picks again at
## the release), else on the point aimed at when it began.
func unleash(magic: RiftToolMagic, cast: Dictionary, release_event: Dictionary) -> void:
	var beast := _beast(magic)
	if beast==null: return
	var player: Node3D = magic.tool.app.player
	var picked := bool(magic.aim.get("ok",false))
	var target: Variant = magic.aim.get("point") if picked else cast.get("target")
	beast.launch(player,magic.tool.actor(),magic.authority(),spec,release_event,target if target is Vector3 else player.global_position+Vector3(release_event.heading)*spec.value("range_m"),
		forming_point(spec,player.global_position,release_event.heading),magic.tool.app.get("tremor") as CameraTremor,magic.sprites(),
		magic.aim.get("body") as Node3D if picked else null)

func abandon(magic: RiftToolMagic, _cast: Dictionary) -> void:
	var beast := _beast(magic)
	if beast!=null: beast.abort()

## Its caster, its figure, its target and its impact stay in the picture.
func framing_points(magic: RiftToolMagic) -> PackedVector3Array:
	var beast := _beast(magic)
	return beast.frame_points() if beast!=null else PackedVector3Array()

## Where a beast of `beast_spec` forms for a caster standing at `feet` facing
## `heading`: above and in front of the caster, its jaws toward the heading.
static func forming_point(beast_spec: SpellSpec, feet: Vector3, heading: Vector3) -> Vector3:
	var height := LightningBeast.height_of(beast_spec)
	var way := Vector3(heading.x,0.0,heading.z).normalized()
	return feet+way*height*FORM_AHEAD+Vector3.UP*height*FORM_LIFT

## The pool's beast (the one a cast is formed and run with), or null.
func _beast(magic: RiftToolMagic) -> LightningBeast:
	for beast: LightningBeast in magic.beasts:
		if is_instance_valid(beast): return beast
	return null

## The pool's beast under the tool's world (again after a world change freed it).
func _fill_pool(magic: RiftToolMagic) -> void:
	magic.beasts = magic.beasts.filter(func(beast: LightningBeast) -> bool: return is_instance_valid(beast))
	if magic.tool.world==null: return
	while magic.beasts.size()<POOL:
		var fresh := LightningBeast.new()
		fresh.name = "LightningBeast"
		magic.tool.world.add_child(fresh)
		magic.beasts.append(fresh)
