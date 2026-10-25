class_name SpellText
extends RefCounted
## A spell's numbers inside reader texts (spells improvement plan, package 1;
## user 2026-10-21: combat.json is the one source, the Rissgeflecht's texts
## name a spell's values instead of copying them). A placeholder is "{key}",
## the number of the spell's combat entry in the language's decimals, or
## "{key|one|many}", the number and the word after it ("one" for exactly 1,
## else "many"): "{charge_s|Sekunde|Sekunden}". tools/riftweave/tree_data.py
## checks every placeholder against combat.json when it writes the game's
## copy; a placeholder the spell lacks here leaves the texts unusable (fails
## closed).

## {key} or {key|one|many}.
const PATTERN := "\\{([a-z0-9_]+)(?:\\|([^|{}]*)\\|([^|{}]*))?\\}"
## Decimals shown at most.
const PLACES := 2

static var _pattern: RegEx

## Every text in `spells` (the Rissgeflecht's spell records by id) in each of
## `languages` with its spell's placeholders filled, as a copy; a String naming
## the first placeholder that cannot be filled instead.
static func filled(spells: Dictionary, languages: Array) -> Variant:
	var result := {}
	var missing: Array[String] = []
	for id: String in spells:
		result[id] = _walk(spells[id],SpellBook.spec(id),languages,missing)
		if not missing.is_empty(): return "spell %s names {%s}, which its combat data lacks" % [id,missing[0]]
	return result

## `text` with the placeholders of `spec` filled in `language`, or null when
## one names a number `spec` lacks (or there is no spec).
static func fill(text: String, spec: SpellSpec, language: String) -> Variant:
	var missing: Array[String] = []
	var done := _fill(text,spec,language,missing)
	return done if missing.is_empty() else null

## `value` as the texts show it in `language`: whole numbers without
## decimals, else at most PLACES, with the language's decimal point.
static func number(value: float, language: String) -> String:
	var text := ("%.*f" % [PLACES,value]).rstrip("0").rstrip(".")
	DuskrootLocale.install()
	var point: Variant = DuskrootLocale.table.get("COMMON_DECIMAL_POINT",{})
	return text.replace(".",str(point.get(language,".")) if point is Dictionary else ".")

## `text` filled; the key of a placeholder `spec` lacks goes into `missing`.
static func _fill(text: String, spec: SpellSpec, language: String, missing: Array[String]) -> String:
	if not "{" in text: return text
	if _pattern==null: _pattern = RegEx.create_from_string(PATTERN)
	var out := ""
	var from := 0
	for found: RegExMatch in _pattern.search_all(text):
		var key := found.get_string(1)
		if spec==null or not spec.values.has(key):
			missing.append(key)
			return text
		var value := spec.value(key)
		var shown := number(value,language)
		if not found.get_string(2).is_empty(): shown += " "+(found.get_string(2) if is_equal_approx(value,1.0) else found.get_string(3))
		out += text.substr(from,found.get_start()-from)+shown
		from = found.get_end()
	return out+text.substr(from)

## `value` with every text node (a string per language) filled.
static func _walk(value: Variant, spec: SpellSpec, languages: Array, missing: Array[String]) -> Variant:
	if value is Dictionary:
		var node: Dictionary = value
		if not languages.is_empty() and languages.all(func(language: String) -> bool: return node.get(language) is String):
			var texts := node.duplicate()
			for language: String in languages: texts[language] = _fill(str(node[language]),spec,language,missing)
			return texts
		var copy := {}
		for key: Variant in node: copy[key] = _walk(node[key],spec,languages,missing)
		return copy
	if value is Array:
		return (value as Array).map(func(item: Variant) -> Variant: return _walk(item,spec,languages,missing))
	return value
