class_name UltCinema
extends CanvasLayer
## Cinema bars for an ult's moment (ults, Documentation/plan/ults.md; user
## 2026-10-18: two black bands slide in at the top and the bottom and the HUD
## fades out meanwhile). Framing, not a filter: the bands cover the screen's
## edges and change no pixel of the picture between them (CLAUDE.md, no screen
## filter). This device's picture only: only the caster sees them.
##
## By owner (a cast's id): `open` slides them in, `close` out; another owner's
## close leaves them be. They follow real time (an ult's slow motion does not
## slow them) and close by themselves after MAX_OPEN_S whatever happens. The
## HUD fades with them through its veil (DuskrootHud.veil, the tool's HUDs'
## alpha) and is whole again when they are out.

const NODE_NAME := "UltCinema"
## Above the HUD's layers (110), below the menus' (120).
const LAYER := 115
## Each band's height (share of the screen), how long they slide in and out
## (real s), how long they stay at most (real s).
const BAR_SHARE := 0.1
const IN_S := 0.25
const OUT_S := 0.4
const MAX_OPEN_S := 8.0
const BAR_COLOUR := Color.BLACK

var _top := ColorRect.new()
var _bottom := ColorRect.new()
var _owner := -1
## How far the bands are in (0 out .. 1 in) and where they head.
var _share := 0.0
var _goal := 0.0
var _until_ms := 0
var _app: WeakRef
var _last_ms := 0

## The cinema of `node`'s tree (made under its root on first use).
static func of(node: Node) -> UltCinema:
	if node==null or not node.is_inside_tree(): return null
	var root := node.get_tree().root
	var found := root.get_node_or_null(NODE_NAME) as UltCinema
	if found==null:
		found = UltCinema.new()
		found.name = NODE_NAME
		root.add_child(found)
	return found

func _init() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	for band: ColorRect in [_top,_bottom]:
		band.color = BAR_COLOUR
		band.mouse_filter = Control.MOUSE_FILTER_IGNORE
		band.visible = false
		add_child(band)

## The bands slide in for `owner`; `app` is whose HUD fades meanwhile.
func open(owner: int, app: Node) -> void:
	_owner = owner
	_goal = 1.0
	_app = weakref(app) if app!=null else null
	_until_ms = Time.get_ticks_msec()+int(MAX_OPEN_S*1000.0)
	_last_ms = Time.get_ticks_msec()

## `owner`'s moment is over: the bands slide out (another owner's stay).
func close(owner: int) -> void:
	if owner==_owner: _goal = 0.0

## Whether the bands show.
func showing() -> bool:
	return _share>0.0

## The share of the picture's height the bands of `node`'s tree cover (where
## they are or are heading, whichever covers more), 0 without them.
static func covered(node: Node) -> float:
	if node==null or not node.is_inside_tree(): return 0.0
	var cinema := node.get_tree().root.get_node_or_null(NODE_NAME) as UltCinema
	return 2.0*BAR_SHARE*maxf(cinema._share,cinema._goal) if cinema!=null else 0.0

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	var step := float(now-_last_ms)/1000.0
	_last_ms = now
	if _goal>0.0 and now>=_until_ms: _goal = 0.0
	if is_equal_approx(_share,_goal) and _share<=0.0: return
	var rate := 1.0/IN_S if _goal>_share else 1.0/OUT_S
	_share = move_toward(_share,_goal,rate*step)
	_draw_bands()
	_veil_hud(1.0-_share)
	if _share<=0.0: _owner = -1

func _draw_bands() -> void:
	var size := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2.ZERO
	var height := roundf(size.y*BAR_SHARE*smoothstep(0.0,1.0,_share))
	_top.visible = height>0.0
	_bottom.visible = height>0.0
	_top.position = Vector2.ZERO
	_top.size = Vector2(size.x,height)
	_bottom.position = Vector2(0.0,size.y-height)
	_bottom.size = Vector2(size.x,height)

## The HUD at `alpha` (1 whole): the vitals' veil, the tool's HUDs.
func _veil_hud(alpha: float) -> void:
	var app: Object = _app.get_ref() if _app!=null else null
	if app==null or not is_instance_valid(app): return
	var hud: Variant = app.get("hud")
	if hud is Object and is_instance_valid(hud) and "veil" in hud: hud.set("veil",alpha)
	for key: String in ["tool_hud","wheel_hud"]:
		var item: Variant = app.get(key)
		if item is CanvasItem and is_instance_valid(item): (item as CanvasItem).modulate.a = alpha

func _exit_tree() -> void:
	_veil_hud(1.0)
