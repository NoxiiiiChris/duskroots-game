class_name RiftweaveScreen
extends Control
## The Rissgeflecht as its own game screen (plan progression.md §6.2): the
## live world above with the figure standing on the ground, the tree hanging
## below it, a stop at the deep and a detail page with the tree as a strip,
## where left and right walk the focused strand, and the node's panel, which
## Y, Space or a click turns.
## Opened by K or the pad's Back held (user 2026-10-15); the world runs on and
## the figure stands still and can be hit, which does not close the screen.
## The focus jumps from node to node; a stage is set or taken back on the
## focused node, and a node's roots grow in steps when its first stage is set.
##
## Its sounds (package 7, user 2026-10-15) are roots and earth; moving the
## focus and the strand and a refusal borrow the UI's own.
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
const STRIP_FEET := RiftweaveStrip.FEET
const SOUND_OPEN := &"sfx_ui_weave_open"
const SOUND_CLOSE := &"sfx_ui_weave_close"
const SOUND_TAKE := &"sfx_ui_weave_take"
const SOUND_REFUND := &"sfx_ui_weave_refund"
const SOUND_GROW := &"sfx_ui_weave_grow"
const SOUND_TURN := &"sfx_ui_weave_turn"
const SOUND_SCROLL := &"sfx_ui_weave_scroll"
const SOUND_FOCUS := &"sfx_ui_hover"
const SOUND_STRAND := &"sfx_ui_tab"
const SOUND_REFUSE := &"sfx_ui_wheel_refuse"

var app: Node
var tree: RiftweaveTree
var art: RiftweaveArt
var page: RiftweavePage
var detail: RiftweaveDetail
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
## The focus the last focus sound was for (the mouse resting on a node stays quiet).
var _heard := ""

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
			detail = RiftweaveDetail.new()
			detail.name = "Detail"
			add_child(detail)
			detail.configure(art,tree,page.nodes)
			RiftweaveTexts.warm(tree)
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
	focus.core()
	page.show_state(progress)
	_show_stop()
	page.step(beat)
	framing.target = feet_target()
	framing.open()
	app.player.stillness.block_input(PlayerStillness.RIFTWEAVE)
	set_process(true)
	set_process_unhandled_input(true)
	_heard = focus.current
	_sound(SOUND_OPEN)
	opened.emit()
	return true

func close() -> void:
	if not _open: return
	_open = false
	visible = false
	framing.close()
	set_process_unhandled_input(false)
	if app!=null and app.player!=null and is_instance_valid(app.player): app.player.stillness.unblock_input(PlayerStillness.RIFTWEAVE)
	_sound(SOUND_CLOSE)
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
	if next==stop or not _open: return
	_target_from = feet_target()
	_scroll_from = scroll
	stop = next
	_step = 0
	_time = 0.0
	if stop==Stop.DETAIL and focus.current==RiftweaveTree.CORE: focus.strand(1)   # the core has no panel: the first strand's first node
	_heard = focus.current
	_show_stop()
	_sound(SOUND_SCROLL)

## Moves the focus to `id` (a node or the core), on its place nearest to
## `near` (where the focus stands when not given).
func focus_on(id: String, near: Variant = null) -> void:
	_show_focus(focus.select(id,near if near is Vector2 else focus.at))

## Sets a stage on the focused node; its roots grow when it is the first.
func take() -> bool:
	var id := focus.current
	var first := progress.rank(id)==0
	if not progress.take(id):
		_sound(SOUND_REFUSE)
		return false
	if first: growing[id] = 0
	_show_state()
	_sound(SOUND_TAKE)
	return true

## Takes a stage back from the focused node; a root stops growing once its node has no stage.
func refund() -> bool:
	var id := focus.current
	if not progress.refund(id):
		_sound(SOUND_REFUSE)
		return false
	if progress.rank(id)==0: growing.erase(id)
	_show_state()
	_sound(SOUND_REFUND)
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
	if stop==Stop.DETAIL: detail.step(beat)   # a running turn of the panel, its stone's life
	if not growing.is_empty():
		for id: String in growing.keys(): growing[id] = int(growing[id])+1
		if growing.values().has(1): _sound(SOUND_GROW)   # a root sets out, once however many do
		var shares := _shares()
		page.show_growth(progress,shares)
		if stop==Stop.DETAIL: detail.show_growth(shares)
		for id: String in growing.keys():
			if int(growing[id])>=GROW_STEPS: growing.erase(id)
	if stop!=Stop.DETAIL: page.step(beat)   # hidden under the detail page, the page's life rests

## Each growing node's share of its roots.
func _shares() -> Dictionary:
	var out := {}
	for id: String in growing: out[id] = float(growing[id])/float(GROW_STEPS)
	return out

func _unhandled_input(event: InputEvent) -> void:
	if not _open: return
	HintLine.note_event(get_tree(),event)
	if stop==Stop.DETAIL: detail.follow_inputs()   # the icons follow the device
	var answer := reader.read(event)
	match answer[0]:
		RiftweaveInput.Act.CLOSE: close()
		RiftweaveInput.Act.SCROLL:
			if _step>=SCROLL_STEPS: go_to(stop+int(answer[1]))   # one move at a time: a swipe's many notches go nowhere
		RiftweaveInput.Act.MOVE: _move(answer[1])
		RiftweaveInput.Act.STRAND: _show_focus(focus.strand(int(answer[1])),SOUND_STRAND)
		RiftweaveInput.Act.CORE:
			if stop!=Stop.DETAIL: _show_focus(focus.core())   # the strip's core has no panel
		RiftweaveInput.Act.POINT: _point(answer[1])
		RiftweaveInput.Act.TURN:
			if stop==Stop.DETAIL: _turn()
		RiftweaveInput.Act.TAKE,RiftweaveInput.Act.REFUND:
			var act: int = answer[0]
			if answer[1]!=null:
				act = _click(act,answer[1])
				if act==RiftweaveInput.Act.NONE: return
			if act==RiftweaveInput.Act.TAKE: take()
			elif act==RiftweaveInput.Act.REFUND: refund()
		_: return
	get_viewport().set_input_as_handled()

## The focus moves in `direction`: from node to node on the tree; on the
## detail page left and right along the strand, up back to the tree.
func _move(direction: Vector2) -> void:
	if stop!=Stop.DETAIL:
		_show_focus(focus.step(direction))
	elif absf(direction.x)>=absf(direction.y):
		focus_on(detail.beside(focus.current,1 if direction.x>0.0 else -1))
	elif direction.y<0.0 and _step>=SCROLL_STEPS:
		go_to(Stop.DEEP)

## What a click of `act` (TAKE left, REFUND right) at `pointer` does: on a node
## it focuses it and keeps its act; on the panel the left button turns it or
## works its button (setting, or taking back on a full node). NONE: nothing there.
func _click(act: int, pointer: Vector2) -> int:
	if _point(pointer): return act
	if stop!=Stop.DETAIL: return RiftweaveInput.Act.NONE
	var on_panel := detail.panel.act_at(pointer)
	if on_panel==RiftweaveInput.Act.TURN:
		if act==RiftweaveInput.Act.TAKE: _turn()
		return RiftweaveInput.Act.TURN
	if on_panel==RiftweaveInput.Act.NONE: return RiftweaveInput.Act.NONE
	return on_panel if act==RiftweaveInput.Act.TAKE else act

## Focuses the node under the pointer at `pointer` (the event's position, in
## the viewport); false when there is none.
func _point(pointer: Vector2) -> bool:
	if stop==Stop.DETAIL:
		var on_strip := detail.under(pointer)
		if on_strip.is_empty(): return false
		focus_on(on_strip)
		return true
	var local := page.get_global_transform_with_canvas().affine_inverse()*pointer-Vector2(0,RiftweavePage.GROUND)
	var under := focus.under(local)
	if under.is_empty(): return false
	focus_on(under,local)
	return true

## The page at the tree's stops, the detail page at its own; the hidden one draws nothing.
func _show_stop() -> void:
	var on_detail := stop==Stop.DETAIL
	page.visible = not on_detail
	detail.visible = on_detail
	if on_detail:
		detail.front()
		detail.show_state(progress,focus.current,_shares())
	page.set_focus(focus.current)

## The focus on `id`, sounding `sound` when it moved.
func _show_focus(id: String, sound := SOUND_FOCUS) -> void:
	page.set_focus(id)
	if stop==Stop.DETAIL: detail.set_focus(id)
	if id!=_heard:
		_heard = id
		_sound(sound)

## Turns the detail page's panel; a node with one side refuses, a turn under way goes on.
func _turn() -> void:
	if detail.panel.turning(): return
	_sound(SOUND_TURN if detail.turn() else SOUND_REFUSE)

## Sound `id` on the UI, when the game's audio is there (tests have none).
func _sound(id: StringName) -> void:
	var audio := AudioDirector.of(self)
	if audio!=null: audio.play(id)

func _show_state() -> void:
	var shares := _shares()
	page.show_state(progress,shares)
	if stop==Stop.DETAIL: detail.show_state(progress,focus.current,shares)

## The page keeps the deep's scroll under the detail page, so going back moves nothing.
func _stop_scroll(at: int) -> float:
	return 0.0 if at==Stop.TREE else DEEP_SCROLL

## Nothing processes, takes input or draws while closed.
func _rest() -> void:
	visible = false
	set_process(false)
	set_process_unhandled_input(false)
