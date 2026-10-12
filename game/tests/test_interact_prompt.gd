extends SceneTree
## The hint over something the player can use (InteractPrompt, user
## 2026-10-11): it shows the icon of the input bound to `interact`, the one
## the settings show, for the device used last, and nothing written beside
## it; an input without an icon shows its settings label.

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
	InputBindings.install()
	var prompt := InteractPrompt.new()
	root.add_child(prompt)
	prompt.visible = true
	HintLine.device = HintLine.DEVICE_KEYBOARD
	await process_frame
	await process_frame
	var key := "key:%d" % KEY_E
	check(InteractPrompt.input_on(HintLine.DEVICE_KEYBOARD)==key,"on the keyboard the prompt names E (%s)" % InteractPrompt.input_on(HintLine.DEVICE_KEYBOARD))
	check(prompt.icon.visible and prompt.icon.texture==InputIcons.texture(key) and prompt.icon.texture!=null,"it shows the settings' icon of that key")
	check(not prompt.label.visible,"nothing is written beside the icon")
	# A pad button pressed: the prompt follows the device.
	var press := InputEventJoypadButton.new()
	press.button_index = JOY_BUTTON_X
	press.pressed = true
	prompt._input(press)
	await process_frame
	await process_frame
	var button := "joy_button:%d" % JOY_BUTTON_X
	check(HintLine.device==HintLine.DEVICE_PAD and prompt.icon.texture==InputIcons.texture(button) and prompt.icon.texture!=null,"after a pad press it shows the pad's button")
	# A rebinding is followed: the action bound to another pad button.
	InputMap.action_erase_events(InteractPrompt.ACTION)
	var bound := InputEventJoypadButton.new()
	bound.button_index = JOY_BUTTON_Y
	InputMap.action_add_event(InteractPrompt.ACTION,bound)
	await process_frame
	await process_frame
	check(prompt.icon.texture==InputIcons.texture("joy_button:%d" % JOY_BUTTON_Y) and prompt.icon.texture!=null,"a rebinding changes the icon shown")
	# An input the atlas has no icon for: its settings label, no icon.
	prompt.show_input("key:%d" % KEY_F24)
	check(not prompt.icon.visible and prompt.label.visible and prompt.label.text==SettingsSchema.input_label("key:%d" % KEY_F24),"an input without an icon shows its settings label")
	HintLine.device = HintLine.DEVICE_KEYBOARD
	print("INTERACT PROMPT TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
