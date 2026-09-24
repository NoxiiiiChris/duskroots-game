class_name AudioSettingsAdapter
extends RefCounted
## Audio -> the Master bus, the only routing that exists so far (the game
## plays no sounds yet; future buses route through Master). Linear volume
## is converted to dB; zero volume or Mute is a true bus mute.

func label() -> String:
	return "Audio"

func ids() -> PackedStringArray:
	return SettingsSchema.ids("audio")

func apply(values: Dictionary) -> Error:
	var volume: Variant = SettingsSchema.validate("audio/master_volume",values.get("audio/master_volume"))
	var mute: Variant = SettingsSchema.validate("audio/master_mute",values.get("audio/master_mute"))
	if volume==null or mute==null: return ERR_INVALID_DATA
	var bus := AudioServer.get_bus_index("Master")
	if bus<0: return ERR_DOES_NOT_EXIST
	AudioServer.set_bus_mute(bus,bool(mute) or float(volume)<=0.0)
	AudioServer.set_bus_volume_db(bus,linear_to_db(float(volume)) if float(volume)>0.0 else -80.0)
	return OK
