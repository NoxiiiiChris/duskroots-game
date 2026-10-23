class_name CutawayPieces
extends RefCounted
## A4.8 (user 2026-10-16: everything drawn in the world goes with the cave
## view and the Riss-Sog): what goes with the views as a whole, by the ground
## under it, where a shader cannot know that ground (cutaway.gdshaderinc).
##
## Creatures (every body of ActorContact.GROUP but the player): the ground
## under a creature is its node's place; its sprite stands lifted off it
## (flight, a hop, a thread). It is hidden whole while that ground is cut
## away (the cave's cut over the player's floor, a home's cut) or lies in the
## tunnel view's window. Its own shaders thin it on the Riss-Sog's raster
## (sog_discards); its sun shadow (SpriteSunShadow, an engine material) goes
## at the raster's middle.
## Followed pieces (`follow`: damage numbers, a find's sign, projectiles,
## slag, particle emitters) have no shader of their own that could cut them:
## hidden whole by the same cut and also beyond the Riss-Sog's middle (user
## 2026-10-16: no raster pattern on them). A followed piece whose own shaders
## thin it on the Riss-Sog (an Elemental's ground effects, user 2026-10-23)
## goes whole by the cut only, like a creature.
##
## A hidden node draws on no render layer (VisualInstance3D.layers 0: no
## camera, light or shadow pass takes it, Codex 2026-10-16), so its owner
## keeps `visible` for itself; what enters the tree below a hidden node is
## hidden as it comes, and a hidden node moved out from under it shows again.
## Runs before each frame is drawn, after the globals settled; this device's
## picture only, main thread only.

## A hidden node's own layers, given back when it shows again.
const LAYERS_META := &"cutaway_layers"
## A followed piece's ground: a fixed point (`place`), or the last place of
## its ground node.
const FOOT_META := &"cutaway_foot"
const GROUND_META := &"cutaway_ground"
## A followed node (a pooled projectile is followed again at each launch).
const FOLLOWED_META := &"cutaway_followed"
## A followed node whose own shaders thin it on the Riss-Sog.
const OWN_SOG_META := &"cutaway_own_sog"
## A piece goes at the middle of a raster's band.
const HALF := 0.5
## Freed pieces leave the list once it has grown to twice its size since
## the last sweep (at least this many).
const SWEEP_AT := 64
const PlayerScript := preload("res://scripts/gameplay/player.gd")

## Followed pieces: weak references to their nodes; those whose ground is a
## node (a projectile's thrower), kept apart so that its last place is known
## after it is gone.
static var _followed: Array[WeakRef] = []
static var _grounded: Array[WeakRef] = []
## Every creature seen in ActorContact.GROUP, followed for the rest of its
## life (a dying one leaves the group): instance id -> WeakRef.
static var _creatures := {}
## Roots hidden now: instance id -> WeakRef.
static var _hidden := {}
## Creatures whose sun shadows are held back: instance id -> WeakRef.
static var _shadows := {}
static var _watching := false
static var _sweep_at := SWEEP_AT

## Hides `node` as a whole while the ground under it is cut away or beyond
## the Riss-Sog's middle (`own_sog`: its own shaders thin it on the Riss-Sog,
## so only the cut hides it). The ground is `ground`'s place while it stands
## (a projectile's thrower, a number's target), else the point `place` gave,
## else the node's own. Following a node again only sets its ground and
## whether the Riss-Sog is its own.
static func follow(node: Node3D, ground: Node3D = null, own_sog: bool = false) -> void:
	if node==null: return
	if own_sog: node.set_meta(OWN_SOG_META,true)
	elif node.has_meta(OWN_SOG_META): node.remove_meta(OWN_SOG_META)
	if ground!=null:
		node.set_meta(GROUND_META,weakref(ground))
		if ground.is_inside_tree(): node.set_meta(FOOT_META,ground.global_position)
		_grounded.append(weakref(node))
	if node.has_meta(FOLLOWED_META):
		watch()
		return
	node.set_meta(FOLLOWED_META,true)
	_followed.append(weakref(node))
	if _followed.size()>=_sweep_at:
		_followed = _followed.filter(func(held: WeakRef) -> bool: return held.get_ref()!=null)
		_sweep_at = maxi(SWEEP_AT,_followed.size()*2)
	watch()

## Fixes a followed piece's ground at `foot` (a number shown again elsewhere;
## it leaves the grounded list at the next tick).
static func place(node: Node3D, foot: Vector3) -> void:
	node.set_meta(FOOT_META,foot)
	if node.has_meta(GROUND_META): node.remove_meta(GROUND_META)

## Runs `tick` before every frame from now on (CutawayGlobals.put asks too).
static func watch() -> void:
	if _watching: return
	var tree := Engine.get_main_loop() as SceneTree
	if tree==null: return
	_watching = true
	RenderingServer.frame_pre_draw.connect(tick)
	tree.node_added.connect(_on_added)

## Brings every piece in step with the views as they stand. A run that draws
## nothing (a test) calls it itself.
static func tick() -> void:
	CutawayGlobals.settle()
	var tree := Engine.get_main_loop() as SceneTree
	if tree==null: return
	# Whatever the views do: every creature is known for the rest of its life
	# (it leaves the group dying) and a thrower's last place is kept.
	for node: Node in tree.get_nodes_in_group(ActorContact.GROUP):
		if node is Node3D and not node is PlayerScript: _creatures[node.get_instance_id()] = weakref(node)
	_keep_grounds()
	var on := CutawayGlobals.active
	if not on and _hidden.is_empty() and _shadows.is_empty():
		for id: int in _creatures.keys():
			if (_creatures[id] as WeakRef).get_ref()==null: _creatures.erase(id)
		return
	var sog := _sog_on()
	for id: int in _creatures.keys():
		var body := (_creatures[id] as WeakRef).get_ref() as Node3D
		if body==null:
			_creatures.erase(id)
			continue
		if not body.is_inside_tree(): continue
		var foot := body.global_position
		_show(body,not (on and cut(foot)))
		_cast(body,not (sog and sog_beyond(foot)>=HALF))
	var kept: Array[WeakRef] = []
	for held: WeakRef in _followed:
		var piece := held.get_ref() as Node3D
		if piece==null: continue
		kept.append(held)
		if not piece.is_inside_tree(): continue
		var foot := _foot(piece)
		var beyond_sog := sog and not piece.has_meta(OWN_SOG_META) and sog_beyond(foot)>=HALF
		_show(piece,not (on and (cut(foot) or beyond_sog)))
	_followed = kept
	# What left the tree hidden comes back whole when its views are off.
	for id: int in _hidden.keys():
		var root := (_hidden[id] as WeakRef).get_ref() as Node3D
		if root==null: _hidden.erase(id)
		elif not on: _show(root,true)
	for id: int in _shadows.keys():
		var creature := (_shadows[id] as WeakRef).get_ref() as Node3D
		if creature==null: _shadows.erase(id)
		elif not sog: _cast(creature,true)

## Whether the ground at `foot` is cut away: above the cave's cut, in a
## home's cut, or in the tunnel view's window (cutaway_hides and the
## window's middle, as the shaders decide).
static func cut(foot: Vector3) -> bool:
	if foot.y>float(CutawayGlobals.value(CutawayGlobals.CAVE_CUT,DepthCutaway.CAVE_OFF)): return true
	var floor := float(CutawayGlobals.value(&"cutaway_floor",0.0))
	if foot.y>floor+StructureCutaway.CUT_STEPS*StructureCutaway.STEP:
		for rect: StringName in [&"cutaway_rect",&"cutaway_near_row",&"cutaway_near_col"]:
			if _in(CutawayGlobals.value(rect,Vector4.ZERO),foot): return true
	if foot.y>float(CutawayGlobals.value(&"cutaway_ceiling",0.0)) and _in(CutawayGlobals.value(&"cutaway_outer",Vector4.ZERO),foot): return true
	return tunnel_beyond(foot)<=HALF

## How far `foot` lies beyond the Riss-Sog's reach in widths of its band
## (sog_beyond): below 0 inside it, and while it is off.
static func sog_beyond(foot: Vector3) -> float:
	var sog: Vector4 = CutawayGlobals.value(CutawayGlobals.RIFT_SOG,Vector4.ZERO)
	if sog.w<=0.0: return -1.0
	return (Vector2(foot.x,foot.z).distance_to(Vector2(sog.x,sog.y))-sog.z)/sog.w

## How far `foot` lies inside the tunnel view's window (tunnel_view_beyond):
## below 0 hidden, 0 .. 1 over its rim, 1 outside it and while it is off.
static func tunnel_beyond(foot: Vector3) -> float:
	var band: Vector4 = CutawayGlobals.value(CutawayGlobals.VIEW_BAND,Vector4.ZERO)
	if band.w>=0.0: return 1.0
	var height := float(CutawayGlobals.value(&"cutaway_view_floor",0.0))+DepthCutaway.CAVE_CUT_METRES
	if foot.y<=height: return 1.0
	var at_cut := Vector2(foot.x,foot.z)-Vector2(DepthCutaway.TOWARD).normalized()*(foot.y-height)/DepthCutaway.VIEW_RISE
	var rim := -band.w-1.0
	var beyond := at_cut.distance_to(Vector2(band.x,band.y))-band.z
	if rim>0.0: return beyond/rim+1.0
	return -1.0 if beyond<0.0 else 1.0

static func _sog_on() -> bool:
	return (CutawayGlobals.value(CutawayGlobals.RIFT_SOG,Vector4.ZERO) as Vector4).w>0.0

static func _in(rect: Vector4, at: Vector3) -> bool:
	return rect.z>rect.x and at.x>=rect.x and at.x<rect.z and at.z>=rect.y and at.z<rect.w

static func _foot(piece: Node3D) -> Vector3:
	var standing := _ground_of(piece)
	if standing!=null: return standing.global_position
	return piece.get_meta(FOOT_META,piece.global_position)

## A piece's ground node while it stands in the tree, else null.
static func _ground_of(piece: Node3D) -> Node3D:
	if not piece.has_meta(GROUND_META): return null
	var standing := (piece.get_meta(GROUND_META) as WeakRef).get_ref() as Node3D
	return standing if standing!=null and standing.is_inside_tree() else null

## Notes where each grounded piece's ground stands, so a thrower freed in
## flight leaves its place behind; freed pieces leave the list.
static func _keep_grounds() -> void:
	var kept: Array[WeakRef] = []
	for held: WeakRef in _grounded:
		var piece := held.get_ref() as Node3D
		if piece==null or not piece.has_meta(GROUND_META): continue
		kept.append(held)
		var standing := _ground_of(piece)
		if standing!=null: piece.set_meta(FOOT_META,standing.global_position)
	_grounded = kept

## Shows or hides `root` with everything drawn below it.
static func _show(root: Node3D, shown: bool) -> void:
	var id := root.get_instance_id()
	if shown==not _hidden.has(id): return
	if shown: _hidden.erase(id)
	else: _hidden[id] = weakref(root)
	_layers(root,shown)

## Gives back or takes the render layers of `node` and every node below it.
static func _layers(node: Node, shown: bool) -> void:
	if node is VisualInstance3D: _layers_of(node as VisualInstance3D,shown)
	for child: Node in node.get_children(): _layers(child,shown)

## Lets a creature's sun shadow cast, or holds it back (again each frame:
## a hidden creature shown meanwhile gave its shadow back with it).
static func _cast(creature: Node3D, casting: bool) -> void:
	var id := creature.get_instance_id()
	if casting:
		if not _shadows.has(id): return
		_shadows.erase(id)
		# A hidden creature's shadow comes back with it.
		if _hidden.has(id): return
	else: _shadows[id] = weakref(creature)
	_twins(creature,casting)

## The sun shadows anywhere below `node` (an Ancient's lie under its look).
static func _twins(node: Node, casting: bool) -> void:
	for child: Node in node.get_children():
		if child is SpriteSunShadow: _layers(child,casting)
		else: _twins(child,casting)

## A node entering the tree below a hidden one is hidden as it comes (an
## effect, a stun star); a hidden one that was moved out shows again.
static func _on_added(node: Node) -> void:
	var drawn := node as VisualInstance3D
	if drawn==null: return
	var zeroed := drawn.has_meta(LAYERS_META)
	if not zeroed and _hidden.is_empty() and _shadows.is_empty(): return
	var held := _held(drawn)
	if held!=zeroed: _layers_of(drawn,not held)

## Whether `drawn` lies below a hidden root (itself one included), or is a
## held creature's sun shadow.
static func _held(drawn: VisualInstance3D) -> bool:
	var twin := drawn is SpriteSunShadow
	var at: Node = drawn
	while at!=null:
		var id := at.get_instance_id()
		if _hidden.has(id) or (twin and _shadows.has(id)): return true
		at = at.get_parent()
	return false

## Gives back or takes the render layers of `drawn` alone.
static func _layers_of(drawn: VisualInstance3D, shown: bool) -> void:
	if shown and drawn.has_meta(LAYERS_META):
		drawn.layers = int(drawn.get_meta(LAYERS_META))
		drawn.remove_meta(LAYERS_META)
	elif not shown and not drawn.has_meta(LAYERS_META):
		drawn.set_meta(LAYERS_META,drawn.layers)
		drawn.layers = 0
