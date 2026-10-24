class_name LookProbeCave
extends Node3D
## Scene 2 of the look probe (visual-finish.md §16.11, user 2026-10-18): a
## cave hall with lava and crystals in the frost element, laid out as the
## user's pick "A, one hall": a lava pool with its ash ring above right,
## frost crystals at the left wall with a Glimmfalter swarm, glowing fungi
## and moss in front, the rift gate as the way back in the back wall, the
## Rifthollow at the lava's shore between warm and cold. Real terrain (a
## stone floor, rock round it that the cave view cuts at 1.5 m, the pool laid
## in as the water model's pool columns and drawn by the lava shader),
## catalogue props, the game's rift gate and Glimmfalter. The lights stand
## here with today's values (CaveFindLook, RiftGates, PlayerGlow);
## LookProbeCaveLook sets the variants. A style reference only: never part
## of a world, never in the game before A8.5.

## Stage size in chunks of 8 x 8 cells (2 m), and its centre (the hall's).
const CHUNKS := 4
const CELL_METRES := LookProbeStage.CELL_METRES
const CENTRE := Vector3(CHUNKS*8*CELL_METRES*0.5,0.0,CHUNKS*8*CELL_METRES*0.5)
## The cave's element (user 2026-10-18: frost tints the crystals and the rift).
const ELEMENT := "frost"
## The hall: a rounded blob in screen metres round the centre (half width,
## half height), its roundness (a superellipse's exponent) and the ripple of
## its outline (share of the radius, lobes, phase).
const HALL := Vector2(12.5,7.5)
const HALL_ROUNDNESS := 2.6
const HALL_RIPPLE := Vector3(0.07,5.0,0.8)
## Levels in 0.25 m steps: the floor, the rock round it, the pool's pit and
## its lava's surface.
const FLOOR_LEVEL := 0
const WALL_LEVEL := 24
const PIT_LEVEL := -4
const LAVA_LEVEL := -1
## The lava pool: its place (screen), its radius and the ash ring's (m).
const LAVA_AT := Vector2(5.5,-2.0)
const LAVA_RADIUS := 3.0
const ASH_RADIUS := 6.0
## A pool of water by the upper left wall and a frozen pool before the
## crystals (user 2026-10-23: caustics on the walls, a dimmer mirror on ice):
## their places (screen), radii (m), the level of their surfaces and of
## their beds.
const WATER_AT := Vector2(-9.6,-3.4)
const WATER_RADIUS := 2.8
const ICE_AT := Vector2(-7.4,2.1)
const ICE_RADIUS := 2.2
const POOL_LEVEL := -1
const POOL_BED_LEVEL := -3
## The pools' surface (m).
const POOL_HEIGHT := float(POOL_LEVEL)*0.25
## Where things stand (screen metres right and down of the centre).
const FIGURE_AT := Vector2(2.6,-0.2)
const MOTHS_AT := Vector2(-7.4,-0.6)
const MOTH_COUNT := 5
const MOTH_SEED := 3
## The rift gate: the back wall it sits in, found straight up the screen
## from this place, and the place of its variant on the floor before it.
const GATE_AT := Vector2(-2.5,0.0)
const GATE_FLOOR_AT := Vector2(-2.5,-5.4)
## A wall gate's tear runs level along the wall this high over the floor
## (m), so the cave view's cut at 1.5 m keeps most of it.
const GATE_HEIGHT := 0.6
const GATE_TIER := 2
const GATE_SEED := 0.37
## How far the wall is searched for from the gate's place (m).
const WALL_SEARCH_METRES := 30.0
## Props: catalogue id, screen place, flipped, role.
const CRYSTAL := "crystal"
const FUNGUS := "fungus"
const ROCK := "rock"
const PROPS := [
	["bp_crystal_37_snow",Vector2(-9.8,-2.2),false,CRYSTAL],
	["bp_crystal_14_snow",Vector2(-8.3,0.5),true,CRYSTAL],
	["bp_crystal_26_snow",Vector2(-10.6,1.6),false,CRYSTAL],
	["flora_ember_mushrooms_r0_ash",Vector2(-6.2,4.4),false,FUNGUS],
	["flora_ember_mushrooms_r2_ash",Vector2(-5.5,4.9),true,FUNGUS],
	["flora_ember_mushrooms_r1_ash",Vector2(-2.6,5.9),false,FUNGUS],
	["flora_ember_mushrooms_r3_ash",Vector2(-2.0,6.3),true,FUNGUS],
	["flora_ember_mushrooms_r0_ash",Vector2(-8.8,-4.6),true,FUNGUS],
	["volc_basalt_tall_r0_ash",Vector2(10.2,-5.2),false,ROCK],
	["volc_basalt_tall_r1_ash",Vector2(11.2,0.8),true,ROCK],
	["bp_rock_01_bare",Vector2(-11.8,-4.6),false,ROCK],
	["bp_rock_04_bare",Vector2(3.0,-6.8),true,ROCK],
	["bp_rock_02_bare",Vector2(11.8,4.4),false,ROCK],
	["bp_rock_05_bare",Vector2(-11.4,5.0),true,ROCK],
]
## One light per group of fungi (screen places) and per moss patch (screen
## place, ground radius m).
const FUNGUS_LIGHTS := [Vector2(-5.85,4.65),Vector2(-2.3,6.1),Vector2(-8.8,-4.6)]
const MOSS := [Vector3(-7.0,5.2,2.0),Vector3(-11.2,3.0,1.4),Vector3(0.6,6.4,1.5),Vector3(-5.2,-6.4,1.3)]
## Today's lights of what glows in a cave (CaveFinds: crystal 4 m, fungus 3 m;
## CaveFindLook's height and energy).
const CRYSTAL_RANGE := 4.0
const FUNGUS_RANGE := 3.0
const FIND_LIGHT_HEIGHT := 0.5
const FIND_LIGHT_ENERGY := 1.3
## Today's falloff of the finds' and the gate's lights (OmniLight3D's own).
const FIND_DECAY := 1.0
## The catalogue fungi's own glow (their glow texels' mean, brightened) as a light.
const FUNGUS_OWN_LIGHT := Color(1.0,0.45,0.22)
## The probe's own lights: the lava's over the middle of the pool's floor
## (the look sets its height) and its embers' higher up, the moss's just over
## a patch, the swarm's.
const EMBER_LIGHT_HEIGHT := 1.4
const MOSS_LIGHT_HEIGHT := 0.25
## Where the figure has seen the hall: a grid of visits over its floor (m).
const MEMORY_STRIDE := 2.0
const MOTH_ROLE := "look_probe"
## Shots (user 2026-10-18): the whole hall at today's zoom, and close at the
## lava's shore and at the crystals (the game's nearest zoom): the focus
## (screen place) and the camera's size (m).
## Since 2026-10-23 also close at the pools by the crystals, with the
## figure on the frozen pool's far rim (its mirror on the ice).
const SHOTS := {
	"wide":{"at":Vector2(0.0,0.0),"zoom":21.0},
	"lava":{"at":Vector2(3.4,-1.0),"zoom":14.5},
	"crystals":{"at":Vector2(-7.2,-0.4),"zoom":14.5},
	"pools":{"at":Vector2(-8.0,-0.8),"zoom":14.5,"figure_at":Vector2(-7.6,0.75)},
}

var cells := {}
## The water window of the pool (TerrainWater: "columns").
var water := {}
var chunks: Array[MeshInstance3D] = []
var player: CharacterBody3D
var props: Array[Node3D] = []
## The catalogue entries, flips and roles of `props`, in the same order.
var prop_data: Array[Dictionary] = []
var prop_flips: Array[bool] = []
var prop_roles: Array[String] = []
var crystal_lights: Array[OmniLight3D] = []
var fungus_lights: Array[OmniLight3D] = []
var moss_lights: Array[OmniLight3D] = []
var lava_light: OmniLight3D
var ember_light: OmniLight3D
var moth_light: OmniLight3D
var moths: Array[Glimmfalter] = []
var memory: CaveMemory
## The gate's two places: "wall" and "floor", each {rift, material, light,
## chips} as RiftGates shows it.
var gates := {}
var gate_shown := ""
var _rift_gates: RiftGates

## A ground point shown `screen` metres right and down of the hall's centre
## (on the floor; the pool's pit lies lower).
static func ground_at(screen: Vector2) -> Vector3:
	return CENTRE+CardinalFacing.screen_to_world(Vector2(screen.x,screen.y/CardinalFacing.VIEW_SIN))

## The lava pool's middle on its surface.
static func lava_centre() -> Vector3:
	return ground_at(LAVA_AT)+Vector3.UP*float(LAVA_LEVEL)*TerrainEdits.STEP_METRES

## The middle of the pool's floor (its pit).
static func lava_floor() -> Vector3:
	return ground_at(LAVA_AT)+Vector3.UP*float(PIT_LEVEL)*TerrainEdits.STEP_METRES

## The focus of `shot` on the floor.
static func focus(shot: String) -> Vector3:
	return ground_at(SHOTS[shot].at as Vector2)

func build() -> void:
	cells = _cells()
	water = {"columns":_lava_columns()}
	chunks = LookProbeStage.terrain_chunks(self,cells,CHUNKS,water)
	_build_props()
	player = LookProbeStage.still_figure(self,ground_at(FIGURE_AT))
	_build_lights()
	_build_gates()
	_build_memory()
	await _build_moths()
	view_on()

## The cave view as DepthCutaway.follow sets it for a figure on the floor:
## the rock above CAVE_CUT_METRES over it cut away, no view band.
static func view_on() -> void:
	var floor := float(FLOOR_LEVEL)*TerrainEdits.STEP_METRES
	CutawayGlobals.put("cave_cut",floor+DepthCutaway.CAVE_CUT_METRES)
	CutawayGlobals.put("cutaway_view_band",Vector4.ZERO)
	CutawayGlobals.put("cutaway_view_floor",floor)

## The hall's floor inside the blob, rock round it, the pool's pit with its
## ash ring.
func _cells() -> Dictionary:
	var result := {}
	var side := CHUNKS*8
	var pool := ground_at(LAVA_AT)
	var water_at := ground_at(WATER_AT)
	var ice_at := ground_at(ICE_AT)
	for y in range(side):
		for x in range(side):
			var centre := (Vector2(x,y)+Vector2(0.5,0.5))*CELL_METRES
			var cell := {"level":WALL_LEVEL,"kind":"ground","biome":"stone"}
			if _in_hall(centre):
				cell = {"level":FLOOR_LEVEL,"kind":"ground","biome":"stone"}
				var from_pool := centre.distance_to(Vector2(pool.x,pool.z))
				if from_pool<ASH_RADIUS: cell["biome"] = TerrainAsh.BIOME
				if from_pool<LAVA_RADIUS:
					cell["level"] = PIT_LEVEL
					# Biome map B: a cell holding lava; the ash beside it cracks densely.
					cell["lava"] = true
				# The pools as small lakes (a frost cave's are ice).
				if centre.distance_to(Vector2(water_at.x,water_at.z))<WATER_RADIUS:
					cell = {"level":POOL_BED_LEVEL,"kind":"water_shallow","biome":"water","water":POOL_LEVEL,"climate":"stone","frost":0.0}
				elif centre.distance_to(Vector2(ice_at.x,ice_at.z))<ICE_RADIUS:
					cell = {"level":POOL_BED_LEVEL,"kind":"ice","biome":"ice","water":POOL_LEVEL,"climate":"snow","frost":1.0}
			result[Vector2i(x,y)] = cell
	return result

## Whether a ground point (x, z) lies on the hall's floor.
static func _in_hall(point: Vector2) -> bool:
	var screen := CardinalFacing.world_to_screen(Vector3(point.x,0.0,point.y)-CENTRE)
	screen.y *= CardinalFacing.VIEW_SIN
	var angle := screen.angle()
	var reach := 1.0+HALL_RIPPLE.x*sin(angle*HALL_RIPPLE.y+HALL_RIPPLE.z)
	var shape := pow(absf(screen.x)/HALL.x,HALL_ROUNDNESS)+pow(absf(screen.y)/HALL.y,HALL_ROUNDNESS)
	return shape<pow(reach,HALL_ROUNDNESS)

## The pool's lava as the water model's pool columns (0.5 m) over its pit's
## cells: the surface at LAVA_LEVEL, the ground the pit's.
func _lava_columns() -> Dictionary:
	var result := {}
	var per_cell := int(CELL_METRES/TerrainEdits.COLUMN_METRES)
	for at: Vector2i in cells:
		if not (cells[at] as Dictionary).has("lava"): continue
		for dy in range(per_cell):
			for dx in range(per_cell):
				result[at*per_cell+Vector2i(dx,dy)] = Vector4i(LAVA_LEVEL,PIT_LEVEL,TerrainWater.FLAG_POOL|TerrainWater.FLAG_LAVA,0)
	return result

func _build_props() -> void:
	var catalog := WorldPropCatalog.shared()
	for entry: Array in PROPS:
		var prop := catalog.by_id(str(entry[0]))
		if prop.is_empty():
			push_warning("Look probe: no catalogue prop "+str(entry[0]))
			continue
		var role := str(entry[3])
		var node := LookProbeStage.prop_node(prop,bool(entry[2]),ELEMENT if role==CRYSTAL else "")
		node.position = ground_at(entry[1] as Vector2)
		add_child(node)
		props.append(node)
		prop_data.append(prop)
		prop_flips.append(bool(entry[2]))
		prop_roles.append(role)

func _build_lights() -> void:
	var frost: Color = RiftFx.style(ELEMENT).mid
	for i in range(props.size()):
		if prop_roles[i]==CRYSTAL:
			crystal_lights.append(_light("CrystalLight",props[i].position+Vector3.UP*FIND_LIGHT_HEIGHT,frost,FIND_LIGHT_ENERGY,CRYSTAL_RANGE))
	for at: Vector2 in FUNGUS_LIGHTS:
		fungus_lights.append(_light("FungusLight",ground_at(at)+Vector3.UP*FIND_LIGHT_HEIGHT,frost,FIND_LIGHT_ENERGY,FUNGUS_RANGE))
	for patch: Vector3 in MOSS:
		moss_lights.append(_light("MossLight",ground_at(Vector2(patch.x,patch.y))+Vector3.UP*MOSS_LIGHT_HEIGHT,frost,0.0,patch.z))
	var pool := lava_centre()
	lava_light = _light("LavaLight",pool,Color.WHITE,0.0,LAVA_RADIUS)
	ember_light = _light("EmberLight",pool+Vector3.UP*EMBER_LIGHT_HEIGHT,Color.WHITE,0.0,LAVA_RADIUS)
	moth_light = _light("MothLight",ground_at(MOTHS_AT)+Vector3.UP*Glimmfalter.CRUISE_ALTITUDE,frost,0.0,1.0)

func _light(name_base: String, at: Vector3, colour: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = name_base
	light.light_color = colour
	light.light_energy = energy
	light.omni_range = reach
	light.shadow_enabled = false
	light.light_specular = 0.0
	light.position = at
	add_child(light)
	return light

## The gate exactly as RiftGates shows a cave's way back (its light, a hard
## rift's chips on the floor, the overlay): once in the back wall and once on
## the floor before it; show_gate puts one on.
func _build_gates() -> void:
	_rift_gates = RiftGates.new()
	_rift_gates.name = "ProbeGates"
	add_child(_rift_gates)
	var up := CardinalFacing.screen_to_world(Vector2(0.0,-1.0)).normalized()
	var face := _wall_face(ground_at(GATE_AT),up)
	var normal := -up
	var wall := _rift("probe_gate_wall",TerrainRifts.WALL,face+Vector3.UP*GATE_HEIGHT,normal,normal.cross(Vector3.UP).normalized())
	var lying := _rift("probe_gate_floor",TerrainRifts.GROUND,ground_at(GATE_FLOOR_AT),Vector3.UP,CardinalFacing.screen_to_world(Vector2.RIGHT).normalized())
	for key: String in ["wall","floor"]:
		var rift := wall if key=="wall" else lying
		_rift_gates._show(rift)
		var entry: Dictionary = _rift_gates._shown[rift.id]
		(entry.light as OmniLight3D).light_energy = RiftGates.LIGHT_NIGHT
		gates[key] = entry
	show_gate("")

static func _rift(id: String, mount: String, origin: Vector3, normal: Vector3, along: Vector3) -> Dictionary:
	return {"id":id,"element":ELEMENT,"tier":GATE_TIER,"mount":mount,"origin":origin,"normal":normal,"along":along,
		"size":TerrainRifts.SIZES[GATE_TIER],"seed":GATE_SEED,"centre":Vector2(origin.x,origin.z)}

## The first point of rock going `way` from `from` over the floor (the wall's
## face, to a quarter metre).
func _wall_face(from: Vector3, way: Vector3) -> Vector3:
	var step := way*TerrainEdits.STEP_METRES
	var at := from
	for _step in range(int(WALL_SEARCH_METRES/TerrainEdits.STEP_METRES)):
		var next := at+step
		var cell: Dictionary = cells.get(Vector2i(floori(next.x/CELL_METRES),floori(next.z/CELL_METRES)),{})
		if cell.is_empty() or int(cell.level)>=WALL_LEVEL: return Vector3(at.x,0.0,at.z)
		at = next
	return Vector3(at.x,0.0,at.z)

## Shows the gate `key` ("wall", "floor"; "" none), as RiftGates covers the
## chunks it reaches.
func show_gate(key: String) -> void:
	gate_shown = key
	for entry_key: String in gates:
		var entry: Dictionary = gates[entry_key]
		var on := entry_key==key
		(entry.light as OmniLight3D).visible = on
		if entry.chips!=null: (entry.chips as Node3D).visible = on
	for mesh: MeshInstance3D in chunks:
		mesh.material_overlay = (gates[key] as Dictionary).material if gates.has(key) else null

## The hall as the figure has seen it, walked over (CaveMemory, shown by the look).
func _build_memory() -> void:
	memory = CaveMemory.new()
	var side := int(float(CHUNKS*8)*CELL_METRES/CaveMemory.TEXEL_METRES)
	memory.size = Vector2i(side,side)
	memory.seen.resize(side*side)
	var stride := int(MEMORY_STRIDE/CELL_METRES)
	for y in range(0,CHUNKS*8,maxi(stride,1)):
		for x in range(0,CHUNKS*8,maxi(stride,1)):
			var centre := (Vector2(x,y)+Vector2(0.5,0.5))*CELL_METRES
			if _in_hall(centre): memory.visit(centre)

## The swarm near the crystals, its library loaded first as every creature's
## (CreatureFrameLoader); each moth held in a flying pose for the stills.
func _build_moths() -> void:
	var loader := CreatureFrameLoader.of(self)
	var done := [false]
	loader.request([Glimmfalter.DATA_ROOT] as Array[String],func() -> void: done[0] = true,self,MOTH_ROLE)
	while not bool(done[0]): await get_tree().process_frame
	if loader.failed(Glimmfalter.DATA_ROOT):
		push_warning("Look probe: the Glimmfalter's library failed to load")
		return
	var home := ground_at(MOTHS_AT)
	var library: Dictionary = FragmentMob._library(Glimmfalter.DATA_ROOT).data
	var route: Array[Vector3] = [home,home]
	var swarm := GlimmfalterSwarm.new(route,MOTH_SEED,float(library.runtime.pace_mps[Glimmfalter.FLUTTER]))
	for index in range(MOTH_COUNT):
		var moth := Glimmfalter.new()
		moth.swarm = swarm
		moth.index = index
		moth.configure(Entity.create("probe@falter%d" % index,Glimmfalter.KIND,1,ELEMENT,"wild",Glimmfalter.MAX_HEALTH),null,_floor,
			index*7919+13,swarm.place(index,MOTH_COUNT),1.0)
		ActorContact.enter(self,moth,moth.home)
		swarm.join(moth)
		moth.set_physics_process(false)
		moth.altitude = Glimmfalter.CRUISE_ALTITUDE+Glimmfalter.BOB*sin(float(index)*Glimmfalter.BOB_OFFSET*TAU)
		var clip := Glimmfalter.FLUTTER+"_"+moth.facing
		if moth.visual.sprite_frames!=null and moth.visual.sprite_frames.has_animation(clip):
			moth.show_pose(Glimmfalter.FLUTTER,index%moth.visual.sprite_frames.get_frame_count(clip))
		moths.append(moth)

## The hall's floor under (x, z): the ground probe the moths fly over.
static func _floor(x: float, z: float, _from_y: float = 0.0) -> Dictionary:
	return {"position":Vector3(x,float(FLOOR_LEVEL)*TerrainEdits.STEP_METRES,z),"normal":Vector3.UP}

## Every world light of the hall (the pool picks among them).
func world_lights() -> Array[OmniLight3D]:
	var result: Array[OmniLight3D] = []
	result.append_array(crystal_lights)
	result.append_array(fungus_lights)
	result.append_array(moss_lights)
	result.append_array([lava_light,ember_light,moth_light])
	for entry: Dictionary in gates.values(): result.append(entry.light as OmniLight3D)
	return result

## What casts shadow twins (LookProbeTwins): the figure and the props.
func casters() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var figure := LookProbeStage.figure_caster(player)
	if not figure.is_empty(): result.append(figure)
	for i in range(props.size()): result.append(LookProbeStage.prop_caster(props[i],prop_data[i],prop_flips[i]))
	return result
