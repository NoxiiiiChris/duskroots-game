extends SceneTree
## Player emotes (Documentation/plan/speech-bubbles.md §1, §4): an
## EmoteEvent survives the trip through a dictionary and JSON unchanged and
## anything malformed or unknown is refused whole; one actor's emotes stand
## REPEAT_SECONDS apart and a late one is dropped; the wheel waves on a tap,
## opens on a hold, picks the place the pointer is at clockwise from the top
## (nothing in the hub), closes by itself when V is gone, and never opens
## without art (a held V then waves); the session sends the local player's
## emote as an event and applies events from anyone the same way.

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
	InputBindings.install()
	_check_event()
	_check_accept()
	_check_session()
	_check_wheel()
	print("EMOTE WHEEL TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _check_event() -> void:
	var event := EmoteEvent.make(DuskrootSession.SOLO_ACTOR,"heart",1234)
	var back := EmoteEvent.from_dict(event.to_dict())
	check(back!=null and back.to_dict()==event.to_dict(),"an emote event survives a dictionary")
	var sent := EmoteEvent.from_dict(JSON.parse_string(JSON.stringify(event.to_dict())))
	check(sent!=null and sent.tick==1234 and sent.emote_id=="heart" and sent.actor_id==DuskrootSession.SOLO_ACTOR,"and JSON (whole-number ticks come back as ints)")
	var refused := 0
	var bad: Array = [
		null,"heart",{},
		{"actor_id":"p1","emote_id":"not_an_emote","tick":1},
		{"actor_id":"","emote_id":"heart","tick":1},
		{"actor_id":"p".repeat(EmoteEvent.MAX_ACTOR_LENGTH+1),"emote_id":"heart","tick":1},
		{"actor_id":"p1","emote_id":"heart","tick":-1},
		{"actor_id":"p1","emote_id":"heart","tick":1.5},
		{"actor_id":"p1","emote_id":"heart","tick":"1"},
		{"actor_id":7,"emote_id":"heart","tick":1},
		{"actor_id":"p1","emote_id":"heart","tick":1,"extra":true},
	]
	for data: Variant in bad:
		if EmoteEvent.from_dict(data)==null: refused += 1
	check(refused==bad.size(),"malformed or unknown events are refused whole (%d of %d)" % [refused,bad.size()])

func _check_accept() -> void:
	var last := {}
	var gap := EmoteEvent.repeat_ticks()
	check(gap==ceili(EmoteEvent.REPEAT_SECONDS*Engine.physics_ticks_per_second),"the repeat gap is a second of physics ticks")
	check(EmoteEvent.accept(EmoteEvent.make("p1","heart",100),last),"a first emote shows")
	check(not EmoteEvent.accept(EmoteEvent.make("p1","note",100+gap-1),last),"the next waits for the repeat gap")
	check(EmoteEvent.accept(EmoteEvent.make("p2","note",101),last),"another actor's does not wait")
	check(EmoteEvent.accept(EmoteEvent.make("p1","note",100+gap),last),"after the gap it shows")
	check(not EmoteEvent.accept(EmoteEvent.make("p1","heart",50),last),"a late or replayed one is dropped")
	check(not EmoteEvent.accept(null,last),"nothing is not an emote")

func _check_session() -> void:
	var session := DuskrootSession.new()
	var heard: Array[String] = []
	session.emoted.connect(func(event: EmoteEvent) -> void: heard.append("%s:%s" % [event.actor_id,event.emote_id]))
	check(session.send_emote("heart") and heard==["%s:heart" % session.actor_id],"the local player's emote goes through the session as an event")
	check(not session.send_emote("note") and heard.size()==1,"the session holds an actor's repeat gap")
	var remote := EmoteEvent.make("player_2","thumb_up",50)
	check(session.apply_emote(JSON.parse_string(JSON.stringify(remote.to_dict()))) and heard[heard.size()-1]=="player_2:thumb_up","an event that came as JSON is applied for its actor")
	check(not session.apply_emote({"actor_id":"player_2","emote_id":"nope","tick":999}) and not session.send_emote("nope"),"an unknown emote is refused at the session")
	check(not session.night_now(),"without a world it is not night")
	session.free()

func _check_wheel() -> void:
	var made: Array = preload("res://tests/test_world_bubble.gd").fixture()
	var wheel := EmoteWheel.new()
	root.add_child(wheel)
	wheel.art = null
	wheel.press(10.0)
	wheel.hold(10.0+EmoteWheel.HOLD_SECONDS*2.0)
	check(not wheel.open and wheel.release(11.0)==EmoteWheel.WAVE,"without art the wheel never opens and a held V waves")
	# The fixture holds two glyphs; the wheel opens only where it has art for every place.
	wheel.art = BubbleArt.from_data(made[0],made[1])
	check(not wheel.can_open(),"art lacking a place's glyph keeps the wheel shut")
	wheel.places = ["alert","sleep"]
	check(wheel.can_open(),"art for every place opens it")
	wheel.press(20.0)
	check(wheel.release(20.0+EmoteWheel.HOLD_SECONDS*0.5)==EmoteWheel.WAVE,"a tap waves as before")
	wheel.press(30.0)
	wheel.hold(30.0+EmoteWheel.HOLD_SECONDS)
	check(wheel.open and wheel.visible,"held past the threshold it opens")
	wheel.picked = wheel.place_at(Vector2(0.0,-EmoteWheel.RING_RADIUS))
	check(wheel.release(31.0)=="alert" and not wheel.open,"releasing picks the place pointed at and closes")
	wheel.press(40.0)
	wheel.hold(41.0)
	wheel.picked = wheel.place_at(Vector2(1.0,1.0))
	check(wheel.picked==-1 and wheel.release(41.5)=="","a pointer in the hub picks nothing")
	check(wheel.release(42.0)=="","a release without a press does nothing")
	wheel.places = EmoteTable.wheel()
	var order: Array[String] = []
	for index in range(wheel.places.size()):
		order.append(wheel.places[wheel.place_at(wheel.direction(index)*EmoteWheel.RING_RADIUS)])
	check(order==EmoteTable.wheel() and wheel.place_at(Vector2(EmoteWheel.RING_RADIUS,0.0))==2,"the places run clockwise from the top %s" % [order])
	# The tool layer draws in physical pixels: under a stretch of 2 a logical
	# mouse 30 units above the centre of a 1920 x 1080 canvas points up.
	var render := Vector2i(1920,1080)
	var mouse := Vector2(480.0,270.0-EmoteWheel.RING_RADIUS*wheel._pixel/2.0)
	check(EmoteWheel.centre_of(render)==Vector2(960,540) and wheel.pick_at(mouse,2.0,render)==0,"the wheel's centre and the pointer share the tool layer's physical pixels")
	check(wheel.pick_at(mouse*2.0,1.0,render)==0 and wheel.pick_at(mouse,1.0,render)!=0,"the same point unstretched picks the same place, the logical one does not")
	wheel.press()
	wheel._process(0.0)
	check(not wheel.open and wheel._held_since<0.0,"with V gone unseen the wheel closes by itself")
	var names: Array[String] = []
	for id: String in EmoteTable.ids():
		for language: String in ["de","en"]:
			DuskrootLocale.apply(language)
			var word := DuskrootLocale.t(EmoteTable.name_key(id))
			if word.is_empty() or word==EmoteTable.name_key(id): names.append("%s/%s" % [id,language])
	check(names.is_empty(),"every emote has a name in German and English %s" % [names])
	var catalogue: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/audio/sfx_catalogue.json"))
	var events: Dictionary = catalogue.get("events",catalogue) if catalogue is Dictionary else {}
	var unheard: Array[String] = []
	for sound: StringName in [EmoteWheel.TICK_SOUND,EmoteWheel.PICK_SOUND]:
		if not events.has(str(sound)): unheard.append(str(sound))
	check(unheard.is_empty(),"the wheel's sounds are in the sound catalogue %s" % [unheard])
	var silent: Array[String] = []
	for id: String in EmoteTable.wheel():
		if EmoteTable.call_contour(id).is_empty(): silent.append(id)
	check(silent.is_empty() and EmoteTable.call_contour("heartbreak")[-1]<EmoteTable.call_contour("heartbreak")[0] and EmoteTable.call_contour("anger").is_empty(),
		"every wheel emote has a call (a broken heart falls; anger is silent) %s" % [silent])
	wheel.queue_free()
