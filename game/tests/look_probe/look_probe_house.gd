class_name LookProbeHouse
extends Node3D
## The look probe's house (scene 1): plank walls of build-kit boxes on a
## floor slab, a gable roof, a door in the +Z wall and a window with blinds in
## the +X wall, which faces the lantern (screen down-right). Its node stands
## at the footprint's centre on the ground. At night the window is lit from
## inside: the pane glows behind the blinds' slats, and the light falling out
## through the gaps is the light mask's stripes (LookProbeLightMask).

const SIZE_X := 6.0
const SIZE_Z := 5.0
const WALL := 0.2
const WALL_HEIGHT := 2.75
const FLOOR := 0.15
## The window in the +X wall (metres along z from the wall's middle, heights
## above the ground) and its plank frame.
const WINDOW_Z := Vector2(-0.55,0.55)
const WINDOW_Y := Vector2(1.0,2.0)
const FRAME := 0.06
const SILL := 0.08
## The blinds just inside the pane: slats and the gaps between them.
const SLAT := 0.055
const GAP := 0.065
const SLAT_DEPTH := 0.02
## The door in the +Z wall (metres along x from the wall's middle).
const DOOR_X := Vector2(-1.2,-0.2)
const DOOR_HEIGHT := 2.1
## Gable roof along x: its overhang and the ridge above the eaves.
const EAVES := Vector2(0.25,0.35)
const RIDGE := 1.7
const ROOF_THICK := 0.12
## The lamp inside, behind the window, below the ceiling.
const LAMP_IN := 1.6
const LAMP_HEIGHT := 2.5
const PLANKS := "planks"
const DARK := "dark_planks"
const ROOF_LOOK := "flat:474e62"
const WINDOW_GLOW := Color(1.0,0.78,0.5)

## The window opening's corners in world space (low z/low y first, then
## counter-clockwise seen from outside) and the lamp's place.
var window_corners: PackedVector3Array
var lamp_at := Vector3.ZERO
## The pane (lit or glass) and the slat heights (low, high) inside the opening.
var pane: MeshInstance3D
var body: MeshInstance3D
var slats: Array[Vector2] = []
var lit := false

func build(window_lit: bool = false) -> void:
	lit = window_lit
	var boxes := StructureBoxes.new()
	var hx := SIZE_X*0.5
	var hz := SIZE_Z*0.5
	boxes.box(Vector3(-hx,0.0,-hz),Vector3(hx,FLOOR,hz),"top:"+PLANKS,"side:"+DARK)
	# Solid walls (-X, -Z), the +Z wall round its door, the +X wall round its window.
	_wall(boxes,Vector3(-hx,0.0,-hz),Vector3(-hx+WALL,WALL_HEIGHT,hz))
	_wall(boxes,Vector3(-hx,0.0,-hz),Vector3(hx,WALL_HEIGHT,-hz+WALL))
	_wall(boxes,Vector3(-hx,0.0,hz-WALL),Vector3(DOOR_X.x,WALL_HEIGHT,hz))
	_wall(boxes,Vector3(DOOR_X.y,0.0,hz-WALL),Vector3(hx,WALL_HEIGHT,hz))
	_wall(boxes,Vector3(DOOR_X.x,DOOR_HEIGHT,hz-WALL),Vector3(DOOR_X.y,WALL_HEIGHT,hz))
	boxes.box(Vector3(DOOR_X.x,FLOOR,hz-WALL*0.6),Vector3(DOOR_X.y,DOOR_HEIGHT,hz-WALL*0.3),"top:"+DARK,"side:"+DARK)
	_wall(boxes,Vector3(hx-WALL,0.0,-hz),Vector3(hx,WALL_HEIGHT,WINDOW_Z.x))
	_wall(boxes,Vector3(hx-WALL,0.0,WINDOW_Z.y),Vector3(hx,WALL_HEIGHT,hz))
	_wall(boxes,Vector3(hx-WALL,0.0,WINDOW_Z.x),Vector3(hx,WINDOW_Y.x,WINDOW_Z.y))
	_wall(boxes,Vector3(hx-WALL,WINDOW_Y.y,WINDOW_Z.x),Vector3(hx,WALL_HEIGHT,WINDOW_Z.y))
	_window(boxes,hx)
	_roof(boxes,hx,hz)
	body = MeshInstance3D.new()
	body.name = "Body"
	body.mesh = boxes.commit()
	add_child(body)
	_pane(hx)
	lamp_at = to_global(Vector3(hx-LAMP_IN,LAMP_HEIGHT,0.0))

func _wall(boxes: StructureBoxes, low: Vector3, high: Vector3) -> void:
	boxes.box(low,high,"top:"+PLANKS,"side:"+PLANKS)

## The plank frame and sill round the opening, and the blinds' slats.
func _window(boxes: StructureBoxes, hx: float) -> void:
	var outer := hx+0.03
	var inner := hx-WALL-0.01
	boxes.box(Vector3(inner,WINDOW_Y.x-SILL,WINDOW_Z.x-FRAME),Vector3(outer+0.06,WINDOW_Y.x,WINDOW_Z.y+FRAME),"top:"+DARK,"side:"+DARK)
	boxes.box(Vector3(inner,WINDOW_Y.y,WINDOW_Z.x-FRAME),Vector3(outer,WINDOW_Y.y+FRAME,WINDOW_Z.y+FRAME),"top:"+DARK,"side:"+DARK)
	boxes.box(Vector3(inner,WINDOW_Y.x,WINDOW_Z.x-FRAME),Vector3(outer,WINDOW_Y.y,WINDOW_Z.x),"top:"+DARK,"side:"+DARK)
	boxes.box(Vector3(inner,WINDOW_Y.x,WINDOW_Z.y),Vector3(outer,WINDOW_Y.y,WINDOW_Z.y+FRAME),"top:"+DARK,"side:"+DARK)
	var slat_x := hx-WALL*0.75
	slats.clear()
	var y := WINDOW_Y.y-GAP*0.5
	while y-SLAT>WINDOW_Y.x:
		slats.append(Vector2(y-SLAT,y))
		boxes.box(Vector3(slat_x-SLAT_DEPTH*0.5,y-SLAT,WINDOW_Z.x),Vector3(slat_x+SLAT_DEPTH*0.5,y,WINDOW_Z.y),"top:"+DARK,"side:"+DARK)
		y -= SLAT+GAP
	window_corners = PackedVector3Array([to_global(Vector3(hx,WINDOW_Y.x,WINDOW_Z.x)),to_global(Vector3(hx,WINDOW_Y.x,WINDOW_Z.y)),
		to_global(Vector3(hx,WINDOW_Y.y,WINDOW_Z.y)),to_global(Vector3(hx,WINDOW_Y.y,WINDOW_Z.x))])

## Lights the window from inside (night) or shows its glass (day).
func set_lit(on: bool) -> void:
	if on==lit and pane!=null: return
	lit = on
	if pane!=null: pane.free()
	_pane(SIZE_X*0.5)

## The pane behind the slats: glass by day, warm light at night.
func _pane(hx: float) -> void:
	var boxes := StructureBoxes.new()
	var x := hx-WALL*0.95
	var key := "glow:"+WINDOW_GLOW.to_html(false) if lit else "glass"
	boxes.box(Vector3(x,WINDOW_Y.x,WINDOW_Z.x),Vector3(x+0.02,WINDOW_Y.y,WINDOW_Z.y),key,key)
	pane = MeshInstance3D.new()
	pane.name = "Pane"
	pane.mesh = boxes.commit()
	add_child(pane)

## Gable roof along x: two slopes from the eaves to the ridge, the gable ends
## filled with planks.
func _roof(boxes: StructureBoxes, hx: float, hz: float) -> void:
	var x0 := -hx-EAVES.x
	var x1 := hx+EAVES.x
	var z := hz+EAVES.y
	var low := WALL_HEIGHT
	var top := WALL_HEIGHT+RIDGE
	var tile := 1.0/StructureBoxes.COLUMN
	for side: float in [-1.0,1.0]:
		var normal := Vector3(0.0,z,side*RIDGE).normalized()
		var lift := normal*ROOF_THICK
		var points := [Vector3(x0,low,side*z)+lift,Vector3(x1,low,side*z)+lift,Vector3(x1,top,0.0)+lift,Vector3(x0,top,0.0)+lift]
		var slope := Vector2(z,RIDGE).length()*tile
		boxes._quad(ROOF_LOOK,points,normal,[Vector2(x0*tile,slope),Vector2(x1*tile,slope),Vector2(x1*tile,0.0),Vector2(x0*tile,0.0)])
		var under := [points[0]-lift,points[3]-lift,points[2]-lift,points[1]-lift]
		boxes._quad("side:"+DARK,under,-normal,[Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO])
	for end: float in [-hx,hx]:
		var points := [Vector3(end,low,-hz),Vector3(end,low,hz),Vector3(end,top,0.0),Vector3(end,top,0.0)]
		var uvs := [Vector2(-hz*tile,-low*tile),Vector2(hz*tile,-low*tile),Vector2(0.0,-top*tile),Vector2(0.0,-top*tile)]
		boxes._quad("side:"+PLANKS,points,Vector3(signf(end),0.0,0.0),uvs)
