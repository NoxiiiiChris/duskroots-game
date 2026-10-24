extends SceneTree
## The world's one wind (WorldWind, visual-finish.md §16.3 item 7, pulled
## forward as a foundation 2026-10-23). Headless, no world:
##   * the project's shader globals start at WorldWind's values, which are
##     the gust uniforms' old material defaults (the picture stays exact);
##   * the same seed, minute and weather give the same wind, and the
##     direction and gust bands are today's at every seed and minute;
##   * the weather sets the strength as before (clear 1, cloudy 1.5, rain
##     1.8, an unknown weather 1, a cave 0) and the rain only in rain;
##   * the shown wind moves one unit per EASE_SECONDS as before, drops to a
##     cave's still air at once and eases back outside;
##   * one source: the include declares the four globals and no shader under
##     res:// declares the retired gust uniforms of its own again.

const INCLUDE := "res://scripts/world/wind_gusts.gdshaderinc"
const SHADER_ROOT := "res://"
const SHADER_EXTENSIONS := ["gdshader","gdshaderinc"]
## The material uniforms the globals replaced; no shader may declare them again.
const RETIRED_UNIFORMS := ["gust_dir","gust_metres","gust_speed","gust_width"]
const SKIPPED_DIRECTORY := "res://.godot"
const SEEDS := [0,7,48271,2147483646]
const MINUTES := [0.0,360.0,719.5,1439.0]
const WEATHERS := ["clear","cloudy","rain"]
const STEP := 1.0/60.0

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_globals()
	_determinism()
	_weather()
	_easing()
	_one_source()
	print("WORLD WIND TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _global(name: StringName) -> Variant:
	var entry: Variant = ProjectSettings.get_setting("shader_globals/"+String(name))
	return entry.get("value") if entry is Dictionary else null

func _globals() -> void:
	check(_global(WorldWind.GLOBAL_DIRECTION)==WorldWind.DIRECTION,"world_wind_dir starts at the old gust_dir (%s)" % str(_global(WorldWind.GLOBAL_DIRECTION)))
	check(_global(WorldWind.GLOBAL_GUST)==Vector3(11.0,2.4,0.2),"world_gust starts at the old gust_metres, gust_speed, gust_width (%s)" % str(_global(WorldWind.GLOBAL_GUST)))
	check(_global(WorldWind.GLOBAL_GUST)==Vector3(WorldWind.GUST_METRES,WorldWind.GUST_SPEED,WorldWind.GUST_WIDTH),"world_gust starts at WorldWind's gust bands")
	check(_global(WorldWind.GLOBAL_STRENGTH)==WorldWind.CALM_STRENGTH,"world_wind starts at a clear day's breeze")
	check(_global(WorldWind.GLOBAL_RAIN)==0.0,"world_rain starts dry")
	var shown := WorldWind.new()
	check(shown.direction==WorldWind.DIRECTION and shown.gust==Vector3(WorldWind.GUST_METRES,WorldWind.GUST_SPEED,WorldWind.GUST_WIDTH) and shown.strength==WorldWind.CALM_STRENGTH and shown.rain==0.0,"a new shown wind starts at the globals' values")
	check(shown.along().is_normalized() and shown.along().is_equal_approx(Vector2(0.94,0.33).normalized()),"along() is the unit direction")

func _same(a: WorldWind, b: WorldWind) -> bool:
	return a.direction==b.direction and a.gust==b.gust and a.strength==b.strength and a.rain==b.rain and a.in_cave==b.in_cave

func _determinism() -> void:
	var all_same := true
	var all_today := true
	for seed_value: int in SEEDS:
		for minute: float in MINUTES:
			for weather: String in WEATHERS:
				var first := WorldWind.target(seed_value,minute,weather,false)
				if not _same(first,WorldWind.target(seed_value,minute,weather,false)): all_same = false
				if first.direction!=WorldWind.DIRECTION or first.gust!=Vector3(WorldWind.GUST_METRES,WorldWind.GUST_SPEED,WorldWind.GUST_WIDTH): all_today = false
	check(all_same,"the same seed, minute and weather give the same wind")
	check(all_today,"the direction and gust bands are today's at every seed and minute")
	var by_seed := true
	for weather: String in WEATHERS:
		if not _same(WorldWind.target(SEEDS[0],MINUTES[1],weather,false),WorldWind.target(SEEDS[2],MINUTES[3],weather,false)): by_seed = false
	check(by_seed,"another seed or minute under the same weather gives the same wind")

func _weather() -> void:
	for weather: String in WorldWind.STRENGTH_BY_WEATHER:
		var wind := WorldWind.target(SEEDS[1],MINUTES[1],weather,false)
		check(wind.strength==float(WorldWind.STRENGTH_BY_WEATHER[weather]),"%s blows at %.2f (%.2f)" % [weather,float(WorldWind.STRENGTH_BY_WEATHER[weather]),wind.strength])
		check(wind.rain==(1.0 if weather=="rain" else 0.0),"%s rains only in rain" % weather)
	check(WorldWind.STRENGTH_BY_WEATHER=={"clear":1.0,"cloudy":1.5,"rain":1.8},"the strengths per weather are today's")
	check(WorldWind.target(SEEDS[1],MINUTES[1],"storm",false).strength==WorldWind.CALM_STRENGTH,"an unknown weather blows like a clear day")
	var cave := WorldWind.target(SEEDS[1],MINUTES[1],"rain",true)
	check(cave.strength==WorldWind.CAVE_STRENGTH and cave.rain==1.0,"a cave has no wind; the rain outside still counts")

## Steps the shown wind towards `goal` for `seconds` at 60 frames a second.
func _run(shown: WorldWind, goal: WorldWind, seconds: float) -> void:
	for _i in range(roundi(seconds/STEP)): shown.follow(goal,STEP)

func _easing() -> void:
	var shown := WorldWind.new()
	var rain := WorldWind.target(SEEDS[1],MINUTES[1],"rain",false)
	_run(shown,rain,1.0)
	var expected := WorldWind.CALM_STRENGTH+1.0/WorldWind.EASE_SECONDS
	check(is_equal_approx(shown.strength,expected) and is_equal_approx(shown.rain,1.0/WorldWind.EASE_SECONDS),"one second into rain the wind is %.3f and the rain %.3f (%.3f, %.3f)" % [expected,1.0/WorldWind.EASE_SECONDS,shown.strength,shown.rain])
	_run(shown,rain,WorldWind.EASE_SECONDS)
	check(shown.strength==1.8 and shown.rain==1.0,"after EASE_SECONDS the wind is the rain's")
	shown.follow(WorldWind.target(SEEDS[1],MINUTES[1],"rain",true),STEP)
	check(shown.strength==WorldWind.CAVE_STRENGTH,"entering a cave stills the wind at once")
	shown.follow(rain,STEP)
	check(shown.strength>WorldWind.CAVE_STRENGTH and shown.strength<1.8,"back outside the wind eases in (%.3f)" % shown.strength)
	var clear := WorldWind.target(SEEDS[1],MINUTES[1],"clear",false)
	_run(shown,clear,WorldWind.EASE_SECONDS*2.0)
	check(shown.strength==WorldWind.CALM_STRENGTH and shown.rain==0.0,"the clear day's breeze returns")

func _one_source() -> void:
	var include := FileAccess.get_file_as_string(INCLUDE)
	for declaration: String in ["global uniform vec2 world_wind_dir;","global uniform float world_wind;","global uniform vec3 world_gust;","global uniform float world_rain;"]:
		check(include.contains(declaration),"the include declares %s" % declaration)
	var offenders: Array[String] = []
	for path: String in _shaders(SHADER_ROOT):
		var source := FileAccess.get_file_as_string(path)
		for uniform_name: String in RETIRED_UNIFORMS:
			var at := RegEx.create_from_string("\\buniform\\s+\\w+\\s+%s\\b" % uniform_name)
			if at.search(source)!=null: offenders.append("%s (%s)" % [path,uniform_name])
	check(offenders.is_empty(),"no shader keeps a wind of its own: %s" % ", ".join(offenders))

func _shaders(directory: String) -> Array[String]:
	var found: Array[String] = []
	if directory==SKIPPED_DIRECTORY: return found
	var dir := DirAccess.open(directory)
	if dir==null: return found
	for file: String in dir.get_files():
		if file.get_extension() in SHADER_EXTENSIONS: found.append(directory.path_join(file))
	for sub: String in dir.get_directories(): found.append_array(_shaders(directory.path_join(sub)))
	return found
