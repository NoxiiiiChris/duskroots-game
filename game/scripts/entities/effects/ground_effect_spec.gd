class_name GroundEffectSpec
extends RefCounted
## One kind of ground effect, as data (Documentation/plan/creature-architecture.md
## section 11, user 2026-10-20/21): what a creature leaves or calls up on the
## ground at a spot, `game/data/effects/<id>.json`, composed of parts (user
## 2026-10-21): its clock, its events (blows, effects it leaves), a crossing
## (a blow while it lasts), a hazard (a lingering area), its look, its light,
## its sound, its owner's lifetime and the cave cut. One GroundEffect plays
## it. Read once per id and shared (immutable: its tables are read-only).
## Unknown data is refused whole (fails closed): `of` returns null and says
## why once.

const FOLDER := "res://data/effects/"
const SCHEMA := 1
## Its clock: the poses of a clip of its owner's export (its beats and named
## phases), or seconds.
const CLIP := "clip"
const SECONDS := "seconds"
## Where an event happens: once it is placed, or at a phase's edge of its clip.
const START := "start"
## A blow is its owner's (the owner's own `strike`: its source, name, burn,
## spared fists, probe and cues) or dealt in the world with the owner as its
## source (WorldImpacts).
const VIAS: Array[String] = ["owner","world"]
## A blow's element: its owner's, none, or one named.
const OWNER_ELEMENT := "owner"
## A blow spares its group's volley (a row hits each body once).
const SPARE_GROUP := "group"
## The cooldown of a crossing counts on its owner's clock (`effect_clock`) or its own age.
const CROSSING_CLOCKS: Array[String] = ["owner","own"]
## The lingering areas (one rule each): the slag's burn and slow.
const HAZARDS: Array[String] = ["slag"]
## Its look: a clip of its owner's effects (an Elemental's piece), shader
## fire of a program, or a generated picture.
const LOOKS: Array[String] = ["frames","fire","slag"]
const FIRE_PROGRAMS: Array[String] = ["ember","puddle","trail"]
const PICTURES: Array[String] = ["slag"]
## When it is drawn: at placing and after each physics tick, or each frame.
const PRESENTS: Array[String] = ["tick","frame"]
## What its light's gains are counted by: its pose, its pose since `from`, its
## beat, or its picture's pulse step (a slag picture's).
const LIGHT_INDEXES: Array[String] = ["pose","pose_since","beat","pulse"]
## It ends with its owner, or outlives it.
const OWNERS: Array[String] = ["ends_with","outlives"]

const TOP_KEYS: Array[String] = ["schema_version","id","note","clock","events","crossing","hazard","look","light","sound","owner","cutaway"]
const CLOCK_KEYS: Array[String] = ["model","clip","beat_ms","seconds","end_beats","fade_s"]
const EVENT_KEYS: Array[String] = ["at","blow","leave"]
const BLOW_KEYS: Array[String] = ["via","attack","reach","damage","push","weight","shake","ground","player","mobs","probe","element","spare"]
## The values of a blow handed on as they are (the rest is how it is dealt).
const BLOW_NUMBERS: Array[String] = ["reach","damage","push","weight","shake"]
const BLOW_FLAGS: Array[String] = ["ground","player","mobs","probe"]
const CROSSING_KEYS: Array[String] = ["until_s","spare_s","clock","blow"]
const HAZARD_KEYS: Array[String] = ["rule","radius","burn_dps","slow","refresh_s","renew_share","share","source"]
const LOOK_KEYS := {
	"frames":["mode","present","clip","facing","glow","light_height"],
	"fire":["mode","present","program","light_height","reach","burst_phase","fall_beats","mark_rect","fall_rect","burst_rect","card_margin","flame_room_m","layers",
		"layer_m","rect","wall_texels"],
	"slag":["mode","present","picture","light_height"],
}
const FIRE_KEYS := {
	"ember":["reach","burst_phase","fall_beats","mark_rect","fall_rect","burst_rect"],
	"puddle":["card_margin","flame_room_m","layers","layer_m"],
	"trail":["rect","wall_texels"],
}
const LIGHT_KEYS: Array[String] = ["index","from","to","gains","cycle","before","after","dark_ending","dim_cooling","dim_fade","share","colour","range","energy"]
## A light of its own (a look without an owner's export to take it from):
## its colour, its range at the owner's size 1 (m) and its energy.
const OWN_LIGHT_KEYS: Array[String] = ["colour","range","energy"]
## A colour's channel in whole steps up to this.
const COLOUR_MAX := 255
const SHARE_KEYS: Array[String] = ["every","slot","range"]
const SOUND_KEYS: Array[String] = ["loop","key","stop_before_end_s"]

static var _specs := {}
static var _refused := {}
## The specs being read now (a `leave` chain that comes back is a cycle).
static var _reading := {}

var id := ""
var clock_model := CLIP
## A clip clock's clip of its owner's export.
var clip := ""
var beat_ms := 0.0
## A seconds clock: its seconds, the beats it burns down after them, the
## seconds it fades inside them.
var seconds := 0.0
var end_beats := 0
var fade_s := 0.0
## In order: {"at": START or [phase, edge], "blow": a blow, or "leave": a spec id}.
var events: Array[Dictionary] = []
## {"until_s", "spare_s", "clock", "blow"}; empty: none.
var crossing: Dictionary = {}
## {"rule", "radius", "burn_dps", "slow", "refresh_s", "renew_share", "share", "source"}; empty: none.
var hazard: Dictionary = {}
## {"mode", "present", ...its mode's values}.
var look: Dictionary = {}
## {"index", "gains", "cycle", "before", "after", "dark_ending", "dim_cooling",
## and optionally "from"/"to" ([phase, edge]) and "share" ({"every", "slot", "range"})}; empty: none.
var light: Dictionary = {}
var sound_loop := &""
## The prefix of its loop's key (one loop per effect: the key ends in its instance id).
var sound_key := ""
var sound_stop_before := 0.0
var ends_with_owner := true
var follows_cutaway := false

## The spec of `spec_id` (null, said once, when it is missing or refused).
static func of(spec_id: String) -> GroundEffectSpec:
	if _specs.has(spec_id): return _specs[spec_id]
	if _refused.has(spec_id): return null
	if _reading.has(spec_id):
		push_warning("GroundEffectSpec: %s leaves itself (a cycle); refused" % spec_id)
		return null
	_reading[spec_id] = true
	var path := FOLDER+spec_id+".json"
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if spec_id.is_valid_filename() and FileAccess.file_exists(path) else null
	var spec := GroundEffectSpec.new()
	var errors := spec._read(parsed if parsed is Dictionary else {},spec_id)
	_reading.erase(spec_id)
	if not errors.is_empty():
		_refused[spec_id] = true
		push_warning("GroundEffectSpec: %s refused (%s)" % [path,", ".join(errors)])
		return null
	_specs[spec_id] = spec
	return spec

## Whether it is drawn after each physics tick (else each frame).
func presents_on_tick() -> bool:
	return str(look.present)=="tick"

## Its seconds plus the beats it burns down after them (a seconds clock).
func life_s() -> float:
	return seconds+float(end_beats)*beat_ms/1000.0

## The beats its last `fade_s` cool in (at least one).
func cooling_beats() -> int:
	return maxi(1,roundi(fade_s*1000.0/beat_ms)) if beat_ms>0.0 else 1

## Every blow it deals (its events' and its crossing's).
func blows() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for event: Dictionary in events:
		if event.has("blow"): found.append(event.blow)
	if not crossing.is_empty(): found.append(crossing.blow)
	return found

## Every phase it names ([clip phase, edge]: its events', its light's, its look's).
func phases_named() -> Array[Array]:
	var found: Array[Array] = []
	for event: Dictionary in events:
		if event.at is Array: found.append(event.at)
	for key: String in ["from","to"]:
		if light.has(key): found.append(light[key])
	if look.has("burst_phase"): found.append([look.burst_phase,0])
	return found

## Why `creature` cannot leave it ("" when it can): its clip and phases, a
## blow of its own, its clock, an Elemental's figure for a frames or fire look.
func unsuited(creature: Creature) -> String:
	if clock_model==CLIP:
		var data: Variant = creature.get("data")
		var timing: Variant = (data as Dictionary).get("timing_ms",{}).get(clip) if data is Dictionary else null
		if not timing is Array or (timing as Array).is_empty(): return "its owner's export has no clip %s" % clip
		var phases: Variant = (data as Dictionary).get("phases",{}).get(clip,{})
		for edge: Array in phases_named():
			var phase: Variant = (phases as Dictionary).get(edge[0]) if phases is Dictionary else null
			if not phase is Array or (phase as Array).size()<=int(edge[1]): return "its owner's clip %s has no phase %s" % [clip,str(edge[0])]
	for blow: Dictionary in blows():
		if str(blow.via)=="owner" and not creature.has_method("strike"): return "its owner deals no blows of its own"
	if not crossing.is_empty() and str(crossing.clock)=="owner" and not creature.has_method("effect_clock"): return "its owner has no clock for a crossing"
	if str(look.mode) in ["frames","fire"] and not creature is ElementalActor: return "a %s look needs an Elemental's figure" % str(look.mode)
	return ""

func _read(data: Dictionary, spec_id: String) -> PackedStringArray:
	var errors := PackedStringArray()
	if data.is_empty(): return PackedStringArray(["no data"])
	_known(data,TOP_KEYS,"",errors)
	if not _whole(data.get("schema_version"),SCHEMA,SCHEMA): errors.append("schema %s, not %d" % [str(data.get("schema_version")),SCHEMA])
	if str(data.get("id",""))!=spec_id: errors.append("id %s is not its file's" % str(data.get("id","")))
	id = spec_id
	_read_clock(_table(data,"clock",errors,true),errors)
	if data.has("events"):
		if not data.events is Array: errors.append("events is no list")
		else:
			for event: Variant in data.events: _read_event(event,errors)
	if data.has("crossing"): _read_crossing(_table(data,"crossing",errors,true),errors)
	if data.has("hazard"): _read_hazard(_table(data,"hazard",errors,true),errors)
	_read_look(_table(data,"look",errors,true),errors)
	if data.has("light"): _read_light(_table(data,"light",errors,true),errors)
	if data.has("sound"): _read_sound(_table(data,"sound",errors,true),errors)
	var owner_rule := str(data.get("owner",""))
	if not OWNERS.has(owner_rule): errors.append("owner %s" % owner_rule)
	ends_with_owner = owner_rule=="ends_with"
	if not data.get("cutaway") is bool: errors.append("cutaway %s" % str(data.get("cutaway")))
	else: follows_cutaway = data.cutaway
	for table: Dictionary in [crossing,hazard,look,light]: table.make_read_only()
	for event: Dictionary in events: event.make_read_only()
	return errors

func _read_clock(clock: Dictionary, errors: PackedStringArray) -> void:
	_known(clock,CLOCK_KEYS,"clock ",errors)
	clock_model = str(clock.get("model",""))
	if clock_model==CLIP:
		clip = str(clock.get("clip",""))
		if clip.is_empty(): errors.append("a clip clock without its clip")
		beat_ms = _number(clock,"beat_ms",errors,0.0,INF,false)
		for key: String in ["seconds","end_beats","fade_s"]:
			if clock.has(key): errors.append("a clip clock with %s" % key)
	elif clock_model==SECONDS:
		seconds = _number(clock,"seconds",errors,0.0,INF,false)
		if clock.has("beat_ms"): beat_ms = _number(clock,"beat_ms",errors,0.0,INF,false)
		if clock.has("end_beats"): end_beats = _count(clock,"end_beats",errors,0)
		if clock.has("fade_s"): fade_s = _number(clock,"fade_s",errors,0.0,seconds,true)
		if end_beats>0 and beat_ms<=0.0: errors.append("beats to burn down without a beat")
		if clock.has("clip"): errors.append("a seconds clock with a clip")
	else: errors.append("clock %s" % clock_model)

func _read_event(event: Variant, errors: PackedStringArray) -> void:
	if not event is Dictionary:
		errors.append("an event is no table")
		return
	var table := event as Dictionary
	_known(table,EVENT_KEYS,"event ",errors)
	var read := {}
	var at: Variant = table.get("at")
	if at is String and at==START: read["at"] = START
	elif at is Dictionary:
		if clock_model!=CLIP: errors.append("an event at a phase without a clip clock")
		read["at"] = _edge([(at as Dictionary).get("phase"),(at as Dictionary).get("edge")],errors)
	else: errors.append("an event at %s" % str(at))
	if table.has("blow")==table.has("leave"): errors.append("an event does a blow or leaves an effect, one of them")
	elif table.has("blow"): read["blow"] = _read_blow(table.blow,errors)
	else:
		var leaves := str(table.leave)
		if GroundEffectSpec.of(leaves)==null: errors.append("leaves %s, no such effect" % leaves)
		read["leave"] = leaves
	events.append(read)

func _read_crossing(table: Dictionary, errors: PackedStringArray) -> void:
	_known(table,CROSSING_KEYS,"crossing ",errors)
	if clock_model!=SECONDS: errors.append("a crossing without a seconds clock")
	crossing["until_s"] = _number(table,"until_s",errors,0.0,INF,false)
	crossing["spare_s"] = _number(table,"spare_s",errors,0.0,INF,true)
	crossing["clock"] = str(table.get("clock",""))
	if not CROSSING_CLOCKS.has(str(crossing.clock)): errors.append("crossing clock %s" % str(crossing.clock))
	crossing["blow"] = _read_blow(table.get("blow"),errors)

func _read_blow(blow: Variant, errors: PackedStringArray) -> Dictionary:
	var read := {"values":{}}
	if not blow is Dictionary:
		errors.append("a blow is no table")
		return read
	var table := blow as Dictionary
	_known(table,BLOW_KEYS,"blow ",errors)
	read["via"] = str(table.get("via",""))
	if not VIAS.has(str(read.via)): errors.append("blow via %s" % str(read.via))
	read["attack"] = str(table.get("attack",""))
	if (str(read.via)=="owner")==str(read.attack).is_empty(): errors.append("a blow of its owner names its attack, one dealt in the world none")
	# Its values in the order the spec lists them (the blow carries only those it names).
	for key: Variant in table.keys():
		if BLOW_NUMBERS.has(key): read.values[key] = _number(table,key,errors,0.0,INF,key!="reach")
		elif BLOW_FLAGS.has(key):
			if table[key] is bool: read.values[key] = table[key]
			else: errors.append("blow %s %s" % [key,str(table[key])])
	if not read.values.has("reach"): errors.append("a blow without its reach")
	if bool(read.values.get("probe",false)) and str(read.via)!="owner": errors.append("a probe is its owner's")
	read["element"] = str(table.get("element",""))
	if not str(read.element).is_empty() and str(read.element)!=OWNER_ELEMENT and not str(read.element) in Entity.all_elements():
		errors.append("blow element %s" % str(read.element))
	read["spare"] = str(table.get("spare",""))
	if not str(read.spare) in ["",SPARE_GROUP]: errors.append("blow spare %s" % str(read.spare))
	(read.values as Dictionary).make_read_only()
	read.make_read_only()
	return read

func _read_hazard(table: Dictionary, errors: PackedStringArray) -> void:
	_known(table,HAZARD_KEYS,"hazard ",errors)
	hazard["rule"] = str(table.get("rule",""))
	if not HAZARDS.has(str(hazard.rule)): errors.append("hazard %s" % str(hazard.rule))
	if clock_model!=SECONDS: errors.append("a hazard without a seconds clock")
	hazard["radius"] = _number(table,"radius",errors,0.0,INF,false)
	hazard["burn_dps"] = _number(table,"burn_dps",errors,0.0,INF,true)
	hazard["slow"] = _number(table,"slow",errors,0.0,1.0,true)
	hazard["refresh_s"] = _number(table,"refresh_s",errors,0.0,INF,false)
	hazard["renew_share"] = _number(table,"renew_share",errors,0.0,1.0,false)
	hazard["share"] = _number(table,"share",errors,0.0,INF,true)
	hazard["source"] = str(table.get("source",""))
	if str(hazard.source).is_empty(): errors.append("a hazard without its source")

func _read_look(table: Dictionary, errors: PackedStringArray) -> void:
	var mode := str(table.get("mode",""))
	if not LOOKS.has(mode):
		errors.append("look %s" % mode)
		return
	_known(table,LOOK_KEYS[mode],"look ",errors)
	look["mode"] = mode
	look["present"] = str(table.get("present",""))
	if not PRESENTS.has(str(look.present)): errors.append("look present %s" % str(look.present))
	match mode:
		"frames":
			if clock_model!=CLIP: errors.append("a frames look without a clip clock")
			look["clip"] = str(table.get("clip",""))
			if str(look.clip).is_empty(): errors.append("a frames look without its clip")
			look["facing"] = str(table.get("facing",""))
			if not str(look.facing) in OctantFacing.DIRECTIONS: errors.append("look facing %s" % str(look.facing))
			look["glow"] = _number(table,"glow",errors,0.0,INF,true)
			look["light_height"] = _number(table,"light_height",errors,-INF,INF,true)
		"fire": _read_fire(table,errors)
		"slag":
			look["picture"] = str(table.get("picture",""))
			if not PICTURES.has(str(look.picture)): errors.append("look picture %s" % str(look.picture))
			if hazard.is_empty(): errors.append("a slag picture without a hazard (its radius)")
			if str(look.present)!="frame": errors.append("a slag picture is drawn each frame")
			if table.has("light_height"): look["light_height"] = _number(table,"light_height",errors,-INF,INF,true)

func _read_fire(table: Dictionary, errors: PackedStringArray) -> void:
	var program := str(table.get("program",""))
	look["program"] = program
	if not FIRE_PROGRAMS.has(program):
		errors.append("fire program %s" % program)
		return
	look["light_height"] = _number(table,"light_height",errors,-INF,INF,true)
	for key: String in LOOK_KEYS.fire:
		if table.has(key) and not key in ["mode","present","program","light_height"] and not FIRE_KEYS[program].has(key): errors.append("fire %s takes no %s" % [program,key])
	match program:
		"ember":
			if clock_model!=CLIP: errors.append("an ember without a clip clock")
			look["reach"] = _number(table,"reach",errors,0.0,INF,false)
			look["burst_phase"] = str(table.get("burst_phase",""))
			if str(look.burst_phase).is_empty(): errors.append("an ember without its burst")
			look["fall_beats"] = _count(table,"fall_beats",errors,0)
			for key: String in ["mark_rect","fall_rect","burst_rect"]: look[key] = _rect(table,key,errors)
		"puddle":
			if hazard.is_empty(): errors.append("a puddle without a hazard (its radius)")
			if fade_s<=0.0 or beat_ms<=0.0: errors.append("a puddle without its fade and beat")
			look["card_margin"] = _number(table,"card_margin",errors,0.0,INF,false)
			look["flame_room_m"] = _number(table,"flame_room_m",errors,0.0,INF,true)
			look["layers"] = _count(table,"layers",errors,1)
			look["layer_m"] = _number(table,"layer_m",errors,0.0,INF,true)
		"trail":
			if clock_model!=SECONDS or end_beats<=0: errors.append("a trail without seconds and beats to burn down")
			look["rect"] = _rect(table,"rect",errors)
			look["wall_texels"] = _number(table,"wall_texels",errors,0.0,INF,false)

func _read_light(table: Dictionary, errors: PackedStringArray) -> void:
	_known(table,LIGHT_KEYS,"light ",errors)
	var mode := str(look.get("mode",""))
	if not LOOKS.has(mode): errors.append("a light without a look that shines")
	# A slag picture has no export to take its light from: it brings its own (user 2026-10-23).
	var own := mode=="slag"
	for key: String in OWN_LIGHT_KEYS:
		if table.has(key)!=own: errors.append("light %s: %s" % [key,"a light of its own needs it" if own else "it is its owner's export's"])
	if own:
		light["colour"] = _colour(table,"colour",errors)
		light["range"] = _number(table,"range",errors,0.0,INF,false)
		light["energy"] = _number(table,"energy",errors,0.0,INF,false)
		if not look.has("light_height"): errors.append("a light of its own without its height")
	light["index"] = str(table.get("index",""))
	if not LIGHT_INDEXES.has(str(light.index)): errors.append("light index %s" % str(light.index))
	elif str(light.index)=="pulse":
		if not own: errors.append("a light by pulse without a pulsing picture")
	elif str(light.index)!="beat" and clock_model!=CLIP: errors.append("a light by pose without a clip clock")
	elif str(light.index)=="beat" and beat_ms<=0.0: errors.append("a light by beat without a beat")
	for key: String in ["from","to"]:
		if table.has(key):
			if clock_model!=CLIP: errors.append("a light window without a clip clock")
			light[key] = _edge(table[key] if table[key] is Array else [],errors)
	if str(light.index)=="pose_since" and not light.has("from"): errors.append("a light since a phase names it (from)")
	var gains: Array[float] = []
	if table.get("gains") is Array:
		for gain: Variant in table.gains:
			if (gain is float or gain is int) and is_finite(float(gain)) and float(gain)>=0.0: gains.append(float(gain))
			else: errors.append("light gain %s" % str(gain))
	if gains.is_empty(): errors.append("a light without gains")
	gains.make_read_only()
	light["gains"] = gains
	light["cycle"] = _flag(table,"cycle",errors)
	if str(light.index)=="pulse" and not bool(light.cycle) and gains.size()<=GroundSlagLook.PULSE_STEPS:
		errors.append("a light by pulse without a gain for each step")
	light["before"] = _number(table,"before",errors,0.0,INF,true) if table.has("before") else 0.0
	light["after"] = _number(table,"after",errors,0.0,INF,true) if table.has("after") else 0.0
	light["dark_ending"] = _flag(table,"dark_ending",errors)
	if bool(light.dark_ending) and end_beats<=0: errors.append("dark while burning down without beats to burn down")
	light["dim_cooling"] = _flag(table,"dim_cooling",errors)
	if bool(light.dim_cooling) and (fade_s<=0.0 or beat_ms<=0.0): errors.append("dimmed by its cooling without a fade")
	light["dim_fade"] = _flag(table,"dim_fade",errors)
	if bool(light.dim_fade) and fade_s<=0.0: errors.append("dimmed by its fade without a fade")
	if table.has("share"):
		var share := _table(table,"share",errors,true)
		_known(share,SHARE_KEYS,"light share ",errors)
		var read := {"every":_count(share,"every",errors,1),"slot":_count(share,"slot",errors,0),"range":_number(share,"range",errors,0.0,INF,false)}
		if int(read.slot)>=int(read.every): errors.append("light share slot %d of %d" % [int(read.slot),int(read.every)])
		read.make_read_only()
		light["share"] = read

func _read_sound(table: Dictionary, errors: PackedStringArray) -> void:
	_known(table,SOUND_KEYS,"sound ",errors)
	sound_loop = StringName(str(table.get("loop","")))
	sound_key = str(table.get("key",""))
	if sound_loop==&"" or sound_key.is_empty(): errors.append("a sound without its loop and key")
	if clock_model!=SECONDS: errors.append("a sound loop without a seconds clock")
	sound_stop_before = _number(table,"stop_before_end_s",errors,0.0,seconds,true)

# --- reading helpers ----------------------------------------------------------------

static func _known(table: Dictionary, keys: Array, where: String, errors: PackedStringArray) -> void:
	for key: Variant in table.keys():
		if not keys.has(key): errors.append("%sunknown key %s" % [where,str(key)])

static func _table(data: Dictionary, key: String, errors: PackedStringArray, required: bool) -> Dictionary:
	var value: Variant = data.get(key)
	if value is Dictionary: return value
	if required or value!=null: errors.append("%s is no table" % key)
	return {}

## A finite number in [low, high] (`low` itself only when `low_too`).
static func _number(table: Dictionary, key: String, errors: PackedStringArray, low: float, high: float, low_too: bool) -> float:
	var value: Variant = table.get(key)
	if not (value is float or value is int) or not is_finite(float(value)) or float(value)>high or float(value)<low or (float(value)==low and not low_too):
		errors.append("%s %s" % [key,str(value)])
		return 0.0
	return float(value)

## A whole number of at least `low`.
static func _count(table: Dictionary, key: String, errors: PackedStringArray, low: int) -> int:
	var value: Variant = table.get(key)
	if not _whole(value,low,1<<30):
		errors.append("%s %s" % [key,str(value)])
		return low
	return int(value)

static func _whole(value: Variant, low: int, high: int) -> bool:
	return (value is float or value is int) and is_finite(float(value)) and float(value)==floorf(float(value)) and int(value)>=low and int(value)<=high

static func _flag(table: Dictionary, key: String, errors: PackedStringArray) -> bool:
	var value: Variant = table.get(key,false)
	if value is bool: return value
	errors.append("%s %s" % [key,str(value)])
	return false

## [red, green, blue] in whole steps 0..255 as a Color.
static func _colour(table: Dictionary, key: String, errors: PackedStringArray) -> Color:
	var value: Variant = table.get(key)
	if not value is Array or (value as Array).size()!=3 or not (value as Array).all(func(part: Variant) -> bool: return _whole(part,0,COLOUR_MAX)):
		errors.append("%s %s" % [key,str(value)])
		return Color.WHITE
	return Color8(int(value[0]),int(value[1]),int(value[2]))

## [left, bottom, width, height] (m) as a Rect2, its size positive.
static func _rect(table: Dictionary, key: String, errors: PackedStringArray) -> Rect2:
	var value: Variant = table.get(key)
	if value is Array and (value as Array).size()==4 and (value as Array).all(func(part: Variant) -> bool: return (part is float or part is int) and is_finite(float(part))):
		var rect := Rect2(float(value[0]),float(value[1]),float(value[2]),float(value[3]))
		if rect.size.x>0.0 and rect.size.y>0.0: return rect
	errors.append("%s %s" % [key,str(value)])
	return Rect2()

## [phase, edge]: a phase's name and its first (0) or last (1) pose.
static func _edge(value: Array, errors: PackedStringArray) -> Array:
	if value.size()==2 and value[0] is String and not (value[0] as String).is_empty() and _whole(value[1],0,1):
		var edge := [str(value[0]),int(value[1])]
		edge.make_read_only()
		return edge
	errors.append("phase edge %s" % str(value))
	return ["",0]
