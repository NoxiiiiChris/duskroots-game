extends SceneTree
## Depth view (A4.8 visibility, user 2026-10-08), headless on edited ground
## laid flat over the natural field (DepthCutaway.open, hides):
##   * open ground: no view;
##   * a wall across the view in front of the player on open ground: no view
##     (only depressions open it, not a wall or a cliff);
##   * a pit dug round the player: the view opens on their floor, its band
##     on their feet;
##   * a shallow pit (less than TRIGGER_METRES): no view;
##   * the dithered ground: the pit's near rim above the view ray, not the
##     far rim behind the feet, not open ground beyond where the ray rises
##     over it, not beside the band.

const SEED := "1"
## The flat test ground: its half side (columns) round ORIGIN, its level.
const ORIGIN := Vector2i(400,400)
const HALF := 40
const GROUND := 8
## The wall: columns toward the camera, half length, height (steps).
const WALL_OUT := 3
const WALL_HALF := 5
const WALL_STEPS := 10
## The pits: half side (columns) and depth (steps); the shallow one.
const PIT_HALF := 4
const PIT_STEPS := 12
const SHALLOW_STEPS := 4
const REVISION := 1

var checks := 0
var failures := 0
var natural: TerrainNaturalField

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	var generator := TerracedWorldGenerator.create(WorldSeed.create(SEED),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	natural = TerrainNaturalField.create(generator)
	var flat := _flat()
	check(DepthCutaway.open(_authority(flat),ORIGIN,GROUND).is_empty(),"Open ground opens no view")
	var wall := flat.duplicate()
	for t in range(-WALL_HALF,WALL_HALF+1):
		wall[ORIGIN+DepthCutaway.TOWARD*WALL_OUT+Vector2i(t,-t)] = GROUND+WALL_STEPS
	check(DepthCutaway.open(_authority(wall),ORIGIN,GROUND).is_empty(),"A wall in front of the player on open ground opens no view")
	var shallow := _pit(flat,SHALLOW_STEPS)
	check(DepthCutaway.open(_authority(shallow),ORIGIN,GROUND-SHALLOW_STEPS).is_empty(),"A pit shallower than %.1f m opens no view" % DepthCutaway.TRIGGER_METRES)
	var source := _authority(_pit(flat,PIT_STEPS))
	var floor := GROUND-PIT_STEPS
	var view := DepthCutaway.open(source,ORIGIN,floor)
	check(not view.is_empty(),"A pit dug round the player opens the view")
	if view.is_empty(): return _finish()
	var feet := (Vector2(ORIGIN)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
	var band: Vector4 = view.band
	check(is_equal_approx(float(view.floor),float(floor)*TerrainEdits.STEP_METRES) and Vector2(band.x,band.y).is_equal_approx(feet),"The view stands on the player's floor and feet")
	var cutaway := DepthCutaway.new()
	cutaway.view = view
	var top := float(GROUND)*TerrainEdits.STEP_METRES
	var rim := _point(ORIGIN+DepthCutaway.TOWARD*(PIT_HALF+1),top)
	var far := _point(ORIGIN+DepthCutaway.AWAY*(PIT_HALF+1),top)
	var beyond := _point(ORIGIN+DepthCutaway.TOWARD*HALF/2,top)
	var aside := _point(ORIGIN+DepthCutaway.TOWARD*(PIT_HALF+1)+Vector2i(1,-1)*PIT_HALF*2,top)
	check(cutaway.hides(rim),"The pit's near rim is dithered")
	check(not cutaway.hides(far),"The far rim behind the player stays whole")
	check(not cutaway.hides(beyond),"Open ground beyond the view ray's rise stays whole")
	check(not cutaway.hides(aside),"Ground beside the band stays whole")
	_finish()

func _finish() -> void:
	print("DEPTH VIEW TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## Flat ground at GROUND round ORIGIN: column -> level.
func _flat() -> Dictionary:
	var result := {}
	for z in range(-HALF,HALF+1):
		for x in range(-HALF,HALF+1): result[ORIGIN+Vector2i(x,z)] = GROUND
	return result

func _pit(ground: Dictionary, steps: int) -> Dictionary:
	var result := ground.duplicate()
	for z in range(-PIT_HALF,PIT_HALF+1):
		for x in range(-PIT_HALF,PIT_HALF+1): result[ORIGIN+Vector2i(x,z)] = GROUND-steps
	return result

func _authority(plan: Dictionary) -> TerrainEditAuthority:
	var edits := TerrainEdits.new()
	for column: Vector2i in plan: edits.set_column(column,Vector3i(int(plan[column]),TerrainEdits.HARD,TerrainEdits.NO_WATER),REVISION)
	return TerrainEditAuthority.create(edits,natural)

## A point on the top of `column` at `height` (m).
static func _point(column: Vector2i, height: float) -> Vector3:
	var at := (Vector2(column)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
	return Vector3(at.x,height,at.y)
