class_name LookContract
extends RefCounted
## The contract of the creature look part (Documentation/plan/
## creature-architecture.md section 6; Codex's read p and the user's
## decisions of 2026-10-16): what a creature export says about its look, what
## a library build returns, and the rules every kind's look keeps.
##
## - **Channels.** A look shows named channels: the body, layers, effects
##   (ROLES). Each has its canvas, its pivot and its ground: its own frames
##   (OWN_GROUND), or ground sets the owner loads and holds, swapped only at
##   `CreatureLook.present` (never while loading or building). A channel a
##   profile wants and the export does not name is missing, said so, never
##   an error that stops the body.
## - **Poses.** A clip's pose in one direction is a frame of its own, an
##   explicit empty pose (nothing drawn), the pose of another clip
##   (`source`: the fox's enter/loop split as data, the frame shared), and
##   may carry its old effect coordinates (`effect_origin`: the strip texel
##   its canvas began on, so a repacked fire flickers bit-identically, user
##   2026-10-16).
## - **Load result.** One backend for a whole load job (FRAMES or SHEETS),
##   chosen before anything is loaded and never switched while building: a
##   page that is missing or a cell that does not fit fails the build, it
##   does not fall back to frames loaded on the main thread.
## - **Style and materials** (CreatureLookStyle, CreatureLookProfile): a
##   creature's instance values are its own and are applied whole on a
##   change; materials are never shared between individuals; a frame read
##   from a sheet is bound only to a chain whose every pass reads it.
##
## A library.json without channels (every export of today) is one body
## channel of its frame_size, pivot and clips: `channels_of`. One with
## channels names the contract's version (SCHEMA_KEY); another version is
## refused, never read in part.
##
## Not yet expressed (for the packages that need them; Codex, read q):
## content identity of an export, ownership units and page dependencies,
## and the streaming transitions of several owners.

const SCHEMA := 1
const BODY := "body"
const LAYER := "layer"
const FX := "fx"
const ROLES: Array[String] = [BODY,LAYER,FX]
const OWN_GROUND := "own"
## A pose entry's keys (library.json channels.<name>.poses.<clip>.<direction>[i]).
const EMPTY := "empty"
const SOURCE := "source"
const FRAME := "frame"
const EFFECT_ORIGIN := "effect_origin"
## A library.json's key for the version of this contract its channels follow.
const SCHEMA_KEY := "look_schema"
## A channel drawn without frames (fire cards: procedural quads): it names no poses.
const PROCEDURAL := "procedural"

## A clip split into its parts (library.json phases.<clip>.enter and .loop,
## the fox's rest clips): <clip>_enter plays once, <clip>_loop loops.
const PHASE_ENTER := "enter"
const PHASE_LOOP := "loop"
enum Backend {FRAMES,SHEETS}
enum Pose {FRAME,EMPTY,SOURCE,INVALID}

## The channels of a library: its own `channels` (schema SCHEMA), or the one
## body channel of a library of today, its poses the single frames under `root`.
static func channels_of(root: String, data: Dictionary) -> Array[Dictionary]:
	var channels: Array[Dictionary] = []
	if data.get("channels") is Array:
		for channel: Variant in data.channels:
			if channel is Dictionary: channels.append(channel)
		return channels
	if not data.get("timing_ms") is Dictionary or not data.get("directions") is Array or not data.get("frame_size") is Array: return channels
	var poses := {}
	var parts := parts_of(data)
	for part: String in parts:
		var clip: String = parts[part].clip
		var by_direction := {}
		for direction: Variant in data.directions:
			by_direction[str(direction)] = (parts[part].frames as Array).map(func(i: int) -> String: return root+clip+"/"+str(direction)+"/frame_%02d.png" % i)
		poses[part] = by_direction
	channels.append({"name":BODY,"role":BODY,"canvas":data.frame_size,"pivot":data.get("pivot",[0,0]),
		"pivot_by_direction":data.get("pivot_by_direction",{}),"ground":OWN_GROUND,"poses":poses})
	return channels

## The animations a library of today plays, by name: each clip whole, or a
## clip split by its phases into `<clip>_enter` (once) and `<clip>_loop`
## (looping): {"clip", "frames" (its source frames), "loop"}. A split whose
## frames are not whole indices of its clip's frames is left out here and
## refused by `part_errors`.
static func parts_of(data: Dictionary) -> Dictionary:
	var parts := {}
	var timing: Dictionary = data.get("timing_ms",{}) if data.get("timing_ms") is Dictionary else {}
	var phases: Dictionary = data.get("phases",{}) if data.get("phases") is Dictionary else {}
	var loops: Dictionary = data.get("loop",{}) if data.get("loop") is Dictionary else {}
	for clip: String in timing:
		if not timing[clip] is Array: continue
		var count := (timing[clip] as Array).size()
		var phase: Variant = phases.get(clip)
		if phase is Dictionary and (phase as Dictionary).has(PHASE_ENTER) and (phase as Dictionary).has(PHASE_LOOP):
			for key: String in [PHASE_ENTER,PHASE_LOOP]:
				var frames := _indices(phase[key],count)
				if not frames.is_empty(): parts[clip+"_"+key] = {"clip":clip,"frames":frames,"loop":key==PHASE_LOOP}
		else: parts[clip] = {"clip":clip,"frames":range(count),"loop":bool(loops.get(clip,true))}
	return parts

## Everything wrong with a library's split clips (empty: they hold).
static func part_errors(data: Dictionary) -> PackedStringArray:
	var errors := PackedStringArray()
	var timing: Dictionary = data.get("timing_ms",{}) if data.get("timing_ms") is Dictionary else {}
	var phases: Dictionary = data.get("phases",{}) if data.get("phases") is Dictionary else {}
	for clip: String in phases:
		var phase: Variant = phases[clip]
		if not (phase is Dictionary and (phase as Dictionary).has(PHASE_ENTER) and (phase as Dictionary).has(PHASE_LOOP)): continue
		var count := (timing[clip] as Array).size() if timing.get(clip) is Array else 0
		for key: String in [PHASE_ENTER,PHASE_LOOP]:
			if _indices(phase[key],count).is_empty(): errors.append("%s: its %s frames %s are no frames of its %d" % [clip,key,str(phase[key]),count])
	return errors

## Part -> [clip, its source frames] (what a kind reads a part's source frame by).
static func frame_maps(data: Dictionary) -> Dictionary:
	var maps := {}
	var parts := parts_of(data)
	for part: String in parts: maps[part] = [parts[part].clip,parts[part].frames]
	return maps

## `value` as whole frame indices below `count`; empty when any is not one.
static func _indices(value: Variant, count: int) -> Array:
	if not value is Array or (value as Array).is_empty(): return []
	var frames := []
	for entry: Variant in value:
		if not (entry is int or entry is float) or float(entry)!=floorf(float(entry)) or int(entry)<0 or int(entry)>=count: return []
		frames.append(int(entry))
	return frames

## The channel named `channel_name` ({} when the export has none: missing).
static func channel(channels: Array[Dictionary], channel_name: String) -> Dictionary:
	for entry: Dictionary in channels:
		if str(entry.get("name",""))==channel_name: return entry
	return {}

## What a pose entry is.
static func pose_kind(entry: Variant) -> Pose:
	if entry is String: return Pose.FRAME if not (entry as String).is_empty() else Pose.INVALID
	if not entry is Dictionary: return Pose.INVALID
	if bool(entry.get(EMPTY,false)): return Pose.EMPTY
	if entry.has(SOURCE): return Pose.SOURCE if _source_shape(entry[SOURCE]) else Pose.INVALID
	if entry.get(FRAME) is String and not str(entry[FRAME]).is_empty(): return Pose.FRAME
	return Pose.INVALID

## The frame path of a FRAME entry ("" for any other).
static func pose_path(entry: Variant) -> String:
	if entry is String: return entry
	return str(entry.get(FRAME,"")) if entry is Dictionary and pose_kind(entry)==Pose.FRAME else ""

## [clip, direction, pose] a SOURCE entry plays (its direction defaults to `direction`).
static func pose_source(entry: Variant, direction: String) -> Array:
	var source: Array = entry[SOURCE]
	return [str(source[0]),direction,int(source[1])] if source.size()==2 else [str(source[0]),str(source[1]),int(source[2])]

## The old effect coordinates a pose carries (null: none).
static func effect_origin(entry: Variant) -> Variant:
	if not entry is Dictionary or not entry.get(EFFECT_ORIGIN) is Array or (entry[EFFECT_ORIGIN] as Array).size()!=2: return null
	return Vector2i(int(entry[EFFECT_ORIGIN][0]),int(entry[EFFECT_ORIGIN][1]))

static func _source_shape(source: Variant) -> bool:
	if not source is Array or not (source.size()==2 or source.size()==3): return false
	return str(source[0])!="" and (source.back() is int or source.back() is float) and int(source.back())>=0

## Everything wrong with the channels of `data` (empty: they hold): another
## contract version, then `channel_errors`.
static func library_errors(channels: Array[Dictionary], data: Dictionary) -> PackedStringArray:
	if data.has("channels") and int(data.get(SCHEMA_KEY,0))!=SCHEMA:
		return PackedStringArray(["channels of contract version %s, not %d" % [str(data.get(SCHEMA_KEY)),SCHEMA]])
	var errors := channel_errors(channels)
	if not data.has("channels"): errors.append_array(part_errors(data))
	return errors

## Everything wrong with `channels` (empty: it holds): roles, canvas, pivot,
## ground, pose entries, a source that names no frame or names another source.
static func channel_errors(channels: Array[Dictionary]) -> PackedStringArray:
	var errors := PackedStringArray()
	var names := {}
	for entry: Dictionary in channels:
		var label := str(entry.get("name",""))
		if label.is_empty() or names.has(label): errors.append("a channel without a name of its own")
		names[label] = true
		if not ROLES.has(str(entry.get("role",""))): errors.append("%s: role %s is none of %s" % [label,str(entry.get("role","")),str(ROLES)])
		var procedural := bool(entry.get(PROCEDURAL,false))
		if not procedural and (not _pair(entry.get("canvas")) or int(entry.canvas[0])<=0 or int(entry.canvas[1])<=0): errors.append("%s: no canvas" % label)
		if not procedural and not _pair(entry.get("pivot")): errors.append("%s: no pivot" % label)
		var ground: Variant = entry.get("ground",OWN_GROUND)
		if not (ground==OWN_GROUND or ground is Array): errors.append("%s: ground is neither its own nor a list of sets" % label)
		if bool(entry.get(PROCEDURAL,false)):
			if entry.has("poses"): errors.append("%s: a procedural channel names no poses" % label)
			continue
		if not entry.get("poses") is Dictionary:
			errors.append("%s: no poses" % label)
			continue
		var poses: Dictionary = entry.poses
		for clip: String in poses:
			if not poses[clip] is Dictionary:
				errors.append("%s/%s: no directions" % [label,clip])
				continue
			for direction: String in poses[clip]:
				var row: Variant = poses[clip][direction]
				if not row is Array or (row as Array).is_empty():
					errors.append("%s/%s/%s: no poses (an empty pose is said so)" % [label,clip,direction])
					continue
				for index in range(row.size()):
					var pose: Variant = row[index]
					var at := "%s/%s/%s/%d" % [label,clip,direction,index]
					match pose_kind(pose):
						Pose.INVALID: errors.append(at+": not a frame, an empty pose or a source")
						Pose.SOURCE:
							var source := pose_source(pose,direction)
							var target: Variant = poses.get(source[0],{}).get(source[1])
							if not target is Array or int(source[2])>=(target as Array).size(): errors.append(at+": its source names no pose")
							elif pose_kind(target[int(source[2])])==Pose.SOURCE: errors.append(at+": its source is a source itself")
					if pose is Dictionary and pose.has(EFFECT_ORIGIN) and effect_origin(pose)==null: errors.append(at+": effect_origin is not a texel")
	return errors

static func _pair(value: Variant) -> bool:
	return value is Array and (value as Array).size()==2

## The backend of one load job, chosen before anything is loaded: SHEETS only
## when the export has its table (CreatureSheets: switched on, a reading kind,
## its own table) and every page it names exists; else FRAMES.
static func backend(root: String, data: Dictionary) -> Backend:
	var sheet := CreatureSheets.table(root,data)
	if sheet.is_empty(): return Backend.FRAMES
	var paths := CreatureSheets.page_paths(root,sheet)
	if paths.is_empty(): return Backend.FRAMES
	for path: String in paths:
		if path.is_empty() or not ResourceLoader.exists(path): return Backend.FRAMES
	return Backend.SHEETS

## The frames the channels of `data` are drawn from, each once (the load
## job's paths for an export with channels).
static func frame_paths(channels: Array[Dictionary]) -> PackedStringArray:
	var paths := PackedStringArray()
	var seen := {}
	for channel: Dictionary in channels:
		if not channel.get("poses") is Dictionary: continue
		for clip: String in channel.poses:
			for direction: String in channel.poses[clip]:
				for entry: Variant in channel.poses[clip][direction]:
					var path := pose_path(entry)
					if not path.is_empty() and not seen.has(path):
						seen[path] = true
						paths.append(path)
	return paths

## A load result (CreatureLibraryBuilder.build_library): the library's data, its
## SpriteFrames (null: failed), the seconds a clip lasts, its channels, the
## backend it was built with and why it failed.
static func load_result(data: Dictionary, frames: SpriteFrames, cycle_seconds: Dictionary, channels: Array[Dictionary], with_backend: Backend, errors: PackedStringArray) -> Dictionary:
	return {"data":data,"frames":frames,"cycle_seconds":cycle_seconds,"channels":channels,"backend":with_backend,"errors":errors,"frame_maps":frame_maps(data)}

## Whether a load result can be shown.
static func loaded(result: Dictionary) -> bool:
	return result.get("frames") is SpriteFrames and (result.get("errors",PackedStringArray()) as PackedStringArray).is_empty()

## Everything wrong with a material chain that is to show a sheet's frame:
## a pass whose shader does not read through dr_frame_texel (it would draw
## nothing, or a square for the twin). Empty: it may be bound.
static func chain_errors(head: Material) -> PackedStringArray:
	var errors := PackedStringArray()
	var material := head
	var depth := 0
	while material!=null and depth<GeneratedLooks.PASS_LIMIT:
		var shader_material := material as ShaderMaterial
		if shader_material==null or not FrameReader.reads(shader_material.shader):
			errors.append("pass %d does not read through dr_frame_texel" % depth)
		material = material.next_pass
		depth += 1
	if head==null: errors.append("no material")
	return errors
