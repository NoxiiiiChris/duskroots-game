class_name SpellsDevSettingsAdapter
extends RefCounted
## General -> the developer switch that opens the mode Magie before A6
## (user 2026-10-16, Documentation/plan/spells.md §1): with it every spell of
## v1 and every element of the bolt can be cast. It feeds the host's session
## (DuskrootSession.spells_unlocked), which hands it to the authority of each
## world it opens; nothing else reads the setting. The session is created
## after the settings start, so the adapter keeps the last applied value and
## hands it over in bind().

const SETTING := "general/dev_spells"
const TARGET_PROPERTY := &"spells_unlocked"

var _target: Object
var _enabled := false

func label() -> String:
	return DuskrootLocale.t("SET_DEV_SPELLS")

func ids() -> PackedStringArray:
	return PackedStringArray([SETTING])

## The session follows the applied value from now on (and gets it at once).
func bind(target: Object) -> void:
	_target = target
	_push()

func apply(values: Dictionary) -> Error:
	var shown: Variant = SettingsSchema.validate(SETTING,values.get(SETTING))
	if shown==null: return ERR_INVALID_DATA
	_enabled = bool(shown)
	_push()
	return OK

func _push() -> void:
	if is_instance_valid(_target): _target.set(TARGET_PROPERTY,_enabled)
