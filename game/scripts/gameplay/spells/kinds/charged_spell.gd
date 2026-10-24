class_name ChargedSpell
extends Spell
## A spell held to charge and released (spells.md §2): nothing is paid at its
## start; while it is held lightning crackles at the hands; letting go plays
## the release clip, and the release pays by the share it was charged
## (min_share at least: an early release is a weaker shot, user 2026-10-16)
## and starts its cooldown. Subclass: LineSpell.

func start_cost(_pool_max: float) -> float:
	return 0.0

func cools_at_start() -> bool:
	return false

func settle_release(spells: SpellAuthority, world: DuskrootWorld, actor: String, cast: Dictionary, release: Dictionary) -> String:
	var share := spec.charge_share(float(cast.held))
	var vitals := world.player_vitals(actor)
	if vitals==null or not world.spend_rift_energy(actor,spec.full_cost(vitals.rift_energy_max)*share): return SpellAuthority.REFUSED_ENERGY
	release["share"] = share
	spells.cool(actor,spec)
	return ""

func hold_frame(magic: RiftToolMagic, cast: Dictionary, _delta: float) -> void:
	var spells := magic.authority()
	if spells==null: return
	magic.fx.charge(magic.body().hand_point(),spec.charge_share(spells.held(magic.tool.actor())),str(cast.element))

func ended(magic: RiftToolMagic, _cast: Dictionary, _how: End) -> void:
	magic.fx.end_charge()
