extends SceneTree
## The mode wheel (A4.8 part 6, rift-tool.md §4.2), headless:
##   * the wheel's rules on their own: modes, layers, Bauen's one band (A4.8
##     part 8), turning, entries that cannot be turned to (focus forms to
##     come, furniture off the own plot), the collapse and the name hint by
##     counted frames, save and restore;
##   * the tool's part: keys and pad switch mode and layer and turn the
##     entries (the pad's mode on d-pad up, its layer on d-pad down), LT is
##     the second button once per pull, right click stays free in fight mode,
##     breaks in Bauen and switches the layer in Magie, the focus forms to come never take the attack
##     away, a drawn row keeps the band and is dropped by Esc only, the matter
##     list on a held key, LB + d-pad sets Graben's width;
##   * the camera zoom on Ctrl / Cmd + wheel, also after the settings wrote
##     the rebindable bindings, and never on the plain wheel;
##   * every block, shape, piece, furniture kind and Graben is reachable on the
##     band and has a name and a disc; the HUD's lines (cost and stock only
##     while placing), stepped opening and matter flashes; neither HUD draws
##     the tool of a world that closes;
##   * the pointer aims the tool only in the focused window, and a capture
##     can park it;
##   * nothing of the old selection UI is left, nor the templates, the level
##     lock, the style and their keys.

const FRAME := 1.0/60.0
const OLD_ACTIONS := ["tool_mode_1","tool_mode_2","tool_mode_3","tool_mode_4","tool_mode_5","tool_mode_prev","tool_mode_next","tool_radial","furnish_ring"]
const OLD_HUD_METHODS := ["radial_choice","furnish_choice","ring_materials","ring_builds","_draw_radial","_draw_furnish","_draw_memory"]
const OLD_TOOL_MEMBERS := ["radial_open","furnish_open","mode","template","style","steps","level_lock","lock_level","need","have"]
const OLD_TOOL_METHODS := ["apply_radial","set_mode","set_template","current_template","swapping","toggle_lock","toggle_style","adjust_steps"]
## The keys and actions of Bauen that left with the build rework (§6.2).
const OLD_BUILD_ACTIONS := ["tool_style","tool_level_lock","tool_whole"]
const OLD_GEMS := "res://art/2d/ui/rift_tool/"
const STOCK := {"earth":40,"stone":12,"wood":7}
## The ability icons (tools/ability_icons): texels along a disc, the icons of
## version 1 and the colours an icon is painted in.
const ICON_SIDE := 48
const ICON_COUNT := 149
const ICON_COLOURS: Array[String] = ["rift","nature","earth","water","flame","frost","sun","moon","star"]
const OLD_COMBAT_SYMBOLS := "res://assets/runtime/ui/combat_symbols/v1/combat_symbols.png"
## Drawing the wheel: frames per state and where the test's rune disc stands.
const DRAW_FRAMES := 2
const RUNE_AT := Vector2(40,40)
## A trigger pull as the pad reports it: several events over the deadzone.
const PULL := [0.6,0.8,1.0]
const ZOOM_IN := -1
const ZOOM_OUT := 1

## The rift tool on the player's own plot, without a world.
class PlotTool extends RiftTool:
	var own := true
	func on_own_plot() -> bool:
		return own

class FakeWorldState extends RefCounted:
	var memory := MatterMemory.create()
	var vitals := PlayerVitalsState.new()
	func player_matter(_actor: String) -> MatterMemory:
		return memory
	func player_vitals(_actor: String) -> PlayerVitalsState:
		return vitals

class FakeSession extends RefCounted:
	var world := FakeWorldState.new()
	var actor_id := DuskrootSession.SOLO_ACTOR

class FakeApp extends Node:
	var session := FakeSession.new()
	var player: Node3D = null
	var audio: Node = null

## Hears what the wheel plays.
class FakeAudio extends Node:
	var played: Array[StringName] = []
	func play(id: StringName, _at: Variant = null) -> void:
		played.append(id)
	func start_loop(_key: StringName, _id: StringName, _anchor: Variant = null) -> void:
		pass
	func stop_loop(_key: StringName) -> void:
		pass

## The wheel in the tree, counting its draws; it also draws the rune disc of a
## spell that is not known yet (wired with the spells, A6).
class DrawnHud extends ModeWheelHud:
	var draws := 0
	func _draw() -> void:
		super._draw()
		AbilityDisc.draw(self,null,RUNE_AT,_pixel,1.0,AbilityDisc.State.UNKNOWN,true)
		draws += 1

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	DuskrootLocale.forced = "en"
	DuskrootLocale.apply("en")
	InputBindings.install()
	_check_rules()
	_check_timing()
	_check_saving()
	_check_input()
	_check_zoom()
	_check_reach()
	_check_pointer()
	_check_hud()
	await _check_draw()
	await _check_closed_world()
	_check_sounds()
	_check_leftovers()
	print("MODE WHEEL TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

## The mouse aim (2026-10-10: the reach ring showed in captures and for a
## pointer lying outside the window, taken for a render fault).
func _check_pointer() -> void:
	var view := Rect2(0,0,1440,900)
	check(RiftToolAim.pointer_in_window(true,Vector2(720,450),view),"the pointer in the focused window aims the tool")
	check(not RiftToolAim.pointer_in_window(true,Vector2(2038,1462),view) and not RiftToolAim.pointer_in_window(true,Vector2(-4,450),view),"a pointer outside the window aims at nothing")
	check(not RiftToolAim.pointer_in_window(false,Vector2(720,450),view),"a window without focus aims at nothing")
	var aim := RiftToolAim.new()
	check(aim.pointer==RiftToolAim.Pointer.LIVE,"the aim follows the live pointer by default")
	aim.pointer = RiftToolAim.Pointer.PARKED
	check(not aim._pointer_aims(Vector2(720,450)),"a parked pointer never aims")
	aim.pointer = RiftToolAim.Pointer.HELD
	check(aim._pointer_aims(Vector2(2038,1462)),"a held pointer aims wherever it is")

func _wheel() -> ModeWheel:
	var wheel := ModeWheel.new()
	wheel.lists = {ModeWheel.BAND:BuildCatalogue.entries(["earth","stone"] as Array[String]),ModeWheel.FORM:ModeWheel.FORMS}
	wheel.settle()
	return wheel

func _check_rules() -> void:
	var wheel := _wheel()
	check(wheel.mode_id()==ModeWheel.BUILD and wheel.list()==ModeWheel.BAND and wheel.action()==ModeWheel.BUILD and wheel.selected(ModeWheel.BAND)=="block:earth","a new wheel is on Bauen, its band on the first block")
	var seen: Array[String] = []
	for index in range(ModeWheel.MODES.size()):
		seen.append(wheel.mode_id())
		wheel.switch_mode(1)
	check(seen==ModeWheel.MODES and wheel.mode_id()==ModeWheel.BUILD,"the mode switch walks Bauen, Kampf, Magie, Binden and wraps")
	wheel.switch_mode(-1)
	check(wheel.mode_id()==ModeWheel.BIND and wheel.locked()=="A7" and wheel.list().is_empty() and not wheel.turn(1),"Binden is locked until A7 and has nothing to turn")
	wheel.switch_mode(-1)
	check(wheel.mode_id()==ModeWheel.MAGIC and wheel.locked()=="A6","Magie is locked until A6")
	wheel.switch_mode(-1)
	check(wheel.action()==ModeWheel.FIGHT and wheel.list()==ModeWheel.FORM and wheel.selected(ModeWheel.FORM)==ModeWheel.STRIKE and not wheel.switch_layer(1),"Kampf has one layer with today's attack chosen")
	# Entries that are shown but cannot be turned to.
	wheel.fixed = {ModeWheel.FORM:["blade","force","thread","shard"]}
	check(not wheel.turn(1) and not wheel.turn(-1) and wheel.selected(ModeWheel.FORM)==ModeWheel.STRIKE,"the focus forms to come cannot be turned to")
	check(wheel.neighbour(ModeWheel.FORM,1)=="blade" and wheel.neighbour(ModeWheel.FORM,-1)=="shard","the wheel still knows what lies beside the attack")
	wheel.chosen[ModeWheel.FORM] = "force"
	check(wheel.settle() and wheel.selected(ModeWheel.FORM)==ModeWheel.STRIKE,"an entry that cannot be turned to is never the chosen one")
	wheel.fixed = {ModeWheel.FORM:["blade","thread"]}
	check(wheel.turn(1) and wheel.selected(ModeWheel.FORM)=="force" and wheel.turn(1) and wheel.selected(ModeWheel.FORM)=="shard","a turn passes over such entries")
	wheel.fixed = {}
	wheel.set_mode(0)
	check(wheel.layers()==[ModeWheel.BAND] and not wheel.switch_layer(1) and wheel.list()==ModeWheel.BAND,"Bauen holds one list, the band: there is no layer to switch to")
	# Turning.
	var band: Array = wheel.entries(ModeWheel.BAND)
	var visited: Array = []
	for index in range(band.size()):
		visited.append(wheel.selected(ModeWheel.BAND))
		wheel.turn(1)
	check(visited==band and wheel.selected(ModeWheel.BAND)=="block:earth","a full turn visits every entry of the band once and wraps")
	wheel.turn(-1)
	check(wheel.selected(ModeWheel.BAND)==BuildCatalogue.DIG and wheel.action()==ModeWheel.DIG and wheel.turn_dir==-1 and wheel.turn_age==0.0,
		"turning back wraps to Graben, the band's last entry, and starts the scroll animation")
	wheel.turn(1)
	check(wheel.action()==ModeWheel.BUILD,"every other entry places")
	# Off the own plot the furniture is shown and turned past.
	wheel.fixed = {ModeWheel.BAND:band.filter(func(id: String) -> bool: return BuildCatalogue.kind_of(id)==BuildCatalogue.FURN)}
	wheel.choose(ModeWheel.BAND,"piece:ladder")
	check(wheel.turn(1) and wheel.selected(ModeWheel.BAND)==BuildCatalogue.DIG,"off the plot a turn passes over the furniture")
	wheel.fixed = {}
	# A material that ran out leaves the band: the selection moves on.
	wheel.choose(ModeWheel.BAND,"block:stone")
	wheel.lists[ModeWheel.BAND] = BuildCatalogue.entries(["earth"] as Array[String])
	check(wheel.settle() and wheel.selected(ModeWheel.BAND)=="block:earth","a vanished entry gives way to the first one")

func _check_timing() -> void:
	var wheel := _wheel()
	var frames := 0
	while not wheel.collapsed() and frames<1000:
		wheel.tick(FRAME)
		frames += 1
	var expected := ceili(ModeWheel.REST_SECONDS/FRAME)
	check(absi(frames-expected)<=1,"the wheel collapses after 2.5 s without input (%d frames, expected %d)" % [frames,expected])
	wheel.turn(1)
	check(not wheel.collapsed(),"any input opens the wheel again")
	for index in range(expected*2): wheel.tick(FRAME,true)
	check(not wheel.collapsed(),"a drawn stroke or the held matter list keeps it open")
	wheel.switch_mode(1)
	check(wheel.hint==ModeWheel.HINT_MODE and wheel.hint_left>0.0 and wheel.switch_age==0.0,"a mode switch shows the mode names")
	frames = 0
	while wheel.hint_left>0.0 and frames<1000:
		wheel.tick(FRAME)
		frames += 1
	check(frames>=50 and frames<=80,"the names show for about a second (%d frames)" % frames)
	wheel.set_mode(ModeWheel.MODES.find(ModeWheel.MAGIC))
	wheel.lists[ModeWheel.SPELLS] = ["element_bolt"]
	wheel.lists[ModeWheel.ELEMENT] = ["flame"]
	wheel.switch_layer(1)
	check(wheel.hint==ModeWheel.HINT_LAYER and wheel.hint_left>0.0,"a layer switch shows the layer names")

func _check_saving() -> void:
	var wheel := _wheel()
	wheel.turn(1)
	wheel.choose(ModeWheel.BAND,"piece:door")
	var copy := _wheel()
	copy.from_dict(JSON.parse_string(JSON.stringify(wheel.to_dict())))
	check(copy.to_dict()==wheel.to_dict() and copy.selected(ModeWheel.BAND)=="piece:door" and not wheel.to_dict().has("piece"),"the selection survives JSON")
	copy.from_dict({"mode":"nonsense","layer":{"build":"x","other":3},"chosen":{ModeWheel.BAND:7},"piece":"hub"})
	check(copy.mode_id()==ModeWheel.BUILD and copy.selected(ModeWheel.BAND)=="piece:door","unknown saved values are ignored")
	copy.from_dict({"chosen":{ModeWheel.BAND:"piece:roof_gable"}})
	check(copy.selected(ModeWheel.BAND)=="block:earth","an entry that left the band (the roofs) gives way to the first one")

func _key(code: Key, shift: bool = false) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	event.shift_pressed = shift
	return event

func _mouse(button: MouseButton, shift: bool = false, ctrl: bool = false, meta: bool = false) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	event.shift_pressed = shift
	event.ctrl_pressed = ctrl
	event.meta_pressed = meta
	return event

func _pad(button: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	return event

func _trigger(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	return event

## A key or button pressed and let go; true when the tool used the press.
func _tap(tool: RiftTool, event: InputEvent) -> bool:
	var used := tool.handle(event)
	var up := event.duplicate() as InputEvent
	up.set("pressed",false)
	tool.handle(up)
	return used

## One full pull of an analog trigger and its release.
func _pull(tool: RiftTool, axis: JoyAxis) -> void:
	for value: float in PULL: tool.handle(_trigger(axis,value))
	tool.handle(_trigger(axis,0.0))

func _tool(own_plot: bool) -> PlotTool:
	var tool := PlotTool.new()
	tool.own = own_plot
	var app := FakeApp.new()
	root.add_child(app)
	app.session.world.memory.credit(STOCK)
	tool.app = app
	tool.dial.tool = tool
	tool.fight.tool = tool
	tool.magic.tool = tool
	tool.digger.tool = tool
	app.add_child(tool)
	tool.set_process(false)
	tool.set_process_input(false)
	tool.dial.sync()
	return tool

func _drop(tool: RiftTool) -> void:
	var app := tool.app
	app.get_parent().remove_child(app)
	app.free()

func _check_input() -> void:
	var tool := _tool(true)
	var wheel := tool.wheel
	# Keys.
	check(_tap(tool,_key(KEY_TAB)) and wheel.mode_id()==ModeWheel.FIGHT and tool.current_mode()=="fight","Tab switches to Kampf")
	check(not tool.handle(_mouse(MOUSE_BUTTON_RIGHT)) and wheel.list()==ModeWheel.FORM,"right click stays free in fight mode")
	tool.message = ""
	check(tool.handle(_mouse(MOUSE_BUTTON_WHEEL_DOWN)) and wheel.selected(ModeWheel.FORM)==ModeWheel.STRIKE and tool.dial.refusal().is_empty(),"the wheel cannot leave today's attack for a focus form that is still to come")
	check(tool.message.contains("Blade") and tool.message.contains("A6"),"it names the form and its phase instead (%s)" % tool.message)
	check(not tool.dial.blocked(ModeWheel.FORM,"shard").is_empty() and tool.dial.blocked(ModeWheel.FORM,ModeWheel.STRIKE).is_empty(),"the four forms are shown dimmed, the attack is not")
	_tap(tool,_key(KEY_TAB))
	tool.message = ""
	check(wheel.mode_id()==ModeWheel.MAGIC and tool.handle(_mouse(MOUSE_BUTTON_WHEEL_DOWN)) and tool.message.contains("A6") and not tool.dial.refusal().is_empty(),"Magie is shown locked: turning names the phase")
	_tap(tool,_key(KEY_TAB,true))
	check(wheel.mode_id()==ModeWheel.BIND,"Shift is the sprint: Tab still switches forward")
	_tap(tool,_key(KEY_TAB))
	check(wheel.mode_id()==ModeWheel.BUILD and tool.current_mode()==ModeWheel.BUILD,"Tab wraps to Bauen")
	tool.handle(_key(KEY_TAB))
	tool.handle(_key(KEY_TAB))
	check(wheel.mode_id()==ModeWheel.FIGHT,"a held mode key switches once")
	var up := _key(KEY_TAB)
	up.pressed = false
	tool.handle(up)
	_tap(tool,_key(KEY_TAB))
	check(wheel.mode_id()==ModeWheel.MAGIC,"and again after it was let go")
	wheel.set_mode(0)
	check(tool.current_mode()==ModeWheel.BUILD and tool.entry=="block:earth" and tool.material=="earth","Bauen starts on the band's first block")
	check(tool.handle(_mouse(MOUSE_BUTTON_WHEEL_DOWN)) and tool.entry=="block:stone" and tool.material=="stone","the mouse wheel turns the band")
	tool.handle(_mouse(MOUSE_BUTTON_WHEEL_DOWN))
	tool.handle(_mouse(MOUSE_BUTTON_WHEEL_DOWN))
	check(tool.entry=="shape:half" and tool.material=="wood" and tool.build=="","a shape keeps the last block's material")
	check(_tap(tool,_mouse(MOUSE_BUTTON_RIGHT)) and wheel.list()==ModeWheel.BAND and tool.entry=="shape:half","right click in Bauen breaks: it switches nothing")
	check(_tap(tool,_mouse(MOUSE_BUTTON_RIGHT,true)) and tool.entry=="shape:half","also with Shift (sprinting)")
	check(_tap(tool,_key(KEY_BRACKETRIGHT)) and _tap(tool,_key(KEY_BRACKETLEFT)) and tool.entry=="shape:half","the size keys change nothing while placing")
	# Graben is an entry of the band.
	tool.set_action(ModeWheel.DIG)
	check(tool.current_mode()==ModeWheel.DIG and tool.digging() and tool.entry==BuildCatalogue.DIG and tool.build=="","Graben is an entry of the band")
	tool.set_action(ModeWheel.BUILD)
	check(tool.current_mode()==ModeWheel.BUILD and tool.entry=="block:wood","set_action leaves Graben for the building material's block")
	# A drawn row keeps the band; Esc drops it.
	tool.using = true
	var before := wheel.to_dict()
	check(tool.handle(_mouse(MOUSE_BUTTON_WHEEL_UP)) and wheel.to_dict()==before and tool.entry=="block:wood","while a row is drawn the wheel turns no entry")
	check(tool.handle(_pad(JOY_BUTTON_DPAD_RIGHT)) and tool.handle(_pad(JOY_BUTTON_DPAD_DOWN)) and wheel.to_dict()==before,"and the d-pad leaves the selection alone")
	check(_tap(tool,_mouse(MOUSE_BUTTON_RIGHT)) and tool.using and wheel.to_dict()==before,"right click no longer drops it")
	check(tool.handle(_key(KEY_ESCAPE)) and not tool.using and wheel.to_dict()==before,"Esc drops it and keeps the band")
	tool.using = true
	check(_tap(tool,_key(KEY_TAB)) and not tool.using,"a mode switch drops the stroke")
	tool.set_action(ModeWheel.BUILD)
	check(wheel.mode_id()==ModeWheel.BUILD and tool.current_mode()==ModeWheel.BUILD,"set_action brings the wheel back to Bauen")
	# The matter list on a held key.
	var matter := _key(KEY_G)
	check(matter.is_action_pressed("wheel_matter") and tool.handle(matter),"G is the matter list key (M stays free for the map)")
	Input.action_press("wheel_matter")
	tool.dial.tick(FRAME)
	check(tool.dial.matter_held and not wheel.collapsed(),"holding it shows the full matter list")
	Input.action_release("wheel_matter")
	tool.dial.tick(FRAME)
	check(not tool.dial.matter_held,"releasing it hides the list")
	# Gamepad (build-rework.md §6.3): the mode on d-pad up, the layer on d-pad
	# down, LT the second button.
	wheel.set_mode(0)
	check(_tap(tool,_pad(JOY_BUTTON_DPAD_UP)) and wheel.mode_id()==ModeWheel.FIGHT,"d-pad up switches the mode")
	_tap(tool,_pad(JOY_BUTTON_DPAD_UP))
	check(wheel.mode_id()==ModeWheel.MAGIC,"and again, forward only")
	var first_layer := wheel.list()
	wheel.lists[ModeWheel.SPELLS] = ["element_bolt"]
	wheel.lists[ModeWheel.ELEMENT] = ["flame"]
	_pull(tool,JOY_AXIS_TRIGGER_LEFT)
	check(wheel.mode_id()==ModeWheel.MAGIC and wheel.list()!=first_layer,"one LT pull in Magie switches the layer once, however many events it sends")
	wheel.set_mode(0)
	var held := wheel.to_dict()
	_pull(tool,JOY_AXIS_TRIGGER_LEFT)
	check(wheel.to_dict()==held and not tool.keys.second_held,"in Bauen LT is the second button: it breaks and switches nothing")
	wheel.set_mode(0)
	tool.set_material("earth")
	check(tool.handle(_pad(JOY_BUTTON_DPAD_DOWN)) and wheel.list()==ModeWheel.BAND and tool.entry=="block:earth","d-pad down finds no other layer in Bauen")
	check(tool.handle(_pad(JOY_BUTTON_DPAD_RIGHT)) and tool.entry=="block:stone","d-pad right turns the band")
	check(tool.handle(_pad(JOY_BUTTON_DPAD_LEFT)) and tool.entry=="block:earth","d-pad left turns it back")
	check(_pad(JOY_BUTTON_LEFT_STICK).is_action_pressed("wheel_matter"),"L3 is the matter list on the pad")
	tool.set_action(ModeWheel.DIG)
	Input.action_press("tool_chord")
	tool.digger.width = RiftToolDig.DEFAULT_WIDTH
	before = wheel.to_dict()
	check(tool.handle(_pad(JOY_BUTTON_DPAD_UP)) and tool.digger.width==RiftToolDig.DEFAULT_WIDTH+1 and tool.handle(_pad(JOY_BUTTON_DPAD_DOWN))
		and tool.digger.width==RiftToolDig.DEFAULT_WIDTH and wheel.to_dict()==before,"LB held + d-pad up/down sets Graben's width")
	Input.action_release("tool_chord")
	# The pipette's setters bring the wheel along.
	tool.set_action("fight")
	tool.set_build("door")
	check(wheel.mode_id()==ModeWheel.BUILD and tool.current_mode()==ModeWheel.BUILD and tool.build=="door" and tool.entry=="piece:door","picking a piece puts the wheel on Bauen and that piece")
	tool.set_material("wood")
	check(tool.material=="wood" and tool.entry=="block:wood" and tool.build=="","a picked material shows as its block on the band")
	tool.set_shape("slope")
	check(tool.entry=="shape:slope" and tool.material=="wood","a picked shape keeps the material")
	# Off the own plot.
	var away := _tool(false)
	check(not away.dial.blocked(ModeWheel.BAND,"furn:bed").is_empty() and away.dial.blocked(ModeWheel.BAND,"piece:door").is_empty(),"off the plot the furniture is refused, the pieces are not")
	away.set_build("ladder")
	check(away.handle(_mouse(MOUSE_BUTTON_WHEEL_DOWN)) and away.entry==BuildCatalogue.DIG,"and a turn passes over it")
	_drop(tool)
	_drop(away)

## The camera zoom left the plain wheel (user 2026-10-04): Ctrl / Cmd + wheel,
## `=` and `-`.
func _check_zoom() -> void:
	var tool := _tool(true)
	var wheel := tool.wheel
	var plain := _mouse(MOUSE_BUTTON_WHEEL_UP)
	var ctrl_in := _mouse(MOUSE_BUTTON_WHEEL_UP,false,true)
	var ctrl_out := _mouse(MOUSE_BUTTON_WHEEL_DOWN,false,true)
	var before := wheel.to_dict()
	check(not tool.handle(ctrl_in) and not tool.handle(ctrl_out) and wheel.to_dict()==before,"Ctrl + wheel leaves the mode wheel alone")
	check(InputBindings.zoom_step(ctrl_in)==ZOOM_IN and InputBindings.zoom_step(ctrl_out)==ZOOM_OUT,"Ctrl + wheel zooms in and out")
	if OS.get_name()=="macOS":
		check(InputBindings.zoom_step(_mouse(MOUSE_BUTTON_WHEEL_UP,false,false,true))==ZOOM_IN and InputBindings.zoom_step(_mouse(MOUSE_BUTTON_WHEEL_DOWN,false,false,true))==ZOOM_OUT,"Cmd + wheel zooms on macOS")
	check(InputBindings.zoom_step(plain)==0 and InputBindings.zoom_step(_mouse(MOUSE_BUTTON_WHEEL_DOWN))==0,"the plain wheel no longer zooms")
	check(InputBindings.zoom_step(_key(KEY_EQUAL))==ZOOM_IN and InputBindings.zoom_step(_key(KEY_MINUS))==ZOOM_OUT,"= and - still zoom")
	for action: String in ["zoom_in","zoom_out"]:
		var wheel_bound := false
		for event: InputEvent in InputMap.action_get_events(action):
			if InputBindings.is_wheel(event): wheel_bound = true
		check(not wheel_bound and not "mouse:%d" % MOUSE_BUTTON_WHEEL_UP in SettingsSchema.default_binding(action) and not "mouse:%d" % MOUSE_BUTTON_WHEEL_DOWN in SettingsSchema.default_binding(action),"%s no longer carries the wheel by default" % action)
	tool.using = true
	check(not tool.handle(ctrl_in) and tool.using,"Ctrl + wheel zooms while a row is drawn")
	tool.using = false
	# The settings rewrite the key and mouse events of the rebindable actions
	# (regression: that dropped the Ctrl + wheel zoom).
	var adapter := InputSettingsAdapter.new()
	var values := SettingsSchema.defaults()
	check(adapter.apply(values)==OK and InputBindings.zoom_step(ctrl_in)==ZOOM_IN and InputBindings.zoom_step(ctrl_out)==ZOOM_OUT and InputBindings.zoom_step(_key(KEY_EQUAL))==ZOOM_IN,"the zoom survives the settings being applied")
	# Settings saved before the wheel still hold the plain wheel for the zoom.
	values["controls/zoom_in"] = ["key:%d" % KEY_EQUAL,"mouse:%d" % MOUSE_BUTTON_WHEEL_UP]
	values["controls/zoom_out"] = ["key:%d" % KEY_MINUS,"mouse:%d" % MOUSE_BUTTON_WHEEL_DOWN]
	check(adapter.apply(values)==OK and InputBindings.zoom_step(plain)==0 and InputBindings.zoom_step(ctrl_in)==ZOOM_IN,"with old saved bindings the plain wheel still does not zoom")
	wheel.set_mode(0)
	tool.set_material("earth")
	check(tool.handle(_mouse(MOUSE_BUTTON_WHEEL_DOWN)) and tool.entry=="block:stone","and turns the entries")
	adapter.apply(SettingsSchema.defaults())
	_drop(tool)

## Every block, shape, piece, furniture kind and Graben (the old mode strip,
## rings, lists and layers) is reached by Tab, the d-pad's layer switch and
## the mouse wheel alone.
func _check_reach() -> void:
	var tool := _tool(true)
	var wheel := tool.wheel
	var reached := {}
	for mode in range(ModeWheel.MODES.size()):
		for layer in range(maxi(1,wheel.layers().size())):
			var list := wheel.list()
			for entry in range(wheel.entries(list).size()):
				var id := wheel.selected(list)
				reached["%s:%s:%s" % [tool.current_mode(),list,id]] = true
				if list==ModeWheel.BAND: reached["tool-entry:"+tool.entry] = true
				tool.handle(_mouse(MOUSE_BUTTON_WHEEL_DOWN))
			tool.handle(_pad(JOY_BUTTON_DPAD_DOWN))
		_tap(tool,_key(KEY_TAB))
	check(reached.has("fight:form:strike"),"fight is reached")
	check(reached.has("dig:band:"+BuildCatalogue.DIG),"Graben is reached")
	for id: String in STOCK: check(reached.has("tool-entry:block:"+id),"the block of %s is reached" % id)
	for id: String in BuildCatalogue.SHAPES: check(reached.has("tool-entry:shape:"+id),"the shape %s is reached" % id)
	for id: String in BuildCatalogue.PIECES: check(reached.has("tool-entry:piece:"+id),"the piece %s is reached" % id)
	for id: String in RiftTool.FURNISH: check(reached.has("build:band:furn:"+id),"furniture %s is reached" % id)
	check(not tool.dial.blocked(ModeWheel.BAND,"furn:crystal_lamp").is_empty() and tool.dial.blocked(ModeWheel.BAND,"furn:bed").is_empty(),"a special piece stays locked until its splinter is found")
	# Every entry of every list has a name and an icon.
	for list: String in wheel.lists:
		for id: String in wheel.entries(list):
			var title := RiftToolWheel.entry_name(list,id)
			check(not title.is_empty() and title!=title.to_upper(),"%s %s has a name (%s)" % [list,id,title])
			# A disc of its own; a material that is an element has its element's disc.
			check(AbilityIcons.texture(ModeWheelDiscs.entry_disc(list,id))!=null,"%s %s has a disc (%s)" % [list,id,ModeWheelDiscs.entry_disc(list,id)])
	# The ability icons: every fight icon in the rift colour and in every element's.
	var sheet := AbilityIcons.atlas()
	check(sheet!=null and AbilityIcons.side()==ICON_SIDE and AbilityIcons.icons().size()==ICON_COUNT and AbilityIcons.icons().slice(0,ModeWheel.FORMS.size())==ModeWheel.FORMS,
		"the ability atlas holds the fight icons first and every icon of version 3 with the padlock (%d)" % AbilityIcons.icons().size())
	check(AbilityIcons.colours()==ICON_COLOURS,"an ability icon has the rift colour and every element's (%s)" % str(AbilityIcons.colours()))
	check(float(AbilityIcons.side())==AbilityDisc.SIZE*RiftUiArt.SCREEN_PER_UNIT,"a disc shows one texel per screen pixel at HUD scale 2")
	for colour: String in ICON_COLOURS:
		for id: String in ModeWheel.FORMS:
			var picture := AbilityIcons.texture(id,colour) as AtlasTexture
			check(picture!=null and picture.region.size==Vector2(ICON_SIDE,ICON_SIDE) and Rect2(Vector2.ZERO,sheet.get_size()).encloses(picture.region),"fight icon %s in %s" % [id,colour])
	check(AbilityIcons.texture("strike","flame")!=AbilityIcons.texture("strike","frost") and AbilityIcons.texture("strike","no such")==AbilityIcons.texture("strike"),"an icon follows the element; an unknown one gets the rift colour")
	check(AbilityIcons.bound("ember_breath")=="flame" and AbilityIcons.bound("strike").is_empty() and AbilityIcons.texture("ember_breath","frost")==AbilityIcons.texture("ember_breath","flame"),
		"an element-bound spell keeps its own colour")
	check(AbilityIcons.texture("no such")==null and AbilityIcons.parse_index("{\"size\":48,\"icons\":[\"a\",\"a\"],\"colours\":[\"rift\"]}").is_empty()
		and AbilityIcons.parse_index("{\"size\":0.5,\"icons\":[\"a\"],\"colours\":[\"rift\"]}").is_empty() and AbilityIcons.parse_index("[]").is_empty()
		and AbilityIcons.parse_index("{\"size\":48,\"icons\":[\"a\"],\"colours\":[\"rift\"],\"bound\":{\"a\":\"flame\"}}").is_empty()
		and AbilityIcons.parse_index("{\"size\":48,\"icons\":[\"a\"],\"colours\":[\"rift\"],\"bound\":{\"b\":\"rift\"}}").is_empty()
		and not AbilityIcons.parse_index("{\"size\":48,\"icons\":[\"a\"],\"colours\":[\"rift\"]}").is_empty(),"a missing icon and a malformed index fail closed")
	# Magie's layers show a stand-in until their own discs come (spells.md §7).
	for list: String in ModeWheelHud.LAYER_KEYS: check(AbilityIcons.texture(ModeWheelDiscs.layer_disc(list,"flame"))!=null,"layer %s has a disc" % list)
	for part: String in [WheelChain.SOCKET,WheelChain.CHOSEN,WheelChain.HUB,WheelChain.SMALL]: check(WheelChain.part(part)!=null,"the chain has its %s" % part)
	check(WheelChain.part("no such")==null,"a missing chain part fails closed")
	# The chest's casket is stacked from its segments, a row of compartments per row of the chest.
	var two := ChestPanel.casket(2)
	var three := ChestPanel.casket(3)
	check(two.size()==2 and three.size()==2 and (three[0] as Texture2D).get_height()-(two[0] as Texture2D).get_height()==ChestPanel.part(ChestPanel.ROW).get_height(),
		"a casket grows by one row segment per row")
	check(ChestPanel.rows_of({})==ChestPanel.ROWS and ChestPanel.rows_of({"data":{"rows":99}})==ChestPanel.MAX_ROWS and ChestPanel.rows_of({"data":{"rows":3}})==3,
		"a chest shows its own rows, two without any, never more than the casket is stacked for")
	check(ChestPanel.part(ChestPanel.CLOSED)!=null and ChestPanel.part("no such")==null,"the casket has its closed picture; a missing segment fails closed")
	check(ChestPanel.GRID_FIRST+(ChestPanel.COLUMNS-1)*ChestPanel.GRID_STEP+AbilityDisc.SIZE*0.5<(two[0] as Texture2D).get_width(),"six discs fit a row")
	check(WheelChain.part(WheelChain.SOCKET).get_width()>ICON_SIDE and WheelChain.part(WheelChain.SOCKET).get_width()*WheelChain.TEXEL*0.5<=WheelChain.SOCKET_RADIUS,
		"a socket frames a disc (%d px)" % WheelChain.part(WheelChain.SOCKET).get_width())
	for element: String in Entity.BASE_ELEMENTS:
		check(AbilityIcons.bound("element_"+element)==AbilityIcons.RIFT and AbilityIcons.texture(RiftUiArt.ingredient(MaterialRegistry.ELEMENT_PREFIX+element))!=null,"element %s has its disc" % element)
	for mode: String in ModeWheel.MODES: check(AbilityIcons.texture(ModeWheelDiscs.MODE_DISC+mode)!=null,"mode %s has a disc" % mode)
	check(AbilityIcons.texture(AbilityDisc.LOCK_ICON)!=null,"the padlock is in the atlas")
	check(AbilityIcons.bound("mat_stone")==AbilityIcons.RIFT and AbilityIcons.texture("mat_stone","flame")==AbilityIcons.texture("mat_stone"),"a material keeps its own colours")
	for element: String in ["nature","earth","water","flame","frost"]: check(ElementSymbols.has(element),"Magie has the element symbol of %s for its hub" % element)
	_drop(tool)

func _check_hud() -> void:
	var tool := _tool(true)
	var wheel := tool.wheel
	var hud := ModeWheelHud.new()
	hud.configure(tool)
	tool.set_action(ModeWheel.BUILD)
	tool.set_material("earth")
	check(ModeWheelTexts.status_line(tool).is_empty(),"placing shows no words, only cost and stock (%s)" % ModeWheelTexts.status_line(tool))
	check(ModeWheelTexts.costs(tool)==[["earth",0,int(STOCK.earth)]],"a block without an aim shows the stock of its material (%s)" % str(ModeWheelTexts.costs(tool)))
	tool.cost_preview = {"earth":2}
	check(ModeWheelTexts.costs(tool)==[["earth",2,int(STOCK.earth)]],"what the aim would place shows cost / stock")
	tool.set_build("door")
	tool.cost_preview = {"wood":6}
	check(ModeWheelTexts.status_line(tool).is_empty() and ModeWheelTexts.costs(tool)==[["wood",6,int(STOCK.wood)]],"a piece shows its materials")
	tool.cost_preview = {}
	check(ModeWheelTexts.costs(tool).is_empty(),"a piece without an aim charges nothing yet")
	tool.set_action(ModeWheel.DIG)
	check(ModeWheelTexts.status_line(tool).begins_with("Dig") and ModeWheelTexts.costs(tool).is_empty(),"Graben names its width and slope and charges no material")
	tool.set_action("fight")
	check(ModeWheelTexts.status_line(tool).is_empty(),"fight mode does not repeat the entry's label")
	tool.set_action("bind")
	check(ModeWheelTexts.status_line(tool).contains("A7") and ModeWheelTexts.costs(tool).is_empty(),"a locked mode names its phase and charges nothing")
	# The fight discs: the attack is ready, a form to come is locked, an empty
	# pool starves the attack and a slash's cooldown veils it in steps.
	var vitals: PlayerVitalsState = tool.app.session.world.vitals
	check(ModeWheelDiscs.disc_state(tool,ModeWheel.FORM,ModeWheel.STRIKE)==AbilityDisc.State.READY and ModeWheelDiscs.disc_state(tool,ModeWheel.FORM,"blade")==AbilityDisc.State.LOCKED,"the attack's disc is ready, a form to come is locked")
	vitals.rift_energy = 0.0
	check(ModeWheelDiscs.disc_state(tool,ModeWheel.FORM,ModeWheel.STRIKE)==AbilityDisc.State.STARVED and ModeWheelDiscs.disc_state(tool,ModeWheel.FORM,"blade")==AbilityDisc.State.LOCKED,"an empty pool starves the attack; a locked form stays locked")
	vitals.rift_energy = RiftToolFight.slash_cost(vitals.rift_energy_max)
	check(ModeWheelDiscs.disc_state(tool,ModeWheel.FORM,ModeWheel.STRIKE)==AbilityDisc.State.READY,"a pool that holds one slash is enough")
	var veil: Array[int] = []
	for left: float in [RiftToolFight.COOLDOWN,0.3,0.2,0.1,0.0]: veil.append(AbilityDisc.veil_steps(left,RiftToolFight.COOLDOWN))
	check(veil==[8,7,5,3,0],"a slash's cooldown veil leaves in steps on the world's beat (%s)" % str(veil))
	check(AbilityDisc.veil_steps(4.0,8.0)==4 and AbilityDisc.veil_steps(0.01,8.0)==1 and AbilityDisc.veil_steps(1.0,0.0)==0,"a long cooldown leaves in eighths; none has no veil")
	check(ModeWheelDiscs.disc_veil(tool,ModeWheel.FORM,ModeWheel.STRIKE)==0 and ModeWheelDiscs.disc_veil(tool,ModeWheel.FORM,"blade")==0,"a rested attack has no veil")
	tool.fight._cooldown = 0.2
	check(ModeWheelDiscs.disc_veil(tool,ModeWheel.FORM,ModeWheel.STRIKE)==5 and ModeWheelDiscs.disc_veil(tool,ModeWheel.FORM,"blade")==0,"the veil follows the slash's cooldown; another form has none")
	tool.fight.tick(0.2)
	check(ModeWheelDiscs.disc_veil(tool,ModeWheel.FORM,ModeWheel.STRIKE)==0,"the veil is gone when the cooldown is")
	# Opening and collapsing move in steps of one animation frame.
	tool.set_action(ModeWheel.BUILD)
	wheel.touch()
	hud.step(ModeWheelHud.FRAME)
	check(hud.openness()==1.0,"an open wheel stays open")
	wheel.tick(ModeWheel.REST_SECONDS)
	var steps: Array[float] = []
	for index in range(5):
		hud.step(ModeWheelHud.FRAME)
		steps.append(hud.openness())
	check(steps==[0.75,0.5,0.25,0.0,0.0],"at rest it collapses in four steps (%s)" % str(steps))
	wheel.touch()
	steps.clear()
	for index in range(4):
		hud.step(ModeWheelHud.FRAME)
		steps.append(hud.openness())
	check(steps==[0.25,0.5,0.75,1.0],"and opens again on input")
	# Gains and losses flash for a moment.
	var memory: MatterMemory = tool.matter()
	memory.credit({"stone":5})
	hud.step(FRAME)
	check(hud.flashes()=={"stone":5},"a gain flashes (%s)" % str(hud.flashes()))
	memory.try_debit({"stone":8})
	hud.step(FRAME)
	check(hud.flashes()=={"stone":-3},"a loss right after it adds up")
	for index in range(ceili(ModeWheelHud.FLASH_SECONDS/FRAME)+1): hud.step(FRAME)
	check(hud.flashes().is_empty(),"the flash ends")
	hud.free()
	_drop(tool)

## The dial draws its fight discs without a script error (the suite fails on
## one): ready under the cooldown veil, starved, locked, and the rune disc.
func _check_draw() -> void:
	var tool := _tool(true)
	var hud := DrawnHud.new()
	hud.configure(tool)
	root.add_child(hud)
	tool.set_action("fight")
	tool.wheel.touch()
	var vitals: PlayerVitalsState = tool.app.session.world.vitals
	for energy: float in [vitals.rift_energy_max,0.0]:
		vitals.rift_energy = energy
		tool.fight._cooldown = RiftToolFight.COOLDOWN if energy>0.0 else 0.0
		for frame in range(DRAW_FRAMES): await process_frame
	check(hud.draws>=2,"the wheel draws its fight discs (%d draws)" % hud.draws)
	root.remove_child(hud)
	hud.free()
	_drop(tool)

## A closing world (found 2026-10-18): close_world takes the world, and the
## tool under it, out of the tree; the tool lives on to the frame's end with
## its world's structures already released (StructureSupply.auth null). Neither
## HUD draws it then, and a released supply answers that nothing is held.
func _check_closed_world() -> void:
	var tool := _tool(true)
	var wheel_hud := DrawnHud.new()
	wheel_hud.configure(tool)
	root.add_child(wheel_hud)
	var tool_hud := RiftToolHud.new()
	tool_hud.configure(tool)
	root.add_child(tool_hud)
	tool.wheel.touch()
	for frame in range(DRAW_FRAMES): await process_frame
	check(wheel_hud.visible and wheel_hud.draws>0 and tool_hud.visible,"both HUDs show the open world's tool")
	var app := tool.app
	app.remove_child(tool)
	wheel_hud.draws = 0
	for frame in range(DRAW_FRAMES): await process_frame
	check(is_instance_valid(tool) and tool.visible,"the tool outlives its world's exit")
	check(not wheel_hud.visible and wheel_hud.draws==0,"the wheel draws nothing of a tool out of the tree (%d draws)" % wheel_hud.draws)
	check(not tool_hud.visible,"the tool panel hides a tool out of the tree")
	var supply := StructureSupply.new()
	var actor := DuskrootSession.SOLO_ACTOR
	check(supply.available(actor,"earth")==0 and supply.chest_stock(actor).is_empty() \
		and supply.feeding_chests(actor,Vector3.ZERO).is_empty(),"a released supply holds nothing")
	check(supply.released(),"a supply without its authority knows it is released")
	for hud: Node in [wheel_hud,tool_hud]:
		root.remove_child(hud)
		hud.free()
	app.add_child(tool)
	_drop(tool)

## The wheel's own sounds (user 2026-10-11): a tick for an entry turned, a cue
## for the layer and for the mode, a knock for what cannot be chosen.
func _check_sounds() -> void:
	var tool := _tool(true)
	var audio := FakeAudio.new()
	tool.app.add_child(audio)
	tool.app.audio = audio
	tool.wheel.set_mode(0)
	tool.dial.sync()
	tool.handle(_mouse(MOUSE_BUTTON_WHEEL_DOWN))
	check(audio.played==[RiftToolWheel.SOUND_TICK],"an entry turned ticks (%s)" % str(audio.played))
	audio.played.clear()
	# Magie's layers (right click switches them there).
	tool.wheel.set_mode(ModeWheel.MODES.find(ModeWheel.MAGIC))
	tool.wheel.lists[ModeWheel.SPELLS] = ["element_bolt"]
	tool.wheel.lists[ModeWheel.ELEMENT] = ["flame"]
	tool.handle(_mouse(MOUSE_BUTTON_RIGHT))
	check(audio.played==[RiftToolWheel.SOUND_LAYER],"a layer switched has its cue (%s)" % str(audio.played))
	audio.played.clear()
	tool.wheel.set_mode(0)
	_tap(tool,_key(KEY_TAB))
	check(audio.played==[RiftToolWheel.SOUND_MODE],"a mode switched has its cue (%s)" % str(audio.played))
	audio.played.clear()
	tool.handle(_mouse(MOUSE_BUTTON_WHEEL_DOWN))
	check(audio.played==[RiftToolWheel.SOUND_REFUSE],"a form to come knocks (%s)" % str(audio.played))
	for id: StringName in [RiftToolWheel.SOUND_TICK,RiftToolWheel.SOUND_MODE,RiftToolWheel.SOUND_LAYER,RiftToolWheel.SOUND_REFUSE]:
		check(SfxCatalogue.new().stream(id)!=null,"the catalogue holds %s" % id)
	_drop(tool)

func _check_leftovers() -> void:
	var classes := ProjectSettings.get_global_class_list().map(func(entry: Dictionary) -> String: return str(entry["class"]))
	check(not "CombatSymbols" in classes and "AbilityIcons" in classes and not ResourceLoader.exists(OLD_COMBAT_SYMBOLS),"the old combat symbols are gone")
	for action: String in OLD_ACTIONS+OLD_BUILD_ACTIONS: check(not InputMap.has_action(action),"the old action %s is gone" % action)
	var old_hud := RiftToolHud.new()
	for method: String in OLD_HUD_METHODS: check(not old_hud.has_method(method),"RiftToolHud.%s is gone" % method)
	old_hud.free()
	var tool := RiftTool.new()
	for member: String in OLD_TOOL_MEMBERS: check(not member in tool,"RiftTool.%s is gone" % member)
	for method: String in OLD_TOOL_METHODS: check(not tool.has_method(method),"RiftTool.%s is gone" % method)
	tool.free()
	for key: int in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_M,KEY_Q,KEY_H]:
		var used := false
		for action: StringName in InputMap.get_actions():
			if not str(action).begins_with("ui_") and InputMap.event_is_action(_key(key),action): used = true
		check(not used,"key %s is free" % OS.get_keycode_string(key))
	for element: String in ["nature","earth","water","flame","frost"]:
		for suffix: String in ["","_hd","_sm"]:
			check(not ResourceLoader.exists(OLD_GEMS+"element_"+element+suffix+".png"),"the old gem element_%s%s is gone" % [element,suffix])
	for suffix: String in ["","_hd","_sm","_locked","_locked_hd","_locked_sm"]:
		check(not ResourceLoader.exists(OLD_GEMS+"mode_element"+suffix+".png"),"the old gem triangle mode_element%s is gone" % suffix)
