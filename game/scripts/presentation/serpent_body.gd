class_name SerpentBody
extends RefCounted
## The body of a figure of lightning (ults, Documentation/plan/ults.md; user
## 2026-10-18: a whole serpent's body of lightning behind the Dragon-Storm's
## head, a spine with dorsal spikes and a mane, about BODY_LENGTH_M long; the
## link to the caster's hand stays a fine strand; a glowing trail on the
## ground along the way it flew).
##
## The spine runs from the neck back along the way the head flew (snaking: a
## wave runs from the neck to the tail, swinging more toward the tail), as one
## detailed bolt narrowing from the neck to the tail; spikes stand up and back
## from it, longest at the neck; the mane streams back from the neck. Where the
## way runs on past the tail, a fine strand follows it to the caster's hand,
## crackling there. Forming, the body rises from the hand to the neck as the
## head forms. As the head passes, short branching cracks are laid flat on the
## ground under it and glow out (the trail). Presentation only: it fills
## strips for its figure (a SpellLightning, whose fractal bolts it draws with)
## and keeps nothing but its trail's cracks.

## The body's length (m) and how much of the way it leaves for the strand to
## the hand at least (m); its width at the neck (m) and at the tail (share).
const BODY_LENGTH_M := 12.0
const STRAND_MIN_M := 2.0
const SPINE_WIDTH := 0.55
const SPINE_TIP := 0.25
## The way is followed in pieces of about STEP_M.
const STEP_M := 0.6
## It snakes: waves along it, how far they swing at the tail (m; at the neck
## a share of it), how fast they run toward the tail (1/s).
const WAVES := 1.6
const WAVE_M := 0.7
const WAVE_NECK := 0.25
const WAVE_RATE := 6.0
## How far up the wave swings beside its swing to the side (share).
const WAVE_RISE := 0.4
## Dorsal spikes: one every SPIKE_STEP_M, their length at the neck and at the
## tail (m), how far they lean back (share), their width (m).
const SPIKE_STEP_M := 0.8
const SPIKE_LENGTH := Vector2(1.2,0.25)
const SPIKE_LEAN := 0.6
const SPIKE_WIDTH := 0.13
## The mane: strands from the neck, their length (m), width (m) and how far
## they spread to the sides (share).
const MANE_STRANDS := 5
const MANE_LENGTH := Vector2(1.4,2.6)
const MANE_WIDTH := 0.14
const MANE_SPREAD := 0.5
## How much the mane rises as it streams back (share) and how far it arches (m).
const MANE_RISE := 0.5
const MANE_ARCH_M := 0.3
## The strand to the hand: its width (m) and brightness; the crackle where it
## leaves the hand: arcs a beat and their length (m).
const STRAND_WIDTH := 0.12
const STRAND_DIM := 0.85
const HAND_CRACKLE := 3
const HAND_CRACKLE_LENGTH := Vector2(0.15,0.4)
## How far the crackle's arcs lean down and up, and how bright they are.
const CRACKLE_RISE := Vector2(-0.4,1.0)
const CRACKLE_DIM := 0.9
## Forming: the body rises from the hand to the neck over its own share of the
## forming, bowing up by FORMING_BOW (share of the way's length).
const FORMING_BOW := 0.35
## Fibrils lick the ground from the spine (per metre).
const GROUND_FIBRILS_PER_M := 0.15
## How far a fibril's foot strays from under the spine (m).
const FIBRIL_STRAY_M := 0.4
## The trail: a crack every TRAIL_STEP_M of the head's way, TRAIL_LENGTH_M
## long, TRAIL_WIDTH wide, TRAIL_LIFT over the ground (m), glowing out over
## TRAIL_GLOW_S.
const TRAIL_STEP_M := 1.4
const TRAIL_LENGTH_M := 1.8
const TRAIL_WIDTH := 0.16
const TRAIL_LIFT := 0.04
const TRAIL_GLOW_S := 1.6

## The trail's cracks: {strips (world), born (the figure's age then)}.
var _marks: Array[Dictionary] = []
var _last_mark := Vector3.INF

## The body while rushing into `strips` (world): the spine from `neck` along
## `way` (head first, the hand last), its spikes and mane, the strand to the
## hand; `ground` the ground's height under each point of the way (NAN: none),
## `side` the head's side, `age` the figure's age (its waves), `shade` its
## brightness this beat.
func rush_into(owner: SpellLightning, strips: Array, neck: Vector3, way: PackedVector3Array, ground: PackedFloat32Array, side: Vector3, facing: Vector3, age: float, shade: float) -> void:
	var path := _from_neck(neck,way)
	if path.size()<2: return
	var length := _length(path)
	var body_m := minf(BODY_LENGTH_M,maxf(length-STRAND_MIN_M,0.0))
	var spine := _prefix_m(path,body_m)
	var strand := _suffix_m(path,body_m)
	_spine_into(owner,strips,_snaking(spine,side,age),side,facing,shade)
	if strand.size()>=2: _strand_into(owner,strips,strand,facing,shade)
	_fibrils_into(owner,strips,way,ground,facing,length)

## The body while forming into `strips` (world): it rises from `hand` to
## `neck`, bowing up, as far as `share` of it has formed.
func forming_into(owner: SpellLightning, strips: Array, neck: Vector3, hand: Vector3, side: Vector3, facing: Vector3, age: float, share: float, shade: float) -> void:
	if share<=0.0: return
	var bow := Vector3.UP*hand.distance_to(neck)*FORMING_BOW
	var path := PackedVector3Array()
	var pieces := maxi(4,ceili(hand.distance_to(neck)/STEP_M))
	for piece in range(pieces+1):
		var t := float(piece)/float(pieces)
		path.append(neck.lerp(hand,t)+bow*sin(PI*t))
	var shown := _prefix_m(path,_length(path)*share)
	if shown.size()<2: return
	_spine_into(owner,strips,_snaking(shown,side,age),side,facing,shade)
	if share>=1.0: _crackle_into(owner,strips,hand,facing,shade)

## The head passes over the ground at `at` heading `heading` at the figure's
## `age`: a crack of the trail is laid there when the last lies far enough
## behind.
func pass_over(owner: SpellLightning, at: Vector3, heading: Vector3, age: float) -> void:
	if not at.is_finite() or (_last_mark.is_finite() and Vector2(at.x-_last_mark.x,at.z-_last_mark.z).length()<TRAIL_STEP_M): return
	_last_mark = at
	var way := Vector3(heading.x,0.0,heading.z).normalized()
	var lifted := at+Vector3.UP*TRAIL_LIFT
	var strips: Array = []
	owner._bolt(PackedVector3Array([lifted-way*TRAIL_LENGTH_M*0.5,lifted+way*TRAIL_LENGTH_M*0.5]),TRAIL_WIDTH,1.0,Vector3.UP,1,strips,SpellLightning.TIP)
	for strip: Dictionary in strips:
		strip[LightningRibbons.FLAT] = true
		var points: PackedVector3Array = strip.points
		for index in range(points.size()): points[index] = Vector3(points[index].x,lifted.y,points[index].z)
		strip.points = points
	_marks.append({"strips":strips,"born":age})

## The trail's cracks into `strips` (world) as bright as they still glow at
## the figure's `age`; spent ones go.
func trail_into(strips: Array, age: float) -> void:
	_marks = _marks.filter(func(mark: Dictionary) -> bool: return age-float(mark.born)<TRAIL_GLOW_S)
	for mark: Dictionary in _marks:
		var glow := 1.0-(age-float(mark.born))/TRAIL_GLOW_S
		for strip: Dictionary in mark.strips:
			var shown := strip.duplicate()
			shown.bright = float(strip.bright)*glow*glow
			strips.append(shown)

## Whether the trail still glows at the figure's `age`.
func glowing(age: float) -> bool:
	for mark: Dictionary in _marks:
		if age-float(mark.born)<TRAIL_GLOW_S: return true
	return false

func _spine_into(owner: SpellLightning, strips: Array, spine: PackedVector3Array, side: Vector3, facing: Vector3, shade: float) -> void:
	owner._bolt(spine,SPINE_WIDTH,shade,facing,0,strips,SPINE_TIP)
	var length := _length(spine)
	var walked := 0.0
	var next := SPIKE_STEP_M
	for index in range(1,spine.size()):
		walked += spine[index-1].distance_to(spine[index])
		if walked<next: continue
		next += SPIKE_STEP_M
		var along := clampf(walked/maxf(length,0.001),0.0,1.0)
		var back := (spine[index]-spine[index-1]).normalized()
		var spike := (Vector3.UP-back*SPIKE_LEAN).normalized()*lerpf(SPIKE_LENGTH.x,SPIKE_LENGTH.y,along)
		owner._bolt(PackedVector3Array([spine[index],spine[index]+spike]),SPIKE_WIDTH,shade,facing,SpellLightning.FORK_DEPTH-1,strips,SpellLightning.FORK_TIP)
	if spine.size()<2: return
	var neck := spine[0]
	var back := (spine[1]-spine[0]).normalized()
	for strand in range(MANE_STRANDS):
		var spread := lerpf(-MANE_SPREAD,MANE_SPREAD,float(strand)/float(maxi(MANE_STRANDS-1,1)))
		var way := (back+Vector3.UP*MANE_RISE+side.normalized()*spread).normalized()
		var reach := owner._random.randf_range(MANE_LENGTH.x,MANE_LENGTH.y)
		owner._bolt(PackedVector3Array([neck,neck+way*reach*0.5+Vector3.UP*MANE_ARCH_M,neck+way*reach]),MANE_WIDTH,shade,facing,1,strips,SpellLightning.FORK_TIP)

func _strand_into(owner: SpellLightning, strips: Array, strand: PackedVector3Array, facing: Vector3, shade: float) -> void:
	owner._bolt(strand,STRAND_WIDTH,STRAND_DIM*shade,facing,SpellLightning.FORK_DEPTH-1,strips,SpellLightning.TIP)
	_crackle_into(owner,strips,strand[strand.size()-1],facing,shade)

func _crackle_into(owner: SpellLightning, strips: Array, hand: Vector3, facing: Vector3, shade: float) -> void:
	for arc in range(HAND_CRACKLE):
		var out := Vector3(owner._random.randf_range(-1.0,1.0),owner._random.randf_range(CRACKLE_RISE.x,CRACKLE_RISE.y),owner._random.randf_range(-1.0,1.0)).normalized()
		owner._bolt(PackedVector3Array([hand,hand+out*owner._random.randf_range(HAND_CRACKLE_LENGTH.x,HAND_CRACKLE_LENGTH.y)]),SpellLightning.ARC_WIDTH,CRACKLE_DIM*shade,facing,SpellLightning.FORK_DEPTH-1,strips,SpellLightning.TIP)

func _fibrils_into(owner: SpellLightning, strips: Array, way: PackedVector3Array, ground: PackedFloat32Array, facing: Vector3, length: float) -> void:
	for lick in range(roundi(length*GROUND_FIBRILS_PER_M)):
		var index := owner._random.randi_range(0,way.size()-1)
		if index>=ground.size() or is_nan(ground[index]): continue
		var top := way[index]
		var foot := Vector3(top.x+owner._random.randf_range(-FIBRIL_STRAY_M,FIBRIL_STRAY_M),ground[index],top.z+owner._random.randf_range(-FIBRIL_STRAY_M,FIBRIL_STRAY_M))
		strips.append(owner._strip(owner._fractal(PackedVector3Array([top,foot]),facing,SpellLightning.FINE_SEGMENT_M*2.0),SpellLightning.FIBRIL_WIDTH,
			SpellLightning.FIBRIL_WIDTH*SpellLightning.FORK_TIP,SpellLightning.Strip.BOLT,SpellLightning.FIBRIL_DIM,false))

## The spine snaking: a wave runs from the neck to the tail, swinging to the
## side and a little up, more toward the tail, still at the neck.
func _snaking(spine: PackedVector3Array, side: Vector3, age: float) -> PackedVector3Array:
	var result := PackedVector3Array()
	var count := spine.size()
	var swing := side.normalized()+Vector3.UP*WAVE_RISE
	for index in range(count):
		var along := float(index)/float(maxi(count-1,1))
		var wave := sin(along*WAVES*TAU-age*WAVE_RATE)*lerpf(WAVE_NECK,1.0,along)*sin(PI*minf(along*2.0,1.0)*0.5)
		result.append(spine[index]+swing*wave*WAVE_M)
	return result

## The way from `neck` on: the way's points from where they lie behind the
## neck, in pieces of about STEP_M.
static func _from_neck(neck: Vector3, way: PackedVector3Array) -> PackedVector3Array:
	var result := PackedVector3Array([neck])
	if way.size()<2: return result
	var behind := Vector2(neck.x-way[0].x,neck.z-way[0].z).length()
	var walked := 0.0
	var since := 0.0
	for index in range(1,way.size()):
		var piece := way[index-1].distance_to(way[index])
		walked += piece
		if walked<behind: continue
		since += piece
		if since>=STEP_M or index==way.size()-1:
			result.append(way[index])
			since = 0.0
	return result

static func _length(path: PackedVector3Array) -> float:
	var total := 0.0
	for index in range(path.size()-1): total += path[index].distance_to(path[index+1])
	return total

## The first `metres` of `path`.
static func _prefix_m(path: PackedVector3Array, metres: float) -> PackedVector3Array:
	var length := _length(path)
	return FigureLightning.prefix(path,metres/length if length>0.0 else 0.0)

## `path` from `metres` along it to its end.
static func _suffix_m(path: PackedVector3Array, metres: float) -> PackedVector3Array:
	var result := PackedVector3Array()
	var walked := 0.0
	for index in range(path.size()-1):
		var piece := path[index].distance_to(path[index+1])
		if walked+piece>=metres:
			if result.is_empty(): result.append(path[index].lerp(path[index+1],clampf((metres-walked)/maxf(piece,0.0001),0.0,1.0)))
			result.append(path[index+1])
		walked += piece
	return result
