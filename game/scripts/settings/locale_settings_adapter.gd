class_name LocaleSettingsAdapter
extends RefCounted
## General -> menu language through the TranslationServer.

signal language_applied

func label() -> String:
	return "General"

func ids() -> PackedStringArray:
	return SettingsSchema.ids("general")

func apply(values: Dictionary) -> Error:
	var language: Variant = SettingsSchema.validate("general/language",values.get("general/language"))
	if language==null: return ERR_INVALID_DATA
	DuskrootLocale.apply(str(language))
	language_applied.emit()
	return OK
