class_name WorldWind
extends RefCounted
## The world's one wind (visual-finish.md §16.3 item 7, pulled forward as a
## foundation by the user 2026-10-23): the direction it blows over the
## ground, its strength and the gust bands that travel with it. publish()
## hands them to the global shader uniforms world_wind_dir, world_wind,
## world_gust and world_rain (project.godot [shader_globals], read through
## wind_gusts.gdshaderinc).
##
## The one source for everything that moves with the air; nothing keeps a
## wind of its own. Today the standing ground cover, the props and the
## floating leaves sway by it; the waterfall spray (WindParticles), rain,
## mist, cloud shadows, water ripples and the loose mass (W5) read it when
## they come: shaders through the globals, scripts through
## DuskrootSession.wind.
##
## Presentation only and co-op ready: target() is a pure function of the
## authority's state (the world's seed, the minute of the day, the day's
## weather) and of whether the local view is in a cave, so every client
## computes the same wind and nothing about it is sent or saved; the easing
## towards it (follow()) is the client's own. Today the direction and the
## gust bands are the same at every seed and minute (the values the
## materials had); the wind's turning arrives on these inputs with A8.5.

## The direction on the ground (x, z) the wind and its gust bands travel;
## not unit (readers normalise it: along(), wind_along()).
const DIRECTION := Vector2(0.94,0.33)
## The gust bands: their spacing (m), speed (m/s) and width (share of the
## spacing at strength 1; stronger wind widens them).
const GUST_METRES := 11.0
const GUST_SPEED := 2.4
const GUST_WIDTH := 0.2
## The strength per weather and the seconds the shown strength and rain
## take to move by one. CALM_STRENGTH (a clear day's breeze) is also the
## shown wind's start and an unknown weather's.
const STRENGTH_BY_WEATHER := {"clear":1.0,"cloudy":1.5,"rain":1.8}
const CALM_STRENGTH := 1.0
const EASE_SECONDS := 4.0
## No wind reaches a cave (user 2026-10-18: its cover, the ash ring's too,
## stands still).
const CAVE_STRENGTH := 0.0
const RAIN_WEATHER := "rain"
## The global shader uniforms (project.godot [shader_globals]).
const GLOBAL_DIRECTION := &"world_wind_dir"
const GLOBAL_STRENGTH := &"world_wind"
const GLOBAL_GUST := &"world_gust"
const GLOBAL_RAIN := &"world_rain"

var direction := DIRECTION
var strength := CALM_STRENGTH
## x the gust bands' spacing (m), y their speed (m/s), z their width.
var gust := Vector3(GUST_METRES,GUST_SPEED,GUST_WIDTH)
## 1 while it rains.
var rain := 0.0
## The local view is in a cave: the shown wind takes this one's strength at
## once, so a cave's cover never sways on.
var in_cave := false

## The wind the authority's state asks for: the world's `seed`, the
## `minute` of the day and the day's `weather`; `cave` is whether the local
## view is in a cave. The same inputs give the same wind on every client.
static func target(_seed: int, _minute: float, weather: String, cave: bool) -> WorldWind:
	var wind := WorldWind.new()
	wind.strength = CAVE_STRENGTH if cave else float(STRENGTH_BY_WEATHER.get(weather,CALM_STRENGTH))
	wind.rain = 1.0 if weather==RAIN_WEATHER else 0.0
	wind.in_cave = cave
	return wind

## Eases this shown wind towards `goal` by one per EASE_SECONDS (the
## strength at once in a cave); its direction and gust bands are taken as
## they are.
func follow(goal: WorldWind, delta: float) -> void:
	direction = goal.direction
	gust = goal.gust
	in_cave = goal.in_cave
	strength = goal.strength if goal.in_cave else move_toward(strength,goal.strength,delta/EASE_SECONDS)
	rain = move_toward(rain,goal.rain,delta/EASE_SECONDS)

## The unit direction on the ground (x, z), as the shaders read it.
func along() -> Vector2:
	return direction.normalized()

## Hands this wind to the global shader uniforms every shader reads.
func publish() -> void:
	RenderingServer.global_shader_parameter_set(GLOBAL_DIRECTION,direction)
	RenderingServer.global_shader_parameter_set(GLOBAL_STRENGTH,strength)
	RenderingServer.global_shader_parameter_set(GLOBAL_GUST,gust)
	RenderingServer.global_shader_parameter_set(GLOBAL_RAIN,rain)
