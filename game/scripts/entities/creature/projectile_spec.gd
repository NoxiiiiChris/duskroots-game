class_name ProjectileSpec
extends RefCounted
## One kind of thing flung, as data (Documentation/plan/creature-architecture.md
## 7.2/7.3, user 2026-10-17): `game/data/projectiles/<id>.json` names its
## export, look, flight, ground query, trail, sustain, break, colouring rule, damage
## element and what it does on a hit. One MobProjectile reads it; a creature's
## attack names the spec's id. Read once per id and shared (immutable: nothing
## writes a spec after it is read). Unknown data is refused whole (fails
## closed): `of` returns null and says why once.

const FOLDER := "res://data/projectiles/"
const SCHEMA := 1
const SHADINGS := {"crack":CreatureLookProfile.Shading.CRACK,"ramp":CreatureLookProfile.Shading.RAMP,"unlit":CreatureLookProfile.Shading.UNLIT}
## The look of its export's own figure (CreatureLookProfile.layered, a
## channel of a layered export: an Elemental's splinter in its glow).
const EXPORT_GLOW := "glow"
## A look's anchor at its export's pivot (library.json) instead of the fixed
## flung anchor (MobProjectile.ANCHOR): a spell's bolt v2, whose canvas and
## pivot are its own (bolt v2 plan, step 3).
const ANCHOR_PIVOT := "pivot"
## How it flies: to its target on the ground in a throw's arc (the mobs'),
## under gravity on the low arc that meets its aim, piercing every creature
## on its way, what is solid or its range ending it (a spell's bolt,
## BallisticFlight; its speed, gravity, range, reach, height, push and pierce
## falloff come with the throw), or along the ground on its heading,
## settling from the height it was let go at to its picture's, what is solid
## at its height or the player on its level ending it (an Elemental's
## splinter; its values are the spec's).
const FLIGHTS: Array[String] = ["arc_to_target","ballistic","level_ground"]
## The flights that need no ground query (they find no target on the ground).
const LEVEL_FLIGHTS: Array[String] = ["ballistic","level_ground"]
## Whom it hits: the player (every mob's), or creatures (a spell's).
const SIDES: Array[String] = ["player","creatures"]
## Where a throw's ground query starts: the target's height plus
## MobFooting.HEADROOM, or the world's top (GeneratedWorld.RAY_TOP); none for
## a flight that finds no target on the ground (LEVEL_FLIGHTS).
const GROUND_QUERIES: Array[String] = ["target_headroom","top","none"]
## The placeholder of a root per element (a spell's core of each element).
const ELEMENT_KEY := "{element}"
## Trail colours from the element's style (RiftFx.style: core, mid, edge).
const ELEMENT_STYLE := "element_style"
## The key of a per-element trail map's particle for any other element.
const FALLBACK := "fallback"
## How it is coloured: as rendered, in its thrower's element (the Slime's
## palette ramp), or in the ground's colour where it starts (a key ramp).
const COLOURINGS: Array[String] = ["fixed","thrower_element","ground_at_start"]
## The element its blow carries: none, or its thrower's.
const ELEMENTS: Array[String] = ["none","thrower"]

static var _specs := {}
static var _refused := {}

var id := ""
## Its export; with ELEMENT_KEY, one per element (root_for).
var root := ""
var pixel_size := 0.0
var shading := CreatureLookProfile.Shading.UNLIT
## It wears its export's own figure look (EXPORT_GLOW) on `channel`.
var export_look := false
var channel := LookContract.BODY
## Its look stands on its export's pivot (ANCHOR_PIVOT), not the fixed anchor.
var anchor_pivot := false
## Glow of a crack look (null: the shader's own); of an export's look, the
## share of its figure's glow and halo strength.
var glow: Variant = null
## The depth radius its look sorts by (m); `depth_from_reach`: its hit reach.
var depth_radius := 0.0
var depth_from_reach := false
## Its clips: one, or several forms picked by a throw's form index.
var forms: Array[String] = []
var flight := "arc_to_target"
var hits := "player"
## It goes back to its caster's pool when it breaks (retired), it is not freed.
var pooled := false
## Its light while it flies (what glows gives real light; EffectLights), 0: none.
var light_range := 0.0
var light_energy := 0.0
## A light of its export's (colour, range, this share of its energy; 0: none).
var light_from_export := 0.0
var speed := 0.0
## A ground flight's range (m), the way it settles over (m) and the runtime
## key of its export that names the height its picture shows (m).
var range_m := 0.0
var settle_m := 0.0
var settle_to := ""
var arc := 0.0
var hit_reach := 0.0
var hit_height := 0.0
var ground_query := "top"
var trail_particle := ""
## element -> its trail's particle preset (a per-element trail; FALLBACK for the rest).
var trail_particles := {}
var trail_from_style := false
var trail_every := 0.0
var trail_colours: Array[Color] = []
## What it carries while it flies (wisp, motes, contact shadow; null: none).
var sustain: ProjectileSustainSpec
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
## The push of its blow on the player along its way (m/s; 0: none), and its
## thrower's sound event heard where it meets the player ("": none).
var push := 0.0
var hit_voice := ""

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
	return not per_element() and Creature.library_exists(root)

## Whether it has an export for each element (ELEMENT_KEY in its root).
func per_element() -> bool:
	return root.contains(ELEMENT_KEY)

## Its export for `element_id` (its one root when it has no per-element ones).
func root_for(element_id: String) -> String:
	return root.replace(ELEMENT_KEY,element_id)

## Whether its export for `element_id` exists (a known element only).
func available_for(element_id: String) -> bool:
	if not per_element(): return available()
	return element_id in Entity.all_elements() and Creature.library_exists(root_for(element_id))

## Its trail's particle preset in `element_id`.
func trail_for(element_id: String) -> String:
	if trail_particles.is_empty(): return trail_particle
	return str(trail_particles.get(element_id,trail_particles.get(FALLBACK,"")))

## Its trail's colours in `element_id`.
func colours_for(element_id: String) -> Array[Color]:
	if not trail_from_style: return trail_colours
	var style := RiftFx.style(element_id)
	var colours: Array[Color] = [style.core,style.mid,style.edge]
	return colours

## The clip of form `index` (wraps round its forms).
func form(index: int) -> String:
	return forms[posmod(index,forms.size())]

## Whether its export's `data` holds what its flight reads where nothing is
## drawn (A4.8 boss rooms BR5): the runtime, with its light where it takes
## the export's (light_from_export).
func flies_from(data: Dictionary) -> bool:
	var runtime: Variant = data.get("runtime")
	if not runtime is Dictionary: return false
	return light_from_export<=0.0 or ["light_range_m","light_energy"].all(func(key: String) -> bool: return (runtime as Dictionary).get(key) is float or (runtime as Dictionary).get(key) is int)

## Its look profile (CreatureLook) at `anchor`, or at its export's pivot
## (anchor_pivot); an export's own look from its library.json `data` at its
## channel's pivot.
func profile(anchor: Vector2, data: Dictionary = {}) -> CreatureLookProfile:
	if export_look: return CreatureLookProfile.layered(data,channel==LookContract.FX)
	var look := CreatureLookProfile.flung(shading,anchor)
	if anchor_pivot: look.anchor = null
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
	export_look = str(look.get("shading",""))==EXPORT_GLOW
	if export_look:
		channel = str(look.get("channel",LookContract.BODY))
		if channel.is_empty(): errors.append("an export's look on no channel")
	elif not SHADINGS.has(str(look.get("shading",""))): errors.append("look shading %s" % str(look.get("shading","")))
	else: shading = SHADINGS[str(look.shading)]
	if look.has("glow"): glow = float(look.glow)
	if look.has("anchor"):
		anchor_pivot = str(look.anchor)==ANCHOR_PIVOT
		if not anchor_pivot: errors.append("look anchor %s" % str(look.anchor))
		elif export_look: errors.append("an export's look stands on its pivot already")
	depth_from_reach = str(look.get("depth_radius",""))=="hit_reach"
	if not depth_from_reach: depth_radius = float(look.get("depth_radius",0.0))
	for clip: Variant in data.get("forms",[]): forms.append(str(clip))
	if forms.is_empty(): errors.append("no forms")
	var flies: Dictionary = data.get("flight",{}) if data.get("flight") is Dictionary else {}
	flight = str(flies.get("model",""))
	if not FLIGHTS.has(flight): errors.append("flight %s" % flight)
	# A flight under gravity takes its speed, reach and height from its throw.
	if flight=="arc_to_target" or flight=="level_ground":
		speed = _positive(flies,"speed",errors)
		hit_reach = _positive(flies,"hit_reach",errors)
		hit_height = _positive(flies,"hit_height",errors)
	if flight=="level_ground":
		range_m = _positive(flies,"range",errors)
		settle_m = _positive(flies,"settle",errors)
		settle_to = str(flies.get("settle_to",""))
		if settle_to.is_empty(): errors.append("a ground flight without the height its picture shows")
	arc = float(flies.get("arc",0.0))
	hits = str(data.get("hits","player"))
	if not SIDES.has(hits): errors.append("hits %s" % hits)
	# A flight under gravity sweeps for creatures only (a spell's bolt); a ground flight is a mob's, at the player.
	if flight=="ballistic" and hits!="creatures": errors.append("a flight under gravity hits creatures, not %s" % hits)
	if flight=="level_ground" and hits!="player": errors.append("a ground flight hits the player, not %s" % hits)
	var pools: Variant = data.get("pooled",false)
	if pools is bool: pooled = pools
	else: errors.append("pooled %s" % str(pools))
	if flight=="level_ground" and pooled: errors.append("a ground flight is not pooled")
	if data.has("light"):
		var lights: Dictionary = data.light if data.light is Dictionary else {}
		if lights.has("from_export"): light_from_export = _positive(lights,"from_export",errors)
		else:
			light_range = _positive(lights,"range",errors)
			light_energy = _positive(lights,"energy",errors)
		if light_from_export>0.0 and not export_look: errors.append("a light of its export without its export's look")
	if depth_from_reach: depth_radius = hit_reach
	ground_query = str(data.get("ground_query",""))
	if not GROUND_QUERIES.has(ground_query) or (ground_query=="none")!=(flight in LEVEL_FLIGHTS): errors.append("ground query %s for flight %s" % [ground_query,flight])
	var trail: Dictionary = data.get("trail",{}) if data.get("trail") is Dictionary else {}
	# A spec without a trail sheds nothing in flight.
	if not data.has("trail"): pass
	elif trail.get("particle") is Dictionary:
		for key: Variant in trail.particle:
			trail_particles[str(key)] = str(trail.particle[key])
			if not PixelParticles.PRESETS.has(trail_particles[str(key)]): errors.append("trail particle %s" % trail_particles[str(key)])
		if not trail_particles.has(FALLBACK): errors.append("a trail per element without its %s" % FALLBACK)
	else:
		trail_particle = str(trail.get("particle",""))
		if not PixelParticles.PRESETS.has(trail_particle): errors.append("trail particle %s" % trail_particle)
	if data.has("trail"): trail_every = _positive(trail,"every",errors)
	var colours: Variant = trail.get("colours",[])
	trail_from_style = colours is String and colours==ELEMENT_STYLE
	if not trail_from_style and not colours is Array: errors.append("trail colours %s" % str(colours))
	for colour: Variant in (colours if colours is Array else []):
		if colour is Array and (colour as Array).size()==3: trail_colours.append(Color8(int(colour[0]),int(colour[1]),int(colour[2])))
		else: errors.append("trail colour %s" % str(colour))
	if data.has("sustain"):
		sustain = ProjectileSustainSpec.read(data.sustain,errors)
		if flight!="ballistic": errors.append("a sustain on a %s flight" % flight)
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
	var blow: Dictionary = data.get("hit",{}) if data.get("hit") is Dictionary else {}
	damage = float(blow.get("damage",0.0))
	push = float(blow.get("push",0.0))
	if push<0.0: errors.append("hit push %s" % str(push))
	hit_voice = str(blow.get("voice",""))
	for entry: Variant in blow.get("status",[]):
		if entry is Dictionary and entry.has("id") and entry.has("duration") and entry.has("magnitude"): status.append((entry as Dictionary).duplicate())
		else: errors.append("status %s" % str(entry))
	return errors

static func _positive(data: Dictionary, key: String, errors: PackedStringArray) -> float:
	var value: Variant = data.get(key)
	if not (value is float or value is int) or float(value)<=0.0:
		errors.append("%s %s" % [key,str(value)])
		return 0.0
	return float(value)
