class_name TerrainMeshData
extends RefCounted
## What a terrain chunk's body keeps of its contour mesher's result (its meta
## `mesh_data`; plan item 3b, the user's choice of 2026-10-18). The mesher
## gives the geometry twice: per 2 m cell (`pieces`: the edit rebuilds merge
## them again, the floor's collision parts and the waterfalls read them) and
## merged (TerrainContourMesher.merge: the ground mesh's surfaces, the floor,
## step, wall and rail faces). The merged copy is read only while a body is
## built or swapped; once the last stage has run (TerrainPresenter
## .attach_sides) the body keeps its pieces, the ring and the shadow walls.
## Measured (2026-10-18, headless, the 25 chunks round the spawn): the copy
## held 3.9 of a resident chunk's 14.4 MB.
##
## Fail-safe: a later reader on the main thread takes the copy from
## `merged_of` (merged again from the pieces, counted in `remerged`); a
## worker gets the pieces bound on the main thread and merges them itself
## (TerrainShadowField), never the body's dictionary, which the main thread
## changes.

## The keys of TerrainContourMesher.merge's result.
const MERGED: Array[String] = ["surfaces","floor","steps","walls","rails"]
## The developer switch that keeps the merged copy (a reading's comparison).
const OFF_SWITCH := "--keep-mesh-copy"

## Whether built bodies let the copy go (the developer switch).
static var enabled := not (OFF_SWITCH in OS.get_cmdline_user_args())
## Times a body's merged copy was made again on the main thread: a build or
## swap path that let it go too early (test_resident_chunk_memory refuses it).
static var remerged := 0

## Main thread: the body's last build stage has run, its `data` lets the
## merged copy go. The dictionary stays the same object (TerrainShadowField
## .collect compares it).
static func keep_pieces(data: Dictionary) -> void:
	if not enabled: return
	for key: String in MERGED: data.erase(key)

## Whether `data` still holds the merged copy whole.
static func has_merged(data: Dictionary) -> bool:
	for key: String in MERGED:
		if not data.has(key): return false
	return true

## Main thread: `data` with the merged copy: itself while a build or swap
## holds it, else the copy merged again from its pieces (not stored).
static func merged_of(data: Dictionary) -> Dictionary:
	if has_merged(data): return data
	remerged += 1
	return TerrainContourMesher.merge(data.get("pieces",{}))
