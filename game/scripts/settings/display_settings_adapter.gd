class_name DisplaySettingsAdapter
extends RefCounted
## Graphics -> the real window: display mode, windowed size, monitor, VSync
## and render FPS cap. The FPS cap never touches physics ticks. Without a
## real display (headless runs) window changes are skipped, not faked. The
## frame rate display is this device's own choice too (`show_fps`, told to
## `fps_shown`, the HUD's label).

## The ids of the window; the picture's quality has its own adapter.
const IDS: Array[String] = ["graphics/window_mode","graphics/window_size","graphics/monitor","graphics/vsync","graphics/fps_cap",SHOW_FPS]

const SHOW_FPS := "graphics/show_fps"

var window: Window
var show_fps: bool = false
## Called with `show_fps` whenever the settings are applied.
var fps_shown: Callable

func _init(target: Window = null) -> void:
	window = target

func label() -> String:
	return "Graphics"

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
	Engine.max_fps = int(clean["graphics/fps_cap"])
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
	return OK
