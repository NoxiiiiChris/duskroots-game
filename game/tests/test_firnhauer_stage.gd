extends SceneTree
## The Firnhauer on coded pages and its test stage (user 2026-10-31). On data: a coded export's units hold each clip
## once, a coded export without a release fails closed, a palette gives a lit code its tone of the ramp and code 0
## nothing, an effects page's upper codes are no lit pixels, the tour plays every other clip once with its phases in
## order. On the figure: a clip of a unit not held shows the rest pose, a held one itself; the crystals step by the
## clip's state within flicker_ms and only to its gains, the adult's one light in its state, the calf has none. Then
## the real app opened as `--stage=firnhauer` headless: both come, the mobs off, the adult walks its gaits with its
## feet on the ground, plays a clip of a load group once that is held, and the group goes when it is let go.

const ROOT := "res://assets/runtime/creatures/firnhauer/v1/"
const CALF_ROOT := "res://assets/runtime/creatures/firnhauer_calf/v1/"
const JUVENILE_ROOT := "res://assets/runtime/creatures/firnhauer_juvenile/v1/"
const FIGHT := "group:fight"
const STONE := "set:stone"
const LIT_FIRST := 128
const WAIT_MSEC := 240000
## How long its first gait is watched, and how far it must get in it (m).
const WALK_MSEC := 15000
const WALK_M := 1.0
## Past the grace a let-go unit's key is gone (CreatureLibraries.GRACE_S + sweep).
const RELEASE_MSEC := 30000
const FLICKER_RUNS := 40
const FLICKER_STEP_MS := 50

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_check_units(ROOT)
	_check_units(CALF_ROOT)
	_check_units(JUVENILE_ROOT)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"library.json"))
	var refused := CreatureLibraryBuilder.build_library_from(ROOT,data,LookContract.Backend.FRAMES)
	check(not LookContract.loaded(refused),"an export of coded pages is refused on single frames (fails closed)")
	_check_palettes(data)
	_check_tour(data)
	CreatureSheets.trial[ROOT] = true
	CreatureSheets.trial[CALF_ROOT] = true
	CreatureSheets.trial[JUVENILE_ROOT] = true
	_check_juvenile(data)
	_check_figure(ROOT,true)
	_check_figure(CALF_ROOT,false)
	_check_figure(JUVENILE_ROOT,true)
	await _check_stage()
	print("FIRNHAUER STAGE: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

## The juvenile (user 2026-11-01): every clip of the adult's but riding, the same beat, its ways and its light scaled.
func _check_juvenile(adult: Dictionary) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(JUVENILE_ROOT+"library.json"))
	var share := float(data.runtime.body_height_m)/float(adult.runtime.body_height_m)
	check(not "group:riding" in CreatureSheets.units(data) and not "depth" in CreatureSheets.units(data) and not data.timing_ms.has("mount_up"),"the juvenile has no riding")
	check(data.timing_ms.size()==adult.timing_ms.size()-2,"it has every other clip of the adult's")
	for clip: String in data.timing_ms: check(data.timing_ms[clip]==adult.timing_ms[clip],"%s keeps the adult's beat" % clip)
	for gait: String in data.runtime.gaits: check(absf(float(data.runtime.gaits[gait].speed_mps)/float(adult.runtime.gaits[gait].speed_mps)-share)<0.01,"its %s keeps pace with its size" % gait)
	var stride := GaitMotion.clip_travel(data,"walk")/GaitMotion.clip_travel(adult,"walk")
	check(absf(stride-share)<0.01,"a stride is its size's share of the adult's (%f)" % stride)
	check(float(data.runtime.glow.light.calm_range_m)<float(adult.runtime.glow.light.calm_range_m),"its light is smaller")

func _check_units(root_path: String) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(root_path+"library.json"))
	check(LookContract.coded(data) and LookContract.layered(data),root_path+" is a coded layered export")
	var seen := {}
	var units := CreatureSheets.units(data)
	for unit: String in units:
		if unit=="depth" or unit.begins_with(LookContract.SET_PART): continue
		var key := root_path if unit.is_empty() else CreatureLibraries.part(root_path,unit)
		for channel: Dictionary in LookContract.channels_of(key,data):
			if str(channel.name)!=LookContract.BODY: continue
			for clip: String in channel.poses:
				check(not seen.has(clip),"%s: clip %s lies in one unit" % [root_path,clip])
				check(str(data.load_units.clips.get(clip,""))==unit,"%s: clip %s lies in its unit %s" % [root_path,clip,unit])
				seen[clip] = true
	for clip: String in data.body:
		check(seen.has(clip),"%s: body clip %s lies in a unit" % [root_path,clip])
	if units.has(STONE):
		var channels := LookContract.channels_of(CreatureLibraries.part(root_path,STONE),data)
		check(channels.size()==1 and str(channels[0].name)==LookContract.FX,"the stone set holds effects alone")
		for clip: String in channels[0].poses:
			check((data.fx.clips[clip].frames as Dictionary).has("stone"),"the stone set holds %s, which has stone frames" % clip)

func _check_palettes(data: Dictionary) -> void:
	var sheet := JSON.parse_string(FileAccess.get_file_as_string(ROOT+"sheets_group_fight.json")) as Dictionary
	var palettes := CreatureSheets.palettes(sheet)
	var lit := CreatureSheets.lit_pages(sheet)
	check(palettes.size()==(sheet.pages as Array).size() and lit.size()==palettes.size(),"a palette and a lit flag per page")
	var at := lit.find(true)
	check(at>=0,"the fight group has lit pages")
	# Headless the textures hold no pixels; a palette's colours are read where one is drawn too (capture_firnhauer_pages).
	var image := palettes[at].get_image()
	if image!=null:
		check(image.get_pixel(0,0).a==0.0,"code 0 shows nothing")
		var tone: Array = sheet.glow.ramp[2]
		var colour := image.get_pixel(LIT_FIRST+2,0)
		check(Vector3i(colour.r8,colour.g8,colour.b8)==Vector3i(tone[0],tone[1],tone[2]) and colour.a8==255,"a lit code shows its tone of the ramp")
	var stone := JSON.parse_string(FileAccess.get_file_as_string(ROOT+"sheets_set_stone.json")) as Dictionary
	check(not CreatureSheets.lit_pages(stone).has(true),"an effects set's pages are not lit: their upper codes are colours")
	check(data.runtime.glow.has("halo_strength"),"its glow names its halo")

func _check_tour(data: Dictionary) -> void:
	var planned := FirnhauerTour.plan(data)
	var clips := {}
	var order := PackedStringArray()
	for step: Dictionary in planned:
		if not step.has("clip"): continue
		check(not clips.has(step.clip),"the tour plays %s once" % step.clip)
		clips[step.clip] = true
		order.append(str(step.clip))
	for clip: String in ["stance","graze","trumpet","frost_breath","mount_up","ice_crust","death"]:
		check(clips.has(clip),"the tour plays "+clip)
	for clip: String in ["walk","charge_hit_l","walk_start","turn_left","slow_to_amble_l"]:
		check(not clips.has(clip),"the gaits play "+clip)
	check(order.find("trumpet_in")+1==order.find("trumpet") and order.find("trumpet")+1==order.find("trumpet_out"),"a clip's phases follow each other")
	for gait: String in data.runtime.gaits:
		check(planned.any(func(step: Dictionary) -> bool: return str(step.get("gait",""))==gait),"the tour walks "+gait)

func _check_figure(root_path: String, adult: bool) -> void:
	var library := Creature.library_of(root_path)
	check(LookContract.loaded(library),"%s loads: %s" % [root_path,library.get("errors")])
	if not LookContract.loaded(library): return
	check(library.backend==LookContract.Backend.SHEETS,root_path+" is read from its pages")
	var holder := Node3D.new()
	root.add_child(holder)
	var figure := FirnhauerFigure.new()
	figure.root = root_path
	holder.add_child(figure)
	check(figure.configure(library),root_path+" can be shown")
	figure.present("stance","south",0,true)
	check(figure.visual.animation=="stance_south" and figure.visual.visible,"its rest clip shows")
	check(figure.fx_look.passes[0].shader==CreatureLookProfile.FX_SHADER and figure.body_look.passes[0].shader==CreatureLookProfile.CRACK_SHADER,"its effects take no shadows, its body does")
	check(is_equal_approx(float(figure.body_look.passes[0].get_shader_parameter("light_lift")),float(library.data.runtime.light_lift_m)),"its body reads the light of the ground it stands on")
	var frame := figure.visual.sprite_frames.get_frame_texture("stance_south",0) as SheetFrame
	check(frame!=null and frame.palette!=null and frame.lit,"its body's frame is a lit coded cell")
	check(bool(figure.body_look.passes[0].get_shader_parameter("frame_coded")) and bool(figure.body_look.passes[0].get_shader_parameter("frame_lit")),"its lit pass reads a coded lit page")
	var glow: Dictionary = library.data.runtime.glow
	_check_flicker(figure,"stance",glow.calm_gains,glow)
	if adult:
		var height := float(glow.light.height_m)
		check(figure.light.visible and is_equal_approx(figure.light.omni_range,Vector2(float(glow.light.calm_range_m),height).length()),"its light reaches its calm range along the ground")
		check(figure.light.light_cull_mask&figure.visual.layers==0 and figure.light.light_cull_mask&figure.fx_visual.layers==0 and figure.light.light_cull_mask&1!=0,"its light shines on the world and not on itself")
		check(not figure.can_show("trumpet"),"a clip of a group not held cannot be shown")
		figure.present("trumpet","south",3,true)
		check(figure.visual.animation=="stance_south" and figure.visual.frame==0,"it shows the rest pose instead")
		check(not figure.threat,"the rest pose is no threat")
		var unit := Creature.library_of(CreatureLibraries.part(root_path,FIGHT))
		check(LookContract.loaded(unit),"the fight group loads: %s" % [unit.get("errors")])
		check(figure.hold_unit(FIGHT),"the figure holds the fight group")
		figure.present("trumpet","south",3,true)
		check(figure.visual.animation=="trumpet_south" and figure.visual.frame==3,"a held group's clip shows")
		check(figure.threat and is_equal_approx(figure.light.omni_range,Vector2(float(glow.light.threat_range_m),height).length()),"a threat clip runs its light at threat strength")
		_check_flicker(figure,"trumpet",glow.threat_gains,glow)
		figure.present("ice_crust","south",0,true)
		check(not figure.visual.visible and figure.fx_visual.visible,"an effect alone hides the body")
		figure.present("stance","south",0,true)
		check(figure.visual.animation=="stance_south" and not figure.threat,"back at rest it is calm")
		figure.let_go(FIGHT)
		check(not figure.can_show("trumpet"),"a group let go cannot be shown")
		var stone := Creature.library_of(CreatureLibraries.part(root_path,STONE))
		check(LookContract.loaded(stone),"the stone set loads: %s" % [stone.get("errors")])
		var stone_frames := (stone.channel_frames as Dictionary).get(LookContract.FX) as SpriteFrames
		var names := stone_frames.get_animation_names()
		var stone_frame: SheetFrame = null
		for index in range(stone_frames.get_frame_count(names[0])):
			var cell := stone_frames.get_frame_texture(names[0],index) as SheetFrame
			if cell!=null: stone_frame = cell
		check(stone_frame!=null and stone_frame.palette!=null and not stone_frame.lit,"an effects set's cell is coded and not lit")
	else:
		check(not figure.light.visible,"a calf has no real light")
	holder.queue_free()

func _check_flicker(figure: FirnhauerFigure, clip: String, table: Array, glow: Dictionary) -> void:
	var allowed := {}
	for gain: Variant in table: allowed[snappedf(float(gain),0.001)] = true
	figure.present(clip,"south",0,true)
	var before := figure.gains.duplicate()
	var moved := false
	var now := Time.get_ticks_msec()+int(glow.flicker_ms[1])
	for run_index in range(FLICKER_RUNS):
		figure._flicker(now+run_index*FLICKER_STEP_MS,figure.threat)
		moved = moved or figure.gains!=before
	check(moved,"its crystals step")
	for gain: float in figure.gains: check(allowed.has(snappedf(gain,0.001)),"a group's gain %f is of its state's" % gain)

func _check_stage() -> void:
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.developer_stage = FirnhauerStage.ID
	app.open_world(null)
	var waited := Time.get_ticks_msec()
	while not app.world_ready and Time.get_ticks_msec()-waited<WAIT_MSEC: await process_frame
	check(app.world_ready,"the stage world gets ready")
	if not app.world_ready:
		app.queue_free()
		return
	app.begin()
	while not app.started and Time.get_ticks_msec()-waited<WAIT_MSEC: await process_frame
	check(app.firnhauer_stage!=null and app.mobs.process_mode==Node.PROCESS_MODE_DISABLED,"the stage is attached and the mobs are off")
	var stage: FirnhauerStage = app.firnhauer_stage
	while (stage.mother==null or stage.calf==null or stage.juvenile==null) and Time.get_ticks_msec()-waited<WAIT_MSEC: await process_frame
	check(stage.mother!=null and stage.calf!=null and stage.juvenile!=null,"mother, juvenile and calf come")
	if stage.mother==null or stage.calf==null:
		app.queue_free()
		return
	var mother := stage.mother
	check(is_equal_approx(float(mother.get_meta(GroundCoverField.SINK_META)),float(mother.runtime.cover_sink_m)) and mother.has_meta(GroundCoverField.OWN_FOOTFALLS_META),"she stands in the snow by her own sink, her feet press their prints")
	var from := mother.global_position
	var walked := Time.get_ticks_msec()
	var clips := {}
	while Time.get_ticks_msec()-walked<WALK_MSEC:
		await process_frame
		clips[mother.shown_clip()] = true
	var on_ground := absf(mother.global_position.y-mother.contact.ground_y(mother.global_position.x,mother.global_position.z))<0.3
	check(Vector2(mother.global_position.x-from.x,mother.global_position.z-from.z).length()>=WALK_M,"she walks away from where she stood (%s)" % str(clips.keys()))
	check(on_ground,"she stands on the ground")
	check(clips.size()>1,"her gait plays its clips (%s)" % str(clips.keys()))
	stage.tours.clear()
	mother.walker.lead(Vector3.ZERO,"walk")
	while not mother.walker.resting() and Time.get_ticks_msec()-walked<WAIT_MSEC: await process_frame
	check(not mother.look.can_show("trumpet"),"a clip of a group waits for its group")
	mother.want("trumpet")
	var key := CreatureLibraries.part(ROOT,FIGHT)
	check(CreatureLibraries.owned_by(key,mother,FirnhauerActor.UNIT_ROLE+FIGHT),"she owns the group she asked for")
	var loading := Time.get_ticks_msec()
	while not mother.look.holds(FIGHT) and Time.get_ticks_msec()-loading<WAIT_MSEC: await process_frame
	check(mother.look.holds(FIGHT),"the group comes (%d ms)" % (Time.get_ticks_msec()-loading))
	check(mother.play("trumpet"),"then the clip plays")
	await process_frame
	await process_frame
	check(mother.shown_clip()=="trumpet" and mother.visual.animation.begins_with("trumpet"),"and shows")
	mother.told_clip = ""
	await process_frame
	mother.let_go_of_unit(FIGHT)
	var released := Time.get_ticks_msec()
	while Time.get_ticks_msec()-released<RELEASE_MSEC and not CreatureLibraries.released.has(key): await process_frame
	check(CreatureLibraries.released.has(key),"the group is released once it is let go")
	var tour := FirnhauerTour.new(mother,mother.global_position)
	tour.index = tour.steps.find({"gait":"charge"})
	check(tour.index>=0 and not mother.look.holds(FIGHT),"the tour comes to the charge with its group let go")
	tour.tick()
	check(mother.look.holds(FIGHT) or not mother.walker.led or mother.walker.led_way==Vector3.ZERO,"a gait of a load group waits for its group")
	check(CreatureLibraries.owned_by(key,mother,FirnhauerActor.UNIT_ROLE+FIGHT),"and asks for it")
	for player: Node in app.find_children("*","AudioStreamPlayer",true,false)+app.find_children("*","AudioStreamPlayer3D",true,false):
		player.call("stop")
	app.queue_free()
	await process_frame
