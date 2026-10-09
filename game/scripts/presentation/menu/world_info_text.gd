class_name WorldInfoText
extends RefCounted
## Menu texts for a world's dates and play time (A4.95): created (from the
## descriptor), last played and play time (from WorldStats). Unknown values
## show a dash. All times are shown in the system's time zone.

const SECONDS_PER_DAY := 86400
const SECONDS_PER_HOUR := 3600
const SECONDS_PER_MINUTE := 60
## "Just now" covers the minutes after leaving a world.
const JUST_NOW_SECONDS := 300

static func _t(key: String) -> String:
	return DuskrootLocale.t(key)

static func unknown() -> String:
	return _t("WORLD_INFO_UNKNOWN")

## Minutes east of UTC; tests pass their own.
static func system_bias_minutes() -> int:
	return int(Time.get_time_zone_from_system().bias)

static func date(unix: int, bias_minutes: int = system_bias_minutes()) -> String:
	if unix<=0: return unknown()
	var parts := Time.get_datetime_dict_from_unix_time(unix+bias_minutes*SECONDS_PER_MINUTE)
	return _t("WORLD_INFO_DATE").format({"day":"%02d" % int(parts.day),"month":"%02d" % int(parts.month),"year":"%04d" % int(parts.year)})

## Relative for the recent past, the date beyond a week.
static func last_played(stats: WorldStats, now_unix: int = int(Time.get_unix_time_from_system()), bias_minutes: int = system_bias_minutes()) -> String:
	if stats==null or not stats.known() or stats.last_played_unix<=0: return unknown()
	var shift := bias_minutes*SECONDS_PER_MINUTE
	var days := floori(float(now_unix+shift)/SECONDS_PER_DAY)-floori(float(stats.last_played_unix+shift)/SECONDS_PER_DAY)
	if now_unix-stats.last_played_unix<JUST_NOW_SECONDS and days<=0: return _t("WORLD_INFO_JUST_NOW")
	if days<=0: return _t("WORLD_INFO_TODAY")
	if days==1: return _t("WORLD_INFO_YESTERDAY")
	if days<=7: return _t("WORLD_INFO_DAYS_AGO") % days
	return date(stats.last_played_unix,bias_minutes)

static func play_time(stats: WorldStats) -> String:
	if stats==null or not stats.known(): return unknown()
	var hours := floori(stats.play_seconds/SECONDS_PER_HOUR)
	var minutes := floori((stats.play_seconds-float(hours)*SECONDS_PER_HOUR)/SECONDS_PER_MINUTE)
	if hours<=0: return _t("WORLD_INFO_PLAY_MINUTES") % minutes
	return _t("WORLD_INFO_PLAY_HOURS") % [hours,minutes]

## List row: "2 days ago · 14 h 32 min".
static func short_line(stats: WorldStats, now_unix: int = int(Time.get_unix_time_from_system())) -> String:
	return "%s  ·  %s" % [last_played(stats,now_unix),play_time(stats)]

## Selected world: "Created 14.09.2026 · Last played 2 days ago · 14 h 32 min".
static func full_line(descriptor: WorldDescriptor, stats: WorldStats, now_unix: int = int(Time.get_unix_time_from_system())) -> String:
	return "%s  ·  %s  ·  %s" % [_t("WORLD_INFO_CREATED") % date(descriptor.created_unix),
		_t("WORLD_INFO_LAST_PLAYED") % last_played(stats,now_unix),play_time(stats)]
