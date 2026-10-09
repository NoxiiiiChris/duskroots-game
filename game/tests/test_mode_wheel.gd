extends SceneTree
## The mode wheel (A4.8 part 6, rift-tool.md §4.2), headless:
##   * the wheel's rules on their own: modes, layers, skipped layers, turning,
##     the collapse by counted frames, the name hint, save and restore;
##   * the tool's part: keys and pad switch mode and layer and turn the
##     entries, right click stays free in fight mode, the plain mouse wheel
##     turns and Ctrl / Cmd + wheel zooms, a drawn stroke keeps the wheel for
##     its height, the matter list on a held key, LB + d-pad sets the height;
##   * every entry of the old strip, rings and list is reachable on the wheel
##     and has a name and an icon;
##   * nothing of the old selection UI is left.

const FRAME := 1.0/60.0
const OLD_ACTIONS := ["tool_mode_1","tool_mode_2","tool_mode_3","tool_mode_4","tool_mode_5","tool_mode_prev","tool_mode_next","tool_radial","furnish_ring"]
const OLD_HUD_METHODS := ["radial_choice","furnish_choice","ring_materials","ring_builds","_draw_radial","_draw_furnish","_draw_memory"]
const OLD_TOOL_MEMBERS := ["radial_open","furnish_open","mode"]
const OLD_TOOL_METHODS := ["apply_radial","set_mode"]
const OLD_GEMS := "res://art/2d/ui/rift_tool/"
const STOCK := {"earth":40,"stone":12,"wood":7}

## The rift tool on the player's own plot, without a world.
class PlotTool extends RiftTool:
	var own := true
	func on_own_plot() -> bool:
		return own

class FakeWorldState extends RefCounted:
	var memory := MatterMemory.create()
	func player_matter(_actor: String) -> MatterMemory:
		return memory

class FakeSession extends RefCounted:
	var world := FakeWorldState.new()

class FakeApp extends Node:
	var session := FakeSession.new()
	var player: Node3D = null
	var audio: Node = null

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
	_check_reach()
	_check_leftovers()
	print("mode wheel: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _wheel() -> ModeWheel:
	var wheel := ModeWheel.new()
	wheel.lists = {ModeWheel.WORK:ModeWheel.WORKS,ModeWheel.TEMPLATE:RiftTool.TEMPLATES,ModeWheel.MATERIAL:["earth","stone"],
		ModeWheel.BUILDS:RiftTool.BUILDS,ModeWheel.FURNISH:RiftTool.FURNISH,ModeWheel.FORM:ModeWheel.FORMS}
	wheel.settle()
	return wheel

func _check_rules() -> void:
	var wheel := _wheel()
	check(wheel.mode_id()==ModeWheel.BUILD and wheel.list()==ModeWheel.WORK and wheel.action()==ModeWheel.SHAPE,"a new wheel is on Bauen, layer Werk, shaping")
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
	wheel.set_mode(0)
	var layers: Array[String] = []
	for index in range(5):
		layers.append(wheel.list())
		wheel.switch_layer(1)
	check(layers==[ModeWheel.WORK,ModeWheel.TEMPLATE,ModeWheel.MATERIAL,ModeWheel.BUILDS,ModeWheel.FURNISH] and wheel.list()==ModeWheel.WORK,"the layer switch walks the five layers of Bauen and wraps")
	wheel.switch_layer(-1)
	check(wheel.list()==ModeWheel.FURNISH and wheel.piece==ModeWheel.FURNISH,"the layer switch also walks back, and a piece layer becomes what is built")
	# Off the own plot furnishing is skipped and stays dimmed in place.
	wheel.idle = [ModeWheel.FURNISH]
	check(wheel.settle() and wheel.list()==ModeWheel.WORK and wheel.piece==ModeWheel.TEMPLATE and not wheel.usable(ModeWheel.FURNISH),"leaving the plot leaves the furnishing layer")
	wheel.switch_layer(-1)
	check(wheel.list()==ModeWheel.BUILDS and ModeWheel.FURNISH in wheel.layers(),"the switch skips furnishing off the plot, the layer stays in the list")
	# Dissolving skips what only building needs.
	wheel.idle = []
	wheel.choose(ModeWheel.WORK,ModeWheel.DISSOLVE)
	check(wheel.action()==ModeWheel.DISSOLVE and wheel.list()==ModeWheel.WORK,"dissolving leaves the builds layer for a usable one")
	wheel.switch_layer(1)
	var after_template := wheel.list()
	wheel.switch_layer(1)
	check(after_template==ModeWheel.TEMPLATE and wheel.list()==ModeWheel.WORK,"while dissolving only Werk and Vorlage are visited")
	for id: String in ModeWheel.DISSOLVE_IDLE: check(not wheel.usable(id),"%s has no effect while dissolving" % id)
	wheel.choose(ModeWheel.WORK,ModeWheel.SHAPE)
	# Turning.
	wheel.layer[ModeWheel.BUILD] = 1
	var templates: Array[String] = []
	for index in range(RiftTool.TEMPLATES.size()):
		templates.append(wheel.selected(ModeWheel.TEMPLATE))
		check(wheel.turn(1),"the template list turns")
	check(templates==RiftTool.TEMPLATES and wheel.selected(ModeWheel.TEMPLATE)=="free","a full turn visits every template once and wraps")
	wheel.turn(-1)
	check(wheel.selected(ModeWheel.TEMPLATE)=="swap" and wheel.turn_dir==-1 and wheel.turn_age==0.0,"turning back wraps to the last entry and starts the scroll animation")
	# A material that ran out leaves the list: the selection moves on.
	wheel.choose(ModeWheel.MATERIAL,"stone")
	wheel.lists[ModeWheel.MATERIAL] = ["earth"]
	check(wheel.settle() and wheel.selected(ModeWheel.MATERIAL)=="earth","a vanished entry gives way to the first one")
	wheel.lists[ModeWheel.MATERIAL] = []
	wheel.settle()
	wheel.layer[ModeWheel.BUILD] = 1
	wheel.switch_layer(1)
	check(wheel.list()==ModeWheel.BUILDS,"an empty material list is skipped")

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
	wheel.set_mode(0)
	wheel.switch_layer(1)
	check(wheel.hint==ModeWheel.HINT_LAYER and wheel.hint_left>0.0,"a layer switch shows the layer names")

func _check_saving() -> void:
	var wheel := _wheel()
	wheel.switch_layer(1)
	wheel.turn(2)
	wheel.choose(ModeWheel.BUILDS,"door")
	var copy := _wheel()
	copy.from_dict(JSON.parse_string(JSON.stringify(wheel.to_dict())))
	check(copy.to_dict()==wheel.to_dict() and copy.selected(ModeWheel.TEMPLATE)=="ramp" and copy.piece==ModeWheel.BUILDS,"the selection survives JSON")
	copy.from_dict({"mode":"nonsense","layer":{"build":"x","other":3},"chosen":{"template":7,ModeWheel.BUILDS:"no such"},"piece":"hub"})
	check(copy.mode_id()==ModeWheel.BUILD and copy.selected(ModeWheel.TEMPLATE)=="ramp" and copy.selected(ModeWheel.BUILDS)=="core" and copy.piece==ModeWheel.BUILDS,"unknown saved values are ignored")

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

func _trigger(axis: JoyAxis) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = 1.0
	return event

func _tool(own_plot: bool) -> PlotTool:
	var tool := PlotTool.new()
	tool.own = own_plot
	var app := FakeApp.new()
	root.add_child(app)
	app.session.world.memory.credit(STOCK)
	for shape: String in RiftTool.TEMPLATES: app.session.world.memory.learn_shape(shape)
	tool.app = app
	tool.dial.tool = tool
	app.add_child(tool)
	tool.set_process(false)
	tool.set_process_input(false)
	tool.dial.sync()
	return tool

func _check_input() -> void:
	var tool := _tool(true)
	var wheel := tool.wheel
	# Keys.
	check(tool.handle(_key(KEY_TAB)) and wheel.mode_id()==ModeWheel.FIGHT and tool.current_mode()=="fight","Tab switches to Kampf")
	check(not tool.handle(_mouse(MOUSE_BUTTON_RIGHT)) and wheel.list()==ModeWheel.FORM,"right click stays free in fight mode")
	check(tool.handle(_mouse(MOUSE_BUTTON_WHEEL_DOWN)) and wheel.selected(ModeWheel.FORM)=="blade" and not tool.dial.refusal().is_empty(),"the wheel turns to a focus form that is still to come")
	check(tool.handle(_mouse(MOUSE_BUTTON_WHEEL_UP)) and wheel.selected(ModeWheel.FORM)==ModeWheel.STRIKE and tool.dial.refusal().is_empty(),"and back to today's attack")
	tool.handle(_key(KEY_TAB))
	check(wheel.mode_id()==ModeWheel.MAGIC and tool.handle(_mouse(MOUSE_BUTTON_WHEEL_DOWN)) and not tool.message.is_empty() and not tool.dial.refusal().is_empty(),"Magie is shown locked: turning names the phase")
	tool.handle(_key(KEY_TAB,true))
	tool.handle(_key(KEY_TAB,true))
	check(wheel.mode_id()==ModeWheel.BUILD and tool.current_mode()=="shape","Shift + Tab walks back to Bauen")
	check(tool.handle(_mouse(MOUSE_BUTTON_RIGHT)) and wheel.list()==ModeWheel.TEMPLATE,"right click switches the layer")
	check(tool.handle(_mouse(MOUSE_BUTTON_WHEEL_DOWN)) and tool.current_template()=="stairs" and tool.build=="","the mouse wheel turns the templates")
	check(tool.handle(_mouse(MOUSE_BUTTON_RIGHT,true)) and wheel.list()==ModeWheel.WORK,"Shift + right click switches back")
	check(tool.handle(_mouse(MOUSE_BUTTON_WHEEL_DOWN)) and tool.current_mode()=="dissolve","Shape or Dissolve is picked on the layer Werk")
	tool.handle(_mouse(MOUSE_BUTTON_RIGHT))
	tool.handle(_mouse(MOUSE_BUTTON_RIGHT))
	check(wheel.list()==ModeWheel.WORK,"dissolving, the layer switch skips Material, Bauten and Einrichten")
	tool.handle(_mouse(MOUSE_BUTTON_WHEEL_UP))
	check(tool.current_mode()=="shape","the wheel turns back to shaping")
	# Zoom left the plain wheel.
	var zoom := _mouse(MOUSE_BUTTON_WHEEL_UP,false,true)
	var before := wheel.to_dict()
	check(not tool.handle(zoom) and wheel.to_dict()==before and zoom.is_action_pressed("zoom_in") and InputBindings.zooms(zoom),"Ctrl + wheel zooms and leaves the wheel alone")
	var command := _mouse(MOUSE_BUTTON_WHEEL_DOWN,false,false,true)
	check(not tool.handle(command) and command.is_action_pressed("zoom_out") and InputBindings.zooms(command),"Cmd + wheel zooms out")
	check(not InputBindings.zooms(_mouse(MOUSE_BUTTON_WHEEL_UP)),"the plain wheel no longer zooms")
	check(_key(KEY_EQUAL).is_action_pressed("zoom_in") and InputBindings.zooms(_key(KEY_EQUAL)) and _key(KEY_MINUS).is_action_pressed("zoom_out"),"= and - still zoom")
	# A drawn stroke keeps the wheel for its height; right click drops it.
	tool.using = true
	tool.steps = 2
	before = wheel.to_dict()
	check(tool.handle(_mouse(MOUSE_BUTTON_WHEEL_UP)) and tool.steps==3 and wheel.to_dict()==before,"while a stroke is drawn the wheel sets the height")
	check(tool.handle(_mouse(MOUSE_BUTTON_RIGHT)) and not tool.using and wheel.to_dict()==before,"right click drops the stroke and keeps the layer")
	tool.using = true
	check(tool.handle(_key(KEY_TAB)) and not tool.using,"a mode switch drops the stroke")
	tool.set_action("shape")
	# The matter list on a held key.
	var matter := _key(KEY_M)
	check(matter.is_action_pressed("wheel_matter") and tool.handle(matter),"M is the matter list key")
	Input.action_press("wheel_matter")
	tool.dial.tick(FRAME)
	check(tool.dial.matter_held and not wheel.collapsed(),"holding it shows the full matter list")
	Input.action_release("wheel_matter")
	tool.dial.tick(FRAME)
	check(not tool.dial.matter_held,"releasing it hides the list")
	# Gamepad.
	wheel.set_mode(0)
	wheel.layer[ModeWheel.BUILD] = 0
	check(tool.handle(_trigger(JOY_AXIS_TRIGGER_LEFT)) and wheel.mode_id()==ModeWheel.FIGHT,"LT switches the mode")
	wheel.set_mode(0)
	check(tool.handle(_pad(JOY_BUTTON_DPAD_DOWN)) and wheel.list()==ModeWheel.TEMPLATE,"d-pad down switches to the next layer")
	check(tool.handle(_pad(JOY_BUTTON_DPAD_RIGHT)) and tool.current_template()=="ramp","d-pad right turns the entries")
	check(tool.handle(_pad(JOY_BUTTON_DPAD_LEFT)) and tool.current_template()=="stairs","d-pad left turns them back")
	check(tool.handle(_pad(JOY_BUTTON_DPAD_UP)) and wheel.list()==ModeWheel.WORK,"d-pad up switches to the layer before")
	check(_pad(JOY_BUTTON_LEFT_STICK).is_action_pressed("wheel_matter"),"L3 is the matter list on the pad")
	Input.action_press("tool_chord")
	tool.steps = 4
	before = wheel.to_dict()
	check(tool.handle(_pad(JOY_BUTTON_DPAD_UP)) and tool.steps==5 and tool.handle(_pad(JOY_BUTTON_DPAD_DOWN)) and tool.steps==4 and wheel.to_dict()==before,"LB held + d-pad up/down sets the stroke height")
	Input.action_release("tool_chord")
	# Off the own plot.
	var away := _tool(false)
	away.wheel.layer[ModeWheel.BUILD] = 3
	away.handle(_pad(JOY_BUTTON_DPAD_DOWN))
	check(away.wheel.list()==ModeWheel.WORK and not away.dial.blocked(ModeWheel.FURNISH,"bed").is_empty(),"off the plot the pad skips furnishing too")
	_drop(tool)
	_drop(away)

func _drop(tool: RiftTool) -> void:
	var app := tool.app
	app.get_parent().remove_child(app)
	app.free()

## Every entry of the old mode strip, radial rings, furnishing ring and
## matter list is reached by Tab, right click and the mouse wheel alone.
func _check_reach() -> void:
	var tool := _tool(true)
	var wheel := tool.wheel
	var reached := {}
	var named := true
	var drawn := true
	for mode in range(ModeWheel.MODES.size()):
		for layer in range(maxi(1,wheel.layers().size())):
			var list := wheel.list()
			for entry in range(wheel.entries(list).size()):
				var id := wheel.selected(list)
				reached["%s:%s:%s" % [tool.current_mode(),list,id]] = true
				if list==ModeWheel.TEMPLATE: reached["tool-template:"+tool.current_template()] = tool.build==""
				elif list==ModeWheel.MATERIAL: reached["tool-material:"+tool.material] = true
				elif list in [ModeWheel.BUILDS,ModeWheel.FURNISH]: reached["tool-build:"+tool.build] = true
				if ModeWheelHud.entry_name(list,id).is_empty() or ModeWheelHud.entry_name(list,id).begins_with("WHEEL_"):
					named = false
					print("no name: ",list," ",id)
				var icon := ModeWheelHud.entry_icon(list,id)
				var pending := list==ModeWheel.FORM and id!=ModeWheel.STRIKE
				if not pending and RiftUiArt.tex(icon+"_hd")==null and RiftUiArt.tex(icon)==null:
					drawn = false
					print("no icon: ",list," ",id," ",icon)
				tool.handle(_mouse(MOUSE_BUTTON_WHEEL_DOWN))
			tool.handle(_mouse(MOUSE_BUTTON_RIGHT))
		tool.handle(_key(KEY_TAB))
	check(named and drawn,"every entry has a name and an icon")
	check(reached.has("fight:form:strike"),"fight is reached")
	wheel.set_mode(0)
	wheel.layer[ModeWheel.BUILD] = 0
	tool.handle(_mouse(MOUSE_BUTTON_WHEEL_DOWN))
	check(tool.current_mode()=="dissolve","dissolve is reached")
	for id: String in RiftTool.TEMPLATES: check(reached.get("tool-template:"+id,false),"template %s is reached and built" % id)
	for id: String in STOCK: check(reached.has("tool-material:"+id),"material %s is reached" % id)
	for id: String in RiftTool.BUILDS: check(reached.has("tool-build:"+id),"build %s is reached" % id)
	for id: String in RiftTool.FURNISH: check(reached.has("shape:furnish:"+id),"furniture %s is reached" % id)
	check(not tool.dial.blocked(ModeWheel.FURNISH,"crystal_lamp").is_empty() and tool.dial.blocked(ModeWheel.FURNISH,"bed").is_empty(),"a special piece stays locked until its splinter is found")
	# The HUD's lines for the selection.
	var hud := ModeWheelHud.new()
	hud.configure(tool)
	tool.set_action("shape")
	wheel.choose(ModeWheel.TEMPLATE,"wall")
	tool.dial.apply()
	check(hud.status_line().begins_with("Wall") and hud.status_line().contains("hard"),"the status line names what the use button does (%s)" % hud.status_line())
	tool.set_action("dissolve")
	check(hud.status_line().begins_with("Dissolve"),"and the dissolve work")
	tool.set_action("bind")
	check(hud.status_line().contains("A7") and hud.costs().is_empty(),"a locked mode names its phase and charges nothing")
	hud.free()
	_drop(tool)

func _check_leftovers() -> void:
	for action: String in OLD_ACTIONS: check(not InputMap.has_action(action),"the old action %s is gone" % action)
	var old_hud := RiftToolHud.new()
	for method: String in OLD_HUD_METHODS: check(not old_hud.has_method(method),"RiftToolHud.%s is gone" % method)
	old_hud.free()
	var tool := RiftTool.new()
	for member: String in OLD_TOOL_MEMBERS: check(not member in tool,"RiftTool.%s is gone" % member)
	for method: String in OLD_TOOL_METHODS: check(not tool.has_method(method),"RiftTool.%s is gone" % method)
	tool.free()
	for key: int in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_G]:
		var used := false
		for action: StringName in InputMap.get_actions():
			if not str(action).begins_with("ui_") and InputMap.event_is_action(_key(key),action): used = true
		check(not used,"key %s is free" % OS.get_keycode_string(key))
	for element: String in ["nature","earth","water","flame","frost"]:
		for suffix: String in ["","_hd","_sm"]:
			check(not ResourceLoader.exists(OLD_GEMS+"element_"+element+suffix+".png"),"the old gem element_%s%s is gone" % [element,suffix])
	for suffix: String in ["","_hd","_sm","_locked","_locked_hd","_locked_sm"]:
		check(not ResourceLoader.exists(OLD_GEMS+"mode_element"+suffix+".png"),"the old gem triangle mode_element%s is gone" % suffix)
