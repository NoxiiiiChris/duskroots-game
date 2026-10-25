class_name BossRoomKit
extends RefCounted
## The kit of the wardens' boss rooms (A4.8 boss rooms, user 2026-10-24,
## Documentation/plan/boss-rooms.md): every prop a room may hold and a
## hand-authored template per warden that BossRoom scales to its hall. The
## Geröllwächter's room is the menhir ring (concept E2), the Flammenwächter's
## basalt over a lava channel (concept F2), and a chamber whose warden is not
## built yet an empty socket (concept X1). Data only, read on worker threads.
##
## A warden that is built gets a template of its own before its chamber is
## placed (test_boss_room guards it); the six other elements take EMPTY.
## The props' sizes are start values until each passes its art gate (the
## Blender pixel pipeline); until then BossRoomLook shows placeholders.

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
## island), decoration (wobbles or breaks when hit), centre (where the warden
## rests), seal and shrine.
const COVER := "cover"
const HERO := "hero"
const LIGHT := "light"
const DECORATION := "decoration"
const CENTRE := "centre"
const SEAL := "seal"
const SHRINE := "shrine"

## id -> {shape, radius (m), height (m), solid, light: Vector2 (reach m,
## energy; ZERO without), colour (the placeholder's), light_colour}.
const PROPS := {
	"rune_circle":{"shape":FLAT,"radius":2.2,"height":0.04,"solid":false,"light":Vector2.ZERO,"colour":Color("6c5a3e")},
	"rune_circle_cold":{"shape":FLAT,"radius":2.2,"height":0.04,"solid":false,"light":Vector2.ZERO,"colour":Color("4c4e52")},
	"dead_heap":{"shape":UPRIGHT,"radius":0.9,"height":0.6,"solid":true,"light":Vector2.ZERO,"colour":Color("5e5f60")},
	"shrine":{"shape":UPRIGHT,"radius":0.55,"height":1.2,"solid":true,"light":Vector2.ZERO,"colour":Color("6a6058")},
	"seal_earth":{"shape":GATE,"radius":0.3,"height":2.6,"solid":true,"light":Vector2.ZERO,"colour":Color("7a6a50")},
	"seal_flame":{"shape":GATE,"radius":0.3,"height":2.4,"solid":true,"light":Vector2.ZERO,"colour":Color("2e2a30")},
	"seal_empty":{"shape":GATE,"radius":0.3,"height":2.4,"solid":true,"light":Vector2.ZERO,"colour":Color("5c5a58")},
	"pale_crystal":{"shape":UPRIGHT,"radius":0.4,"height":0.9,"solid":true,"light":Vector2(3.0,0.9),"colour":Color("b4c8d8"),"light_colour":Color("c8dcf0")},
	"rubble":{"shape":UPRIGHT,"radius":0.3,"height":0.25,"solid":false,"light":Vector2.ZERO,"colour":Color("625650")},
	"brazier_cold":{"shape":UPRIGHT,"radius":0.4,"height":0.9,"solid":true,"light":Vector2.ZERO,"colour":Color("3e3a38")},
	"stone_pillar":{"shape":UPRIGHT,"radius":0.5,"height":2.4,"solid":true,"light":Vector2.ZERO,"colour":Color("5a5856")},
	"menhir":{"shape":UPRIGHT,"radius":0.55,"height":2.5,"solid":true,"light":Vector2.ZERO,"colour":Color("6a6258")},
	"menhir_fallen":{"shape":LYING,"radius":0.55,"height":0.7,"solid":true,"light":Vector2.ZERO,"colour":Color("625a52")},
	"stone_head":{"shape":UPRIGHT,"radius":1.6,"height":2.2,"solid":true,"light":Vector2.ZERO,"colour":Color("767068")},
	"amber_cluster":{"shape":UPRIGHT,"radius":0.5,"height":1.0,"solid":true,"light":Vector2(4.0,1.3),"colour":Color("e0a040"),"light_colour":Color("ffc060")},
	"stalactite_stub":{"shape":UPRIGHT,"radius":0.35,"height":0.6,"solid":true,"light":Vector2.ZERO,"colour":Color("585048")},
	"scree":{"shape":FLAT,"radius":0.6,"height":0.2,"solid":false,"light":Vector2.ZERO,"colour":Color("6e665c")},
	"basalt_column":{"shape":UPRIGHT,"radius":0.55,"height":2.4,"solid":true,"light":Vector2.ZERO,"colour":Color("34323a")},
	"basalt_dais":{"shape":FLAT,"radius":2.6,"height":0.3,"solid":false,"light":Vector2.ZERO,"colour":Color("2c2a30")},
	"obsidian_shard":{"shape":UPRIGHT,"radius":0.35,"height":0.8,"solid":true,"light":Vector2.ZERO,"colour":Color("1e1a26")},
	"lava_crust":{"shape":FLAT,"radius":0.6,"height":0.15,"solid":false,"light":Vector2.ZERO,"colour":Color("4a2a22")},
	"lava_vent":{"shape":UPRIGHT,"radius":0.5,"height":0.4,"solid":true,"light":Vector2(4.0,1.4),"colour":Color("ff6a20"),"light_colour":Color("ff8a3c")},
}

## Template ids: one per built warden's element, and the empty socket.
const EMPTY := "empty"
## Per template: the seal's and the shrine's prop, what rests at the centre,
## the cover pillars (prop, count from-to, ring: share of the rim), and the
## other places: prop, angle (degrees from the hall's far side, the one away
## from the camera, counter-clockwise; mirrored per cave), ring (share of the
## rim toward that angle), turn (degrees) and role. A flame room also lays
## its lava channel along the far arc (`lava`: half its arc, degrees).
const ROOMS := {
	"earth":{"seal":"seal_earth","shrine":"shrine","centre":["rune_circle"],
		"cover":{"prop":"menhir","count":Vector2i(5,6),"ring":0.55},
		"places":[
			{"prop":"stone_head","angle":0.0,"ring":0.78,"turn":0.0,"role":HERO},
			{"prop":"menhir_fallen","angle":-42.0,"ring":0.76,"turn":35.0,"role":DECORATION},
			{"prop":"amber_cluster","angle":-68.0,"ring":0.9,"turn":0.0,"role":LIGHT},
			{"prop":"amber_cluster","angle":35.0,"ring":0.9,"turn":0.0,"role":LIGHT},
			{"prop":"amber_cluster","angle":96.0,"ring":0.9,"turn":0.0,"role":LIGHT},
			{"prop":"stalactite_stub","angle":-95.0,"ring":0.88,"turn":0.0,"role":DECORATION},
			{"prop":"stalactite_stub","angle":-20.0,"ring":0.9,"turn":0.0,"role":DECORATION},
			{"prop":"stalactite_stub","angle":60.0,"ring":0.9,"turn":0.0,"role":DECORATION},
			{"prop":"stalactite_stub","angle":125.0,"ring":0.86,"turn":0.0,"role":DECORATION},
			{"prop":"scree","angle":-120.0,"ring":0.82,"turn":0.0,"role":DECORATION},
			{"prop":"scree","angle":20.0,"ring":0.84,"turn":0.0,"role":DECORATION},
			{"prop":"scree","angle":150.0,"ring":0.8,"turn":0.0,"role":DECORATION},
			{"prop":"rubble","angle":-150.0,"ring":0.74,"turn":0.0,"role":DECORATION},
			{"prop":"rubble","angle":75.0,"ring":0.72,"turn":0.0,"role":DECORATION},
			{"prop":"rubble","angle":170.0,"ring":0.76,"turn":0.0,"role":DECORATION},
		]},
	"flame":{"seal":"seal_flame","shrine":"shrine","centre":["basalt_dais","rune_circle"],
		"cover":{"prop":"basalt_column","count":Vector2i(5,6),"ring":0.55},
		"lava":120.0,
		"places":[
			{"prop":"lava_vent","angle":-55.0,"ring":0.78,"turn":0.0,"role":LIGHT},
			{"prop":"lava_vent","angle":0.0,"ring":0.78,"turn":0.0,"role":LIGHT},
			{"prop":"lava_vent","angle":55.0,"ring":0.78,"turn":0.0,"role":LIGHT},
			{"prop":"obsidian_shard","angle":-100.0,"ring":0.76,"turn":0.0,"role":DECORATION},
			{"prop":"obsidian_shard","angle":-28.0,"ring":0.74,"turn":0.0,"role":DECORATION},
			{"prop":"obsidian_shard","angle":28.0,"ring":0.76,"turn":0.0,"role":DECORATION},
			{"prop":"obsidian_shard","angle":100.0,"ring":0.74,"turn":0.0,"role":DECORATION},
			{"prop":"lava_crust","angle":-80.0,"ring":0.7,"turn":0.0,"role":DECORATION},
			{"prop":"lava_crust","angle":80.0,"ring":0.7,"turn":0.0,"role":DECORATION},
			{"prop":"lava_crust","angle":160.0,"ring":0.78,"turn":0.0,"role":DECORATION},
			{"prop":"rubble","angle":-160.0,"ring":0.76,"turn":0.0,"role":DECORATION},
			{"prop":"rubble","angle":140.0,"ring":0.74,"turn":0.0,"role":DECORATION},
		]},
	EMPTY:{"seal":"seal_empty","shrine":"shrine","centre":["rune_circle_cold","dead_heap"],
		"cover":{"prop":"stone_pillar","count":Vector2i(4,6),"ring":0.55},
		"places":[
			{"prop":"pale_crystal","angle":0.0,"ring":0.9,"turn":0.0,"role":LIGHT},
			{"prop":"brazier_cold","angle":-45.0,"ring":0.7,"turn":0.0,"role":DECORATION},
			{"prop":"brazier_cold","angle":45.0,"ring":0.7,"turn":0.0,"role":DECORATION},
			{"prop":"rubble","angle":-110.0,"ring":0.78,"turn":0.0,"role":DECORATION},
			{"prop":"rubble","angle":-30.0,"ring":0.84,"turn":0.0,"role":DECORATION},
			{"prop":"rubble","angle":70.0,"ring":0.8,"turn":0.0,"role":DECORATION},
			{"prop":"rubble","angle":150.0,"ring":0.76,"turn":0.0,"role":DECORATION},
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
