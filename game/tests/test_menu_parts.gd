extends SceneTree
## Menu parts (A4.95 menu codex upgrade; ring v2 2026-10-24), headless and
## without a scene tree:
##   * MedallionOrbit: the planet slot is centred, hold/release hand the same
##     node back and never free it; the ring is one shader quad of the grid;
##     the glint circles on the ring and follows the shown progress, which
##     eases toward the set one without passing it (a quarter is the right of
##     the ring once settled) and shows a smaller value at once; the phase
##     notches stand at the cumulative borders; the birth rises to 1 within
##     its time and ends once with a pulse; the pulse fades; the rest state
##     (not breathing) stands still, shows the progress at once and skips the
##     birth; the shader gets the values the state reports.
##   * PlanetLayers: both planet kinds get their look layers in order (the
##     glint only over open sea), copy the land's and clouds' uniforms, take
##     their clock, are the same for the same world, and a planet without
##     land or clouds gets none.
##   * BarParts: the experience bar's art (bars/v1) is there and its fill has
##     its track.
##   * MenuEntry: the rift bands round lit letters reach the canvas units
##     they name (the Runenstein mockup, user 2026-10-25).

const SCALE := 2
## Tolerance of a rift band's reach (canvas units).
const BAND_TOLERANCE := 0.5
const GRID_CENTRE := Vector2(MedallionOrbit.CENTRE,MedallionOrbit.CENTRE)
## Tolerance of the glint's distance from the ring radius (pixels).
const RING_TOLERANCE := 1.5
## Frames of the loop below and their length (s).
const FRAME_SECONDS := 1.0/60.0
const SETTLE_SECONDS := 3.0
## The loading screen's glint speed (rad/s).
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
	_test_orbit_planet_slot()
	_test_orbit_glint()
	_test_orbit_progress()
	_test_orbit_phases()
	_test_orbit_birth()
	_test_orbit_pulse_and_rest()
	_test_orbit_shader_feed()
	_test_planet_layers()
	_test_bar_parts()
	_test_entry_bands()
	print("MENU PARTS TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _on_birth_finished() -> void:
	birth_signals += 1
	pulse_at_birth = float(watched.state().pulse)

func _ring_radius_error(orbit: MedallionOrbit) -> float:
	return absf((Vector2(orbit.head_cell())+Vector2(0.5,0.5)).distance_to(GRID_CENTRE)-MedallionOrbit.RING_RADIUS)

## Whether `cell` is the grid cell at `point` (a point on a cell border may
## fall to either side).
func _at(cell: Vector2i, point: Vector2) -> bool:
	return (Vector2(cell)+Vector2(0.5,0.5)).distance_to(point)<=0.75

## Runs `seconds` of frames.
func _run_frames(orbit: MedallionOrbit, seconds: float) -> void:
	for _frame: int in roundi(seconds/FRAME_SECONDS): orbit.advance(FRAME_SECONDS)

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
	check(orbit.get_child(orbit.get_child_count()-1)==preview and orbit.get_child(0).name=="RingLayer","the planet draws above the ring layer")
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

# --- orbit: glint ------------------------------------------------------------

func _test_orbit_glint() -> void:
	var orbit := MedallionOrbit.new()
	var state := orbit.state()
	check(state.mode==MedallionOrbit.Mode.CIRCLING and state.birth==1.0 and state.glint_visible,"a new orbit circles with its glint shown")
	var start := orbit.head_cell()
	var on_ring := _ring_radius_error(orbit)<=RING_TOLERANCE
	var moved := false
	var previous := start
	for _frame: int in 600:
		orbit.advance(FRAME_SECONDS)
		var cell := orbit.head_cell()
		if cell!=previous: moved = true
		previous = cell
		if _ring_radius_error(orbit)>RING_TOLERANCE: on_ring = false
	check(moved and previous!=start,"circling moves the glint over advance")
	check(on_ring,"the circling glint stays on the ring radius")
	check(is_equal_approx(float(orbit.state().time),600.0*FRAME_SECONDS),"time runs on every frame, not in beats")
	var fast := MedallionOrbit.new()
	fast.time_scale = 2.0
	fast.advance(0.25)
	check(is_equal_approx(float(fast.state().time),0.5),"time_scale scales the step")
	fast.free()
	var quick := MedallionOrbit.new()
	var steady := MedallionOrbit.new()
	quick.speed = LOADING_SPEED
	quick.advance(1.0)
	steady.advance(1.0)
	check(quick.head_angle()-MedallionOrbit.CIRCLE_PHASE>steady.head_angle()-MedallionOrbit.CIRCLE_PHASE,"a higher speed carries the glint further")
	quick.free()
	steady.free()
	orbit.free()

# --- orbit: progress ---------------------------------------------------------

func _test_orbit_progress() -> void:
	var orbit := MedallionOrbit.new()
	orbit.set_progress(0.25)
	var state := orbit.state()
	check(state.mode==MedallionOrbit.Mode.PROGRESS and is_equal_approx(float(state.progress),0.25),"set_progress enters the progress mode")
	check(float(state.shown)==0.0,"the shown arc starts where it was")
	var previous := 0.0
	var rising := true
	var past := false
	for _frame: int in roundi(SETTLE_SECONDS/FRAME_SECONDS):
		orbit.advance(FRAME_SECONDS)
		var shown := float(orbit.state().shown)
		if shown<previous: rising = false
		if shown>0.25: past = true
		previous = shown
	check(rising and not past,"the shown arc rises toward the set progress and never passes it")
	check(is_equal_approx(float(orbit.state().shown),0.25),"the shown arc settles on the progress")
	var right := GRID_CENTRE+Vector2.RIGHT*MedallionOrbit.RING_RADIUS
	check(_at(orbit.head_cell(),right),"a quarter of progress puts the glint at the right of the ring")
	orbit.set_progress(0.5)
	orbit.advance(FRAME_SECONDS)
	var eased := float(orbit.state().shown)
	check(eased>0.25 and eased<0.5,"a jump in the load is eased, not drawn at once")
	_run_frames(orbit,SETTLE_SECONDS)
	check(_at(orbit.head_cell(),GRID_CENTRE+Vector2.DOWN*MedallionOrbit.RING_RADIUS),"half the progress puts the glint at the bottom")
	orbit.set_progress(0.1)
	check(is_equal_approx(float(orbit.state().shown),0.1),"a smaller progress (a new load) is shown at once")
	orbit.set_progress(7.0)
	check(is_equal_approx(float(orbit.state().progress),1.0),"progress is clamped to 1")
	orbit.set_progress(-3.0)
	check(is_equal_approx(float(orbit.state().progress),0.0) and float(orbit.state().shown)==0.0,"progress is clamped to 0")
	orbit.set_progress(NAN)
	check(orbit.state().mode==MedallionOrbit.Mode.PROGRESS and is_equal_approx(float(orbit.state().progress),0.0),"a progress that is no number is ignored")
	orbit.set_progress(0.25)
	_run_frames(orbit,SETTLE_SECONDS)
	_run_frames(orbit,1.0)
	check(_at(orbit.head_cell(),right),"the progress glint does not circle")
	orbit.clear_progress()
	check(orbit.state().mode==MedallionOrbit.Mode.CIRCLING and float(orbit.state().shown)==0.0,"clear_progress returns to circling")
	check(not _at(orbit.head_cell(),right),"the glint leaves the head of the arc when circling again")
	orbit.free()

# --- orbit: phase notches ----------------------------------------------------

func _test_orbit_phases() -> void:
	var orbit := MedallionOrbit.new()
	check((orbit.state().borders as PackedFloat32Array).is_empty(),"an orbit without phases has no notches")
	orbit.set_phases(PackedFloat32Array([0.55,0.1,0.2,0.15]))
	var borders: PackedFloat32Array = orbit.state().borders
	check(borders.size()==3,"notches stand between the phases, not after the last")
	check(absf(borders[0]-0.55)<0.0001 and absf(borders[1]-0.65)<0.0001 and absf(borders[2]-0.85)<0.0001,"the notches stand at the cumulative borders")
	orbit.set_phases(PackedFloat32Array([1.0]))
	check((orbit.state().borders as PackedFloat32Array).is_empty(),"a single phase has no notches")
	orbit.set_phases(PackedFloat32Array([2.0,2.0]))
	borders = orbit.state().borders
	check(borders.size()==1 and absf(borders[0]-0.5)<0.0001,"weights that do not sum to 1 are scaled")
	orbit.set_phases(PackedFloat32Array([0.0,0.0]))
	check((orbit.state().borders as PackedFloat32Array).is_empty(),"weights without a sum give no notches")
	orbit.set_phases(PackedFloat32Array([1.0,1.0,1.0,1.0,1.0,1.0,1.0]))
	check((orbit.state().borders as PackedFloat32Array).size()==MedallionOrbit.MAX_BORDERS,"no more notches than the shader shows")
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
	check(not state.glint_visible,"the glint is not shown during the birth")
	var previous := 0.0
	var monotonic := true
	var finished_after := -1.0
	var hidden_until_complete := true
	var elapsed := 0.0
	while elapsed<MedallionOrbit.BIRTH_SECONDS+0.5:
		orbit.advance(FRAME_SECONDS)
		elapsed += FRAME_SECONDS
		state = orbit.state()
		var birth := float(state.birth)
		if birth<previous: monotonic = false
		previous = birth
		if bool(state.glint_visible)!=(birth>=1.0): hidden_until_complete = false
		if birth>=1.0 and finished_after<0.0: finished_after = elapsed
	check(monotonic,"the birth rises monotonically")
	check(absf(finished_after-MedallionOrbit.BIRTH_SECONDS)<=FRAME_SECONDS*1.5,"the birth reaches 1 within its time")
	check(hidden_until_complete,"the glint waits for the complete birth")
	check(birth_signals==1,"birth_finished is emitted exactly once")
	check(is_equal_approx(pulse_at_birth,1.0),"the pulse is 1 when the birth finishes")
	check(orbit.state().mode==MedallionOrbit.Mode.CIRCLING,"the orbit circles after the birth")
	_run_frames(orbit,2.0)
	check(birth_signals==1,"no second birth_finished without a new birth")

	# A birth with progress already set shows the progress when done.
	orbit.begin_birth()
	orbit.set_progress(0.5)
	check(orbit.state().mode==MedallionOrbit.Mode.BIRTH,"the birth mode wins over the progress")
	_run_frames(orbit,MedallionOrbit.BIRTH_SECONDS+0.2)
	check(orbit.state().mode==MedallionOrbit.Mode.PROGRESS and birth_signals==2,"the progress shows after the birth")

	# Waiting for a planet holds the birth at zero until begin_birth().
	var waiting := MedallionOrbit.new()
	waiting.wait_for_birth()
	_run_frames(waiting,2.0)
	check(waiting.state().mode==MedallionOrbit.Mode.BIRTH and float(waiting.state().birth)==0.0,"a waiting ring is not born by time alone")
	waiting.free()
	orbit.free()

# --- orbit: pulse and rest state ---------------------------------------------

func _test_orbit_pulse_and_rest() -> void:
	var orbit := MedallionOrbit.new()
	check(float(orbit.state().pulse)==0.0,"a new orbit does not pulse")
	orbit.pulse()
	check(float(orbit.state().pulse)==1.0,"pulse sets the pulse to 1")
	orbit.advance(MedallionOrbit.BEAT_SECONDS)
	check(absf(float(orbit.state().pulse)-0.9)<0.01,"the pulse fades by about 0.9 per beat")
	_run_frames(orbit,4.0)
	check(float(orbit.state().pulse)<0.05,"the pulse has faded after a few seconds")

	# Rest state: time zero, no flashes, no birth animation, progress at once.
	var rest := MedallionOrbit.new()
	var rest_cell := rest.head_cell()
	rest.breathing = false
	rest.advance(5.0)
	check(rest.head_cell()==rest_cell and float(rest.state().time)==0.0,"the rest state stands at time zero")
	rest.pulse()
	check(float(rest.state().pulse)==0.0,"the rest state does not flash")
	watched = rest
	birth_signals = 0
	rest.birth_finished.connect(_on_birth_finished)
	rest.begin_birth()
	check(birth_signals==1 and float(rest.state().birth)==1.0 and rest.state().mode==MedallionOrbit.Mode.CIRCLING,"without breathing the birth completes at once")
	rest.set_progress(0.25)
	check(rest.state().mode==MedallionOrbit.Mode.PROGRESS and is_equal_approx(float(rest.state().shown),0.25),"the rest state shows the progress at once")
	rest.clear_progress()
	rest.breathing = true
	rest.advance(FRAME_SECONDS)
	check(float(rest.state().time)>0.0,"breathing again resumes the clock")
	rest.free()

	var mid_birth := MedallionOrbit.new()
	watched = mid_birth
	birth_signals = 0
	mid_birth.birth_finished.connect(_on_birth_finished)
	mid_birth.begin_birth()
	mid_birth.advance(FRAME_SECONDS)
	mid_birth.breathing = false
	check(birth_signals==1 and float(mid_birth.state().birth)==1.0,"stopping the breathing ends a running birth")
	mid_birth.free()
	orbit.free()

# --- orbit: shader feed ------------------------------------------------------

func _test_orbit_shader_feed() -> void:
	var orbit := MedallionOrbit.new()
	var material := orbit.ring_material()
	check(material!=null and material.shader==MedallionOrbit.SHADER,"the ring is drawn by its shader")
	var layer := orbit.get_child(0) as ColorRect
	check(layer!=null and layer.material==material and layer.size==orbit.custom_minimum_size,"one quad covers the whole grid")
	orbit.set_phases(PackedFloat32Array([0.5,0.5]))
	orbit.set_progress(0.4)
	_run_frames(orbit,SETTLE_SECONDS)
	check(is_equal_approx(float(material.get_shader_parameter("progress")),float(orbit.state().shown)),"the shader draws the shown progress")
	check(is_equal_approx(float(material.get_shader_parameter("head")),orbit.head_angle()),"the shader's glint stands where the state says")
	var borders: Vector4 = material.get_shader_parameter("borders")
	check(is_equal_approx(borders.x,0.5) and borders.y<0.0,"the shader gets the notches, unused ones negative")
	check(material.get_shader_parameter("light_dir")==MedallionOrbit.DEFAULT_LIGHT,"without a planet the light comes from the upper left")
	var preview := PlanetPreview.new()
	preview.parameters = {"light":Vector2(0.9,0.5)}
	orbit.hold(preview)
	check((material.get_shader_parameter("light_dir") as Vector2).is_equal_approx(Vector2.RIGHT),"the halo leans toward the held planet's light")
	orbit.begin_birth()
	check(is_zero_approx(float(material.get_shader_parameter("birth"))),"the shader starts the birth at zero")
	orbit.free()

# --- planet layers -----------------------------------------------------------

## A preview of the first test world whose planet is of `type`.
func _preview_of(type: String) -> PlanetPreview:
	for index: int in 64:
		var descriptor := WorldDescriptor.create("Layers %d" % index,str(1000+index))
		if PlanetPreview.parameters_for(descriptor).type!=type: continue
		var preview := PlanetPreview.new()
		preview.show_world(descriptor)
		return preview
	return null

func _layer_names(planet: Control) -> Array[String]:
	var names: Array[String] = []
	for child: Node in planet.get_children(): names.append(String(child.name))
	return names

func _test_planet_layers() -> void:
	var sea := _preview_of("land_masses")
	var rivers := _preview_of("rivers")
	check(sea!=null and rivers!=null,"test worlds of both planet kinds are found")
	if sea==null or rivers==null: return
	check(sea.layers!=null and rivers.layers!=null,"both planet kinds get their look layers")
	check(_layer_names(sea.planet)==["Water","Glint","Land","CloudShadow","Cloud","Night","Rim","PlanetLayers"],"open sea: glint over the water, shadows under the clouds, night and rim on top (%s)" % [_layer_names(sea.planet)])
	check(_layer_names(rivers.planet)==["Land","CloudShadow","Cloud","Night","Rim","PlanetLayers"],"a river world has no sea glint (%s)" % [_layer_names(rivers.planet)])
	var land := rivers.planet.get_node("Land").material as ShaderMaterial
	var cloud := rivers.planet.get_node("Cloud").material as ShaderMaterial
	var shadow := rivers.layers.cloud_shadow.material as ShaderMaterial
	var night := rivers.layers.night.material as ShaderMaterial
	check(shadow.get_shader_parameter("seed")==cloud.get_shader_parameter("seed") and shadow.get_shader_parameter("cloud_cover")==cloud.get_shader_parameter("cloud_cover") and shadow.get_shader_parameter("rotation")==cloud.get_shader_parameter("rotation"),"the cloud shadows take the clouds' uniforms")
	check(night.get_shader_parameter("rotation")==land.get_shader_parameter("rotation") and night.get_shader_parameter("size")==land.get_shader_parameter("size") and night.get_shader_parameter("night_border")==land.get_shader_parameter("light_border_2"),"the night side takes the land's uniforms and last light border")
	# Regression (Codex 2026-10-24): each land shader measures its light in
	# its own projection; the night border must follow it.
	check(night.get_shader_parameter("sphere_first")==true and (sea.layers.night.material as ShaderMaterial).get_shader_parameter("sphere_first")==false,"the night side measures the light like its planet's land (rivers on the sphere, land masses flat)")
	check((rivers.layers.rim.material as ShaderMaterial).get_shader_parameter("light_origin")==rivers.parameters.light,"the rim is lit from the planet's light")
	var glint := sea.layers.glint.material as ShaderMaterial
	check(glint.get_shader_parameter("light_origin")==sea.parameters.light and float(glint.get_shader_parameter("pixels"))==float(PlanetPreview.PIXELS),"the glint sits at the planet's light, on its pixel grid")
	check(rivers.layers.night.size==Vector2.ONE*PlanetPreview.PIXELS,"a layer covers the whole planet")
	land.set_shader_parameter("time",12.5)
	cloud.set_shader_parameter("time",3.25)
	rivers.layers.sync()
	check(is_equal_approx(float(night.get_shader_parameter("time")),12.5) and is_equal_approx(float(shadow.get_shader_parameter("time")),3.25),"the layers keep the land's and the clouds' clock")
	var again := PlanetPreview.new()
	var descriptor := WorldDescriptor.create("Layers same","4711")
	again.show_world(descriptor)
	var vein_seed: Variant = (again.layers.night.material as ShaderMaterial).get_shader_parameter("vein_seed")
	again.show_world(descriptor)
	check((again.layers.night.material as ShaderMaterial).get_shader_parameter("vein_seed")==vein_seed,"the same world gets the same vein net")
	var small := PlanetPreview.new()
	small.set_resolution(InkPlanet.DEFAULT_PIXELS)
	small.show_world(descriptor)
	check(float((small.layers.rim.material as ShaderMaterial).get_shader_parameter("pixels"))==float(InkPlanet.DEFAULT_PIXELS) and small.layers.rim.size==Vector2.ONE*InkPlanet.DEFAULT_PIXELS,"a smaller planet's layers follow its resolution")
	var bare := Control.new()
	check(PlanetLayers.attach(bare,"rivers",PlanetPreview.PIXELS,1)==null and bare.get_child_count()==0,"a planet without land or clouds gets no layers")
	bare.free()
	for preview: PlanetPreview in [sea,rivers,again,small]:
		preview.clear()
		preview.free()

# --- bar parts ---------------------------------------------------------------

func _test_bar_parts() -> void:
	var missing: Array[String] = []
	for name: String in BarParts.PARTS:
		if BarParts.part(name)==null: missing.append(name)
	check(missing.is_empty(),"every bar part is there %s" % [missing])
	var track := BarParts.track(BarParts.XP)
	check(track!=Rect2i() and track.size==Vector2i(BarParts.part(BarParts.XP_FILL).get_size()),"the experience fill has its track in its frame")
	check(BarParts.track("load")==Rect2i(),"a bar without parts has no track")

# --- menu entry ---------------------------------------------------------------

func _test_entry_bands() -> void:
	var server := TextServerManager.get_primary_interface()
	var font: Font = DuskrootTypography.SCREEN_BOLD
	var rid: RID = font.get_rids()[0]
	var glyph := server.font_get_glyph_index(rid,MenuStyle.ENTRY_SIZE,"H".unicode_at(0),0)
	var plain := server.font_get_glyph_size(rid,Vector2i(MenuStyle.ENTRY_SIZE,0),glyph)
	for band: Array in MenuEntry.BANDS:
		var reach := int(band[0])
		var outlined := server.font_get_glyph_size(rid,Vector2i(MenuStyle.ENTRY_SIZE,reach*MenuEntry.OUTLINE_PER_UNIT),glyph)
		var grown := (outlined.x-plain.x)*0.5
		check(absf(grown-reach)<=BAND_TOLERANCE,"a rift band of reach %d grows the letters by %.2f units a side" % [reach,grown])
