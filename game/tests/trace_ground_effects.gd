extends RefCounted
## The ground effects in the golden trace (tests/trace_creatures.gd;
## Documentation/plan/creature-architecture.md 11.3.8): one reading of an
## effect for both traces and the effects' own cases.
##
## The reading names an effect by a label (column, ember, puddle,
## ground_fire, slag): the five classes before package 6b by their script,
## the GroundEffects after it by their spec, so the same trace file runs on
## the commit before the move and after it. Its lines read the fields both
## have (`label_of`, `slag_line`, the "+ " lines of the Elementals' trace).
##
## Its cases, after every older one, with stubs only inside them (a recording
## authority, a recording sound director, the impacts reporting chosen
## creatures as hit): the Glutkaefer's spit through its spawner (one spit, one
## splat, one puddle, the player kept inside, outside, at its edge and above
## it), a flame Slime's embers through the director (the slime gone once they
## lie: they outlive it) and the Elementals' effects placed directly by real
## Elementals through a driver that takes the old classes by their path where
## this commit has them and the one path otherwise: two columns of one row
## and one of another (shared and separate volleys, a creature and the player
## hit), two rings with overlapping stretches crossed by the player, embers
## and their puddles of two owners (layers), an owner freed under an ember
## and a stretch of its ring.

## The classes before package 6b by their script, the specs after it.
const OLD_COLUMN := "res://scripts/entities/elementals/elemental_column.gd"
const OLD_EMBER := "res://scripts/entities/elementals/elemental_ember.gd"
const OLD_PUDDLE := "res://scripts/entities/elementals/elemental_puddle.gd"
const OLD_GROUND_FIRE := "res://scripts/entities/elementals/elemental_ground_fire.gd"
const OLD_SLAG := "res://scripts/entities/mobs/slag_puddle.gd"
const OLD_LABELS := {OLD_COLUMN:"column",OLD_EMBER:"ember",OLD_PUDDLE:"puddle",OLD_GROUND_FIRE:"ground_fire",OLD_SLAG:"slag"}
const NEW_EFFECT := "res://scripts/entities/effects/ground_effect.gd"
const NEW_GROUP := "res://scripts/entities/effects/ground_effect_group.gd"
const SPEC_LABELS := {"elemental_column":"column","elemental_ember":"ember","elemental_puddle":"puddle","elemental_ground_fire":"ground_fire",
	"slag_puddle":"slag","slime_embers":"slag"}
const CASES: Array[String] = ["ground_glutkaefer_spit","ground_slime_embers","ground_elementals"]

## The Glutkaefer: how wounded (a share of its health, below its spit's),
## where the player stands (m east of it), how long. Then the player round
## the puddle by ticks since it lies: inside, beyond its edge, just inside
## it, above its level, inside again (MobFooting.CLIMB decides the level).
const GLUT_HEALTH_SHARE := 0.4
const GLUT_FOE_M := 3.0
const GLUT_SECONDS := 8.0
const EDGE_M := 0.05
## [from tick since it lies, where]: "in", "out", "edge", "above".
const PUDDLE_PATH := [[0,"in"],[90,"out"],[120,"edge"],[150,"above"],[180,"in"]]
## The Slime's embers: its size, the ticks it is given before it is gone, how long.
const SLIME_SIZE := "large"
const SLIME_GONE_TICKS := 2
const SLIME_SECONDS := 3.0
const SLIME_PATH := [[0,"in"],[20,"out"],[40,"edge"],[60,"above"],[80,"in"],[100,"out"]]
## The Elementals' effects: their owners (element, where, id), far from where
## the effects are placed (they stay at rest), and the timeline by tick.
const OWNERS := [["earth",Vector3(0.0,0.0,0.0),"trace@ground_earth"],["flame",Vector3(0.0,0.0,10.0),"trace@ground_flame"],
	["flame",Vector3(0.0,0.0,-10.0),"trace@ground_flame_b"]]
const ELEMENTAL_SECONDS := 9.0
const COLUMN_A := Vector3(30.0,0.0,0.0)
const COLUMN_GAP := Vector3(1.4,0.0,0.0)
const EMBER_AT := Vector3(34.0,0.0,0.0)
const EMBER_B_AT := Vector3(34.5,0.0,0.5)
const RING_CENTRE := Vector3(38.0,0.0,0.0)
const RING_RADIUS := 1.5
const RING_A_STRETCHES := 6
const RING_B_STRETCHES := 3
const RING_EVERY := 6
const LAST_AT := Vector3(36.0,0.0,3.0)
const T_ROW_A := 0
const T_ROW_A2 := 9
const T_ROW_B := 18
const T_EMBER := 30
const T_EMBER_B := 40
const T_RING_A := 60
const T_RING_B := 70
const T_CROSS := [100,260]
const T_LAST := 300
const T_FREE := 306

## A DuskrootWorld that records the status effects asked of it.
class TraceAuthority extends DuskrootWorld:
	var into: Array[String]
	func _init(log: Array[String]) -> void:
		super(-1)
		into = log
	func apply_effect(player_id: String, id: String, duration: float, magnitude: float, source: String = "", dir: Vector2 = Vector2.ZERO, hit: bool = false) -> bool:
		into.append("apply %s %s %s %s %s %s %s" % [player_id,id,str(duration),str(magnitude),source,str(dir),str(hit)])
		return true

## A sound director that records every call (no sound): a loop's key by the
## order its kind was first heard (an instance id moves with every object).
class TraceAudio extends AudioDirector:
	var into: Array[String]
	var _names := {}
	var _running := {}
	func _ready() -> void:
		add_to_group(GROUP)
		# The real catalogue: who asks whether a sound exists hears the game's answer.
		catalogue = SfxCatalogue.new()
	func follow(_target: Node3D, _camera: Camera3D) -> void:
		pass
	func play(id: StringName, position: Variant = null, volume_db: float = 0.0, pitch: float = 1.0, _bus: StringName = &"") -> void:
		into.append("sound play %s at=%s db=%s pitch=%s" % [id,str(position),str(volume_db),str(pitch)])
	func start_loop(key: StringName, id: StringName, anchor: Node3D = null, volume_db: float = 0.0, _fade_in_s: float = AudioDirector.LOOP_FADE_IN_S, _from_s: float = 0.0) -> void:
		if _running.has(key): return
		_running[key] = true
		into.append("sound loop %s %s at=%s db=%s" % [_name(key),id,str(anchor.global_position) if anchor!=null and anchor.is_inside_tree() else "-",str(volume_db)])
	func stop_loop(key: StringName) -> void:
		into.append("sound stop %s running=%s" % [_name(key),str(_running.erase(key))])
	func stop_all_loops() -> void:
		for key: StringName in _running.keys(): stop_loop(key)
	func is_looping(key: StringName) -> bool:
		return _running.has(key)
	func _name(key: StringName) -> String:
		var text := String(key)
		var found := RegEx.create_from_string("^(.*?)(\\d+)$").search(text)
		if found==null: return text
		if not _names.has(text): _names[text] = _names.size()
		return "%s#%d" % [found.get_string(1),int(_names[text])]

var tree: SceneTree
var log: Array[String]
var foe: CharacterBody3D
var failed := false
var _authority: TraceAuthority
var _audio: TraceAudio
var _spits := 0

func _init(on_tree: SceneTree, into: Array[String], player: CharacterBody3D) -> void:
	tree = on_tree
	log = into
	foe = player

# --- the one reading ---------------------------------------------------------------

## The effect `node` is ("" when it is none): column, ember, puddle, ground_fire or slag.
static func label_of(node: Node) -> String:
	var script := node.get_script() as Script
	if script==null: return ""
	if OLD_LABELS.has(script.resource_path): return OLD_LABELS[script.resource_path]
	var spec: Variant = node.get("spec")
	if spec is Object and not spec is ProjectileSpec and SPEC_LABELS.has(str((spec as Object).get("id"))): return SPEC_LABELS[str((spec as Object).get("id"))]
	return ""

## A part of its look the old classes held themselves (card, piece, sprite).
static func part_of(node: Node, part: String) -> Variant:
	var own: Variant = node.get(part)
	if own!=null: return own
	var look: Variant = node.get("look")
	return (look as Object).get(part) if look is Object else null

## The group an effect shares: a column's volley (an Array before), a ring
## stretch's ring (a Dictionary before); its fields as one dictionary.
static func group_of(node: Node) -> Dictionary:
	var group: Variant = node.get("group")
	if group is Object:
		var held := group as Object
		return {"volley":held.get("volley"),"until":held.get("until"),"laid":held.get("laid"),"last":held.get("last"),"arc":held.get("arc"),"seed":held.get("picture_seed")}
	var ring: Variant = node.get("ring")
	if ring is Dictionary:
		var old := ring as Dictionary
		return {"until":old.get("until",0.0),"laid":old.get("laid",0),"last":old.get("last"),"arc":old.get("arc",0.0),"seed":old.get("seed")}
	var volley: Variant = node.get("volley")
	return {"volley":volley} if volley is Array else {}

## A body by what names it: the player, its entity's id, a fist by its side, its name.
static func body_id(node: Variant, player: Node) -> String:
	if node==null: return "-"
	if not is_instance_valid(node): return "freed"
	if node==player: return "player"
	var entity: Variant = (node as Object).get("entity")
	if entity is Entity: return (entity as Entity).entity_id
	var hand: Variant = (node as Object).get("hand")
	if hand is Object: return "fist_"+str((hand as Object).get("side"))
	return str((node as Node).name) if node is Node else str(node)

static func ids_of(bodies: Variant, player: Node) -> String:
	if not bodies is Array: return "-"
	return ",".join(PackedStringArray((bodies as Array).map(func(body: Variant) -> String: return body_id(body,player))))

## A slag puddle's rule and picture (both kinds: the Glutkaefer's, a Slime's embers).
static func slag_line(node: Node3D) -> String:
	var sprite := part_of(node,"sprite") as Sprite3D
	var picture := "none"
	if sprite!=null and sprite.texture!=null: picture = str(hash(sprite.texture.get_image().get_data()))
	return "slag at=%s age=%s seconds=%s radius=%s share=%s refresh=%s sprite=[%s %s %s %s %s %s]" % [str(node.global_position),str(node.get("age")),str(node.get("seconds")),
		str(node.get("radius")),str(node.get("strength")),str(node.get("refresh_in")),str(sprite.visible) if sprite!=null else "-",str(sprite.pixel_size) if sprite!=null else "-",
		str(sprite.position) if sprite!=null else "-",str(sprite.rotation_degrees) if sprite!=null else "-",str(sprite.modulate) if sprite!=null else "-",picture]

## The slag puddles under `parent`, in tree order.
static func slag_under(parent: Node) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for child: Node in parent.get_children():
		if not child.is_queued_for_deletion() and label_of(child)=="slag": found.append(child as Node3D)
	return found

# --- the driver: the old classes where this commit has them, else the one path ----

static func old_code() -> bool:
	return ResourceLoader.exists(OLD_COLUMN)

## A new row's volley or ring (an Array or a Dictionary before, a group after).
static func new_group(ring: bool) -> Variant:
	if old_code(): return {} if ring else []
	return (load(NEW_GROUP) as GDScript).new()

static func column(owner: ElementalActor, at: Vector3, row: Variant) -> void:
	if old_code(): (load(OLD_COLUMN) as GDScript).call("raise",owner,at,row)
	else: (load(NEW_EFFECT) as GDScript).call("leave",owner,"elemental_column",at,{"group":row})

static func ember(owner: ElementalActor, at: Vector3) -> void:
	if old_code(): (load(OLD_EMBER) as GDScript).call("mark",owner,at)
	else: (load(NEW_EFFECT) as GDScript).call("leave",owner,"elemental_ember",at)

static func stretch(owner: ElementalActor, at: Vector3, along: Vector3, ring: Variant) -> void:
	if old_code(): (load(OLD_GROUND_FIRE) as GDScript).call("light",owner,at,along,ring)
	else: (load(NEW_EFFECT) as GDScript).call("leave",owner,"elemental_ground_fire",at,{"group":ring,"from":at-along.normalized()*ElementalArtsFlame.TRAIL_GAP_M})

# --- the cases ---------------------------------------------------------------------

func run(kind: String) -> void:
	log.append("scenario %s" % kind)
	_stubs(true)
	match kind:
		"ground_glutkaefer_spit": await _glutkaefer()
		"ground_slime_embers": await _slime_embers()
		"ground_elementals": await _elementals()
	_stubs(false)

## The stubs of these cases: on the impacts and the director while they run.
func _stubs(on: bool) -> void:
	var impacts: WorldImpacts = tree.get("impacts")
	var director: MobDirector = tree.get("director")
	if on:
		_authority = TraceAuthority.new(log)
		_audio = TraceAudio.new()
		_audio.into = log
		_audio.name = "TraceAudio"
		tree.root.add_child(_audio)
	else:
		_audio.queue_free()
		_audio = null
		_authority = null
	impacts.authority = _authority
	director.authority = _authority

func _glutkaefer() -> void:
	var director: MobDirector = tree.get("director")
	var east := CardinalFacing.screen_to_world(OctantFacing.screen_vector("east")).normalized()
	var mob := tree.call("_spawn","glutkaefer",0) as Glutkaefer
	mob.spat.connect(_on_spat)
	_spits = 0
	mob.entity.health = mob.entity.health_max*GLUT_HEALTH_SHARE
	mob.spit_cooldown = 0.0
	foe.global_position = mob.home+east*GLUT_FOE_M
	mob.set_state("chase")
	var from := log.size()
	var lying_from := -1
	var puddles := {}
	for tick in range(int(GLUT_SECONDS*Engine.physics_ticks_per_second)):
		var lying := slag_under(director.fragments)
		if not lying.is_empty():
			if lying_from<0: lying_from = tick
			foe.global_position = _on_path(lying[0],tick-lying_from,PUDDLE_PATH,float(lying[0].get("radius")))
		await tree.physics_frame
		await tree.process_frame
		log.append("tick %d foe=%s" % [tick,str(foe.global_position)])
		if is_instance_valid(mob): log.append(str(tree.call("_mob_line",mob)))
		for puddle: Node3D in slag_under(director.fragments):
			puddles[puddle.get_instance_id()] = true
			log.append(slag_line(puddle))
	_expect(from,"glutkaefer spit",_spits==1 and puddles.size()==1,"one spit, one puddle (%d, %d)" % [_spits,puddles.size()])
	_expect_lines(from,["blow  ","apply trace@foe burn","apply trace@foe slag","sound loop slag_puddle_#","sound stop slag_puddle_#"])
	await _clear()

func _on_spat(_by: Glutkaefer, at: Vector3) -> void:
	_spits += 1
	log.append("spat %s" % str(at))

func _slime_embers() -> void:
	var director: MobDirector = tree.get("director")
	var brain := tree.call("_slime","flame",SLIME_SIZE,31) as SlimeBrain
	var from := log.size()
	var placed := false
	var lying_from := -1
	for tick in range(int(SLIME_SECONDS*Engine.physics_ticks_per_second)):
		if not placed:
			placed = true
			director._on_slime_marker(MobDirector.SLIME_LANDING,brain)
		elif tick==SLIME_GONE_TICKS and is_instance_valid(brain):
			log.append("slime gone")
			director.brains.erase("trace@slime")
			brain.motion.queue_free()
		var lying := slag_under(director)
		if not lying.is_empty():
			if lying_from<0: lying_from = tick
			foe.global_position = _on_path(lying[0],tick-lying_from,SLIME_PATH,float(lying[0].get("radius")))
		await tree.physics_frame
		await tree.process_frame
		log.append("tick %d foe=%s" % [tick,str(foe.global_position)])
		for puddle: Node3D in slag_under(director): log.append(slag_line(puddle))
	_expect_lines(from,["slag at=","apply trace@foe burn","sound loop slag_puddle_#","sound stop slag_puddle_#"])
	await _clear()

## Where the player stands round a puddle at `since` ticks after it lies.
func _on_path(puddle: Node3D, since: int, path: Array, radius: float) -> Vector3:
	var where := "in"
	for step: Array in path:
		if since>=int(step[0]): where = str(step[1])
	var east := CardinalFacing.screen_to_world(OctantFacing.screen_vector("east")).normalized()
	var centre := puddle.global_position
	match where:
		"out": return centre+east*(radius+EDGE_M)
		"edge": return centre+east*(radius-EDGE_M)
		"above": return centre+Vector3.UP*(MobFooting.CLIMB+EDGE_M)
	return centre

func _elementals() -> void:
	var ElementalTrace: GDScript = load("res://tests/trace_elementals.gd")
	var stage: RefCounted = ElementalTrace.new(tree,log,foe)
	stage.call("_world")
	var app: Node = stage.get("_app")
	# The trace's tail (processed last in a frame), read by its signal.
	var tail: Variant = stage.get("_tail")
	var impacts: WorldImpacts = tree.get("impacts")
	var owners: Array[ElementalActor] = []
	for spec: Array in OWNERS:
		var owner := ElementalActor.spawn(app,str(spec[0]),spec[1],"south","medium",str(spec[2]))
		if owner==null:
			log.append("MISSING owner %s" % str(spec[2]))
			failed = true
			stage.call("_clear")
			return
		owners.append(owner)
	# A creature in the first column's reach: one row hits it once, another again.
	var dummy := Node3D.new()
	dummy.name = "TraceDummy"
	app.get("world_root").add_child(dummy)
	dummy.global_position = COLUMN_A
	var creatures: Array[Node3D] = [dummy]
	impacts.set("creatures",creatures)
	var row_a: Variant = new_group(false)
	var row_b: Variant = new_group(false)
	var ring_a: Variant = new_group(true)
	var ring_b: Variant = new_group(true)
	var from := log.size()
	foe.global_position = COLUMN_A+COLUMN_GAP
	for tick in range(int(ELEMENTAL_SECONDS*Engine.physics_ticks_per_second)):
		var earth := owners[0]
		var flame := owners[1]
		var flame_b := owners[2]
		if tick==T_ROW_A: column(earth,COLUMN_A,row_a)
		if tick==T_ROW_A2: column(earth,COLUMN_A+COLUMN_GAP,row_a)
		if tick==T_ROW_B: column(earth,COLUMN_A,row_b)
		if tick==T_EMBER:
			foe.global_position = EMBER_AT
			ember(flame,EMBER_AT)
		if tick==T_EMBER_B: ember(flame_b,EMBER_B_AT)
		for index in range(RING_A_STRETCHES):
			if tick==T_RING_A+index*RING_EVERY: _stretch_of(flame,index,RING_A_STRETCHES,ring_a,0.0)
		for index in range(RING_B_STRETCHES):
			if tick==T_RING_B+index*RING_EVERY: _stretch_of(flame_b,index,RING_B_STRETCHES,ring_b,PI*0.25)
		if tick>=int(T_CROSS[0]) and tick<int(T_CROSS[1]):
			# The player walks once through both rings and their middle.
			var share := float(tick-int(T_CROSS[0]))/float(int(T_CROSS[1])-int(T_CROSS[0]))
			foe.global_position = RING_CENTRE+Vector3(lerpf(-RING_RADIUS*1.6,RING_RADIUS*1.6,share),0.0,0.0)
		if tick==T_LAST and is_instance_valid(flame_b):
			ember(flame_b,LAST_AT)
			stretch(flame_b,LAST_AT,Vector3.RIGHT,new_group(true))
		if tick==T_FREE and is_instance_valid(flame_b):
			log.append("owner freed %s" % flame_b.entity.entity_id)
			flame_b.queue_free()
		await tree.physics_frame
		await tail.processed
		log.append("gtick %d foe=%s" % [tick,str(foe.global_position)])
		stage.call("_effect_lines")
		log.append("lights %d" % EffectLights.shown())
	creatures.clear()
	_expect_lines(from,["column at=","+ volley ","ember at=","puddle at=","ground_fire at=","+ ring ","owner freed","apply trace@foe burn"])
	stage.call("_clear")
	await tree.process_frame
	await tree.process_frame
	log.append("left after ground_elementals: %d under the root" % tree.root.get_child_count())

## Stretch `index` of a ring of `count` round RING_CENTRE, from `start` (rad).
func _stretch_of(owner: ElementalActor, index: int, count: int, ring: Variant, start: float) -> void:
	if not is_instance_valid(owner): return
	var angle := start+TAU*0.5*float(index)/float(count)
	var at := RING_CENTRE+Vector3(cos(angle),0.0,sin(angle))*RING_RADIUS
	var along := Vector3.UP.cross(Vector3(cos(angle),0.0,sin(angle)))
	stretch(owner,at,along,ring)

## The case shows what it is for, else the run fails (MISSING in the log).
func _expect(_from: int, what: String, held: bool, detail: String) -> void:
	if held: return
	log.append("MISSING %s: %s" % [what,detail])
	push_error("TRACE_CREATURES: %s: %s" % [what,detail])
	failed = true

func _expect_lines(from: int, starts: Array[String]) -> void:
	for start: String in starts:
		var seen := false
		for at in range(from,log.size()):
			if log[at].begins_with(start):
				seen = true
				break
		_expect(from,"line",seen,"no line starting %s" % start)

func _clear() -> void:
	var director: MobDirector = tree.get("director")
	director.clear()
	await tree.process_frame
	await tree.process_frame
