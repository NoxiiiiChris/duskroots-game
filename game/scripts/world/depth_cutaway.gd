class_name DepthCutaway
extends RefCounted
## A4.8 depth view (user 2026-10-01: a cutaway for gorges; 2026-10-08: a
## band in gorges, craters, sinkholes and dug pits, not behind a wall or a
## cliff on open ground; props go with their ground; 2026-10-21: hidden with
## a hard edge, no raster): while the player stands in a depression and the
## ground on the camera side, rising TRIGGER_METRES or more over their floor,
## hides them, what stands in front of them is hidden (the shader globals
## cutaway_view_* of cutaway.gdshaderinc): in a band SIDE_METRES either side
## of the view line through the feet, where it stands more than CUT_METRES
## over the floor and above the view ray from it.
## Presentation only: collision, water and the world are untouched. Owned by
## StructurePresenter beside the housing cutaway (the rift tool's aim passes
## through both, `hides`); off while the player is in a home room (its own
## cutaway shows it).

## Ground this far over the floor (m) hides the player and closes the
## depression round them.
const TRIGGER_METRES := 1.5
## Deepest form the view looks out of (m): the depth forms' and the dig
## limit's 16 m; the band reaches as far as the view ray takes to rise so
## high.
const MAX_RISE := 16.0
## Half width (m) of the hidden band across the view.
const SIDE_METRES := 2.5
## Columns either side of the view line through the feet whose ground can
## hide the body.
const BODY_COLUMNS := 1
## Hidden above the floor plus this (m) at least, as cutaway.gdshaderinc.
const CUT_METRES := 1.0
## The depression: ground TRIGGER_METRES over the floor behind the player
## or on both sides across the view, within this share of the camera side's
## rise plus ENCLOSE_METRES (a gorge's floor widens about 0.7 m per metre of
## depth; a wall on open ground has no such ground behind it).
const ENCLOSE_SHARE := 2.0
const ENCLOSE_METRES := 2.0
## Height gain of the view ray (m) per metre along the ground toward the
## camera (the shader's CUTAWAY_VIEW_RISE).
const VIEW_RISE := CardinalFacing.VIEW_SIN/CardinalFacing.VIEW_COS
const COLUMN := TerrainEdits.COLUMN_METRES
const STEP := TerrainEdits.STEP_METRES
## Column steps toward the camera, away from it and across the view.
const TOWARD := Vector2i(1,1)
const AWAY := Vector2i(-1,-1)
const ACROSS := [Vector2i(1,-1),Vector2i(-1,1)]

## The cave view (A4.8 caves, user 2026-10-01: the void): in a cave what
## stands this far (m) over the player's floor is hidden altogether (the
## shader global cave_cut), with no band; CAVE_OFF switches it off.
const CAVE_CUT_METRES := 1.5
const CAVE_OFF := 100000.0

## The boss room's own cut (A4.8 boss rooms, user 2026-10-18: a higher cut
## inside the boss room; 2026-10-25 on the blockout: variant A): while the
## feet are in a boss hall, its anteroom or the neck between them
## (CaveLayout.in_boss_area), what stands up to ROOM_CUT_METRES over the
## hall's floor shows inside the hall's rim, and on its walls where the view
## ray past them meets no floor of the hall: the far walls rise, the walls on
## the camera side keep the cave's cut. The shader globals cave_room and
## cave_room_rim of cutaway.gdshaderinc; ROOM_WALL_METRES is its
## CAVE_ROOM_WALL.
const ROOM_CUT_METRES := 4.5
const ROOM_WALL_METRES := 2.0
const ROOM_GLOBAL := &"cave_room"
const RIM_GLOBAL := &"cave_room_rim"

## The tunnel view (A4.8 tunnels, user 2026-10-10: on the surface the cave
## view locally round a figure in a tunnel): a round window of TUNNEL_METRES
## round the feet, seen along the view line, in which everything more than
## CAVE_CUT_METRES over the tunnel's floor is hidden; it has a hard edge (user
## 2026-10-21: no raster; the former window was hidden to 5 m and thinned out
## to 6 m, its radius is that rim's middle, where pieces already went) and
## opens and closes in TUNNEL_SECONDS. The shader reads it from the depth
## view's globals with the reach TUNNEL_BAND (cutaway.gdshaderinc).
const TUNNEL_METRES := 5.5
const TUNNEL_BAND := -1.0
const TUNNEL_SECONDS := 0.4
const TUNNEL_LIGHT_SECONDS := 0.6

var authority: TerrainEditAuthority
## In a cave's world: the cave view instead of the depth view, and the cave's
## layout (its boss room's cut; null outside caves).
var cave := false
var layout: CaveLayout
## The open view {floor (m), band (Vector4: feet x, z, half width, reach)},
## {} while off.
var view := {}
var _key := ""
## The tunnel view: how far it is open (0 .. 1), the feet (x, z) and the
## floor (m) it was last opened round.
var _tunnel := 0.0
var _tunnel_feet := Vector2.ZERO
var _tunnel_floor := 0.0
## How dark the tunnel round the figure is (0 daylight .. 1 the cave's dark,
## TunnelDepth): the atmosphere follows it (App.apply_atmosphere). It moves
## to the place's own value within TUNNEL_LIGHT_SECONDS.
var tunnel_dark := 0.0
var _dark_goal := 0.0
var _dark_key := ""

## Follows the player standing on `column` with their floor at
## `floor_steps` (0.25 m steps), `at_home` in a home room: recomputed when
## any of them or the terrain changes.
func follow(column: Vector2i, floor_steps: int, at_home: bool, feet: Vector3 = Vector3.ZERO, delta: float = 0.0) -> void:
	if authority==null: return
	if not cave and _follow_tunnel(column,feet,delta): return
	var in_room := cave and layout!=null and layout.in_boss_area(Vector2(feet.x,feet.z))
	var key := "%s|%d|%s|%d|%s" % [column,floor_steps,at_home,authority.revision(),in_room]
	if key==_key: return
	_key = key
	var next := {} if at_home else open(authority,column,floor_steps)
	if cave: next = {"floor":float(floor_steps)*STEP,"band":Vector4.ZERO,"cut":float(floor_steps)*STEP+CAVE_CUT_METRES}
	if in_room: next.merge(room_view(layout))
	if next==view: return
	view = next
	CutawayGlobals.put("cave_cut",float(view.get("cut",CAVE_OFF)))
	CutawayGlobals.put(ROOM_GLOBAL,view.get("room",Vector4.ZERO))
	CutawayGlobals.put(RIM_GLOBAL,view.get("rim",Vector4.ZERO))
	CutawayGlobals.put("cutaway_view_band",Vector4.ZERO if view.is_empty() else view.band)
	CutawayGlobals.put("cutaway_view_floor",0.0 if view.is_empty() else view.floor)

## The boss room's own cut of `cave` (its hall's centre, radius and floor,
## its outline and the room's cut height) as a view's `room` and `rim`; {}
## without a boss hall.
static func room_view(cave: CaveLayout) -> Dictionary:
	if cave==null or cave.boss<0: return {}
	var hall: Dictionary = cave.rooms[cave.boss]
	var floor := float(hall.level)*STEP
	return {"room":Vector4(hall.centre.x,hall.centre.y,float(hall.radius),floor),
		"rim":Vector4(float(hall.lobes),float(hall.phase),CaveLayout.BOSS_WOBBLE,floor+ROOM_CUT_METRES)}

## Whether a view's boss room cut shows `point` above the cave's cut, as
## cave_room_shows of cutaway.gdshaderinc decides.
static func room_shows(of_view: Dictionary, point: Vector3) -> bool:
	if not of_view.has("room"): return false
	var room: Vector4 = of_view.room
	var rim: Vector4 = of_view.rim
	if room.z<=0.0 or point.y>rim.w: return false
	var offset := Vector2(point.x-room.x,point.z-room.y)
	var edge := _rim_at(room,rim,offset)
	var reach := offset.length()
	if reach>edge+ROOM_WALL_METRES: return false
	if reach<edge-ROOM_WALL_METRES: return true
	var behind := Vector2(point.x,point.z)-Vector2(TOWARD).normalized()*(point.y-room.w)/VIEW_RISE-Vector2(room.x,room.y)
	return behind.length()>=_rim_at(room,rim,behind)

static func _rim_at(room: Vector4, rim: Vector4, offset: Vector2) -> float:
	return room.z*(1.0+rim.z*sin(offset.angle()*rim.x+rim.y))

## The tunnel view round a figure with its `feet` in a hollow of `column`;
## it closes where it last stood once the figure is out. True while it is
## open (the depth view waits).
func _follow_tunnel(column: Vector2i, feet: Vector3, delta: float) -> bool:
	var span := authority.hollows.span_at(column,roundi(feet.y/STEP),WorldGround.HOLLOW_SUNK)
	var dark_key := "" if span.is_empty() else "%s|%d|%d" % [column,span[0],authority.revision()]
	if dark_key!=_dark_key:
		_dark_key = dark_key
		_dark_goal = 0.0 if span.is_empty() else TunnelDepth.darkness(TunnelDepth.to_open_air(authority,column,span))
	tunnel_dark = move_toward(tunnel_dark,_dark_goal,delta/TUNNEL_LIGHT_SECONDS)
	if span.is_empty() and _tunnel<=0.0: return false
	if not span.is_empty():
		_tunnel_feet = Vector2(feet.x,feet.z)
		_tunnel_floor = float(span[0])*STEP
	_tunnel = clampf(_tunnel+(delta if not span.is_empty() else -delta)/TUNNEL_SECONDS,0.0,1.0)
	if _tunnel<=0.0:
		view = {}
		CutawayGlobals.put("cutaway_view_band",Vector4.ZERO)
		return false
	_key = ""
	view = {"floor":_tunnel_floor,"band":Vector4(_tunnel_feet.x,_tunnel_feet.y,TUNNEL_METRES*_tunnel,TUNNEL_BAND)}
	CutawayGlobals.put("cave_cut",CAVE_OFF)
	CutawayGlobals.put("cutaway_view_band",view.band)
	CutawayGlobals.put("cutaway_view_floor",_tunnel_floor)
	return true

## Closes the view and forgets what it followed (its world leaves the
## screen or comes back to it: WorldSpaces).
func forget() -> void:
	_key = ""
	view = {}
	_tunnel = 0.0
	tunnel_dark = 0.0
	_dark_key = ""
	_dark_goal = 0.0
	CutawayGlobals.put("cutaway_view_band",Vector4.ZERO)
	CutawayGlobals.put("cutaway_view_floor",0.0)
	CutawayGlobals.put("cave_cut",CAVE_OFF)
	CutawayGlobals.put(ROOM_GLOBAL,Vector4.ZERO)
	CutawayGlobals.put(RIM_GLOBAL,Vector4.ZERO)

## The view for a player on `column` at `floor_steps`, {} unless ground on
## the camera side hides them (along the view line through the feet,
## BODY_COLUMNS wide, rising TRIGGER_METRES or more over the floor and
## above the view ray from it) and they stand in a depression (`enclosed`).
static func open(source: TerrainEditAuthority, column: Vector2i, floor_steps: int) -> Dictionary:
	var floor := float(floor_steps)*STEP
	var along := Vector2(TOWARD).normalized()
	var rise := 0.0
	# Out to where the view ray from the floor stands MAX_RISE high.
	var steps := ceili(MAX_RISE/(COLUMN*along.x*VIEW_RISE))
	for k in range(1,steps+1):
		for side in range(-BODY_COLUMNS,BODY_COLUMNS+1):
			if (k+side)%2!=0: continue
			var offset := Vector2i((k+side)/2,(k-side)/2)
			var ray := Vector2(offset).dot(along)*COLUMN*VIEW_RISE
			var above := float(source.height(column+offset))*STEP-floor
			if above>=TRIGGER_METRES and above>ray: rise = maxf(rise,minf(above,MAX_RISE))
	if rise<=0.0 or not enclosed(source,column,floor,rise*ENCLOSE_SHARE+ENCLOSE_METRES): return {}
	var feet := (Vector2(column)+Vector2(0.5,0.5))*COLUMN
	return {"floor":floor,"band":Vector4(feet.x,feet.y,SIDE_METRES,MAX_RISE/VIEW_RISE)}

## Whether ground TRIGGER_METRES over `floor` (m) stands within `reach` (m)
## behind `column` (away from the camera) or on both sides across the view.
static func enclosed(source: TerrainEditAuthority, column: Vector2i, floor: float, reach: float) -> bool:
	if _rises(source,column,AWAY,floor,reach): return true
	for side: Vector2i in ACROSS:
		if not _rises(source,column,side,floor,reach): return false
	return true

static func _rises(source: TerrainEditAuthority, column: Vector2i, direction: Vector2i, floor: float, reach: float) -> bool:
	var stride := Vector2(direction).length()*COLUMN
	for k in range(1,floori(reach/stride)+1):
		if float(source.height(column+direction*k))*STEP-floor>=TRIGGER_METRES: return true
	return false

## Whether `point` lies in the hidden ground (the rift tool's aim passes
## through it, like the home's cut), as cutaway.gdshaderinc decides.
func hides(point: Vector3) -> bool:
	if view.is_empty(): return false
	if view.has("cut"): return point.y>float(view.cut) and not room_shows(view,point)
	return band_hides(view.band,float(view.floor),point)

## Whether the depth view's band (a reach toward the camera) or the tunnel
## view's window (TUNNEL_BAND) over `floor` (m) hides `point`, as
## depth_view_hides and tunnel_view_hides of cutaway.gdshaderinc decide;
## never while the band is off (no reach).
static func band_hides(band: Vector4, floor: float, point: Vector3) -> bool:
	var toward := Vector2(TOWARD).normalized()
	if band.w<0.0:
		var cut := floor+CAVE_CUT_METRES
		if point.y<=cut: return false
		var at_cut := Vector2(point.x,point.z)-toward*(point.y-cut)/VIEW_RISE
		return at_cut.distance_to(Vector2(band.x,band.y))<band.z
	if band.w==0.0: return false
	var from_feet := Vector2(point.x-band.x,point.z-band.y)
	var along := from_feet.dot(toward)
	var across := from_feet.dot(Vector2(toward.x,-toward.y))
	if along<0.0 or along>band.w or absf(across)>band.z: return false
	return point.y>floor+maxf(CUT_METRES,along*VIEW_RISE)
