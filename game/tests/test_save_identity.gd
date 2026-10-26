extends SceneTree
## What a save holds, byte for byte (player simulation plan, P3 and P8),
## headless and without a scene: the world authority and the save system.
##   * the same scripted play of the authority (clock, sprint, effects,
##     damage, matter, a new day) writes the bytes of the golden save;
##   * the same play fed through AuthorityPlayerTick writes them too (P8);
##   * the golden save, loaded and written again, is the same bytes;
##   * the save system answers with codes, and the menu side has a text for
##     each (SaveMessages).
## The golden save (tests/fixtures) was written by the code before P3. The
## play is driven with the saved key of the single player, "local", on
## purpose: that key is part of the format and nothing here may change it.
## `-- --record` writes the golden save instead of comparing; like the
## trajectory's record it is only replaced after the user's release.
## RELEASED 2026-10-11: schema 9 (an effect record carries its stacks); the
## schema 8 golden save loaded through the 8 -> 9 reader before it was
## replaced, and only the schema number differs in the new one.
## RELEASED 2026-10-25: schema 10 (a findings block per player, A4.8 boss
## rooms); the schema 9 golden save loaded through the 9 -> 10 reader before
## it was replaced, and the new one differs only in the schema number and the
## player's empty findings block.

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
		check(_save(_play_through_tick(),"ticked.save")==golden,"the play fed through the authority's tick writes them too")
		_codes()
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

## The same play, its clock, sprint and effects fed through the tick object
## as the session feeds it. The new day is found by the tick, which rests
## the actor itself.
func _play_through_tick() -> Dictionary:
	var world: DuskrootWorld = load(WORLD).new(SEED)
	var tick := AuthorityPlayerTick.new(world)
	world.choose_player_element(SAVED_ACTOR,"flame")
	var gains := {}
	for id: String in MaterialRegistry.IDS.slice(1,5): gains[id] = 40
	world.credit_matter(SAVED_ACTOR,gains)
	world.learn_shape(SAVED_ACTOR,MaterialRegistry.DISCOVERABLE_SHAPES[0])
	world.grant_xp(SAVED_ACTOR,250)
	var days := 0
	for step in range(TICKS):
		if tick.advance_clock(DELTA,{SAVED_ACTOR:Vector3(float(step)*0.01,1.25,-float(step)*0.02)},true)==AuthorityPlayerTick.DAY_CHANGED: days += 1
		tick.advance_actor(SAVED_ACTOR,DELTA,step%600<420,true,false)
		if step==BURN_AT: world.apply_effect(SAVED_ACTOR,"burn",4.0,2.0,"save_identity")
		if step==HURT_AT: world.damage_player(SAVED_ACTOR,7.5,"frost")
		if step%JUMP_EVERY==0: world.spend_stamina(SAVED_ACTOR,PlayerVitalsState.SPRINT_JUMP_COST)
		if step==DAY_AT: world.next_day()
	check(days==1,"the tick found the new day once (%d)" % days)
	world.sync_effects()
	return world.state

## Every code the save system can answer with has a text on the menu side.
func _codes() -> void:
	var missing := PackedStringArray()
	for code: String in ["SAVE_OPEN","SAVE_SIZE","SAVE_MALFORMED","SAVE_ENVELOPE","SAVE_CHECKSUM","SAVE_PAYLOAD","SAVE_VALUES","SAVE_RECOVERED",
			"SAVE_LOADED","SAVE_NONE","SAVE_INVALID_STATE","SAVE_INCOMPATIBLE_EXISTING","SAVE_DIR","SAVE_TEMP","SAVE_VERIFY","SAVE_ROTATE",
			"SAVE_BACKUP","SAVE_COMMIT","SAVE_DONE","INCOMPATIBLE_SCHEMA"]:
		var line := SaveMessages.text({"ok":false,"code":code,"detail":7})
		if line.is_empty() or line.begins_with("MSG_") or line==code: missing.append(code)
	check(missing.is_empty(),"every save code has a text (%s)" % ", ".join(missing))
	var none: Dictionary = load(SAVES).new(FOLDER+"/no_such.save").load_game()
	check(not none.ok and str(none.get("code",""))=="SAVE_NONE" and not none.has("message"),"a missing save answers with a code, not a text")
	check(SaveMessages.text(none)==DuskrootLocale.t("MSG_SAVE_NONE"),"and the menu side says it")

## Writes `state` as a fresh save and returns the file's bytes.
func _save(state: Dictionary, file_name: String) -> PackedByteArray:
	var path := FOLDER+"/"+file_name
	_remove(path)
	var response: Dictionary = load(SAVES).new(path).save_game(state)
	check(bool(response.ok),"%s is saved (%s)" % [file_name,str(response.get("code",""))])
	return FileAccess.get_file_as_bytes(path)

static func _remove(path: String) -> void:
	for suffix: String in ["",".tmp",".bak1",".bak2"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
