extends SceneTree

const World = preload("res://scripts/gameplay/duskroot_world.gd")
const Saves = preload("res://scripts/persistence/save_system.gd")
const Schema = preload("res://scripts/gameplay/save_schema.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if ok:
		print("PASS: "+message)
	else:
		failures += 1
		push_error("FAIL: "+message)

func write_fixture(path: String, content: String) -> void:
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(content)
	file.close()

func envelope(state: Dictionary) -> String:
	var content := JSON.stringify(state)
	return JSON.stringify({"format":"duskroot","data":content,"checksum":content.sha256_text()})

func run() -> void:
	var folder := "user://test_runs/schema3_"+Crypto.new().generate_random_bytes(8).hex_encode()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var path := folder+"/new.json"
	var save := Saves.new(path)
	var world := World.new()
	check(not save.load_game().ok and not FileAccess.file_exists(path),"Missing save does not create or invent state")
	check(save.save_game(world.state).ok,"Schema 4 writes a verified atomic snapshot")
	var loaded := save.load_game()
	check(loaded.ok and loaded.state==world.state and loaded.state.schema is int and not loaded.recovered,"Roundtrip is exact and JSON integers normalize")
	world.tick(1)
	check(save.save_game(world.state).ok and save.read_file(path+".bak1").state.minute==360,"Second commit preserves prior generation")
	world.tick(1)
	check(save.save_game(world.state).ok and save.read_file(path+".bak2").state.minute==360,"Third commit rotates two verified backups")
	var committed := FileAccess.get_file_as_string(path)
	write_fixture(path+".tmp","interrupted")
	check(save.load_game().state==world.state and FileAccess.get_file_as_string(path)==committed,"Interrupted temp cannot replace committed save")
	write_fixture(path,"corrupt")
	loaded = save.load_game()
	check(loaded.ok and loaded.recovered and loaded.state.minute==364,"Corrupt primary recovers last verified backup")
	check(save.save_game(loaded.state).ok and save.read_file(path+".bak1").state.minute==364,"Save after recovery does not rotate corruption over backup")
	for field: String in ["seed","revision","day","minute"]:
		for bad in [true,"1",-1,1.5,NAN,INF]:
			var invalid := world.state.duplicate(true)
			invalid[field] = bad
			var before := FileAccess.get_file_as_string(path)
			check(not save.save_game(invalid).ok and FileAccess.get_file_as_string(path)==before,"Invalid field cannot touch save: "+field+" / "+str(bad))
	var invalid := world.state.duplicate(true)
	invalid.players.local.extra = 1
	check(not save.save_game(invalid).ok,"Unknown private fields fail closed")
	invalid = world.state.duplicate(true)
	invalid.extra = 1
	check(not save.save_game(invalid).ok,"Unknown world fields fail closed")
	for schema: int in [1,2,7]:
		var legacy_path := folder+"/legacy%d.json" % schema
		var legacy := world.state.duplicate(true)
		legacy.schema = schema
		var raw := envelope(legacy)
		write_fixture(legacy_path,raw)
		var selected := Saves.new(legacy_path)
		check(selected.load_game().get("code")=="INCOMPATIBLE_SCHEMA","Schema is explicitly incompatible: "+str(schema))
		check(not selected.save_game(world.state).ok and FileAccess.get_file_as_string(legacy_path)==raw,"Incompatible existing save is byte-preserved: "+str(schema))
	# Schema 3 imports read-only with default vitals and is never rewritten.
	var v3_path := folder+"/v3.json"
	var v3 := world.state.duplicate(true)
	v3.schema = 3
	v3.players.local.erase("vitals")
	v3.players.local.erase("entity")
	v3.erase("mobs")
	var v3_raw := envelope(v3)
	write_fixture(v3_path,v3_raw)
	var v3_save := Saves.new(v3_path)
	var imported := v3_save.load_game()
	check(imported.ok and imported.migrated and imported.state.schema==6 and PlayerVitalsState.valid_data(imported.state.players.local.vitals) and imported.state.mobs==World.empty_mobs() and imported.state.players.local.entity.origin=="migrated","Schema 3 upgrades in memory with default vitals, a migrated player entity and empty mob memory")
	check(not v3_save.save_game(imported.state).ok and FileAccess.get_file_as_string(v3_path)==v3_raw,"Schema-3 file is byte-preserved, never rewritten")
	check(Saves.write_protected(Saves.PREVIOUS_PATH) and Saves.write_protected(Saves.OLDER_PATH) and Saves.write_protected(Saves.OLDEST_PATH) and not Saves.write_protected(Saves.DEFAULT_PATH),"Previous default paths (v5, v4, v3) are write-protected")
	# Schema 4 imports read-only; schema 5 persists the companion and cooldowns.
	var v4_path := folder+"/v4.json"
	var v4 := world.state.duplicate(true)
	v4.schema = 4
	v4.players.local.erase("entity")
	v4.erase("mobs")
	var v4_raw := envelope(v4)
	write_fixture(v4_path,v4_raw)
	var v4_save := Saves.new(v4_path)
	var v4_loaded := v4_save.load_game()
	check(v4_loaded.ok and v4_loaded.migrated and v4_loaded.state.schema==6 and v4_loaded.state.mobs==World.empty_mobs(),"Schema 4 upgrades in memory to schema 6")
	check(not v4_save.save_game(v4_loaded.state).ok and FileAccess.get_file_as_string(v4_path)==v4_raw,"Schema-4 file is byte-preserved, never rewritten")
	# Schema 5 (vitals + mob memory, no entity) imports read-only too.
	var v5_path := folder+"/v5.json"
	var v5 := world.state.duplicate(true)
	v5.schema = 5
	v5.players.local.erase("entity")
	var v5_raw := envelope(v5)
	write_fixture(v5_path,v5_raw)
	var v5_save := Saves.new(v5_path)
	var v5_loaded := v5_save.load_game()
	check(v5_loaded.ok and v5_loaded.migrated and v5_loaded.state.schema==6 and PlayerEntity.valid_data(v5_loaded.state.players.local.entity,"local"),"Schema 5 upgrades in memory with a default player entity")
	check(not v5_save.save_game(v5_loaded.state).ok and FileAccess.get_file_as_string(v5_path)==v5_raw,"Schema-5 file is byte-preserved, never rewritten")
	var mob_world := World.new(4242)
	check(mob_world.set_companion("moosling@0,0","nature") and mob_world.mark_defeated("slime@3,2",mob_world.total_minutes()+480,2),"Authority records companion and cooldown")
	var mob_path := folder+"/mobs.json"
	var mob_save := Saves.new(mob_path)
	check(mob_save.save_game(mob_world.state).ok,"Schema-6 state with mob memory saves")
	var mob_loaded := mob_save.load_game()
	check(mob_loaded.ok and mob_loaded.state==mob_world.state and mob_loaded.state.mobs.companion.spawn_id=="moosling@0,0" and mob_loaded.state.mobs.defeated["slime@3,2"].generation==2,"Companion and cooldown survive a save roundtrip")
	var bad_mobs := mob_world.state.duplicate(true)
	bad_mobs.mobs.companion.element = "plasma"
	check(not Schema.validate(bad_mobs),"Invalid companion element is rejected")
	var bad_vitals := world.state.duplicate(true)
	bad_vitals.players.local.vitals.stamina = 500.0
	check(not save.save_game(bad_vitals).ok,"Out-of-range vitals fail closed")
	bad_vitals.players.local.vitals.stamina = NAN
	check(not save.save_game(bad_vitals).ok,"Non-finite vitals fail closed")
	# Never inspect original save bytes: path guards must reject before FileAccess.
	var protected := Saves.new(Saves.PROTECTED_LEGACY_PATH)
	check(not protected.save_game(world.state).ok and not protected.read_file(Saves.PROTECTED_LEGACY_PATH).ok,"Original user save is neither opened nor overwritten")
	check(Saves.protected_path("user://duskroot/saves/../saves/hearth.json.bak1") and not Saves.protected_path(Saves.DEFAULT_PATH),"Normalized legacy path/generations protected; new path distinct")
	check(protected.copy_atomic(path,Saves.PROTECTED_LEGACY_PATH)==ERR_UNAUTHORIZED,"Atomic-copy helper cannot overwrite protected save")
	var malformed_path := folder+"/malformed.json"
	for malformed: String in ["{",JSON.stringify({"format":"other"}),JSON.stringify({"format":"duskroot","data":"{}","checksum":"bad"}),envelope({"schema":4})]:
		write_fixture(malformed_path,malformed)
		check(not save.read_file(malformed_path).ok,"Malformed/checksum/shape failure rejects without state")
	write_fixture(malformed_path,"x".repeat(Saves.MAX_BYTES+1))
	check(not save.read_file(malformed_path).ok,"Oversized save rejected before parsing")
	for file: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(folder.path_join(file)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
	print("SAVE SYSTEM: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
