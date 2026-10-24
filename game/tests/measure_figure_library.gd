extends SceneTree
## What an Ancient's or an Elemental's library costs where it is built (a
## tool, not a test; Documentation/plan/performance.md): every channel by the
## one builder (CreatureLibraryBuilder), an Ancient's further ground sets as
## units of their own.
## Without an option every strip is loaded first, so the times are the
## assembly alone: what a spawn still does on the main thread once
## CreatureFrameLoader has loaded the strips. With `--cold` nothing is
## loaded first: what the first spawn does today (the strips are read from
## the disk in the build). Each figure once a process; run both ways and set
## them beside each other.
## Usage: Godot --path game --headless --script res://tests/measure_figure_library.gd [-- --cold]

const MS := 1000.0

func _initialize() -> void:
	var cold := "--cold" in OS.get_cmdline_user_args()
	print("FIGURE run: %s" % ("cold, the strips read in the build" if cold else "the strips loaded before the build"))
	for element: String in ElementalActor.VERSIONS: _figure("elemental "+element,ElementalActor.data_root(element),cold)
	for id: String in AncientActor.VERSIONS:
		var root := AncientActor.data_root(id)
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(root+CreatureFrameLoader.LIBRARY_FILE)) if Creature.library_exists(root) else null
		if not data is Dictionary:
			print("FIGURE ancient %s: no library at %s" % [id,root])
			continue
		_figure("ancient "+id,root,cold)
		# Each further ground set is a unit of its own (LookContract.set_key).
		for ground: Variant in data.fx.grounds:
			if str(ground)!=str(data.fx.default_ground): _figure("ancient %s set %s" % [id,str(ground)],LookContract.set_key(root,str(ground)),cold)
	quit()

## A library or a unit by the one builder: its strips loaded first (or not, `cold`), then every channel built.
func _figure(name: String, root: String, cold: bool) -> void:
	var paths := CreatureFrameLoader.frame_paths(root)
	var kept: Array[Resource] = []
	var began := Time.get_ticks_usec()
	if not cold:
		for path: String in paths: kept.append(load(path))
	var loaded_ms := (Time.get_ticks_usec()-began)/MS
	began = Time.get_ticks_usec()
	var built := CreatureLibraryBuilder.build_library(root)
	var built_ms := (Time.get_ticks_usec()-began)/MS
	print("FIGURE %s: %d strips; loading them %.1f ms; then its %d channels %.1f ms%s" % [name,paths.size(),loaded_ms,(built.get("channel_frames",{}) as Dictionary).size(),built_ms,
		"" if LookContract.loaded(built) else " (FAILED: %s)" % ", ".join(built.get("errors",PackedStringArray()))])
