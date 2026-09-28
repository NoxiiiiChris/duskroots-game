class_name StructurePieces
extends RefCounted
## The pieces of the structure layer as low 3D geometry (split out of
## StructurePresenter): doors, windows, fences, chests, rift cores and
## echoes.

const COLUMN := TerrainEdits.COLUMN_METRES
const STEP := TerrainEdits.STEP_METRES

var view: StructurePresenter

func build(root: Node3D, body: StaticBody3D, boxes: StructureBoxes, value: Dictionary, layer: StructureLayer) -> void:
	var column: Vector2i = value.column
	var base := Vector3(column.x*COLUMN,int(value.level)*STEP,column.y*COLUMN)
	match str(value.kind):
		"door": _door(root,body,boxes,value,base)
		"window": _window(body,boxes,value,base)
		"fence": _fence(body,boxes,value,base,layer)
		"chest": _chest(root,body,value,base)
		"core": _core(root,body,value,base)
		"echo": _echo(root,value,base)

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

## Fence: a post per column and two rails toward fenced neighbours.
func _fence(body: StaticBody3D, boxes: StructureBoxes, value: Dictionary, base: Vector3, layer: StructureLayer) -> void:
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
	StructureBoxes.collide(body,base+Vector3(0.1,0,0.1),base+Vector3(COLUMN-0.1,0.8,COLUMN-0.1))

## Chest: planks with bronze bands, a sapphire lock and a lid on a stepped hinge.
func _chest(root: Node3D, body: StaticBody3D, value: Dictionary, base: Vector3) -> void:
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
	StructureBoxes.collide(body,base+Vector3(0.05,0,0.05),base+Vector3(COLUMN-0.05,0.4,COLUMN-0.05))

## Rift core: octagonal slate plinth (one teal inlay ring per stage) and the
## tool's crystal floating above it (stepped hover).
func _core(root: Node3D, body: StaticBody3D, value: Dictionary, base: Vector3) -> void:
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
	StructureBoxes.collide(body,centre-Vector3(0.55,0,0.55),centre+Vector3(0.55,0.55,0.55))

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
