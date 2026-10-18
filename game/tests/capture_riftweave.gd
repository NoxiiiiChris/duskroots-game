extends SceneTree
## Review captures of the Rissgeflecht's pages in the game (6c, 6e), in a window
## (run only with the user's release; it compiles the screen's two canvas
## shaders on the real renderer):
##     Godot --path game --script res://tests/capture_riftweave.gd -- <out dir> [world picture]
## Builds the page alone (bed with its life, roots, light, seals; no world is
## started) over an old world capture standing in for the live world, at the
## layout's 1440 x 900, with the sample state, and writes one picture per beat
## for a loop at the first screen and at the deep: <out dir>/schirm1_NN.png,
## <out dir>/tiefe_NN.png, then a first stage set and its root growing:
## <out dir>/wachsen_NN.png; the detail page with the strip over the world at
## the strip's feet, <out dir>/streifen.png, and a stage set there growing its
## root: <out dir>/streifen_wachsen_NN.png; the panel of every kind of node,
## <out dir>/tafel_<kind>.png, a keystone's panel turning:
## <out dir>/umdrehen_NN.png, and its stone's life (veins, spores) for
## LIFE_BEATS beats: <out dir>/tafel_leben_NN.png. The approved animation sample and the detail
## mockups (round 12) are the reference.

const LAYOUT := Vector2i(1440,900)
const LOOP := 40
const SETTLE_FRAMES := 4
## Where the figure's feet stand in the world capture (as shares of its size)
## and how wide the capture is drawn (the mockups' tree_mockups_r4.py).
const WORLD_FEET := Vector2(0.478,0.519)
const WORLD_WIDTH := 1500.0
const ELEMENT := "nature"
## The focused node of the loops, and the one whose first stage is set at the end.
const FOCUS := "shape.lasso"
const GROW := "shape.span"
## Beats of the panel's life captured: a trunk vein's pulse comes round once.
const LIFE_BEATS := 36
## The strip's node whose first stage is set on the detail page.
const STRIP_GROW := "shape.layers"
## The panels shown: name -> [node, back side]; "versiegelt" takes the first sealed node.
const PANELS := {"schluessel_vorne":["shape.bridge",false],"schluessel_hinten":["shape.bridge",true],
	"knoten_vorne":["shape.lasso",false],"knoten_hinten":["shape.lasso",true],"versiegelt":["",false],
	"rune":["body.tough",false],"naht_vorne":["seam.shape|dissolve",false],"naht_hinten":["seam.shape|dissolve",true]}

var directory := ""

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.is_empty():
		push_error("capture_riftweave: give an output folder")
		quit(1)
		return
	directory = arguments[0]
	DirAccess.make_dir_recursive_absolute(directory)
	root.size = LAYOUT
	root.content_scale_size = LAYOUT
	var art := RiftweaveArt.load_default()
	var tree := RiftweaveTree.load_default()
	var progress := RiftweaveProgress.from_data(tree,tree.sample_progress,ELEMENT)
	if not art.valid or progress==null:
		push_error("capture_riftweave: art or sample state missing")
		quit(1)
		return
	var holder := Control.new()
	holder.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	holder.size = Vector2(LAYOUT)
	root.add_child(holder)
	var backdrop := ColorRect.new()
	backdrop.color = Color8(8,10,16)
	backdrop.size = Vector2(LAYOUT)
	holder.add_child(backdrop)
	var world := TextureRect.new()
	holder.add_child(world)
	var page := RiftweavePage.new()
	holder.add_child(page)
	page.configure(art,tree)
	page.show_state(progress)
	var feet := Vector2(art.socket(RiftweaveTree.CORE).x*RiftweaveArt.TEXEL,RiftweaveScreen.GROUND_Y)
	if arguments.size()>1: _world(world,arguments[1],feet)
	page.set_focus(FOCUS)
	for scene: String in ["schirm1","tiefe"]:
		var scroll := 0.0 if scene=="schirm1" else RiftweaveScreen.DEEP_SCROLL
		page.position.y = -scroll
		world.position.y = world.get_meta("top",0.0)-scroll
		for beat in range(LOOP):
			page.step(beat)
			await _shot("%s_%02d" % [scene,beat])
	# A first stage set on the focused node: its roots grow beat by beat.
	page.position.y = 0.0
	world.position.y = world.get_meta("top",0.0)
	page.set_focus(GROW)
	progress.take(GROW)
	for step in range(RiftweaveScreen.GROW_STEPS+1):
		page.show_state(progress,{GROW:float(step)/RiftweaveScreen.GROW_STEPS})
		page.step(step)
		await _shot("wachsen_%02d" % step)
	# The detail page: the strip with the world at its left, then a root growing on it.
	page.visible = false
	var detail := RiftweaveDetail.new()
	holder.add_child(detail)
	detail.configure(art,tree,page.nodes)
	world.position = Vector2(world.position.x,world.get_meta("top",0.0))+RiftweaveScreen.STRIP_FEET-feet
	page.show_state(progress)
	detail.show_state(progress,FOCUS)
	await _shot("streifen")
	progress.take(STRIP_GROW)
	page.show_state(progress)
	for step in range(RiftweaveScreen.GROW_STEPS+1):
		detail.show_state(progress,STRIP_GROW,{STRIP_GROW:float(step)/RiftweaveScreen.GROW_STEPS})
		await _shot("streifen_wachsen_%02d" % step)
	# The panel of every kind of node, then a keystone's turning at the beat.
	for picture: String in PANELS:
		var id: String = PANELS[picture][0]
		if id.is_empty():
			for other: String in tree.nodes:
				if id.is_empty() and progress.node_state(other)==RiftweaveProgress.State.SEALED and tree.node(other).kind=="node": id = other
		detail.show_state(progress,id)
		detail.panel.back = PANELS[picture][1]
		detail.panel.redraw()
		await _shot("tafel_"+picture)
	detail.show_state(progress,"shape.bridge")
	detail.front()
	detail.turn()
	for step in range(RiftweavePanel.TURN.size()+1):
		await _shot("umdrehen_%02d" % step)
		detail.step(step)
	detail.front()
	for beat in range(LIFE_BEATS):
		detail.step(beat)
		await _shot("tafel_leben_%02d" % beat)
	quit(0)

## The stand-in world, drawn as wide as in the mockups with its feet on `feet`.
func _world(world: TextureRect, path: String, feet: Vector2) -> void:
	var image := Image.load_from_file(path)
	if image==null: return
	var height := roundf(WORLD_WIDTH*image.get_height()/image.get_width())
	world.texture = ImageTexture.create_from_image(image)
	world.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	world.stretch_mode = TextureRect.STRETCH_SCALE
	world.size = Vector2(WORLD_WIDTH,height)
	world.position = feet-Vector2(roundf(WORLD_FEET.x*WORLD_WIDTH),roundf(WORLD_FEET.y*height))
	world.set_meta("top",world.position.y)

func _shot(name: String) -> void:
	for frame in range(SETTLE_FRAMES): await process_frame
	await RenderingServer.frame_post_draw
	var path := "%s/%s.png" % [directory,name]
	var error := root.get_texture().get_image().save_png(path)
	if error!=OK: print("capture ",path," ",error_string(error))
