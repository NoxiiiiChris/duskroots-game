class_name CodexScreen
extends RefCounted
## A menu screen that shows the open codex in the middle of space (A4.95):
## mounts the book with two pages into the app's menu, opens it and hands the
## keys to a page; leaving closes it and fades calmly to what comes next.

const BOOK_SCALE_LARGE := 2
## Free edge round the book: sides, and room for the hint line below.
const CANVAS_MARGIN := Vector2(24,44)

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
	var holder := CenterContainer.new()
	holder.name = "CodexHolder"
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	app.menu_items.add_child(holder)
	book.pixel_scale = scale_for(app.menu.size,book.frame_size)
	holder.add_child(book)
	book.set_content(CodexBook.Side.LEFT,left)
	book.set_content(CodexBook.Side.RIGHT,right)
	MenuLayout.hints(app.menu_items,hints)
	book.open(func() -> void: book.activate(first))
	app.request_pixel_ui_layout()
	return book

## Whole screen units per book pixel: the large book where it fits.
static func scale_for(canvas: Vector2, frame: Vector2i) -> int:
	var large := Vector2(frame*BOOK_SCALE_LARGE)+2.0*CANVAS_MARGIN
	return BOOK_SCALE_LARGE if canvas.x>=large.x and canvas.y>=large.y else 1

## Closes the book, then fades to `then`. Without a book `then` runs at once.
static func leave(app: Node, book: CodexBook, then: Callable) -> void:
	if book==null or not is_instance_valid(book):
		then.call()
		return
	# Already on its way out.
	if book.current_clip()==CodexBook.CLOSE: return
	book.close(func() -> void: MenuLayout.fade_through(app.menu,then))
