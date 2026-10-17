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
## How hard the world answers a discharge's line, a slam and a breath (Footfalls weight).
const LINE_WEIGHT := 0.6
const SLAM_WEIGHT := 1.6
const BREATH_WEIGHT := 0.2
## Particles of a slam and of a breath (PixelParticles presets, scale, strength).
const SLAM_PARTICLES := "chunks"
const SLAM_SCALE := 3.0
const BREATH_PARTICLES := "sparks"
const BREATH_SCALE := 1.5
## The width of Bruchwelle's ring furrow, around its radius (m).
const RING_BAND_M := TerrainEdits.COLUMN_METRES
## A rim column dissolves only where its ground lies this close to the
## target's level (m): never the ground over a tunnel or a cave it struck in.
const RING_LEVEL_SLACK_M := 1.0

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
	# A shield or a breath simply ends when let go (no release of its own);
	# a breath's pulses still due land first.
	if spec.kind in SpellSpec.HELD_KINDS:
		_held = {}
		if spec.kind=="cone" and spells!=null:
			for pulse in range(spells.take_pulses(tool.actor(),int(cast.id))): _breathe(spec,str(cast.element),body.heading)
		if spells!=null: spells.lower(tool.actor(),int(cast.id))
		body.finish()
		fx.end_shield(false)
		fx.end_charge()
		fx.end_breath()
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
	if spec.kind=="cone":
		for pulse in range(spells.take_pulses(tool.actor(),int(cast.id))): _breathe(spec,str(cast.element),body.heading)
	if not spells.holding(tool.actor(),int(cast.id)):
		_held = {}
		fx.end_charge()
		if spec.kind=="shield":
			body.let_go(Callable())
			fx.end_shield(true)
		elif spec.kind=="cone":
			# Out of breath: the last pulses due still land.
			for pulse in range(spells.take_pulses(tool.actor(),int(cast.id))): _breathe(spec,str(cast.element),body.heading)
			body.finish()
			fx.end_breath()
		return
	match spec.kind:
		"line": fx.charge(body.hand_point(),spec.charge_share(spells.held(tool.actor())),str(cast.element))
		"shield": fx.shield(app.player.global_position,str(cast.element),body.heading)
		"cone": fx.breath(body.hand_point(),body.heading,spec.value("reach_m"),spec.value("arc_deg"),app.player.global_position.y)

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
		# A shield or a breath ends with its cooldown; a charge not yet
		# released is cancelled (nothing paid, nothing cools).
		if spec.kind in SpellSpec.HELD_KINDS: spells.lower(tool.actor(),int(cast.id))
		else: spells.cancel(tool.actor(),int(cast.id))
	if tool.app!=null and tool.app.player!=null and tool.app.player.cast.active: tool.app.player.cast.finish()
	fx.end_charge()
	fx.end_shield(false)
	fx.end_breath()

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
		"slam_area": _earth_thrust(spec,left.release)
		"ring": _break_wave(spec,left.release,cast)

## The charged line: every creature within its width over its length (both
## by the share it was charged), and its beam.
func _discharge(spec: SpellSpec, release: Dictionary) -> void:
	var player: Node3D = tool.app.player
	var share := float(release.share)
	var element := str(release.element)
	var from: Vector3 = release.from
	var to: Vector3 = from+(release.heading as Vector3)*spec.value("length_m")*share
	fx.end_charge()
	fx.lightning(from,to,element)
	var impacts := WorldImpacts.dealing(tool)
	if impacts==null: return
	# The line lies on the ground the figure stands on (blows reach one level).
	var ground := player.global_position.y
	impacts.strike({"at":Vector3(from.x,ground,from.z),"line_to":Vector3(to.x,ground,to.z),"width":spec.value("width_m"),
		"reach":from.distance_to(to),"damage":spec.value("damage")*share,"element":element,"push":spec.push_for(element)*share,
		"effects":spec.riders_for(element),"status_mobs":true,"source":player,"player":false,"name":spec.id,"weight":LINE_WEIGHT,"ground":false})

## Erdstoß: the ground ahead rises and falls back: every creature in its
## reach is struck, knocked and staggers; the ground dents there.
func _earth_thrust(spec: SpellSpec, release: Dictionary) -> void:
	var player: Node3D = tool.app.player
	var element := str(release.element)
	var ahead: Vector3 = player.global_position+(release.heading as Vector3)*spec.value("ahead_m")
	var centre := Vector3(ahead.x,player.global_position.y,ahead.z)
	var blow := {"at":centre,"reach":spec.value("reach_m"),"damage":spec.value("damage"),"element":element,"push":spec.push_for(element),
		"effects":spec.riders_for(element),"status_mobs":true,"source":player,"player":false,"name":spec.id,"weight":SLAM_WEIGHT,"ground":true}
	var steps := roundi(spec.value("dent_m")/TerrainEdits.STEP_METRES)
	if steps>0: blow["dent"] = {"radius":minf(spec.value("reach_m"),WorldImpacts.DENT_MAX_RADIUS),"steps":steps}
	var impacts := WorldImpacts.dealing(tool)
	if impacts!=null: impacts.strike(blow)
	_burst(centre,element,SLAM_PARTICLES,SLAM_SCALE)

## Bruchwelle: every creature inside its circle round the target is struck
## and staggers; the ground of its rim dissolves one step, at the spell's
## cost, its matter credited (user 2026-10-17: the circle strikes, the rim
## dissolves).
func _break_wave(spec: SpellSpec, release: Dictionary, cast: Dictionary) -> void:
	var player: Node3D = tool.app.player
	var element := str(release.element)
	var target: Vector3 = release.target
	var radius := spec.value("radius_m")
	var spells := authority()
	# A target pulled in to the wave's range lies on the ground there, not at
	# the height of the far spot aimed at.
	var aimed: Vector3 = cast.target
	if tool.world!=null and tool.world.authority!=null and Vector2(aimed.x-target.x,aimed.z-target.z).length()>TerrainEdits.COLUMN_METRES:
		var column := Vector2i(floori(target.x/TerrainEdits.COLUMN_METRES),floori(target.z/TerrainEdits.COLUMN_METRES))
		target.y = float(tool.world.authority.height(column))*TerrainEdits.STEP_METRES
	var impacts := WorldImpacts.dealing(tool)
	if impacts!=null:
		impacts.strike({"at":target,"reach":radius,"damage":spec.value("damage"),"element":element,"effects":spec.riders_for(element),
			"status_mobs":true,"source":player,"player":false,"name":spec.id,"weight":SLAM_WEIGHT,"ground":true})
	_burst(target,element,SLAM_PARTICLES,SLAM_SCALE)
	if tool.world==null or tool.world.authority==null or spells==null:
		if spells!=null: spells.retire_dissolve(tool.actor())
		return
	# Only what the tool may edit from where the figure stands (its reach),
	# and only ground at the target's level (never a roof over a tunnel).
	var feet := Vector2(player.global_position.x,player.global_position.z)
	var level := target.y
	var targets := ring_targets(target,radius,RING_BAND_M,tool.world.authority.height).filter(func(column: Array) -> bool:
		var place := (Vector2(float(column[0]),float(column[1]))+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
		return feet.distance_to(place)<=TerrainEditAuthority.REACH_METRES and absf((float(column[2])+1.0)*TerrainEdits.STEP_METRES-level)<=RING_LEVEL_SLACK_M)
	var intent_id := tool.intent_id("spell")
	if targets.is_empty() or not spells.grant_dissolve(tool.actor(),int(cast.id),intent_id):
		spells.retire_dissolve(tool.actor())
		return
	var centre := [floori(target.x/TerrainEdits.COLUMN_METRES),floori(target.z/TerrainEdits.COLUMN_METRES)]
	var result: Dictionary = tool.world.submit_edit({"intent_id":intent_id,"actor":tool.actor(),"op":"set","center":centre,
		"size":1,"style":tool.style,"base_revision":tool.world.authority.revision(),"targets":targets.slice(0,RiftTool.MAX_CELLS),"fit":"cut"})
	# Accepted or not, the grant is spent with this one intent.
	spells.retire_dissolve(tool.actor())
	if result.ok: tool.ledger.effects(result,"cut")

## The columns of a ring of `radius` (m) round `centre`, `band` wide, each one
## step below its height now (`height`: column -> steps): Bruchwelle's furrow.
static func ring_targets(centre: Vector3, radius: float, band: float, height: Callable) -> Array:
	var targets := []
	var size := TerrainEdits.COLUMN_METRES
	var reach := ceili((radius+band)/size)
	var middle := Vector2i(floori(centre.x/size),floori(centre.z/size))
	for dz in range(-reach,reach+1):
		for dx in range(-reach,reach+1):
			var column := middle+Vector2i(dx,dz)
			var away := Vector2((column.x+0.5)*size-centre.x,(column.y+0.5)*size-centre.z).length()
			if absf(away-radius)<=band*0.5: targets.append([column.x,column.y,int(height.call(column))-1])
	return targets

## One pulse of Glutatem: everything in the cone in front of the figure.
func _breathe(spec: SpellSpec, element: String, heading: Vector3) -> void:
	var player: Node3D = tool.app.player
	var impacts := WorldImpacts.dealing(tool)
	if impacts!=null:
		impacts.strike({"at":player.global_position,"reach":spec.value("reach_m"),"forward":heading,"arc_cos":cos(deg_to_rad(spec.value("arc_deg")*0.5)),
			"damage":spec.value("damage"),"element":element,"effects":spec.riders_for(element),"status_mobs":true,"source":player,"player":false,
			"name":spec.id,"weight":BREATH_WEIGHT,"ground":false})
	# The fire itself is the shader's (SpellFx.breath); a few sparks fly off its tip.
	_burst(player.global_position+heading*spec.value("reach_m")+Vector3.UP*PlayerCast.HAND_M,element,BREATH_PARTICLES,BREATH_SCALE)

## A burst of `preset` particles in `element`'s colours at `at`.
func _burst(at: Vector3, element: String, preset: String, scale: float) -> void:
	var footfalls := Footfalls.of(tool)
	if footfalls==null or footfalls.particles==null: return
	var look := RiftFx.style(element)
	footfalls.particles.emit(preset,at,[look.core,look.mid,look.edge],scale)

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
