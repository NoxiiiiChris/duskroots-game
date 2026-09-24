class_name DuskrootSettings
extends Node
## Central application settings state (application-shell contract).
##
## Four distinct snapshots: Default (schema), Saved (last good commit),
## Draft (what the settings UI edits) and Applied (what the adapters run).
## The UI only edits Draft and requests Apply; adapters own every side
## effect. Apply is a transaction: when an adapter fails, the adapters that
## already applied are restored in reverse order and nothing is saved.
## Display changes stay pending behind a timed confirmation; only confirmed
## values are written, so a crash while pending restarts with the old ones.
## Consumers read `applied` (never defaults) and follow `applied_changed`.

signal applied_changed(ids: PackedStringArray)
signal confirmation_changed(seconds_left: float)
signal draft_changed

const CONFIRM_SECONDS := 15.0

var store: SettingsStore
var adapters: Array = []
var default_values := {}
var saved := {}
var draft := {}
var applied := {}
## Messages for the settings UI: load recovery, apply or save failures.
var notices := PackedStringArray()
var last_error := ""
var confirming := false
var _confirm_deadline := 0
var _before_confirm := {}

func _init() -> void:
	name = "Settings"
	# The confirmation countdown must run while the game is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS

## Loads, validates and applies the stored settings. Adapters are applied
## in order; one that rejects a stored value falls back to its defaults.
func start(file_path: String = SettingsStore.DEFAULT_PATH, adapter_list: Array = []) -> void:
	store = SettingsStore.new(file_path)
	adapters = adapter_list
	default_values = SettingsSchema.defaults()
	saved = store.load_values()
	notices = store.issues.duplicate()
	applied = saved.duplicate(true)
	for adapter: Object in adapters:
		if adapter.apply(applied)!=OK:
			for id: String in adapter.ids(): applied[id] = SettingsSchema._copy(default_values[id])
			adapter.apply(applied)
			notices.append("Some %s settings could not be applied; defaults are active." % adapter.label())
	draft = applied.duplicate(true)

func value(id: String) -> Variant:
	return applied.get(id)

func draft_value(id: String) -> Variant:
	return draft.get(id)

## Edits Draft only. Returns false for invalid values (Draft unchanged).
func set_draft(id: String, new_value: Variant) -> bool:
	var clean: Variant = SettingsSchema.validate(id,new_value)
	if clean==null: return false
	draft[id] = clean
	draft_changed.emit()
	return true

## Rebinds one slot in Draft. Another action already using the input gives
## up that input in its matching slot (swap), so bindings stay unique.
func bind_draft(action_id: String, slot: int, input: String) -> bool:
	if not action_id in SettingsSchema.ids("controls") or slot<0 or slot>=SettingsSchema.SLOTS: return false
	if input!="" and (not SettingsSchema.valid_input(input) or input in SettingsSchema.RESERVED): return false
	var slots: Array = draft[action_id].duplicate()
	var previous: String = slots[slot]
	for other: String in SettingsSchema.conflicts(draft,input,action_id):
		var theirs: Array = draft[other].duplicate()
		theirs[theirs.find(input)] = previous
		if SettingsSchema.valid_binding(theirs)==null: return false
		draft[other] = theirs
	if input in slots: slots[slots.find(input)] = previous
	slots[slot] = input
	if SettingsSchema.valid_binding(slots)==null: return false
	draft[action_id] = slots
	draft_changed.emit()
	return true

func dirty() -> bool:
	return changed_ids().size()>0

func changed_ids() -> PackedStringArray:
	var result := PackedStringArray()
	for id: String in SettingsSchema.ids():
		if draft.get(id)!=applied.get(id): result.append(id)
	return result

## Defaults for one category (or all) into Draft; nothing is applied yet.
func reset_draft(category: String = "") -> void:
	for id: String in SettingsSchema.ids(category): draft[id] = SettingsSchema._copy(default_values[id])
	draft_changed.emit()

func reset_action(action_id: String) -> void:
	if not action_id in SettingsSchema.ids("controls"): return
	var default: Array = default_values[action_id]
	for slot in range(default.size()):
		if default[slot]!="": bind_draft(action_id,slot,default[slot])
	draft_changed.emit()

## Throws away Draft edits.
func cancel_draft() -> void:
	draft = applied.duplicate(true)
	draft_changed.emit()

## Applies Draft. Returns {ok, confirm, error}. With `confirm` the change
## waits for confirm_pending()/revert_pending() (or the timeout).
func apply_draft() -> Dictionary:
	if confirming: return {"ok":false,"confirm":true,"error":"Confirm or revert the display change first."}
	var sanitized: Array = SettingsSchema.sanitize(draft)
	if not sanitized[1].is_empty():
		last_error = "Some values are invalid: "+", ".join(sanitized[1])
		return {"ok":false,"confirm":false,"error":last_error}
	var changed := changed_ids()
	if changed.is_empty(): return {"ok":true,"confirm":false,"error":""}
	var previous := applied.duplicate(true)
	var failure := _run_adapters(draft,previous,changed)
	if failure!="":
		last_error = failure
		return {"ok":false,"confirm":false,"error":failure}
	applied = draft.duplicate(true)
	applied_changed.emit(changed)
	for id: String in changed:
		if SettingsSchema.requires_confirmation(id):
			confirming = true
			_before_confirm = previous
			_confirm_deadline = Time.get_ticks_msec()+int(CONFIRM_SECONDS*1000.0)
			confirmation_changed.emit(CONFIRM_SECONDS)
			return {"ok":true,"confirm":true,"error":""}
	return _commit()

func confirm_pending() -> Dictionary:
	if not confirming: return {"ok":false,"confirm":false,"error":"Nothing to confirm."}
	confirming = false
	_before_confirm = {}
	confirmation_changed.emit(-1.0)
	return _commit()

## Timeout, cancel or failure: restore the values from before the change.
func revert_pending() -> void:
	if not confirming: return
	confirming = false
	var target := _before_confirm
	_before_confirm = {}
	var changed := PackedStringArray()
	for id: String in SettingsSchema.ids():
		if applied.get(id)!=target.get(id): changed.append(id)
	var failure := _run_adapters(target,applied,changed)
	if failure!="":
		# Last resort: the defaults for the affected adapters.
		for id: String in changed: target[id] = SettingsSchema._copy(default_values[id])
		_run_adapters(target,applied,changed)
		notices.append("The previous display could not be restored; safe defaults are active.")
	applied = target.duplicate(true)
	draft = applied.duplicate(true)
	applied_changed.emit(changed)
	confirmation_changed.emit(-1.0)
	draft_changed.emit()

func seconds_left() -> float:
	return maxf(0.0,float(_confirm_deadline-Time.get_ticks_msec())/1000.0) if confirming else -1.0

func _process(_delta: float) -> void:
	if not confirming: return
	var left := seconds_left()
	confirmation_changed.emit(left)
	if left<=0.0: revert_pending()

func _commit() -> Dictionary:
	var error := store.save_values(applied)
	if error!=OK:
		last_error = "Settings are active but could not be saved (%s)." % error_string(error)
		return {"ok":false,"confirm":false,"error":last_error,"applied":true}
	saved = applied.duplicate(true)
	last_error = ""
	return {"ok":true,"confirm":false,"error":""}

## Applies `target` through every adapter touched by `changed`; on failure
## restores `previous` on the adapters already run, newest first.
func _run_adapters(target: Dictionary, previous: Dictionary, changed: PackedStringArray) -> String:
	var done: Array = []
	for adapter: Object in adapters:
		var touched := false
		for id: String in adapter.ids():
			if id in changed: touched = true
		if not touched: continue
		var error: Error = adapter.apply(target)
		if error!=OK:
			done.append(adapter)
			done.reverse()
			for undo: Object in done: undo.apply(previous)
			return "%s settings could not be applied (%s); nothing was changed." % [adapter.label(),error_string(error)]
		done.append(adapter)
	return ""
