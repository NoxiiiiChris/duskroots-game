extends SceneTree
## The title's scene round the codex (TitleScene, user 2026-10-15), headless
## on the exported parts and the menu codex:
##   * the export loads completely (every part with its mask, sizes as the
##     index says); a folder without one is refused;
##   * one art pixel = one book pixel: every part at the book's scale, on
##     whole physical pixels; the altar centred under the resting book, its
##     front rim under the row of entries; the stones round the book; the
##     islands clear of the book; the pillars in the bottom corners;
##   * motion on the beat in whole art pixels: the book and the stones bob,
##     the islands drift, the water flows, the runes take the book's glow;
##   * the altar lights the book from below until release(), which stops
##     the bob and the light and leaves the scene in place.

const CANVAS := Vector2(960,540)
const GUI := 2
const UNIT := 1.0
const SLOT_AT := Vector2(381,107)
const MOTION_BEATS := 120
const EPSILON := 0.001

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func whole(value: float) -> bool:
	return absf(value*GUI-roundf(value*GUI))<EPSILON

func run() -> void:
	var missing := TitleScene.new()
	check(not missing.configure("res://assets/runtime/ui/no_such_scene/") and missing.parts.is_empty(),"a folder without an export is refused")
	missing.free()
	var stage := Control.new()
	stage.size = CANVAS
	root.add_child(stage)
	var scene := TitleScene.new()
	scene.size = CANVAS
	stage.add_child(scene)
	check(scene.configure(),"the title scene's export loads")
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TitleScene.FOLDER+TitleScene.INDEX))
	check(scene.parts.size()==TitleScene.ORDER.size(),"every part is there (%d)" % scene.parts.size())
	for key: String in TitleScene.ORDER:
		var part := scene.parts[key] as TextureRect
		var shading := part.material as ShaderMaterial
		check(part.get_index()==TitleScene.ORDER.find(key),"%s is drawn in its place back to front" % key)
		check(Vector2i(part.texture.get_size())==Vector2i(int(index.parts[key][0]),int(index.parts[key][1])) and shading!=null
			and shading.get_shader_parameter("mask") is Texture2D,"%s has its art and its mask" % key)
	var slot := Control.new()
	slot.position = SLOT_AT
	stage.add_child(slot)
	var book := CodexBook.new()
	slot.add_child(book)
	check(book.configure(),"the menu codex loads")
	book.show_rest()
	book.pixel_scale = UNIT
	scene.follow(book,slot)
	scene.set_art_scale(UNIT,GUI)
	check(scene.holds_book() and is_equal_approx(book.underglow,1.0),"the scene holds the book and lights it from below")
	var rest := book.rest_box
	var altar := scene.parts[TitleScene.ALTAR] as TextureRect
	var altar_size := scene.art_size(TitleScene.ALTAR)
	check(scene.room_below()==TitleScene.ALTAR_BELOW+altar_size.y-altar_size.y/2-TitleScene.ALTAR_UNDER_ROW,"the altar's room leaves its front rim to the row (%d)" % scene.room_below())
	for key: String in TitleScene.ORDER:
		var part := scene.parts[key] as TextureRect
		check(part.size==Vector2(scene.art_size(key))*UNIT and whole(part.position.x) and whole(part.position.y),
			"%s stands at the book's scale on whole physical pixels (%s)" % [key,part.position])
	var book_middle := SLOT_AT+Vector2(rest.size)*UNIT*0.5
	check(absf(altar.position.x+altar.size.x*0.5-book_middle.x)<=UNIT and
		absf(altar.position.y+altar.size.y*0.5-(SLOT_AT.y+(rest.size.y+TitleScene.ALTAR_BELOW)*UNIT))<=UNIT,
		"the altar stands centred under the resting book (%s)" % altar.position)
	for key: String in TitleScene.STONE_SPOTS:
		var stone := scene.parts[key] as TextureRect
		var spot: Vector2 = book_middle+Vector2(TitleScene.STONE_SPOTS[key])*UNIT
		check(stone.get_rect().get_center().distance_to(spot)<=TitleScene.STONE_BOB*UNIT+UNIT,"%s floats at its spot round the book" % key)
	var book_rect := Rect2(SLOT_AT,Vector2(rest.size)*UNIT)
	for key: String in [TitleScene.ISLAND_LEFT,TitleScene.ISLAND_RIGHT]:
		var island := (scene.parts[key] as TextureRect).get_rect()
		var clear := island.end.x<=book_rect.position.x if key==TitleScene.ISLAND_LEFT else island.position.x>=book_rect.end.x
		check(clear,"%s stays clear of the book (%s)" % [key,island])
	var left := (scene.parts[TitleScene.PILLAR_LEFT] as TextureRect).get_rect()
	var right := (scene.parts[TitleScene.PILLAR_RIGHT] as TextureRect).get_rect()
	var overhang := Vector2(TitleScene.PILLAR_OVERHANG)*UNIT
	check(is_equal_approx(left.position.x,-overhang.x) and absf(left.end.y-(CANVAS.y+overhang.y))<=UNIT
		and absf(right.end.x-(CANVAS.x+overhang.x))<=UNIT and absf(right.end.y-(CANVAS.y+overhang.y))<=UNIT,
		"the pillars stand in the bottom corners (%s, %s)" % [left,right])
	motion(scene,book)
	# Play: the scene lets the book go and stays where it is.
	var held := book.position
	scene.release()
	check(not scene.holds_book() and is_zero_approx(book.underglow),"release stops the bob and the light from below")
	for beat in range(TitleScene.FLOW_PERIOD*3): scene.advance(TitleScene.BEAT_SECONDS)
	check(book.position==held,"the released book is not moved by the scene")
	stage.queue_free()
	await process_frame
	print("TITLE SCENE TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func motion(scene: TitleScene, book: CodexBook) -> void:
	var base := -Vector2(book.rest_box.position)*UNIT
	var stone := scene.parts["stone_1"] as TextureRect
	var island := scene.parts[TitleScene.ISLAND_LEFT] as TextureRect
	scene.advance(TitleScene.BEAT_SECONDS*0.5)
	check(scene.beats==0,"nothing moves between beats")
	scene.advance(TitleScene.BEAT_SECONDS*0.5)
	check(scene.beats==1 and scene.flow==1,"a beat steps the scene and the water")
	var bobs := {}
	var stones := {}
	var drifts := {}
	var flows := {}
	var glow_ok := true
	var stone_base := stone.position
	var island_base := island.position
	for beat in range(MOTION_BEATS):
		book.advance(TitleScene.BEAT_SECONDS)
		scene.advance(TitleScene.BEAT_SECONDS)
		var bob := (book.position.y-base.y)/UNIT
		bobs[bob] = true
		stones[(stone.position.y-stone_base.y)/UNIT] = true
		drifts[(island.position.y-island_base.y)/UNIT] = true
		flows[scene.flow] = true
		var shading := stone.material as ShaderMaterial
		glow_ok = glow_ok and is_equal_approx(float(shading.get_shader_parameter("glow_strength")),book.glow_strength())
	var all_whole := func(values: Dictionary) -> bool: return values.keys().all(func(v: float) -> bool: return is_equal_approx(v,roundf(v)))
	check(all_whole.call(bobs) and bobs.size()>2 and bobs.keys().all(func(v: float) -> bool: return absf(v)<=TitleScene.BOOK_BOB),
		"the book bobs in whole art pixels within its amplitude (%s)" % [bobs.keys()])
	check(all_whole.call(stones) and stones.size()>2,"the stones bob in whole art pixels (%s)" % [stones.keys()])
	check(all_whole.call(drifts) and drifts.size()>2,"the islands drift in whole art pixels (%s)" % [drifts.keys()])
	check(flows.size()==TitleScene.FLOW_PERIOD,"the water flows through its whole period")
	check(glow_ok,"the runes take the book's glow on every beat")
