extends SceneTree
## A warden's fight without its picture (A4.8 boss rooms BR5, user
## 2026-10-25), headless at a fixed 60 frames a second. Where nothing is
## drawn (this run) a warden whose library holds no frames fights from its
## data alone, and its fight is the very fight of one that is shown:
##   * the creature trace's scenario (tests/trace_elementals.gd: at rest,
##     woken, its own choices in every band, each attack once more in both
##     phases, a flinch, its shell, its stuck fist hit, leaving, whole again,
##     woken again, slain, a slain one restored) runs for the earth and the
##     flame warden twice, shown and then from its data alone; the lines of
##     its mind, its body, its hands, its blows and its effects' state are the
##     same, and everything the trace wants shows unseen too (its splinters
##     fly and strike);
##   * unseen it has no look and no hand pieces, its columns no piece;
##   * only pictures that are missing let it fight unseen (Codex
##     2026-10-25): a library whose runtime, clips, hands' spots, phases, free
##     hands or metadata are broken leaves it away, and a splinter flies only
##     when what its flight reads is whole;
##   * a splinter's lift over its place is worked out as it flies, shown or
##     not, and a shown one's sprite stands at it (a parry takes that lift
##     into its place: MobProjectile.reflect).
## The look's own lines (sprites, passes, lights) are the trace's; none of
## them is compared here.

const Traces := preload("res://tests/trace_creatures.gd")
const GroundTrace := preload("res://tests/trace_ground_effects.gd")
## Lines of the look the scenario writes itself (the light budget).
const LOOK_LINES: Array[String] = ["lights "]

## The trace's scenario with the lines of what it does only.
class SimTrace extends "res://tests/trace_elementals.gd":
	## Run from its data alone, and what it showed although it should not.
	var unseen := false
	var shown: Array[String] = []
	## Shown splinters whose sprite stood off their lift.
	var off_lift := 0

	func _actor_lines(actor: ElementalActor, label: String) -> void:
		var plain := actor.plain()
		if plain=="glide_stop": _seen["glide_stop"] = true
		if actor.clip.begins_with(ElementalActor.PHASE_TWO): _seen["p2"] = true
		if plain.begins_with("blow_catch"): _seen["catch"] = true
		for hand: ElementalHand in actor.hands.list:
			for clip: String in ["fist_fly","fist_hit","fist_pull","hand_return"]:
				if hand.clip.begins_with(clip): _seen[clip] = true
		log.append("%s %s p=%s v=%s state=%s t=%s phase=%d clip=%s pose=%d pms=%s done=%s due=%s flinch=%s leaving=%s stop=%s turn=%d whirl=%s facing=%s hp=%s mask=%d air=%d lift=%s home=%s clock=%s fight=%s hands=%s" % [
			label,actor.entity.entity_id,str(actor.global_position),str(actor.velocity),actor.state,str(actor.state_time),actor.phase,actor.clip,actor.pose,str(actor.get("_pose_ms")),
			str(actor.get("_done")),str(actor.get("_phase_due")),str(actor.get("_flinch_wait")),str(actor.get("_leaving")),str(actor.get("_stop_wanted")),int(actor.get("_turn_way")),
			str(_whirl(actor)),actor.facing,str(actor.entity.health),actor.collision_mask,actor.contact.air,str(actor.contact.lift()),str(actor.home),str(actor.fight.clock),
			str(actor.fight.as_data()),str(actor.hands.as_data())])
		if unseen and (actor.drawn or actor.look!=null or actor.get_children().any(func(child: Node) -> bool: return child is ElementalPiece)):
			if not shown.has(label): shown.append(label)

	func _effect_lines() -> void:
		if not is_instance_valid(_app): return
		for child: Node in _app.world_root.get_children():
			if child.is_queued_for_deletion(): continue
			var label := GroundTrace.label_of(child)
			if not label.is_empty():
				_seen[label] = true
				_state_lines(child as Node3D,label)
			elif child is MobProjectile:
				var thing := child as MobProjectile
				if thing.spec!=null and thing.spec.id==ElementalFight.SPLINTER_SPEC: _seen["splinter"] = true
				log.append("flung %s at=%s v=%s heading=%s flown=%s height=%s picture=%s lift=%s age=%s hits=%d dmg=%s status=%s el=%s physics=%s" % [
					thing.spec.id if thing.spec!=null else "-",str(thing.global_position),str(thing.velocity),str(thing.heading),str(thing.flown),str(thing.height),
					str(thing.picture),str(thing.skim_lift),str(thing.age),thing.hits,str(thing.damage),str(thing.effects),thing.element,str(thing.is_physics_processing())])
				if not unseen and thing.creature_look!=null and thing.spec!=null and thing.spec.flight=="level_ground" and not is_equal_approx(thing.visual.position.y,thing.skim_lift):
					off_lift += 1

	## An effect's state: its place, clock and rule, its group's (no look).
	func _state_lines(effect: Node3D, label: String) -> void:
		var group := GroundTrace.group_of(effect)
		match label:
			"column":
				var volley: Array = group.get("volley",[])
				log.append("column at=%s pose=%d pms=%s volley=%d" % [str(effect.global_position),int(effect.get("pose")),str(effect.get("pose_ms")),volley.size()])
				log.append("+ volley [%s]" % GroundTrace.ids_of(volley,foe))
				if unseen and GroundTrace.part_of(effect,"piece")!=null and not shown.has("column"): shown.append("column")
			"ember":
				log.append("ember at=%s pose=%d pms=%s" % [str(effect.global_position),int(effect.get("pose")),str(effect.get("pose_ms"))])
			"puddle":
				log.append("puddle at=%s age=%s seconds=%s" % [str(effect.global_position),str(effect.get("age")),str(effect.get("seconds"))])
				log.append("+ rule radius=%s share=%s refresh=%s" % [str(effect.get("radius")),str(effect.get("strength")),str(effect.get("refresh_in"))])
			"ground_fire":
				log.append("ground_fire at=%s age=%s lit=%s" % [str(effect.global_position),str(effect.get("age")),str(effect.get("lit"))])
				log.append("+ ring until=%s laid=%s last=%s arc=%s seed=%s" % [str(group.get("until")),str(group.get("laid")),str(group.get("last")),str(group.get("arc")),
					str(group.get("seed"))])
			_:
				log.append("%s at=%s age=%s" % [label,str(effect.global_position),str(effect.get("age"))])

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
	await process_frame
	if not is_equal_approx(root.get_process_delta_time(),1.0/float(Engine.physics_ticks_per_second)):
		print("ELEMENTAL UNSEEN: run with --fixed-fps 60 (the trace's ticks are its frames)")
		quit(1)
		return
	check(not LookContract.draws(),"a headless run draws nothing")
	var impacts := Traces.TraceImpacts.new()
	impacts.add_to_group(WorldImpacts.GROUP)
	root.add_child(impacts)
	var foe := Traces.TraceFoe.new()
	root.add_child(foe)
	impacts.player = foe
	for kind: String in SimTrace.CASES:
		var element := kind.trim_prefix("elemental_")
		var seen_lines: Array[String] = []
		var shown_trace := SimTrace.new(self,seen_lines,foe)
		impacts.log = seen_lines
		await shown_trace.run(kind)
		check(not shown_trace.failed,"%s: shown, everything the trace wants happens" % element)
		check(shown_trace.off_lift==0,"%s: a shown splinter's sprite stands at its lift (%d ticks off)" % [element,shown_trace.off_lift])
		await _strip(element)
		var unseen_lines: Array[String] = []
		var unseen_trace := SimTrace.new(self,unseen_lines,foe)
		unseen_trace.unseen = true
		impacts.log = unseen_lines
		await unseen_trace.run(kind)
		_drop(element)
		check(not unseen_trace.failed,"%s: from its data alone, everything the trace wants happens (its splinters too)" % element)
		check(unseen_trace.shown.is_empty(),"%s: unseen it shows nothing (%s)" % [element,", ".join(unseen_trace.shown)])
		_compare(element,_fight(seen_lines),_fight(unseen_lines))
	await _check_broken(foe)
	impacts.queue_free()
	foe.queue_free()
	for frame in range(4): await process_frame
	print("ELEMENTAL UNSEEN TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## The library of the warden of `element` as a host that draws nothing holds
## it: its data, no frames. Taken once the shown run's owners let go.
func _strip(element: String) -> void:
	for frame in range(4): await process_frame
	var path := ElementalActor.data_root(element)
	var stripped := Creature.library_of(path).duplicate()
	stripped.frames = null
	_drop(element)
	Creature.adopt_library(path,stripped)
	check(not LookContract.loaded(Creature.library_of(path)) and not (Creature.library_of(path).data as Dictionary).is_empty(),"%s: its library holds its data and no frames" % element)

## Libraries without pictures whose data is broken: the warden stays away,
## its splinter does not fly.
func _check_broken(foe: CharacterBody3D) -> void:
	var element := "earth"
	var path := ElementalActor.data_root(element)
	for frame in range(4): await process_frame
	var whole := Creature.library_of(path).duplicate()
	whole.frames = null
	var cases := {
		"no runtime":func(data: Dictionary) -> void: data.erase("runtime"),
		"no rest clip":func(data: Dictionary) -> void: (data.timing_ms as Dictionary).erase("rest"),
		"a hand's spots short":func(data: Dictionary) -> void: (data.hands_m.blow_l.hand_l as Array).pop_back(),
		"its metadata of another schema":func(data: Dictionary) -> void: data.schema_version = LookContract.LAYERED_SCHEMA+1,
		"no phases":func(data: Dictionary) -> void: data.phases = {},
		"no slam marker":func(data: Dictionary) -> void: (data.phases.slam as Dictionary).erase("slam"),
		"a free hand without its pose":func(data: Dictionary) -> void: (data.free_hand.blow_l as Dictionary).erase("from_pose"),
		"no hands' spots of its slam":func(data: Dictionary) -> void: (data.hands_m as Dictionary).erase("slam"),
		"no hands' spots of its throw":func(data: Dictionary) -> void: (data.hands_m as Dictionary).erase("throw"),
		"no hands' spots of its second phase's slam":func(data: Dictionary) -> void: (data.hands_m as Dictionary).erase("p2_slam")}
	# Its splinter reads the runtime only (ProjectileSpec.flies_from): broken clips, spots or phases leave its flight whole.
	var splinter_flies := {"no runtime":false,"no rest clip":true,"a hand's spots short":true,"its metadata of another schema":false,
		"no phases":true,"no slam marker":true,"a free hand without its pose":true,"no hands' spots of its slam":true,
		"no hands' spots of its throw":true,"no hands' spots of its second phase's slam":true}
	for label: String in cases:
		var broken := whole.duplicate()
		broken.data = (whole.data as Dictionary).duplicate(true)
		(cases[label] as Callable).call(broken.data)
		_drop(element)
		Creature.adopt_library(path,broken)
		var trace := SimTrace.new(self,[] as Array[String],foe)
		trace._world()
		var warden := ElementalActor.spawn(trace._app,element,Vector3.ZERO,"south","medium","broken@"+label)
		check(warden==null,"%s: the warden stays away" % label)
		if warden!=null: warden.queue_free()
		var thing := MobProjectile.made(ProjectileSpec.of(ElementalFight.SPLINTER_SPEC),0,element)
		trace._app.world_root.add_child(thing)
		thing.launch(foe,Vector3(0.0,1.0,0.0),Vector3(4.0,0.0,0.0),1.0,[],"test")
		check(thing.is_physics_processing()==bool(splinter_flies[label]),"%s: its splinter %s" % [label,"flies" if splinter_flies[label] else "does not fly"])
		trace._clear()
		for frame in range(2): await process_frame
	_drop(element)

## Lets go of the warden's library, so whatever comes next builds it whole.
func _drop(element: String) -> void:
	Creature._drop(ElementalActor.data_root(element))

## The lines of the fight: the look's own left out.
func _fight(lines: Array[String]) -> Array[String]:
	var kept: Array[String] = []
	kept.assign(lines.filter(func(line: String) -> bool: return not LOOK_LINES.any(func(prefix: String) -> bool: return line.begins_with(prefix))))
	return kept

## The shown and the unseen fight line by line; the first difference is named.
func _compare(element: String, seen_lines: Array[String], unseen_lines: Array[String]) -> void:
	var length := mini(seen_lines.size(),unseen_lines.size())
	var first := -1
	for index in range(length):
		if seen_lines[index]!=unseen_lines[index]:
			first = index
			break
	if first<0 and seen_lines.size()!=unseen_lines.size(): first = length
	var detail := "" if first<0 else "line %d: shown <%s> unseen <%s>" % [first,seen_lines[first].left(240) if first<seen_lines.size() else "-",
		unseen_lines[first].left(240) if first<unseen_lines.size() else "-"]
	check(first<0 and seen_lines.size()>0,"%s: the unseen fight is the shown one (%d lines; %s)" % [element,seen_lines.size(),detail])
