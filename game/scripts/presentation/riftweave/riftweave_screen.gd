class_name RiftweaveScreen
extends Control
## The Rissgeflecht as its own game screen (plan progression.md §6.2): the
## live world above with the figure standing on the ground, the tree hanging
## below it, a stop at the deep and a detail page with the tree as a strip.
## Opened by K or the pad's Back held (user 2026-10-15); the world runs on and
## the figure stands still and can be hit, which does not close the screen.
##
## Light by rule (performance.md §8, user 2026-10-15): closed, the screen is
## hidden and processes nothing, takes no input and draws nothing; open, it
## only moves at the world's 100 ms beat. The camera frames the figure through
## RiftweaveFraming, never a second view.

signal opened
signal closed

enum Stop {TREE, DEEP, DETAIL}

const BEAT := RiftweaveFraming.BEAT
## Beats a move between two stops takes (stepped like the framing).
const SCROLL_STEPS := 3
## Canvas units the page moves down for the stop at the deep (the sample's).
const DEEP_SCROLL := 310.0
## Where the feet stand on the page: on the ground above the core (the
## mockups' surface), and at the strip's left on the detail page.
const GROUND_Y := 252.0
const STRIP_FEET := Vector2(168.0,150.0)
const ART := "res://assets/runtime/ui/riftweave/v1/"
## Canvas units per texel of the root layer when roots.json does not say.
const PIXELS_PER_TEXEL := 2.0

var app: Node
var tree: RiftweaveTree
var progress: RiftweaveProgress
var framing := RiftweaveFraming.new()
var stop: int = Stop.TREE
## The page's scroll in canvas units, stepped toward the stop's.
var scroll := 0.0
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
	_open = false
	stop = Stop.TREE
	scroll = 0.0
	_step = SCROLL_STEPS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_core_x = _core_screen_x()
	_rest()

func is_open() -> bool:
	return _open

func toggle() -> void:
	if _open: close()
	else: open()

## Opens on the first screen. Refused (false) while the tree's data or the
## player's state does not hold (fail closed).
func open() -> bool:
	if _open or tree==null or not tree.valid or app==null or app.player==null or not is_instance_valid(app.player): return false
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
	framing.target = feet_target()
	framing.open()
	app.player.stillness.block_input(PlayerStillness.RIFTWEAVE)
	set_process(true)
	set_process_unhandled_input(true)
	queue_redraw()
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

func _process(delta: float) -> void:
	var moved := framing.advance(delta)
	if _open and _step<SCROLL_STEPS:
		_time += delta
		if _time>=BEAT:
			_time -= BEAT
			_step += 1
			scroll = lerpf(_scroll_from,_stop_scroll(stop),float(_step)/float(SCROLL_STEPS))
			moved = true
	if moved:
		framing.target = feet_target()
		queue_redraw()
	if not _open and not framing.active(): _rest()

func _unhandled_input(event: InputEvent) -> void:
	if not _open: return
	if event.is_action_pressed("riftweave") or event.is_action_pressed("menu") or event.is_action_pressed("tool_cancel"):
		close()
	elif event is InputEventJoypadMotion:
		return   # a held stick repeats its press: the stops step on keys and the pad's cross only
	elif event.is_action_pressed("move_down") or event.is_action_pressed("wheel_layer_next"):
		go_to(stop+1)
	elif event.is_action_pressed("move_up") or event.is_action_pressed("wheel_layer_prev"):
		go_to(stop-1)
	else:
		return
	get_viewport().set_input_as_handled()

func _stop_scroll(at: int) -> float:
	return DEEP_SCROLL if at==Stop.DEEP else 0.0

## Nothing processes, takes input or draws while closed.
func _rest() -> void:
	visible = false
	set_process(false)
	set_process_unhandled_input(false)

func _core_screen_x() -> float:
	var roots: Variant = load(ART+"roots.json") if ResourceLoader.exists(ART+"roots.json") else null
	if not roots is JSON or not roots.data is Dictionary: return RiftweaveFraming.LAYOUT.x*0.5
	var core: Variant = roots.data.get("sockets",{}).get(RiftweaveTree.CORE)
	var per_texel := float(roots.data.get("screen_pixels_per_texel",PIXELS_PER_TEXEL))
	return float(core[0])*per_texel if core is Array and core.size()==2 else RiftweaveFraming.LAYOUT.x*0.5
