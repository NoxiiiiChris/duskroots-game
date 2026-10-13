extends SceneTree
## What an Ancient's or an Elemental's library costs where it is built (a
## tool, not a test; Documentation/plan/performance.md): the body's
## SpriteFrames by AncientLook.library, the FX frames of every ground set
## and, for an Elemental, its parts' layers.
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
	var figures := {}
	for id: String in AncientActor.VERSIONS: figures["ancient "+id] = [AncientActor.data_root(id),AncientActor.SCHEMA]
	for element: String in ElementalActor.VERSIONS: figures["elemental "+element] = [ElementalActor.data_root(element),ElementalActor.SCHEMA]
	print("FIGURE run: %s" % ("cold, the strips read in the build" if cold else "the strips loaded before the build"))
	for name: String in figures:
		var root: String = figures[name][0]
		var paths := AncientLook.strip_paths(root)
		var kept: Array[Resource] = []
		var began := Time.get_ticks_usec()
		if not cold:
			for path: String in paths: kept.append(load(path))
		var loaded_ms := (Time.get_ticks_usec()-began)/MS
		began = Time.get_ticks_usec()
		var entry := AncientLook.library(root,int(figures[name][1]))
		var body_ms := (Time.get_ticks_usec()-began)/MS
		if entry.data.is_empty():
			print("FIGURE %s: no library at %s" % [name,root])
			continue
		var look := AncientLook.new()
		look.root = root
		look.data = entry.data
		var grounds := {}
		for clip_key: String in entry.data.fx.clips:
			for ground: String in entry.data.fx.clips[clip_key].frames: grounds[ground] = true
		began = Time.get_ticks_usec()
		for ground: String in grounds: look._fx_frames(ground)
		var fx_ms := (Time.get_ticks_usec()-began)/MS
		var layers := {}
		if entry.data.has("layers"):
			for clip_key: String in entry.data.layers.frames:
				for layer: String in entry.data.layers.frames[clip_key]: layers[layer] = true
		began = Time.get_ticks_usec()
		for layer: String in layers: ElementalPiece._frames_of(root,entry.data,layer)
		var layers_ms := (Time.get_ticks_usec()-began)/MS
		print("FIGURE %s: %d strips; loading them %.1f ms; then the body %.1f ms, the FX of %d ground sets %.1f ms, %d layers %.1f ms" % [
			name,paths.size(),loaded_ms,body_ms,grounds.size(),fx_ms,layers.size(),layers_ms])
		for node: Node in [look.visual,look.fx_visual,look.light]: node.free()
		look.free()
	quit()
