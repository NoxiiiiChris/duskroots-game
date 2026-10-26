class_name VoiceLine
extends RefCounted
## One line read aloud in syllables (Documentation/plan/voice-palette.md §3),
## the schedule the speaker plays and the bubble types by: when each character
## shows and, per letter, which syllable sounds, at what pitch, how loud and
## for how long. A letter sounds one syllable and takes a step (1/pace), a
## space a short rest, a sign a pause; digits and other signs are silent.
## The pitch carries a small jitter drawn from `jitter_seed` (the same line
## of the same voice always sounds the same) and the sentence's melody: `?`
## rises over the last syllables, `!` is a little higher and louder, `…`
## falls and slows.
## An emote's call is a few syllables on its mood's contour. Pure data: the
## same text, count, pitch and jitter_seed give the same schedule.

## Letters a second (picked on the listening page, 2026-10-26).
const PACE := 16.0
## A space rests this many steps, a sign of PAUSE_SIGNS this many.
const SPACE_STEPS := 0.8
const PAUSE_STEPS := 2.0
const PAUSE_SIGNS := ",.;:!?…–-"
## The pitch varies by up to half of JITTER either way per syllable.
const JITTER := 0.08
## The sentence melody shapes this many last syllables: each rises by
## QUESTION_RISE (a question) or falls by TRAIL_FALL and is TRAIL_SLOW times
## as long (a trailing "…"), counted up from the first of them.
const MELODY_SYLLABLES := 3
const QUESTION_RISE := 0.08
const TRAIL_FALL := 0.06
const TRAIL_SLOW := 1.25
const TRAILS: Array[String] = ["…","..."]
const EXCLAIM_PITCH := 1.05
## A line's syllables at 0.85 of full level (the listening page), an
## exclamation's and a call's at full level.
const SPOKEN_DB := -1.41
const EXCLAIM_DB := 0.0
## A call's syllables come CALL_STEPS steps apart and sound CALL_HOLD of that.
const CALL_STEPS := 1.4
const CALL_HOLD := 1.2

var text := ""
## Seconds after the start at which each character of `text` shows.
var reveal := PackedFloat32Array()
## Per syllable: its start (s), its slot in the voice, its pitch scale, its
## level (dB) and how long it sounds before it fades (s).
var starts := PackedFloat32Array()
var slots := PackedInt32Array()
var pitches := PackedFloat32Array()
var levels_db := PackedFloat32Array()
var lengths := PackedFloat32Array()
## Seconds until the last character showed and its syllable ended.
var seconds := 0.0

## `value` read by a voice of `syllable_count` syllables (0: silent, only the
## typing's times) at base pitch `pitch`.
static func read(value: String, syllable_count: int, pitch: float = 1.0, jitter_seed: int = 0, pace: float = PACE) -> VoiceLine:
	var line := VoiceLine.new()
	line.text = value
	var step := 1.0/maxf(pace,1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = jitter_seed
	var ending := value.strip_edges(false,true)
	var question := ending.ends_with("?")
	var exclaim := ending.ends_with("!")
	var trail := TRAILS.any(func(sign: String) -> bool: return ending.ends_with(sign))
	var voiced := 0
	for i in value.length():
		if not VoicePalette.letter_of(value[i]).is_empty(): voiced += 1
	line.reveal.resize(value.length())
	var spoken := 0
	var at := 0.0
	for i in value.length():
		var character := value[i]
		line.reveal[i] = at
		if not VoicePalette.letter_of(character).is_empty():
			spoken += 1
			var length := step
			var scale := pitch*(1.0+(rng.randf()-0.5)*JITTER)
			var melody := spoken-(voiced-MELODY_SYLLABLES)
			if melody>0 and question: scale *= 1.0+QUESTION_RISE*melody
			if melody>0 and trail:
				scale *= 1.0-TRAIL_FALL*melody
				length *= TRAIL_SLOW
			if exclaim: scale *= EXCLAIM_PITCH
			if syllable_count>0: line._note(at,VoicePalette.slot(character,syllable_count),scale,EXCLAIM_DB if exclaim else SPOKEN_DB,length)
			at += length
		elif character==" ":
			at += step*SPACE_STEPS
		elif PAUSE_SIGNS.contains(character):
			at += step*PAUSE_STEPS
	line.seconds = at
	return line

## An emote's call: one syllable per factor of `contour` (pitch over `pitch`),
## drawn from the voice's `syllable_count` by `jitter_seed`.
static func call_out(contour: Array, syllable_count: int, pitch: float = 1.0, jitter_seed: int = 0, pace: float = PACE) -> VoiceLine:
	var line := VoiceLine.new()
	var step := CALL_STEPS/maxf(pace,1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = jitter_seed
	var at := 0.0
	for factor: Variant in contour:
		if syllable_count>0 and (factor is float or factor is int) and float(factor)>0.0:
			line._note(at,rng.randi_range(0,syllable_count-1),pitch*float(factor),EXCLAIM_DB,step*CALL_HOLD)
			at += step
	line.seconds = at
	return line

func _note(at: float, slot: int, pitch: float, level_db: float, length: float) -> void:
	starts.append(at)
	slots.append(slot)
	pitches.append(pitch)
	levels_db.append(level_db)
	lengths.append(length)

## Syllables in the line.
func notes() -> int:
	return starts.size()

## How many characters of `text` show `elapsed` seconds after the start.
func typed(elapsed: float) -> int:
	if elapsed<0.0: return 0
	return reveal.bsearch(elapsed,false)
