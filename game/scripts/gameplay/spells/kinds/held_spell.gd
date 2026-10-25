class_name HeldSpell
extends Spell
## A spell that lasts while it is held and ends when let go (the Rissschild,
## Glutatem): nothing is paid at its start, it pays every second it is held
## (hold_casts_per_pool_s), ends when the pool runs dry or its longest hold
## (max_hold_s) passes, is lowered rather than released, and cools down
## however it ends. Subclasses: ShieldSpell, ConeSpell.

func start_cost(_pool_max: float) -> float:
	return 0.0

func cools_at_start() -> bool:
	return false

func releasable() -> bool:
	return false

func tick_cast(spells: SpellAuthority, world: DuskrootWorld, actor: String, cast: Dictionary, delta: float) -> bool:
	return paid(spells,world,actor,delta) and within_hold(cast)

## This tick of holding is paid for (false: the pool cannot).
func paid(spells: SpellAuthority, world: DuskrootWorld, actor: String, delta: float) -> bool:
	var vitals := world.player_vitals(actor)
	if vitals==null: return false
	return spec.hold_casts_per_pool_s<=0.0 or spells.pay(world,actor,spec.hold_cost_per_s(vitals.rift_energy_max)*delta)

## It is still within its longest hold.
func within_hold(cast: Dictionary) -> bool:
	return spec.value("max_hold_s")<=0.0 or float(cast.held)<spec.value("max_hold_s")

func drop_cast(spells: SpellAuthority, actor: String, cast_id: int) -> void:
	spells.lower(actor,cast_id)

func let_go(magic: RiftToolMagic, cast: Dictionary) -> bool:
	ended(magic,cast,End.LET_GO)
	return true
