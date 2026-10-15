class_name Entity
extends RefCounted
## Shared Entity record (Documentation/domains/entities/entity-contract.md).
## Runtime nodes hold an Entity; gameplay reads and changes state only
## through it. Composition, not deep node inheritance: behaviour is switched
## on by `enabled_components`. IDs and revisions are stable domain values,
## never Node instance IDs or transforms.

## The eight forces of the Ancients (user decision 2026-09-26,
## Documentation/domains/narrative-and-cultures/ancients.md): five
## terrestrial base elements a character can start with, three celestial
## ones reached only through evolution and extremely rare.
const BASE_ELEMENTS := ["nature","earth","water","flame","frost"]
const SPECIAL_ELEMENTS := ["sun","moon","star"]
## Retired element ids -> their replacement, applied when older saves load
## (storm became water; light and shadow were removed and fall back to the
## default element).
const LEGACY_ELEMENTS := {"storm":"water","light":"nature","shadow":"nature"}
const ELEMENT_TINTS := {
	"nature":Color("78c460"),"earth":Color("b08a5a"),"water":Color("4a9ad6"),
	"flame":Color("e8704a"),"frost":Color("9ad6ec"),
	"sun":Color("f5bc45"),"moon":Color("cfd0ea"),"star":Color("e6d2ff")}
const MIN_LEVEL := 1
const MAX_LEVEL := 100
const MAX_COUNTER := 2147483647
const GROWTH_PROFILE_VERSION := 1
const LIFECYCLE := ["active","sleeping","defeated","removed"]
const ORIGINS := ["new","spawned","migrated","tamed","unique"]
const COMPONENTS := ["vitals","progression","element","faction","perception","fsm","navigation","combat",
	"interaction","spawn","presentation","persistence","companion"]
const FIELDS := ["entity_id","archetype_id","entity_revision","level","xp","growth_profile_version","primary_element",
	"secondary_affinities","faction_id","relationship_tags","lifecycle_state","origin","enabled_components"]
const MAX_TAGS := 16

var entity_id := ""
var archetype_id := ""
var entity_revision := 0
var level := 1
var xp := 0
var growth_profile_version := GROWTH_PROFILE_VERSION
var primary_element := "nature"
var secondary_affinities: Array[String] = []
var faction_id := "wild"
var relationship_tags: Array[String] = []
var lifecycle_state := "active"
var origin := "new"
var enabled_components: Array[String] = []
## Transient combat state (vitals component of mobs); not part of the record.
var health := 1.0
var health_max := 1.0
## Transient: a creature that is never defeated (EnduringVitals): with no
## health left it is exhausted, not defeated, and takes no more damage.
var enduring := false
## The entity lost `amount` health to `element` (`steady`: damage over time,
## as in lava), for whoever shows it (DamageNumbers).
signal damaged(amount: float, element: String, steady: bool)

## Mob-style factory kept for existing callers (Slime): vitals + element.
static func create(id: String, archetype: String, entity_level: int, element: String, faction: String, max_health: float) -> Entity:
	if not valid_id(id) or not valid_id(archetype) or not element in all_elements(): return null
	if not is_finite(max_health) or max_health<=0.0 or not FactionMatrix.known(faction): return null
	var entity := Entity.new()
	entity.entity_id = id
	entity.archetype_id = archetype
	entity.level = clampi(entity_level,MIN_LEVEL,MAX_LEVEL)
	entity.primary_element = element
	entity.faction_id = faction
	entity.origin = "spawned"
	entity.enabled_components.assign(["vitals","element","faction","combat"])
	entity.health_max = max_health
	entity.health = max_health
	return entity

static func all_elements() -> Array:
	return BASE_ELEMENTS+SPECIAL_ELEMENTS

## Current id for a stored element id (retired ids map to their replacement).
static func current_element(element: Variant) -> Variant:
	return LEGACY_ELEMENTS.get(element,element) if element is String else element

static func valid_id(value: Variant) -> bool:
	if not value is String or value.is_empty() or value.length()>64: return false
	for character: String in value:
		if not character.to_lower() in "abcdefghijklmnopqrstuvwxyz0123456789_-:./#,@": return false
	return true

func has_component(component: String) -> bool:
	return component in enabled_components

func alive() -> bool:
	return (health>0.0 or enduring) and lifecycle_state!="defeated" and lifecycle_state!="removed"

## An enduring creature with no health left (it recovers, EnduringVitals).
func exhausted() -> bool:
	return enduring and health<=0.0 and alive()

func _touch() -> void:
	if entity_revision<MAX_COUNTER: entity_revision += 1

## Returns true when this hit defeated the entity (never an enduring one).
func damage(amount: float, element: String = "", steady: bool = false) -> bool:
	if not alive() or exhausted() or not is_finite(amount) or amount<=0.0: return false
	health = maxf(0.0,health-amount)
	_touch()
	if health<=0.0 and not enduring: lifecycle_state = "defeated"
	damaged.emit(amount,element,steady)
	return not alive()

## Gives back up to `amount` health, never above the maximum; returns what
## it gave. Health is transient, so the record's revision stays.
func heal(amount: float) -> float:
	if not alive() or not is_finite(amount) or amount<=0.0: return 0.0
	var given := minf(amount,health_max-health)
	if given<=0.0: return 0.0
	health += given
	return given

# --- Progression -------------------------------------------------------

## XP needed to advance from `from_level` to the next level (growth profile 1).
static func xp_to_next(from_level: int) -> int:
	if from_level>=MAX_LEVEL: return 0
	return int(round(40.0*pow(float(clampi(from_level,MIN_LEVEL,MAX_LEVEL)),1.6)))

## Adds XP when progression is enabled; returns the number of levels gained.
func add_xp(amount: int) -> int:
	if not has_component("progression") or amount<=0 or not alive(): return 0
	var gained := 0
	xp = mini(xp+amount,MAX_COUNTER)
	while level<MAX_LEVEL and xp>=xp_to_next(level):
		xp -= xp_to_next(level)
		level += 1
		gained += 1
	if level>=MAX_LEVEL: xp = 0
	_touch()
	return gained

# --- Lifecycle -----------------------------------------------------------

## Unloaded entities sleep: no simulation, state kept for restore.
func sleep() -> Dictionary:
	if lifecycle_state=="active": lifecycle_state = "sleeping"
	return as_data()

func wake() -> bool:
	if lifecycle_state!="sleeping": return false
	lifecycle_state = "active"
	return true

# --- Persistence -----------------------------------------------------------

func as_data() -> Dictionary:
	return {"entity_id":entity_id,"archetype_id":archetype_id,"entity_revision":entity_revision,"level":level,"xp":xp,
		"growth_profile_version":growth_profile_version,"primary_element":primary_element,
		"secondary_affinities":secondary_affinities.duplicate(),"faction_id":faction_id,
		"relationship_tags":relationship_tags.duplicate(),"lifecycle_state":lifecycle_state,"origin":origin,
		"enabled_components":enabled_components.duplicate()}

static func valid_data(value: Variant) -> bool:
	if not value is Dictionary or value.size()!=FIELDS.size() or not value.has_all(FIELDS): return false
	if not valid_id(value.entity_id) or not valid_id(value.archetype_id): return false
	if not _whole(value.entity_revision,0,MAX_COUNTER) or not _whole(value.level,MIN_LEVEL,MAX_LEVEL): return false
	if not _whole(value.xp,0,MAX_COUNTER) or not _whole(value.growth_profile_version,1,GROWTH_PROFILE_VERSION): return false
	if int(value.level)<MAX_LEVEL and int(value.xp)>=xp_to_next(int(value.level)): return false
	if not value.primary_element in all_elements() or not FactionMatrix.known(value.faction_id): return false
	if not value.lifecycle_state in LIFECYCLE or not value.origin in ORIGINS: return false
	if not _strings(value.secondary_affinities,all_elements(),3) or value.primary_element in value.secondary_affinities: return false
	if not _strings(value.relationship_tags,[],MAX_TAGS) or not _strings(value.enabled_components,COMPONENTS,COMPONENTS.size()): return false
	return true

static func from_data(value: Variant) -> Entity:
	if not valid_data(value): return null
	var entity := Entity.new()
	entity._apply(value)
	return entity

func _apply(value: Dictionary) -> void:
	entity_id = value.entity_id
	archetype_id = value.archetype_id
	entity_revision = int(value.entity_revision)
	level = int(value.level)
	xp = int(value.xp)
	growth_profile_version = int(value.growth_profile_version)
	primary_element = value.primary_element
	secondary_affinities.assign(value.secondary_affinities)
	faction_id = value.faction_id
	relationship_tags.assign(value.relationship_tags)
	lifecycle_state = value.lifecycle_state
	origin = value.origin
	enabled_components.assign(value.enabled_components)

static func _whole(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)==floor(float(value)) and value>=low and value<=high

## Unique strings from `allowed` (any safe id when empty), at most `limit`.
static func _strings(value: Variant, allowed: Array, limit: int) -> bool:
	if not value is Array or value.size()>limit: return false
	var seen := {}
	for item: Variant in value:
		if not item is String or seen.has(item): return false
		if allowed.is_empty() and not valid_id(item): return false
		if not allowed.is_empty() and not item in allowed: return false
		seen[item] = true
	return true
