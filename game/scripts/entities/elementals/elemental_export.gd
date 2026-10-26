class_name ElementalExport
extends RefCounted
## What an elemental's export (its library.json) must hold for its fight to
## run from it alone (A4.8 boss rooms BR5, user 2026-10-25): where nothing is
## drawn and its pictures are not there, nothing else checks the data its
## fight reads (Codex 2026-10-25). Its runtime's numbers, a timing of whole
## beats for every clip and the clips its states, its hands and its element's
## attacks play, its layers, the hands' spots of every clip it shows them in,
## the poses its attacks strike on (phases) and its blow lets a hand go on
## (free_hand), its loops, its view's elevation, its texel and its glow. Pure
## data; the shown path keeps LookContract's checks.

## What its fight reads of its runtime.
const RUNTIME_KEYS: Array[String] = ["body_radius_m","body_height_m","footfall_weight","push_radius_m","depth_half_width_m","light_range_m","light_energy"]
## The clips its states play whatever its element (each may have its second
## phase's twin, ElementalActor.phased).
const STATE_CLIPS: Array[String] = ["idle","rest","assemble","turn_left","turn_right","glide_start","glide","glide_stop","hit","phase_change",
	"fall_apart","blow_l","blow_r","blow_catch_l","blow_catch_r","rush_start","rush","rush_stop","death","slam","throw"]
## A hand's own clips, by its side (ElementalHand).
const HAND_CLIPS: Array[String] = ["fist_fly_","fist_hit_","fist_pull_","hand_return_"]
## The body clips its fight reads the hands' spots of (ElementalHands.point):
## clip -> the layers read, ALL_LAYERS for each (a hand let go or caught may
## be either), and so in its second phase's twin where the export has one.
const ALL_LAYERS := "*"
const POINTED := {"slam":["hand_l","hand_r"],"throw":["hand_l"],"blow_l":[ALL_LAYERS],"blow_r":[ALL_LAYERS],"blow_catch_l":[ALL_LAYERS],"blow_catch_r":[ALL_LAYERS]}
## Its element's attacks' clips (ElementalArts; an element not built: none).
const ART_CLIPS := {"earth":["columns","shell"],"flame":["ember_rain","trail_start","trail","trail_stop"]}
## The phases its fight strikes on: clip -> its marked pose ranges
## (ElementalFight.on_pose), and its element's (ElementalArts.on_pose, shelled).
const PHASES := {"slam":["slam"],"throw":["throw"]}
const ART_PHASES := {"earth":{"columns":["heave"],"shell":["pull","hold","burst"]},"flame":{"ember_rain":["fling"]}}
## The blows that let a hand go (ElementalFight.on_pose: free_hand).
const FREE_HANDS: Array[String] = ["blow_l","blow_r"]
## A hand's spot: its ground point (x, z from the body) and its height.
const SPOT := 3
## Its glow's colour: red, green, blue.
const COLOUR := 3

## Whether the fight of an elemental of `element` can run from `data` alone.
static func fights_from(data: Dictionary, element: String) -> bool:
	var runtime: Variant = data.get("runtime")
	if not runtime is Dictionary or not RUNTIME_KEYS.all(func(key: String) -> bool: return _number((runtime as Dictionary).get(key))): return false
	for key: String in ["camera_elevation_deg","pixel_size"]:
		if not _number(data.get(key)): return false
	var glow: Variant = data.get("glow_colour")
	if not glow is Array or (glow as Array).size()!=COLOUR or not (glow as Array).all(func(part: Variant) -> bool: return _number(part)): return false
	for key: String in ["loop","phases","free_hand","hands_m"]:
		if not data.get(key) is Dictionary: return false
	var timing: Variant = data.get("timing_ms")
	if not timing is Dictionary or not _timed(timing): return false
	var layers: Variant = data.get("layers")
	if not layers is Dictionary or not (layers as Dictionary).get("names") is Array or ((layers as Dictionary).names as Array).is_empty(): return false
	var names: Array = (layers as Dictionary).names
	if not names.all(func(layer: Variant) -> bool: return layer is String and not (layer as String).is_empty()): return false
	var needed: Array = []
	needed.append_array(STATE_CLIPS)
	needed.append_array(ART_CLIPS.get(element,[]))
	if not needed.all(func(clip: Variant) -> bool: return (timing as Dictionary).has(clip)): return false
	var marked: Dictionary = PHASES.duplicate()
	marked.merge(ART_PHASES.get(element,{}))
	for clip: String in marked:
		if not _phased(data.phases,timing,clip,marked[clip]): return false
	for clip: String in FREE_HANDS:
		var free: Variant = (data.free_hand as Dictionary).get(clip)
		if not free is Dictionary or not (free as Dictionary).get("layer") in names: return false
		if not _pose((free as Dictionary).get("from_pose"),((timing as Dictionary)[clip] as Array).size()): return false
	var hands: Dictionary = data.hands_m
	for clip: String in POINTED:
		var read: Array = names if POINTED[clip]==[ALL_LAYERS] else POINTED[clip]
		for shown: String in [clip,ElementalActor.PHASE_TWO+clip]:
			if shown!=clip and not (timing as Dictionary).has(shown): continue
			if not _spots(hands,timing,shown,read): return false
	for layer: Variant in names:
		for stem: String in HAND_CLIPS:
			var clip := stem+str(layer).right(1)
			if not _spots(hands,timing,clip,[layer]): return false
	# Whatever else it names is whole too.
	for clip: Variant in hands:
		if not clip is String or not hands[clip] is Dictionary or not _spots(hands,timing,clip,(hands[clip] as Dictionary).keys()): return false
	return true

## Every clip a timing of beats above nothing.
static func _timed(timing: Dictionary) -> bool:
	for clip: Variant in timing:
		var beats: Variant = timing[clip]
		if not clip is String or not beats is Array or (beats as Array).is_empty(): return false
		if not (beats as Array).all(func(ms: Variant) -> bool: return _number(ms) and float(ms)>0.0): return false
	return true

## `clip`'s phases hold each of `markers` as a range of its poses (first, last).
static func _phased(phases: Dictionary, timing: Dictionary, clip: String, markers: Array) -> bool:
	if not phases.get(clip) is Dictionary or not timing.get(clip) is Array: return false
	var poses := (timing[clip] as Array).size()
	for marker: Variant in markers:
		var span: Variant = (phases[clip] as Dictionary).get(marker)
		if not span is Array or (span as Array).size()!=2 or not _pose(span[0],poses) or not _pose(span[1],poses) or int(span[0])>int(span[1]): return false
	return true

## A whole pose index below `poses`.
static func _pose(value: Variant, poses: int) -> bool:
	return _number(value) and float(value)==floorf(float(value)) and int(value)>=0 and int(value)<poses

## `clip` holds a spot for each of its poses for every one of `layers`.
static func _spots(hands: Dictionary, timing: Dictionary, clip: String, layers: Array) -> bool:
	if not hands.get(clip) is Dictionary or not timing.get(clip) is Array: return false
	var poses := (timing[clip] as Array).size()
	for layer: Variant in layers:
		var spots: Variant = (hands[clip] as Dictionary).get(layer)
		if not spots is Array or (spots as Array).size()!=poses: return false
		for spot: Variant in spots:
			if not spot is Array or (spot as Array).size()!=SPOT or not (spot as Array).all(func(part: Variant) -> bool: return _number(part)): return false
	return true

static func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))
