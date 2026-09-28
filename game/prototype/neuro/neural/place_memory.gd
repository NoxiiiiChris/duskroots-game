extends RefCounted
## Bounded memory (neurobiological-ai.md §10, variant B): a few traces
## context -> valence with a half-life. Keys are "place:x,y" (place cell) or
## "actor:<id>". Decay is closed-form on the game clock, so a creature that
## was not simulated for a day forgets exactly as if it had been.

var slots: Array = []   # [{key, valence, strength, minute}]
var capacity := 4
var place_half_life := 2880.0
var actor_half_life := 14400.0

func configure(profile: Dictionary) -> void:
	capacity = int(profile.memory_slots)
	place_half_life = float(profile.place_half_life_min)
	actor_half_life = float(profile.actor_half_life_min)

func _half_life(key: String) -> float:
	return actor_half_life if key.begins_with("actor:") else place_half_life

func strength_of(slot: Dictionary, now: float) -> float:
	return float(slot.strength)*pow(0.5, maxf(0.0, now-float(slot.minute))/_half_life(slot.key))

## Signed valence (-1 .. 1) of a key, already decayed.
func valence(key: String, now: float) -> float:
	for slot: Dictionary in slots:
		if slot.key==key: return float(slot.valence)*strength_of(slot, now)
	return 0.0

## Adds experience to a key; a full memory evicts its weakest trace.
func learn(key: String, delta: float, now: float) -> void:
	for slot: Dictionary in slots:
		if slot.key==key:
			var current := float(slot.valence)*strength_of(slot, now)
			slot.valence = clampf(current+delta, -1.0, 1.0)
			slot.strength = 1.0
			slot.minute = now
			return
	if slots.size()>=capacity:
		var weakest := 0
		for i in range(1, slots.size()):
			if absf(float(slots[i].valence))*strength_of(slots[i], now)<absf(float(slots[weakest].valence))*strength_of(slots[weakest], now): weakest = i
		slots.remove_at(weakest)
	slots.append({"key": key, "valence": clampf(delta, -1.0, 1.0), "strength": 1.0, "minute": now})

static func place_key(pos: Vector2, cell: float) -> String:
	return "place:%d,%d" % [floori(pos.x/cell), floori(pos.y/cell)]

## Full precision (the caller stores JSON with full_precision).
func as_data() -> Array:
	return slots.map(func(s: Dictionary) -> Array: return [s.key, float(s.valence), float(s.strength), float(s.minute)])

func from_data(value: Array) -> void:
	slots = value.map(func(v: Array) -> Dictionary: return {"key": v[0], "valence": v[1], "strength": v[2], "minute": v[3]})
