class_name RiftToolMagic
extends RefCounted
## The rift tool's magic mode (spells v1, Documentation/plan/spells.md §7):
## the use button casts the spell chosen on the wheel's layer Zauber with the
## element of the layer Element. The order is fixed (Codex 2026-10-16): the
## body and the spell's needs are checked first, then the authority decides
## and takes the cost (SpellAuthority.begin), then the body casts (PlayerCast)
## and the spell leaves the hand at the clip's contact frame. A held spell
## lasts while the use button is held: the figure turns to the aim, letting go
## releases a charge or ends a held spell.
##
## The flow here is the same for every spell; what a spell does is its kind's
## (a class below Spell, SpellKinds: user 2026-10-17). The ult key casts the
## equipped ult through the same flow (`ult`; ults, Documentation/plan/
## ults.md): in Kampf and Magie, pressed once, forming by itself (its kind's
## casts_in and follows_button). Nothing here decides a cast or keeps a
## cooldown of its own.

## Translation keys of the authority's, the body's and the scene's refusals
## (user 2026-10-21: a clear reason each; the body busy and a held spell
## pending share PlayerCast.NOT_NOW's code).
const REASON_KEYS := {SpellAuthority.REFUSED_LOCKED:"TOOL_LOCKED",SpellAuthority.REFUSED_COMING:"SPELL_COMING",
	SpellAuthority.REFUSED_ELEMENT:"SPELL_ELEMENT_REFUSED",SpellAuthority.REFUSED_COOLDOWN:"SPELL_COOLDOWN",
	SpellAuthority.REFUSED_ENERGY:"TOOL_NO_ENERGY",SpellAuthority.REFUSED_METER:"ULT_METER_EMPTY",PlayerCast.NO_CLIP:"SPELL_NO_ART",
	PlayerCast.NOT_NOW:"SPELL_BUSY",Spell.UNREADY_LOADING:"SPELL_LOADING",Spell.UNREADY_IN_FLIGHT:"SPELL_ALL_FLYING"}
## The sound of a refusal (user 2026-10-21: one per reason, rift energy that
## does not catch; an empty pool keeps the rift tool's own).
const REASON_SOUNDS := {SpellAuthority.REFUSED_ENERGY:&"sfx_rift_energy_empty",SpellAuthority.REFUSED_COOLDOWN:&"sfx_spl_refuse_cooldown",
	PlayerCast.NOT_NOW:&"sfx_spl_refuse_busy",Spell.UNREADY_LOADING:&"sfx_spl_refuse_loading",Spell.UNREADY_IN_FLIGHT:&"sfx_spl_refuse_in_flight"}
## The phase the locked mode names.
const MAGIC_PHASE := "A6"

var tool: RiftTool
## What casting shows beside the body.
var fx := SpellFx.new()
## This caster's bolts (BoltSpell keeps them) and beasts (BeastSpell keeps them).
var bolts: Array[MobProjectile] = []
var beasts: Array[LightningBeast] = []
## The libraries the tool owns for its spells now, one per role
## (CreatureLibraries): role -> library root.
var libraries: Dictionary = {}
## The held cast: {cast: the authority's event, spec, kind[, let_go]}.
var _held: Dictionary = {}
## The tool's mode on the last frame (a held cast ends when it may not be cast there).
var _mode := ""
## A one-shot from its press until contact (or the body taking it away).
var _running: Dictionary = {}
## Where the build crystal floats while a spell with an impact preview is
## aimed (user 2026-10-18: the crystal over where it lands, the ring under
## it), or null; `aim_hidden` from its contact frame until the next aim: the
## crystal goes with the impact (RiftTool places and shows it).
var aim_point: Variant = null
var aim_hidden := false
## Where the next attack goes, picked each frame in Magie (CombatAim; user
## 2026-10-21): a creature under the pointer or the ground there; not ok
## without either (then the build aim's target stands in, `target`).
var aim: Dictionary = {"ok":false}
## Which creatures the hit marker marks (drawn by the creature's look).
var marks := HitMarks.new()
## The aim preview's last impact, kept while its inputs stay the same.
var impacts := SpellImpactCache.new()

## The world's spell queries, with this caster excluded from creature hits.
func queries() -> SpellQueries:
	if tool==null or not is_instance_valid(tool.world) or not tool.world.is_inside_tree(): return null
	var player: Node3D = tool.app.player if tool.app!=null else null
	return SpellQueries.new(tool.world.get_world_3d(),player)

## The spell chosen on the wheel ("" for none).
func spell() -> String:
	return tool.wheel.selected(ModeWheel.SPELLS) if tool!=null else ""

## The ult on the ult key: until A6 opens how ults are won and equipped, the
## first ult of the spell book (user 2026-10-18: the developer switch).
func equipped_ult() -> String:
	for id: String in SpellBook.ids():
		if SpellKinds.of(SpellBook.spec(id)) is UltimateSpell: return id
	return ""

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

## The body's cast (PlayerCast).
func body():
	return tool.app.player.cast

func unlocked() -> bool:
	var spells := authority()
	return spells!=null and spells.unlocked

## The spec this caster casts `id` with now (its focus form and modifiers,
## SpellAuthority.spec_for), the spell's data without a world.
func spec_of(id: String) -> SpellSpec:
	var spells := authority()
	return spells.spec_for(tool.actor(),id) if spells!=null else SpellBook.spec(id)

## Seconds until `id` may be cast again (the wheel's veil).
func cooldown_left(id: String) -> float:
	var spells := authority()
	return spells.cooldown_left(tool.actor(),id) if spells!=null else 0.0

func cooldown_of(id: String) -> float:
	var spec := spec_of(id)
	return spec.cooldown_s if spec!=null else 0.0

## How far `id` has cooled down: 1 when it may be cast, 0 right after a cast.
func ready_share(id: String) -> float:
	var whole := cooldown_of(id)
	return 1.0 if whole<=0.0 else clampf(1.0-cooldown_left(id)/whole,0.0,1.0)

## The point the chosen spell aims at: CombatAim's pick, the build aim's
## target without one (no camera, as in a test).
func target() -> Vector3:
	return aim.point if bool(aim.get("ok",false)) else tool.target_point

## The floor there (a wall's foot in front of its face), for a spell that
## lies on the ground; the build aim's target without a pick.
func ground_target() -> Vector3:
	return aim.get("ground",aim.point) if bool(aim.get("ok",false)) else tool.target_point

## Where `kind` is aimed: the floor for one that lies on it, else the point.
func aim_of(kind: Spell) -> Vector3:
	return ground_target() if kind!=null and kind.aims_at_ground() else target()

## Whether anything is aimed at now (a pick, or the build aim's target).
func aiming() -> bool:
	return bool(aim.get("ok",false)) or (tool.target_column!=null and tool.target_point.is_finite())

## Whether the pool holds the start cost of `id` (the wheel's starved disc).
func can_afford(id: String) -> bool:
	var kind := SpellKinds.of(spec_of(id))
	var spells := authority()
	if kind==null or spells==null: return false
	if spells.free: return true
	var vitals: PlayerVitalsState = tool.app.session.world.player_vitals(tool.actor())
	return vitals!=null and vitals.rift_energy>=kind.start_cost(vitals.rift_energy_max)

## Why entry `id` of the layer Zauber cannot be cast ("" = it can), as a text.
func blocked(id: String) -> String:
	var kind := SpellKinds.of(SpellBook.spec(id))
	if kind==null: return DuskrootLocale.t("SPELL_COMING")
	return kind.blocked(self,cast_element())

## The use button: one cast of the chosen spell toward the aimed point.
func press() -> void:
	_cast(spell())

## The ult key: one cast of the equipped ult toward the aimed point, in the
## modes it may be cast in.
func ult() -> void:
	var id := equipped_ult()
	var kind := SpellKinds.of(spec_of(id))
	if kind==null or tool==null: return
	if not kind.casts_in(tool.current_mode()): return
	_cast(id)

## One cast of `id` toward the aimed point: the body and the spell's needs
## first, then the authority decides and takes the cost, then the body casts.
func _cast(id: String) -> void:
	var app: Node = tool.app
	aim = _pick()
	var spells := authority()
	var spec := spec_of(id)
	var kind := SpellKinds.of(spec)
	if kind==null or spells==null: return
	var toward: Vector3 = target()-app.player.global_position
	toward.y = 0.0
	if toward.length_squared()<0.01: toward = Vector3(1,0,0)
	var why := blocked(spec.id)
	var code := ""
	if why.is_empty(): code = body().ready_for(spec,toward)
	# What it needs in the scene still loads, or is all in use.
	if why.is_empty() and code.is_empty(): code = kind.unready(self,cast_element())
	if why.is_empty(): why = _reason(code)
	if not why.is_empty():
		_refuse(why,code)
		return
	var decided := spells.begin(tool.actor(),spec.id,cast_element(),app.player.global_position,aim_of(kind))
	if not decided.ok:
		_refuse(_reason(str(decided.reason)),str(decided.reason))
		return
	# The cast keeps what the authority resolved for it to its end.
	kind = spells.kind_of(decided.cast)
	spec = kind.spec
	# The body was checked in this same tick; a spell never leaves without
	# its cast (no instant fallback, spells.md §7.1).
	if kind.held():
		if body().begin(spec,toward): _held = {"cast":decided.cast,"spec":spec,"kind":kind}
		else: spells.cancel(tool.actor(),int(decided.cast.id))
	else:
		if body().begin(spec,toward,_release.bind(kind,decided.cast)):
			_running = {"cast":decided.cast,"spec":spec,"kind":kind}
		else:
			spells.cancel(tool.actor(),int(decided.cast.id))
			push_warning("RiftToolMagic: the body refused a cast it had accepted (%s)" % spec.id)

## The use button is let go: a held spell ends here (its kind says), a charge
## stops growing and is released at its release clip's contact frame. A
## spell that does not follow the button (an ult) is let go by itself only
## (`by_itself`, its kind once it has formed).
func let_go(by_itself: bool = false) -> void:
	if _held.is_empty() or bool(_held.get("let_go",false)): return
	var cast: Dictionary = _held.cast
	var kind: Spell = _held.kind
	if not by_itself and not kind.follows_button(): return
	var spells := authority()
	if kind.let_go(self,cast):
		_held = {}
		if spells!=null: spells.lower(tool.actor(),int(cast.id))
		return
	# The hold stays tracked until the release resolves (or is cut short: `drop`).
	_held["let_go"] = true
	if spells!=null: spells.freeze(tool.actor(),int(cast.id))
	body().let_go(_release.bind(kind,cast))

## One frame of the tool (RiftTool._process) in the tool's `mode`: the
## chosen spell prepared in Magie and the equipped ult where it may be cast,
## and a held spell kept: the figure turns to the aim and the spell shows
## itself; a body taken (a stagger, a death), a mode it may not be cast in or
## a cast the authority ended (a shield broken by its hit, a breath out, an
## ult never released) ends the hold.
func tick(delta: float, mode: String) -> void:
	if fx.world==null and tool!=null: fx.world = tool.world
	fx.tick(delta)
	_mode = mode
	var in_magic := mode==ModeWheel.MAGIC
	prepare()
	_aim_frame(in_magic)
	_tick_cast(delta,mode)
	_preview_frame(in_magic)

## This frame's pick (CombatAim), in Magie only; the creature picked is the
## hit marker's hover, kept a little longer than a new one is picked (user
## 2026-10-24). The tool's frame runs before its build aim follows the
## pointer, so a press and a release pick again (`_pick`) instead of trusting it.
func _aim_frame(in_magic: bool) -> void:
	aim = _pick() if in_magic else {"ok":false}
	marks.hover = aim.get("body") as Node3D if bool(aim.get("ok",false)) else null
	var impacts := WorldImpacts.of(tool) if tool!=null and tool.is_inside_tree() else null
	if impacts!=null and not impacts.landed.is_connected(_on_landed): impacts.landed.connect(_on_landed)

## The pick through where the pointer aims now (CombatAim): {"ok": false}
## without a camera, a world, a figure or a point on screen.
func _pick() -> Dictionary:
	var app: Node = tool.app if tool!=null else null
	var camera := app.get("camera") as Camera3D if app!=null else null
	if camera==null or tool.world==null or not is_instance_valid(app.player): return {"ok":false}
	var screen: Variant = _screen(camera)
	# The creature picked before keeps a little longer, while it still exists.
	var kept: Node3D = marks.hover if is_instance_valid(marks.hover) else null
	return CombatAim.pick(camera,screen,app.player,tool.aimer.ray,kept) if screen is Vector2 else {"ok":false}

## Where the aim lies on screen: the mouse itself or the pad's reticle where
## the stick lays it now (RiftToolAim.pointer_screen: also where the build aim
## finds no target, a tunnel's floor), else the build aim's target (a parked
## pointer's captures); null without any.
func _screen(camera: Camera3D) -> Variant:
	var pointed: Variant = tool.aimer.pointer_screen()
	if pointed is Vector2: return pointed
	return camera.unproject_position(tool.target_point) if tool.target_column!=null and tool.target_point.is_finite() else null

## The caster's own blows mark the creatures they hit a moment (HitMarks).
func _on_landed(blow: Dictionary, report: Dictionary) -> void:
	if tool!=null and tool.app!=null and blow.get("source")==tool.app.player: marks.landed(blow,report,Time.get_ticks_msec())

## Tracks both archetypes until contact in the tool's `mode`; letting go only
## stops charge growth (a spell that follows the button).
func _tick_cast(delta: float, mode: String) -> void:
	if not _running.is_empty():
		var running_kind: Spell = _running.kind
		if not running_kind.casts_in(mode) or authority()==null or not body().active:
			drop()
			return
		if running_kind.tracks_release_aim(): body().aim(target()-tool.app.player.global_position)
		running_kind.run_frame(self,_running.cast)
	if _held.is_empty(): return
	var spells := authority()
	var cast: Dictionary = _held.cast
	var kind: Spell = _held.kind
	if spells==null or not kind.casts_in(mode) or not body().active:
		drop()
		return
	if kind.tracks_release_aim() or not bool(_held.get("let_go",false)):
		body().aim(target()-tool.app.player.global_position)
	if bool(_held.get("let_go",false)): return
	# A release lost while the tool could not hear it (a pause, a panel) is a
	# let-go (only for a spell that follows the button).
	if kind.follows_button() and not Input.is_action_pressed("tool_use"):
		let_go()
		return
	if not spells.holding(tool.actor(),int(cast.id)):
		_held = {}
		kind.ended(self,cast,Spell.End.BROKEN)
		return
	kind.hold_frame(self,cast,delta)

## The chosen spell's actual landing point, also during its lead-in, its ring
## filling while the spell cools down; a spell without an impact preview shows
## that ring at its aim only while it cools down (user 2026-10-21: the
## cooldown at the cursor). A body still active after contact is recovering:
## no next impact is shown yet.
func _preview_frame(in_magic: bool) -> void:
	aim_point = null
	aim_hidden = false
	if not in_magic or tool==null or tool.app==null or not is_instance_valid(tool.app.player) or not aiming():
		fx.hide_aim_preview()
		return
	var running: Dictionary = _held if not _held.is_empty() else _running
	var kind: Spell = running.kind if not running.is_empty() else SpellKinds.of(spec_of(spell()))
	if kind==null or (not running.is_empty() and str(running.cast.spell)!=spell()):
		fx.hide_aim_preview()
		return
	if body().active and running.is_empty():
		# After its contact frame: the crystal and the ring went with the impact.
		aim_hidden = kind.has_impact_preview()
		fx.hide_aim_preview()
		return
	var ready := ready_share(spell())
	if not kind.has_impact_preview():
		if ready<1.0: fx.aim_preview(ground_target(),kind.spec.element_for(cast_element()),ready)
		else: fx.hide_aim_preview()
		return
	var heading: Vector3 = target()-tool.app.player.global_position
	heading.y = 0.0
	if heading.is_zero_approx():
		fx.hide_aim_preview()
		return
	# The body's aim has just followed the cursor; keep its fallback too
	# when the cursor is too close to turn it (the release uses this heading).
	heading = body().heading if not running.is_empty() else heading.normalized()
	var from: Vector3 = body().hand_point() if not running.is_empty() else tool.app.player.global_position+Vector3.UP*PlayerCast.HAND_M
	var spells := authority()
	var share: float = spells.charge_share(tool.actor()) if not _held.is_empty() and spells!=null else kind.charge_share(0.0)
	var element: String = str(running.cast.element) if not running.is_empty() else kind.spec.element_for(cast_element())
	var preview := impacts.impact(kind,queries(),from,aim_of(kind),heading,share,element,Time.get_ticks_msec()/1000.0)
	var point: Variant = preview.point
	if point is Vector3:
		fx.aim_preview(point,element,ready,preview.path,preview.get("normal",Vector3.UP))
		aim_point = point
	else: fx.hide_aim_preview()

## A held spell ends without its effect (the tool rests, the mode changed, the
## body was taken): its kind says how (a charge cancelled, a held spell lowered).
func drop() -> void:
	if not _running.is_empty():
		var running: Dictionary = _running
		_running = {}
		var running_spells := authority()
		var running_kind: Spell = running.kind
		if running_spells!=null: running_kind.drop_cast(running_spells,tool.actor(),int(running.cast.id))
		if tool.app!=null and is_instance_valid(tool.app.player):
			if body().active: body().finish()
			running_kind.ended(self,running.cast,Spell.End.DROPPED)
	if _held.is_empty():
		fx.clear()
		return
	var cast: Dictionary = _held.cast
	var kind: Spell = _held.kind
	_held = {}
	var spells := authority()
	if spells!=null: kind.drop_cast(spells,tool.actor(),int(cast.id))
	# With the figure gone (the world closing) only what was shown goes.
	if tool.app!=null and is_instance_valid(tool.app.player):
		if body().active: body().finish()
		kind.ended(self,cast,Spell.End.DROPPED)
	fx.clear()

## The tool owns the library `root` in `role` from now on (asked for ahead,
## loaded on threads); the one it owned in that role before is let go.
func own_library(role: String, root: String) -> void:
	var held := str(libraries.get(role,""))
	if held==root or tool==null or tool.app==null: return
	if not held.is_empty(): CreatureLibraries.disown(held,tool,role)
	libraries[role] = root
	var roots: Array[String] = [root]
	CreatureFrameLoader.of(tool.app).request(roots,func() -> void: pass,tool,role)

## Whether the library `root` is owned in `role` and loaded.
func library_ready(role: String, root: String) -> bool:
	if tool==null or tool.app==null or str(libraries.get(role,""))!=root: return false
	var loader := CreatureFrameLoader.of(tool.app)
	return loader.loaded(root) and not loader.failed(root)

## The world's spell effect clips (SpellSprites), or null without a world.
func sprites() -> SpellSprites:
	if tool==null or tool.app==null or tool.world==null: return null
	return SpellSprites.of(tool.world,CreatureFrameLoader.of(tool.app))

## Asks ahead for what the chosen spell (in Magie) and the equipped ult
## (where it may be cast) will need (RiftTool._process).
func prepare() -> void:
	if not unlocked() or tool.app==null: return
	var kind := SpellKinds.of(spec_of(spell()))
	if kind!=null and kind.casts_in(_mode): kind.prepare(self,cast_element())
	var ult_kind := SpellKinds.of(spec_of(equipped_ult()))
	if ult_kind!=null and ult_kind.casts_in(_mode): ult_kind.prepare(self,cast_element())

## The spell leaves the hand (PlayerCast's contact frame): the authority
## settles where and toward where, and the kind follows that release.
func _release(_hand: String, kind: Spell, cast: Dictionary) -> void:
	var spells := authority()
	aim = _pick()
	if not _held.is_empty() and int(_held.cast.id)==int(cast.id): _held = {}
	if not _running.is_empty() and int(_running.cast.id)==int(cast.id): _running = {}
	if kind.tracks_release_aim(): body().aim(target()-tool.app.player.global_position)
	fx.hide_aim_preview()
	aim_point = null
	aim_hidden = kind.has_impact_preview()
	var left := spells.release(tool.actor(),int(cast.id),body().hand_point(),body().heading,aim_of(kind)) if spells!=null else {"ok":false}
	if not left.ok:
		# A refused release leaves its cast with the authority (it may be
		# released right); this one is over, so its kind drops it there: a
		# charge would stay busy for good (the ults session, 2026-10-18).
		if spells!=null: kind.drop_cast(spells,tool.actor(),int(cast.id))
		kind.ended(self,cast,Spell.End.DROPPED)
		return
	kind.release(self,cast,left.release)

## Says why a cast was refused (`why`) and sounds its reason `code`.
func _refuse(why: String, code: String) -> void:
	tool.say(why)
	var sound: StringName = REASON_SOUNDS.get(code,&"")
	var audio: Variant = tool.app.get("audio") if tool.app!=null else null
	if not sound.is_empty() and audio!=null: audio.play(sound)

func _reason(code: String) -> String:
	if code.is_empty(): return ""
	if code==SpellAuthority.REFUSED_LOCKED: return DuskrootLocale.t("TOOL_LOCKED") % MAGIC_PHASE
	return DuskrootLocale.t(str(REASON_KEYS.get(code,"SPELL_COMING")))
