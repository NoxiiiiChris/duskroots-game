class_name ElementalDrops
extends RefCounted
## What a slain elemental leaves (user 2026-10-10): always a Wirbelkern of its
## element, 10-14 of its matter (flame: ember stone and basalt mixed), 4-8 ore
## by the rift's tier; rolled from its seed, the same on every host. The
## matter memory is credited what it knows; the rest is listed, not credited.
## A cave's warden credits everyone who took part (WardenEncounter), a later
## victory over it by `later`.

const CORE := "whirl_core_%s"
const MATTER := {"earth":["stone"],"flame":["ember_stone","basalt"]}
const MATTER_RANGE := [10,14]
## The ore by the rift's tier (user 2026-10-16: a warden stands in medium and
## hard caves only).
const ORE := {"medium":"silver","hard":"dusk_ore"}
const ORE_RANGE := [4,8]
## A later victory leaves this share of the matter and ore (user 2026-10-24).
const LATER_SHARE := 0.5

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
	var impacts := WorldImpacts.of(by)
	if impacts!=null and impacts.authority!=null and is_instance_valid(player): credit_to(impacts.authority,str(player.actor_id),gains)

## Credits the player `player_id` with what of `gains` the matter memory knows.
static func credit_to(authority: DuskrootWorld, player_id: String, gains: Dictionary) -> void:
	var known := {}
	for id: String in gains:
		if id in MaterialRegistry.IDS: known[id] = gains[id]
	if authority!=null and not known.is_empty(): authority.credit_matter(player_id,known)

## What a later victory over the warden of `of_element` leaves (user
## 2026-10-24): its Wirbelkern whole, half its matter and ore (rounded up).
static func later(gains: Dictionary, of_element: String) -> Dictionary:
	var result := {}
	for id: String in gains:
		result[id] = gains[id] if id==CORE % of_element else ceili(float(gains[id])*LATER_SHARE)
	return result
