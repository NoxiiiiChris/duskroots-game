class_name PlayerEntity
extends RefCounted
## World-scoped player Entity (ENTITY-002): identity, level 1-100, XP,
## faction, primary element and revision, persisted in the save next to the
## player's vitals. The element drives the accent palette and the HUD; the
## black body never changes. Only the world authority mutates it.

const ARCHETYPE := "duskroot_player"
const FACTION := "duskroot"
const COMPONENTS := ["vitals","progression","element","faction","presentation","persistence"]
const DEFAULT_ELEMENT := "nature"

## New player record. `element` must be one of the five base elements.
static func create(player_id: String, element: String, origin: String = "new") -> Entity:
	if not Entity.valid_id(player_id) or not element in Entity.BASE_ELEMENTS or not origin in Entity.ORIGINS: return null
	var entity := Entity.new()
	entity.entity_id = "player:"+player_id
	entity.archetype_id = ARCHETYPE
	entity.primary_element = element
	entity.faction_id = FACTION
	entity.origin = origin
	entity.enabled_components.assign(COMPONENTS)
	return entity

## Validates a stored player record beyond the generic Entity rules.
static func valid_data(value: Variant, player_id: String) -> bool:
	if not Entity.valid_data(value): return false
	if value.entity_id!="player:"+player_id or value.archetype_id!=ARCHETYPE or value.faction_id!=FACTION: return false
	return "progression" in value.enabled_components and "element" in value.enabled_components

## Element choice at the start of a new game: only a fresh level-1 record.
static func choose_element(entity: Entity, element: String) -> bool:
	if entity==null or not element in Entity.BASE_ELEMENTS: return false
	if entity.level!=1 or entity.xp!=0 or entity.origin!="new": return false
	if entity.primary_element==element: return true
	entity.primary_element = element
	entity._touch()
	return true

## Evolution to a special element: only through an unlocked recipe.
static func evolve(entity: Entity, element: String) -> bool:
	if entity==null or not element in Entity.SPECIAL_ELEMENTS: return false
	if not ElementMatrix.can_evolve(entity.primary_element,element,entity.level): return false
	entity.primary_element = element
	entity._touch()
	return true

## HUD projection: read-only values for presentation.
static func projection(entity: Entity) -> Dictionary:
	if entity==null: return {}
	return {"level":entity.level,"xp":entity.xp,"xp_next":Entity.xp_to_next(entity.level),
		"element":entity.primary_element,"palette":ElementMatrix.palette(entity.primary_element),"revision":entity.entity_revision}
