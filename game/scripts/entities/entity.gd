class_name Entity
extends RefCounted
## Minimal shared Entity record (Documentation/domains/entities). Runtime nodes
## hold an Entity; gameplay reads and changes state only through it.

const BASE_ELEMENTS := ["shadow","light","flame","frost","storm","nature"]
const SPECIAL_ELEMENTS := ["sun","moon","star"]
const ELEMENT_TINTS := {
	"shadow":Color("6a5a8e"),"light":Color("f2e8b8"),"flame":Color("e8704a"),
	"frost":Color("9ad6ec"),"storm":Color("8494f2"),"nature":Color("78c460"),
	"sun":Color("f5bc45"),"moon":Color("cfd0ea"),"star":Color("e6d2ff")}
const MAX_LEVEL := 100

var entity_id := ""
var archetype_id := ""
var entity_revision := 0
var level := 1
var primary_element := "nature"
var faction_id := "wild"
var health := 1.0
var health_max := 1.0

static func create(id: String, archetype: String, entity_level: int, element: String, faction: String, max_health: float) -> Entity:
	if id.is_empty() or archetype.is_empty() or element not in BASE_ELEMENTS+SPECIAL_ELEMENTS: return null
	if not is_finite(max_health) or max_health<=0.0: return null
	var entity := Entity.new()
	entity.entity_id = id
	entity.archetype_id = archetype
	entity.level = clampi(entity_level,1,MAX_LEVEL)
	entity.primary_element = element
	entity.faction_id = faction
	entity.health_max = max_health
	entity.health = max_health
	return entity

func alive() -> bool:
	return health>0.0

## Returns true when this hit defeated the entity.
func damage(amount: float) -> bool:
	if not alive() or not is_finite(amount) or amount<=0.0: return false
	health = maxf(0.0,health-amount)
	entity_revision += 1
	return not alive()
