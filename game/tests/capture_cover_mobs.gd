extends SceneTree
## Every mob in one biome's ground cover (review tool, not a test; A4.8
## part 4, user 2026-09-30: mobs are drawn right in deep snow and leave the
## same prints and pushes as the player): the real game at noon, started
## right in the biome (App.developer_spawn_biome). A row of creatures, built
## as MobDirector builds them with their AI off, stands in front of the
## player; the tool shoots them standing, walks them all a few metres up
## the screen by hand (same speed, ground from the terrain) and shoots the
## trails they leave.
## COVER_KINDS=slime,fadenfuchs picks creatures (close-up when one).
## Usage: COVER_BIOME=snow [COVER_KINDS=slime] Godot --path game --script res://tests/capture_cover_mobs.gd
## Writes artifacts/cover-mobs/<biome>_<stand|walked>.png.

const CoverSpot := preload("res://tests/cover_spot.gd")
const SETTLE_FRAMES := 90
const ZOOM := 9.0
const CLOSE_ZOOM := 4.0
const NOON := 720
const KINDS := ["slime","fadenfuchs","moosling","glutkaefer","eisschnepfe","kieselmolch"]
## Row across the screen (m between creatures), its distance in front of
## the player, and the walk up the screen (m, frames).
const SPACING := 1.3
const AHEAD := 1.6
const WALK_METRES := 3.0
const WALK_FRAMES := 150

var app: Node
var world: GeneratedWorld
var mobs: Array[Node3D] = []

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var biome := OS.get_environment("COVER_BIOME")
	if biome.is_empty(): biome = "snow"
	root.size = Vector2i(1280,800)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	var directory := ProjectSettings.globalize_path("res://../artifacts/cover-mobs")
	DirAccess.make_dir_recursive_absolute(directory)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	if not await CoverSpot.start_in(self,app,biome):
		push_error("The world did not get ready")
		quit(1)
		return
	world = app.world_root
	app.session.time_frozen = true
	app.session.world.state.minute = NOON
	app.player.controls_enabled = false
	for layer: Node in root.find_children("*","CanvasLayer",true,false): (layer as CanvasLayer).visible = false
	# Wild creatures stand still and out of the shot.
	for actor: Node in get_nodes_in_group(GroundCoverField.ACTOR_GROUP):
		if actor!=app.player:
			actor.process_mode = Node.PROCESS_MODE_DISABLED
			(actor as Node3D).visible = false
	var right := CardinalFacing.screen_to_world(Vector2.RIGHT)
	var down := CardinalFacing.screen_to_world(Vector2.DOWN)
	var feet: Vector3 = app.player.global_position
	var picked := OS.get_environment("COVER_KINDS")
	var kinds: Array = KINDS if picked.is_empty() else Array(picked.split(","))
	for index in range(kinds.size()):
		var at: Vector3 = feet+down*AHEAD+right*SPACING*(index-(kinds.size()-1)*0.5)
		var mob := _creature(kinds[index])
		mob.global_position = _ground(at)
		mobs.append(mob)
	var zoom := CLOSE_ZOOM if kinds.size()==1 else ZOOM
	app.zoom_target = zoom
	app.camera.size = zoom
	# A lone creature stands in the middle of the shot.
	if kinds.size()==1: app.focus = mobs[0].global_position
	var prefix := "%s/%s%s" % [directory,biome,"" if picked.is_empty() else "_"+picked.replace(",","_")]
	await _shoot(prefix+"_stand.png")
	var up := -down
	for frame in range(WALK_FRAMES):
		for mob: Node3D in mobs:
			mob.global_position = _ground(mob.global_position+up*WALK_METRES/WALK_FRAMES,(mob as CollisionObject3D).get_rid())
		await physics_frame
	# The trails stay in view: the camera keeps its spot.
	await _shoot(prefix+"_walked.png")
	quit(0)

## A creature as MobDirector builds it, its AI off.
func _creature(kind: String) -> Node3D:
	var entity := Entity.create("cover_"+kind,kind,1,"nature","wild",1.0)
	var ground: Callable = app.mobs.ground
	var node: Node3D
	match kind:
		"slime":
			var slime := SlimeMotion.new()
			world.add_child(slime)
			var brain := SlimeBrain.new()
			slime.add_child(brain)
			brain.configure(slime,entity,"normal",app.player,ground,1)
			brain.set_physics_process(false)
			slime.state = "idle"
			slime.render_pose()
			node = slime
		"moosling":
			var moosling := Moosling.new()
			world.add_child(moosling)
			moosling.configure(entity,app.player,ground,1)
			node = moosling
		"fadenfuchs":
			var fox := Fadenfuchs.new()
			fox.configure(entity,app.player,ground,1)
			world.add_child(fox)
			node = fox
		_:
			var mob: FragmentMob = {"glutkaefer":Glutkaefer,"eisschnepfe":Eisschnepfe,"kieselmolch":Kieselmolch}[kind].new()
			entity.primary_element = AncientRegistry.fragment_element(kind)
			mob.configure(entity,app.player,ground,1)
			world.add_child(mob)
			node = mob
	node.set_physics_process(false)
	return node

## The terrain under a point (the feet stand on it, under snow or sand),
## past the creature's own body.
func _ground(at: Vector3, body := RID()) -> Vector3:
	var hit := world.terrain_ray(at.x,at.z,body)
	return hit.position if not hit.is_empty() else at

func _shoot(file: String) -> void:
	for i in range(SETTLE_FRAMES): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(file)
	print("Captured ",file)
