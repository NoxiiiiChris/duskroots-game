class_name AudioSettingsAdapter
extends RefCounted
## Audio -> the buses of default_bus_layout.tres (Master, Music, Ambience,
## SFX, UI, Voices; all send to Master). Master carries volume and mute, every other
## bus its own volume. Linear volume is converted to dB; zero volume or Mute
## is a true bus mute. Players reference the bus names below.

const BUS_MASTER := &"Master"
const BUS_MUSIC := &"Music"
const BUS_AMBIENCE := &"Ambience"
const BUS_SFX := &"SFX"
const BUS_UI := &"UI"
const BUS_VOICES := VoiceSpeaker.BUS
const SILENT_DB := -80.0
## Volume setting -> bus it drives.
const VOLUME_BUSES := {
	"audio/master_volume": BUS_MASTER,
	"audio/music_volume": BUS_MUSIC,
	"audio/ambience_volume": BUS_AMBIENCE,
	"audio/sfx_volume": BUS_SFX,
	"audio/ui_volume": BUS_UI,
	"audio/voices_volume": BUS_VOICES,
}

func label() -> String:
	return DuskrootLocale.t("SET_TAB_AUDIO")

## The audio settings but the player's voice (VoiceSettingsAdapter).
func ids() -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in SettingsSchema.ids("audio"):
		if not id in VoiceSettingsAdapter.SETTINGS: out.append(id)
	return out

func apply(values: Dictionary) -> Error:
	var mute: Variant = SettingsSchema.validate("audio/master_mute",values.get("audio/master_mute"))
	if mute==null: return ERR_INVALID_DATA
	var volumes := {}
	for id: String in VOLUME_BUSES:
		var volume: Variant = SettingsSchema.validate(id,values.get(id))
		if volume==null: return ERR_INVALID_DATA
		volumes[id] = float(volume)
	var result := OK
	for id: String in VOLUME_BUSES:
		var bus := AudioServer.get_bus_index(VOLUME_BUSES[id])
		if bus<0:
			result = ERR_DOES_NOT_EXIST
			continue
		_set_bus(bus,volumes[id],bool(mute) and VOLUME_BUSES[id]==BUS_MASTER)
	return result

func _set_bus(bus: int, volume: float, mute: bool) -> void:
	AudioServer.set_bus_mute(bus,mute or volume<=0.0)
	AudioServer.set_bus_volume_db(bus,linear_to_db(volume) if volume>0.0 else SILENT_DB)
