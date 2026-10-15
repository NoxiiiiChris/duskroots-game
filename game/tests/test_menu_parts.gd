extends SceneTree
## Menu parts (A4.95 menu codex upgrade), headless and without a scene tree:
##   * MedallionOrbit: the static pixel lists (ring, ticks with four gaps,
##     veins) lie in the grid and are the same for every instance; the planet
##     slot is centred, hold/release hand the same node back and never free
##     it; the crystal circles on the ring, follows the progress (a quarter is
##     the right of the ring) and returns to circling; the birth rises to 1
##     within its time and ends once with a pulse; the pulse fades; the rest
##     state (not breathing) stands still and skips the birth.
##   * LoadBar: marks at the cumulative phase borders, passed marks, a fill
##     that never moves backwards, reset and clamping; its Codex art (bars/v1)
##     is there, the liquid's level follows the value and the crystal rides
##     at the head of the fill (user 2026-10-15).

const SCALE := 2
const GRID_CENTRE := Vector2(MedallionOrbit.CENTRE,MedallionOrbit.CENTRE)
## Tolerance of the crystal's distance from the ring radius (pixels).
const RING_TOLERANCE := 1.5
## Beats the loop below may run before a birth must have ended.
const BIRTH_BEAT_LIMIT := 14
## The loading screen's crystal speed (rad/s).
const LOADING_SPEED := 0.9

var checks := 0
var failures := 0
var birth_signals := 0
var pulse_at_birth := -1.0
var watched: MedallionOrbit

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_test_orbit_geometry()
	_test_orbit_planet_slot()
	_test_orbit_crystal()
	_test_orbit_birth()
	_test_orbit_pulse_and_rest()
	_test_load_bar()
	print("MENU PARTS TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _on_birth_finished() -> void:
	birth_signals += 1
	pulse_at_birth = float(watched.state().pulse)

func _distance(cell: Vector2i) -> float:
	return Vector2(cell.x+0.5,cell.y+0.5).distance_to(GRID_CENTRE)

func _all_inside(cells: Array[Vector2i]) -> bool:
	for cell: Vector2i in cells:
		if cell.x<0 or cell.y<0 or cell.x>=MedallionOrbit.GRID or cell.y>=MedallionOrbit.GRID: return false
	return true

func _angle_of(cell: Vector2i) -> float:
	return (Vector2(cell.x+0.5,cell.y+0.5)-GRID_CENTRE).angle()

func _ring_radius_error(orbit: MedallionOrbit) -> float:
	return absf(Vector2(orbit.crystal_cell()).distance_to(GRID_CENTRE)-MedallionOrbit.RING_RADIUS)

# --- orbit: static pixel lists -----------------------------------------------

func _test_orbit_geometry() -> void:
	var orbit := MedallionOrbit.new()
	var ring := orbit.ring_cells()
	var ticks := orbit.tick_cells()
	var veins := orbit.vein_cells()
	var ends := orbit.vein_ends()
	check(not ring.is_empty() and not ticks.is_empty() and not veins.is_empty(),"the ring, tick and vein lists are built")
	check(ring.size()==orbit.ring_colours().size(),"every ring cell has a colour")
	check(_all_inside(ring) and _all_inside(ticks) and _all_inside(veins),"all static cells lie inside the grid")
	check(ends.size()==MedallionOrbit.VEIN_COUNT,"each main vein ends in a dot")
	var ends_inside := true
	for end: Vector2i in ends:
		if end.x<1 or end.y<1 or end.x>=MedallionOrbit.GRID or end.y>=MedallionOrbit.GRID: ends_inside = false
	check(ends_inside,"the 2 x 2 end dots lie inside the grid")

	var ring_inside := true
	for cell: Vector2i in ring:
		var distance := _distance(cell)
		if distance<MedallionOrbit.RING_RADIUS-MedallionOrbit.RING_REACH or distance>=MedallionOrbit.RING_RADIUS+MedallionOrbit.RING_REACH: ring_inside = false
	check(ring_inside,"ring pixels lie between R-2 and R+2")

	# Lit from the upper left: light on that side, shade opposite, mid between.
	var light_angle := -MedallionOrbit.LIGHT_PHASE
	check(_ring_colour_at(orbit,light_angle)==MedallionOrbit.BRONZE_LIGHT,"the ring is lit on its light side")
	check(_ring_colour_at(orbit,light_angle+PI)==MedallionOrbit.BRONZE_DARK,"the ring is shaded opposite the light")
	check(_ring_colour_at(orbit,light_angle+PI/2.0)==MedallionOrbit.BRONZE_MID,"the ring is mid between light and shade")

	var ticks_on_ring := true
	for cell: Vector2i in ticks:
		if absf(_distance(cell)-MedallionOrbit.TICK_RADIUS)>=MedallionOrbit.TICK_HALF_WIDTH: ticks_on_ring = false
	check(ticks_on_ring,"tick pixels lie on the tick radius")
	for quarter: int in MedallionOrbit.QUARTERS:
		var gap_centre := quarter*MedallionOrbit.QUARTER
		var inside_gap := 0
		var beside_gap := 0
		for cell: Vector2i in ticks:
			var apart := absf(angle_difference(_angle_of(cell),gap_centre))
			if apart<MedallionOrbit.TICK_GAP_HALF_ANGLE: inside_gap += 1
			elif apart<MedallionOrbit.TICK_GAP_HALF_ANGLE+0.25: beside_gap += 1
		check(inside_gap==0 and beside_gap>0,"the tick ring has a gap at quarter %d and ticks beside it" % quarter)

	var other := MedallionOrbit.new()
	check(other.vein_cells()==veins and other.vein_ends()==ends,"the vein layout is the same for two instances")
	check(other.ring_cells()==ring and other.tick_cells()==ticks,"the ring and tick cells are the same for two instances")
	other.free()
	orbit.free()

## Colour of the ring cell that holds the point of the ring at an angle.
func _ring_colour_at(orbit: MedallionOrbit, angle: float) -> Color:
	var point := GRID_CENTRE+Vector2.from_angle(angle)*MedallionOrbit.RING_RADIUS
	var index := orbit.ring_cells().find(Vector2i(point.floor()))
	return orbit.ring_colours()[index] if index>=0 else Color.TRANSPARENT

# --- orbit: planet slot ------------------------------------------------------

func _test_orbit_planet_slot() -> void:
	var orbit := MedallionOrbit.new()
	var planet_size := Vector2.ONE*(PlanetPreview.PIXELS*orbit.pixel_scale)
	var grid_size := Vector2.ONE*(MedallionOrbit.GRID*orbit.pixel_scale)
	check(orbit.custom_minimum_size==grid_size,"the control is GRID pixels times the scale")
	var rect := orbit.planet_rect()
	check(rect.size==planet_size,"the planet rect is the planet pixels times the scale")
	check(rect.position*2.0+rect.size==grid_size,"the planet rect is centred")
	orbit.pixel_scale = 3
	rect = orbit.planet_rect()
	check(rect.size==Vector2.ONE*(PlanetPreview.PIXELS*3) and rect.position*2.0+rect.size==Vector2.ONE*(MedallionOrbit.GRID*3),"the planet rect follows the scale")
	check(orbit.custom_minimum_size==Vector2.ONE*(MedallionOrbit.GRID*3),"the minimum size follows the scale")
	orbit.pixel_scale = 0
	check(orbit.pixel_scale==1,"the scale is at least one")
	orbit.pixel_scale = SCALE

	var preview := PlanetPreview.new()
	check(orbit.release()==null,"release without a held preview returns null")
	orbit.hold(preview)
	check(preview.get_parent()==orbit,"hold takes the preview as a child")
	check(preview.position==orbit.planet_rect().position and preview.size==orbit.planet_rect().size,"the held preview fills the planet rect")
	check(orbit.get_child(0)==preview and orbit.get_child(orbit.get_child_count()-1)!=preview,"the planet draws below the crystal layer")
	orbit.pixel_scale = 3
	check(preview.size==orbit.planet_rect().size,"the held preview follows the scale")
	var released := orbit.release()
	check(released==preview,"release returns the same node")
	check(is_instance_valid(preview) and preview.get_parent()==null,"release removes the preview and does not free it")
	check(orbit.release()==null,"a second release returns null")
	orbit.hold(preview)
	orbit.free()
	check(is_instance_valid(preview)==false,"freeing the orbit frees a preview it still holds")
	var kept := PlanetPreview.new()
	var holder := MedallionOrbit.new()
	holder.hold(kept)
	holder.release()
	holder.free()
	check(is_instance_valid(kept),"a released preview survives its former holder")
	kept.free()

# --- orbit: crystal ----------------------------------------------------------

func _test_orbit_crystal() -> void:
	var orbit := MedallionOrbit.new()
	var state := orbit.state()
	check(state.mode==MedallionOrbit.Mode.CIRCLING and state.birth==1.0 and state.crystal_visible,"a new orbit circles with its crystal shown")
	var start := orbit.crystal_cell()
	var on_ring := _ring_radius_error(orbit)<=RING_TOLERANCE
	var moved := false
	var previous := start
	for _beat: int in 100:
		orbit.advance(MedallionOrbit.BEAT_SECONDS)
		var cell := orbit.crystal_cell()
		if cell!=previous: moved = true
		previous = cell
		if _ring_radius_error(orbit)>RING_TOLERANCE: on_ring = false
	check(moved and previous!=start,"circling moves the crystal over advance")
	check(on_ring,"the circling crystal stays on the ring radius")
	check(is_equal_approx(float(orbit.state().time),100.0*MedallionOrbit.BEAT_SECONDS),"a hundred beats advance ten seconds")

	# Time moves in whole beats; the rest is kept.
	var slow := MedallionOrbit.new()
	slow.advance(MedallionOrbit.BEAT_SECONDS*0.5)
	check(float(slow.state().time)==0.0,"half a beat does not step time")
	slow.advance(MedallionOrbit.BEAT_SECONDS*0.5)
	check(is_equal_approx(float(slow.state().time),MedallionOrbit.BEAT_SECONDS),"two half beats make one")
	var fast := MedallionOrbit.new()
	fast.time_scale = 2.0
	fast.advance(MedallionOrbit.BEAT_SECONDS)
	check(is_equal_approx(float(fast.state().time),2.0*MedallionOrbit.BEAT_SECONDS),"time_scale scales the step")
	slow.free()
	fast.free()

	orbit.set_progress(0.25)
	state = orbit.state()
	var right := Vector2i(roundi(MedallionOrbit.CENTRE+MedallionOrbit.RING_RADIUS),roundi(MedallionOrbit.CENTRE))
	check(state.mode==MedallionOrbit.Mode.PROGRESS and is_equal_approx(float(state.progress),0.25),"set_progress enters the progress mode")
	check(orbit.crystal_cell()==right,"a quarter of progress puts the crystal at the right of the ring")
	orbit.set_progress(0.0)
	check(orbit.crystal_cell()==Vector2i(roundi(MedallionOrbit.CENTRE),roundi(MedallionOrbit.CENTRE-MedallionOrbit.RING_RADIUS)),"zero progress puts the crystal at the top")
	orbit.set_progress(0.5)
	check(orbit.crystal_cell()==Vector2i(roundi(MedallionOrbit.CENTRE),roundi(MedallionOrbit.CENTRE+MedallionOrbit.RING_RADIUS)),"half the progress puts the crystal at the bottom")
	orbit.set_progress(7.0)
	check(is_equal_approx(float(orbit.state().progress),1.0),"progress is clamped to 1")
	orbit.set_progress(-3.0)
	check(is_equal_approx(float(orbit.state().progress),0.0),"progress is clamped to 0")
	orbit.set_progress(NAN)
	check(orbit.state().mode==MedallionOrbit.Mode.PROGRESS and is_equal_approx(float(orbit.state().progress),0.0),"a progress that is no number is ignored")
	orbit.set_progress(0.25)
	orbit.advance(MedallionOrbit.BEAT_SECONDS)
	check(orbit.crystal_cell()==right,"the progress crystal does not circle")
	orbit.clear_progress()
	check(orbit.state().mode==MedallionOrbit.Mode.CIRCLING,"clear_progress returns to circling")
	var fresh := MedallionOrbit.new()
	for _beat: int in 101: fresh.advance(MedallionOrbit.BEAT_SECONDS)
	check(orbit.crystal_cell()==fresh.crystal_cell(),"circling goes on from the clock after the progress")
	check(orbit.crystal_cell()!=right,"the crystal leaves the right of the ring when circling again")
	fresh.free()

	var quick := MedallionOrbit.new()
	var steady := MedallionOrbit.new()
	quick.speed = LOADING_SPEED
	quick.advance(1.0)
	steady.advance(1.0)
	var quick_way := absf(angle_difference(_angle_of(start),_angle_of(quick.crystal_cell())))
	var steady_way := absf(angle_difference(_angle_of(start),_angle_of(steady.crystal_cell())))
	check(quick_way>steady_way,"a higher speed carries the crystal further")
	quick.free()
	steady.free()
	orbit.free()

# --- orbit: birth ------------------------------------------------------------

func _test_orbit_birth() -> void:
	var orbit := MedallionOrbit.new()
	watched = orbit
	birth_signals = 0
	pulse_at_birth = -1.0
	orbit.birth_finished.connect(_on_birth_finished)
	orbit.begin_birth()
	var state := orbit.state()
	check(state.mode==MedallionOrbit.Mode.BIRTH and float(state.birth)==0.0,"the birth starts at zero")
	check(not state.crystal_visible,"the crystal is not shown during the birth")
	var previous := 0.0
	var monotonic := true
	var finished_at := -1
	var hidden_until_complete := true
	for beat: int in range(1,BIRTH_BEAT_LIMIT+1):
		orbit.advance(MedallionOrbit.BEAT_SECONDS)
		state = orbit.state()
		var birth := float(state.birth)
		if birth<previous: monotonic = false
		previous = birth
		if bool(state.crystal_visible)!=(birth>=1.0): hidden_until_complete = false
		if birth>=1.0 and finished_at<0: finished_at = beat
	check(monotonic,"the birth rises monotonically")
	check(finished_at==roundi(MedallionOrbit.BIRTH_SECONDS/MedallionOrbit.BEAT_SECONDS),"the birth reaches 1 within its time")
	check(hidden_until_complete,"runes and crystal wait for the complete birth")
	check(birth_signals==1,"birth_finished is emitted exactly once")
	check(is_equal_approx(pulse_at_birth,1.0),"the pulse is 1 when the birth finishes")
	check(orbit.state().mode==MedallionOrbit.Mode.CIRCLING,"the orbit circles after the birth")
	for _beat: int in 20: orbit.advance(MedallionOrbit.BEAT_SECONDS)
	check(birth_signals==1,"no second birth_finished without a new birth")

	# A birth with progress already set shows the progress when done.
	orbit.begin_birth()
	orbit.set_progress(0.5)
	check(orbit.state().mode==MedallionOrbit.Mode.BIRTH,"the birth mode wins over the progress")
	for _beat: int in BIRTH_BEAT_LIMIT: orbit.advance(MedallionOrbit.BEAT_SECONDS)
	check(orbit.state().mode==MedallionOrbit.Mode.PROGRESS and birth_signals==2,"the progress shows after the birth")
	orbit.free()

# --- orbit: pulse and rest state ---------------------------------------------

func _test_orbit_pulse_and_rest() -> void:
	var orbit := MedallionOrbit.new()
	check(float(orbit.state().pulse)==0.0,"a new orbit does not pulse")
	orbit.pulse()
	check(float(orbit.state().pulse)==1.0,"pulse sets the pulse to 1")
	orbit.advance(MedallionOrbit.BEAT_SECONDS)
	check(is_equal_approx(float(orbit.state().pulse),MedallionOrbit.PULSE_DECAY),"the pulse fades by 0.9 per beat")
	for _beat: int in 40: orbit.advance(MedallionOrbit.BEAT_SECONDS)
	check(float(orbit.state().pulse)<0.05,"the pulse has faded after a few seconds")

	# Rest state: time zero, no flashes, no birth animation, no stepping.
	var rest := MedallionOrbit.new()
	var rest_cell := rest.crystal_cell()
	rest.breathing = false
	rest.advance(5.0)
	check(rest.crystal_cell()==rest_cell and float(rest.state().time)==0.0,"the rest state stands at time zero")
	rest.pulse()
	check(float(rest.state().pulse)==0.0,"the rest state does not flash")
	watched = rest
	birth_signals = 0
	rest.birth_finished.connect(_on_birth_finished)
	rest.begin_birth()
	check(birth_signals==1 and float(rest.state().birth)==1.0 and rest.state().mode==MedallionOrbit.Mode.CIRCLING,"without breathing the birth completes at once")
	rest.set_progress(0.25)
	check(rest.state().mode==MedallionOrbit.Mode.PROGRESS,"the rest state still shows the progress")
	rest.clear_progress()
	rest.breathing = true
	rest.advance(MedallionOrbit.BEAT_SECONDS)
	check(float(rest.state().time)>0.0,"breathing again resumes the clock")
	rest.free()

	var mid_birth := MedallionOrbit.new()
	watched = mid_birth
	birth_signals = 0
	mid_birth.birth_finished.connect(_on_birth_finished)
	mid_birth.begin_birth()
	mid_birth.advance(MedallionOrbit.BEAT_SECONDS)
	mid_birth.breathing = false
	check(birth_signals==1 and float(mid_birth.state().birth)==1.0,"stopping the breathing ends a running birth")
	mid_birth.free()
	orbit.free()

# --- load bar ----------------------------------------------------------------

func _test_load_bar() -> void:
	var missing: Array[String] = []
	for name: String in BarParts.PARTS:
		if BarParts.part(name)==null: missing.append(name)
	check(missing.is_empty(),"every bar part is there %s" % [missing])
	var track := BarParts.track(BarParts.LOAD)
	check(track.size==Vector2i(BarParts.part(BarParts.LOAD_FILL).get_size()) and BarParts.track(BarParts.XP)!=Rect2i(),"each fill has its track in its frame")
	var bar := LoadBar.new()
	check(LoadBar.box().size.x==BarParts.part(BarParts.LOAD_FRAME).get_width() and bar.custom_minimum_size==Vector2(LoadBar.box().size)*bar.pixel_scale,"the bar is its art's box times the scale")
	check(bar.passed_marks()==0 and bar.mark_borders().is_empty(),"a bar without phases has no marks")
	bar.configure(PackedFloat32Array([0.55,0.1,0.2,0.15]))
	var borders := bar.mark_borders()
	check(borders.size()==3,"marks stand between the phases, not after the last")
	check(absf(borders[0]-0.55)<0.0001 and absf(borders[1]-0.65)<0.0001 and absf(borders[2]-0.85)<0.0001,"the marks stand at the cumulative borders")
	var columns := bar.mark_columns()
	check(columns.size()==3 and columns[0]==track.position.x+roundi(track.size.x*0.55) and columns[2]==track.position.x+roundi(track.size.x*0.85),"the marks stand at the border columns of the track")

	var loads: Array[float] = [0.0,0.5,0.54,0.55,0.64,0.65,0.84,0.85,1.0]
	var passed: Array[int] = [0,0,0,1,1,2,2,3,3]
	for index: int in loads.size():
		bar.set_value(loads[index])
		check(bar.passed_marks()==passed[index],"%.2f of the load has passed %d marks" % [loads[index],passed[index]])

	bar.reset()
	check(bar.value==0.0 and bar.passed_marks()==0,"reset empties the bar")
	bar.set_value(0.5)
	bar.set_value(0.3)
	check(bar.value==0.5,"a smaller value is ignored")
	bar.value = 0.2
	check(bar.value==0.5,"the property setter keeps the bar from moving back")
	bar.set_value(0.7)
	check(bar.value==0.7,"a larger value moves the fill on")
	bar.reset()
	bar.set_value(0.2)
	check(bar.value==0.2,"after a reset the bar fills again from zero")
	bar.reset()
	bar.set_value(-4.0)
	check(bar.value==0.0,"values below 0 are clamped")
	bar.set_value(9.0)
	check(bar.value==1.0 and bar.passed_marks()==3,"values above 1 are clamped")
	bar.reset()
	bar.set_value(NAN)
	check(bar.value==0.0,"a value that is no number is ignored")
	bar.set_value(0.5)
	check(bar.filled_columns()==roundi(LoadBar.inner_width()*0.5),"the fill covers its share of the track")
	check(is_equal_approx(float(bar.liquid().get_shader_parameter("level")),0.5) and bar.liquid().shader==BarParts.LIQUID_SHADER,"the liquid stands at the value")
	@warning_ignore("integer_division")
	var head := (track.position.x+bar.filled_columns()-BarParts.part(BarParts.LOAD_CRYSTAL).get_width()/2)*bar.pixel_scale
	check(is_equal_approx(bar.crystal_at().x,float(head)),"the crystal rides at the head of the fill")

	bar.configure(PackedFloat32Array([1.0]))
	check(bar.mark_borders().is_empty() and bar.passed_marks()==0,"a single phase has no marks")
	bar.configure(PackedFloat32Array([2.0,2.0]))
	check(bar.mark_borders().size()==1 and absf(bar.mark_borders()[0]-0.5)<0.0001,"weights that do not sum to 1 are scaled")
	bar.configure(PackedFloat32Array([0.0,0.0]))
	check(bar.mark_borders().is_empty(),"weights without a sum give no marks")

	bar.free()
