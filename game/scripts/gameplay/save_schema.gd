extends RefCounted

const World = preload("res://scripts/gameplay/duskroot_world.gd")
const Clock = preload("res://scripts/gameplay/time_system.gd")
const FIELDS := ["schema","seed","revision","day","minute","weather","season","players","mobs"]
## A player's record: revision, vitals, entity, matter, effects, findings.
const PLAYER_FIELDS := 6

## Only the current schema is read; older formats were retired together
## with the single save slot (user decision 2026-09-24). Schema 6 (before the
## matter memory, A3) gains an empty memory per player, schema 7 (before the
## status effects) an empty effect list, schema 8 (before stacking effects)
## one stack per running effect, schema 9 (before the findings, A4.8 boss
## rooms) an empty findings block per player (no first victory yet); retired
## element ids are rewritten in place (element palette v2). `migrated` is
## true when any step changed something.
static func migrate(value: Variant) -> Dictionary:
	if not value is Dictionary:
		return {"ok":false,"code":"INCOMPATIBLE_SCHEMA","detail":World.STATE_SCHEMA}
	var state: Dictionary = value.duplicate(true)
	var migrated := false
	if state.get("schema")==6 and state.get("players") is Dictionary:
		state.schema = 7
		for actor: Variant in state.players.values():
			if actor is Dictionary and not actor.has("matter"): actor["matter"] = MatterMemory.create().as_data()
		migrated = true
	if state.get("schema")==7 and state.get("players") is Dictionary:
		state.schema = 8
		for actor: Variant in state.players.values():
			if actor is Dictionary and not actor.has("effects"): actor["effects"] = []
		migrated = true
	if state.get("schema")==8 and state.get("players") is Dictionary:
		state.schema = 9
		for actor: Variant in state.players.values():
			if actor is Dictionary: StatusEffects.with_stacks(actor.get("effects"))
		migrated = true
	if state.get("schema")==9 and state.get("players") is Dictionary:
		state.schema = 10
		for actor: Variant in state.players.values():
			if actor is Dictionary and not actor.has("findings"): actor["findings"] = PlayerFindings.empty()
		migrated = true
	if state.get("schema")!=World.STATE_SCHEMA:
		return {"ok":false,"code":"INCOMPATIBLE_SCHEMA","detail":World.STATE_SCHEMA}
	if migrate_elements(state): migrated = true
	return {"ok":true,"state":state,"migrated":migrated}

## Element palette v2 (2026-09-26): retired element ids in player records and
## the companion become their replacement (Entity.LEGACY_ELEMENTS). Returns
## whether anything changed; malformed values are left for `validate`.
static func migrate_elements(state: Dictionary) -> bool:
	var changed := false
	var players: Variant = state.get("players")
	if players is Dictionary:
		for actor: Variant in players.values():
			var record: Variant = actor.get("entity") if actor is Dictionary else null
			if not record is Dictionary: continue
			if Entity.LEGACY_ELEMENTS.has(record.get("primary_element")):
				record.primary_element = Entity.current_element(record.primary_element)
				changed = true
			var affinities: Variant = record.get("secondary_affinities")
			if affinities is Array and affinities.any(func(element: Variant) -> bool: return Entity.LEGACY_ELEMENTS.has(element)):
				var kept: Array = []
				for element: Variant in affinities:
					var current: Variant = Entity.current_element(element)
					if current!=record.get("primary_element") and not current in kept: kept.append(current)
				record.secondary_affinities = kept
				changed = true
	var mobs: Variant = state.get("mobs")
	var companion: Variant = mobs.get("companion") if mobs is Dictionary else null
	if companion is Dictionary and Entity.LEGACY_ELEMENTS.has(companion.get("element")):
		companion.element = Entity.current_element(companion.element)
		changed = true
	return changed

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
		if not actor is Dictionary or actor.size()!=PLAYER_FIELDS or not World.whole(actor.get("revision"),0,World.MAX_COUNTER):
			return false
		if not PlayerVitalsState.valid_data(actor.get("vitals")) or not PlayerEntity.valid_data(actor.get("entity"),player_id) or not MatterMemory.valid_data(actor.get("matter")):
			return false
		if not StatusEffects.valid_data(actor.get("effects")) or not PlayerFindings.valid_data(actor.get("findings")):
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
		actor.matter = MatterMemory.from_data(actor.matter).as_data()
		actor.effects = StatusEffects.from_data(actor.effects).as_data()
	for entry: Dictionary in state.mobs.defeated.values():
		entry.respawn_at = int(entry.respawn_at)
		entry.generation = int(entry.generation)
