extends SceneTree
## Spells v1: the element bolt, the projectiles' hit side and the creature
## status receiver (Documentation/plan/spells.md §5, §7.1), headless:
##   * a mob's projectile keeps the player's side: its default, and it never
##     looks for creatures;
##   * the creatures' sweep: the first body along the way, its edge within
##     reach, at a height it can strike, never the source, also a flier;
##   * BallisticPath: the low root at a speed meets the point aimed at (a
##     flat arc), straight up and down, without gravity a line; beyond its
##     range or its reach the point is pulled in along the aim; the arc's
##     pieces are no longer than asked;
##   * the bolt (bolt v2) flies on that arc under its element's gravity,
##     pierces every creature on its way once, each after the first taking
##     pierce_falloff less, breaks on what is solid (no creature behind a wall
##     is hit), on the ground it was aimed at (also down from a ledge) or at
##     its range, over an edge it would graze takes the lowest arc that
##     clears, earth hops once and rolls on (striking on its way), ends a
##     fall with no ground under it, lands where its preview
##     (SpellQueries.bolt_way) says, and goes back to its pool dark and still;
##   * a creature takes a spell's status by its own rule (ActorContact): its
##     pace slows, a stagger holds it, damage over time goes through
##     take_steady, an immune element and a push bring none, a body without
##     take_steady takes none; a blow without `status_mobs` changes nothing
##     for creatures (the mobs' blows as before).

## The physics tick (project.godot physics/common; PhysicsRate): the bolt is
## flown by hand at the tick its preview traces with.
const FRAME := 1.0/30.0
const MOB_RADIUS := 0.4

## A creature stand-in: it records what reaches it.
class FakeMob extends CharacterBody3D:
	var contact: ActorContact
	var hits: Array = []
	var steady: Dictionary = {}
	var immune: Array[String] = []
	var aloft := false
	func setup() -> void:
		contact = ActorContact.new(self,0.4,func(x: float, z: float, _from_y: float = 0.0) -> Dictionary: return {"position":Vector3(x,global_position.y,z),"normal":Vector3.UP})
	func take_hit(amount: float, _from: Vector3, element: String = "", push: float = 0.0, attacker: Node = null) -> float:
		hits.append({"amount":amount,"element":element,"push":push,"attacker":attacker})
		return amount*damage_factor(element)
	func take_steady(amount: float, element: String) -> void:
		steady[element] = float(steady.get(element,0.0))+amount
	func damage_factor(element: String) -> float:
		return 0.0 if element in immune else 1.0
	func grounded() -> bool:
		return not aloft

## The player as the mobs' projectiles meet it.
class FakeHero extends CharacterBody3D:
	var actor_id := "local"

## A body without a rule for damage over time (an Ancient takes no status).
class StoneMob extends CharacterBody3D:
	var contact: ActorContact
	func setup() -> void:
		contact = ActorContact.new(self,0.4,func(x: float, z: float, _from_y: float = 0.0) -> Dictionary: return {"position":Vector3(x,0.0,z),"normal":Vector3.UP})
	func take_hit(amount: float, _from: Vector3, _element: String = "", _push: float = 0.0, _attacker: Node = null) -> float:
		return amount

var checks := 0
var failures := 0
var impacts: WorldImpacts

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	impacts = WorldImpacts.new()
	impacts.configure(null,null,null)
	root.add_child(impacts)
	await _check_mob_side()
	await _check_mob_projectiles()
	await _check_sweep()
	_check_path()
	await _check_bolt()
	await _check_status()
	await _check_line_and_guard()
	await _check_line_levels()
	await _check_reflect()
	print("SPELL BOLT TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _mob(at: Vector3, kind: GDScript = null) -> CharacterBody3D:
	var body: CharacterBody3D = (kind if kind!=null else FakeMob).new()
	root.add_child(body)
	body.global_position = at
	body.setup()
	return body

func _clear() -> void:
	for node: Node in root.get_children():
		if node is CharacterBody3D or node is MobProjectile or node is StaticBody3D: node.free()
	await physics_frame

func _check_mob_side() -> void:
	var shard := MobProjectile.new()
	check(shard.hits==MobProjectile.Hits.PLAYER and shard.push==0.0,"a mob's projectile strikes the player's side and pushes nothing by default")
	shard.free()
	await physics_frame

## The four mob projectiles as before (spells.md §7.1): toward the player
## they strike it once before arriving, carry their rider, pass the creature
## in their way; landing on the ground they hurt nobody.
func _check_mob_projectiles() -> void:
	var world := DuskrootWorld.new()
	var hero := FakeHero.new()
	root.add_child(hero)
	hero.global_position = Vector3(4.0,0.0,0.0)
	impacts.player = hero
	impacts.authority = world
	var thrower: FakeMob = _mob(Vector3(-1.0,0.0,0.0))
	# Each mob projectile spec (game/data/projectiles), the thing flung made from it.
	var kinds := {"IceShard":"ice_shard","GelLump":"gel_lump","RockSplinter":"rock_splinter","WebLump":"web_lump"}
	var chill := [{"id":"chilled","duration":1.0,"magnitude":0.3}]
	for label: String in kinds:
		var kind := ProjectileSpec.of(str(kinds[label]))
		check(kind!=null and kind.available(),"%s: its runtime export exists" % label)
		for aim: Vector3 in [hero.global_position,Vector3(-4.0,0.0,3.0)]:
			var bystander: FakeMob = _mob(Vector3(2.0,0.0,0.0) if aim==hero.global_position else Vector3(-2.0,0.0,1.5))
			world.effects["local"].clear()
			var vitals := world.player_vitals("local")
			vitals.health = vitals.health_max
			var before := vitals.health
			var projectile := MobProjectile.made(kind,0)
			root.add_child(projectile)
			projectile.launch(thrower,Vector3(0.0,1.0,0.0),aim,5.0,chill,"test")
			projectile.set_physics_process(false)
			var ticks := 0
			while not projectile.is_queued_for_deletion() and ticks<400:
				projectile._physics_process(FRAME)
				ticks += 1
			check(projectile.is_queued_for_deletion(),"%s: it breaks and is gone" % label)
			if aim==hero.global_position:
				check(is_equal_approx(before-vitals.health,5.0) and world.effects["local"].has("chilled"),"%s: it strikes the player once, with its rider" % label)
			else:
				check(vitals.health==before and not world.effects["local"].has("chilled"),"%s: landing on the ground it hurts nobody" % label)
			check(bystander.hits.is_empty() and bystander.contact.status.effects.is_empty(),"%s: the creature in its way is passed" % label)
			bystander.free()
			await physics_frame
	impacts.player = null
	impacts.authority = null
	await _clear()

func _check_sweep() -> void:
	var near: FakeMob = _mob(Vector3(2.0,0.0,0.0))
	var far: FakeMob = _mob(Vector3(4.0,0.0,0.0))
	var beside: FakeMob = _mob(Vector3(3.0,0.0,2.0))
	var high: FakeMob = _mob(Vector3(1.0,3.0,0.0))
	var source: FakeMob = _mob(Vector3(0.0,0.0,0.0))
	var probe := MobProjectile.new()
	root.add_child(probe)
	probe.source = source
	probe.hit_reach = 0.3
	probe.hit_height = 1.5
	probe.damage = 1.0
	var from := Vector3(0.0,0.5,0.0)
	check(probe._first_creature(from,Vector3(6.0,0.5,0.0))==near,"the sweep finds the first body along the way, never its source")
	check(probe._first_creature(from,Vector3(1.0,0.5,0.0))==null,"a body beyond this tick's way waits for the next")
	check(probe._first_creature(Vector3(3.0,0.5,-2.0),Vector3(3.0,0.5,0.0))==null,"a body whose edge stays out of reach is passed")
	near.position = Vector3(2.0,-2.0,0.0)
	check(probe._first_creature(from,Vector3(6.0,0.5,0.0))==far,"a body far below its height is passed")
	high.position = Vector3(1.0,0.2,0.0)
	high.aloft = true
	check(probe._first_creature(from,Vector3(6.0,0.5,0.0))==high,"a flier low enough in its way is met")
	# Two met past a short piece's end are struck in the order met, whatever the group's order (Codex 2026-10-24).
	var later: FakeMob = _mob(Vector3(10.5,0.0,-0.4))
	var sooner: FakeMob = _mob(Vector3(10.4,0.0,0.4))
	check(MobProjectile.creatures_in(self,source,Vector3(10.0,0.5,0.0),Vector3(10.1,0.5,0.0),0.3,1.5)==([sooner,later] as Array[Node3D]),
		"two creatures met past a short piece's end keep the order they are met in")
	later.free()
	sooner.free()
	probe._break_on_body(high)
	check(high.hits.size()==1 and float(high.hits[0].amount)==1.0 and high.hits[0].attacker==source,"a blow aimed at a flier reaches it aloft, from the source")
	check(beside.hits.is_empty() and far.hits.is_empty(),"a body hit by a projectile takes the blow alone")
	await _clear()

## The arc's own rules, pure (no scene).
func _check_path() -> void:
	var from := Vector3(0.0,0.5,0.0)
	for case: Array in [[Vector3(6.0,0.5,2.0),14.0,8.0],[Vector3(4.0,-2.0,0.0),11.0,12.0],[Vector3(-3.0,1.5,5.0),16.0,4.0]]:
		var aim: Vector3 = case[0]
		var velocity: Variant = BallisticPath.launch_velocity(from,aim,float(case[1]),float(case[2]),Vector3.RIGHT)
		var flat := Vector2(aim.x-from.x,aim.z-from.z)
		var seconds := flat.length()/Vector2(velocity.x,velocity.z).length() if velocity is Vector3 else 0.0
		check(velocity is Vector3 and is_equal_approx((velocity as Vector3).length(),float(case[1])) and BallisticPath.at(from,velocity,float(case[2]),seconds).distance_to(aim)<0.001
			and (velocity as Vector3).y<Vector2(velocity.x,velocity.z).length(),"the low root at %.0f m/s meets %s on a flat arc" % [float(case[1]),str(aim)])
	check(BallisticPath.launch_velocity(from,from+Vector3.UP*2.0,11.0,12.0,Vector3.RIGHT)==Vector3.UP*11.0 and BallisticPath.launch_velocity(from,from+Vector3.DOWN*2.0,11.0,12.0,Vector3.RIGHT)==Vector3.DOWN*11.0
		and BallisticPath.launch_velocity(from,from+Vector3.UP*20.0,11.0,12.0,Vector3.RIGHT)==null,"straight up within its reach, straight down, too high: none")
	check(BallisticPath.launch_velocity(from,Vector3(3.0,4.5,0.0),10.0,0.0,Vector3.RIGHT)==Vector3(0.6,0.8,0.0)*10.0 and BallisticPath.launch_velocity(from,from,10.0,8.0,Vector3.BACK)==Vector3.BACK*10.0,
		"without gravity a line; an aim on the hand flies along its fallback")
	var far := BallisticPath.reachable(from,Vector3(20.0,0.5,0.0),14.0,8.0,9.0)
	check(far.is_equal_approx(Vector3(9.0,0.5,0.0)),"beyond its range the point is pulled in to it along the aim (%s)" % str(far))
	var high := BallisticPath.reachable(from,Vector3(5.0,20.0,0.0),11.0,12.0,9.0)
	var along := (high-from).normalized().dot((Vector3(5.0,20.0,0.0)-from).normalized())
	check(BallisticPath.launch_velocity(from,high,11.0,12.0,Vector3.RIGHT)!=null and is_equal_approx(along,1.0) and high.y<20.0 and high.y>from.y,
		"beyond its reach it is pulled in to the greatest reach along the aim (%s)" % str(high))
	var points := BallisticPath.pieces(from,Vector3(14.0,1.0,0.0),8.0,0.0,0.1,0.25)
	var longest := 0.0
	for index in range(1,points.size()): longest = maxf(longest,points[index].distance_to(points[index-1]))
	check(points.size()>2 and longest<=0.25 and points[0]==from and points[points.size()-1].is_equal_approx(BallisticPath.at(from,Vector3(14.0,1.0,0.0),8.0,0.1)),
		"the arc's pieces are no longer than asked and run from the start to the end of the step")

func _check_bolt() -> void:
	var spec := SpellBook.spec("element_bolt")
	check(not BoltSpell.available("void") and BoltSpell.root_of("frost")=="res://assets/runtime/spells/bolt_frost/v2/","the bolt's look is per element (bolt v2) and an unknown one is not there")
	check(spec.for_element("gravity_mps2","earth")>spec.for_element("gravity_mps2","frost") and spec.for_element("gravity_mps2","frost")>spec.for_element("gravity_mps2","flame")
		and spec.for_element("gravity_mps2","flame")>spec.for_element("gravity_mps2","star") and spec.for_element("speed_mps","flame")>spec.for_element("speed_mps","earth")
		and is_equal_approx(spec.value("pierce_falloff"),0.4),"earth falls heaviest, flame light and fast, the star nearly straight; it pierces with 0.4 falloff (user 2026-10-24)")
	check(int(spec.for_element("bounces","earth"))==1 and spec.for_element("roll_m","earth")>0.0 and spec.for_element("bounces","frost")==0.0 and spec.for_element("roll_m","frost")==0.0,
		"only earth hops and rolls on the ground (user 2026-10-21)")
	var entry: Dictionary = spec.entry.duplicate(true)
	entry["element_bounces"] = {"earth":1.5}
	check(SpellSpec.from_data("element_bolt",entry)==null,"a hop count that is no whole number is refused")
	var caster: FakeMob = _mob(Vector3.ZERO)
	var target: FakeMob = _mob(Vector3(5.0,0.0,0.0))
	var behind: FakeMob = _mob(Vector3(7.0,0.0,0.0))
	var hand := Vector3(0.0,0.55,0.0)
	var bolt := MobProjectile.made(BoltSpell.bolt_spec())
	root.add_child(bolt)
	var retired: Array = []
	var pierced: Array = []
	bolt.retired.connect(func(which: MobProjectile) -> void: retired.append(which))
	bolt.pierced.connect(func(_which: MobProjectile, body: Node3D) -> void: pierced.append(body))
	bolt.fly(BoltSpell.launch_for(spec,caster,hand,Vector3.RIGHT,Vector3(5.0,0.55,0.0),"flame"))
	bolt.set_physics_process(false)
	check(bolt.hits==MobProjectile.Hits.CREATURES and bolt.element=="flame" and bolt.damage==spec.value("damage") and bolt.effects.size()==1,
		"a fired bolt strikes creatures with the spell's damage and its element's rider")
	# Bolt v2 sustain (user 2026-10-25): three motes round its core and its contact shadow beside its wisp.
	var sustain := bolt.sustain
	check(sustain!=null and sustain.visible and sustain.is_processing() and sustain.motes!=null and sustain.motes.multimesh.instance_count==3 and sustain.contact_shadow!=null,
		"a flying bolt carries three motes and its contact shadow")
	var floor_body := _body(PhysicsLayers.GROUND,Vector3(3.0,0.2,3.0),Vector3(0.0,-0.1,0.0))
	await physics_frame
	await physics_frame
	if sustain!=null:
		sustain._physics_process(FRAME)
		sustain._process(FRAME)
		check(is_equal_approx(sustain.ground,0.0) and sustain.contact_shadow.visible and is_equal_approx(sustain.contact_shadow.global_position.y,ContactShadow.GROUND_LIFT)
			and is_equal_approx(sustain.contact_shadow.global_position.x,hand.x) and sustain.contact_shadow.scale.x<BoltSpell.bolt_spec().sustain.shadow_size.x,
			"its shadow lies on the ground under it, smaller for its height")
	floor_body.free()
	await physics_frame
	if sustain!=null:
		sustain._physics_process(FRAME)
		sustain._process(FRAME)
		check(is_nan(sustain.ground) and not sustain.contact_shadow.visible,"with no ground within its reach it casts none")
		check(sustain.is_in_group(GroundCoverField.SHADOW_GROUP),"its shadow darkens the cover too, as a creature's (user 2026-10-25)")
		var field := GroundCoverField.new()
		root.add_child(field)
		check(field._shadow_casters(hand,GroundCoverField.MAX_ACTORS).is_empty(),"the cover takes no shadow that does not show")
		floor_body = _body(PhysicsLayers.GROUND,Vector3(3.0,0.2,3.0),Vector3(0.0,-0.1,0.0))
		await physics_frame
		sustain._physics_process(FRAME)
		sustain._process(FRAME)
		check(field._shadow_casters(hand,GroundCoverField.MAX_ACTORS)==([sustain] as Array[Node3D]) and field._shadow_casters(hand,0).is_empty(),
			"the cover takes a shown shadow into a free slot, none when no slot is left")
		field.free()
		floor_body.free()
		await physics_frame
	var first := ProjectileSustain.mote_offset(0,3,0.0,0.15,0.5)
	var second := ProjectileSustain.mote_offset(1,3,0.0,0.15,0.5)
	var half := ProjectileSustain.mote_offset(0,3,0.25,0.15,0.5)
	check(absf(first.x-0.15)<=PixelParticles.TEXEL and absf(half.x+0.15)<=PixelParticles.TEXEL and is_zero_approx(first.y) and absf(first.angle_to(second)-TAU/3.0)<0.2,
		"its motes orbit level with the ground, evenly spaced, a turn in their turn time")
	var twinkle: Array[int] = [1,2]
	check(ProjectileSustain.mote_texels(0,0.0,twinkle)!=ProjectileSustain.mote_texels(0,PixelParticles.BEAT_S,twinkle)
		and ProjectileSustain.mote_texels(0,0.0,twinkle)!=ProjectileSustain.mote_texels(1,0.0,twinkle),"they twinkle between their sizes on the beat, out of step")
	var ticks := _fly(bolt)
	check(target.hits.size()==1 and float(target.hits[0].amount)==spec.value("damage") and target.hits[0].element=="flame"
		and target.hits[0].attacker==caster and is_equal_approx(float(target.hits[0].push),spec.push_for("flame")),"it hits the creature it was aimed at once, as its caster")
	check(behind.hits.size()==1 and is_equal_approx(float(behind.hits[0].amount),spec.value("damage")*(1.0-spec.value("pierce_falloff"))) and pierced==[target,behind],
		"it pierces on to the one behind, which takes pierce_falloff less, in the order met")
	check(caster.hits.is_empty(),"never its caster")
	check(target.contact.status.has("burn") and behind.contact.status.has("burn"),"its rider burns each creature it hit")
	check(not bolt.visible and not bolt.is_physics_processing() and retired==[bolt] and EffectLights.shown()==0,"it goes back to its pool dark and still")
	check(sustain==null or (not sustain.visible and not sustain.is_processing() and not sustain.is_physics_processing() and not sustain.is_in_group(GroundCoverField.SHADOW_GROUP)),
		"what it carried stops with it, its shadow off the cover")
	check(absf(bolt.flown-spec.value("range_m"))<0.001 and bolt.global_position.y<hand.y-0.1,"with nothing solid it breaks at its range, fallen under its gravity (%.2f m)" % bolt.global_position.y)
	# A wall stops it, and no creature behind it is hit.
	var wall := _body(PhysicsLayers.SOLID_PROPS,Vector3(0.4,3.0,3.0),Vector3(-3.0,0.0,0.0))
	var walled: FakeMob = _mob(Vector3(-4.0,0.0,0.0))
	await physics_frame
	await physics_frame
	# Aimed at the wall itself (aimed past it, the arc would lift over it; below).
	bolt.fly(BoltSpell.launch_for(spec,caster,hand,Vector3.LEFT,Vector3(-2.8,0.55,0.0),"frost"))
	bolt.set_physics_process(false)
	check(bolt.age==0.0 and bolt.flown==0.0 and bolt.element=="frost" and bolt.arc_flight.struck.is_empty(),"a pooled bolt flies again from the start")
	_fly(bolt)
	check(not bolt.visible and bolt.global_position.x>-3.0 and bolt.global_position.x<-2.5 and walled.hits.is_empty(),"what is solid stops it, and no creature behind it is hit")
	wall.free()
	walled.free()
	# Nothing in its way: it breaks at its range.
	bolt.fly(BoltSpell.launch_for(spec,caster,hand,Vector3.BACK,Vector3(0.0,0.55,9.0),"water"))
	bolt.set_physics_process(false)
	_fly(bolt)
	check(not bolt.visible and absf(bolt.flown-spec.value("range_m"))<0.001,"it breaks at its range")
	# The ground it was aimed at ends it where its preview lands, also down from a ledge.
	var ground := _body(PhysicsLayers.GROUND,Vector3(40.0,1.0,40.0),Vector3(0.0,-0.5,0.0))
	await physics_frame
	await physics_frame
	var queries := SpellQueries.new(root.get_world_3d())
	for shot: Array in [["frost",hand,Vector3(4.0,0.0,1.0)],["star",hand,Vector3(-6.0,0.0,-3.0)],["nature",Vector3(0.0,3.55,0.0),Vector3(3.0,0.0,-1.0)]]:
		var from: Vector3 = shot[1]
		var aim: Vector3 = shot[2]
		var heading := Vector3(aim.x-from.x,0.0,aim.z-from.z).normalized()
		var way := queries.bolt_way(from,aim,heading,spec,str(shot[0]))
		bolt.fly(BoltSpell.launch_for(spec,caster,from,heading,aim,str(shot[0])))
		bolt.set_physics_process(false)
		_fly(bolt)
		check(not bolt.visible and bolt.global_position.distance_to(aim)<0.05 and bool(way.solid) and (way.end as Vector3).distance_to(bolt.global_position)<0.0001,
			"the %s bolt from %s lands on the ground it was aimed at, where its preview said (%s, %s)" % [shot[0],str(from),str(bolt.global_position),str(way.end)])
	# Earth hops once where it meets the ground and rolls on, striking what it rolls over (user 2026-10-21).
	var landing := Vector3(3.0,0.0,0.0)
	var rolled_over: FakeMob = _mob(Vector3(4.8,0.0,0.0))
	var rolled_way := queries.bolt_way(hand,landing,Vector3.RIGHT,spec,"earth")
	bolt.fly(BoltSpell.launch_for(spec,caster,hand,Vector3.RIGHT,landing,"earth"))
	bolt.set_physics_process(false)
	_fly(bolt)
	check(not bolt.visible and bolt.arc_flight.bounces==0 and bolt.arc_flight.rolling and is_equal_approx(bolt.arc_flight.rolled_m,spec.for_element("roll_m","earth"))
		and bolt.global_position.x>landing.x+spec.for_element("roll_m","earth") and absf(bolt.global_position.y-BallisticFlight.ROLL_LIFT_M)<0.01,
		"earth hops once off the ground it was aimed at and rolls on %.1f m to a stop (%s)" % [spec.for_element("roll_m","earth"),str(bolt.global_position)])
	check((rolled_way.end as Vector3).distance_to(bolt.global_position)<0.0001 and bool(rolled_way.solid)==false,"its preview lands where its roll ends (%s)" % str(rolled_way.end))
	check(rolled_over.hits.size()==1 and is_equal_approx(float(rolled_over.hits[0].amount),spec.value("damage")),"it strikes the creature it rolls over, once")
	rolled_over.free()
	# Aimed onto a higher level just behind its edge, the flat arc would graze the edge: the lowest arc
	# that clears lands on the level, and the preview says so (user 2026-10-24).
	var plateau := _body(PhysicsLayers.GROUND,Vector3(6.0,2.0,6.0),Vector3(0.0,1.0,-6.0))
	await physics_frame
	await physics_frame
	var low_hand := Vector3(0.0,0.55,1.0)
	var on_top := Vector3(-0.3,2.0,-3.3)
	var up_heading := Vector3(on_top.x-low_hand.x,0.0,on_top.z-low_hand.z).normalized()
	var flat: Variant = BallisticPath.launch_velocity(low_hand,on_top,spec.for_element("speed_mps","frost"),spec.for_element("gravity_mps2","frost"),up_heading)
	var flat_way := BallisticFlight.aimed(low_hand,on_top,spec.for_element("speed_mps","frost"),spec.for_element("gravity_mps2","frost"),spec.value("range_m"),0.0,up_heading)
	var grazed := flat_way.trace(root.get_world_3d().direct_space_state,FRAME,MobProjectile.SOLID_MASK)
	check(bool(grazed.solid) and (grazed.end as Vector3).z>-3.01 and (grazed.end as Vector3).y<2.0,"its flat arc would meet the edge's face (%s)" % str(grazed.end))
	var lifted_way := queries.bolt_way(low_hand,on_top,up_heading,spec,"frost")
	bolt.fly(BoltSpell.launch_for(spec,caster,low_hand,up_heading,on_top,"frost"))
	bolt.set_physics_process(false)
	var lifted_launch := bolt.arc_flight.launch
	_fly(bolt)
	var angle_of := func(velocity: Vector3) -> float: return atan2(velocity.y,Vector2(velocity.x,velocity.z).length())
	check(flat is Vector3 and float(angle_of.call(lifted_launch))>float(angle_of.call(flat))+0.01 and lifted_launch.length()<=spec.for_element("speed_mps","frost")+0.001,
		"it takes a steeper, slower arc")
	check(not bolt.visible and bolt.global_position.distance_to(on_top)<0.05 and (lifted_way.end as Vector3).distance_to(bolt.global_position)<0.0001,
		"it lands on the level where it was aimed, where its preview said (%s, %s)" % [str(bolt.global_position),str(lifted_way.end)])
	var steep: Variant = BallisticPath.launch_at(low_hand,on_top,deg_to_rad(40.0),9.0)
	var steep_s := Vector2(on_top.x-low_hand.x,on_top.z-low_hand.z).length()/Vector2(steep.x,steep.z).length() if steep is Vector3 else 0.0
	check(steep is Vector3 and BallisticPath.at(low_hand,steep,9.0,steep_s).distance_to(on_top)<0.001 and BallisticPath.launch_at(low_hand,on_top,deg_to_rad(5.0),9.0)==null,
		"an arc at a given angle meets the aim at its solved speed; one too flat to rise to it has none")
	plateau.free()
	ground.free()
	await physics_frame
	# Straight down with no ground under it: its fall ends too.
	bolt.fly(BoltSpell.launch_for(spec,caster,hand,Vector3.RIGHT,hand+Vector3.DOWN*5.0,"earth"))
	bolt.set_physics_process(false)
	ticks = _fly(bolt,2000)
	check(not bolt.visible and bolt.arc_flight.path_m<=spec.value("range_m")*BallisticFlight.MAX_PATH_SHARE+0.001,"a fall with no ground under it ends after %.0f m (%d ticks)" % [bolt.arc_flight.path_m,ticks])
	await _clear()

## Flies `bolt` tick by tick until it breaks (at most `most` ticks); the ticks flown.
func _fly(bolt: MobProjectile, most: int = 240) -> int:
	var ticks := 0
	while bolt.visible and ticks<most:
		bolt._physics_process(FRAME)
		ticks += 1
	return ticks

## A box `size` of `layer` standing at `at`.
func _body(layer: int, size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	root.add_child(body)
	body.global_position = at
	return body

func _check_status() -> void:
	var mob: FakeMob = _mob(Vector3.ZERO)
	var stone: StoneMob = _mob(Vector3(0.0,0.0,0.5),StoneMob)
	var burn := [{"id":"burn","duration":2.0,"magnitude":4.0}]
	impacts.strike({"at":Vector3.ZERO,"reach":1.0,"damage":5.0,"element":"flame","effects":burn,"player":false})
	check(mob.contact.status.effects.is_empty(),"a blow without status_mobs leaves the creatures' status alone (the mobs' blows as before)")
	impacts.strike({"at":Vector3.ZERO,"reach":1.0,"damage":5.0,"element":"flame","effects":burn,"player":false,"status_mobs":true,"name":"test"})
	check(mob.contact.status.has("burn"),"a spell's blow sets its status on the creature it hit")
	check(stone.contact.status.effects.is_empty(),"a body without damage over time takes no status")
	for tick in range(ceili(1.0/FRAME)):
		await physics_frame
		mob.contact.settle(FRAME)
	check(float(mob.steady.get("flame",0.0))>0.0,"its damage over time goes through take_steady, by element")
	await physics_frame
	var left := float(mob.contact.status.effects[0].remaining)
	mob.contact.settle(FRAME)
	mob.contact.settle(FRAME)
	check(is_equal_approx(float(mob.contact.status.effects[0].remaining),left-FRAME),"a body that settles twice in one tick ticks its status once")
	mob.immune = ["flame"] as Array[String]
	mob.contact.status.clear()
	impacts.strike({"at":Vector3.ZERO,"reach":1.0,"damage":5.0,"element":"water","effects":burn,"player":false,"status_mobs":true})
	check(not mob.contact.status.has("burn"),"an element it is immune to brings no status")
	mob.immune.clear()
	impacts.strike({"at":Vector3.ZERO,"reach":1.0,"damage":5.0,"effects":[{"id":"chilled","duration":2.0,"magnitude":0.5},{"id":"knockback","duration":0.3,"magnitude":5.0}],
		"player":false,"status_mobs":true})
	check(mob.contact.status.has("chilled") and not mob.contact.status.has("knockback"),"a push is the blow's own, never a status entry")
	check(is_equal_approx(mob.contact.pace(),mob.contact.status.speed_scale()) and mob.contact.pace()<1.0,"a slow lowers its pace")
	impacts.strike({"at":Vector3.ZERO,"reach":1.0,"damage":5.0,"effects":[{"id":"stagger","duration":0.5,"magnitude":1.0}],"player":false,"status_mobs":true})
	check(mob.contact.pace()==0.0,"a stagger holds it")
	for tick in range(ceili(0.6/FRAME)):
		await physics_frame
		mob.contact.settle(FRAME)
	check(mob.contact.pace()>0.0,"and lets go when it ends")
	var bare := Node3D.new()
	check(ActorContact.of(mob)==mob.contact and ActorContact.of(bare)==null,"a body names its contact; anything else has none")
	bare.free()
	await _clear()

## The discharge's line pierces every creature within its width over its
## length; a raised Rissschild decides once before any consequence: a parry
## throws the attacker back, a block just catches, then it is gone.
func _check_line_and_guard() -> void:
	var line_hit: FakeMob = _mob(Vector3(2.0,0.0,0.0))
	var line_far: FakeMob = _mob(Vector3(4.6,0.0,0.0))
	var beyond: FakeMob = _mob(Vector3(6.0,0.0,0.0))
	var beside: FakeMob = _mob(Vector3(2.0,0.0,1.5))
	var report := impacts.strike({"at":Vector3.ZERO,"line_to":Vector3(5.0,0.0,0.0),"width":0.6,"reach":5.0,"damage":10.0,"player":false})
	check(line_hit.hits.size()==1 and line_far.hits.size()==1 and (report.hit as Array).size()==2,"a line pierces every creature along it")
	check(beyond.hits.is_empty() and beside.hits.is_empty(),"none past its end or beside its width")
	await _clear()
	var world := DuskrootWorld.new()
	world.spells.unlocked = true
	var hero := FakeHero.new()
	root.add_child(hero)
	hero.global_position = Vector3.ZERO
	impacts.player = hero
	impacts.authority = world
	var attacker: FakeMob = _mob(Vector3(1.0,0.0,0.0))
	var vitals := world.player_vitals("local")
	var health := vitals.health
	world.spells.begin("local","rift_shield","",Vector3.ZERO,Vector3.RIGHT)
	var bite := {"at":Vector3.ZERO,"reach":1.0,"damage":10.0,"source":attacker,"mobs":false,"name":"bite"}
	var parried := impacts.strike(bite)
	check(parried.player and str(parried.get("shield",""))==SpellAuthority.GUARD_PARRY and vitals.health==health,"a parry catches the hit: the player takes nothing")
	check(attacker.hits.size()==1 and float(attacker.hits[0].amount)==0.0 and is_equal_approx(float(attacker.hits[0].push),SpellBook.spec("rift_shield").value("parry_push"))
		and attacker.hits[0].attacker==hero,"and throws the attacker back, as the player's")
	var after := impacts.strike(bite)
	check(not after.has("shield") and is_equal_approx(health-vitals.health,10.0),"one hit only: the next one lands")
	for tick in range(ceili((SpellBook.spec("rift_shield").cooldown_s+1.0)/FRAME)): world.spells.tick("local",FRAME)
	world.spells.begin("local","rift_shield","",Vector3.ZERO,Vector3.RIGHT)
	for tick in range(ceili(1.0/FRAME)): world.spells.tick("local",FRAME)
	attacker.hits.clear()
	var hurt := vitals.health
	var blocked := impacts.strike(bite)
	check(str(blocked.get("shield",""))==SpellAuthority.GUARD_BLOCK and vitals.health==hurt and attacker.hits.is_empty(),"after its window it blocks: nothing lands, nobody is thrown")
	impacts.player = null
	impacts.authority = null
	await _clear()

## The Rissentladung aimed down from a ledge (user 2026-10-18): its line
## slopes to the level below and hits there, not on the ledge's level beyond
## its start; piercing, each creature after the nearest takes less; the way
## follows the point aimed at with its height.
func _check_line_levels() -> void:
	var near: FakeMob = _mob(Vector3(1.0,-0.4,0.0))
	var below: FakeMob = _mob(Vector3(5.0,-2.5,0.0))
	var above: FakeMob = _mob(Vector3(5.0,0.0,0.0))
	impacts.strike({"at":Vector3.ZERO,"line_to":Vector3(6.0,-3.0,0.0),"width":0.6,"reach":6.0,"damage":10.0,"player":false})
	check(near.hits.size()==1 and below.hits.size()==1,"a line aimed down hits on its slope, down to the level below")
	check(above.hits.is_empty(),"not on the ledge's level where the line has gone down")
	await _clear()
	var first: FakeMob = _mob(Vector3(1.0,0.0,0.0))
	var third: FakeMob = _mob(Vector3(3.0,0.0,0.0))
	var second: FakeMob = _mob(Vector3(2.0,0.0,0.0))
	impacts.strike({"at":Vector3.ZERO,"line_to":Vector3(5.0,0.0,0.0),"width":0.6,"reach":5.0,"damage":16.0,"falloff":0.25,"player":false})
	check(first.hits.size()==1 and is_equal_approx(float(first.hits[0].amount),16.0) and is_equal_approx(float(second.hits[0].amount),12.0)
		and is_equal_approx(float(third.hits[0].amount),9.0),"piercing, the nearest takes it whole, each after it a quarter less")
	await _clear()
	var way := LineSpell.aim(Vector3(0.0,1.0,0.0),1.0,Vector3(4.0,-2.0,0.0),Vector3.RIGHT)
	check(way.is_equal_approx(Vector3(4.0,-2.0,0.0).normalized()),"the discharge aims at the point aimed at, as high over it as the hand")
	check(LineSpell.aim(Vector3(0.0,1.0,0.0),1.0,null,Vector3.BACK)==Vector3.BACK and LineSpell.aim(Vector3(0.0,1.0,0.0),1.0,Vector3(0.1,0.0,0.0),Vector3.BACK)==Vector3.BACK,
		"without a target, or one at the hand, it follows the heading")
	check(SpellBook.spec("discharge").value("pierce_falloff")>0.0 and SpellBook.spec("discharge").value("pierce_falloff")<1.0,"the discharge's falloff is data")

## A mob's projectile meets a raised Rissschild: parried it flies back to its
## thrower and strikes it as the player's; blocked it breaks on nobody.
func _check_reflect() -> void:
	var world := DuskrootWorld.new()
	world.spells.unlocked = true
	var hero := FakeHero.new()
	root.add_child(hero)
	hero.global_position = Vector3(4.0,0.0,0.0)
	impacts.player = hero
	impacts.authority = world
	var thrower: FakeMob = _mob(Vector3(-1.0,0.0,0.0))
	var vitals := world.player_vitals("local")
	for answer: String in [SpellAuthority.GUARD_PARRY,SpellAuthority.GUARD_BLOCK]:
		thrower.hits.clear()
		var health := vitals.health
		var raised := world.spells.begin("local","rift_shield","",hero.global_position,Vector3.ZERO)
		check(raised.ok,"the shield is raised (%s)" % answer)
		if answer==SpellAuthority.GUARD_BLOCK:
			for tick in range(ceili(1.0/FRAME)): world.spells.tick("local",FRAME)
		var shard := MobProjectile.made(ProjectileSpec.of("ice_shard"))
		root.add_child(shard)
		shard.launch(thrower,Vector3(0.0,1.0,0.0),hero.global_position,5.0,[],"test")
		shard.set_physics_process(false)
		var ticks := 0
		while not shard.is_queued_for_deletion() and ticks<600:
			shard._physics_process(FRAME)
			ticks += 1
		check(vitals.health==health,"%s: the player takes nothing" % answer)
		if answer==SpellAuthority.GUARD_PARRY:
			check(thrower.hits.size()==1 and float(thrower.hits[0].amount)==5.0 and thrower.hits[0].attacker==hero,"parried, it flies back and strikes its thrower as the player's")
		else:
			check(thrower.hits.is_empty() and shard.is_queued_for_deletion(),"blocked, it breaks on nobody")
		for tick in range(ceili((SpellBook.spec("rift_shield").cooldown_s+0.1)/FRAME)): world.spells.tick("local",FRAME)
		await physics_frame
	impacts.player = null
	impacts.authority = null
	await _clear()
