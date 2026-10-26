extends "res://tests/capture_beast_look.gd"
## The old look against CreatureLook for the Slime (creature-architecture.md
## section 9, package 4; the window A/B gate of every kind the look part takes
## over). Every form (each element's; every element has one, so no Slime
## wears none) in a group of two:
## two clips and poses, two facings, the normal and another size class, one
## of them flashing from a blow, its form's light lit; on the prop stage (the
## game's camera, sun and atmosphere), drawn in one process with the clocks
## stopped: first with the old look, then with CreatureLook, then with the old
## look again, by day and by night, at the fitting scale, the game's zoom and
## one screen pixel a sprite texel.
## The old look is rebuilt here as SlimeMotion and SlimeForm drew it before
## 83a67f002 (at 39a0a044f), independent of the look part: its SpriteFrames
## by the old recipe from the form's own folder, the sprite centred with its
## offset and without alpha cut, a palette ramp material with the export's
## ramp, the form's glow band, the element tint and the flash, the form's
## ring as a halo pass in its glow colour (texel size from the frame, as the
## old frame reader set it), both handed the frame by a FrameReader of their
## own (the shaders' sampler branch went, 13.10), the sun shadow twin reading
## the frames, the contact shadow at its size class and lift.
## Usage: Godot --path game --script res://tests/capture_slime_look.gd
## Writes artifacts/slime-look/<group>_<framing>_<light>_<pass>.png and a
## difference picture where two passes differ. Exits 1 when the old look and
## CreatureLook differ in any shot, the old look differs from itself, a shot
## does not show its whole group, or a form does not show both its Slimes.
## Windowed, on the user's word, with the coord lock `measuring`.

const RAMP_SHADER := preload("res://art/shaders/character/dr_creature_palette_ramp.gdshader")
## The old sprite: centred, lifted by this offset (texels), no alpha cut.
const OLD_OFFSET := Vector2(0,24)
## What the old ring surrounds (SlimeForm.HALO_SOURCES before the move).
const OLD_HALO_SOURCES := {"silhouette":1,"band":2}
## The glow band's bounds with which nothing glows.
const OLD_NO_GLOW := Vector2(256.0,-1.0)
## The two slimes of a group: their size class, whether a blow's flash shows.
const SLOTS := [["normal",false],["large",true]]
## The other size class every second group shows.
const SMALL := "small"
## Clips its own (state) shows, two a group, chosen round the list.
const CLIPS: Array[String] = ["idle","attack","attack_high","spit","hurt","idle_bubble","sleep","attack_low","idle_look","death","spawn"]

## Group -> its form's element.
var _elements := {}

func run() -> void:
	root.size = VIEWPORT
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.backdrop.hide()
	app.ui_layer.hide()
	stage = Node3D.new()
	stage.name = "PropStage"
	app.add_child(stage)
	_add_player(0)
	(players[0].node as Node3D).position = -right*CELL_M
	directory = ProjectSettings.globalize_path("res://../artifacts/slime-look")
	DirAccess.make_dir_recursive_absolute(directory)
	var framings := {"fit":0.0,"game":float(app.camera.size),"texel":VIEWPORT.y*0.0079}
	for i in range(SETTLE_FRAMES): await process_frame
	# The clocks stand from here on: the shaders' TIME and every node's delta.
	Engine.time_scale = 0.0
	var shots := {}
	var groups := _slime_groups()
	for group: String in groups:
		_slime_grid(group)
		if floor_node==null: _add_floor()
		for i in range(4): await process_frame
		for index in range(PASSES.size()):
			var pass_name: String = PASSES[index][0]
			for slime: CharacterBody3D in shown: _show_old(slime,bool(PASSES[index][1]))
			for i in range(3): await process_frame
			for framing: String in framings:
				forced_size = float(framings[framing])
				clipped = false
				_frame_camera()
				for night: float in [DAY,NIGHT]:
					_atmosphere(night)
					var key := "%s_%s_%s" % [group,framing,"night" if night>0.5 else "day"]
					# A shot that does not show its whole group proves nothing: the gate fails.
					if clipped and index==0: differing.append(key+" (clipped)")
					var image := await _frame_image()
					image.save_png("%s/%s_%s.png" % [directory,key,pass_name])
					if not shots.has(key): shots[key] = {}
					if index==0: _compared[group] = int(_compared.get(group,0))+1
					shots[key][pass_name] = image
		for slime: CharacterBody3D in shown:
			_show_old(slime,false)
			slime.queue_free()
		shown.clear()
		for i in range(4): await process_frame
	for key: String in shots: _compare(key,shots[key])
	# A form that showed nothing proves nothing (a library that did not load).
	for group: String in groups:
		if int(_compared.get(group,0))==0: differing.append(group+" (no shot)")
	if groups.size()<2: differing.append("the forms' table (%d groups)" % groups.size())
	Engine.time_scale = 1.0
	print("SLIME_LOOK_AB %s" % ("PASS" if differing.is_empty() else "FAIL: "+", ".join(differing)))
	quit(0 if differing.is_empty() else 1)

## The plain Slime's library.json, read here (not through the look part).
static func _plain_data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(SlimeMotion.DATA_ROOT+"library.json"))

## The groups: every form of the table, by its element.
func _slime_groups() -> Array[String]:
	var groups: Array[String] = []
	var forms: Dictionary = _plain_data().get("forms",{})
	var ids: Array = forms.keys()
	ids.sort()
	for form_id: String in ids:
		groups.append(form_id)
		_elements[form_id] = str(forms[form_id].element)
	return groups

## The old form's row and its export folder (SlimeForm.row / root at 39a0a044f).
static func _old_row(element: String) -> Dictionary:
	var forms: Dictionary = _plain_data().get("forms",{})
	for form_id: String in forms:
		if str(forms[form_id].get("element",""))==element and not element.is_empty():
			var found: Dictionary = (forms[form_id] as Dictionary).duplicate()
			found["id"] = form_id
			return found
	return {}

static func _old_root(element: String) -> String:
	var row := _old_row(element)
	if row.is_empty() or bool(row.get("plain",false)): return SlimeMotion.DATA_ROOT
	var own := SlimeMotion.DATA_ROOT.trim_suffix("/")+"_"+str(row.id)+"/"
	return own if FileAccess.file_exists(own+"library.json") else SlimeMotion.DATA_ROOT

## One group on the stage: a form's two slimes, made as MobDirector makes
## them, then held still on a clip's pose of their own.
func _slime_grid(group: String) -> void:
	items.clear()
	var index := _slime_groups().find(group)
	var element: String = _elements[group]
	for slot in range(SLOTS.size()):
		var at := stage.to_global(right*CELL_M*slot)
		var size: String = SLOTS[slot][0] if slot==0 or index%2==0 else SMALL
		var slime := SlimeMotion.new()
		ActorContact.enter(stage,slime,at)
		var brain := SlimeBrain.new()
		brain.name = "Brain"
		slime.add_child(brain)
		var record := Entity.create("look@slime_%s%d" % [group,slot],"slime",1,element,"hostile",SlimeBrain.BASE_HEALTH)
		if record==null or not brain.configure(slime,record,size,players[0].node as Node3D,Callable(self,"_ground"),7+slot):
			# A Slime that cannot be made proves nothing: the gate fails.
			differing.append("%s slot %d (not made)" % [group,slot])
			slime.queue_free()
			continue
		brain.set_physics_process(false)
		slime.set_physics_process(false)
		var data: Dictionary = slime.data
		var clip: String = CLIPS[(index*2+slot) % CLIPS.size()]
		if not data.timing_ms.has(clip): clip = SlimeMotion.IDLE
		var times: Array = data.timing_ms[clip]
		var pose := (times.size()-1) if slot==1 else times.size()/2
		var start := 0.0
		for i in range(pose): start += float(times[i])
		slime.state = clip
		slime.time_ms = start+float(times[pose])*0.5
		slime.height_px = float(data.height_px[clip][pose])
		slime.facing = str(data.directions[(index*3+slot*5) % (data.directions as Array).size()])
		slime.flash = 1.0 if bool(SLOTS[slot][1]) else 0.0
		slime.render_pose()
		# Its form's light shines (a camera stands near the stage).
		slime.form.look(slime,SlimeForm.LIGHT_LOOK_S)
		shown.append(slime)
		items.append({"name":group,"kind":"creature","node":slime,"shadow":slime.contact_shadow,"model_m":-1.0,
			"width_m":CELL_M,"screen_m":CELL_M,"below_m":0.0,"true_m":1.0,"elevation":0.0})

## The SpriteFrames the old recipe made from `root` (FragmentMob.build_library
## before the one builder: every clip whole, its single frames).
func _old_frames_of(root: String) -> SpriteFrames:
	if _old_frames.has(root): return _old_frames[root]
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(root+"library.json"))
	var clips := {}
	var paths := {}
	for clip: String in data.timing_ms:
		var durations: Array = data.timing_ms[clip]
		for direction: String in data.directions:
			var key := clip+"_"+direction
			clips[key] = {"fps":FragmentMob.CLIP_FPS,"loop":bool(data.get("loop",{}).get(clip,true)),"frame_durations_ms":durations}
			paths[key] = range(durations.size()).map(func(i: int) -> String: return root+clip+"/"+direction+"/frame_%02d.png" % i)
	_old_frames[root] = SpriteAnimationSystem.build_image_sequences(clips,paths,Vector2(data.frame_size[0],data.frame_size[1]))
	return _old_frames[root]

static func _old_colour(rgb: Variant, fallback: Color) -> Color:
	return Color8(int(rgb[0]),int(rgb[1]),int(rgb[2])) if rgb is Array and (rgb as Array).size()==3 else fallback

## Shows `body` (a Slime) in its old look (`old`) or gives it back to CreatureLook.
func _show_old(body: CharacterBody3D, old: bool) -> void:
	var slime := body as SlimeMotion
	var sprite := slime.visual
	var look := slime.creature_look
	var parts: Dictionary = _old.get(slime,{})
	if not old:
		if parts.is_empty(): return
		(parts.reader as FrameReader).detach()
		(parts.sun as Node).queue_free()
		(parts.contact as Node).queue_free()
		_old.erase(slime)
		(parts.sun_parent as Node).add_child(look.sun_shadow)
		(parts.contact_parent as Node).add_child(look.contact_shadow)
		_swap_frames(sprite,parts.frames)
		sprite.pixel_size = parts.pixel_size
		sprite.scale = parts.scale
		sprite.offset = parts.offset
		sprite.centered = parts.centered
		sprite.alpha_cut = parts.alpha_cut
		sprite.material_override = look.passes[0]
		return
	if not parts.is_empty(): return
	var element := slime.element
	var root := _old_root(element)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(root+"library.json"))
	var kept := {"frames":sprite.sprite_frames,"pixel_size":sprite.pixel_size,"scale":sprite.scale,"offset":sprite.offset,"centered":sprite.centered,"alpha_cut":sprite.alpha_cut}
	# Its sprite as SlimeMotion drew it: centred with its offset, no alpha cut.
	_swap_frames(sprite,_old_frames_of(root))
	sprite.pixel_size = SlimeMotion.PIXEL_SIZE*slime.body_scale
	sprite.scale = CardinalFacing.UPRIGHT_SCALE
	sprite.centered = true
	sprite.offset = OLD_OFFSET
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	var tint: Color = Entity.ELEMENT_TINTS.get(element,Color.WHITE)
	var row := _old_row(element)
	var ramp: Dictionary = data.get("palette_ramp",{})
	var glows := row.has("glow") and ramp.has("glow_lo")
	var glow := _old_colour(row.get("glow"),tint)
	var eye := ShaderMaterial.new()
	eye.shader = RAMP_SHADER
	for key: String in ["lo","hi","dark","mid","white"]:
		if ramp.has(key): eye.set_shader_parameter("ramp_"+key,float(ramp[key]))
	for key: String in ["outline_max","eye_min"]:
		if ramp.has(key): eye.set_shader_parameter(key,float(ramp[key]))
	eye.set_shader_parameter("glow_lo",float(ramp.glow_lo) if glows else OLD_NO_GLOW.x)
	eye.set_shader_parameter("glow_hi",float(ramp.glow_hi) if glows else OLD_NO_GLOW.y)
	if glows:
		eye.set_shader_parameter("glow_colour",glow)
		eye.set_shader_parameter("glow_ember",_old_colour(row.get("ember"),glow))
		eye.set_shader_parameter("glow_flow",float(row.get("flow",0.0)))
	eye.set_shader_parameter("element_tint",tint)
	eye.set_shader_parameter("flash",slime.flash)
	eye.set_shader_parameter("depth_radius",slime.body_radius)
	var source := int(OLD_HALO_SOURCES.get(str(row.get("halo",{}).get("source","")),0))
	if source==OLD_HALO_SOURCES.silhouette or (source==OLD_HALO_SOURCES.band and glows):
		var halo := ShaderMaterial.new()
		halo.shader = HALO_SHADER
		halo.set_shader_parameter("element_tint",glow)
		halo.set_shader_parameter("halo_source",source)
		halo.set_shader_parameter("halo_radius",float(row.halo.radius))
		halo.set_shader_parameter("halo_strength",float(row.halo.strength))
		halo.set_shader_parameter("band_lo",float(ramp.get("glow_lo",OLD_NO_GLOW.x)))
		halo.set_shader_parameter("band_hi",float(ramp.get("glow_hi",OLD_NO_GLOW.y)))
		halo.set_shader_parameter("depth_radius",slime.body_radius)
		halo.set_shader_parameter("texel_size",Vector2(1.0/float(data.frame_size[0]),1.0/float(data.frame_size[1])))
		eye.next_pass = halo
	sprite.material_override = eye
	# Its frame through the one texel reader (the shaders read no other way since
	# creature-architecture.md 13.10): a frame of its own reads as the sampler read it.
	var reader := FrameReader.attach(sprite)
	reader.add(eye)
	if eye.next_pass!=null: reader.add(eye.next_pass as ShaderMaterial)
	var sun_parent := look.sun_shadow.get_parent()
	var contact_parent := look.contact_shadow.get_parent()
	sun_parent.remove_child(look.sun_shadow)
	contact_parent.remove_child(look.contact_shadow)
	var sun := SpriteSunShadow.attach(sprite)
	sun.read_frames()
	var contact := ContactShadow.create(SlimeMotion.CONTACT_SHADOW_SIZE)
	slime.add_child(contact)
	contact.base_size = SlimeMotion.CONTACT_SHADOW_SIZE*slime.body_scale
	contact.follow(sprite.position.y)
	sun.sync()
	kept.merge({"sun":sun,"contact":contact,"sun_parent":sun_parent,"contact_parent":contact_parent,"reader":reader})
	_old[slime] = kept
