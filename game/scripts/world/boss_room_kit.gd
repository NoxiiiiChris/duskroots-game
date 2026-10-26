class_name BossRoomKit
extends RefCounted
## The kit of the wardens' boss rooms (A4.8 boss rooms, user 2026-10-24,
## Documentation/plan/boss-rooms.md): every prop a room may hold and a
## hand-authored template per warden that BossRoom scales to its hall. The
## Geröllwächter's room is the menhir ring (concept E2), the Flammenwächter's
## basalt over a lava channel (concept F2), and a chamber whose warden is not
## built yet an empty socket (concept X1). Data only, read on worker threads.
##
## Variety (user 2026-10-25 on the blockout: "mehr Varianz anstatt alles
## gleich aussehend"): a place names several props to pick from (variants of
## one piece in their own shapes and sizes; props are never scaled at random,
## their pixels keep 24 px per metre), and a template adds extras that a cave
## scatters in its own number and places (BossRoom).
##
## A warden that is built gets a template of its own before its chamber is
## placed (test_boss_room guards it); the six other elements take EMPTY.
## The props' sizes are start values until each passes its art gate (the
## Blender pixel pipeline); until then BossRoomLook shows placeholders. The
## cover pillars stand about 2 m (user 2026-10-25), so a figure behind one is
## hardly hidden.

## Prop shapes: standing (a cylinder of `radius`, `height`), lying (a slab
## LYING_LENGTH by LYING_WIDTH times its radius), flat (a floor disc) and the
## seal's frame (two posts of `radius`, POST_IN in from the neck's sides).
const UPRIGHT := "upright"
const LYING := "lying"
const FLAT := "flat"
const GATE := "gate"
const LYING_LENGTH := 4.0
const LYING_WIDTH := 2.0
const POST_IN := 0.25
## Prop roles: cover (the fights' pillars: solid, protected, never broken),
## hero (a large piece at the rim: solid, protected), light (a light
## island), decoration, centre (where the warden rests), seal and shrine.
const COVER := "cover"
const HERO := "hero"
const LIGHT := "light"
const DECORATION := "decoration"
const CENTRE := "centre"
const SEAL := "seal"
const SHRINE := "shrine"

## id -> {shape, radius (m), height (m), solid, light: Vector2 (reach m,
## energy; ZERO without), colour (the placeholder's), light_colour, and for
## the seal and the shrine lit_colour (the tone they show while lit,
## BossRoomLook.show_state)}.
const PROPS := {
	"rune_circle":{"shape":FLAT,"radius":2.2,"height":0.04,"solid":false,"light":Vector2.ZERO,"colour":Color("6c5a3e")},
	"rune_circle_cold":{"shape":FLAT,"radius":2.2,"height":0.04,"solid":false,"light":Vector2.ZERO,"colour":Color("4c4e52")},
	"dead_heap":{"shape":UPRIGHT,"radius":0.9,"height":0.6,"solid":true,"light":Vector2.ZERO,"colour":Color("5e5f60")},
	"shrine":{"shape":UPRIGHT,"radius":0.55,"height":1.2,"solid":true,"light":Vector2.ZERO,"colour":Color("6a6058"),"lit_colour":Color("e8d8a0")},
	"seal_earth":{"shape":GATE,"radius":0.3,"height":2.4,"solid":true,"light":Vector2.ZERO,"colour":Color("7a6a50"),"lit_colour":Color("ffc060")},
	"seal_flame":{"shape":GATE,"radius":0.3,"height":2.2,"solid":true,"light":Vector2.ZERO,"colour":Color("2e2a30"),"lit_colour":Color("ff8a3c")},
	"seal_empty":{"shape":GATE,"radius":0.3,"height":2.2,"solid":true,"light":Vector2.ZERO,"colour":Color("5c5a58"),"lit_colour":Color("5c5a58")},
	"pale_crystal":{"shape":UPRIGHT,"radius":0.4,"height":0.9,"solid":true,"light":Vector2(3.0,0.9),"colour":Color("b4c8d8"),"light_colour":Color("c8dcf0")},
	"rubble_a":{"shape":UPRIGHT,"radius":0.3,"height":0.25,"solid":false,"light":Vector2.ZERO,"colour":Color("625650")},
	"rubble_b":{"shape":FLAT,"radius":0.45,"height":0.18,"solid":false,"light":Vector2.ZERO,"colour":Color("5a504a")},
	"brazier_cold":{"shape":UPRIGHT,"radius":0.4,"height":0.9,"solid":true,"light":Vector2.ZERO,"colour":Color("3e3a38")},
	"stone_pillar_a":{"shape":UPRIGHT,"radius":0.5,"height":2.0,"solid":true,"light":Vector2.ZERO,"colour":Color("5a5856")},
	"stone_pillar_b":{"shape":UPRIGHT,"radius":0.55,"height":1.5,"solid":true,"light":Vector2.ZERO,"colour":Color("545250")},
	"menhir_a":{"shape":UPRIGHT,"radius":0.55,"height":2.0,"solid":true,"light":Vector2.ZERO,"colour":Color("6a6258")},
	"menhir_b":{"shape":UPRIGHT,"radius":0.45,"height":1.85,"solid":true,"light":Vector2.ZERO,"colour":Color("625c54")},
	"menhir_c":{"shape":UPRIGHT,"radius":0.65,"height":2.15,"solid":true,"light":Vector2.ZERO,"colour":Color("706860")},
	"menhir_fallen":{"shape":LYING,"radius":0.55,"height":0.7,"solid":true,"light":Vector2.ZERO,"colour":Color("625a52")},
	"stone_head":{"shape":UPRIGHT,"radius":1.6,"height":2.2,"solid":true,"light":Vector2.ZERO,"colour":Color("767068")},
	"amber_cluster":{"shape":UPRIGHT,"radius":0.5,"height":1.0,"solid":true,"light":Vector2(4.0,1.3),"colour":Color("e0a040"),"light_colour":Color("ffc060")},
	"stalactite_stub_a":{"shape":UPRIGHT,"radius":0.35,"height":0.6,"solid":true,"light":Vector2.ZERO,"colour":Color("585048")},
	"stalactite_stub_b":{"shape":UPRIGHT,"radius":0.3,"height":0.9,"solid":true,"light":Vector2.ZERO,"colour":Color("5e564e")},
	"scree_a":{"shape":FLAT,"radius":0.6,"height":0.2,"solid":false,"light":Vector2.ZERO,"colour":Color("6e665c")},
	"scree_b":{"shape":FLAT,"radius":0.85,"height":0.25,"solid":false,"light":Vector2.ZERO,"colour":Color("665e56")},
	"basalt_column_a":{"shape":UPRIGHT,"radius":0.55,"height":2.0,"solid":true,"light":Vector2.ZERO,"colour":Color("34323a")},
	"basalt_column_b":{"shape":UPRIGHT,"radius":0.45,"height":1.85,"solid":true,"light":Vector2.ZERO,"colour":Color("2e2c34")},
	"basalt_column_c":{"shape":UPRIGHT,"radius":0.65,"height":2.1,"solid":true,"light":Vector2.ZERO,"colour":Color("3a3840")},
	"basalt_dais":{"shape":FLAT,"radius":2.6,"height":0.3,"solid":false,"light":Vector2.ZERO,"colour":Color("2c2a30")},
	"obsidian_shard_a":{"shape":UPRIGHT,"radius":0.35,"height":0.8,"solid":true,"light":Vector2.ZERO,"colour":Color("1e1a26")},
	"obsidian_shard_b":{"shape":UPRIGHT,"radius":0.3,"height":1.1,"solid":true,"light":Vector2.ZERO,"colour":Color("241e2e")},
	"lava_crust_a":{"shape":FLAT,"radius":0.6,"height":0.15,"solid":false,"light":Vector2.ZERO,"colour":Color("4a2a22")},
	"lava_crust_b":{"shape":FLAT,"radius":0.9,"height":0.12,"solid":false,"light":Vector2.ZERO,"colour":Color("42261e")},
	"lava_vent":{"shape":UPRIGHT,"radius":0.5,"height":0.4,"solid":true,"light":Vector2(4.0,1.4),"colour":Color("ff6a20"),"light_colour":Color("ff8a3c")},
}

## What breaks when a blow reaches it (user 2026-10-25: every blow, the host
## decides; gone for the visit, back on the next): the small decoration and
## the light crystals and vents (their light goes out for the visit). Cover
## pillars, the hero piece, what rests at the centre, the seal and the
## shrine never break (test_boss_room guards it).
const BREAKS: Array[String] = ["rubble_a","rubble_b","scree_a","scree_b","stalactite_stub_a","stalactite_stub_b","obsidian_shard_a","obsidian_shard_b",
	"lava_crust_a","lava_crust_b","amber_cluster","lava_vent","pale_crystal"]
## A room's own lights at most (its light islands and the seal's and the
## shrine's state lights): with its warden's glow and a player's light they
## stay under the 8 lights an object takes (GL Compatibility) until the
## per-chunk light budget lands (visual-finish.md section 16.11).
const MAX_LIGHTS := 5

## Template ids: one per built warden's element, and the empty socket.
const EMPTY := "empty"
## Per template: the seal's and the shrine's prop, what rests at the centre,
## the cover pillars (props to pick from, count from-to, ring: share of the
## rim), the places (props to pick from, angle: degrees from the hall's far
## side, the one away from the camera, counter-clockwise, mirrored per cave;
## ring: share of the rim toward it; turn: degrees; role), and the extras
## (props to pick from, count from-to, ring from-to, arc: degrees either side
## of the far side they may lie in), all varied per cave by BossRoom. A flame
## room also lays its lava channel along the far arc (`lava`: half its arc,
## degrees; user 2026-10-25: 2 m wide along the far two thirds).
const ROOMS := {
	"earth":{"seal":"seal_earth","shrine":"shrine","centre":["rune_circle"],
		"cover":{"props":["menhir_a","menhir_b","menhir_c"],"count":Vector2i(5,6),"ring":0.55},
		"places":[
			{"props":["stone_head"],"angle":0.0,"ring":0.78,"turn":0.0,"role":HERO},
			{"props":["menhir_fallen"],"angle":-42.0,"ring":0.76,"turn":35.0,"role":DECORATION},
			{"props":["amber_cluster"],"angle":-68.0,"ring":0.9,"turn":0.0,"role":LIGHT},
			{"props":["amber_cluster"],"angle":35.0,"ring":0.9,"turn":0.0,"role":LIGHT},
			{"props":["amber_cluster"],"angle":96.0,"ring":0.9,"turn":0.0,"role":LIGHT},
		],
		"extras":[
			{"props":["stalactite_stub_a","stalactite_stub_b"],"count":Vector2i(2,5),"ring":Vector2(0.84,0.92),"arc":150.0},
			{"props":["scree_a","scree_b"],"count":Vector2i(1,4),"ring":Vector2(0.76,0.88),"arc":170.0},
			{"props":["rubble_a","rubble_b"],"count":Vector2i(2,5),"ring":Vector2(0.68,0.82),"arc":180.0},
		]},
	"flame":{"seal":"seal_flame","shrine":"shrine","centre":["basalt_dais","rune_circle"],
		"cover":{"props":["basalt_column_a","basalt_column_b","basalt_column_c"],"count":Vector2i(5,6),"ring":0.55},
		"lava":120.0,
		"places":[
			{"props":["lava_vent"],"angle":-55.0,"ring":0.78,"turn":0.0,"role":LIGHT},
			{"props":["lava_vent"],"angle":0.0,"ring":0.78,"turn":0.0,"role":LIGHT},
			{"props":["lava_vent"],"angle":55.0,"ring":0.78,"turn":0.0,"role":LIGHT},
		],
		"extras":[
			{"props":["obsidian_shard_a","obsidian_shard_b"],"count":Vector2i(3,6),"ring":Vector2(0.7,0.8),"arc":130.0},
			{"props":["lava_crust_a","lava_crust_b"],"count":Vector2i(2,4),"ring":Vector2(0.66,0.8),"arc":180.0},
			{"props":["rubble_a","rubble_b"],"count":Vector2i(1,3),"ring":Vector2(0.68,0.8),"arc":180.0},
		]},
	EMPTY:{"seal":"seal_empty","shrine":"shrine","centre":["rune_circle_cold","dead_heap"],
		"cover":{"props":["stone_pillar_a","stone_pillar_a","stone_pillar_b"],"count":Vector2i(4,6),"ring":0.55},
		"places":[
			{"props":["pale_crystal"],"angle":0.0,"ring":0.9,"turn":0.0,"role":LIGHT},
			{"props":["brazier_cold"],"angle":-45.0,"ring":0.7,"turn":0.0,"role":DECORATION},
			{"props":["brazier_cold"],"angle":45.0,"ring":0.7,"turn":0.0,"role":DECORATION},
		],
		"extras":[
			{"props":["rubble_a","rubble_b"],"count":Vector2i(3,6),"ring":Vector2(0.7,0.86),"arc":180.0},
		]},
}

## The template of a chamber of `element`: its warden's own, else EMPTY.
static func template_of(element: String) -> String:
	return element if ROOMS.has(element) and element!=EMPTY else EMPTY

## The radius (m) of the circle round a prop's middle that holds its whole
## footprint, for its place and the columns it protects: a lying slab's half
## diagonal, the seal's frame across the neck, else its radius.
static func reach(prop: String) -> float:
	var kit: Dictionary = PROPS[prop]
	var radius := float(kit.radius)
	match str(kit.shape):
		LYING: return radius*Vector2(LYING_LENGTH,LYING_WIDTH).length()*0.5
		GATE: return CaveLayout.NECK_RADIUS-POST_IN
	return radius
