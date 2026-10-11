class_name StatusEffects
extends RefCounted
## Buffs and debuffs of one actor (fragment mobs, user decision 2026-09-29; the
## avatars of alpha-plan §17 reuse it). Host-authoritative and serialisable:
## the world authority owns one per player, applies and ticks the effects and
## saves them with the player record (schema 8, running effects survive a
## reload). Presentation (player movement, HUD icons, figure feedback) only
## reads it. Pure data: no nodes, no time source of its own.

## Kinds: "dot" = damage per second (magnitude), "speed" = speed loss 0..1
## (negative = faster, for later buffs), "stagger" = no movement, "push" =
## a decaying shove (magnitude = start speed in m/s along `dir`). A "quiet"
## effect moves the body without a clip or a cue of its own (a light blow's
## nudge beside the hurt gesture, user 2026-10-02).
## A "mark" does nothing by itself; the pair rules read it (wet). A dot names
## the element of its damage and may stack: a single hit adds a stack up to
## `stacks`, a lasting source (lava, a puddle, water) only refreshes (user
## 2026-10-11).
const DEFS := {
	"burn": {"kind":"dot","buff":false,"element":"flame","stacks":3},
	"poisoned": {"kind":"dot","buff":false,"element":"nature","stacks":3},
	"chilled": {"kind":"speed","buff":false},
	"slag": {"kind":"speed","buff":false},
	# Caught in a Hohlspinne's web lump (user 2026-10-11: much slower for 3 s).
	"webbed": {"kind":"speed","buff":false},
	"wet": {"kind":"mark","buff":false},
	"stagger": {"kind":"stagger","buff":false},
	"frozen": {"kind":"stagger","buff":false},
	"knockback": {"kind":"push","buff":false},
	"nudge": {"kind":"push","buff":false,"quiet":true},
	# Resistance buffs (magnitude = share of that element's damage blocked);
	# granted later by the avatars (alpha-plan §17), read by the lava.
	"fire_ward": {"kind":"resist","buff":true,"element":"flame"},
}
const KIND_LIMITS := {"dot":Vector2(0.0,1000.0),"speed":Vector2(-1.0,0.95),"stagger":Vector2(0.0,1.0),"push":Vector2(0.0,30.0),
	"resist":Vector2(0.0,1.0),"mark":Vector2(0.0,1.0)}
const FIELDS := ["id","remaining","duration","magnitude","source","dir","tick","stacks"]
## Pair rules (user 2026-10-11), read when an effect is applied:
##   wet and burn end each other (the burn that meets water never starts);
##   cold on a wet body bites COLD_ON_WET times as hard and as long;
##   a cold blow on a body already wet and chilled freezes it for
##   FROZEN_SECONDS and dries it (the world's lasting cold never freezes);
##   fire ends the chill and burns FIRE_ON_CHILL of its time.
const COLD_ON_WET := 1.5
const FIRE_ON_CHILL := 0.5
const FROZEN_SECONDS := 1.0
## How long a body stays wet after leaving the water (s).
const WET_SECONDS := 20.0
const MAX_EFFECTS := 16
## Long enough for avatar forms; a debuff is seconds.
const MAX_DURATION := 900.0
const MAX_SOURCE_LENGTH := 64
## Damage over time is dealt in steps of this many seconds (readable hits);
## the unpaid rest is dealt when the effect ends.
const DOT_STEP := 0.5
## Movement never drops below / rises above these factors, whatever stacks.
const MIN_SPEED_SCALE := 0.2
const MAX_SPEED_SCALE := 2.0
## A saved push direction may be this much longer than a unit vector.
const DIR_SLACK := 1.001

## A duration never divides by less than this (s).
const MIN_DURATION := 0.001

var effects: Array[Dictionary] = []
## True when an effect ended in the last tick (the saved copy follows then).
var ended_last_tick := false
## Element -> damage over time dealt in the last tick.
var dealt_last_tick: Dictionary = {}

static func kind(id: String) -> String:
	return DEFS[id].kind if DEFS.has(id) else ""

static func quiet(id: String) -> bool:
	return DEFS.has(id) and bool(DEFS[id].get("quiet",false))

## Starts or refreshes an effect. On a repeat of the same id the stronger
## magnitude runs on: an equal or stronger one refreshes to the longer time,
## a weaker one leaves the running effect as it is (a slag puddle re-applies
## every step anyway). A push is replaced (the newest shove). `hit` marks a
## single blow: it adds a stack to an effect that stacks. The pair rules come
## first and may end other effects or swallow this one. Returns false for
## unknown ids or values out of range.
func apply(id: String, duration: float, magnitude: float, source: String = "", dir: Vector2 = Vector2.ZERO, hit: bool = false) -> bool:
	if not DEFS.has(id) or not is_finite(duration) or duration<=0.0 or duration>MAX_DURATION: return false
	var limits: Vector2 = KIND_LIMITS[kind(id)]
	if not is_finite(magnitude) or magnitude<limits.x or magnitude>limits.y or not dir.is_finite(): return false
	if source.length()>MAX_SOURCE_LENGTH: return false
	match id:
		"burn":
			if has("wet"):
				_end("wet")
				return true
			if has("chilled"):
				_end("chilled")
				duration *= FIRE_ON_CHILL
		"wet":
			_end("burn")
		"chilled":
			if has("wet"):
				# Only a blow freezes: cold water would freeze its bather for good.
				if has("chilled") and hit:
					_end("wet")
					apply("frozen",FROZEN_SECONDS,1.0,source)
				magnitude = minf(magnitude*COLD_ON_WET,limits.y)
				duration = minf(duration*COLD_ON_WET,MAX_DURATION)
	var direction := dir.normalized() if dir.length_squared()>0.0 else Vector2.ZERO
	for effect: Dictionary in effects:
		if effect.id!=id: continue
		if kind(id)=="push":
			effect.merge({"remaining":duration,"duration":duration,"magnitude":magnitude,"source":source,"dir":[direction.x,direction.y]},true)
		elif magnitude>=float(effect.magnitude) or (hit and stack_limit(id)>1):
			# A weaker hit on an effect that stacks still adds its stack.
			effect.magnitude = maxf(magnitude,float(effect.magnitude))
			effect.remaining = maxf(float(effect.remaining),duration)
			effect.duration = maxf(float(effect.duration),float(effect.remaining))
			effect.source = source
			if hit: effect.stacks = mini(int(effect.stacks)+1,stack_limit(id))
		return true
	if effects.size()>=MAX_EFFECTS: return false
	effects.append({"id":id,"remaining":duration,"duration":duration,"magnitude":magnitude,"source":source,"dir":[direction.x,direction.y],"tick":0.0,"stacks":1})
	return true

## How many stacks an effect may reach (1: it only refreshes).
static func stack_limit(id: String) -> int:
	return int(DEFS[id].get("stacks",1)) if DEFS.has(id) else 1

func _end(id: String) -> void:
	effects.assign(effects.filter(func(effect: Dictionary) -> bool: return effect.id!=id))

## Advances every effect by delta seconds; returns the damage over time dealt
## in this step. `ended_last_tick` tells whether an effect ended in it.
func tick(delta: float) -> float:
	ended_last_tick = false
	dealt_last_tick = {}
	if not is_finite(delta) or delta<=0.0 or delta>1.0 or effects.is_empty(): return 0.0
	var damage := 0.0
	for effect: Dictionary in effects:
		var step := minf(delta,float(effect.remaining))
		effect.remaining = float(effect.remaining)-delta
		if kind(effect.id)=="dot":
			var dealt := 0.0
			var per_second := float(effect.magnitude)*float(effect.stacks)
			effect.tick = float(effect.tick)+step
			while float(effect.tick)>=DOT_STEP:
				effect.tick = float(effect.tick)-DOT_STEP
				dealt += per_second*DOT_STEP
			if float(effect.remaining)<=0.0: dealt += per_second*float(effect.tick)
			if dealt>0.0:
				var element := str(DEFS[effect.id].get("element",""))
				dealt_last_tick[element] = float(dealt_last_tick.get(element,0.0))+dealt
				damage += dealt
		if float(effect.remaining)<=0.0: ended_last_tick = true
	if ended_last_tick: effects.assign(effects.filter(func(effect: Dictionary) -> bool: return float(effect.remaining)>0.0))
	return damage

func clear() -> void:
	effects.clear()

## Death keeps nothing; rest and the new day end only the debuffs.
func clear_debuffs() -> void:
	effects.assign(effects.filter(func(effect: Dictionary) -> bool: return bool(DEFS[effect.id].buff)))

func has(id: String) -> bool:
	for effect: Dictionary in effects:
		if effect.id==id: return true
	return false

## Movement factor from every speed effect (multiplied, clamped).
func speed_scale() -> float:
	var scale := 1.0
	for effect: Dictionary in effects:
		if kind(effect.id)=="speed": scale *= 1.0-float(effect.magnitude)
	return clampf(scale,MIN_SPEED_SCALE,MAX_SPEED_SCALE)

## Share (0..1) of `element` damage the resistance buffs block (the strongest).
func resistance(element: String) -> float:
	var best := 0.0
	for effect: Dictionary in effects:
		if kind(effect.id)=="resist" and str(DEFS[effect.id].get("element",""))==element: best = maxf(best,float(effect.magnitude))
	return best

func staggered() -> bool:
	for effect: Dictionary in effects:
		if kind(effect.id)=="stagger": return true
	return false

## Horizontal shove velocity (x, 0, z), decaying linearly to zero;
## `thrown_only` leaves the quiet shoves out (what throws the body back).
func push_velocity(thrown_only: bool = false) -> Vector3:
	var push := Vector3.ZERO
	for effect: Dictionary in effects:
		if kind(effect.id)!="push" or (thrown_only and quiet(effect.id)): continue
		var left := clampf(float(effect.remaining)/maxf(float(effect.duration),MIN_DURATION),0.0,1.0)
		push += Vector3(float(effect.dir[0]),0.0,float(effect.dir[1]))*float(effect.magnitude)*left
	return push

## HUD view in the order the effects began: [{id, remaining, duration, buff,
## stacks}] of every effect with an icon (a push is instant and shows none).
func shown() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for effect: Dictionary in effects:
		if kind(effect.id)=="push": continue
		out.append({"id":effect.id,"remaining":float(effect.remaining),"duration":float(effect.duration),"buff":bool(DEFS[effect.id].buff),
			"stacks":int(effect.stacks)})
	return out

func as_data() -> Array:
	return effects.map(func(effect: Dictionary) -> Dictionary: return effect.duplicate(true))

static func from_data(value: Variant) -> StatusEffects:
	if not valid_data(value): return null
	var out := StatusEffects.new()
	for entry: Dictionary in value:
		out.effects.append({"id":String(entry.id),"remaining":float(entry.remaining),"duration":float(entry.duration),
			"magnitude":float(entry.magnitude),"source":String(entry.source),"dir":[float(entry.dir[0]),float(entry.dir[1])],"tick":float(entry.tick),
			"stacks":int(entry.stacks)})
	return out

## Schema 8 -> 9: an effect record without `stacks` gains one stack. Works on
## the loaded copy; anything else is left for `valid_data`.
static func with_stacks(value: Variant) -> Variant:
	if not value is Array: return value
	for entry: Variant in value:
		if entry is Dictionary and not entry.has("stacks"): entry["stacks"] = 1
	return value

static func valid_data(value: Variant) -> bool:
	if not value is Array or value.size()>MAX_EFFECTS: return false
	var ids := {}
	for entry: Variant in value:
		if not entry is Dictionary or entry.size()!=FIELDS.size() or not entry.has_all(FIELDS): return false
		if not entry.id is String or not DEFS.has(entry.id) or ids.has(entry.id): return false
		ids[entry.id] = true
		if not entry.source is String or entry.source.length()>MAX_SOURCE_LENGTH: return false
		for field: String in ["remaining","duration","magnitude","tick"]:
			if not (entry[field] is int or entry[field] is float) or not is_finite(float(entry[field])): return false
		var limits: Vector2 = KIND_LIMITS[kind(entry.id)]
		if float(entry.remaining)<=0.0 or float(entry.duration)>MAX_DURATION or float(entry.remaining)>float(entry.duration): return false
		if float(entry.magnitude)<limits.x or float(entry.magnitude)>limits.y or float(entry.tick)<0.0 or float(entry.tick)>DOT_STEP: return false
		if not (entry.stacks is int or entry.stacks is float) or not is_finite(float(entry.stacks)) or float(entry.stacks)!=floorf(float(entry.stacks)): return false
		if int(entry.stacks)<1 or int(entry.stacks)>stack_limit(entry.id): return false
		if not entry.dir is Array or entry.dir.size()!=2: return false
		for v: Variant in entry.dir:
			if not (v is int or v is float) or not is_finite(float(v)): return false
		if Vector2(float(entry.dir[0]),float(entry.dir[1])).length()>DIR_SLACK: return false
	return true
