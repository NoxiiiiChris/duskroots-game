class_name BoltSpell
extends InstantSpell
## A bolt (the element bolt, spells.md §2): a fast single projectile of the
## cast's element, a thing flung of the spec `element_bolt` (game/data/
## projectiles; creature-architecture.md 7) from the caster's pool. Its look is
## the element's core, a runtime export of its own: without it the spell is
## refused (art fails closed); its library is asked for ahead, owned by the
## caster's tool, and a bolt flies only once it is loaded and one of the pool
## is free. The pool is made when the spell is first prepared, never at a
## contact frame (spells.md §7.1). Its launch burst, aura, trail puffs, impact
## and ground mark (package 3, user 2026-10-17) are SpellSprites' clips of its
## own library and of the element's impact library, asked for beside it.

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

## The shot of a bolt `spell` cast by `by` from `from` along `heading` in
## `cast_element`: the spell's speed, range, reach, height, damage, riders
## and push (spells.md §2, SpellSpec).
static func launch_for(spell: SpellSpec, by: Node3D, from: Vector3, heading: Vector3, cast_element: String) -> ProjectileLaunch:
	var none: Array[Vector3] = []
	var shot := ProjectileLaunch.make(BOLT_SPEC,by,from,none,spell.value("damage"),spell.riders_for(cast_element),spell.id,1.0)
	shot.element = cast_element
	shot.heading = heading
	shot.range_m = spell.value("range_m")
	shot.speed = spell.value("speed_mps")
	shot.hit_reach = spell.value("hit_reach_m")
	shot.hit_height = spell.value("hit_height_m")
	shot.push = spell.push_for(cast_element)
	return shot

func blocked(_magic: RiftToolMagic, element: String) -> String:
	return "" if available(spec.element_for(element)) else DuskrootLocale.t("SPELL_NO_ART")

func ready(magic: RiftToolMagic, element: String) -> bool:
	if not magic.library_ready(LIBRARY_ROLE,root_of(spec.element_for(element))): return false
	return magic.bolts.any(func(bolt: MobProjectile) -> bool: return is_instance_valid(bolt) and not bolt.visible)

func prepare(magic: RiftToolMagic, element: String) -> void:
	var element_id := spec.element_for(element)
	if not available(element_id): return
	if magic.bolts.size()<POOL or not is_instance_valid(magic.bolts[0]): _fill_pool(magic)
	magic.own_library(LIBRARY_ROLE,root_of(element_id))
	magic.own_library(IMPACT_ROLE,IMPACT_ROOT % element_id)

func release(magic: RiftToolMagic, _cast: Dictionary, release: Dictionary) -> void:
	for bolt: MobProjectile in magic.bolts:
		if is_instance_valid(bolt) and not bolt.visible:
			var element := str(release.element)
			bolt.fly(launch_for(spec,magic.tool.app.player,release.from,release.heading,element))
			var sprites := magic.sprites()
			if sprites!=null: sprites.follow(bolt,root_of(element),IMPACT_ROOT % element,release.heading)
			return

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
