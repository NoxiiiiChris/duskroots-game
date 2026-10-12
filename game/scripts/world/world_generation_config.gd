class_name WorldGenerationConfig
extends RefCounted
## Versioned, bounded generation contract; does not generate terrain.

const VERSION := 1
const DEFAULTS := {"version":1,"chunk_cells":32,"cell_metres":1.0,
	"max_surfaces":4,"active_radius":2,"unload_radius":3,
	"max_live_chunks":64,"jobs_per_frame":2,"local_cell_limit":4096}
var _data: Dictionary = DEFAULTS.duplicate()
## Set once the data has passed the checks: it is read-only from then on, so
## no read has to check it again (the generators read it in their loops).
var _sealed: bool = false

static func from_data(value: Variant) -> WorldGenerationConfig:
	if typeof(value)!=TYPE_DICTIONARY: return null
	var config := WorldGenerationConfig.new()
	for key in value:
		if not DEFAULTS.has(key): return null
		config._data[key] = value[key]
	return config if config.valid() else null

func valid() -> bool:
	if _sealed: return true
	if not _checked(): return false
	_data.make_read_only()
	_sealed = true
	return true

func _checked() -> bool:
	if not WorldContract.exact_keys(_data,DEFAULTS.keys()): return false
	if not WorldContract.integer(_data.version,VERSION,VERSION): return false
	if not WorldContract.integer(_data.chunk_cells,8,64): return false
	if _data.chunk_cells & (_data.chunk_cells-1): return false
	if typeof(_data.cell_metres) not in [TYPE_INT,TYPE_FLOAT]: return false
	# Dyadic cell sizes preserve exact cell boundaries in local float32 space.
	if not is_finite(_data.cell_metres) or _data.cell_metres not in [0.25,0.5,1.0,2.0,4.0]: return false
	for key in ["max_surfaces","active_radius","unload_radius","max_live_chunks","jobs_per_frame","local_cell_limit"]:
		if typeof(_data[key])!=TYPE_INT: return false
	return _data.max_surfaces>=1 and _data.max_surfaces<=8 \
		and _data.active_radius>=1 and _data.active_radius<=4 \
		and _data.unload_radius>_data.active_radius and _data.unload_radius<=6 \
		and _data.max_live_chunks>=pow(2*_data.active_radius+1,2) and _data.max_live_chunks<=256 \
		and _data.jobs_per_frame>=1 and _data.jobs_per_frame<=8 \
		and _data.local_cell_limit>=256 and _data.local_cell_limit<=8192

func get_value(key: String) -> Variant:
	return _data.get(key) if valid() else null

func as_data() -> Dictionary:
	return _data.duplicate(true) if valid() else {}

func identity() -> String:
	if not valid(): return ""
	var values: Array = []
	for key in DEFAULTS: values.append(_data[key])
	return JSON.stringify(values).sha256_text()
