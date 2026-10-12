class_name SaveMessages
extends RefCounted
## The texts of the save system's answers (player simulation plan, P8): the
## save boundary returns codes, this side translates them. A code's text is
## the locale entry "MSG_" + code; the few with a detail are listed here.

## Codes whose text is a format taking the detail.
const FORMATTED: Array[String] = ["SAVE_DONE"]
## Codes whose text is followed by the detail (an engine error's name).
const SUFFIXED: Array[String] = ["SAVE_DIR","SAVE_COMMIT"]
## Codes that are not their own locale key.
const KEYS := {"INCOMPATIBLE_SCHEMA":"MSG_SAVE_SCHEMA"}

## The text of a save system answer ({ok, code, detail}).
static func text(response: Dictionary) -> String:
	var code := str(response.get("code",""))
	if code.is_empty(): return str(response.get("message",""))
	var line := DuskrootLocale.t(str(KEYS.get(code,"MSG_"+code)))
	if code in FORMATTED or KEYS.has(code): return line % response.get("detail",0)
	if code in SUFFIXED: return line+str(response.get("detail",""))
	return line
