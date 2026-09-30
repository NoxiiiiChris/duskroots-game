class_name MenuOption
extends MenuEntry
## Floating value switcher: "‹ value ›". Left/right (keys, d-pad, stick)
## step through the values; a click steps forward. No popup lists, so every
## option works the same with keyboard, controller and mouse.

signal value_changed(index: int)

var labels: Array = []
var index := 0

func _init(values: Array = [], selected: int = 0, size: int = MenuStyle.SMALL_SIZE+1) -> void:
	super._init("",size)
	press_sound = &""
	labels = values
	index = clampi(selected,0,maxi(0,labels.size()-1))
	alignment = HORIZONTAL_ALIGNMENT_CENTER
	custom_minimum_size.x = 220
	pressed.connect(func() -> void: step(1))
	_refresh()

func step(direction: int) -> void:
	if disabled or labels.size()<2: return
	index = posmod(index+direction,labels.size())
	_refresh()
	_sfx(&"sfx_ui_slider")
	value_changed.emit(index)

func _refresh() -> void:
	text = "‹   %s   ›" % str(labels[index]) if not labels.is_empty() else ""

func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left"):
		step(-1)
		accept_event()
	elif event.is_action_pressed("ui_right"):
		step(1)
		accept_event()
