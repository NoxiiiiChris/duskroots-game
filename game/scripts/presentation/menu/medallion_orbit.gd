class_name MedallionOrbit
extends Control
## Medallion orbit of the Dämmerkodex cover (menu codex upgrade, user-approved
## mockup): a bronze ring around the world planet with four runes, a teal tick
## ring, six breathing rift veins and a travelling rift crystal. Everything is
## drawn in code as filled rects of one logical pixel (pixel_scale screen
## units): no textures, no anti-aliasing.
##
## The planet is not drawn here: a PlanetPreview is held in the middle
## (hold/release). Draw order, bottom to top: veins, ticks, runes and ring
## (this control's own _draw), the held planet (a child), the crystal (an
## overlay child drawn through its draw signal, always the last child).
##
## The animation runs on the world's 100 ms beat: _process feeds advance(),
## time moves one beat at a time and the control redraws once per beat.
## Tests step time through advance() and read state() without a scene tree.
## Presentation only: it reads nothing from and writes nothing to the world.

## Emitted once when the birth animation has completed (the crystal and the
## runes have appeared and the veins flash).
signal birth_finished

enum Mode {CIRCLING,PROGRESS,BIRTH}

## The world's beat (s): one redraw and one animation step per beat.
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
const TICK_GAP := 5.0
const RING_RADIUS := PLANET_PIXELS/2.0+RING_GAP
const TICK_RADIUS := RING_RADIUS+TICK_GAP
## Ring bands around RING_RADIUS: dark rims out to RING_REACH, the lit body
## BODY_HALF_WIDTH either side.
const RING_REACH := 2.0
const BODY_HALF_WIDTH := 1.0
const TICK_HALF_WIDTH := 0.5
## The ring is lit from the upper left: cos(angle+LIGHT_PHASE) against the
## thresholds picks light, mid or shade.
const LIGHT_PHASE := 2.35
const LIGHT_THRESHOLD := 0.45
const QUARTER := PI/2.0
const QUARTERS := 4
const TICK_GAP_HALF_ANGLE := 0.11
## Angle of the top of the ring (y runs down); sweeps count clockwise from it.
const TOP_ANGLE := -PI/2.0

const BRONZE_LIGHT := Color("e3a861")
const BRONZE_MID := MenuStyle.BRONZE
const BRONZE_DARK := Color("875127")
const BRONZE_RIM := Color("3a2414")
const RIFT := Color("7ff7e6")
const VEIN_COLOUR := Color("6ff2e0")
const TICK_COLOUR := Color("46c8ba")
const CRYSTAL_LIGHT := Color("e9fffb")
const CRYSTAL_LEFT := Color("5fe3d2")
const CRYSTAL_RIGHT := Color("2a9d90")
## Crystal columns left of this one take the lit colour.
const CRYSTAL_LEFT_COLUMNS := 2

## Four rune glyphs (3 x 5) at the quarters of the tick ring.
const RUNES: Array = [
	["X.X",".X.",".X.",".X.",".X."],
	[".X.","XXX",".X.","X.X",".X."],
	["X..","XX.","X.X","XX.","X.."],
	["X.X","X.X","XXX","..X","..X"],
]
const RUNE_OFFSET := Vector2i(-1,-2)
const CRYSTAL_SHAPE: Array[String] = ["..X..",".XXX.","XXLXX","XXXXX",".XXX.","..X.."]
const CRYSTAL_OFFSET := Vector2i(-2,-3)

## Six main veins grow from the tick ring; a fixed seed keeps the layout the
## same for every world and every start.
const VEIN_SEED := 7
const VEIN_COUNT := 6
const VEIN_START_ANGLE := 0.45
const VEIN_ANGLE_JITTER := 0.4
const VEIN_ORIGIN_GAP := 1.0
const VEIN_STEPS_MIN := 12
const VEIN_STEPS_MAX := 19
const VEIN_WOBBLE := 0.55
## A main vein may branch after this step.
const BRANCH_AFTER_STEP := 3
const BRANCH_CHANCE := 0.16
const BRANCH_SIDE_CHANCE := 0.5
const BRANCH_TURN := 0.8
const BRANCH_STEPS_MIN := 4
const BRANCH_STEPS_MAX := 7
## A vein stops this far inside the edge of the grid.
const VEIN_EDGE_MARGIN := 3.0
const MAIN_WEIGHT := 1.0
const BRANCH_WEIGHT := 0.7
## Edge length of the 2 x 2 dot at the end of a main vein.
const END_DOT := 2

const BREATH_RATE := 1.55
const BREATH_BASE := 0.5
const BREATH_AMPLITUDE := 0.3
const PULSE_GAIN := 0.5
const PULSE_DECAY := 0.9
const VEIN_ALPHA_GAIN := 0.75
const TICK_ALPHA_BASE := 0.55
const TICK_ALPHA_AMPLITUDE := 0.25
const CIRCLE_SPEED := 0.22
## Angle of the circling crystal at time zero.
const CIRCLE_PHASE := -1.2
const BIRTH_SECONDS := 1.3
## Angular step along the progress arc (rad): fine enough to touch every cell.
const PROGRESS_ARC_STEP := 0.012

## Whole-number multiple of the logical pixel (screen units per grid pixel).
var pixel_scale: int = DEFAULT_PIXEL_SCALE: set = set_pixel_scale
## False draws the rest state (time zero, no flashes, no birth) and never
## redraws by itself (reduced motion).
var breathing: bool = true: set = set_breathing
## Crystal speed while circling (rad/s); the loading screen uses 0.9.
var speed: float = CIRCLE_SPEED
## Scales the animation time per beat (tests, slow motion).
var time_scale: float = 1.0

var _ring_cells: Array[Vector2i] = []
var _ring_colours := PackedColorArray()
var _ring_sweeps := PackedFloat64Array()
var _tick_cells: Array[Vector2i] = []
var _tick_sweeps := PackedFloat64Array()
var _vein_cells: Array[Vector2i] = []
var _vein_weights := PackedFloat64Array()
var _vein_ends: Array[Vector2i] = []
var _overlay: Control
var _held: PlanetPreview
var _time := 0.0
var _beat_clock := 0.0
var _pulse := 0.0
var _progress := 0.0
var _progress_active := false
var _birth_active := false
var _birth_held := false
var _birth_elapsed := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_overlay = Control.new()
	_overlay.name = "CrystalLayer"
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	_build_ring()
	_build_veins()
	_apply_scale()

func _ready() -> void:
	# The engine switches _process on for every script that has one.
	set_process(breathing)

func _process(delta: float) -> void:
	advance(delta)

# --- shared pixel helpers (LoadBar draws with them too) ---------------------

## Whole beats contained in a clock of accumulated seconds.
static func beats_in(clock: float) -> int:
	return maxi(0,floori((clock+TIME_EPSILON)/BEAT_SECONDS))

## One filled rect of grid pixels; the canvas is the item being drawn.
static func fill_cell(canvas: CanvasItem, cell: Vector2i, extent: Vector2i, pixel_size: int, colour: Color) -> void:
	canvas.draw_rect(Rect2(Vector2(cell*pixel_size),Vector2(extent*pixel_size)),colour)

## The rift crystal: 'L' is the bright core, columns left of
## CRYSTAL_LEFT_COLUMNS the lit side, the rest the shaded side.
static func draw_crystal(canvas: CanvasItem, shape: Array[String], top_left: Vector2i, pixel_size: int) -> void:
	for row: int in shape.size():
		var line := shape[row]
		for column: int in line.length():
			var glyph: String = line[column]
			if glyph==".": continue
			var colour := CRYSTAL_RIGHT
			if glyph=="L": colour = CRYSTAL_LIGHT
			elif column<CRYSTAL_LEFT_COLUMNS: colour = CRYSTAL_LEFT
			fill_cell(canvas,top_left+Vector2i(column,row),Vector2i.ONE,pixel_size,colour)

# --- planet slot ------------------------------------------------------------

## The centred square of planet pixels in local coordinates.
func planet_rect() -> Rect2:
	return Rect2(Vector2.ONE*(PLANET_ORIGIN*pixel_scale),Vector2.ONE*(PLANET_PIXELS*pixel_scale))

## Takes the preview as a child in the planet slot, behind the crystal layer.
## A preview held before is let go (not freed): keep your own reference.
func hold(preview: PlanetPreview) -> void:
	if preview==null: return
	if preview!=_held: release()
	var parent := preview.get_parent()
	if parent!=null and parent!=self: parent.remove_child(preview)
	if preview.get_parent()==null: add_child(preview)
	move_child(preview,0)
	_held = preview
	_layout_held()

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

## A bright flash of the veins that fades by PULSE_DECAY per beat. Ignored
## while not breathing (no flashes at rest).
func pulse() -> void:
	if breathing: _pulse = 1.0

## Circling is the default; the crystal runs round the ring.
func clear_progress() -> void:
	_progress_active = false
	_progress = 0.0
	if not breathing: _redraw()

## A bright arc from the top clockwise, the crystal at its head. 0..1.
func set_progress(value: float) -> void:
	if is_nan(value): return
	_progress = clampf(value,0.0,1.0)
	_progress_active = true
	if not breathing: _redraw()

## The ring and ticks draw themselves clockwise from the top, the veins fade
## in; runes and crystal appear when complete, then pulse() and birth_finished.
## Without breathing there is no animation: it completes at once.
func begin_birth() -> void:
	_birth_held = false
	_pulse = 0.0
	_birth_elapsed = 0.0
	_birth_active = true
	if breathing: _redraw()
	else: _finish_birth()

## Shows nothing of the ring yet: it is born with begin_birth() (the loading
## screen waits like this for the planet that flies in from the codex).
func wait_for_birth() -> void:
	_pulse = 0.0
	_birth_elapsed = 0.0
	_birth_active = true
	_birth_held = true
	_redraw()

func current_mode() -> Mode:
	if _birth_active: return Mode.BIRTH
	return Mode.PROGRESS if _progress_active else Mode.CIRCLING

## Everything a test needs; crystal_cell is the grid position of the crystal
## centre (also while the crystal is not shown yet).
func state() -> Dictionary:
	return {"mode":current_mode(),"birth":_birth_value(),"progress":_progress,"pulse":_pulse,
		"crystal_cell":crystal_cell(),"crystal_visible":_crystal_visible(),"time":_draw_time()}

func crystal_cell() -> Vector2i:
	var angle := _crystal_angle()
	return Vector2i(roundi(CENTRE+cos(angle)*RING_RADIUS),roundi(CENTRE+sin(angle)*RING_RADIUS))

func _crystal_angle() -> float:
	if _progress_active: return TOP_ANGLE+_progress*TAU
	return _draw_time()*speed+CIRCLE_PHASE

func _crystal_visible() -> bool:
	return _birth_value()>=1.0

## 0..1 while the birth runs, 1 otherwise.
func _birth_value() -> float:
	if not _birth_active: return 1.0
	return clampf(_birth_elapsed/BIRTH_SECONDS,0.0,1.0)

## The animation clock; the rest state stands at time zero.
func _draw_time() -> float:
	return _time if breathing else 0.0

# --- time -------------------------------------------------------------------

## Steps time by whole beats (a rest remainder is kept). Redraws once when a
## beat passed. Does nothing while not breathing.
func advance(seconds: float) -> void:
	if not breathing or seconds<=0.0: return
	_beat_clock += seconds
	var beats := beats_in(_beat_clock)
	if beats==0: return
	_beat_clock = maxf(0.0,_beat_clock-beats*BEAT_SECONDS)
	for _beat: int in beats: _step_beat()
	_redraw()

func _step_beat() -> void:
	var step := BEAT_SECONDS*time_scale
	_time += step
	_pulse *= PULSE_DECAY
	if not _birth_active or _birth_held: return
	_birth_elapsed += step
	if _birth_elapsed>=BIRTH_SECONDS-TIME_EPSILON: _finish_birth()

func _finish_birth() -> void:
	_birth_active = false
	_birth_elapsed = BIRTH_SECONDS
	pulse()
	_redraw()
	birth_finished.emit()

func set_breathing(value: bool) -> void:
	breathing = value
	set_process(value)
	if not value and _birth_active and not _birth_held: _finish_birth()
	_redraw()

func set_pixel_scale(value: int) -> void:
	pixel_scale = maxi(1,value)
	_apply_scale()

func _apply_scale() -> void:
	var extent := Vector2.ONE*(GRID*pixel_scale)
	custom_minimum_size = extent
	_overlay.position = Vector2.ZERO
	_overlay.size = extent
	_layout_held()
	_redraw()

func _redraw() -> void:
	queue_redraw()
	_overlay.queue_redraw()

# --- static pixel lists (read-only views for tests) --------------------------

func ring_cells() -> Array[Vector2i]:
	return _ring_cells

func ring_colours() -> PackedColorArray:
	return _ring_colours

func tick_cells() -> Array[Vector2i]:
	return _tick_cells

func vein_cells() -> Array[Vector2i]:
	return _vein_cells

func vein_ends() -> Array[Vector2i]:
	return _vein_ends

## Bronze ring and teal ticks, once: each cell carries its sweep (the angle
## clockwise from the top) so that the birth can reveal them by angle.
func _build_ring() -> void:
	var span := ceili(TICK_RADIUS+TICK_HALF_WIDTH)
	var low := int(CENTRE)-span
	var high := int(CENTRE)+span
	for y: int in range(low,high):
		for x: int in range(low,high):
			var offset := Vector2(x+0.5-CENTRE,y+0.5-CENTRE)
			var distance := offset.length()
			var angle := offset.angle()
			var sweep := fposmod(angle-TOP_ANGLE,TAU)
			var away := distance-RING_RADIUS
			var cell := Vector2i(x,y)
			if (away>=-RING_REACH and away<-BODY_HALF_WIDTH) or (away>=BODY_HALF_WIDTH and away<RING_REACH):
				_add_ring(cell,BRONZE_RIM,sweep)
			elif away>=-BODY_HALF_WIDTH and away<BODY_HALF_WIDTH:
				var lit := cos(angle+LIGHT_PHASE)
				var colour := BRONZE_MID
				if lit>LIGHT_THRESHOLD: colour = BRONZE_LIGHT
				elif lit<-LIGHT_THRESHOLD: colour = BRONZE_DARK
				_add_ring(cell,colour,sweep)
			elif absf(distance-TICK_RADIUS)<TICK_HALF_WIDTH and not _in_tick_gap(angle):
				_tick_cells.append(cell)
				_tick_sweeps.append(sweep)

func _add_ring(cell: Vector2i, colour: Color, sweep: float) -> void:
	_ring_cells.append(cell)
	_ring_colours.append(colour)
	_ring_sweeps.append(sweep)

## The tick ring is open at the four quarter angles (where the runes stand).
func _in_tick_gap(angle: float) -> bool:
	for quarter: int in QUARTERS:
		if absf(angle_difference(angle,quarter*QUARTER))<TICK_GAP_HALF_ANGLE: return true
	return false

func _build_veins() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = VEIN_SEED
	var centre := Vector2(CENTRE,CENTRE)
	for index: int in VEIN_COUNT:
		var heading := index*TAU/VEIN_COUNT+VEIN_START_ANGLE+rng.randf()*VEIN_ANGLE_JITTER
		var start := centre+Vector2.from_angle(heading)*(TICK_RADIUS+VEIN_ORIGIN_GAP)
		_grow_vein(rng,start,heading,rng.randi_range(VEIN_STEPS_MIN,VEIN_STEPS_MAX),true)

## One vein: a wobbling walk outward; a main one may branch once it is a few
## steps long; it stops near the edge of the grid and a main one ends in a dot.
func _grow_vein(rng: RandomNumberGenerator, origin: Vector2, heading: float, steps: int, main: bool) -> void:
	var at := origin
	var centre := Vector2(CENTRE,CENTRE)
	for step: int in steps:
		heading += (rng.randf()-0.5)*VEIN_WOBBLE
		at += Vector2.from_angle(heading)
		if at.distance_to(centre)>GRID/2.0-VEIN_EDGE_MARGIN: break
		_vein_cells.append(Vector2i(at))
		_vein_weights.append(MAIN_WEIGHT if main else BRANCH_WEIGHT)
		if main and step>BRANCH_AFTER_STEP and rng.randf()<BRANCH_CHANCE:
			var turn := BRANCH_TURN if rng.randf()<BRANCH_SIDE_CHANCE else -BRANCH_TURN
			_grow_vein(rng,at,heading+turn,rng.randi_range(BRANCH_STEPS_MIN,BRANCH_STEPS_MAX),false)
	if main: _vein_ends.append(Vector2i(at))

# --- drawing ----------------------------------------------------------------

func _draw() -> void:
	var birth := _birth_value()
	var phase := sin(_draw_time()*BREATH_RATE)
	var reveal := birth*TAU
	_draw_veins(minf(1.0,(BREATH_BASE+BREATH_AMPLITUDE*phase+_pulse*PULSE_GAIN)*birth*VEIN_ALPHA_GAIN))
	var tick := Color(TICK_COLOUR,TICK_ALPHA_BASE+TICK_ALPHA_AMPLITUDE*phase)
	for index: int in _tick_cells.size():
		if _tick_sweeps[index]<=reveal: _fill(self,_tick_cells[index],tick)
	if birth>=1.0: _draw_runes()
	for index: int in _ring_cells.size():
		if _ring_sweeps[index]<=reveal: _fill(self,_ring_cells[index],_ring_colours[index])
	if _progress_active: _draw_progress_arc()

func _draw_veins(alpha: float) -> void:
	for index: int in _vein_cells.size():
		_fill(self,_vein_cells[index],Color(VEIN_COLOUR,alpha*_vein_weights[index]))
	var dot := Color(VEIN_COLOUR,alpha)
	for end: Vector2i in _vein_ends:
		fill_cell(self,end-Vector2i.ONE,Vector2i(END_DOT,END_DOT),pixel_scale,dot)

func _draw_runes() -> void:
	for quarter: int in QUARTERS:
		var angle := quarter*QUARTER
		var corner := Vector2i(roundi(CENTRE+cos(angle)*TICK_RADIUS),roundi(CENTRE+sin(angle)*TICK_RADIUS))+RUNE_OFFSET
		var rows: Array = RUNES[quarter]
		for row: int in rows.size():
			var line: String = rows[row]
			for column: int in line.length():
				if line[column]=="X": _fill(self,corner+Vector2i(column,row),BRONZE_LIGHT)

## The bright arc along the ring from the top, clockwise, up to the progress.
func _draw_progress_arc() -> void:
	var end := TOP_ANGLE+_progress*TAU
	var angle := TOP_ANGLE
	var previous := Vector2i(-1,-1)
	while angle<end:
		var cell := Vector2i((Vector2(CENTRE,CENTRE)+Vector2.from_angle(angle)*RING_RADIUS).floor())
		if cell!=previous: _fill(self,cell,RIFT)
		previous = cell
		angle += PROGRESS_ARC_STEP

## The crystal rides above the planet; it appears only when the birth is done.
func _draw_overlay() -> void:
	if not _crystal_visible(): return
	draw_crystal(_overlay,CRYSTAL_SHAPE,crystal_cell()+CRYSTAL_OFFSET,pixel_scale)

func _fill(canvas: CanvasItem, cell: Vector2i, colour: Color) -> void:
	fill_cell(canvas,cell,Vector2i.ONE,pixel_scale,colour)
