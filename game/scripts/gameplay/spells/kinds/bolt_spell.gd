class_name BoltSpell
extends InstantSpell
## A bolt (the element bolt, spells.md §2): a fast projectile of the cast's
## element on the low arc under gravity that meets the point aimed at,
## piercing every creature on its way (bolt v2: its speed and gravity per
## element, each creature after the first taking pierce_falloff less), a
## thing flung of the spec `element_bolt` (game/data/
## projectiles; creature-architecture.md 7) from the caster's pool. Its look is
## the element's core, a runtime export of its own: without it the spell is
## refused (art fails closed); its library is asked for ahead, owned by the
## caster's tool, and a bolt flies only once it is loaded and one of the pool
## is free. The pool is made when the spell is first prepared, never at a
## contact frame (spells.md §7.1). Its launch burst, aura, sparks, impact
## and ground mark (package 3, user 2026-10-17) are SpellSprites' clips of its
## own library and of the element's impact library, asked for beside it. Its
## launch kit (spells improvement plan, package 4a): a ring drawing in round
## the hand while it winds up, and as the bolt leaves the hand a light, a
## puff, the ground's answer, an after-glow (BoltLaunchFx), a small kick of
## the camera (its `shake`) and the figure's drawing jolting back
## (PlayerFigure.recoil).

## Bolts of a caster's pool: at most this many fly at once.
const POOL := 8
## Who owns the bolt's library while the tool may cast it (CreatureLibraries).
const LIBRARY_ROLE := "spell_bolt"
## The element's impact library (its eruption and ground mark where a bolt
## breaks) and who owns it.
const IMPACT_ROOT := "res://assets/runtime/spells/impact_%s/v1/"
const IMPACT_ROLE := "spell_impact"
## The bolt's projectile spec.
const BOLT_SPEC := "element_bolt"
## Its sounds per element: leaving the hand (its whoosh and, under it, its
## muzzle bang; spells improvement plan, package 4a) and breaking.
const CAST_SOUND := "sfx_spl_bolt_%s_cast"
const MUZZLE_SOUND := "sfx_spl_bolt_%s_muzzle"
const HIT_SOUND := "sfx_spl_bolt_%s_hit"

## The ground probe under a bolt's predicted end (m).
const GROUND_ABOVE_M := 0.05
const GROUND_BELOW_M := 3.0

func tracks_release_aim() -> bool:
	return true

func has_impact_preview() -> bool:
	return true

## Where the bolt breaks (its very flight traced, SpellQueries.bolt_way) and
## its arc there, for the dotted arc (spells improvement plan, user 2026-10-21).
func impact(queries: SpellQueries, from: Vector3, target: Vector3, heading: Vector3, share: float, element: String) -> Dictionary:
	if queries==null: return super(queries,from,target,heading,share,element)
	var way := queries.bolt_way(from,target,heading,spec,element)
	var to: Vector3 = way.end
	# Where it meets a face (a floor, a wall, an edge), the ring lies on that face there.
	var face: Vector3 = way.get("normal",Vector3.ZERO)
	if face!=Vector3.ZERO: return {"point":to,"normal":face,"path":way.points}
	var ground := queries.ground_under(to,GROUND_ABOVE_M,GROUND_BELOW_M)
	return {"point":Vector3(to.x,ground,to.z) if is_finite(ground) else null,"normal":Vector3.UP,"path":way.points}

## The bolt's spec (null: refused, said by ProjectileSpec).
static func bolt_spec() -> ProjectileSpec:
	return ProjectileSpec.of(BOLT_SPEC)

## Whether the core of `element_id` exists as a runtime export.
static func available(element_id: String) -> bool:
	var bolt := bolt_spec()
	return bolt!=null and bolt.available_for(element_id)

## The runtime export root of `element_id`'s core.
static func root_of(element_id: String) -> String:
	var bolt := bolt_spec()
	return bolt.root_for(element_id) if bolt!=null else ""

## The shot of a bolt `spell` cast by `by` from `from` at `aim` (its way
## along `heading` when the aim gives none) in `cast_element`: the spell's
## speed and gravity of that element, range, reach, height, damage, riders,
## push, pierce falloff, and that element's hops and roll on the ground
## (spells.md §2, SpellSpec).
static func launch_for(spell: SpellSpec, by: Node3D, from: Vector3, heading: Vector3, aim: Vector3, cast_element: String) -> ProjectileLaunch:
	var none: Array[Vector3] = []
	var shot := ProjectileLaunch.make(BOLT_SPEC,by,from,none,spell.value("damage"),spell.riders_for(cast_element),spell.id,1.0)
	shot.element = cast_element
	shot.aim = aim
	shot.heading = heading
	shot.range_m = spell.value("range_m")
	shot.speed = spell.for_element("speed_mps",cast_element)
	shot.gravity = spell.for_element("gravity_mps2",cast_element)
	shot.pierce_falloff = spell.value("pierce_falloff")
	shot.bounces = int(spell.for_element("bounces",cast_element))
	shot.roll_m = spell.for_element("roll_m",cast_element)
	shot.hit_reach = spell.value("hit_reach_m")
	shot.hit_height = spell.value("hit_height_m")
	shot.push = spell.push_for(cast_element)
	return shot

func blocked(_magic: RiftToolMagic, element: String) -> String:
	return "" if available(spec.element_for(element)) else DuskrootLocale.t("SPELL_NO_ART")

func ready(magic: RiftToolMagic, element: String) -> bool:
	return unready(magic,element).is_empty()

func unready(magic: RiftToolMagic, element: String) -> String:
	if magic.bolts.is_empty() or not magic.library_ready(LIBRARY_ROLE,root_of(spec.element_for(element))): return UNREADY_LOADING
	return "" if magic.bolts.any(func(bolt: MobProjectile) -> bool: return is_instance_valid(bolt) and not bolt.visible) else UNREADY_IN_FLIGHT

func prepare(magic: RiftToolMagic, element: String) -> void:
	var element_id := spec.element_for(element)
	if not available(element_id): return
	if magic.bolts.size()<POOL or not is_instance_valid(magic.bolts[0]): _fill_pool(magic)
	magic.own_library(LIBRARY_ROLE,root_of(element_id))
	magic.own_library(IMPACT_ROLE,IMPACT_ROOT % element_id)

## Its wind-up: a ring draws in round the casting hand (drawn in front of the
## body while the hand is seen), by how far the body wound up to its contact.
func run_frame(magic: RiftToolMagic, cast: Dictionary) -> void:
	var body: Variant = magic.body()
	var player: Node3D = magic.tool.app.player
	magic.fx.bolt_charge(int(cast.id),spec.element_for(str(cast.element)),body.held_point,
		func() -> Vector3: return player.global_position,body.windup_share())

## Dropped before its contact: its charge goes.
func ended(magic: RiftToolMagic, cast: Dictionary, _how: End) -> void:
	magic.fx.bolt_cancel(int(cast.id))

func release(magic: RiftToolMagic, cast: Dictionary, release: Dictionary) -> void:
	for bolt: MobProjectile in magic.bolts:
		if is_instance_valid(bolt) and not bolt.visible:
			var element := str(release.element)
			bolt.fly(launch_for(spec,magic.tool.app.player,release.from,release.heading,release.aim,element))
			sound(magic,StringName(CAST_SOUND % element),release.from)
			sound(magic,StringName(MUZZLE_SOUND % element),release.from)
			bolt.retired.connect(func(which: MobProjectile) -> void: sound(magic,StringName(HIT_SOUND % element),which.global_position),CONNECT_ONE_SHOT)
			var sprites := magic.sprites()
			if sprites!=null: sprites.follow(bolt,root_of(element),IMPACT_ROOT % element,release.heading)
			# Its launch at the hand, only for a bolt that really leaves (Codex 2026-10-23).
			var ground_at := func(at: Vector3) -> float:
				return sprites.ground_at(at,GROUND_ABOVE_M,BoltLaunchFx.GROUND_BELOW_M) if sprites!=null else NAN
			magic.fx.bolt_launch(int(cast.id),element,release.from,release.heading,ground_at)
			var figure: Variant = magic.tool.app.player.get("figure")
			if figure is PlayerFigure: (figure as PlayerFigure).recoil(release.heading)
			shake(magic,release.from)
			return
	magic.fx.bolt_cancel(int(cast.id))

## The pool's bolts, hidden and still, under the tool's world (again after a
## world change freed them).
func _fill_pool(magic: RiftToolMagic) -> void:
	magic.bolts = magic.bolts.filter(func(bolt: MobProjectile) -> bool: return is_instance_valid(bolt))
	if magic.tool.world==null or bolt_spec()==null: return
	while magic.bolts.size()<POOL:
		var fresh := MobProjectile.made(bolt_spec())
		fresh.name = "ElementBolt"
		fresh.top_level = true
		magic.tool.world.add_child(fresh)
		fresh.visible = false
		fresh.set_physics_process(false)
		magic.bolts.append(fresh)
