extends SceneTree
## An Ancient's ground sets (2026-10-15, the user: only the sets of the biomes
## round the figure, released by owner counting; Codex's read l: no empty
## frame, the change made inside present). Headless, Sylvaroth's export (its
## base and its stone set), no world:
##   * an empty body pose draws nothing and its sun twin casts nothing;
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
##   * a set is a load unit of the one builder: its paths name its own
##     strips only, it builds the effects channel in its set, and a base names
##     no strip of a further set (creature-architecture.md 13.4.3);
##   * a set held before its base is shown once the base comes;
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

func _look(root: String, entry: Dictionary) -> AncientFigure:
	var look := AncientFigure.new()
	look.root = root
	root_node().add_child(look)
	look.configure(entry)
	return look

func root_node() -> Node:
	return root

## Whether `material` was handed `shown` (a strip's cell on its canvas, read
## through the one texel reader: its page and its cell).
static func _handed(material: ShaderMaterial, shown: Texture2D) -> bool:
	var cell := shown as SheetFrame
	return cell!=null and material.get_shader_parameter("frame_reader")==true and material.get_shader_parameter("frame_texture")==cell.page \
		and material.get_shader_parameter("frame_cell")==Vector4i(cell.at.x,cell.at.y,cell.region.size.x,cell.region.size.y)

## Whether `path` is a strip or a page of the ground set `ground`'s unit (its
## effects in that set, or those that tear none).
static func _of_set(path: String, ground: String) -> bool:
	return (path.contains("/fx/") and (path.contains("/"+ground+"/") or path.contains("/own/"))) or path.contains("/sheets/set_"+ground+"/")

## Whether `path` is a strip or a page of a ground set other than `default_ground`.
static func _of_further_set(path: String, default_ground: String) -> bool:
	return (path.contains("/fx/") and not path.contains("/"+default_ground+"/") and not path.contains("/own/")) or path.contains("/sheets/set_")

## The first pose whose body cell is empty: [clip, direction, pose], or [].
static func _empty_body_pose(data: Dictionary) -> Array:
	for clip: String in data.body:
		for direction: String in data.body[clip]:
			var cells: Array = data.body[clip][direction]
			for index in range(cells.size()):
				if cells[index]==null: return [clip,direction,index]
	return []

func run() -> void:
	var library_root := AncientActor.data_root(ID)
	if not FileAccess.file_exists(library_root+"library.json"):
		print("ANCIENT GROUND: no export of %s, nothing checked" % ID)
		quit(0)
		return
	CreatureLibraries.clear()
	var built := CreatureLibraryBuilder.build_library(library_root)
	Creature.adopt_library(library_root,built)
	var entry := Creature.held_library(library_root)
	var default_ground := str(entry.data.fx.default_ground)
	var look := _look(library_root,entry)
	look.present(CLIP,FACING,POSE,true,1.0,0.0)
	var default_frames := look.fx_visual.sprite_frames
	check(look.ground_set==default_ground and default_frames==entry.channel_frames[LookContract.FX],"a figure starts in its default set (%s)" % look.ground_set)
	# An empty body pose (the figure under the soil) draws nothing and its sun
	# twin casts nothing: the old look kept casting the last shown frame's
	# shadow there (package 7a, the user's answer of 2026-10-23).
	var empty := _empty_body_pose(entry.data)
	if not empty.is_empty():
		look.present(str(empty[0]),str(empty[1]),int(empty[2]),true,1.0,0.0)
		check(FrameReader.shown_by(look.visual)==null and look.body_look.sun_shadow!=null and FrameReader.shown_by(look.body_look.sun_shadow)==null,
			"an empty body pose (%s) draws nothing and casts no shadow" % str(empty))
		look.present(CLIP,FACING,POSE,true,1.0,0.0)
	# Wanted but not held: it keeps the set it wears.
	check(not look.wear_ground("stone") and look.wanted_set=="stone","stone is wanted and not held")
	look.present(CLIP,FACING,POSE,true,1.0,0.0)
	check(look.ground_set==default_ground and look.fx_visual.sprite_frames==default_frames and look.fx_visual.frame==POSE,"a set not held leaves the figure in the one it wears, at its pose")
	# Held: the next present changes frames, pose and textures at once.
	var key := LookContract.set_key(library_root,"stone")
	var stone := CreatureLibraryBuilder.build_library(key)
	var stone_frames: SpriteFrames = stone.channel_frames.get(LookContract.FX)
	Creature.adopt_library(key,stone)
	check(look.held_set("stone") and CreatureLibraries.held(key),"the stone set's unit is held once adopted")
	look.present(CLIP,FACING,POSE,true,1.0,0.0)
	var shown: Texture2D = (look.fx_visual.sprite_frames as SpriteFrames).get_frame_texture(CLIP+"_"+FACING,POSE)
	check(look.ground_set=="stone" and look.fx_visual.sprite_frames==stone_frames and look.fx_visual.animation==CLIP+"_"+FACING and look.fx_visual.frame==POSE
		and _handed(look.fx_look.passes[0],shown),"present changes the set with its pose and texture in one step")
	# Released while worn: still shown, never an empty frame.
	CreatureLibraries.release(key)
	look.present(CLIP,FACING,POSE+1,true,1.0,0.0)
	var after: Texture2D = (look.fx_visual.sprite_frames as SpriteFrames).get_frame_texture(CLIP+"_"+FACING,POSE+1)
	check(not look.held_set("stone") and look.fx_visual.sprite_frames==stone_frames and after is SheetFrame and (after as SheetFrame).page!=null,"a set released while worn is still shown")
	# Two figures of one library, two grounds.
	Creature.adopt_library(key,stone)
	var other := _look(library_root,entry)
	other.wear_ground("grass")
	other.present(CLIP,FACING,POSE,true,1.0,0.0)
	look.wear_ground("stone")
	look.present(CLIP,FACING,POSE,true,1.0,0.0)
	check(other.fx_visual.sprite_frames==entry.channel_frames[LookContract.FX] and look.fx_visual.sprite_frames==stone_frames,"two figures of one library wear their own sets")
	# The sets round a figure: owned within RADIUS_M, kept within the hysteresis, let go beyond.
	Creature._drop(key)
	var world := FakeWorld.new()
	root.add_child(world)
	var actor := Node3D.new()
	root.add_child(actor)
	# A figure owns its base while it exists (AncientActor._ready).
	CreatureLibraries.own(library_root,actor,AncientActor.BASE_ROLE)
	var loader := RecordingLoader.new()
	root.add_child(loader)
	loader.threaded = true
	var ground := AncientGround.new(actor,look,loader)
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
	Creature.adopt_library(key,stone)
	var asked_before := loader.asked_keys.size()
	var second_actor := Node3D.new()
	root.add_child(second_actor)
	CreatureLibraries.own(library_root,second_actor,AncientActor.BASE_ROLE)
	var second := AncientGround.new(second_actor,other,loader)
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
	var third := AncientGround.new(third_actor,third_look,loader)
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
	var fourth := AncientGround.new(fourth_actor,fourth_look,loader)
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
	# A set is a unit of the one builder: its own strips, its effects channel.
	var data: Dictionary = entry.data
	var set_paths := CreatureFrameLoader.frame_paths(key)
	var base_paths := CreatureFrameLoader.frame_paths(library_root)
	check(not set_paths.is_empty() and Array(set_paths).all(func(path: String) -> bool: return ResourceLoader.exists(path) and _of_set(path,"stone"))
		and LookContract.loaded(stone) and LookContract.unit_channel(key)==LookContract.FX and stone_frames.get_animation_names().size()==(data.fx.clips as Dictionary).size()*(data.directions as Array).size(),
		"a set's unit names its own strips (%d) and builds every effects clip in its set" % set_paths.size())
	check(not Array(base_paths).any(func(path: String) -> bool: return _of_further_set(path,default_ground)),
		"the base names no strip of a further set (%d strips)" % base_paths.size())
	check(LookContract.set_of_key(key)=="stone" and LookContract.set_of_key(library_root).is_empty() and LookContract.unit_channel(library_root)==LookContract.BODY,"a key names its set, a root none")
	# A set held before its base is shown once the base comes.
	Creature._drop(library_root)
	Creature.adopt_library(key,stone)
	check(Creature.held_library(library_root).is_empty() and not Creature.held_library(key).is_empty(),"a set is held on its own, without its base")
	Creature.adopt_library(library_root,built)
	var late := _look(library_root,Creature.held_library(library_root))
	late.wear_ground("stone")
	late.present(CLIP,FACING,POSE,true,1.0,0.0)
	check(late.ground_set=="stone" and late.fx_visual.sprite_frames==stone_frames,"a set held before its base is worn once the base comes")
	# A spawn's set: the further set of the biome at its spot.
	check(AncientGround.spawn_set(world,library_root,Vector3(STONE_FROM_X+1.0,0.0,0.0))=="stone" and AncientGround.spawn_set(world,library_root,Vector3(0.0,0.0,0.0)).is_empty()
		and AncientGround.spawn_set(world,library_root,Vector3.INF).is_empty(),"a spawn asks for the set of its spot, none for the default one")
	await process_frame
	for node: Node in [look,other,world,actor,loader,strip,third_look,third_actor,growing,fourth_look,fourth_actor,late]: node.free()
	print("ANCIENT GROUND: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)
