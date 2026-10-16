extends SceneTree
## The Rissgeflecht screen's frame and life cycle, headless (user 2026-10-15):
##   * the camera's shift puts the figure's feet exactly where the page needs
##     them, checked against a real orthogonal Camera3D, and the framing and
##     zoom come and go in steps at the beat;
##   * closed, the screen is hidden and processes and takes nothing; open, it
##     holds the figure still; closing frees it and the framing steps back;
##   * the stops scroll in steps, the deep moves the feet up by its scroll; a
##     held stick does not skip stops; an invalid tree or no player refuses;
##   * the player's element is read again at every opening;
##   * every sound the screen plays builds from the catalogue (2026-10-16).

class FakePlayer extends Node:
	var element := "nature"
	var stillness: PlayerStillness

class FakeApp extends Node:
	var player: FakePlayer

const BEAT := RiftweaveFraming.BEAT
const ZOOM := 21.0
## The app's camera looks from this offset toward its focus (App.CAMERA_OFFSET).
const CAMERA_OFFSET := Vector3(22,22,22)

var checks := 0
var failures := 0
var _closed := 0

func _initialize() -> void:
	InputBindings.install()
	_steps()

## The real camera and the screen's input need the tree, there from the first frame on.
func _process(_delta: float) -> bool:
	_shift()
	_screen()
	_sounds()
	print("RIFTWEAVE SCREEN TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
	return true

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func _shift() -> void:
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = ZOOM
	root.add_child(camera)
	camera.make_current()
	var layout_scale := root.get_visible_rect().size/RiftweaveFraming.LAYOUT
	var feet := Vector3(3.0,0.5,-2.0)
	var focus := feet+Vector3(0,0,-1)
	for goal: Vector2 in [Vector2(720,252),Vector2(168,150),Vector2(720,-58)]:
		camera.position = focus+CAMERA_OFFSET
		camera.look_at(focus,Vector3.UP)
		var basis := camera.global_transform.basis
		var moved := focus+RiftweaveFraming.full_shift(basis.x,basis.y,ZOOM/RiftweaveFraming.LAYOUT.y,feet,focus,goal)
		camera.position = moved+CAMERA_OFFSET
		camera.look_at(moved,Vector3.UP)
		var seen := camera.unproject_position(feet)/layout_scale
		check(seen.distance_to(goal)<0.5,"a real camera shows the feet at %s (got %s)" % [goal,seen])
	camera.free()

func _steps() -> void:
	var framing := RiftweaveFraming.new()
	framing.fixed_size = ZOOM
	check(not framing.active() and not framing.advance(BEAT),"closed, the framing does nothing")
	framing.open()
	check(not framing.advance(BEAT*0.5) and framing.share==0.0,"between beats nothing moves")
	var shares: Array = []
	for beat in range(RiftweaveFraming.STEPS+1):
		framing.advance(BEAT)
		shares.append(snappedf(framing.share,0.01))
	check(shares==[0.33,0.67,1.0,1.0],"the framing comes in %d steps at the beat (%s)" % [RiftweaveFraming.STEPS,shares])
	check(is_equal_approx(framing.size(30.0),ZOOM),"framed, the zoom is the fixed one")
	framing.close()
	for beat in range(RiftweaveFraming.STEPS): framing.advance(BEAT)
	check(framing.share==0.0 and not framing.active() and is_equal_approx(framing.size(30.0),30.0),"closing steps back to the player's zoom")

func _press(screen: RiftweaveScreen, action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	screen._unhandled_input(event)

func _screen() -> void:
	var tree := RiftweaveTree.load_default()
	var app := FakeApp.new()
	var screen := RiftweaveScreen.new()
	app.add_child(screen)
	root.add_child(app)
	screen.configure(app,tree,ZOOM)
	check(not screen.open(),"no player: the screen refuses")
	app.player = FakePlayer.new()
	var body := CharacterBody3D.new()
	app.player.stillness = PlayerStillness.new(body)
	app.player.stillness.free_input()
	var broken := RiftweaveScreen.new()
	broken.configure(app,RiftweaveTree.from_data(null),ZOOM)
	check(not broken.open() and not broken.visible,"an invalid tree: the screen refuses")
	broken.free()
	screen.closed.connect(func() -> void: _closed += 1)
	check(not screen.visible and not screen.is_processing() and not screen.is_processing_unhandled_input(),"closed: hidden, no process, no input")
	check(screen.open(),"the screen opens")
	check(screen.is_open() and screen.visible and screen.is_processing() and app.player.stillness.input_reasons()==[PlayerStillness.RIFTWEAVE],
		"open: shown, processing, the figure held by its own reason")
	check(screen.progress!=null and screen.progress.free==int(tree.sample_progress.free_points),"open: the sample state")
	check(screen.beat==0 and screen.page!=null and screen.page.bed.beat==0,"open: the page starts at the first beat")
	screen._process(BEAT)
	check(screen.beat==1 and screen.page.bed.beat==1 and screen.page.seals.beat==1,"a beat reaches the page")
	screen._process(BEAT*0.5)
	check(screen.beat==1,"between two beats the page holds still")
	check(is_equal_approx(screen.feet_target().y,RiftweaveScreen.GROUND_Y),"the first screen: feet on the ground")
	_press(screen,"move_down")
	check(screen.stop==RiftweaveScreen.Stop.TREE and screen.focus.current!=RiftweaveTree.CORE,"down moves the focus, not the page")
	var page_down := InputEventKey.new()
	page_down.keycode = KEY_PAGEDOWN
	page_down.pressed = true
	screen._unhandled_input(page_down)
	for beat in range(RiftweaveScreen.SCROLL_STEPS): screen._process(BEAT)
	check(screen.stop==RiftweaveScreen.Stop.DEEP and is_equal_approx(screen.scroll,RiftweaveScreen.DEEP_SCROLL),"Page Down: the deep, in %d steps" % RiftweaveScreen.SCROLL_STEPS)
	check(is_equal_approx(screen.feet_target().y,RiftweaveScreen.GROUND_Y-RiftweaveScreen.DEEP_SCROLL),"at the deep the world moves up with the page")
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_Y
	stick.axis_value = 1.0
	screen._unhandled_input(stick)
	check(screen.stop==RiftweaveScreen.Stop.DEEP,"the left stick never scrolls")
	screen.go_to(RiftweaveScreen.Stop.DETAIL)
	screen._process(BEAT)
	var halfway := screen.feet_target()
	check(halfway!=RiftweaveScreen.STRIP_FEET and halfway!=screen.stop_target(RiftweaveScreen.Stop.DEEP),"the feet move to the strip in steps, not at once")
	for beat in range(RiftweaveScreen.SCROLL_STEPS): screen._process(BEAT)
	screen.go_to(RiftweaveScreen.Stop.DETAIL+5)
	check(screen.stop==RiftweaveScreen.Stop.DETAIL and screen.feet_target()==RiftweaveScreen.STRIP_FEET,"past the last stop: the detail page, feet at the strip's left")
	_press(screen,"menu")
	check(not screen.is_open() and not screen.visible and not app.player.stillness.input_blocked() and _closed==1,"Esc closes: hidden, the figure free, closed told once")
	check(screen.is_processing(),"closing: the framing still steps back")
	screen._process(BEAT)
	app.player.element = "flame"
	check(screen.open() and screen.progress.element=="flame" and screen.progress.known("ember_breath"),"reopened while stepping back: the player's element is read again")
	check(screen.beat==0 and screen.scroll==0.0 and screen.page.position.y==0.0,"reopened: first beat, first screen")
	_press(screen,"riftweave")
	for beat in range(RiftweaveFraming.STEPS+1): screen._process(BEAT)
	check(not screen.is_processing() and not screen.framing.active() and _closed==2,"framing back: the screen rests")
	app.player.free()
	app.free()
	body.free()

## Every SOUND_ constant names an event all of whose takes load: a missing
## import would leave the screen silent without an error.
func _sounds() -> void:
	var screen := RiftweaveScreen.new()
	var constants: Dictionary = screen.get_script().get_script_constant_map()
	screen.free()
	var catalogue := SfxCatalogue.new()
	var entries: Variant = JSON.parse_string(FileAccess.get_file_as_string(SfxCatalogue.PATH))
	var named: Array[String] = []
	var silent: Array[String] = []
	for key: String in constants:
		if not key.begins_with("SOUND_"): continue
		var id := str(constants[key])
		named.append(id)
		var takes: int = (entries as Dictionary).get(id,{}).get("files",[]).size() if entries is Dictionary else 0
		var stream := catalogue.stream(constants[key]) as AudioStreamRandomizer
		if takes==0 or stream==null or stream.streams_count!=takes: silent.append(id)
	check(not named.is_empty() and silent.is_empty(),"sounds: every take of the %d sounds the screen plays loads (silent: %s)" % [named.size(),silent])
