extends SceneTree
## The creatures' health bars (MobBars, user 2026-10-11) on a stage of their
## own: stand-in bodies with real Entities, no game scene.
##   * a creature that neither fights nor was struck shows no bar, nor does
##     one that fights before its first blow (user 2026-10-14);
##   * once struck (or below full health), one that has the player as its
##     aim shows its bar within 12 m, not beyond, and the bar fades 4 s
##     after the fight;
##   * a blow raises the bar by itself and leaves the pale rest of what it
##     took, which falls away; damage over time raises nothing;
##   * a fallen creature leaves the bars; a boss shows at any distance,
##     struck or not;
##   * a kind without a bar (the Glimmfalter) keeps its damage numbers, and
##     a body registered before it enters the world is shown once it does,
##     and one taken out of the world for a while shows again on its return;
##   * every creature kind that can be fought has its name in both languages.
## `-- --capture PATH` (run with a window) also saves what is drawn.

const CAPTURE_FLAG := "--capture"
const SCREEN := Vector2i(1280,720)
## The physics rate (project.godot physics/common; PhysicsRate).
const FPS := 30
const DELTA := 1.0/FPS
## The steps a stirred bar's front is watched (2 s).
const ROCK_TICKS := 2*FPS
const KINDS := ["glutkaefer","eisschnepfe","kieselmolch","erzknacker","hohlspinne","glimmfalter","slime","elemental_earth"]

var checks := 0
var failures := 0
var _fighting := false

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func _body(at: Vector3) -> Node3D:
	var body := Node3D.new()
	root.add_child(body)
	body.global_position = at
	return body

func _shows(bars: MobBars, record: Entity) -> bool:
	return bars.shown().any(func(entry: Dictionary) -> bool: return entry.entity==record)

func _wait(bars: MobBars, seconds: float, player: Vector3 = Vector3.ZERO) -> void:
	for step in range(int(seconds/DELTA)+1): bars.step(DELTA,player)

func run() -> void:
	root.size = SCREEN
	DuskrootLocale.install()
	var bars := MobBars.new()
	root.add_child(bars)
	bars.set_process(false)
	var record := Entity.create("test@beetle","glutkaefer",5,"flame","hostile",100.0)
	var body := _body(Vector3(3,0,0))
	MobBars.track(body,record,body,1.0,func() -> bool: return _fighting)
	_wait(bars,1.0)
	check(bars.shown().is_empty(),"a creature at peace shows no bar")
	_fighting = true
	_wait(bars,1.0)
	check(bars.shown().is_empty(),"a creature with the player as its aim shows no bar before its first blow")
	record.damage(5.0)
	_wait(bars,MobBars.HIT_SECONDS+0.5)
	check(bars.shown().size()==1 and is_equal_approx(float(bars.shown()[0].alpha),1.0),"once struck, a creature with the player as its aim shows its bar")
	_wait(bars,1.0,Vector3(MobBars.NEAR+4.0,0,0))
	check(bars.shown().is_empty(),"beyond 12 m the bar is gone")
	_wait(bars,1.0)
	_fighting = false
	_wait(bars,MobBars.LINGER-1.0)
	check(bars.shown().size()==1,"the bar stays a while after the fight")
	_wait(bars,2.0)
	check(bars.shown().is_empty(),"and fades 4 s after it")
	record.damage(5.0,"flame",true)
	_wait(bars,0.5)
	check(bars.shown().is_empty(),"damage over time raises no bar")
	var before := MobBars.share_of(record)
	record.damage(30.0)
	bars.step(DELTA,Vector3.ZERO)
	_wait(bars,0.3)
	check(bars.shown().size()==1 and is_equal_approx(float(bars.shown()[0].trail),before) and MobBars.share_of(record)<before,"a blow raises the bar and leaves the pale rest of what it took")
	_wait(bars,MobBars.TRAIL_SECONDS)
	check(is_equal_approx(float(bars.shown()[0].trail),MobBars.share_of(record)),"the pale rest falls away")
	# The fill is liquid: its front rocks around the level, wider after a blow.
	var fronts := {}
	var widest := 0.0
	for tick in range(ROCK_TICKS):
		bars.step(DELTA,Vector3.ZERO)
		for row in range(4):
			var front := bars.front_of(0.5,42.0,row,1.0,0.0)
			fronts[front] = true
			widest = maxf(widest,absf(front-21.0))
	check(fronts.size()>2 and widest>=2.0 and widest<=3.0,"a stirred bar's front rocks around its level (%d places, %.0f units)" % [fronts.size(),widest])
	check(is_equal_approx(bars.front_of(1.0,42.0,1,1.0,0.0),42.0) and is_zero_approx(bars.front_of(0.0,42.0,1,1.0,0.0)),"a full and an empty bar stand still")
	# A boss far away, and the capture.
	var warden := Entity.create("test@warden","elemental_earth",12,"earth","wild",640.0)
	var far := _body(Vector3(60,0,0))
	MobBars.track(far,warden,far,3.0,func() -> bool: return true,true)
	_wait(bars,0.5)
	check(bars.shown().size()==2,"a boss shows its bar at any distance, struck or not")
	warden.damage(190.0)
	var missing: Array[String] = []
	for locale: String in ["en","de"]:
		DuskrootLocale.forced = locale
		DuskrootLocale.apply(locale)
		for kind: String in KINDS:
			var key := MobBars.NAME_PREFIX+kind.to_upper()
			if DuskrootLocale.t(key)==key or MobBars.name_of(kind).is_empty(): missing.append("%s:%s" % [locale,kind])
	check(missing.is_empty(),"every creature that can be fought has its name %s" % [missing])
	var args := OS.get_cmdline_user_args()
	if args.has(CAPTURE_FLAG) and args.find(CAPTURE_FLAG)+1<args.size():
		var camera := Camera3D.new()
		root.add_child(camera)
		camera.global_position = Vector3(3,6,8)
		camera.look_at(Vector3(3,0.5,0))
		camera.make_current()
		record.damage(20.0)
		bars.step(DELTA,Vector3.ZERO)
		bars.queue_redraw()
		for frame in range(6): await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[args.find(CAPTURE_FLAG)+1])
	record.damage(1000.0)
	_wait(bars,0.1)
	check(bars.shown().size()==1,"a fallen creature leaves the bars")
	# Below full health counts as struck: a burn alone lets a fighter's bar show.
	var burnt := Entity.create("test@burnt","glutkaefer",2,"flame","hostile",50.0)
	var burnt_body := _body(Vector3(2,0,2))
	MobBars.track(burnt_body,burnt,burnt_body,1.0,func() -> bool: return true)
	burnt.damage(4.0,"flame",true)
	_wait(bars,0.5)
	check(_shows(bars,burnt),"a fighter below full health shows its bar without a blow")
	# The Glimmfalter: no bar, its numbers stay; a late body is shown once it enters.
	check(not bool(FragmentSpawner.KINDS[Glimmfalter.KIND].get("bar",true)),"the Glimmfalter's spawn rule shows no bar")
	var moth := Entity.create("test@moth","glimmfalter",1,"moon","wild",10.0)
	var moth_body := Node3D.new()
	MobBars.show_creature(moth,moth_body,0.5,func() -> bool: return true,false,false)
	root.add_child(moth_body)
	moth.damage(2.0)
	_wait(bars,0.5)
	check(not _shows(bars,moth) and moth.damaged.get_connections().size()==1,"a kind without a bar keeps only its damage numbers")
	var late := Entity.create("test@late","kieselmolch",1,"earth","wild",30.0)
	var late_body := Node3D.new()
	MobBars.show_creature(late,late_body,0.5,func() -> bool: return true)
	check(late.damaged.get_connections().is_empty(),"a body outside the world is not shown yet")
	root.add_child(late_body)
	late.damage(3.0)
	_wait(bars,0.5)
	check(_shows(bars,late) and late.damaged.get_connections().size()==2,"once it enters, it shows its numbers and its bar")
	# A body taken out of the world for a while (the overworld while the player
	# is in a cave) keeps its entry hidden; back in the world, a blow shows it.
	root.remove_child(late_body)
	_wait(bars,0.5)
	check(not _shows(bars,late) and late.damaged.get_connections().size()==2,"a body out of the world is hidden but still known")
	root.add_child(late_body)
	late.damage(3.0)
	_wait(bars,0.5)
	check(_shows(bars,late),"back in the world, a blow shows its bar again (Codex review 2026-10-15)")
	late_body.free()
	_wait(bars,0.1)
	check(late.damaged.get_connections().size()==1,"a freed body leaves the bars; its numbers' link goes with the record")
	print("MOB BAR TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
