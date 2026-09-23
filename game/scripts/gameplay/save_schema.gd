extends RefCounted

const World = preload("res://scripts/gameplay/duskroot_world.gd")
const Clock = preload("res://scripts/gameplay/time_system.gd")
const FIELDS := ["schema","seed","revision","day","minute","weather","season","players"]

const PREVIOUS_SCHEMA := 3

static func migrate(value: Variant) -> Dictionary:
	if value is Dictionary and value.get("schema")==PREVIOUS_SCHEMA and value.get("players") is Dictionary:
		# In-memory upgrade only; the schema-3 file itself is never rewritten.
		var upgraded: Dictionary = value.duplicate(true)
		upgraded.schema = World.STATE_SCHEMA
		for actor: Variant in upgraded.players.values():
			if actor is Dictionary and not actor.has("vitals"):
				actor.vitals = PlayerVitalsState.new().as_data()
		return {"ok":true,"state":upgraded,"migrated":true}
	if not value is Dictionary or value.get("schema")!=World.STATE_SCHEMA:
		return {"ok":false,"code":"INCOMPATIBLE_SCHEMA","message":"Incompatible save schema. Duskroot reads schema 3 and 4; other saves are preserved, not migrated."}
	return {"ok":true,"state":value.duplicate(true),"migrated":false}

static func validate(value: Variant) -> bool:
	if not value is Dictionary or value.size()!=FIELDS.size() or not value.has_all(FIELDS):
		return false
	if value.schema!=World.STATE_SCHEMA or not World.whole(value.seed,0,1000000) or not World.whole(value.revision,0,World.MAX_COUNTER) or not World.whole(value.day,1,1000000):
		return false
	if not World.whole(value.minute,Clock.DAWN,Clock.END_OF_DAY-1) or not value.weather is String or not value.weather in ["clear","cloudy","rain"]:
		return false
	if value.season!=Clock.season(int(value.day)):
		return false
	if not value.players is Dictionary or value.players.size()<1 or value.players.size()>4:
		return false
	for player_id in value.players:
		if not player_id is String or player_id.is_empty() or player_id.length()>64:
			return false
		var actor = value.players[player_id]
		if not actor is Dictionary or actor.size()!=2 or not World.whole(actor.get("revision"),0,World.MAX_COUNTER):
			return false
		if not PlayerVitalsState.valid_data(actor.get("vitals")):
			return false
	return true

static func normalize(state: Dictionary) -> void:
	for field: String in ["schema","seed","revision","day","minute"]:
		state[field] = int(state[field])
	for actor: Dictionary in state.players.values():
		actor.revision = int(actor.revision)
		actor.vitals = PlayerVitalsState.from_data(actor.vitals).as_data()
