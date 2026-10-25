class_name BeastFigure
extends RefCounted
## A figure of lightning (ults, Documentation/plan/ults.md): the outline a
## beast ult is drawn by (the Dragon-Storm's horned head), read from
## game/data/figures/<id>.json. It is three-dimensional (user 2026-10-18: the
## head is perspectively right for the way it faces, built only of
## lightning): points in figure heights, x toward the snout, y up, z to the
## side, the origin under the mouth's front on the figure's lowest line. A
## line is traced as its profile (x, y) with a side running from its first
## point's z to its last's; a mirrored line stands on both sides (+z and -z),
## so a head of jaws, horns and eyes comes from one trace. A line curves
## through its points (a Catmull-Rom curve, sampled once when it is read and
## laid out again in even pieces of CURVE_STEP, so the lightning's fractal
## still breaks it as jaggedly as a straight line: organic, user 2026-10-18)
## unless it keeps its corners (the teeth). Each line has a
## width (its share of the outline's bolt width) and a roughness (how jagged
## its bolt is: teeth stay sharp); lines of the lower jaw are traced wide
## open and turn about the hinge to close it (user 2026-10-18: the jaws open
## and bite shut at the impact). The figure has its eyes (on both sides) and
## its neck (where the body leaves it toward the caster's hand).
## Immutable once read and shared; a file that does not validate is no
## figure, so its spell is refused (art fails closed).

const ROOT := "res://data/figures/%s.json"
const VERSION := 1
## Bounds the data must keep (a typo must not draw across the screen or
## build a mesh without end): how far a point may lie from the origin
## (figure heights), how many lines, points on a line and eyes there may be.
const MAX_REACH := 2.0
const MAX_LINES := 64
const MAX_POINTS := 64
const MAX_EYES := 4
const MAX_WIDTH := 2.0
## A curved line is sampled this many times between two of its points, then
## laid out again in pieces of CURVE_STEP (figure heights; about half a metre
## on the Dragon-Storm's head).
const CURVE_SAMPLES := 8
const CURVE_STEP := 0.07
## How far a jaw may be traced open (degrees), and how far beyond its trace
## it may gape (share of its opening: a roar).
const MAX_JAW_DEG := 120.0
const MAX_GAPE := 1.5

var id := ""
## The outline (mirrored lines once per side), in the order its lines light
## up while the figure forms: the two sides of a line light up together.
var lines: Array[PackedVector3Array] = []
var widths := PackedFloat32Array()
var roughness := PackedFloat32Array()
## Where each line stands in the forming's order (its traced line's place).
var order := PackedInt32Array()
## Whether each line belongs to the lower jaw.
var jaw: Array[bool] = []
## How many traced lines there are (the forming's steps).
var traced := 0
var eyes := PackedVector3Array()
var neck := Vector3.ZERO
## The jaw's hinge (on the middle) and how far the traced jaw stands open
## from shut (radians, about the side axis).
var hinge := Vector3.ZERO
var jaw_open := 0.0
## The box round its lines (figure heights), for framing it.
var bounds := AABB()

static var _read: Dictionary = {}

## The figure `figure_id`, or null when its file is missing or does not
## validate (named once).
static func of(figure_id: String) -> BeastFigure:
	if _read.has(figure_id): return _read[figure_id] as BeastFigure
	var path := ROOT % figure_id
	var figure := parse(figure_id,FileAccess.get_file_as_string(path) if figure_id.is_valid_filename() and FileAccess.file_exists(path) else "")
	if figure==null: push_warning("BeastFigure: %s is missing or does not validate" % figure_id)
	_read[figure_id] = figure
	return figure

## Whether the figure `figure_id` exists and validates.
static func available(figure_id: String) -> bool:
	return of(figure_id)!=null

## The figure from its data text, or null when the text breaks a rule.
static func parse(figure_id: String, text: String) -> BeastFigure:
	var root: Variant = JSON.parse_string(text)
	if not root is Dictionary or int(root.get("version",0))!=VERSION: return null
	var stored_lines: Variant = root.get("lines")
	var stored_eyes: Variant = root.get("eyes",[])
	if not stored_lines is Array or not stored_eyes is Array: return null
	if (stored_lines as Array).is_empty() or (stored_lines as Array).size()>MAX_LINES or (stored_eyes as Array).size()>MAX_EYES: return null
	var figure := BeastFigure.new()
	figure.id = figure_id
	for entry: Variant in stored_lines:
		if not entry is Dictionary: return null
		var profile := _points(entry.get("points"),2)
		var sides := _points([entry.get("z",[0.0,0.0])],2)
		var width := _number(entry.get("width",1.0))
		var rough := _number(entry.get("rough",1.0))
		var mirrored: Variant = entry.get("mirror",false)
		var of_jaw: Variant = entry.get("jaw",false)
		var smooth: Variant = entry.get("smooth",true)
		if profile.size()<2 or profile.size()>MAX_POINTS or sides.size()!=1 or not mirrored is bool or not of_jaw is bool or not smooth is bool: return null
		if is_nan(width) or width<=0.0 or width>MAX_WIDTH or is_nan(rough) or rough<0.0 or rough>1.0: return null
		var traced_line := PackedVector3Array()
		for index in range(profile.size()):
			traced_line.append(Vector3(profile[index].x,profile[index].y,lerpf(sides[0].x,sides[0].y,float(index)/float(profile.size()-1))))
		if smooth: traced_line = even(curve(traced_line,CURVE_SAMPLES),CURVE_STEP)
		for side: float in ([1.0,-1.0] if mirrored else [1.0]):
			var line := PackedVector3Array()
			for point: Vector3 in traced_line: line.append(Vector3(point.x,point.y,point.z*side))
			figure.lines.append(line)
			figure.widths.append(width)
			figure.roughness.append(rough)
			figure.order.append(figure.traced)
			figure.jaw.append(of_jaw)
		figure.traced += 1
	var traced_eyes := _points(stored_eyes,3)
	if traced_eyes.size()!=(stored_eyes as Array).size(): return null
	for eye: Vector3 in traced_eyes:
		figure.eyes.append(eye)
		if not is_zero_approx(eye.z): figure.eyes.append(Vector3(eye.x,eye.y,-eye.z))
	var neck := _points([root.get("neck",[0.0,0.0])],2)
	if neck.size()!=1: return null
	figure.neck = neck[0]
	var hinge := _points([root.get("hinge",[0.0,0.0])],2)
	var opened := _number(root.get("jaw_open_deg",0.0))
	if hinge.size()!=1 or is_nan(opened) or opened<0.0 or opened>MAX_JAW_DEG: return null
	figure.hinge = hinge[0]
	figure.jaw_open = deg_to_rad(opened)
	figure.bounds = AABB(figure.lines[0][0],Vector3.ZERO)
	for line: PackedVector3Array in figure.lines:
		for point: Vector3 in line: figure.bounds = figure.bounds.expand(point)
	return figure

## A Catmull-Rom curve through `points` (it passes every point), `samples`
## pieces between two of them; a line whose ends meet stays closed.
static func curve(points: PackedVector3Array, samples: int) -> PackedVector3Array:
	var count := points.size()
	if count<3 or samples<2: return points
	var closed := points[0].is_equal_approx(points[count-1])
	var result := PackedVector3Array()
	for index in range(count-1):
		var before := points[index-1] if index>0 else (points[count-2] if closed else points[0])
		var after := points[index+2] if index+2<count else (points[1] if closed else points[count-1])
		for piece in range(samples):
			result.append(_catmull(before,points[index],points[index+1],after,float(piece)/float(samples)))
	result.append(points[count-1])
	return result

## `points` laid out again every `step` along their length (the last point
## kept): a line whose pieces are about `step` long.
static func even(points: PackedVector3Array, step: float) -> PackedVector3Array:
	if points.size()<2 or step<=0.0: return points
	var result := PackedVector3Array([points[0]])
	var since := 0.0
	for index in range(1,points.size()):
		var from := points[index-1]
		var piece := from.distance_to(points[index])
		var walked := 0.0
		while since+piece-walked>=step:
			walked += step-since
			since = 0.0
			result.append(from.lerp(points[index],walked/piece))
		since += piece-walked
	if since>step*0.25 or result.size()<2: result.append(points[points.size()-1])
	else: result[result.size()-1] = points[points.size()-1]
	return result

static func _catmull(a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: float) -> Vector3:
	var t2 := t*t
	return 0.5*((2.0*b)+(c-a)*t+(2.0*a-5.0*b+4.0*c-d)*t2+(3.0*b-a-3.0*c+d)*t2*t)

## `point` of a jaw line with the jaw `open` (0 shut .. 1 as traced, up to
## MAX_GAPE gaping wider): turned about the hinge by the rest of its opening.
func jaw_point(point: Vector3, open: float) -> Vector3:
	var turn := (1.0-clampf(open,0.0,MAX_GAPE))*jaw_open
	var offset := Vector2(point.x-hinge.x,point.y-hinge.y).rotated(turn)
	return Vector3(hinge.x+offset.x,hinge.y+offset.y,point.z)

## Forgets what was read (tests).
static func reset() -> void:
	_read.clear()

## A finite number of the data, or NAN.
static func _number(value: Variant) -> float:
	if not (value is float or value is int) or not is_finite(float(value)): return NAN
	return float(value)

## The points of `data`, [[x, y], ...] with `axes` 2 (z 0) or [[x, y, z], ...]
## with 3; empty when one breaks a rule.
static func _points(data: Variant, axes: int) -> Array[Vector3]:
	var result: Array[Vector3] = []
	if not data is Array: return result
	for entry: Variant in data:
		if not entry is Array or (entry as Array).size()!=axes: return []
		var numbers: Array[float] = []
		for value: Variant in entry:
			var number := _number(value)
			if is_nan(number): return []
			numbers.append(number)
		var point := Vector3(numbers[0],numbers[1],numbers[2] if axes==3 else 0.0)
		if point.length()>MAX_REACH: return []
		result.append(point)
	return result
