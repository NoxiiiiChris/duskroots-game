class_name FigureStorm
extends RefCounted
## The storm round a figure of lightning while it forms (ults, Documentation/
## plan/ults.md; user 2026-10-18: a storm while the Dragon-Storm forms).
##
## Arcs crackle up from the caster's hand and the ground round the caster
## into the lines lit so far; now and then a bolt strikes down from the sky
## into the figure or the ground round the caster, each on the strike's
## STROBE and each its own share of the shared flash budget (FlashGate: past
## it a bolt stays steady and dimmed, never on and off); a rift tears open in
## the air behind the head and closes again as it roars. Presentation only: it
## fills strips for its FigureLightning (in the head's frame, drawn with its
## fractal bolts) and keeps nothing but the sky's bolts.

## Arcs per beat from the hand and from the ground round the caster (within
## GROUND_ARC_SPREAD m of it, at least GROUND_ARC_NEAR m), their width (m)
## and brightness.
const HAND_ARCS := 2
const GROUND_ARCS := 3
const GROUND_ARC_SPREAD := 1.6
const GROUND_ARC_NEAR := 0.3
const ARC_WIDTH := 0.14
const ARC_DIM := 0.85
## A bolt strikes down from SKY_HEIGHT_M above (straying SKY_STRAY_M) on a
## beat with SKY_CHANCE, into the ground round the caster with SKY_TO_GROUND,
## else into the figure; SKY_WIDTH wide.
const SKY_HEIGHT_M := 18.0
const SKY_STRAY_M := 2.0
const SKY_CHANCE := 0.5
const SKY_WIDTH := 0.34
const SKY_TO_GROUND := 0.3
## The rift torn in the air behind the head: its top and bottom (figure
## heights over the anchor), how far behind the anchor (figure heights), how
## wide it opens (figure heights), how early in the forming it is open
## (share), its lips' width (m), the bolts flickering across it (how many,
## how wide (m), where along it) and the points its lips are drawn through.
const TEAR_TOP := 1.55
const TEAR_BOTTOM := 0.45
const TEAR_BACK := 1.15
const TEAR_WIDTH := 0.18
const TEAR_OPEN_BY := 0.35
const TEAR_LIP_WIDTH := 0.3
const TEAR_INNER := 3
const TEAR_INNER_WIDTH := 0.15
const TEAR_INNER_SPAN := Vector2(0.2,0.8)
const TEAR_POINTS := 7

## Bolts from the sky: {to (head-local), age, path, was_bright, gate (its
## FlashGate), flashing (it showed bright last), starts (its flash starts on
## the beat being built), planned_dim (its gate's intensity as that beat was
## built)}.
var sky: Array[Dictionary] = []

## How wide the tear is open at `share` of the forming (0..1).
static func opening(share: float) -> float:
	return smoothstep(0.0,TEAR_OPEN_BY,share)

## The lines of `figure` lit at `share` of its forming (at least the first).
static func lit_lines(figure: BeastFigure, share: float) -> Array[int]:
	var lit := maxi(ceili(float(figure.traced)*share),1)
	var lines: Array[int] = []
	for index in range(figure.lines.size()):
		if figure.order[index]<lit: lines.append(index)
	return lines

## The sky's bolts age by `delta` s (the spent ones go once the beat built
## with them has shown: `shown`).
func advance(delta: float) -> void:
	for bolt: Dictionary in sky: bolt.age = float(bolt.age)+delta

## Every bolt gives back what it held of the flash budget (its figure goes).
func drop(owner: Node) -> void:
	for bolt: Dictionary in sky: (bolt.gate as FlashGate).drop(owner)
	sky.clear()

## The beat built is about to show: the bolts whose flash starts on it
## confirm it. False when one built bright on it was refused as it shows (a
## hitch past the budget's room, A9's "flash off"): the beat is to be planned
## anew, that bolt steady and dimmed.
func confirm(owner: Node) -> bool:
	var kept := true
	for bolt: Dictionary in sky:
		var gate: FlashGate = bolt.gate
		if bool(bolt.starts): gate.shows(owner)
		if float(bolt.was_bright)>0.0 and gate.dim()<float(bolt.planned_dim): kept = false
	return kept

## The beat built has shown: each bolt remembers whether it showed bright,
## and the spent ones go, giving back what they still held of the flash
## budget in `owner`'s tree.
func shown(owner: Node) -> void:
	for bolt: Dictionary in sky:
		bolt.starts = false
		bolt.flashing = float(bolt.was_bright)>0.0
		if float(bolt.age)>=SpellLightning.STRIKE_SECONDS: (bolt.gate as FlashGate).drop(owner)
	sky = sky.filter(func(bolt: Dictionary) -> bool: return float(bolt.age)<SpellLightning.STRIKE_SECONDS)

## The arcs into `strips` (head-local; `owner`'s pose `frame`, seen along
## `facing`): from the hand and from the ground round the caster up to points
## of the lines lit at `share` of the forming.
func arcs_into(owner: FigureLightning, strips: Array, frame: Array[Vector3], facing: Vector3, share: float) -> void:
	var lines := lit_lines(owner.figure,share)
	for arc in range(HAND_ARCS+GROUND_ARCS):
		var start := owner.hand-owner.anchor
		if arc>=HAND_ARCS: start = _round_caster(owner)-owner.anchor
		owner._bolt(PackedVector3Array([start,_figure_point(owner,frame,lines)]),ARC_WIDTH,ARC_DIM,facing,1,strips,SpellLightning.TIP)

## A beat of the storm into `strips` (head-local): while it `strikes` a new
## bolt from the sky now and then, and the tear `open` (0..1) as wide as it
## is now, standing across `right` (the view's right).
func storm_into(owner: FigureLightning, strips: Array, frame: Array[Vector3], facing: Vector3, right: Vector3, open: float, strikes: bool, share: float) -> void:
	if strikes and owner._random.randf()<SKY_CHANCE:
		var to := _round_caster(owner)-owner.anchor
		if owner._random.randf()>=SKY_TO_GROUND: to = _figure_point(owner,frame,lit_lines(owner.figure,share))
		sky.append({"to":to,"age":0.0,"path":PackedVector3Array(),"was_bright":0.0,"gate":FlashGate.new(),"flashing":false,"starts":false,"planned_dim":1.0})
	if open<=0.0: return
	var top := frame[1]*TEAR_TOP-frame[0]*TEAR_BACK
	var bottom := frame[1]*TEAR_BOTTOM-frame[0]*TEAR_BACK
	var width := right.normalized()*owner.size_m*TEAR_WIDTH*open
	for lip: float in [-1.0,1.0]:
		var path := PackedVector3Array()
		for step in range(TEAR_POINTS):
			var t := float(step)/float(TEAR_POINTS-1)
			path.append(top.lerp(bottom,t)+width*lip*sin(PI*t))
		owner._bolt(path,TEAR_LIP_WIDTH,open,facing,1,strips,SpellLightning.TIP)
	for inner in range(TEAR_INNER):
		var t := owner._random.randf_range(TEAR_INNER_SPAN.x,TEAR_INNER_SPAN.y)
		var at := top.lerp(bottom,t)
		owner._bolt(PackedVector3Array([at-width*sin(PI*t),at+width*sin(PI*t)]),TEAR_INNER_WIDTH,open,facing,1,strips,SpellLightning.TIP)

## The sky's bolts into `strips` (head-local) for the beat showing `ahead` s
## from now, each on its own strobe; a bolt takes a new path each time it
## flashes up again; a bolt spent by then shows nothing. Each flash is
## reserved with the shared budget (before the dark beat it follows, or as it
## starts) and confirmed as it shows (`confirm`); past the budget the bolt
## stays steady at its dimmed brightness.
func sky_into(owner: SpellLightning, strips: Array, facing: Vector3, ahead: float) -> void:
	for bolt: Dictionary in sky:
		var at_show := float(bolt.age)+ahead
		if at_show>=SpellLightning.STRIKE_SECONDS:
			bolt.starts = false
			bolt.was_bright = 0.0
			continue
		var beat := mini(floori(at_show/SpellLightning.BEAT_S+0.001),SpellLightning.STROBE.size()-1)
		var gate: FlashGate = bolt.gate
		var bright := gate.strobe_at(SpellLightning.STROBE,beat)
		var again := FlashGate.next_flash(SpellLightning.STROBE,beat)
		if bright<=0.0 and bool(bolt.flashing) and not gate.steady and again>=0:
			gate.ask_ahead(owner,SpellLightning.BEAT_S*float(again)-at_show+ahead)
			bright = gate.strobe_at(SpellLightning.STROBE,beat)
		bolt.starts = bright>0.0 and not bool(bolt.flashing)
		if bool(bolt.starts): gate.ask_start(owner,ahead)
		bolt.planned_dim = gate.dim()
		bright *= gate.dim()
		var to: Vector3 = bolt.to
		if bright>0.0 and ((bolt.path as PackedVector3Array).is_empty() or float(bolt.was_bright)<=0.0):
			var from := to+Vector3(owner._random.randf_range(-SKY_STRAY_M,SKY_STRAY_M),SKY_HEIGHT_M,owner._random.randf_range(-SKY_STRAY_M,SKY_STRAY_M))
			bolt.path = PackedVector3Array([from,to])
		bolt.was_bright = bright
		if bright>0.0: owner._bolt(bolt.path,SKY_WIDTH,bright,facing,0,strips,SpellLightning.TIP)

## A point on the ground round the caster (world).
func _round_caster(owner: FigureLightning) -> Vector3:
	var spot := Vector2(owner._random.randf_range(-1.0,1.0),owner._random.randf_range(-1.0,1.0)).normalized()*owner._random.randf_range(GROUND_ARC_NEAR,GROUND_ARC_SPREAD)
	return Vector3(owner.feet.x+spot.x,owner.feet.y,owner.feet.z+spot.y)

## A point of one of `lines` as the living head has it (head-local).
func _figure_point(owner: FigureLightning, frame: Array[Vector3], lines: Array[int]) -> Vector3:
	var line := owner.figure.lines[lines[owner._random.randi_range(0,lines.size()-1)]]
	return FigureLightning._local(frame,owner._alive(line[owner._random.randi_range(0,line.size()-1)]))
