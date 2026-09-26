class_name ElementMatrix
extends RefCounted
## Versioned element data (entity contract): strengths and weaknesses, the
## accent palette each element gives a character, and evolution recipes.
## Gameplay state selects shader/palette parameters from here; shaders and
## colours never infer or change an element.

const VERSION := 2
const STRONG := 1.5
const WEAK := 0.75
## attacker -> elements it is strong against (version 2, the eight forces of
## the Ancients, 2026-09-26; first pass, balanced in A6). Each terrestrial
## force beats two and yields to two: flame melts frost and burns nature,
## frost freezes water and nature, earth smothers flame and outlasts frost,
## nature's roots split earth and drink water, water quenches flame and
## erodes earth. Celestial: the visible (sun) reveals the hidden (moon), the
## hidden veils the unknown (star), the unknown lies beyond the visible.
const STRONG_AGAINST := {
	"flame":["frost","nature"],"frost":["water","nature"],"earth":["flame","frost"],
	"nature":["earth","water"],"water":["flame","earth"],
	"sun":["moon","frost"],"moon":["star","water"],"star":["sun","earth"],
}
## Character accent palette per element: crack/glow colour, rift light and
## HUD accent. The body stays black; only these accents change.
const PALETTES := {
	"nature":{"glow":Color("b8f0a0"),"light":Color("8fdc72"),"hud":Color("86c96c")},
	"earth":{"glow":Color("e8c488"),"light":Color("c89a5a"),"hud":Color("c49a62")},
	"water":{"glow":Color("9ad8ff"),"light":Color("5aa6f0"),"hud":Color("5aa6e0")},
	"flame":{"glow":Color("ffab6e"),"light":Color("ff8a4a"),"hud":Color("f08a5a")},
	"frost":{"glow":Color("bdf0ff"),"light":Color("8fdcff"),"hud":Color("9ad6ec")},
	"sun":{"glow":Color("ffd978"),"light":Color("f5bc45"),"hud":Color("f0c050")},
	"moon":{"glow":Color("e4e6ff"),"light":Color("cfd0ea"),"hud":Color("cfd0ea")},
	"star":{"glow":Color("f2e4ff"),"light":Color("e6d2ff"),"hud":Color("dcc8f8")},
}
## Subtle ambient particles per element (group, colour) for characters.
const PARTICLES := {
	"nature":Color("9ee07a"),"earth":Color("c8a070"),"water":Color("8ac8f8"),
	"flame":Color("ff9a55"),"frost":Color("dff6ff"),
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
