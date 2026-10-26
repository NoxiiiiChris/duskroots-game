class_name VoiceSettingsAdapter
extends RefCounted
## Audio -> the player's voice (Documentation/plan/voice-palette.md §1): its
## base voice and pitch as a VoiceChoice. The session is made after the
## settings start, so the adapter keeps the last applied choice and hands it
## over in bind().

const VOICE := "audio/player_voice"
const PITCH := "audio/player_pitch"
const SETTINGS: Array[String] = [VOICE,PITCH]
const TARGET_METHOD := &"set_player_voice"

var choice := VoiceChoice.new()
var _target: Object

## The voice setting's options: the base voices' names as stored.
static func options() -> Array:
	return VoiceChoice.VOICES.map(func(voice: StringName) -> String: return str(voice))

func label() -> String:
	return DuskrootLocale.t("SET_PLAYER_VOICE")

func ids() -> PackedStringArray:
	return PackedStringArray(SETTINGS)

## `target` (the session) follows the applied choice from now on (and gets it at once).
func bind(target: Object) -> void:
	_target = target
	_push()

func apply(values: Dictionary) -> Error:
	var voice: Variant = SettingsSchema.validate(VOICE,values.get(VOICE))
	var pitch: Variant = SettingsSchema.validate(PITCH,values.get(PITCH))
	if voice==null or pitch==null: return ERR_INVALID_DATA
	choice = VoiceChoice.make(voice,pitch)
	_push()
	return OK

func _push() -> void:
	if is_instance_valid(_target) and _target.has_method(TARGET_METHOD): _target.call(TARGET_METHOD,choice)
