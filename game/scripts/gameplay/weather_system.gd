extends RefCounted

static func for_day(seed_value: int, day: int) -> String:
	# Integer-only schedule; isolated from scene RNG and stable over saves.
	var sample := (seed_value*48271+day*69621)%2147483647%7
	return "rain" if sample<2 else ("cloudy" if sample<4 else "clear")
