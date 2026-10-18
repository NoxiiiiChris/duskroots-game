extends SceneTree
## The detail page's panel (user decisions 2026-10-14 and 2026-10-15), headless:
##   * every frame is made at configure in whole texels, its corners the
##     source's own, its run tiled, never stretched; the accent is the
##     element's light and middle tone mixed, the mockups' green for nature;
##   * a keystone's front holds the spell card, its levels and the imprint
##     with the deeds, its back the knowledge, parents and the four fields; a
##     node's front its stages and root way, its back the knowledge; a sealed
##     node shows its ring closed and the deed still open; a rune node one
##     side in runes with its hint and the way there; a seam names both
##     strands, one without a spell too; nothing reaches past the panel;
##   * the turn steps through even texel widths at the beat, the face changes
##     at the edge, a rune node does not turn, a turn is not restarted or
##     clicked through, a new focus and a new entry show the front;
##   * Y and Space turn, Q and E change the strand, a click on the line turns
##     and on the button sets or takes back; the icons follow the device
##     another reader noted first.

class FakePlayer extends Node:
	var element := "nature"
	var stillness: PlayerStillness

class FakeApp extends Node:
	var player: FakePlayer

## Records what a side lays, and where it reaches, instead of drawing it.
class RecordingPanel extends RiftweavePanel:
	var texts: Array[String] = []
	var pictures: Array[String] = []
	var areas: Array[Rect2] = []

	func clear() -> void:
		texts.clear()
		pictures.clear()
		areas.clear()

	func middle(at: Vector2, value: String, size: int, _colour: Color, bold := true, anchor := 0.0) -> void:
		texts.append(value)
		var width := _font(bold).get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
		areas.append(Rect2(at.x-width*anchor,at.y-size*0.5,width,size))

	func key_hint(at: Vector2, name: String, word: String, size: int, colour: Color, anchor := 0.0, bold := false) -> void:
		texts.append(word)
		var width := RiftweaveKeys.hint(null,null,at,name,word,size,colour,anchor,bold)
		areas.append(Rect2(at.x-width*anchor,at.y-size*0.5,width,size))

	func frame(key: String, at: Vector2, _light := 1.0) -> void:
		pictures.append("frame:"+key)
		areas.append(Rect2(at,RiftweavePanel.FRAMES[key][1]))

	func part(id: String, at: Vector2, zoom: int, _light := 1.0) -> void:
		pictures.append("part:"+id)
		var extent := art.region(id).size*zoom
		areas.append(Rect2(at-extent*0.5,extent))

	func gem(full: bool, at: Vector2, _light := 1.0) -> void:
		pictures.append("gem:full" if full else "gem:empty")
		var extent := art.region("gem_full").size*RiftweavePanel.ZOOM
		areas.append(Rect2(at-extent*0.5,extent))

	func runes(at: Vector2, value: String, zoom: int, _colour: Color, centred := false) -> void:
		texts.append("runes:"+value)
		var extent := Vector2(RiftweaveTexts.rune_width(art,value,zoom),art.region("rune_0").size.y*zoom)
		areas.append(Rect2(at-(extent*0.5 if centred else Vector2.ZERO),extent))

	func medallion(id: String, at: Vector2, zoom: int, _outline := RiftweaveNodes.FRAME_OWN) -> void:
		pictures.append("medallion:"+id)
		var extent := Vector2.ONE*RiftweaveArt.DISC*zoom
		areas.append(Rect2(at-extent*0.5,extent))

const BEAT := PlayerStride.BEAT_S
const KEYSTONE := "shape.bridge"
const NODE := "shape.lasso"
const RUNE := "body.tough"
const SEAM := "seam.shape|dissolve"
## How near (per channel) the accent comes to the mockups' green: a mix, not a copy.
const ACCENT_NEAR := 0.08

var checks := 0
var failures := 0

func _initialize() -> void:
	InputBindings.install()

func _process(_delta: float) -> bool:
	var tree := RiftweaveTree.load_default()
	var art := RiftweaveArt.load_default()
	_frames(art)
	_sides(tree,art)
	_input()
	_screen(tree)
	print("RIFTWEAVE PANEL TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
	return true

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func _frames(art: RiftweaveArt) -> void:
	var whole := (art.textures.parts as Texture2D).get_image()
	var sized := true
	var corners := true
	for key: String in RiftweavePanel.FRAMES:
		var entry: Array = RiftweavePanel.FRAMES[key]
		var texels := Vector2i((entry[1] as Vector2)/RiftweaveArt.TEXEL)
		var made := art.nine(entry[0],texels,entry[2])   # as the panel draws it
		sized = sized and made!=null and made.get_size()==Vector2(texels)
		if made==null: continue
		var image := art.nine(entry[0],texels).get_image()   # its own face: the tiling alone
		var source := whole.get_region(Rect2i(art.region(entry[0]+"_nine")))
		var corner := int(art.parts.frames[entry[0]].corner)
		var bottom_right := Vector2i(texels.x-corner,texels.y-corner)
		corners = corners and image.get_region(Rect2i(0,0,corner,corner)).get_data()==source.get_region(Rect2i(0,0,corner,corner)).get_data() \
			and image.get_region(Rect2i(bottom_right,Vector2i(corner,corner))).get_data()==source.get_region(Rect2i(source.get_size()-Vector2i(corner,corner),Vector2i(corner,corner))).get_data()
	check(sized,"every frame is made at its size in whole texels")
	check(corners,"a frame keeps its source's corners")
	var plaque := art.nine("plaque",Vector2i(240,23)).get_image()
	var source_plaque := whole.get_region(Rect2i(art.region("plaque_nine")))
	var corner := int(art.parts.frames.plaque.corner)
	var run := source_plaque.get_width()-corner*2
	check(plaque.get_pixel(corner,0)==plaque.get_pixel(corner+run,0) and plaque.get_pixel(corner+1,0)==source_plaque.get_pixel(corner+1,0),"the edge is tiled from the source, never stretched")

func _sides(tree: RiftweaveTree, art: RiftweaveArt) -> void:
	var progress := RiftweaveProgress.from_data(tree,tree.sample_progress,"nature")
	var nodes := RiftweaveNodes.new()
	nodes.configure(art,tree)
	nodes.show_state(progress)
	var panel := RecordingPanel.new()
	root.add_child(nodes)
	root.add_child(panel)
	panel.configure(art,tree,nodes)
	var lay := func(id: String, back: bool) -> void:
		panel.show_state(progress,id)
		panel.back = back
		panel.clear()
		panel._lay()
	var inside := func() -> bool:
		return panel.areas.all(func(area: Rect2) -> bool: return Rect2(Vector2.ZERO,RiftweavePanel.SIZE).encloses(area))
	var made := RiftweavePanel.FRAMES.keys().all(func(key: String) -> bool:
		var entry: Array = RiftweavePanel.FRAMES[key]
		return panel._frames.has(key) and art.nine(entry[0],Vector2i((entry[1] as Vector2)/RiftweaveArt.TEXEL),entry[2])==panel._frames[key])
	check(made and RiftweavePanel.ZOOM==int(RiftweaveArt.TEXEL),"configure made every frame before any side asks for it")
	var green := RiftweaveArt.accent("nature")
	var mockup := Color("b6dfa7")   # the round 12 mockups' accent for nature (user 2026-10-15: the mix like the mockup)
	check(absf(green.r-mockup.r)<ACCENT_NEAR and absf(green.g-mockup.g)<ACCENT_NEAR and absf(green.b-mockup.b)<ACCENT_NEAR,"the accent is the mockups' green for nature (%s)" % green.to_html(false))
	# A keystone's front and back.
	lay.call(KEYSTONE,false)
	var spell := tree.spell(String(tree.node(KEYSTONE).spell))
	var level_texts: Array = (spell.levels as Array).map(func(level: Variant) -> String: return panel.t(level))
	check(panel.texts.has(panel.s("STAGES_SPELL")) and panel.texts.has(panel.s("SPELL_LEVELS")) and level_texts.all(func(text: String) -> bool: return panel.texts.has(text)),
		"a keystone's front: the spell card and its levels")
	check(panel.pictures.has("frame:spell") and panel.pictures.has("part:card_crest") and panel.pictures.count("frame:level")==level_texts.size(),"the card with its crest, a plaque per level")
	check(panel.texts.has(panel.s("IMPRINT_HEAD")) and panel.texts.count(panel.s("DONE"))==2 and panel.pictures.count("part:clasp_open")==2,"beside it the imprint and the deeds of rings III and II, done")
	check(panel.texts.has(panel.s("TAKE_BACK")) and panel.texts.has(panel.s("TO_BACK")),"a full keystone's button takes back; the line names the back")
	check(inside.call() and panel.accent==RiftweaveArt.accent("nature"),"a keystone's front lies inside the panel, in the element's accent")
	panel.live(7)
	check(panel._face.branch==0 and panel._face.element=="nature" and panel._face.beat==7,"the panel's face shows the strand and the element, and lives at the beat")
	lay.call(KEYSTONE,true)
	var fields := RiftweaveSides.FIELDS.all(func(field: Array) -> bool: return panel.texts.has(panel.s(field[0])))
	check(fields and panel.texts.has(panel.s("GROWS_FROM")) and panel.pictures.has("medallion:shape.lasso") and panel.pictures.has("medallion:shape.forms"),"its back: socket, fusion, companion, sequence and both parents")
	check(panel.texts.has(panel.s("TO_FRONT")) and inside.call(),"the back's line names the front; it lies inside")
	# A node with stages.
	lay.call(NODE,false)
	var stage_names: Array = (tree.node(NODE).stages as Array).map(func(stage: Dictionary) -> String: return panel.t(stage.name))
	check(stage_names.all(func(text: String) -> bool: return panel.texts.has(text)) and panel.pictures.count("frame:stage")==stage_names.size(),"a node's front: a plaque per stage")
	check(panel.texts.has(panel.s("ROOT_WAY")) and panel.pictures.has("medallion:shape.reach") and panel.pictures.has("medallion:shape.span") and panel.pictures.has("medallion:shape.bridge"),"its root way: parent, node, children")
	var branch_line := panel.t(tree.branches[0].imprint.nature)
	check(panel.texts.any(func(text: String) -> bool: return text.length()>3 and branch_line.begins_with(text)) and inside.call(),"its imprint is the strand's; it lies inside")
	lay.call(NODE,true)
	check(panel.pictures.has("frame:lore_wide") and panel.texts.has(panel.s("GROWS_FROM")) and not panel.texts.has(panel.s("IMPRINT_HEAD")) and inside.call(),"its back: the knowledge across both columns and its parent")
	# A sealed node.
	var sealed := ""
	for id: String in tree.nodes:
		if sealed.is_empty() and progress.node_state(id)==RiftweaveProgress.State.SEALED and tree.node(id).kind=="node": sealed = id
	lay.call(sealed,false)
	check(not sealed.is_empty() and panel.texts.has(panel.s("RING_CLOSED")) and panel.texts.has(panel.s("NOT_DONE")) and panel.pictures.has("part:clasp_closed"),
		"a sealed node (%s): the ring closed, its deed still open" % sealed)
	check(not panel.texts.has(panel.s("TAKE")) and inside.call(),"a sealed node has no button to set")
	# A rune node.
	lay.call(RUNE,false)
	var rune_name := panel.t(tree.node(RUNE).name)
	check(panel.texts.has("runes:"+rune_name) and not panel.texts.has(rune_name),"a rune node's name stands in runes")
	check(panel.texts.has(panel.s("WAY_THERE")) and panel.texts.has(RiftweaveSides.QUOTE % panel.t(tree.node(RUNE).hint)) and panel.texts.has(panel.s("TAKE_FIRST")),"its hint and the way there are readable")
	check(panel.one_sided() and not panel.turn() and not panel.texts.has(panel.s("TO_BACK")) and inside.call(),"it has one side and does not turn")
	# A seam.
	lay.call(SEAM,false)
	var both := [panel.t(tree.branches[0].name),panel.t(tree.branches[1].name)]
	var heads := panel.texts.filter(func(text: String) -> bool: return text.begins_with(panel.s("DEED_OF",{"ring":"II"})))
	check(heads.size()==2 and both.all(func(name: String) -> bool: return heads.any(func(text: String) -> bool: return text.ends_with(name))),"a seam's deeds: ring II of both strands")
	check(panel.texts.any(func(text: String) -> bool: return text.contains(both[0]+" / "+both[1])) and inside.call(),"its kind line names both strands; it lies inside")
	var plain := ""
	for id: String in tree.nodes:
		if plain.is_empty() and tree.node(id).kind==RiftweaveTree.SEAM and not tree.node(id).has("spell"): plain = id
	var before := progress.taken.duplicate()
	for parent: Variant in tree.node(plain).from: progress.taken[String(parent)] = maxi(1,progress.rank(String(parent)))   # a root reaches it
	lay.call(plain,false)
	var strands: Array = (tree.node(plain).branches as Array).map(func(index: Variant) -> String: return panel.t(tree.branches[int(index)].name)+": ")
	check(not plain.is_empty() and strands.all(func(lead: String) -> bool: return panel.texts.any(func(text: String) -> bool: return text.begins_with(lead))) \
		and not panel.texts.has(panel.s("IMPRINT_SEALED")) and inside.call(),"a seam without a spell (%s) lists both strands' imprints" % plain)
	progress.taken = before
	# The turn.
	panel.show_state(progress,KEYSTONE)
	panel.front()
	var widths: Array = []
	var backs: Array = []
	check(panel.turn() and panel.turning() and not panel.turn(),"a keystone turns, and a turn is not restarted")
	check(panel.act_at(panel.get_global_transform_with_canvas()*Vector2(RiftweavePanel.MEDAL_X,RiftweavePanel.TURN_Y))==RiftweaveInput.Act.NONE,"a click while it turns does nothing")
	widths.append(panel.scale.x*RiftweavePanel.SIZE.x)
	backs.append(panel.back)
	for beat in range(RiftweavePanel.TURN.size()):
		panel.step()
		widths.append(panel.scale.x*RiftweavePanel.SIZE.x)
		backs.append(panel.back)
	var even := widths.all(func(width: float) -> bool: return is_equal_approx(width,roundf(width)) and int(roundf(width))%int(RiftweaveArt.TEXEL*2.0)==0)
	check(even and widths[0]<RiftweavePanel.SIZE.x and widths.min()>=RiftweavePanel.TURN_MIN,"every step of the turn is an even number of texels wide (%s)" % str(widths))
	check(backs[RiftweavePanel.SWAP-1]==false and backs[RiftweavePanel.SWAP]==true,"the face changes at the edge")
	check(not panel.turning() and panel.back and panel.scale==Vector2.ONE,"after the turn the back rests at full width")
	panel.show_state(progress,NODE)
	check(not panel.back,"another node shows its front")
	panel.free()
	nodes.free()

func _input() -> void:
	var reader := RiftweaveInput.new()
	var space := InputEventKey.new()
	space.physical_keycode = KEY_SPACE
	space.pressed = true
	var y := InputEventJoypadButton.new()
	y.button_index = JOY_BUTTON_Y
	y.pressed = true
	check(reader.read(space)[0]==RiftweaveInput.Act.TURN and reader.read(y)[0]==RiftweaveInput.Act.TURN,"Space and Y turn the panel")
	var q := InputEventKey.new()
	q.physical_keycode = KEY_Q
	q.pressed = true
	var e := InputEventKey.new()
	e.physical_keycode = KEY_E
	e.pressed = true
	check(reader.read(q)==[RiftweaveInput.Act.STRAND,-1] and reader.read(e)==[RiftweaveInput.Act.STRAND,1],"Q and E change the strand")

func _screen(tree: RiftweaveTree) -> void:
	var app := FakeApp.new()
	app.player = FakePlayer.new()
	var body := CharacterBody3D.new()
	app.player.stillness = PlayerStillness.new(body)
	var screen := RiftweaveScreen.new()
	app.add_child(screen)
	root.add_child(app)
	screen.configure(app,tree,21.0)
	screen.open()
	screen.focus_on(NODE)
	for stop in range(RiftweaveScreen.Stop.DETAIL):
		_key(screen,KEY_PAGEDOWN,false)
		for beat in range(RiftweaveScreen.SCROLL_STEPS): screen._process(BEAT)
	var panel := screen.detail.panel
	check(screen.stop==RiftweaveScreen.Stop.DETAIL and panel.focus==NODE and not panel.back,"the detail page shows the focused node's front")
	_key(screen,KEY_SPACE,true)
	for beat in range(RiftweavePanel.TURN.size()): screen._process(BEAT)
	check(panel.back and not panel.turning(),"Space turns the panel at the beat")
	var at_line := panel.get_global_transform_with_canvas()*Vector2(RiftweavePanel.MEDAL_X,RiftweavePanel.TURN_Y)
	_click(screen,MOUSE_BUTTON_LEFT,at_line)
	for beat in range(RiftweavePanel.TURN.size()): screen._process(BEAT)
	check(not panel.back,"a click on the line turns it back")
	var rank := screen.progress.rank(NODE)
	var at_button := panel.get_global_transform_with_canvas()*Vector2(RiftweavePanel.MEDAL_X,RiftweavePanel.BUTTON_Y)
	_click(screen,MOUSE_BUTTON_LEFT,at_button)
	check(screen.progress.rank(NODE)==rank+1,"a click on the button sets a stage")
	_click(screen,MOUSE_BUTTON_RIGHT,at_button)
	check(screen.progress.rank(NODE)==rank,"a right click on it takes one back")
	_key(screen,KEY_SPACE,true)
	for beat in range(RiftweavePanel.TURN.size()): screen._process(BEAT)
	var up := InputEventAction.new()
	up.action = "move_up"
	up.pressed = true
	screen._unhandled_input(up)
	for beat in range(RiftweaveScreen.SCROLL_STEPS): screen._process(BEAT)
	_key(screen,KEY_PAGEDOWN,false)
	check(screen.stop==RiftweaveScreen.Stop.DETAIL and not panel.back,"turned, up and down again: the front")
	var branch := screen.detail.strip.branch
	_key(screen,KEY_E,true)
	check(screen.detail.strip.branch==(branch+1)%tree.branches.size() and panel.focus==screen.focus.current,"E: the next strand, its node on the panel")
	HintLine.device = HintLine.DEVICE_PAD   # a world prompt's _input noted the pad before the screen hears of it
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_Y
	pad.pressed = true
	screen._unhandled_input(pad)
	check(RiftweaveKeys.drawn==HintLine.DEVICE_PAD and panel.turning(),"the pad's Y turns it, and the icons follow the pad another reader noted")
	screen.close()
	app.player.free()
	app.free()
	body.free()

func _key(screen: RiftweaveScreen, key: Key, physical: bool) -> void:
	var event := InputEventKey.new()
	if physical: event.physical_keycode = key
	else: event.keycode = key
	event.pressed = true
	screen._unhandled_input(event)

func _click(screen: RiftweaveScreen, button: MouseButton, at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	event.position = at
	screen._unhandled_input(event)
