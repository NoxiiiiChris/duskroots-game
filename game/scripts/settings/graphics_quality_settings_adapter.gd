class_name GraphicsQualitySettingsAdapter
extends RefCounted
## Graphics -> the picture's quality. The one owner of every quality id: it
## validates them and hands each to its consumer. The world is created after
## the settings start, so the adapter keeps the applied values and the open
## world follows them from bind() on. A change applies at once; heavy work is
## the consumer's (TerrainShadowField rebuilds on workers).
##
## The presets are a convenience of the Quality page, never a stored value:
## a preset is the set of rows it writes, and the page reads it back from them.

## Every quality id, in the order of the page's rows (strongest effect first).
const IDS: Array[String] = [TerrainShadowMesh.SETTING]
const PRESET_HIGH := "high"
const PRESET_MEDIUM := "medium"
const PRESET_LOW := "low"
## Preset -> the value of every quality id. High is the schema's defaults.
const PRESETS := {
	PRESET_HIGH:{TerrainShadowMesh.SETTING:TerrainShadowMesh.FULL},
	PRESET_MEDIUM:{TerrainShadowMesh.SETTING:TerrainShadowMesh.EFFICIENT},
	PRESET_LOW:{TerrainShadowMesh.SETTING:TerrainShadowMesh.FAST},
}
const PRESET_ORDER: Array[String] = [PRESET_HIGH,PRESET_MEDIUM,PRESET_LOW]

var _world: GeneratedWorld

func label() -> String:
	return "Quality"

func ids() -> PackedStringArray:
	return PackedStringArray(IDS)

## The preset whose rows `values` hold, or "" for a mix of the player's own.
static func preset_of(values: Dictionary) -> String:
	for preset: String in PRESET_ORDER:
		var rows: Dictionary = PRESETS[preset]
		if IDS.all(func(id: String) -> bool: return values.get(id)==rows[id]): return preset
	return ""

## The open world follows the applied values from now on.
func bind(world: GeneratedWorld) -> void:
	_world = world

func apply(values: Dictionary) -> Error:
	var clean := {}
	for id: String in IDS:
		var checked: Variant = SettingsSchema.validate(id,values.get(id))
		if checked==null: return ERR_INVALID_DATA
		clean[id] = checked
	_terrain_shadows(str(clean[TerrainShadowMesh.SETTING]))
	return OK

func _terrain_shadows(mode: String) -> void:
	if mode==TerrainShadowMesh.mode: return
	TerrainShadowMesh.mode = mode
	if is_instance_valid(_world) and _world.shadows!=null: _world.shadows.refresh_all()
