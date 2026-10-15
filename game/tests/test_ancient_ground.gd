extends SceneTree
## An Ancient's ground sets (2026-10-15, the user: only the sets of the biomes
## round the figure, released by owner counting; Codex's read l: no empty
## frame, the change made inside present). Headless, Sylvaroth's export (its
## base and its stone set), no world:
##   * a wanted set that is not held leaves the figure in the set it wears;
##   * once held, present changes frames, pose and textures at once (a change
##     of SpriteFrames would stop the sprite at frame 0);
##   * a set released while it is worn is still shown, never an empty frame;
##   * two figures of one library wear different sets;
##   * the figure owns the sets of the biomes within RADIUS_M, keeps those
##     within RADIUS_M + HYSTERESIS_M and lets go of those beyond;
##   * a set held already is owned by every figure that wears or nears it,
##     and stays while one of them does (Codex, read m);
##   * every terrain cell within reach is read, and a chunk that comes in
##     within reach is read while the figure stands (Codex, read m);
##   * a set that came before its base waits for it;
##   * a spawn's set is the further set of the biome at its spot.

const ID := "sylvaroth"
## An FX clip that tears the ground in every set, and a pose inside it.
const CLIP := "emerge"
const FACING := "south"
const POSE := 4
## Where the fake world's stone begins (x, m): everything west of it is grass.
const STONE_FROM_X := 10.0
## A stone strip one terrain cell wide (x, m), between two samples of a 4 m
## grid from the origin.
const STRIP_FROM_X := 6.0

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

## A world whose ground is stone between `stone_from` and `stone_to` (x, m)
## and grass elsewhere; nothing east of `resident_to` is resident.
class FakeWorld extends Node:
	signal chunk_resident(key: String, coord: ChunkCoord)
	var stone_from := STONE_FROM_X
	var stone_to := INF
	var resident_to := INF

	func cell_at(x: float, _z: float) -> Dictionary:
		if x>=resident_to: return {}
		return {"biome":"stone" if x>stone_from and x<stone_to else "grass"}

## A loader that records what is asked of it and owns it as a real one does.
class RecordingLoader extends CreatureFrameLoader:
	var asked_keys: Array[String] = []

	func request(roots: Array[String], then: Callable, owner: Object, role: String = "") -> void:
		for key: String in roots:
			asked_keys.append(key)
			CreatureLibraries.own(key,owner,role)
		then.call()

func _look(root: String, entry: Dictionary) -> AncientLook:
	var look := AncientLook.new()
	root_node().add_child(look)
	look.configure(root,entry)
	return look

func root_node() -> Node:
	return root

func run() -> void:
	var library_root := AncientActor.data_root(ID)
	if not FileAccess.file_exists(library_root+"library.json"):
		print("ANCIENT GROUND: no export of %s, nothing checked" % ID)
		quit(0)
		return
	CreatureLibraries.clear()
	var built := AncientLook.build_library(library_root,AncientActor.SCHEMA,true)
	AncientLook.adopt_library(library_root,built)
	var entry: Dictionary = AncientLook._libraries[library_root]
	var default_ground := str(entry.data.fx.default_ground)
	var look := _look(library_root,entry)
	look.present(CLIP,FACING,POSE,true,1.0,0.0)
	var default_frames := look.fx_visual.sprite_frames
	check(look.ground_set==default_ground and default_frames==entry.fx[default_ground],"a figure starts in its default set (%s)" % look.ground_set)
	# Wanted but not held: it keeps the set it wears.
	check(not look.wear_ground("stone") and look.wanted_set=="stone","stone is wanted and not held")
	look.present(CLIP,FACING,POSE,true,1.0,0.0)
	check(look.ground_set==default_ground and look.fx_visual.sprite_frames==default_frames and look.fx_visual.frame==POSE,"a set not held leaves the figure in the one it wears, at its pose")
	# Held: the next present changes frames, pose and textures at once.
	var key := AncientLook.set_key(library_root,"stone")
	var stone: Variant = AncientLook.build_set(key,AncientActor.SCHEMA)
	AncientLook.adopt_set(key,stone)
	check(look.held_set("stone") and CreatureLibraries.held(key),"the stone set's part is held once adopted")
	look.present(CLIP,FACING,POSE,true,1.0,0.0)
	var shown: Texture2D = (look.fx_visual.sprite_frames as SpriteFrames).get_frame_texture(CLIP+"_"+FACING,POSE)
	check(look.ground_set=="stone" and look.fx_visual.sprite_frames==stone and look.fx_visual.animation==CLIP+"_"+FACING and look.fx_visual.frame==POSE
		and look._fx_materials[0].get_shader_parameter("frame_texture")==shown,"present changes the set with its pose and texture in one step")
	# Released while worn: still shown, never an empty frame.
	CreatureLibraries.release(key)
	look.present(CLIP,FACING,POSE+1,true,1.0,0.0)
	var after: Texture2D = (look.fx_visual.sprite_frames as SpriteFrames).get_frame_texture(CLIP+"_"+FACING,POSE+1)
	check(not look.held_set("stone") and look.fx_visual.sprite_frames==stone and after!=null and (after as AtlasTexture).atlas!=null,"a set released while worn is still shown")
	# Two figures of one library, two grounds.
	AncientLook.adopt_set(key,stone)
	var other := _look(library_root,entry)
	other.wear_ground("grass")
	other.present(CLIP,FACING,POSE,true,1.0,0.0)
	look.wear_ground("stone")
	look.present(CLIP,FACING,POSE,true,1.0,0.0)
	check(other.fx_visual.sprite_frames==entry.fx[default_ground] and look.fx_visual.sprite_frames==entry.fx["stone"],"two figures of one library wear their own sets")
	# The sets round a figure: owned within RADIUS_M, kept within the hysteresis, let go beyond.
	(entry.fx as Dictionary).erase("stone")
	var world := FakeWorld.new()
	root.add_child(world)
	var actor := Node3D.new()
	root.add_child(actor)
	# A figure owns its base while it exists (AncientActor._ready).
	CreatureLibraries.own(library_root,actor,AncientActor.BASE_ROLE)
	var loader := RecordingLoader.new()
	root.add_child(loader)
	loader.threaded = true
	var ground := AncientGround.new(actor,look,loader,AncientActor.SCHEMA)
	look.wear_ground("grass")
	look.present(CLIP,FACING,POSE,true,1.0,0.0)
	var near := Vector3(STONE_FROM_X-AncientGround.RADIUS_M+AncientGround.LOOK_M,0.0,0.0)
	var far := Vector3(STONE_FROM_X-AncientGround.RADIUS_M-AncientGround.HYSTERESIS_M-2.0*AncientGround.LOOK_M,0.0,0.0)
	actor.global_position = near
	ground.look_round(world)
	check(loader.asked_keys.has(key) and ground.owned().has("stone") and CreatureLibraries.owners(key)>=1,"a set whose biome lies within the radius is owned and asked for")
	actor.global_position = Vector3(STONE_FROM_X-AncientGround.RADIUS_M-AncientGround.LOOK_M,0.0,0.0)
	ground.look_round(world)
	check(ground.owned().has("stone"),"within the radius and its hysteresis it is kept")
	actor.global_position = far
	ground.look_round(world)
	check(not ground.owned().has("stone"),"beyond the hysteresis it is let go")
	# A set held already is owned by the figure that wears it, without a new
	# load, and by every figure near it: it stays while one of them does.
	AncientLook.adopt_set(key,stone)
	var asked_before := loader.asked_keys.size()
	var second_actor := Node3D.new()
	root.add_child(second_actor)
	CreatureLibraries.own(library_root,second_actor,AncientActor.BASE_ROLE)
	var second := AncientGround.new(second_actor,other,loader,AncientActor.SCHEMA)
	second_actor.global_position = Vector3(STONE_FROM_X+1.0,0.0,0.0)
	second.pick(world)
	check(second.owned().has("stone") and CreatureLibraries.owners(key)==1 and loader.asked_keys.size()==asked_before,"a held set is owned by the figure that wears it, without a new load")
	actor.global_position = near
	ground.look_round(world)
	check(ground.owned().has("stone") and CreatureLibraries.owners(key)==2,"a second figure near it owns it too")
	actor.global_position = far
	ground.look_round(world)
	var now := 5000.0
	CreatureLibraries.sweep(now,true)
	CreatureLibraries.sweep(now+CreatureLibraries.GRACE_S+1.0,true)
	check(look.held_set("stone") and CreatureLibraries.owners(key)==1,"one figure letting go leaves it held for the other")
	second_actor.free()
	CreatureLibraries.sweep(now+2.0*CreatureLibraries.GRACE_S,true)
	CreatureLibraries.sweep(now+3.0*CreatureLibraries.GRACE_S+1.0,true)
	check(not look.held_set("stone"),"its last owner gone, it goes after the grace")
	# Every terrain cell within reach is read: a biome one cell wide lies
	# between the samples of a 4 m grid.
	var strip := FakeWorld.new()
	strip.stone_from = STRIP_FROM_X
	strip.stone_to = STRIP_FROM_X+TerrainPresenter.CELL_METRES
	root.add_child(strip)
	var third_look := _look(library_root,entry)
	var third_actor := Node3D.new()
	root.add_child(third_actor)
	var third := AncientGround.new(third_actor,third_look,loader,AncientActor.SCHEMA)
	third.look_round(strip)
	check(third.owned().has("stone"),"a biome one terrain cell wide within the radius is owned")
	# A chunk that comes in within reach is read while the figure stands; one
	# far off changes nothing.
	var growing := FakeWorld.new()
	growing.resident_to = STONE_FROM_X
	root.add_child(growing)
	var fourth_look := _look(library_root,entry)
	var fourth_actor := Node3D.new()
	root.add_child(fourth_actor)
	var fourth := AncientGround.new(fourth_actor,fourth_look,loader,AncientActor.SCHEMA)
	fourth_actor.global_position = Vector3(STONE_FROM_X-AncientGround.LOOK_M,0.0,0.0)
	fourth.look_round(growing)
	check(not fourth.owned().has("stone"),"ground not resident yet is not read")
	growing.resident_to = INF
	growing.chunk_resident.emit("far",ChunkCoord.create(100,100))
	fourth.look_round(growing)
	check(not fourth.owned().has("stone"),"a chunk far off that comes in changes nothing")
	growing.chunk_resident.emit("near",ChunkCoord.create(0,0))
	fourth.look_round(growing)
	check(fourth.owned().has("stone"),"a chunk within reach that comes in is read while the figure stands")
	# A set that came before its base waits for it.
	AncientLook._libraries.erase(library_root)
	AncientLook.adopt_set(key,stone)
	check(not AncientLook._libraries.has(library_root),"a set alone holds no library")
	AncientLook.adopt_library(library_root,built)
	check((AncientLook._libraries[library_root].fx as Dictionary).has("stone"),"a set that came before its base joins it")
	# A spawn's set: the further set of the biome at its spot.
	check(AncientGround.spawn_set(world,library_root,Vector3(STONE_FROM_X+1.0,0.0,0.0))=="stone" and AncientGround.spawn_set(world,library_root,Vector3(0.0,0.0,0.0)).is_empty()
		and AncientGround.spawn_set(world,library_root,Vector3.INF).is_empty(),"a spawn asks for the set of its spot, none for the default one")
	await process_frame
	for node: Node in [look,other,world,actor,loader,strip,third_look,third_actor,growing,fourth_look,fourth_actor]: node.free()
	print("ANCIENT GROUND: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)
