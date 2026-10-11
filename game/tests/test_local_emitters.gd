extends SceneTree
## What is left of WindParticles (the ambient particles, the crown leaves and
## the rain's drops are removed until A8.5, user 2026-10-11): it switches the
## local emitters, waterfall spray and steam, on within their reach of the
## world's focus and off beyond it, follows the focus, and makes no particle
## of its own.

## How far inside and outside an emitter's reach the test puts one (m).
const MARGIN := 1.0
## How far the focus moves away (in reaches).
const AWAY := 4.0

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
	# Only the world's focus is read: the world never enters the tree.
	var world := GeneratedWorld.new()
	world.focus = Vector3(40.0,0.0,-24.0)
	var wind := WindParticles.new()
	root.add_child(wind)
	wind.configure(world,world.props)
	check(WindParticles.LOCAL_EMITTERS.size()==2 and WindParticles.LOCAL_EMITTERS.has(WaterfallSpray.GROUP) and WindParticles.LOCAL_EMITTERS.has(MeetSteam.GROUP),
		"the local emitters are the waterfall spray and the steam")
	var emitters := {}
	for group: String in WindParticles.LOCAL_EMITTERS:
		var reach := float(WindParticles.LOCAL_EMITTERS[group])
		var near := _emitter(group,world.focus+Vector3(reach-MARGIN,3.0,0.0),false)
		var far := _emitter(group,world.focus+Vector3(0.0,0.0,reach+MARGIN),true)
		emitters[group] = [near,far]
	wind.update_local_emitters()
	for group: String in emitters:
		check(emitters[group][0].emitting,"%s within its reach of the focus emits (its height does not count)" % group)
		check(not emitters[group][1].emitting,"%s beyond its reach is idle" % group)
	# The focus moves on: the node's own step switches them.
	var longest := 0.0
	for group: String in WindParticles.LOCAL_EMITTERS: longest = maxf(longest,float(WindParticles.LOCAL_EMITTERS[group]))
	world.focus += Vector3(longest*AWAY,0.0,0.0)
	wind._process(WindParticles.UPDATE_SECONDS)
	for group: String in emitters:
		check(not emitters[group][0].emitting and not emitters[group][1].emitting,"%s is idle once the focus has moved away" % group)
	check(wind.get_child_count()==0,"the node makes no particles of its own (%d children)" % wind.get_child_count())
	for group: String in emitters:
		for emitter: CPUParticles3D in emitters[group]: emitter.free()
	wind.free()
	world.free()
	print("LOCAL EMITTER TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _emitter(group: String, at: Vector3, emitting: bool) -> CPUParticles3D:
	var emitter := CPUParticles3D.new()
	emitter.emitting = emitting
	emitter.add_to_group(group)
	root.add_child(emitter)
	emitter.global_position = at
	return emitter
