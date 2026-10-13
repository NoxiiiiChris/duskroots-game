class_name LocalLoadJob
extends LoadJob
## Load of a local or hosted world (A4.95): the four phases read the open
## world's own counters.
##   terrain       chunks of the start area with verified collision
##   spawn         the verified spawn ground (GeneratedWorld.prepare_spawn)
##   surroundings  cover, edit rebuilds and their water in the visible ring
##   warm-up       what the warm sources still load or draw, then the
##                 finished world drawn REVEAL_FRAMES times behind the
##                 loading screen, and REVEAL_TWIN_FRAMES times more with
##                 the ground's other shaders (its twins, as a rule)
## Props, structures and mobs of a chunk are placed when its collision is
## verified, so they stand with the terrain phase.

## Radius round the spawn the first view can show (the camera sees at most
## CAMERA_MAX_SIZE metres up and down, wider across, plus a margin).
const VISIBLE_RING_METRES := 32.0
## GL Compatibility compiles a shader on its first draw: the finished world
## is drawn for this many frames before the screen opens.
const REVEAL_FRAMES := 2
## And for this many more with the ground's twins (TerrainCastShaders: what
## the ground draws with while something is cut away), on the world's own
## meshes: the first cutaway of a session compiled four shaders in one frame
## of 0.8 s (2026-10-13). A world that opens with a cut on draws the files'
## shaders in these frames instead: the form it has not drawn yet.
const REVEAL_TWIN_FRAMES := 2

var world: WorldRoot
## A catalogue world fails when its start falls back to the bootstrap floor;
## a developer or test world plays on that floor.
var fail_on_fallback := true
## Loaders and warm-ups that must finish before the reveal; each answers
## counters() -> Vector2i (done, total).
var warm_sources: Array = []
## The reveal's frames are drawn ones; a window that draws nothing does not
## hold the load (DrawnFrames), and what it then first shows compiles on sight.
var frames := DrawnFrames.new()
var _ring_peak := 0
var _reveal_from := -1
## Whether the reveal has given the ground its other shaders for the moment.
var _twins_shown := false

static func create(target: WorldRoot, request_epoch: int, catalogue_world: bool, sources: Array = []) -> LocalLoadJob:
	var job := LocalLoadJob.new(request_epoch)
	job.world = target
	job.fail_on_fallback = catalogue_world
	job.warm_sources = sources
	return job

func _failure() -> String:
	if not is_instance_valid(world): return "World closed"
	var generated := world as GeneratedWorld
	if fail_on_fallback and generated!=null and generated.status=="FAILED_FALLBACK": return generated.failure
	return ""

func _read(id: String) -> Vector2i:
	var generated := world as GeneratedWorld
	# The bootstrap world and a test world's fallback floor are simply there.
	if generated==null or generated.status=="FAILED_FALLBACK":
		return _warm() if id==WARMUP else Vector2i(1,1)
	match id:
		TERRAIN:
			var read := generated.load_progress()
			var total := maxi(1,int(read.total))
			if generated.status!="LOADING": return Vector2i(total,total)
			# The phase ends when the world says so, not one read earlier.
			return Vector2i(mini(int(read.done),total-1),total)
		SPAWN:
			return Vector2i(1 if generated.status=="READY" else 0,1)
		SURROUNDINGS:
			var pending := generated.start_area_pending(VISIBLE_RING_METRES)
			_ring_peak = maxi(_ring_peak,pending)
			var total := maxi(1,_ring_peak)
			return Vector2i(total-pending,total)
	return _warm()

func _warm() -> Vector2i:
	var done := 0
	var total := 0
	for source: Variant in warm_sources:
		var read: Vector2i = source.counters()
		done += clampi(read.x,0,read.y)
		total += read.y
	var reveal := REVEAL_FRAMES+REVEAL_TWIN_FRAMES
	if done<total:
		_reveal_from = -1
		_show_twins(false)
		return Vector2i(done,total+reveal)
	var now := frames.count()
	if _reveal_from<0: _reveal_from = now
	var shown := now-_reveal_from
	_show_twins(shown>=REVEAL_FRAMES and shown<reveal)
	return Vector2i(total+mini(reveal,shown),total+reveal)

## The ground's materials take the form the cutaway does not ask for now
## (their twins while nothing is cut away) for the reveal's last frames, and
## what it asks for again after them.
func _show_twins(on: bool) -> void:
	if on==_twins_shown: return
	_twins_shown = on
	TerrainCastShaders.cut_in_shadows(CutawayGlobals.active!=on)

func _release() -> void:
	_show_twins(false)
	world = null
	warm_sources = []
