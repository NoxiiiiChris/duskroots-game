class_name FactionMatrix
extends RefCounted
## Versioned faction relations (entity contract). Symmetric; unknown pairs
## are neutral. Gameplay asks the matrix, never the presentation.

const VERSION := 1
const FACTIONS := ["duskroot","player_companion","wild","hostile"]
## Relation per unordered pair: "ally", "neutral" or "hostile".
const RELATIONS := {
	"duskroot|player_companion":"ally",
	"duskroot|wild":"neutral",
	"duskroot|hostile":"hostile",
	"player_companion|wild":"neutral",
	"player_companion|hostile":"hostile",
	"hostile|wild":"neutral",
}

static func known(faction: Variant) -> bool:
	return faction is String and faction in FACTIONS

static func relation(a: String, b: String) -> String:
	if not known(a) or not known(b): return "neutral"
	if a==b: return "ally"
	var key := a+"|"+b if a<b else b+"|"+a
	return RELATIONS.get(key,"neutral")

static func hostile(a: String, b: String) -> bool:
	return relation(a,b)=="hostile"
