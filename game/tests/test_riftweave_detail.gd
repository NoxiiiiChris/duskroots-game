extends SceneTree
## The Rissgeflecht's detail page with the strip (user decisions 2026-10-14
## and 2026-10-15), headless:
##   * every strand lies on the strip once, by ring and then by angle, seams
##     off it, and the longest fits the layout; the soil band lies in the bed,
##     its bands round the world never overlap and leave only the world clear;
##   * scrolling past the deep shows the detail page instead of the page, the
##     core's focus moves to the first strand's first node, the hidden page rests;
##   * left and right walk the strand and stay at its ends, a seam stands
##     before its ring's first node, the shoulders change the strand;
##   * A sets a stage and the strip's root grows to the node in six beats; a
##     click on a strip node focuses it and sets a stage; up goes back to the
##     tree; closed on the detail page, the screen reopens on the tree.

class FakePlayer extends Node:
	var element := "nature"
	var stillness: PlayerStillness

class FakeApp extends Node:
	var player: FakePlayer

const BEAT := PlayerStride.BEAT_S
const STRAND := ["shape.reach","shape.lasso","shape.forms","shape.span","shape.bridge","shape.layers"]

var checks := 0
var failures := 0

func _initialize() -> void:
	InputBindings.install()

## The screen's input and the strip's transforms need the tree, there from the first frame on.
func _process(_delta: float) -> bool:
	_screen()
	print("RIFTWEAVE DETAIL TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
	return true

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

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
	check(screen.open(),"the screen opens")
	var strip := screen.detail.strip
	_strands(tree,strip)
	check(screen.page.visible and not screen.detail.visible,"the first screen: the page, no detail page")
	_press_key(screen,KEY_PAGEDOWN)
	for beat in range(RiftweaveScreen.SCROLL_STEPS): screen._process(BEAT)
	_press_key(screen,KEY_PAGEDOWN)
	check(screen.stop==RiftweaveScreen.Stop.DETAIL and screen.detail.visible and not screen.page.visible,"past the deep: the detail page instead of the page")
	check(screen.focus.current==STRAND[0] and strip.focus==STRAND[0] and strip.branch==0,"the core's focus moves to the first strand's first node")
	check(is_equal_approx(screen.scroll,RiftweaveScreen.DEEP_SCROLL),"the page keeps the deep's scroll under the detail page")
	var page_beat := screen.page.bed.beat
	var roots := screen.page.roots.material as ShaderMaterial
	var roots_beat: int = roots.get_shader_parameter("beat")
	for beat in range(RiftweaveScreen.SCROLL_STEPS): screen._process(BEAT)
	check(screen.page.bed.beat==page_beat and int(roots.get_shader_parameter("beat"))==roots_beat and screen.beat>page_beat,"the hidden page rests")
	check(screen.feet_target()==RiftweaveStrip.FEET,"the feet stand at the strip's left")
	# Walking the strand.
	_press(screen,"move_right")
	check(screen.focus.current==STRAND[1] and strip.focus==STRAND[1] and screen.page.nodes.focus==STRAND[1],"right: the next node, on the strip and the page")
	_press(screen,"move_left")
	_press(screen,"move_left")
	check(screen.focus.current==STRAND[0],"left stays at the strand's first node")
	for step in range(STRAND.size()+1): _press(screen,"move_right")
	check(screen.focus.current==STRAND[STRAND.size()-1],"right stays at the strand's last node")
	screen.focus_on(STRAND[0])
	_press(screen,"move_down")
	check(screen.stop==RiftweaveScreen.Stop.DETAIL and screen.focus.current==STRAND[0],"down does nothing on the detail page")
	_press_button(screen,JOY_BUTTON_LEFT_STICK)
	check(screen.focus.current==STRAND[0],"the strip's core takes no focus")
	check(strip.beside("seam.shape|dissolve",1)=="shape.span" and strip.beside("seam.shape|dissolve",-1)=="shape.forms","a seam stands before its ring's first node")
	_press_button(screen,JOY_BUTTON_RIGHT_SHOULDER)
	check(strip.branch==1 and strip.strand().has(screen.focus.current),"RB: the next strand on the strip")
	_press_button(screen,JOY_BUTTON_LEFT_SHOULDER)
	check(strip.branch==0 and strip.strand().has(screen.focus.current),"LB: back to the first strand")
	# A stage set on the strip grows its root there.
	var progress := screen.progress
	screen.focus_on("shape.layers")
	var before := strip.lit_until()
	check(is_equal_approx(before,strip.node_at(STRAND.find("shape.bridge")).x),"the root is lit to the last grown node")
	_press_button(screen,JOY_BUTTON_A)
	check(progress.rank("shape.layers")==1 and screen.growing.has("shape.layers"),"A sets a stage on the detail page")
	screen._process(BEAT)
	var early := strip.lit_until()
	check(early>before and early<strip.node_at(STRAND.find("shape.layers")).x,"the strip's root grows in steps")
	for beat in range(RiftweaveScreen.GROW_STEPS): screen._process(BEAT)
	check(is_equal_approx(strip.lit_until(),strip.node_at(STRAND.find("shape.layers")).x) and screen.growing.is_empty(),"after %d beats it reaches the node" % RiftweaveScreen.GROW_STEPS)
	_press_button(screen,JOY_BUTTON_X)
	check(progress.rank("shape.layers")==0 and is_equal_approx(strip.lit_until(),before),"X takes it back, the root dark again")
	# The mouse.
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = strip.get_global_transform_with_canvas()*strip.node_at(STRAND.find("shape.span"))
	var span := progress.rank("shape.span")
	screen._unhandled_input(click)
	check(screen.focus.current=="shape.span" and progress.rank("shape.span")==span+1,"a click on a strip node focuses it and sets a stage")
	click.position = strip.get_global_transform_with_canvas()*Vector2(strip.size.x*0.5,strip.size.y+100.0)
	screen._unhandled_input(click)
	check(screen.focus.current=="shape.span" and progress.rank("shape.span")==span+1,"a click beside the strip does nothing")
	# Back to the tree.
	_press(screen,"move_up")
	check(screen.stop==RiftweaveScreen.Stop.DEEP and screen.page.visible and not screen.detail.visible and screen.page.nodes.focus=="shape.span","up: back to the tree, the focus kept")
	for beat in range(RiftweaveScreen.SCROLL_STEPS): screen._process(BEAT)
	_press_key(screen,KEY_PAGEDOWN)
	check(screen.stop==RiftweaveScreen.Stop.DETAIL,"Page Down: the detail page again")
	screen.close()
	check(screen.open() and screen.stop==RiftweaveScreen.Stop.TREE and screen.page.visible and not screen.detail.visible,"closed on the detail page, it reopens on the tree")
	screen.close()
	app.player.free()
	app.free()
	body.free()

func _strands(tree: RiftweaveTree, strip: RiftweaveStrip) -> void:
	var on_strip := 0
	var ordered := true
	var widest := 0
	var seams_off := true
	for index in tree.branches.size():
		strip.branch = index
		var ids := strip.strand()
		on_strip += ids.size()
		widest = maxi(widest,ids.size())
		for i in ids.size():
			var node := tree.node(ids[i])
			seams_off = seams_off and node.kind!=RiftweaveTree.SEAM and int(node.branch)==index
			if i==0: continue
			var last := tree.node(ids[i-1])
			ordered = ordered and (float(last.ring)<float(node.ring) or (float(last.ring)==float(node.ring) and float(last.local)<float(node.local)))
	strip.branch = 0
	var plain := tree.nodes.keys().filter(func(id: String) -> bool: return tree.node(id).kind!=RiftweaveTree.SEAM).size()
	check(on_strip==plain and seams_off,"every node of a strand lies on its strip once, no seam (%d of %d)" % [on_strip,plain])
	check(ordered and strip.strand()==STRAND,"the strip's order: by ring, then by angle")
	check(strip.node_at(widest-1).x+RiftweaveFocus.REACH<=strip.size.x,"the longest strand fits the layout (%d nodes)" % widest)
	var bed := Vector2(strip.art.bed.texels[0],strip.art.bed.texels[1])
	check(strip.soil_top()>=0.0 and strip.soil_top()+RiftweaveStrip.HEIGHT/RiftweaveArt.TEXEL<=bed.y and strip.size.x/RiftweaveArt.TEXEL<=bed.x,"the soil band lies inside the bed")
	_bands(strip)

## The soil's bands: none overlaps another, together with the solid world they
## fill the strip, and the soil shows more with every step away from the world.
func _bands(strip: RiftweaveStrip) -> void:
	var bands := strip.fade_bands()
	var apart := true
	var area := 0.0
	for i in bands.size():
		var rect: Rect2 = bands[i][0]
		area += rect.get_area()
		for j in range(i+1,bands.size()):
			apart = apart and rect.intersection(bands[j][0]).get_area()<=0.0
	var steps := RiftweaveStrip.FADE_SHARES.size()
	var solid := Vector2(RiftweaveStrip.WORLD_WIDTH-steps*RiftweaveStrip.FADE_STEP,RiftweaveStrip.FEET.y+RiftweaveStrip.FADE_BELOW)
	check(apart,"no two soil bands overlap (the soil is never laid twice)")
	check(is_equal_approx(area+solid.x*solid.y,strip.size.x*strip.size.y),"the bands and the solid world fill the strip")
	var rising := true
	for i in range(1,steps):   # after the two outer bands, each step's pair
		rising = rising and float(bands[2+i*2][1])>float(bands[i*2][1]) and is_equal_approx(float(bands[3+i*2][1]),float(bands[2+i*2][1]))
	check(rising and float(bands[0][1])==1.0 and float(bands[1][1])==1.0,"the soil shows more with every step, fully beyond them")

func _press(screen: RiftweaveScreen, action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	screen._unhandled_input(event)

func _press_key(screen: RiftweaveScreen, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	screen._unhandled_input(event)

func _press_button(screen: RiftweaveScreen, button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	screen._unhandled_input(event)
