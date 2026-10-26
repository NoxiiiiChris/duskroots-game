extends "res://tests/capture_prop_stage.gd"
## The old look against CreatureLook for the Moosling and the Fadenfuchs
## (creature-architecture.md section 8, package 3; the window A/B of every kind
## the look part takes over, a gate, not a review tool). Each kind (the fox
## adult and juvenile) in several clips, poses, facings and elements, on the
## prop stage (the game's camera, sun and atmosphere), drawn in one process
## with the clocks stopped: first with their old look, then with CreatureLook,
## then with the old look again, by day and by night, at the fitting scale,
## the game's zoom and one screen pixel a sprite texel.
## The old look is rebuilt here as the kinds built it before 8cab6e50b and
## 23f2c5770 (f6eacacf4), independent of the look part: its SpriteFrames from
## the kinds' own builders (the fox's sit and sleep split into enter and loop
## by the same code), the sprite drawn as they drew it (pixel size, scale,
## pivot), crack glow + halo materials of their own with the element tint on
## both passes, handed the frame by a FrameReader of their own (the shaders'
## sampler branch went, 13.10), the sun shadow twin without the frame reader,
## the contact shadow followed at the sprite's lift.
## Usage: Godot --path game --script res://tests/capture_beast_look.gd
## Writes artifacts/beast-look/<group>_<framing>_<light>_<pass>.png and a
## difference picture where two passes differ. Exits 1 when the old look and
## CreatureLook differ in any shot, the old look differs from itself, or a
## shot does not show its whole group.
## Windowed, on the user's word, with the coord lock `measuring`.

const PASSES := [["old",true],["look",false],["old_again",true]]
## Clips (parts) of a kind shown at most, a group each.
const CLIPS_SHOWN := 4
const CELL_M := 1.6
const STRONG_STEP := 40
## The kinds shown: the Moosling, the adult fox, the juvenile fox.
const KINDS: Array[String] = ["moosling","fadenfuchs","fadenfuchs_juvenile"]
## Individuals of a group, side by side, each in its own element.
const PER_GROUP := 2
const ELEMENTS: Array[String] = ["nature","frost"]
const CRACK_SHADER := preload("res://art/shaders/character/dr_creature_crack_glow.gdshader")
const HALO_SHADER := preload("res://art/shaders/character/dr_creature_crack_halo.gdshader")

var shown: Array[CharacterBody3D] = []
## Root -> the old builders' SpriteFrames (built once).
var _old_frames := {}
## Shots compared per kind (a kind without one fails the gate).
var _compared := {}
var differing: Array[String] = []
## Beast -> its old look's parts (materials, sun shadow, contact shadow) while a legacy pass shows them.
var _old := {}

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
	directory = ProjectSettings.globalize_path("res://../artifacts/beast-look")
	DirAccess.make_dir_recursive_absolute(directory)
	var framings := {"fit":0.0,"game":float(app.camera.size),"texel":VIEWPORT.y*0.0079}
	for i in range(SETTLE_FRAMES): await process_frame
	# The clocks stand from here on: the shaders' TIME and every node's delta.
	Engine.time_scale = 0.0
	var shots := {}
	for group: String in _look_groups():
		_grid(group)
		if floor_node==null: _add_floor()
		for i in range(4): await process_frame
		for index in range(PASSES.size()):
			var pass_name: String = PASSES[index][0]
			for beast: CharacterBody3D in shown: _show_old(beast,bool(PASSES[index][1]))
			for i in range(3): await process_frame
			for framing: String in framings:
				forced_size = float(framings[framing])
				clipped = false
				_frame_camera()
				for night: float in [DAY,NIGHT]:
					_atmosphere(night)
					var key := "%s_%s_%s" % [group.replace(":","_"),framing,"night" if night>0.5 else "day"]
					# A shot that does not show its whole group proves nothing: the gate fails.
					if clipped and index==0: differing.append(key+" (clipped)")
					var image := await _frame_image()
					image.save_png("%s/%s_%s.png" % [directory,key,pass_name])
					if not shots.has(key): shots[key] = {}
					if index==0: _compared[group.get_slice(":",0)] = int(_compared.get(group.get_slice(":",0),0))+1
					shots[key][pass_name] = image
		for beast: CharacterBody3D in shown:
			_show_old(beast,false)
			beast.queue_free()
		shown.clear()
		for i in range(4): await process_frame
	for key: String in shots: _compare(key,shots[key])
	# A kind that showed nothing proves nothing (a library that did not load).
	for kind: String in KINDS:
		if int(_compared.get(kind,0))==0: differing.append(kind+" (no shot)")
	Engine.time_scale = 1.0
	print("BEAST_LOOK_AB %s" % ("PASS" if differing.is_empty() else "FAIL: "+", ".join(differing)))
	quit(0 if differing.is_empty() else 1)

static func _root_of(kind: String) -> String:
	match kind:
		"moosling": return Moosling.DATA_ROOT
		"fadenfuchs_juvenile": return Fadenfuchs.JUVENILE_DATA_ROOT
	return Fadenfuchs.DATA_ROOT

## The groups shot one at a time: "<kind>:<part index>".
func _look_groups() -> Array[String]:
	var groups: Array[String] = []
	for kind: String in KINDS:
		if not LookContract.loaded(Creature.library_of(_root_of(kind))): continue
		var count: int = mini(CLIPS_SHOWN,(Creature.library_of(_root_of(kind)).frame_maps as Dictionary).size())
		for index in range(count): groups.append("%s:%d" % [kind,index])
	return groups

## One group on the stage: a part in two poses, facings and elements.
func _grid(group: String) -> void:
	items.clear()
	var kind := group.get_slice(":",0)
	var index := int(group.get_slice(":",1))
	var library := Creature.library_of(_root_of(kind))
	var parts: Array = (library.frame_maps as Dictionary).keys()
	parts.sort()
	var part: String = parts[index*parts.size()/mini(CLIPS_SHOWN,parts.size())]
	var poses: int = (library.frame_maps[part][1] as Array).size()
	var directions: Array = library.data.directions
	for slot in range(PER_GROUP):
		var at := stage.to_global(right*CELL_M*slot)
		var record := Entity.create("look@%s%d_%d" % [kind,index,slot],"moosling" if kind=="moosling" else "fadenfuchs",1,ELEMENTS[slot],"wild",40.0)
		var beast: CharacterBody3D
		if kind=="moosling":
			var moosling := Moosling.new()
			ActorContact.enter(stage,moosling,at)
			moosling.configure(record,null,Callable(self,"_ground"),7+index*31+slot)
			beast = moosling
		else:
			var fox := Fadenfuchs.new()
			fox.configure(record,null,Callable(self,"_ground"),7+index*31+slot,kind=="fadenfuchs_juvenile")
			ActorContact.enter(stage,fox,at)
			beast = fox
		beast.set_physics_process(false)
		var facing := str(directions[(index*3+slot*5) % directions.size()])
		beast.set("facing",facing)
		beast.set("shown_clip",part)
		var sprite: AnimatedSprite3D = beast.get("visual")
		sprite.animation = part+"_"+facing
		sprite.pause()
		sprite.frame = poses/2 if slot==0 else poses-1
		(beast.get("creature_look") as CreatureLook).pivot(facing)
		shown.append(beast)
		items.append({"name":kind,"kind":"creature","node":beast,"shadow":beast.get("contact_shadow"),"model_m":-1.0,
			"width_m":CELL_M,"screen_m":CELL_M,"below_m":0.0,"true_m":1.0,"elevation":0.0})

func _ground(x: float, z: float, _from_y: float = 0.0) -> Dictionary:
	return {"position":Vector3(x,0.0,z),"normal":Vector3.UP}

## The SpriteFrames the old builders made from `root` (Moosling.build_library
## and Fadenfuchs.build_sprite_set at f6eacacf4): every clip whole, or a clip
## with phases.enter and .loop as its two parts.
func _old_frames_of(root: String) -> SpriteFrames:
	if _old_frames.has(root): return _old_frames[root]
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(root+"library.json"))
	var clips := {}
	var paths := {}
	for clip: String in data.timing_ms:
		var durations: Array = data.timing_ms[clip]
		var phases: Dictionary = data.get("phases",{}).get(clip,{})
		var parts := {}
		if root!=Moosling.DATA_ROOT and phases.has("enter") and phases.has("loop"):
			parts[clip+"_enter"] = [phases.enter,false]
			parts[clip+"_loop"] = [phases.loop,true]
		else:
			parts[clip] = [range(durations.size()),bool(data.get("loop",{}).get(clip,true))]
		for part: String in parts:
			var indices: Array = parts[part][0]
			for direction: String in data.directions:
				var key := part+"_"+direction
				clips[key] = {"fps":10.0,"loop":parts[part][1],"frame_durations_ms":indices.map(func(i: Variant) -> int: return int(durations[int(i)]))}
				paths[key] = indices.map(func(i: Variant) -> String: return root+clip+"/"+direction+"/frame_%02d.png" % int(i))
	_old_frames[root] = SpriteAnimationSystem.build_image_sequences(clips,paths,Vector2(data.frame_size[0],data.frame_size[1]))
	return _old_frames[root]

## Shows `beast` in its old look (`old`) or gives it back to CreatureLook.
func _show_old(beast: CharacterBody3D, old: bool) -> void:
	var sprite: AnimatedSprite3D = beast.get("visual")
	var look: CreatureLook = beast.get("creature_look")
	var parts: Dictionary = _old.get(beast,{})
	if not old:
		if parts.is_empty(): return
		(parts.reader as FrameReader).detach()
		(parts.sun as Node).queue_free()
		(parts.contact as Node).queue_free()
		_old.erase(beast)
		# CreatureLook's shadows back where they were (out of the tree meanwhile:
		# its twin shows itself again on every sync).
		(parts.sun_parent as Node).add_child(look.sun_shadow)
		(parts.contact_parent as Node).add_child(look.contact_shadow)
		_swap_frames(sprite,parts.frames)
		sprite.pixel_size = parts.pixel_size
		sprite.scale = parts.scale
		sprite.offset = parts.offset
		sprite.material_override = look.passes[0]
		return
	if not parts.is_empty(): return
	var data: Dictionary = beast.get("data")
	var fox := beast is Fadenfuchs
	# Its sprite as the kind drew it: the old builder's frames, pixel size, scale and pivot.
	var kept := {"frames":sprite.sprite_frames,"pixel_size":sprite.pixel_size,"scale":sprite.scale,"offset":sprite.offset}
	_swap_frames(sprite,_old_frames_of(Fadenfuchs.JUVENILE_DATA_ROOT if fox and bool(beast.get("juvenile")) else (Fadenfuchs.DATA_ROOT if fox else Moosling.DATA_ROOT)))
	sprite.pixel_size = float(data.pixel_size)
	sprite.scale = CardinalFacing.UPRIGHT_SCALE
	sprite.offset = Vector2(-float(data.pivot[0]),-(float(data.frame_size[1])-float(data.pivot[1])))
	var crack := ShaderMaterial.new()
	var halo := ShaderMaterial.new()
	crack.shader = CRACK_SHADER
	halo.shader = HALO_SHADER
	if fox:
		for material: ShaderMaterial in [crack,halo]: material.set_shader_parameter("crack_colour",Fadenfuchs.THREAD_COLOUR)
		halo.set_shader_parameter("halo_radius",1.0)
	halo.set_shader_parameter("texel_size",Vector2(1.0/float(data.frame_size[0]),1.0/float(data.frame_size[1])))
	crack.next_pass = halo
	var depth: float = float(beast.get("body_radius")) if fox else Moosling.BODY_RADIUS
	var record: Entity = beast.get("entity")
	var tint: Color = Entity.ELEMENT_TINTS.get(record.primary_element,Color.WHITE)
	for material: ShaderMaterial in [crack,halo]:
		material.set_shader_parameter("depth_radius",depth)
		material.set_shader_parameter("element_tint",tint)
	sprite.material_override = crack
	# Its frame through the one texel reader (the shaders read no other way since
	# creature-architecture.md 13.10): a frame of its own reads as the sampler read it.
	var reader := FrameReader.attach(sprite)
	for material: ShaderMaterial in [crack,halo]: reader.add(material)
	var sun_parent := look.sun_shadow.get_parent()
	var contact_parent := look.contact_shadow.get_parent()
	sun_parent.remove_child(look.sun_shadow)
	contact_parent.remove_child(look.contact_shadow)
	var sun := SpriteSunShadow.attach(sprite)
	var size: float = float(beast.get("size")) if fox else 1.0
	var contact := ContactShadow.create((Fadenfuchs.CONTACT_SHADOW_SIZE if fox else Moosling.CONTACT_SHADOW_SIZE)*size)
	beast.add_child(contact)
	contact.follow(sprite.position.y)
	sun.sync()
	kept.merge({"sun":sun,"contact":contact,"sun_parent":sun_parent,"contact_parent":contact_parent,"reader":reader})
	_old[beast] = kept

## Shows `frames` on `sprite` at the same animation and frame, paused.
static func _swap_frames(sprite: AnimatedSprite3D, frames: SpriteFrames) -> void:
	var animation := sprite.animation
	var frame := sprite.frame
	sprite.sprite_frames = frames
	sprite.animation = animation
	sprite.pause()
	sprite.frame = frame

## What the three passes of one shot differ by: old against CreatureLook, old against itself.
func _compare(key: String, passes: Dictionary) -> void:
	var old: Image = passes["old"]
	var look: Image = passes["look"]
	var again: Image = passes["old_again"]
	if old.get_data()==look.get_data() and old.get_data()==again.get_data():
		print("BEAST LOOK %s: the three passes are identical" % key)
		return
	differing.append(key)
	var unlike := 0
	var noise := 0
	var strong := 0
	var marks := Image.create_empty(old.get_width(),old.get_height(),false,Image.FORMAT_RGBA8)
	for y in range(old.get_height()):
		for x in range(old.get_width()):
			var a := old.get_pixel(x,y)
			var b := look.get_pixel(x,y)
			marks.set_pixel(x,y,Color(a.r*0.3,a.g*0.3,a.b*0.3,1.0))
			if a!=again.get_pixel(x,y): noise += 1
			if a==b: continue
			unlike += 1
			var step := maxf(maxf(absf(a.r-b.r),absf(a.g-b.g)),absf(a.b-b.b))*255.0
			if step>STRONG_STEP: strong += 1
			marks.set_pixel(x,y,Color(1,0,1,1) if step>STRONG_STEP else Color(0,1,1,1))
	marks.save_png("%s/%s_difference.png" % [directory,key])
	print("BEAST LOOK %s: old against CreatureLook %d pixels of %d (over a step of %d: %d), old against itself %d" % [
		key,unlike,old.get_width()*old.get_height(),STRONG_STEP,strong,noise])
