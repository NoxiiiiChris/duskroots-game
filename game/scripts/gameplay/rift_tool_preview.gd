class_name RiftToolPreview
extends Node3D
## World-space feedback of the rift tool (split out of RiftTool in A4.5): the
## ghost of what the band's entry places on the aimed face (a block, the row
## of a drag, a piece; A4.8 part 8), the band a held right click breaks,
## Graben's track, and the A4.5 QOL guides (alpha-plan §15, user 2026-09-28):
## fine 0.5 m grid lines in a 7 x 7 square around the cursor (N / pad Back
## held) and a thin stepped ring around the player at the tool's reach while
## the cursor is out of it. Reads the tool's state; keeps only its meshes
## (rebuilt when what they show changes). Everything it draws goes with the
## cave view, a home's cut, the depth and tunnel views and the Riss-Sog (A4.8
## part 8 package 6d, build-rework.md §2.11): the ghost shaders cut it per
## fragment as the structures are cut. A stair step's or a slope's ghost
## shows its shape, rising away from the figure.

## Grid: cells around the cursor column (7 x 7), line colour, lift and inset.
const GRID_RADIUS := 3
const GRID_COLOUR := Color(0.93,0.95,1.0,0.55)
const GRID_LIFT := 0.03
const GRID_INSET := 0.012
## Reach ring colour and lift.
const RING_COLOUR := Color(0.82,0.86,0.92,0.7)
const RING_LIFT := 0.04
## Graben's track colour, its lift over the floor (m), the frames' alpha and
## their bars' thickness (m).
const DIG_TINT := Color(0.55,0.85,0.95)
const DIG_LIFT := 0.03
const DIG_FRAME_ALPHA := 0.7
const DIG_BAR := 0.05
const GOLD := Color(0.88,0.78,0.51,0.95)
## A refusal's red, the only red (user 2026-10-27); placing and breaking take
## the rift's teal and the sun's amber (BuildProjection.looks).
const SHORT_TINT := Color(0.94,0.42,0.36)

var tool: RiftTool
## The block / row / piece / break ghost, the grid and the reach ring.
var body: MeshInstance3D
var grid: MeshInstance3D
var ring: MeshInstance3D
## The ghost shaders (art/shaders/world): depth-tested (terrain in front
## hides it) and drawn through the ground (Graben's track, the grid and the
## ring).
const GHOST_SHADER := preload("res://art/shaders/world/dr_world_ghost.gdshader")
const GHOST_THROUGH_SHADER := preload("res://art/shaders/world/dr_world_ghost_through.gdshader")
var ghost: ShaderMaterial
var ghost_through: ShaderMaterial
## The aimed face's cell, projected on what is drawn there (Bauen).
var projection := BuildProjection.new()
## The tool's verdict on what the aimed face would take: "" when it goes,
## else the refusal (RiftTool.reason_text); asked again at once when what it
## reads changes (`_verdict_seen`), and every VERDICT_REFRESH_MSEC for what
## moves on its own (the figure within a column against the reach, a body
## stepping into the cell; Codex 2026-10-27).
const VERDICT_REFRESH_MSEC := 100
var verdict := ""
var _verdict_at := -VERDICT_REFRESH_MSEC
## What the ghost and the verdict last read of the tool (package 8 H6:
## compared field by field each frame, nothing is built to find nothing
## changed), and the stock and energy the verdict read.
var _body_seen := Seen.new()
var _verdict_seen := Seen.new()
var _judged_stock := 0
var _judged_energy := 0.0
## The ghost's boxes for what was last seen, and the state they were drawn
## in (-1: not drawn).
var _boxes: Array = []
var _shown_state := -1
## Graben's track as drawn: its targets' hash and the terrain's revision.
var _dig_hash := 0
var _dig_revision := -1
## The grid's and the ring's centre column, level and structures' revision
## as drawn (UNSEEN: not drawn).
const UNSEEN := Vector4i(0,0,0,-1)
var _grid_key := UNSEEN
var _ring_key := UNSEEN

func configure(owner_tool: RiftTool) -> void:
	tool = owner_tool
	ghost = ShaderMaterial.new()
	ghost.shader = GHOST_SHADER
	ghost_through = ShaderMaterial.new()
	ghost_through.shader = GHOST_THROUGH_SHADER
	body = _layer("StrokePreview",ghost)
	grid = _layer("Grid",ghost_through)
	ring = _layer("ReachRing",ghost_through)

func _layer(title: String, look: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = title
	node.top_level = true
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.hide()
	add_child(node)
	return node

## Called every frame while the tool is active.
func update() -> void:
	_update_body()
	_update_grid()
	_update_ring()

## Everything hidden (tool put away).
func clear() -> void:
	for node: MeshInstance3D in [body,grid,ring]: node.hide()
	projection.clear()
	_forget()
	_grid_key = UNSEEN
	_ring_key = UNSEEN

## The ghost is drawn anew from the next frame on.
func _forget() -> void:
	_body_seen.forget()
	_shown_state = -1
	_dig_revision = -1

## The ghost of the band's entry on the aimed face (one box per cell, the
## row while a drag is drawn, a piece's footprint) in the rift's teal, red
## when the tool refuses (`verdict`); while right click is held the band it
## breaks in amber, its cell projected. Graben draws its own. The boxes, the
## cost and the plot are read anew only when what they read changed (`Seen`),
## the ImmediateMesh and the projection only when that or the state changed.
func _update_body() -> void:
	var view: StructurePresenter = tool.world.structure_view
	if view!=null: view.show_lines = tool.terrain_mode()
	if tool.digging():
		if _shown_state!=-1 or not tool.cost_preview.is_empty():
			tool.cost_preview = {}
			if view!=null: view.preview_plot = {}
		_body_seen.forget()
		_shown_state = -1
		projection.hide()
		_dig_body()
		return
	_dig_revision = -1
	var fresh := _body_seen.changed(tool)
	if fresh:
		tool.cost_preview = {}
		if view!=null: view.preview_plot = {}
		_boxes = _break_boxes() if tool.breaking!=null else _place_boxes(view)
	_judge()
	var state := _state()
	if not fresh and state==_shown_state: return
	_shown_state = state
	var boxes := _boxes
	# A cell a held right click breaks is marked by its projection alone (a
	# box inside the rock hid it, 2026-10-27); a piece keeps its box.
	if _project(state) and tool.breaking!=null and tool.breaking.owner!=FaceAnchor.PIECE: boxes = []
	if boxes.is_empty():
		body.hide()
		return
	_draw_boxes(boxes,BuildProjection.looks(state)[0],tool.breaking==null and tool.build in ["door","window"])

## The aimed face's cell projected on what is drawn there (BuildProjection,
## user 2026-10-27): the cell a held right click breaks, else the face a
## block is placed on, in `state`. True while it shows.
func _project(state: int) -> bool:
	var face := tool.breaking if tool.breaking!=null else tool.anchor
	if not tool.building() or face==null or face.owner==FaceAnchor.PIECE:
		projection.hide()
		return false
	projection.show_anchor(self,face,state)
	return true

## Placing, breaking or refused (BuildProjection.State).
func _state() -> int:
	if not verdict.is_empty(): return BuildProjection.State.REFUSED
	return BuildProjection.State.BREAK if tool.breaking!=null else BuildProjection.State.PLACE

## Asks the verdict again when what it reads has changed (`Seen`: the aimed
## face, the entry, its material and the row, the worlds' revisions: a
## chest's stock moves with the structures'; the material held, the rift
## energy) or when VERDICT_REFRESH_MSEC passed (`now`, ms). Nothing here
## searches the chests each frame.
func _judge(now: int = Time.get_ticks_msec()) -> void:
	var energy := 0.0
	var stock := 0
	var vitals := _vitals()
	if vitals!=null: energy = vitals.rift_energy
	if tool.world!=null and tool.world.builds!=null: stock = int(tool.world.builds.amount_of.call(tool.actor(),tool.material))
	var fresh := _verdict_seen.changed(tool)
	if not fresh and stock==_judged_stock and energy==_judged_energy and now-_verdict_at<VERDICT_REFRESH_MSEC: return
	_judged_stock = stock
	_judged_energy = energy
	_verdict_at = now
	verdict = _verdict()

## What the authorities' own checks say of the aimed face (StructureAuthority.
## check, TerrainEditAuthority.check: never their submission, cost hook or
## intent gate): a block or shape placed (the row while drawn), a piece's or
## furniture's stock, the cell a held right click breaks with the rift energy
## it costs.
func _verdict() -> String:
	if not tool.building() or tool.world==null: return ""
	if tool.breaking!=null: return _break_verdict()
	if tool.anchor==null and not tool.using: return ""
	if BuildCatalogue.is_cell(tool.entry):
		var cells := tool.strokes.row_cells() if tool.using else _cell_here()
		if cells.is_empty(): return ""
		return str(tool.world.builds.check(tool.strokes.structure_intent("plates",{"cells":cells,"material":tool.material})).reason)
	# A piece or furniture: its stock and, for stairs and a ladder, something
	# to reach (the authority's place checks the rest on the click).
	for id: String in tool.cost_preview:
		if tool.world.builds.supply.available(tool.actor(),id)<int(tool.cost_preview[id]): return "material"
	if tool.build in RiftTool.RISING and tool.cost_preview.is_empty(): return "no_landing"
	return ""

## The cell a block or shape would take on the aimed face, rising away from
## the figure.
func _cell_here() -> Array:
	if tool.target_column==null: return []
	var form := BuildCatalogue.form(tool.entry)
	var dir := FaceAnchor.away(tool.app.player.global_position,tool.target_column) if form.y!=StructureLayer.SHAPE_NONE and tool.app!=null and tool.app.player!=null else 0
	return [[(tool.target_column as Vector2i).x,(tool.target_column as Vector2i).y,tool.target_level,form.x,form.y,dir]]

## The verdict on the cell a held right click breaks: the authority's check
## of what it sends, then the rift energy that costs (RiftToolMatter, the
## cost hook's own count).
func _break_verdict() -> String:
	var face := tool.breaking
	var parts := RiftToolBreak.plan(face,tool.breaker.echo_near(face))
	var steps := 0
	if parts.has(RiftToolBreak.TERRAIN):
		var found := tool.world.authority.check(tool.breaker.terrain_intent(parts[RiftToolBreak.TERRAIN],[face.column]))
		if not str(found.reason).is_empty(): return str(found.reason)
		steps = RiftToolMatter.steps_of(found.matter)
	elif str((parts[RiftToolBreak.STRUCTURE] as Dictionary).op)=="cut":
		var found := tool.world.builds.check(tool.strokes.structure_intent("cut",parts[RiftToolBreak.STRUCTURE]))
		if not str(found.reason).is_empty(): return str(found.reason)
		steps = int(found.steps)
	var vitals := _vitals()
	if vitals!=null and RiftToolMatter.energy_for(steps,vitals.rift_energy_max)>vitals.rift_energy: return "energy"
	return ""

func _vitals() -> PlayerVitalsState:
	if tool.app==null or tool.app.session==null: return null
	return tool.app.session.world.player_vitals(tool.actor())

## The boxes [column, bottom, height] the band's entry would place: the
## aimed face's cell, or the row while it is drawn (a stair step or slope
## with its shape and direction: [column, bottom, height, shape, dir]); a
## piece or furniture its footprint on the floor under the air cell.
func _place_boxes(view: StructurePresenter) -> Array:
	var boxes: Array = []
	if not tool.building() or tool.target_column==null or (tool.anchor==null and not tool.using): return boxes
	tool.cost_preview = tool.strokes.build_cost()
	if BuildCatalogue.is_cell(tool.entry):
		var form := BuildCatalogue.form(tool.entry)
		if tool.using:
			for entry: Array in tool.strokes.row_cells(): boxes.append([Vector2i(entry[0],entry[1]),int(entry[2]),form.x,form.y,int(entry[5])])
		else:
			var dir := FaceAnchor.away(tool.app.player.global_position,tool.target_column) if tool.app!=null and tool.app.player!=null else 0
			boxes.append([tool.target_column,tool.target_level,form.x,form.y,dir])
		return boxes
	var layer := tool.world.structures
	if tool.build in RiftTool.RISING:
		var at: Vector2i = tool.target_column
		var level := int(tool.world.builds.surface(at,tool.target_level).top)
		var rise := tool.strokes.rise_at(at)
		if rise>0:
			var ghost_piece := {"kind":tool.build,"column":at,"level":level,"rot":tool.build_rot,"data":{"rise":rise}}
			for column: Vector2i in StructureLayer.piece_footprint(ghost_piece):
				var span := StructureLayer.piece_span(ghost_piece,column)
				boxes.append([column,span.x,span.y-span.x])
		else:
			# Nothing within reach to climb to: refused (user 2026-10-25).
			tool.cost_preview = {}
			boxes.append([at,level,1])
	elif tool.build in RiftTool.PIECES or tool.build in RiftTool.FURNISH:
		var at: Vector2i = tool.start.air_column if tool.using and tool.start!=null else tool.target_column
		var level := -2147483648
		for column: Vector2i in StructureLayer.footprint(tool.build,at,tool.build_rot): level = maxi(level,int(tool.world.builds.surface(column,tool.target_level).top))
		var height := maxi(int(StructureLayer.KINDS[tool.build].height),1)
		for column: Vector2i in StructureLayer.footprint(tool.build,at,tool.build_rot): boxes.append([column,level,height])
		if view!=null and tool.build=="core":
			var free := tool.world.builds.plot_free(at,StructureAuthority.STAGE_HALF[0]) and layer.core_of(tool.actor()).is_empty()
			view.preview_plot = {"column":at,"half":StructureAuthority.STAGE_HALF[0],"ok":free}
	elif tool.build=="fence":
		for cell: Vector2i in _fence_cells(): boxes.append([cell,int(tool.world.builds.surface(cell,tool.target_level).top),3])
	return boxes

## A fence's cells: the drawn row, or the aimed column alone. The literal is
## typed on its own line: an untyped one in a ternary failed the typed
## assignment every frame the tool was not in use (found in play 2026-10-26).
func _fence_cells() -> Array[Vector2i]:
	if tool.using: return tool.strokes.row()
	var cells: Array[Vector2i] = [tool.target_column]
	return cells

## The band a held right click breaks: a piece's footprint and span, else the
## aimed face's band in its column.
func _break_boxes() -> Array:
	var boxes: Array = []
	var face := tool.breaking
	if face.owner==FaceAnchor.PIECE:
		var value := tool.world.structures.piece(face.piece)
		if value.is_empty(): return boxes
		for column: Vector2i in StructureLayer.piece_footprint(value):
			var span := StructureLayer.piece_span(value,column)
			boxes.append([column,span.x,maxi(span.y-span.x,2)])
		return boxes
	boxes.append([face.column,face.band.x,maxi(face.band.y-face.band.x,1)])
	return boxes

## Draws `boxes` [column, bottom, height]: a translucent top and walls with a
## gold rim, walls only where no neighbouring box covers them; a door's or
## window's leaf orientation on top.
func _draw_boxes(boxes: Array, tint: Color, leaf: bool) -> void:
	var cells := {}
	for entry: Array in boxes:
		if not _shaped(entry): cells[entry[0]] = entry
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var size := TerrainEdits.COLUMN_METRES
	var step := TerrainEdits.STEP_METRES
	for entry: Array in boxes:
		if _shaped(entry):
			_shape(mesh,entry,tint)
			continue
		var column: Vector2i = entry[0]
		var low := Vector2(column)*size
		var bottom := float(entry[1])*step
		var top := float(int(entry[1])+int(entry[2]))*step+0.02
		quad(mesh,low,low+Vector2(size,size),top,Color(tint,0.4))
		for side: Array in SIDES:
			var other: Variant = cells.get(column+(side[0] as Vector2i))
			var other_top := float(int(other[1])+int(other[2]))*step+0.02 if other!=null else -1000.0
			if other_top<top-0.01:
				edge(mesh,low,side,size,0.04,top+0.005,GOLD)
				wall(mesh,low,side,size,maxf(bottom,other_top),top,Color(tint.darkened(0.25),0.3))
	if leaf and tool.target_column!=null:
		# The leaf/pane orientation (R turns it).
		var at: Vector2i = tool.target_column
		var low := Vector2(at)*size
		var y := float(boxes[0][1])*step+0.05
		var along := tool.build_rot%2==0
		var span := size*float(StructureLayer.KINDS[tool.build].get("width",1))
		var a := low+(Vector2(0,size*0.45) if along else Vector2(size*0.45,0))
		var b := low+(Vector2(span,size*0.55) if along else Vector2(size*0.55,span))
		quad(mesh,a,b,y,GOLD)
	mesh.surface_end()
	body.mesh = mesh
	body.material_override = ghost
	body.show()

## True for a box that is a stair step or a slope.
static func _shaped(entry: Array) -> bool:
	return entry.size()>3 and int(entry[3])!=StructureLayer.SHAPE_NONE

## A stair step's two boxes or a slope's faces as they will stand
## (PlateLook's geometry), seen through in `tint`.
static func _shape(mesh: ImmediateMesh, entry: Array, tint: Color) -> void:
	var column: Vector2i = entry[0]
	var key := Vector3i(column.x,int(entry[1]),column.y)
	var value := StructureLayer.make_plate(0,int(entry[2]),0,false,int(entry[3]),int(entry[4]))
	if int(entry[3])==StructureLayer.SHAPE_STAIR:
		for part: AABB in PlateLook.stair_boxes(key,value): _box(mesh,part,tint)
		return
	for face: Array in PlateLook.slope_faces(key,value): _polygon(mesh,face[0],Color(tint,0.4) if face[2] else Color(tint.darkened(0.25),0.3))

## A box's top and four sides, seen through.
static func _box(mesh: ImmediateMesh, part: AABB, tint: Color) -> void:
	var low := Vector2(part.position.x,part.position.z)
	var high := Vector2(part.end.x,part.end.z)
	quad(mesh,low,high,part.end.y+0.02,Color(tint,0.4))
	var corners: Array[Vector2] = [low,Vector2(high.x,low.y),high,Vector2(low.x,high.y)]
	for index in range(4):
		var a := corners[index]
		var b := corners[(index+1)%4]
		_polygon(mesh,[Vector3(a.x,part.end.y,a.y),Vector3(b.x,part.end.y,b.y),Vector3(b.x,part.position.y,b.y),Vector3(a.x,part.position.y,a.y)],Color(tint.darkened(0.25),0.3))

## A flat polygon (its points in order) as a fan of triangles.
static func _polygon(mesh: ImmediateMesh, points: Array, colour: Color) -> void:
	for index in range(1,points.size()-1):
		for point: Vector3 in [points[0],points[index],points[index+1]]:
			mesh.surface_set_color(colour)
			mesh.surface_add_vertex(point)

## Graben's preview (user 2026-10-10, look C): the floor's track of the
## corridor or chamber with a gold rim, and a frame of standing height every
## metre (a corridor: across it; a chamber: posts on its rim and its
## ceiling's outline), drawn through the ground in the ghost material. Without
## a stroke it shows the cross-section a click digs at the aim.
func _dig_body() -> void:
	var targets := tool.digger.plan()
	if targets.is_empty():
		body.hide()
		_dig_revision = -1
		return
	var drawn := targets.hash()
	var revision := tool.world.authority.revision()
	if drawn==_dig_hash and revision==_dig_revision and body.visible: return
	_dig_hash = drawn
	_dig_revision = revision
	var floors := {}
	for entry: Array in targets: floors[Vector2i(entry[0],entry[1])] = int(entry[2])
	var gold := Color(0.88,0.78,0.51,0.95)
	var frame := Color(gold,DIG_FRAME_ALPHA)
	var size := TerrainEdits.COLUMN_METRES
	var step := TerrainEdits.STEP_METRES
	var height := TerrainHollows.HEIGHT*step
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for column: Vector2i in floors:
		var y := float(floors[column])*step+DIG_LIFT
		var low := Vector2(column)*size
		quad(mesh,low,low+Vector2(size,size),y,Color(DIG_TINT,0.36))
		for side: Array in SIDES:
			if floors.has(column+(side[0] as Vector2i)): continue
			edge(mesh,low,side,size,0.05,y+0.005,gold)
			if not tool.digger.chamber(): continue
			# A chamber: its ceiling's outline and a post every metre on its rim.
			edge(mesh,low,side,size,0.05,y+height,frame)
			var corner: Vector2 = low+(side[1] as Vector2)*size
			if posmod(roundi(corner.x/size)+roundi(corner.y/size),RiftToolDig.FRAME_COLUMNS)==0:
				# The post lies in the rim's own plane (seen from the side).
				var along: Vector2 = ((side[2] as Vector2)-(side[1] as Vector2)).normalized()*DIG_BAR
				_bar(mesh,Vector3(corner.x,y,corner.y),Vector3(corner.x,y+height,corner.y),Vector3(along.x,0.0,along.y),frame)
	for pair: Array in tool.digger.frames():
		var left: Vector3 = pair[0]
		var right: Vector3 = pair[1]
		var across := (right-left).normalized()*DIG_BAR
		_bar(mesh,left,left+Vector3.UP*height,across,frame)
		_bar(mesh,right,right+Vector3.UP*height,-across,frame)
		_bar(mesh,left+Vector3.UP*height,right+Vector3.UP*height,Vector3.DOWN*DIG_BAR,frame)
	mesh.surface_end()
	body.mesh = mesh
	body.material_override = ghost_through
	body.show()

## A flat strip from `a` to `b`, `thickness` wide.
static func _bar(mesh: ImmediateMesh, a: Vector3, b: Vector3, thickness: Vector3, colour: Color) -> void:
	for point: Vector3 in [a,b,b+thickness,a,b+thickness,a+thickness]:
		mesh.surface_set_color(colour)
		mesh.surface_add_vertex(point)

## Grid (user 2026-09-28): the outline of every cell of the 7 x 7 square
## around the cursor on its own surface (as seen from the cursor level),
## fading outward.
func _update_grid() -> void:
	if not tool.grid_on or not tool.terrain_mode() or tool.target_column==null:
		grid.hide()
		_grid_key = UNSEEN
		return
	var centre: Vector2i = tool.target_column
	var key := Vector4i(centre.x,centre.y,tool.target_level,tool.world.builds.revision())
	if key==_grid_key and grid.visible: return
	_grid_key = key
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	var size := TerrainEdits.COLUMN_METRES
	for dy in range(-GRID_RADIUS,GRID_RADIUS+1):
		for dx in range(-GRID_RADIUS,GRID_RADIUS+1):
			var column := centre+Vector2i(dx,dy)
			var y := float(tool.world.builds.surface(column,tool.target_level).top)*TerrainEdits.STEP_METRES+GRID_LIFT
			var fade := 1.0-float(maxi(absi(dx),absi(dy)))/float(GRID_RADIUS+1)
			var colour := Color(GRID_COLOUR,GRID_COLOUR.a*fade)
			var low := Vector2(column)*size+Vector2(GRID_INSET,GRID_INSET)
			var high := low+Vector2(size-2.0*GRID_INSET,size-2.0*GRID_INSET)
			var corners := [Vector3(low.x,y,low.y),Vector3(high.x,y,low.y),Vector3(high.x,y,high.y),Vector3(low.x,y,high.y)]
			for index in range(4):
				for point: Vector3 in [corners[index],corners[(index+1)%4]]:
					mesh.surface_set_color(colour)
					mesh.surface_add_vertex(point)
	mesh.surface_end()
	grid.mesh = mesh
	grid.show()

## Reach ring (user 2026-09-28): while the cursor is out of reach, the
## stepped outline of the columns within the tool's reach around the player,
## each edge on its column's surface below head height.
func _update_ring() -> void:
	if not tool.out_of_reach():
		ring.hide()
		_ring_key = UNSEEN
		return
	var feet: Vector3 = tool.app.player.global_position
	var home := TerrainEdits.column_at(feet.x,feet.z)
	var head := roundi((feet.y+RiftTool.PAD_HEAD)/TerrainEdits.STEP_METRES)
	var key := Vector4i(home.x,home.y,head,tool.world.builds.revision())
	if key==_ring_key and ring.visible: return
	_ring_key = key
	var size := TerrainEdits.COLUMN_METRES
	var reach := TerrainEditAuthority.REACH_METRES
	var span := ceili(reach/size)+1
	var centre := Vector2(feet.x,feet.z)
	var inside := func(column: Vector2i) -> bool: return ((Vector2(column)+Vector2(0.5,0.5))*size).distance_to(centre)<=reach
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for dy in range(-span,span+1):
		for dx in range(-span,span+1):
			var column := home+Vector2i(dx,dy)
			if not inside.call(column): continue
			var y := -1000.0
			for side: Array in SIDES:
				if inside.call(column+(side[0] as Vector2i)): continue
				if y<-999.0: y = float(tool.world.builds.surface(column,head).top)*TerrainEdits.STEP_METRES+RING_LIFT
				var a: Vector2 = Vector2(column)*size+(side[1] as Vector2)*size
				var b: Vector2 = Vector2(column)*size+(side[2] as Vector2)*size
				for point: Vector2 in [a,b]:
					mesh.surface_set_color(RING_COLOUR)
					mesh.surface_add_vertex(Vector3(point.x,y,point.y))
	mesh.surface_end()
	ring.mesh = mesh
	ring.show()

## Cell sides: neighbour offset, and the side's two corners (unit cell).
const SIDES := StructureBoxes.SIDES

## A thin gold strip along one top edge of a cell.
static func edge(mesh: ImmediateMesh, low: Vector2, side: Array, size: float, w: float, y: float, colour: Color) -> void:
	var a: Vector2 = low+(side[1] as Vector2)*size
	var b: Vector2 = low+(side[2] as Vector2)*size
	var inward := Vector2(-(side[0] as Vector2i).x,-(side[0] as Vector2i).y)*w
	var points := [a,b,b+inward,a,b+inward,a+inward]
	for point: Vector2 in points:
		mesh.surface_set_color(colour)
		mesh.surface_add_vertex(Vector3(point.x,y,point.y))

## A vertical translucent wall on one cell side from `bottom` to `top` (m).
static func wall(mesh: ImmediateMesh, low: Vector2, side: Array, size: float, bottom: float, top: float, colour: Color) -> void:
	if top-bottom<0.01: return
	var a: Vector2 = low+(side[1] as Vector2)*size
	var b: Vector2 = low+(side[2] as Vector2)*size
	for point: Vector3 in [Vector3(a.x,top,a.y),Vector3(b.x,top,b.y),Vector3(b.x,bottom,b.y),Vector3(a.x,top,a.y),Vector3(b.x,bottom,b.y),Vector3(a.x,bottom,a.y)]:
		mesh.surface_set_color(colour)
		mesh.surface_add_vertex(point)

## A flat quad from corner `a` to corner `b` at height `y`.
static func quad(mesh: ImmediateMesh, a: Vector2, b: Vector2, y: float, colour: Color) -> void:
	for point: Vector2 in [a,Vector2(b.x,a.y),b,a,b,Vector2(a.x,b.y)]:
		mesh.surface_set_color(colour)
		mesh.surface_add_vertex(Vector3(point.x,y,point.y))

## What the ghost or the verdict reads of the tool, as last seen (package 8
## H6): the aimed face (the held right click's, else the aim's), whether it
## breaks and builds, the target cell, the band's entry, material and turn,
## the drawn row, the side the figure stands on (a shape rises away from
## it) and the worlds' revisions (structures, terrain).
class Seen:
	const UNSEEN_REVISIONS := Vector2i(-1,-1)

	var face: FaceAnchor = null
	var breaking := false
	var building := false
	var aimed := false
	var column := Vector2i.ZERO
	var level := 0
	var entry := ""
	var material := ""
	var build := ""
	var rot := 0
	var using := false
	var path := 0
	var away := -1
	var revisions := UNSEEN_REVISIONS

	## True when the tool differs from what was seen last (or nothing was);
	## what it shows now is seen.
	func changed(tool: RiftTool) -> bool:
		var now_face := tool.breaking if tool.breaking!=null else tool.anchor
		var now_aimed := tool.target_column is Vector2i
		var now_column: Vector2i = tool.target_column if now_aimed else Vector2i.ZERO
		var now_away := FaceAnchor.away(tool.app.player.global_position,now_column) if now_aimed and tool.app!=null and tool.app.player!=null else -1
		var now_revisions := Vector2i(tool.world.builds.revision() if tool.world!=null and tool.world.builds!=null else 0,
			tool.world.authority.revision() if tool.world!=null and tool.world.authority!=null else 0)
		if revisions==now_revisions and FaceAnchor.alike(face,now_face) and breaking==(tool.breaking!=null) and building==tool.building() and aimed==now_aimed \
			and column==now_column and level==tool.target_level and entry==tool.entry and material==tool.material and build==tool.build and rot==tool.build_rot \
			and using==tool.using and path==tool.path.size() and away==now_away: return false
		face = now_face
		breaking = tool.breaking!=null
		building = tool.building()
		aimed = now_aimed
		column = now_column
		level = tool.target_level
		entry = tool.entry
		material = tool.material
		build = tool.build
		rot = tool.build_rot
		using = tool.using
		path = tool.path.size()
		away = now_away
		revisions = now_revisions
		return true

	## The next `changed` says true.
	func forget() -> void:
		revisions = UNSEEN_REVISIONS
