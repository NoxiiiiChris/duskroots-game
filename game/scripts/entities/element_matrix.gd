class_name ElementMatrix
extends RefCounted
## Versioned element data (entity contract): strengths and weaknesses, the
## accent palette each element gives a character, and evolution recipes.
## Gameplay state selects shader/palette parameters from here; shaders and
## colours never infer or change an element.

const VERSION := 1
const STRONG := 1.5
const WEAK := 0.75
## attacker -> elements it is strong against. Base cycle flame > nature >
## storm > frost > flame; light and shadow counter each other.
const STRONG_AGAINST := {
	"flame":["nature"],"nature":["storm"],"storm":["frost"],"frost":["flame"],
	"light":["shadow"],"shadow":["light"],
	"sun":["shadow","frost"],"moon":["light","flame"],"star":["storm","nature"],
}
## Character accent palette per element: crack/glow colour, rift light and
## HUD accent. The body stays black; only these accents change.
const PALETTES := {
	"shadow":{"glow":Color("b39cff"),"light":Color("8f78e6"),"hud":Color("9c86e8")},
	"light":{"glow":Color("fff4c8"),"light":Color("ffe9a0"),"hud":Color("f2e2a6")},
	"flame":{"glow":Color("ffab6e"),"light":Color("ff8a4a"),"hud":Color("f08a5a")},
	"frost":{"glow":Color("bdf0ff"),"light":Color("8fdcff"),"hud":Color("9ad6ec")},
	"storm":{"glow":Color("aab8ff"),"light":Color("8494f2"),"hud":Color("8f9cf0")},
	"nature":{"glow":Color("b8f0a0"),"light":Color("8fdc72"),"hud":Color("86c96c")},
	"sun":{"glow":Color("ffd978"),"light":Color("f5bc45"),"hud":Color("f0c050")},
	"moon":{"glow":Color("e4e6ff"),"light":Color("cfd0ea"),"hud":Color("cfd0ea")},
	"star":{"glow":Color("f2e4ff"),"light":Color("e6d2ff"),"hud":Color("dcc8f8")},
}
## Subtle ambient particles per element (group, colour) for characters.
const PARTICLES := {
	"shadow":Color("6a5a8e"),"light":Color("fff4c8"),"flame":Color("ff9a55"),
	"frost":Color("dff6ff"),"storm":Color("aab8ff"),"nature":Color("9ee07a"),
	"sun":Color("ffd978"),"moon":Color("e4e6ff"),"star":Color("f2e4ff"),
}
## Evolution recipes (version 1): special elements are reached only through
## evolution. No recipe is unlocked yet, so every evolution is refused.
const EVOLUTIONS := {}

static func multiplier(attacker: String, defender: String) -> float:
	if defender in STRONG_AGAINST.get(attacker,[]): return STRONG
	if attacker in STRONG_AGAINST.get(defender,[]): return WEAK
	return 1.0

## Palette for an element; empty for an unknown element (never guessed).
static func palette(element: String) -> Dictionary:
	return PALETTES.get(element,{})

## Whether `from` may evolve into `to` for a character at `level`.
static func can_evolve(from: String, to: String, level: int) -> bool:
	var recipe: Dictionary = EVOLUTIONS.get(from+">"+to,{})
	return not recipe.is_empty() and level>=int(recipe.get("level",Entity.MAX_LEVEL+1))
