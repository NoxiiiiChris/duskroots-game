extends RefCounted
## Brain A (baseline): the decisions of today's Fadenfuchs FSM
## (scripts/entities/mobs/fadenfuchs.gd), ported 1:1 to the prototype
## interface. Omniscient like the original: it reads the nearest player's
## position and sprint flag directly, through walls, day or night.
## Deviations: pounce is left out (no prey in the arena), its share wanders;
## "hectic" is sprint only (the arena has no attack state); rest has no
## enter/loop phases, so a calm wake-up can come a clip earlier; transitions
## and the new state's intention happen in the same tick (the original moves
## one physics frame later).

var kind := "classic"
const RESTS := {"sit": [8.0, 8.0], "sleep": [18.0, 20.0]}

var state := "idle"
var timer := 1.0
var rest_kind := "sit"
var wander_to := Vector2.ZERO
var rng_state := 1
var last := {}

func _init(seed_value: int = 1) -> void:
	rng_state = seed_value|1

func _roll() -> float:
	rng_state ^= rng_state<<13
	rng_state ^= rng_state>>7
	rng_state ^= rng_state<<17
	return float(absi(rng_state)%10000)/10000.0

func tick(arena: RefCounted, body: Dictionary, dt: float) -> Dictionary:
	var pos: Vector2 = body.pos
	var nearest := INF
	var player_pos := Vector2.ZERO
	var sprinting := false
	for id: String in arena.players:
		var p: Dictionary = arena.players[id]
		var d: float = pos.distance_to(p.pos)
		if d<nearest:
			nearest = d
			player_pos = p.pos
			sprinting = p.sprinting
	var hectic := nearest<=Fadenfuchs.WARY_RADIUS and sprinting
	timer -= dt
	match state:
		"idle", "wander":
			if hectic: state = "wary"
			elif nearest<=Fadenfuchs.CURIOUS_RADIUS: state = "curious"
			elif state=="idle" and timer<=0.0: _choose_idle_action(body.home)
			elif state=="wander" and (pos.distance_to(wander_to)<0.3 or timer<=0.0):
				state = "idle"
				timer = 2.0+_roll()*3.0
		"rest":
			var wake := Fadenfuchs.WAKE_RADIUS if rest_kind=="sleep" else Fadenfuchs.CURIOUS_RADIUS
			if hectic: state = "wary"
			elif timer<=0.0 or nearest<=wake:
				state = "idle"
				timer = 1.0+_roll()*2.0
		"curious":
			if hectic: state = "wary"
			elif nearest>Fadenfuchs.CURIOUS_RADIUS*1.3:
				state = "idle"
				timer = 1.0
		"wary":
			if nearest>=Fadenfuchs.SAFE_DISTANCE or (not sprinting and nearest>Fadenfuchs.WARY_RADIUS):
				state = "idle"
				timer = 1.5
	var intention := {"action": "idle", "target": pos, "speed": 0.0, "face": null, "rest_kind": rest_kind}
	match state:
		"wander": intention.merge({"action": "wander", "target": wander_to, "speed": Fadenfuchs.WANDER_SPEED}, true)
		"rest": intention.action = "rest"
		"curious":
			if nearest>Fadenfuchs.COMFORT_DISTANCE:
				intention.merge({"action": "approach", "target": player_pos, "speed": Fadenfuchs.WANDER_SPEED*0.8}, true)
			else: intention.merge({"action": "watch", "face": player_pos}, true)
		"wary": intention.merge({"action": "flee", "target": pos+(pos-player_pos).normalized()*Fadenfuchs.SAFE_DISTANCE, "speed": Fadenfuchs.FLEE_SPEED}, true)
	last = {"sensors": {"player_distance (omniscient)": nearest, "player_sprinting": 1.0 if sprinting else 0.0},
		"drives": {}, "outputs": {}, "state": state, "intention": intention.action, "memory": []}
	return intention

func _choose_idle_action(home: Vector2) -> void:
	var roll := _roll()
	if roll<Fadenfuchs.SIT_CHANCE+Fadenfuchs.SLEEP_CHANCE:
		rest_kind = "sit" if roll<Fadenfuchs.SIT_CHANCE else "sleep"
		state = "rest"
		timer = RESTS[rest_kind][0]+_roll()*RESTS[rest_kind][1]
	else:
		var angle := _roll()*TAU
		wander_to = home+Vector2(cos(angle), sin(angle))*(1.5+_roll()*4.0)
		state = "wander"
		timer = 6.0

func catch_up(_minutes: float) -> void:
	pass

func debug() -> Dictionary:
	return last

func as_data() -> Dictionary:
	return {"kind": kind, "state": state, "timer": timer, "rest_kind": rest_kind, "wander_to": [wander_to.x, wander_to.y], "rng": str(rng_state)}

func from_data(value: Dictionary) -> void:
	state = value.state
	timer = value.timer
	rest_kind = value.rest_kind
	wander_to = Vector2(value.wander_to[0], value.wander_to[1])
	rng_state = str(value.rng).to_int()
