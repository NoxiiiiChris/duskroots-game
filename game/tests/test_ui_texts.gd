extends SceneTree
## The UI text table (user decisions 2026-10-14/15), headless:
##   * every key has an English and a German text;
##   * every literal text key in the scripts exists in the table;
##   * German says "Riss" (proper names like Rifthollow stay), the game is
##     "Duskroot", the player level is "LV" / "ST";
##   * English names (items, forms, finds, creatures, keys) are Title Case;
##   * short one-line messages end without a full stop;
##   * decimals and short counts follow the language; the HUD's words are
##     in the table.

const SCRIPTS_ROOT := "res://scripts"
## Text keys start with one of these, then an underscore.
const KEY_PREFIXES := ["ACTION","BASE","BUILD","CHEST","CODEX","COMMON","CREATURE","DELETE","DETAILS","ELEMENT","FIND",
	"FURN","FUSION","HINT","HUD","INPUT","KEYNAME","LOAD","MAT","MENU","MSG","NEW","PAUSE","QUIT","RELOAD","SEED","SET",
	"TOOL","WHEEL","WORLD","WORLDS"]
## Names shown as names: English Title Case.
const NAME_PREFIXES := ["MAT_","BUILD_","FURN_","WHEEL_FORM_","FIND_","CREATURE_","KEYNAME_"]
## Words that stay lower case inside an English title.
const SMALL_WORDS := ["of","the","and","in","on"]
## One-line messages (toasts, status lines).
const MESSAGE_PREFIXES := ["TOOL_","MSG_"]
const RIFT_NAMES := ["Rifthollow"]

var checks := 0
var failures := 0
var table := {}

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	DuskrootLocale.forced = "en"
	DuskrootLocale.apply("en")
	table = DuskrootLocale.table
	check(table.size()>400,"the table loads")
	_check_languages()
	_check_used_keys()
	_check_words()
	_check_numbers()
	DuskrootLocale.forced = "en"
	DuskrootLocale.apply("en")
	print("UI TEXT TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _check_languages() -> void:
	var missing: Array[String] = []
	for key: String in table:
		var entry: Dictionary = table[key]
		if str(entry.get("en","")).is_empty() or str(entry.get("de","")).is_empty(): missing.append(key)
	check(missing.is_empty(),"every key has both languages: %s" % ", ".join(missing))

## Literal keys in the scripts ("MSG_WORLD_FULL"); keys built from a prefix
## ("MAT_"+id) are left to their own tests.
func _check_used_keys() -> void:
	var pattern := RegEx.create_from_string("\"((?:%s)_[A-Z0-9_]*[A-Z0-9])\"" % "|".join(KEY_PREFIXES))
	var unknown: Array[String] = []
	for path: String in _scripts(SCRIPTS_ROOT):
		for found: RegExMatch in pattern.search_all(FileAccess.get_file_as_string(path)):
			var key := found.get_string(1)
			if not table.has(key) and not key in unknown: unknown.append(key)
	check(unknown.is_empty(),"every text key in the scripts is in the table: %s" % ", ".join(unknown))
	for archetype: String in ["moosling","fadenfuchs"]:
		check(table.has("CREATURE_"+archetype.to_upper()),"%s has a creature name" % archetype)
	# English names as in qol.md and the Dämmerkodex (user 2026-09-30, confirmed 2026-10-15).
	check(MobBars.name_of("fadenfuchs")=="THREADFOX" and MobBars.name_of("eisschnepfe")=="FROST SNIPE","the bars show the creatures' English names")

func _check_words() -> void:
	var rift := RegEx.create_from_string("\\bRift\\w*")
	var title_breaks: Array[String] = []
	var full_stops: Array[String] = []
	for key: String in table:
		var entry: Dictionary = table[key]
		for found: RegExMatch in rift.search_all(str(entry.de)):
			check(found.get_string() in RIFT_NAMES,"%s says Riss in German, not %s" % [key,found.get_string()])
		if _starts_with_any(key,NAME_PREFIXES) and not _title_case(str(entry.en)): title_breaks.append(key)
		for language: String in ["en","de"]:
			var text := str(entry[language])
			check(not text.contains("Duskroots"),"%s names the game Duskroot" % key)
			if _starts_with_any(key,MESSAGE_PREFIXES) and text.ends_with(".") and not text.contains(". "): full_stops.append(key)
	check(title_breaks.is_empty(),"English names are Title Case: %s" % ", ".join(title_breaks))
	check(full_stops.is_empty(),"one-line messages end without a full stop: %s" % ", ".join(full_stops))
	check(str(table.HUD_LEVEL.en).begins_with("LV") and str(table.HUD_LEVEL.de).begins_with("ST"),"the player level is LV / ST")
	check(str(table.TOOL_LEVEL.de).contains("Stufe"),"German player level is Stufe")
	check(str(table.TOOL_LEVEL_TAG.de).contains("Ebene"),"height layers stay Ebene")
	for label: String in DuskrootHud.FACING_LABELS.values():
		check(table.has(label),"the compass label %s is in the table" % label)

func _check_numbers() -> void:
	check(DuskrootLocale.decimal(1.5,1)=="1.5" and DuskrootLocale.decimal(0.25,2,true)=="+0.25","English decimals use a point")
	check(DuskrootLocale.short_count(999)=="999" and DuskrootLocale.short_count(1999)=="1k","narrow cells shorten from 1000")
	check(DuskrootLocale.short_count(9999,DuskrootLocale.SHORT_COUNT_WIDE)=="9999"
		and DuskrootLocale.short_count(12345,DuskrootLocale.SHORT_COUNT_WIDE)=="12k","list rows shorten from 10000")
	DuskrootLocale.forced = "de"
	DuskrootLocale.apply("de")
	check(DuskrootLocale.decimal(1.5,1)=="1,5" and DuskrootLocale.decimal(-0.5,2,true)=="-0,50","German decimals use a comma")
	check(DuskrootLocale.t("HUD_FACING_E")=="O" and DuskrootLocale.t("HUD_DAY") % 3=="TAG 03","the HUD's words are German")
	check(DuskrootLocale.t("HUD_PLAYER_PLACEHOLDER")!="","the name line has a placeholder")

func _title_case(text: String) -> bool:
	var words := text.split(" ",false)
	for index: int in words.size():
		var word := words[index]
		if index>0 and word in SMALL_WORDS: continue
		var first := word.substr(0,1)
		if first!=first.to_upper(): return false
	return true

func _starts_with_any(key: String, prefixes: Array) -> bool:
	for prefix: String in prefixes:
		if key.begins_with(prefix): return true
	return false

func _scripts(folder: String) -> Array[String]:
	var result: Array[String] = []
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"): result.append(folder+"/"+file)
	for sub: String in DirAccess.get_directories_at(folder): result.append_array(_scripts(folder+"/"+sub))
	return result
