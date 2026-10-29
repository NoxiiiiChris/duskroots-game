class_name GlideWings
extends GlideShape
## The wings of rift energy on the figure's back, look "wings" (user
## 2026-10-24: wings of rift energy on the back; 2026-10-27: dragon wings,
## rift turquoise, a soft veil in their skin; built for the glide, kept for a
## later flight while the glide shows the umbrella). Each wing is a leading edge of
## lightning from the shoulder to the wrist and on to its tip, finger spars
## fanning back from the wrist, a scalloped trailing edge between their tips
## and back to the body, thin web bolts across its skin and a soft veil in
## each panel. They stand in the world behind the figure (the camera sees
## them from the side, the front or behind as it turns) and beat with the
## arms of the wings pose: the hands' lift over their clip's middle tips the
## wings about the shoulders. Opening, they unfurl from swept back: the
## leading edge first, then the spars, then the skin (user 2026-10-27).

## Where the wings leave the back: the shoulders' height and how far behind
## the figure's middle (m) and apart (each side, m); the wings' size (share).
const ROOT_M := 0.95
const BACK_M := 0.2
const SHOULDER_M := 0.1
const SPAN := 1.1
## A wing's joints (x out along the side, y up, z forward; m): its wrist
## from the shoulder, its finger tips from the wrist (the first the leading
## tip), and where its trailing edge meets the body from the shoulder.
const WRIST := Vector3(0.6,0.75,-0.25)
const TIPS: Array[Vector3] = [Vector3(0.65,0.6,-0.15),Vector3(0.8,0.05,-0.35),Vector3(0.6,-0.45,-0.4),Vector3(0.25,-0.7,-0.35)]
const HIP := Vector3(0.02,-0.35,-0.05)
## The trailing edge's scallops: their points between two tips and how far
## their middle is drawn in toward the wrist (share).
const SCALLOP_POINTS := 3
const SCALLOP_PULL := 0.28
## The beat: the hands' lift over their clip's middle tips the wings by
## FLAP_PER_M radians a metre (at most FLAP_MAX); without hands they beat
## by FLAP_IDLE over FLAP_S (s; the wings loop's length).
const FLAP_PER_M := 8.0
const FLAP_MAX := 0.35
const FLAP_IDLE := 0.2
const FLAP_S := 0.8
## Folded at the opening's start: swept back by FOLD_YAW (radians) and
## FOLD_SCALE as wide; unfurled at UNFURLED of the opening.
const FOLD_YAW := 1.2
const FOLD_SCALE := 0.45
const UNFURLED := 0.85
## Thin web bolts across the skin on a beat, each wing, between two spars
## from ALONG of them on.
const WEB_BOLTS := 4
const WEB_ALONG := Vector2(0.3,0.9)
## Widths (m, halo included) and brightness: leading edge, spars, trailing
## edge, web, veil (at the root and at the edge).
const LEAD_WIDTH := 0.16
const SPAR_WIDTH := 0.1
const EDGE_WIDTH := 0.07
const WEB_WIDTH := 0.04
const VEIL_ROOT := 0.06
const VEIL_WIDTH := 0.55
const LEAD_BRIGHT := 1.0
const SPAR_BRIGHT := 0.85
const EDGE_BRIGHT := 0.75
const WEB_BRIGHT := 0.5
const VEIL_BRIGHT := 0.5
## How much of their polylines' shape the lightning keeps.
const BONE_KEEP := 0.85
const EDGE_KEEP := 0.75
const WEB_KEEP := 0.5
## The opening's stages: the leading edge, the spars, the skin.
const LEAD_AT := Vector2(0.0,0.5)
const SPARS_AT := Vector2(0.25,0.75)
const SKIN_AT := Vector2(0.6,1.0)
## Its light sits over the shoulders, behind the back (m).
const LIGHT_UP_M := 0.35
const LIGHT_BACK_M := 0.2

func parts() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var spars := stage(share,SPARS_AT.x,SPARS_AT.y)
	var skin := stage(share,SKIN_AT.x,SKIN_AT.y)
	for flank: float in [-1.0,1.0]:
		var joints := _joints(flank)
		var shoulder: Vector3 = joints[0]
		var wrist: Vector3 = joints[1]
		var tips: Array[Vector3] = []
		for index in range(TIPS.size()): tips.append(joints[2+index])
		var hip: Vector3 = joints[joints.size()-1]
		result.append(part(PackedVector3Array([shoulder,wrist,tips[0]]),Part.BOLT,LEAD_WIDTH,LEAD_BRIGHT,stage(share,LEAD_AT.x,LEAD_AT.y),BONE_KEEP))
		for index in range(1,tips.size()):
			result.append(part(PackedVector3Array([wrist,tips[index]]),Part.BOLT,SPAR_WIDTH,SPAR_BRIGHT,spars,BONE_KEEP))
		if skin<=0.0: continue
		var edge_ends: Array[Vector3] = tips.duplicate()
		edge_ends.append(hip)
		for index in range(edge_ends.size()-1):
			var scallop := _scallop(edge_ends[index],edge_ends[index+1],wrist)
			result.append(part(scallop,Part.EDGE,EDGE_WIDTH,EDGE_BRIGHT,skin,EDGE_KEEP))
			var root := wrist if index<tips.size()-1 else shoulder.lerp(wrist,0.5)
			result.append(part(PackedVector3Array([root,root.lerp(scallop[scallop.size()>>1],0.5),scallop[scallop.size()>>1]]),Part.VEIL,VEIL_ROOT,VEIL_BRIGHT*skin,1.0,1.0,VEIL_WIDTH))
		for bolt in range(WEB_BOLTS):
			var first := random.randi_range(0,tips.size()-2)
			var from := wrist.lerp(tips[first],random.randf_range(WEB_ALONG.x,WEB_ALONG.y))
			var to := wrist.lerp(tips[first+1],random.randf_range(WEB_ALONG.x,WEB_ALONG.y))
			result.append(part(PackedVector3Array([from,to]),Part.WEB,WEB_WIDTH,WEB_BRIGHT*skin,1.0,WEB_KEEP))
	return result

func light_spot() -> Vector3:
	return at(0.0,ROOT_M+LIGHT_UP_M,-BACK_M-LIGHT_BACK_M)

## A wing's joints on side `flank` (-1, 1), posed: [shoulder, wrist, its
## tips..., hip], beaten about the shoulder and folded back while it opens.
func _joints(flank: float) -> Array[Vector3]:
	var shoulder := at(flank*SHOULDER_M,ROOT_M,-BACK_M)
	var wrist := shoulder+_out(WRIST,flank)
	var joints: Array[Vector3] = [shoulder,wrist]
	for tip: Vector3 in TIPS: joints.append(wrist+_out(tip,flank))
	joints.append(shoulder+_out(HIP,flank))
	var flap := clampf(lift*FLAP_PER_M,-FLAP_MAX,FLAP_MAX) if hands.size()>=2 else FLAP_IDLE*sin(TAU*age/FLAP_S)
	var unfurl := stage(share,0.0,UNFURLED)
	unfurl = unfurl*unfurl*(3.0-2.0*unfurl)
	for index in range(1,joints.size()):
		var reach := (joints[index]-shoulder).rotated(forward,-flank*flap)
		reach = reach.rotated(up,-flank*FOLD_YAW*(1.0-unfurl))*lerpf(FOLD_SCALE,1.0,unfurl)
		joints[index] = shoulder+reach
	return joints

## A joint's offset `joint` (x out, y up, z forward) on side `flank`, sized.
func _out(joint: Vector3, flank: float) -> Vector3:
	return at(flank*joint.x,joint.y,joint.z)*SPAN

## The trailing edge from `from` to `to`, its middle drawn in toward `wrist`.
func _scallop(from: Vector3, to: Vector3, wrist: Vector3) -> PackedVector3Array:
	var points := PackedVector3Array([from])
	var pull := wrist-from.lerp(to,0.5)
	for point in range(1,SCALLOP_POINTS+1):
		var u := float(point)/float(SCALLOP_POINTS+1)
		points.append(from.lerp(to,u)+pull*SCALLOP_PULL*sin(PI*u))
	points.append(to)
	return points
