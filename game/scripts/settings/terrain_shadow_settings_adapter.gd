class_name TerrainShadowSettingsAdapter
extends RefCounted
## Graphics -> how the terrain casts its sun shadow (TerrainShadowMesh). The
## world is created after the settings start, so the adapter keeps the last
## applied value and hands it over in bind().

var _world: GeneratedWorld

func label() -> String:
	return "Terrain shadows"

func ids() -> PackedStringArray:
	return PackedStringArray([TerrainShadowMesh.SETTING])

## The open world follows the applied value from now on.
func bind(world: GeneratedWorld) -> void:
	_world = world

func apply(values: Dictionary) -> Error:
	var mode: Variant = SettingsSchema.validate(TerrainShadowMesh.SETTING,values.get(TerrainShadowMesh.SETTING))
	if mode==null: return ERR_INVALID_DATA
	if str(mode)==TerrainShadowMesh.mode: return OK
	TerrainShadowMesh.mode = str(mode)
	if is_instance_valid(_world) and _world.shadows!=null: _world.shadows.refresh_all()
	return OK
