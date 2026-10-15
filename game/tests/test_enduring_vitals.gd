extends SceneTree
## Animals that fight nobody (the Moosling, the Fadenfuchs; user 2026-10-14)
## take a blow's damage but are never defeated (EnduringVitals):
##   * a blow hurts a wild animal and startles it; with no health left it is
##     exhausted: alive, no more damage, it flees at the trot;
##   * it recovers 5 s after the last blow at 1 health per second, never
##     above its maximum, and a new blow starts the wait again;
##   * a tamed companion stays out of its player's blows (no damage, not in
##     the blow's report); another creature's blow still hurts it;
##   * an animal shows its health like every creature (numbers, and a bar
##     after its first blow);
##   * a creature that can be defeated still is.
## Headless: Godot --headless --path game --script res://tests/test_enduring_vitals.gd

const DELTA := 0.1
const TOLERANCE := 0.001
## A blow lands on one body only: right on it, this wide (m).
const BLOW_REACH := 0.3
const SFX_CATALOGUE := "res://data/audio/sfx_catalogue.json"

var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func _ground(x: float, z: float, _from_y: float = 0.0) -> Dictionary:
	return {"position":Vector3(x,0.0,z),"normal":Vector3.UP}

func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok: failures.append(what)
	print(("ok   " if ok else "FAIL ")+what)

func _step(vitals: EnduringVitals, seconds: float) -> void:
	for tick in range(roundi(seconds/DELTA)): vitals.step(DELTA)

func _shows(bars: MobBars, record: Entity) -> bool:
	return bars.shown().any(func(entry: Dictionary) -> bool: return entry.entity==record)

func _frames(count: int) -> void:
	for frame in range(count): await physics_frame

func run() -> void:
	_vitals()
	await _animals()
	print("ENDURING VITALS: %d checks, %d failures" % [checks,failures.size()])
	print("ENDURING_VITALS %s" % ("PASS" if failures.is_empty() else "FAIL: "+"; ".join(failures)))
	quit(0 if failures.is_empty() else 1)

## The rule itself, step by step.
func _vitals() -> void:
	var record := Entity.create("test@moos","moosling",1,"nature","wild",40.0)
	var vitals := EnduringVitals.new(record)
	# Blows reported with a loss (a number shows) and without one (an exhausted body).
	var shown := [0]
	var empty := [0]
	record.damaged.connect(func(amount: float, _element: String, _steady: bool) -> void:
		if amount>0.0: shown[0] += 1
		else: empty[0] += 1)
	_check(record.enduring,"its record is enduring")
	_check(is_equal_approx(vitals.take(25.0,"flame"),25.0) and is_equal_approx(record.health,15.0),"a blow takes real health")
	_check(is_equal_approx(vitals.take(100.0),15.0) and vitals.exhausted(),"a blow beyond its health leaves it exhausted")
	_check(record.alive() and record.lifecycle_state=="active","exhausted, it is alive, never defeated")
	_check(is_zero_approx(vitals.take(10.0)) and is_zero_approx(record.health) and shown[0]==2,"exhausted, it takes no more damage and shows no number")
	_check(empty[0]==1,"but the blow is still reported, so its bar stays up")
	_step(vitals,EnduringVitals.RECOVER_DELAY-0.1)
	_check(is_zero_approx(record.health),"it waits 5 s after the last blow")
	_step(vitals,0.6)
	_check(absf(record.health-0.5)<=TOLERANCE and not vitals.exhausted(),"then recovers 1 health per second (%.3f)" % record.health)
	_step(vitals,record.health_max+5.0)
	_check(is_equal_approx(record.health,record.health_max),"never above its maximum")
	vitals.take(10.0)
	_step(vitals,EnduringVitals.RECOVER_DELAY-1.0)
	vitals.take(0.0)
	_step(vitals,2.0)
	_check(absf(record.health-31.0)<=TOLERANCE,"a new blow starts the wait again, a push without damage does not (%.3f)" % record.health)
	_check(is_zero_approx(vitals.take(NAN)) and is_zero_approx(vitals.take(-5.0)),"a broken amount takes nothing")
	var hero := Node.new()
	var stranger := Node.new()
	_check(not vitals.spares(hero,hero),"a wild animal is not spared by the player")
	record.faction_id = EnduringVitals.COMPANION
	_check(vitals.spares(hero,hero) and vitals.spares(null,hero) and not vitals.spares(stranger,hero),"a companion is spared by its player only")
	hero.free()
	stranger.free()
	var slime := Entity.create("test@slime","slime",1,"water","hostile",20.0)
	_check(slime.damage(25.0) and not slime.alive() and slime.lifecycle_state=="defeated" and is_zero_approx(slime.heal(5.0)),"a creature that can be defeated still is, and stays so")

## The animals in a blow (WorldImpacts), their flight and their HUD.
func _animals() -> void:
	var impacts := WorldImpacts.new()
	impacts.configure(null,null,null)
	root.add_child(impacts)
	var bars := MobBars.new()
	root.add_child(bars)
	bars.set_process(false)
	var hero := CharacterBody3D.new()
	root.add_child(hero)
	hero.global_position = Vector3(0,0,-3)
	var other := Node3D.new()
	root.add_child(other)
	var moosling := Moosling.new()
	root.add_child(moosling)
	moosling.global_position = Vector3.ZERO
	moosling.configure(Entity.create("test@moosling","moosling",1,"nature","wild",40.0),hero,_ground,7)
	var fox := Fadenfuchs.new()
	fox.configure(Entity.create("test@fox","fadenfuchs",1,"frost","wild",40.0),hero,_ground,11)
	root.add_child(fox)
	fox.global_position = Vector3(30,0,0)
	await _frames(3)
	var kinds := [{"body":moosling,"label":"Moosling","wary":Moosling.State.WARY,"flee":Moosling.GAIT_FLEE,"weary":Moosling.GAIT_WEARY},
		{"body":fox,"label":"Fadenfuchs","wary":Fadenfuchs.State.WARY,"flee":Fadenfuchs.GAIT_FLEE,"weary":Fadenfuchs.GAIT_WEARY}]
	for kind: Dictionary in kinds:
		var animal: CharacterBody3D = kind.body
		var label: String = kind.label
		var record: Entity = animal.entity
		_check(record.damaged.get_connections().size()==2,"%s: its numbers and its bar are registered" % label)
		var catalogue: Variant = JSON.parse_string(FileAccess.get_file_as_string(SFX_CATALOGUE))
		var cry: StringName = animal._voice.hurt_id
		_check(not cry.is_empty() and catalogue is Dictionary and (catalogue as Dictionary).has(str(cry)),"%s: a blow that hurts it cries %s, a sound of the catalogue" % [label,cry])
		bars.step(DELTA,animal.global_position)
		_check(not _shows(bars,record),"%s: no bar before its first blow" % label)
		var blow := {"at":animal.global_position,"reach":BLOW_REACH,"damage":12.0,"push":1.0,"element":"nature","source":hero,"player":false}
		var report := impacts.strike(blow)
		_check(animal in report.hit and is_equal_approx(record.health,28.0),"%s: the player's blow hurts it (%.1f)" % [label,record.health])
		_check(animal.state==kind.wary,"%s: and startles it" % label)
		bars.step(DELTA,animal.global_position)
		_check(_shows(bars,record),"%s: after its first blow its bar shows" % label)
		hero.global_position = animal.global_position+Vector3(0,0,-3)
		await _frames(2)
		_check(animal._gait==kind.flee,"%s: it flees in its flight gait (%s)" % [label,animal._gait])
		blow.at = animal.global_position
		blow.damage = 100.0
		impacts.strike(blow)
		_check(record.exhausted() and record.alive(),"%s: a hard blow leaves it exhausted, alive" % label)
		blow.at = animal.global_position
		impacts.strike(blow)
		_check(is_zero_approx(record.health),"%s: exhausted, it takes no more damage" % label)
		hero.global_position = animal.global_position+Vector3(0,0,-3)
		await _frames(2)
		_check(animal.state==kind.wary and animal._gait==kind.weary,"%s: exhausted, it flees slower, at the trot (%s)" % [label,animal._gait])
		animal.vitals.since_hit = EnduringVitals.RECOVER_DELAY-0.05
		await _frames(12)
		_check(record.health>0.0 and not record.exhausted(),"%s: its body recovers by itself (%.2f)" % [label,record.health])
	# A tamed companion: its player's blow passes it by, another's still hurts.
	moosling.follow()
	moosling.entity.health = moosling.entity.health_max
	var report := impacts.strike({"at":moosling.global_position,"reach":BLOW_REACH,"damage":12.0,"push":1.0,"source":hero,"player":false})
	_check(not moosling in report.hit and is_equal_approx(moosling.entity.health,moosling.entity.health_max),"a companion stays out of its player's blow")
	report = impacts.strike({"at":moosling.global_position,"reach":BLOW_REACH,"damage":12.0,"push":1.0,"source":other,"player":false})
	_check(moosling in report.hit and is_equal_approx(moosling.entity.health,moosling.entity.health_max-12.0),"another creature's blow still hurts it")
	_check(is_zero_approx(moosling.take_hit(5.0,moosling.global_position,"",0.0,hero)),"a direct hit of its player does nothing either")
	for node: Node in [moosling,fox,hero,other,bars,impacts]: node.queue_free()
	await process_frame
