class_name ProjectileSpec
extends RefCounted
## One kind of thing flung, as data (Documentation/plan/creature-architecture.md
## 7.2/7.3, user 2026-10-17): `game/data/projectiles/<id>.json` names its
## export, look, flight, ground query, trail, break, colouring rule, damage
## element and what it does on a hit. One MobProjectile reads it; a creature's
## attack names the spec's id. Read once per id and shared (immutable: nothing
## writes a spec after it is read). Unknown data is refused whole (fails
## closed): `of` returns null and says why once.

const FOLDER := "res://data/projectiles/"
const SCHEMA := 1
const SHADINGS := {"crack":CreatureLookProfile.Shading.CRACK,"ramp":CreatureLookProfile.Shading.RAMP,"unlit":CreatureLookProfile.Shading.UNLIT}
const FLIGHTS: Array[String] = ["arc_to_target"]
## Where a throw's ground query starts: the target's height plus
## MobFooting.HEADROOM, or the world's top (GeneratedWorld.RAY_TOP).
const GROUND_QUERIES: Array[String] = ["target_headroom","top"]
## How it is coloured: as rendered, in its thrower's element (the Slime's
## palette ramp), or in the ground's colour where it starts (a key ramp).
const COLOURINGS: Array[String] = ["fixed","thrower_element","ground_at_start"]
## The element its blow carries: none, or its thrower's.
const ELEMENTS: Array[String] = ["none","thrower"]

static var _specs := {}
static var _refused := {}

var id := ""
var root := ""
var pixel_size := 0.0
var shading := CreatureLookProfile.Shading.UNLIT
## Glow of a crack look (null: the shader's own).
var glow: Variant = null
## The depth radius its look sorts by (m); `depth_from_reach`: its hit reach.
var depth_radius := 0.0
var depth_from_reach := false
## Its clips: one, or several forms picked by a throw's form index.
var forms: Array[String] = []
var flight := "arc_to_target"
var speed := 0.0
var arc := 0.0
var hit_reach := 0.0
var hit_height := 0.0
var ground_query := "top"
var trail_particle := ""
var trail_every := 0.0
var trail_colours: Array[Color] = []
var break_weight := 0.0
var break_reach := 0.0
var break_scale := 0.0
var break_strength := 0.0
var break_sound := &""
var colouring := "fixed"
## thrower_element: the shades of its tint its drops take.
var drop_shades: Array[float] = []
## ground_at_start: the key ramp it wears round the ground's colour.
var ramp_creature := ""
var ramp_face_tone := 0
var element := "none"
## What it does to the player it meets unless a throw says otherwise.
var damage := 0.0
var status: Array = []

## The spec of `spec_id` (null, said once, when it is missing or refused).
static func of(spec_id: String) -> ProjectileSpec:
	if _specs.has(spec_id): return _specs[spec_id]
	if _refused.has(spec_id): return null
	var path := FOLDER+spec_id+".json"
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	var spec := ProjectileSpec.new()
	var errors := spec._read(parsed if parsed is Dictionary else {},spec_id)
	if not errors.is_empty():
		_refused[spec_id] = true
		push_warning("ProjectileSpec: %s refused (%s)" % [path,", ".join(errors)])
		return null
	_specs[spec_id] = spec
	return spec

## Whether its export exists (a throw of a spec without one makes nothing).
func available() -> bool:
	return FragmentMob.library_exists(root)

## The clip of form `index` (wraps round its forms).
func form(index: int) -> String:
	return forms[posmod(index,forms.size())]

## Its look profile (CreatureLook) at `anchor`.
func profile(anchor: Vector2) -> CreatureLookProfile:
	var look := CreatureLookProfile.flung(shading,anchor)
	if glow!=null: look.glow_strength = glow
	if shading==CreatureLookProfile.Shading.RAMP: look.body_setup = Callable(SlimeMotion,"set_ramp")
	return look

func _read(data: Dictionary, spec_id: String) -> PackedStringArray:
	var errors := PackedStringArray()
	if data.is_empty(): return PackedStringArray(["no data"])
	if int(data.get("schema_version",0))!=SCHEMA: errors.append("schema %s, not %d" % [str(data.get("schema_version")),SCHEMA])
	if str(data.get("id",""))!=spec_id: errors.append("id %s is not its file's" % str(data.get("id","")))
	id = spec_id
	root = str(data.get("root",""))
	if not root.begins_with("res://") or not root.ends_with("/"): errors.append("no export root")
	pixel_size = _positive(data,"pixel_size",errors)
	var look: Dictionary = data.get("look",{}) if data.get("look") is Dictionary else {}
	if not SHADINGS.has(str(look.get("shading",""))): errors.append("look shading %s" % str(look.get("shading","")))
	else: shading = SHADINGS[str(look.shading)]
	if look.has("glow"): glow = float(look.glow)
	depth_from_reach = str(look.get("depth_radius",""))=="hit_reach"
	if not depth_from_reach: depth_radius = float(look.get("depth_radius",0.0))
	for clip: Variant in data.get("forms",[]): forms.append(str(clip))
	if forms.is_empty(): errors.append("no forms")
	var flies: Dictionary = data.get("flight",{}) if data.get("flight") is Dictionary else {}
	flight = str(flies.get("model",""))
	if not FLIGHTS.has(flight): errors.append("flight %s" % flight)
	speed = _positive(flies,"speed",errors)
	arc = float(flies.get("arc",0.0))
	hit_reach = _positive(flies,"hit_reach",errors)
	hit_height = _positive(flies,"hit_height",errors)
	if depth_from_reach: depth_radius = hit_reach
	ground_query = str(data.get("ground_query",""))
	if not GROUND_QUERIES.has(ground_query): errors.append("ground query %s" % ground_query)
	var trail: Dictionary = data.get("trail",{}) if data.get("trail") is Dictionary else {}
	trail_particle = str(trail.get("particle",""))
	trail_every = _positive(trail,"every",errors)
	for colour: Variant in trail.get("colours",[]):
		if colour is Array and (colour as Array).size()==3: trail_colours.append(Color8(int(colour[0]),int(colour[1]),int(colour[2])))
		else: errors.append("trail colour %s" % str(colour))
	var breaks: Dictionary = data.get("break",{}) if data.get("break") is Dictionary else {}
	break_weight = _positive(breaks,"weight",errors)
	break_reach = _positive(breaks,"reach",errors)
	break_scale = _positive(breaks,"scale",errors)
	break_strength = _positive(breaks,"strength",errors)
	break_sound = StringName(str(breaks.get("sound","")))
	colouring = str(data.get("colouring",""))
	if not COLOURINGS.has(colouring): errors.append("colouring %s" % colouring)
	for shade: Variant in data.get("drop_shades",[]): drop_shades.append(float(shade))
	if colouring=="thrower_element" and drop_shades.is_empty(): errors.append("a thrower's colour without drop shades")
	var ramp: Dictionary = data.get("ground_ramp",{}) if data.get("ground_ramp") is Dictionary else {}
	ramp_creature = str(ramp.get("creature",""))
	ramp_face_tone = int(ramp.get("face_tone",0))
	if colouring=="ground_at_start" and ramp_creature.is_empty(): errors.append("a ground colour without its key ramp")
	element = str(data.get("element",""))
	if not ELEMENTS.has(element): errors.append("element %s" % element)
	var hits: Dictionary = data.get("hit",{}) if data.get("hit") is Dictionary else {}
	damage = float(hits.get("damage",0.0))
	for entry: Variant in hits.get("status",[]):
		if entry is Dictionary and entry.has("id") and entry.has("duration") and entry.has("magnitude"): status.append((entry as Dictionary).duplicate())
		else: errors.append("status %s" % str(entry))
	return errors

static func _positive(data: Dictionary, key: String, errors: PackedStringArray) -> float:
	var value: Variant = data.get(key)
	if not (value is float or value is int) or float(value)<=0.0:
		errors.append("%s %s" % [key,str(value)])
		return 0.0
	return float(value)
