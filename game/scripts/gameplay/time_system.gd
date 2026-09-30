extends RefCounted

const DAWN := 360
const END_OF_DAY := 1440
const SLEEP_FROM := 1080
## A game day lasts 20 real minutes (user decision 2026-09-30; was 6).
const DAY_REAL_SECONDS := 1200.0
const MINUTES_PER_SECOND := 1440.0/DAY_REAL_SECONDS
const DAWN_FADE_END := 420
const NIGHT_FADE_START := 1020
const NIGHT_FULL := 1140

static func time_label(minute: int) -> String:
	return "%02d:%02d" % [minute/60,minute%60]

static func season(day: int) -> String:
	return ["Spring","Summer","Autumn","Winter"][int((day-1)/28)%4]

static func night_factor(minute: int) -> float:
	if minute < DAWN:
		return 1.0
	if minute < DAWN_FADE_END:
		return 1.0 - smoothstep(0.0, 1.0, float(minute-DAWN)/float(DAWN_FADE_END-DAWN))
	if minute < NIGHT_FADE_START:
		return 0.0
	if minute < NIGHT_FULL:
		return smoothstep(0.0, 1.0, float(minute-NIGHT_FADE_START)/float(NIGHT_FULL-NIGHT_FADE_START))
	return 1.0
