extends SceneTree
## The boss room's own cut (A4.8 boss rooms, user 2026-10-18), headless on
## the data (DepthCutaway's twin of cave_room_shows):
##   * the boss area is the hall, its anteroom and the neck between them, not
##     the hall before it;
##   * inside the hall's rim what stands up to the room's cut shows, above it
##     nothing; beyond the walls the cave's cut holds;
##   * the far walls (away from the camera) show up to the room's cut; the
##     walls on the camera side keep the cave's cut where the view ray past
##     them meets the hall's floor (user 2026-10-25, variant A);
##   * the tool's aim (`hides`) follows it, and so does what goes with the
##     ground by its foot (CutawayPieces.cut: creatures, followed effects)
##     on the shader globals, inside the room and out (Codex 2026-10-25);
##   * a cave without a boss hall has no room cut.
##
## Run: Godot --path game --headless --script res://tests/test_boss_room_cut.gd

const SEEDS := ["1","7"]
const RIFTS := 6
## Heights (m) over the hall's floor the probes stand at: over the cave's cut
## and under the room's, and over the room's.
const UNDER_ROOM_CUT := 3.0
const OVER_ROOM_CUT := 5.0
## How far past the rim (m) a wall probe stands, and how far a probe beyond
## the walls.
const IN_WALL := 0.6
const BEYOND := 3.0

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	for text: String in SEEDS:
		var seed := WorldSeed.create(text)
		for index in range(RIFTS):
			var id := "r.%d.%d" % [index*4-7,index*2-3]
			var layout := CaveLayout.create(seed,id,1+index%2,"earth")
			if layout==null or layout.boss<0:
				check(false,"seed %s rift %s: a boss hall" % [text,id])
				continue
			_area(layout,"seed %s rift %s" % [text,id])
			_cut(layout,"seed %s rift %s" % [text,id])
	var plain := CaveLayout.create(WorldSeed.create("1"),"r.2.2",0,"earth")
	check(DepthCutaway.room_view(plain).is_empty() and not plain.in_boss_area(plain.arrival),"an easy cave has no room cut")
	print("BOSS ROOM CUT TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _area(layout: CaveLayout, label: String) -> void:
	var ante: Dictionary = layout.rooms[layout.ante]
	var before: Dictionary = layout.rooms[int(ante.from)]
	var neck := (ante.centre as Vector2).lerp(layout.seal_centre,0.5)
	check(layout.in_boss_area(layout.rooms[layout.boss].centre) and layout.in_boss_area(ante.centre) and layout.in_boss_area(neck) and layout.in_boss_area(layout.seal_centre),label+": the hall, the anteroom and the neck are the boss area")
	check(not layout.in_boss_area(before.centre) and not layout.in_boss_area(layout.arrival),label+": the hall before it and the arrival are not")

func _cut(layout: CaveLayout, label: String) -> void:
	var hall: Dictionary = layout.rooms[layout.boss]
	var centre: Vector2 = hall.centre
	var floor := float(hall.level)*DepthCutaway.STEP
	var view := {"floor":floor,"band":Vector4.ZERO,"cut":floor+DepthCutaway.CAVE_CUT_METRES}
	view.merge(DepthCutaway.room_view(layout))
	var toward := Vector2(DepthCutaway.TOWARD).normalized()
	var far := centre-toward*CaveLayout.rim_of(hall,-toward)
	var near := centre+toward*CaveLayout.rim_of(hall,toward)
	var cut := DepthCutaway.new()
	cut.view = view
	var inside := Vector3(centre.x,floor+UNDER_ROOM_CUT,centre.y)
	check(DepthCutaway.room_shows(view,inside) and not cut.hides(inside),label+": inside the rim it shows up to the room's cut")
	check(not DepthCutaway.room_shows(view,Vector3(centre.x,floor+OVER_ROOM_CUT,centre.y)),label+": and nothing above it")
	var far_wall := far-toward*IN_WALL
	check(DepthCutaway.room_shows(view,Vector3(far_wall.x,floor+UNDER_ROOM_CUT,far_wall.y)),label+": the far wall shows up to the room's cut")
	var near_wall := near+toward*IN_WALL
	var near_probe := Vector3(near_wall.x,floor+UNDER_ROOM_CUT,near_wall.y)
	check(not DepthCutaway.room_shows(view,near_probe) and cut.hides(near_probe),label+": the camera side's wall keeps the cave's cut over the hall's floor")
	var beyond := far-toward*BEYOND
	check(not DepthCutaway.room_shows(view,Vector3(beyond.x,floor+UNDER_ROOM_CUT,beyond.y)),label+": beyond the walls the cave's cut holds")
	var outside := view.duplicate()
	outside.erase("room")
	outside.erase("rim")
	check(not DepthCutaway.room_shows(outside,inside),label+": outside the boss area the room cut is off")
	# What goes with the ground by its foot reads the same on the globals.
	var probes: Array[Vector3] = [inside,Vector3(centre.x,floor+OVER_ROOM_CUT,centre.y),Vector3(far_wall.x,floor+UNDER_ROOM_CUT,far_wall.y),near_probe,Vector3(beyond.x,floor+UNDER_ROOM_CUT,beyond.y)]
	for globals: Dictionary in [view,outside]:
		CutawayGlobals.put(CutawayGlobals.CAVE_CUT,float(globals.cut))
		CutawayGlobals.put(DepthCutaway.ROOM_GLOBAL,globals.get("room",Vector4.ZERO))
		CutawayGlobals.put(DepthCutaway.RIM_GLOBAL,globals.get("rim",Vector4.ZERO))
		cut.view = globals
		var agree := probes.all(func(probe: Vector3) -> bool: return CutawayPieces.cut(probe)==cut.hides(probe))
		check(agree,label+": CutawayPieces.cut follows the room's cut %s" % ("inside" if globals.has("room") else "outside"))
	CutawayGlobals.put(CutawayGlobals.CAVE_CUT,DepthCutaway.CAVE_OFF)
	CutawayGlobals.put(DepthCutaway.ROOM_GLOBAL,Vector4.ZERO)
	CutawayGlobals.put(DepthCutaway.RIM_GLOBAL,Vector4.ZERO)
