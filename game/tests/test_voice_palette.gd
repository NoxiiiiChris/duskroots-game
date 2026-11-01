extends SceneTree
## The voice palette, the runtime (Documentation/plan/voice-palette.md §3):
## VoicePalette reads the shipped voices and leaves broken ones out; the
## letter map gives every letter of either language a slot; a VoiceLine's
## schedule is the same for the same seed, keeps the typing's times without a
## voice and carries the sentence melody; VoiceSpeaker plays what is due,
## skips what is late, cuts each syllable and lays the narrator's bed under
## its line; a VoiceChoice takes only a base voice and a pitch in range; the
## Voices bus and the player's voice are settings; the bubble types in time
## and grows with the text, and a repeat stays silent.

const BubbleTests := preload("res://tests/test_world_bubble.gd")
const UI_TEXT := "res://data/localization/ui.json"
const BUS_LAYOUT := "res://default_bus_layout.tres"

## A speaker that records what it would play instead of playing it.
class FakeSpeaker extends VoiceSpeaker:
	var played: Array[Dictionary] = []
	var stopped: Array[int] = []
	var lines: Array[Dictionary] = []
	var _ids := 0
	func _play(stream: AudioStream, scale: float, level_db: float) -> int:
		_ids += 1
		played.append({"stream":stream,"pitch":scale,"db":level_db,"id":_ids})
		return _ids
	func _stop(id: int) -> void:
		stopped.append(id)
	func speak(line: VoiceLine, start_ms: float) -> void:
		lines.append({"line":line,"start":start_ms})
		super.speak(line,start_ms)

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_check_shipped()
	_check_refusals()
	_check_letters()
	_check_line()
	_check_melody()
	_check_speaker()
	_check_bed()
	_check_choice()
	_check_settings()
	_check_typing()
	_check_heads()
	print("VOICE PALETTE TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## A palette of `count` silent stand-in syllables in voice "v" (with a bed: "n").
static func fake_palette(count: int) -> VoicePalette:
	var paths: Array[String] = []
	for i in count: paths.append("res://fake/syl_%02d.ogg" % i)
	var data := {"version":1,"voices":{"v":{"kind":"base","syllables":paths},"n":{"kind":"narrator","syllables":paths,"bed":"res://fake/bed.ogg"}}}
	return VoicePalette.from_data(data,func(_path: String) -> AudioStream: return AudioStreamWAV.new())

func _check_shipped() -> void:
	VoicePalette.forget()
	var palette := VoicePalette.shared()
	check(palette!=null and palette.voices.size()==5,"the shipped palette holds five voices")
	if palette==null: return
	check(palette.base_voices()==VoiceChoice.VOICES and palette.narrator()==&"narrator","the four base voices are the ones a player can choose, and there is the narrator")
	var thin: Array[String] = []
	for voice: StringName in palette.base_voices()+[palette.narrator()]:
		if palette.count(voice)<10: thin.append(str(voice))
	check(thin.is_empty(),"every voice has at least ten syllables %s" % [thin])
	check(palette.bed(&"narrator")!=null and palette.bed(&"bright")==null,"only the narrator speaks over a bed (the mystic hum)")
	check(not palette.has(&"warm") and palette.syllables(&"warm").is_empty() and palette.count(&"warm")==0,"an unknown voice has nothing")

func _check_refusals() -> void:
	var good := ["res://a.ogg"]
	var data := {"voices":{"ok":{"kind":"base","syllables":good},"kindless":{"kind":"choir","syllables":good},"empty":{"kind":"base","syllables":[]},
		"broken":{"kind":"base","syllables":["res://missing.ogg"]},"bedless":{"kind":"narrator","syllables":good,"bed":"res://missing.ogg"},"odd":"x"}}
	var palette := VoicePalette.from_data(data,func(path: String) -> AudioStream: return null if path.contains("missing") else AudioStreamWAV.new())
	check(palette.voices.keys()==["ok"],"a voice with an unknown kind, no syllables, a syllable or bed that does not load is left out %s" % [palette.voices.keys()])
	check(VoicePalette.from_data({"voices":[]},func(_p: String) -> AudioStream: return null).voices.is_empty(),"a palette without voices has none")

func _check_letters() -> void:
	check(VoicePalette.letter_of("Ä")=="a" and VoicePalette.letter_of("ß")=="s" and VoicePalette.letter_of("é")=="e" and VoicePalette.letter_of("Q")=="q",
		"umlauts, ß and accents read as their base letters")
	check(VoicePalette.letter_of("3")=="" and VoicePalette.letter_of(" ")=="" and VoicePalette.letter_of("·")=="","digits, spaces and signs are silent")
	var outside: Array[String] = []
	var slots := {}
	for code in range("a".unicode_at(0),"z".unicode_at(0)+1):
		var slot := VoicePalette.slot(String.chr(code),44)
		if slot<0 or slot>=44: outside.append(String.chr(code))
		slots[slot] = true
	check(outside.is_empty() and slots.size()==26,"every letter has its own slot in a voice of 44 syllables %s" % [outside])
	check(VoicePalette.slot("a",44)==VoicePalette.LETTER_OFFSET and VoicePalette.slot("b",44)==VoicePalette.LETTER_OFFSET+VoicePalette.LETTER_STEP,"neighbouring letters land LETTER_STEP slots apart")
	check(VoicePalette.slot("a",0)==-1 and VoicePalette.slot("!",44)==-1,"no slot without syllables or for a sign")

func _check_line() -> void:
	var line := VoiceLine.read("Hallo Welt",44,1.2,7)
	var step := 1.0/VoiceLine.PACE
	check(line.notes()==9 and line.reveal.size()==10,"a line sounds one syllable per letter and shows every character")
	check(is_equal_approx(line.seconds,9.0*step+VoiceLine.SPACE_STEPS*step),"letters take a step, a space a short rest (%.3f s)" % line.seconds)
	var rising := true
	for i in range(1,line.reveal.size()): rising = rising and line.reveal[i]>=line.reveal[i-1]
	check(rising and line.reveal[0]==0.0,"the characters show one after another from the start")
	var same := VoiceLine.read("Hallo Welt",44,1.2,7)
	var other := VoiceLine.read("Hallo Welt",44,1.2,8)
	check(same.pitches==line.pitches and same.slots==line.slots and other.pitches!=line.pitches and other.slots==line.slots,"the same seed sounds the same; another seed only shifts the jitter")
	var wild: Array[float] = []
	for pitch: float in line.pitches:
		if absf(pitch/1.2-1.0)>VoiceLine.JITTER*0.5+1e-5: wild.append(pitch)
	check(wild.is_empty(),"the jitter stays within half of JITTER either way %s" % [wild])
	check(line.slots[0]==VoicePalette.slot("H",44) and line.slots[5]==VoicePalette.slot("W",44),"each letter sounds its slot")
	var silent := VoiceLine.read("Hallo Welt",0)
	check(silent.notes()==0 and silent.reveal==line.reveal and is_equal_approx(silent.seconds,line.seconds),"without a voice the line keeps the typing's times")
	check(line.typed(-0.01)==0 and line.typed(0.0)==1 and line.typed(line.seconds)==10 and line.typed(step*2.5)==3,"typed() counts the characters shown by then")
	var paused := VoiceLine.read("Ja, gut",44,1.0,1)
	check(is_equal_approx(paused.reveal[3]-paused.reveal[2],VoiceLine.PAUSE_STEPS*step),"a comma pauses PAUSE_STEPS steps")
	var called := VoiceLine.call_out([1.0,1.25],44,1.2,3)
	check(called.notes()==2 and is_equal_approx(called.pitches[1]/called.pitches[0],1.25) and called.slots[0]>=0 and called.slots[0]<44,"a call is one syllable per contour factor on its melody")
	check(VoiceLine.call_out([1.0],0).notes()==0 and VoiceLine.call_out([],44).notes()==0,"a call without a voice or contour is silent")

func _check_melody() -> void:
	var plain := VoiceLine.read("Hallo du.",44,1.0,5)
	var question := VoiceLine.read("Hallo du?",44,1.0,5)
	var exclaim := VoiceLine.read("Hallo du!",44,1.0,5)
	var trail := VoiceLine.read("Hallo du…",44,1.0,5)
	var last := plain.notes()-1
	check(is_equal_approx(question.pitches[0],plain.pitches[0]) and is_equal_approx(question.pitches[last]/plain.pitches[last],1.0+VoiceLine.QUESTION_RISE*VoiceLine.MELODY_SYLLABLES),
		"a question rises over its last syllables")
	check(is_equal_approx(exclaim.pitches[0]/plain.pitches[0],VoiceLine.EXCLAIM_PITCH) and exclaim.levels_db[0]>plain.levels_db[0],"an exclamation is a little higher and louder")
	check(trail.pitches[last]<plain.pitches[last] and is_equal_approx(trail.lengths[last],plain.lengths[last]*VoiceLine.TRAIL_SLOW) and is_equal_approx(trail.lengths[0],plain.lengths[0]),
		"a trailing … falls and slows at its end")

func _check_speaker() -> void:
	var speaker := FakeSpeaker.new()
	speaker.palette = fake_palette(20)
	root.add_child(speaker)
	speaker.configure(&"nobody")
	speaker.speak(speaker.line_for("Hallo"),0.0)
	speaker.step(0.0)
	check(not speaker.speaks() and speaker.played.is_empty() and speaker.line_for("Hallo").notes()==0,"an unknown voice speaks nothing (fails closed)")
	speaker.configure(&"v",1.3)
	var line := speaker.line_for("Hallo")
	check(line.notes()==5 and absf(line.pitches[0]-1.3)<=1.3*VoiceLine.JITTER,"the speaker reads at its pitch")
	speaker.speak(line,1000.0)
	speaker.step(999.0)
	check(speaker.played.is_empty() and speaker.speaking(),"nothing sounds before the line's start")
	speaker.step(1000.0)
	check(speaker.played.size()==1,"its first syllable sounds at the start")
	var step_ms := 1000.0/VoiceLine.PACE
	speaker.step(1000.0+step_ms*2.0+1.0)
	check(speaker.played.size()==3,"the syllables due by then sound (%d)" % speaker.played.size())
	var cut := line.lengths[0]*VoiceSpeaker.HOLD_SHARE+VoiceSpeaker.DECAY_S
	check(speaker.stopped.has(1) and not speaker.stopped.has(3),"a syllable is cut after HOLD_SHARE of its step and its fade (%.0f ms)" % (cut*1000.0))
	speaker.step(1000.0+step_ms*4.0+1.0)
	speaker.step(1000.0+line.seconds*1000.0+200.0)
	check(speaker.played.size()==5 and speaker.stopped.size()==5 and not speaker.speaking(),"the whole line sounds and every syllable ends")
	speaker.played.clear()
	speaker.speak(line,0.0)
	speaker.step(1000.0)
	check(speaker.played.is_empty() and not speaker.speaking(),"syllables more than LATE_S late are skipped, never played in a burst")
	speaker.speak(line,2000.0)
	speaker.step(2000.0)
	speaker.speak(speaker.line_for("Neu"),2010.0)
	check(speaker.stopped.has(speaker.played[-1].id),"a new line stops the one before")
	speaker.queue_free()

func _check_bed() -> void:
	var floor_db := VoiceSpeaker.BED_FLOOR_DB
	check(VoiceSpeaker.bed_level_db(0.0,1000.0)==floor_db and is_equal_approx(VoiceSpeaker.bed_level_db(VoiceSpeaker.BED_IN_S*1000.0,1000.0),VoiceSpeaker.BED_DB),"the bed swells in over BED_IN_S")
	check(is_equal_approx(VoiceSpeaker.bed_level_db(1000.0+VoiceSpeaker.BED_OUT_S*500.0,1000.0),VoiceSpeaker.BED_DB+linear_to_db(0.5)) and VoiceSpeaker.bed_level_db(1000.0+VoiceSpeaker.BED_OUT_S*1000.0,1000.0)==floor_db,
		"and fades out over BED_OUT_S after the line")
	var speaker := FakeSpeaker.new()
	speaker.palette = fake_palette(20)
	root.add_child(speaker)
	speaker.configure(&"n")
	var line := speaker.line_for("Willkommen")
	speaker.speak(line,0.0)
	for at: float in [0.0,100.0,400.0]: speaker.step(at)
	var beds := speaker.played.filter(func(sound: Dictionary) -> bool: return sound.stream==speaker.palette.bed(&"n"))
	check(beds.size()==1,"the narrator's line lays its bed under it once")
	speaker.step(line.seconds*1000.0+VoiceSpeaker.BED_OUT_S*1000.0+1.0)
	check(speaker.stopped.has(beds[0].id) and not speaker.speaking(),"the bed ends after its fade")
	speaker.played.clear()
	speaker.speak(speaker.call_for("heart",[1.0,1.2]),5000.0)
	speaker.step(5000.0)
	check(speaker.played.size()==1 and speaker.played[0].stream!=speaker.palette.bed(&"n"),"a call has no bed")
	speaker.queue_free()

func _check_choice() -> void:
	var low := VoiceChoice.from_dict({"voice":"low","pitch":1.4})
	check(low.voice==&"low" and is_equal_approx(low.pitch,1.4) and VoiceChoice.from_dict(low.to_dict()).to_dict()==low.to_dict(),"a choice goes to a dictionary and back")
	var odd := VoiceChoice.from_dict({"voice":"narrator","pitch":9.0})
	check(odd.voice==VoiceChoice.DEFAULT_VOICE and odd.pitch==VoiceChoice.MAX_PITCH,"only a base voice is taken, the pitch is held in range")
	var junk := VoiceChoice.from_dict("x")
	check(junk.voice==VoiceChoice.DEFAULT_VOICE and junk.pitch==VoiceChoice.DEFAULT_PITCH and VoiceChoice.make("soft",NAN).pitch==VoiceChoice.DEFAULT_PITCH,"anything else is the default")

class VoiceTarget extends RefCounted:
	var choice: VoiceChoice
	func set_player_voice(value: VoiceChoice) -> void:
		choice = value

func _check_settings() -> void:
	check(AudioSettingsAdapter.VOLUME_BUSES.get("audio/voices_volume")==&"Voices" and AudioSettingsAdapter.VOLUME_BUSES.keys()[-1]=="audio/voices_volume",
		"the Voices slider is the last volume, beside Master, Music, Ambience, Effects and Interface")
	var audio_ids := AudioSettingsAdapter.new().ids()
	check(not audio_ids.has(VoiceSettingsAdapter.VOICE) and audio_ids.has("audio/voices_volume"),"the voice choice is its own adapter's")
	check(FileAccess.get_file_as_string(BUS_LAYOUT).contains("&\"Voices\"") and AudioServer.get_bus_index(VoiceSpeaker.BUS)>=0,"the bus layout has the Voices bus")
	var defaults := SettingsSchema.defaults()
	var adapter := VoiceSettingsAdapter.new()
	var target := VoiceTarget.new()
	adapter.bind(target)
	check(target.choice!=null and target.choice.voice==VoiceChoice.DEFAULT_VOICE,"the session gets the choice when bound")
	var values := defaults.duplicate()
	values[VoiceSettingsAdapter.VOICE] = "raspy"
	values[VoiceSettingsAdapter.PITCH] = 0.9
	check(adapter.apply(values)==OK and target.choice.voice==&"raspy" and is_equal_approx(target.choice.pitch,0.9),"an applied choice reaches the session")
	values[VoiceSettingsAdapter.VOICE] = "narrator"
	check(adapter.apply(values)==ERR_INVALID_DATA and target.choice.voice==&"raspy","the narrator is no choice of the settings")
	var texts: Variant = JSON.parse_string(FileAccess.get_file_as_string(UI_TEXT))
	var missing: Array[String] = []
	var keys: Array[String] = ["SET_VOICES_VOLUME","SET_PLAYER_VOICE","SET_PLAYER_PITCH","SET_VOICE_SAMPLE","VOICE_SAMPLE_LINE"]
	for voice: StringName in VoiceChoice.VOICES: keys.append(VoiceChoice.name_key(voice))
	for key: String in keys:
		for language: String in ["de","en"]:
			if not (texts is Dictionary) or str((texts.get(key,{}) as Dictionary).get(language,"")).is_empty(): missing.append("%s/%s" % [key,language])
	check(missing.is_empty(),"every voice text is there in German and English %s" % [missing])

func _check_typing() -> void:
	var lines := PackedStringArray(["ab","cd"])
	check(WorldBubble.typed_lines(lines,0)==PackedStringArray([""]) and WorldBubble.typed_lines(lines,2)==PackedStringArray(["ab"])
		and WorldBubble.typed_lines(lines,3)==PackedStringArray(["ab"]) and WorldBubble.typed_lines(lines,4)==PackedStringArray(["ab","c"])
		and WorldBubble.typed_lines(lines,9)==lines,"the typed characters fill the wrapped lines, a line begins with its first letter")
	var made := BubbleTests.fixture()
	var bubble := WorldBubble.new()
	bubble.art = BubbleArt.from_data(made[0],made[1])
	root.add_child(bubble)
	var text := "Nicht genug Material für diesen Bau hier"
	var line := VoiceLine.read(WorldBubble.spoken(text),20,1.2,1)
	check(bubble.show_text(text,1.0,0,OverheadBubbles.HINT,line),"a text with its line is shown")
	check(bubble.closes==WorldBubble.POP_BEATS+WorldBubble.beats(line.seconds)+WorldBubble.beats(1.0),"it stands its seconds after it is typed")
	var widths: Array[int] = []
	var heights: Array[int] = []
	var shrank := false
	for beat in range(WorldBubble.POP_BEATS,WorldBubble.POP_BEATS+WorldBubble.beats(line.seconds)+1):
		bubble.place(beat,BubbleTests.ZOOM)
		var width := bubble.body.texture.get_width()
		var height := bubble.body.texture.get_height()
		if not widths.is_empty() and (width<widths[-1] or height<heights[-1]): shrank = true
		widths.append(width)
		heights.append(height)
	var full := WorldBubble.text_body(bubble.lines)
	check(bubble.lines.size()>=2 and not shrank and widths[0]<widths[-1] and heights[0]<heights[-1],"the body grows with the typed text, wider and then by a line, never back %s" % [widths])
	check(widths[-1]==full.x and bubble.label.text=="\n".join(bubble.lines),"typed through, it holds the whole text")
	bubble.place(WorldBubble.POP_BEATS,BubbleTests.ZOOM)
	check(bubble.label.visible and bubble.label.text.length()<=2,"the first beat shows the letters it speaks ('%s')" % bubble.label.text)
	check(bubble.show_text(text,1.0,50,OverheadBubbles.HINT) and bubble.typed_count(50)==WorldBubble.spoken(text).length(),"without a line the text shows whole")
	bubble.queue_free()

func _check_heads() -> void:
	var made := BubbleTests.fixture()
	var actor := Node3D.new()
	root.add_child(actor)
	var speaker := FakeSpeaker.new()
	speaker.name = VoiceSpeaker.NODE_NAME
	speaker.palette = fake_palette(20)
	actor.add_child(speaker)
	speaker.configure(&"v")
	var heads := OverheadBubbles.of(actor,OverheadBubbles.PLAYER_HEAD)
	heads.bubble.art = BubbleArt.from_data(made[0],made[1])
	check(heads.voice()==speaker,"the bubbles find the actor's voice")
	check(heads.say("Kein Material",OverheadBubbles.HINT,1.6,10) and speaker.lines.size()==1,"a new text is read aloud")
	var said: VoiceLine = speaker.lines[0].line
	check(said.notes()==12 and is_equal_approx(speaker.lines[0].start,OverheadBubbles.beat_ms(10+WorldBubble.POP_BEATS)) and heads.bubble.voice_line==said,
		"in time with its typing, which starts after the pop")
	var closes := heads.bubble.closes
	var standing := closes-2
	check(heads.say("Kein Material",OverheadBubbles.HINT,1.6,standing) and speaker.lines.size()==1 and heads.bubble.closes==standing+WorldBubble.beats(1.6) and heads.bubble.appeared==10,
		"the same text again while it shows keeps standing, silent, without starting over")
	var later := heads.bubble.closes+1
	check(heads.say("Kein Material",OverheadBubbles.HINT,1.6,later) and speaker.lines.size()==1 and heads.bubble.voice_line==null,"again shortly after it shows whole and stays silent")
	var fresh := later+WorldBubble.beats(OverheadBubbles.REPEAT_SECONDS)
	check(heads.say("Kein Material",OverheadBubbles.HINT,1.6,fresh) and speaker.lines.size()==2,"after REPEAT_SECONDS it speaks again")
	check(heads.say("Anderes",OverheadBubbles.HINT,1.6,fresh+1) and speaker.lines.size()==3,"every new text speaks")
	var gone := heads.bubble.closes
	check(heads.emote("alert",OverheadBubbles.EMOTE,false,gone) and speaker.lines.size()==4 and (speaker.lines[3].line as VoiceLine).notes()==EmoteTable.call_contour("alert").size(),
		"an emote gives its call")
	check(is_equal_approx(speaker.lines[3].start,OverheadBubbles.beat_ms(gone+WorldBubble.POP_BEATS-1)),"with the glyph's first grow step")
	var quiet := Node3D.new()
	root.add_child(quiet)
	var plain := OverheadBubbles.of(quiet)
	plain.bubble.art = heads.bubble.art
	check(plain.voice()==null and plain.say("Hallo",OverheadBubbles.HINT,1.0,0) and plain.bubble.voice_line!=null and plain.bubble.voice_line.notes()==0,"a figure without a voice types silently")
	heads.clear()
	check(speaker._line==null,"a cleared bubble stops its voice")
	actor.queue_free()
	quiet.queue_free()
