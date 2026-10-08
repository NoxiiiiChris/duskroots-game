class_name TerrainStreamWidth
extends RefCounted
## The width of a stream (A4.8 part 7, user 2026-10-06: three classes, the
## width grows where streams meet): a rill one cell wide at its spring, a
## brook two cells wide, a wide stream three to five (the rivers proper are
## the lowland's channels, TerrainRivers). The class of a stream cell
## follows the water that has gathered in it (its volume: the cells every
## trace through it has run so far, TerrainStreams.region_cells), so a
## confluence widens the stream below it.
## A wider stream takes the cells beside its trace cells (a stamp per
## width): they sink to the bed of the nearest trace cell and hold its water
## (`centres`, as the cells of a basin do), where the ground lets them: not
## below that cell's ground (the water would stand past it; the bank rule
## raises such ground instead, TerrainStreams.level_of) and at most `rise`
## steps above it (a cut bank; higher ground narrows the stream). Lava
## widens the same way (user 2026-10-06: "wie Wasser, auch breit").
## Static helpers of TerrainStreams; pure data.

## Volume from which a stream is a brook, and 3, 4 and 5 cells wide.
const VOLUMES := [28,110,200,320]
## The cells of a stream of each width round its trace cell.
const STAMPS := {
	2:[Vector2i(1,0),Vector2i(0,1),Vector2i(1,1)],
	3:[Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)],
	4:[Vector2i(1,0),Vector2i(0,1),Vector2i(1,1),Vector2i(-1,0),Vector2i(-1,1),Vector2i(2,0),Vector2i(2,1),
		Vector2i(0,-1),Vector2i(1,-1),Vector2i(0,2),Vector2i(1,2)],
	5:[Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1),Vector2i(1,1),Vector2i(-1,1),Vector2i(1,-1),Vector2i(-1,-1),
		Vector2i(2,0),Vector2i(-2,0),Vector2i(0,2),Vector2i(0,-2)],
}
## The farthest a stamp reaches from its trace cell (cells).
const REACH := 2
## A side cell's ground lies at most this many steps above its trace cell's:
## a brook's and a wider stream's cut bank.
const BROOK_RISE := 3
const WIDE_RISE := 6
const BROOK := 2

## Cells across a stream of `volume`.
static func width_of(volume: int) -> int:
	var width := 1
	for threshold: int in VOLUMES:
		if volume>=threshold: width += 1
	return width

## The side cells of the trace cells `traced` (cell -> info with volume, in
## out and floor, of the region grown by REACH) inside `area`, into `result`.
static func widen(field: TerracedWorldGenerator.Field, traced: Dictionary, area: Rect2i, result: Dictionary) -> void:
	# Side cell -> [distance squared, the trace cell's ground, the trace cell].
	var claims := {}
	for centre: Vector2i in traced:
		var info: Dictionary = traced[centre]
		var width := width_of(int(info.volume))
		if width<BROOK or field.is_water(centre.x,centre.y): continue
		var lava := info.has("lava")
		var floor := int(info.floor)
		var rise := BROOK_RISE if width==BROOK else WIDE_RISE
		for offset: Vector2i in STAMPS[width]:
			var at := centre+offset
			if not area.has_point(at) or traced.has(at) or field.is_water(at.x,at.y) or not TerrainStreamRoute.own_ground(field,at,lava): continue
			var level := field.terrain_level(at.x,at.y)
			if level<floor or level>floor+rise: continue
			var claim := [offset.length_squared(),floor,centre]
			if not claims.has(at) or _nearer(claim,claims[at]): claims[at] = claim
	for at: Vector2i in claims:
		var centre: Vector2i = claims[at][2]
		var info: Dictionary = traced[centre]
		var lava := info.has("lava")
		var side := {"count":1,"out":{},"in":{},"centres":[centre],"along":_along(centre,info),
			"bed":int(claims[at][1])-(TerracedWorldGenerator.LAVA_BED_STEPS if lava else TerracedWorldGenerator.BED_STEPS)}
		if lava: side.lava = true
		result[at] = side

## Whether claim `a` of a side cell goes before `b`: the nearer trace cell,
## then the lower one (downstream), then the first by position.
static func _nearer(a: Array, b: Array) -> bool:
	if a[0]!=b[0]: return int(a[0])<int(b[0])
	if a[1]!=b[1]: return int(a[1])<int(b[1])
	var first: Vector2i = a[2]
	var second: Vector2i = b[2]
	return first.x<second.x or (first.x==second.x and first.y<second.y)

## The way the water of a trace cell runs: to its main outflow, at its end
## from its main inflow.
static func _along(at: Vector2i, info: Dictionary) -> Vector2i:
	var to := TerrainContourStream.main(info.out)
	if to!=TerrainStreams.NONE: return to-at
	var from := TerrainContourStream.main(info["in"])
	return at-from if from!=TerrainStreams.NONE else Vector2i.ZERO
