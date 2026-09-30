class_name AudioSettingsAdapter
extends RefCounted
## Audio -> the buses of default_bus_layout.tres (Master, Music, Ambience,
## SFX, UI; all send to Master). Master carries volume and mute, Music its
## own volume. Linear volume is converted to dB; zero volume or Mute is a
## true bus mute. Players reference the bus names below.

const BUS_MASTER := &"Master"
const BUS_MUSIC := &"Music"
const BUS_AMBIENCE := &"Ambience"
const BUS_SFX := &"SFX"
const BUS_UI := &"UI"
const SILENT_DB := -80.0

func label() -> String:
	return "Audio"

func ids() -> PackedStringArray:
	return SettingsSchema.ids("audio")

func apply(values: Dictionary) -> Error:
	var volume: Variant = SettingsSchema.validate("audio/master_volume",values.get("audio/master_volume"))
	var music: Variant = SettingsSchema.validate("audio/music_volume",values.get("audio/music_volume"))
	var mute: Variant = SettingsSchema.validate("audio/master_mute",values.get("audio/master_mute"))
	if volume==null or music==null or mute==null: return ERR_INVALID_DATA
	var master := AudioServer.get_bus_index(BUS_MASTER)
	if master<0: return ERR_DOES_NOT_EXIST
	_set_bus(master,float(volume),bool(mute))
	var music_bus := AudioServer.get_bus_index(BUS_MUSIC)
	if music_bus<0: return ERR_DOES_NOT_EXIST
	_set_bus(music_bus,float(music),false)
	return OK

func _set_bus(bus: int, volume: float, mute: bool) -> void:
	AudioServer.set_bus_mute(bus,mute or volume<=0.0)
	AudioServer.set_bus_volume_db(bus,linear_to_db(volume) if volume>0.0 else SILENT_DB)
