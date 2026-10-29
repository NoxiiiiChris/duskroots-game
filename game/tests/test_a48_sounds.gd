extends SceneTree
## The A4.8 sounds (user 2026-10-29), headless, with a sound log in place of
## the director (it plays nothing, it notes the ids and where):
##   * the eleven new ids resolve in the catalogue (streams build, the loops
##     are loops);
##   * a fall (Footfalls.fall): nothing below FallDamage.SAFE_METRES; water
##     the big splash, snow the thud, hard ground the light landing and, from
##     the share that throws the body down (TUMBLE_SHARE), the heavy one;
##     every creature's touched_down goes through it (Footfalls.follow);
##   * the steam hiss is a LiquidSounds kind at the chunk bodies' meeting
##     points of lava and water, within the scan;
##   * a WaterFill that starts sounds once at the middle of its fresh water,
##     a drain once at the middle of what drains; an animation that only
##     goes on, an empty plan and a chunk without liquid surface are silent.

## The new ids and, of them, the loops.
const SOUNDS: Array[StringName] = [&"sfx_act_fall_land_light",&"sfx_act_fall_land_hard",&"sfx_act_fall_snow_thud",&"sfx_act_ground_collapse",
	&"sfx_wx_splash_big",&"sfx_wx_steam_hiss_loop",&"sfx_wx_fill_in",&"sfx_wx_drain_out",&"sfx_amb_gorge_wind_loop",&"sfx_amb_deep_echo",&"sfx_ply_fall_wind_loop"]
const LOOPS: Array[StringName] = [&"sfx_wx_steam_hiss_loop",&"sfx_amb_gorge_wind_loop",&"sfx_ply_fall_wind_loop"]
## Where a body lands (m).
const AT := Vector3(3.0,1.0,-2.0)
## Falls (m): a short one, the least that sounds, one that hurts but does not
## throw down, the one that does (exactly TUMBLE_SHARE of the lethal span)
## and a lethal one.
const SHORT_DROP := FallDamage.SAFE_METRES-0.1
const LIGHT_DROP := FallDamage.SAFE_METRES+1.0
const NEAR_TUMBLE_DROP := FallDamage.SAFE_METRES+(FallDamage.LETHAL_METRES-FallDamage.SAFE_METRES)*FallDamage.TUMBLE_SHARE-0.1
const TUMBLE_DROP := FallDamage.SAFE_METRES+(FallDamage.LETHAL_METRES-FallDamage.SAFE_METRES)*FallDamage.TUMBLE_SHARE
const LETHAL_DROP := FallDamage.LETHAL_METRES+4.0
## A creature's weight in the follow test.
const WEIGHT := 1.0
## Steam: the meeting columns of one 2 m cell (column -> surface step), one
## far off (columns, beyond the scan) and the player's spot well apart.
const MEET_STEPS := 12
const MEET_COLUMN := Vector2i(8,8)
const FAR_COLUMNS := 400
const FAR_AT := Vector3(500.0,0.0,500.0)
## Fill: the fresh columns and the liquid surface's height (m).
const FILL_COLUMNS: Array[Vector2i] = [Vector2i(2,2),Vector2i(3,2)]
const SURFACE_Y := 3.0
const NEAR_M := 0.001

## A sound director that notes what is played and plays nothing.
class SoundLog extends AudioDirector:
	var played: Array[Dictionary] = []
	func _ready() -> void:
		add_to_group(GROUP)
	func play(id: StringName, position: Variant = null, _volume_db: float = 0.0, _pitch: float = 1.0, _bus: StringName = &"") -> void:
		played.append({"id":id,"at":position})

## The app a Footfalls reads: the director and the world.
class StubApp extends Node:
	var audio: AudioDirector
	var world_root: WorldRoot

## A world whose ground is waded everywhere (water that takes a fall).
class WadeWorld extends WorldRoot:
	func gait_at(_position: Vector3) -> String:
		return "wade"

## Footfalls that note the landings it is told of.
class FallLog extends Footfalls:
	var landed: Array[Dictionary] = []
	var fell: Array[Dictionary] = []
	func _ready() -> void:
		add_to_group(GROUP)
	func land(at: Vector3, weight: float = 1.0, _radius: float = 0.0, _heading: Vector3 = Vector3.ZERO, _volume_db: float = 0.0, _puff: float = 1.0, _gait: Variant = null, _silent: bool = false) -> void:
		landed.append({"at":at,"weight":weight})
	func fall(at: Vector3, drop: float) -> void:
		fell.append({"at":at,"drop":drop})

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)
		print("FAIL: "+message)

func run() -> void:
	_catalogue()
	_falls()
	_creatures()
	_steam()
	_water_fill()
	print("A48 SOUND TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _catalogue() -> void:
	var catalogue := SfxCatalogue.new()
	for id: StringName in SOUNDS:
		check(catalogue.has(id) and catalogue.stream(id)!=null,"%s resolves in the catalogue" % id)
		check(catalogue.is_loop(id)==LOOPS.has(id),"%s is %s" % [id,"a loop" if LOOPS.has(id) else "a one-shot"])
	check(catalogue.bus(&"sfx_wx_steam_hiss_loop")==&"Ambience","the steam hiss sounds on the ambience bus")

## Which id Footfalls.fall plays for a fall of `drop` m on what ground.
func _falls() -> void:
	var log := SoundLog.new()
	var app := StubApp.new()
	app.audio = log
	var falls := Footfalls.new()
	falls.app = app
	# Outside a world the ground is hard.
	check(_played(falls,log,SHORT_DROP).is_empty(),"a fall under SAFE_METRES is silent")
	check(_played(falls,log,NAN).is_empty() and _played(falls,log,INF).is_empty(),"a fall of no number is silent")
	check(_played(falls,log,FallDamage.SAFE_METRES)==[Footfalls.FALL_LIGHT],"the least that sounds: the light landing")
	check(_played(falls,log,LIGHT_DROP)==[Footfalls.FALL_LIGHT],"a fall that hurts a little: the light landing")
	check(_played(falls,log,NEAR_TUMBLE_DROP)==[Footfalls.FALL_LIGHT],"just under TUMBLE_SHARE: the light landing")
	check(_played(falls,log,TUMBLE_DROP)==[Footfalls.FALL_HARD],"from TUMBLE_SHARE: the heavy landing")
	check(_played(falls,log,LETHAL_DROP)==[Footfalls.FALL_HARD],"a lethal fall: the heavy landing")
	check(log.played.all(func(entry: Dictionary) -> bool: return (entry.at as Vector3).is_equal_approx(AT)),"it sounds where the body came down")
	check(Footfalls.fall_sound(FallDamage.Ground.SNOW,LIGHT_DROP)==Footfalls.FALL_SNOW and Footfalls.fall_sound(FallDamage.Ground.SNOW,LETHAL_DROP)==Footfalls.FALL_SNOW,"snow: the thud, however far")
	check(Footfalls.fall_sound(FallDamage.Ground.WATER,LIGHT_DROP)==Footfalls.FALL_WATER and Footfalls.fall_sound(FallDamage.Ground.WATER,LETHAL_DROP)==Footfalls.FALL_WATER,"water: the big splash, however far")
	check(Footfalls.fall_sound(FallDamage.Ground.HARD,TUMBLE_DROP)==Footfalls.FALL_HARD and Footfalls.fall_sound(FallDamage.Ground.HARD,NEAR_TUMBLE_DROP)==Footfalls.FALL_LIGHT,"hard ground: heavy from TUMBLE_SHARE, light below")
	# Water: the world's gait decides what the body came down on.
	var world := WadeWorld.new()
	app.world_root = world
	check(_played(falls,log,LIGHT_DROP)==[Footfalls.FALL_WATER] and _played(falls,log,LETHAL_DROP)==[Footfalls.FALL_WATER],"a fall into waded water: the big splash")
	check(_played(falls,log,SHORT_DROP).is_empty(),"a short fall into water is silent too")
	# No director (a tool): nothing, no error.
	app.audio = null
	log.played.clear()
	falls.fall(AT,LETHAL_DROP)
	check(log.played.is_empty(),"without a director a fall is silent")
	world.free()
	falls.free()
	app.free()
	log.free()

## The sounds `falls` makes for a fall of `drop` m at AT, as ids.
func _played(falls: Footfalls, log: SoundLog, drop: float) -> Array:
	log.played.clear()
	falls.fall(AT,drop)
	var ids := []
	for entry: Dictionary in log.played: ids.append(entry.id)
	return ids

## A creature's touched_down reaches the landing and the fall, with its drop.
func _creatures() -> void:
	var falls := FallLog.new()
	root.add_child(falls)
	var body := CharacterBody3D.new()
	body.position = AT
	var contact := ActorContact.new(body,0.3,Callable())
	root.add_child(body)
	Footfalls.follow(body,contact,WEIGHT)
	contact.touched_down.emit(LIGHT_DROP,false)
	check(falls.landed.size()==1 and falls.fell.size()==1,"a creature's landing steps once and sounds its fall once")
	if falls.fell.size()==1:
		check(is_equal_approx(float(falls.fell[0].drop),LIGHT_DROP) and (falls.fell[0].at as Vector3).is_equal_approx(AT),"the fall gets the drop and the body's place")
	body.free()
	falls.free()

## The steam kind: the meeting points the chunk bodies hold, near the player.
func _steam() -> void:
	var kind: Dictionary = LiquidSounds.KINDS.get("steam",{})
	check(kind.get("id")==&"sfx_wx_steam_hiss_loop" and int(kind.get("budget",0))==1,"steam is a liquid kind: the hiss loop, one spot at a time")
	var world := GeneratedWorld.new()
	var sounds := LiquidSounds.new()
	sounds.world = world
	var here := TerrainEdits.COLUMN_METRES*Vector2(MEET_COLUMN)
	var at := Vector3(here.x,0.0,here.y)
	var body := StaticBody3D.new()
	var meets := {MEET_COLUMN:MEET_STEPS,MEET_COLUMN+Vector2i(1,0):MEET_STEPS+2,MEET_COLUMN+Vector2i(FAR_COLUMNS,0):MEET_STEPS}
	body.set_meta("meets",meets)
	world.terrain[ChunkRuntimeCoordinator.key_for(ChunkRuntimeCoordinator.coord_for_position(at))] = body
	var found: Array = sounds.spots(at).get("steam",[])
	var expected := MeetSteam.points({MEET_COLUMN:MEET_STEPS,MEET_COLUMN+Vector2i(1,0):MEET_STEPS+2})
	check(found.size()==1 and expected.size()==1 and (found[0] as Vector3).is_equal_approx(expected[0]),"the cell's meeting point sounds (%s)" % str(found))
	check((sounds.spots(FAR_AT).get("steam",[]) as Array).is_empty(),"meeting points beyond the scan do not sound")
	body.set_meta("meets",{})
	check((sounds.spots(at).get("steam",[]) as Array).is_empty(),"a chunk without a meeting point has no steam")
	body.free()
	sounds.free()
	world.free()

## A chunk body whose mesh holds a ground triangle and a water triangle over
## columns FILL_COLUMNS (+ one beside them), both in world space.
func _chunk() -> StaticBody3D:
	var body := StaticBody3D.new()
	var visual := MeshInstance3D.new()
	visual.name = "GroundMesh"
	var mesh := ArrayMesh.new()
	_surface(mesh,[Vector3(1.2,0.0,1.2),Vector3(1.8,0.0,1.2),Vector3(1.2,0.0,1.8)],StandardMaterial3D.new())
	var water := ShaderMaterial.new()
	water.shader = TerrainPresenter.shader("water")
	_surface(mesh,[Vector3(1.2,SURFACE_Y,1.2),Vector3(1.8,SURFACE_Y,1.2),Vector3(1.2,SURFACE_Y,1.8)],water)
	visual.mesh = mesh
	body.add_child(visual)
	return body

static func _surface(mesh: ArrayMesh, vertices: Array, material: Material) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(vertices)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(mesh.get_surface_count()-1,material)

## The fresh columns, delay 0 and no rise.
func _plan() -> Dictionary:
	var plan := {}
	for column: Vector2i in FILL_COLUMNS: plan[column] = Vector2.ZERO
	return plan

func _water_fill() -> void:
	var log := SoundLog.new()
	root.add_child(log)
	var body := _chunk()
	root.add_child(body)
	# The middle of the water over the plan's columns (the ground triangle and the column beside are left out).
	var middle := Vector3(1.5,SURFACE_Y,1.2)
	WaterFill.attach(body,Vector2i.ZERO,_plan())
	check(log.played.size()==1 and log.played[0].id==WaterFill.FILL_SOUND,"a fill that starts sounds once (%s)" % str(log.played))
	if log.played.size()==1: check((log.played[0].at as Vector3).distance_to(middle)<NEAR_M,"it sounds at the middle of the fresh water (%s)" % str(log.played[0].at))
	# The animation goes on on a new mesh without fresh columns: no new sound.
	var running := WaterFill.stop(body)
	WaterFill.attach(body,Vector2i.ZERO,{},running)
	check(body.get_node_or_null(WaterFill.NAME)!=null and log.played.size()==1,"a fill that only goes on is silent")
	# Fresh columns while one runs start it again: a sound.
	running = WaterFill.stop(body)
	WaterFill.attach(body,Vector2i.ZERO,_plan(),running)
	check(log.played.size()==2 and log.played[1].id==WaterFill.FILL_SOUND,"fresh columns start the fill again with a sound")
	WaterFill.stop(body)
	# Nothing to attach: no plan, no running animation, columns elsewhere.
	WaterFill.attach(body,Vector2i.ZERO,{})
	WaterFill.attach(body,Vector2i(TerrainEdits.CHUNK_COLUMNS,0),_plan())
	check(log.played.size()==2,"no plan and a plan beside the chunk are silent")
	# A drain.
	log.played.clear()
	WaterFill.drain(body,Vector2i.ZERO,{})
	check(log.played.is_empty(),"an empty drain is silent")
	WaterFill.drain(body,Vector2i.ZERO,_plan())
	check(log.played.size()==1 and log.played[0].id==WaterFill.DRAIN_SOUND,"a drain that starts sounds once (%s)" % str(log.played))
	if log.played.size()==1: check((log.played[0].at as Vector3).distance_to(middle)<NEAR_M,"it sounds at the middle of the water that drains (%s)" % str(log.played[0].at))
	# A chunk without a liquid surface neither fills nor drains.
	var dry := StaticBody3D.new()
	var visual := MeshInstance3D.new()
	visual.name = "GroundMesh"
	var mesh := ArrayMesh.new()
	_surface(mesh,[Vector3(1.2,0.0,1.2),Vector3(1.8,0.0,1.2),Vector3(1.2,0.0,1.8)],StandardMaterial3D.new())
	visual.mesh = mesh
	dry.add_child(visual)
	root.add_child(dry)
	log.played.clear()
	WaterFill.attach(dry,Vector2i.ZERO,_plan())
	WaterFill.drain(dry,Vector2i.ZERO,_plan())
	check(log.played.is_empty(),"a chunk without liquid surface is silent")
	dry.free()
	body.free()
	log.free()
