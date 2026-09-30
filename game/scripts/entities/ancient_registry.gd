class_name AncientRegistry
extends RefCounted
## Static canon of the eight Ancients (user decision 2026-09-26,
## Documentation/domains/narrative-and-cultures/ancients.md). Data only: the
## Ancients are systemic presences, never enemy Entities with health. The
## Alpha only teases them (traces, the Moosling as Sylvaroth's fragment);
## resonance, manifestations and dungeons follow after the alpha release.

const VERSION := 1
const TERRESTRIAL := "terrestrial"
const CELESTIAL := "celestial"
## id -> force (an Entity element id), category, English title, principle,
## and the archetypes that carry a fragment of its essence.
const ANCIENTS := {
	"sylvaroth":{"force":"nature","category":TERRESTRIAL,"title":"The Warden of Roots","principle":"growth, decay, return","fragments":["moosling"]},
	"gaiathyr":{"force":"earth","category":TERRESTRIAL,"title":"The Buried Colossus","principle":"permanence, depth, matter","fragments":["kieselmolch"]},
	"nerevyth":{"force":"water","category":TERRESTRIAL,"title":"The Everflowing One","principle":"change, flow, adaptation","fragments":[]},
	"pyrathos":{"force":"flame","category":TERRESTRIAL,"title":"The Ember Sovereign","principle":"transformation","fragments":["glutkaefer"]},
	"iskariel":{"force":"frost","category":TERRESTRIAL,"title":"The Silent Frost","principle":"preservation, stillness, memory","fragments":["eisschnepfe"]},
	"aurelion":{"force":"sun","category":CELESTIAL,"title":"The First Flame of the Sky","principle":"creation, energy, light","fragments":[]},
	"selunara":{"force":"moon","category":CELESTIAL,"title":"The Dreaming Veil","principle":"dream, memory, secret, cycles","fragments":[]},
	"astravae":{"force":"star","category":CELESTIAL,"title":"The Unwritten Star","principle":"cosmos, origin, possibility","fragments":[]},
}

static func ids() -> Array:
	return ANCIENTS.keys()

static func data(ancient_id: String) -> Dictionary:
	return ANCIENTS.get(ancient_id,{})

## The Ancient embodying an element; empty for an unknown element.
static func for_element(element: String) -> String:
	for ancient_id: String in ANCIENTS:
		if ANCIENTS[ancient_id].force==element: return ancient_id
	return ""

## The Ancient whose essence an archetype carries; empty when none.
static func fragment_of(archetype: String) -> String:
	for ancient_id: String in ANCIENTS:
		if archetype in ANCIENTS[ancient_id].fragments: return ancient_id
	return ""

## Element a fragment creature always carries; empty for non-fragments.
static func fragment_element(archetype: String) -> String:
	return data(fragment_of(archetype)).get("force","")
