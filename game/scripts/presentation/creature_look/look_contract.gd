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
## refused, never read in part. A layered export of cropped strips (the
## Elementals and the Ancients, `layout` LAYERED_STRIPS; packages 6 and 7)
## is read as its channels as it stands: the body, its effects in their
## default ground set and one layer channel per part, each pose a cell of its
## clip's strip (until the strips are repacked, the user 2026-10-20).
##
## - **Load units.** A library loads, lives and goes as units: its root (the
##   base: every channel, the effects in their default ground set) and, for
##   a layered export with further ground sets (an Ancient's), one unit a set
##   (`set_key`: the effects channel in that set alone), each a key of its own
##   in CreatureLibraries, built by the one builder and checked like every
##   library (Codex, read 13.4.3). A set's unit names only its own strips.
##
## Not yet expressed (for the packages that need them; Codex, read q):
## content identity of an export and page dependencies.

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
## A cell of a strip: its strip's path and [x, frame_x, frame_y, w, h] (the
## cell's left in the strip, where it lies on the canvas, its size).
const STRIP := "strip"
const CELL := "cell"
## A layered export of cropped strips (library.json `layout`, schema_version).
const LAYERED_STRIPS := "layered_strips"
const LAYERED_SCHEMA := 3
## A layered export that holds only coded pages (tools/blender_pixel/coded_sheets.py), in load units
## (`load_units`): a clip lies in one unit, the base or a `group:` one that loads when it is wanted; no strips.
const CODED_PAGES := "coded_pages"
## A library.json's key for the version of this contract its channels follow.
const SCHEMA_KEY := "look_schema"
## The part name of a further ground set's unit (set_key).
const SET_PART := "set:"
## A packed layered version's library.json key: the source version's folder
## its strips lie in (package 7c; the pages' source and its frames where its
## pages are not read).
const STRIPS_KEY := "strips"
## A channel drawn without frames (fire cards: procedural quads): it names no poses.
const PROCEDURAL := "procedural"

## A clip split into its parts (library.json phases.<clip>.enter and .loop,
## the fox's rest clips): <clip>_enter plays once, <clip>_loop loops.
const PHASE_ENTER := "enter"
const PHASE_LOOP := "loop"
enum Backend {FRAMES,SHEETS}
enum Pose {FRAME,EMPTY,SOURCE,CELL,INVALID}

## The channels of a library: its own `channels` (schema SCHEMA), a layered
## export's (`layered_channels`), or the one body channel of a library of
## today, its poses the single frames under `root`. A ground set's unit key
## (`set_key`) has its effects channel in that set alone.
static func channels_of(root: String, data: Dictionary) -> Array[Dictionary]:
	if coded(data): return _coded_channels(root,data)
	var channels: Array[Dictionary] = []
	var ground := set_of_key(root)
	if not ground.is_empty():
		var effects := _fx_channel(CreatureLibraries.root_of(root),data,ground) if layered(data) else {}
		if not effects.is_empty(): channels.append(effects)
		return channels
	if data.get("channels") is Array:
		for channel: Variant in data.channels:
			if channel is Dictionary: channels.append(channel)
		return channels
	if layered(data): return layered_channels(root,data)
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

## Whether `data` is a layered export of cropped strips this contract reads, or of coded pages cut from them.
static func layered(data: Dictionary) -> bool:
	return (str(data.get("layout",""))==LAYERED_STRIPS or coded(data)) and int(data.get("schema_version",0))==LAYERED_SCHEMA

## Whether `data` holds only coded pages in load units.
static func coded(data: Dictionary) -> bool:
	return str(data.get("layout",""))==CODED_PAGES and data.get("load_units") is Dictionary and int(data.get("schema_version",0))==LAYERED_SCHEMA

## The unit of a key: "" for a base, else the part after its root ("set:stone", "group:fight").
static func unit_of_key(key: String) -> String:
	var folder := CreatureLibraries.root_of(key)
	return key.trim_prefix(folder+CreatureLibraries.PART) if key.length()>folder.length() else ""

## A coded export's channels in one unit: its clips' body and effects (a group's or the base's), a further ground
## set's effects alone. The poses name strips only as the tables' keys: their texels lie on the unit's pages.
static func _coded_channels(key: String, data: Dictionary) -> Array[Dictionary]:
	var folder := CreatureLibraries.root_of(key)
	var channels: Array[Dictionary] = []
	var unit := unit_of_key(key)
	var units: Dictionary = data.load_units.get("clips",{})
	if unit.begins_with(SET_PART):
		var ground := unit.trim_prefix(SET_PART)
		var effects := _fx_channel(folder,data,ground)
		if not effects.is_empty():
			var poses: Dictionary = effects.poses
			for clip: String in poses.keys():
				if not (data.fx.clips[clip].get("frames",{}) as Dictionary).has(ground): poses.erase(clip)
			channels.append(effects)
		return channels
	for channel: Dictionary in layered_channels(folder,data):
		var poses: Dictionary = channel.poses
		for clip: String in poses.keys():
			if str(units.get(clip,""))!=unit: poses.erase(clip)
		channels.append(channel)
	return channels

## A layered export's channels, read as AncientLook built them (before
## package 7): the body (frame_size, pivot), its effects (_fx_channel in the
## default ground set) and one layer channel per `layers.names` (frame_size,
## pivot, only the clips and directions that show it); each pose a cell of
## its clip's strip, an empty cell an explicit empty pose.
static func layered_channels(root: String, data: Dictionary) -> Array[Dictionary]:
	var channels: Array[Dictionary] = []
	if not (data.get("body") is Dictionary and data.get("directions") is Array and _pair(data.get("frame_size")) and _pair(data.get("pivot"))): return channels
	var directions: Array = data.directions
	var strips := strips_of(root,data)
	var body := {}
	for clip: String in data.body: body[clip] = _strip_poses(data.body[clip],directions,strips+clip+"/",true)
	channels.append({"name":BODY,"role":BODY,"canvas":data.frame_size,"pivot":data.pivot,"ground":OWN_GROUND,"poses":body})
	var fx: Variant = data.get("fx")
	var effects := _fx_channel(root,data,str(fx.get("default_ground","")) if fx is Dictionary else "")
	if not effects.is_empty(): channels.append(effects)
	var layers: Variant = data.get("layers")
	if layers is Dictionary and (layers as Dictionary).get("names") is Array and layers.get("frames") is Dictionary:
		for layer: Variant in layers.names:
			var poses := {}
			for clip: String in layers.frames:
				var cells: Variant = layers.frames[clip].get(str(layer)) if layers.frames[clip] is Dictionary else null
				if cells is Dictionary: poses[clip] = _strip_poses(cells,(cells as Dictionary).keys(),strips+"layers/"+str(layer)+"/"+clip+"/",false)
			channels.append({"name":str(layer),"role":LAYER,"canvas":data.frame_size,"pivot":data.pivot,"ground":OWN_GROUND,"poses":poses})
	return channels

## A layered export's effects channel in the ground set `ground`: each
## clip's strip in that set, or in its own key where it tears none ({}: the
## export has no effects).
static func _fx_channel(root: String, data: Dictionary, ground: String) -> Dictionary:
	var fx: Variant = data.get("fx")
	if not (fx is Dictionary and (fx as Dictionary).get("clips") is Dictionary and _pair(fx.get("canvas_size")) and _pair(fx.get("offset"))
			and data.get("directions") is Array and _pair(data.get("pivot"))): return {}
	var effects := {}
	for clip: String in fx.clips:
		var sets: Dictionary = fx.clips[clip].get("frames",{}) if fx.clips[clip] is Dictionary else {}
		if sets.is_empty(): continue
		var key: String = ground if sets.has(ground) else str(sets.keys()[0])
		effects[clip] = _strip_poses(sets[key],data.directions,strips_of(root,data)+"fx/"+clip+"/"+key+"/",true)
	return {"name":FX,"role":FX,"canvas":fx.canvas_size,"pivot":[float(data.pivot[0])+float(fx.offset[0]),float(data.pivot[1])+float(fx.offset[1])],
		"ground":OWN_GROUND,"poses":effects}

## The folder a layered export's strips lie in: its own (`root`), or the
## source version's a packed version names (STRIPS_KEY, a res:// folder).
static func strips_of(root: String, data: Dictionary) -> String:
	var strips: Variant = data.get(STRIPS_KEY)
	return str(strips) if strips is String and str(strips).begins_with("res://") and str(strips).ends_with("/") else root

## The key of the unit of `root`'s further ground set `ground`: it loads,
## lives and goes on its own (the user, 2026-10-15: only the sets of the
## biomes round the figure; Gaiathyr's five sets are 489.3 MB each, the figure
## wears one at a time).
static func set_key(root: String, ground: String) -> String:
	return CreatureLibraries.part(root,SET_PART+ground)

## The ground set a key's unit holds ("" for a base, or any other key).
static func set_of_key(key: String) -> String:
	var prefix := CreatureLibraries.root_of(key)+CreatureLibraries.PART+SET_PART
	return key.trim_prefix(prefix) if key.begins_with(prefix) else ""

## The channel a unit's load result shows first (its `frames`): a base's
## body, a ground set's effects.
static func unit_channel(key: String) -> String:
	return BODY if set_of_key(key).is_empty() else FX

## A clip's poses by direction from its strips' cells (null: an empty pose),
## each with its old effect coordinates: the strip texel its canvas began on
## (x - at_x, -at_y), so a fire counts the texels it counted on the strip
## (6.6.1, 13.2 package 7b). A direction it must have (`required`: the body's
## and the effects' every direction) and does not is a row of no poses, which
## the channel check refuses: a missing clip fails closed (a layer shows only
## some directions).
static func _strip_poses(cells: Variant, directions: Array, prefix: String, required: bool) -> Dictionary:
	var by_direction := {}
	for direction: Variant in directions:
		var row: Variant = cells.get(str(direction)) if cells is Dictionary else null
		if not row is Array:
			if required: by_direction[str(direction)] = []
			continue
		var path := prefix+str(direction)+".png"
		by_direction[str(direction)] = (row as Array).map(func(cell: Variant) -> Dictionary: return {EMPTY:true} if cell==null else {STRIP:path,CELL:cell,
			EFFECT_ORIGIN:[int(cell[0])-int(cell[1]),-int(cell[2])] if cell is Array and (cell as Array).size()==5 else null})
	return by_direction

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
	if entry.has(STRIP): return Pose.CELL if _cell_shape(entry) else Pose.INVALID
	if entry.get(FRAME) is String and not str(entry[FRAME]).is_empty(): return Pose.FRAME
	return Pose.INVALID

## The file of a FRAME entry, or a CELL entry's strip ("" for any other).
static func pose_path(entry: Variant) -> String:
	if entry is String: return entry
	if not entry is Dictionary: return ""
	match pose_kind(entry):
		Pose.FRAME: return str(entry[FRAME])
		Pose.CELL: return str(entry[STRIP])
	return ""

## A CELL entry's region in its strip and where it lies on the canvas.
static func cell_region(entry: Dictionary) -> Rect2:
	var cell: Array = entry[CELL]
	return Rect2(float(cell[0]),0.0,float(cell[3]),float(cell[4]))

static func cell_at(entry: Dictionary) -> Vector2:
	var cell: Array = entry[CELL]
	return Vector2(float(cell[1]),float(cell[2]))

static func _cell_shape(entry: Dictionary) -> bool:
	var cell: Variant = entry.get(CELL)
	if not (entry[STRIP] is String and not str(entry[STRIP]).is_empty() and cell is Array and (cell as Array).size()==5): return false
	for value: Variant in cell:
		if not (value is int or value is float) or float(value)<0.0 or float(value)!=floorf(float(value)): return false
	return float(cell[3])>0.0 and float(cell[4])>0.0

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
	if str(data.get("layout",""))==LAYERED_STRIPS and not layered(data):
		return PackedStringArray(["layered strips of schema %s, not %d" % [str(data.get("schema_version")),LAYERED_SCHEMA]])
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
						Pose.INVALID: errors.append(at+": not a frame, an empty pose, a source or a strip's cell")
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
## when the export has its table (CreatureSheets: switched on, released with
## this very table and library, or on trial, its own table) and every page it
## names exists; else FRAMES. The job keeps it whatever is switched or
## released while it loads.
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

## A load result (CreatureLibraryBuilder.build_library): the library's data, the
## SpriteFrames of its unit's first channel (unit_channel; null: failed), the
## seconds a clip lasts, its channels, the backend it was built with and why
## it failed.
static func load_result(data: Dictionary, frames: SpriteFrames, cycle_seconds: Dictionary, channels: Array[Dictionary], with_backend: Backend, errors: PackedStringArray) -> Dictionary:
	return {"data":data,"frames":frames,"cycle_seconds":cycle_seconds,"channels":channels,"backend":with_backend,"errors":errors,"frame_maps":frame_maps(data)}

## Whether a load result can be shown.
static func loaded(result: Dictionary) -> bool:
	return result.get("frames") is SpriteFrames and (result.get("errors",PackedStringArray()) as PackedStringArray).is_empty()

## Whether this host draws anything: false on a dedicated server and in a
## headless run. Where nothing is drawn a creature whose frames are not there
## fights unseen from its export's data (A4.8 boss rooms BR5, user
## 2026-10-25); where something is drawn one that cannot be shown stays away
## (no foe that fights unseen).
static func draws() -> bool:
	return not OS.has_feature("dedicated_server") and DisplayServer.get_name()!="headless"

## Whether the load result of `root` failed for its pictures alone: its
## library.json is there and its metadata holds (library_errors), only
## frames, strips or pages are not (Codex 2026-10-25: a library whose data
## is broken stays a failure where nothing is drawn too).
static func pictures_missing(root: String, result: Dictionary) -> bool:
	var data: Variant = result.get("data")
	if loaded(result) or not data is Dictionary or (data as Dictionary).is_empty(): return false
	var channels := channels_of(root,data)
	return not channels.is_empty() and library_errors(channels,data).is_empty()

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
