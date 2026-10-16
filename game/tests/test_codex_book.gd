extends SceneTree
## The codex book of the menus (A4.95), headless on the exported strips:
##   * the export loads completely; a folder without one is refused;
##   * clips step on their frame durations: the closed book holds, open runs
##     into the breathing open book, close ends shut, a turn hands the next
##     pages over; callbacks run once, at the clip's end;
##   * the pages' rest rectangles come from the idle frame's uv map;
##   * export v3 (user 2026-10-16): the title's book hovers front-on and
##     rocks in a loop; to open it swings on to its next front pose, a beat
##     a pose, then opens; v2's oblique rest is not loaded;
##   * only the still open book passes input on: a click inside a page
##     reaches the widget under it, keys go to the active page;
##   * the codex pixel font: one glyph pixel per texel at its size, lower case
##     shows the upper-case glyphs, other characters fall back to the lore font.

const STEP := 0.1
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

func seconds_of(book: CodexBook, clip: String) -> float:
	var total := 0.0
	for duration: float in book.clips[clip].durations: total += duration
	return total

func font() -> void:
	var codex := DuskrootTypography.CODEX
	var size := DuskrootTypography.CODEX_SIZE
	check(codex!=null and size==7,"the codex font is a typography role")
	for text: String in ["A","Z","a","z","Ä","ä","0","9","%","+","→",":","?"]:
		check(codex.has_char(text.unicode_at(0)),"the codex font has '%s'" % text)
	# Advance = glyph width + 1; the widest glyphs are five pixels.
	check(codex.get_string_size("AB",HORIZONTAL_ALIGNMENT_LEFT,-1,size).x==12.0,"two wide glyphs advance twelve pixels (%s)" % codex.get_string_size("AB",HORIZONTAL_ALIGNMENT_LEFT,-1,size).x)
	check(codex.get_string_size("I I",HORIZONTAL_ALIGNMENT_LEFT,-1,size).x==codex.get_string_size("I",HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*2.0+4.0,"a space advances four pixels")
	check(codex.get_string_size("duskroot",HORIZONTAL_ALIGNMENT_LEFT,-1,size)==codex.get_string_size("DUSKROOT",HORIZONTAL_ALIGNMENT_LEFT,-1,size),"lower case shows the upper-case glyphs")
	check(codex.get_height(size)==9.0,"a line is nine pixels high (%s)" % codex.get_height(size))
	check(codex.has_char("@".unicode_at(0)),"a character outside the font falls back to the lore font")

func run() -> void:
	font()
	var missing := CodexBook.new()
	check(not missing.configure("res://assets/runtime/ui/no_such_book/") and not missing.ready_to_show,"a folder without an export is refused")
	missing.advance(1.0)
	missing.free()
	var book := CodexBook.new()
	root.add_child(book)
	check(book.configure() and book.ready_to_show,"the menu codex export loads")
	check(book.frame_size==Vector2i(432,360) and book.page_size==Vector2i(172,228),"frame and page sizes come from the manifest")
	for clip: String in [CodexBook.CLOSED,CodexBook.OPEN,CodexBook.IDLE,CodexBook.CLOSE,CodexBook.TURN_FORWARD,CodexBook.TURN_BACK]:
		check(book.clips.has(clip) and int(book.clips[clip].frames)>=1,"clip %s is there" % clip)
	book.pixel_scale = 2
	check(book.custom_minimum_size==Vector2(864,720),"the book is shown at a whole pixel scale")
	check(book.rest_rect(CodexBook.Side.LEFT)==Rect2i(44,88,172,228) and book.rest_rect(CodexBook.Side.RIGHT)==Rect2i(216,88,172,228),
		"the rest rectangles come from the idle uv map (%s, %s)" % [book.rest_rect(CodexBook.Side.LEFT),book.rest_rect(CodexBook.Side.RIGHT)])
	# Clips.
	check(book.current_clip()==CodexBook.CLOSED and not book.at_rest(),"a configured book shows the closed cover")
	book.advance(5.0)
	check(book.current_clip()==CodexBook.CLOSED and book.current_frame()==0,"the closed book holds")
	var opened := [0]
	var finished: Array[String] = []
	book.clip_finished.connect(func(clip: String) -> void: finished.append(clip))
	book.open(func() -> void: opened[0] += 1)
	check(book.current_clip()==CodexBook.OPEN and book.current_frame()==0,"open starts on its first frame")
	var frames: Array[int] = []
	var clock := 0.0
	while clock<seconds_of(book,CodexBook.OPEN)-STEP-EPSILON:
		book.advance(STEP)
		clock += STEP
		frames.append(book.current_frame())
	check(book.current_clip()==CodexBook.OPEN and opened[0]==0,"the callback waits for the last frame")
	var rising := true
	for index in range(1,frames.size()): rising = rising and frames[index]>=frames[index-1]
	check(rising and frames.back()==int(book.clips[CodexBook.OPEN].frames)-1,"open steps through its frames in order")
	check(frames[0]==0,"the first frame holds for its 200 ms")
	book.advance(STEP)
	check(book.current_clip()==CodexBook.IDLE and book.at_rest() and opened[0]==1 and finished==[CodexBook.OPEN],"open runs into the still open book and reports once")
	book.advance(seconds_of(book,CodexBook.IDLE)*2.0+STEP)
	check(book.current_clip()==CodexBook.IDLE and opened[0]==1,"the open book breathes in a loop")
	var low := 1.0
	var high := 0.0
	for beat in range(60):
		book.advance(STEP)
		low = minf(low,book.glow_strength())
		high = maxf(high,book.glow_strength())
	check(low<high and low>=CodexBook.GLOW_OPACITY*CodexBook.BREATH_LOW-EPSILON and high<=CodexBook.GLOW_OPACITY*CodexBook.BREATH_HIGH+EPSILON,"the glow breathes between its bounds")
	# Pages and input on the still book.
	var presses := {"left":0,"right":0}
	var left_button := _button(presses,"left")
	var right_button := _button(presses,"right")
	book.set_content(CodexBook.Side.LEFT,left_button)
	book.set_content(CodexBook.Side.RIGHT,right_button)
	await process_frame
	check(book.content(CodexBook.Side.LEFT)==left_button and left_button.size==Vector2(book.page_size),"a page's content fills its viewport")
	_click(book,CodexBook.Side.LEFT)
	check(presses.left==1 and presses.right==0,"a click on the left page reaches its widget")
	_click(book,CodexBook.Side.RIGHT)
	check(presses.left==1 and presses.right==1 and book.active_side()==CodexBook.Side.RIGHT,"a click on the right page reaches its widget and makes that page active")
	book.activate(CodexBook.Side.LEFT)
	left_button.grab_focus()
	_key(book,KEY_ENTER)
	check(presses.left==2 and presses.right==1,"keys go to the active page")
	# A turn hands the next pages over.
	var next_left := _button(presses,"next_left")
	var next_right := _button(presses,"next_right")
	book.set_content(CodexBook.Side.NEXT_LEFT,next_left)
	book.set_content(CodexBook.Side.NEXT_RIGHT,next_right)
	var turned := [0]
	book.turn(true,func() -> void: turned[0] += 1)
	check(book.current_clip()==CodexBook.TURN_FORWARD and not book.at_rest(),"a turn plays its clip")
	_click(book,CodexBook.Side.LEFT)
	check(presses.left==2,"a moving book passes no input on")
	book.advance(seconds_of(book,CodexBook.TURN_FORWARD)+EPSILON)
	check(book.at_rest() and turned[0]==1,"the turn ends on the still book")
	check(book.content(CodexBook.Side.LEFT)==next_left and book.content(CodexBook.Side.RIGHT)==next_right and book.content(CodexBook.Side.NEXT_LEFT)==null,"the next pages became the pages")
	await process_frame
	check(not is_instance_valid(left_button) or left_button.is_queued_for_deletion() or left_button.get_parent()==null,"the old pages are gone")
	# Close.
	var closed := [0]
	book.close(func() -> void: closed[0] += 1)
	book.advance(seconds_of(book,CodexBook.CLOSE)-STEP)
	check(book.current_clip()==CodexBook.CLOSE and closed[0]==0,"close plays to its end first")
	book.advance(STEP+EPSILON)
	check(book.current_clip()==CodexBook.CLOSED and closed[0]==1 and not book.at_rest(),"close ends on the shut book")
	book.show_open()
	check(book.at_rest(),"the open book can be shown at once")
	book.queue_free()
	title_rest()
	await process_frame
	print("CODEX BOOK TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func title_rest() -> void:
	var book := CodexBook.new()
	root.add_child(book)
	check(book.configure() and book.clips.has(CodexBook.HOVER) and not book.clips.has("rest_oblique") and not book.clips.has("face"),
		"export v3 has the hover and no oblique rest")
	var hover: Dictionary = book.clips[CodexBook.HOVER]
	check(hover.loop and int(hover.frames)>2 and hover.front==PackedInt32Array([0,4]),"the hover loops and names its front poses (%s)" % hover.front)
	check(book.rest_box.has_area() and book.rest_box.encloses(book.closed_box) and book.rest_box!=book.closed_box,"the hover's poses have their own box round the closed book (%s)" % book.rest_box)
	var menus := book.motion_box
	check(menus.encloses(book.closed_box) and menus.end.y==book.closed_box.end.y,
		"the menus' motion box leaves the title's hover out (%s)" % menus)
	book.show_rest()
	check(book.current_clip()==CodexBook.HOVER and book.resting() and not book.at_rest(),"the book hovers at rest")
	check(is_equal_approx(book.opening_seconds(),seconds_of(book,CodexBook.OPEN)),"from a front pose it opens at once")
	var seen := {}
	for step in range(roundi(seconds_of(book,CodexBook.HOVER)/STEP)):
		book.advance(STEP)
		seen[book.current_frame()] = true
	check(seen.size()==int(hover.frames) and book.current_clip()==CodexBook.HOVER,"it rocks through every pose and goes on (%d)" % seen.size())
	# Into the third pose: two beats to the next front pose (frame 4).
	book.show_rest()
	book.advance(float(hover.durations[0])+float(hover.durations[1])+EPSILON)
	check(book.current_frame()==2 and book.steps_to_front()==2,"two poses from the front (%d, %d)" % [book.current_frame(),book.steps_to_front()])
	var opening := book.opening_seconds()
	check(is_equal_approx(opening,2.0*CodexBook.BEAT_SECONDS+seconds_of(book,CodexBook.OPEN)),"opening takes the swing to the front and the open clip")
	var opened := [0]
	book.open(func() -> void: opened[0] += 1)
	check(book.current_clip()==CodexBook.HOVER and not book.resting(),"it first swings on, no longer at rest")
	book.advance(CodexBook.BEAT_SECONDS+EPSILON)
	check(book.current_clip()==CodexBook.HOVER and book.current_frame()==3,"a beat a pose")
	book.advance(CodexBook.BEAT_SECONDS)
	check(book.current_clip()==CodexBook.OPEN and opened[0]==0,"at the front pose it opens")
	book.advance(seconds_of(book,CodexBook.OPEN)+EPSILON)
	check(book.at_rest() and opened[0]==1,"and lies open; the callback runs once")
	book.show_closed()
	check(is_equal_approx(book.opening_seconds(),seconds_of(book,CodexBook.OPEN)),"the closed book opens without a swing")
	book.queue_free()

func _button(presses: Dictionary, key: String) -> Button:
	var button := Button.new()
	button.name = key
	presses[key] = presses.get(key,0)
	button.pressed.connect(func() -> void: presses[key] += 1)
	return button

## A full click in the middle of a page of the still book.
func _click(book: CodexBook, side: int) -> void:
	var rect := book.rest_rect(side)
	var at := (Vector2(rect.position)+Vector2(rect.size)*0.5)*float(book.pixel_scale)
	for pressed: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		book._gui_input(event)

func _key(book: CodexBook, code: Key) -> void:
	for pressed: bool in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		book._input(event)
