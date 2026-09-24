extends SceneTree

const Catalog = preload("res://scripts/assets/asset_loader.gd")
const AnimationBuilder = preload("res://scripts/presentation/sprite_animation_system.gd")
const Actor = preload("res://scripts/presentation/sprite_actor.gd")
const PlayerScript = preload("res://scripts/gameplay/player.gd")
const Transport = preload("res://scripts/networking/duskroot_transport.gd")
const SaveSystem = preload("res://scripts/persistence/save_system.gd")
var checks := 0
var failures := 0

const DIRECTIONS := ["north","north-east","east","south-east","south","south-west","west","north-west"]
const NEW_ANIMATIONS := ["idle","walk","run","jump","sit","sleep","sprint_jump","punch_left","punch_right"]
const RUNTIME_ROOT := "res://assets/runtime/characters/duskroot_default/quality_v5/animations/"
const FRAME_SIZE := Vector2i(256,256)
const ANCHOR := Vector2i(128,192)
const WALK_SHA256 := {
	"north":"79db578eb8dcfcebb11cca8ec1eec9d6afeb4e51f7fc5251e5aececb0909edc9",
	"north-east":"c58665626b130eb5158f5b4831bad6ec7d744b0f285e730324707a0335d24045",
	"east":"026d880695c3560e37e059819f06e1832c997782efed682dc27f09c509955c86",
	"south-east":"59a8a07b43940b97fc2e054d1cd75de52cf6015e07f4cd4646ad7ce502eafb22",
	"south":"a11cf842a88c7c4d57ff53d47a55a936018458c4db2c66984d226e30fe108950",
	"south-west":"49bc96b81b6d4be66755fbeb146ab6ec9142ff39f822a4466330f748fb54552c",
	"west":"d1b7aeecfe560b38a3ada3122b26e437cc1fff036f5f90a7d68fa8b2e35d1789",
	"north-west":"88519ea5a6046c4777a660217558588503e6c9397bc81bc279de5a3cfde91759"
}

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, text: String) -> void:
	checks += 1
	if ok:
		print("PASS: "+text)
	else:
		failures += 1
		push_error("FAIL: "+text)

func animated_visual_count(actor: Node) -> int:
	var count := 0
	for child: Node in actor.get_children():
		if child is AnimatedSprite3D:
			count += 1
	return count

func has_key_binding(action: String, keycode: int) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey and event.physical_keycode == keycode:
			return true
	return false

func has_mouse_binding(action: String, button_index: int) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventMouseButton and event.button_index == button_index:
			return true
	return false

func walk_digest(direction: String) -> String:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	for index in range(9):
		var path := "res://art/2d/characters/player/duskroot/variants/default/walk/%s/frame_%03d.png" % [direction,index]
		if not ResourceLoader.exists(path):
			return ""
		hashing.update(FileAccess.get_file_as_bytes(ProjectSettings.globalize_path(path)))
	return hashing.finish().hex_encode()

func check_image_contract(path: String, description: String) -> void:
	var image := Image.new()
	var error := image.load(ProjectSettings.globalize_path(path))
	check(error==OK,"Loads authored PNG: "+description)
	if error!=OK:
		return
	check(image.get_size()==FRAME_SIZE,"256x256 frame: "+description)
	check(image.get_format()==Image.FORMAT_RGBA8,"RGBA8 frame: "+description)
	var bytes := image.get_data()
	var transparent := false
	var opaque := false
	var hard_alpha := true
	var min_y := image.get_height()
	var max_y := -1
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var alpha := int(bytes[(y*image.get_width()+x)*4+3])
			transparent = transparent or alpha==0
			opaque = opaque or alpha==255
			if alpha!=0 and alpha!=255:
				hard_alpha = false
			if alpha>0:
				min_y = mini(min_y,y)
				max_y = maxi(max_y,y)
	check(transparent and opaque,"Frame has real transparent background: "+description)
	check(hard_alpha,"Frame alpha edges are hard/nearest-neighbor safe: "+description)
	check(max_y>=0 and min_y<ANCHOR.y and max_y<=ANCHOR.y+12,"Frame stays within the directional foot projection envelope: "+description)

func check_duskroot_manifest_contract(duskroot: Dictionary) -> Dictionary:
	var frame: Dictionary = duskroot.get("frame",{})
	check(frame is Dictionary and int(frame.get("width",-1))==FRAME_SIZE.x and int(frame.get("height",-1))==FRAME_SIZE.y,"Duskroot manifest keeps the 256x256 frame contract")
	var anchor: Array = frame.get("anchor",[])
	check(anchor.size()==2 and int(anchor[0])==ANCHOR.x and int(anchor[1])==ANCHOR.y,"Duskroot manifest keeps pivot/anchor [128, 192]")
	var directions: Array = duskroot.get("directions",[])
	check(directions==DIRECTIONS,"Duskroot manifest declares exactly the eight canonical directions")
	var animations: Dictionary = duskroot.get("animations",{})
	var resolved: Dictionary = Catalog.sequence_frame_paths(duskroot)
	for direction: String in DIRECTIONS:
		for animation: String in NEW_ANIMATIONS:
			var name := animation+"_"+direction
			var meta: Dictionary = animations.get(name,{})
			var paths: Array = resolved.get(name,[])
			var count := 1 if animation=="sit" else 8
			check(int(meta.get("frameCount",-1))==count and paths.size()==count,"Reviewed frame count: "+name)
			check(meta.get("loop",null)==(animation in ["idle","walk","run","sit","sleep"]),"Explicit loop semantics: "+name)
			for index in range(count):
				var expected := RUNTIME_ROOT+"%s/%s/frame_%02d.png" % [animation,direction,index]
				check(index<paths.size() and paths[index]==expected,"Deterministic reviewed path: "+name+" "+str(index))
				if index<paths.size() and ResourceLoader.exists(paths[index]):
					check_image_contract(paths[index],name+" frame "+str(index))
		check(resolved.get("run_"+direction,[])!=resolved.get("walk_"+direction,[]),"Sprint is its own authored sequence: "+direction)
	return resolved

func check_walk_bytes_and_images(resolved: Dictionary) -> void:
	for direction: String in DIRECTIONS:
		check(walk_digest(direction)==WALK_SHA256[direction],"Walk source bytes remain unchanged: "+direction)
		var paths: Array = resolved.get("walk_"+direction,[])
		for index in range(8):
			if index<paths.size() and ResourceLoader.exists(paths[index]):
				check_image_contract(paths[index],"walk_%s frame %d" % [direction,index])

func run() -> void:
	check(Catalog.relative_asset_path("characters/player/char_farmer_male.svg")=="characters/player/char_farmer_male.svg" and Catalog.relative_asset_path("../outside.svg").is_empty() and Catalog.relative_asset_path("characters/..").is_empty() and Catalog.relative_asset_path("res://outside.svg").is_empty(),"Catalog accepts nested 2D asset paths and rejects paths outside its root")
	check(FileAccess.file_exists("res://assets/registry/assets.json") and FileAccess.file_exists("res://art/2d/duskroot_asset_manifest.json"),"New registry is canonical while the legacy manifest remains importable")
	for category: String in ["characters","animals","npcs","creatures"]:
		for id: String in Catalog.available_ids(category):
			var entry: Dictionary = Catalog.entry(category,id)
			var texture: Texture2D = Catalog.texture(category,id)
			var frames: SpriteFrames = Catalog.sprite_frames(category,id)
			var factor := Catalog.frame_scale(category,id)
			var authored_clips: Dictionary = entry.get("clips",entry.get("animations",{}))
			for name: String in authored_clips:
				var authored: Dictionary = authored_clips[name]
				if Catalog.is_image_sequence(entry):
					var paths: Array = Catalog.sequence_frame_paths(entry).get(name,[])
					var has_animation := frames.has_animation(name)
					check(has_animation and frames.get_frame_count(name)==paths.size() and is_equal_approx(frames.get_animation_speed(name),authored.fps) and frames.get_animation_loop(name)==authored.loop,id+" / "+name+" matches authored timing")
					var valid_sequence := true
					if has_animation:
						for i in range(paths.size()):
							var image := frames.get_frame_texture(name,i) as Texture2D
							valid_sequence = valid_sequence and image!=null and image.resource_path==paths[i]
					check(valid_sequence,id+" / "+name+" uses every authored image frame")
				else:
					var has_animation := frames.has_animation(name)
					check(has_animation and frames.get_frame_count(name)==authored.frames.size() and is_equal_approx(frames.get_animation_speed(name),authored.fps) and frames.get_animation_loop(name)==authored.loop,id+" / "+name+" matches authored timing")
					var valid_atlas := true
					if has_animation:
						for i in range(frames.get_frame_count(name)):
							var atlas := frames.get_frame_texture(name,i) as AtlasTexture
							var source: Dictionary = authored.frames[i]
							valid_atlas = valid_atlas and atlas.region==Rect2(source.x*factor,source.y*factor,source.w*factor,source.h*factor)
					check(valid_atlas,id+" / "+name+" matches every authored frame rectangle")
			var actor := Actor.new()
			root.add_child(actor)
			check(actor.configure(category,id),id+" configures successfully")
			var frame: Dictionary = Catalog.frame_metadata(entry)
			var width := float(frame.get("width",64))
			var height := float(frame.get("height",64))
			var anchor: Array = frame.get("anchor",[width/2,height])
			var expected_offset := Vector2(width/2-float(anchor[0]),float(anchor[1])-height/2)*factor
			check(actor.visual.offset==expected_offset and is_equal_approx(actor.visual.position.y,0.0),id+" uses the manifest baseline at its node origin")
			var before := actor.visual.animation
			check(not actor.play_state("missing_clip") and actor.visual.animation==before,id+" rejects unknown animation without changing state")
			check(actor.configure(category,id) and animated_visual_count(actor)==1 and actor.character_light!=null,id+" reconfiguration replaces rather than duplicates its visual")
			actor.queue_free()
	check(Catalog.texture("animals","pig")==null and Catalog.sprite_frames("animals","pig").get_animation_names().is_empty(),"Absent manifest sheet is skipped without load errors or invented frames")
	check(Catalog.available_ids("npcs")==["npc_merchant"],"Only the physically supplied NPC sheet is enabled")
	var creature_ids := Catalog.available_ids("creatures")
	check(creature_ids.has("trex") and creature_ids.has("dragon_fire") and creature_ids.has("horse_brown"),"Registry exposes the supplied creature sheets")
	var duskroot_entry := Catalog.entry("characters","duskroot_default")
	var resolved_duskroot: Dictionary = check_duskroot_manifest_contract(duskroot_entry)
	check_walk_bytes_and_images(resolved_duskroot)
	var duskroot := Catalog.sprite_frames("characters","duskroot_default")
	for direction: String in DIRECTIONS:
		for animation: String in NEW_ANIMATIONS:
			var clip_name := animation+"_"+direction
			var has_clip := duskroot.has_animation(clip_name)
			var expected_frames: int = 1 if animation=="sit" else 8
			check(has_clip and duskroot.get_frame_count(clip_name)==expected_frames,"Duskroot exposes the complete %d-frame %s clip for %s" % [expected_frames,animation,direction])
		var walk_clip := "walk_"+direction
		check(duskroot.has_animation(walk_clip) and duskroot.get_frame_count(walk_clip)==8,"Duskroot loads the reviewed 8-frame Walk clip for "+direction)
		check(duskroot.has_animation("action_"+direction) and duskroot.has_animation("gather_"+direction) and duskroot.get_frame_count("action_"+direction)==1 and duskroot.get_frame_count("gather_"+direction)==1,"Duskroot exposes action fallbacks for "+direction)
		var loop_contract := duskroot.has_animation("jump_"+direction) and duskroot.has_animation("idle_"+direction) and duskroot.has_animation("run_"+direction) and duskroot.has_animation("sit_"+direction) and duskroot.has_animation("sleep_"+direction)
		check(loop_contract and not duskroot.get_animation_loop("jump_"+direction) and duskroot.get_animation_loop("idle_"+direction) and duskroot.get_animation_loop("run_"+direction) and duskroot.get_animation_loop("sit_"+direction) and duskroot.get_animation_loop("sleep_"+direction),"Duskroot loop/one-shot semantics are preserved for "+direction)
		var run_frame := duskroot.get_frame_texture("run_"+direction,0) as Texture2D if duskroot.has_animation("run_"+direction) else null
		var walk_frame := duskroot.get_frame_texture("walk_"+direction,0) as Texture2D
		check(run_frame!=null and walk_frame!=null and run_frame.resource_path!=walk_frame.resource_path,"Duskroot Run does not borrow the Walk frame path for "+direction)
	var north_walk := duskroot.get_frame_texture("walk_north",0) as Texture2D
	check(north_walk!=null and north_walk.resource_path==RUNTIME_ROOT+"walk/north/frame_00.png","North walk starts from the supplied Walk/north sequence")
	check(PlayerScript.CHARACTER_ID=="duskroot_default" and duskroot_entry.get("domain","")=="player","Character ID and player registry domain remain stable")
	check(Transport.VERSION==2 and Transport.INTENT_KEYS==["id","epoch","verb","revision","actor_revision"],"Protocol 2 preserves request identity and rejects retired action fields")
	var save_source := FileAccess.get_file_as_string("res://scripts/persistence/save_system.gd")
	check(save_source.contains('envelope.get("format")!="duskroot"'),"Save envelope keeps the stable duskroot format identifier")
	var loader_probe := Catalog.new()
	check(not loader_probe.has_method("item_atlas_texture"),"Retired gameplay item-atlas adapter is absent")
	check(not loader_probe.has_method("item_icon_key") and not loader_probe.has_method("item_icon_atlas"),"Retired gameplay item aliases and icon adapter are absent")
	var texture := Catalog.texture("characters","farmer_male")
	for clip: Dictionary in [
		{"count":0}, {"count":2,"fps":0}, {"count":1,"row":999},
		{"frames":[{"x":0,"y":0,"w":999999,"h":64}]},
		{"frames":[{"x":-1,"y":0,"w":64,"h":64}]},
		{"frames":"invalid"}, {"count":1,"fps":"fast"}, {"count":1,"loop":"yes"}
	]:
		check(AnimationBuilder.build_atlas(texture,Vector2(64,64),{"bad":clip},4).get_animation_names().is_empty(),"Malformed atlas rejected: "+str(clip))
	check(AnimationBuilder.build_atlas(null,Vector2.ZERO,{}).get_animation_names().is_empty(),"Missing texture fails closed")
	var malformed_sequence := {"jump_south":{"fps":8,"loop":false,"path":"jump/south/frame_000.png"}}
	var missing_sequence := {"jump_south":["res://art/2d/characters/player/duskroot/variants/default/jump/south/frame_missing.png"]}
	check(AnimationBuilder.build_image_sequences(malformed_sequence,missing_sequence,Vector2(256,256)).get_animation_names().is_empty(),"Missing or damaged sequence clips fail closed without invented frames")
	var app = Node3D.new()
	app.set_script(load("res://tests/fixtures/bootstrap_app.gd"))
	root.add_child(app)
	app.begin()
	await create_timer(0.1).timeout
	# Font/asset cold-cache startup can consume the wall-clock delay before
	# physics advances. Assert actual grounding before testing grounded actions.
	for frame in range(180):
		if app.player.is_on_floor():
			break
		await physics_frame
	check(app.player.is_on_floor(),"Player settles on ground before grounded action tests")
	check(InputMap.has_action("jump") and has_key_binding("jump",KEY_SPACE),"Duskroot installs Space as the named jump action")
	check(InputMap.has_action("sit") and has_key_binding("sit",KEY_C),"Duskroot installs C as the named sit action")
	check(InputMap.has_action("animation_showcase") and has_key_binding("animation_showcase",KEY_F6),"Duskroot installs F6 as the local showcase action")
	check(InputMap.has_action("punch") and has_mouse_binding("punch",MOUSE_BUTTON_LEFT),"Duskroot installs left click as the named punch action")
	check(is_equal_approx(app.player.JUMP_COOLDOWN,0.15),"Jump recovery contract is exactly 0.15 seconds")
	check(app.session.world.state.players.has("local") and app.session.world.state.players.size()==1,"Local save/player ID remains local and isolated")
	app.player.controls_enabled = true
	app.player.facing = "south"
	var centre_ground_direction: Vector3 = app.cursor_ground_direction(root.get_visible_rect().size*0.5)
	check(centre_ground_direction.is_finite() and is_zero_approx(centre_ground_direction.y) and centre_ground_direction.length_squared()>0.0001,"Camera cursor ray resolves a finite horizontal world direction")
	var jump_started: bool = app.player.start_jump()
	check(jump_started and app.player.jump_active and app.player.visual.animation=="jump_south","Grounded Space jump enters the directional one-shot clip")
	app.player.play_tool_action("till")
	check(not app.player.action_locked and app.player.visual.animation=="jump_south","Gameplay action input is gated during Jump and cannot strand action_locked")
	check(not app.player.toggle_sit() and not app.player.start_sleep(),"Jump gates sit and sleep state changes")
	Input.action_press("move_right")
	await physics_frame
	check(app.player.jump_active and app.player.visual.animation=="jump_south","Airborne jump cannot be replaced by Walk or Run input")
	Input.action_release("move_right")
	var jump_last_frame: int = app.player.visual.sprite_frames.get_frame_count("jump_south")-1 if app.player.visual.sprite_frames.has_animation("jump_south") else -1
	if jump_last_frame>=0:
		app.player.visual.set_frame_and_progress(jump_last_frame,0.99)
		app.player.visual.pause()
		await physics_frame
	check(app.player.jump_active and app.player.visual.animation=="jump_south" and app.player.visual.frame<6,"Airborne Jump cannot display landing or recovery even after a forced terminal frame")
	var airborne_frames := 0
	while app.player.jump_active and airborne_frames<180:
		await physics_frame
		airborne_frames += 1
	check(app.player.jump_cooldown>0.0 and not app.player.start_jump(),"A landed jump cannot retrigger before its recovery elapses")
	while app.player.jump_cooldown>0.0 or app.player.jump_landing:
		await physics_frame
	await physics_frame
	await physics_frame
	check(not app.player.jump_active and app.player.visual.animation=="idle_south","Jump lands and returns to directional idle")
	# Take-off commits the arc: input mid-air must steer neither sprite nor body.
	Input.action_press("move_up")
	await physics_frame
	await physics_frame
	var steered_jump: bool = app.player.start_jump()
	# The committed arc (take-off follows the intended direction of travel).
	var takeoff_motion: Vector3 = app.player.jump_motion
	Input.action_release("move_up")
	Input.action_press("move_down")
	await physics_frame
	check(steered_jump and takeoff_motion.length()>0.1,"Jump taken off while walking carries a real take-off velocity")
	check(app.player.jump_active and Vector3(app.player.velocity.x,0,app.player.velocity.z).is_equal_approx(takeoff_motion),"Airborne input cannot steer the jump away from its take-off direction")
	Input.action_release("move_down")
	var recovery_frames := 0
	while (app.player.jump_active or app.player.jump_landing or app.player.jump_cooldown>0.0) and recovery_frames<240:
		await physics_frame
		recovery_frames += 1
	app.player.facing = "south"
	check(app.player.toggle_sit() and app.player.sitting and app.player.visual.animation=="sit_south","Grounded C enters the directional sit loop")
	Input.action_press("move_right")
	await physics_frame
	Input.action_release("move_right")
	check(not app.player.sitting,"Movement input exits the local sit state")
	check(app.player.toggle_sit() and app.player.sitting and app.player.toggle_sit() and not app.player.sitting,"C toggles sit in and out without movement")
	app.player.facing = "south"
	check(app.player.start_sleep() and app.player.sleeping and app.player.visual.animation=="sleep_south","Sleep domain enters the directional sleep loop")
	Input.action_press("move_right")
	await physics_frame
	Input.action_release("move_right")
	check(not app.player.sleeping and (app.player.visual.animation.begins_with("walk") or app.player.visual.animation.begins_with("idle")),"Movement exits sleep and leaves no stuck sleep state")
	app.player.stop_sleep()
	var revision_before_showcase: int = app.session.world.state.revision
	var epoch_before_showcase: String = app.session.world.epoch
	var request_before_showcase: int = app.session.request_id
	var minute_before_showcase: int = app.session.world.state.minute
	var position_before_showcase: Vector3 = app.player.position
	var synced_position_before_showcase: Vector3 = app.session.world.positions.get("local",position_before_showcase)
	app.animation_showcase.open()
	check(app.animation_showcase.is_open() and app.player.showcase_active and app.session.world.state.revision==revision_before_showcase and app.session.world.epoch==epoch_before_showcase and app.session.request_id==request_before_showcase,"Local animation showcase opens without mutating Duskroot state, save or network state")
	check(app.animation_showcase.tabs.get_tab_count()==2 and app.animation_showcase.tabs.get_tab_title(0)=="Clips" and app.animation_showcase.tabs.get_tab_title(1)=="Tuning","Animation Lab separates clip inspection from presentation tuning")
	if not app.player.visual.sprite_frames.has_animation("jump_south"):
		app.animation_showcase.type_picker.select(3)
		app.animation_showcase.direction_picker.select(4)
		app.animation_showcase.refresh_preview()
		check(app.animation_showcase.is_open() and not app.player.showcase_active and app.player.showcase_clip.is_empty() and app.player.visual.animation.begins_with("idle_") and app.animation_showcase.details.text.contains("No manifest-loaded frames"),"Unavailable showcase selection closes the stale preview but keeps the local UI open")
		app.animation_showcase.type_picker.select(0)
		app.animation_showcase.refresh_preview()
	await create_timer(0.4).timeout
	check(app.session.world.state.minute==minute_before_showcase,"Animation showcase freezes DuskrootWorld time while open")
	app.player.position = position_before_showcase+Vector3(1,0,0)
	await physics_frame
	check(app.session.world.positions.get("local",Vector3.INF)==synced_position_before_showcase,"Animation showcase freezes DuskrootWorld position synchronization while open")
	for type_index in range(NEW_ANIMATIONS.size()):
		var animation: String = NEW_ANIMATIONS[type_index]
		for direction_index in range(DIRECTIONS.size()):
			var direction: String = DIRECTIONS[direction_index]
			var clip: String = animation+"_"+direction
			app.animation_showcase.type_picker.select(type_index)
			app.animation_showcase.direction_picker.select(direction_index)
			app.animation_showcase.refresh_preview()
			var frames: SpriteFrames = app.player.visual.sprite_frames
			var has_clip := frames.has_animation(clip)
			var expected_count := frames.get_frame_count(clip) if has_clip else -1
			var expected_loop := ("Loop" if frames.get_animation_loop(clip) else "One-shot") if has_clip else ""
			check(has_clip and app.player.showcase_clip==clip and app.animation_showcase.details.text.contains("Frames: "+str(expected_count)) and app.animation_showcase.details.text.contains("Duration:") and app.animation_showcase.details.text.contains(expected_loop),"Showcase selects manifest-loaded %s with frame/FPS/loop metadata: %s" % [animation,direction])
	app.animation_showcase.close()
	check(not app.animation_showcase.is_open() and not app.player.showcase_active and app.session.world.state.revision==revision_before_showcase and app.session.world.epoch==epoch_before_showcase and app.session.request_id==request_before_showcase,"Animation showcase returns to normal presentation without domain mutations")
	await physics_frame
	check(app.session.world.positions.get("local",Vector3.INF)==app.player.position,"DuskrootWorld position synchronization resumes after showcase close")
	app.player.visual.play("walk_south")
	app.player.visual.set_frame_and_progress(2,0.375)
	app.player.sync_occlusion()
	app.player.sync_white_sprite_glow()
	check(app.player.occluded_outline.animation==app.player.visual.animation and app.player.occluded_outline.frame==2 and is_equal_approx(app.player.occluded_outline.frame_progress,0.375),"Occlusion overlay uses the same clip, frame and playback progress")
	check(app.player.glow_overlay.animation==app.player.visual.animation and app.player.glow_overlay.frame==2 and is_equal_approx(app.player.glow_overlay.frame_progress,0.375),"Glow overlay uses the same clip, frame and playback progress")
	app.player.sitting = true
	app.player.sleeping = true
	app.player.jump_active = true
	app.restart()
	check(not app.player.sitting and not app.player.sleeping and not app.player.jump_active,"Restart clears local sit, sleep and jump state")
	app.player.sitting = true
	app.player.sleeping = true
	app.player.jump_active = true
	app.session.day_seen = int(app.session.world.state.day)-1
	app.session.day_transition()
	check(not app.player.sitting and not app.player.sleeping and not app.player.jump_active,"Day reset clears local sit, sleep and jump state")
	var load_path := "user://test_runs/animation_schema3_"+Crypto.new().generate_random_bytes(8).hex_encode()+".json"
	var isolated_saver := SaveSystem.new(load_path)
	var saved_for_load: Dictionary = isolated_saver.save_game(app.session.world.state)
	check(saved_for_load.get("ok",false),"Isolated save fixture commits through the real save envelope")
	app.session.saver = isolated_saver
	app.player.sitting = true
	app.player.sleeping = true
	app.player.jump_active = true
	app.session.load_session()
	await physics_frame
	check(not app.player.sitting and not app.player.sleeping and not app.player.jump_active,"Load reset clears local sit, sleep and jump state")
	for suffix: String in ["",".tmp",".bak1",".bak2",".bak1.tmp",".bak2.tmp"]:
		if FileAccess.file_exists(load_path+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(load_path+suffix))
	app.player.play_tool_action("till")
	await create_timer(0.20).timeout
	app.player.play_tool_action("harvest")
	check(app.player.visual.animation=="gather_south" and app.player.visual.frame==0,"Newest confirmed action restarts the correct directional clip instead of disappearing")
	await create_timer(0.95).timeout
	check(not app.player.action_locked and app.player.visual.animation=="idle_south","Confirmed action returns cleanly to directional idle")
	check(not app.player.occluded_outline.is_playing() and app.player.occluded_outline.frame==app.player.visual.frame,"Occlusion has a single animation clock")
	check(app.player.facing_for_input(Vector2(0,-1))=="north" and app.player.facing_for_input(Vector2(1,0))=="east","Player input resolves to cardinal facing")
	check(app.player.facing_for_input(Vector2(0.9,-0.4))=="east" and app.player.facing_for_input(Vector2(-0.3,0.8))=="south","Dominant input axis selects the cardinal facing")
	app.player.facing = "north"
	check(app.player.facing_for_input(Vector2(1,-1))=="north" and app.player.facing_for_input(Vector2(1,-0.9))=="north","Near-diagonal input keeps the last cardinal facing")
	# Held direction keys: the most recently pressed key wins the facing.
	app.player.facing = "south"
	app.player.controls_enabled = true
	Input.action_press("move_up")
	for i in range(3): await physics_frame
	Input.action_press("move_right")
	for i in range(3): await physics_frame
	check(app.player.facing=="east","W then D faces east (last pressed key wins)")
	Input.action_release("move_right")
	for i in range(3): await physics_frame
	check(app.player.facing=="north","Releasing the newest key returns to the key still held")
	Input.action_release("move_up")
	Input.action_press("move_right")
	for i in range(3): await physics_frame
	Input.action_press("move_up")
	for i in range(3): await physics_frame
	check(app.player.facing=="north","D then W faces north (last pressed key wins)")
	Input.action_press("move_down")
	for i in range(3): await physics_frame
	check(app.player.facing=="east","A newest key cancelled by its opposite never becomes the facing")
	for action: String in ["move_up","move_right","move_down"]: Input.action_release(action)
	for i in range(3): await physics_frame
	check(app.player.move_press_order.is_empty() and app.player.facing=="east","Released keys clear the order and keep the last facing")
	check(CardinalFacing.from_pressed([],Vector2(0.9,-0.4),"south")=="east","Without a key order (analog) the dominant axis still decides")
	app.player.facing = "north"
	var east_world: Vector3 = app.player.movement_vector(Vector2.RIGHT,false)
	check(app.player.facing_for_world_direction(east_world)=="east","World-space cursor direction reverses the screen-to-world movement transform")
	app.player.facing = "south"
	check(app.player.start_punch(east_world) and app.player.attack_active and app.player.visual.animation=="punch_left_east","Real left Punch starts toward cursor")
	check(not app.player.start_punch(east_world) and app.player.next_attack_hand=="right","Rejected overlapping Punch does not change alternation")
	app.player._on_animation_finished()
	check(not app.player.action_locked and not app.player.attack_active,"Attack end releases state")
	check(app.player.start_punch(east_world) and app.player.visual.animation=="punch_right_east","Next started Punch uses the right hand")
	app.player._on_animation_finished()
	for blocked_state in ["jump_active","jump_landing","sitting","sleeping","showcase_active"]:
		app.player.set(blocked_state,true)
		check(not app.player.start_punch(east_world),"Punch is blocked while "+blocked_state)
		app.player.set(blocked_state,false)
	app.player.visual.animation = "walk_south"
	var walk_rate: float = app.player.locomotion_speed_scale(app.player.walk_speed())
	check(absf(walk_rate*app.player.cycle_speed("walk")-app.player.walk_speed())<0.001 and walk_rate>1.5 and walk_rate<2.5,"Walk playback matches ground speed (feet stay planted, ~2x)")
	app.player.visual.animation = "run_south"
	var run_rate: float = app.player.locomotion_speed_scale(app.player.run_speed())
	check(absf(run_rate*app.player.cycle_speed("run")-app.player.run_speed())<0.001 and run_rate>1.5 and run_rate<2.5,"Sprint playback matches its ground speed with its own cycle")
	var breath_scale: Vector3 = app.player.idle_breath_scale(0.5)
	check(app.player.idle_breath_scale(0.0)==Vector3.ONE and breath_scale.y>1.0 and is_equal_approx(breath_scale.x,breath_scale.y) and is_equal_approx(breath_scale.y,breath_scale.z),"Idle breath is subtle and uniformly scaled without sprite distortion")
	check(app.player.visual.rotation==Vector3.ZERO and app.player.occluded_outline.rotation==Vector3.ZERO and app.player.glow_overlay.rotation==Vector3.ZERO,"Player sprite, glow overlay and occlusion silhouette remain locally upright")
	check(app.player.glow_overlay.position==app.player.visual.position and app.player.glow_overlay.offset==app.player.visual.offset and app.player.glow_overlay.scale==app.player.visual.scale and is_equal_approx(app.player.glow_overlay.pixel_size,app.player.visual.pixel_size) and app.player.glow_overlay.centered==app.player.visual.centered and app.player.glow_overlay.billboard==app.player.visual.billboard,"Night outline uses the exact baseline, scale and billboard plane of the source sprite")
	var sun_shadow: Node = app.player.get_node_or_null("SunShadow")
	if sun_shadow is SpriteSunShadow: sun_shadow.sync()
	check(sun_shadow is SpriteSunShadow and sun_shadow.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and app.player.visual.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and sun_shadow.animation==app.player.visual.animation,"Player casts the sun shadow from a synced camera-yaw twin, not its billboard")
	app.player.position = Vector3(-8,0.1,1)
	app.player.velocity = Vector3.ZERO
	# Collision-animation contract is independent of deleted production houses.
	var wall := StaticBody3D.new()
	wall.position = Vector3(-8,1,-1)
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(5,3,1)
	wall_shape.shape = wall_box
	wall.add_child(wall_shape)
	app.add_child(wall)
	app.player.facing = "north"
	Input.action_press("move_up")
	Input.action_press("move_right")
	await create_timer(1.5).timeout
	check(app.player.visual.animation=="idle_north","Walking into a solid wall settles to directional idle rather than foot sliding")
	Input.action_release("move_up")
	Input.action_release("move_right")
	wall.queue_free()
	check(not app.has_node("TemporarySpriteFixtures") and app.world_root.get_child_count()==1,"Clean world contains no temporary non-player fixture composition")
	print("SPRITE CONTRACT: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
