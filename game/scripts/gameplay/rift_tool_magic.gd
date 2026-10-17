class_name RiftToolMagic
extends RefCounted
## The rift tool's magic mode (spells v1, Documentation/plan/spells.md §7):
## the use button casts the spell chosen on the wheel's layer Zauber with the
## element of the layer Element. The order is fixed (Codex 2026-10-16): the
## body and the art are checked first, then the authority decides and takes
## the cost (SpellAuthority.begin), then the body casts (PlayerCast) and the
## spell leaves the hand at the clip's contact frame. A charged spell is held
## while the use button is: the figure turns to the aim, the focus grows (a
## line) or the shell stands (a shield), and letting go releases or lowers it.
## Nothing here decides a cast or keeps a cooldown of its own.

## A pool of bolts per caster: at most this many fly at once.
const BOLT_POOL := 8
## Who owns the bolt's library while the tool may cast it (CreatureLibraries).
const LIBRARY_ROLE := "spell_bolt"
## Translation keys of the authority's and the body's refusals.
const REASON_KEYS := {SpellAuthority.REFUSED_LOCKED:"TOOL_LOCKED",SpellAuthority.REFUSED_COMING:"SPELL_COMING",
	SpellAuthority.REFUSED_ELEMENT:"SPELL_ELEMENT_REFUSED",SpellAuthority.REFUSED_COOLDOWN:"SPELL_COOLDOWN",
	SpellAuthority.REFUSED_ENERGY:"TOOL_NO_ENERGY",PlayerCast.NO_CLIP:"SPELL_NO_ART",
	PlayerCast.NOT_NOW:"SPELL_COOLDOWN"}
## The phase the locked mode names.
const MAGIC_PHASE := "A6"
## How hard the world answers a discharge's line (Footfalls weight).
const LINE_WEIGHT := 0.6

var tool: RiftTool
var _bolts: Array[ElementBolt] = []
var _requested := ""
## What casting shows beside the body.
var fx := SpellFx.new()
## The charge or shield held now: {cast: the authority's event, spec}.
var _held: Dictionary = {}

## The spell chosen on the wheel ("" for none).
func spell() -> String:
	return tool.wheel.selected(ModeWheel.SPELLS) if tool!=null else ""

## The element the next cast carries: the Element layer's choice, the
## player's own element without one.
func cast_element() -> String:
	if tool==null: return ""
	var chosen := tool.wheel.selected(ModeWheel.ELEMENT)
	return chosen if not chosen.is_empty() else str(tool.element)

## The authority's spells part, or null outside a world (a tool without an
## app, a stand-in world without one: magic stays locked, fails closed).
func authority() -> SpellAuthority:
	if tool==null or tool.app==null: return null
	var session: Variant = tool.app.get("session")
	var world: Variant = session.get("world") if session is Object else null
	return world.get("spells") as SpellAuthority if world is Object else null

func unlocked() -> bool:
	var spells := authority()
	return spells!=null and spells.unlocked

## Seconds until `id` may be cast again (the wheel's veil).
func cooldown_left(id: String) -> float:
	var spells := authority()
	return spells.cooldown_left(tool.actor(),id) if spells!=null else 0.0

func cooldown_of(id: String) -> float:
	var spec := SpellBook.spec(id)
	return spec.cooldown_s if spec!=null else 0.0

## Whether the pool holds the start cost of `id` (the wheel's starved disc).
func can_afford(id: String) -> bool:
	var spec := SpellBook.spec(id)
	var spells := authority()
	if spec==null or spells==null: return false
	var vitals: PlayerVitalsState = tool.app.session.world.player_vitals(tool.actor())
	return vitals!=null and vitals.rift_energy>=spec.start_cost(vitals.rift_energy_max)

## Why entry `id` of the layer Zauber cannot be cast ("" = it can), as a text.
func blocked(id: String) -> String:
	var spec := SpellBook.spec(id)
	if spec==null or not spec.implemented(): return DuskrootLocale.t("SPELL_COMING")
	if spec.kind=="bolt" and not ElementBolt.available(spec.element_for(cast_element())): return DuskrootLocale.t("SPELL_NO_ART")
	return ""

## The use button: one cast of the chosen spell toward the aimed point.
func press() -> void:
	var app: Node = tool.app
	var spec := SpellBook.spec(spell())
	var spells := authority()
	if spec==null or spells==null: return
	var toward: Vector3 = tool.target_point-app.player.global_position
	toward.y = 0.0
	if toward.length_squared()<0.01: toward = Vector3(1,0,0)
	var why := blocked(spec.id)
	if why.is_empty(): why = _reason(app.player.cast.ready_for(spec,toward))
	# Its library still loads, or every bolt of the pool still flies.
	if why.is_empty() and spec.kind=="bolt" and not _bolt_ready(spec.element_for(cast_element())): why = DuskrootLocale.t("SPELL_COOLDOWN")
	if not why.is_empty():
		tool.say(why)
		return
	var origin: Vector3 = app.player.global_position
	var decided := spells.begin(tool.actor(),spec.id,cast_element(),origin,tool.target_point)
	if not decided.ok:
		tool.say(_reason(str(decided.reason)))
		if str(decided.reason)==SpellAuthority.REFUSED_ENERGY and app.audio!=null: app.audio.play(&"sfx_rift_energy_empty")
		return
	# The body was checked in this same tick; a spell never leaves without
	# its cast (no instant fallback, spells.md §7.1).
	if spec.cast=="charge":
		if app.player.cast.begin(spec,toward): _held = {"cast":decided.cast,"spec":spec}
		else: spells.cancel(tool.actor(),int(decided.cast.id))
	elif not app.player.cast.begin(spec,toward,_release.bind(spec,decided.cast)):
		push_warning("RiftToolMagic: the body refused a cast it had accepted (%s)" % spec.id)

## The use button is let go: a held line is released (at the release clip's
## contact frame), a held shield lowered.
func let_go() -> void:
	if _held.is_empty() or bool(_held.get("let_go",false)): return
	var cast: Dictionary = _held.cast
	var spec: SpellSpec = _held.spec
	var body = tool.app.player.cast
	var spells := authority()
	if spec.kind=="shield":
		_held = {}
		if spells!=null: spells.lower(tool.actor(),int(cast.id))
		body.finish()
		fx.end_shield(false)
		return
	# The charge stops growing now; the hold stays tracked until the release
	# resolves at its contact frame (or is cut short: `drop`).
	_held["let_go"] = true
	if spells!=null: spells.freeze(tool.actor(),int(cast.id))
	body.let_go(_release.bind(spec,cast))

## One frame of the tool (RiftTool._process): the bolt's library asked ahead
## in Magie, and a held spell kept: the figure turns to the aim, the focus or
## the shell follows; a body taken (a stagger, a death), a mode left or a
## shield broken by the hit it caught ends the hold.
func tick(delta: float, in_magic: bool) -> void:
	if fx.world==null and tool!=null: fx.world = tool.world
	fx.tick(delta)
	if in_magic: prepare()
	if _held.is_empty(): return
	var app: Node = tool.app
	var spells := authority()
	var body = app.player.cast
	var cast: Dictionary = _held.cast
	var spec: SpellSpec = _held.spec
	if spells==null or not in_magic or not body.active:
		drop()
		return
	if bool(_held.get("let_go",false)): return
	# A release lost while the tool could not hear it (a pause, a panel) is a let-go.
	if not Input.is_action_pressed("tool_use"):
		let_go()
		return
	body.aim(tool.target_point-app.player.global_position)
	if not spells.holding(tool.actor(),int(cast.id)):
		_held = {}
		fx.end_charge()
		if spec.kind=="shield":
			body.let_go(Callable())
			fx.end_shield(true)
		return
	match spec.kind:
		"line": fx.charge(body.hand_point(),spec.charge_share(spells.held(tool.actor())),str(cast.element))
		"shield": fx.shield(app.player.global_position,str(cast.element))

## A held spell ends without its effect (the tool rests, the mode changed, the
## body was taken): a charge is cancelled, a shield lowered.
func drop() -> void:
	if _held.is_empty():
		fx.clear()
		return
	var cast: Dictionary = _held.cast
	var spec: SpellSpec = _held.spec
	_held = {}
	var spells := authority()
	if spells!=null:
		if spec.kind=="shield": spells.lower(tool.actor(),int(cast.id))
		else: spells.cancel(tool.actor(),int(cast.id))
	if tool.app!=null and tool.app.player!=null and tool.app.player.cast.active: tool.app.player.cast.finish()
	fx.end_charge()
	fx.end_shield(false)

## The spell leaves the hand (PlayerCast's contact frame): the authority
## settles where and toward where, and the spell follows that release.
func _release(_hand: String, spec: SpellSpec, cast: Dictionary) -> void:
	var spells := authority()
	var app: Node = tool.app
	if not _held.is_empty() and int(_held.cast.id)==int(cast.id): _held = {}
	if spells==null:
		fx.end_charge()
		return
	var left := spells.release(tool.actor(),int(cast.id),app.player.cast.hand_point(),app.player.cast.heading)
	if not left.ok:
		fx.end_charge()
		return
	match spec.kind:
		"bolt": _fire_bolt(spec,left.release)
		"line": _discharge(spec,left.release)

## The charged line: every creature within its width over its length (both
## by the share it was charged), and its beam.
func _discharge(spec: SpellSpec, release: Dictionary) -> void:
	var player: Node3D = tool.app.player
	var share := float(release.share)
	var element := str(release.element)
	var from: Vector3 = release.from
	var to: Vector3 = from+(release.heading as Vector3)*spec.value("length_m")*share
	fx.end_charge()
	fx.beam(from,to,element)
	var impacts := WorldImpacts.dealing(tool)
	if impacts==null: return
	# The line lies on the ground the figure stands on (blows reach one level).
	var ground := player.global_position.y
	impacts.strike({"at":Vector3(from.x,ground,from.z),"line_to":Vector3(to.x,ground,to.z),"width":spec.value("width_m"),
		"reach":from.distance_to(to),"damage":spec.value("damage")*share,"element":element,"push":spec.push_for(element)*share,
		"effects":spec.riders_for(element),"status_mobs":true,"source":player,"player":false,"name":spec.id,"weight":LINE_WEIGHT,"ground":false})

func _fire_bolt(spec: SpellSpec, release: Dictionary) -> void:
	var bolt := _free_bolt()
	if bolt==null: return
	bolt.fire(tool.app.player,release.from,release.heading,spec,str(release.element))

## A bolt of the pool that is not flying, or null.
func _free_bolt() -> ElementBolt:
	for bolt: ElementBolt in _bolts:
		if is_instance_valid(bolt) and not bolt.visible: return bolt
	return null

## Makes the pool's bolts, hidden and still, under the tool's world (again
## after a world change freed them).
func _fill_pool() -> void:
	_bolts = _bolts.filter(func(bolt: ElementBolt) -> bool: return is_instance_valid(bolt))
	if tool.world==null: return
	while _bolts.size()<BOLT_POOL:
		var fresh := ElementBolt.new()
		fresh.name = "ElementBolt"
		fresh.top_level = true
		tool.world.add_child(fresh)
		fresh.visible = false
		fresh.set_physics_process(false)
		_bolts.append(fresh)

## Asks ahead for the library of the bolt the wheel would cast now, so the
## first cast finds it loaded (RiftTool._process, in the mode Magie). The
## tool owns it under LIBRARY_ROLE; another element's takes its place.
func prepare() -> void:
	if not unlocked() or tool.app==null: return
	var spec := SpellBook.spec(spell())
	if spec==null or spec.kind!="bolt": return
	var element_id := spec.element_for(cast_element())
	if not ElementBolt.available(element_id): return
	# The pool is made here, once, before the first cast: never at a
	# contact frame (spells.md §7.1).
	if _bolts.size()<BOLT_POOL or not is_instance_valid(_bolts[0]): _fill_pool()
	var root := ElementBolt.root_of(element_id)
	if _requested==root: return
	if not _requested.is_empty(): CreatureLibraries.disown(_requested,tool,LIBRARY_ROLE)
	_requested = root
	var roots: Array[String] = [root]
	CreatureFrameLoader.of(tool.app).request(roots,func() -> void: pass,tool,LIBRARY_ROLE)

## Whether a bolt of `element_id` can fly now: its library loaded (and did
## not fail) and a bolt of the pool is free.
func _bolt_ready(element_id: String) -> bool:
	var root := ElementBolt.root_of(element_id)
	var loader := CreatureFrameLoader.of(tool.app)
	if _requested!=root or not loader.loaded(root) or loader.failed(root): return false
	return _bolts.any(func(bolt: ElementBolt) -> bool: return is_instance_valid(bolt) and not bolt.visible)

func _reason(code: String) -> String:
	if code.is_empty(): return ""
	if code==SpellAuthority.REFUSED_LOCKED: return DuskrootLocale.t("TOOL_LOCKED") % MAGIC_PHASE
	return DuskrootLocale.t(str(REASON_KEYS.get(code,"SPELL_COMING")))
