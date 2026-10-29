class_name KindsAhead
extends RefCounted
## A kind loads ahead of residency (the user, 2026-10-15; Codex's read m,
## finding 5). Before it a chunk asked for its kinds' libraries when it
## became resident, and its creatures waited for the load and the build: at
## a kind's first encounter, and again when the player came back after the
## kind had been released (CreatureLibraries). Now the director owns the
## kinds that the chunks within RINGS of the resident area plan, from the
## frame the world's streaming centre comes that near: a chunk is planned a
## ring before the world asks for its ground.
##
## Fail-safe ("bruchsicher"): the ring reads the director's own plan of a
## chunk (MobDirector.chunk_plan), the one its residency spawns by, so a kind
## added there is loaded ahead too. What a resident chunk asks for that the
## ring does not hold is noted (`unplanned`), and so is a residency request
## that had to wait for its load in a run with loader threads (`waits`, with
## how long): the tests and the measuring tool read both. A headless run
## loads at once and so never waits.

## Chunk rings beyond the resident area whose kinds are owned ahead.
const RINGS := 1
## The role the director owns them under (CreatureLibraries).
const ROLE := "ahead_ring"
## The developer switch that leaves the ring out (a reading's comparison).
const OFF_SWITCH := "--no-kinds-ahead"
## Once the ring stands, the chunks a move brings into it are planned nearest
## first within this much of a frame's time (µs, at least one a frame): a
## crossing's whole new row planned in one frame was a hitch of 35 to 50 ms
## at every chunk crossing (user 2026-10-26; Codex). A chunk about to become
## resident is planned at once (ensure). The world start's first laying plans
## the whole ring (its reveal waits for it). After it a chunk's fish plan,
## the costly part (a water scan of every cell: 5 to 8 ms, MEASURED
## 2026-10-29 in release play, so a chunk a frame went over the budget for
## about 7 frames after every crossing), is made on a worker first
## (FishSpawner.prepare) and the chunk planned once it is kept.
const PLAN_BUDGET_USEC := 2000

## Whether the ring is laid at all (the developer switch).
static var enabled := not (OFF_SWITCH in OS.get_cmdline_user_args())
## "<root>@<chunk key>": a root a resident chunk asked for that the ring did
## not hold.
static var unplanned: PackedStringArray = []
## "<roots>@<chunk key>: <ms> ms (until <s> s)": a residency request that
## waited for its libraries, and the run's second it ended in.
static var waits: PackedStringArray = []
## The residency requests still waiting: a number -> "<roots>@<chunk key>"
## and the microsecond it was asked (one whose library was released while it
## waited is never answered, and stays here).
static var open := {}
static var _opened := 0
## Diagnostics for the measuring tool: how often the ring was laid anew and
## its longest work in one frame (ms, the main thread's).
static var laid := 0
static var laid_peak_ms := 0.0

var director: MobDirector
## The streaming centre the ring was last laid round ("": none yet).
var centre := ""
## Chunk key -> Array[String]: the libraries its plan asks for (a Slime
## site's forms once the plain Slime's library is loaded).
var planned := {}
## Chunk key -> its Slime site, while its group's forms are not named yet.
var _sites := {}
## The roots owned under ROLE.
var _owned := {}
## Chunk key -> ChunkCoord: the ring's chunks still to plan, in `_order`
## (nearest the centre first).
var _waiting := {}
var _order: Array[String] = []
## The time a frame's planning may take (µs; PLAN_BUDGET_USEC, a test sets its own).
var budget_usec := PLAN_BUDGET_USEC

static func create(owner: MobDirector) -> KindsAhead:
	var ring := KindsAhead.new()
	ring.director = owner
	return ring

## Lays the ring round the world's streaming centre once it moved (called
## every frame: nothing to do while it stays). A cave's director has its
## whole plan from the mounting, and a fallen-back world streams nothing. A
## stage's streaming stays on its centre: its resident area alone is planned.
## Chunks are planned ring by ring from the centre, so within one laying the
## nearest kinds are asked first (the loader starts its loads in the order
## it was asked; what an earlier laying asked is not put back).
func follow() -> void:
	var world := director.world
	if not enabled or world==null or world.cave!=null or world.status=="FAILED_FALLBACK": return
	if world.runtime==null or world.runtime.center==null: return
	var at: ChunkCoord = world.runtime.center
	if at.key()==centre:
		if not _order.is_empty(): _drain(budget_usec)
		return
	var first := centre==""
	centre = at.key()
	var reach := _resident_radius()+(0 if world.is_stage() else RINGS)
	var near := {}
	_waiting.clear()
	_order.clear()
	for ring in range(reach+1):
		for x in range(at.x-ring,at.x+ring+1):
			for y in range(at.y-ring,at.y+ring+1):
				if maxi(absi(x-at.x),absi(y-at.y))!=ring: continue
				var coord := ChunkCoord.create(x,y)
				if coord==null: continue
				var key := ChunkRuntimeCoordinator.key_for(coord)
				near[key] = true
				if planned.has(key): continue
				_waiting[key] = coord
				_order.append(key)
	for key: String in planned.keys():
		if near.has(key): continue
		planned.erase(key)
		_sites.erase(key)
	laid += 1
	_drain(-1 if first else budget_usec,true)

## Plans the waiting chunks nearest first within `budget_usec` and owns what
## the ring plans (`own`: also when nothing new was planned, the ring having
## moved). A negative budget plans every one at once on the main thread (the
## world start's laying); else a chunk waits until its fish plan, started on
## a worker for every waiting chunk at once, is kept, and at least one kept
## chunk is planned a call.
func _drain(budget_usec: int, own: bool = false) -> void:
	var started := Time.get_ticks_usec()
	var made := {}
	if budget_usec>=0:
		director.fishes.collect()
		for key: String in _order:
			if _waiting.has(key) and not planned.has(key): made[key] = director.fishes.prepare(_waiting[key])
	var left: Array[String] = []
	var spent := false
	for key: String in _order:
		var coord: ChunkCoord = _waiting.get(key)
		if coord==null or planned.has(key):
			_waiting.erase(key)
			continue
		if spent or (budget_usec>=0 and not bool(made.get(key,false))):
			left.append(key)
			continue
		_waiting.erase(key)
		_plan(key,coord)
		own = true
		spent = budget_usec>=0 and Time.get_ticks_usec()-started>=budget_usec
	_order = left
	if own: _own()
	laid_peak_ms = maxf(laid_peak_ms,(Time.get_ticks_usec()-started)/1000.0)

## A chunk about to become resident (MobDirector._on_chunk_resident): planned
## and its kinds owned at once while the ring still waits for it (fail-safe:
## its residency never asks for a kind the ring does not hold).
func ensure(key: String) -> void:
	var coord: ChunkCoord = _waiting.get(key)
	if coord==null: return
	_waiting.erase(key)
	_order.erase(key)
	_plan(key,coord)
	_own()

## The ring's chunks still to plan (tests, the measuring tool).
func pending() -> int:
	return _order.size()

## The chunks round the centre the world keeps resident (its streaming
## configuration's active radius).
func _resident_radius() -> int:
	var config: WorldGenerationConfig = director.world.runtime.config
	return int(config.get_value("active_radius")) if config!=null else int(ChunkRuntimeCoordinator.STREAMING.active_radius)

func _plan(key: String, coord: ChunkCoord) -> void:
	var roots: Array[String] = []
	for entry: Dictionary in director.chunk_plan(key,coord):
		for root: String in entry.roots:
			if not roots.has(root): roots.append(root)
		if entry.has("site"): _sites[key] = entry.site
	planned[key] = roots

## Owns what the ring plans and lets go of what it plans no more (gone after
## the grace unless another owner keeps it).
func _own() -> void:
	var wanted := {}
	for roots: Array[String] in planned.values():
		for root: String in roots: wanted[root] = true
	for root: String in _owned.keys():
		if wanted.has(root): continue
		_owned.erase(root)
		CreatureLibraries.disown(root,director,ROLE)
	var fresh: Array[String] = []
	for root: String in wanted:
		# Self-healing: a root released past the ring (a test's release) is asked anew.
		if _owned.has(root) and CreatureLibraries.owned_by(root,director,ROLE): continue
		_owned[root] = true
		fresh.append(root)
	if not fresh.is_empty(): director.frame_loader.request(fresh,func() -> void: pass,director,ROLE)
	# Asked again at every move while sites wait: a call waiting for a
	# library that was released meanwhile is dropped by the loader (forget).
	if not _sites.is_empty(): director.frame_loader.request([SlimeMotion.DATA_ROOT] as Array[String],_name_forms,director,ROLE)

## A Slime site's group takes its element from the biome its site lies in:
## its form's library and the lump it spits are named from the plain
## Slime's data, so once that is loaded (at once in a headless run). The
## biome is the generator's, which the site's resident cell carries too. A
## plain Slime that failed to load names nothing (its residency spawns none
## either); its sites are tried again when the ring moves.
func _name_forms() -> void:
	if _sites.is_empty() or CreatureFrameLoader.failed_roots.has(SlimeMotion.DATA_ROOT) or director.world==null: return
	for key: String in _sites:
		if not planned.has(key): continue
		var site: Dictionary = _sites[key]
		var roots: Array[String] = planned[key]
		for root: String in MobDirector.group_roots(site,director.planned_biome(Vector3(site.x,0.0,site.z))):
			if not roots.has(root): roots.append(root)
	_sites.clear()
	_own()

## The world start's reading (MobDirector.counters, the load's warm-up
## phase): the ring's libraries as (done, total), so the reveal waits for
## the kinds of the start area and the ring (the user, 2026-10-16: 28 kinds
## were still loading when play began). The ring holds the resident area's
## kinds too, from the same plan. A library that failed counts as done (its
## spawns are skipped); Slime sites whose forms are not named yet while the
## plain Slime may still load are one more not done. Fail-safe: the reading
## lays the ring itself (the director's frame may not have come yet), and
## where no ring can be laid (the switch, a cave, a world that fell back, no
## streaming centre) nothing holds the reveal, so it never waits for good.
func counters() -> Vector2i:
	var world := director.world
	if not enabled or world==null or world.cave!=null or world.status=="FAILED_FALLBACK": return Vector2i.ZERO
	follow()
	if centre=="": return Vector2i.ZERO
	var roots := {}
	for planned_roots: Array[String] in planned.values():
		for root: String in planned_roots: roots[root] = true
	# Self-healing (Codex's read q): a library released while the load waits, its waiting calls
	# dropped, is asked anew even with the centre standing, the Slime sites' call with it; nothing
	# is asked twice while it still loads for the ring.
	var watched := roots.keys()
	if not _sites.is_empty(): watched.append(SlimeMotion.DATA_ROOT)
	if watched.any(func(root: String) -> bool: return not CreatureLibraries.owned_by(root,director,ROLE)): _own()
	var done := 0
	for root: String in roots:
		if director.frame_loader.loaded(root): done += 1
	var total := roots.size()
	if not _sites.is_empty() and not CreatureFrameLoader.failed_roots.has(SlimeMotion.DATA_ROOT): total += 1
	return Vector2i(done,total)

## Lets go of everything (a world that fell back, a reload); the next
## follow lays the ring anew.
func clear() -> void:
	CreatureLibraries.disown_role(director,ROLE)
	planned.clear()
	_sites.clear()
	_owned.clear()
	_waiting.clear()
	_order.clear()
	centre = ""

## Tests and the measuring tool: the notes forgotten.
static func forget_notes() -> void:
	unplanned.clear()
	waits.clear()
	open.clear()
	laid = 0
	laid_peak_ms = 0.0

## A residency request starts waiting: its number for `answered`.
static func waiting(what: String, asked_usec: int) -> int:
	_opened += 1
	open[_opened] = [what,asked_usec]
	return _opened

## A residency request that waited is answered: its wait is noted.
static func answered(number: int) -> void:
	if not open.has(number): return
	var now := Time.get_ticks_usec()
	waits.append("%s: %.0f ms (until %.1f s)" % [open[number][0],(now-int(open[number][1]))/1000.0,now/1000000.0])
	open.erase(number)

## The measuring tool's line: the notes and the laying's cost.
static func report() -> String:
	var still := PackedStringArray()
	var now := Time.get_ticks_usec()
	for number: int in open: still.append("%s: %.0f ms so far" % [open[number][0],(now-int(open[number][1]))/1000.0])
	return "laid %d times, the longest %.2f ms; waited at residency %d: %s; still waiting %d: %s; unplanned %d: %s" % [
		laid,laid_peak_ms,waits.size(),", ".join(waits),still.size(),", ".join(still),unplanned.size(),", ".join(unplanned)]
