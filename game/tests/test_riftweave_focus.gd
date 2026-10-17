extends SceneTree
## The Rissgeflecht's focus, input and growth (user decisions 2026-10-15):
##   * the focus jumps to the nearest node in a direction, the shoulders change
##     the strand on the same ring, L3 goes to the core, the mouse finds a node;
##   * the input reads keys, the pad's buttons and cross, and a held stick
##     only once until it is let go;
##   * a first stage makes the node's roots grow in six beats, undisturbed by
##     a second stage set and taken back; a stage goes back; a click works;
##   * the seam at both screen edges remembers the side the focus is on;
##   * the focus line names the node, its stage and the possible act, a rune
##     node only its hint.

class FakePlayer extends Node:
	var element := "nature"
	var stillness: PlayerStillness

class FakeApp extends Node:
	var player: FakePlayer

const BEAT := PlayerStride.BEAT_S

var checks := 0
var failures := 0

func _initialize() -> void:
	InputBindings.install()
	var tree := RiftweaveTree.load_default()
	var art := RiftweaveArt.load_default()
	_focus(tree,art)
	_input()

func _process(_delta: float) -> bool:
	_screen()
	print("RIFTWEAVE FOCUS TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
	return true

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func _focus(tree: RiftweaveTree, art: RiftweaveArt) -> void:
	var focus := RiftweaveFocus.new()
	focus.configure(tree,art)
	check(focus.places.size()==tree.nodes.size()+1 and focus.places["seam.resonance|shape"].size()==2,"every node and the core can take the focus; the edge seam on both sides")
	check(focus.current==RiftweaveTree.CORE,"the focus starts on the core")
	var down := focus.step(Vector2.DOWN)
	check(down!=RiftweaveTree.CORE and tree.ring_of(down)==1,"down from the core: a node of the first ring (%s)" % down)
	var below := focus.at
	focus.step(Vector2.DOWN)
	check(focus.at.y>below.y,"down again: a node further down")
	focus.core()
	var right := focus.strand(1)
	check(tree.node(right).branch==0 and tree.ring_of(right)==1,"from the core the next strand is the first one's first node")
	var next := focus.strand(1)
	check(int(tree.node(next).branch)==1 and tree.ring_of(next)==1,"the shoulder changes the strand on the same ring (%s)" % next)
	check(int(tree.node(focus.strand(-1)).branch)==0,"and back")
	var at := focus.place("shape.bridge",Vector2.ZERO)
	check(focus.under(at+Vector2(10,-8))=="shape.bridge" and focus.under(at+Vector2(80,0))!="shape.bridge","the mouse finds the node under it")
	check(focus.core()==RiftweaveTree.CORE,"L3: the core")
	# The seam at both screen edges: the focus knows the side it stands on.
	var edge := "seam.resonance|shape"
	var sides: Array = focus.places[edge]
	var east: Vector2 = sides[0] if sides[0].x>sides[1].x else sides[1]
	focus.select(edge,east)
	check(focus.at==east,"the focus stands on the east side")
	var left := focus.step(Vector2.LEFT)
	var last := tree.branches.size()-1
	check(left!=edge and focus.at.x<east.x and tree.branches_of(left).any(func(index: Variant) -> bool: return int(index)==last),
		"left from the east side: a node of the last strand (%s)" % left)
	focus.select(edge,east)
	var up := focus.step(Vector2.UP)
	check(focus.at.x>RiftweaveFraming.LAYOUT.x*0.5,"up from the east side stays on the right (%s)" % up)

func _event_key(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	return event

func _event_button(button: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	return event

func _event_axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	return event

func _input() -> void:
	var reader := RiftweaveInput.new()
	check(reader.read(_event_key(KEY_ENTER))[0]==RiftweaveInput.Act.TAKE and reader.read(_event_key(KEY_BACKSPACE))[0]==RiftweaveInput.Act.REFUND,"Enter sets, Backspace takes back")
	check(reader.read(_event_button(JOY_BUTTON_A))[0]==RiftweaveInput.Act.TAKE and reader.read(_event_button(JOY_BUTTON_X))[0]==RiftweaveInput.Act.REFUND,"A sets, X takes back")
	check(reader.read(_event_button(JOY_BUTTON_RIGHT_SHOULDER))==[RiftweaveInput.Act.STRAND,1] and reader.read(_event_button(JOY_BUTTON_LEFT_STICK))[0]==RiftweaveInput.Act.CORE,"RB: next strand, L3: core")
	check(reader.read(_event_button(JOY_BUTTON_DPAD_DOWN))==[RiftweaveInput.Act.MOVE,Vector2.DOWN],"the cross moves the focus")
	check(reader.read(_event_button(JOY_BUTTON_B))[0]==RiftweaveInput.Act.CLOSE and reader.read(_event_key(KEY_PAGEDOWN))==[RiftweaveInput.Act.SCROLL,1],"B closes, Page Down scrolls")
	var first := reader.read(_event_axis(JOY_AXIS_LEFT_X,0.9))
	var held := reader.read(_event_axis(JOY_AXIS_LEFT_X,0.95))
	reader.read(_event_axis(JOY_AXIS_LEFT_X,0.1))
	var again := reader.read(_event_axis(JOY_AXIS_LEFT_X,0.9))
	check(first[0]==RiftweaveInput.Act.MOVE and held[0]==RiftweaveInput.Act.NONE and again[0]==RiftweaveInput.Act.MOVE,"a held stick moves once until it is let go")
	check(reader.read(_event_axis(JOY_AXIS_RIGHT_Y,0.9))==[RiftweaveInput.Act.SCROLL,1],"the right stick scrolls")

func _screen() -> void:
	var tree := RiftweaveTree.load_default()
	var app := FakeApp.new()
	app.player = FakePlayer.new()
	var body := CharacterBody3D.new()
	app.player.stillness = PlayerStillness.new(body)
	var screen := RiftweaveScreen.new()
	app.add_child(screen)
	root.add_child(app)
	screen.configure(app,tree,21.0)
	screen.open()
	var progress := screen.progress
	var free := progress.free
	screen.focus_on("shape.span")
	check(screen.page.nodes.focus=="shape.span" and screen.page.texts.focus=="shape.span","the focus reaches the sockets and the words")
	check(screen.page.texts.focus_line("en").begins_with("Framework") and screen.page.texts.focus_line("en").ends_with("Spend"),
		"the focus line: name, stage, act (%s)" % screen.page.texts.focus_line("en"))
	check(screen.take() and progress.rank("shape.span")==1 and progress.free==free-1 and screen.growing.has("shape.span"),"A sets a first stage; its roots begin to grow")
	var fill := func() -> float:
		var fills: PackedFloat32Array = (screen.page.roots.material as ShaderMaterial).get_shader_parameter("fill")
		var segments: Array = screen.art.roots.roots.filter(func(root: Dictionary) -> bool: return root.to=="shape.span")[0].segments
		return fills[int(segments[segments.size()-1])]
	check(fill.call()<1.0,"the root is not full at once")
	screen._process(BEAT)
	var early: float = fill.call()
	check(screen.take() and screen.refund() and progress.rank("shape.span")==1 and screen.growing.has("shape.span") and is_equal_approx(fill.call(),early),
		"a second stage set and taken back while it grows: the root grows on")
	for beat in range(RiftweaveScreen.GROW_STEPS): screen._process(BEAT)
	check(is_equal_approx(fill.call(),1.0) and screen.growing.is_empty(),"after %d beats the root is full" % RiftweaveScreen.GROW_STEPS)
	check(screen.refund() and progress.rank("shape.span")==0 and progress.free==free,"X takes the stage back")
	# A left click on a node focuses it and sets a stage there.
	var place: Vector2 = screen.focus.place("shape.span",Vector2.ZERO)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = screen.page.get_global_transform_with_canvas()*(place+Vector2(0,RiftweavePage.GROUND))
	screen.focus_on(RiftweaveTree.CORE)
	screen._unhandled_input(click)
	check(screen.focus.current=="shape.span" and progress.rank("shape.span")==1,"a left click focuses the node and sets a stage")
	var sealed := ""
	for id: String in tree.nodes:
		if progress.node_state(id)==RiftweaveProgress.State.SEALED: sealed = id
	screen.focus_on(sealed)
	check(screen.page.texts.focus_line("en").begins_with("Ring"),"a sealed node's line names its deed (%s)" % screen.page.texts.focus_line("en"))
	screen.focus_on("body.tough")
	check(screen.page.texts.focus_line("en").begins_with("Hint"),"a rune node's line is its hint")
	check(not screen.take() and progress.rank("body.tough")==0,"a node no root reaches cannot be set")
	screen.close()
	app.player.free()
	app.free()
	body.free()
