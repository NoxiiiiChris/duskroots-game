class_name Surface
extends RefCounted
## Chunk-owned semantic footprint. Visible mesh/sprite is a separate adapter.

var address: WorldAddress
var width: int = 1
var depth: int = 1
var elevation_mm: int = 0
var clearance_mm: int = 3000
var traversable := true
var material_id := "neutral"
var owner_id := "base"

func valid(config: WorldGenerationConfig) -> bool:
	if address==null or not address.valid(config): return false
	var size: int = config.get_value("chunk_cells")
	return width>0 and depth>0 and width<=size and depth<=size \
		and address.cell_x+width<=size and address.cell_y+depth<=size \
		and elevation_mm>=-1000000 and elevation_mm<=1000000 \
		and clearance_mm>=0 and clearance_mm<=1000000 \
		and WorldContract.token(material_id) and WorldContract.token(owner_id)

func contains(x: int, y: int) -> bool:
	return address!=null and x>=address.cell_x and x<address.cell_x+width \
		and y>=address.cell_y and y<address.cell_y+depth

func as_data(config: WorldGenerationConfig) -> Dictionary:
	if not valid(config): return {}
	return {"address":address.as_data(config),"width":width,"depth":depth,
		"elevation_mm":elevation_mm,"clearance_mm":clearance_mm,
		"traversable":traversable,"material_id":material_id,"owner_id":owner_id}
