class_name BoltSpell
extends InstantSpell
## A bolt (the element bolt, spells.md §2): a fast single projectile of the
## cast's element, flown by an ElementBolt from the caster's pool. Its look is
## the element's core, a runtime export of its own: without it the spell is
## refused (art fails closed); its library is asked for ahead, owned by the
## caster's tool, and a bolt flies only once it is loaded and one of the pool
## is free. The pool is made when the spell is first prepared, never at a
## contact frame (spells.md §7.1). Its launch burst, aura, trail puffs, impact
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
## Its sounds per element: leaving the hand (its whoosh and, under it, its
## muzzle bang; spells improvement plan, package 4a) and breaking.
const CAST_SOUND := "sfx_spl_bolt_%s_cast"
const MUZZLE_SOUND := "sfx_spl_bolt_%s_muzzle"
const HIT_SOUND := "sfx_spl_bolt_%s_hit"

## The ground probe under a level bolt's predicted stop (m).
const GROUND_ABOVE_M := 0.05
const GROUND_BELOW_M := 3.0

func tracks_release_aim() -> bool:
	return true

func has_impact_preview() -> bool:
	return true

func impact_point(queries: SpellQueries, from: Vector3, _target: Vector3, heading: Vector3, _share: float) -> Variant:
	if queries==null: return null
	var to := queries.bolt_end(from,heading,spec)
	var ground := queries.ground_under(to,GROUND_ABOVE_M,GROUND_BELOW_M)
	return Vector3(to.x,ground,to.z) if is_finite(ground) else null

func blocked(_magic: RiftToolMagic, element: String) -> String:
	return "" if ElementBolt.available(spec.element_for(element)) else DuskrootLocale.t("SPELL_NO_ART")

func ready(magic: RiftToolMagic, element: String) -> bool:
	return unready(magic,element).is_empty()

func unready(magic: RiftToolMagic, element: String) -> String:
	if magic.bolts.is_empty() or not magic.library_ready(LIBRARY_ROLE,ElementBolt.root_of(spec.element_for(element))): return UNREADY_LOADING
	return "" if magic.bolts.any(func(bolt: ElementBolt) -> bool: return is_instance_valid(bolt) and not bolt.visible) else UNREADY_IN_FLIGHT

func prepare(magic: RiftToolMagic, element: String) -> void:
	var element_id := spec.element_for(element)
	if not ElementBolt.available(element_id): return
	if magic.bolts.size()<POOL or not is_instance_valid(magic.bolts[0]): _fill_pool(magic)
	magic.own_library(LIBRARY_ROLE,ElementBolt.root_of(element_id))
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
	for bolt: ElementBolt in magic.bolts:
		if is_instance_valid(bolt) and not bolt.visible:
			var element := str(release.element)
			bolt.fire(magic.tool.app.player,release.from,release.heading,spec,element)
			sound(magic,StringName(CAST_SOUND % element),release.from)
			sound(magic,StringName(MUZZLE_SOUND % element),release.from)
			bolt.retired.connect(func(which: ElementBolt) -> void: sound(magic,StringName(HIT_SOUND % element),which.global_position),CONNECT_ONE_SHOT)
			var sprites := magic.sprites()
			if sprites!=null: sprites.follow(bolt,ElementBolt.root_of(element),IMPACT_ROOT % element,release.heading)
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
	magic.bolts = magic.bolts.filter(func(bolt: ElementBolt) -> bool: return is_instance_valid(bolt))
	if magic.tool.world==null: return
	while magic.bolts.size()<POOL:
		var fresh := ElementBolt.new()
		fresh.name = "ElementBolt"
		fresh.top_level = true
		magic.tool.world.add_child(fresh)
		fresh.visible = false
		fresh.set_physics_process(false)
		magic.bolts.append(fresh)
