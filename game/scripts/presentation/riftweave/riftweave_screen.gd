class_name RiftweaveScreen
extends Control
## The Rissgeflecht as its own game screen (plan progression.md §6.2): the
## live world above with the figure standing on the ground, the tree hanging
## below it, a stop at the deep and a detail page with the tree as a strip.
## Opened by K or the pad's Back held (user 2026-10-15); the world runs on and
## the figure stands still and can be hit, which does not close the screen.
## The focus jumps from node to node; a stage is set or taken back on the
## focused node, and a node's roots grow in steps when its first stage is set.
##
## Light by rule (performance.md §8, user 2026-10-15): closed, the screen is
## hidden and processes nothing, takes no input and draws nothing; open, it
## only moves at the world's 100 ms beat. The camera frames the figure through
## RiftweaveFraming, never a second view.

signal opened
signal closed

enum Stop {TREE, DEEP, DETAIL}

const BEAT := PlayerStride.BEAT_S
## Beats a move between two stops takes (stepped like the framing).
const SCROLL_STEPS := 3
## Beats a node's roots take to grow when its first stage is set (user 2026-10-15).
const GROW_STEPS := 6
## Canvas units the page moves down for the stop at the deep (the sample's).
const DEEP_SCROLL := 310.0
## Where the feet stand on the page: on the ground just below the root
## layer's top (the mockups' surface), and at the strip's left on the detail page.
const GROUND_Y := RiftweavePage.GROUND+2.0
const STRIP_FEET := Vector2(168.0,150.0)

var app: Node
var tree: RiftweaveTree
var art: RiftweaveArt
var page: RiftweavePage
var progress: RiftweaveProgress
var framing := RiftweaveFraming.new()
var focus := RiftweaveFocus.new()
var reader := RiftweaveInput.new()
## The world's 100 ms beats since the screen opened.
var beat := 0
var stop: int = Stop.TREE
## The page's scroll in canvas units, stepped toward the stop's.
var scroll := 0.0
## Nodes whose roots grow -> beats grown of GROW_STEPS.
var growing: Dictionary = {}
var _open := false
var _core_x := RiftweaveFraming.LAYOUT.x*0.5
var _scroll_from := 0.0
var _target_from := Vector2.ZERO
var _step := SCROLL_STEPS
var _time := 0.0

## `zoom` is the world camera's default size: the mockups' zoom.
func configure(owner_app: Node, source: RiftweaveTree, zoom: float) -> void:
	app = owner_app
	tree = source
	framing = RiftweaveFraming.new()
	framing.fixed_size = zoom
	progress = null
	growing = {}
	_open = false
	stop = Stop.TREE
	scroll = 0.0
	_step = SCROLL_STEPS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if art==null:   # the art and the page are built once, with the app's UI
		art = RiftweaveArt.load_default()
		if art.valid:
			page = RiftweavePage.new()
			page.name = "Page"
			add_child(page)
			page.configure(art,tree)
	if art.valid:
		_core_x = art.socket(RiftweaveTree.CORE).x*RiftweaveArt.TEXEL
		focus.configure(tree,art)
	_rest()

func is_open() -> bool:
	return _open

func toggle() -> void:
	if _open: close()
	else: open()

## Opens on the first screen with the focus on the core. Refused (false) while
## the tree's data or the player's state does not hold (fail closed).
func open() -> bool:
	if _open or tree==null or not tree.valid or page==null or app==null or app.player==null or not is_instance_valid(app.player): return false
	var element := str(app.player.element)
	if progress==null:
		progress = RiftweaveProgress.from_data(tree,tree.sample_progress,element)
		if progress==null:
			push_warning("RiftweaveScreen: the sample state does not hold for element %s" % element)
			return false
	elif progress.element!=element:
		progress.element = element   # the element's own spell follows the player's element
		progress.enforce_slots()
	_open = true
	visible = true
	stop = Stop.TREE
	scroll = 0.0
	_step = SCROLL_STEPS
	_time = 0.0
	beat = 0
	growing = {}
	reader = RiftweaveInput.new()   # a stick held when it closed counts from now on
	page.position.y = -scroll
	page.show_state(progress)
	page.set_focus(focus.core())
	page.step(beat)
	framing.target = feet_target()
	framing.open()
	app.player.stillness.block_input(PlayerStillness.RIFTWEAVE)
	set_process(true)
	set_process_unhandled_input(true)
	opened.emit()
	return true

func close() -> void:
	if not _open: return
	_open = false
	visible = false
	framing.close()
	set_process_unhandled_input(false)
	if app!=null and app.player!=null and is_instance_valid(app.player): app.player.stillness.unblock_input(PlayerStillness.RIFTWEAVE)
	closed.emit()

## Where the feet stand at a stop, at that stop's scroll.
func stop_target(at: int) -> Vector2:
	return STRIP_FEET if at==Stop.DETAIL else Vector2(_core_x,GROUND_Y-_stop_scroll(at))

## Where the feet stand now, stepped between two stops.
func feet_target() -> Vector2:
	if _step>=SCROLL_STEPS: return stop_target(stop)
	return _target_from.lerp(stop_target(stop),float(_step)/float(SCROLL_STEPS))

func go_to(next: int) -> void:
	next = clampi(next,Stop.TREE,Stop.DETAIL)
	if next==stop: return
	_target_from = feet_target()
	_scroll_from = scroll
	stop = next
	_step = 0
	_time = 0.0

## Moves the focus to `id` (a node or the core), on its place nearest to
## `near` (where the focus stands when not given).
func focus_on(id: String, near: Variant = null) -> void:
	page.set_focus(focus.select(id,near if near is Vector2 else focus.at))

## Sets a stage on the focused node; its roots grow when it is the first.
func take() -> bool:
	var id := focus.current
	var first := progress.rank(id)==0
	if not progress.take(id): return false
	if first: growing[id] = 0
	page.show_state(progress,_shares())
	return true

## Takes a stage back from the focused node; a root stops growing once its node has no stage.
func refund() -> bool:
	var id := focus.current
	if not progress.refund(id): return false
	if progress.rank(id)==0: growing.erase(id)
	page.show_state(progress,_shares())
	return true

## One beat drives everything open: the scroll's steps, a growing root and the page's life.
func _process(delta: float) -> void:
	framing.advance(delta)
	if _open:
		_time += delta
		if _time>=BEAT:
			_time -= BEAT
			_beat()
	elif not framing.active():
		_rest()

func _beat() -> void:
	beat += 1
	if _step<SCROLL_STEPS:
		_step += 1
		scroll = lerpf(_scroll_from,_stop_scroll(stop),float(_step)/float(SCROLL_STEPS))
		page.position.y = -scroll
		framing.target = feet_target()
	if not growing.is_empty():
		for id: String in growing.keys(): growing[id] = int(growing[id])+1
		page.show_growth(progress,_shares())
		for id: String in growing.keys():
			if int(growing[id])>=GROW_STEPS: growing.erase(id)
	page.step(beat)

## Each growing node's share of its roots.
func _shares() -> Dictionary:
	var out := {}
	for id: String in growing: out[id] = float(growing[id])/float(GROW_STEPS)
	return out

func _unhandled_input(event: InputEvent) -> void:
	if not _open: return
	var answer := reader.read(event)
	match answer[0]:
		RiftweaveInput.Act.CLOSE: close()
		RiftweaveInput.Act.SCROLL:
			if _step>=SCROLL_STEPS: go_to(stop+int(answer[1]))   # one move at a time: a swipe's many notches go nowhere
		RiftweaveInput.Act.MOVE: page.set_focus(focus.step(answer[1]))
		RiftweaveInput.Act.STRAND: page.set_focus(focus.strand(int(answer[1])))
		RiftweaveInput.Act.CORE: page.set_focus(focus.core())
		RiftweaveInput.Act.POINT: _point(answer[1])
		RiftweaveInput.Act.TAKE:
			if answer[1]!=null and not _point(answer[1]): return
			take()
		RiftweaveInput.Act.REFUND:
			if answer[1]!=null and not _point(answer[1]): return
			refund()
		_: return
	get_viewport().set_input_as_handled()

## Focuses the node under the pointer at `pointer` (the event's position, in
## the viewport); false when there is none.
func _point(pointer: Vector2) -> bool:
	if stop==Stop.DETAIL: return false
	var local := page.get_global_transform_with_canvas().affine_inverse()*pointer-Vector2(0,RiftweavePage.GROUND)
	var under := focus.under(local)
	if under.is_empty(): return false
	focus_on(under,local)
	return true

func _stop_scroll(at: int) -> float:
	return DEEP_SCROLL if at==Stop.DEEP else 0.0

## Nothing processes, takes input or draws while closed.
func _rest() -> void:
	visible = false
	set_process(false)
	set_process_unhandled_input(false)
