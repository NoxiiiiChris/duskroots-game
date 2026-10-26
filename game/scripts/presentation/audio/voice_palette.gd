class_name VoicePalette
extends RefCounted
## The figures' syllable voices (Documentation/plan/voice-palette.md §3,
## `game/data/audio/voices.json`, shipped by tools/audio/voice_ship.py): per
## voice its kind (a base voice a player or NPC takes, or the narrator), its
## syllables and an optional soft bed under its speech; and the letter map that
## gives each letter of either language one syllable slot. A voice with a
## missing or bad syllable is left out, said once, so a speaker with an
## unknown voice stays silent (fails closed). Presentation only.

const DATA_PATH := "res://data/audio/voices.json"
const KIND_BASE := "base"
const KIND_NARRATOR := "narrator"
## Letters a..z take slot (index * LETTER_STEP + LETTER_OFFSET) mod the
## voice's syllable count: neighbouring letters land on distant syllables,
## so a word's letters never step through the sheet in order.
const LETTER_STEP := 7
const LETTER_OFFSET := 3
## Letters read as their base letter.
const BASE_LETTERS := {"ä":"a","ö":"o","ü":"u","ß":"s","à":"a","á":"a","â":"a","é":"e","è":"e","ê":"e","ë":"e","í":"i","ì":"i",
	"î":"i","ï":"i","ó":"o","ò":"o","ô":"o","ú":"u","ù":"u","û":"u","ç":"c","ñ":"n"}

static var _shared: VoicePalette
static var _tried := false

var version := 0
## Voice id -> {kind: String, syllables: Array[AudioStream], bed: AudioStream or null}.
var voices := {}

## The palette of the game's files, read once (null when there is none).
static func shared() -> VoicePalette:
	if _tried: return _shared
	_tried = true
	if not FileAccess.file_exists(DATA_PATH):
		push_warning("VoicePalette: %s is missing; every voice is silent" % DATA_PATH)
		return null
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	_shared = from_data(parsed if parsed is Dictionary else {},_load_stream)
	return _shared

## Tests: drop the shared palette so the next shared() reads the files again.
static func forget() -> void:
	_shared = null
	_tried = false

## A palette from `data` (voices.json's shape); `load_stream` turns a res://
## path into an AudioStream or null.
static func from_data(data: Dictionary, load_stream: Callable) -> VoicePalette:
	var palette := VoicePalette.new()
	palette.version = int(data.get("version",0))
	var entries: Variant = data.get("voices",{})
	if not (entries is Dictionary):
		push_warning("VoicePalette: no voices")
		return palette
	for id: Variant in entries:
		var entry: Variant = entries[id]
		var voice := _voice(entry,load_stream)
		var why := _refusal(entry) if voice.is_empty() else ""
		if voice.is_empty(): push_warning("VoicePalette: voice %s left out (%s)" % [id,why if not why.is_empty() else "a syllable or the bed does not load"])
		else: palette.voices[str(id)] = voice
	return palette

static func _voice(entry: Variant, load_stream: Callable) -> Dictionary:
	if not _refusal(entry).is_empty(): return {}
	var syllables: Array[AudioStream] = []
	for path: Variant in entry.syllables:
		var stream: Variant = load_stream.call(str(path))
		if not (stream is AudioStream): return {}
		syllables.append(stream)
	var bed: AudioStream = null
	if entry.has("bed"):
		bed = load_stream.call(str(entry.bed)) as AudioStream
		if bed==null: return {}
	return {"kind":str(entry.kind),"syllables":syllables,"bed":bed}

static func _refusal(entry: Variant) -> String:
	if not (entry is Dictionary): return "not an object"
	if not str(entry.get("kind","")) in [KIND_BASE,KIND_NARRATOR]: return "unknown kind"
	if not (entry.get("syllables") is Array) or (entry.syllables as Array).is_empty(): return "no syllables"
	return ""

static func _load_stream(path: String) -> AudioStream:
	return load(path) as AudioStream if path.begins_with("res://") and ResourceLoader.exists(path) else null

## Whether `voice` can speak.
func has(voice: StringName) -> bool:
	return voices.has(str(voice))

## The syllables of `voice` (empty for an unknown voice).
func syllables(voice: StringName) -> Array[AudioStream]:
	var out: Array[AudioStream] = []
	if has(voice): out.assign(voices[str(voice)].syllables)
	return out

func count(voice: StringName) -> int:
	return (voices[str(voice)].syllables as Array).size() if has(voice) else 0

## The soft bed under the speech of `voice`, or null.
func bed(voice: StringName) -> AudioStream:
	return voices[str(voice)].bed if has(voice) else null

## The voices a player or NPC can take, in the file's order.
func base_voices() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: String in voices:
		if voices[id].kind==KIND_BASE: out.append(StringName(id))
	return out

## The narrator's voice (&"" without one).
func narrator() -> StringName:
	for id: String in voices:
		if voices[id].kind==KIND_NARRATOR: return StringName(id)
	return &""

## The letter `character` stands for (a..z; umlauts, ß and accents as their
## base letter), or "" for a digit, a sign or a space.
static func letter_of(character: String) -> String:
	var lower := character.to_lower()
	lower = BASE_LETTERS.get(lower,lower)
	return lower if lower.length()==1 and lower>="a" and lower<="z" else ""

## The syllable slot of `character` in a voice of `syllable_count`
## syllables, or -1 when it is silent (or the voice has none).
static func slot(character: String, syllable_count: int) -> int:
	var letter := letter_of(character)
	if letter.is_empty() or syllable_count<=0: return -1
	return posmod((letter.unicode_at(0)-"a".unicode_at(0))*LETTER_STEP+LETTER_OFFSET,syllable_count)
