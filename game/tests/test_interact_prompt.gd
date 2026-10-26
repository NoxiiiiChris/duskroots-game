extends SceneTree
## The hint over something the player can use (InteractPrompt, user
## 2026-10-11): it shows the icon of the input bound to `interact`, the one
## the settings show, for the device used last, and nothing written beside
## it; an input without an icon shows its settings label. Since 2026-10-14:
##   * it stands 1.4 times its old size, each texel a whole number of screen
##     pixels at any zoom, its pop steps too;
##   * on the world's beat it bobs a texel, is pressed (a texel under its
##     rest, darker) for 2 beats in every 16, and pops in when it appears;
##   * its flags stay a look the catalogue holds (GeneratedLooks).
## Since 2026-10-26 the key shows alone again, without the speech bubble of
## 2026-10-24: the things and animals it stands over do not speak.

const OLD_PIXEL_SIZE := 0.03
## A Sprite3D's own pixel size: a key still at it was never placed.
const UNPLACED_PIXEL := 0.01
## Screen pixels per metre of a few zooms (the game's camera), and none.
const ZOOMS: Array[float] = [23.7,37.3,64.0,101.5,0.0]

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
	await _motion(prompt)
	await _alone()
	print("INTERACT PROMPT TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _whole(texel: float, pixels_per_metre: float) -> bool:
	if pixels_per_metre<=0.0: return true
	var pixels := texel*pixels_per_metre
	return pixels>=1.0-0.0001 and is_equal_approx(pixels,roundf(pixels))

func _motion(prompt: InteractPrompt) -> void:
	check(is_equal_approx(InteractPrompt.PIXEL_SIZE,OLD_PIXEL_SIZE*1.4),"the icon stands 1.4 times its old size")
	var uneven: Array[String] = []
	for zoom: float in ZOOMS:
		for share: float in InteractPrompt.POP_STEPS+[1.0]:
			var texel := InteractPrompt.texel_at(share,zoom)
			if not _whole(texel,zoom): uneven.append("%.1f@%.2f" % [zoom,share])
		if zoom>0.0 and absf(InteractPrompt.texel_at(1.0,zoom)-InteractPrompt.PIXEL_SIZE)>0.5/zoom: uneven.append("size@%.1f" % zoom)
	check(uneven.is_empty(),"each texel is a whole number of pixels near its size, the pop's too %s" % [uneven])
	var lifts := {}
	var presses := 0
	var moves_off_beat := false
	for beat in range(InteractPrompt.PRESS_BEATS):
		lifts[InteractPrompt.lift(beat)] = true
		if InteractPrompt.pressed(beat):
			presses += 1
			if InteractPrompt.lift(beat)!=-InteractPrompt.PRESS_DEPTH: moves_off_beat = true
		elif beat%InteractPrompt.BOB_BEATS!=0 and InteractPrompt.lift(beat)!=InteractPrompt.lift(beat-1) and not InteractPrompt.pressed(beat-1): moves_off_beat = true
	check(lifts.size()==3 and lifts.has(1) and lifts.has(0) and lifts.has(-1),"it bobs a texel and is pressed a texel under its rest %s" % [lifts.keys()])
	check(presses==InteractPrompt.PRESS_HOLD and not moves_off_beat,"pressed for %d beats in 16, the bob changes every 4 beats" % presses)
	check(is_equal_approx(InteractPrompt.PRESS_BEATS*PlayerStride.BEAT_S,1.6),"a press every 1.6 s")
	# It pops in when it appears, then stands at its size.
	prompt.visible = false
	prompt.visible = true
	var start := prompt._appeared
	check(absi(start-InteractPrompt.beat_now())<=1,"appearing notes its beat")
	var zoom := 64.0
	var sizes: Array[float] = []
	for since in range(InteractPrompt.POP_STEPS.size()+2):
		prompt.place(start+since,zoom)
		sizes.append(prompt.icon.pixel_size)
	var settled := InteractPrompt.texel_at(1.0,zoom)
	check(sizes[0]<settled and sizes[1]>settled and is_equal_approx(sizes[sizes.size()-1],settled),"it pops in, small, past its size, then at it %s" % [sizes])
	var pressed_beat := start+InteractPrompt.POP_STEPS.size()
	while not InteractPrompt.pressed(pressed_beat): pressed_beat += 1
	prompt.place(pressed_beat,zoom)
	check(prompt.icon.modulate==InteractPrompt.PRESS_SHADE and is_equal_approx(prompt.icon.offset.y,-InteractPrompt.PRESS_DEPTH),"pressed, it is darker and a texel down")
	prompt.place(pressed_beat+1+InteractPrompt.PRESS_HOLD,zoom)
	check(prompt.icon.modulate==Color.WHITE,"and lets go again")
	check(GeneratedLooks.unknown_in(prompt).is_empty(),"its look is one the catalogue holds %s" % [GeneratedLooks.unknown_in(prompt)])
	await process_frame

## No speech bubble round the key, and on its first frame it stands placed.
func _alone() -> void:
	var fresh := InteractPrompt.new()
	root.add_child(fresh)
	fresh.visible = true
	fresh._process(0.0)
	var sprites := fresh.find_children("*","Sprite3D",false,false)
	check(sprites.size()==1 and sprites[0]==fresh.icon,"the key shows alone, no speech bubble round it")
	check(fresh.icon.visible and not is_equal_approx(fresh.icon.pixel_size,UNPLACED_PIXEL),"on its first frame the key already stands placed")
	fresh.queue_free()
	await process_frame
