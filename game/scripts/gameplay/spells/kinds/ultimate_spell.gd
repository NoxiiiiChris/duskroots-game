class_name UltimateSpell
extends Spell
## The base of every ult (ults, Documentation/plan/ults.md; user 2026-10-18:
## ults inherit from the spells' main class as the spells' kinds do, so a new
## ult of a known kind is a data entry and a new kind is a subclass of this).
##
## An ult is cast with its own key in Kampf and Magie (RiftToolMagic.ult). It
## costs no rift energy and has no cooldown: it takes the whole ult meter
## (SpellAuthority.meter, filled by the damage its caster deals to creatures;
## with the developer switch always full), paid at its release. Pressed once,
## it forms by itself: its cast is held by the authority while it forms
## (forming_s of the world's time, counted on the actor's tick), its caster
## rooted (its data's move) and untouchable meanwhile (no damage, no harmful
## effect, nothing pushes: user 2026-10-18), and the body's release clip lets
## it go at its contact frame once it has formed. A forming that is never
## released ends after RELEASE_GRACE_S with nothing paid (the meter stays).
## The moment is staged round it on the caster's machine: the world slows
## while it forms when nobody plays along (UltTempo, `time_scale`) and its
## sounds go muffled and lower meanwhile (UltHush), cinema
## bars frame it and the HUD fades (UltCinema), the world's light dims by
## `storm_dark` until its impact (WorldLightDip), and the camera keeps what
## the kind names (`framing_points`) in the picture (UltFraming), punching in
## by `punch_share` at its impact (`at_impact`), until its run is over.
## Subclass: BeastSpell (a figure of lightning that hunts its target).

## A forming lasts at most this much longer than its forming_s (s) before the
## authority ends it unreleased.
const RELEASE_GRACE_S := 2.0
## A release this much earlier than its forming_s still counts (s: the
## release clip's contact frame may come a tick early).
const RELEASE_EARLY_S := 0.05

# --- the authority's side --------------------------------------------------------------

func held() -> bool:
	return true

func start_cost(_pool_max: float) -> float:
	return 0.0

func cools_at_start() -> bool:
	return false

## It starts only with a full meter (or the developer switch).
func refuse_start(spells: SpellAuthority, _world: DuskrootWorld, actor: String, _vitals: PlayerVitalsState) -> String:
	return "" if spells.free or spells.meter.full(actor) else SpellAuthority.REFUSED_METER

## It holds while it forms; one never released ends after RELEASE_GRACE_S.
func tick_cast(_spells: SpellAuthority, _world: DuskrootWorld, _actor: String, cast: Dictionary, _delta: float) -> bool:
	return float(cast.held)<spec.value("forming_s")+RELEASE_GRACE_S

## Its release comes once it has formed and takes the whole meter.
func settle_release(spells: SpellAuthority, _world: DuskrootWorld, actor: String, cast: Dictionary, _release: Dictionary) -> String:
	if float(cast.held)<spec.value("forming_s")-RELEASE_EARLY_S: return SpellAuthority.REFUSED_INVALID
	if not spells.free: spells.meter.spend(actor)
	spells.cool(actor,spec)
	return ""

## Dropped while it forms, nothing was paid: it is cancelled.
func drop_cast(spells: SpellAuthority, actor: String, cast_id: int) -> void:
	spells.cancel(actor,cast_id)

## Nothing reaches its caster while it forms, and nothing is used up.
func guard(_spells: SpellAuthority, _actor: String, _cast: Dictionary) -> String:
	return SpellAuthority.GUARD_IMMUNE

func untouchable(_cast: Dictionary) -> bool:
	return true

# --- the caster's side -----------------------------------------------------------------

func casts_in(mode: String) -> bool:
	return mode==ModeWheel.FIGHT or mode==ModeWheel.MAGIC

func follows_button() -> bool:
	return false

## A body still thrown by a push cannot root to form (it would slide under
## the forming and fall out of it).
func blocked(magic: RiftToolMagic, _element: String) -> String:
	var player: Variant = magic.tool.app.player if magic.tool!=null and magic.tool.app!=null else null
	var status: Variant = player.get("status") if player is Object else null
	if status is Object and (status.get("push") as Vector3).length_squared()>0.0: return DuskrootLocale.t("SPELL_COOLDOWN")
	return ""

## One frame while it forms: the moment is staged (once), the subclass shows
## its forming by the share formed, and once formed the release clip plays.
func hold_frame(magic: RiftToolMagic, cast: Dictionary, _delta: float) -> void:
	var spells := magic.authority()
	if spells==null: return
	var forming := spec.value("forming_s")
	var held_s := spells.held(magic.tool.actor())
	_stage(magic,cast)
	form_frame(magic,cast,clampf(held_s/forming,0.0,1.0) if forming>0.0 else 1.0)
	if held_s>=forming: magic.let_go(true)

## Its release clip releases it (RiftToolMagic.let_go plays it).
func let_go(_magic: RiftToolMagic, _cast: Dictionary) -> bool:
	return false

## The release at the body's contact frame: the world runs at its pace again
## and the subclass lets its ult loose.
func release(magic: RiftToolMagic, cast: Dictionary, release_event: Dictionary) -> void:
	var tempo := UltTempo.of(magic.tool)
	if tempo!=null: tempo.resume(int(cast.id))
	var hush := UltHush.of(magic.tool,false)
	if hush!=null: hush.release(int(cast.id))
	unleash(magic,cast,release_event)

## It ended without its release: the moment is over, what it showed goes.
func ended(magic: RiftToolMagic, cast: Dictionary, _how: End) -> void:
	finish_moment(magic.tool,int(cast.id))
	abandon(magic,cast)

## The moment of cast `cast_id` is over (its run ended, or it never ran): the
## world's pace, the bands, the HUD come back.
static func finish_moment(node: Node, cast_id: int) -> void:
	var tempo := UltTempo.of(node)
	if tempo!=null: tempo.resume(cast_id)
	var hush := UltHush.of(node,false)
	if hush!=null: hush.release(cast_id)
	var cinema := UltCinema.of(node)
	if cinema!=null: cinema.close(cast_id)
	var framing := UltFraming.of(node,false)
	if framing!=null: framing.close(cast_id)
	var dip := WorldLightDip.of(node,false)
	if dip!=null: dip.lift(dark_source(cast_id))

## Cast `cast_id` of `ult_spec` struck home: the world's light comes back and
## the camera punches in.
static func at_impact(node: Node, cast_id: int, ult_spec: SpellSpec) -> void:
	var dip := WorldLightDip.of(node,false)
	if dip!=null: dip.lift(dark_source(cast_id))
	var framing := UltFraming.of(node,false)
	if framing!=null and ult_spec!=null: framing.punch(cast_id,ult_spec.value("punch_share"))

## The source a cast's darkening of the world goes by.
static func dark_source(cast_id: int) -> StringName:
	return StringName("ult_%d" % cast_id)

# --- what a kind of ult adds -----------------------------------------------------------

## The world points its caster's camera keeps in the picture while its moment
## lasts (none: the camera stays as the player has it).
func framing_points(_magic: RiftToolMagic) -> PackedVector3Array:
	return PackedVector3Array()

## What it shows while it forms, `share` (0..1) formed.
func form_frame(_magic: RiftToolMagic, _cast: Dictionary, _share: float) -> void:
	pass

## What its release lets loose in the world (the authority settled `release_event`).
func unleash(_magic: RiftToolMagic, _cast: Dictionary, _release_event: Dictionary) -> void:
	pass

## What it showed goes: its cast ended unreleased.
func abandon(_magic: RiftToolMagic, _cast: Dictionary) -> void:
	pass

## The moment is staged once per cast: the world slows (solo), the bands
## slide in, the HUD fades, the light dims and the camera frames what the
## kind names.
func _stage(magic: RiftToolMagic, cast: Dictionary) -> void:
	if bool(cast.get("staged",false)): return
	cast["staged"] = true
	var tempo := UltTempo.of(magic.tool)
	if tempo!=null and spec.value("time_scale")>0.0 and tempo.slow(int(cast.id),spec.value("time_scale")):
		var hush := UltHush.of(magic.tool)
		if hush!=null: hush.hush(int(cast.id))
	var cinema := UltCinema.of(magic.tool)
	if cinema!=null: cinema.open(int(cast.id),magic.tool.app)
	var framing := UltFraming.of(magic.tool)
	if framing!=null: framing.open(int(cast.id),framing_points.bind(magic))
	var dip := WorldLightDip.of(magic.tool) if spec.value("storm_dark")>0.0 else null
	if dip!=null: dip.want(dark_source(int(cast.id)),1.0-spec.value("storm_dark"))
