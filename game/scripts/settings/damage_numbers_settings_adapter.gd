class_name DamageNumbersSettingsAdapter
extends RefCounted
## General -> the damage numbers over the figures (the `enabled` switch of the
## DamageNumbers presenter). The presenter is created after the settings start,
## so the adapter keeps the last applied value and hands it over in bind().

const SETTING := "general/damage_numbers"
const TARGET_PROPERTY := &"enabled"

var _target: Object
var _enabled := true

func label() -> String:
	return DuskrootLocale.t("SET_DAMAGE_NUMBERS")

func ids() -> PackedStringArray:
	return PackedStringArray([SETTING])

## The presenter follows the applied value from now on (and gets it at once).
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
