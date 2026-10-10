extends SceneTree
## What a save holds, byte for byte (player simulation plan, P3 and P8),
## headless and without a scene: the world authority and the save system.
##   * the same scripted play of the authority (clock, sprint, effects,
##     damage, matter, a new day) writes the bytes of the golden save;
##   * the golden save, loaded and written again, is the same bytes.
## The golden save (tests/fixtures) was written by the code before P3. The
## play is driven with the saved key of the single player, "local", on
## purpose: that key is part of the format and nothing here may change it.
## `-- --record` writes the golden save instead of comparing; like the
## trajectory's record it is only replaced after the user's release.

const WORLD := "res://scripts/gameplay/duskroot_world.gd"
const SAVES := "res://scripts/persistence/save_system.gd"
const FIXTURE := "res://tests/fixtures/save_identity_golden.save"
const FOLDER := "user://duskroot_test_runs/save_identity"
const RECORD_FLAG := "--record"
const SAVED_ACTOR := "local"
const SEED := 4711
const DELTA := 1.0/60.0
## The play: ticks, and when what happens in it.
const TICKS := 1800
const BURN_AT := 300
const HURT_AT := 600
const JUMP_EVERY := 240
const DAY_AT := 1500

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
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	var played := _save(_play(),"played.save")
	if OS.get_cmdline_user_args().has(RECORD_FLAG):
		var file := FileAccess.open(FIXTURE,FileAccess.WRITE)
		check(file!=null and not played.is_empty(),"the golden save is written")
		if file!=null:
			file.store_buffer(played)
			file.close()
			print("SAVE IDENTITY RECORD: %d bytes -> %s" % [played.size(),FIXTURE])
	else:
		var golden := FileAccess.get_file_as_bytes(FIXTURE)
		check(not golden.is_empty(),"the golden save exists")
		check(played==golden,"the same play writes the golden save's bytes (%d, golden %d)" % [played.size(),golden.size()])
		# The golden save read and written again.
		var copy := FOLDER+"/golden_copy.save"
		_remove(copy)
		var target := FileAccess.open(copy,FileAccess.WRITE)
		target.store_buffer(golden)
		target.close()
		var response: Dictionary = load(SAVES).new(copy).load_game()
		check(bool(response.ok),"the golden save loads")
		if response.ok:
			check((response.state.players as Dictionary).keys()==[SAVED_ACTOR],"its one player is keyed \"%s\"" % SAVED_ACTOR)
			check(_save(response.state,"rewritten.save")==golden,"loaded and written again it is the same bytes")
			check(FileAccess.get_file_as_bytes(copy)==golden,"loading left the file as it was")
	print("SAVE IDENTITY TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## A fixed play of the authority; returns its state.
func _play() -> Dictionary:
	var world: RefCounted = load(WORLD).new(SEED)
	check(world.choose_player_element(SAVED_ACTOR,"flame"),"the player takes an element")
	var gains := {}
	for id: String in MaterialRegistry.IDS.slice(1,5): gains[id] = 40
	world.credit_matter(SAVED_ACTOR,gains)
	check(world.learn_shape(SAVED_ACTOR,MaterialRegistry.DISCOVERABLE_SHAPES[0]),"a shape is learned")
	world.grant_xp(SAVED_ACTOR,250)
	for tick in range(TICKS):
		world.set_position(SAVED_ACTOR,Vector3(float(tick)*0.01,1.25,-float(tick)*0.02))
		world.tick(DELTA)
		# Sprint in bursts, so the stamina drains and recovers.
		world.exert(SAVED_ACTOR,DELTA,tick%600<420)
		world.tick_effects(SAVED_ACTOR,DELTA)
		if tick==BURN_AT: world.apply_effect(SAVED_ACTOR,"burn",4.0,2.0,"save_identity")
		if tick==HURT_AT: check(world.damage_player(SAVED_ACTOR,7.5,"frost"),"the player is hurt")
		if tick%JUMP_EVERY==0: world.spend_stamina(SAVED_ACTOR,PlayerVitalsState.SPRINT_JUMP_COST)
		if tick==DAY_AT:
			world.next_day()
			world.rest(SAVED_ACTOR)
	world.sync_effects()
	return world.state

## Writes `state` as a fresh save and returns the file's bytes.
func _save(state: Dictionary, file_name: String) -> PackedByteArray:
	var path := FOLDER+"/"+file_name
	_remove(path)
	var response: Dictionary = load(SAVES).new(path).save_game(state)
	check(bool(response.ok),"%s is saved (%s)" % [file_name,str(response.message)])
	return FileAccess.get_file_as_bytes(path)

static func _remove(path: String) -> void:
	for suffix: String in ["",".tmp",".bak1",".bak2"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
