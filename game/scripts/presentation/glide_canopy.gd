class_name GlideCanopy
extends GlideShape
## The glide's umbrella of glowing rift threads, look "threads" (user
## 2026-10-24: an umbrella of rift threads over the figure; 2026-10-27: a
## dome with ribs, rift turquoise, a soft veil; picked as the glide's look,
## the wings kept for a later flight). RIBS lightning ribs arch
## from a crown over the head down to a scalloped rim; from each rib's end a
## thin thread runs down to the nearer hand (the threads pose holds the
## hands out beside the head). The dome stands over the hands' middle and
## sways with them, tips its leading edge down into the glide, breathes, and
## its rim flutters, more on its trailing side. Opening, the threads shoot
## up from the hands first, the ribs spread from the crown and the rim and
## its veil follow (user 2026-10-27: it grows in beats).

## The ribs and the points along each.
const RIBS := 8
const RIB_POINTS := 6
## The dome: its rim's radius and height over the hands, the crown's height
## over the rim (m); a scallop's middle sags this far under the rim (m) and
## comes in by this share of the radius.
const RADIUS_M := 1.0
const RIM_OVER_HANDS_M := 1.15
const DOME_M := 0.6
const SCALLOP_POINTS := 3
const SAG_M := 0.14
const SCALLOP_IN := 0.06
## Without hand anchors the hands' middle stands this high (m) and each
## hand this share of the radius out to its side.
const HANDS_M := 0.95
const HANDS_OUT := 0.3
## Its leading edge tips down into the glide by TILT (radians).
const TILT := 0.17
## Its life: the radius breathes by BREATH (share) over BREATH_S (s), the
## crown bobs by CROWN_BOB_M; the rim flutters by FLUTTER_M (m) in a wave
## round it over FLUTTER_S (s), on its leading side by FLUTTER_LEAD of that.
const BREATH := 0.05
const BREATH_S := 1.6
const CROWN_BOB_M := 0.04
const FLUTTER_M := 0.06
const FLUTTER_S := 0.8
const FLUTTER_WAVES := 2.0
const FLUTTER_LEAD := 0.4
## Widths (m, halo included) and brightness of ribs, rim, threads and veil
## (the veil's at the crown and at the rim).
const RIB_WIDTH := 0.14
const RIM_WIDTH := 0.1
const THREAD_WIDTH := 0.045
const VEIL_TOP := 0.04
const VEIL_WIDTH := 0.36
const RIB_BRIGHT := 1.0
const RIM_BRIGHT := 0.9
const THREAD_BRIGHT := 0.6
const VEIL_BRIGHT := 0.4
## How much of their polylines' shape the lightning keeps.
const RIB_KEEP := 0.8
const RIM_KEEP := 0.75
const THREAD_KEEP := 0.9
## The opening's stages (shares of it): the threads, the ribs, the rim and
## the veil, and the radius it opens from (share) until RADIUS_OPEN.
const THREADS_AT := Vector2(0.0,0.5)
const RIBS_AT := Vector2(0.2,0.7)
const RIM_AT := Vector2(0.5,1.0)
const VEIL_AT := Vector2(0.6,1.0)
const RADIUS_FROM := 0.35
const RADIUS_OPEN := 0.85
## Its light sits this share of the way from the hands up to the rim.
const LIGHT_SHARE := 0.5

func parts() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var hub := _hub()
	var radius := RADIUS_M*lerpf(RADIUS_FROM,1.0,stage(share,0.0,RADIUS_OPEN))*(1.0+BREATH*sin(TAU*age/BREATH_S))
	var crown := DOME_M+CROWN_BOB_M*sin(TAU*age/BREATH_S+1.0)
	var step := TAU/float(RIBS)
	var ends: Array[Vector3] = []
	for rib in range(RIBS):
		var angle := step*float(rib)
		var line := PackedVector3Array()
		for point in range(RIB_POINTS):
			line.append(_dome(hub,angle,float(point)/float(RIB_POINTS-1),radius,crown))
		ends.append(line[line.size()-1])
		result.append(part(line,Part.BOLT,RIB_WIDTH,RIB_BRIGHT,stage(share,RIBS_AT.x,RIBS_AT.y),RIB_KEEP))
		var hand := hand_near(line[line.size()-1],hub-up*RIM_OVER_HANDS_M+side*radius*HANDS_OUT*signf(sin(angle)))
		result.append(part(PackedVector3Array([hand,line[line.size()-1]]),Part.THREAD,THREAD_WIDTH,THREAD_BRIGHT,stage(share,THREADS_AT.x,THREADS_AT.y),THREAD_KEEP))
	for rib in range(RIBS):
		var angle := step*float(rib)
		var scallop := PackedVector3Array([ends[rib]])
		for point in range(1,SCALLOP_POINTS+1):
			var u := float(point)/float(SCALLOP_POINTS+1)
			scallop.append(_rim(hub,angle+step*u,radius*(1.0-SCALLOP_IN*sin(PI*u)),SAG_M*sin(PI*u)))
		scallop.append(ends[(rib+1)%RIBS])
		result.append(part(scallop,Part.EDGE,RIM_WIDTH,RIM_BRIGHT,stage(share,RIM_AT.x,RIM_AT.y),RIM_KEEP))
		var veil := stage(share,VEIL_AT.x,VEIL_AT.y)
		if veil>0.0:
			var middle := angle+step*0.5
			var meridian := PackedVector3Array()
			for point in range(RIB_POINTS):
				meridian.append(_dome(hub,middle,float(point)/float(RIB_POINTS-1),radius*(1.0-SCALLOP_IN),crown))
			meridian[meridian.size()-1] = scallop[scallop.size()>>1]
			result.append(part(meridian,Part.VEIL,VEIL_TOP,VEIL_BRIGHT*veil,1.0,1.0,VEIL_WIDTH))
	return result

func light_spot() -> Vector3:
	return _hub()-up*RIM_OVER_HANDS_M*(1.0-LIGHT_SHARE)

## The rim's middle: over the hands' middle.
func _hub() -> Vector3:
	return hands_middle(HANDS_M)+up*RIM_OVER_HANDS_M

## A point of the dome round `hub` at `angle` round it (0: ahead) and
## `along` a rib (0 the crown, 1 the rim), tipped and fluttering.
func _dome(hub: Vector3, angle: float, along: float, radius: float, crown: float) -> Vector3:
	var round_way := forward*cos(angle)+side*sin(angle)
	var point := round_way*radius*sin(along*PI*0.5)+up*crown*cos(along*PI*0.5)
	point += up*_flutter(angle)*along*along
	return hub+point.rotated(side,-TILT)

## A point of the rim between two ribs: at `angle`, `radius` out, `sag` m
## under the rim.
func _rim(hub: Vector3, angle: float, radius: float, sag: float) -> Vector3:
	var round_way := forward*cos(angle)+side*sin(angle)
	var point := round_way*radius+up*(_flutter(angle)-sag)
	return hub+point.rotated(side,-TILT)

## The rim's flutter at `angle` (m): a wave running round it, its leading
## side calmer than its trailing one.
func _flutter(angle: float) -> float:
	var trailing := 0.5-0.5*cos(angle)
	return FLUTTER_M*lerpf(FLUTTER_LEAD,1.0,trailing)*sin(TAU*age/FLUTTER_S+angle*FLUTTER_WAVES)
