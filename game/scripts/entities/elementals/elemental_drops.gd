class_name ElementalDrops
extends RefCounted
## What a slain elemental leaves (user 2026-10-10): always a Wirbelkern of its
## element, 10-14 of its matter (flame: ember stone and basalt mixed), 4-8 ore
## by the rift's tier; rolled from its seed, the same on every host. The
## matter memory is credited what it knows; the rest is listed, not credited.

const CORE := "whirl_core_%s"
const MATTER := {"earth":["stone"],"flame":["ember_stone","basalt"]}
const MATTER_RANGE := [10,14]
## The ore by the rift's tier (user 2026-10-16: a warden stands in medium and
## hard caves only).
const ORE := {"medium":"silver","hard":"dusk_ore"}
const ORE_RANGE := [4,8]

## What an elemental of `of_element` guarding a rift of `rift_tier` leaves;
## `roll_seed` makes it the same on every host.
static func of(of_element: String, rift_tier: String, roll_seed: int) -> Dictionary:
	var random := RandomNumberGenerator.new()
	random.seed = roll_seed
	var gains := {CORE % of_element:1}
	# Its matter in equal shares (the first kinds take what is left over).
	var kinds: Array = MATTER[of_element]
	var matter := random.randi_range(int(MATTER_RANGE[0]),int(MATTER_RANGE[1]))
	for index in range(kinds.size()):
		gains[str(kinds[index])] = matter/kinds.size()+int(index<matter%kinds.size())
	var ore := random.randi_range(int(ORE_RANGE[0]),int(ORE_RANGE[1]))
	if ORE.has(rift_tier): gains[str(ORE[rift_tier])] = ore
	return gains

## Credits `player` with what of `gains` the matter memory knows, through the
## authority of the world `by` stands in (none without one).
static func credit(by: Node, player: Node, gains: Dictionary) -> void:
	var known := {}
	for id: String in gains:
		if id in MaterialRegistry.IDS: known[id] = gains[id]
	var impacts := WorldImpacts.of(by)
	if impacts!=null and impacts.authority!=null and is_instance_valid(player) and not known.is_empty(): impacts.authority.credit_matter(str(player.actor_id),known)
