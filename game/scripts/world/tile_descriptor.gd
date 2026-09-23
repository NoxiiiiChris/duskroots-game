class_name TileDescriptor
extends RefCounted
## Semantic identity only: no texture path, mesh, collision RID or scene owner.

var address: WorldAddress
var terrain_id := "neutral"
var contour_id := "flat"
var material_id := "neutral"
var variant: int = 0

func valid(config: WorldGenerationConfig) -> bool:
	return address!=null and address.valid(config) and WorldContract.token(terrain_id) \
		and WorldContract.token(contour_id) and WorldContract.token(material_id) and variant>=0 and variant<=255

func as_data(config: WorldGenerationConfig) -> Dictionary:
	if not valid(config): return {}
	return {"address":address.as_data(config),"terrain_id":terrain_id,
		"contour_id":contour_id,"material_id":material_id,"variant":variant}
