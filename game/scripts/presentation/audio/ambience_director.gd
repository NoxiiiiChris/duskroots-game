class_name AmbienceDirector
extends Node
## Layered ambience loops (A8, user decisions 2026-09-30). Every frame the
## session reports where the local player is (biome, indoors) and the
## authority clock and weather; the director turns that into target weights
## per loop and eases the audible weights towards them, so biome changes,
## day/night, the dusk layer, weather and entering a house all crossfade.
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

var audio: AudioDirector
var _weights := {}
var _players := {}
var _targets := {}
var _stinger_wait := -1.0
## Water and not-yet-resident chunks keep the last land family.
var _family := DEFAULT_FAMILY
## family -> [day, night, dusk] loop ids (built once per family).
var _family_ids := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func configure(director: AudioDirector) -> void:
	audio = director

## Called by the session each frame for the local player.
func update_state(biome: String, night_factor: float, weather: String, indoors: bool, listener: Vector3, delta: float) -> void:
	if BIOME_FAMILY.has(biome) and biome!="water": _family = BIOME_FAMILY[biome]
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

## Silences everything (title screen, world closed).
func clear() -> void:
	_targets.clear()
	_stinger_wait = -1.0

func _update_stingers(family: String, night: float, indoors: bool, listener: Vector3, delta: float) -> void:
	var range_s := STINGER_NIGHT_S if night>=STINGER_NIGHT else (STINGER_MAGIC_DAY_S if family=="magic" else Vector2.ZERO)
	if range_s==Vector2.ZERO or indoors:
		_stinger_wait = -1.0
		return
	if _stinger_wait<0.0: _stinger_wait = randf_range(range_s.x,range_s.y)
	_stinger_wait -= delta
	if _stinger_wait>0.0: return
	_stinger_wait = randf_range(range_s.x,range_s.y)
	var angle := randf()*TAU
	var offset := Vector3(cos(angle),0.0,sin(angle))*randf_range(STINGER_DISTANCE_M.x,STINGER_DISTANCE_M.y)
	audio.play(STINGERS.pick_random(),listener+offset)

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
