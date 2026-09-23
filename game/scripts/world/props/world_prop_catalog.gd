class_name WorldPropCatalog
extends RefCounted
## Loads static world props (trees, rocks, bushes …) from the world-prop
## manifest. Invalid entries are skipped individually; a missing manifest
## simply yields an empty catalog so the world stays playable.

const MANIFEST_PATH := "res://assets/registry/world_props.json"
const SCHEMA := 1
const CATEGORIES := ["tree","rock","bush","plant","prop"]
const RUNTIME_ROOT := "res://assets/runtime/world/"

var props: Array[Dictionary] = []
var density := 0.0
var errors: PackedStringArray = []
var _total_weight := 0

static func load_default() -> WorldPropCatalog:
	return from_file(MANIFEST_PATH, RUNTIME_ROOT)

static func from_file(path: String, texture_root: String = RUNTIME_ROOT) -> WorldPropCatalog:
	var catalog := WorldPropCatalog.new()
	if not FileAccess.file_exists(path): return catalog
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	catalog.parse(parsed, texture_root)
	return catalog

func parse(data: Variant, texture_root: String) -> void:
	props.clear()
	_total_weight = 0
	if not data is Dictionary or data.get("schema")!=float(SCHEMA) and data.get("schema")!=SCHEMA:
		errors.append("World prop manifest must be a schema-%d object" % SCHEMA)
		return
	var raw_density: Variant = data.get("density",0.0)
	density = clampf(float(raw_density),0.0,1.0) if (raw_density is float or raw_density is int) and is_finite(float(raw_density)) else 0.0
	var seen := {}
	for entry: Variant in data.get("props",[]) if data.get("props") is Array else []:
		var prop := _validated(entry, texture_root)
		if prop.is_empty() or seen.has(prop.id): continue
		seen[prop.id] = true
		props.append(prop)
		_total_weight += int(prop.weight)

func _validated(entry: Variant, texture_root: String) -> Dictionary:
	if not entry is Dictionary:
		errors.append("Prop entry is not an object")
		return {}
	var id := str(entry.get("id",""))
	if not DuskrootsAssetContract.safe_id(id):
		errors.append("Invalid prop id: "+id)
		return {}
	if str(entry.get("status",""))!="approved":
		return {}
	var texture_path := str(entry.get("texture",""))
	if not texture_path.begins_with(texture_root) or texture_path.contains("..") or not ResourceLoader.exists(texture_path):
		errors.append("Missing or out-of-root texture: "+id)
		return {}
	var texture := load(texture_path) as Texture2D
	var anchor: Variant = entry.get("anchor_px")
	var height := float(entry.get("world_height_m",0.0))
	var radius := float(entry.get("collision_radius_m",0.0))
	var weight := int(entry.get("weight",1))
	if texture==null or not anchor is Array or anchor.size()!=2 or not is_finite(height) or height<0.2 or height>30.0 \
			or not is_finite(radius) or radius<0.0 or radius>4.0 or weight<1 or weight>100 \
			or str(entry.get("category","")) not in CATEGORIES:
		errors.append("Invalid prop metadata: "+id)
		return {}
	var size := texture.get_size()
	var ax := float(anchor[0])
	var ay := float(anchor[1])
	if ax<0.0 or ay<0.0 or ax>size.x or ay>size.y:
		errors.append("Anchor outside texture: "+id)
		return {}
	return {"id":id,"category":str(entry.category),"texture":texture,"anchor":Vector2(ax,ay),
		"pixel_size":height/size.y,"collision_radius":radius,"weight":weight}

func is_empty() -> bool:
	return props.is_empty() or density<=0.0

## Deterministic weighted pick from a hash value in [0, 2^28).
func pick(roll: int) -> Dictionary:
	if props.is_empty(): return {}
	var target := roll % _total_weight
	for prop: Dictionary in props:
		target -= int(prop.weight)
		if target<0: return prop
	return props[-1]
