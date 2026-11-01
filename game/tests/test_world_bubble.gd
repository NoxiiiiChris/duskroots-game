extends SceneTree
## Speech and emote bubbles, the runtime (Documentation/plan/speech-bubbles.md
## §4-§6): BubbleArt reads a sheet and manifest and refuses broken ones;
## WorldBubble pops in on the beat (body small, past its size, then at it; the
## glyph's grow steps), bobs, loops, closes reversed and shows nothing without
## art; OverheadBubbles keeps one bubble per head by priority (hint > player
## emote > reaction); text wraps by measured width so every tool message fits
## in both languages; the emote table and the art builder name the same
## glyphs; its looks are ones the catalogue holds.

const UI_TEXT := "res://data/localization/ui.json"
const BUILDER_SPEC := "../tools/blender_pixel/bubbles/bubbles.json"
const ZOOM := 64.0

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

## A small sheet and manifest in the runtime format (bubbles/post.py).
static func fixture() -> Array:
	var image := Image.create_empty(64,40,false,Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(0,0,16,16),Color(0.05,0.08,0.14))
	for x in range(16,57): image.fill_rect(Rect2i(x,0,1,7),Color(0.05,0.08,0.14))
	for y in range(16,40): image.fill_rect(Rect2i(0,y,48,1),Color(0.9,0.6,0.2))
	var manifest := {
		"schema":1,"sheet":"sheet.png","glyph_frame":[12,12],
		"emote_bubble":{"rect":[0,0,16,16],"field":[1,1,14,12]},
		"nine":{"corner":5,"pieces":{"tl":[16,0,5,5],"t":[21,0,1,5],"tr":[22,0,5,5],"l":[27,0,5,1],"c":[32,0,1,1],
			"r":[33,0,5,1],"bl":[38,0,5,5],"b":[43,0,1,5],"br":[44,0,5,5]},"tail":[49,0,8,7],"tail_join":4,"template":[30,15]},
		"glyphs":{"alert":{"grow":[[0,16,12,12],[12,16,12,12],[24,16,12,12]],"loop":[]},
			"sleep":{"grow":[[36,16,12,12],[0,28,12,12],[12,28,12,12]],"loop":[[24,28,12,12],[36,28,12,12]]}},
	}
	return [manifest,image]

func run() -> void:
	var made := fixture()
	var art := BubbleArt.from_data(made[0],made[1])
	check(art!=null,"a sheet and manifest in the runtime format are read")
	_check_refusals(made)
	_check_body(art)
	_check_without_art()
	_check_pop(art)
	_check_loop(art)
	_check_heads(art)
	_check_text(art)
	_check_table()
	_check_shipped()
	print("WORLD BUBBLE TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _check_refusals(made: Array) -> void:
	var broken: Array[Dictionary] = []
	var wrong_schema: Dictionary = made[0].duplicate(true)
	wrong_schema.schema = 2
	broken.append(wrong_schema)
	var no_piece: Dictionary = made[0].duplicate(true)
	(no_piece.nine.pieces as Dictionary).erase("c")
	broken.append(no_piece)
	var outside: Dictionary = made[0].duplicate(true)
	outside.glyphs.alert.grow[0] = [60,30,12,12]
	broken.append(outside)
	var bad_corner: Dictionary = made[0].duplicate(true)
	bad_corner.nine.pieces.tl = [16,0,4,5]
	broken.append(bad_corner)
	var no_grow: Dictionary = made[0].duplicate(true)
	no_grow.glyphs.alert.grow = []
	broken.append(no_grow)
	var refused := 0
	for manifest: Dictionary in broken:
		if BubbleArt.from_data(manifest,made[1])==null: refused += 1
	check(refused==broken.size(),"broken art is refused whole (%d of %d)" % [refused,broken.size()])
	check(BubbleArt.from_data(made[0],null)==null,"no sheet, no art")

func _check_body(art: BubbleArt) -> void:
	var texture := art.body_texture(Vector2i(40,20))
	check(texture.get_width()==40 and texture.get_height()==20+art.tail_below(),"a text body has its size and the tail under it (%dx%d)" % [texture.get_width(),texture.get_height()])
	check(art.body_texture(Vector2i(40,20))==texture,"bodies of one size are made once")
	var tiny := art.body_texture(Vector2i(2,2))
	check(tiny.get_width()==art.min_body().x and tiny.get_height()==art.min_body().y+art.tail_below(),"a body is never under its corners")
	check(art.glyph_corner()==Vector2i(2,1),"a glyph frame stands centred in the emote bubble's field")

func _check_without_art() -> void:
	var bubble := WorldBubble.new()
	root.add_child(bubble)
	check(not bubble.show_glyph("alert",2.0,10,OverheadBubbles.EMOTE) and not bubble.show_text("Hallo",2.0,10,OverheadBubbles.HINT),"without art nothing is shown (fails closed)")
	bubble.place(11,ZOOM)
	check(not bubble.visible and not bubble.body.visible,"and nothing is drawn")
	var heads := OverheadBubbles.new()
	root.add_child(heads)
	heads.bubble.art = null
	check(not heads.available() and not heads.say("Bauen",OverheadBubbles.HINT,1.2,10),"its bubbles answer false, so the HUD keeps the message")
	bubble.queue_free()
	heads.queue_free()

func _check_pop(art: BubbleArt) -> void:
	var bubble := WorldBubble.new()
	bubble.art = art
	root.add_child(bubble)
	check(not bubble.show_glyph("missing",2.0,100,OverheadBubbles.EMOTE),"a glyph the art does not hold is refused")
	check(bubble.show_glyph("alert",2.0,100,OverheadBubbles.EMOTE),"a glyph is shown")
	var settled := InteractPrompt.texel_at(1.0,ZOOM)
	var sizes: Array[float] = []
	var steps: Array[int] = []
	for beat in range(100,105):
		bubble.place(beat,ZOOM)
		sizes.append(bubble.body.pixel_size)
		steps.append(_step(bubble,art))
	check(sizes[0]<settled and sizes[1]>settled and is_equal_approx(sizes[2],settled),"the body pops in: small, past its size, then at it %s" % [sizes])
	check(steps==[-1,0,1,2,2],"the glyph comes on the second beat and grows a step a beat %s" % [steps])
	check(bubble.body.region_enabled and bubble.body.region_rect==Rect2(art.emote_rect),"the emote bubble is its sheet rect")
	var lifts := {}
	for beat in range(104,104+2*InteractPrompt.BOB_BEATS):
		bubble.place(beat,ZOOM)
		lifts[bubble.body.offset.y-art.emote_rect.size.y*0.5] = true
	check(lifts.size()==2 and lifts.has(0.0) and lifts.has(float(InteractPrompt.BOB_TEXELS)),"it bobs a texel on the beat %s" % [lifts.keys()])
	var closes := bubble.closes
	check(closes-100==20,"two seconds are twenty beats")
	bubble.place(closes-2,ZOOM)
	var late := [_step(bubble,art),bubble.body.pixel_size]
	bubble.place(closes-1,ZOOM)
	var last := [_step(bubble,art),bubble.body.pixel_size]
	check(late[0]==1 and is_equal_approx(late[1],settled) and last[0]==0 and last[1]<settled,"it closes with the steps reversed %s %s" % [late,last])
	bubble.place(closes,ZOOM)
	check(not bubble.visible and bubble.kind==WorldBubble.Kind.NONE,"then it is gone")
	check(GeneratedLooks.unknown_in(bubble).is_empty(),"its looks are ones the catalogue holds %s" % [GeneratedLooks.unknown_in(bubble)])
	bubble.queue_free()

## The grow step shown (-1 none, the number of steps when a loop frame shows).
func _step(bubble: WorldBubble, art: BubbleArt) -> int:
	if not bubble.glyph.visible: return -1
	var grow: Array = art.glyphs[bubble.glyph_id].grow
	var at := grow.find(Rect2i(bubble.glyph.region_rect))
	return at if at>=0 else grow.size()

func _check_loop(art: BubbleArt) -> void:
	var bubble := WorldBubble.new()
	bubble.art = art
	root.add_child(bubble)
	bubble.show_glyph("sleep",3.0,0,OverheadBubbles.REACTION)
	var shown := {}
	for beat in range(4,4+4*WorldBubble.LOOP_BEATS):
		bubble.place(beat,ZOOM)
		shown[Rect2i(bubble.glyph.region_rect)] = true
	var loop: Array = art.glyphs.sleep.loop
	check(shown.size()==loop.size() and shown.has(loop[0]) and shown.has(loop[1]),"standing, a looping glyph plays its loop frames %s" % [shown.keys()])
	bubble.queue_free()

func _check_heads(art: BubbleArt) -> void:
	var actor := Node3D.new()
	root.add_child(actor)
	var heads := OverheadBubbles.of(actor,OverheadBubbles.PLAYER_HEAD)
	heads.bubble.art = art
	check(heads!=null and OverheadBubbles.of(actor)==heads and actor.get_child_count()==1,"an actor has one set of bubbles")
	check(is_equal_approx(heads.bubble.position.y,OverheadBubbles.PLAYER_HEAD+OverheadBubbles.HEAD_GAP),"over the player's head (the stun stars' height)")
	check(not heads.emote("not_an_emote",OverheadBubbles.EMOTE,false,0),"an emote not in the table is refused")
	check(heads.emote("alert",OverheadBubbles.REACTION,false,0) and heads.bubble.level==OverheadBubbles.REACTION,"a reaction shows")
	check(heads.say("Bauen",OverheadBubbles.HINT,1.2,1) and heads.bubble.kind==WorldBubble.Kind.TEXT,"a hint replaces it")
	check(not heads.emote("heart",OverheadBubbles.EMOTE,false,2) and heads.bubble.kind==WorldBubble.Kind.TEXT,"a player emote does not push a hint away")
	check(heads.say("Form",OverheadBubbles.HINT,1.2,3) and heads.bubble.lines==PackedStringArray(["Form"]),"the newest hint replaces the one before")
	var gone := heads.bubble.closes
	check(not heads.showing(gone) and heads.emote("alert",OverheadBubbles.EMOTE,false,gone),"after the hint is gone an emote shows")
	var night := OverheadBubbles.of(actor)
	check(not night.emote("greet",OverheadBubbles.EMOTE,true,gone+1),"the greeting's moon is a glyph this art lacks: refused, nothing half-drawn")
	actor.queue_free()

func _check_text(art: BubbleArt) -> void:
	var bubble := WorldBubble.new()
	bubble.art = art
	root.add_child(bubble)
	check(bubble.show_text("Bauen",1.2,0,OverheadBubbles.HINT),"a text is shown")
	bubble.place(0,ZOOM)
	check(not bubble.label.visible,"the text waits while the body pops")
	bubble.place(WorldBubble.POP_BEATS,ZOOM)
	check(bubble.label.visible and bubble.label.text=="Bauen","then stands in it")
	var size := WorldBubble.text_body(bubble.lines)
	check(bubble.body.texture.get_width()==size.x and bubble.body.texture.get_height()==size.y+art.tail_below(),"its body is grown round it")
	var long := "Wort"
	for i in range(40): long += " Wort"
	var cut := WorldBubble.wrap_lines(long)
	check(cut.size()==WorldBubble.TEXT_LINES and cut[cut.size()-1].ends_with(WorldBubble.ELLIPSIS),"an over-long text is cut to %d lines and ends in an ellipsis" % WorldBubble.TEXT_LINES)
	var texts: Variant = JSON.parse_string(FileAccess.get_file_as_string(UI_TEXT))
	var too_long: Array[String] = []
	var measured := 0
	for key: String in texts:
		if not (key.begins_with("TOOL_") or key.begins_with("WHEEL_MODE_") or key.begins_with("WHEEL_LAYER_")): continue
		for language: String in ["de","en"]:
			var value := str((texts[key] as Dictionary).get(language,""))
			if value.is_empty() or value.contains("%"): continue
			measured += 1
			var wrapped := WorldBubble.wrap_lines(value)
			var over := wrapped.size()>WorldBubble.TEXT_LINES or wrapped[wrapped.size()-1].ends_with(WorldBubble.ELLIPSIS)
			for line: String in wrapped: over = over or (WorldBubble.text_width(line)>WorldBubble.TEXT_WIDTH and line.contains(" "))
			if over: too_long.append("%s/%s" % [key,language])
	check(measured>100 and too_long.is_empty(),"every tool message and wheel name fits a bubble uncut in German and English (%d measured) %s" % [measured,too_long])
	bubble.queue_free()

func _check_table() -> void:
	check(EmoteTable.ids().size()==14 and EmoteTable.wheel().size()==8,"fourteen emotes, eight in the wheel")
	check(EmoteTable.glyph("greet",false)=="greet_sun" and EmoteTable.glyph("greet",true)=="greet_moon","the greeting is the sun by day and the moon by night")
	check(not EmoteTable.has("nonsense") and EmoteTable.seconds("nonsense")==0.0,"an unknown emote is not in the table")
	var spec: Variant = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join(BUILDER_SPEC)))
	var built: Dictionary = (spec as Dictionary).get("glyphs",{}) if spec is Dictionary else {}
	var missing: Array[String] = []
	for id: String in EmoteTable.ids():
		for night: bool in [false,true]:
			if not built.has(EmoteTable.glyph(id,night)): missing.append(EmoteTable.glyph(id,night))
	check(not built.is_empty() and missing.is_empty(),"every emote's glyph is one the art builder makes %s" % [missing])

## The art the game ships (assets/runtime/ui/bubbles/v1, approved by the user
## 2026-10-25): it is read, holds every emote's glyph by day and night, its
## emote bubble is the fixed 16 px one and the wheel can open with it.
func _check_shipped() -> void:
	BubbleArt.forget()
	var shipped := BubbleArt.shared()
	check(shipped!=null,"the shipped bubble art is read")
	if shipped==null: return
	var missing: Array[String] = []
	for id: String in EmoteTable.ids():
		for night: bool in [false,true]:
			if not shipped.has_glyph(EmoteTable.glyph(id,night)): missing.append(EmoteTable.glyph(id,night))
	check(missing.is_empty(),"it holds every emote's glyph by day and night %s" % [missing])
	check(shipped.emote_rect.size==Vector2i(16,16) and shipped.glyph_frame==Vector2i(12,12),"its emote bubble is the fixed 16 px one")
	var wheel := EmoteWheel.new()
	check(wheel.art==shipped and wheel.can_open(),"the emote wheel opens with it")
	wheel.free()
