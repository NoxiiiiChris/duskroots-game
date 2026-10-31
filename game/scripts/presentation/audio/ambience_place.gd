class_name AmbiencePlace
extends RefCounted
## Where the local player's ears are for the ambience (A4.8 phase end, user
## 2026-10-29), read from the world for AmbienceDirector: how far into a cave
## (by the way to its way out: the shallow loop near it, the deep one from
## CAVE_DEEP_M on) and, on the surface, how deep below the ground round it (a
## gorge, a crater, a sinkhole or a dug pit: the ground GORGE_RADII round it
## stands GORGE_FROM_M .. GORGE_FULL_M higher on average over
## GORGE_DIRECTIONS, read every SAMPLE_S, never under a roof). Presentation
## only.

const CAVE_SHALLOW_M := 10.0
const CAVE_DEEP_M := 40.0
const GORGE_RADII: Array[float] = [6.0,12.0]
const GORGE_DIRECTIONS := 8
const GORGE_FROM_M := 2.0
const GORGE_FULL_M := 8.0
const SAMPLE_S := 0.5

var gorge := 0.0
var _wait := 0.0

## How far into a cave `at` lies (0 at its way out .. 1 deep in it),
## AmbienceDirector.NO_CAVE outside one.
static func cave_depth(spaces: WorldSpaces, at: Vector3) -> float:
	if spaces==null or not spaces.in_cave(): return AmbienceDirector.NO_CAVE
	var way_out: Variant = spaces.way_out()
	if way_out==null: return 1.0
	var out := way_out as Vector3
	var away := Vector2(at.x-out.x,at.z-out.z).length()
	return clampf((away-CAVE_SHALLOW_M)/(CAVE_DEEP_M-CAVE_SHALLOW_M),0.0,1.0)

## How deep below the ground round it `at` stands (0 .. 1), read anew every
## SAMPLE_S.
func update(world: WorldRoot, at: Vector3, delta: float) -> float:
	_wait -= delta
	if _wait>0.0: return gorge
	_wait = SAMPLE_S
	gorge = depth_at(world as GeneratedWorld,at)
	return gorge

static func depth_at(world: GeneratedWorld, at: Vector3) -> float:
	if world==null or world.authority==null or world.ground==null or world.ground.roofed(at): return 0.0
	var here := _height(world,at.x,at.z)
	var higher := 0.0
	for index in range(GORGE_DIRECTIONS):
		var angle := TAU*float(index)/float(GORGE_DIRECTIONS)
		var rim := -INF
		for radius: float in GORGE_RADII:
			rim = maxf(rim,_height(world,at.x+cos(angle)*radius,at.z+sin(angle)*radius))
		higher += maxf(rim-here,0.0)
	return clampf((higher/float(GORGE_DIRECTIONS)-GORGE_FROM_M)/(GORGE_FULL_M-GORGE_FROM_M),0.0,1.0)

static func _height(world: GeneratedWorld, x: float, z: float) -> float:
	var column := Vector2i(floori(x/TerrainEdits.COLUMN_METRES),floori(z/TerrainEdits.COLUMN_METRES))
	return float(world.authority.height(column))*TerrainEdits.STEP_METRES
