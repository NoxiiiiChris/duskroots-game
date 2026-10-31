class_name WorldImpacts
extends Node
## What a blow does to whoever stands in it and to the ground it lands on:
## one rule for every ability (user 2026-10-01), the player's slash, a mob's
## bite, ram or stomp, an Ancient's slam. A blow is plain data:
##   at       where it lands (world; the ground point for one that strikes it)
##   reach    its radius (m), measured to a body's edge; inner: bodies that
##            lie wholly closer than this are spared (a ring, a far volley)
##   forward  with arc_cos: only bodies inside the arc around it count (a
##            blow without them is a full circle); near: closer than this a
##            body is hit in any direction
##   line_to  with width: a line from `at` to this point instead of a circle
##            (a charged spell that pierces): every body whose edge comes
##            within width/2 of it, standing on the line's level there (it
##            slopes from `at`'s ground to `line_to`'s); falloff: the bodies
##            hit, nearest first, each take (1 - falloff) of the damage of the
##            one before (piercing that weakens, user 2026-10-18)
##   damage   with element (resistances), effects (status effects on a
##            player: [{id, duration, magnitude[, dir]}]) and push (knockback
##            away from `at`, m/s: a creature is thrown by its own rule,
##            ActorContact.launch; a player is thrown from THROW_MIN_PUSH up
##            and only nudged a step by a lighter blow, user 2026-10-02)
##   source   the body that deals it (never hit) and its name (the effects'
##            source); sure: bodies hit whatever the area says (the
##            attacker's own, finer test); spare: bodies it passes over (one
##            volley's earlier blows hit them already); only: the creatures
##            it may hit at all (a projectile's one body)
##   player   false spares the players, mobs: false spares the creatures;
##            a creature stays out of a source's blows by its own rule
##            (spared_by(source): a tamed companion and its player)
##   status_mobs  true: its effects land on the creatures it hits too, each
##            by its own rule (ActorContact.take_effects; spells and what a
##            spell sends back, spells.md §7.1); without it they reach only
##            a player
##   weight   how hard the world answers (Footfalls weights); ground: true
##            when it strikes the ground (cover, dust or splash, tremor);
##            shake: props within this radius rock (m); glow: false keeps
##            the world's flash dark (WorldGlows; an ult's many blows)
##   ult      an ult's own blow: it fills no ult meter (SpellAuthority.credit)
##   dent     {radius (m), steps (0.25 m each)}: a heavy blow's bowl in the
##            terrain, permanent like a rift edit
## Host side: strike() decides who is hit and applies damage, status effects
## and knockback through the world authority and the bodies' own rule
## (take_hit), and submits a dent to the terrain authority as the
## world actor (never on a plot, under a prop or a structure). What is seen
## and heard follows `landed` (Footfalls).

## A blow was resolved: its data and {hit: bodies, player: bool}.
signal landed(blow: Dictionary, report: Dictionary)

const GROUP := "world_impacts"
## Bodies a blow hits that are no world actors (ActorContact.GROUP): they keep
## clear of bodies by their own rule, never hold a creature's blow (BlowHold)
## and never draw one (fish, F6); an aim and a flight find them (targets).
## Each takes the hit by its own rule
## (take_hit), keeps its health in `entity` and its radius in
## ActorContact.RADIUS_META.
const QUARRY_GROUP := "blow_quarry"
## Keepers of quarry without a node (FishBodies, `quarry_into`): a scan weighs
## such a body by the same names as a node (global_position, its radius meta,
## is_visible_in_tree, false once it is gone) and what it found turns into a
## node only then (`found`): the body's anchor, which takes the hit, stands in
## the reports and holds its bar (fish-manager.md package 4).
const QUARRY_KEEPER_GROUP := "blow_quarry_keepers"
const Player := preload("res://scripts/gameplay/player.gd")
## A push of this speed or more (m/s) throws a player back (StatusEffects
## "knockback": the knockback clip, over ActorContact.PUSH_SECONDS like a
## creature); a lighter blow only nudges (StatusEffects "nudge": a small
## step over NUDGE_SECONDS, the hurt gesture stays).
const THROW_MIN_PUSH := 5.0
const NUDGE_SECONDS := 0.15
## The spell whose parry throws an attacker back (its parry_push).
const PARRY_SPELL := "rift_shield"
## A dent's bowl never spans more than this (m): the square round it stays
## inside one intent's area (TerrainEditAuthority.MAX_AREA columns; 7.5 m),
## which also lies within an intent's reach from its centre.
const DENT_MAX_RADIUS := floorf((sqrt(float(TerrainEditAuthority.MAX_AREA))-1.0)*0.5)*TerrainEdits.COLUMN_METRES

var world: WorldRoot
## The player blows meet (null: none, a capture that keeps the player out).
var player: CharacterBody3D
var authority: DuskrootWorld
var _dents := 0
static var _missed := false

func configure(world_root: WorldRoot, local_player: CharacterBody3D, world_authority: DuskrootWorld) -> void:
	name = "WorldImpacts"
	world = world_root
	player = local_player
	authority = world_authority
	add_to_group(GROUP)

## The impacts of the scene tree `node` lives in, or null (tests, tools).
static func of(node: Node) -> WorldImpacts:
	if node==null or not node.is_inside_tree(): return null
	return node.get_tree().get_first_node_in_group(GROUP) as WorldImpacts

## The impacts a blow of `node` is dealt through; where there are none (a
## stage or tool without them) the blow does nothing, said once.
static func dealing(node: Node) -> WorldImpacts:
	var impacts := of(node)
	if impacts==null and not _missed:
		_missed = true
		push_warning("WorldImpacts: none in this scene, blows do nothing")
	return impacts

## The area of a blow dealt by `source` from where it stands: `reach` (m),
## round `forward` inside the arc (cosine; -1 a full circle), in any
## direction closer than `near`.
static func area(source: Node3D, reach: float, forward: Vector3 = Vector3.ZERO, arc_cos: float = -1.0, near: float = 0.0) -> Dictionary:
	return {"at":source.global_position,"reach":reach,"forward":forward,"arc_cos":arc_cos,"near":near,"source":source}

## Whether a body at `offset` from a blow (ground plane) is hit: its edge
## within `reach`, inside the arc around `forward` (cosine) or closer than
## `near` (any direction).
static func _in_arc(offset: Vector3, body_radius: float, reach: float, forward: Vector3, arc_cos: float, near: float) -> bool:
	var flat := Vector3(offset.x,0.0,offset.z)
	var distance := flat.length()
	return distance<=reach+body_radius and (distance<near or arc_cos<=-1.0 or flat.normalized().dot(forward)>=arc_cos)

## Resolves a blow (see the class notes) and reports what it did: whom it
## hit, whether it reached the player, the health it took from creatures
## (`dealt`, no more than each had) for the ult meter of its source
## (SpellAuthority.credit).
func strike(blow: Dictionary) -> Dictionary:
	var report := {"hit":[],"player":false,"dealt":0.0}
	if bool(blow.get("player",true)) and is_instance_valid(player) and reaches(blow,player,Player.BODY_RADIUS): _hit_player(blow,report)
	if bool(blow.get("mobs",true)):
		var bodies := bystanders(blow)
		bodies.append_array(_in_blow(blow,_quarry(get_tree())))
		var falloff := clampf(float(blow.get("falloff",0.0)),0.0,1.0)
		# Piercing with a falloff: the nearest first, each one after it weaker.
		if falloff>0.0: bodies.sort_custom(func(a: Node3D, b: Node3D) -> bool: return _along(blow,a.global_position)<_along(blow,b.global_position))
		for index in range(bodies.size()): _hit_body(blow,bodies[index],report,pow(1.0-falloff,index))
	if blow.has("dent"): _dent(blow.at,blow.dent)
	if authority!=null and float(report.dealt)>0.0: authority.spells.credit(blow,report)
	landed.emit(blow,report)
	return report

## The creatures a blow would hit now (a mob holds its attack while another
## stands in it: BlowHold). The dead are not among them (ActorContact.leave),
## nor the quarry (QUARRY_GROUP: strike hits it too).
func bystanders(blow: Dictionary) -> Array[Node3D]:
	return _in_blow(blow,get_tree().get_nodes_in_group(ActorContact.GROUP))

## Every body an aim or a flight may meet (CombatAim, MobProjectile): the
## world actors and the quarry (user 2026-10-27: fish like other animals):
## nodes and quarry without one; what a scan settles on is `found`.
static func targets(tree: SceneTree) -> Array:
	var result: Array = []
	result.append_array(tree.get_nodes_in_group(ActorContact.GROUP))
	result.append_array(_quarry(tree))
	return result

## The quarry of `tree`: its nodes (QUARRY_GROUP) and what its keepers hold
## (a body without a node yet, or the anchor it has).
static func _quarry(tree: SceneTree) -> Array:
	var result: Array = []
	result.append_array(tree.get_nodes_in_group(QUARRY_GROUP))
	for keeper: Node in tree.get_nodes_in_group(QUARRY_KEEPER_GROUP): keeper.quarry_into(result)
	return result

## The node that stands for what a scan found (`targets`): a node itself, a
## body without one its anchor, made now.
static func found(body: Object) -> Node3D:
	return body if body is Node3D else body.anchor()

## Those of `candidates` (nodes, or quarry without a node) a blow would hit now.
func _in_blow(blow: Dictionary, candidates: Array) -> Array[Node3D]:
	var result: Array[Node3D] = []
	for body: Object in candidates:
		# A hidden body is not there (a stage keeps its fauna switched off).
		if body==null or body.is_queued_for_deletion() or not body.is_visible_in_tree(): continue
		# A flier aloft is out of reach of what happens on the ground, unless
		# the blow was aimed at it (a bolt that met it in the air).
		if body.has_method("grounded") and not body.grounded() and not body in blow.get("sure",[]): continue
		if body.has_method("spared_by") and body.spared_by(blow.get("source")): continue
		if blow.has("only") and not body in blow.only: continue
		if reaches(blow,body,float(body.get_meta(ActorContact.RADIUS_META,0.0))): result.append(found(body))
	return result

## Whether `blow` reaches `body` (its edge `radius` m round it): the area
## every hit uses, also for the pieces a blow breaks (ChamberProps).
func reaches(blow: Dictionary, body: Object, radius: float) -> bool:
	if body==blow.get("source") or body in blow.get("spare",[]): return false
	if body in blow.get("sure",[]): return true
	var offset: Vector3 = body.global_position-blow.at
	# A line keeps to its own slope (it may reach a level below or above).
	if blow.has("line_to"): return _near_line(blow,body.global_position,radius)
	# On the same level only (a floor above, a ledge below stay out of it).
	if absf(offset.y)>MobFooting.CLIMB: return false
	if Vector2(offset.x,offset.z).length()+radius<float(blow.get("inner",0.0)): return false
	return _in_arc(offset,radius,float(blow.reach),_forward(blow),float(blow.get("arc_cos",-1.0)),float(blow.get("near",0.0)))

## Whether a body standing at `at` with `radius` lies within the half width of
## the blow's line (ground plane) and on the line's level there: the line runs
## from the ground at `at` to the ground at `line_to`, sloping between them
## (user 2026-10-18: aimed down from a ledge it reaches the level below).
static func _near_line(blow: Dictionary, at: Vector3, radius: float) -> bool:
	var to: Vector3 = blow.line_to
	var from: Vector3 = blow.at
	var way := Vector2(to.x-from.x,to.z-from.z)
	var offset := Vector2(at.x-from.x,at.z-from.z)
	var share := clampf(offset.dot(way)/way.length_squared(),0.0,1.0) if way.length_squared()>0.0 else 0.0
	if absf(at.y-lerpf(from.y,to.y,share))>MobFooting.CLIMB: return false
	return (offset-way*share).length()<=float(blow.get("width",0.0))*0.5+radius

## How far along a blow a body at `at` stands (m, ground plane): along its
## line, else from where it landed.
static func _along(blow: Dictionary, at: Vector3) -> float:
	var from: Vector3 = blow.at
	var offset := Vector2(at.x-from.x,at.z-from.z)
	if not blow.has("line_to"): return offset.length()
	var to: Vector3 = blow.line_to
	var way := Vector2(to.x-from.x,to.z-from.z)
	return offset.dot(way.normalized()) if way.length_squared()>0.0 else offset.length()

func _forward(blow: Dictionary) -> Vector3:
	var forward: Vector3 = blow.get("forward",Vector3.ZERO)
	return Vector3(forward.x,0.0,forward.z).normalized()

## The ground direction a blow pushes a body standing at `to`: away from
## where it landed, along its forward for a body right on that spot.
func _away(blow: Dictionary, to: Vector3) -> Vector3:
	var away: Vector3 = to-blow.at
	away.y = 0.0
	if away.length_squared()>0.0001: return away.normalized()
	var forward := _forward(blow)
	return forward if forward.length_squared()>0.0 else Vector3.BACK

func _hit_player(blow: Dictionary, report: Dictionary) -> void:
	report.player = true
	if authority==null: return
	# A raised Rissschild decides once, before any consequence (spells.md
	# §7.1): it catches the hit, or throws back inside its parry window; the
	# creatures, the dent and `landed` go on as for any blow.
	var guard := authority.spells.guard(player.actor_id)
	if guard!=SpellAuthority.GUARD_NONE:
		report["shield"] = guard
		if guard==SpellAuthority.GUARD_PARRY: _throw_back(blow)
		return
	var damage := float(blow.get("damage",0.0))
	if damage>0.0 and authority.damage_player(player.actor_id,damage,str(blow.get("element",""))) and player.has_method("show_hurt"): player.show_hurt(blow.at)
	var source := str(blow.get("name",""))
	var shoved := false
	for effect: Dictionary in blow.get("effects",[]):
		var dir: Array = effect.get("dir",[0.0,0.0])
		authority.apply_effect(player.actor_id,str(effect.id),float(effect.duration),float(effect.magnitude),source,Vector2(float(dir[0]),float(dir[1])),true)
		shoved = shoved or StatusEffects.kind(str(effect.id))=="push"
	# A blow with a push moves the player, unless its own effects do: a hard
	# one throws, a light one nudges.
	var push := minf(float(blow.get("push",0.0)),float(StatusEffects.KIND_LIMITS.push.y))
	if push<=0.0 or shoved: return
	var away := _away(blow,player.global_position)
	var dir := Vector2(away.x,away.z)
	if push>=THROW_MIN_PUSH: authority.apply_effect(player.actor_id,"knockback",ActorContact.PUSH_SECONDS,push,source,dir)
	else: authority.apply_effect(player.actor_id,"nudge",NUDGE_SECONDS,push,source,dir)

## A parry throws the creature that dealt `blow` back from the player (a
## push of its own after the blow, the blow itself untouched) as hard as the
## player's own shield says (its focus form and modifiers); an attacker that
## is not a creature in the world (a trap, a fall) is left alone.
func _throw_back(blow: Dictionary) -> void:
	var attacker: Variant = blow.get("source")
	var spec := authority.spells.spec_for(player.actor_id,PARRY_SPELL) if authority!=null else SpellBook.spec(PARRY_SPELL)
	if spec==null or not attacker is Node3D or not is_instance_valid(attacker) or attacker==player: return
	var body := attacker as Node3D
	if body.is_in_group(ActorContact.GROUP) and body.has_method("take_hit"): body.take_hit(0.0,player.global_position,"",spec.value("parry_push"),player)

## A creature in the blow takes the hit by its own rule (take_hit(damage,
## from, element, push, attacker): damage by its resistances, its hurt
## reaction, its knockback; a peaceful animal is hurt and startled but never
## defeated, EnduringVitals).
func _hit_body(blow: Dictionary, body: Node3D, report: Dictionary, share: float = 1.0) -> void:
	(report.hit as Array).append(body)
	var damage := float(blow.get("damage",0.0))*share
	var push := float(blow.get("push",0.0))
	var dealt := 0.0
	var health := health_entity(body)
	var before := health.health if health!=null else INF
	if body.has_method("take_hit") and (damage>0.0 or push>0.0): dealt = float(body.take_hit(damage,blow.at,str(blow.get("element","")),push,blow.get("source")))
	# What the hit took from the health it lowers (an overkill counts what was
	# there: the ult meter); a body without one counts what it says it took.
	report.dealt = float(report.dealt)+(clampf(before-health.health,0.0,before) if health!=null else maxf(dealt,0.0))
	# Its effects only where the hit itself landed (not on the dead, the
	# immune or a guarded shell).
	var effects: Array = blow.get("effects",[])
	if bool(blow.get("status_mobs",false)) and not effects.is_empty() and (dealt>0.0 or damage<=0.0):
		var contact := ActorContact.of(body)
		if contact!=null: contact.take_effects(effects,str(blow.get("name","")),blow.at)

## The entity whose health a hit on `body` lowers: its own, or the one it
## hands its hits to (a slime's body its brain's, an elemental's fist its
## elemental's); null when it keeps none.
static func health_entity(body: Node3D) -> Entity:
	var entity: Variant = body.get("entity")
	if entity is Entity: return entity
	var handler: Variant = body.get("hit_handler")
	var keeper: Variant = (handler as Callable).get_object() if handler is Callable and (handler as Callable).is_valid() else body.get("actor")
	if not keeper is Object or not is_instance_valid(keeper): return null
	var kept: Variant = (keeper as Object).get("entity")
	return kept if kept is Entity else null

## Lowers the terrain round `at` into a bowl (deepest in the middle), where
## the ground is not protected or blocked.
func _dent(at: Vector3, dent: Dictionary) -> void:
	var generated := world as GeneratedWorld
	if generated==null or generated.authority==null: return
	# A blow in a tunnel leaves the land above it alone.
	if generated.ground.roofed(at): return
	var radius := minf(float(dent.radius),DENT_MAX_RADIUS)
	var centre := TerrainEdits.column_at(at.x,at.z)
	var span := ceili(radius/TerrainEdits.COLUMN_METRES)
	var targets := []
	for dz in range(-span,span+1):
		for dx in range(-span,span+1):
			var column := centre+Vector2i(dx,dz)
			var middle := (Vector2(column)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
			var share := Vector2(middle.x-at.x,middle.y-at.z).length()/radius
			var cut := roundi(float(dent.steps)*(1.0-share*share)) if share<1.0 else 0
			if cut>0: targets.append([column.x,column.y,generated.authority.height(column)-cut])
	if targets.is_empty(): return
	_dents += 1
	generated.submit_world_edit({"intent_id":"impact_%d_%d" % [Time.get_ticks_usec(),_dents],"actor":TerrainEditAuthority.WORLD_ACTOR,
		"op":"set","center":[centre.x,centre.y],"size":1,"style":"soft","base_revision":generated.authority.revision(),"targets":targets,"fit":"cut"})
