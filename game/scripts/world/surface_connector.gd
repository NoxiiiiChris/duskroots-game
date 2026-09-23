class_name SurfaceConnector
extends RefCounted
## Explicit directed or bidirectional semantic edge; not a navigation shortcut.

const KINDS := ["ramp","stairs","ladder","jump","portal"]
var connector_id := "connector"
var kind := "ramp"
var source: WorldAddress
var target: WorldAddress
var bidirectional := true
var clearance_mm: int = 3000
var width_mm: int = 1000

func valid(config: WorldGenerationConfig) -> bool:
	if source==null or target==null or not source.valid(config) or not target.valid(config): return false
	return WorldContract.token(connector_id) and kind in KINDS \
		and source.key(config)!=target.key(config) \
		and (kind=="portal" or source.world_id==target.world_id) \
		and clearance_mm>=0 and clearance_mm<=1000000 and width_mm>0 and width_mm<=64000

func as_data(config: WorldGenerationConfig) -> Dictionary:
	if not valid(config): return {}
	return {"id":connector_id,"kind":kind,"source":source.as_data(config),
		"target":target.as_data(config),"bidirectional":bidirectional,
		"clearance_mm":clearance_mm,"width_mm":width_mm}
