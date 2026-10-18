extends SceneTree
## The creature look part's contract and its fixtures for the hard cases
## (Documentation/plan/creature-architecture.md 6.5/6.6, package 1):
##  - channels: a library of today is one body channel; an empty pose is said
##    so and draws nothing; a channel the export lacks is missing, and a
##    present for it does nothing;
##  - the fox's enter/loop split as data: a pose that plays another clip's
##    pose shares its frame, loaded once;
##  - ground sets: held by the owner, swapped at present only;
##  - fire: a pose's old effect coordinates reach the passes that take them;
##  - load result: the backend is chosen before loading and kept, a missing
##    frame or sheet fails the build without a fallback;
##  - material chain and style: a chain that cannot read a sheet's frame is
##    refused; a style change is applied whole; no two individuals share a
##    material;
##  - a kind's own ring pass, alpha cut, body-only uniforms and a rebind in
##    another profile (the Slime's forms, package 4);
##  - the one builder gives the libraries of the six fragment kinds, the
##    things flung and the Slime's exports exactly what
##    FragmentMob.build_library gave.
## Headless: Godot --headless --path game --script res://tests/test_creature_look_contract.gd

const CANVAS := Vector2i(8,6)
const KINDS: Array[String] = [Glutkaefer.DATA_ROOT,Kieselmolch.DATA_ROOT,Eisschnepfe.DATA_ROOT,Erzknacker.DATA_ROOT,Hohlspinne.DATA_ROOT,Glimmfalter.DATA_ROOT,
	"res://assets/runtime/creatures/eisschnepfe_shard/v1/","res://assets/runtime/creatures/erzknacker_splinter/v1/","res://assets/runtime/creatures/hohlspinne_lump/v1/","res://assets/runtime/creatures/slime_lump/v1/"]
const EFFECT_SHADER := "shader_type spatial;\n#include \"res://art/shaders/character/dr_frame_texel.gdshaderinc\"\nuniform sampler2D frame_texture;\nuniform vec2 effect_origin;\nvoid fragment() { ALBEDO = dr_frame_read(frame_texture, UV).rgb + vec3(effect_origin, 0.0); }\n"

var checks := 0
var failures := 0
## Frame path -> times the fixture loader was asked for it.
var asked := {}
var textures := {}

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)
		print("FAIL: "+message)

## The fixture's frame source: a canvas-sized texture per path ("small" ones are not).
func _load(path: String) -> Texture2D:
	asked[path] = int(asked.get(path,0))+1
	if path.contains("missing"): return null
	if not textures.has(path):
		var size := CANVAS/2 if path.contains("small") else CANVAS
		textures[path] = ImageTexture.create_from_image(Image.create_empty(size.x,size.y,false,Image.FORMAT_RGBA8))
	return textures[path]

## A library in the contract's own format: a body channel (walk of three
## poses, walk_loop playing walk's poses 1 and 2, a rest whose second pose is
## empty, a glow whose poses carry effect coordinates).
func _fixture(body_poses: Dictionary = {}) -> Dictionary:
	var poses := body_poses if not body_poses.is_empty() else {
		"walk":{"south":["f/walk/0","f/walk/1","f/walk/2"]},
		"walk_loop":{"south":[{"source":["walk",1]},{"source":["walk","south",2]}]},
		"rest":{"south":["f/rest/0",{"empty":true}]},
		"glow":{"south":[{"frame":"f/glow/0","effect_origin":[320,0]},{"frame":"f/glow/1","effect_origin":[640,0]}]}}
	var timing := {}
	for clip: String in poses: timing[clip] = (poses[clip].south as Array).map(func(_pose: Variant) -> int: return 100)
	return {"character":"fixture","look_schema":LookContract.SCHEMA,"frame_size":[CANVAS.x,CANVAS.y],"directions":["south"],"timing_ms":timing,"loop":{},"pivot":[4,6],
		"channels":[{"name":"body","role":"body","canvas":[CANVAS.x,CANVAS.y],"pivot":[4,6],"ground":"own","poses":poses}]}

func _channels() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Glutkaefer.DATA_ROOT+"library.json"))
	var channels := LookContract.channels_of(Glutkaefer.DATA_ROOT,data)
	check(channels.size()==1 and channels[0].role==LookContract.BODY and channels[0].canvas==data.frame_size and channels[0].ground==LookContract.OWN_GROUND,
		"a library of today is one body channel of its frame size and its own ground")
	check(LookContract.channel_errors(channels).is_empty(),"the Glutkaefer's channel holds the contract (%s)" % str(LookContract.channel_errors(channels)))
	check(LookContract.channel(channels,LookContract.FX).is_empty(),"a channel the export does not name is missing, not an error")
	var fixture := _fixture()
	check(LookContract.channel_errors(LookContract.channels_of("",fixture)).is_empty(),"the fixture's empty pose, sources and effect coordinates hold the contract")
	var other_version := _fixture()
	other_version.look_schema = LookContract.SCHEMA+1
	check(not LookContract.library_errors(LookContract.channels_of("",other_version),other_version).is_empty(),"channels of another contract version are refused, not read in part")
	var procedural := _fixture()
	procedural.channels.append({"name":"fire","role":"fx","procedural":true})
	var procedural_built := CreatureLibraryBuilder.build_library_from("",procedural,LookContract.Backend.FRAMES,_load)
	check(LookContract.loaded(procedural_built) and not procedural_built.channel_frames.has("fire"),"a procedural channel (fire cards) names no poses and has no frames")
	for broken: Dictionary in [{"walk":{"south":[]}},{"walk":{"south":[{"source":["run",0]}]}},{"walk":{"south":["f/a",{"source":["walk",0]},{"source":["walk",1]}]}},
			{"walk":{"south":[{"frame":"f/a","effect_origin":[1]}]}},{"walk":{"south":[42]}}]:
		check(not LookContract.channel_errors(LookContract.channels_of("",_fixture(broken))).is_empty(),"a broken pose table is refused: %s" % str(broken))

func _poses() -> void:
	asked.clear()
	var result := CreatureLibraryBuilder.build_library_from("",_fixture(),LookContract.Backend.FRAMES,_load)
	check(LookContract.loaded(result),"the fixture builds (%s)" % str(result.errors))
	var frames: SpriteFrames = result.frames
	check(frames.get_frame_count("rest_south")==2 and frames.get_frame_texture("rest_south",1)==null and frames.get_frame_texture("rest_south",0)!=null,
		"an empty pose is a pose without a frame: nothing is drawn, the clip keeps its length")
	check(frames.get_frame_texture("walk_loop_south",0)==frames.get_frame_texture("walk_south",1) and frames.get_frame_texture("walk_loop_south",1)==frames.get_frame_texture("walk_south",2),
		"a pose that plays another clip's pose shows that very frame (the fox's enter/loop split)")
	check(asked.get("f/walk/1",0)==1 and asked.get("f/walk/2",0)==1,"a shared frame is loaded once")
	check(result.effects.get("body",{}).get("glow_south",[])==[Vector2i(320,0),Vector2i(640,0)] and not result.effects.get("body",{}).has("walk_south"),
		"the old effect coordinates of the fire's frames are carried, per pose")
	var missing := CreatureLibraryBuilder.build_library_from("",_fixture({"walk":{"south":["f/walk/0","f/missing"]}}),LookContract.Backend.FRAMES,_load)
	check(not LookContract.loaded(missing) and missing.frames==null,"a missing frame fails the build, no frames")
	var small := CreatureLibraryBuilder.build_library_from("",_fixture({"walk":{"south":["f/small"]}}),LookContract.Backend.FRAMES,_load)
	check(not LookContract.loaded(small),"a frame of another size than its canvas fails the build")
	var zero := _fixture({"walk":{"south":["f/walk/0"]}})
	zero.timing_ms.walk = [0]
	check(not LookContract.loaded(CreatureLibraryBuilder.build_library_from("",zero,LookContract.Backend.FRAMES,_load)),"a frame duration out of range fails the build")

func _backend() -> void:
	var was := CreatureSheets.enabled
	CreatureSheets.enabled = false
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Glutkaefer.DATA_ROOT+"library.json"))
	check(LookContract.backend(Glutkaefer.DATA_ROOT,data)==LookContract.Backend.FRAMES,"sheets off: the job's backend is frames")
	var sheets := CreatureLibraryBuilder.build_library(Glutkaefer.DATA_ROOT,LookContract.Backend.SHEETS)
	check(not LookContract.loaded(sheets) and sheets.backend==LookContract.Backend.SHEETS,"a job given sheets without a table fails; it does not fall back to frames")
	CreatureSheets.enabled = was

func _look(owner: Node3D, library: Dictionary, profile: CreatureLookProfile) -> CreatureLook:
	var look := CreatureLook.new(profile)
	var sprite := AnimatedSprite3D.new()
	check(look.bind(owner,sprite,library,0.01,0.2,Vector2(0.4,0.2)),"a look binds its library")
	return look

func _presenting() -> void:
	var owner := Node3D.new()
	root.add_child(owner)
	var library := CreatureLibraryBuilder.build_library_from("",_fixture(),LookContract.Backend.FRAMES,_load)
	var look := _look(owner,library,CreatureLookProfile.crack_halo(Vector3(1,2,3),1.4,1.0))
	check(look.sun_shadow!=null and look.sun_shadow.reads_frames() and look.contact_shadow!=null and look.reader.has(look.passes[0]) and look.reader.has(look.passes[1]),
		"bind: the twin reads the frames, a contact shadow, every pass handed its frame")
	check(look.passes[0].next_pass==look.passes[1] and look.sprite.material_override==look.passes[0],"the chain: body, then halo")
	look.sprite.play("walk_south")
	look.sprite.pause()
	look.sprite.frame = 2
	check(look.passes[0].get_shader_parameter("frame_texture")==library.frames.get_frame_texture("walk_south",2) and look.passes[0].get_shader_parameter("frame_reader")==true,
		"the frame the sprite shows is handed through the reader on its own signal, no hook")
	var state := CreatureLookState.new()
	state.lift = 0.5
	state.tint = Color.RED
	look.present(state)
	check(is_equal_approx(look.sprite.position.y,0.5) and look.passes[1].get_shader_parameter("element_tint")==Color.RED,"present: the lift and the tint on every pass")
	# Ground sets: held, shown only when a present asks.
	var snow: SpriteFrames = CreatureLibraryBuilder.build_library_from("",_fixture(),LookContract.Backend.FRAMES,func(path: String) -> Texture2D: return _load("snow/"+path)).frames
	look.hold_ground("snow",snow)
	check(look.sprite.sprite_frames==library.frames,"a ground set held is not shown before a present asks for it")
	state.ground = "snow"
	look.present(state)
	check(look.sprite.sprite_frames==snow and look.ground=="snow","present swaps to the ground set it asks for")
	check(look.sprite.animation==&"walk_south" and look.sprite.frame==2,"a ground swap keeps the animation and pose the kind shows")
	look.drop_ground("snow")
	check(look.sprite.sprite_frames==snow,"a ground set dropped is not swapped away outside a present")
	look.present(state)
	check(look.sprite.sprite_frames==library.frames and look.sprite.frame==2,"the next present shows its own frames again, the pose kept")
	look.hold_ground("snow",snow)
	look.sprite.play("walk_south")
	look.present(state)
	check(look.sprite.sprite_frames==snow and look.sprite.is_playing(),"a playing sprite plays on after a ground swap")
	look.sprite.pause()
	look.sprite.frame = 2
	state.ground = "ash"
	look.present(state)
	check(look.sprite.sprite_frames==library.frames,"a ground set not held shows its own frames")
	state.ground = LookContract.OWN_GROUND
	look.present(state)
	check(look.sprite.sprite_frames==library.frames,"back to its own frames")
	var fx := CreatureLookState.new()
	fx.channel = LookContract.FX
	fx.lift = 3.0
	look.present(fx)
	check(is_equal_approx(look.sprite.position.y,0.5),"a present for a missing channel does nothing")
	# Fire: the frame's effect coordinates reach a pass that takes them.
	var fire := ShaderMaterial.new()
	fire.shader = Shader.new()
	fire.shader.code = EFFECT_SHADER
	look.passes.append(fire)
	look.sprite.play("glow_south")
	look.sprite.pause()
	look.sprite.frame = 1
	check(fire.get_shader_parameter("effect_origin")==Vector2i(640,0),"a pass that takes effect coordinates is handed its frame's (%s)" % str(fire.get_shader_parameter("effect_origin")))
	look.sprite.play("walk_south")
	look.sprite.pause()
	check(fire.get_shader_parameter("effect_origin")==null,"a pose without coordinates leaves none of the earlier pose behind")
	look.passes.erase(fire)
	# Style: applied whole; never shared.
	look.style.key_swap([[1,2,3],[4,5,6]],[[7,8,9],[10,11,12]],0.5)
	look.restyle()
	check(int(look.passes[0].get_shader_parameter("swap_count"))==2,"a key ramp worn is swapped on the body pass")
	look.style.key_variant("no_such_creature","none")
	look.restyle()
	check(int(look.passes[0].get_shader_parameter("swap_count"))==0 and float(look.passes[0].get_shader_parameter("swap_glow"))==0.0,"a style change clears what the earlier dress set")
	look.style.tint = null
	look.style.uniforms = {"crack_white":0.5}
	look.restyle()
	check(look.passes[0].get_shader_parameter("element_tint")==null and float(look.passes[0].get_shader_parameter("crack_white"))==0.5,"a tint no longer held goes back to the shader's default")
	look.style.uniforms = {}
	look.restyle()
	check(look.passes[0].get_shader_parameter("crack_white")==null,"a uniform no longer held goes back to the shader's default")
	var other := _look(owner,library,CreatureLookProfile.crack_halo(Vector3(1,2,3),1.4,1.0))
	check(not other.passes.has(look.passes[0]) and not other.passes.has(look.passes[1]),"two individuals never share a material")
	# Release: nothing handed any more, the shadows go.
	var twin := look.sun_shadow
	look.release()
	other.release()
	await process_frame
	check(not is_instance_valid(twin) and look.reader==null,"release frees the shadows and lets go of the reader")
	owner.queue_free()

func _chain() -> void:
	var library := CreatureLibraryBuilder.build_library_from("",_fixture(),LookContract.Backend.FRAMES,_load)
	for shading: CreatureLookProfile.Shading in [CreatureLookProfile.Shading.CRACK_HALO,CreatureLookProfile.Shading.CRACK,CreatureLookProfile.Shading.RAMP,CreatureLookProfile.Shading.UNLIT]:
		var profile := CreatureLookProfile.new()
		profile.shading = shading
		check(LookContract.chain_errors(profile.materials(library.data,0.1)[0]).is_empty(),"every pass of shader set %d reads through dr_frame_texel" % shading)
	var plain := StandardMaterial3D.new()
	check(not LookContract.chain_errors(plain).is_empty(),"a chain with a pass that cannot read a sheet's frame is refused")
	var sheet_library := library.duplicate()
	sheet_library.backend = LookContract.Backend.SHEETS
	var owner := Node3D.new()
	root.add_child(owner)
	var refusing := CreatureLookProfile.new()
	refusing.shading = CreatureLookProfile.Shading.CRACK
	refusing.body_setup = func(material: ShaderMaterial, _data: Dictionary) -> void: material.next_pass = StandardMaterial3D.new()
	var unbound := AnimatedSprite3D.new()
	check(not CreatureLook.new(refusing).bind(owner,unbound,sheet_library,0.01,0.1),"a sheet library is not bound to a chain that cannot read it")
	unbound.free()
	owner.queue_free()

## A kind's own ring of light (halo_setup, the Slime's forms): a second pass
## of the halo shader after a body of another set; the sprite's alpha cut as
## the profile says; uniforms on the body pass alone leave the ring's own; a
## rebind in another profile shows a new chain on the same sprite, shadows
## and reader, and one whose chain cannot show the library keeps the old.
func _forms() -> void:
	var owner := Node3D.new()
	root.add_child(owner)
	var library := CreatureLibraryBuilder.build_library_from("",_fixture(),LookContract.Backend.FRAMES,_load)
	var ringed := CreatureLookProfile.new()
	ringed.shading = CreatureLookProfile.Shading.RAMP
	ringed.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	ringed.halo_setup = func(material: ShaderMaterial, _data: Dictionary) -> void: material.set_shader_parameter("element_tint",Color.GOLD)
	var look := _look(owner,library,ringed)
	check(look.passes.size()==2 and look.passes[0].shader==CreatureLookProfile.RAMP_SHADER and look.passes[1].shader==CreatureLookProfile.HALO_SHADER
		and look.passes[0].next_pass==look.passes[1] and look.reader.has(look.passes[1]),"a kind's ring: the halo shader after its body, handed the frame")
	check(look.sprite.alpha_cut==SpriteBase3D.ALPHA_CUT_DISABLED,"the sprite's alpha cut is the profile's")
	look.style.body_uniforms = {"element_tint":Color.RED,"flash":1.0}
	look.restyle()
	check(look.passes[0].get_shader_parameter("element_tint")==Color.RED and look.passes[1].get_shader_parameter("element_tint")==Color.GOLD
		and look.passes[1].get_shader_parameter("flash")==null,"body uniforms reach the body pass alone: the ring keeps its colour")
	look.style.body_uniforms.erase("flash")
	look.style.uniforms["element_tint"] = Color.GREEN
	look.restyle()
	look.style.body_uniforms.erase("element_tint")
	look.restyle()
	check(look.passes[0].get_shader_parameter("flash")==null and look.passes[0].get_shader_parameter("element_tint")==Color.GREEN,
		"a body uniform no longer held goes back to what every pass holds, else the shader's default")
	look.style.uniforms.erase("element_tint")
	look.style.body_uniforms["element_tint"] = Color.RED
	look.restyle()
	var sprite := look.sprite
	var twin := look.sun_shadow
	var shadow := look.contact_shadow
	var old_body := look.passes[0]
	var unlit := CreatureLookProfile.new()
	unlit.shading = CreatureLookProfile.Shading.UNLIT
	unlit.halo_setup = func(_material: ShaderMaterial, _data: Dictionary) -> void: pass
	var unlit_passes := unlit.materials(library.data,0.25)
	check(unlit_passes.size()==2 and unlit_passes[0].get_shader_parameter("depth_radius")==null and is_equal_approx(float(unlit_passes[1].get_shader_parameter("depth_radius")),0.25),
		"an unlit body's ring still takes the depth radius")
	check(look.rebind(library,CreatureLookProfile.new(),0.3) and look.sprite==sprite and look.sun_shadow==twin and look.contact_shadow==shadow
		and look.passes.size()==2 and look.passes[0]!=old_body and look.sprite.material_override==look.passes[0] and not look.reader.has(old_body)
		and look.reader.has(look.passes[0]) and look.reader.has(look.passes[1]) and look.passes[0].get_shader_parameter("element_tint")==Color.RED
		and look.sprite.alpha_cut==SpriteBase3D.ALPHA_CUT_DISCARD,"a rebind in another profile: a new chain on the same sprite, shadows and reader, the style kept")
	var sheet_library := library.duplicate()
	sheet_library.backend = LookContract.Backend.SHEETS
	var refusing := CreatureLookProfile.new()
	refusing.shading = CreatureLookProfile.Shading.CRACK
	refusing.body_setup = func(material: ShaderMaterial, _data: Dictionary) -> void: material.next_pass = StandardMaterial3D.new()
	var kept := look.passes[0]
	check(not look.rebind(sheet_library,refusing,0.3) and look.passes[0]==kept and look.sprite.material_override==kept and look.library.get("backend")==library.get("backend"),
		"a rebind whose chain cannot show the library is refused and the old look kept")
	look.release()
	owner.queue_free()

## A library as FragmentMob.build_library built it before the one builder
## (its single frames; the recipe kept here as the reference).
static func _old_library(root_path: String) -> Dictionary:
	var loaded: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(root_path+"library.json"))
	var entry := {"data":loaded,"frames":null,"cycle_seconds":{}}
	var clips := {}
	var paths := {}
	for clip: String in loaded.timing_ms:
		var durations: Array = loaded.timing_ms[clip]
		entry.cycle_seconds[clip] = durations.reduce(func(sum: float, ms: Variant) -> float: return sum+float(ms)/1000.0,0.0)
		for direction: String in loaded.directions:
			var key := clip+"_"+direction
			clips[key] = {"fps":FragmentMob.CLIP_FPS,"loop":bool(loaded.loop.get(clip,true)),"frame_durations_ms":durations}
			paths[key] = range(durations.size()).map(func(i: int) -> String: return root_path+clip+"/"+direction+"/frame_%02d.png" % i)
	entry.frames = SpriteAnimationSystem.build_image_sequences(clips,paths,Vector2(loaded.frame_size[0],loaded.frame_size[1]))
	return entry

## The one builder against the old recipe of FragmentMob.build_library, frame for frame.
func _builder() -> void:
	# The Slime's exports too: Creature.build_library serves them as well.
	var roots: Array[String] = KINDS.duplicate()
	for element: String in [""]+Entity.BASE_ELEMENTS+Entity.SPECIAL_ELEMENTS:
		var form := SlimeForm.root(SlimeMotion.DATA_ROOT,element)
		if not roots.has(form): roots.append(form)
	for root_path: String in roots:
		var old := _old_library(root_path)
		var new := CreatureLibraryBuilder.build_library(root_path)
		var label := root_path.trim_prefix("res://assets/runtime/creatures/")
		check(LookContract.loaded(new) and new.backend==LookContract.Backend.FRAMES,"%s: builds on its single frames (%s)" % [label,str(new.errors)])
		if not LookContract.loaded(new): continue
		check(new.data==old.data and new.cycle_seconds==old.cycle_seconds,"%s: the same data and clip lengths" % label)
		var a: SpriteFrames = old.frames
		var b: SpriteFrames = new.frames
		var same := a.get_animation_names()==b.get_animation_names()
		for animation: StringName in a.get_animation_names():
			if not same: break
			same = a.get_animation_loop(animation)==b.get_animation_loop(animation) and a.get_animation_speed(animation)==b.get_animation_speed(animation) \
				and a.get_frame_count(animation)==b.get_frame_count(animation)
			for index in range(a.get_frame_count(animation)):
				if not same: break
				same = a.get_frame_texture(animation,index)==b.get_frame_texture(animation,index) and a.get_frame_duration(animation,index)==b.get_frame_duration(animation,index)
		check(same,"%s: every animation, loop, speed, frame and duration as FragmentMob.build_library built it" % label)

## Seeds that a run's other objects cannot move (user 2026-10-17; Codex read
## q: the look's own objects shifted later instance ids): a slag puddle's
## picture by its place.
func _seeds() -> void:
	var first := SlagPuddle.new()
	root.add_child(first)
	first.global_position = Vector3(3.2,0.0,-1.5)
	var crowd: Array[Node] = []
	for i in range(5): crowd.append(Node.new())
	var second := SlagPuddle.new()
	root.add_child(second)
	second.global_position = Vector3(3.2,0.0,-1.5)
	var third := SlagPuddle.new()
	root.add_child(third)
	third.global_position = Vector3(3.3,0.0,-1.5)
	check(first.picture_seed()==second.picture_seed() and first.picture_seed()!=third.picture_seed(),"a slag puddle's picture seed is its place, whatever was made before it")
	await process_frame
	check(first.sprite.texture!=null and first.sprite.texture.get_image().get_data()==second.sprite.texture.get_image().get_data(),"two puddles at one place show one picture")
	for node: Node in crowd+[first,second,third]: node.free()

## A clip split by its phases (the fox's rest clips): its parts play their
## own source frames at their own durations, once and looping; every other
## clip is itself; a split that names no frames of its clip is refused. The
## one builder gives the fox what its own builder gave (while that exists).
func _parts() -> void:
	var data := {"timing_ms":{"sit":[100,110,120,130,300,310],"walk":[80,80]},"phases":{"sit":{"enter":[0,1,2,3],"loop":[4,5]},"jump":{"apex":2}},"loop":{"walk":false}}
	var parts := LookContract.parts_of(data)
	check(parts.keys()==["sit_enter","sit_loop","walk"] and parts.sit_enter.frames==[0,1,2,3] and not parts.sit_enter.loop and parts.sit_loop.frames==[4,5] and parts.sit_loop.loop
		and parts.walk.frames==[0,1] and not parts.walk.loop,"a split clip becomes its enter and loop parts, the rest stay whole (%s)" % str(parts))
	check(CreatureLibraryBuilder._clip(data,"sit_loop").frame_durations_ms==[300,310] and not CreatureLibraryBuilder._clip(data,"sit_enter").loop,"a part plays its own frames' durations")
	check(LookContract.frame_maps(data).sit_loop==["sit",[4,5]] and LookContract.frame_maps(data).walk==["walk",[0,1]],"a part maps to its clip's source frames")
	check(LookContract.part_errors(data).is_empty(),"a split within its clip holds")
	for broken: Variant in [[],[4,9],[1.5],["a"],null]:
		var wrong := data.duplicate(true)
		wrong.phases.sit.loop = broken
		check(not LookContract.part_errors(wrong).is_empty() and not LookContract.parts_of(wrong).has("sit_loop"),"a split naming %s is refused" % str(broken))
	# The fox's rest clips in its export (its own builder gave the same, pixel
	# for pixel, before it was retired: 33b1d5dd5).
	for root: String in [Fadenfuchs.DATA_ROOT,Fadenfuchs.JUVENILE_DATA_ROOT]:
		var built := CreatureLibraryBuilder.build_library(root,LookContract.Backend.FRAMES)
		var frames: SpriteFrames = built.get("frames")
		check(LookContract.loaded(built) and built.frame_maps.sit_enter==["sit",[0,1,2,3]] and built.frame_maps.sleep_loop==["sleep",[6,7,8,9]]
			and frames.has_animation("sit_enter_south") and not frames.get_animation_loop("sit_enter_south") and frames.get_animation_loop("sleep_loop_south")
			and not frames.has_animation("sit_south") and frames.get_frame_count("sleep_enter_south")==6,"the fox of %s plays sit and sleep as their enter and loop parts" % root)

func run() -> void:
	_channels()
	_poses()
	_backend()
	await _presenting()
	_chain()
	_builder()
	_parts()
	_forms()
	await _seeds()
	textures.clear()
	for i in range(3): await process_frame
	print("CREATURE LOOK CONTRACT: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
