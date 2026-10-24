class_name Spell
extends RefCounted
## The base of every spell's behaviour (spells v1, Documentation/plan/spells.md
## §7; user 2026-10-17: base classes and kinds that inherit them, so a new
## spell of a known kind is a data entry and a new kind is a subclass).
## Built once per spell id by SpellKinds and stateless: what a cast holds
## lives in SpellAuthority's cast (authority side) and the caster's hold
## (RiftToolMagic); a kind only says what happens.
##
## Two sides, kept apart (simulation apart from presentation):
##   the authority's hooks (no scene): whether and what a cast costs at its
##   start, whether it cools down then, what a held cast does on each tick and
##   with a hit that reaches its caster, what its release settles;
##   the caster's hooks (the scene, through RiftToolMagic): in which modes it
##   is cast, whether it can be cast now, what a held cast shows each frame,
##   whether letting go of the button ends it, what the release does in the
##   world, what ends with it.
## The subclasses: InstantSpell (cast in one go), ChargedSpell (held to charge,
## released), HeldSpell (held, ends when let go), UltimateSpell (an ult: the
## ult meter's, forming by itself) and one class per kind below them
## (SpellKinds.script_of).

## How a held cast ended (`ended`): let go by the caster, ended by the
## authority (a shield caught its hit, a breath ran out, the pool ran dry), or
## dropped (the tool rests, the mode changed, the body was taken).
enum End {LET_GO, BROKEN, DROPPED}

## Why a spell is not ready in the scene (`unready`).
const UNREADY_LOADING := "loading"
const UNREADY_IN_FLIGHT := "in_flight"

var spec: SpellSpec

func _init(spell_spec: SpellSpec) -> void:
	spec = spell_spec

# --- the authority's side --------------------------------------------------------------

## Whether a cast of it is held after its start (its seconds count on the
## actor's tick until it is released, lowered or cancelled).
func held() -> bool:
	return spec.cast=="charge"

## The share a running cast releases by its held seconds (uncharged: whole).
func charge_share(_seconds: float) -> float:
	return 1.0

## Rift energy its start takes from a pool of `pool_max`.
func start_cost(pool_max: float) -> float:
	return spec.full_cost(pool_max)

## Whether its cooldown starts with its start (else when it ends).
func cools_at_start() -> bool:
	return true

## Whether its release is a release (a held spell is lowered instead).
func releasable() -> bool:
	return true

## Why a cast of it by `actor` cannot start now beyond the common checks
## ("" = it can, else a SpellAuthority.REFUSED_*): a held spell needs some rift
## energy in the pool to start (unless the developer switch makes spells free).
func refuse_start(spells: SpellAuthority, _world: DuskrootWorld, _actor: String, vitals: PlayerVitalsState) -> String:
	if held() and vitals.rift_energy<=0.0 and not spells.free: return SpellAuthority.REFUSED_ENERGY
	return ""

## What its pending cast `cast` of `actor` does with a hit that reaches the
## actor now, decided once before any consequence (spells.md §7.1):
## SpellAuthority.GUARD_NONE lets it through; a shield catches it
## (ShieldSpell), an ult's forming lets nothing reach (UltimateSpell).
func guard(_spells: SpellAuthority, _actor: String, _cast: Dictionary) -> String:
	return SpellAuthority.GUARD_NONE

## Whether nothing harms the actor while its cast `cast` is pending (an ult
## forming: no damage, no harmful effect, user 2026-10-18).
func untouchable(_cast: Dictionary) -> bool:
	return false

## One tick of a held cast (`cast`, the authority's record): false when it
## ends now (its pool ran dry, its longest hold passed).
func tick_cast(_spells: SpellAuthority, _world: DuskrootWorld, _actor: String, _cast: Dictionary, _delta: float) -> bool:
	return true

## What its release settles beyond the event (`release`, filled in place):
## "" when it may leave, else a refusal (SpellAuthority.REFUSED_*).
func settle_release(_spells: SpellAuthority, _world: DuskrootWorld, _actor: String, _cast: Dictionary, _release: Dictionary) -> String:
	return ""

## A cast of it that is dropped before its end: a held spell is lowered (its
## cooldown starts), anything else cancelled (nothing paid, nothing cools).
func drop_cast(spells: SpellAuthority, actor: String, cast_id: int) -> void:
	spells.cancel(actor,cast_id)

# --- the caster's side -----------------------------------------------------------------

## Whether it is cast in the tool's mode `mode` (ModeWheel modes): a spell
## in Magie; an ult in Kampf and Magie too (UltimateSpell).
func casts_in(mode: String) -> bool:
	return mode==ModeWheel.MAGIC

## Whether a held cast of it lasts while the use button is held (letting go
## ends or releases it); an ult, pressed once, forms by itself.
func follows_button() -> bool:
	return true

## Whether the body follows the cursor until this cast's contact frame.
func tracks_release_aim() -> bool:
	return false

## Whether the chosen spell shows where its next release will land.
func has_impact_preview() -> bool:
	return false

## Whether it is aimed at the floor (it lies on the ground: a wall's foot in
## front of its face) rather than at the point under the pointer (a wall
## there itself; user 2026-10-24).
func aims_at_ground() -> bool:
	return false

## Its predicted impact cast in `element`: {"point": where it lands (on the
## face it meets, or the ground under it), or null without one; "normal": the
## face's there (its ring lies on it); "path": its way there (a thrown
## spell's, for the dotted arc; empty for one that shows none)}.
func impact(_queries: SpellQueries, _from: Vector3, _target: Vector3, _heading: Vector3, _share: float, _element: String) -> Dictionary:
	return {"point":null,"normal":Vector3.UP,"path":PackedVector3Array()}

## Why it cannot be cast with `element` now beyond the common checks ("" =
## it can), as a text.
func blocked(_magic: RiftToolMagic, _element: String) -> String:
	return ""

## Whether what it needs in the scene is ready (a pool, a loaded library).
func ready(_magic: RiftToolMagic, _element: String) -> bool:
	return true

## Why what it needs in the scene is not ready ("" = it is), for the refusal
## the caster shows (user 2026-10-21: a clear reason, not always the
## cooldown's): its look still loads, or every projectile of its pool flies.
func unready(magic: RiftToolMagic, element: String) -> String:
	return "" if ready(magic,element) else UNREADY_LOADING

## Asks ahead for what a cast of it with `element` will need (the frame tick in Magie).
func prepare(_magic: RiftToolMagic, _element: String) -> void:
	pass

## One frame of a held cast that still holds (what it shows, its pulses).
func hold_frame(_magic: RiftToolMagic, _cast: Dictionary, _delta: float) -> void:
	pass

## One frame of a running cast before its contact (a flick winding up): what
## it shows meanwhile (spells improvement plan, package 4a).
func run_frame(_magic: RiftToolMagic, _cast: Dictionary) -> void:
	pass

## The use button is let go while it is held: true when the cast ends here
## (HeldSpell), false when its release clip plays and releases it (ChargedSpell).
func let_go(_magic: RiftToolMagic, _cast: Dictionary) -> bool:
	return false

## The release at the body's contact frame: what it does in the world.
func release(_magic: RiftToolMagic, _cast: Dictionary, _release: Dictionary) -> void:
	pass

## A held cast ended without its release, `how` (End): what it showed goes.
## A dropped cast only cleans up; it deals nothing more.
func ended(_magic: RiftToolMagic, _cast: Dictionary, _how: End) -> void:
	pass

# --- shared helpers --------------------------------------------------------------------

## A blow of this spell from the caster (`at`, `reach`, plus `extra` fields):
## on creatures only, its riders landing on them too.
func blow(magic: RiftToolMagic, element: String, at: Vector3, reach: float, extra: Dictionary = {}) -> Dictionary:
	var fields := {"at":at,"reach":reach,"damage":spec.value("damage"),"element":element,"push":spec.push_for(element),
		"effects":spec.riders_for(element),"status_mobs":true,"source":magic.tool.app.player,"player":false,"name":spec.id}
	fields.merge(extra,true)
	return fields

## Deals `fields` through WorldImpacts (where there are none, nothing
## happens) and reports what it did ({hit, player}; {} without impacts).
func strike(magic: RiftToolMagic, fields: Dictionary) -> Dictionary:
	var impacts := WorldImpacts.dealing(magic.tool)
	return impacts.strike(fields) if impacts!=null else {}

## A strong hit holds the world a beat (spells improvement plan, package 5;
## user 2026-10-24: the full Rissentladung, Erdstoß, Bruchwelle and the
## Rissschild's parry, 100 ms): when this spell names a hit stop
## (`hit_stop_s`) and its blow's `report` hit someone, as the blow shows: at
## once, or when `shown` comes (a strike's return stroke, SpellLightning.
## struck: the stop falls on its bright stroke however its picture was held;
## Codex 2026-10-24). A stroke that never shows holds nothing.
func hit_stop(magic: RiftToolMagic, report: Dictionary, shown: Signal = Signal()) -> void:
	if spec.value("hit_stop_s")<=0.0 or (report.get("hit",[]) as Array).is_empty(): return
	if shown.is_null(): hold_hit(magic)
	else: shown.connect(hold_hit.bind(magic),CONNECT_ONE_SHOT)

## The hit stop now, whoever was hit (a parry): alone the world nearly stops
## (UltTempo), in co-op only the picture holds (PictureHold); nothing when the
## spell names none.
func hold_hit(magic: RiftToolMagic) -> void:
	var seconds := spec.value("hit_stop_s")
	if seconds<=0.0 or not is_instance_valid(magic.tool): return
	var tempo := UltTempo.of(magic.tool)
	if tempo!=null and tempo.hit_stop(spec.id.hash(),seconds): return
	var hold := PictureHold.of(magic.tool)
	if hold!=null: hold.hold(seconds)

## Runs `action` after `seconds` of play, as long as the caster's world is
## still the one it was cast in (`later`).
func after(magic: RiftToolMagic, seconds: float, action: Callable) -> void:
	var world: Node3D = magic.tool.world if magic.tool!=null else null
	later(world,seconds,func() -> void:
		if magic.tool!=null and magic.tool.world==world: action.call())

## Runs `action` after `seconds` of `world`'s physics ticks: a timer under the
## world, so the world's pause holds it (App.set_world_paused disables the
## world, the tree is not paused) and a world that goes takes it along.
static func later(world: Node, seconds: float, action: Callable) -> void:
	if world==null or not world.is_inside_tree(): return
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = seconds
	timer.process_callback = Timer.TIMER_PROCESS_PHYSICS
	timer.timeout.connect(func() -> void:
		timer.queue_free()
		action.call())
	world.add_child(timer)
	timer.start()

## The view kicks at `at` by the spell's `shake` (CameraTremor weights) times
## `share` (user 2026-10-18: Erdstoß, Bruchwelle and the Rissentladung shake
## the camera). Presentation only, the local camera; nothing without one.
func shake(magic: RiftToolMagic, at: Vector3, share: float = 1.0) -> void:
	var weight := spec.value("shake")*share
	if weight<=0.0 or magic.tool==null or magic.tool.app==null: return
	var tremor: CameraTremor = magic.tool.app.tremor
	if tremor!=null: tremor.kick(at,weight)

## Plays the sound `id` at `at` in the caster's world (spells' sounds,
## Documentation/audio/sfx-master-plan.md §4.13); nothing without a director.
func sound(magic: RiftToolMagic, id: StringName, at: Vector3) -> void:
	var audio := AudioDirector.of(magic.tool) if magic.tool!=null else null
	if audio!=null: audio.play(id,at)

## A burst of `preset` particles in `element`'s colours at `at`.
func burst(magic: RiftToolMagic, at: Vector3, element: String, preset: String, scale: float) -> void:
	var footfalls := Footfalls.of(magic.tool)
	if footfalls==null or footfalls.particles==null: return
	var look := RiftFx.style(element)
	footfalls.particles.emit(preset,at,[look.core,look.mid,look.edge],scale)
