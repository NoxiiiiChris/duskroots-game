class_name StructurePieces
extends RefCounted
## The pieces of the structure layer as low 3D geometry (split out of
## StructurePresenter in A4.5): doors, windows, stairs, rope ladders,
## fences, chests, rift cores, echoes and furniture with its lights.

const COLUMN := TerrainEdits.COLUMN_METRES
const STEP := TerrainEdits.STEP_METRES

var view: StructurePresenter

func build(root: Node3D, body: StaticBody3D, boxes: StructureBoxes, value: Dictionary, layer: StructureLayer) -> void:
	var column: Vector2i = value.column
	var base := Vector3(column.x*COLUMN,int(value.level)*STEP,column.y*COLUMN)
	# Doors and windows clip themselves and keep their collision.
	match str(value.kind):
		"door":
			_door(root,body,boxes,value,base)
			return
		"window":
			_window(body,boxes,value,base)
			return
	# Every other piece keeps its collision too: a view never changes what
	# bodies meet (Codex 2026-10-23: a chest on the ground cut in front of a
	# cellar). Pieces standing in the cut (above the player's floor) are not
	# drawn.
	_collide(body,value,base)
	if view.cutaway.clip(value,base)<=0.0: return
	match str(value.kind):
		"fence": _fence(boxes,value,base,layer)
		"chest": _chest(root,value,base)
		"core": _core(root,value,base)
		"echo": _echo(root,value,base)
		"stairs": _stairs(boxes,value)
		_ when value.kind in StructureLayer.FURNITURE: _furniture(root,boxes,value)
		"ladder": _ladder(boxes,value,base)

## The collision of a piece but a door or a window, whatever the cut hides
## of it: a fence, a chest and a core as one box, stairs a box per tread
## (_stair_box), solid furniture its footprint up to its height.
func _collide(body: StaticBody3D, value: Dictionary, base: Vector3) -> void:
	match str(value.kind):
		"fence": StructureBoxes.collide(body,base+Vector3(0.1,0,0.1),base+Vector3(COLUMN-0.1,0.8,COLUMN-0.1))
		"chest": StructureBoxes.collide(body,base+Vector3(0.05,0,0.05),base+Vector3(COLUMN-0.05,0.4,COLUMN-0.05))
		"core":
			var centre := base+Vector3(COLUMN*0.5,0,COLUMN*0.5)
			StructureBoxes.collide(body,centre-Vector3(0.55,0,0.55),centre+Vector3(0.55,0.55,0.55))
		"stairs":
			for column: Vector2i in StructureLayer.piece_footprint(value):
				var tread := _stair_box(value,column)
				StructureBoxes.collide(body,tread.position,tread.end)
		_ when value.kind in StructureLayer.FURNITURE:
			var spec: Dictionary = StructureLayer.KINDS[value.kind]
			if not spec.solid: return
			var size: Vector2i = spec.get("size",Vector2i.ONE)
			var at := _frame(value)
			var p: Vector3 = at.call(0.0,0.0,0.0)
			var q: Vector3 = at.call(size.x*COLUMN,size.y*COLUMN,float(spec.height)*STEP)
			StructureBoxes.collide(body,Vector3(minf(p.x,q.x),p.y,minf(p.z,q.z)),Vector3(maxf(p.x,q.x),q.y,maxf(p.z,q.z)))

## Door: slate posts on both wall sides, one plank leaf on a stepped hinge
## across the door's width (two columns).
func _door(root: Node3D, body: StaticBody3D, boxes: StructureBoxes, value: Dictionary, base: Vector3) -> void:
	var along := int(value.rot)%2==0
	var span := COLUMN*float(StructureLayer.KINDS.door.width)
	var height := 2.0
	var post := 0.07
	var thick := 0.1
	var mid := COLUMN*0.5
	var shown := minf(height,view.cutaway.clip(value,base))
	for side: float in [0.0,span-post]:
		if shown<=0.0: break
		var low := base+(Vector3(side,0,mid-thick) if along else Vector3(mid-thick,0,side))
		var high := low+(Vector3(post,shown,thick*2.0) if along else Vector3(thick*2.0,shown,post))
		boxes.box(low,high,"top:cobblestone","side:cobblestone")
	var hinge := Node3D.new()
	hinge.name = "Door"
	hinge.position = base+(Vector3(post,0,mid) if along else Vector3(mid,0,post))
	var leaf := MeshInstance3D.new()
	var leaf_boxes := StructureBoxes.new()
	var width := span-post*2.0
	var leaf_height := minf(height-0.02,shown)
	if leaf_height>0.0:
		if along: leaf_boxes.box(Vector3(0,0,-thick*0.5),Vector3(width,leaf_height,thick*0.5),"top:"+StructureLooks.WOOD,"side:"+StructureLooks.WOOD)
		else: leaf_boxes.box(Vector3(-thick*0.5,0,0),Vector3(thick*0.5,leaf_height,width),"top:"+StructureLooks.WOOD,"side:"+StructureLooks.WOOD)
	if leaf_height>1.06:
		var ring := Vector3(width-0.09,1.0,-thick*0.5-0.02) if along else Vector3(-thick*0.5-0.02,1.0,width-0.09)
		leaf_boxes.box(ring,ring+Vector3(0.04,0.06,0.02) if along else ring+Vector3(0.02,0.06,0.04),"flat:"+StructureLooks.BRONZE.to_html(false),"flat:"+StructureLooks.BRONZE.to_html(false))
	leaf.mesh = leaf_boxes.commit()
	hinge.add_child(leaf)
	var open: bool = value.data.open
	hinge.rotation.y = (-PI*0.5 if along else PI*0.5) if open else 0.0
	hinge.set_meta("door_id",value.id)
	hinge.set_meta("along",along)
	hinge.set_meta("leaf",width)
	root.add_child(hinge)
	if not open:
		var low := base+(Vector3(0,0,mid-thick*0.5) if along else Vector3(mid-thick*0.5,0,0))
		StructureBoxes.collide(body,low,low+(Vector3(span,height,thick) if along else Vector3(thick,height,span)))
	else:
		for side: float in [0.0,span-post]:
			var low := base+(Vector3(side,0,mid-thick) if along else Vector3(mid-thick,0,side))
			StructureBoxes.collide(body,low,low+(Vector3(post,height,thick*2.0) if along else Vector3(thick*2.0,height,post)))

## Window: plank frame and sill around a translucent glass pane.
func _window(body: StaticBody3D, boxes: StructureBoxes, value: Dictionary, base: Vector3) -> void:
	var along := int(value.rot)%2==0
	var height := 3*STEP
	var frame := 0.06
	var depth := 0.16
	var mid := COLUMN*0.5
	var span := func(from: float, to: float, low_y: float, high_y: float, thick: float) -> Array:
		if along: return [base+Vector3(from,low_y,mid-thick*0.5),base+Vector3(to,high_y,mid+thick*0.5)]
		return [base+Vector3(mid-thick*0.5,low_y,from),base+Vector3(mid+thick*0.5,high_y,to)]
	StructureBoxes.collide(body,base,base+Vector3(COLUMN,height,COLUMN))
	# In a cut wall the window goes with the wall.
	if view.cutaway.clip(value,base)<height: return
	for part: Array in [span.call(0,COLUMN,0,frame,depth+0.06),span.call(0,COLUMN,height-frame,height,depth),
			span.call(0,frame,0,height,depth),span.call(COLUMN-frame,COLUMN,0,height,depth)]:
		boxes.box(part[0],part[1],"top:"+StructureLooks.WOOD,"side:"+StructureLooks.WOOD)
	var pane: Array = span.call(frame,COLUMN-frame,frame,height-frame,0.03)
	boxes.box(pane[0],pane[1],"glass","glass")

## Stairs (A4.5, user look B "open wooden stairs"): per 0.5 m column a
## plank tread, a dark riser under its uphill edge and two stepped dark
## stringers along the sides, open underneath.
const TREAD := 0.1
const STRINGER := 0.45
func _stairs(boxes: StructureBoxes, value: Dictionary) -> void:
	var dir: Vector2i = StructureLayer.DIRS[int(value.rot)%4]
	for column: Vector2i in StructureLayer.piece_footprint(value):
		var tread := _stair_box(value,column)
		var top := tread.end.y
		var floor_y := StructureLayer.piece_span(value,column).x*STEP
		var low := Vector3(column.x*COLUMN,0,column.y*COLUMN)
		var high := low+Vector3(COLUMN,0,COLUMN)
		var bottom := tread.position.y
		var cut := func(a: Vector3, b: Vector3, y0: float, y1: float) -> void:
			boxes.box(Vector3(a.x,y0,a.z),Vector3(b.x,y1,b.z),"top:"+StructureLooks.WOOD,"side:"+StructureLooks.WOOD)
		var dark := func(a: Vector3, b: Vector3, y0: float, y1: float) -> void:
			boxes.box(Vector3(a.x,y0,a.z),Vector3(b.x,y1,b.z),"top:dark_planks","side:dark_planks")
		var side := Vector3(absf(dir.y),0,absf(dir.x))*0.1
		cut.call(low+side*0.5,high-side*0.5,top-TREAD,top)
		for edge: Array in [[low,low+Vector3(COLUMN,0,COLUMN)-Vector3(absf(dir.y),0,absf(dir.x))*(COLUMN-0.1)],
				[high-Vector3(COLUMN,0,COLUMN)+Vector3(absf(dir.y),0,absf(dir.x))*(COLUMN-0.1),high]]:
			dark.call(edge[0],edge[1],bottom,top-TREAD)
		# The riser under the uphill edge of the tread.
		var uphill := Vector3(dir.x,0,dir.y)
		var riser_low := low+side if uphill.x+uphill.z<0 else low+side+Vector3(maxf(uphill.x,0.0),0,maxf(uphill.z,0.0))*(COLUMN-0.06)
		var riser_high := riser_low+Vector3(0.06 if dir.x!=0 else COLUMN-0.2,0,0.06 if dir.y!=0 else COLUMN-0.2)
		if top-TREAD-0.25>floor_y: dark.call(riser_low,riser_high,maxf(floor_y,top-0.35),top-TREAD)

## A stair column's tread with its stringers' depth, its collision: the
## player walks up the 0.5 m steps (STEP_UP) and the space under the stairs
## stays free.
static func _stair_box(value: Dictionary, column: Vector2i) -> AABB:
	var span := StructureLayer.piece_span(value,column)
	var top := span.y*STEP
	var bottom := maxf(span.x*STEP,top-STRINGER)
	return AABB(Vector3(column.x*COLUMN,bottom,column.y*COLUMN),Vector3(COLUMN,top-bottom,COLUMN))

## Rope ladder (A4.5, user look L2): two ropes hooked over the edge toward
## DIRS[rot] with plank rungs every 0.32 m; no collision (it is climbed).
func _ladder(boxes: StructureBoxes, value: Dictionary, base: Vector3) -> void:
	var dir: Vector2i = StructureLayer.DIRS[int(value.rot)%4]
	var top := (int(value.level)+int(value.data.rise))*STEP
	var mid := base+Vector3(COLUMN*0.5,0,COLUMN*0.5)+Vector3(dir.x,0,dir.y)*(COLUMN*0.5-0.1)
	var across := Vector3(absf(dir.y),0,absf(dir.x))
	var rope := "flat:9e804f"
	for offset: float in [-0.14,0.14]:
		var at := mid+across*offset
		boxes.box(Vector3(at.x-0.025,base.y+0.05,at.z-0.025),Vector3(at.x+0.025,top+0.08,at.z+0.025),rope,rope)
	var z := 0.3
	while base.y+z<top-0.1:
		var a := mid-across*0.18+Vector3(0,z,0)
		var b := mid+across*0.18+Vector3(0,z+0.07,0)
		boxes.box(Vector3(minf(a.x,b.x)-0.04*absf(dir.x),a.y,minf(a.z,b.z)-0.04*absf(dir.y)),
			Vector3(maxf(a.x,b.x)+0.04*absf(dir.x),b.y,maxf(a.z,b.z)+0.04*absf(dir.y)),"top:"+StructureLooks.WOOD,"side:"+StructureLooks.WOOD)
		z += 0.32
	# The hook over the edge it hangs from.
	var hook := mid+Vector3(dir.x,0,dir.y)*0.1
	boxes.box(Vector3(hook.x-0.2*across.x-0.06*absf(dir.x),top-0.02,hook.z-0.2*across.z-0.06*absf(dir.y)),
		Vector3(hook.x+0.2*across.x+0.06*absf(dir.x),top+0.08,hook.z+0.2*across.z+0.06*absf(dir.y)),"top:dark_planks","side:dark_planks")

# --- Furniture (A4.5) ------------------------------------------------------------
# C+ sprites (FurnitureSprites, user 2026-09-29: batch 1 bed, table, chair,
# lamp); the other pieces keep placeholder blocks until their sprites exist.

const WARM_LIGHT := Color(1.0,0.72,0.42)
## Real lights at once (user 2026-09-28: the 8 nearest the player).
const LIGHT_BUDGET := 8
const LIGHT_RANGE := 5.0
## A light that follows the glow's pulse (add_light).
const PULSE_META := &"pulsing"
var _light_nodes: Array[OmniLight3D] = []
var _light_timer := 0.0

## Maps a furniture piece's own frame (across a, along l from its head edge,
## height y above its level, metres) to world space.
func _frame(value: Dictionary) -> Callable:
	var along: Vector2i = StructureLayer.DIRS[int(value.rot)%4]
	var across := Vector2i(-along.y,along.x)
	var anchor: Vector2i = value.column
	var origin := Vector2(anchor)*COLUMN
	if along.x<0 or across.x<0: origin.x += COLUMN
	if along.y<0 or across.y<0: origin.y += COLUMN
	var level := int(value.level)*STEP
	return func(a: float, l: float, y: float) -> Vector3:
		var p := origin+Vector2(across)*a+Vector2(along)*l
		return Vector3(p.x,level+y,p.y)

## An axis-aligned box between two frame points.
static func _fbox(boxes: StructureBoxes, at: Callable, a0: float, l0: float, y0: float, a1: float, l1: float, y1: float, top: String, side: String = "") -> void:
	var p: Vector3 = at.call(a0,l0,y0)
	var q: Vector3 = at.call(a1,l1,y1)
	boxes.box(Vector3(minf(p.x,q.x),minf(p.y,q.y),minf(p.z,q.z)),Vector3(maxf(p.x,q.x),maxf(p.y,q.y),maxf(p.z,q.z)),top,side if not side.is_empty() else top)

func _furniture(root: Node3D, boxes: StructureBoxes, value: Dictionary) -> void:
	var at := _frame(value)
	var size: Vector2i = StructureLayer.KINDS[value.kind].get("size",Vector2i.ONE)
	var width := size.x*COLUMN
	var length := size.y*COLUMN
	# C+ sprite (FurnitureSprites) on the footprint centre; pieces without
	# one keep the block look until their sprites are built.
	var sprite := FurnitureSprites.prop(str(value.kind),int(value.rot))
	if not sprite.is_empty():
		var centre: Vector3 = at.call(width*0.5,length*0.5,0.0)
		var node := WorldPropScatter.sprite(sprite,false)
		node.position = centre
		root.add_child(node)
		var contact := WorldPropScatter.contact_shadow(sprite,false)
		contact.position += centre
		root.add_child(contact)
	else:
		_furniture_blocks(boxes,value,at,width,length)
	if value.kind in StructureLayer.LIGHTS: _light(root,value,at)

## Block look of a piece without a C+ sprite yet (A4.5 placeholders).
func _furniture_blocks(boxes: StructureBoxes, value: Dictionary, at: Callable, width: float, length: float) -> void:
	var dark := "top:dark_planks"
	var dark_side := "side:dark_planks"
	var wood := "top:"+StructureLooks.WOOD
	match str(value.kind):
		"shelf","rift_shelf":
			var board := wood if value.kind=="shelf" else dark
			_fbox(boxes,at,0,0,0,width,0.08,1.5,dark,dark_side)
			for side: float in [0.0,width-0.08]: _fbox(boxes,at,side,0,0,side+0.08,0.45,1.5,dark,dark_side)
			for z: float in [0.05,0.5,1.0,1.45]: _fbox(boxes,at,0.08,0.08,z,width-0.08,0.45,z+0.05,board)
			var colours := ["8c3a34","34588c","9c8040","3c6c4c"]
			for i in range(4): _fbox(boxes,at,0.14+0.1*i,0.12,0.55,0.22+0.1*i,0.4,0.85+0.04*(i%2),"flat:"+colours[i])
			if value.kind=="rift_shelf":
				_fbox(boxes,at,0.08,0.43,1.02,width-0.08,0.46,1.06,"glow:"+StructureLooks.RIFT.to_html(false))
				_fbox(boxes,at,width*0.5-0.05,0.18,1.05,width*0.5+0.05,0.28,1.3,"glow:"+StructureLooks.RIFT.to_html(false))
		"rug":
			_fbox(boxes,at,0.05,0.05,0.005,width-0.05,length-0.05,0.02,"flat:7a3a3a")
			_fbox(boxes,at,0.15,0.15,0.02,width-0.15,length-0.15,0.025,"flat:b8844c")
		"plant":
			_fbox(boxes,at,0.12,0.12,0,0.38,0.38,0.32,"flat:b0643c")
			for leaf: Vector3 in [Vector3(0.1,0.1,0.55),Vector3(0.25,0.3,0.7),Vector3(0.3,0.12,0.6)]:
				_fbox(boxes,at,leaf.x,leaf.y,0.32,leaf.x+0.16,leaf.y+0.14,leaf.z,"flat:4c8a4a")
		"picture":
			_fbox(boxes,at,0.06,0.44,1.15,0.44,0.5,1.75,dark,dark_side)
			_fbox(boxes,at,0.1,0.43,1.2,0.4,0.49,1.7,"flat:c8b890")
		"lantern":
			_fbox(boxes,at,0.21,0.21,0,0.29,0.29,1.4,dark,dark_side)
			_fbox(boxes,at,0.15,0.15,1.4,0.35,0.35,1.62,"glow:"+Color(1.0,0.74,0.46).to_html(false))
			_fbox(boxes,at,0.13,0.13,1.62,0.37,0.37,1.67,dark,dark_side)
		"crystal_lamp":
			_fbox(boxes,at,0.13,0.13,0,0.37,0.37,0.1,"flat:"+StructureLooks.SLATE.to_html(false))
			_fbox(boxes,at,0.2,0.2,0.2,0.3,0.3,0.45,"glow:"+_element_colour(str(value.data.element)).to_html(false))

static func _element_colour(element: String) -> Color:
	return (RiftFx.STYLES.get(element,RiftFx.STYLES[""]) as Dictionary).mid

## A real light for a lamp, lantern or crystal lamp.
func _light(root: Node3D, value: Dictionary, at: Callable) -> void:
	var height := {"lamp":1.3,"lantern":1.5,"crystal_lamp":0.4}[str(value.kind)] as float
	add_light(root,at.call(0.25,0.25,height),_element_colour(str(value.data.element)) if value.kind=="crystal_lamp" else WARM_LIGHT)

## A real light in a chunk's root at `position`: a lamp's, or a cluster of
## glowing blocks' (A4.8 part 8, the Dämmerstein: `pulsing` follows the glow's
## steps, StructureLooks.pulse). The budget below keeps only the nearest
## LIGHT_BUDGET switched on.
func add_light(root: Node3D, position: Vector3, colour: Color, pulsing: bool = false) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = "Light"
	light.position = position
	light.light_color = colour
	light.omni_range = LIGHT_RANGE
	light.omni_attenuation = 1.6
	light.shadow_enabled = false
	light.visible = false
	if pulsing: light.set_meta(PULSE_META,true)
	root.add_child(light)
	_light_nodes.append(light)
	_light_timer = 0.0
	return light

## Switches on the LIGHT_BUDGET lights nearest the focus; their strength
## follows the night (a faint glow by day), a pulsing one's also the glow's
## step (`share`, StructureLooks.pulse).
func update_lights(delta: float, share: float = 1.0) -> void:
	# Lights of rebuilt or evicted chunks are freed: drop them untyped first.
	# Those of a chunk still being built wait outside the tree (A4.8 part 8).
	var alive: Array[OmniLight3D] = []
	var shown: Array[OmniLight3D] = []
	for node: Variant in _light_nodes:
		if not is_instance_valid(node): continue
		alive.append(node)
		if (node as OmniLight3D).is_inside_tree(): shown.append(node)
	_light_nodes = alive
	_light_timer -= delta
	var strength := lerpf(0.15,1.4,clampf(view.world.night_factor,0.0,1.0))
	for node: OmniLight3D in shown: node.light_energy = strength*(share if node.has_meta(PULSE_META) else 1.0)
	if _light_timer>0.0: return
	_light_timer = 0.5
	var focus: Vector3 = view.world.focus
	shown.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool: return a.global_position.distance_squared_to(focus)<b.global_position.distance_squared_to(focus))
	for index in range(shown.size()): shown[index].visible = index<LIGHT_BUDGET

## A chunk's root swapped in or out: the budget picks its lights again at
## the next update.
func lights_moved() -> void:
	_light_timer = 0.0

## Fence: a post per column and two rails toward fenced neighbours.
func _fence(boxes: StructureBoxes, value: Dictionary, base: Vector3, layer: StructureLayer) -> void:
	var column: Vector2i = value.column
	var centre := base+Vector3(COLUMN*0.5,0,COLUMN*0.5)
	boxes.box(centre-Vector3(0.06,0,0.06),centre+Vector3(0.06,0.8,0.06),"top:"+StructureLooks.WOOD,"side:"+StructureLooks.WOOD)
	for step: Vector2i in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]:
		var joined := false
		for other: Dictionary in layer.pieces_at(column+step):
			if other.kind=="fence": joined = true
		if not joined: continue
		var reach := Vector3(step.x,0,step.y)*COLUMN*0.5
		for y: float in [0.32,0.62]:
			var a := centre+Vector3(0,y,0)
			var b := a+reach
			boxes.box(Vector3(minf(a.x,b.x)-0.03,a.y,minf(a.z,b.z)-0.03),Vector3(maxf(a.x,b.x)+0.03,a.y+0.07,maxf(a.z,b.z)+0.03),"top:"+StructureLooks.WOOD,"side:"+StructureLooks.WOOD)

## Chest: planks with bronze bands, a sapphire lock and a lid on a stepped hinge.
func _chest(root: Node3D, value: Dictionary, base: Vector3) -> void:
	var node := Node3D.new()
	node.name = "Chest"
	node.position = base+Vector3(COLUMN*0.5,0,COLUMN*0.5)
	node.rotation.y = -PI*0.5*int(value.rot)
	var boxes := StructureBoxes.new()
	boxes.box(Vector3(-0.2,0,-0.15),Vector3(0.2,0.28,0.15),"top:"+StructureLooks.WOOD,"side:"+StructureLooks.WOOD)
	for x: float in [-0.2,0.17]:
		boxes.box(Vector3(x,0,-0.155),Vector3(x+0.03,0.28,0.155),"flat:"+StructureLooks.BRONZE.to_html(false),"flat:"+StructureLooks.BRONZE.to_html(false))
	var mesh := MeshInstance3D.new()
	mesh.mesh = boxes.commit()
	node.add_child(mesh)
	var lid := Node3D.new()
	lid.name = "Lid"
	lid.position = Vector3(0,0.28,-0.15)
	var lid_boxes := StructureBoxes.new()
	lid_boxes.box(Vector3(-0.205,0,0),Vector3(0.205,0.1,0.305),"top:dark_planks","side:dark_planks")
	lid_boxes.box(Vector3(-0.03,-0.07,0.3),Vector3(0.03,0.02,0.32),"flat:"+StructureLooks.SAPPHIRE.to_html(false),"flat:"+StructureLooks.BRONZE.to_html(false))
	var lid_mesh := MeshInstance3D.new()
	lid_mesh.mesh = lid_boxes.commit()
	lid.add_child(lid_mesh)
	node.add_child(lid)
	node.set_meta("chest_id",value.id)
	root.add_child(node)

## Rift core: octagonal slate plinth (one teal inlay ring per stage) and the
## tool's crystal floating above it (stepped hover).
func _core(root: Node3D, value: Dictionary, base: Vector3) -> void:
	var centre := base+Vector3(COLUMN*0.5,0,COLUMN*0.5)
	var node := Node3D.new()
	node.name = "Core"
	node.position = centre
	var plinth := MeshInstance3D.new()
	plinth.mesh = StructureLooks.prism_mesh([[0.72,0.0,0.3,StructureLooks.SLATE],[0.5,0.3,0.55,StructureLooks.SLATE_DARK]])
	node.add_child(plinth)
	for stage in range(int(value.data.stage)):
		var ring := MeshInstance3D.new()
		ring.mesh = StructureLooks.ring_mesh(0.62-stage*0.06,0.3+0.004,0.025)
		ring.material_override = StructureLooks.glow(StructureLooks.RIFT)
		node.add_child(ring)
	var crystal := RiftFx.make_focus("")
	crystal.name = "Crystal"
	crystal.scale = Vector3.ONE*1.3
	crystal.position = Vector3(0,1.35,0)
	crystal.set_meta("base_y",1.35)
	node.add_child(crystal)
	view.hovering.append(crystal)
	node.set_meta("core_id",value.id)
	root.add_child(node)
	# Plinth, rings and crystal go with the cuts as one by the core's foot.
	CutawayPieces.follow(node)

## Matter echo: small material cubes circling a spark over a glowing ring.
func _echo(root: Node3D, value: Dictionary, base: Vector3) -> void:
	var node := Node3D.new()
	node.name = "Echo"
	node.position = base+Vector3(COLUMN*0.5,0,COLUMN*0.5)
	var ring := MeshInstance3D.new()
	ring.mesh = StructureLooks.ring_mesh(0.42,0.02,0.04)
	ring.material_override = StructureLooks.glow(StructureLooks.RIFT)
	node.add_child(ring)
	var orbit := Node3D.new()
	orbit.name = "Orbit"
	orbit.set_meta("base_y",0.55)
	orbit.position.y = 0.55
	var ids: Array = (value.data.matter as Dictionary).keys()
	for index in range(mini(ids.size(),6)):
		var cube := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3.ONE*0.11
		cube.mesh = box
		cube.material_override = StructureLooks.flat(MaterialRegistry.COLOURS.get(ids[index],Color.GRAY))
		var angle := TAU*index/maxi(1,mini(ids.size(),6))
		cube.position = Vector3(cos(angle)*0.3,0.05*(index%2),sin(angle)*0.3)
		orbit.add_child(cube)
	var spark := RiftFx.make_focus("")
	spark.scale = Vector3.ONE*0.35
	orbit.add_child(spark)
	node.add_child(orbit)
	view.hovering.append(orbit)
	node.set_meta("echo_id",value.id)
	root.add_child(node)
	# Ring, cubes and spark go with the cuts as one by the echo's foot.
	CutawayPieces.follow(node)
