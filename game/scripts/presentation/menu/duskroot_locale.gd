class_name DuskrootLocale
extends RefCounted
## Menu languages (user decision 2026-09-24: German/English switchable).
## `res://data/localization/ui.json` maps each key to {"en": …, "de": …};
## both languages are registered with the TranslationServer, so menus use
## tr("KEY"). A missing translation falls back to English, then to the key.

const TABLE_PATH := "res://data/localization/ui.json"
const LANGUAGES := ["en","de"]
## Test runners pin English so assertions do not depend on the machine.
static var forced := ""
static var _installed := false
static var table := {}

static func install() -> void:
	if _installed: return
	_installed = true
	var text := FileAccess.get_file_as_string(TABLE_PATH)
	var parsed: Variant = JSON.parse_string(text)
	table = parsed if parsed is Dictionary else {}
	for language: String in LANGUAGES:
		var translation := Translation.new()
		translation.locale = language
		for key: String in table:
			var entry: Dictionary = table[key]
			translation.add_message(key,str(entry.get(language,entry.get("en",key))))
		TranslationServer.add_translation(translation)

## "system" follows the operating system when it is German or English.
static func resolve(setting: String) -> String:
	if forced!="": return forced
	if setting in LANGUAGES: return setting
	var system := OS.get_locale_language()
	return system if system in LANGUAGES else "en"

static func apply(setting: String) -> void:
	install()
	TranslationServer.set_locale(resolve(setting))

static func t(key: String) -> String:
	install()
	return str(TranslationServer.translate(key))
