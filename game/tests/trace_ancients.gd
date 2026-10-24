extends RefCounted
## The Ancients' cases of the golden trace (tests/trace_creatures.gd;
## Documentation/plan/creature-architecture.md 13.2 7a and 13.4.9):
## Sylvaroth and Gaiathyr on a small physical world (a floor, a wall; grass
## west of the origin, stone east of it, snow far north, swamp far south,
## desert far east), loaded as the stage loads one (AncientActor.when_loaded,
## through a loader that answers a fixed number of ticks after each request:
## a cold load the same every run) and led through their script API: crystal
## pulses under the soil, the emergence, a light and a heavy hit, a hit while
## held and while walking (held off), a hold, a freeze and their release, a
## walk in each gait (its turns, start, loop and stop), a walk path, a walk
## the wall blocks, a teleport, every clip that deals blows (its volleys
## meeting a bystander and the player once), the clip that carries the body,
## a change of speed and glow, the submersion; and the ground sets: a swap
## to the default set and back, a late swap (the set wanted before it is
## held), a set released while it loads and asked for again, a set that fails
## to load, a second figure owning a set with the first.
## A tick records its mind (clip, pose and its time, hold, walk phase, way,
## gait and strides, pulses, reaction), its body (position, velocity,
## facing, contact, cover), its feet, what it shows (each sprite through
## tests/trace_elementals.gd's sprite line: clip, frame, place, drawn
## rectangle, the frame's strip and region, every pass with its effective
## values, the sun twin; the chest light; the ground set worn and wanted) and
## its ground sets (owned, held, owners). Signals, loads and blows are logged
## as they happen. Each case fails the run unless what it is for happened
## (MISSING in the log). Its entity stays null: an Ancient is a presence.

const ElementalTrace := preload("res://tests/trace_elementals.gd")
const GroundTrace := preload("res://tests/trace_ground_effects.gd")
const CASES: Array[String] = ["sylvaroth","gaiathyr"]
## Every Ancient's export root (AncientActor.data_root).
const RUNTIME := "res://assets/runtime/ancients/%s/"
## The ground key of a set (CreatureLibraries.part with the set's part name).
const SET_PART := "set:"
const SECONDS_LIMIT := 240.0
## Ticks between a request and its answer (a cold load).
const LOAD_TICKS := 12
## The biomes of the trace world: grass west of the origin, stone east of
## it; beyond these lines snow (north), swamp (south), desert (east) (m).
const SNOW_FROM_Z := -60.0
const SWAMP_FROM_Z := 60.0
const DESERT_FROM_X := 90.0
## Where it comes out (stone), and the places of its walks and teleports (m).
const SPAWN := Vector3(6.0,0.0,0.0)
const GRASS_AT := Vector3(-7.0,0.0,1.5)
const PATH := [Vector3(-2.0,0.0,6.0),Vector3(4.0,0.0,3.0),Vector3(8.0,0.0,-1.0)]
const SNOW_AT := Vector3(6.0,0.0,-70.0)
const SWAMP_AT := Vector3(6.0,0.0,70.0)
const DESERT_AT := Vector3(100.0,0.0,0.0)
const SECOND_AT := Vector3(3.0,0.0,-72.0)
## A wall across the way east of the spawn (m): centre, size.
const WALL_AT := Vector3(14.0,2.0,0.0)
const WALL_SIZE := Vector3(1.0,4.0,12.0)
const BLOCKED_GOAL := Vector3(20.0,0.0,0.0)
## The player's and the bystander's distance ahead of it while it deals
## its blows (m), the bystander beside the player.
const FOE_AHEAD_M := 2.4
const BYSTANDER_SIDE_M := 0.5
## The blows dealt to it: below and above its stagger damage.
const LIGHT_HIT := 6.0
const HEAVY_HIT := 45.0
const PULSES := 3
const PULSE_S := 1.2
## Seconds it holds still between steps, and stands hidden while it pulses.
const PAUSE_S := 0.6
const HIDDEN_S := 4.0
const HOLD_POSE := 2
## Its speed and glow for one clip.
const FAST := 1.6
const BRIGHT := 2.0
## The grace the sets' sweep is run with (fake seconds: the run never waits).
const SWEEP_START := 1000.0
## Every clip that deals blows or carries the body, per Ancient.
const BLOW_CLIPS := {"sylvaroth":["root_spikes","thorn_volley","swipe_combo","attack_primordial","roar"],
	"gaiathyr":["basalt_pillars","attack_primordial","fist_combo","boulder_throw","crystal_volley","roar","chest_drum","rock_shell_close","tectonic_leap"]}
## A clip it plays faster and brighter.
const FAST_CLIP := "calm"
## Its walk's fields: old member names -> where the move to AncientWalk keeps
## them (AncientActor.walk), read by whichever holds them.
const WALK_FIELDS := {"_walk":"phase","_path":"path","_after_walk":"after","_gait_name":"gait_name","_gait":"gait","_loop_left":"loop_left",
	"_stride":"stride","_heading":"heading"}
const MIND_FIELDS: Array[String] = ["_pose_ms","_held","_done","_walk","_path","_after_walk","_gait_name","_gait","_loop_left","_stride","_heading",
	"_pulses_left","_pulse_interval","_pulse_clock","_pulse","_depth_share","_teleported","_reacting"]

## Stands in for the app an Ancient is loaded and spawned by.
class TraceApp extends Node:
	var player: CharacterBody3D
	var world_root: Node3D

## The trace world's ground: its biomes by place; a chunk's arrival is its signal.
class TraceGround extends Node3D:
	signal chunk_resident(key: String, coord: ChunkCoord)
	func cell_at(x: float, z: float) -> Dictionary:
		if x>=DESERT_FROM_X: return {"biome":"desert"}
		if z<=SNOW_FROM_Z: return {"biome":"snow"}
		if z>=SWAMP_FROM_Z: return {"biome":"swamp"}
		return {"biome":"stone" if x>=0.0 else "grass"}

## The loader a figure is loaded by: it answers each request LOAD_TICKS
## ticks later (`step` once a tick), building and adopting a key as
## CreatureFrameLoader does (a builder told for the key, else the one
## builder, adopted only when it can be shown); a key released before its
## answer is dropped with its waiting calls (its generation, `forget`), a key
## named in `failing` fails.
class TraceLoader extends CreatureFrameLoader:
	var log: Array[String]
	var failing: Array[String] = []
	var tick := 0
	var _pending: Array[Dictionary] = []
	var _failed := {}

	func request(roots: Array[String], then: Callable, owner: Object, role: String = "") -> void:
		var generations := {}
		for key: String in roots:
			asked[key] = true
			CreatureLibraries.own(key,owner,role)
			generations[key] = CreatureLibraries.generation(key)
		log.append("load ask %s role=%s ready=%s" % [",".join(PackedStringArray(roots)),role,str(roots.all(loaded))])
		if roots.all(loaded):
			then.call()
			return
		_pending.append({"keys":roots,"then":then,"due":tick+LOAD_TICKS,"generations":generations})

	func step() -> void:
		tick += 1
		for wait: Dictionary in _pending.duplicate():
			if int(wait.due)>tick or not _pending.has(wait): continue
			_pending.erase(wait)
			for key: String in wait.keys: _settle(key,int(wait.generations[key]))
			log.append("load done %s" % ",".join(PackedStringArray(wait.keys)))
			if (wait.then as Callable).is_valid(): wait.then.call()

	func _settle(key: String, generation: int) -> void:
		if held(key) or _failed.has(key): return
		if generation!=CreatureLibraries.generation(key):
			log.append("load dropped %s" % key)
			return
		if failing.has(key):
			_failed[key] = true
			log.append("load failed %s" % key)
			return
		# The builders an old figure told the loader, else the one builder (package 7).
		var custom: Dictionary = get("builders") if "builders" in self else {}
		if custom.has(key):
			(custom[key][1] as Callable).call(key,(custom[key][0] as Callable).call(key))
			return
		var built := CreatureLibraryBuilder.build_library(key)
		if LookContract.loaded(built): Creature.adopt_library(key,built)
		else:
			_failed[key] = true
			log.append("load failed %s" % key)

	func loaded(key: String) -> bool:
		return held(key) or _failed.has(key)

	func failed(key: String) -> bool:
		return _failed.has(key)

	func forget(key: String) -> void:
		_pending = _pending.filter(func(wait: Dictionary) -> bool: return not (wait.keys as Array).has(key))
		_failed.erase(key)
		super.forget(key)

var tree: SceneTree
var log: Array[String]
var foe: CharacterBody3D
var failed := false
var _app: TraceApp
var _tail: ElementalTrace.TraceTail
var _loader: TraceLoader
var _bystander: CharacterBody3D
var _sprites: ElementalTrace
var _seen := {}
var _finished := {}
var _arrived := 0
var _blocked := 0

func _init(on_tree: SceneTree, into: Array[String], player: CharacterBody3D) -> void:
	tree = on_tree
	log = into
	foe = player
	# Its sprites are logged by the Elementals' sprite line (one rule for the layered figures).
	_sprites = ElementalTrace.new(on_tree,into,player)

func run(id: String) -> void:
	log.append("scenario %s" % id)
	_seen = {}
	_finished = {}
	_arrived = 0
	_blocked = 0
	_world()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_root(id)+"library.json"))
	var runtime: Dictionary = data.runtime
	var root := _root(id)
	var actor: AncientActor = null
	var second: AncientActor = null
	var spawned := [null]
	# A cold load as the stage loads one: its base, then the set of its spot.
	AncientActor.when_loaded(_app,id,func() -> void:
		spawned[0] = AncientActor.spawn(_app,id,SPAWN,"south",true)
		log.append("spawned %s" % str(spawned[0]!=null)),_app,"stage",SPAWN)
	var queue: Array[String] = []
	var step := "load"
	var step_from := 0
	var step_logged := ""
	var hit_while_walking := false
	var blow_clip := ""
	var ticks := int(SECONDS_LIMIT*Engine.physics_ticks_per_second)
	for tick in range(ticks):
		var since := float(tick-step_from)/float(Engine.physics_ticks_per_second)
		if actor==null and spawned[0]!=null:
			actor = spawned[0]
			_wire(actor,"ancient")
		var idle := actor!=null and not actor.is_walking() and actor.clip in [str(runtime.idle_clip),str(runtime.rest_clip)] and not bool(actor.get("_reacting"))
		if actor!=null:
			_seen["clip "+actor.clip] = true
			# A turn of a walk ends in its next phase (no clip_finished).
			if int(runtime.turns.get(actor.clip,0))!=0: _seen["turn"] = true
		match step:
			"load":
				if actor!=null:
					actor.pulse_crystal(PULSES,PULSE_S)
					step = "hidden"
			"hidden":
				if since>=HIDDEN_S:
					actor.play("emerge")
					step = "emerge"
			"emerge":
				# A one-shot holds its last pose: the idle clip is played after it.
				if _finished.has("emerge") and since>=PAUSE_S:
					_seen["emerge"] = true
					actor.play(str(runtime.idle_clip))
					step = "idle"
			"idle":
				if since>=PAUSE_S:
					log.append("light hit %s" % str(actor.take_hit(LIGHT_HIT,foe.global_position)))
					step = "light_hit"
			"light_hit":
				if idle and since>=PAUSE_S:
					log.append("heavy hit %s" % str(actor.take_hit(HEAVY_HIT,foe.global_position)))
					step = "heavy_hit"
			"heavy_hit":
				if idle and since>=PAUSE_S:
					actor.hold(HOLD_POSE)
					log.append("held hit %s" % str(actor.take_hit(HEAVY_HIT,foe.global_position)))
					step = "held"
			"held":
				if since>=PAUSE_S:
					_seen["held"] = actor.clip==str(runtime.idle_clip)
					actor.release()
					actor.freeze()
					step = "frozen"
			"frozen":
				if since>=PAUSE_S:
					actor.release()
					actor.walk_to(GRASS_AT)
					hit_while_walking = false
					step = "walk_grass"
			"walk_grass":
				if not hit_while_walking and actor.is_walking() and since>=PAUSE_S*2.0:
					hit_while_walking = true
					log.append("walking hit %s" % str(actor.take_hit(HEAVY_HIT,foe.global_position)))
				if _arrived>=1 and idle:
					_seen["walk"] = true
					actor.walk_path(PATH,"","slow")
					step = "walk_path"
			"walk_path":
				if _arrived>=2 and idle:
					_seen["walk_path"] = true
					var gaits := actor.gaits()
					actor.walk_to(GRASS_AT,"",str(gaits[gaits.size()-1]))
					step = "walk_last_gait"
			"walk_last_gait":
				if _arrived>=3 and idle:
					actor.walk_to(SPAWN,"","march")
					step = "walk_march"
			"walk_march":
				if _arrived>=4 and idle:
					actor.walk_to(BLOCKED_GOAL)
					step = "blocked"
			"blocked":
				if _arrived>=5 and idle:
					_seen["blocked"] = _blocked>=1
					queue.assign(BLOW_CLIPS[id])
					step = "blows"
			"blows":
				# A one-shot holds its last pose: the idle clip is played after it.
				if not blow_clip.is_empty() and _finished.has(blow_clip):
					_finished.erase(blow_clip)
					blow_clip = ""
					actor.play(str(runtime.idle_clip))
					step_from = tick
				elif blow_clip.is_empty() and idle and since>=PAUSE_S:
					if queue.is_empty():
						actor.speed = FAST
						actor.glow = BRIGHT
						actor.play(FAST_CLIP)
						step = "fast"
					else:
						blow_clip = queue.pop_front()
						_place_ahead(actor)
						log.append("play %s %s" % [blow_clip,str(actor.play(blow_clip))])
						_seen["blow "+blow_clip] = true
			"fast":
				if _finished.has(FAST_CLIP):
					actor.speed = 1.0
					actor.glow = AncientActor.DEFAULT_GLOW
					actor.play(str(runtime.idle_clip))
					# A late swap: on snow before its set is held.
					actor.teleport(SNOW_AT)
					step = "snow"
			"snow":
				if actor.ground_set=="snow" and since>=PAUSE_S:
					_seen["late_swap"] = true
					# A second figure on the snow owns the snow set with it.
					second = AncientActor.spawn(_app,id,SECOND_AT,"east")
					if second!=null: _wire(second,"second")
					step = "second"
			"second":
				if since>=PAUSE_S*2.0:
					_seen["second"] = second!=null and CreatureLibraries.owners(_set_key(root,"snow"))==2
					second.queue_free()
					second = null
					actor.teleport(SWAMP_AT)
					step = "swamp_asked"
			"swamp_asked":
				# Asked; gone again before it is there, and let go after its grace.
				if since>=2.0/float(Engine.physics_ticks_per_second):
					actor.teleport(SPAWN)
					step = "swamp_left"
			"swamp_left":
				if tick-step_from==1: _sweep("left swamp")
				if since>=float(LOAD_TICKS)/float(Engine.physics_ticks_per_second)+PAUSE_S:
					_seen["released_loading"] = not CreatureLibraries.held(_set_key(root,"swamp"))
					actor.teleport(SWAMP_AT)
					step = "swamp_again"
			"swamp_again":
				if actor.ground_set=="swamp" and since>=PAUSE_S:
					_seen["reentry"] = true
					_loader.failing.append(_set_key(root,"desert"))
					actor.teleport(DESERT_AT)
					step = "desert"
			"desert":
				if since>=float(LOAD_TICKS)/float(Engine.physics_ticks_per_second)+PAUSE_S:
					_seen["failure"] = actor.ground_set!="desert" and _loader.failed(_set_key(root,"desert"))
					actor.teleport(SPAWN)
					actor.play("submerge")
					step = "submerge"
			"submerge":
				if _finished.has("submerge") and since>=PAUSE_S:
					_seen["submerge"] = true
					actor.pulse_crystal(1,PULSE_S)
					step = "end"
			"end":
				if since>=PULSE_S+PAUSE_S: break
		if step!=step_logged:
			step_logged = step
			step_from = tick
			log.append("step %s" % step)
		_loader.step()
		await tree.physics_frame
		await _tail.processed
		log.append("atick %d foe=%s" % [tick,str(foe.global_position)])
		if actor!=null and is_instance_valid(actor): _actor_lines(actor,"ancient")
		if second!=null and is_instance_valid(second): _actor_lines(second,"second")
		_set_lines(root,data)
	if step!="end": log.append("STUCK %s" % step)
	var wanted: Array[String] = ["emerge","clip "+str(runtime.hit_clip),"clip "+str(runtime.stagger_clip),"held","walk","walk_path","blocked","late_swap","second","released_loading","reentry","failure",
		"submerge","turn","struck","volley","pulse_hidden"]
	for clip: String in BLOW_CLIPS[id]: wanted.append("blow "+clip)
	for name: String in wanted:
		if _seen.get(name,false)==true: continue
		log.append("MISSING %s" % name)
		push_error("TRACE_CREATURES: %s never showed %s" % [id,name])
		failed = true
	_clear()
	await tree.process_frame
	await tree.process_frame
	log.append("left after %s: %d under the root" % [id,tree.root.get_child_count()])

static func _root(id: String) -> String:
	return AncientActor.data_root(id)

static func _set_key(root: String, ground: String) -> String:
	return CreatureLibraries.part(root,SET_PART+ground)

## Every set's key whose owners are gone for longer than the grace is
## released (fake times: the run never waits).
func _sweep(label: String) -> void:
	CreatureLibraries.sweep(SWEEP_START,true)
	var due := CreatureLibraries.sweep(SWEEP_START+CreatureLibraries.GRACE_S+1.0,true)
	log.append("sweep %s released=%s" % [label,",".join(due)])

## The player and the bystander straight ahead of it, within its blows' reach.
func _place_ahead(actor: AncientActor) -> void:
	var ahead := CardinalFacing.screen_to_world(OctantFacing.screen_vector(actor.facing)).normalized()
	var side := ahead.cross(Vector3.UP).normalized()
	foe.global_position = actor.global_position+ahead*FOE_AHEAD_M
	_bystander.global_position = actor.global_position+ahead*FOE_AHEAD_M+side*BYSTANDER_SIDE_M

## The floor, the wall, the ground's biomes, the bystander and the loader.
func _world() -> void:
	_app = TraceApp.new()
	_app.name = "TraceApp"
	_app.player = foe
	tree.root.add_child(_app)
	_loader = TraceLoader.new()
	_loader.name = CreatureFrameLoader.SHARED_NAME
	_loader.log = log
	_loader.threaded = true
	_app.add_child(_loader)
	_app.world_root = TraceGround.new()
	_app.world_root.name = "TraceWorldRoot"
	tree.root.add_child(_app.world_root)
	_tail = ElementalTrace.TraceTail.new()
	_tail.name = "TraceTail"
	_tail.process_priority = ElementalTrace.TAIL_PRIORITY
	tree.root.add_child(_tail)
	var floor_body := StaticBody3D.new()
	floor_body.name = "TraceFloor"
	floor_body.collision_layer = PhysicsLayers.GROUND
	floor_body.collision_mask = 0
	_app.world_root.add_child(floor_body)
	_box(floor_body,Vector3(0.0,-1.0,0.0),Vector3(320.0,2.0,320.0))
	var wall := StaticBody3D.new()
	wall.name = "TraceWall"
	wall.collision_layer = PhysicsLayers.SOLID_PROPS
	wall.collision_mask = 0
	_app.world_root.add_child(wall)
	_box(wall,WALL_AT,WALL_SIZE)
	_bystander = CharacterBody3D.new()
	_bystander.name = "TraceBystander"
	_app.world_root.add_child(_bystander)
	_bystander.global_position = Vector3(-40.0,0.0,0.0)
	var impacts: Variant = tree.get("impacts")
	if impacts!=null: impacts.creatures = [_bystander] as Array[Node3D]

static func _box(body: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)

func _clear() -> void:
	var impacts: Variant = tree.get("impacts")
	if impacts!=null: impacts.creatures = [] as Array[Node3D]
	if is_instance_valid(_app):
		_app.world_root.queue_free()
		_app.queue_free()
	if is_instance_valid(_tail): _tail.queue_free()

func _wire(actor: AncientActor, label: String) -> void:
	actor.clip_finished.connect(func(clip: String) -> void:
		_finished[clip] = true
		log.append("%s finished %s" % [label,clip]))
	actor.arrived.connect(func() -> void:
		if label=="ancient": _arrived += 1
		log.append("%s arrived %s" % [label,str(actor.global_position)]))
	actor.blocked.connect(func(at: Vector3) -> void:
		if label=="ancient": _blocked += 1
		log.append("%s blocked %s" % [label,str(at)]))
	actor.struck.connect(func(blow: Dictionary, report: Dictionary) -> void:
		_seen["struck"] = true
		if blow.has("spare") and not (blow.spare as Array).is_empty(): _seen["volley"] = true
		log.append("%s struck %s pose=%d at=%s reach=%s dmg=%s spare=[%s] player=%s hit=[%s]" % [label,actor.clip,actor.pose,str(blow.at),str(blow.reach),str(blow.damage),
			GroundTrace.ids_of(blow.get("spare",[]),foe),str(report.get("player",false)),GroundTrace.ids_of(report.get("hit",[]),foe)]))
	actor.cue.connect(func(id: String, semantic: String, at: Vector3) -> void:
		if semantic=="crystal_pulse" and not actor.shown: _seen["pulse_hidden"] = true
		log.append("%s cue %s %s %s" % [label,id,semantic,str(at)]))

# --- what is logged ----------------------------------------------------------------

## A field of its mind, wherever the actor keeps it (its walk's in AncientWalk
## after the move).
static func _field(actor: AncientActor, field: String) -> Variant:
	if field in actor: return actor.get(field)
	var walk: Variant = actor.get("walk")
	if walk is Object and WALK_FIELDS.has(field) and str(WALK_FIELDS[field]) in walk: return (walk as Object).get(str(WALK_FIELDS[field]))
	return "<none>"

func _actor_lines(actor: AncientActor, label: String) -> void:
	var mind := PackedStringArray()
	for field: String in MIND_FIELDS: mind.append("%s=%s" % [field.trim_prefix("_"),str(_field(actor,field))])
	log.append("%s mind clip=%s pose=%d facing=%s shown=%s speed=%s glow=%s walking=%s done=%s %s" % [label,actor.clip,actor.pose,actor.facing,str(actor.shown),
		str(actor.speed),str(actor.glow),str(actor.is_walking()),str(actor.is_done())," ".join(mind)])
	log.append("%s body p=%s v=%s layer=%d mask=%d air=%d lift=%s cover=%s entity=%s" % [label,str(actor.global_position),str(actor.velocity),actor.collision_layer,
		actor.collision_mask,actor.contact.air,str(actor.contact.lift()),str(actor.is_in_group(GroundCoverField.ACTOR_GROUP)),str(actor.get("entity"))])
	var feet := PackedStringArray()
	for foot: ActorFeet.Foot in actor.feet.feet:
		var shadow := foot.contact_shadow
		feet.append("%s %s r=%s w=%s shadow=%s" % [str(foot.global_position),str(foot.planted),str(foot.radius),str(foot.weight),
			("%s %s" % [str(shadow.visible),str(shadow.global_transform)]) if shadow!=null and is_instance_valid(shadow) else "-"])
	log.append("%s feet %s" % [label," | ".join(feet)])
	var figure: Node3D = actor.look
	var owned: Array = actor.ground.owned()
	owned.sort()
	log.append("%s look at=%s worn=%s wanted=%s owned=%s light=[%s]" % [label,str(figure.position),str(figure.get("ground_set")),str(figure.get("wanted_set")),
		str(owned),_sprites._light_line(figure.get("light"))])
	for part: String in ["visual","fx_visual"]: log.append("%s %s %s" % [label,part,_sprites._sprite_line(figure.get(part))])

## Each ground set of the export: its key held, and by how many owners; the
## sets the figure owns.
func _set_lines(root: String, data: Dictionary) -> void:
	var sets := PackedStringArray(["base held=%s owners=%d" % [str(CreatureLibraries.held(root)),CreatureLibraries.owners(root)]])
	for ground: Variant in data.fx.grounds:
		var key := _set_key(root,str(ground))
		sets.append("%s held=%s owners=%d" % [str(ground),str(CreatureLibraries.held(key)),CreatureLibraries.owners(key)])
	log.append("sets "+" ".join(sets))
