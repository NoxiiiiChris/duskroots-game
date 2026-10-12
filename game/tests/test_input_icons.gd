extends SceneTree
## Input icons and the hint line (A4.95), headless:
##   * every default binding (keys, Ctrl, mouse buttons, and per pad family the
##     buttons, triggers and sticks) has an icon in both styles and all four
##     variants; regions lie inside the atlas, are one cell high and differ
##     per variant; the atlases share one size; icons are cached;
##   * an input without an icon gives null and node() the text cap;
##   * pad families from joypad names, events and InputMap actions as binding
##     strings, the index validation;
##   * the hint line: presets, keyboard and pad sets, the device switch.

const VARIANTS := [InputIcons.VARIANT_NORMAL,InputIcons.VARIANT_FOCUS,InputIcons.VARIANT_PRESSED,InputIcons.VARIANT_LOCKED]
const PADS := [InputIcons.PAD_XBOX,InputIcons.PAD_PLAYSTATION,InputIcons.PAD_SWITCH]
const STICKS := [InputIcons.STICK_LEFT,InputIcons.STICK_RIGHT]
## A key the atlas has no icon for.
const NO_ICON_KEY := KEY_KP_5
const GOOD_INDEX := "{\"cell\":16,\"slot\":32,\"variants\":[\"normal\",\"focus\"],\"icons\":{\"key:1\":{\"x\":0,\"y\":0,\"w\":16},\"mouse:4\":{\"x\":64,\"y\":16,\"w\":32}}}"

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
	_check_defaults()
	_check_atlas()
	_check_missing()
	_check_pads_and_events()
	_check_actions()
	_check_index()
	_check_hint_line()
	print("INPUT ICON TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

# --- icons ---------------------------------------------------------------

## Problems of one input in both styles and all four variants (empty: fine).
func _problems(input: String, pad: String) -> PackedStringArray:
	var problems := PackedStringArray()
	for style: String in InputIcons.STYLES:
		var sheet := InputIcons.atlas(style)
		var seen: Array[Rect2] = []
		for variant: String in VARIANTS:
			var icon := InputIcons.texture(input,style,variant,pad) as AtlasTexture
			if icon==null:
				problems.append("%s/%s has no icon" % [style,variant])
				continue
			var region := icon.region
			if icon.atlas!=sheet: problems.append("%s/%s uses another atlas" % [style,variant])
			if not Rect2(Vector2.ZERO,sheet.get_size()).encloses(region): problems.append("%s/%s lies outside the atlas" % [style,variant])
			if int(region.size.y)!=InputIcons.cell(): problems.append("%s/%s is not one cell high" % [style,variant])
			if region in seen: problems.append("%s/%s repeats a region" % [style,variant])
			seen.append(region)
	return problems

func _check_icon(input: String, pad: String = "") -> void:
	var problems := _problems(input,pad)
	check(problems.is_empty(),"%s %s: %s" % [pad,input,", ".join(problems)])

func _check_defaults() -> void:
	var keyboard := {}
	for action: String in InputBindings.BINDINGS:
		for key: int in InputBindings.BINDINGS[action]: keyboard["key:%d" % key] = true
	keyboard["key:%d" % KEY_CTRL] = true
	for action: String in InputBindings.CTRL_BINDINGS:
		for key: int in InputBindings.CTRL_BINDINGS[action]: keyboard["key:%d" % key] = true
	for action: String in InputBindings.MOUSE_BINDINGS:
		for button: int in InputBindings.MOUSE_BINDINGS[action]: keyboard["mouse:%d" % button] = true
	check(keyboard.size()>20,"the default keyboard and mouse bindings are collected")
	for input: String in keyboard: _check_icon(input)
	var pad_inputs := {}
	for action: String in InputBindings.JOY_BUTTONS:
		for button: int in InputBindings.JOY_BUTTONS[action]: pad_inputs["joy_button:%d" % button] = true
	for axis: int in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]: pad_inputs["joy_axis:%d" % axis] = true
	for stick: String in STICKS: pad_inputs[stick] = true
	for pad: String in PADS:
		for input: String in pad_inputs: _check_icon(input,pad)
	# Stick presses and sticks are shared by every family.
	check(InputIcons.texture("joy_button:%d" % JOY_BUTTON_LEFT_STICK,InputIcons.STYLE_RUNE_STONE,"normal",InputIcons.PAD_XBOX)==InputIcons.texture("joy_button:%d" % JOY_BUTTON_LEFT_STICK,InputIcons.STYLE_RUNE_STONE,"normal",InputIcons.PAD_SWITCH),"stick presses are one icon for all families")
	check(InputIcons.texture("joy_button:0",InputIcons.STYLE_RUNE_STONE,"normal",InputIcons.PAD_XBOX)!=InputIcons.texture("joy_button:0",InputIcons.STYLE_RUNE_STONE,"normal",InputIcons.PAD_PLAYSTATION),"face buttons differ per family")
	check(InputIcons.has("joy_button:0",InputIcons.PAD_SWITCH) and InputIcons.has("key:65") and not InputIcons.has("joy_button:%d" % JOY_BUTTON_GUIDE),"has() follows the index")

func _check_atlas() -> void:
	var rune := InputIcons.atlas(InputIcons.STYLE_RUNE_STONE)
	var ink := InputIcons.atlas(InputIcons.STYLE_INK)
	check(rune!=null and ink!=null,"both atlases load")
	check(rune!=null and ink!=null and rune.get_size()==ink.get_size(),"both atlases have the same size")
	check(InputIcons.atlas("nonsense")==null,"an unknown style has no atlas")
	var first := InputIcons.texture("key:65")
	check(first!=null and first==InputIcons.texture("key:65",InputIcons.STYLE_RUNE_STONE,"normal",""),"the same arguments give the cached texture")
	check(first!=InputIcons.texture("key:65",InputIcons.STYLE_INK),"another style is another texture")
	check(first!=InputIcons.texture("key:65",InputIcons.STYLE_RUNE_STONE,"focus"),"another variant is another texture")
	check(InputIcons.texture("key:65",InputIcons.STYLE_RUNE_STONE,"nonsense")==null,"an unknown variant has no icon")
	check(InputIcons.texture("key:65","nonsense")==null,"an unknown style has no icon")
	# Every icon of the index resolves (the index is read independently here).
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(InputIcons.FOLDER+InputIcons.INDEX_FILE))
	check(typeof(parsed)==TYPE_DICTIONARY and int(parsed["cell"])==InputIcons.cell(),"the cell size comes from the index")
	var missing := PackedStringArray()
	for id: String in parsed["icons"]:
		var parts := id.split("/")
		for style: String in InputIcons.STYLES:
			if InputIcons.texture(parts[parts.size()-1],style,"normal",parts[0] if parts.size()>1 else "")==null: missing.append("%s/%s" % [style,id])
	check(missing.is_empty(),"every index entry resolves: "+", ".join(missing))
	# node(): a pixel-exact TextureRect.
	var rect := InputIcons.node("key:65",InputIcons.STYLE_RUNE_STONE,"normal","",2) as TextureRect
	check(rect!=null and rect.texture==first and rect.custom_minimum_size==first.get_size()*2.0,"node() shows the icon at the requested scale")
	check(rect!=null and rect.texture_filter==CanvasItem.TEXTURE_FILTER_NEAREST and rect.mouse_filter==Control.MOUSE_FILTER_IGNORE,"the icon is nearest filtered and ignores the mouse")
	if rect!=null: rect.free()

func _check_missing() -> void:
	var input := "key:%d" % NO_ICON_KEY
	check(InputIcons.texture(input)==null and not InputIcons.has(input),"a key without an icon gives null")
	for style: String in InputIcons.STYLES:
		var cap := InputIcons.node(input,style)
		check(not cap is TextureRect and cap is PanelContainer,"%s: node() gives the text cap" % style)
		var labels := cap.find_children("*","Label",true,false)
		check(labels.size()==1 and (labels[0] as Label).text!="","%s: the cap carries a label" % style)
		var colours: Dictionary = InputIcons.CAP_COLOURS[style]
		check((cap.get_theme_stylebox("panel") as StyleBoxFlat).bg_color==colours["outline"],"%s: the cap is framed in the outline colour" % style)
		check(labels.size()==1 and (labels[0] as Label).get_theme_color("font_color")==colours["text"],"%s: the cap text has the style's colour" % style)
		cap.free()
	var named := InputIcons.cap("Tab",InputIcons.STYLE_INK)
	var named_labels := named.find_children("*","Label",true,false)
	check(named_labels.size()==1 and (named_labels[0] as Label).text=="Tab","cap() shows the given text")
	named.free()
	check(InputIcons.texture("")==null and InputIcons.texture("joy_button:%d" % JOY_BUTTON_GUIDE,InputIcons.STYLE_RUNE_STONE,"normal",InputIcons.PAD_XBOX)==null,"empty and unknown pad inputs give null")

func _check_pads_and_events() -> void:
	var families := {
		"Xbox Series Controller":InputIcons.PAD_XBOX,
		"PS5 Controller":InputIcons.PAD_PLAYSTATION,
		"DualSense Wireless Controller":InputIcons.PAD_PLAYSTATION,
		"PS4 Controller":InputIcons.PAD_PLAYSTATION,
		"Nintendo Switch Pro Controller":InputIcons.PAD_SWITCH,
		"Joy-Con (L)":InputIcons.PAD_SWITCH,
		"Some Unknown Gamepad":InputIcons.PAD_XBOX,
		"":InputIcons.PAD_XBOX,
	}
	for joy_name: String in families: check(InputIcons.pad_family(joy_name)==families[joy_name],"pad family of '%s'" % joy_name)
	check(InputIcons.connected_pad() in PADS,"connected_pad() names a family")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_A
	check(InputIcons.input_of_event(key)=="key:%d" % KEY_A,"a key event is a key binding")
	var label_key := InputEventKey.new()
	label_key.keycode = KEY_Z
	check(InputIcons.input_of_event(label_key)=="key:%d" % KEY_Z,"a key event without a physical code uses its keycode")
	check(InputIcons.input_of_event(InputEventKey.new())=="","an empty key event has no binding")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	check(InputIcons.input_of_event(click)=="mouse:%d" % MOUSE_BUTTON_RIGHT,"a mouse button event is a mouse binding")
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_X
	check(InputIcons.input_of_event(button)=="joy_button:%d" % JOY_BUTTON_X,"a pad button event is a pad button binding")
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_RIGHT
	check(InputIcons.input_of_event(trigger)=="joy_axis:%d" % JOY_AXIS_TRIGGER_RIGHT,"a trigger motion is an axis binding")
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_Y
	check(InputIcons.input_of_event(stick)==InputIcons.STICK_LEFT,"a left stick motion is the left stick")
	stick.axis = JOY_AXIS_RIGHT_X
	check(InputIcons.input_of_event(stick)==InputIcons.STICK_RIGHT,"a right stick motion is the right stick")
	check(InputIcons.input_of_event(InputEventMouseMotion.new())=="","a mouse motion has no binding")

func _check_actions() -> void:
	var jump_keys := InputIcons.action_inputs("jump",false)
	var jump_pad := InputIcons.action_inputs("jump",true)
	check("key:%d" % KEY_SPACE in jump_keys and jump_keys.size()==1,"jump on the keyboard is Space")
	check("joy_button:%d" % JOY_BUTTON_A in jump_pad and jump_pad.size()==1,"jump on the pad is A")
	check(InputIcons.action_inputs("move_left",false)==["key:%d" % KEY_A,"key:%d" % KEY_LEFT],"actions keep the InputMap order")
	check(InputIcons.action_inputs("move_left",true)==[InputIcons.STICK_LEFT],"a stick direction is the stick")
	check(InputIcons.action_inputs("tool_use",true)==["joy_axis:%d" % JOY_AXIS_TRIGGER_RIGHT],"the rift tool uses the right trigger")
	check(InputIcons.action_inputs("tool_use",false)==["mouse:%d" % MOUSE_BUTTON_LEFT],"the rift tool uses the left mouse button")
	check(InputIcons.action_inputs("tool_undo",false)==["key:%d" % KEY_Z],"Ctrl and Cmd variants of undo are one binding")
	check(InputIcons.action_inputs("no_such_action",false).is_empty(),"an unknown action has no inputs")
	# Everything the game binds by default has an icon.
	var unbound := PackedStringArray()
	for action: String in InputBindings.BINDINGS.keys()+InputBindings.CTRL_BINDINGS.keys()+InputBindings.MOUSE_BINDINGS.keys():
		for input: String in InputIcons.action_inputs(action,false):
			if not InputIcons.has(input): unbound.append(action+" "+input)
	for action: String in InputBindings.JOY_AXES.keys()+InputBindings.JOY_BUTTONS.keys():
		for input: String in InputIcons.action_inputs(action,true):
			if not InputIcons.has(input,InputIcons.PAD_PLAYSTATION): unbound.append(action+" "+input)
	check(unbound.is_empty(),"every InputMap default has an icon: "+", ".join(unbound))

func _check_index() -> void:
	var parsed := InputIcons.parse_index(GOOD_INDEX)
	check(not parsed.is_empty() and parsed["cell"]==16 and parsed["slot"]==32 and parsed["variants"]==["normal","focus"],"a well-formed index is read")
	check(not parsed.is_empty() and parsed["icons"]["mouse:4"]==Rect2i(64,16,32,16),"an icon region is x, y, w by one cell")
	var bad := {
		"empty text":"",
		"not an object":"[1,2]",
		"no icons":"{\"cell\":16,\"slot\":32,\"variants\":[\"normal\"],\"icons\":{}}",
		"no variants":"{\"cell\":16,\"slot\":32,\"variants\":[],\"icons\":{\"key:1\":{\"x\":0,\"y\":0,\"w\":16}}}",
		"duplicate variant":GOOD_INDEX.replace("\"focus\"","\"normal\""),
		"cell as text":GOOD_INDEX.replace("\"cell\":16","\"cell\":\"16\""),
		"zero cell":GOOD_INDEX.replace("\"cell\":16","\"cell\":0"),
		"negative slot":GOOD_INDEX.replace("\"slot\":32","\"slot\":-32"),
		"fractional x":GOOD_INDEX.replace("\"x\":64","\"x\":64.5"),
		"negative y":GOOD_INDEX.replace("\"y\":16","\"y\":-16"),
		"zero width":GOOD_INDEX.replace("\"w\":32","\"w\":0"),
		"text coordinate":GOOD_INDEX.replace("\"x\":0","\"x\":\"0\""),
		"icon is not an object":GOOD_INDEX.replace("{\"x\":0,\"y\":0,\"w\":16}","7"),
		"variant is not text":GOOD_INDEX.replace("\"focus\"","3"),
	}
	for reason: String in bad: check(InputIcons.parse_index(bad[reason]).is_empty(),"index refused: "+reason)

# --- hint line -------------------------------------------------------------

func _check_hint_line() -> void:
	var presets := {"menu":HintLine.menu(),"back":HintLine.back(),"pause":HintLine.pause(),"worlds":HintLine.worlds(),"loading":HintLine.loading(),"settings":HintLine.settings()}
	for preset: String in presets:
		var items: Array = presets[preset]
		check(not items.is_empty() and items.all(func(entry: Dictionary) -> bool: return str(entry["text"])!="" and not str(entry["text"]).begins_with("HINT_")),"preset %s has translated words" % preset)
	check(HintLine.menu()[0]["text"]=="choose" and HintLine.pause()[1]["text"]=="continue" and HintLine.worlds()[1]["text"]=="delete","the preset words come from ui.json")
	DuskrootLocale.forced = "de"
	DuskrootLocale.apply("de")
	check(HintLine.menu()[0]["text"]=="wählen" and HintLine.pause()[1]["text"]=="weiterspielen","the preset words follow the language")
	DuskrootLocale.forced = "en"
	DuskrootLocale.apply("en")
	var enter := "key:%d" % KEY_ENTER
	var delete := "key:%d" % KEY_DELETE
	var escape := "key:%d" % KEY_ESCAPE
	var accept := "joy_button:%d" % JOY_BUTTON_A
	var cancel := "joy_button:%d" % JOY_BUTTON_B
	HintLine.device = HintLine.DEVICE_KEYBOARD
	var line := HintLine.new(HintLine.worlds())
	root.add_child(line)
	check(line.shown_inputs()==[enter,delete,escape],"worlds on the keyboard shows Enter, Delete and Esc")
	check(line.get_child_count()==5,"three items are joined by two separators")
	HintLine.device = HintLine.DEVICE_PAD
	line.rebuild()
	check(line.shown_inputs()==[accept,cancel],"worlds on the pad shows A and B and leaves delete out")
	check(line.get_child_count()==3,"the item without a pad input takes its separator with it")
	HintLine.device = HintLine.DEVICE_KEYBOARD
	line.rebuild()
	check(line.shown_inputs()==[enter,delete,escape],"switching back shows the keyboard set again")
	check(HintLine.inputs_for(["change"],HintLine.DEVICE_KEYBOARD)==["key:%d" % KEY_LEFT,"key:%d" % KEY_RIGHT],"change is Left and Right")
	check(HintLine.inputs_for(["up_down"],HintLine.DEVICE_PAD)==["joy_button:%d" % JOY_BUTTON_DPAD_UP,"joy_button:%d" % JOY_BUTTON_DPAD_DOWN],"up and down are the d-pad on the pad")
	check(HintLine.inputs_for(["delete"],HintLine.DEVICE_PAD).is_empty() and HintLine.inputs_for(["accept"],"nonsense").is_empty(),"no input where the device has none")
	# Each preset builds, on both devices.
	for preset: String in presets:
		for device_name: String in [HintLine.DEVICE_KEYBOARD,HintLine.DEVICE_PAD]:
			HintLine.device = device_name
			var preset_line := HintLine.new(presets[preset])
			root.add_child(preset_line)
			check(not preset_line.shown_inputs().is_empty(),"%s shows inputs on %s" % [preset,device_name])
			preset_line.free()
	HintLine.device = HintLine.DEVICE_KEYBOARD
	line.rebuild()
	var settings_line := HintLine.new(HintLine.settings())
	root.add_child(settings_line)
	check(settings_line.shown_inputs()==["key:%d" % KEY_LEFT,"key:%d" % KEY_RIGHT,enter,escape],"settings shows the arrows, Enter and Esc")
	var back_line := HintLine.new(HintLine.back())
	root.add_child(back_line)
	check(back_line.shown_inputs()==[enter,escape] and back_line.get_child_count()==1,"back joins Enter and Esc in one item")
	# The device follows what the player uses.
	var press := InputEventKey.new()
	press.pressed = true
	press.physical_keycode = KEY_A
	var release := InputEventKey.new()
	release.physical_keycode = KEY_A
	var click := InputEventMouseButton.new()
	click.pressed = true
	var pad_press := InputEventJoypadButton.new()
	pad_press.pressed = true
	var weak := InputEventJoypadMotion.new()
	weak.axis_value = HintLine.PAD_MOTION_THRESHOLD*0.5
	var strong := InputEventJoypadMotion.new()
	strong.axis_value = -1.0
	check(HintLine.device_of_event(press)==HintLine.DEVICE_KEYBOARD and HintLine.device_of_event(click)==HintLine.DEVICE_KEYBOARD,"a key or mouse press means keyboard")
	check(HintLine.device_of_event(release)=="" and HintLine.device_of_event(InputEventMouseMotion.new())=="","a release and a mouse move say nothing")
	check(HintLine.device_of_event(pad_press)==HintLine.DEVICE_PAD and HintLine.device_of_event(strong)==HintLine.DEVICE_PAD,"a pad press or a strong motion means pad")
	check(HintLine.device_of_event(weak)=="","a weak stick motion is drift")
	root.push_input(pad_press)
	check(HintLine.device==HintLine.DEVICE_PAD,"a pad press switches the device")
	check(line.shown_inputs()==[accept,cancel] and settings_line.shown_inputs().size()==4 and settings_line.shown_inputs()[0]=="joy_button:%d" % JOY_BUTTON_DPAD_LEFT,"every line in the tree follows the switch")
	root.push_input(press)
	check(HintLine.device==HintLine.DEVICE_KEYBOARD and line.shown_inputs()==[enter,delete,escape],"a key press switches back")
	# MenuLayout puts the line on the bottom edge.
	var holder := Control.new()
	root.add_child(holder)
	var placed := MenuLayout.hints(holder,HintLine.menu())
	check(placed.name=="Hints" and placed.get_parent()==holder and placed.anchor_top==1.0 and placed.anchor_bottom==1.0 and placed.offset_bottom==-MenuLayout.HINT_MARGIN,"MenuLayout.hints anchors the line to the bottom edge")
	check(placed.mouse_filter==Control.MOUSE_FILTER_IGNORE and placed.is_in_group(HintLine.GROUP),"the line ignores the mouse and joins the group")
	holder.free()
	line.free()
	settings_line.free()
	back_line.free()
	HintLine.device = HintLine.DEVICE_KEYBOARD
