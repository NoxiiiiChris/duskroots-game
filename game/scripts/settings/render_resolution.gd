class_name RenderResolution
extends RefCounted
## Graphics -> the size of the 3D picture (graphics/render_resolution,
## 2026-10-13). The 3D world is drawn at a whole fraction of the window's
## surface and scaled up by copying texels (the engine's whole-number upscale,
## tools/perf/godot-4.6-gles3-whole-number-upscale.patch), so the pixel art
## stays crisp; the HUD and every other 2D layer keep the surface's size.
##
## The step High is the screen's own pixels. On macOS the engine draws every
## window at the largest scale of all screens, so on a 1x monitor beside a
## 2x display the surface holds four times the panel's pixels (3456x2160
## for a 1080p panel): there High draws half the surface, which is every
## pixel the panel shows. Drawn in full, that 3D picture was the GPU's
## largest load by far (13.4 W against 4 to 5 W in the user's full screen).
##
## This device's picture only, never world state.

const SETTING := "graphics/render_resolution"
const HIGH := "high"
const MEDIUM := "medium"
const LOW := "low"
const STEPS: Array[String] = [HIGH,MEDIUM,LOW]
## A step draws the 3D picture at the screen's own pixels divided by this.
const DIVISOR := {HIGH:1,MEDIUM:2,LOW:3}

static var step := HIGH

## The whole number a window's surface is divided by for the 3D picture:
## the step's divisor times how many surface pixels lie on one of the
## screen's (`surface_scale`: the scale the engine draws at, the largest of
## all screens; `screen_scale`: the scale of the screen the window is on).
static func divisor(step_id: String, surface_scale: float, screen_scale: float) -> int:
	var surplus := maxi(1,floori(surface_scale/maxf(screen_scale,1.0)))
	return surplus*int(DIVISOR.get(step_id,DIVISOR[HIGH]))

## Gives `window` the 3D picture's size of the step as it stands, for the
## screen the window is on now.
static func apply(window: Window) -> void:
	if window==null: return
	window.scaling_3d_scale = 1.0/float(divisor(step,DisplayServer.screen_get_max_scale(),DisplayServer.screen_get_scale(window.current_screen)))
