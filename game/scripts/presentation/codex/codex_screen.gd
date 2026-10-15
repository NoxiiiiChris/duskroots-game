class_name CodexScreen
extends RefCounted
## A menu screen that shows the open codex in the middle of space (A4.95):
## mounts the book with two pages into the app's menu, opens it and hands the
## keys to a page; leaving closes it and fades calmly to what comes next.
## The book's size follows the book one sees, not its frame (user
## 2026-10-14): the largest whole number of physical pixels per book pixel
## at which the closed book stands at most CLOSED_SHARE of the screen's
## height and everything it shows while it moves fits between the top and
## the hint line (physical_scale); it stands centred in that room.

## Free edge round the book: the sides and the top; below it the hint line.
const CANVAS_MARGIN := Vector2(24,4)
const HINT_ROOM := MenuLayout.HINT_MARGIN+MenuLayout.HINT_HEIGHT
const CLOSED_SHARE := 0.8

## The book on the screen, or null without its export (the caller then
## falls back to a plain floating screen).
static func open(app: Node, left: CodexPage, right: CodexPage, hints: Array, first: int = CodexBook.Side.RIGHT) -> CodexBook:
	var book := CodexBook.new()
	book.name = "CodexBook"
	if not book.configure():
		book.free()
		for page: CodexPage in [left,right]:
			if page!=null: page.free()
		return null
	MenuLayout.clear(app.menu_items)
	var holder := Control.new()
	holder.name = "CodexHolder"
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	app.menu_items.add_child(holder)
	holder.add_child(book)
	fit(book,app)
	# A changed window sizes and centres it anew.
	holder.resized.connect(func() -> void: if is_instance_valid(book): fit(book,app))
	book.set_content(CodexBook.Side.LEFT,left)
	book.set_content(CodexBook.Side.RIGHT,right)
	MenuLayout.hints(app.menu_items,hints)
	book.open(func() -> void: book.activate(first))
	app.request_pixel_ui_layout()
	return book

## Sizes `book` for the app's menu canvas and centres it there.
static func fit(book: CodexBook, app: Node) -> void:
	var gui := gui_scale(app)
	var canvas: Vector2 = app.menu.size
	book.pixel_scale = float(physical_scale(book,canvas,gui))/gui
	book.position = centred(book,canvas,gui)

## The app's GUI scale: physical pixels per canvas unit.
static func gui_scale(app: Node) -> int:
	return DuskrootUiScale.gui_scale(DuskrootUiScale.render_size(app.get_viewport()))

## The room for the book on a canvas (canvas units): the margins and the
## hint line kept free.
static func room(canvas: Vector2) -> Rect2:
	return Rect2(CANVAS_MARGIN,canvas-Vector2(CANVAS_MARGIN.x*2.0,CANVAS_MARGIN.y+HINT_ROOM))

## Physical pixels per book pixel on a canvas shown at `gui` physical pixels
## per unit: the largest whole number at which the book fits (see the class
## notes), with `stacked` canvas units above and below the closed book (the
## title's logo and entries). `resting` (book pixels) replaces the closed
## book's size where the screen shows more at rest (the title: the oblique
## book over its altar). At least one.
static func physical_scale(book: CodexBook, canvas: Vector2, gui: int, stacked: float = 0.0, resting: Vector2i = Vector2i.ZERO) -> int:
	var scale := 1
	while _fits(book,scale+1,canvas,gui,stacked,resting): scale += 1
	return scale

static func _fits(book: CodexBook, scale: int, canvas: Vector2, gui: int, stacked: float, resting: Vector2i) -> bool:
	var unit := float(scale)/maxi(1,gui)
	var free := room(canvas).size
	var closed := Vector2(resting if resting!=Vector2i.ZERO else book.closed_box.size)*unit
	var moving := Vector2(book.motion_box.size)*unit
	return closed.y<=canvas.y*CLOSED_SHARE and closed.y+stacked<=free.y and closed.x<=free.x and moving.x<=free.x and moving.y<=free.y

## The book's top left (canvas units, whole physical pixels) at its current
## scale: its motion centred in the room.
static func centred(book: CodexBook, canvas: Vector2, gui: int) -> Vector2:
	var free := room(canvas)
	var unit := book.pixel_scale
	var at := free.position+(free.size-Vector2(book.motion_box.size)*unit)*0.5-Vector2(book.motion_box.position)*unit
	return (at*gui).round()/gui

## Closes the book, then fades to `then`. Without a book `then` runs at once.
static func leave(app: Node, book: CodexBook, then: Callable) -> void:
	if book==null or not is_instance_valid(book):
		then.call()
		return
	# Already on its way out.
	if book.current_clip()==CodexBook.CLOSE: return
	book.close(func() -> void: MenuLayout.fade_through(app.menu,then))
