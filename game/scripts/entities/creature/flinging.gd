class_name Flinging
extends RefCounted
## The one throw path (creature-architecture.md 7.2/7.3, user 2026-10-17):
## every creature's throw (and the Slime's spit) comes here as a resolved
## ProjectileLaunch. For each target, in order: its ground (the spec's ground
## query; where none is found the target itself), then the projectile made
## from its spec, added under `parent` (the spawner or the director that
## clears it), then launched. A spec without its export throws nothing
## (fails closed, before any ground query). The mob never touches the world
## itself: its spawner calls this.

## Throws `launch` under `parent`, finding the ground in `world`.
static func throw(parent: Node, world: GeneratedWorld, launch: ProjectileLaunch) -> Array[MobProjectile]:
	var made: Array[MobProjectile] = []
	var spec := ProjectileSpec.of(launch.spec_id)
	if spec==null or not spec.available(): return made
	for index in range(launch.targets.size()):
		var target := launch.targets[index]
		var hit := world.terrain_ray(target.x,target.z,RID(),target.y+MobFooting.HEADROOM) if spec.ground_query=="target_headroom" else world.terrain_ray(target.x,target.z)
		var thing := MobProjectile.made(spec,index if launch.form_by_index else 0,launch.element,launch.tint)
		parent.add_child(thing)
		# It goes with the cave view and the Riss-Sog by its thrower's ground (CutawayPieces).
		CutawayPieces.follow(thing,launch.thrower)
		thing.launch(launch.thrower,launch.from,hit.position if not hit.is_empty() else target,launch.amount,launch.status,launch.blow_name,launch.size)
		made.append(thing)
	return made
