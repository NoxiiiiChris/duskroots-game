class_name AmbienceDirector
extends Node
## Layered ambience loops (A8, user decisions 2026-09-30). Every frame the
## session reports where the local player is (biome, indoors) and the
## authority clock and weather; the director turns that into target weights
## per loop and eases the audible weights towards them, so biome changes,
## day/night, the dusk layer, weather, entering a house, a cave and deep
## ground all crossfade.
## Presentation only: weights are derived, nothing is saved or synced.

## Surface biome (terrain presenter ids) -> ambience family.
const BIOME_FAMILY := {
	"grass": "meadow", "grove": "meadow", "forest": "meadow", "stone": "meadow",
	"beach": "meadow", "water": "meadow", "swamp": "swamp", "magic": "magic",
	"snow": "snow", "ice": "snow", "desert": "desert", "ash": "volcano", "volcano": "volcano",
}
const DEFAULT_FAMILY := "meadow"
## Weather state (weather_system.gd: clear, cloudy, rain) -> outdoor loop
## and the loop heard from inside a house. Rain falls as snow drift in the
## snow family.
const WEATHER_OUTDOOR := {"cloudy": &"sfx_wx_wind_soft", "rain": &"sfx_wx_rain_light"}
const WEATHER_OUTDOOR_SNOW := {"cloudy": &"sfx_wx_wind_soft", "rain": &"sfx_wx_snow_drift"}
const WEATHER_INDOOR := {"rain": &"sfx_wx_rain_roof"}
const ROOM_TONE := &"sfx_amb_room"
## Outdoor layers heard through the walls.
const INDOOR_OUTSIDE_WEIGHT := 0.25
## Peak weight of the dusk layer at the middle of the dusk/dawn fade.
const DUSK_PEAK := 0.9
## Weights ease towards their target at this rate (per second).
const EASE_PER_S := 0.5
const SILENT_WEIGHT := 0.001
## Layer gain on the Ambience bus (loops are normalised to -24 LUFS).
const LAYER_DB := -2.0
## Unease (user 2026-09-30: place + night): far one-shots around the
## listener, never by day outside the magic family.
const STINGERS: Array[StringName] = [&"sfx_mys_night_branch",&"sfx_mys_night_call",&"sfx_mys_distant_voice"]
const STINGER_NIGHT := 0.6
const STINGER_NIGHT_S := Vector2(70.0,180.0)
const STINGER_MAGIC_DAY_S := Vector2(150.0,320.0)
const STINGER_DISTANCE_M := Vector2(14.0,22.0)
## Caves (A4.8 phase end, user 2026-10-29): in a cave the surface's layers,
## its weather, the room tone and the night's stingers fall silent; the
## cave's own loop takes their place, the shallow one near its way out and
## the deep one farther in (`cave_depth`, 0..1), its accents (drips,
## trickling grit, a rumble, the cave's breath) fall round the listener now
## and then, and steps and actions get the cave's room (CaveReverb).
const NO_CAVE := -1.0
const CAVE_SHALLOW := &"sfx_cave_shallow"
const CAVE_DEEP := &"sfx_cave_deep"
## Accent -> its share of the picks.
const CAVE_ACCENTS := {&"sfx_cave_drip":0.5,&"sfx_cave_trickle":0.2,&"sfx_cave_rumble":0.15,&"sfx_cave_breath":0.15}
const CAVE_ACCENT_S := Vector2(5.0,16.0)
const CAVE_ACCENT_DISTANCE_M := Vector2(3.0,12.0)
## Deep ground (A4.8 depth, user 2026-10-29: wide and hollow): the gorge wind
## follows how deep the listener stands below the ground round it (`gorge`,
## 0..1); from ECHO_FROM on a stone falls far down now and then.
const GORGE_WIND := &"sfx_amb_gorge_wind_loop"
const DEEP_ECHO := &"sfx_amb_deep_echo"
const ECHO_FROM := 0.6
const ECHO_S := Vector2(45.0,120.0)
const ECHO_DISTANCE_M := Vector2(10.0,20.0)

var audio: AudioDirector
var _weights := {}
var _players := {}
var _targets := {}
## Accent -> seconds until it falls due (none: it waits anew).
var _waits := {}
var reverb: CaveReverb
## Water and not-yet-resident chunks keep the last land family.
var _family := DEFAULT_FAMILY
## family -> [day, night, dusk] loop ids (built once per family).
var _family_ids := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	reverb = CaveReverb.new()
	add_child(reverb)

func configure(director: AudioDirector) -> void:
	audio = director

## Called by the session each frame for the local player: `cave_depth` how
## far into a cave it stands (NO_CAVE outside one), `gorge` how deep below
## the ground round it.
func update_state(biome: String, night_factor: float, weather: String, indoors: bool, listener: Vector3, delta: float, cave_depth: float = NO_CAVE, gorge: float = 0.0) -> void:
	if BIOME_FAMILY.has(biome) and biome!="water": _family = BIOME_FAMILY[biome]
	if cave_depth>=0.0:
		_in_cave(clampf(cave_depth,0.0,1.0),listener,delta)
		return
	if reverb!=null: reverb.goal = 0.0
	_waits.erase(&"cave")
	var family := _family
	var outside := INDOOR_OUTSIDE_WEIGHT if indoors else 1.0
	var night := clampf(night_factor,0.0,1.0)
	_update_stingers(family,night,indoors,listener,delta)
	_targets.clear()
	var ids := _ids_of(family)
	_targets[ids[0]] = (1.0-night)*outside
	_targets[ids[1]] = night*outside
	# The dusk layer peaks in the middle of every dusk and dawn fade.
	_targets[ids[2]] = sin(night*PI)*DUSK_PEAK*outside
	var outdoor: Dictionary = WEATHER_OUTDOOR_SNOW if family=="snow" else WEATHER_OUTDOOR
	if outdoor.has(weather): _targets[outdoor[weather]] = outside
	if indoors:
		_targets[ROOM_TONE] = 1.0
		if WEATHER_INDOOR.has(weather) and family!="snow": _targets[WEATHER_INDOOR[weather]] = 1.0
	var deep := clampf(gorge,0.0,1.0)
	if deep>SILENT_WEIGHT: _targets[GORGE_WIND] = deep*outside
	if deep<ECHO_FROM or indoors: _waits.erase(&"echo")
	elif _due(&"echo",ECHO_S,delta): _scatter(DEEP_ECHO,listener,ECHO_DISTANCE_M)

## Silences everything (title screen, world closed).
func clear() -> void:
	_targets.clear()
	_waits.clear()
	if reverb!=null: reverb.goal = 0.0

## In a cave only the cave sounds: its loops by how far in, its accents and its room.
func _in_cave(deep: float, listener: Vector3, delta: float) -> void:
	_targets.clear()
	_waits.erase(&"stinger")
	_waits.erase(&"echo")
	_targets[CAVE_SHALLOW] = 1.0-deep
	_targets[CAVE_DEEP] = deep
	if reverb!=null: reverb.goal = 1.0
	if _due(&"cave",CAVE_ACCENT_S,delta): _scatter(_pick(CAVE_ACCENTS),listener,CAVE_ACCENT_DISTANCE_M)

func _update_stingers(family: String, night: float, indoors: bool, listener: Vector3, delta: float) -> void:
	var range_s := STINGER_NIGHT_S if night>=STINGER_NIGHT else (STINGER_MAGIC_DAY_S if family=="magic" else Vector2.ZERO)
	if range_s==Vector2.ZERO or indoors:
		_waits.erase(&"stinger")
		return
	if _due(&"stinger",range_s,delta): _scatter(STINGERS.pick_random(),listener,STINGER_DISTANCE_M)

## Counts an accent's wait down; true when it falls due (its wait starts anew).
func _due(accent: StringName, range_s: Vector2, delta: float) -> bool:
	var wait: float = _waits.get(accent,-1.0)
	if wait<0.0: wait = randf_range(range_s.x,range_s.y)
	wait -= delta
	var due := wait<=0.0
	_waits[accent] = randf_range(range_s.x,range_s.y) if due else wait
	return due

## One accent at a random point `distance` m round the listener.
func _scatter(id: StringName, listener: Vector3, distance: Vector2) -> void:
	var angle := randf()*TAU
	audio.play(id,listener+Vector3(cos(angle),0.0,sin(angle))*randf_range(distance.x,distance.y))

## An accent picked by its share.
static func _pick(shares: Dictionary) -> StringName:
	var roll := randf()
	for id: StringName in shares:
		roll -= float(shares[id])
		if roll<=0.0: return id
	return shares.keys().back()

func _process(delta: float) -> void:
	if audio==null: return
	var step := EASE_PER_S*delta
	for id: StringName in _targets:
		if not _weights.has(id) and float(_targets[id])>SILENT_WEIGHT: _weights[id] = 0.0
	for id: StringName in _weights.keys():
		var target: float = _targets.get(id,0.0)
		var weight := move_toward(float(_weights[id]),target,step)
		_weights[id] = weight
		if weight<=SILENT_WEIGHT and target<=SILENT_WEIGHT:
			_release(id)
			continue
		var player := _player(id)
		if player!=null: player.volume_db = linear_to_db(weight)+LAYER_DB

func _ids_of(family: String) -> Array:
	if not _family_ids.has(family):
		_family_ids[family] = [StringName("sfx_amb_%s_day" % family),StringName("sfx_amb_%s_night" % family),StringName("sfx_amb_%s_dusk" % family)]
	return _family_ids[family]

func _player(id: StringName) -> AudioStreamPlayer:
	if _players.has(id): return _players[id]
	var stream := audio.catalogue.stream(id)
	if stream==null:
		_players[id] = null
		return null
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = AudioSettingsAdapter.BUS_AMBIENCE
	player.volume_db = linear_to_db(SILENT_WEIGHT)
	add_child(player)
	# Start at a random point so two sessions never sound identical.
	player.play(randf()*stream.get_length())
	_players[id] = player
	return player

func _release(id: StringName) -> void:
	_weights.erase(id)
	var player: AudioStreamPlayer = _players.get(id)
	_players.erase(id)
	if player!=null: player.queue_free()
