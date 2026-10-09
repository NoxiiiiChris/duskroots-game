extends SceneTree
## World statistics (A4.95), headless on a throwaway catalogue:
##   * a world without stats.json reads as unknown and shows a dash;
##   * stats are written beside the descriptor, read back, and leave the
##     descriptor byte for byte as it was (the world stays listed);
##   * a stats file this version cannot read is never overwritten;
##   * deleting the world removes its stats with it;
##   * the menu texts for dates and play time.

const ROOT := "user://duskroot_test_runs/world_stats"
## 2027-01-15 08:00:00 UTC.
const NOW := 1800000000
const DAY := 86400
const UNREADABLE_FILES := {
	"garbage":"not json",
	"extra field":"{\"schema\":1,\"last_played_unix\":5,\"play_seconds\":1.0,\"more\":true}",
	"missing field":"{\"schema\":1,\"last_played_unix\":5}",
	"newer schema":"{\"schema\":2,\"last_played_unix\":5,\"play_seconds\":1.0}",
	"negative time":"{\"schema\":1,\"last_played_unix\":5,\"play_seconds\":-1.0}",
	"fractional date":"{\"schema\":1,\"last_played_unix\":5.5,\"play_seconds\":1.0}",
	"text value":"{\"schema\":1,\"last_played_unix\":\"5\",\"play_seconds\":1.0}",
}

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
	DuskrootLocale.forced = "en"
	DuskrootLocale.apply("en")
	_clear_root()
	var catalogue := WorldCatalogue.new(ROOT)
	var created: Dictionary = catalogue.create("Stats World","4821937")
	check(created.ok,"the test world is created")
	var descriptor: WorldDescriptor = created.descriptor
	var descriptor_path := catalogue.folder_for(descriptor.world_id)+"/"+WorldCatalogue.DESCRIPTOR_FILE
	var descriptor_bytes := FileAccess.get_file_as_bytes(descriptor_path)
	var path := catalogue.stats_path(descriptor)

	# Missing file: unknown, a dash, and nothing appears on disk by reading.
	var missing := catalogue.stats(descriptor)
	check(missing.state==WorldStats.State.MISSING and not missing.known(),"a world without stats.json reads as missing")
	check(WorldInfoText.last_played(missing,NOW,0)=="–","missing stats show a dash for last played")
	check(WorldInfoText.play_time(missing)=="–","missing stats show a dash for the play time")
	check(not FileAccess.file_exists(path),"reading never creates stats.json")

	# Store and read back; the descriptor stays byte-identical and listed.
	var stats := catalogue.stats(descriptor)
	stats.add_play(125.5)
	stats.add_play(-10.0)
	stats.add_play(0.0)
	check(stats.store(path,NOW)==OK,"stats are stored")
	check(FileAccess.file_exists(path) and not FileAccess.file_exists(path+".tmp"),"stats.json exists and no temporary file is left")
	var back := catalogue.stats(descriptor)
	check(back.known() and back.last_played_unix==NOW and is_equal_approx(back.play_seconds,125.5),"stored stats read back the same")
	check(FileAccess.get_file_as_bytes(descriptor_path)==descriptor_bytes,"the descriptor is byte-identical after the stats were written")
	var listed := catalogue.list()
	check(listed.size()==1 and listed[0].world_id==descriptor.world_id and catalogue.broken.is_empty(),"the world stays listed and readable")
	back.add_play(3600.0*3.0)
	check(back.store(path,NOW+DAY)==OK and catalogue.stats(descriptor).last_played_unix==NOW+DAY,"a later save updates the stats")
	check(FileAccess.get_file_as_bytes(descriptor_path)==descriptor_bytes,"the descriptor is still byte-identical")

	# Unreadable files: reported, never overwritten.
	var second: Dictionary = catalogue.create("Unreadable Stats","77120458")
	var second_path := catalogue.stats_path(second.descriptor)
	for label: String in UNREADABLE_FILES:
		var file := FileAccess.open(second_path,FileAccess.WRITE)
		file.store_string(UNREADABLE_FILES[label])
		file.close()
		var bytes := FileAccess.get_file_as_bytes(second_path)
		var unreadable := WorldStats.read(second_path)
		check(unreadable.state==WorldStats.State.UNREADABLE and not unreadable.known(),"unreadable stats (%s) are reported" % label)
		check(WorldInfoText.play_time(unreadable)=="–","unreadable stats (%s) show a dash" % label)
		unreadable.add_play(50.0)
		check(unreadable.store(second_path,NOW)==ERR_FILE_UNRECOGNIZED,"unreadable stats (%s) are not overwritten" % label)
		var fresh := WorldStats.new()
		fresh.add_play(50.0)
		check(fresh.store(second_path,NOW)==ERR_FILE_UNRECOGNIZED,"fresh stats never replace an unreadable file (%s)" % label)
		check(FileAccess.get_file_as_bytes(second_path)==bytes,"the unreadable file (%s) is untouched" % label)
	check(catalogue.list().size()==2 and catalogue.broken.is_empty(),"a world with unreadable stats stays listed")
	check(WorldStats.new().store(ROOT+"/no_such_world/"+WorldStats.FILE,NOW)!=OK,"stats are never written outside an existing world folder")

	# Texts.
	check(WorldInfoText.date(NOW,0)=="2027-01-15","the date is formatted (got %s)" % WorldInfoText.date(NOW,0))
	check(WorldInfoText.date(NOW,-600)=="2027-01-14","the date follows the time zone")
	check(WorldInfoText.date(0,0)=="–","no date shows a dash")
	var played := WorldStats.new()
	played.state = WorldStats.State.KNOWN
	played.last_played_unix = NOW
	check(WorldInfoText.last_played(played,NOW+60,0)=="just now","a minute ago is just now")
	check(WorldInfoText.last_played(played,NOW+3600,0)=="today","an hour ago is today")
	check(WorldInfoText.last_played(played,NOW+DAY,0)=="yesterday","a day ago is yesterday")
	check(WorldInfoText.last_played(played,NOW+3*DAY,0)=="3 days ago","three days ago is counted")
	check(WorldInfoText.last_played(played,NOW+30*DAY,0)=="2027-01-15","older than a week shows the date")
	# 08:00 UTC and 17 hours later are two calendar days in UTC, one at UTC-8.
	check(WorldInfoText.last_played(played,NOW+17*3600,0)=="yesterday","the calendar day decides, not 24 hours")
	check(WorldInfoText.last_played(played,NOW+17*3600,-480)=="today","the calendar day follows the time zone")
	played.play_seconds = 59.0
	check(WorldInfoText.play_time(played)=="0 min","under a minute is 0 min")
	played.play_seconds = 41.0*60.0
	check(WorldInfoText.play_time(played)=="41 min","minutes below an hour")
	played.play_seconds = 14.0*3600.0+32.0*60.0+10.0
	check(WorldInfoText.play_time(played)=="14 h 32 min","hours and minutes")
	played.play_seconds = 3.0*3600.0+5.0*60.0
	check(WorldInfoText.play_time(played)=="3 h 05 min","minutes are padded")
	check(WorldInfoText.short_line(played,NOW+DAY)=="yesterday  ·  3 h 05 min","the list row joins last played and play time")
	DuskrootLocale.forced = "de"
	DuskrootLocale.apply("de")
	check(WorldInfoText.date(NOW,0)=="15.01.2027","the German date order")
	check(WorldInfoText.last_played(played,NOW+3*DAY,0)=="vor 3 Tagen","the German relative day")
	DuskrootLocale.forced = "en"
	DuskrootLocale.apply("en")

	# Deleting the world removes its stats; nothing else is left behind.
	var folder := catalogue.folder_for(descriptor.world_id)
	check(catalogue.delete(descriptor.world_id).ok and not DirAccess.dir_exists_absolute(folder),"deleting a world removes its stats with it")
	check(catalogue.delete(second.descriptor.world_id).ok,"a world with unreadable stats can be deleted")
	_clear_root()
	print("WORLD STATS TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

## Removes what an earlier, interrupted run may have left (test folder only).
func _clear_root() -> void:
	if not DirAccess.dir_exists_absolute(ROOT): return
	for folder: String in DirAccess.get_directories_at(ROOT):
		for sub: String in DirAccess.get_directories_at(ROOT+"/"+folder):
			for file: String in DirAccess.get_files_at(ROOT+"/"+folder+"/"+sub): DirAccess.remove_absolute(ROOT+"/"+folder+"/"+sub+"/"+file)
			DirAccess.remove_absolute(ROOT+"/"+folder+"/"+sub)
		for file: String in DirAccess.get_files_at(ROOT+"/"+folder): DirAccess.remove_absolute(ROOT+"/"+folder+"/"+file)
		DirAccess.remove_absolute(ROOT+"/"+folder)
	DirAccess.remove_absolute(ROOT)
