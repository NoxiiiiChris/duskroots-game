class_name LocaleSettingsAdapter
extends RefCounted
## General -> menu language through the TranslationServer. (The other general
## setting, the damage numbers, has its own adapter.)

signal language_applied

func label() -> String:
	return DuskrootLocale.t("SET_TAB_GENERAL")

func ids() -> PackedStringArray:
	return PackedStringArray(["general/language"])

func apply(values: Dictionary) -> Error:
	var language: Variant = SettingsSchema.validate("general/language",values.get("general/language"))
	if language==null: return ERR_INVALID_DATA
	DuskrootLocale.apply(str(language))
	language_applied.emit()
	return OK
