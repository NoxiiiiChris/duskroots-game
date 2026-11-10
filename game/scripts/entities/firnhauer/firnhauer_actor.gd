class_name FirnhauerActor
extends Creature
## A Firnhauer, its juvenile or its calf in the world, without a mind yet (user 2026-10-31: the technique and a test stage; the herd,
## its drops and its spawn come with phase A7): its body stands through ActorContact, walks by its gaits (GaitWalker,
## led by whoever leads it), each foot lands by itself (ActorFeet, Footfalls), and it plays a clip it is told to while
## it rests. Its load units are asked for when a clip wants them and owned until it lets go (let_go_of_unit).
## Spawned through `spawn`, its base unit loaded before (`when_loaded`). Fails closed: a library it cannot show leaves
## it inert.

const KINDS := {"firnhauer":"res://assets/runtime/creatures/firnhauer/v1/","firnhauer_juvenile":"res://assets/runtime/creatures/firnhauer_juvenile/v1/",
	"firnhauer_calf":"res://assets/runtime/creatures/firnhauer_calf/v1/"}
## The role it owns its base and its units under (CreatureLibraries).
const BASE_ROLE := "firnhauer"
const UNIT_ROLE := "firnhauer:"
## A spawn's ground is probed from this far above it (m).
const SPAWN_PROBE_M := 40.0

var kind := "firnhauer"
var app: Node
var root := ""
var data: Dictionary = {}
var runtime: Dictionary = {}
var look: FirnhauerFigure
## Its sprite (SimTiers eases it, its figure lifts it).
var visual: AnimatedSprite3D
var walker: GaitWalker
var feet: ActorFeet
## The clip it was told to play ("": it rests or walks), how many cycles are left, its pose and the time in it.
var told_clip := ""
var told_cycles := 0
var told_pose := 0
var _told_ms := 0.0
var _way := Vector3.ZERO
var _gait := ""
var _look_at := Vector3.ZERO
var _set_down := false
var _share := 1.0
var _asked := {}

## Calls `then` once the base unit of `of_kind` is loaded (`owner` owns it until its actor does).
static func when_loaded(owner_app: Node, of_kind: String, then: Callable, owner: Object, role: String = "") -> void:
	CreatureFrameLoader.of(owner_app).request([str(KINDS[of_kind])] as Array[String],then,owner,role)

## Adds it to the world at `at` (ground snapped), facing `face`; null when it cannot be shown (fails closed).
static func spawn(owner_app: Node, of_kind: String, at: Vector3, face: String = "south") -> FirnhauerActor:
	var actor := FirnhauerActor.new()
	actor.kind = of_kind
	actor.app = owner_app
	actor.facing = face if face in OctantFacing.DIRECTIONS else "south"
	actor.name = of_kind.capitalize().replace(" ","")
	ActorContact.enter(owner_app.world_root,actor,at)
	if actor.data.is_empty():
		actor.queue_free()
		return null
	var hit := actor._probe(at.x,at.z,at.y+SPAWN_PROBE_M)
	actor.global_position = Vector3(at.x,float(hit.position.y) if hit.has("position") else at.y,at.z)
	actor.contact.reset()
	return actor

func _ready() -> void:
	collision_layer = PhysicsLayers.MOBS
	collision_mask = PhysicsLayers.MOB_MASK
	root = str(KINDS.get(kind,""))
	var library := Creature.library_of(root) if not root.is_empty() else {}
	CreatureLibraries.own(root,self,BASE_ROLE)
	look = FirnhauerFigure.new()
	look.root = root
	add_child(look)
	if not LookContract.loaded(library) or not look.configure(library):
		push_warning("FirnhauerActor: no library to show for "+kind)
		set_process(false)
		set_physics_process(false)
		return
	data = library.data
	runtime = data.runtime
	visual = look.visual
	var radius := float(runtime.body_radius_m)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = maxf(radius*2.0,float(runtime.body_height_m))
	shape.shape = capsule
	shape.position.y = capsule.height*0.5
	add_child(shape)
	set_meta(GroundCoverField.DEPTH_RADIUS_META,radius)
	set_meta(GroundCoverField.PUSH_RADIUS_META,float(runtime.push_radius_m))
	# Its sprite's window in the cover spans its whole width; each foot pushes the cover and leaves its print, as an Ancient's.
	set_meta(GroundCoverField.DEPTH_WIDTH_META,float(runtime.depth_half_width_m))
	set_meta(GroundCoverField.OWN_FOOTFALLS_META,true)
	set_meta(GroundCoverField.SINK_META,float(runtime.cover_sink_m))
	add_to_group(GroundCoverField.ACTOR_GROUP)
	add_to_group(GaitWalker.GROUP)
	contact = ActorContact.new(self,radius,_probe)
	Footfalls.follow(self,contact,float(runtime.footfall_weight))
	walker = GaitWalker.new(data,facing)
	_share = GaitMotion.depth_share(float(data.camera_elevation_deg))
	feet = ActorFeet.new()
	add_child(feet)
	var count := (data.feet_m[str(runtime.rest_clip)][0] as Array).size()
	feet.configure(count,float(runtime.foot_radius_m),float(runtime.footfall_weight),Vector2.ZERO,float(runtime.footfall_surface_db))
	feet.step_gap_m = float(runtime.foot_step_gap_m)
	feet.planted_m = float(runtime.foot_planted_m)

func _probe(x: float, z: float, from_y: float) -> Dictionary:
	return MobFooting.probe(get_world_3d().direct_space_state,x,z,from_y,[get_rid()])

## It plays `clip` for `cycles` cycles from the rest, once its unit is held (asked for here); false while it cannot
## yet (it walks, or the unit is on its way) or never (no such clip).
func play(clip: String, cycles: int = 1) -> bool:
	if data.is_empty() or not data.timing_ms.has(clip) or not walker.resting() or not want(clip): return false
	told_clip = clip
	told_cycles = cycles
	told_pose = 0
	_told_ms = 0.0
	return true

## Whether what shows `clip` is held; asks for its load unit where it is not.
func want(clip: String) -> bool:
	return want_unit(look.unit_of(clip))

## As `want`, for a load unit ("": the base, always held).
func want_unit(unit: String) -> bool:
	if unit.is_empty() or look.holds(unit): return true
	if not _asked.has(unit):
		_asked[unit] = true
		var key := CreatureLibraries.part(root,unit)
		var loader := CreatureFrameLoader.of(app)
		# A run without loader threads builds it at once, as every library there is.
		if not loader.threaded:
			CreatureLibraries.own(key,self,UNIT_ROLE+unit)
			Creature.library_of(key)
			return look.hold_unit(unit)
		loader.request([key] as Array[String],func() -> void: look.hold_unit(unit),self,UNIT_ROLE+unit)
	return false

## It no longer needs `unit`: its look lets go and CreatureLibraries releases it after its grace.
func let_go_of_unit(unit: String) -> void:
	if unit.is_empty() or (told_clip!="" and look.unit_of(told_clip)==unit): return
	look.let_go(unit)
	_asked.erase(unit)
	CreatureLibraries.disown(CreatureLibraries.part(root,unit),self,UNIT_ROLE+unit)

## The clip it shows and its pose.
func shown_clip() -> String:
	if not told_clip.is_empty(): return told_clip
	return walker.clip if not walker.clip.is_empty() else str(runtime.rest_clip)

func shown_pose() -> int:
	return told_pose if not told_clip.is_empty() else (walker.pose if not walker.clip.is_empty() else 0)

func _physics_process(delta: float) -> void:
	delta = SimTiers.step(self,delta)
	if delta<=0.0: return
	if walker.led:
		_way = walker.led_way
		_gait = walker.led_gait
		_look_at = walker.led_look
	else:
		_way = Vector3.ZERO
		_look_at = Vector3.ZERO
	if contact.paddling():
		_way = contact.shore_way()
		_gait = str(walker.gait if not walker.gait.is_empty() else "walk")
		_look_at = Vector3.ZERO
	var stride := Vector3.ZERO
	if not told_clip.is_empty(): _step_told(delta)
	elif not contact.airborne(): stride = walker.step(delta,_way,_gait,_look_at,contact.pace())
	var target := contact.steer(Vector2(stride.x,stride.z)/delta)
	velocity = Vector3(target.x,0.0,target.y)
	var before := global_position
	slide()
	global_position.y = before.y
	contact.guard(before)
	contact.stepped(stride)
	var heading := walker.heading()
	velocity = heading*walker.speed_of(walker.gait) if not walker.gait.is_empty() else Vector3.ZERO
	contact.settle(delta,heading,false)
	facing = walker.facing
	_place_feet(heading)

func _step_told(delta: float) -> void:
	var durations: Array = data.timing_ms[told_clip]
	_told_ms += delta*1000.0
	while not told_clip.is_empty() and _told_ms>=float(durations[told_pose]):
		_told_ms -= float(durations[told_pose])
		told_pose += 1
		if told_pose<durations.size(): continue
		told_cycles -= 1
		told_pose = 0
		if told_cycles<=0: told_clip = ""

func _place_feet(heading: Vector3) -> void:
	var clip := shown_clip()
	var poses: Array = data.feet_m.get(clip,data.feet_m[str(runtime.rest_clip)])
	var spots := GaitMotion.foot_spots(poses[mini(shown_pose(),poses.size()-1)],facing,GaitMotion.ground_centre(data,global_position),_share)
	var lift := look.position.y
	feet.place(spots,contact.ground_y,heading,is_visible_in_tree(),_set_down,lift)
	_set_down = contact.airborne()

func _process(_delta: float) -> void:
	look.position.y = contact.lift()
	look.present(shown_clip(),facing,shown_pose(),true)
