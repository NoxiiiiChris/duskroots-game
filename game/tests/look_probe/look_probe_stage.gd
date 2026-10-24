class_name LookProbeStage
extends Node3D
## Scene 1 of the look probe (visual-finish.md §16.11, user 2026-10-18): a
## forest edge by a lake with a house, its window and a lantern, laid out as
## the workshop's light lab (user pick "A", 2026-10-18): the house and its
## window left, the build kit's lantern in the middle with the Rifthollow
## beside it, the lake below right, the forest edge with a broad crown above
## right. Real terrain (contour mesher and presenter, visual only, no
## collision), catalogue trees and rocks, a house of build-kit boxes; the
## camera, sun and atmosphere are the App's. A style reference only: never
## part of a world, never in the game before A8.5.

const PlayerScript := preload("res://scripts/gameplay/player.gd")
## Stage size in chunks of 8 x 8 cells (2 m): wide enough for the view at the
## widest zoom (24 m) round the centre.
const CHUNKS := 5
const SEED := 1
## The ice depths TerrainPresenter.array_mesh reads per chunk (9 x 9; no ice here).
const ICE_DEPTH_SAMPLES := 81
const CELL_METRES := 2.0
## The view's centre in every shot (app.focus).
const CENTRE := Vector3(CHUNKS*8*CELL_METRES*0.5,0.0,CHUNKS*8*CELL_METRES*0.5)

## Where things stand: ground points in screen metres right and down of the
## view centre at the default zoom (ground_at).
const LANTERN_AT := Vector2(1.2,2.4)
const FIGURE_AT := Vector2(-0.4,2.7)
const HOUSE_AT := Vector2(-8.4,-1.2)
const LAKE_AT := Vector2(9.5,6.2)
## The lake (metres on the ground): its radius, the shallow shelf inside the
## bank and the deep middle; levels in 0.25 m steps (the bank is level 0).
const LAKE_RADIUS := 7.5
const LAKE_SHELF := 2.0
const LAKE_DEEP := 3.0
const WATER_LEVEL := -1
const SHELF_LEVEL := -2
const BED_LEVEL := -5
const DEEP_LEVEL := -8
## The forest floor lies above this screen line (y = FOREST_Y + FOREST_SLOPE * x).
const FOREST_Y := -6.0
const FOREST_SLOPE := 0.45
## Trees, bushes, ferns, flowers and rocks: catalogue id, screen position,
## flipped. The forest edge runs above right, the broad crown in front of it.
const PROPS := [
	["bp_tree_03",Vector2(7.0,-1.2),false],
	["bp_tree_00",Vector2(12.5,-4.0),false],
	["wood_broadleaf_round_a_r1",Vector2(3.0,-5.6),false],
	["bp_tree_04",Vector2(16.8,-1.8),true],
	["bp_tree_00",Vector2(9.0,-7.6),true],
	["wood_broadleaf_oak_a_r0",Vector2(14.6,-7.4),false],
	["bp_tree_01",Vector2(19.6,-5.0),false],
	["bp_tree_04",Vector2(5.8,-9.4),false],
	["wood_birch_a_r0",Vector2(0.2,-8.6),false],
	["wood_conifer_slim_a_r1",Vector2(18.0,-9.6),false],
	["bp_tree_03",Vector2(11.6,-10.4),true],
	["wood_birch_a_r0",Vector2(21.6,1.2),true],
	["wood_broadleaf_round_a_r1",Vector2(-15.5,-8.4),true],
	["bp_tree_04",Vector2(-3.2,-9.6),false],
	["bp_bush_55",Vector2(4.6,-2.8),false],
	["bp_bush_45",Vector2(10.4,-2.6),true],
	["wood_berry_bush_a_r1",Vector2(15.2,-0.4),false],
	["bp_bush_51",Vector2(1.4,-4.2),false],
	["flora_bush_round_a_r0",Vector2(13.6,1.0),false],
	["flora_fern_a_r0",Vector2(8.6,-3.2),false],
	["flora_fern_a_r2",Vector2(6.2,-4.6),true],
	["flora_fern_b_r1",Vector2(11.8,-2.0),false],
	["flora_flower_white_r0",Vector2(-4.6,1.6),false],
	["flora_flower_yellow_r1",Vector2(-5.4,2.6),false],
	["bp_rock_04_moss",Vector2(-4.4,5.7),false],
	["bp_rock_02_moss",Vector2(15.4,2.6),false],
	["bp_rock_01_moss",Vector2(-6.2,7.2),true],
]
## The build kit's lantern (StructurePieces "lantern"): post, shade and cap.
const LANTERN_POST := 0.08
const LANTERN_HEIGHT := 1.4
const LANTERN_SHADE := 0.2
const LANTERN_SHADE_TOP := 1.62
const LANTERN_CAP_TOP := 1.67
const LANTERN_GLOW := Color(1.0,0.74,0.46)
## The figure's own pixels for its shadow twins: its card's reach round the
## feet (the sprite depth plane stands 0.35 m before them, the frame 1.7 m
## wide).
const FIGURE_REACH := 0.9
## Today's lantern light (StructurePieces._light and update_lights): 1.5 m
## up, warm, its strength following the night.
const LANTERN_LIGHT_HEIGHT := 1.5
const LANTERN_RANGE := 5.0
const LANTERN_DECAY := 1.6
const LANTERN_DAY_ENERGY := 0.15
const LANTERN_NIGHT_ENERGY := 1.4
var lantern_light: OmniLight3D
var lantern_shade: MeshInstance3D
var lantern_body: MeshInstance3D

var player: CharacterBody3D
var house: LookProbeHouse
## World positions of the lantern's foot and light.
var lantern_foot := Vector3.ZERO
var lantern_light_at := Vector3.ZERO
## The broad crown's tree node (shafts fall through its canopy).
var crown_tree: Node3D
var props: Array[Node3D] = []
## The catalogue entries of `props`, in the same order.
var prop_data: Array[Dictionary] = []
var cells := {}

## A ground point shown `screen` metres right and down of the view centre.
static func ground_at(screen: Vector2) -> Vector3:
	return CENTRE+CardinalFacing.screen_to_world(Vector2(screen.x,screen.y/CardinalFacing.VIEW_SIN))

func build() -> void:
	cells = _cells()
	_build_terrain()
	_build_props()
	_build_lantern()
	house = LookProbeHouse.new()
	house.name = "House"
	house.position = ground_at(HOUSE_AT)
	add_child(house)
	house.build()
	player = still_figure(self,ground_at(FIGURE_AT))

## The Rifthollow standing still at `at` under `parent`: one frame for every
## variant and shot (the probe's materials take the frame once; the body's
## physics tick, which updates its own, is off).
static func still_figure(parent: Node3D, at: Vector3) -> CharacterBody3D:
	var figure: CharacterBody3D = PlayerScript.new()
	parent.add_child(figure)
	figure.set_physics_process(false)
	figure.controls_enabled = false
	figure.position = at
	figure.visual.stop()
	figure.visual.frame = 0
	return figure

## Cells of the whole stage (every chunk sees all of them, so the seams agree
## as in the game).
func _cells() -> Dictionary:
	var result := {}
	var side := CHUNKS*8
	var lake := ground_at(LAKE_AT)
	for y in range(side):
		for x in range(side):
			var centre := (Vector2(x,y)+Vector2(0.5,0.5))*CELL_METRES
			var screen := CardinalFacing.world_to_screen(Vector3(centre.x,0.0,centre.y)-CENTRE)
			screen.y *= CardinalFacing.VIEW_SIN
			var cell := {"level":0,"kind":"ground","biome":"forest" if screen.y<FOREST_Y+FOREST_SLOPE*screen.x else "grass"}
			var from_lake := centre.distance_to(Vector2(lake.x,lake.z))
			if from_lake<LAKE_RADIUS:
				var level := SHELF_LEVEL
				if from_lake<LAKE_RADIUS-LAKE_SHELF: level = BED_LEVEL
				if from_lake<LAKE_DEEP: level = DEEP_LEVEL
				cell = {"level":level,"kind":"water_deep" if level==DEEP_LEVEL else "water_shallow","biome":"water",
					"water":WATER_LEVEL,"climate":"grass","frost":0.0}
			result[Vector2i(x,y)] = cell
	return result

## One visual mesh per chunk (the cliff stage's path; no collision).
func _build_terrain() -> void:
	terrain_chunks(self,cells,CHUNKS)

## The ground of `cells` as one visual mesh per chunk of a `chunks` square
## under `parent`; `water` (TerrainWater's window: "columns") lays its pools
## in as flood columns, lava pools drawn by the lava shader. Returns the
## chunks' meshes.
static func terrain_chunks(parent: Node3D, of_cells: Dictionary, chunks: int, water: Dictionary = {}) -> Array[MeshInstance3D]:
	var depths := PackedFloat32Array()
	depths.resize(ICE_DEPTH_SAMPLES)
	var edits := TerrainWater.merge_pools({},water)
	var meshes: Array[MeshInstance3D] = []
	for cy in range(chunks):
		for cx in range(chunks):
			var data := TerrainContourMesher.mesh(of_cells,cx*8,cy*8,SEED,edits,[],water)
			var visual := MeshInstance3D.new()
			visual.name = "Chunk_%d_%d" % [cx,cy]
			visual.mesh = TerrainPresenter.array_mesh(data,of_cells,depths,cx*8,cy*8)
			parent.add_child(visual)
			meshes.append(visual)
	return meshes

func _build_props() -> void:
	var catalog := WorldPropCatalog.shared()
	for entry: Array in PROPS:
		var prop := catalog.by_id(str(entry[0]))
		if prop.is_empty():
			push_warning("Look probe: no catalogue prop "+str(entry[0]))
			continue
		var node := prop_node(prop,bool(entry[2]))
		node.position = ground_at(entry[1] as Vector2)
		add_child(node)
		props.append(node)
		prop_data.append(prop)
		if crown_tree==null and str(entry[0])=="bp_tree_03": crown_tree = node

func _build_lantern() -> void:
	lantern_foot = ground_at(LANTERN_AT)
	lantern_light_at = lantern_foot+Vector3(0.0,LANTERN_LIGHT_HEIGHT,0.0)
	var boxes := StructureBoxes.new()
	var post := LANTERN_POST*0.5
	var shade := LANTERN_SHADE*0.5
	var cap := shade+0.02
	boxes.box(Vector3(-post,0.0,-post),Vector3(post,LANTERN_HEIGHT,post),"top:dark_planks","side:dark_planks")
	boxes.box(Vector3(-cap,LANTERN_SHADE_TOP,-cap),Vector3(cap,LANTERN_CAP_TOP,cap),"top:dark_planks","side:dark_planks")
	lantern_body = MeshInstance3D.new()
	lantern_body.name = "Lantern"
	lantern_body.mesh = boxes.commit()
	lantern_body.position = lantern_foot
	add_child(lantern_body)
	# The shade on its own, so the probe can give it a glowing look.
	var glass := StructureBoxes.new()
	glass.box(Vector3(-shade,LANTERN_HEIGHT,-shade),Vector3(shade,LANTERN_SHADE_TOP,shade),"glow:"+LANTERN_GLOW.to_html(false),"glow:"+LANTERN_GLOW.to_html(false))
	lantern_shade = MeshInstance3D.new()
	lantern_shade.name = "LanternShade"
	lantern_shade.mesh = glass.commit()
	lantern_shade.position = lantern_foot
	add_child(lantern_shade)
	lantern_light = OmniLight3D.new()
	lantern_light.name = "LanternLight"
	lantern_light.light_color = StructurePieces.WARM_LIGHT
	lantern_light.omni_range = LANTERN_RANGE
	lantern_light.omni_attenuation = LANTERN_DECAY
	lantern_light.shadow_enabled = false
	lantern_light.position = lantern_light_at
	add_child(lantern_light)

## Today's night on the stage's own lights and the figure's glow (what
## App.apply_atmosphere does for the game's player and structures).
func set_night(night: float) -> void:
	var amount := clampf(night,0.0,1.0)
	lantern_light.light_energy = lerpf(LANTERN_DAY_ENERGY,LANTERN_NIGHT_ENERGY,amount)
	player.glow.set_night_factor(amount)

## What casts shadow twins (LookProbeTwins): the figure at its current
## frame and every catalogue prop, each with its frame, its size, the feet's
## place in it and its standing height.
func casters() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var figure := figure_caster(player)
	if not figure.is_empty(): result.append(figure)
	for i in range(props.size()): result.append(prop_caster(props[i],prop_data[i],bool(PROPS[i][2])))
	return result

## A catalogue prop as a node: its sprite (`element` tints its crystal
## texels, WorldPropScatter) and its contact shadows.
static func prop_node(prop: Dictionary, flip: bool, element: String = "") -> Node3D:
	var node := Node3D.new()
	node.name = str(prop.id)
	node.add_child(WorldPropScatter.sprite(prop,flip,element))
	for contact: Node3D in WorldPropScatter.contact_shadows(prop,flip): node.add_child(contact)
	return node

## The figure at its current frame as a shadow twins' caster ({} without one).
static func figure_caster(figure: CharacterBody3D) -> Dictionary:
	var visual: AnimatedSprite3D = figure.visual
	if visual==null or visual.sprite_frames==null or not visual.sprite_frames.has_animation(visual.animation): return {}
	var frame := visual.sprite_frames.get_frame_texture(visual.animation,visual.frame)
	var caster := _caster(figure.global_position,frame,visual.pixel_size,visual.pixel_size,_figure_anchor(visual,frame))
	caster["radius_m"] = FIGURE_REACH
	caster["figure"] = true
	return caster

## A catalogue prop standing at `node` as a shadow twins' caster.
static func prop_caster(node: Node3D, prop: Dictionary, flip: bool) -> Dictionary:
	var caster := _caster(node.global_position,prop.texture,float(prop.pixel_size),float(prop.pixel_size),prop.anchor)
	if flip:
		var anchor: Vector2 = caster.anchor_uv
		caster["anchor_uv"] = Vector2(1.0-anchor.x,anchor.y)
	caster["flip"] = flip
	caster["radius_m"] = maxf(float(prop.get("collision_radius",0.0)),float(caster.size_m.x)*0.5)
	var sprite := node.get_child(0) as GeometryInstance3D
	if sprite!=null: caster["material"] = sprite.material_override
	return caster

## The figure's feet in its frame (pixels): AssetCatalog.apply_pivot's
## offset (centred; a sprite's offset runs up in y).
static func _figure_anchor(visual: AnimatedSprite3D, frame: Texture2D) -> Vector2:
	var size := Vector2(frame.get_size())
	return Vector2(size.x*0.5-visual.offset.x,size.y*0.5+visual.offset.y)

static func _caster(foot: Vector3, texture: Texture2D, width_px: float, height_px: float, anchor: Vector2) -> Dictionary:
	var size := Vector2(texture.get_size())
	return {"foot":foot,"texture":texture,"flip":false,"size_m":Vector2(size.x*width_px,size.y*height_px),
		"anchor_uv":anchor/size,"height_m":maxf(anchor.y-float(_top_row(texture)),1.0)*height_px}

## The first opaque row of a texture (read back once per texture).
static var _top_rows := {}
static func _top_row(texture: Texture2D) -> int:
	if not _top_rows.has(texture): _top_rows[texture] = texture.get_image().get_used_rect().position.y
	return int(_top_rows[texture])
