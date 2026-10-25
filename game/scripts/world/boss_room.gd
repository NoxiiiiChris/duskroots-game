class_name BossRoom
extends RefCounted
## The room plan of a boss hall (A4.8 boss rooms, user 2026-10-24): the
## template of its warden (BossRoomKit) laid into its hall. The tall pieces
## stand on the hall's far side, away from the camera, where they hide no
## floor; the cover pillars ring the fighting floor with the way in midway
## between two of them; nothing but the seal stands in the way in (a piece
## whose angle falls there turns to the sector's edge). Places are given as
## angles from the far side and
## shares of the hall's rim toward them, so one template fits every hall; a
## cave mirrors its template by its seed. A spot the floor does not carry is
## tried nearer the centre and turned a little; a piece that finds none is
## left out (the cover pillars are filled up to CaveChamber.PILLARS.x).
## Pure data from the world seed and the layout, the same on every host and
## visit: safe on worker threads.

const KEY := "boss:%s:%d"
## The hall's far side: away from the camera (DepthCutaway.AWAY).
const FAR := Vector2(-1.0,-1.0)
## Pieces keep GAP (m) between their footprints; none but the seal stands
## within SEAL_SECTOR degrees of the way to the seal or SEAL_CLEAR (m) of it.
const GAP := 0.4
const SEAL_SECTOR := 28.0
const SEAL_CLEAR := 3.0
## A spot the floor does not carry is tried NUDGE_RING nearer the centre
## (share of the rim) and TURN_STEP degrees either way, NUDGES times.
const NUDGE_RING := 0.04
const NUDGES := 3
const TURN_STEP := 6.0
## A cover pillar's spot is tried at its place in the ring and these shares
## of a step either way.
const COVER_SHIFTS := [0.0,0.25,-0.25]
## A footprint is checked at its middle and this many points on its rim.
const FOOT_SAMPLES := 8
## The shrine stands SHRINE_IN (m) in from the anteroom's rim, beside the way.
const SHRINE_IN := 0.3
## The lava channel (a flame room): the hall's carved cells whose middle lies
## within LAVA_BAND (m) of the rim in the far arc, outside the seal's sector
## and LAVA_SEAL_MARGIN degrees more.
const LAVA_BAND := 2.0
const LAVA_SEAL_MARGIN := 12.0

## The plan of `layout`'s boss hall: {template, props: [{key, prop, role,
## x, z (m), turn (radians, the way it faces)}], lava: [cell]}; {} without a
## boss hall.
static func plan(seed: WorldSeed, layout: CaveLayout) -> Dictionary:
	if seed==null or layout==null or layout.boss<0 or layout.ante<0: return {}
	var template := BossRoomKit.template_of(layout.element)
	var spec: Dictionary = BossRoomKit.ROOMS[template]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed.domain_hash("boss-room","%s|%d" % [layout.id,layout.tier]).substr(0,15).hex_to_int()
	var room := BossRoom.new()
	room.layout = layout
	room.hall = layout.rooms[layout.boss]
	room.mirror = 1.0 if rng.randf()<0.5 else -1.0
	room.seal_angle = (-layout.seal_inward).angle()
	if spec.has("lava"): room._lay_lava(float(spec.lava))
	for prop: String in spec.centre: room._add(prop,BossRoomKit.CENTRE,room.hall.centre,0.0)
	room._add_seal(str(spec.seal))
	room._add_shrine(str(spec.shrine))
	room._add_cover(rng,spec.cover)
	for place: Dictionary in spec.places:
		room._place(str(place.prop),str(place.role),room._off_seal(room._direction(float(place.angle))),float(place.ring),deg_to_rad(float(place.turn)))
	return {"template":template,"props":room.props,"lava":room.lava}

var layout: CaveLayout
var hall: Dictionary
var mirror := 1.0
var seal_angle := 0.0
var props: Array[Dictionary] = []
var lava: Array[Vector2i] = []
var _lava_cells := {}

## The direction (radians) of a template's angle (degrees from the far side).
func _direction(angle: float) -> float:
	return FAR.angle()+deg_to_rad(angle)*mirror

## Whether a direction (radians) lies in the seal's sector widened by `margin`.
func _at_seal(direction: float, margin: float = 0.0) -> bool:
	return absf(angle_difference(direction,seal_angle))<=deg_to_rad(SEAL_SECTOR+margin)

## A direction (radians) turned out of the seal's sector to its nearer edge
## and TURN_STEP beyond it; others as they are.
func _off_seal(direction: float) -> float:
	var off := angle_difference(seal_angle,direction)
	if absf(off)>deg_to_rad(SEAL_SECTOR): return direction
	return seal_angle+(1.0 if off>=0.0 else -1.0)*deg_to_rad(SEAL_SECTOR+TURN_STEP)

func _add(prop: String, role: String, at: Vector2, turn: float) -> void:
	props.append({"key":KEY % [layout.id,props.size()],"prop":prop,"role":role,"x":at.x,"z":at.y,"turn":turn})

## The seal's frame across the neck on the hall's rim, facing into the hall.
func _add_seal(prop: String) -> void:
	_add(prop,BossRoomKit.SEAL,layout.seal_centre,layout.seal_inward.angle())

## The shrine beside the way through the anteroom, on the mirrored side.
func _add_shrine(prop: String) -> void:
	var ante: Dictionary = layout.rooms[layout.ante]
	var radius := BossRoomKit.reach(prop)
	var side := layout.seal_along*mirror
	var at := (ante.centre as Vector2)+side*(float(ante.radius)-radius-SHRINE_IN)
	_add(prop,BossRoomKit.SHRINE,at,(-side).angle())

## The cover pillars evenly round the ring with the way in midway between
## two of them (so none stands in it); a spot that does not stand is tried a
## quarter step either way, and below CaveChamber.PILLARS.x the gaps are
## filled.
func _add_cover(rng: RandomNumberGenerator, cover: Dictionary) -> void:
	var count := rng.randi_range(cover.count.x,cover.count.y)
	var step := TAU/count
	var placed := 0
	for index in range(count):
		for shift: float in COVER_SHIFTS:
			if _place(str(cover.prop),BossRoomKit.COVER,seal_angle+step*(index+0.5+shift),float(cover.ring),0.0,0):
				placed += 1
				break
	for index in range(count):
		if placed>=CaveChamber.PILLARS.x: break
		if _place(str(cover.prop),BossRoomKit.COVER,seal_angle+step*(index+1.0),float(cover.ring),0.0,0): placed += 1

## A piece toward `direction` (radians) at `ring`, nudged nearer the centre
## and turned where the floor does not carry it; it faces the centre (plus
## `turn`). False when no try stands.
func _place(prop: String, role: String, direction: float, ring: float, turn: float, nudges: int = NUDGES) -> bool:
	var radius := BossRoomKit.reach(prop)
	var centre: Vector2 = hall.centre
	for nudge in range(nudges+1):
		for side: float in ([0.0] if nudge==0 else [1.0,-1.0]):
			var way := Vector2.from_angle(direction+deg_to_rad(TURN_STEP)*nudge*side)
			var at := centre+way*CaveLayout.rim_of(hall,way)*(ring-NUDGE_RING*nudge)
			if not _stands(at,radius): continue
			_add(prop,role,at,(centre-at).angle()+turn)
			return true
	return false

## Whether a footprint of `radius` at `at` stands: on the hall's own floor
## (carved, its level, dry, no lava), clear of the seal's way and of every
## piece placed so far.
func _stands(at: Vector2, radius: float) -> bool:
	if _at_seal((at-(hall.centre as Vector2)).angle()) or at.distance_to(layout.seal_centre)<SEAL_CLEAR+radius: return false
	for index in range(FOOT_SAMPLES+1):
		var sample := at if index==0 else at+Vector2.from_angle(TAU*index/FOOT_SAMPLES)*radius
		var cell := CaveLayout.cell_at(sample)
		if not layout.in_boss(sample) or not layout.carved(cell.x,cell.y) or layout.level(cell.x,cell.y)!=int(hall.level): return false
		if _lava_cells.has(cell) or (layout.waters!=null and layout.waters.wet(cell)): return false
	for other: Dictionary in props:
		if str(other.role)==BossRoomKit.CENTRE or str(other.role)==BossRoomKit.SEAL: continue
		var reach := BossRoomKit.reach(str(other.prop))+radius+GAP
		if at.distance_to(Vector2(other.x,other.z))<reach: return false
	return true

## The lava channel along the far arc (`half`: degrees either side of the
## far side), off the seal's sector.
func _lay_lava(half: float) -> void:
	var centre: Vector2 = hall.centre
	for cell: Vector2i in layout.cells():
		var middle := (Vector2(cell)+Vector2(0.5,0.5))*CaveLayout.CELL
		var offset := middle-centre
		if not layout.in_boss(middle) or CaveLayout.rim_of(hall,offset)-offset.length()>LAVA_BAND: continue
		if absf(angle_difference(offset.angle(),FAR.angle()))>deg_to_rad(half) or _at_seal(offset.angle(),LAVA_SEAL_MARGIN): continue
		lava.append(cell)
		_lava_cells[cell] = true
