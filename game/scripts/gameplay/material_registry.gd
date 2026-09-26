class_name MaterialRegistry
extends RefCounted
## Matter memory materials, fusion recipes and yields (A3, alpha-plan §5.1).
## Plain data, no scene dependencies (runs on a dedicated server). A material
## index is stable forever: it is written into terrain edit region files
## (column layers), so new materials only ever append.
##
## Terrain yields: the natural ground of a column yields its biome material
## down to NATURAL_DEPTH steps (1 m) below the natural surface, stone below
## that. Built layers give back exactly what was built. Props: tree 12 wood,
## bush 3 wood, stump/log 4 wood, rock 4..16 stone by footprint.

const NONE := 0
## A full rift-energy pool dissolves about this many column steps (A2: 150;
## 4x cheaper after the user's A3 test, 2026-09-26).
const DISSOLVE_STEPS_PER_POOL := 600.0
## Fusion with an element ingredient: results per full pool (A3 decision:
## the price of two A2 dissolve steps, ≈ 75 per pool; unchanged by the cut).
const FUSION_RESULTS_PER_POOL := 75.0
## Index -> id; index 0 is "no material".
const IDS := ["","earth","stone","sand","snow","wood","water","glass","clay","ice","brick"]
## Materials that can be built into terrain columns (water is an ingredient).
const BUILDABLE := ["earth","stone","sand","snow","wood","glass","clay","ice","brick"]
## Every material the dissolving of natural ground can teach.
const BASE := ["earth","stone","sand","snow","wood","water"]
## HUD/icon colours (placeholder until the material look is final).
const COLOURS := {"earth":Color("7e583a"),"stone":Color("8a8e96"),"sand":Color("d2b87e"),"snow":Color("e6ecf6"),
	"wood":Color("8c5c34"),"water":Color("4f8fd0"),"glass":Color("96dce6"),"clay":Color("be6a46"),"ice":Color("96c8f0"),
	"brick":Color("a04234")}
const BIOME_MATERIAL := {"grass":"earth","grove":"earth","forest":"earth","swamp":"earth","magic":"earth",
	"stone":"stone","desert":"sand","beach":"sand","snow":"snow","water":"sand","ice":"snow"}
## Natural ground keeps its biome material this many 0.25 m steps deep.
const NATURAL_DEPTH := 4
## Element ingredients of fusion are namespaced "element:<Entity element
## id>" (the material "water" and the element "water" must never mix); every
## base element is offered and any player may use any (user decision).
const ELEMENT_PREFIX := "element:"
## Fusion recipes (order-independent pairs), keyed by recipe id; several
## recipes may make the same `result`. `amounts` per material ingredient; an
## element ingredient costs one fusion energy unit per result (2 -> 1).
const RECIPES := {
	"glass":{"result":"glass","pair":["sand","element:flame"],"amounts":{"sand":2},"element":true},
	"clay":{"result":"clay","pair":["earth","water"],"amounts":{"earth":1,"water":1},"element":false},
	"ice":{"result":"ice","pair":["snow","element:frost"],"amounts":{"snow":2},"element":true},
	"brick":{"result":"brick","pair":["stone","wood"],"amounts":{"stone":1,"wood":1},"element":false},
	# Earth and water elements (user decision 2026-09-26, after the element set changed).
	"stone_pressed":{"result":"stone","pair":["sand","element:earth"],"amounts":{"sand":2},"element":true},
	"brick_fired":{"result":"brick","pair":["clay","element:earth"],"amounts":{"clay":2},"element":true},
	"clay_wet":{"result":"clay","pair":["earth","element:water"],"amounts":{"earth":2},"element":true},
	"ice_frozen":{"result":"ice","pair":["snow","element:water"],"amounts":{"snow":2},"element":true},
}
## Tool shapes (rift tool templates): open from the start / discoverable.
const OPEN_SHAPES := ["free","level"]
const DISCOVERABLE_SHAPES := ["wall","pillar","stairs","ramp"]
## XP per discovery (user decision 2026-09-26).
const XP := {"material":25,"shape":40,"recipe":60,"find":20}

static func index_of(id: String) -> int:
	return IDS.find(id) if not id.is_empty() else NONE

static func id_of(index: int) -> String:
	return IDS[index] if index>0 and index<IDS.size() else ""

static func valid(id: String) -> bool:
	return not id.is_empty() and id in IDS

static func buildable(id: String) -> bool:
	return id in BUILDABLE

## Material of a natural-ground step at `step` (the step spanning step-1..step)
## for a column whose natural surface is `surface` in `biome`.
static func natural(biome: String, surface: int, step: int) -> String:
	if step<=surface-NATURAL_DEPTH: return "stone"
	return BIOME_MATERIAL.get(biome,"earth")

## Matter a dissolved prop yields: {material: amount}; empty for cover plants.
static func prop_yield(prop: Dictionary) -> Dictionary:
	match str(prop.get("category","")):
		"tree": return {"wood":12}
		"bush": return {"wood":3}
		"prop": return {"wood":4}
		"rock":
			var footprint: Vector2 = prop.get("footprint",Vector2.ZERO)
			return {"stone":clampi(roundi(4.0+footprint.x*footprint.y*4.0),4,16)}
	return {}

## Material a recipe makes.
static func result_of(recipe: String) -> String:
	return str(RECIPES.get(recipe,{}).get("result",""))

## Recipe id for an ingredient pair (any order), or "".
static func recipe_for(a: String, b: String) -> String:
	for id: String in RECIPES:
		var pair: Array = RECIPES[id].pair
		if (pair[0]==a and pair[1]==b) or (pair[0]==b and pair[1]==a): return id
	return ""

static func is_element(id: String) -> bool:
	return id.begins_with(ELEMENT_PREFIX) and element_of(id) in Entity.BASE_ELEMENTS

## Entity element id of an element ingredient ("element:flame" -> "flame").
static func element_of(id: String) -> String:
	return id.trim_prefix(ELEMENT_PREFIX)

## Every element ingredient, read from the current base element set.
static func elements() -> Array[String]:
	var result: Array[String] = []
	for element: String in Entity.BASE_ELEMENTS: result.append(ELEMENT_PREFIX+element)
	return result
