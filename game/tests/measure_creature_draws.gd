extends SceneTree
## What the creatures draw for the first time, frame by frame (a tool, not a
## test; Documentation/plan/performance.md, package 5b's draw spike and
## package 6s): seed 1, the player stands for SECONDS from the reveal on; per
## frame the frame time, the render phase, the draw calls and the texture
## memory, and what a creature shows for the first time (a texture, a clip,
## a material with its second pass, a light, any visual node). Prints every
## frame over SPIKE_MS with what was first in it and in the frames before,
## then the frames' spread and the texture memory.
## Run on a quiet machine, windowed, never beside another Godot.
## Usage: Godot --path game --script res://tests/measure_creature_draws.gd -- [flags]
##   --no-sheets   creatures from their single frames (CreatureSheets off)
##   --predraw     every creature texture is drawn once, as it is loaded, in
##                 a hidden viewport (is a spike a texture's first draw?)
##   --no-lights   the creatures' own lights stay dark (is it a light's pass?)
##   --no-halo     the creatures' second material pass is taken off
##   --seconds=N   how long the player stands (default 25)

const CaptureStart := preload("res://tests/capture_start.gd")
const FramePhases := preload("res://tests/frame_phases.gd")
const SPIKE_MS := 40.0
const BEFORE := 3
const MEGABYTE := 1048576.0

## Draws textures once, tiny, in a viewport nobody sees.
class Predraw extends Node2D:
	var waiting: Array[Texture2D] = []
	var drawn := 0
	func show_once(textures: Array) -> void:
		for texture: Variant in textures:
			if texture is Texture2D: waiting.append(texture)
		if not waiting.is_empty(): queue_redraw()
	func _draw() -> void:
		for texture: Texture2D in waiting: draw_texture_rect(texture,Rect2(0,0,2,2),false)
		drawn += waiting.size()
		waiting.clear()

var seconds := 25.0
var seen_textures := {}
var seen_clips := {}
var seen_classes := {}
var seen_passes := {}
var lights_on := {}

func _initialize() -> void:
	call_deferred("run")

func _megabytes() -> float:
	return Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/MEGABYTE

func run() -> void:
	var args := OS.get_cmdline_user_args()
	for argument: String in args:
		if argument.begins_with("--seconds="): seconds = float(argument.trim_prefix("--seconds="))
	CreatureSheets.enabled = not args.has("--no-sheets")
	root.size = Vector2i(1280,800)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	var predraw: Predraw = null
	if args.has("--predraw"):
		var hidden := SubViewport.new()
		hidden.size = Vector2i(16,16)
		hidden.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(hidden)
		predraw = Predraw.new()
		hidden.add_child(predraw)
	app.developer_seed = "1"
	var opened := Time.get_ticks_msec()
	app.open_world(null)
	var kept_seen := {}
	# While loading: the textures the loader holds are drawn as they come.
	var loading := func() -> void:
		if predraw==null or app.get("mobs")==null or app.mobs==null: return
		for library: Dictionary in app.mobs.frame_loader._libraries.values():
			var fresh: Array = []
			for texture: Variant in library.kept:
				if not kept_seen.has(texture):
					kept_seen[texture] = true
					fresh.append(texture)
			predraw.show_once(fresh)
	process_frame.connect(loading)
	if not await CaptureStart.wait_ready(self,app):
		print("DRAWS: world fell back"); quit(1); return
	print("DRAWS %s%s%s%s: ready after %d ms, texture memory %.0f MB" % ["sheets" if CreatureSheets.enabled else "single frames",
		" predraw" if predraw!=null else ""," no-lights" if args.has("--no-lights") else ""," no-halo" if args.has("--no-halo") else "",
		Time.get_ticks_msec()-opened,_megabytes()])
	app.begin()
	app.session.time_frozen = true
	app.session.world.state.minute = 720
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	# The settings' frame cap (the screen's refresh rate by default) would bound the reading.
	Engine.max_fps = 0
	app.player.stillness.hold_physics(PlayerStillness.SCRIPTED)
	var phases: Node = FramePhases.new()
	root.add_child(phases)
	var began := Time.get_ticks_usec()
	var last := began
	# Per frame: [seconds since the begin, frame ms, render ms, draw calls, texture MB, events].
	var rows: Array[Array] = []
	while Time.get_ticks_usec()-began<seconds*1000000.0:
		await process_frame
		var now := Time.get_ticks_usec()
		var events := _firsts(app.mobs,args.has("--no-lights"),args.has("--no-halo"))
		var phase: Dictionary = phases.frame()
		rows.append([(now-began)/1000000.0,(now-last)/1000.0,float(phase[FramePhases.RENDER]),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),_megabytes(),events])
		last = now
	var times: Array = rows.map(func(row: Array) -> float: return float(row[1]))
	times.sort()
	var spikes := 0
	for index in range(rows.size()):
		var row: Array = rows[index]
		if float(row[1])<SPIKE_MS: continue
		spikes += 1
		var around := PackedStringArray()
		for near in range(maxi(0,index-BEFORE),mini(rows.size(),index+2)):
			var other: Array = rows[near]
			if not (other[5] as Array).is_empty() or near==index:
				around.append("[%+d: %.1f ms, %d calls, %s]" % [near-index,other[1],other[3],", ".join(PackedStringArray(other[5]))])
		print("DRAWS spike at %.2f s, frame %d: %.1f ms (render %.1f), draw calls %d (before %d), textures %.0f MB; %s" % [
			row[0],index,row[1],row[2],row[3],rows[index-1][3] if index>0 else 0,row[4]," ".join(around)])
	var n := times.size()
	print("DRAWS frames: n=%d median=%.1f p95=%.1f p99=%.1f max=%.1f over33ms=%d spikes over %.0f ms=%d" % [n,times[n/2],times[int(n*0.95)],times[int(n*0.99)],times[n-1],
		times.filter(func(ms: float) -> bool: return ms>33.3).size(),SPIKE_MS,spikes])
	var peak := 0.0
	for row: Array in rows: peak = maxf(peak,float(row[4]))
	print("DRAWS textures: %.0f MB at the first frame, %.0f MB at the end, peak %.0f MB; first textures shown %d, predrawn %d; libraries %d" % [
		rows[0][4],rows[-1][4],peak,seen_textures.size(),predraw.drawn if predraw!=null else 0,app.mobs.frame_loader._libraries.size()])
	quit(0)

## What the creatures show for the first time in this frame.
func _firsts(mobs: Node, no_lights: bool, no_halo: bool) -> Array[String]:
	var events: Array[String] = []
	var stack: Array[Node] = [mobs]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		stack.append_array(node.get_children())
		var owner_script := _kind(node)
		if node is Light3D:
			var light := node as Light3D
			if no_lights and light.visible: light.visible = false
			var on := light.visible and light.is_visible_in_tree()
			if on and not lights_on.has(node): events.append("light on (%s, first %s)" % [owner_script,str(not seen_classes.has("light"))])
			if on:
				lights_on[node] = true
				seen_classes["light"] = true
			else: lights_on.erase(node)
			continue
		if not node is VisualInstance3D or not (node as VisualInstance3D).is_visible_in_tree(): continue
		var key := node.get_class()+"/"+owner_script
		if not seen_classes.has(key):
			seen_classes[key] = true
			events.append("first "+key)
		if node is AnimatedSprite3D:
			var sprite := node as AnimatedSprite3D
			if sprite.sprite_frames==null or not sprite.sprite_frames.has_animation(sprite.animation): continue
			var clip := owner_script+":"+str(sprite.animation)
			if not seen_clips.has(clip):
				seen_clips[clip] = true
				events.append("first clip "+clip)
			var texture := sprite.sprite_frames.get_frame_texture(sprite.animation,sprite.frame)
			var page: Texture2D = (texture as SheetFrame).page if texture is SheetFrame else (texture as AtlasTexture).atlas if texture is AtlasTexture else texture
			if page!=null and not seen_textures.has(page):
				seen_textures[page] = true
				events.append("first texture %s/%d" % [clip,sprite.frame])
			var material := sprite.material_override as ShaderMaterial
			if material!=null:
				if no_halo and material.next_pass!=null: material.next_pass = null
				var pass_key := material.shader.resource_path.get_file()+("+"+(material.next_pass as ShaderMaterial).shader.resource_path.get_file() if material.next_pass is ShaderMaterial else "")
				if not seen_passes.has(pass_key):
					seen_passes[pass_key] = true
					events.append("first material "+pass_key)
	return events

## The script of the creature a node belongs to.
func _kind(node: Node) -> String:
	var at := node
	while at!=null:
		var script := at.get_script() as Script
		if script!=null and at is CharacterBody3D: return script.resource_path.get_file().get_basename()
		at = at.get_parent()
	var own := node.get_script() as Script
	return own.resource_path.get_file().get_basename() if own!=null else node.get_class()
