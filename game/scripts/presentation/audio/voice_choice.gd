class_name VoiceChoice
extends RefCounted
## A player's voice: one of the base voices and a pitch of its own (chosen in
## the settings, Documentation/plan/voice-palette.md §1). It goes with the
## player's identity, so the others hear it in co-op (A5): to_dict() and
## from_dict(), which takes only a base voice name and a pitch in range and
## gives the default otherwise.

const VOICES: Array[StringName] = [&"bright",&"soft",&"low",&"raspy"]
const DEFAULT_VOICE := &"bright"
const MIN_PITCH := 0.8
const MAX_PITCH := 1.6
const DEFAULT_PITCH := VoiceSpeaker.DEFAULT_PITCH
## The locale key of a voice's name is NAME_PREFIX + its id in upper case.
const NAME_PREFIX := "VOICE_"

var voice := DEFAULT_VOICE
var pitch := DEFAULT_PITCH

static func make(voice_id: Variant, voice_pitch: Variant) -> VoiceChoice:
	var choice := VoiceChoice.new()
	if (voice_id is String or voice_id is StringName) and StringName(voice_id) in VOICES: choice.voice = StringName(voice_id)
	if (voice_pitch is float or voice_pitch is int) and is_finite(float(voice_pitch)):
		choice.pitch = clampf(float(voice_pitch),MIN_PITCH,MAX_PITCH)
	return choice

static func from_dict(data: Variant) -> VoiceChoice:
	if not (data is Dictionary): return VoiceChoice.new()
	return make(data.get("voice"),data.get("pitch"))

func to_dict() -> Dictionary:
	return {"voice":str(voice),"pitch":pitch}

static func name_key(voice_id: StringName) -> String:
	return NAME_PREFIX+str(voice_id).to_upper()
