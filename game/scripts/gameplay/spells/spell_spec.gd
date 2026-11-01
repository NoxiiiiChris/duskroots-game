class_name SpellSpec
extends RefCounted
## One spell's combat values (Documentation/plan/spells.md §2-§3), read from
## game/data/spells/combat.json by SpellBook. Immutable once built: what
## changes during a cast (cooldowns, the hold, the element chosen) lives in
## SpellAuthority and PlayerCast, never here. Values the data lacks fail
## closed: `from_data` returns null and the spell is not castable.

## How a spell takes effect: each kind is a class below Spell (SpellKinds).
const KINDS: Array[String] = ["bolt","line","shield","cone","slam_area","ring","beast"]
## The body clip archetypes of the cast (spells.md §4).
const CASTS: Array[String] = ["flick","charge","slam"]
## How the body may move in a phase of the cast (spells.md §3).
const ROOT := "root"
const SLOW := "slow"
const FREE := "free"
const MOVES: Array[String] = [ROOT,SLOW,FREE]
## The phases a `move` entry names: holding a charge, and the release.
const PHASES: Array[String] = ["hold","release"]
## The element entry of a spell that takes the caster's own element.
const OWN_ELEMENT := "own"
## The element entry of a spell of no element: pure rift energy, no element
## weights and no immunity (the Dragon-Storm, user 2026-10-18).
const NO_ELEMENT := "none"
## A rider list that applies whatever the element.
const ANY_ELEMENT := "*"
## The values each kind cannot work without (present and above zero).
const REQUIRED := {"bolt":["casts_per_pool","damage","speed_mps","range_m","hit_reach_m","hit_height_m"],
	"line":["casts_per_pool","damage","charge_s","length_m","width_m"],
	"shield":["hold_casts_per_pool_s","parry_window_s","parry_push"],
	"cone":["hold_casts_per_pool_s","damage","reach_m","arc_deg","tick_s"],
	"slam_area":["casts_per_pool","damage","reach_m"],
	"ring":["casts_per_pool","damage","radius_m","target_range_m"],
	"beast":["forming_s","time_scale","speed_mps","range_m","homing_deg","damage","hit_reach_m","bite_s","burst_radius_m","burst_damage",
		"rise_count","rise_every_s","rise_reach_m","rise_damage","figure_heights"]}
## Values of a kind that are damage (the bound MAX_DAMAGE), counts (whole
## numbers up to MAX_COUNT), shares (0..1) and time scales (above 0, up to 1).
const DAMAGE_KEYS: Array[String] = ["damage","burst_damage","rise_damage","chain_damage"]
const COUNT_KEYS: Array[String] = ["rise_count","chain_jumps","dent_steps"]
const SHARE_KEYS: Array[String] = ["pierce_falloff","min_share","storm_dark","punch_share"]
const MAX_COUNT := 16
## The text values a kind needs (present and a valid file name): a beast's figure.
const REQUIRED_TEXT := {"beast":["figure"]}
## Bounds a value of the data must keep (a typo must not make a spell free or deadly).
const MAX_DAMAGE := 500.0
const MAX_REACH_M := 30.0
const MAX_SPEED_MPS := 60.0
const MAX_SECONDS := 30.0
const MAX_CASTS_PER_POOL := 1000.0
## The longest hit stop a spell may name (s): a beat or a few, never a pause.
const MAX_HIT_STOP_S := 0.5
## The strongest gravity a thrown spell may fall by (m/s²), and the most hops
## it may take off the ground.
const MAX_GRAVITY_MPS2 := 50.0
const MAX_BOUNCES := 3
## The values a spell may give per element instead of its own (entry key
## "element_<key>": element -> number): a bolt's speed and gravity (bolt v2,
## user 2026-10-24: earth heavy, flame light, sun, moon and star nearly
## straight) and where it meets the ground its hops and roll (user
## 2026-10-21: earth bounces once and rolls about 1.5 m).
const ELEMENT_VALUES: Array[String] = ["speed_mps","gravity_mps2","bounces","roll_m"]

var id := ""
var kind := ""
var form := ""
## "own" (the caster's element) or a fixed element id.
var element := ""
var cast := ""
## Phase -> move mode; a phase it does not name roots.
var moves: Dictionary = {}
var slow_scale := 1.0
## Casts per full pool (0: the spell costs nothing at its start) and, for a
## held spell, casts per pool and second of holding.
var casts_per_pool := 0.0
var hold_casts_per_pool_s := 0.0
var cooldown_s := 0.0
## Every number of the entry by its key (damage, speed_mps, range_m ...),
## read by the kind that uses it.
var values: Dictionary = {}
## Text values by key (a beast's figure), read by the kind that uses them.
var texts: Dictionary = {}
## Element (or "*") -> StatusEffects entries {id, duration, magnitude}.
var riders: Dictionary = {}
## Element -> the push that element gives instead of `push`.
var element_push: Dictionary = {}
## Value key (ELEMENT_VALUES) -> element -> that element's value instead of
## the entry's own.
var element_values: Dictionary = {}
## Focus form -> the part of the entry that form's shape changes (merged over
## the rest by SpellResolver; spells improvement plan, user 2026-10-21: the
## rift spells take the focus form's shape, only the Klinge filled for now).
## Empty for a spell without shapes and for a resolved spec.
var shapes: Dictionary = {}
## The focus form whose shape this spec took ("": the data's own).
var shape := ""
## Who granted what a resolved spec changes (levels, imprints, sockets:
## SpellResolver); empty for a spell's own data.
var sources: Array[String] = []
## The data entry it was built from: SpellResolver merges onto a copy of it,
## and a cast's snapshot carries it (SpellResolver.snapshot).
var entry: Dictionary = {}

## The spell `spell_id` from its data entry, or null when the entry is not
## complete or breaks a bound.
static func from_data(spell_id: String, data: Variant) -> SpellSpec:
	if not data is Dictionary: return null
	var entry: Dictionary = data
	var spec := SpellSpec.new()
	spec.id = spell_id
	spec.kind = str(entry.get("kind",""))
	spec.form = str(entry.get("form",""))
	spec.element = str(entry.get("element",""))
	spec.cast = str(entry.get("cast",""))
	if spell_id.is_empty() or not spec.kind in KINDS or not spec.cast in CASTS or spec.form.is_empty(): return null
	if spec.element!=OWN_ELEMENT and spec.element!=NO_ELEMENT and not spec.element in Entity.all_elements(): return null
	var stored_moves: Variant = entry.get("move",{})
	if not stored_moves is Dictionary: return null
	for phase: Variant in stored_moves:
		if not str(phase) in PHASES or not str(stored_moves[phase]) in MOVES: return null
		spec.moves[str(phase)] = str(stored_moves[phase])
	for key: Variant in entry:
		var value: Variant = entry[key]
		if value is float or value is int:
			if not is_finite(float(value)) or float(value)<0.0: return null
			spec.values[str(key)] = float(value)
	spec.slow_scale = float(spec.values.get("slow_scale",1.0))
	spec.casts_per_pool = float(spec.values.get("casts_per_pool",0.0))
	spec.hold_casts_per_pool_s = float(spec.values.get("hold_casts_per_pool_s",0.0))
	spec.cooldown_s = float(spec.values.get("cooldown_s",0.0))
	if spec.slow_scale<=0.0 or spec.slow_scale>1.0 or spec.cooldown_s>MAX_SECONDS: return null
	if spec.casts_per_pool>MAX_CASTS_PER_POOL or spec.hold_casts_per_pool_s>MAX_CASTS_PER_POOL: return null
	if float(spec.values.get("speed_mps",0.0))>MAX_SPEED_MPS: return null
	for key: String in DAMAGE_KEYS:
		if float(spec.values.get(key,0.0))>MAX_DAMAGE: return null
	for key: String in COUNT_KEYS:
		var count := float(spec.values.get(key,0.0))
		if count>MAX_COUNT or count!=floorf(count): return null
	for key: String in SHARE_KEYS:
		if float(spec.values.get(key,0.0))>1.0: return null
	if spec.values.has("time_scale") and float(spec.values.time_scale)>1.0: return null
	for key: String in spec.values:
		if key.ends_with("_m") and float(spec.values[key])>MAX_REACH_M: return null
		if key.ends_with("_s") and key!="hold_casts_per_pool_s" and float(spec.values[key])>MAX_SECONDS: return null
	if spec.value("hit_stop_s")>MAX_HIT_STOP_S or spec.value("gravity_mps2")>MAX_GRAVITY_MPS2 or spec.value("pierce_falloff")>1.0: return null
	# Each kind's own values must be there: a spell that costs nothing or
	# flies nowhere is a typo, not a design.
	for key: String in REQUIRED[spec.kind]:
		if float(spec.values.get(key,0.0))<=0.0: return null
	for key: String in REQUIRED_TEXT.get(spec.kind,[]):
		var text := str(entry.get(key,""))
		if text.is_empty() or not text.is_valid_filename(): return null
		spec.texts[key] = text
	if not _read_riders(spec,entry.get("riders",{})): return null
	var pushes: Variant = entry.get("element_push",{})
	if not pushes is Dictionary: return null
	for key: Variant in pushes:
		if not str(key) in Entity.all_elements() or not (pushes[key] is float or pushes[key] is int): return null
		spec.element_push[str(key)] = clampf(float(pushes[key]),0.0,float(StatusEffects.KIND_LIMITS.push.y))
	if not _read_element_values(spec,entry): return null
	if not _read_shapes(spec,entry.get("shapes",{}),entry): return null
	spec.shape = str(entry.get("shape",""))
	if not spec.shape.is_empty() and not spec.shape in shape_forms(): return null
	var granted: Variant = entry.get("sources",[])
	if not granted is Array: return null
	for source: Variant in granted: spec.sources.append(str(source))
	spec.entry = entry.duplicate(true)
	return spec

## The focus forms a spell may have a shape for: the wheel's forms but
## today's strike (ModeWheel.FORMS).
static func shape_forms() -> Array:
	return ModeWheel.FORMS.filter(func(form: String) -> bool: return form!=ModeWheel.STRIKE)

## Each focus form's shape is a part of an entry that, merged over the rest of
## it, still makes a valid spell: checked here, so a broken shape fails when
## the data loads, never at a cast.
static func _read_shapes(spec: SpellSpec, data: Variant, entry: Dictionary) -> bool:
	if not data is Dictionary: return false
	for form: Variant in data:
		var part: Variant = data[form]
		if not str(form) in shape_forms() or not part is Dictionary or (part as Dictionary).has("shapes"): return false
		var merged := entry.duplicate(true)
		merged.erase("shapes")
		merged.merge(part,true)
		if from_data(spec.id,merged)==null: return false
		spec.shapes[str(form)] = (part as Dictionary).duplicate(true)
	return true

static func _read_riders(spec: SpellSpec, data: Variant) -> bool:
	if not data is Dictionary: return false
	for key: Variant in data:
		var element_id := str(key)
		if element_id!=ANY_ELEMENT and not element_id in Entity.all_elements(): return false
		if not data[key] is Array: return false
		var list: Array[Dictionary] = []
		for rider: Variant in data[key]:
			if not rider is Dictionary or not StatusEffects.DEFS.has(str(rider.get("id",""))): return false
			var duration := float(rider.get("duration",0.0))
			var magnitude := float(rider.get("magnitude",0.0))
			if not is_finite(duration) or not is_finite(magnitude) or duration<=0.0 or duration>MAX_SECONDS or magnitude<0.0: return false
			list.append({"id":str(rider.id),"duration":duration,"magnitude":magnitude})
		spec.riders[element_id] = list
	return true

## True when the game has a behaviour for its kind (SpellKinds).
func implemented() -> bool:
	return SpellKinds.has(kind)

## The element a cast by a caster of `own` element carries.
func element_for(own: String) -> String:
	return own if element==OWN_ELEMENT else element

## The element a blow of a cast of `cast_element` carries ("" for no element).
static func blow_element(cast_element: String) -> String:
	return "" if cast_element==NO_ELEMENT else cast_element

## A text value of the entry ("" when it has none).
func text(key: String) -> String:
	return str(texts.get(key,""))

## How the body may move in `phase` ("hold" or "release").
func move_in(phase: String) -> String:
	return str(moves.get(phase,ROOT))

## A number of the entry (0 when it has none).
func value(key: String) -> float:
	return float(values.get(key,0.0))

## The status entries a hit of element `cast_element` carries (copies).
func riders_for(cast_element: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for key: String in [ANY_ELEMENT,cast_element]:
		for rider: Dictionary in riders.get(key,[]):
			result.append(rider.duplicate())
	return result

## The push a hit of element `cast_element` gives.
func push_for(cast_element: String) -> float:
	return float(element_push.get(cast_element,value("push")))

## The value `key` (ELEMENT_VALUES) of element `cast_element`: its own where
## the entry gives one, else the entry's.
func for_element(key: String, cast_element: String) -> float:
	return float((element_values.get(key,{}) as Dictionary).get(cast_element,value(key)))

## Each element's own values (ELEMENT_VALUES) within the bounds of the
## entry's: a known element, a number, a speed above zero.
static func _read_element_values(spec: SpellSpec, entry: Dictionary) -> bool:
	for key: String in ELEMENT_VALUES:
		var given: Variant = entry.get("element_"+key,{})
		if not given is Dictionary: return false
		var read := {}
		for element_id: Variant in given:
			var number: Variant = given[element_id]
			if not str(element_id) in Entity.all_elements() or not (number is float or number is int) or not is_finite(float(number)) or float(number)<0.0: return false
			if key=="speed_mps" and (float(number)<=0.0 or float(number)>MAX_SPEED_MPS): return false
			if key=="gravity_mps2" and float(number)>MAX_GRAVITY_MPS2: return false
			if key=="bounces" and (float(number)>MAX_BOUNCES or float(number)!=floorf(float(number))): return false
			if key=="roll_m" and float(number)>MAX_REACH_M: return false
			read[str(element_id)] = float(number)
		spec.element_values[key] = read
	return true

## Rift energy a cast takes at its start, for a pool of `pool_max` (a
## charged or held spell takes none then: it pays at its release or while
## it is held).
func start_cost(pool_max: float) -> float:
	return 0.0 if cast=="charge" else full_cost(pool_max)

## Rift energy one full cast is worth (casts per pool), for `pool_max`.
func full_cost(pool_max: float) -> float:
	return pool_max/casts_per_pool if casts_per_pool>0.0 else 0.0

## The share of its full effect a charge held `held_s` seconds gives
## (min_share at least; 1 from `charge_s` on).
func charge_share(held_s: float) -> float:
	var full := value("charge_s")
	if full<=0.0: return 1.0
	return clampf(held_s/full,clampf(value("min_share"),0.0,1.0),1.0)

## Rift energy holding takes per second, for a pool of `pool_max`.
func hold_cost_per_s(pool_max: float) -> float:
	return pool_max/hold_casts_per_pool_s if hold_casts_per_pool_s>0.0 else 0.0
