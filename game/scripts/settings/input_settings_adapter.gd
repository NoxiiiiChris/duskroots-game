class_name InputSettingsAdapter
extends RefCounted
## Controls -> InputMap. Replaces only the keyboard and mouse-button events of
## the rebindable actions; controller events and every other action stay as
## installed. Held actions are released so a rebind never leaves stuck input.

const MOVE_ACTIONS := ["move_left","move_right","move_up","move_down"]

func label() -> String:
	return DuskrootLocale.t("SET_TAB_CONTROLS")

func ids() -> PackedStringArray:
	return SettingsSchema.ids("controls")

func apply(values: Dictionary) -> Error:
	for action: String in SettingsSchema.REBINDABLE:
		if not InputMap.has_action(action): return ERR_DOES_NOT_EXIST
		if SettingsSchema.validate("controls/"+action,values.get("controls/"+action))==null: return ERR_INVALID_DATA
	var deadzone: Variant = SettingsSchema.validate("controls/stick_deadzone",values.get("controls/stick_deadzone"))
	if deadzone==null: return ERR_INVALID_DATA
	for action: String in SettingsSchema.REBINDABLE:
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventKey or event is InputEventMouseButton: InputMap.action_erase_event(action,event)
		for slot: String in values["controls/"+action]:
			if slot!="": InputMap.action_add_event(action,SettingsSchema.event_from_input(slot))
		Input.action_release(action)
	for action: String in MOVE_ACTIONS: InputMap.action_set_deadzone(action,float(deadzone))
	return OK
