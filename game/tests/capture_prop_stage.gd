extends SceneTree
## Prop stage (user 2026-09-29): only the props and creatures, beside the
## player, under the game's own camera, sun and atmosphere (the App scene
## without a world: no generation, a few seconds per run), with a size check
## against the player. Scalable: a preset or explicit entries; extend PRESETS
## as props are built.
##   furniture:<kind>          all four placement rotations (FurnitureSprites)
##   furniture:<kind>@<rot>    one rotation
##   prop:<catalogue id>       a world prop (WorldPropCatalog)
##   creature:<kind>[@variant] slime (@small/@large), moosling, fadenfuchs (@juvenile);
##                             the real node, AI off, still at its idle frame
##   ancient:<id>              an Ancient (AncientActor, promo/dev only) in its stance
## Each entry stays in one row; every row starts with the player.
## Usage: Godot --path game --script res://tests/capture_prop_stage.gd -- [preset | entry,entry,...] [--tag=<name>]
##        [--scale=<N>] (prop texels xN) | [--size=<camera size>] (e.g. the game's zoom); default: largest fitting xN
## Writes artifacts/prop-stage/<tag>_day.png, <tag>_night.png, <tag>_sizes.txt.
##
## Size check per object (on-screen heights are measured in the image):
## - model: its model height against a plausible real height (EXPECTED_M).
## - reads_m: the height it reads as beside the player (who reads as a
##   PERSON_M-scaled figure, see the report's player line).
## - factor: its height relative to the player's against the ratio its
##   model's correct projection (its Blender render) gives beside a PERSON_M
##   person seen at the same elevation; below 1 it looks smaller beside the
##   player than the model is, above 1 larger.
## - creatures with a TARGET_READS_M height are checked on reads_m instead.

const Typography := preload("res://scripts/presentation/duskroot_typography.gd")
const PlayerScript := preload("res://scripts/gameplay/player.gd")
const PRESETS := {
	"furniture": ["furniture:bed","furniture:table","furniture:chair","furniture:lamp"],
	"world": ["prop:bp_tree_03","prop:bp_bush_45","prop:bp_rock_01_moss"],
	"creatures": ["creature:slime@small","creature:slime","creature:slime@large","creature:moosling",
		"creature:fadenfuchs","creature:fadenfuchs@juvenile","creature:glutkaefer","creature:eisschnepfe","creature:kieselmolch"],
	"fragments": ["creature:glutkaefer","creature:eisschnepfe","creature:kieselmolch"],
	"ancients": ["ancient:sylvaroth","ancient:gaiathyr"],
	"ruins": ["prop:ruin_pillar_short_intact_r0_moss","prop:ruin_pillar_mid_chipped_r1_moss","prop:ruin_pillar_tall_intact_r0_moss",
		"prop:ruin_pillar_tall_broken_r1_moss","prop:ruin_pillar_tall_split_r0_moss","prop:ruin_rubble_c_r0_moss",
		"prop:ruin_rubble_d_r1_moss","prop:ruin_rubble_e_r0_moss","prop:ruin_pedestal_r0_moss"],
	"ruins_gate": ["prop:ruin_arch_r0_moss","prop:ruin_arch_r1_moss","prop:ruin_gate_r0_moss"],
	"ruins_walls": ["prop:ruin_wall_window_r1_moss","prop:ruin_wall_long_r0_moss","prop:ruin_wall_pier_r1_moss","prop:ruin_wall_low_r0_moss"],
	"flora": ["prop:flora_bush_round_a_r0","prop:flora_bush_round_b_r1","prop:flora_bush_round_c_r2","prop:flora_fern_a_r0","prop:flora_fern_b_r3",
		"prop:flora_leafy_a_r1","prop:flora_leafy_b_r2","prop:flora_flower_white_r0","prop:flora_flower_red_r1","prop:flora_flower_blue_r2",
		"prop:flora_flower_pink_r3","prop:flora_flower_yellow_r0"],
	# The bare biomes' plants (flora_bare.py), each on its biome's ground.
	"flora_stone": ["prop:flora_alpine_flower_r0","prop:flora_houseleek_r1","prop:flora_mountain_grass_r2","prop:flora_dwarf_heath_r3"],
	"flora_snow": ["prop:flora_snowdrop_r0_snow","prop:flora_frost_fern_r1_snow","prop:flora_winterberry_r2_snow","prop:flora_seed_stalks_r3_snow"],
	"flora_desert": ["prop:flora_cactus_barrel_r0_sand","prop:flora_cactus_column_r1_sand","prop:flora_agave_r2_sand",
		"prop:flora_thorn_bush_r3_sand","prop:flora_desert_flower_r0_sand"],
	"flora_ash": ["prop:flora_ember_bloom_r0_ash","prop:flora_fireweed_r1_ash","prop:flora_ember_mushrooms_r2_ash","prop:flora_ash_rose_r3_ash"],
	# The water plants (aquatic_props.py) by habitat, and the land plants that came with them.
	"aqua_bank": ["prop:aqua_cattail_r0","prop:aqua_reed_r1","prop:aqua_rush_r2","prop:aqua_loosestrife_r3","prop:aqua_water_iris_r0",
		"prop:aqua_arrowhead_r1","prop:aqua_cattail_r0_snow","prop:aqua_reed_r1_snow","prop:aqua_rush_r2_snow"],
	"aqua_afloat": ["prop:aqua_lily_pads_a_r0","prop:aqua_lily_pads_b_r1","prop:aqua_lotus_r2","prop:aqua_duckweed_r3"],
	"aqua_bed": ["prop:aqua_seagrass_a_r0","prop:aqua_seagrass_b_r1","prop:aqua_pondweed_r2","prop:aqua_kelp_a_r3","prop:aqua_kelp_b_r0",
		"prop:aqua_finger_coral_r1","prop:aqua_antler_coral_r2","prop:aqua_cap_coral_r3","prop:aqua_bell_anemone_r0"],
	# The magic biome's water plants (not generated yet: reviewed here).
	"aqua_magic": ["prop:aqua_cattail_r0_magic","prop:aqua_reed_r1_magic","prop:aqua_rush_r2_magic","prop:aqua_loosestrife_r3_magic",
		"prop:aqua_water_iris_r0_magic","prop:aqua_arrowhead_r1_magic","prop:aqua_lily_pads_a_r0_magic","prop:aqua_lily_pads_b_r1_magic",
		"prop:aqua_lotus_r2_magic","prop:aqua_seagrass_a_r0_magic","prop:aqua_seagrass_b_r1_magic"],
	"aqua_magic_special": ["prop:aqua_finger_coral_r1","prop:aqua_antler_coral_r2","prop:aqua_cap_coral_r3","prop:aqua_bell_anemone_r0","prop:flora_bell_shrub_r2"],
	"flora_new": ["prop:flora_yarrow_r0","prop:flora_wild_grain_r1","prop:flora_bell_shrub_r2","prop:flora_ember_shrub_r3_ash"],
	"ruins_turns": ["prop:ruin_arch_r0_moss","prop:ruin_arch_r1_moss","prop:ruin_arch_r2_moss","prop:ruin_arch_r3_moss",
		"prop:ruin_wall_window_r0_bare","prop:ruin_wall_window_r1_bare","prop:ruin_wall_window_r2_bare","prop:ruin_wall_window_r3_bare"],
}
const DEFAULT_PRESET := "furniture"
## Floor look per preset (StructureLooks keys: top, side); planks otherwise.
const GRASS_FLOOR := ["ntop:grass","nside:grass"]
const FLOORS := {"world":GRASS_FLOOR,"creatures":GRASS_FLOOR,"fragments":GRASS_FLOOR,"ancients":GRASS_FLOOR,
	"ruins":GRASS_FLOOR,"ruins_gate":GRASS_FLOOR,"ruins_walls":GRASS_FLOOR,"ruins_turns":GRASS_FLOOR,"flora":GRASS_FLOOR,
	"aqua_bank":GRASS_FLOOR,"aqua_afloat":GRASS_FLOOR,"aqua_bed":GRASS_FLOOR,"flora_new":GRASS_FLOOR}
## Presets shown on a biome's own ground (TerrainPresenter.SURFACES: set and tone).
const FLOOR_BIOMES := {"flora_stone":"stone","flora_snow":"snow","flora_desert":"desert","flora_ash":"ash"}
const FLOOR_LOOK := ["top:"+StructureLooks.WOOD,"side:"+StructureLooks.WOOD]
## Plausible real heights (m) of a piece's top. The lamp stands on the floor
## as its own piece, so it is checked as a floor lamp.
const EXPECTED_M := {"bed":[0.8,1.2],"table":[0.7,0.8],"chair":[0.85,1.05],"lamp":[1.2,1.8]}
## Creatures: the height (m) each should read as beside the player (user
## 2026-09-29); checked instead of the model factor.
const TARGET_READS_M := {"slime small":0.5,"slime":0.7,"slime large":1.0,"moosling":0.9,
	"fadenfuchs":0.9,"fadenfuchs juvenile":0.63,
	# Fragment mobs (user 2026-09-29): the chosen metric sizes (beetle 0.54 m high / 0.84 m long, bird
	# 0.55 m perched, molch 1.3 m long with its tail up) projected at 25 deg, the highest point at mid-body.
	"glutkaefer":0.76,"eisschnepfe":0.77,"kieselmolch":0.97,
	# Ancients (user 2026-09-30): Sylvaroth about 6 m tall (antler tips).
	"sylvaroth":6.0,"gaiathyr":6.0}
## Reference person for the size check (an upright box of this height and depth).
const PERSON_M := 1.75
const PERSON_DEPTH_M := 0.3
## A factor within 1 +- TOLERANCE counts as plausible.
const TOLERANCE := 0.15
## Texels per camera-plane metre of the Blender prop renders (world_props.py
## PX_PER_METRE), rendered at the game camera's elevation.
const PROP_PX_PER_M := 24.0
## Model heights of the catalogue props, per prop set (world_props.py, prop_sets.py).
const PROVENANCES := ["res://assets/runtime/world/props/blender/provenance.json",
	"res://assets/runtime/world/props/ruins/provenance.json","res://assets/runtime/world/props/flora/provenance.json",
	"res://assets/runtime/world/props/aquatic/provenance.json"]
## Creature render profiles (camera elevation, ortho scale) of the pipeline.
const PROFILES := "res://../tools/blender_pixel/profiles/"
## A creature's still frame: the first of these clips it has.
const IDLE_CLIPS := ["idle_south","idle_loop_south","perch_south"]
const CREATURES := {"slime":"res://assets/runtime/creatures/slime/v4/",
	"moosling":Moosling.DATA_ROOT,"fadenfuchs":Fadenfuchs.DATA_ROOT,
	"glutkaefer":Glutkaefer.DATA_ROOT,"eisschnepfe":Eisschnepfe.DATA_ROOT,"kieselmolch":Kieselmolch.DATA_ROOT}
const VIEWPORT := Vector2i(1280,800)
const GAP_M := 0.8
const ROW_MAX_M := 14.0
const FRAME_MARGIN_PX := 56
const FLOOR_MARGIN_M := 2.5
const LABEL_FORWARD_M := 0.9
const LABEL_CLEARANCE_M := 0.4
const LABEL_FONT_PX := 14
## Band around an object's feet (m) that still belongs to it when measuring.
const FOOT_BAND_M := 0.25
## Clear colour of the measuring pass and the tolerance of "background".
const KEY := Color(1.0,0.0,1.0)
const KEY_TOLERANCE := 0.03
const SETTLE_FRAMES := 12
const DAY := 0.0
const NIGHT := 1.0

var app: Node
var stage: Node3D
var floor_node: MeshInstance3D
var labels: Array[Label3D] = []
## Stage objects: name, kind, node, width_m, screen_m (expected on-screen
## height in camera-plane metres, for layout), below_m (on-screen reach below
## the anchor: base rows in front of the stand), true_m (the model's correct
## projection, camera-plane metres), elevation (its render's, radians),
## model_m, shadow (contact shadow hidden while measuring), px.
var items: Array[Dictionary] = []
var players: Array[Dictionary] = []
var directory := ""
var preset := DEFAULT_PRESET
var tag := ""
## Forced prop texel scale or camera size (0: fit the stage).
var forced_scale := 0
var forced_size := 0.0
var clipped := false
var catalog_props := {}
var provenance := {}
var sin_e := CardinalFacing.VIEW_SIN
var cos_e := CardinalFacing.VIEW_COS
## Screen right and toward the camera on the ground (the prop shader's axes).
var right := Vector3(cos(CardinalFacing.SCREEN_YAW),0.0,-sin(CardinalFacing.SCREEN_YAW))
var toward := Vector3(sin(CardinalFacing.SCREEN_YAW),0.0,cos(CardinalFacing.SCREEN_YAW))

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var entries := _entries()
	root.size = VIEWPORT
	# A background window stops drawing on macOS: keep this one on top.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	# Only the 3D view: no title backdrop, menu or HUD.
	app.backdrop.hide()
	app.ui_layer.hide()
	stage = Node3D.new()
	stage.name = "PropStage"
	app.add_child(stage)
	_add_player(0)
	_layout(_groups(entries))
	var px_per_m := _frame_camera()
	for item: Dictionary in items+players: _label(item,px_per_m)
	directory = ProjectSettings.globalize_path("res://../artifacts/prop-stage")
	DirAccess.make_dir_recursive_absolute(directory)
	px_per_m = await _measure(px_per_m)
	await _shot("day",DAY)
	await _shot("night",NIGHT)
	_report(px_per_m)
	quit(0)

# --- Entries ---------------------------------------------------------------------

func _entries() -> Array:
	var chosen: Array = PRESETS[DEFAULT_PRESET]
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--tag="): tag = argument.trim_prefix("--tag=")
		elif argument.begins_with("--scale="): forced_scale = int(argument.trim_prefix("--scale="))
		elif argument.begins_with("--size="): forced_size = float(argument.trim_prefix("--size="))
		elif PRESETS.has(argument):
			chosen = PRESETS[argument]
			preset = argument
		elif not argument.begins_with("--"):
			chosen = Array(argument.split(","))
			preset = "custom"
	if tag.is_empty(): tag = preset
	return chosen

## One group of stage objects per entry (a furniture entry: its rotations).
func _groups(entries: Array) -> Array:
	var groups: Array = []
	for entry: String in entries:
		var parts := entry.split(":")
		var name := parts[1].get_slice("@",0) if parts.size()==2 else ""
		var variant := parts[1].get_slice("@",1) if parts.size()==2 and parts[1].contains("@") else ""
		var group: Array[Dictionary] = []
		match parts[0] if parts.size()==2 else "":
			"furniture":
				var furniture: Dictionary = _json(FurnitureSprites.MANIFEST).get("pieces",{})
				for rot: int in ([int(variant)] if variant!="" else [0,1,2,3]):
					var prop := FurnitureSprites.prop(name,rot)
					if prop.is_empty(): continue
					var model := -1.0
					for row: Dictionary in furniture.get(name,[]):
						if int(row.rot)==rot: model = float(row.get("height_m",-1.0))
					group.append(_sprite_object("%s r%d" % [name,rot],name,prop,model))
			"prop":
				if catalog_props.is_empty():
					for prop: Dictionary in WorldPropCatalog.load_default().props: catalog_props[prop.id] = prop
					for path: String in PROVENANCES: provenance.merge(_json(path).get("assets",{}))
				if catalog_props.has(name):
					var prop: Dictionary = catalog_props[name]
					group.append(_sprite_object(name.trim_prefix("bp_"),str(prop.category),prop,
						float((provenance.get(name,{}) as Dictionary).get("height_m",-1.0))))
			"creature":
				if CREATURES.has(name): group.append(_creature(name,variant))
			"ancient":
				var ancient := _ancient(name)
				if not ancient.is_empty(): group.append(ancient)
		if group.is_empty():
			push_warning("Prop stage: nothing to show for "+entry)
			continue
		groups.append(group)
	return groups

func _sprite_object(name: String, kind: String, prop: Dictionary, model: float) -> Dictionary:
	var texture: Texture2D = prop.texture
	var opaque := texture.get_image().get_used_rect().size.y
	# An upright quad: its height shows foreshortened by the camera.
	var row_screen := WorldPropScatter.row_metres(prop)*cos_e
	var node := WorldPropScatter.sprite(prop,false)
	var shadow := Node3D.new()
	for contact: Node3D in WorldPropScatter.contact_shadows(prop,false): shadow.add_child(contact)
	node.add_child(shadow)
	return {"name":name,"kind":kind,"node":node,"shadow":shadow,"model_m":model,
		"width_m":texture.get_width()*float(prop.pixel_size),"screen_m":texture.get_height()*row_screen,
		"below_m":(texture.get_height()-float((prop.anchor as Vector2).y))*row_screen,
		"true_m":opaque/PROP_PX_PER_M,"elevation":asin(sin_e)}

## A creature as the game builds it (MobDirector), AI off, at its first idle
## frame; its correct projection comes from its render profile.
func _creature(kind: String, variant: String) -> Dictionary:
	var entity := Entity.create("stage_"+kind,kind,1,"nature","wild",1.0)
	var ground := func(x: float, z: float, _from_y: float) -> Dictionary: return {"position":Vector3(x,0.0,z),"normal":Vector3.UP}
	var reference: CharacterBody3D = players[0].node
	# Untyped: the creature classes share visual and contact_shadow, not a base.
	var node
	match kind:
		"slime":
			var slime := SlimeMotion.new()
			stage.add_child(slime)
			var brain := SlimeBrain.new()
			slime.add_child(brain)
			brain.configure(slime,entity,variant if variant!="" else "normal",reference,ground,1)
			brain.set_physics_process(false)
			# The slime pushes its frame to its colour shader in render_pose
			# (normally from _physics_process); it starts in "spawn".
			slime.state = "idle"
			slime.render_pose()
			node = slime
		"moosling":
			var moosling := Moosling.new()
			stage.add_child(moosling)
			moosling.configure(entity,reference,ground,1)
			node = moosling
		"fadenfuchs":
			var fox := Fadenfuchs.new()
			fox.configure(entity,reference,ground,1,variant=="juvenile")
			stage.add_child(fox)
			node = fox
		"glutkaefer","eisschnepfe","kieselmolch":
			var mob: FragmentMob = {"glutkaefer":Glutkaefer,"eisschnepfe":Eisschnepfe,"kieselmolch":Kieselmolch}[kind].new()
			# Glows in its Ancient's force, as spawned in the game.
			entity.primary_element = AncientRegistry.fragment_element(kind)
			mob.configure(entity,reference,ground,1,Vector3.ZERO)
			stage.add_child(mob)
			node = mob
	node.set_physics_process(false)
	var visual: AnimatedSprite3D = node.visual
	# Its idle clip facing south (not a spawn or enter clip).
	for clip: String in IDLE_CLIPS:
		if visual.sprite_frames.has_animation(clip):
			visual.play(clip)
			break
	visual.pause()
	visual.frame = 0
	var used := _used_rect(visual.sprite_frames.get_frame_texture(visual.animation,visual.frame))
	var root_path: String = CREATURES[kind] if not (kind=="fadenfuchs" and variant=="juvenile") else Fadenfuchs.JUVENILE_DATA_ROOT
	var library := _json(root_path+"library.json")
	var profile := _json(PROFILES+str(library.get("profile",""))+".json")
	var frame: Array = library.get("frame_size",[1,1])
	var render_px_per_m := float(frame[1])/float(profile.get("ortho_scale",1.0))
	return {"name":kind+(" "+variant if variant!="" else ""),"kind":kind,"node":node,"shadow":node.contact_shadow,"model_m":-1.0,
		"width_m":used.size.x*visual.pixel_size,"screen_m":used.size.y*visual.pixel_size*visual.scale.y*cos_e,"below_m":0.0,
		"true_m":used.size.y/render_px_per_m,"elevation":deg_to_rad(float(profile.get("camera_elevation_deg",35.264)))}

## The opaque part of a creature frame on its canvas: a frame of its own, or
## a sheet's (or a strip's) SheetFrame, which has no image of its own.
static func _used_rect(texture: Texture2D) -> Rect2i:
	var sheet := texture as SheetFrame
	if sheet==null: return texture.get_image().get_used_rect()
	var used := sheet.page.get_image().get_region(sheet.region).get_used_rect()
	return Rect2i(used.position+sheet.at,used.size)

## An Ancient as its stage builds it (AncientActor), in its rest pose facing south.
func _ancient(id: String) -> Dictionary:
	if not FileAccess.file_exists(AncientActor.data_root(id)+"library.json"): return {}
	var actor := AncientActor.new()
	actor.ancient_id = id
	stage.add_child(actor)
	if actor.data.is_empty():
		actor.queue_free()
		return {}
	actor.play(str(actor.runtime.rest_clip))
	actor._physics_process(0.0)
	actor._process(0.0)
	var visual := actor.visual
	var used := _used_rect(visual.sprite_frames.get_frame_texture(visual.animation,visual.frame))
	var library := _json(AncientActor.data_root(id)+"library.json")
	var profile := _json(PROFILES+str(library.get("profile",""))+".json")
	# The master stands at the game texel density: its render texels are game texels.
	return {"name":id,"kind":id,"node":actor,"shadow":actor.feet,"model_m":-1.0,
		"width_m":used.size.x*visual.pixel_size,"screen_m":used.size.y*visual.pixel_size*visual.scale.y*cos_e,"below_m":0.0,
		"true_m":used.size.y*visual.pixel_size,"elevation":deg_to_rad(float(profile.get("camera_elevation_deg",35.264)))}

# --- Layout ----------------------------------------------------------------------

## Rows along the screen's right axis, each led by a player; a group never
## splits; later rows stand further back.
func _layout(groups: Array) -> void:
	var rows: Array = [[]]
	var along := float(players[0].width_m)+GAP_M
	for group: Array in groups:
		var width := 0.0
		for object: Dictionary in group: width += float(object.width_m)+GAP_M
		if along+width>ROW_MAX_M and not (rows[-1] as Array).is_empty():
			rows.append([])
			along = float(players[0].width_m)+GAP_M
		(rows[-1] as Array).append_array(group)
		along += width
	var tallest := 0.0
	var below := 0.0
	for index in range(rows.size()):
		tallest = maxf(tallest,float(_add_player(index).screen_m))
		for object: Dictionary in rows[index]:
			tallest = maxf(tallest,float(object.screen_m))
			below = maxf(below,float(object.below_m))
	var pitch := (tallest+below+LABEL_CLEARANCE_M)/sin_e+LABEL_FORWARD_M
	for index in range(rows.size()):
		var reference: Dictionary = players[index]
		var back := -toward*pitch*index
		(reference.node as Node3D).position = back+right*float(reference.width_m)*0.5
		along = float(reference.width_m)+GAP_M
		for object: Dictionary in rows[index]:
			var node: Node3D = object.node
			if node.get_parent()==null: stage.add_child(node)
			node.position = back+right*(along+float(object.width_m)*0.5)
			items.append(object)
			along += float(object.width_m)+GAP_M
	_add_floor()

func _add_player(row: int) -> Dictionary:
	if row<players.size(): return players[row]
	var reference: CharacterBody3D = PlayerScript.new()
	reference.name = "Player%d" % row
	stage.add_child(reference)
	reference.set_physics_process(false)
	reference.controls_enabled = false
	# A still idle frame: the breath would change the measured height.
	var visual: AnimatedSprite3D = reference.visual
	visual.pause()
	visual.frame = 0
	var used := _used_rect(visual.sprite_frames.get_frame_texture(visual.animation,visual.frame))
	var entry := {"name":"player","node":reference,"shadow":reference.contact_shadow,"width_m":used.size.x*visual.pixel_size,
		"screen_m":used.size.y*visual.pixel_size,"below_m":0.0}
	players.append(entry)
	return entry

## The natural floor look of a biome: its pack top and cliff side in its
## tone (the keys of a natural plate, PlateLook).
static func _biome_floor(biome: String) -> Array:
	var surface: Array = TerrainPresenter._surface(biome)
	var tone: String = ":"+(surface[1] as Color).to_html(false)
	return ["ntop:"+str(surface[0])+tone,"nside:"+TerrainPresenter._side_set(str(surface[0]))+tone]

func _add_floor() -> void:
	var low := Vector3.INF
	var high := -Vector3.INF
	for item: Dictionary in items+players:
		var at: Vector3 = (item.node as Node3D).position
		low = low.min(at)
		high = high.max(at)
	var look: Array = _biome_floor(str(FLOOR_BIOMES[preset])) if FLOOR_BIOMES.has(preset) else FLOORS.get(preset,FLOOR_LOOK)
	var boxes := StructureBoxes.new()
	boxes.box(Vector3(low.x-FLOOR_MARGIN_M,-TerrainEdits.STEP_METRES,low.z-FLOOR_MARGIN_M),
		Vector3(high.x+FLOOR_MARGIN_M,0.0,high.z+FLOOR_MARGIN_M),str(look[0]),str(look[1]))
	floor_node = MeshInstance3D.new()
	floor_node.name = "Floor"
	floor_node.mesh = boxes.commit()
	stage.add_child(floor_node)

## Frames the stage at the largest integer texel scale of the props that
## fits (or the forced scale/size), centred, for the requested window size
## (the window may still be resizing); returns planned image pixels per
## camera-plane metre (_measure takes the real value from the image).
func _frame_camera() -> float:
	var camera: Camera3D = app.camera
	var image := Vector2(root.size)
	var centre := Vector3.ZERO
	for item: Dictionary in items+players: centre += (item.node as Node3D).position
	app.focus = centre/float(items.size()+players.size())
	app.place_camera()
	# At size 1 the view (the project's content size, which the window
	# scales to the image) spans view.y units per camera-plane metre.
	var view := root.get_visible_rect().size
	camera.size = 1.0
	var low := Vector2.INF
	var high := -Vector2.INF
	for item: Dictionary in items+players:
		var node: Node3D = item.node
		var half: float = item.width_m*0.5
		var foot := camera.unproject_position(node.position)
		var label := camera.unproject_position(node.position+toward*LABEL_FORWARD_M)
		for at: Vector2 in [camera.unproject_position(node.position-right*half),camera.unproject_position(node.position+right*half),
				foot-Vector2(0,float(item.screen_m)*view.y),foot+Vector2(0,float(item.below_m)*view.y),
				label+Vector2(0,LABEL_CLEARANCE_M*view.y)]:
			low = low.min(at)
			high = high.max(at)
	var span := (high-low)/view.y
	var room := image-Vector2.ONE*2.0*FRAME_MARGIN_PX
	var fit := minf(room.x/span.x,room.y/span.y)
	var scale := floorf(fit/PROP_PX_PER_M)
	var px_per_m := scale*PROP_PX_PER_M if scale>=1.0 else fit
	if forced_scale>0: px_per_m = forced_scale*PROP_PX_PER_M
	elif forced_size>0.0: px_per_m = image.y/forced_size
	if px_per_m>fit:
		clipped = true
		push_warning("Prop stage: the forced scale/size clips the stage; heights at the edge are cut")
	# Shift the view onto the extent's middle (camera-plane metres).
	var middle := ((low+high)*0.5-view*0.5)/view.y
	var basis := camera.global_transform.basis
	camera.position += basis.x*middle.x-basis.y*middle.y
	camera.size = image.y/px_per_m
	return px_per_m

func _label(item: Dictionary, px_per_m: float) -> void:
	var label := Label3D.new()
	label.text = str(item.name)
	label.font = Typography.SCREEN_REGULAR
	label.font_size = LABEL_FONT_PX
	label.pixel_size = 1.0/px_per_m
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.outline_size = 4
	label.modulate = Color("f4dfb5")
	label.outline_modulate = Color("11172d")
	label.position = (item.node as Node3D).position+toward*LABEL_FORWARD_M
	stage.add_child(label)
	labels.append(label)

# --- Passes ----------------------------------------------------------------------

## Measuring pass: no floor, labels or contact shadows, a key-coloured clear;
## each object's opaque height in image pixels inside its own band. Returns
## the image's real pixels per camera-plane metre.
func _measure(planned_px_per_m: float) -> float:
	_atmosphere(DAY)
	_show_extras(false)
	app.environment_settings.background_color = KEY
	var image := await _frame_image()
	var camera: Camera3D = app.camera
	var px_per_m := float(image.get_height())/camera.size
	if not is_equal_approx(px_per_m,planned_px_per_m): push_warning("Prop stage: the window is %s, not %s" % [image.get_size(),root.size])
	var scale := float(image.get_height())/root.get_visible_rect().size.y
	for item: Dictionary in items+players:
		var node: Node3D = item.node
		var half: float = item.width_m*0.5+GAP_M*0.5
		var foot := camera.unproject_position(node.position)*scale
		var x0 := int(camera.unproject_position(node.position-right*half).x*scale)
		var x1 := int(camera.unproject_position(node.position+right*half).x*scale)
		var top := int(foot.y-(float(item.screen_m)+LABEL_CLEARANCE_M)*px_per_m)
		var bottom := int(foot.y+(float(item.below_m)+FOOT_BAND_M)*px_per_m)
		item["px"] = _opaque_height(image,Rect2i(x0,top,x1-x0,bottom-top))
	_show_extras(true)
	return px_per_m

func _show_extras(visible: bool) -> void:
	floor_node.visible = visible
	for label: Label3D in labels: label.visible = visible
	for item: Dictionary in items+players:
		if item.get("shadow")!=null: (item.shadow as Node3D).visible = visible

func _opaque_height(image: Image, rect: Rect2i) -> int:
	rect = rect.intersection(Rect2i(Vector2i.ZERO,image.get_size()))
	var first := -1
	var last := -1
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var c := image.get_pixel(x,y)
			if absf(c.r-KEY.r)>KEY_TOLERANCE or absf(c.g-KEY.g)>KEY_TOLERANCE or absf(c.b-KEY.b)>KEY_TOLERANCE:
				if first<0: first = y
				last = y
				break
	return last-first+1 if first>=0 else 0

func _shot(name: String, night: float) -> void:
	_atmosphere(night)
	var image := await _frame_image()
	var path := directory+"/"+tag+"_"+name+".png"
	image.save_png(path)
	print("Captured ",path)

func _atmosphere(night: float) -> void:
	app.apply_atmosphere(night)
	for entry: Dictionary in players: entry.node.glow.set_night_factor(night)

func _frame_image() -> Image:
	for i in range(SETTLE_FRAMES): await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _json(path: String) -> Dictionary:
	var file := path if path.begins_with("res://") and not path.contains("..") else ProjectSettings.globalize_path(path)
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null
	return data if data is Dictionary else {}

# --- Report ----------------------------------------------------------------------

func _report(px_per_m: float) -> void:
	var lines: Array[String] = []
	lines.append("Prop stage '%s' (%s): %.1f px per camera-plane metre (prop texels x%.2f)%s, %s" % [tag,preset,px_per_m,
		px_per_m/PROP_PX_PER_M," CLIPPED" if clipped else "",Time.get_datetime_string_from_system()])
	var player_px := float(players[0].px)
	if player_px<=0.0:
		lines.append("ERROR: the player was not measured (0 px); no size check.")
		_write(lines)
		return
	var player_m := player_px/px_per_m
	var player_reads := (player_m-PERSON_DEPTH_M*sin_e)/cos_e
	lines.append("Player: %d px = %.2f m on screen; beside correctly projected geometry it reads as a %.2f m upright figure (reference person %.2f m)." % [int(player_px),player_m,player_reads,PERSON_M])
	lines.append("%-18s %5s %8s %8s %7s %7s %10s %6s %6s %s" % ["object","px","screen_m","x_player","reads_m","model_m","expected_m","model","factor","screen"])
	for item: Dictionary in items:
		var ratio := float(item.px)/px_per_m/player_m
		# Its model's correct projection beside the person at its render's elevation.
		var elevation: float = item.elevation
		var person := PERSON_M*cos(elevation)+PERSON_DEPTH_M*sin(elevation)
		var factor := ratio/(float(item.true_m)/person)
		var model: float = item.model_m
		var range_text := "-"
		var model_note := "-"
		if EXPECTED_M.has(item.kind) and model>0.0:
			var bounds: Array = EXPECTED_M[item.kind]
			range_text = "%.2f-%.2f" % [bounds[0],bounds[1]]
			model_note = "ok" if model>=float(bounds[0]) and model<=float(bounds[1]) else ("low" if model<float(bounds[0]) else "high")
		var screen_note := "ok" if absf(factor-1.0)<=TOLERANCE else ("looks smaller" if factor<1.0 else "looks larger")
		if TARGET_READS_M.has(item.name):
			var target: float = TARGET_READS_M[item.name]
			range_text = "%.2f read" % target
			var off := ratio*player_reads/target-1.0
			screen_note = "ok (target)" if absf(off)<=TOLERANCE else ("below target" if off<0.0 else "above target")
		lines.append("%-18s %5d %8.2f %8.2f %7.2f %7s %10s %6s %6.2f %s" % [item.name,int(item.px),float(item.px)/px_per_m,ratio,
			ratio*player_reads,"%.2f" % model if model>0.0 else "-",range_text,model_note,factor,screen_note])
	_write(lines)

func _write(lines: Array[String]) -> void:
	var text := "\n".join(lines)
	print(text)
	var file := FileAccess.open(directory+"/"+tag+"_sizes.txt",FileAccess.WRITE)
	file.store_string(text+"\n")
