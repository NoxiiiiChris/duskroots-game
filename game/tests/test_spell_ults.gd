extends SceneTree
## Ults (Documentation/plan/ults.md), headless:
##   * the Dragon-Storm's data validates as a beast below UltimateSpell, a
##     broken ult entry fails closed (no figure, a broken count, a time scale
##     above 1, damage out of bounds);
##   * its figure reads in 3D (mirrored sides, curves through their points,
##     the jaw turning about its hinge), a broken figure fails closed;
##   * its lightning's beat is built in parts over the frames before it shows,
##     posed for that moment; what is left is built when it shows; a new
##     phase shows PHASE_LEAD_S later, the end at once;
##   * the ult meter: damage at the streak's multiplier, its cap and window,
##     spent, forgotten, cleared, an ult's own blows fill nothing;
##   * the authority's ult: the meter's gate (the developer switch always
##     full), untouchable and immune while it forms (no damage, no harmful
##     effect, nothing used up), released only once formed, the meter taken at
##     the release, a forming never released ends with nothing paid, a death
##     empties the meter; the Rissschild still catches its one hit;
##   * the kinds' modes and buttons, the wheel leaving ults out;
##   * the beast's flight: its roar, its homing within its turn, its range,
##     the bite at its target (only a touch counts as biting it), the burst,
##     the rising bolts' pattern and times, slowing where it could not climb
##     over a wall ahead in time, its end, the same events for the same inputs;
##   * the run's choices among creatures: the lock-on (the aim's pick first,
##     within range), the chain's nearest,
##     ties by stable id (a fist by its owner's), the head's height (no floor
##     above, a flier aloft within it), the rising bolts on the ground of a
##     terrace, a load's new epoch ending the run, a world that goes taking
##     its look along; the health a hit lowers found behind a body that hands
##     its hits on (the ult meter's overkill);
##   * the tempo: solo slows, resumes, a hit stop ends by itself, the scale
##     comes back when the node goes;
##   * the framing: what fits stays as the player has it, one side sticking
##     out shifts only as far as it takes, what is too wide draws the camera
##     back, the cinema bands count, it glides back and ends; a provider with
##     nothing ends it; the impact's punch narrows the picture for a blink;
##   * the moment's look and sound: the world's light dims by source to its
##     share and comes back, the ambient never below its floor, a closed world
##     clears it; the world's buses go muffled and come back untouched, the
##     clear bus there; a burn mark chars and goes after its time; the spec
##     bounds its shares;
##   * the shared flash limit: past it the burst and a sky bolt stay steady
##     and dimmed (FlashGate), within it they flash whole;
##   * its sounds: every id has its takes; each part sounds where it happens
##     (a rising bolt and a leap as they strike),
##     the forming on the clear bus while the world is hushed, the rush's
##     loop from the first stride to the bite, none outliving the run.

const ACTOR := "local"
const ULT := "dragon_storm"
const FRAME := 1.0/60.0
## The engine clock (ms) the flash-limit check waits for: its three earlier
## flashes lie up to 600 ms back.
const FLASH_FILL_MS := 1000
## Above this (m over the burst's ground) a burst shows only its flash, dome
## and pillar (the bite stands 1.5 m up); above SKY_ABOVE_M (m over a 5 m
## head's anchor, its tear to 1.55 of it) a head only its sky's bolts; below
## CRACKS_BELOW_M a burst only its cracks and shockwave (flat on the ground).
const FLASH_ABOVE_M := 1.0
const SKY_ABOVE_M := 12.0
const CRACKS_BELOW_M := 0.2

class FakeSource extends Object:
	var actor_id := ""

class FakeSession extends RefCounted:
	var world := DuskrootWorld.new()
	var actor_id := DuskrootSession.SOLO_ACTOR

class FakeApp extends Node:
	var session := FakeSession.new()
	var player: Node3D = null
	var audio: Node = null

## A creature as the run sees it: a body in the world with its entity.
class FakeCreature extends Node3D:
	var entity := Entity.new()

## A body that hands its hits on: to its brain (a slime's) or its actor (a fist's).
class FakeBrain extends RefCounted:
	var entity := Entity.new()
	func take_hit(_amount: float, _from: Vector3, _element: String, _push: float, _attacker: Node) -> float:
		return 0.0

class FakeSlimeBody extends Node3D:
	var hit_handler := Callable()

class FakeFist extends Node3D:
	var actor: FakeCreature

## A director that records what it is asked to play.
class UltSoundLog extends AudioDirector:
	var played: Array[StringName] = []
	var buses: Dictionary = {}
	var positions: Dictionary = {}
	var loops: Dictionary = {}
	func _ready() -> void:
		add_to_group(GROUP)
	func play(id: StringName, position: Variant = null, _volume_db: float = 0.0, _pitch: float = 1.0, bus: StringName = &"") -> void:
		played.append(id)
		buses[id] = bus
		positions[id] = position
	func start_loop(key: StringName, id: StringName, _anchor: Node3D = null, _volume_db: float = 0.0, _fade_in_s: float = LOOP_FADE_IN_S, _from_s: float = 0.0) -> void:
		loops[key] = id
	func is_looping(key: StringName) -> bool:
		return loops.has(key)
	func stop_loop(key: StringName) -> void:
		loops.erase(key)

class PlotTool extends RiftTool:
	func on_own_plot() -> bool:
		return true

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
	SpellBook.reset()
	BeastFigure.reset()
	_check_data()
	_check_figure()
	_check_figure_beats()
	_check_meter()
	_check_authority()
	_check_shield_still()
	_check_kinds()
	_check_wheel()
	_check_flight()
	await _check_choices()
	await _check_tempo()
	_check_framing()
	await _check_moment_look()
	await _check_sounds()
	await _check_flash_limit()
	print("SPELL ULT TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _check_data() -> void:
	var spec := SpellBook.spec(ULT)
	check(spec!=null and SpellBook.rejected.is_empty(),"the Dragon-Storm validates (rejected: %s)" % [SpellBook.rejected])
	if spec==null: return
	var kind := SpellKinds.of(spec)
	check(kind is BeastSpell and kind is UltimateSpell and kind is Spell,"it is a beast below UltimateSpell below Spell")
	check(spec.element==SpellSpec.NO_ELEMENT and SpellSpec.blow_element(spec.element)=="","its blows carry no element (pure rift energy)")
	check(spec.text("figure")=="dragon_head" and BeastFigure.available(spec.text("figure")),"its figure is named and there")
	check(not DuskrootLocale.t("SPELL_DRAGON_STORM").begins_with("SPELL_"),"it has a name")
	var entry: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SpellBook.PATH)).spells[ULT]
	for broken: Dictionary in [{"figure":""},{"figure":"../x"},{"rise_count":2.5},{"time_scale":1.5},{"burst_damage":900.0},{"chain_jumps":40}]:
		var changed := entry.duplicate(true)
		changed.merge(broken,true)
		check(SpellSpec.from_data(ULT,changed)==null,"a broken ult entry fails closed (%s)" % [broken])
	var unbroken := entry.duplicate(true)
	unbroken.erase("figure")
	check(SpellSpec.from_data(ULT,unbroken)==null,"an ult entry without its figure fails closed")

func _check_figure() -> void:
	var figure := BeastFigure.of("dragon_head")
	check(figure!=null and figure.traced>10 and figure.lines.size()>figure.traced,"the head reads, mirrored lines on both sides")
	if figure==null: return
	var mirrored := 0
	for index in range(figure.lines.size()-1):
		if figure.order[index]==figure.order[index+1]:
			var a := figure.lines[index]
			var b := figure.lines[index+1]
			if a.size()==b.size() and is_equal_approx(a[0].z,-b[0].z) and is_equal_approx(a[0].x,b[0].x): mirrored += 1
	check(mirrored>5,"a mirrored line stands on both sides of the head")
	check(figure.jaw.has(true) and figure.jaw.has(false) and figure.jaw_open>0.0,"its lower jaw turns about a hinge")
	var tip := Vector3(figure.hinge.x+0.2,figure.hinge.y-0.3,0.1)
	check(figure.jaw_point(tip,1.0).is_equal_approx(tip),"open as traced, a jaw point stays")
	check(figure.jaw_point(tip,0.0).y>tip.y and is_equal_approx(figure.jaw_point(tip,0.0).z,tip.z),"shut, it turns up about the hinge on its own side")
	check(figure.jaw_point(tip,BeastFigure.MAX_GAPE).y<tip.y,"gaping, it turns further down (the roar)")
	var line := PackedVector3Array([Vector3.ZERO,Vector3(1,1,0),Vector3(2,0,0),Vector3(3,1,0)])
	var curved := BeastFigure.curve(line,4)
	check(curved[0]==line[0] and curved[4].is_equal_approx(line[1]) and curved[8].is_equal_approx(line[2]) and curved[curved.size()-1]==line[3],
		"a curve passes every traced point")
	var laid := BeastFigure.even(curved,0.3)
	var longest := 0.0
	for index in range(laid.size()-1): longest = maxf(longest,laid[index].distance_to(laid[index+1]))
	check(longest<=0.3+0.001 and laid[laid.size()-1]==line[3],"laid out again, its pieces keep their length and its end")
	for broken: String in ['{"version":1,"lines":[{"points":[[0,0],[5,0]]}]}','{"version":1,"lines":[{"width":0,"points":[[0,0],[1,0]]}]}',
			'{"version":1,"lines":[{"rough":2,"points":[[0,0],[1,0]]}]}','{"version":1,"lines":[{"jaw":"yes","points":[[0,0],[1,0]]}]}',
			'{"version":2,"lines":[{"points":[[0,0],[1,0]]}]}','{"version":1,"lines":[]}']:
		check(BeastFigure.parse("broken",broken)==null,"a broken figure fails closed: %s" % broken)

func _check_figure_beats() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var head := FigureLightning.forming_at(world,BeastFigure.of("dragon_head"),5.0,Vector3(0,2,0),Vector3.RIGHT,false)
	head.set_process(false)
	# Spells count run 2026-10-25 (user: 50 ms later): built at once it cost the cast's first frame.
	check(head.mesh==null and not head._next_beat.planned and is_equal_approx(head._beat_left,FigureLightning.PHASE_LEAD_S),
		"a figure's first beat shows a little later, built over the frames between")
	head.show_forming(Vector3(0,2,0),Vector3.RIGHT,1.0,Vector3(-1,1,0),Vector3(-1,0,0))
	head._advance(FRAME)
	head._plan()
	var parts := head._next_beat.left()
	check(parts>head.figure.lines.size() and is_equal_approx(head._pose_age,head._age+head._beat_left),
		"the next beat is planned in parts, posed for the moment it shows")
	head._next_beat.work(0)
	check(head._next_beat.left()==parts-1,"a frame out of time builds one part")
	var shown := head.mesh
	head._show()
	check(head._next_beat.left()==0 and head.mesh!=null and head.mesh!=shown and not head._next_beat.planned,"showing builds what is left and shows it")
	head._process(FRAME)
	check(head._next_beat.planned and head._next_beat.left()<parts,"the frames after it build the next beat")
	head.roar()
	check(not head._next_beat.planned and is_equal_approx(head._beat_left,FigureLightning.PHASE_LEAD_S),"a new phase is planned anew and shows a little later")
	head.release()
	check(is_equal_approx(head._beat_left,0.0),"the end shows at once")
	var burst := BeastBurst.at(world,Vector3(0,1.5,0),0.0,3.0,PackedVector3Array([Vector3(2,0,0)]),false)
	burst.set_process(false)
	check(burst.mesh!=null and not burst._next_beat.planned,"the burst shows its first beat at once")
	burst._process(FRAME)
	check(burst._next_beat.planned and is_equal_approx(burst._pose_age,BeastBurst.BEAT_S),"its next beat is built over the frames before it, posed for its moment")
	# Spells count run 2026-10-25: built at once the burst's first beat cost its frame; it is built while the head bites.
	var ahead := BeastBurst.ahead(world,Vector3(0,1.5,0),0.0,3.0,0.2,false)
	ahead.set_process(false)
	var burst_parts := ahead._next_beat.left()
	check(ahead.waiting and not ahead.visible and ahead.mesh==null and ahead._next_beat.planned and burst_parts>0 and is_zero_approx(ahead._pose_age),
		"a burst made ahead waits hidden, its first beat planned for the moment it bursts")
	ahead._process(FRAME)
	check(ahead.waiting and ahead.mesh==null and ahead._next_beat.left()<burst_parts and is_zero_approx(ahead._age+0.2),"the frames before it build its first beat, its clock still")
	ahead.burst_now(PackedVector3Array([Vector3(2,0,0)]))
	check(not ahead.waiting and ahead.visible and ahead.mesh!=null and not ahead._next_beat.planned and not ahead._cracks.is_empty()
		and is_equal_approx(ahead._beat_left,BeastBurst.BEAT_S),"it bursts: its first beat shows, its cracks are laid")
	var never := BeastBurst.ahead(world,Vector3(0,1.5,0),0.0,3.0,0.2,false)
	never._process(BeastBurst.MAX_SECONDS)
	check(never.is_queued_for_deletion(),"one never let burst goes by itself")
	world.free()

func _check_meter() -> void:
	var meter := UltMeter.new()
	check(not meter.full(ACTOR) and meter.share(ACTOR)==0.0,"an actor starts empty")
	meter.credit(ACTOR,100.0)
	check(is_equal_approx(meter.share(ACTOR),100.0/UltMeter.FULL) and meter.multiplier(ACTOR)==1.0,"a first hit fills by its damage")
	meter.credit(ACTOR,100.0)
	check(is_equal_approx(meter.multiplier(ACTOR),1.0+UltMeter.STREAK_STEP) and is_equal_approx(meter.share(ACTOR),(100.0+100.0*(1.0+UltMeter.STREAK_STEP))/UltMeter.FULL),
		"a hit inside the window raises the streak's multiplier")
	for hit in range(30): meter.credit(ACTOR,1.0)
	check(is_equal_approx(meter.multiplier(ACTOR),UltMeter.STREAK_MAX),"the multiplier stops at its most")
	meter.tick(ACTOR,UltMeter.STREAK_WINDOW_S+0.01)
	check(meter.multiplier(ACTOR)==1.0,"the streak runs off after its window")
	meter.credit(ACTOR,UltMeter.FULL*3.0)
	check(meter.full(ACTOR) and is_equal_approx(meter.share(ACTOR),1.0),"the meter fills to full and no further")
	meter.spend(ACTOR)
	check(meter.share(ACTOR)==0.0,"casting empties it")
	meter.credit(ACTOR,50.0)
	meter.credit("other",50.0)
	meter.forget(ACTOR)
	check(meter.share(ACTOR)==0.0 and meter.share("other")>0.0,"forgetting an actor empties only its meter")
	meter.clear()
	check(meter.share("other")==0.0,"a clear empties every meter")
	for bad: float in [NAN,-5.0,0.0,INF]:
		meter.credit(ACTOR,bad)
	check(meter.share(ACTOR)==0.0,"nothing broken fills the meter")
	var world := DuskrootWorld.new()
	var source := FakeSource.new()
	source.actor_id = ACTOR
	world.spells.credit({"source":source},{"dealt":120.0})
	check(is_equal_approx(world.spells.meter.share(ACTOR),120.0/UltMeter.FULL),"a blow's dealt damage fills its source's meter")
	world.spells.credit({"source":source,SpellAuthority.ULT_BLOW:true},{"dealt":400.0})
	check(is_equal_approx(world.spells.meter.share(ACTOR),120.0/UltMeter.FULL),"an ult's own blow fills nothing")
	source.free()

func _check_authority() -> void:
	var world := DuskrootWorld.new()
	var spells := world.spells
	var spec := SpellBook.spec(ULT)
	var at := Vector3(1.0,0.0,2.0)
	var target := at+Vector3(8.0,0.0,0.0)
	world.set_position(ACTOR,at)
	check(spells.begin(ACTOR,ULT,"",at,target).reason==SpellAuthority.REFUSED_LOCKED,"without the developer switch the ult is locked")
	spells.unlocked = true
	check(spells.begin(ACTOR,ULT,"",at,target).reason==SpellAuthority.REFUSED_METER,"with an empty meter it is refused")
	var vitals := world.player_vitals(ACTOR)
	vitals.rift_energy = 0.0
	spells.meter.credit(ACTOR,UltMeter.FULL)
	var begun := spells.begin(ACTOR,ULT,"",at,target)
	check(begun.ok and vitals.rift_energy==0.0,"with a full meter it starts, rift energy or not")
	if not begun.ok: return
	var cast_id := int(begun.cast.id)
	check(spells.holding(ACTOR,cast_id) and spells.untouchable(ACTOR),"while it forms its cast is held and its caster untouchable")
	check(spells.guard(ACTOR)==SpellAuthority.GUARD_IMMUNE and spells.holding(ACTOR,cast_id),"a hit reaches nothing and uses nothing up")
	var health := vitals.health
	check(not world.damage_player(ACTOR,30.0) and vitals.health==health,"no damage while it forms")
	check(not world.apply_effect(ACTOR,"burn",3.0,4.0,"test") and not world.player_effects(ACTOR).has("burn"),"no harmful effect while it forms")
	check(world.apply_effect(ACTOR,"fire_ward",3.0,0.5,"test"),"a buff still takes")
	check(spells.release(ACTOR,cast_id,at,Vector3.RIGHT).reason==SpellAuthority.REFUSED_INVALID and spells.meter.full(ACTOR),
		"released before it has formed it is refused and the meter is kept")
	SpellKinds.of(spec).drop_cast(spells,ACTOR,cast_id)
	check(not spells.holding(ACTOR,cast_id) and not spells.untouchable(ACTOR),"the refused cast is dropped by its kind: untouchable no more")
	var again := spells.begin(ACTOR,ULT,"",at,target)
	check(again.ok,"with the meter kept it starts again")
	_drain(spells,spec.value("forming_s"))
	var left := spells.release(ACTOR,int(again.cast.id),at+Vector3(0.3,1.0,0.0),Vector3(1.0,0.4,0.0))
	check(left.ok and left.release.heading==Vector3.RIGHT and not spells.meter.full(ACTOR) and spells.meter.share(ACTOR)==0.0,
		"formed, it is released level and takes the whole meter")
	check(not spells.untouchable(ACTOR) and world.damage_player(ACTOR,1.0),"released, its caster can be hurt again")
	check(spells.begin(ACTOR,ULT,"",at,target).reason==SpellAuthority.REFUSED_METER,"and the next waits for a full meter")
	spells.meter.credit(ACTOR,UltMeter.FULL)
	var stuck := spells.begin(ACTOR,ULT,"",at,target)
	_drain(spells,spec.value("forming_s")+UltimateSpell.RELEASE_GRACE_S+FRAME*2.0)
	check(stuck.ok and not spells.holding(ACTOR,int(stuck.cast.id)) and spells.meter.full(ACTOR) and not spells.untouchable(ACTOR),
		"a forming never released ends by itself, nothing paid")
	spells.free = true
	spells.meter.forget(ACTOR)
	var free := spells.begin(ACTOR,ULT,"",at,target)
	_drain(spells,spec.value("forming_s"))
	check(free.ok and spells.release(ACTOR,int(free.cast.id),at,Vector3.RIGHT).ok,"with the developer switch the meter is always full")
	spells.free = false
	spells.meter.credit(ACTOR,UltMeter.FULL)
	world.defeat(ACTOR)
	check(spells.meter.share(ACTOR)==0.0,"a death empties the meter")
	spells.meter.credit(ACTOR,UltMeter.FULL)
	world.reset_runtime()
	check(spells.meter.share(ACTOR)==0.0,"a reset empties the meter")

## The Rissschild's one decision moved into its kind and still holds.
func _check_shield_still() -> void:
	var world := DuskrootWorld.new()
	var spells := world.spells
	spells.unlocked = true
	var raised := spells.begin(ACTOR,"rift_shield","",Vector3.ZERO,Vector3.RIGHT)
	check(raised.ok and spells.guard(ACTOR)==SpellAuthority.GUARD_PARRY and spells.guarded(ACTOR)==SpellAuthority.GUARD_PARRY,"a raised shield parries")
	check(not spells.holding(ACTOR,int(raised.cast.id)) and spells.guard(ACTOR)==SpellAuthority.GUARD_NONE,"and breaks on that one hit")
	check(not spells.untouchable(ACTOR),"a shield makes nobody untouchable")

func _check_kinds() -> void:
	var bolt := SpellKinds.of(SpellBook.spec("element_bolt"))
	var ult := SpellKinds.of(SpellBook.spec(ULT))
	check(bolt.casts_in(ModeWheel.MAGIC) and not bolt.casts_in(ModeWheel.FIGHT) and bolt.follows_button(),"a spell is cast in Magie and follows the button")
	check(ult.casts_in(ModeWheel.MAGIC) and ult.casts_in(ModeWheel.FIGHT) and not ult.casts_in(ModeWheel.BUILD) and not ult.follows_button(),
		"an ult is cast in Kampf and Magie and forms by itself")
	check(not bolt.untouchable({}) and ult.untouchable({}),"only the ult's forming is untouchable")

func _check_wheel() -> void:
	var app := FakeApp.new()
	root.add_child(app)
	var tool := PlotTool.new()
	tool.app = app
	tool.dial.tool = tool
	tool.fight.tool = tool
	tool.magic.tool = tool
	app.add_child(tool)
	tool.set_process(false)
	tool.set_process_input(false)
	app.session.world.spells.unlocked = true
	tool.dial.sync()
	var listed := tool.dial.spells()
	check(not listed.is_empty() and not ULT in listed,"the wheel lists the spells without the ult (%s)" % [listed])
	check(tool.magic.equipped_ult()==ULT,"the ult key holds the Dragon-Storm")
	app.queue_free()

func _check_flight() -> void:
	var spec := SpellBook.spec(ULT)
	var from := Vector3(0.0,2.0,0.0)
	var flight := BeastFlight.new(spec,from,Vector3.RIGHT)
	var events := _fly(flight,spec.value("roar_s")-FRAME,Vector3(10,0,0),false,false)
	check(not _has(events,"roared") and flight.position==from,"it roars where it formed")
	events = _fly(flight,FRAME*2.0,Vector3(10,0,0),false,false)
	check(_has(events,"roared") and flight.phase==BeastFlight.Phase.RUSH,"then it rushes")
	var aim := Vector3(0.0,0.0,10.0)
	var heading := flight.heading
	flight.step(FRAME,aim,true,false,0.0,_level_ahead())
	check(heading.angle_to(flight.heading)<=deg_to_rad(spec.value("homing_deg"))*FRAME+0.0001 and heading.angle_to(flight.heading)>0.0,
		"it turns toward its aim no faster than its homing")
	_fly(flight,0.6,aim,true,false)
	check(flight.position.y<from.y and absf(flight.position.y-spec.value("fly_m"))<0.6,"it sinks to fly low over the ground")
	var bite := flight.step(FRAME,aim,true,true,0.0,_level_ahead())
	check(_has(bite,"bite") and flight.phase==BeastFlight.Phase.BITE and flight.bite_at==aim and flight.bit_target,"touching its target it bites where the target stands")
	events = _fly(flight,spec.value("bite_s")+FRAME,aim,true,true)
	check(_has(events,"burst") and flight.burst_at==aim,"its burst follows the bite")
	events = _fly(flight,spec.value("rise_from_s")+spec.value("rise_every_s")*spec.value("rise_count")+BeastFlight.LINGER_S+0.2,aim,true,true)
	var rises := events.filter(func(event: Dictionary) -> bool: return event.event=="rise")
	check(rises.size()==int(spec.value("rise_count")) and _has(events,"done") and flight.phase==BeastFlight.Phase.DONE,"its bolts rise one by one, then it ends")
	var inside := rises.all(func(event: Dictionary) -> bool: return Vector2(event.at.x-aim.x,event.at.z-aim.z).length()<=spec.value("burst_radius_m")+0.001)
	check(inside,"every bolt rises within the burst's radius")
	check(BeastFlight.rise_spot(aim,Vector3.RIGHT,2,6,3.5).is_equal_approx(BeastFlight.rise_spot(aim,Vector3.RIGHT,2,6,3.5)),"the pattern draws nothing at random")
	var far := BeastFlight.new(spec,Vector3.ZERO,Vector3.RIGHT)
	var far_events := _fly(far,spec.value("roar_s")+spec.value("range_m")/spec.value("speed_mps")+0.2,Vector3(100,0,0),false,false)
	check(_has(far_events,"bite") and far.flown<=spec.value("range_m")+0.001,"with nothing to reach it bites at the end of its range")
	var escaped := BeastFlight.new(spec,Vector3.ZERO,Vector3.RIGHT)
	_fly(escaped,spec.value("roar_s")+spec.value("range_m")/spec.value("speed_mps")+0.2,Vector3(100,0,0),true,false)
	check(escaped.phase!=BeastFlight.Phase.RUSH and not escaped.bit_target,"a target it never touched is not bitten at the end of its range")
	var climb := BeastFlight.new(spec,Vector3(0,spec.value("fly_m"),0),Vector3.RIGHT)
	_fly(climb,spec.value("roar_s")+FRAME,Vector3(100,0,0),false,false)
	var x_before := climb.position.x
	climb.step(FRAME,Vector3(100,0,0),false,false,0.0,PackedFloat32Array([4.0,4.0,4.0]))
	check(climb.position.y>spec.value("fly_m") and climb.position.y<=spec.value("fly_m")+BeastFlight.CLIMB_MPS*FRAME+0.001,"it rises over what stands ahead, at its climb")
	check(climb.position.x-x_before<spec.value("speed_mps")*FRAME-0.001,"it slows before a wall it could not climb in time")
	var wall := BeastFlight.new(spec,Vector3(0,spec.value("fly_m"),0),Vector3.RIGHT)
	_fly(wall,spec.value("roar_s")+FRAME,Vector3(100,0,0),false,false)
	var wall_x := wall.position.x+BeastFlight.AHEAD_M*BeastFlight.AHEAD_STEPS
	var wall_top := 10.0
	var through := false
	for tick in range(roundi(2.0/FRAME)):
		var ahead := PackedFloat32Array()
		for step in range(BeastFlight.AHEAD_STEPS): ahead.append(wall_top if wall.position.x+BeastFlight.AHEAD_M*float(step+1)>=wall_x else 0.0)
		wall.step(FRAME,Vector3(100,0,0),false,false,wall_top if wall.position.x>=wall_x else 0.0,ahead)
		if wall.position.x>=wall_x and wall.position.y<wall_top: through = true
	check(not through and wall.position.x>wall_x,"it never passes through a wall: it is over it before it gets there")
	var one := BeastFlight.new(spec,from,Vector3.RIGHT)
	var two := BeastFlight.new(spec,from,Vector3.RIGHT)
	var a := _fly(one,2.0,Vector3(5,0,6),true,false)
	var b := _fly(two,2.0,Vector3(5,0,6),true,false)
	check(str(a)==str(b),"the same inputs fly the same way")
	var stuck := BeastFlight.new(spec,from,Vector3.RIGHT)
	check(_has(_fly(stuck,BeastFlight.MAX_SECONDS+0.5,Vector3(1000,0,0),false,false,true),"done"),"a run ends after its longest time whatever happens")

## The run's choices among creatures in a scene: the lock-on and the chain.
func _check_choices() -> void:
	var spec := SpellBook.spec(ULT)
	var stage := Node3D.new()
	root.add_child(stage)
	var caster := Node3D.new()
	stage.add_child(caster)
	var near_a := _creature(stage,Vector3(10.0,0.0,0.0),"b")
	var near_b := _creature(stage,Vector3(10.0,0.0,0.0),"a")
	var far := _creature(stage,Vector3(30.0,0.0,0.0),"c")
	var side := _creature(stage,Vector3(12.0,0.0,2.0),"d")
	var beast := LightningBeast.new()
	stage.add_child(beast)
	await process_frame
	beast.caster = caster
	beast.spec = spec
	beast._lock(Vector3(10.2,0.0,0.0))
	check(beast._target_body()==near_b,"it locks on the creature nearest the aim, ties by stable id")
	beast._lock(Vector3(30.0,0.0,0.0))
	check(beast._target_body()==null,"never on one beyond its range from its caster")
	beast._lock(Vector3(20.0,0.0,0.0))
	check(beast._target_body()==null,"nor on one farther than its lock from the aim")
	beast._lock(Vector3(10.2,0.0,0.0),side)
	check(beast._target_body()==side,"it locks on the creature the aim picked (CombatAim) before the nearest")
	beast._lock(Vector3(10.2,0.0,0.0),far)
	check(beast._target_body()==near_b,"a pick beyond its range falls back to the nearest at the aim")
	var skip: Array[Node3D] = [near_b]
	check(beast._nearest(Vector3(10.0,0.0,0.0),spec.value("chain_reach_m"),skip)==near_a,"the chain leaps to the nearest it has not struck")
	skip.append(near_a)
	check(beast._nearest(Vector3(10.0,0.0,0.0),spec.value("chain_reach_m"),skip)==side,"then on")
	skip.append(side)
	check(beast._nearest(Vector3(10.0,0.0,0.0),spec.value("chain_reach_m"),skip)==null,"never beyond its reach")
	check(LightningBeast._id_of(far)=="c","a creature's stable id is its entity's")
	var fist := FakeFist.new()
	fist.name = "Fist_left"
	fist.actor = far
	stage.add_child(fist)
	check(LightningBeast._id_of(fist)=="c/Fist_left","a fist's id is its owner's and its own")
	check(WorldImpacts.health_entity(fist)==far.entity,"a hit on a fist lowers its owner's health")
	var brain := FakeBrain.new()
	var slime := FakeSlimeBody.new()
	slime.hit_handler = brain.take_hit
	stage.add_child(slime)
	check(WorldImpacts.health_entity(slime)==brain.entity,"a hit on a slime's body lowers its brain's health")
	var ground := _creature(stage,Vector3(10.0,0.0,0.0),"g")
	var above := _creature(stage,Vector3(10.0,spec.value("fly_m")+LightningBeast.height_of(spec)+2.0,0.0),"u")
	check(beast._within_height(ground,spec.value("fly_m")) and not beast._within_height(above,spec.value("fly_m")),"it pierces on its own level, not a floor above its head")
	var world := DuskrootWorld.new()
	beast._spells = weakref(world.spells)
	beast._epoch = world.spells.epoch()
	check(not beast._epoch.is_empty() and beast._same_runtime(),"its run goes on in the runtime it was cast in")
	world.reset_runtime()
	check(not beast._same_runtime(),"a load's new epoch ends it")
	beast._spells = null
	var terrace := StaticBody3D.new()
	terrace.collision_layer = PhysicsLayers.GROUND
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	(box.shape as BoxShape3D).size = Vector3(20.0,1.5,20.0)
	terrace.add_child(box)
	stage.add_child(terrace)
	terrace.global_position = Vector3(10.0,0.75,-10.0)
	beast.flight = BeastFlight.new(spec,Vector3.ZERO,Vector3.RIGHT)
	await physics_frame
	await physics_frame
	var on_terrace := 0
	var seen := 0
	var right := 0
	for spot: Vector3 in beast._spots(Vector3(10.0,0.0,0.0)):
		# A spot on the terrace's edge could go either way.
		if absf(spot.z)<0.05: continue
		seen += 1
		on_terrace += int(spot.z<0.0)
		right += int(is_equal_approx(spot.y,1.5 if spot.z<0.0 else 0.0))
	check(on_terrace>0 and on_terrace<seen and right==seen,"a rising bolt stands on the ground of its spot, a terrace up too")
	var shown := FigureLightning.forming_at(beast.look,BeastFigure.of("dragon_head"),5.0,Vector3(10,2,0),Vector3.RIGHT,false)
	beast.look.figure = shown
	stage.remove_child(beast)
	check(shown.is_queued_for_deletion() and beast.look.figure==null,"a world that goes takes its look along")
	beast.free()
	stage.queue_free()
	await process_frame

func _check_tempo() -> void:
	var tempo := UltTempo.of(root)
	check(tempo!=null and UltTempo.solo(tempo),"a game without a network peer plays alone")
	if tempo==null: return
	check(tempo.slow(7,0.35) and is_equal_approx(Engine.time_scale,0.35),"solo, the world slows")
	tempo.resume(7)
	check(is_equal_approx(Engine.time_scale,1.0),"and runs at its pace again")
	check(tempo.slow(8,0.0) and is_equal_approx(Engine.time_scale,UltTempo.MIN_SCALE),"never below its least scale")
	tempo.resume(8)
	check(tempo.hit_stop(9,0.05) and is_equal_approx(Engine.time_scale,UltTempo.HIT_STOP_SCALE),"a hit stop nearly stops it")
	OS.delay_msec(80)
	tempo._apply()
	check(is_equal_approx(Engine.time_scale,1.0),"and ends by itself after its real time")
	tempo.slow(10,0.5)
	tempo.queue_free()
	await process_frame
	check(is_equal_approx(Engine.time_scale,1.0),"a tempo that goes leaves the world at its pace")
	Engine.time_scale = 1.0

func _check_framing() -> void:
	var right := Vector3.RIGHT
	var up := Vector3.UP
	var zoom := 20.0
	var aspect := 2.0
	var inside := UltFraming.keep(PackedVector3Array([Vector3(3,2,0),Vector3(-4,-3,0)]),zoom,right,up,Vector3.ZERO,aspect,1.0)
	check(is_equal_approx(float(inside[0]),zoom) and (inside[1] as Vector3).is_zero_approx(),"what fits stays as the player has it")
	var top := UltFraming.keep(PackedVector3Array([Vector3(0,12,0),Vector3(0,-2,0)]),zoom,right,up,Vector3.ZERO,aspect,1.0)
	var lift := zoom*0.5-UltFraming.MARGIN_M
	check(is_equal_approx(float(top[0]),zoom) and (top[1] as Vector3).is_equal_approx(Vector3.UP*(12.0-lift)),"one side sticking out shifts only as far as it takes")
	var tall := UltFraming.keep(PackedVector3Array([Vector3(0,15,0),Vector3(0,-15,0)]),zoom,right,up,Vector3.ZERO,aspect,1.0)
	check(is_equal_approx(float(tall[0]),30.0+UltFraming.MARGIN_M*2.0) and (tall[1] as Vector3).is_zero_approx(),"what is too tall draws the camera back, centred")
	var banded := UltFraming.keep(PackedVector3Array([Vector3(0,8.5,0)]),zoom,right,up,Vector3.ZERO,aspect,0.8)
	check((banded[1] as Vector3).y>0.0,"between the cinema bands the picture is lower")
	var far := UltFraming.keep(PackedVector3Array([Vector3(0,500,0),Vector3(0,-500,0)]),zoom,right,up,Vector3.ZERO,aspect,1.0)
	check(is_equal_approx(float(far[0]),UltFraming.MAX_SIZE),"it never draws back beyond its farthest")
	var framing := UltFraming.new()
	var points := PackedVector3Array([Vector3(0,14,0)])
	framing.open(5,func() -> PackedVector3Array: return points)
	for frame in range(30):
		framing._last_ms = Time.get_ticks_msec()-100
		framing.frame(zoom,right,up,Vector3.ZERO,aspect)
	check(framing.active() and framing.shift.y>3.0 and is_equal_approx(framing.size,zoom),"the camera glides over to keep it in")
	framing.close(6)
	check(framing._open,"another moment's end leaves it be")
	framing.close(5)
	for frame in range(60):
		framing._last_ms = Time.get_ticks_msec()-100
		framing.frame(zoom,right,up,Vector3.ZERO,aspect)
	check(not framing.active() and framing.shift.is_zero_approx(),"closed, it glides back and ends")
	framing.open(7,func() -> PackedVector3Array: return PackedVector3Array())
	framing.frame(zoom,right,up,Vector3.ZERO,aspect)
	check(not framing._open,"a moment that names nothing ends its framing")
	framing.open(8,func() -> PackedVector3Array: return PackedVector3Array([Vector3.ZERO]))
	framing.frame(zoom,right,up,Vector3.ZERO,aspect)
	framing.punch(8,0.1)
	framing._punch_ms -= int(UltFraming.PUNCH_IN_S*1000.0)
	framing.frame(zoom,right,up,Vector3.ZERO,aspect)
	check(framing.size<zoom*0.95,"the impact's punch narrows the picture")
	framing._punch_ms -= int((UltFraming.PUNCH_IN_S+UltFraming.PUNCH_OUT_S)*1000.0)
	framing.frame(zoom,right,up,Vector3.ZERO,aspect)
	check(is_equal_approx(framing.size,framing._glided),"and lets it go again")
	framing.free()

func _check_moment_look() -> void:
	var dip := WorldLightDip.new()
	dip.want(&"a",0.55)
	for frame in range(30):
		dip._last_ms = Time.get_ticks_msec()-100
		dip._process(0.0)
	check(is_equal_approx(dip.kept(),0.55),"the world's light dims to its share")
	var environment := Environment.new()
	environment.ambient_light_energy = 0.5
	environment.ambient_light_color = Color.WHITE
	var sun := DirectionalLight3D.new()
	sun.light_energy = 0.58
	dip.apply(environment,sun)
	check(is_equal_approx(sun.light_energy,0.58*0.55) and environment.ambient_light_energy>=WorldLightDip.AMBIENT_FLOOR-0.0001
		and environment.ambient_light_color!=Color.WHITE,"the sun dims, the ambient keeps its floor, both turn toward slate")
	dip.want(&"b",0.5)
	for frame in range(30):
		dip._last_ms = Time.get_ticks_msec()-100
		dip._process(0.0)
	check(is_equal_approx(dip.kept(),0.275),"dips of two sources stack")
	dip.lift(&"a")
	dip.lift(&"b")
	for frame in range(30):
		dip._last_ms = Time.get_ticks_msec()-100
		dip._process(0.0)
	check(is_equal_approx(dip.kept(),1.0) and dip._dips.is_empty(),"lifted, the light comes back and the dips go")
	dip.want(&"c",0.4)
	dip.clear()
	check(is_equal_approx(dip.kept(),1.0),"a closed world clears them")
	sun.free()
	dip.free()
	var hush := UltHush.new()
	root.add_child(hush)
	var sfx := AudioServer.get_bus_index(&"SFX")
	var effects := AudioServer.get_bus_effect_count(sfx)
	var volume := AudioServer.get_bus_volume_db(sfx)
	hush.hush(4)
	hush._last_ms = Time.get_ticks_msec()-1000
	hush._process(0.0)
	check(AudioServer.get_bus_index(UltHush.CLEAR_BUS)>=0 and AudioServer.get_bus_effect_count(sfx)==effects+3 and hush.depth()>0.0,
		"the world's sounds go muffled, the ult's clear bus is there")
	hush.release(4)
	for frame in range(10):
		hush._last_ms = Time.get_ticks_msec()-200
		hush._process(0.0)
	check(AudioServer.get_bus_effect_count(sfx)==effects and is_equal_approx(AudioServer.get_bus_volume_db(sfx),volume),
		"and come back untouched, the player's volume never changed")
	hush.queue_free()
	var stage := Node3D.new()
	root.add_child(stage)
	var mark := BurnMark.at(stage,Vector3(1,0,1),2.0,1.0)
	check(mark.material_override is ShaderMaterial and (mark.material_override as ShaderMaterial).shader==BurnMark.SHADER
		and is_equal_approx(mark.global_transform.basis.get_scale().x,4.0),"a burn mark chars a box over its ground")
	mark._process(0.8)
	check(float((mark.material_override as ShaderMaterial).get_shader_parameter("life"))<1.0,"it fades after its hold")
	mark._process(0.3)
	check(mark.is_queued_for_deletion(),"and goes after its time")
	stage.queue_free()
	await process_frame
	var entry: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SpellBook.PATH)).spells[ULT]
	for broken: Dictionary in [{"storm_dark":1.5},{"punch_share":2.0},{"burn_s":900.0}]:
		var changed := entry.duplicate(true)
		changed.merge(broken,true)
		check(SpellSpec.from_data(ULT,changed)==null,"an ult's look out of bounds fails closed (%s)" % [broken])

func _check_sounds() -> void:
	var catalogue := SfxCatalogue.new()
	var ids: Array[StringName] = [BeastLook.SOUND_FORM,BeastLook.SOUND_ROAR,BeastLook.SOUND_RUSH,BeastLook.SOUND_BITE,BeastLook.SOUND_BURST,BeastLook.SOUND_THUNDER,BeastLook.SOUND_RISE,BeastLook.SOUND_CHAIN]
	var missing := ids.filter(func(id: StringName) -> bool: return catalogue.stream(id)==null)
	check(missing.is_empty(),"every Dragon-Storm sound has its takes (missing: %s)" % [missing])
	var log := UltSoundLog.new()
	root.add_child(log)
	var stage := Node3D.new()
	root.add_child(stage)
	var look := BeastLook.new()
	stage.add_child(look)
	var spec := SpellBook.spec(ULT)
	var hush := UltHush.of(stage)
	hush.hush(9)
	look.form(spec,Vector3(4,2,0),Vector3.RIGHT,0.2,Vector3(1,1,0),Vector3.ZERO)
	look.form(spec,Vector3(4,2,0),Vector3.RIGHT,0.6,Vector3(1,1,0),Vector3.ZERO)
	check(log.played.count(BeastLook.SOUND_FORM)==1 and log.buses[BeastLook.SOUND_FORM]==UltHush.CLEAR_BUS,"the forming sounds once, clear while the world is hushed")
	hush._last_ms = Time.get_ticks_msec()-1000
	hush._process(0.0)
	hush.release(9)
	look.launch(spec,Vector3(4,2,0),Vector3.RIGHT,null,9)
	check(hush.depth()>0.0 and log.played.has(BeastLook.SOUND_ROAR) and log.buses[BeastLook.SOUND_ROAR]==UltHush.CLEAR_BUS,
		"the roar as the hush lets go sounds clear too")
	look.rush(Vector3(5,0.4,0),Vector3.RIGHT,Vector3(5,0,0),true,Vector3.ZERO)
	check(log.loops.is_empty(),"the rush's loop waits while anything of the hush is left")
	hush._last_ms = Time.get_ticks_msec()-int(1000.0/UltHush.OUT_RATE)-20
	hush._process(0.0)
	look.rush(Vector3(5.2,0.4,0),Vector3.RIGHT,Vector3(5.2,0,0),true,Vector3.ZERO)
	check(hush.depth()<=0.0 and log.loops.values().has(BeastLook.SOUND_RUSH),"then it rides with the head, the world's sound whole again")
	look.bite(Vector3(6,0,0))
	check(log.loops.is_empty() and log.played.has(BeastLook.SOUND_BITE),"the bite ends the loop and snaps")
	var ahead := look._burst_ahead
	check(ahead!=null and ahead.waiting and not ahead.visible,"the bite builds its burst ahead, hidden")
	look.burst(Vector3(6,0,0),spec.value("burst_radius_m"),PackedVector3Array([Vector3(7,0,0)]),9,0.0)
	check(look.burst_shown==ahead and not ahead.waiting and ahead.visible and look._burst_ahead==null,"the burst shows the one built ahead")
	look.rise(0,Vector3(7,0,0))
	look.chain(Vector3(7,1.2,0),Vector3(8,0.8,0))
	check(log.played.has(BeastLook.SOUND_BURST) and not log.played.has(BeastLook.SOUND_RISE) and not log.played.has(BeastLook.SOUND_CHAIN),
		"the burst sounds at once, a rising bolt and a leap wait for their stroke")
	check(log.played.has(BeastLook.SOUND_THUNDER) and log.positions[BeastLook.SOUND_THUNDER]==null,"its thunder rolls with it over the whole scene (not positional)")
	for child: Node in look.get_children():
		if child is SpellLightning and not child is BeastBurst and not child is FigureLightning: (child as SpellLightning).struck.emit()
	check(log.played.has(BeastLook.SOUND_RISE) and log.played.has(BeastLook.SOUND_CHAIN),"they sound as they strike")
	var cut_short := BeastLook.new()
	stage.add_child(cut_short)
	cut_short.launch(spec,Vector3(4,2,0),Vector3.RIGHT,null,10)
	cut_short.rush(Vector3(5,0.4,0),Vector3.RIGHT,Vector3(5,0,0),true,Vector3.ZERO)
	cut_short.finish()
	check(log.loops.is_empty(),"no loop outlives the run, even one cut short")
	Engine.time_scale = 1.0
	stage.queue_free()
	log.queue_free()
	await process_frame

func _check_flash_limit() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	# A fresh limiter: the strikes of the checks before left their flashes in
	# the shared one, and a flash within GROUP_MS of one joins its moment.
	var used := root.get_node_or_null(FlashLimiter.NODE_NAME)
	if used!=null: used.free()
	while Time.get_ticks_msec()<FLASH_FILL_MS: await process_frame
	var limiter := FlashLimiter.of(stage)
	var now := Time.get_ticks_msec()
	for back: int in [600,400,200]: limiter.flash(now-back)
	var burst := BeastBurst.at(stage,Vector3(0,1.5,0),0.0,3.0,PackedVector3Array(),false)
	burst.set_process(false)
	check(burst._flash_gate.steady and _brightest(burst,FLASH_ABOVE_M,INF)<=FlashLimiter.DIMMED+0.001,"past the flash budget the burst's flash stays steady and dimmed")
	burst.free()
	var head := FigureLightning.forming_at(stage,BeastFigure.of("dragon_head"),5.0,Vector3(0,2,0),Vector3.RIGHT,false)
	head.set_process(false)
	head.storm.sky.append({"to":Vector3.ZERO,"age":0.0,"path":PackedVector3Array(),"was_bright":0.0,"gate":FlashGate.new(),"flashing":false,"starts":false,"planned_dim":1.0})
	var strips: Array = []
	head.storm.sky_into(head,strips,Vector3.BACK,0.0)
	var dimmest := 1.0
	for strip: Dictionary in strips: dimmest = minf(dimmest,float(strip.bright))
	check(not strips.is_empty() and float(strips[0].bright)<=FlashLimiter.DIMMED+0.001,"past the budget a sky bolt stays steady and dimmed")
	limiter.free()
	var free_burst := BeastBurst.at(stage,Vector3(0,1.5,0),0.0,3.0,PackedVector3Array(),false)
	free_burst.set_process(false)
	check(not free_burst._flash_gate.steady and _brightest(free_burst,FLASH_ABOVE_M,INF)>FlashLimiter.DIMMED+0.001,"within the budget the burst flashes whole")
	free_burst.free()
	_check_late_refusal(stage,head)
	head.storm.drop(head)
	stage.queue_free()
	await process_frame

## A flash granted as its beat is built but refused as it shows (A9's "flash
## off" switched on between; Codex 2026-10-24): the beat is planned anew,
## dimmed only where it flashes (the rest never dips and comes back), and so
## are the beats after it; a sky bolt a long frame spends before its built
## beat shows still confirms the flash it was built with, then goes.
func _check_late_refusal(stage: Node3D, head: FigureLightning) -> void:
	var used := root.get_node_or_null(FlashLimiter.NODE_NAME)
	if used!=null: used.free()
	var late := BeastBurst.at(stage,Vector3(0,1.5,0),0.0,3.0,PackedVector3Array(),false)
	late.set_process(false)
	late._age = SpellLightning.BEAT_S
	late._plan(0.0)
	late._show()
	late._age = SpellLightning.BEAT_S*2.0
	late._plan(0.0)
	var limiter := FlashLimiter.of(stage)
	limiter.off = true
	late._show()
	check(late._flash_gate.steady and _brightest(late,FLASH_ABOVE_M,INF)<=FlashLimiter.DIMMED+0.001 and _whole(late._material),
		"a burst's re-flash refused as it shows is built anew, dimmed only where it flashes")
	late._age = SpellLightning.BEAT_S*3.0
	late._plan(0.0)
	late._show()
	check(_brightest(late,FLASH_ABOVE_M,INF)<=FlashLimiter.DIMMED+0.001 and _brightest(late,-INF,CRACKS_BELOW_M)>FlashLimiter.DIMMED and _whole(late._material),
		"the beat after it stays dimmed where it flashes, its cracks keep their glow")
	late.free()
	limiter.off = false
	head.storm.drop(head)
	head._plan(0.0)
	var bolt := {"to":Vector3.ZERO,"age":0.0,"path":PackedVector3Array(),"was_bright":0.0,"gate":FlashGate.new(),"flashing":false,"starts":false,"planned_dim":1.0}
	head.storm.sky.append(bolt)
	head._next_beat.work(-1)
	limiter.off = true
	head._show()
	check((bolt.gate as FlashGate).steady and is_equal_approx(float(bolt.planned_dim),FlashLimiter.DIMMED) and _brightest(head,SKY_ABOVE_M,INF)<=FlashLimiter.DIMMED+0.001 and _whole(head._material),
		"a sky bolt refused as it shows is built anew, steady and dimmed, the head whole")
	limiter.free()
	head.storm.drop(head)
	var spent := {"to":Vector3.ZERO,"age":0.0,"path":PackedVector3Array(),"was_bright":0.0,"gate":FlashGate.new(),"flashing":false,"starts":false,"planned_dim":1.0}
	head.storm.sky.append(spent)
	var strips: Array = []
	head.storm.sky_into(head,strips,Vector3.BACK,0.0)
	head.storm.advance(SpellLightning.STRIKE_SECONDS+FRAME)
	var counted := head.storm.confirm(head)
	var fresh := FlashLimiter.of(stage)
	check(counted and not (spent.gate as FlashGate).steady and fresh._shows.size()==1,"a bolt a long frame spent still confirms the flash it was built with")
	head.storm.shown(head)
	check(head.storm.sky.is_empty(),"then it goes")
	fresh.free()

## Whether `material` shows its whole strips undimmed (the burst and the head
## dim only what flashes, in the strips they build).
func _whole(material: ShaderMaterial) -> bool:
	var dim: Variant = material.get_shader_parameter("dim")
	return dim==null or is_equal_approx(float(dim),1.0)

## The brightest strip of `shown`'s beat between `low` and `high` m (its own
## frame): above FLASH_ABOVE_M a burst shows only its flash, dome and pillar,
## above SKY_ABOVE_M a head only its sky's bolts, below CRACKS_BELOW_M a burst
## its cracks and shockwave.
func _brightest(shown: MeshInstance3D, low: float, high: float) -> float:
	var brightest := 0.0
	var built := shown.mesh as ArrayMesh
	for surface in range(built.get_surface_count() if built!=null else 0):
		var arrays := built.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for index in range(mini(points.size(),colours.size())):
			if points[index].y>low and points[index].y<high: brightest = maxf(brightest,colours[index].a)
	return brightest

func _creature(parent: Node3D, at: Vector3, id: String) -> Node3D:
	var body := FakeCreature.new()
	body.name = "Creature_"+id
	body.entity.entity_id = id
	body.set_meta(ActorContact.RADIUS_META,0.4)
	parent.add_child(body)
	body.position = at
	body.add_to_group(ActorContact.GROUP)
	return body

func _fly(flight: BeastFlight, seconds: float, aim: Vector3, aim_body: bool, contact: bool, no_ground: bool = false) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for tick in range(roundi(seconds/FRAME)):
		events.append_array(flight.step(FRAME,aim,aim_body,contact,NAN if no_ground else 0.0,_level_ahead(no_ground)))
	return events

## The ground ahead of a flight over level ground at 0 (or none found).
func _level_ahead(no_ground: bool = false) -> PackedFloat32Array:
	var ahead := PackedFloat32Array()
	for step in range(BeastFlight.AHEAD_STEPS): ahead.append(NAN if no_ground else 0.0)
	return ahead

func _has(events: Array[Dictionary], name: String) -> bool:
	return events.any(func(event: Dictionary) -> bool: return event.event==name)

func _drain(spells: SpellAuthority, seconds: float) -> void:
	for tick in range(roundi(seconds/FRAME)): spells.tick(ACTOR,FRAME)
