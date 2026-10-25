class_name CaveChamber
extends RefCounted
## The warden's chamber of a natural cave (A4.8, user 2026-10-16): in a
## medium and a hard cave the deepest hall becomes the chamber of the
## elemental of the rift's element (cave-creatures-brief.md, "Chamber"), with
## four to six placeholder pillars as cover against its fists. The cave's
## rock is not changed for it (existing caves keep loading as they are), so
## the chamber is as large as its hall (10 to 16 m across). Nothing else
## spawns in it (CaveSpawns). A chamber whose element has no warden built yet
## stands empty; its warden comes when it is built, with no change to the
## cave. Pure data from the world seed, the rift's id and the cave's finds,
## the same on every host and on every visit.

## Caves from this tier on hold a chamber (0 easy, 1 medium, 2 hard).
const FROM_TIER := 1
## Pillars per chamber (from, to), on a ring at RING of the hall's radius;
## a spot the floor does not carry falls back to the next share of RINGS.
const PILLARS := Vector2i(4,6)
const RINGS := [0.6,0.5,0.7]
## A spot no ring carries is tried this share of the way to its neighbours
## (either side); below PILLARS.x the gaps between them are filled too.
const NUDGES := [0.0,0.25,-0.25]
const GAP := 0.5
## Two pillars stand at least this far apart (m).
const PILLAR_APART := 2.0
## A pillar keeps this far from every find and from the hall's walls (m).
const FIND_CLEAR := 1.5
const WALL_CLEAR := 1.0
## Placeholder pillars, as on the elementals' test stage (ElementalStage).
const PILLAR_RADIUS := 0.45
const PILLAR_HEIGHT := 2.4
## The warden's key: its calm and return lie under it in the world's list of
## defeated spawns (CaveResidents, A4.8 boss rooms, user 2026-10-24). Under
## the old rule a slain warden left it in its chamber's chunk's removed set
## for good; such a key reads as calmed once (CaveResidents.READ_KEY). Its
## calm is never given up for a creature's cooldown (DuskrootWorld.mark_defeated).
const WARDEN_PREFIX := "warden@"
const SLAIN_KEY := WARDEN_PREFIX+"%s"
## Its tier as the elemental names it (ElementalActor.tier; its ore by tier
## is ElementalDrops.ORE).
const TIER_NAMES := {1:"medium",2:"hard"}

## The chamber of the cave `finds` belongs to, or {} for an easy cave or one
## without a hall beyond the arrival: {room, centre (m), radius (m), level
## (steps), storey, element, key (SLAIN_KEY), chunk (of its centre), pillars
## (Array[Vector2], m)}; a boss hall (CaveLayout.BOSS_VERSION on) adds its
## anteroom's room (ante), the seal (seal: its centre, inward: the way into
## the hall, along: the way across the neck) and its room plan (BossRoom:
## template, props, lava), whose cover pillars are its pillars.
static func of(seed: WorldSeed, finds: CaveFinds) -> Dictionary:
	if seed==null or finds==null or finds.layout==null: return {}
	var layout := finds.layout
	var deepest := layout.chamber_room()
	if deepest<0: return {}
	var hall: Dictionary = layout.rooms[deepest]
	var centre: Vector2 = hall.centre
	if layout.boss==deepest: return _boss(seed,layout,hall)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed.domain_hash("cave-chamber","%s|%d" % [layout.id,layout.tier]).substr(0,15).hex_to_int()
	var count := rng.randi_range(PILLARS.x,PILLARS.y)
	var turn := rng.randf_range(0.0,TAU)
	var pillars: Array[Vector2] = []
	for index in range(count):
		_place(pillars,layout,finds,hall,turn,count,index,NUDGES)
	# Fewer than the least the user named: the gaps between them are tried.
	for index in range(count):
		if pillars.size()>=PILLARS.x: break
		_place(pillars,layout,finds,hall,turn,count,index,[GAP])
	return {"room":deepest,"centre":centre,"radius":float(hall.radius),"level":int(hall.level),"storey":int(hall.storey),
		"element":layout.element,"key":SLAIN_KEY % layout.id,"chunk":chunk_of(centre),"pillars":pillars}

## A boss hall's chamber: its room plan, its cover pillars as its pillars.
static func _boss(seed: WorldSeed, layout: CaveLayout, hall: Dictionary) -> Dictionary:
	var room := BossRoom.plan(seed,layout)
	var pillars: Array[Vector2] = []
	for prop: Dictionary in room.props:
		if str(prop.role)==BossRoomKit.COVER: pillars.append(Vector2(prop.x,prop.z))
	var centre: Vector2 = hall.centre
	return {"room":layout.boss,"centre":centre,"radius":float(hall.radius),"level":int(hall.level),"storey":int(hall.storey),
		"element":layout.element,"key":SLAIN_KEY % layout.id,"chunk":chunk_of(centre),"pillars":pillars,
		"ante":layout.ante,"seal":layout.seal_centre,"inward":layout.seal_inward,"along":layout.seal_along,
		"template":room.template,"props":room.props,"lava":room.lava}

## The `index`th of `count` pillars round the hall, at the first of its
## `nudges` and RINGS that carries one; none where nothing does.
static func _place(pillars: Array[Vector2], layout: CaveLayout, finds: CaveFinds, hall: Dictionary, turn: float, count: int, index: int, nudges: Array) -> void:
	var centre: Vector2 = hall.centre
	for nudge: float in nudges:
		var angle := turn+TAU*(float(index)+nudge)/float(count)
		for share: float in RINGS:
			var spot := centre+Vector2.from_angle(angle)*float(hall.radius)*share
			if _stands(layout,finds,spot,int(hall.level)) and not pillars.any(func(other: Vector2) -> bool: return other.distance_to(spot)<PILLAR_APART):
				pillars.append(spot)
				return

## Whether a pillar may stand at `spot`: the hall's own floor round it (no
## wall within WALL_CLEAR, no liquid's reach: CaveWaters.wet) and no find
## within FIND_CLEAR.
static func _stands(layout: CaveLayout, finds: CaveFinds, spot: Vector2, floor: int) -> bool:
	for offset: Vector2 in [Vector2.ZERO,Vector2(WALL_CLEAR,0.0),Vector2(-WALL_CLEAR,0.0),Vector2(0.0,WALL_CLEAR),Vector2(0.0,-WALL_CLEAR)]:
		var cell := Vector2i(floori((spot.x+offset.x)/CaveLayout.CELL),floori((spot.y+offset.y)/CaveLayout.CELL))
		if not layout.carved(cell.x,cell.y) or layout.level(cell.x,cell.y)!=floor: return false
		if layout.waters!=null and layout.waters.wet(cell): return false
	return not finds.finds.any(func(find: Dictionary) -> bool: return Vector2(find.x,find.z).distance_to(spot)<FIND_CLEAR)

## The edit chunk of `point` (the removed set's, TerrainEdits).
static func chunk_of(point: Vector2) -> Vector2i:
	return TerrainEdits.chunk_of(TerrainEdits.column_at(point.x,point.y))
