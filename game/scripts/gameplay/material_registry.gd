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
## A4 (user decision 2026-09-27) appends the ten building blocks of the icon
## library and the rift essence (a rare magic ingredient, never built); A4.5
## (user 2026-09-28) appends fibre (from grass and plants, for rope ladders).
## Fragment mobs (user 2026-09-29) append basalt (the Glutkaefer's matter and
## the ash-field ground) and the three rare element ingredients they drop.
## Caves (user 2026-10-10) append the four ores of their veins (CaveFinds):
## ingredients for now, what they fuse into is decided later.
## Cave creatures (user 2026-10-10) append the Glimmfalter's glow dust and the
## Hohlspinne's spider silk, ingredients too. The cave wardens (user
## 2026-10-16) append their Wirbelkern, one per element, in Entity's order
## (ElementalDrops.CORE): ingredients whose use is decided later.
## The build rework (A4.8 part 8, user 2026-10-18, build-rework.md §2.13)
## appends a block per ore, buildable: the copper, iron and silver block
## from two of their ore each, the Dämmerstein from Dämmererz and crystal
## stone. The fish (F6, user 2026-10-26/27) append their bones and a scale
## per element, in Entity's order (FishVitals): ingredients whose use is
## decided later.
const IDS := ["","earth","stone","sand","snow","wood","water","glass","clay","ice","brick",
	"planks","birch_planks","dark_planks","cobblestone","stone_brick","sandstone","crystal_grass","crystal_stone",
	"ember_stone","obsidian","essence","fibre","basalt","glimmer_shard","frost_down","sediment_core",
	"copper","iron","silver","dusk_ore","glow_dust","spider_silk",
	"whirl_core_nature","whirl_core_earth","whirl_core_water","whirl_core_flame","whirl_core_frost",
	"whirl_core_sun","whirl_core_moon","whirl_core_star",
	"copper_block","iron_block","silver_block","dusk_stone",
	"fish_bone","scale_nature","scale_earth","scale_water","scale_flame","scale_frost",
	"scale_sun","scale_moon","scale_star"]
## Materials that can be built into terrain columns (water, essence and the
## fragment ingredients are ingredients).
const BUILDABLE := ["earth","stone","sand","snow","wood","glass","clay","ice","brick",
	"planks","birch_planks","dark_planks","cobblestone","stone_brick","sandstone","crystal_grass","crystal_stone",
	"ember_stone","obsidian","basalt","copper_block","iron_block","silver_block","dusk_stone"]
## Every material the dissolving of natural ground can teach.
const BASE := ["earth","stone","sand","snow","wood","water"]
## Blocks that cast light (A4.8 part 8, the Dämmerstein's veins, user
## 2026-10-23): a cluster of them touching (GlowClusters) is lit by one light
## and is a light island like a lamp (user 2026-10-24). How strongly their
## look glows is MaterialLooks.GLOWS.
const LIGHT_CASTING := ["dusk_stone"]
## HUD/icon colours (placeholder until the material look is final).
const COLOURS := {"earth":Color("7e583a"),"stone":Color("8a8e96"),"sand":Color("d2b87e"),"snow":Color("e6ecf6"),
	"wood":Color("8c5c34"),"water":Color("4f8fd0"),"glass":Color("96dce6"),"clay":Color("be6a46"),"ice":Color("96c8f0"),
	"brick":Color("a04234"),"planks":Color("925f36"),"birch_planks":Color("cebc96"),"dark_planks":Color("48301f"),
	"cobblestone":Color("767a84"),"stone_brick":Color("7e828c"),"sandstone":Color("d6b278"),"crystal_grass":Color("5c9646"),
	"crystal_stone":Color("76a0b0"),"ember_stone":Color("6e4a3c"),"obsidian":Color("2a2040"),"essence":Color("3fc9b8"),
	"fibre":Color("b8a468"),"basalt":Color("3a3c44"),"glimmer_shard":Color("ff9a3c"),"frost_down":Color("bfe8ff"),
	"sediment_core":Color("a88a5c"),"copper":Color("c8743a"),"iron":Color("8a6a5e"),"silver":Color("b4c0d2"),
	"dusk_ore":Color("8a5cd8"),"glow_dust":Color("faecbe"),"spider_silk":Color("e8dec4"),
	"whirl_core_nature":Color("78c460"),"whirl_core_earth":Color("b08a5a"),"whirl_core_water":Color("4a9ad6"),
	"whirl_core_flame":Color("e8704a"),"whirl_core_frost":Color("9ad6ec"),"whirl_core_sun":Color("f5bc45"),
	"whirl_core_moon":Color("cfd0ea"),"whirl_core_star":Color("e6d2ff"),
	"copper_block":Color("d07a40"),"iron_block":Color("6e7078"),"silver_block":Color("c6d0de"),"dusk_stone":Color("5a3e94"),
	"fish_bone":Color("e4dcc8"),"scale_nature":Color("78c460"),"scale_earth":Color("b08a5a"),"scale_water":Color("4a9ad6"),
	"scale_flame":Color("e8704a"),"scale_frost":Color("9ad6ec"),"scale_sun":Color("f5bc45"),"scale_moon":Color("cfd0ea"),
	"scale_star":Color("e6d2ff")}
const BIOME_MATERIAL := {"grass":"earth","grove":"earth","forest":"earth","swamp":"earth","magic":"earth",
	"stone":"stone","desert":"sand","beach":"sand","snow":"snow","water":"sand","ice":"snow","ash":"basalt"}
## Natural ground keeps its biome material this many 0.25 m steps deep.
const NATURAL_DEPTH := 4
## Element ingredients of fusion are namespaced "element:<Entity element
## id>" (the material "water" and the element "water" must never mix); every
## base element is offered and any player may use any (user decision).
const ELEMENT_PREFIX := "element:"
## Fusion recipes (order-independent pairs), keyed by recipe id; several
## recipes may make the same `result`. `amounts` per material ingredient; an
## element ingredient costs one fusion energy unit per result (2 -> 1).
## `yield` (default 1) results per step: a rare fragment ingredient turns
## four units of its partner into four results (user 2026-09-29).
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
	# A4 building blocks (user decision 2026-09-27), all 2 -> 1.
	"planks":{"result":"planks","pair":["wood","wood"],"amounts":{"wood":2},"element":false},
	"birch_planks":{"result":"birch_planks","pair":["planks","element:nature"],"amounts":{"planks":2},"element":true},
	"dark_planks":{"result":"dark_planks","pair":["planks","element:flame"],"amounts":{"planks":2},"element":true},
	"cobblestone":{"result":"cobblestone","pair":["stone","stone"],"amounts":{"stone":2},"element":false},
	"stone_brick":{"result":"stone_brick","pair":["cobblestone","element:earth"],"amounts":{"cobblestone":2},"element":true},
	"sandstone":{"result":"sandstone","pair":["sand","stone"],"amounts":{"sand":1,"stone":1},"element":false},
	"crystal_grass":{"result":"crystal_grass","pair":["earth","element:nature"],"amounts":{"earth":2},"element":true},
	"crystal_stone":{"result":"crystal_stone","pair":["stone","glass"],"amounts":{"stone":1,"glass":1},"element":false},
	"ember_stone":{"result":"ember_stone","pair":["stone","element:flame"],"amounts":{"stone":2},"element":true},
	"obsidian":{"result":"obsidian","pair":["ember_stone","water"],"amounts":{"ember_stone":1,"water":1},"element":false},
	# Fragment ingredients (user decision 2026-09-29): 1 ingredient + 4 partner -> 4 results.
	"obsidian_glimmer":{"result":"obsidian","pair":["glimmer_shard","basalt"],"amounts":{"glimmer_shard":1,"basalt":4},"element":false,"yield":4},
	"crystal_frost":{"result":"crystal_stone","pair":["frost_down","water"],"amounts":{"frost_down":1,"water":4},"element":false,"yield":4},
	"sandstone_sediment":{"result":"sandstone","pair":["sediment_core","sand"],"amounts":{"sediment_core":1,"sand":4},"element":false,"yield":4},
	# Ore blocks (A4.8 part 8, user 2026-10-18), all 2 -> 1.
	"copper_block":{"result":"copper_block","pair":["copper","copper"],"amounts":{"copper":2},"element":false},
	"iron_block":{"result":"iron_block","pair":["iron","iron"],"amounts":{"iron":2},"element":false},
	"silver_block":{"result":"silver_block","pair":["silver","silver"],"amounts":{"silver":2},"element":false},
	"dusk_stone":{"result":"dusk_stone","pair":["dusk_ore","crystal_stone"],"amounts":{"dusk_ore":1,"crystal_stone":1},"element":false},
}
## Fragment mob drops (user 2026-09-29, "scarce"): their matter, DROP_AMOUNT
## units (inclusive range), and one ingredient with DROP_INGREDIENT_CHANCE.
const DROP_AMOUNT := [2,5]
const DROP_INGREDIENT_CHANCE := 0.08
## Rift essence (A4): natural ground of the magic biome yields one essence
## per ESSENCE_EVERY dissolved steps (deterministic per column and step), a
## rift remnant ESSENCE_REMNANT[0]..[1], a defeated Slime ESSENCE_SLIME.
const ESSENCE_EVERY := 20
const ESSENCE_REMNANT := [3,5]
const ESSENCE_SLIME := 1
## Tool shapes (rift tool templates): open from the start / discoverable.
## "swap" (A4.5 QOL): re-material the top steps in place.
const OPEN_SHAPES := ["free","level","swap"]
## Special furniture (A4.5, user 2026-09-28): taught by shape splinters (in
## rift remnants and as rare splinter finds of their own), with discovery XP.
const SPECIAL_PIECES := ["crystal_lamp","rift_shelf"]
const DISCOVERABLE_SHAPES := ["wall","pillar","stairs","ramp"]
## XP per discovery (user decision 2026-09-26).
const XP := {"material":25,"shape":40,"recipe":60,"find":20}

## True when dissolving the natural step `step` of `column` in `biome` also
## yields one rift essence (magic biome only, about 1 in ESSENCE_EVERY).
static func natural_essence(biome: String, column: Vector2i, step: int) -> bool:
	return biome=="magic" and posmod(hash(Vector3i(column.x,step,column.y)),ESSENCE_EVERY)==0

## Essence a rift remnant holds (deterministic from its seed).
static func remnant_essence(seed: int) -> int:
	return int(ESSENCE_REMNANT[0])+posmod(seed,int(ESSENCE_REMNANT[1])-int(ESSENCE_REMNANT[0])+1)

static func index_of(id: String) -> int:
	return IDS.find(id) if not id.is_empty() else NONE

static func id_of(index: int) -> String:
	return IDS[index] if index>0 and index<IDS.size() else ""

static func valid(id: String) -> bool:
	return not id.is_empty() and id in IDS

static func buildable(id: String) -> bool:
	return id in BUILDABLE

static func casts_light(id: String) -> bool:
	return id in LIGHT_CASTING

## Material of a natural-ground step at `step` (the step spanning step-1..step)
## for a column whose natural surface is `surface` in `biome`.
static func natural(biome: String, surface: int, step: int) -> String:
	if step<=surface-NATURAL_DEPTH: return "stone"
	return BIOME_MATERIAL.get(biome,"earth")

## Matter a dissolved prop yields: {material: amount}. Grass and plants give
## fibre, bushes a little besides their wood (A4.5, user 2026-09-28); a rock
## gives stone, or its own `matter` (basalt columns, user 2026-10-04).
static func prop_yield(prop: Dictionary) -> Dictionary:
	match str(prop.get("category","")):
		"tree": return {"wood":12}
		"bush": return {"wood":3,"fibre":1}
		"plant": return {"fibre":2}
		"prop": return {"wood":4}
		"rock":
			var footprint: Vector2 = prop.get("footprint",Vector2.ZERO)
			var matter := str(prop.get("matter",""))
			return {(matter if buildable(matter) else "stone"):clampi(roundi(4.0+footprint.x*footprint.y*4.0),4,16)}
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
