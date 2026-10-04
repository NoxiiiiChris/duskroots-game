class_name DuskrootAnimationShowcase
extends CanvasLayer

# Clips of the Rifthollow (Blender pixel pipeline). The chair clips exist for
# the four diagonals only; other directions simply do not open.
const TYPES := ["idle","jump","sprint_jump","fall",
	"run_turn","run_stop","strike_right","strike_left","idle_look",
	"idle_stretch","idle_yawn","idle_hand","idle_shiver","idle_wipe","idle_shake","channel","hurt","interact","wave",
	"sit_down","sit","sit_up","rest_down","rest","sit_edge_down","sit_edge","sit_edge_up","sit_chair_down","sit_chair","sit_chair_up",
	"wade_idle","stagger","knockback","death","respawn","swim","swim_idle"]
const DIRECTIONS := ["north","north-east","east","south-east","south","south-west","west","north-west"]
## Ancients tab: the walk demo goes this far toward the picked direction (m),
## rests this long (s) and walks back; crystal pulses (count, interval s);
## glow slider range and step.
const ANCIENT_WALK_M := 8.0
const ANCIENT_REST_S := 1.0
const ANCIENT_PULSES := 3
const ANCIENT_PULSE_S := 1.2
const ANCIENT_GLOW_MAX := 3.0
const ANCIENT_GLOW_STEP := 0.05
## Gaits tab: the demo walk of the nearest creature that walks by its gaits
## goes this far (m; a leg gives up after WALKER_LEG_S, it may be blocked,
## and its stop after WALKER_STOP_S more) and rests WALKER_REST_S before it
## walks back.
const WALKER_WALK_M := 4.0
const WALKER_LEG_S := 12.0
const WALKER_STOP_S := 3.0
const WALKER_REST_S := 1.0
## Width of the wrapping notes in the tabs (px).
const NOTE_WIDTH := 310

const Clock := preload("res://scripts/gameplay/time_system.gd")
const Player := preload("res://scripts/gameplay/player.gd")
const UiScale = preload("res://scripts/presentation/duskroot_ui_scale.gd")

const GLOW_ROWS := [
	["radius","Radius",1.0,16.0,0.5],
	["rift_radius","Riss-Radius",0.5,16.0,0.5],
	["strength","Stärke",0.0,4.0,0.05],
	["bloom","Bloom",0.0,2.0,0.01],
	["softness","Weichzeichnen",0.0,1.0,0.01],
	["light_power","Lichtkraft",0.0,3.0,0.01]
]
const COLOUR_ROWS := [
	["core_tint","Akzent-Deckung",0.0,1.0,0.01],
	["body_tint","Körper-Deckung",0.0,1.0,0.01],
	["body_depth","Körper-Tiefe",0.0,1.0,0.01]
]

var app: Node3D
var panel: PanelContainer
var type_picker: OptionButton
var direction_picker: OptionButton
var details: Label
var unavailable: Label
var tuning_sliders := {}
var colour_button: ColorPickerButton
var body_colour_button: ColorPickerButton
var daylight_toggle: CheckButton
var night_toggle: CheckButton
var time_slider: HSlider
var time_readout: Label
var freeze_toggle: CheckButton
var content_scroll: ScrollContainer
var tabs: TabContainer
## Ancients tab (the Ancient on the test stage, --stage=ancient).
var ancient_status: Label
var ancient_clip_picker: OptionButton
var ancient_direction_picker: OptionButton
var ancient_gait_picker: OptionButton
## Gaits tab (the nearest creature that walks by a GaitWalker).
var walker_status: Label
var walker_gait_picker: OptionButton
var walker_direction_picker: OptionButton

func layout_pixel_ui() -> void:
	if panel == null:
		return
	var render_size := UiScale.render_size(get_viewport())
	UiScale.apply_layer(self,get_viewport(),UiScale.gui_scale(render_size))
	content_scroll.custom_minimum_size.y = minf(730.0,maxf(200.0,UiScale.gui_canvas(render_size).y-100.0))
	panel.reset_size()

func configure(owner: Node3D) -> void:
	app = owner
	layer = 130
	panel = PanelContainer.new()
	panel.position = Vector2(28,28)
	panel.custom_minimum_size = Vector2(UiScale.PANEL_WIDTH,0)
	panel.add_theme_stylebox_override("panel",app.panel_style(Color(0.08,0.06,0.12,0.97)))
	add_child(panel)
	content_scroll = ScrollContainer.new()
	content_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content_scroll.custom_minimum_size.x = UiScale.PANEL_WIDTH-40
	panel.add_child(content_scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",10)
	content_scroll.add_child(column)
	column.add_child(app.label("ANIMATION LAB · DEVELOPMENT ONLY",18,Color("e1c682")))
	column.add_child(app.label("F6 or Escape returns to Duskroot.",14,Color("c9ceb5")))
	tabs = TabContainer.new()
	tabs.name = "AnimationLabTabs"
	tabs.custom_minimum_size = Vector2(430,560)
	column.add_child(tabs)
	var clips := VBoxContainer.new()
	clips.name = "Clips"
	clips.add_theme_constant_override("separation",10)
	tabs.add_child(clips)
	type_picker = OptionButton.new()
	for animation_type: String in TYPES: _add_clip_type(animation_type)
	type_picker.item_selected.connect(func(_index: int) -> void: refresh_preview())
	clips.add_child(app.label("Animation type",14))
	clips.add_child(type_picker)
	direction_picker = OptionButton.new()
	for direction: String in DIRECTIONS:
		direction_picker.add_item(direction)
	direction_picker.item_selected.connect(func(_index: int) -> void: refresh_preview())
	clips.add_child(app.label("Direction",14))
	clips.add_child(direction_picker)
	details = app.label("",15,Color("f3e9cc"))
	clips.add_child(details)
	unavailable = app.label("",14,Color("e6a57a"))
	unavailable.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	unavailable.custom_minimum_size.x = 310
	clips.add_child(unavailable)
	var tuning_tab := VBoxContainer.new()
	tuning_tab.name = "Tuning"
	tabs.add_child(tuning_tab)
	build_tuning_controls(tuning_tab)
	var ancient_tab := VBoxContainer.new()
	ancient_tab.name = "Ancients"
	ancient_tab.add_theme_constant_override("separation",10)
	tabs.add_child(ancient_tab)
	build_ancient_controls(ancient_tab)
	var gait_tab := VBoxContainer.new()
	gait_tab.name = "Gangarten"
	gait_tab.add_theme_constant_override("separation",10)
	tabs.add_child(gait_tab)
	build_gait_controls(gait_tab)
	var close_button := Button.new()
	close_button.text = "Return to Duskroot"
	close_button.pressed.connect(close)
	column.add_child(close_button)
	hide()

# Single-row controls on purpose: stacking a caption above each slider would
# push the panel past the bottom of the viewport. The block still outgrew the
# screen once the colour and clock groups arrived, so it lives in a scroll area.
func build_tuning_controls(column: VBoxContainer) -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "TuningScroll"
	scroll.custom_minimum_size.y = 330
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	var tuning := VBoxContainer.new()
	tuning.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tuning.add_theme_constant_override("separation",10)
	scroll.add_child(tuning)

	tuning.add_child(app.label("NACHTLEUCHTEN",15,Color("e1c682")))
	for row: Array in GLOW_ROWS:
		build_tuning_row(tuning,str(row[0]),str(row[1]),float(row[2]),float(row[3]),float(row[4]))

	tuning.add_child(app.label("FARBEN",15,Color("e1c682")))
	build_tuning_row(tuning,str(COLOUR_ROWS[0][0]),str(COLOUR_ROWS[0][1]),float(COLOUR_ROWS[0][2]),float(COLOUR_ROWS[0][3]),float(COLOUR_ROWS[0][4]))
	colour_button = build_colour_row(tuning,"Akzentfarbe","colour")
	build_tuning_row(tuning,str(COLOUR_ROWS[1][0]),str(COLOUR_ROWS[1][1]),float(COLOUR_ROWS[1][2]),float(COLOUR_ROWS[1][3]),float(COLOUR_ROWS[1][4]))
	build_tuning_row(tuning,str(COLOUR_ROWS[2][0]),str(COLOUR_ROWS[2][1]),float(COLOUR_ROWS[2][2]),float(COLOUR_ROWS[2][3]),float(COLOUR_ROWS[2][4]))
	body_colour_button = build_colour_row(tuning,"Körperfarbe","body_colour")
	daylight_toggle = CheckButton.new()
	daylight_toggle.text = "Farben auch bei Tag"
	daylight_toggle.toggled.connect(func(pressed: bool) -> void: app.player.set_glow_tuning("daylight_tint",1.0 if pressed else 0.0))
	tuning.add_child(daylight_toggle)

	tuning.add_child(app.label("TAG / NACHT",15,Color("e1c682")))
	build_time_controls(tuning)

	var reset_button := Button.new()
	reset_button.text = "Werte zurücksetzen"
	reset_button.pressed.connect(func() -> void:
		app.player.reset_glow_tuning()
		sync_tuning_controls())
	tuning.add_child(reset_button)
	UiScale.readable_controls(panel)
	get_viewport().size_changed.connect(layout_pixel_ui)
	layout_pixel_ui()

func build_colour_row(column: VBoxContainer, caption: String, key: String) -> ColorPickerButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	row.add_child(tuning_caption(caption))
	var picker := ColorPickerButton.new()
	picker.edit_alpha = false
	picker.custom_minimum_size.y = 24
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.color = _tuning(key)
	picker.color_changed.connect(func(value: Color) -> void: app.player.set_glow_tuning(key,value))
	row.add_child(picker)
	column.add_child(row)
	return picker

func build_time_controls(column: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	row.add_child(tuning_caption("Tageszeit"))
	time_slider = HSlider.new()
	time_slider.min_value = 0
	time_slider.max_value = Clock.END_OF_DAY-1
	time_slider.step = 5
	time_slider.custom_minimum_size.y = 18
	time_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	time_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(time_slider)
	time_readout = app.label("--:--",13,Color("e1c682"))
	time_readout.custom_minimum_size.x = 46
	time_readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(time_readout)
	time_slider.value_changed.connect(apply_time_of_day)
	column.add_child(row)
	freeze_toggle = CheckButton.new()
	freeze_toggle.text = "Zeit anhalten"
	freeze_toggle.toggled.connect(func(pressed: bool) -> void:
		if app!=null and app.session!=null:
			app.session.time_frozen = pressed)
	column.add_child(freeze_toggle)
	# Progression has no gameplay source before M4/M6: test it from here.
	var xp_button := Button.new()
	xp_button.text = "+100 XP"
	xp_button.pressed.connect(func() -> void:
		if app!=null and app.session!=null: app.session.world.grant_xp("local",100))
	column.add_child(xp_button)
	night_toggle = CheckButton.new()
	night_toggle.text = "Nachtvorschau"
	night_toggle.button_pressed = true
	night_toggle.toggled.connect(func(pressed: bool) -> void: app.player.set_night_preview(1.0 if pressed else -1.0))
	column.add_child(night_toggle)

func apply_time_of_day(value: float) -> void:
	if app==null or app.session==null:
		return
	app.session.world.state.minute = int(value)
	time_readout.text = Clock.time_label(int(value))
	# Dragging the clock means the real atmosphere is what should be judged, so
	# release the forced night rather than silently ignoring the new hour.
	if night_toggle!=null and night_toggle.button_pressed:
		night_toggle.set_pressed_no_signal(false)
		app.player.set_night_preview(-1.0)

func build_ancient_controls(column: VBoxContainer) -> void:
	ancient_status = app.label("",14,Color("c9ceb5"))
	ancient_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ancient_status.custom_minimum_size.x = NOTE_WIDTH
	column.add_child(ancient_status)
	ancient_clip_picker = OptionButton.new()
	column.add_child(app.label("Clip",14))
	column.add_child(ancient_clip_picker)
	ancient_direction_picker = OptionButton.new()
	for direction: String in DIRECTIONS: ancient_direction_picker.add_item(direction)
	ancient_direction_picker.select(DIRECTIONS.find("south"))
	column.add_child(app.label("Richtung",14))
	column.add_child(ancient_direction_picker)
	ancient_gait_picker = OptionButton.new()
	column.add_child(app.label("Gangart",14))
	column.add_child(ancient_gait_picker)
	for entry: Array in [["Abspielen",_play_ancient],["Kristall-Puls",func() -> void: _with_ancient(func(actor: AncientActor) -> void: actor.pulse_crystal(ANCIENT_PULSES,ANCIENT_PULSE_S))],
			["Gehen (hin und zurück)",_walk_ancient]]:
		var button := Button.new()
		button.text = entry[0]
		button.pressed.connect(entry[1])
		column.add_child(button)
	var row := HBoxContainer.new()
	row.add_child(tuning_caption("Glow"))
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = ANCIENT_GLOW_MAX
	slider.step = ANCIENT_GLOW_STEP
	slider.value = AncientActor.DEFAULT_GLOW
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(value: float) -> void: _with_ancient(func(actor: AncientActor) -> void: actor.glow = value))
	row.add_child(slider)
	column.add_child(row)

func _ancient() -> AncientActor:
	var stage: AncientStage = app.ancient_stage
	return stage.actor if stage!=null and is_instance_valid(stage) and is_instance_valid(stage.actor) else null

func _with_ancient(action: Callable) -> void:
	var actor := _ancient()
	if actor!=null: action.call(actor)

func refresh_ancient() -> void:
	var actor := _ancient()
	ancient_clip_picker.clear()
	if actor==null:
		ancient_status.text = "Kein Ancient: Start mit --stage=ancient (Testbühne, nur Entwicklung)."
		return
	ancient_status.text = "%s · Boden-Set %s" % [actor.ancient_id.capitalize(),actor.ground_set]
	for clip_name: String in actor.clips(): ancient_clip_picker.add_item(clip_name)
	ancient_gait_picker.clear()
	for gait: String in actor.gaits(): ancient_gait_picker.add_item(gait)

func _play_ancient() -> void:
	_with_ancient(func(actor: AncientActor) -> void:
		if ancient_clip_picker.selected<0: return
		actor.face(DIRECTIONS[ancient_direction_picker.selected])
		actor.play(ancient_clip_picker.get_item_text(ancient_clip_picker.selected)))

## There and back: toward the picked direction, a rest, then home again.
func _walk_ancient() -> void:
	_with_ancient(func(actor: AncientActor) -> void:
		if actor.is_walking(): return
		var home := actor.global_position
		var gait := ancient_gait_picker.get_item_text(ancient_gait_picker.selected) if ancient_gait_picker.selected>=0 else ""
		var away := CardinalFacing.screen_to_world(OctantFacing.screen_vector(DIRECTIONS[ancient_direction_picker.selected]))*ANCIENT_WALK_M
		actor.walk_to(home+away,"",gait)
		await actor.arrived
		await get_tree().create_timer(ANCIENT_REST_S).timeout
		if is_instance_valid(actor): actor.walk_to(home,"",gait))

## The locomotion review (user 2026-10-02): a demo walk of the nearest
## creature that walks by its gaits.
func build_gait_controls(column: VBoxContainer) -> void:
	# The player's own switch, an open choice (user 2026-10-04): deleted with
	# the losing pose set after the pick. The rest leads the nearest creature.
	var six := CheckButton.new()
	six.text = "Spieler: Gehen, Rennen, Stapfen mit 6 Posen (aus: 4)"
	six.button_pressed = PlayerStride.six_poses
	six.toggled.connect(func(pressed: bool) -> void: PlayerStride.six_poses = pressed)
	column.add_child(six)
	var glide := CheckButton.new()
	glide.text = "Spieler: Figur gleitet mit dem Körper (aus: tritt mit jeder Pose)"
	glide.button_pressed = PlayerStride.glide
	glide.toggled.connect(func(pressed: bool) -> void: PlayerStride.glide = pressed)
	column.add_child(glide)
	walker_status = app.label("",14,Color("c9ceb5"))
	walker_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	walker_status.custom_minimum_size.x = NOTE_WIDTH
	column.add_child(walker_status)
	walker_gait_picker = OptionButton.new()
	column.add_child(app.label("Gangart",14))
	column.add_child(walker_gait_picker)
	walker_direction_picker = OptionButton.new()
	for direction: String in DIRECTIONS: walker_direction_picker.add_item(direction)
	walker_direction_picker.select(DIRECTIONS.find("east"))
	column.add_child(app.label("Richtung",14))
	column.add_child(walker_direction_picker)
	var button := Button.new()
	button.text = "Gehen (hin und zurück)"
	button.pressed.connect(_walk_creature)
	column.add_child(button)

## One clip of the "Clips" tab (its name rides as the item's metadata).
func _add_clip_type(animation_type: String) -> void:
	type_picker.add_item(animation_type.capitalize())
	type_picker.set_item_metadata(type_picker.item_count-1,animation_type)

## The player's planned clips (motion.json: gaits, turns, changes) join the
## "Clips" tab once the player's motion data names them.
func list_planned_clips() -> void:
	if app.player==null or not app.player.stride.walks_planned(): return
	var listed: Array = range(type_picker.item_count).map(func(index: int) -> String: return str(type_picker.get_item_metadata(index)))
	for clip: String in app.player.stride.data.timing_ms:
		if not clip in listed: _add_clip_type(clip)

## The creature nearest to the player that walks by its gaits (GaitWalker.GROUP).
func _nearest_walker() -> Node3D:
	var nearest: Node3D = null
	if app.player==null: return null
	var from: Vector3 = app.player.global_position
	for node: Node in get_tree().get_nodes_in_group(GaitWalker.GROUP):
		var creature := node as Node3D
		if creature!=null and (nearest==null or creature.global_position.distance_squared_to(from)<nearest.global_position.distance_squared_to(from)): nearest = creature
	return nearest

func refresh_walker() -> void:
	walker_gait_picker.clear()
	var creature := _nearest_walker()
	if creature==null:
		walker_status.text = "Kein Wesen mit Gangarten in der Nähe."
		return
	walker_status.text = "%s · %.1f m entfernt" % [creature.name,creature.global_position.distance_to(app.player.global_position)]
	var walker: GaitWalker = creature.get("walker")
	for gait: String in walker.runtime.gaits: walker_gait_picker.add_item(gait)

## There and back: the nearest creature walks along the picked direction in
## the picked gait, rests and walks back; then its own mind takes over again.
func _walk_creature() -> void:
	var creature := _nearest_walker()
	if creature==null or walker_gait_picker.selected<0: return
	var walker: GaitWalker = creature.get("walker")
	if walker.led: return
	var gait := walker_gait_picker.get_item_text(walker_gait_picker.selected)
	var away := CardinalFacing.screen_to_world(OctantFacing.screen_vector(DIRECTIONS[walker_direction_picker.selected]))
	for way: Vector3 in [away,-away]:
		var from := creature.global_position
		var deadline := Time.get_ticks_msec()+int(WALKER_LEG_S*1000.0)
		walker.lead(way,gait)
		while is_instance_valid(creature) and creature.global_position.distance_to(from)<WALKER_WALK_M and Time.get_ticks_msec()<deadline: await get_tree().physics_frame
		walker.lead(Vector3.ZERO,"")
		deadline += int(WALKER_STOP_S*1000.0)
		while is_instance_valid(creature) and not walker.resting() and Time.get_ticks_msec()<deadline: await get_tree().physics_frame
		if not is_instance_valid(creature): return
		await get_tree().create_timer(WALKER_REST_S).timeout
	walker.release()

func tuning_caption(text: String) -> Label:
	var caption: Label = app.label(text,13,Color("c9ceb5"))
	caption.custom_minimum_size.x = 104
	return caption

func build_tuning_row(column: VBoxContainer, key: String, caption: String, minimum: float, maximum: float, step: float) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	row.add_child(tuning_caption(caption))
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step
	slider.value = float(_tuning(key))
	slider.custom_minimum_size.y = 18
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var value_label: Label = app.label("%.2f" % slider.value,13,Color("e1c682"))
	value_label.custom_minimum_size.x = 46
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)
	slider.value_changed.connect(func(value: float) -> void:
		value_label.text = "%.2f" % value
		app.player.set_glow_tuning(key,value))
	column.add_child(row)
	tuning_sliders[key] = slider

# set_value_no_signal is essential here: a plain assignment would re-emit
# value_changed and write the seeded value straight back through the player.
## The panel is built before any player exists (no world at launch); it
## shows the defaults until open() syncs it with the live player.
func _tuning(key: String) -> Variant:
	var source: Dictionary = app.player.glow_tuning if app.player!=null else Player.GLOW_DEFAULTS
	return source[key]

func sync_tuning_controls() -> void:
	if app==null or app.player==null:
		return
	for key: String in tuning_sliders:
		var slider := tuning_sliders[key] as HSlider
		slider.set_value_no_signal(float(app.player.glow_tuning[key]))
		var row := slider.get_parent() as HBoxContainer
		var value_label := row.get_child(2) as Label
		value_label.text = "%.2f" % slider.value
	if colour_button!=null:
		colour_button.color = app.player.glow_tuning.colour
	if body_colour_button!=null:
		body_colour_button.color = app.player.glow_tuning.body_colour
	if daylight_toggle!=null:
		daylight_toggle.set_pressed_no_signal(float(app.player.glow_tuning.daylight_tint)>0.01)
	if app.session!=null and time_slider!=null:
		var minute := int(app.session.world.state.minute)
		time_slider.set_value_no_signal(minute)
		time_readout.text = Clock.time_label(minute)
		freeze_toggle.set_pressed_no_signal(bool(app.session.time_frozen))

func is_open() -> bool:
	return visible

func open() -> void:
	show()
	layout_pixel_ui()
	sync_tuning_controls()
	if app!=null and app.player!=null and night_toggle!=null:
		app.player.set_night_preview(1.0 if night_toggle.button_pressed else -1.0)
	refresh_preview()
	refresh_ancient()
	refresh_walker()
	list_planned_clips()

func close() -> void:
	if app!=null and app.player!=null:
		# Hand the night factor back to the atmosphere before leaving, or the
		# the world would stay lit for the night glow in broad daylight.
		app.player.set_night_preview(-1.0)
		app.player.close_animation_showcase()
	hide()

func handle_input(event: InputEvent) -> bool:
	if not is_open():
		return false
	if event.is_action_pressed("animation_showcase") or event.is_action_pressed("menu"):
		close()
		return true
	return false

func selected_clip() -> String:
	return str(type_picker.get_item_metadata(type_picker.selected))+"_"+DIRECTIONS[direction_picker.selected]

func selected_provenance() -> String:
	return "Blender pixel pipeline (art/blender/characters/rifthollow/rifthollow_master.blend)"

func refresh_preview() -> void:
	var clip := selected_clip()
	var frames: SpriteFrames = app.player.visual.sprite_frames
	if frames==null or not frames.has_animation(clip):
		# A missing selection must not leave an older preview running under an
		# "unavailable" label. Keep the development panel open, but return the
		# player presentation to its neutral local state without touching DuskrootWorld.
		app.player.close_animation_showcase()
		details.text = "%s\nNo manifest-loaded frames.\nProvenance: %s" % [clip,selected_provenance()]
		unavailable.text = "This clip is unavailable until its validated image sequence is registered in assets.json."
		return
	var count := frames.get_frame_count(clip)
	var fps := frames.get_animation_speed(clip)
	var duration := 0.0
	for index in range(count):
		duration += frames.get_frame_duration(clip,index)/fps
	var loop := "Loop" if frames.get_animation_loop(clip) else "One-shot"
	details.text = "%s\nFrames: %d · Duration: %.2f s · %s\nProvenance: %s" % [clip,count,duration,loop,selected_provenance()]
	unavailable.text = "Playing the same manifest-loaded SpriteFrames used by the Rifthollow."
	app.player.open_animation_showcase(clip)
