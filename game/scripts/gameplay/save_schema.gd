extends RefCounted

const World = preload("res://scripts/gameplay/duskroot_world.gd")
const Clock = preload("res://scripts/gameplay/time_system.gd")
const FIELDS := ["schema","seed","revision","day","minute","weather","season","players","mobs"]

## Older schemas import in memory only; their files are never rewritten.
const IMPORTED_SCHEMAS := [3,4,5]

## JSON numbers arrive as floats; compare by value like the schema check.
static func _imported(schema: Variant) -> bool:
	if typeof(schema) not in [TYPE_INT,TYPE_FLOAT]: return false
	for imported: int in IMPORTED_SCHEMAS:
		if schema==imported: return true
	return false

static func migrate(value: Variant) -> Dictionary:
	if value is Dictionary and _imported(value.get("schema")) and value.get("players") is Dictionary:
		# In-memory upgrade only; the older file itself is never rewritten.
		var upgraded: Dictionary = value.duplicate(true)
		upgraded.schema = World.STATE_SCHEMA
		for player_id: Variant in upgraded.players:
			var actor: Variant = upgraded.players[player_id]
			if not actor is Dictionary: continue
			if not actor.has("vitals"): actor.vitals = PlayerVitalsState.new().as_data()
			# Pre-entity saves never chose an element: default, marked migrated.
			if not actor.has("entity") and player_id is String:
				var record := PlayerEntity.create(player_id,PlayerEntity.DEFAULT_ELEMENT,"migrated")
				if record!=null: actor.entity = record.as_data()
		if not upgraded.has("mobs"): upgraded.mobs = World.empty_mobs()
		return {"ok":true,"state":upgraded,"migrated":true}
	if not value is Dictionary or value.get("schema")!=World.STATE_SCHEMA:
		return {"ok":false,"code":"INCOMPATIBLE_SCHEMA","message":"Incompatible save schema. Duskroot reads schemas 3 to 6; other saves are preserved, not migrated."}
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
		if not actor is Dictionary or actor.size()!=3 or not World.whole(actor.get("revision"),0,World.MAX_COUNTER):
			return false
		if not PlayerVitalsState.valid_data(actor.get("vitals")) or not PlayerEntity.valid_data(actor.get("entity"),player_id):
			return false
	return valid_mobs(value.mobs)

static func valid_mobs(mobs: Variant) -> bool:
	if not mobs is Dictionary or mobs.size()!=2 or not mobs.has_all(["companion","defeated"]):
		return false
	var companion: Variant = mobs.companion
	if not companion is Dictionary: return false
	if not companion.is_empty():
		if companion.size()!=2 or not _id(companion.get("spawn_id")) or not companion.get("element") in Entity.BASE_ELEMENTS+Entity.SPECIAL_ELEMENTS:
			return false
	if not mobs.defeated is Dictionary or mobs.defeated.size()>World.MAX_DEFEATED: return false
	for spawn_id: Variant in mobs.defeated:
		var entry: Variant = mobs.defeated[spawn_id]
		if not _id(spawn_id) or not entry is Dictionary or entry.size()!=2: return false
		if not World.whole(entry.get("respawn_at"),0,World.MAX_COUNTER) or not World.whole(entry.get("generation"),0,1000000): return false
	return true

static func _id(value: Variant) -> bool:
	return value is String and not value.is_empty() and value.length()<=64

static func normalize(state: Dictionary) -> void:
	for field: String in ["schema","seed","revision","day","minute"]:
		state[field] = int(state[field])
	for actor: Dictionary in state.players.values():
		actor.revision = int(actor.revision)
		actor.vitals = PlayerVitalsState.from_data(actor.vitals).as_data()
		actor.entity = Entity.from_data(actor.entity).as_data()
	for entry: Dictionary in state.mobs.defeated.values():
		entry.respawn_at = int(entry.respawn_at)
		entry.generation = int(entry.generation)
