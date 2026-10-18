class_name WorldDescriptor
extends RefCounted
## The one persistent identity of a local world (world-selection contract).
##
## world_id and seed never change after creation; the same seed may be used
## again for a new world with another world_id. Display name, folder, list
## position and preview are not identity. The preview version only changes
## how the globe looks, never the world.

const SCHEMA := 1
## 2 = terrain v6 (TerracedWorldGenerator.VERSION 6, A4.7, 2026-09-29): v5
## worlds are listed as unsupported and left untouched (user decision: no
## compatibility). 3 = TerracedWorldGenerator.VERSION 7 (massifs, passes,
## landmarks, basins; A4.7, user 2026-09-30: earlier worlds unsupported). 4 =
## TerracedWorldGenerator.VERSION 8 (depth forms, lake beds, the water model;
## A4.8, user 2026-09-30: count up, earlier worlds unsupported). 5 = rifts
## and caves (A4.8, user 2026-10-09: the terrain of a seed is unchanged, the
## world format counts up, earlier worlds unsupported). 6 = cave waters
## (A4.8, user 2026-10-17: lakes, springs and lava in caves change their
## floors; "Versionssprung", earlier worlds unsupported). The chunk
## request envelope keeps its own format version.
const GENERATOR_VERSION := 6
const PREVIEW_VERSION := 1
const NAME_LIMIT := 32
const FIELDS := ["schema","world_id","seed","display_name","generator_version","created_unix","preview_version"]

var world_id := ""
## Canonical decimal seed text, exactly as WorldSeed accepts it.
var seed := ""
var display_name := ""
var generator_version := GENERATOR_VERSION
var created_unix := 0
var preview_version := PREVIEW_VERSION

static func create(name: String, seed_text: String, world_id_value: String = "") -> WorldDescriptor:
	var clean_name := clean_display_name(name)
	if clean_name=="" or WorldSeed.create(seed_text)==null: return null
	var descriptor := WorldDescriptor.new()
	descriptor.world_id = world_id_value if world_id_value!="" else new_world_id()
	if not valid_world_id(descriptor.world_id): return null
	descriptor.seed = seed_text
	descriptor.display_name = clean_name
	descriptor.created_unix = int(Time.get_unix_time_from_system())
	return descriptor

static func new_world_id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()

static func valid_world_id(value: Variant) -> bool:
	if typeof(value)!=TYPE_STRING or value.length()!=32: return false
	for index in range(value.length()):
		if not value[index] in "0123456789abcdef": return false
	return true

## Trims, collapses whitespace and drops control characters; "" if nothing
## printable is left.
static func clean_display_name(name: String) -> String:
	var result := ""
	for index in range(name.length()):
		var code := name.unicode_at(index)
		if code<32 or code==127: continue
		result += name[index]
	var parts := result.strip_edges().split(" ",false)
	return " ".join(parts).substr(0,NAME_LIMIT)

## Player seed input: digits are taken as they are (strictly: no sign, no
## leading zero, at most 18446744073709551615); any other text is hashed to a
## number. Returns "" for empty or invalid digit input.
static func seed_from_input(text: String) -> String:
	var trimmed := text.strip_edges()
	if trimmed=="": return ""
	if trimmed.is_valid_int() or _digits(trimmed):
		return trimmed if WorldSeed.create(trimmed)!=null else ""
	var digest := trimmed.to_utf8_buffer()
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(digest)
	var bytes := hashing.finish()
	var value := 0
	for index in range(8): value = (value<<8) | bytes[index]
	return str(value & 0x7FFFFFFFFFFFFFFF)

static func _digits(text: String) -> bool:
	for index in range(text.length()):
		if text.unicode_at(index)<48 or text.unicode_at(index)>57: return false
	return true

## A fresh random seed, chosen exactly once when a world is created.
static func random_seed() -> String:
	var bytes := Crypto.new().generate_random_bytes(8)
	var value := 0
	for index in range(8): value = (value<<8) | bytes[index]
	return str(value & 0x7FFFFFFFFFFFFFFF)

## The gameplay seed (weather and other authority rolls, 0..1000000),
## derived from the world seed in its own domain.
func gameplay_seed() -> int:
	return _domain("gameplay") % 1000001

## Stable 63-bit value for a named presentation or gameplay domain.
func _domain(name: String) -> int:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(("%s|%s" % [seed,name]).to_utf8_buffer())
	var bytes := hashing.finish()
	var value := 0
	for index in range(8): value = (value<<8) | bytes[index]
	return value & 0x7FFFFFFFFFFFFFFF

func preview_seed() -> int:
	return _domain("preview:%d" % preview_version)

func as_data() -> Dictionary:
	return {"schema":SCHEMA,"world_id":world_id,"seed":seed,"display_name":display_name,
		"generator_version":generator_version,"created_unix":created_unix,"preview_version":preview_version}

## Strict: exact fields and types; an unknown schema or generator version is
## refused (never regenerated with another generator).
static func from_data(data: Variant) -> WorldDescriptor:
	if typeof(data)!=TYPE_DICTIONARY or data.size()!=FIELDS.size() or not data.has_all(FIELDS): return null
	for key: String in ["schema","generator_version","created_unix","preview_version"]:
		if typeof(data[key]) not in [TYPE_INT,TYPE_FLOAT] or float(data[key])!=floorf(float(data[key])): return null
	if int(data.schema)!=SCHEMA or int(data.generator_version)!=GENERATOR_VERSION: return null
	if int(data.preview_version)<1 or int(data.preview_version)>PREVIEW_VERSION or int(data.created_unix)<0: return null
	if not valid_world_id(data.world_id) or typeof(data.seed)!=TYPE_STRING or WorldSeed.create(data.seed)==null: return null
	if typeof(data.display_name)!=TYPE_STRING or clean_display_name(data.display_name)!=data.display_name or data.display_name=="": return null
	var descriptor := WorldDescriptor.new()
	descriptor.world_id = data.world_id
	descriptor.seed = data.seed
	descriptor.display_name = data.display_name
	descriptor.generator_version = int(data.generator_version)
	descriptor.created_unix = int(data.created_unix)
	descriptor.preview_version = int(data.preview_version)
	return descriptor
