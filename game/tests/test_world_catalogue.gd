extends SceneTree
## Application shell, slices bootstrap / local world selection / world load:
## WorldDescriptor identity and strict seed input, atomic catalogue create,
## list and final delete with path safety, deterministic isolated planet
## preview, and the real app flow title -> worlds -> new world -> element ->
## loading (readiness barrier, cancel, failure) -> play -> exit -> reload.
## Uses its own catalogue folder; never the player's worlds.

const World = preload("res://scripts/gameplay/duskroot_world.gd")
const Saves = preload("res://scripts/persistence/save_system.gd")
const ROOT := "user://duskroot_world_test/worlds"
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func frames(count: int) -> void:
	for i in range(count): await physics_frame

func run() -> void:
	_wipe()
	descriptor_checks()
	catalogue_checks()
	_wipe()
	await preview_checks()
	await app_checks()
	_wipe()
	print("WORLD CATALOGUE TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _wipe() -> void:
	if not DirAccess.dir_exists_absolute(ROOT): return
	for folder: String in DirAccess.get_directories_at(ROOT):
		for file: String in DirAccess.get_files_at(ROOT+"/"+folder): DirAccess.remove_absolute(ROOT+"/"+folder+"/"+file)
		DirAccess.remove_absolute(ROOT+"/"+folder)
	for file: String in DirAccess.get_files_at(ROOT): DirAccess.remove_absolute(ROOT+"/"+file)

func descriptor_checks() -> void:
	check(WorldDescriptor.seed_from_input("12345")=="12345" and WorldDescriptor.seed_from_input(" 0 ")=="0","Digit seeds are used exactly")
	check(WorldDescriptor.seed_from_input("18446744073709551615")=="18446744073709551615","The largest seed is accepted")
	for bad: String in ["007","-5","+5","18446744073709551616","99999999999999999999999",""]:
		check(WorldDescriptor.seed_from_input(bad)=="","Invalid digit seed is refused, never coerced: '%s'" % bad)
	var word := WorldDescriptor.seed_from_input("Duskroot")
	check(word!="" and word==WorldDescriptor.seed_from_input("  Duskroot ") and word!=WorldDescriptor.seed_from_input("duskroot") and WorldSeed.create(word)!=null,"Word seeds hash deterministically to a valid numeric seed")
	var random_a := WorldDescriptor.random_seed()
	check(WorldSeed.create(random_a)!=null and random_a!=WorldDescriptor.random_seed(),"Random seeds are valid and fresh")
	var a := WorldDescriptor.create("  My   World ",word)
	var b := WorldDescriptor.create("My World",word)
	check(a!=null and a.display_name=="My World" and WorldDescriptor.valid_world_id(a.world_id),"Names are cleaned and ids are valid")
	check(b.world_id!=a.world_id and b.seed==a.seed,"The same seed may create another world with its own identity")
	check(a.gameplay_seed()==b.gameplay_seed() and a.gameplay_seed()>=0 and a.gameplay_seed()<=1000000,"The gameplay seed derives only from the world seed")
	check(WorldDescriptor.create("","5")==null and WorldDescriptor.create("\n\t","5")==null and WorldDescriptor.create("X","abc")==null,"Empty names and non-canonical seeds are refused")
	check(WorldDescriptor.from_data(a.as_data()).as_data()==a.as_data(),"Descriptors round-trip exactly")
	for key: String in WorldDescriptor.FIELDS:
		var broken := a.as_data()
		broken.erase(key)
		check(WorldDescriptor.from_data(broken)==null,"Missing %s is refused" % key)
	for change: Array in [["schema",2],["generator_version",99],["preview_version",9],["seed","01"],["world_id","../../x"],["display_name"," padded "],["created_unix",-1],["created_unix",1.5]]:
		var changed := a.as_data()
		changed[change[0]] = change[1]
		check(WorldDescriptor.from_data(changed)==null,"Invalid %s is refused" % change[0])

func catalogue_checks() -> void:
	var catalogue := WorldCatalogue.new(ROOT)
	check(catalogue.list().is_empty() and catalogue.default_name()=="World 1","An empty catalogue lists nothing and names the first world 'World 1'")
	var created := catalogue.create("World 1","42")
	check(created.ok and FileAccess.file_exists(ROOT+"/"+created.descriptor.world_id+"/world.json"),"Create writes the descriptor into the world's folder")
	check(not DirAccess.dir_exists_absolute(ROOT+"/"+created.descriptor.world_id+".tmp"),"No staging folder remains")
	check(catalogue.default_name()=="World 2","The next default name is numbered")
	var second := catalogue.create("Other","42")
	var listed := catalogue.list()
	check(listed.size()==2 and catalogue.find(created.descriptor.world_id).as_data()==created.descriptor.as_data(),"Worlds are listed and found by id")
	check(not catalogue.create("","42").ok and not catalogue.create("Bad","-1").ok and catalogue.list().size()==2,"Invalid input creates nothing")
	# A damaged folder is shown as broken and never touched or deleted.
	DirAccess.make_dir_recursive_absolute(ROOT+"/0123456789abcdef0123456789abcdef")
	var damaged := FileAccess.open(ROOT+"/0123456789abcdef0123456789abcdef/world.json",FileAccess.WRITE)
	damaged.store_string("{not json")
	damaged.close()
	check(catalogue.list().size()==2 and catalogue.broken.size()==1,"An unreadable world is reported, not listed as playable")
	check(not catalogue.delete("0123456789abcdef0123456789abcdef").ok and FileAccess.file_exists(ROOT+"/0123456789abcdef0123456789abcdef/world.json"),"Unreadable worlds are never deleted")
	for bad: String in ["","..","../worlds","0123","%s/../x" % created.descriptor.world_id,"ZZZZ456789abcdef0123456789abcdef"]:
		check(not catalogue.delete(bad).ok,"Delete refuses an unsafe or unknown target: '%s'" % bad)
	# Protected: a file outside the catalogue with a world-like name survives.
	var outside: String = "user://duskroot_world_test/"+second.descriptor.world_id
	DirAccess.make_dir_recursive_absolute(outside)
	var keep := FileAccess.open(outside+"/world.json",FileAccess.WRITE)
	keep.store_string("keep")
	keep.close()
	var save := FileAccess.open(catalogue.save_path(second.descriptor),FileAccess.WRITE)
	save.store_string("{}")
	save.close()
	check(catalogue.delete(second.descriptor.world_id).ok and not DirAccess.dir_exists_absolute(ROOT+"/"+second.descriptor.world_id),"Delete removes exactly the chosen world with its save")
	check(FileAccess.file_exists(outside+"/world.json") and catalogue.list().size()==1,"Other worlds and files outside the catalogue are untouched")
	DirAccess.remove_absolute(outside+"/world.json")
	DirAccess.remove_absolute(outside)

func preview_checks() -> void:
	var descriptor := WorldDescriptor.create("Preview","987654321")
	var first := PlanetPreview.parameters_for(descriptor)
	check(first==PlanetPreview.parameters_for(descriptor) and first.type in PlanetPreview.TYPES,"Preview parameters are deterministic and earth-like")
	var types := {}
	for index in range(60): types[PlanetPreview.parameters_for(WorldDescriptor.create("P",str(index*7919+3))).type] = true
	check(types.size()==2,"Seeds use both earth-like types: %d" % types.size())
	var greens := 0
	for index in range(40):
		var params := PlanetPreview.parameters_for(WorldDescriptor.create("P",str(index*104729+11)))
		var colours: Array = PlanetPreview.earth_colours(params.type,params)
		var land: Color = colours[0] if params.type=="rivers" else colours[3]
		var water: Color = colours[4] if params.type=="rivers" else colours[0]
		if land.h>0.05 and land.h<0.4 and water.h>0.5 and water.h<0.66 and water.b>water.r: greens += 1
	check(greens==40,"Every seed keeps natural land and water colours: %d/40" % greens)
	seed(1234)
	var expected := randf()
	seed(1234)
	var preview := PlanetPreview.new()
	preview.custom_minimum_size = Vector2(120,120)
	root.add_child(preview)
	preview.show_world(descriptor)
	await process_frame
	await process_frame
	check(randf()==expected,"Showing a preview never touches the global RNG")
	check(preview.planet!=null and preview.planet_type==first.type and preview.texture is ViewportTexture and preview.texture_filter==CanvasItem.TEXTURE_FILTER_NEAREST,"The planet renders into a nearest-filtered viewport texture")
	var colours: Array = preview.planet.get_colors()
	preview.show_world(descriptor)
	await process_frame
	check(preview.planet.get_colors()==colours,"The same world always shows the same palette")
	preview.queue_free()

func app_checks() -> void:
	var app: Node = load("res://scenes/main.tscn").instantiate()
	app.catalogue_root = ROOT
	root.add_child(app)
	await frames(3)
	check(app.app_state=="title" and app.world_root==null and app.player==null and app.backdrop.visible,"Launch shows the title over space; no world is generated")
	check(app.menu_items.find_child("PlayButton",true,false)!=null and app.menu_items.find_child("SettingsButton",true,false)!=null,"Title offers Play and Settings")
	(app.menu_items.find_child("PlayButton",true,false) as Button).pressed.emit()
	check(app.world_menu.view=="list" and app.menu_items.find_child("NewWorld",true,false)!=null and (app.menu_items.find_child("PlayWorld",true,false) as Button).disabled,"Play opens the empty world list")
	(app.menu_items.find_child("NewWorld",true,false) as Button).pressed.emit()
	var name_field := app.menu_items.find_child("WorldName",true,false) as LineEdit
	check(name_field!=null and name_field.text=="World 1","New world is prefilled with 'World 1'")
	var seed_field := app.menu_items.find_child("WorldSeed",true,false) as LineEdit
	seed_field.text = "007"
	seed_field.text_changed.emit("007")
	(app.menu_items.find_child("NewWorldNext",true,false) as Button).pressed.emit()
	check(app.world_menu.view=="new" and app.menu_items.find_child("WorldMessage",true,false)!=null,"An invalid numeric seed is refused visibly")
	seed_field = app.menu_items.find_child("WorldSeed",true,false) as LineEdit
	seed_field.text = "Moonlit Hollow"
	seed_field.text_changed.emit("Moonlit Hollow")
	check((app.menu_items.find_child("SeedHint",true,false) as Label).text.contains(WorldDescriptor.seed_from_input("Moonlit Hollow")),"The hint shows the numeric seed of a word")
	(app.menu_items.find_child("NewWorldNext",true,false) as Button).pressed.emit()
	check(app.world_menu.view=="element" and app.menu_items.find_child("Element_frost",true,false)!=null,"Next asks for the element")
	check(app.catalogue.list().is_empty(),"Nothing is created before the element is chosen")
	# Cancel during loading: the old request can never activate.
	(app.menu_items.find_child("Element_frost",true,false) as Button).pressed.emit()
	check(app.app_state=="loading" and app.world_root!=null and app.menu_items.find_child("LoadProgress",true,false)!=null,"Choosing the element creates the world and shows the loading screen")
	check(app.player!=null and not app.player.controls_enabled and not app.started,"Controls stay locked while loading")
	var world: Array[WorldDescriptor] = app.catalogue.list()
	check(world.size()==1 and world[0].display_name=="World 1" and world[0].seed==WorldDescriptor.seed_from_input("Moonlit Hollow"),"The catalogue holds the new world with its seed")
	check(FileAccess.file_exists(app.catalogue.save_path(world[0])),"A new world is saved at once")
	var stale_world: Node = app.world_root
	(app.menu_items.find_child("CancelLoad",true,false) as Button).pressed.emit()
	await frames(3)
	check(app.app_state=="title" and app.world_root==null and (not is_instance_valid(stale_world) or stale_world.is_queued_for_deletion()),"Cancel frees the load request's world")
	check(app.world_menu.view=="list" and not app.started,"Cancel returns to the world list; nothing starts")
	# Play the created world through the readiness barrier.
	(app.menu_items.find_child("PlayWorld",true,false) as Button).pressed.emit()
	var epoch: int = app.load_epoch
	var deadline := Time.get_ticks_msec()+20000
	while app.app_state=="loading" and Time.get_ticks_msec()<deadline: await physics_frame
	check(app.app_state=="playing" and app.started and app.world_ready and app.load_epoch==epoch,"The world becomes playable once ready")
	await frames(10)
	check(app.player.controls_enabled and app.player.is_on_floor() and not app.backdrop.visible and not app.menu.visible,"Gameplay starts on verified ground with controls: %s" % [[app.player.controls_enabled,app.player.is_on_floor(),app.backdrop.visible,app.menu.visible]])
	check(app.world_root.seed_text==world[0].seed and app.session.world.state.seed==world[0].gameplay_seed(),"Terrain and authority use the world's seeds")
	check(app.session.world.player_entity("local").primary_element=="frost" and app.player.element=="frost","The chosen element belongs to this world's character")
	app.session.world.grant_xp("local",40)
	var xp_before: int = app.session.world.player_entity("local").xp
	app.show_menu()
	check(app.menu_items.find_child("ExitToTitle",true,false)!=null,"The pause menu offers exit to title")
	(app.menu_items.find_child("ExitToTitle",true,false) as Button).pressed.emit()
	await frames(3)
	check(app.app_state=="title" and app.world_root==null and app.player==null and app.session.world==null and app.backdrop.visible,"Exit saves and frees the world")
	# Reload: the save of that world comes back.
	app.show_worlds()
	(app.menu_items.find_child("PlayWorld",true,false) as Button).pressed.emit()
	deadline = Time.get_ticks_msec()+20000
	while app.app_state=="loading" and Time.get_ticks_msec()<deadline: await physics_frame
	check(app.app_state=="playing" and app.session.world.player_entity("local").xp==xp_before and app.player.element=="frost","Reopening loads the world's own save: %s" % [[app.app_state,app.session.world.player_entity("local").xp if app.session.world!=null else -1]])
	app.close_world(false)
	# A save that does not belong to the world fails visibly; nothing starts.
	var foreign := World.new(world[0].gameplay_seed()+1)
	var saver := Saves.new(app.catalogue.save_path(world[0]))
	check(saver.save_game(foreign.state).ok,"Fixture: a foreign save is written")
	app.show_worlds()
	(app.menu_items.find_child("PlayWorld",true,false) as Button).pressed.emit()
	await frames(2)
	check(app.world_menu.view=="failed" and app.menu_items.find_child("LoadError",true,false)!=null and app.menu_items.find_child("RetryLoad",true,false)!=null,"A wrong save shows the error with retry and back")
	check(app.world_root==null and not app.started,"A failed load activates nothing")
	# Final delete with explicit confirmation.
	app.show_worlds()
	(app.menu_items.find_child("DeleteWorld",true,false) as Button).pressed.emit()
	check(app.world_menu.view=="delete" and app.catalogue.list().size()==1,"Delete asks for confirmation first")
	(app.menu_items.find_child("ConfirmDelete",true,false) as Button).pressed.emit()
	check(app.catalogue.list().is_empty() and not DirAccess.dir_exists_absolute(ROOT+"/"+world[0].world_id),"Confirmed delete removes the world")
	app.queue_free()
	await frames(2)

