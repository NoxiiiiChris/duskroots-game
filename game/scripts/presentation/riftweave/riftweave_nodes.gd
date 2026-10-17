class_name RiftweaveNodes
extends Control
## The Rissgeflecht's sockets (plan progression.md §6.2; the approved mockups
## tools/ui_concepts/riftweave/tree_mockups*.py): the core with its element's
## disc, its ring and the turning ring's lenses; every node as its 48 px disc
## in the bronze socket (taken as it is, open without a stage a little dimmed
## inside an element ring, a closed ring dimmed with the padlock, a node no
## root reaches as the rune disc in a dimmed socket), keystones and seams in
## their own frames, the stages as gems under the socket in the element's
## colour, and the focus as corner brackets. Drawn here in whole pixels at one
## canvas unit per art pixel (AbilityDisc measures the HUD's units); dimming
## darkens, it never makes anything translucent. Every picture is made with
## the app's UI; redrawn only when the state or the focus changes. Local
## origin: the root layer's top left texel.

## Brightness of a disc that cannot be set (AbilityDisc's), of an open one with
## no stage yet, of a frame a root has not reached and of an unset lens (the mockups').
const LOCKED_DIM := AbilityDisc.DIM
const OPEN_DIM := 0.8
const RUNE_DIM := 0.7
const LENS_DIM := 0.35
## The padlock: as large as a disc, off its middle to the lower right (AbilityDisc's, in art pixels).
const LOCK_OFFSET := AbilityDisc.LOCK_OFFSET*2.0
## The stage gems: spacing, drop below the middle, rise per step from it.
const GEM_SPACING := 17.0
const GEM_DROP := 33.0
const GEM_RISE := 3.0
## The core's lenses sit on its ring at this radius, one seat per strand.
const LENS_RADIUS := 30.0
## Focus brackets: distance of their corners from the middle, arm length, width.
const BRACKET := 38.0
const BRACKET_ARM := 10.0
const BRACKET_WIDTH := 2.0
const SIDES := [":west",":east"]
## A medallion's frame: the node kind's own, always the socket, the lit socket.
const FRAME_OWN := "own"
const FRAME_SOCKET := "socket"
const FRAME_CHOSEN := "chosen"

var art: RiftweaveArt
var tree: RiftweaveTree
var progress: RiftweaveProgress
var focus := RiftweaveTree.CORE
var _style: Dictionary = {}
var _accent := RiftweaveArt.PALE
var _discs: Dictionary = {}
## element -> {node id or "core" -> its disc}, made with the app's UI
var _by_element: Dictionary = {}
var _socket: Texture2D
var _chosen: Texture2D
var _lock: Texture2D

func configure(source: RiftweaveArt, nodes: RiftweaveTree) -> void:
	art = source
	tree = nodes
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_socket = WheelChain.part(WheelChain.SOCKET)
	_chosen = WheelChain.part(WheelChain.CHOSEN)
	_lock = AbilityIcons.texture(AbilityDisc.LOCK_ICON)
	art.rune_disc()
	for element: String in RiftFx.STYLES:   # every picture an opening may need, before any opening
		var core: Color = RiftFx.STYLES[element].core
		art.tinted("lens",core)
		art.tinted("gem_full",RiftweaveArt.accent(element))
		art.open_ring(core)
		var discs := {RiftweaveTree.CORE:AbilityIcons.texture("element_"+element,element)}
		for id: String in tree.nodes: discs[id] = AbilityIcons.texture(String(tree.node(id).get("disc","")),element)
		_by_element[element] = discs

func show_state(state: RiftweaveProgress) -> void:
	progress = state
	_style = RiftFx.STYLES.get(state.element,RiftFx.STYLES[""])
	_accent = RiftweaveArt.accent(state.element)
	_discs = _by_element.get(state.element,_by_element.get("",{}))
	queue_redraw()

## Node `id`'s disc (or the core's) in the player's element.
func disc(id: String) -> Texture2D:
	return _discs.get(id)

func set_focus(id: String) -> void:
	if id==focus: return
	focus = id
	queue_redraw()

func _draw() -> void:
	if art==null or progress==null: return
	draw_core(self,art.socket(RiftweaveTree.CORE)*RiftweaveArt.TEXEL,true,focus==RiftweaveTree.CORE)
	for id: String in tree.nodes:
		var at := art.socket(id)
		if at.x>=0.0:
			draw_socket(self,id,at*RiftweaveArt.TEXEL,id==focus)
		else:
			for side: String in SIDES:
				var edge := art.socket(id+side)
				if edge.x>=0.0: draw_socket(self,id,edge*RiftweaveArt.TEXEL,id==focus)

## The core on `canvas` at `at`: its element's disc, its ring, the lenses when `lenses`.
func draw_core(canvas: CanvasItem, at: Vector2, lenses: bool, chosen: bool) -> void:
	_picture(canvas,_discs.get(RiftweaveTree.CORE),at,1.0)
	_part(canvas,"core_ring",at)
	if lenses:
		var active := int(progress.core().lenses)   # the core's rank sets the first seats' lenses
		var seats := tree.branches.size()
		for i in tree.lenses.size():
			var step := (int(tree.lenses[i])+progress.ring_turn)%seats
			var angle := deg_to_rad(-90.0+step*360.0/seats)
			var place := (at+Vector2(cos(angle),sin(angle))*LENS_RADIUS).round()
			if i<active: _picture(canvas,art.tinted("lens",_style.core),place,1.0)
			else: _part(canvas,"lens",place,LENS_DIM)
	if chosen: _brackets(canvas,at)

## Node `id`'s socket on `canvas` at `at`, with its stage gems below.
func draw_socket(canvas: CanvasItem, id: String, at: Vector2, chosen: bool) -> void:
	var kind := String(tree.node(id).get("kind","node"))
	var state := progress.node_state(id)
	var rank := progress.rank(id)
	var dormant := state==RiftweaveProgress.State.DORMANT
	var open_empty := state==RiftweaveProgress.State.OPEN and rank==0
	if open_empty and kind=="node": _picture(canvas,art.open_ring(_style.core),at,1.0)
	if dormant:
		_picture(canvas,art.rune_disc(),at,1.0)
	else:
		var light := LOCKED_DIM if state==RiftweaveProgress.State.SEALED else (OPEN_DIM if open_empty else 1.0)
		_picture(canvas,_discs.get(id),at,light)
	_picture(canvas,_chosen if chosen else _socket,at,1.0 if chosen or not dormant else RUNE_DIM)
	if kind in ["keystone",RiftweaveTree.SEAM] and not chosen: _part(canvas,kind,at,RUNE_DIM if dormant else 1.0)
	if state==RiftweaveProgress.State.SEALED: _picture(canvas,_lock,at+LOCK_OFFSET,1.0)
	if not dormant: _gems(canvas,id,at+Vector2(0,GEM_DROP))
	if chosen: _brackets(canvas,at)

## Node `id`'s medallion on `canvas` at `at`, `zoom` canvas units per art pixel
## (the detail panel's at 2, its rows of linked nodes at 1): the disc in its
## `frame` (FRAME_OWN: a keystone's or a seam's own, a node's socket; or always
## the socket, or the lit one), a node no root reaches as the rune disc in a
## dimmed frame, a sealed one darkened with the padlock. No gems: the panel lays its own.
func draw_medallion(canvas: CanvasItem, id: String, at: Vector2, zoom: int, frame := FRAME_OWN) -> void:
	var kind := String(tree.node(id).get("kind","node"))
	var state := progress.node_state(id)
	var dormant := state==RiftweaveProgress.State.DORMANT
	var sealed := state==RiftweaveProgress.State.SEALED
	_picture(canvas,art.rune_disc() if dormant else _discs.get(id),at,LOCKED_DIM if sealed else 1.0,zoom)
	var light := RUNE_DIM if dormant else 1.0
	if frame==FRAME_OWN and kind!="node": _part(canvas,kind,at,light,zoom)
	else: _picture(canvas,_chosen if frame==FRAME_CHOSEN else _socket,at,light,zoom)
	if sealed: _picture(canvas,_lock,at+LOCK_OFFSET*zoom,1.0,zoom)

## Node `id`'s stage gems on `canvas`, in an arc whose middle lies at `at`.
func _gems(canvas: CanvasItem, id: String, at: Vector2) -> void:
	var total := tree.stages(id)
	var rank := progress.rank(id)
	for i in total:
		var offset := i-(total-1)/2.0
		var place := Vector2(roundf(at.x+offset*GEM_SPACING),at.y-roundf(absf(offset)*GEM_RISE))
		if i<rank: _picture(canvas,art.tinted("gem_full",_accent),place,1.0)
		else: _part(canvas,"gem_empty",place)

## `picture` centred on `at`, `zoom` times its own size, darkened to `light`.
func _picture(canvas: CanvasItem, picture: Texture2D, at: Vector2, light: float, zoom := 1) -> void:
	if picture==null: return
	var extent := picture.get_size()*zoom
	canvas.draw_texture_rect(picture,Rect2((at-(extent/2.0).floor()).round(),extent),false,Color(light,light,light))

## Atlas sprite `id` centred on `at`, `zoom` canvas units per art pixel, darkened to `light`.
func _part(canvas: CanvasItem, id: String, at: Vector2, light := 1.0, zoom := 1) -> void:
	var source := art.region(id)
	if source.size==Vector2.ZERO: return
	var extent := source.size*zoom
	canvas.draw_texture_rect_region(art.textures.parts,Rect2((at-(extent/2.0).floor()).round(),extent),source,Color(light,light,light))

func _brackets(canvas: CanvasItem, at: Vector2) -> void:
	for corner: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
		var tip := at+corner*BRACKET
		canvas.draw_rect(Rect2(Vector2(minf(tip.x,tip.x-corner.x*BRACKET_ARM),tip.y-BRACKET_WIDTH*0.5),Vector2(BRACKET_ARM,BRACKET_WIDTH)),RiftweaveArt.PALE)
		canvas.draw_rect(Rect2(Vector2(tip.x-BRACKET_WIDTH*0.5,minf(tip.y,tip.y-corner.y*BRACKET_ARM)),Vector2(BRACKET_WIDTH,BRACKET_ARM)),RiftweaveArt.PALE)
