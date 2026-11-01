class_name WorldBubble
extends Node3D
## One pixel bubble over a figure (Documentation/plan/speech-bubbles.md §4),
## built like the interact prompt (InteractPrompt): billboards in whole texels
## of a whole number of screen pixels, moving on the world's beat. It shows a
## glyph in the fixed emote bubble, or Pixelify text in the 9-slice body
## (wrapped by its measured width, so either language fits), the tail's tip
## on the node. It pops in (the body at the prompt's pop shares, then the
## glyph's grow steps a beat each), bobs a texel, plays a glyph's loop frames
## and closes with the steps reversed. Text given with its VoiceLine types in
## after the pop, the letters a beat speaks showing at the beat's start, and
## the body grows with the typed text (its widest typed line, one more line as
## a line begins; Documentation/plan/voice-palette.md §1); then it stands its
## seconds. Without a line the text shows whole. Without art (BubbleArt) it
## shows nothing. Presentation only.

const PIXEL_SIZE := InteractPrompt.PIXEL_SIZE
## Beats the body pops (InteractPrompt.POP_STEPS) before it stands at its size;
## the glyph's first grow step comes on the second of them.
const POP_BEATS := 2
## The body's share on its last beats before it is gone (the pop reversed).
const CLOSE_STEPS: Array[float] = [1.0,0.5]
## Beats a loop frame stands.
const LOOP_BEATS := 2
## Text: wrapped at TEXT_WIDTH texels, at most TEXT_LINES lines (the last
## ends in ELLIPSIS when cut), TEXT_PAD texels inside the outline. Pixelify's
## design pixel is about 1/11 em, so at FONT_PX one font pixel is one texel;
## its cap height and descender in texels; lines LINE_STEP texels apart.
## Widths are measured at MEASURE_SCALE times FONT_PX: the font is drawn at
## FONT_PX times the screen pixels of a texel, and at small sizes hinting
## narrows it (measured 2026-10-24: 265 texels at 11 px, 280-285 from 22 px on).
const TEXT_WIDTH := 120
const TEXT_LINES := 3
const TEXT_PAD := Vector2i(4,3)
const FONT_PX := 11
const CAP := 7
const DESCENT := 2
const LINE_STEP := 10
const MEASURE_SCALE := 8
const ELLIPSIS := "…"
const TEXT_COLOUR := Color("f3ead2")
const FONT: Font = DuskrootTypography.LORE_REGULAR
## Draw order of its parts, after the world's see-through layers (as the prompt).
const BODY_PRIORITY := Material.RENDER_PRIORITY_MAX-2
const GLYPH_PRIORITY := Material.RENDER_PRIORITY_MAX-1
const TEXT_PRIORITY := Material.RENDER_PRIORITY_MAX

enum Kind {NONE,EMOTE,TEXT}

var art: BubbleArt
var body: Sprite3D
var glyph: Sprite3D
var label: Label3D
var kind := Kind.NONE
var glyph_id := ""
var lines := PackedStringArray()
## The text as given, and the line it types by (null: shown whole).
var text := ""
var voice_line: VoiceLine
## The priority it was shown with (OverheadBubbles compares it).
var level := 0
## The beat it appeared on and the beat it is gone on.
var appeared := 0
var closes := 0
var _body_size := Vector2i.ZERO
var _typed := -1

func _init() -> void:
	body = _sprite("Body",BODY_PRIORITY)
	glyph = _sprite("Glyph",GLYPH_PRIORITY)
	label = Label3D.new()
	label.name = "Text"
	label.font = FONT
	# the prompt label's look (GeneratedLooks): its default filter, crisp as the
	# font is drawn at a whole number of screen pixels per texel
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.shaded = false
	label.render_priority = TEXT_PRIORITY
	label.outline_size = 0
	label.modulate = TEXT_COLOUR
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.visible = false
	add_child(label)
	visible = false

func _sprite(part: String, priority: int) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.name = part
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.no_depth_test = true
	sprite.shaded = false
	sprite.render_priority = priority
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.visible = false
	add_child(sprite)
	return sprite

## Shows glyph art `glyph_art` in the emote bubble for `seconds` from `beat`.
## False (nothing shown) without art or an unknown glyph.
func show_glyph(glyph_art: String, seconds: float, beat: int, priority: int) -> bool:
	if art==null or not art.has_glyph(glyph_art) or seconds<=0.0: return false
	kind = Kind.EMOTE
	glyph_id = glyph_art
	lines = PackedStringArray()
	text = ""
	voice_line = null
	_start(seconds,beat,priority)
	return true

## Shows `value` in the text bubble from `beat`: typed by `typing` (a
## VoiceLine of spoken(value)), then standing `seconds`; whole at once and
## standing `seconds` without one. False (nothing shown) without art or text.
func show_text(value: String, seconds: float, beat: int, priority: int, typing: VoiceLine = null) -> bool:
	var wrapped := wrap_lines(value)
	if art==null or wrapped.is_empty() or seconds<=0.0: return false
	kind = Kind.TEXT
	glyph_id = ""
	lines = wrapped
	text = value
	voice_line = typing
	_typed = -1
	_start(seconds,beat,priority,POP_BEATS+beats(typing.seconds) if typing!=null else 0)
	return true

## Keeps the text bubble standing `seconds` more from `beat` (the same text
## again while it shows).
func extend(seconds: float, beat: int) -> void:
	if kind==Kind.TEXT: closes = maxi(closes,beat+beats(seconds))

## The text a bubble of `value` reads: its wrapped lines joined by spaces.
static func spoken(value: String) -> String:
	return " ".join(wrap_lines(value))

## Whole beats covering `seconds`.
static func beats(seconds: float) -> int:
	return ceili(seconds*1000.0/InteractPrompt.BEAT_MS)

func _start(seconds: float, beat: int, priority: int, typing_beats: int = 0) -> void:
	level = priority
	appeared = beat
	closes = beat+maxi(typing_beats+beats(seconds),POP_BEATS+CLOSE_STEPS.size())
	visible = true

## Gone at once (replaced or cleared).
func clear() -> void:
	kind = Kind.NONE
	level = 0
	visible = false
	body.visible = false
	glyph.visible = false
	label.visible = false

## Whether it still shows on `beat`.
func showing(beat: int) -> bool:
	return kind!=Kind.NONE and beat<closes

## The body's share of its size `since` beats after it appeared and `left`
## beats before it is gone (0: not shown).
static func body_share(since: int, left: int) -> float:
	if left<=0 or since<0: return 0.0
	if left<=CLOSE_STEPS.size(): return CLOSE_STEPS[CLOSE_STEPS.size()-left]
	return InteractPrompt.pop_share(since)

## The glyph's grow step then: -1 none yet, 0 .. steps-1 a grow step, `steps`
## standing at its size (playing its loop where it has one).
static func glyph_step(since: int, left: int, steps: int) -> int:
	if left<=0: return -1
	var step := mini(since-(POP_BEATS-1),steps)
	if left<=CLOSE_STEPS.size(): step = mini(step,left-1)
	return step if step>=0 else -1

## The loop frame `since` beats after it appeared (a glyph of `steps` grow steps).
static func loop_frame(since: int, steps: int, count: int) -> int:
	@warning_ignore("integer_division")
	return posmod((since-(POP_BEATS-1)-steps)/LOOP_BEATS,count) if count>0 else 0

## Width of `value` in texels in the bubble's font.
static func text_width(value: String) -> int:
	return ceili(FONT.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_PX*MEASURE_SCALE).x/MEASURE_SCALE)

## `value` wrapped by words at TEXT_WIDTH texels into TEXT_LINES lines at
## most (a cut text ends in ELLIPSIS).
static func wrap_lines(value: String) -> PackedStringArray:
	var out := PackedStringArray()
	var line := ""
	for word: String in value.strip_edges().split(" ",false):
		var trial := word if line.is_empty() else line+" "+word
		if line.is_empty() or text_width(trial)<=TEXT_WIDTH:
			line = trial
		else:
			out.append(line)
			line = word
	if not line.is_empty(): out.append(line)
	if out.size()>TEXT_LINES:
		out.resize(TEXT_LINES)
		var last := out[TEXT_LINES-1]
		while last.contains(" ") and text_width(last+ELLIPSIS)>TEXT_WIDTH: last = last.substr(0,last.rfind(" "))
		out[TEXT_LINES-1] = last+ELLIPSIS
	return out

## The first `count` characters of `wrapped` (the lines as spoken() joins
## them: one space between two lines), as lines; at least one, maybe empty.
static func typed_lines(wrapped: PackedStringArray, count: int) -> PackedStringArray:
	var out := PackedStringArray()
	var left := count
	for wrapped_line: String in wrapped:
		if left<=0 and not out.is_empty(): break
		out.append(wrapped_line.substr(0,maxi(left,0)))
		left -= wrapped_line.length()+1
	if out.is_empty(): out.append("")
	return out

## Characters typed on `beat` (all without a typing line).
func typed_count(beat: int) -> int:
	if voice_line==null: return spoken_length()
	if beat-appeared<POP_BEATS: return 0
	return mini(voice_line.typed(float(beat-appeared-POP_BEATS+1)*InteractPrompt.BEAT_MS/1000.0),spoken_length())

func spoken_length() -> int:
	return maxi(0," ".join(lines).length())

## The text body round `wrapped` (texels, outline included).
static func text_body(wrapped: PackedStringArray) -> Vector2i:
	var width := 0
	for line: String in wrapped: width = maxi(width,text_width(line))
	return Vector2i(width+2*TEXT_PAD.x+2,(wrapped.size()-1)*LINE_STEP+CAP+DESCENT+2*TEXT_PAD.y+2)

## Its look on `beat` on a screen showing a metre as `pixels_per_metre`
## pixels (0: no game camera, plain sizes).
func place(beat: int, pixels_per_metre: float) -> void:
	var since := beat-appeared
	var left := closes-beat
	var share := body_share(since,left)
	if kind==Kind.NONE or share<=0.0 or art==null:
		clear()
		return
	var texel := InteractPrompt.texel_at(share,pixels_per_metre)
	var lift := float(InteractPrompt.bob(beat))
	var size := Vector2i.ZERO
	if kind==Kind.EMOTE:
		body.texture = art.texture
		body.region_enabled = true
		body.region_rect = Rect2(art.emote_rect)
		size = art.emote_rect.size
	else:
		_type(beat)
		body.texture = art.body_texture(_body_size)
		body.region_enabled = false
		size = Vector2i(body.texture.get_width(),body.texture.get_height())
	body.pixel_size = texel
	body.offset = Vector2(0.0,size.y*0.5+lift)
	body.visible = true
	_place_glyph(since,left,size,texel,lift)
	_place_text(share,size,pixels_per_metre,lift)

## The typed text and the body round it on `beat` (redone only when the
## count of typed characters changes).
func _type(beat: int) -> void:
	var count := typed_count(beat)
	if count==_typed: return
	_typed = count
	var shown := typed_lines(lines,count)
	_body_size = text_body(shown)
	label.text = "\n".join(shown)

func _place_glyph(since: int, left: int, size: Vector2i, texel: float, lift: float) -> void:
	var steps := (art.glyphs[glyph_id].grow as Array).size() if kind==Kind.EMOTE else 0
	var step := glyph_step(since,left,steps) if kind==Kind.EMOTE else -1
	glyph.visible = step>=0
	if step<0: return
	var rect := art.grow_rect(glyph_id,step)
	if step>=steps and art.loop_count(glyph_id)>0: rect = art.loop_rect(glyph_id,loop_frame(since,steps,art.loop_count(glyph_id)))
	glyph.texture = art.texture
	glyph.region_enabled = true
	glyph.region_rect = Rect2(rect)
	glyph.pixel_size = texel
	var centre := Vector2(art.glyph_corner())+Vector2(art.glyph_frame)*0.5
	glyph.offset = Vector2(centre.x-size.x*0.5,size.y-centre.y+lift)

func _place_text(share: float, size: Vector2i, pixels_per_metre: float, lift: float) -> void:
	label.visible = kind==Kind.TEXT and is_equal_approx(share,1.0)
	if not label.visible: return
	var texel := InteractPrompt.texel_at(1.0,pixels_per_metre)
	var per_texel := maxi(1,roundi(texel*pixels_per_metre)) if pixels_per_metre>0.0 else 1
	label.font_size = FONT_PX*per_texel
	label.pixel_size = texel/per_texel
	label.line_spacing = float(LINE_STEP*per_texel)-FONT.get_height(label.font_size)
	# the first baseline 1 + TEXT_PAD.y + CAP texels under the body's top row
	var top := float(size.y)-float(1+TEXT_PAD.y+CAP)+FONT.get_ascent(FONT_PX)
	label.offset = Vector2(-size.x*0.5+1+TEXT_PAD.x,top+lift)*per_texel

func _process(_delta: float) -> void:
	if kind==Kind.NONE: return
	place(InteractPrompt.beat_now(),DamageNumbers.pixels_per_metre(get_viewport()))
