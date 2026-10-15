class_name DisplaySettingsAdapter
extends RefCounted
## Graphics -> the real window: display mode, windowed size, monitor, VSync
## and render FPS cap. The FPS cap never touches physics ticks. Without a
## real display (headless runs) window changes are skipped, not faked. The
## frame rate display is this device's own choice too (`show_fps`, told to
## `fps_shown`, the HUD's label).
##
## The cap's default is the refresh rate of the window's screen (user
## 2026-10-13): VSync does not hold the frames to the refresh in a window
## (85.8 frames a second on a 60 Hz screen with it on), and frames nobody
## sees were the machine's heat. A run without a display stays uncapped.

## The ids of the window; the picture's quality has its own adapter.
const IDS: Array[String] = ["graphics/window_mode","graphics/window_size","graphics/monitor","graphics/vsync","graphics/fps_cap",SHOW_FPS]

const SHOW_FPS := "graphics/show_fps"
## The cap's step "the screen's refresh rate", and the cap it is on a screen
## that names no rate.
const FPS_CAP_SCREEN := -1
const FPS_CAP_FALLBACK := 60
const FPS_UNCAPPED := 0

var window: Window
var show_fps: bool = false
## graphics/fps_cap as applied (FPS_CAP_SCREEN follows the window's screen).
var fps_cap: int = FPS_UNCAPPED
## Called with `show_fps` whenever the settings are applied.
var fps_shown: Callable

func _init(target: Window = null) -> void:
	window = target

func label() -> String:
	return DuskrootLocale.t("SET_TAB_GRAPHICS")

func ids() -> PackedStringArray:
	return PackedStringArray(IDS)

static func has_display() -> bool:
	return DisplayServer.get_name()!="headless"

static func screen_count() -> int:
	return maxi(1,DisplayServer.get_screen_count()) if has_display() else 1

func apply(values: Dictionary) -> Error:
	var clean := {}
	for id: String in ids():
		var checked: Variant = SettingsSchema.validate(id,values.get(id))
		if checked==null: return ERR_INVALID_DATA
		clean[id] = checked
	fps_cap = int(clean["graphics/fps_cap"])
	Engine.max_fps = frame_cap()
	show_fps = bool(clean[SHOW_FPS])
	if fps_shown.is_valid(): fps_shown.call(show_fps)
	if not has_display() or window==null: return OK
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if clean["graphics/vsync"] else DisplayServer.VSYNC_DISABLED)
	var screen := clampi(int(clean["graphics/monitor"]),0,screen_count()-1)
	var mode: String = clean["graphics/window_mode"]
	if mode=="windowed":
		if window.mode!=Window.MODE_WINDOWED: window.mode = Window.MODE_WINDOWED
		window.current_screen = screen
		var parts: PackedStringArray = str(clean["graphics/window_size"]).split("x")
		var usable := DisplayServer.screen_get_usable_rect(screen)
		var size := Vector2i(int(parts[0]),int(parts[1])).min(usable.size)
		window.size = size
		window.position = usable.position+(usable.size-size)/2
	else:
		if window.mode!=Window.MODE_WINDOWED: window.mode = Window.MODE_WINDOWED
		window.current_screen = screen
		window.mode = Window.MODE_EXCLUSIVE_FULLSCREEN if mode=="exclusive_fullscreen" else Window.MODE_FULLSCREEN
	# The window may stand on another screen now, and may move again.
	_follow_screen()
	if not window.size_changed.is_connected(_follow_screen): window.size_changed.connect(_follow_screen)
	return OK

## The cap the engine is given: a number as it is, FPS_CAP_SCREEN the refresh
## rate of the window's screen (FPS_CAP_FALLBACK where it names none), and no
## cap for that step without a display.
func frame_cap() -> int:
	if fps_cap!=FPS_CAP_SCREEN: return fps_cap
	if not has_display() or window==null: return FPS_UNCAPPED
	var rate := DisplayServer.screen_get_refresh_rate(window.current_screen)
	return roundi(rate) if rate>0.0 else FPS_CAP_FALLBACK

func _follow_screen() -> void:
	Engine.max_fps = frame_cap()
