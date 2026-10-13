extends SceneTree
## What a sound's first play costs (a tool, not a test;
## Documentation/plan/performance.md): SfxCatalogue loads an event's files
## when it is first asked for, on the main thread, in play. Every event is
## asked for once and timed; with `--loaded` every file is loaded before, so
## the times are what is left when the files are in the cache (what a
## preload on threads would leave).
## Usage: Godot --path game --headless --script res://tests/measure_sound_loads.gd [-- --loaded]

const MS := 1000.0
## An event slower than this is counted and the slowest ones are named.
const SLOW_MS := 1.0
const NAMED := 8

func _initialize() -> void:
	var loaded := "--loaded" in OS.get_cmdline_user_args()
	var catalogue := SfxCatalogue.new()
	var kept: Array[Resource] = []
	var files := 0
	var began := Time.get_ticks_usec()
	for id: String in catalogue.ids():
		for file: String in catalogue._entries[id].get("files",[]):
			files += 1
			if loaded: kept.append(load(file))
	var before_ms := (Time.get_ticks_usec()-began)/MS
	var times: Array[Array] = []
	var total := 0.0
	for id: String in catalogue.ids():
		began = Time.get_ticks_usec()
		catalogue.stream(StringName(id))
		var took := (Time.get_ticks_usec()-began)/MS
		total += took
		times.append([took,id])
	times.sort_custom(func(a: Array, b: Array) -> bool: return a[0]>b[0])
	var slow := times.filter(func(entry: Array) -> bool: return entry[0]>SLOW_MS).size()
	print("SOUND run: %s; %d events, %d files%s" % ["the files loaded before" if loaded else "as in play, the files read at the first ask",times.size(),files,
		", loading them took %.1f ms" % before_ms if loaded else ""])
	print("SOUND first asks: %.1f ms in all, the slowest %.2f ms, %d over %.1f ms" % [total,times[0][0] if not times.is_empty() else 0.0,slow,SLOW_MS])
	print("SOUND slowest: "+", ".join(times.slice(0,NAMED).map(func(entry: Array) -> String: return "%s %.2f" % [entry[1],entry[0]])))
	quit()
