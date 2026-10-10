class_name WorldPropCatalog
extends RefCounted
## Loads static world props (trees, rocks, bushes …) from the world-prop
## manifest. Invalid entries are skipped individually; a missing manifest
## simply yields an empty catalog so the world stays playable.
## Two scatter layers: "main" (trees, rocks, props; sparse grid) and "cover"
## (grass, flowers, pebbles; dense grid). Weight 0 = loaded, never scattered.
## A third, "water" (2026-10-08, WorldWaterPlants): water plants, each with
## its `habitat` ("bank", "afloat", "bed") and the depth of water it grows in
## (`water_depth_m` [low, high]); optional `special_water` (true: only in
## special waters) and `lying` (true: drawn lying on the water's surface); a
## biome's `water_density` is their chance.
## rigid (optional, 2026-10-08): the prop never answers a passing body (a
## stump; WorldPropScatter.touch_of).
## Schema 2 adds biomes: per-biome densities and per-prop biome weights, plus
## a wind strength per prop. Schema-1 manifests load into biome ANY.
## Schema 3 adds the sprite ground footprint (collision_footprint_m [width,
## depth], collision_offset_m [x, z] from the anchor) and an optional
## normal/height map (normal_texture, depth_strength) for sprite volume.
## Schema-2 manifests still load (cylinder of collision_radius_m, flat).
## Optional crystal mask (crystal_mask, same size as the sprite) with an
## element per biome (crystal_elements): the prop shader tints the masked
## texels with that element and lets them glow (Blender props, queue 4).
## Self-modelled prop sets (prop_sets.py, 2026-10-01), all optional: mirror
## (false: the scatter never mirrors the sprite, its baked light stays true),
## colliders ([{size [width, depth], offset [x, z], yaw_deg}]: several boxes,
## each turned on its own, e.g. an arch's two legs; collision_footprint_m is
## then the box round them; only with mirror false, the boxes are not
## mirrored), flat (a walkable ground quad, e.g. paving; its footprint's
## width is the paved disc the cover stays off) and
## glow_mask with glow_strength (masked texels keep their colour and glow;
## strength 0 or absent: the prop shader's own).
## matter (optional, rocks): the buildable material a dissolved rock yields
## instead of stone (basalt columns, user 2026-10-04; MaterialRegistry.prop_yield).
## Groves (2026-10-03, optional): a biome's `groves` {cell_m, threshold}
## (the registry's `cover` is the tool's input, not read) and the manifest's
## `grove_field` {octaves, edge} let WorldGroves stand the main layer's trees
## in stands (tools/tile_pack/catalog.py); a style or field missing a value
## loads as absent.

const MANIFEST_PATH := "res://assets/registry/biome_props.json"
const SCHEMA := 3
const ANY := "*"
## "review": the user chose these assets; screenshot sign-off still pending.
const LOADABLE := ["approved","review"]
## "ruin": protected stone (MaterialRegistry.prop_yield gives nothing for it).
const CATEGORIES := ["tree","rock","bush","plant","prop","ruin"]
const MAX_COLLIDERS := 4
const MAX_GLOW := 2.0
const RUNTIME_ROOT := "res://assets/runtime/world/"
const LAYERS := ["main","cover","water"]
const WATER_LAYER := "water"
## A water plant's habitats (WorldWaterPlants places by them).
const BANK := "bank"
const AFLOAT := "afloat"
const BED := "bed"
const HABITATS := [BANK,AFLOAT,BED]
const MAX_WATER_DEPTH := 99.0

var props: Array[Dictionary] = []
var density := 0.0
var cover_density := 0.0
var errors: PackedStringArray = []
var biomes: Dictionary = {}      # biome -> {density, cover_density, water_density, ruin_cap, particles, night_particles, groves}
## The grove field: octaves [[scale, weight], ...] and the edge band (WorldGroves); empty without groves.
var grove_field: Dictionary = {}
var particles: Dictionary = {}   # group -> Array[Texture2D]
var _total_weight := {}          # "layer/biome" -> int
var _by_id := {}                 # id -> prop
var _model := {}                 # prop id -> model id (the id without its "_r<k>" turn)
var _turns := {}                 # model id -> [prop]
var _kinds := {}                 # "layer/biome/category" -> {total, pool: [[prop, weight], ...]} (pick_kind; built in parse, read only after)
var _water_plants: Array[Dictionary] = []   # the props of the layer "water"
static var _turn_suffix := RegEx.create_from_string("_r\\d+$")

static func load_default() -> WorldPropCatalog:
	return from_file(MANIFEST_PATH, RUNTIME_ROOT)

## The default catalogue, loaded once per run and shared by every world
## (worlds only read it): parsing it anew for each world and each cave
## stalled the frame that opened them.
static var _shared: WorldPropCatalog

static func shared() -> WorldPropCatalog:
	if _shared==null: _shared = load_default()
	return _shared

static func from_file(path: String, texture_root: String = RUNTIME_ROOT) -> WorldPropCatalog:
	var catalog := WorldPropCatalog.new()
	if not FileAccess.file_exists(path): return catalog
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	catalog.parse(parsed, texture_root)
	return catalog

func parse(data: Variant, texture_root: String) -> void:
	props.clear()
	_total_weight = {}
	_by_id = {}
	_model = {}
	_turns = {}
	_kinds = {}
	_water_plants = []
	var schema := int(data.get("schema",0)) if data is Dictionary and typeof(data.get("schema")) in [TYPE_INT,TYPE_FLOAT] else 0
	if schema not in [1,2,SCHEMA]:
		errors.append("World prop manifest must be a schema-1 to schema-%d object" % SCHEMA)
		return
	var raw_density: Variant = data.get("density",0.0)
	density = _unit(raw_density)
	cover_density = _unit(data.get("cover_density",0.0))
	biomes.clear()
	if data.get("biomes") is Dictionary:
		for biome: Variant in data.biomes:
			var entry: Variant = data.biomes[biome]
			if not DuskrootsAssetContract.safe_id(str(biome)) or not entry is Dictionary: continue
			biomes[str(biome)] = {"density":_unit(entry.get("density",0.0)),"cover_density":_unit(entry.get("cover_density",0.0)),
				"water_density":_unit(entry.get("water_density",0.0)),
				"ruin_cap":entry.ruin_cap if entry.get("ruin_cap") is String else "",
				"particles":_strings(entry.get("particles",[])),"night_particles":_strings(entry.get("night_particles",[])),
				"groves":_groves(entry.get("groves"))}
	grove_field = _grove_field(data.get("grove_field"))
	particles.clear()
	if data.get("particles") is Dictionary:
		for group: Variant in data.particles:
			var textures: Array[Texture2D] = []
			for path: Variant in data.particles[group] if data.particles[group] is Array else []:
				var text := str(path)
				if text.begins_with(texture_root) and not text.contains("..") and ResourceLoader.exists(text):
					textures.append(load(text))
			if not textures.is_empty(): particles[str(group)] = textures
	var seen := {}
	for entry: Variant in data.get("props",[]) if data.get("props") is Array else []:
		var prop := _validated(entry, texture_root)
		if prop.is_empty() or seen.has(prop.id): continue
		seen[prop.id] = true
		props.append(prop)
		_by_id[prop.id] = prop
		var model := model_of(str(prop.id))
		_model[prop.id] = model
		if not _turns.has(model): _turns[model] = []
		_turns[model].append(prop)
		if prop.layer==WATER_LAYER: _water_plants.append(prop)
		for biome: String in prop.biomes:
			var key: String = prop.layer+"/"+biome
			var weight := int(prop.biomes[biome])
			_total_weight[key] = int(_total_weight.get(key,0))+weight
			if weight<=0: continue
			# pick_kind's pools, in the props' order.
			var kind: String = key+"/"+str(prop.category)
			if not _kinds.has(kind): _kinds[kind] = {"total":0,"pool":[]}
			_kinds[kind].total += weight
			(_kinds[kind].pool as Array).append([prop,weight])

func _validated(entry: Variant, texture_root: String) -> Dictionary:
	var problems: Array[String] = []
	var prop := validated(entry,texture_root,problems)
	errors.append_array(PackedStringArray(problems))
	return prop

## One manifest entry as a prop dictionary ({} when invalid or not loadable,
## the reason appended to `problems`). Also builds FurnitureSprites' props.
static func validated(entry: Variant, texture_root: String, problems: Array[String]) -> Dictionary:
	if not entry is Dictionary:
		problems.append("Prop entry is not an object")
		return {}
	var id := str(entry.get("id",""))
	if not DuskrootsAssetContract.safe_id(id):
		problems.append("Invalid prop id: "+id)
		return {}
	if str(entry.get("status","")) not in LOADABLE:
		return {}
	var texture_path := str(entry.get("texture",""))
	if not texture_path.begins_with(texture_root) or texture_path.contains("..") or not ResourceLoader.exists(texture_path):
		problems.append("Missing or out-of-root texture: "+id)
		return {}
	var texture := load(texture_path) as Texture2D
	var anchor: Variant = entry.get("anchor_px")
	var height := float(entry.get("world_height_m",0.0))
	var radius := float(entry.get("collision_radius_m",0.0))
	var weight := int(entry.get("weight",1))
	var layer := str(entry.get("layer","main"))
	var wind := float(entry.get("wind",0.0))
	var weights := {}
	if entry.get("biomes") is Dictionary:
		for biome: Variant in entry.biomes:
			var value := int(entry.biomes[biome]) if typeof(entry.biomes[biome]) in [TYPE_INT,TYPE_FLOAT] else -1
			if value>0 and value<=100 and DuskrootsAssetContract.safe_id(str(biome)): weights[str(biome)] = value
	elif weight>0:
		weights[ANY] = weight
	if texture==null or not anchor is Array or anchor.size()!=2 or not is_finite(height) or height<0.2 or height>30.0 \
			or not is_finite(radius) or radius<0.0 or radius>4.0 or weight<0 or weight>100 or layer not in LAYERS \
			or not is_finite(wind) or wind<0.0 or wind>2.0 \
			or str(entry.get("category","")) not in CATEGORIES:
		problems.append("Invalid prop metadata: "+id)
		return {}
	var size := texture.get_size()
	var ax := float(anchor[0])
	var ay := float(anchor[1])
	if ax<0.0 or ay<0.0 or ax>size.x or ay>size.y:
		problems.append("Anchor outside texture: "+id)
		return {}
	var footprint := Vector2.ZERO
	var offset := Vector2.ZERO
	if entry.has("collision_footprint_m"):
		footprint = _pair(entry.collision_footprint_m,0.0,8.0)
		offset = _pair(entry.get("collision_offset_m",[0.0,0.0]),-8.0,8.0)
		if not footprint.is_finite() or not offset.is_finite() or footprint.x<=0.0 or footprint.y<=0.0:
			problems.append("Invalid prop footprint: "+id)
			return {}
	var normal: Texture2D = null
	var depth := 0.0
	var normal_path := str(entry.get("normal_texture",""))
	if not normal_path.is_empty():
		depth = float(entry.get("depth_strength",0.0)) if typeof(entry.get("depth_strength")) in [TYPE_INT,TYPE_FLOAT] else -1.0
		if not normal_path.begins_with(texture_root) or normal_path.contains("..") or not is_finite(depth) or depth<0.0 or depth>2.0:
			problems.append("Invalid prop depth map: "+id)
			return {}
		# A missing or mis-sized map falls back to the flat sprite.
		if ResourceLoader.exists(normal_path):
			normal = load(normal_path) as Texture2D
		if normal==null or normal.get_size()!=size:
			normal = null
			depth = 0.0
	# The alpha's depth range and the ground origin's distance behind the
	# nearest point (metres along the view, world_props.py depth_fields):
	# with both the shader rebuilds each pixel's true depth; 0 without.
	var depth_metres := _number(entry.get("depth_m"),0.0,50.0)
	var depth_origin := _number(entry.get("depth_origin_m"),-50.0,50.0)
	if is_nan(depth_metres) or is_nan(depth_origin):
		problems.append("Invalid prop true depth: "+id)
		return {}
	if normal==null:
		depth_metres = 0.0
		depth_origin = 0.0
	var crystal: Texture2D = null
	var crystal_elements := {}
	var crystal_path := str(entry.get("crystal_mask",""))
	if not crystal_path.is_empty():
		if not crystal_path.begins_with(texture_root) or crystal_path.contains("..") or not entry.get("crystal_elements") is Dictionary:
			problems.append("Invalid prop crystal mask: "+id)
			return {}
		if ResourceLoader.exists(crystal_path):
			crystal = load(crystal_path) as Texture2D
		# A missing or mis-sized mask falls back to the plain sprite.
		if crystal!=null and crystal.get_size()!=size:
			crystal = null
		for biome: Variant in entry.crystal_elements:
			var element := str(entry.crystal_elements[biome])
			if Entity.ELEMENT_TINTS.has(element): crystal_elements[str(biome)] = element
	# Glow mask (blossoms of the magic plants): its texels keep their colour
	# and glow; a missing or mis-sized mask falls back to the plain sprite.
	var glow: Texture2D = null
	var glow_path := str(entry.get("glow_mask",""))
	if not glow_path.is_empty():
		if not glow_path.begins_with(texture_root) or glow_path.contains(".."):
			problems.append("Invalid prop glow mask: "+id)
			return {}
		if ResourceLoader.exists(glow_path): glow = load(glow_path) as Texture2D
		if glow!=null and glow.get_size()!=size: glow = null
	var glow_strength := _number(entry.get("glow_strength"),0.0,MAX_GLOW)
	if is_nan(glow_strength):
		problems.append("Invalid prop glow strength: "+id)
		return {}
	var colliders: Array[Dictionary] = []
	if entry.has("colliders"):
		colliders = _colliders(entry.colliders)
		if colliders.is_empty() or footprint==Vector2.ZERO or entry.get("mirror",true)!=false:
			problems.append("Invalid prop colliders: "+id)
			return {}
	var matter := str(entry.get("matter",""))
	if not matter.is_empty() and not MaterialRegistry.buildable(matter):
		problems.append("Invalid prop matter: "+id)
		return {}
	var habitat := str(entry.get("habitat",""))
	var water_depth := Vector2.ZERO
	if layer==WATER_LAYER:
		water_depth = _pair(entry.get("water_depth_m"),0.0,MAX_WATER_DEPTH)
		if habitat not in HABITATS or not water_depth.is_finite() or water_depth.x>water_depth.y:
			problems.append("Invalid water plant: "+id)
			return {}
	var flat: bool = entry.get("flat",false)==true
	# Paving lies round its anchor: its cover-free disc and the ground it
	# protects are one place.
	if flat and (footprint==Vector2.ZERO or offset!=Vector2.ZERO):
		problems.append("Flat prop without a centred footprint: "+id)
		return {}
	return {"id":id,"category":str(entry.category),"texture":texture,"anchor":Vector2(ax,ay),
		"mirror":entry.get("mirror",true)!=false,"flat":flat,"colliders":colliders,
		"pixel_size":height/size.y,"collision_radius":radius,"footprint":footprint,"footprint_offset":offset,
		"normal_texture":normal,"depth_strength":depth,"depth_metres":depth_metres,"depth_origin":depth_origin,"crystal_mask":crystal,"crystal_elements":crystal_elements,"glow_mask":glow,"glow_strength":glow_strength,
		"matter":matter,"weight":weight,"layer":layer,"wind":wind,"biomes":weights,
		"habitat":habitat,"water_depth":water_depth,"special_water":entry.get("special_water",false)==true,
		"lying":entry.get("lying",false)==true,"rigid":entry.get("rigid",false)==true}

## [{size, offset (Vector2, metres along the screen axes), yaw (radians)}];
## empty when any box is invalid.
static func _colliders(value: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not value is Array or value.is_empty() or value.size()>MAX_COLLIDERS: return result
	for item: Variant in value:
		if not item is Dictionary: return []
		var size := _pair(item.get("size"),0.0,8.0)
		var offset := _pair(item.get("offset",[0.0,0.0]),-8.0,8.0)
		var yaw := _number(item.get("yaw_deg"),-360.0,360.0)
		if not size.is_finite() or not offset.is_finite() or size.x<=0.0 or size.y<=0.0 or is_nan(yaw): return []
		result.append({"size":size,"offset":offset,"yaw":deg_to_rad(yaw)})
	return result

## A number within [low, high]; NAN when invalid, 0 when absent.
static func _number(value: Variant, low: float, high: float) -> float:
	if value==null: return 0.0
	if not typeof(value) in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(value)) or float(value)<low or float(value)>high: return NAN
	return float(value)

## [a, b] numbers within [low, high]; non-finite Vector2 when invalid.
static func _pair(value: Variant, low: float, high: float) -> Vector2:
	if not value is Array or value.size()!=2: return Vector2(INF,INF)
	for item: Variant in value:
		if typeof(item) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(item)) or float(item)<low or float(item)>high:
			return Vector2(INF,INF)
	return Vector2(float(value[0]),float(value[1]))

static func _strings(value: Variant) -> PackedStringArray:
	var result := PackedStringArray()
	for item: Variant in value if value is Array else []:
		if item is String: result.append(item)
	return result

## A biome's grove style, {} when invalid or absent.
static func _groves(value: Variant) -> Dictionary:
	if not value is Dictionary or not value.has("cell_m") or not value.has("threshold"): return {}
	var cell := _number(value.get("cell_m"),1.0,1000.0)
	var threshold := _number(value.get("threshold"),0.0,1.0)
	if not is_finite(cell) or not is_finite(threshold) or cell<=0.0: return {}
	return {"cell_m":cell,"threshold":threshold}

## The grove field's octaves and edge band, {} when invalid or absent.
static func _grove_field(value: Variant) -> Dictionary:
	if not value is Dictionary or not value.get("octaves") is Array or not value.has("edge"): return {}
	var octaves: Array[Vector2] = []
	for octave: Variant in value.octaves:
		var pair := _pair(octave,0.01,100.0)
		if not pair.is_finite(): return {}
		octaves.append(pair)
	var edge := _number(value.get("edge"),0.0,1.0)
	if octaves.is_empty() or not is_finite(edge): return {}
	return {"octaves":octaves,"edge":edge}

static func _unit(value: Variant) -> float:
	return clampf(float(value),0.0,1.0) if (value is float or value is int) and is_finite(float(value)) else 0.0

## Scatter chance for a layer in a biome (manifest-wide values for schema 1).
func layer_density(layer: String, biome: String = ANY) -> float:
	var entry: Dictionary = biomes.get(biome,{})
	if layer==WATER_LAYER: return float(entry.get("water_density",0.0))
	if entry.is_empty(): return cover_density if layer=="cover" else density
	return float(entry.cover_density) if layer=="cover" else float(entry.density)

func _weights_key(layer: String, biome: String) -> String:
	return layer+"/"+(biome if _total_weight.has(layer+"/"+biome) else ANY)

## The cap of the ruin sprites standing in a biome (RuinSites; ids
## ruin_<name>[_r<turn>]_<cap>), "" where no ruins stand.
func ruin_cap(biome: String) -> String:
	return str(biomes.get(biome,{}).get("ruin_cap",""))

## A catalogue prop by id (e.g. Ancient trace art, placed outside the scatter).
func by_id(id: String) -> Dictionary:
	return _by_id.get(id,{})

func is_empty() -> bool:
	return props.is_empty()

func layer_empty(layer: String, biome: String = ANY) -> bool:
	return int(_total_weight.get(_weights_key(layer,biome),0))<=0 or layer_density(layer,biome)<=0.0

## A prop id without its turn ("bp_tree_03_r2" -> "bp_tree_03").
static func model_of(id: String) -> String:
	return _turn_suffix.sub(id,"")

## Every turn of a prop's model (the prop alone when it has no turns).
func turns_of(prop: Dictionary) -> Array:
	return _turns.get(_model.get(prop.get("id",""),""),[prop])

## Deterministic weighted pick among a layer's props of one category in a
## biome (the groves' trees and edge bushes); {} when there is none.
func pick_kind(roll: int, category: String, layer: String = "main", biome: String = ANY) -> Dictionary:
	# Read only: the pools are built in parse, so workers may pick at once.
	var kind: Dictionary = _kinds.get(layer+"/"+biome+"/"+category,{})
	var total := int(kind.get("total",0))
	if total<=0: return {}
	var target := roll % total
	for entry: Array in kind.pool:
		target -= int(entry[1])
		if target<0: return entry[0]
	return {}

func has_water_plants() -> bool:
	return not _water_plants.is_empty()

## Deterministic weighted pick among the water plants of a habitat that grow
## in `biome` in water `depth` metres deep; the special waters' plants only
## in special water, where they join the others. {} when none fits.
func pick_water(roll: int, biome: String, habitat: String, depth: float, special: bool) -> Dictionary:
	var pool: Array[Dictionary] = []
	var total := 0
	for prop: Dictionary in _water_plants:
		if prop.habitat!=habitat or not prop.biomes.has(biome) or (prop.special_water and not special): continue
		var fits: Vector2 = prop.water_depth
		if depth<fits.x or depth>fits.y: continue
		pool.append(prop)
		total += int(prop.biomes[biome])
	if total<=0: return {}
	var target := roll % total
	for prop: Dictionary in pool:
		target -= int(prop.biomes[biome])
		if target<0: return prop
	return {}

## Deterministic weighted pick from a hash value in [0, 2^28).
func pick(roll: int, layer: String = "main", biome: String = ANY) -> Dictionary:
	var key := _weights_key(layer,biome)
	var total := int(_total_weight.get(key,0))
	if total<=0: return {}
	var own: String = key.get_slice("/",1)
	var target := roll % total
	for prop: Dictionary in props:
		if prop.layer!=layer or not prop.biomes.has(own): continue
		target -= int(prop.biomes[own])
		if target<0: return prop
	return {}
