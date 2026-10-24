class_name MedallionOrbit
extends Control
## The rift ring round the world planet in the world list and on the loading
## screen (user 2026-10-24: a thin teal energy ring on the planet's pixel
## grid, no bronze frame): the planet's halo, a dim track, the lit arc of
## the load progress with phase notches, and one glint that circles the ring
## or rides at the head of the arc. Everything is drawn by one shader
## (dr_ui_load_ring) on a quad of GRID logical pixels (pixel_scale screen
## units each); this control only feeds it a few numbers per frame.
##
## The planet is not drawn here: a PlanetPreview is held in the middle
## (hold/release), above the ring layer.
##
## Motion is smooth (user 2026-10-24): time runs on every frame and the shown
## progress eases toward the set one, never past it. Tests step time through
## advance() and read state() without a scene tree.
## Presentation only: it reads nothing from and writes nothing to the world.

## Emitted once when the birth animation has completed (the ring has drawn
## itself round and the glint appears with a flash).
signal birth_finished

enum Mode {CIRCLING,PROGRESS,BIRTH}

## The world's beat (s); the codex book, the title scene and the menu
## ornament step their animations with beats_in().
const BEAT_SECONDS := PlayerStride.BEAT_S
## Slack when counting whole beats (accumulated float seconds).
const TIME_EPSILON := 0.0001

## Logical pixel grid: square, GRID pixels across.
const GRID := 160
const CENTRE := GRID/2.0
const DEFAULT_PIXEL_SCALE := 2
const PLANET_PIXELS := PlanetPreview.PIXELS
## First planet pixel on both axes (the planet is centred; >>1 halves an int).
const PLANET_ORIGIN: int = (GRID-PLANET_PIXELS)>>1
const RING_GAP := 8.0
const RING_RADIUS := PLANET_PIXELS/2.0+RING_GAP
## Angle of the top of the ring (y runs down); sweeps count clockwise from it.
const TOP_ANGLE := -PI/2.0

const RIFT := Color("7ff7e6")
const VEIN_COLOUR := Color("6ff2e0")
const TICK_COLOUR := Color("46c8ba")
const ARC_COLOUR := Color("47bfb3")
const GLINT_COLOUR := Color("e9fffb")
## The planet's air: a pale sky blue, apart from the ring's teal.
const HALO_COLOUR := Color("8fd4ff")
const TRACK_ALPHA := 0.32

const SHADER := preload("res://art/shaders/ui/dr_ui_load_ring.gdshader")
## Light from the upper left when the held planet tells none.
const DEFAULT_LIGHT := Vector2(-0.7071,-0.7071)
## The planet's light origin is a point in its square (0..1); its centre:
const PLANET_MIDDLE := Vector2(0.5,0.5)
## Phase borders the shader can show.
const MAX_BORDERS := 4

const BREATH_RATE := 1.55
const CIRCLE_SPEED := 0.22
## Angle of the circling glint at time zero (clockwise from the top).
const CIRCLE_PHASE := 0.37
const BIRTH_SECONDS := 1.3
## The shown progress closes this share of its gap per second (exponential),
## and snaps to the set value within PROGRESS_SNAP.
const PROGRESS_EASE := 5.0
const PROGRESS_SNAP := 0.0005
## A pulse fades by e^(-PULSE_FADE) per second (about 0.9 a beat).
const PULSE_FADE := 1.05

## Whole-number multiple of the logical pixel (screen units per grid pixel).
var pixel_scale: int = DEFAULT_PIXEL_SCALE: set = set_pixel_scale
## False draws the rest state (time zero, no flashes, no birth, the progress
## shown at once) and never changes by itself (reduced motion).
var breathing: bool = true: set = set_breathing
## Glint speed while circling (rad/s); the loading screen uses 0.9.
var speed: float = CIRCLE_SPEED
## Scales the animation time (tests, slow motion).
var time_scale: float = 1.0

var _ring: ColorRect
var _material: ShaderMaterial
var _held: PlanetPreview
var _time := 0.0
var _pulse := 0.0
var _progress := 0.0
var _shown := 0.0
var _progress_active := false
var _borders := PackedFloat32Array()
var _birth_active := false
var _birth_held := false
var _birth_elapsed := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("grid",float(GRID))
	_material.set_shader_parameter("planet_radius",PLANET_PIXELS/2.0)
	_material.set_shader_parameter("ring_radius",RING_RADIUS)
	_material.set_shader_parameter("track_colour",Color(TICK_COLOUR,TRACK_ALPHA))
	_material.set_shader_parameter("arc_colour",ARC_COLOUR)
	_material.set_shader_parameter("head_colour",RIFT)
	_material.set_shader_parameter("glint_colour",GLINT_COLOUR)
	_material.set_shader_parameter("notch_colour",VEIN_COLOUR)
	_material.set_shader_parameter("halo_colour",HALO_COLOUR)
	_ring = ColorRect.new()
	_ring.name = "RingLayer"
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.color = Color.WHITE
	_ring.material = _material
	add_child(_ring)
	_apply_scale()

func _ready() -> void:
	# The engine switches _process on for every script that has one.
	set_process(breathing)

func _process(delta: float) -> void:
	advance(delta)

# --- shared helpers -----------------------------------------------------------

## Whole beats contained in a clock of accumulated seconds.
static func beats_in(clock: float) -> int:
	return maxi(0,floori((clock+TIME_EPSILON)/BEAT_SECONDS))

# --- planet slot ------------------------------------------------------------

## The centred square of planet pixels in local coordinates.
func planet_rect() -> Rect2:
	return Rect2(Vector2.ONE*(PLANET_ORIGIN*pixel_scale),Vector2.ONE*(PLANET_PIXELS*pixel_scale))

## Takes the preview as a child in the planet slot, above the ring layer.
## A preview held before is let go (not freed): keep your own reference.
func hold(preview: PlanetPreview) -> void:
	if preview==null: return
	if preview!=_held: release()
	var parent := preview.get_parent()
	if parent!=null and parent!=self: parent.remove_child(preview)
	if preview.get_parent()==null: add_child(preview)
	move_child(preview,get_child_count()-1)
	_held = preview
	_layout_held()
	_apply()

## Gives the held preview back, removed from the tree and not freed.
func release() -> PlanetPreview:
	if not is_instance_valid(_held):
		_held = null
		return null
	var preview := _held
	_held = null
	if preview.get_parent()==self: remove_child(preview)
	return preview

func _layout_held() -> void:
	if not is_instance_valid(_held): return
	var rect := planet_rect()
	_held.position = rect.position
	_held.size = rect.size

# --- modes ------------------------------------------------------------------

## A flash of track, halo and notches that fades by PULSE_FADE. Ignored while
## not breathing (no flashes at rest).
func pulse() -> void:
	if breathing:
		_pulse = 1.0
		_apply()

## Circling is the default; the glint runs round the ring.
func clear_progress() -> void:
	_progress_active = false
	_progress = 0.0
	_shown = 0.0
	_apply()

## The lit arc from the top clockwise, the glint at its head. 0..1. The shown
## arc eases toward it (at once while not breathing); a smaller value than
## the shown one is a new load and is shown at once.
func set_progress(value: float) -> void:
	if is_nan(value): return
	_progress = clampf(value,0.0,1.0)
	_progress_active = true
	if not breathing or _progress<_shown: _shown = _progress
	_apply()

## Notches at the borders between phases of these weights (the loading
## screen passes LoadJob.WEIGHTS in phase order). Weights are scaled to sum
## 1; no notch after the last phase; at most MAX_BORDERS.
func set_phases(weights: PackedFloat32Array) -> void:
	_borders = PackedFloat32Array()
	var total := 0.0
	for weight: float in weights: total += maxf(0.0,weight)
	if total<=0.0:
		_apply()
		return
	var reached := 0.0
	for index: int in range(weights.size()-1):
		reached += maxf(0.0,weights[index])/total
		if _borders.size()<MAX_BORDERS: _borders.append(reached)
	_apply()

## The ring draws itself clockwise from the top and the halo fades in; the
## glint appears when it is complete, then pulse() and birth_finished.
## Without breathing there is no animation: it completes at once.
func begin_birth() -> void:
	_birth_held = false
	_pulse = 0.0
	_birth_elapsed = 0.0
	_birth_active = true
	if breathing: _apply()
	else: _finish_birth()

## Shows nothing of the ring yet: it is born with begin_birth() (the loading
## screen waits like this for the planet that flies in from the codex).
func wait_for_birth() -> void:
	_pulse = 0.0
	_birth_elapsed = 0.0
	_birth_active = true
	_birth_held = true
	_apply()

func current_mode() -> Mode:
	if _birth_active: return Mode.BIRTH
	return Mode.PROGRESS if _progress_active else Mode.CIRCLING

## Everything a test needs; head_cell is the grid cell of the glint (also
## while it is not shown yet), shown the eased progress the arc draws.
func state() -> Dictionary:
	return {"mode":current_mode(),"birth":_birth_value(),"progress":_progress,"shown":_shown,
		"pulse":_pulse,"head_cell":head_cell(),"glint_visible":_birth_value()>=1.0,"time":_draw_time(),
		"borders":_borders}

## The grid cell the glint stands on (the shader's own rounding).
func head_cell() -> Vector2i:
	var angle := head_angle()
	var at := Vector2(sin(angle),-cos(angle))*RING_RADIUS+Vector2(CENTRE,CENTRE)
	return Vector2i(at.floor())

## The glint's angle clockwise from the top: the head of the shown arc, or
## the circling clock.
func head_angle() -> float:
	if _progress_active: return _shown*TAU
	return fposmod(_draw_time()*speed+CIRCLE_PHASE,TAU)

## The ring's shader material (tests read its uniforms).
func ring_material() -> ShaderMaterial:
	return _material

## 0..1 while the birth runs, 1 otherwise.
func _birth_value() -> float:
	if not _birth_active: return 1.0
	return clampf(_birth_elapsed/BIRTH_SECONDS,0.0,1.0)

## The animation clock; the rest state stands at time zero.
func _draw_time() -> float:
	return _time if breathing else 0.0

# --- time -------------------------------------------------------------------

## Moves time on by `seconds` (scaled by time_scale): the clock, the fading
## pulse, the birth and the eased progress. Does nothing while not breathing.
func advance(seconds: float) -> void:
	if not breathing or seconds<=0.0: return
	var step := seconds*time_scale
	_time += step
	_pulse *= exp(-PULSE_FADE*step)
	if _shown<_progress:
		_shown = lerpf(_shown,_progress,1.0-exp(-PROGRESS_EASE*step))
		if _progress-_shown<PROGRESS_SNAP: _shown = _progress
	if _birth_active and not _birth_held:
		_birth_elapsed += step
		if _birth_elapsed>=BIRTH_SECONDS-TIME_EPSILON:
			_finish_birth()
			return
	_apply()

func _finish_birth() -> void:
	_birth_active = false
	_birth_elapsed = BIRTH_SECONDS
	pulse()
	_apply()
	birth_finished.emit()

func set_breathing(value: bool) -> void:
	breathing = value
	set_process(value)
	if not value:
		_pulse = 0.0
		_shown = _progress
		if _birth_active and not _birth_held: _finish_birth()
	_apply()

func set_pixel_scale(value: int) -> void:
	pixel_scale = maxi(1,value)
	_apply_scale()

func _apply_scale() -> void:
	var extent := Vector2.ONE*(GRID*pixel_scale)
	custom_minimum_size = extent
	_ring.position = Vector2.ZERO
	_ring.size = extent
	_layout_held()

# --- shader feed --------------------------------------------------------------

## Hands the changing values to the ring's shader (a handful of uniforms; the
## quad itself never changes).
func _apply() -> void:
	var borders := Vector4(-1.0,-1.0,-1.0,-1.0)
	for index: int in _borders.size(): borders[index] = _borders[index]
	_material.set_shader_parameter("progress",_shown if _progress_active else 0.0)
	_material.set_shader_parameter("head",head_angle())
	_material.set_shader_parameter("birth",_birth_value())
	_material.set_shader_parameter("breath",0.5+0.5*sin(_draw_time()*BREATH_RATE))
	_material.set_shader_parameter("pulse",_pulse)
	_material.set_shader_parameter("borders",borders)
	_material.set_shader_parameter("light_dir",_light_dir())

## From the planet's centre toward its light (the held preview's light
## origin), or DEFAULT_LIGHT.
func _light_dir() -> Vector2:
	if not is_instance_valid(_held): return DEFAULT_LIGHT
	var light: Variant = _held.parameters.get("light")
	if not light is Vector2: return DEFAULT_LIGHT
	var direction: Vector2 = (light as Vector2)-PLANET_MIDDLE
	return direction.normalized() if direction.length()>TIME_EPSILON else DEFAULT_LIGHT
