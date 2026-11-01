extends SceneTree
## Speech bubble review captures (not a test; Documentation/plan/speech-bubbles.md):
## by day, a player emote over the figure, then a tool message over it, with
## the nearest creature on screen reacting. Usage:
## Godot --path game --script res://tests/capture_speech_bubbles.gd -- [tag] [--lang=de|en]
## Writes artifacts/speech-bubbles/<tag>_<shot>.png (the frame) and
## <tag>_<shot>_close.png (the middle of the frame, where the figure stands).

const CaptureStart := preload("res://tests/capture_start.gd")
const SEED := "speech-bubbles"
const WINDOW := Vector2i(1728,1080)
## The close view round the screen's centre (screen px).
const CLOSE := Vector2i(720,480)
## A creature farther than this from the figure is left out of the picture (m).
const CREATURE_NEAR := 12.0
## Midday: the figure and its bubble in daylight.
const MINUTE := 780
const SETTLE_FRAMES := 60
## Frames for a bubble to pop in and its glyph to grow (well past its beats).
const POP_FRAMES := 40

var app: Node
var directory := ""
var tag := "bubbles"
var language := ""

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--lang="): language = argument.trim_prefix("--lang=")
		elif not argument.begins_with("--"): tag = argument
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	root.size = WINDOW
	app.developer_seed = WorldDescriptor.seed_from_input(SEED)
	app.open_world(null)
	if not await CaptureStart.wait_ready(self,app):
		print("world fell back: %s" % app.world_root.failure)
		quit(1)
		return
	app.begin()
	# The app pins English under a script (App: test runners); a --lang wins.
	if not language.is_empty():
		DuskrootLocale.forced = language
		DuskrootLocale.apply(language)
	directory = ProjectSettings.globalize_path("res://../artifacts/speech-bubbles")
	DirAccess.make_dir_recursive_absolute(directory)
	app.session.time_frozen = true
	app.session.world.state.minute = MINUTE
	app.player.controls_enabled = false
	for i in range(SETTLE_FRAMES): await process_frame
	var bubbles := OverheadBubbles.of(app.player,OverheadBubbles.PLAYER_HEAD)
	print("bubble art: ",bubbles.available())
	var creature := _nearest_creature()
	if creature!=null: print("creature: ",creature.name," at ",creature.global_position.distance_to(app.player.global_position)," m")
	app.session.send_emote("heart")
	if creature!=null: creature.react("alert")
	await _shot("01_emote")
	# A tool message as the wheel's HUD routes it (the tool may rest in a capture).
	bubbles.say(DuskrootLocale.t("TOOL_DIG_NOTHING"),OverheadBubbles.HINT,RiftTool.MESSAGE_SECONDS)
	if creature!=null: creature.react("question",Time.get_ticks_msec()+roundi(Creature.REACT_GAP_SECONDS*1000.0))
	await _shot("02_message")
	quit(0)

## The creature nearest the figure within CREATURE_NEAR, or null.
func _nearest_creature() -> Creature:
	var best: Creature = null
	var best_distance := CREATURE_NEAR
	for node: Node in app.get_tree().get_nodes_in_group(GroundCoverField.ACTOR_GROUP):
		var creature := node as Creature
		if creature==null: continue
		var distance := creature.global_position.distance_to(app.player.global_position)
		if distance<best_distance:
			best = creature
			best_distance = distance
	return best

func _shot(name: String) -> void:
	for i in range(POP_FRAMES): await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := directory+"/"+tag+"_"+name
	image.save_png(path+".png")
	var close := Rect2i((image.get_size()-CLOSE)/2,CLOSE).intersection(Rect2i(Vector2i.ZERO,image.get_size()))
	image.get_region(close).save_png(path+"_close.png")
	print("Captured ",path)
