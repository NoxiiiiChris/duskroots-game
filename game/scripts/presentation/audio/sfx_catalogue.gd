class_name SfxCatalogue
extends RefCounted
## Runtime view of game/data/audio/sfx_catalogue.json (written by
## tools/audio/import_sfx.py from Documentation/audio/sfx-master-plan.md).
## Builds one stream per event lazily: an AudioStreamRandomizer over all
## takes with the category's pitch and volume jitter, or the looping take for
## loops. Loaded through the resource system so exported builds on every
## platform read it the same way.

const PATH := "res://data/audio/sfx_catalogue.json"

## Per category (the id part after "sfx_"): base gain in dB against the
## normalised takes, pitch jitter (max frequency multiplier) and volume
## jitter in dB. Takes are peak-normalised to -1 dBFS, so quiet categories
## (footsteps, UI) are lowered here.
const CATEGORY_MIX := {
	"step": {"gain_db": -14.0, "pitch": 1.06, "volume": 1.5},
	"act": {"gain_db": -7.0, "pitch": 1.05, "volume": 1.5},
	"rift": {"gain_db": -7.0, "pitch": 1.04, "volume": 1.0},
	"fus": {"gain_db": -9.0, "pitch": 1.02, "volume": 1.0},
	"bld": {"gain_db": -7.0, "pitch": 1.05, "volume": 1.5},
	"cft": {"gain_db": -8.0, "pitch": 1.04, "volume": 1.0},
	"ui": {"gain_db": -12.0, "pitch": 1.02, "volume": 0.5},
	"codex": {"gain_db": -9.0, "pitch": 1.02, "volume": 0.5},
	"map": {"gain_db": -9.0, "pitch": 1.02, "volume": 0.5},
	"note": {"gain_db": -8.0, "pitch": 1.0, "volume": 0.0},
	"ply": {"gain_db": -6.0, "pitch": 1.03, "volume": 1.0},
	"vox": {"gain_db": -9.0, "pitch": 1.06, "volume": 1.0},
	"cr": {"gain_db": -7.0, "pitch": 1.06, "volume": 1.5},
	"mys": {"gain_db": -8.0, "pitch": 1.0, "volume": 1.0},
	"wx": {"gain_db": -5.0, "pitch": 1.03, "volume": 1.0},
	"amb": {"gain_db": 0.0, "pitch": 1.0, "volume": 0.0},
	"cave": {"gain_db": -4.0, "pitch": 1.03, "volume": 1.0},
	"prop": {"gain_db": -11.0, "pitch": 1.07, "volume": 2.0},
	"spl": {"gain_db": -7.0, "pitch": 1.04, "volume": 1.0},
}
const DEFAULT_MIX := {"gain_db": -8.0, "pitch": 1.03, "volume": 1.0}

var _entries: Dictionary = {}
var _streams: Dictionary = {}

func _init(path: String = PATH) -> void:
	var resource: Variant = load(path) if ResourceLoader.exists(path) else null
	if resource is JSON and resource.data is Dictionary:
		_entries = resource.data
	else:
		push_warning("SfxCatalogue: %s missing or invalid; sound effects stay silent" % path)

func has(id: StringName) -> bool:
	return _entries.has(String(id))

func ids() -> PackedStringArray:
	return PackedStringArray(_entries.keys())

func bus(id: StringName) -> StringName:
	return StringName(_entries.get(String(id),{}).get("bus","SFX"))

func is_loop(id: StringName) -> bool:
	return bool(_entries.get(String(id),{}).get("loop",false))

static func mix(id: StringName) -> Dictionary:
	var parts := String(id).split("_")
	return CATEGORY_MIX.get(parts[1] if parts.size()>1 else "",DEFAULT_MIX)

## The playable stream, or null when the event is unknown or has no takes.
func stream(id: StringName) -> AudioStream:
	if _streams.has(id): return _streams[id]
	var built := _build(id)
	_streams[id] = built
	return built

func _build(id: StringName) -> AudioStream:
	var entry: Dictionary = _entries.get(String(id),{})
	var takes: Array[AudioStream] = []
	for file: String in entry.get("files",[]):
		var take := load(file) as AudioStream
		if take!=null: takes.append(take)
	if takes.is_empty(): return null
	if bool(entry.get("loop",false)):
		var looped := takes[0]
		if looped is AudioStreamOggVorbis: looped.loop = true
		return looped
	var settings := mix(id)
	var randomizer := AudioStreamRandomizer.new()
	randomizer.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS if takes.size()>1 else AudioStreamRandomizer.PLAYBACK_RANDOM
	randomizer.random_pitch = settings.pitch
	randomizer.random_volume_offset_db = settings.volume
	for take: AudioStream in takes: randomizer.add_stream(-1,take)
	return randomizer
