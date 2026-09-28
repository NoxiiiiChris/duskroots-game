extends SceneTree
## Neuro prototype benchmark (not part of the suite): every scenario against
## brains A (classic), B (bio) and C (mushroom), determinism and save/load
## checks, and brain cost for 1/100/500 foxes.
## Usage: Godot --headless --path game --script res://prototype/neuro/run_benchmark.gd
## Writes artifacts/neuro-prototype/benchmark.json and benchmark.md.

const Sim := preload("res://prototype/neuro/simulation/neuro_sim.gd")
const Scenarios := preload("res://prototype/neuro/simulation/neuro_scenarios.gd")
const KINDS := ["classic", "bio", "mushroom"]
const PERF_COUNTS := [1, 100, 500]
const PERF_SECONDS := 5.0
const PERF_SPAN := 100.0
const PERF_WALLS := 20
const SAVE_AT_SECONDS := 60.0
const PERF_SEED := 12345
## The memory scenario is averaged over several individuals.
const MEMORY_SEEDS := [3, 7, 11, 19, 23, 29, 31, 37, 41, 43, 47, 53, 59, 61, 67, 71]

func _initialize() -> void:
	var report := {"scenarios": [], "determinism": {}, "save_load": {}, "perf": [], "save_bytes": {}}
	for name: String in Scenarios.NAMES:
		if name=="scare_then_return": continue
		for kind: String in KINDS:
			report.scenarios.append(Scenarios.run(name, kind))
	for kind: String in KINDS:
		for scare: bool in [true, false]:
			report.scenarios.append(_memory_average(kind, scare))
	for kind: String in KINDS:
		report.determinism[kind] = Scenarios.run("scare_then_return", kind).digest==Scenarios.run("scare_then_return", kind).digest
		report.save_load[kind] = _save_load_equal(kind)
		report.save_bytes[kind] = JSON.stringify(Sim.make_brain(kind, 7).as_data(), "", true, true).length()
	for count: int in PERF_COUNTS:
		for kind: String in KINDS:
			for all_active: bool in [true, false]:
				report.perf.append(_perf(kind, count, all_active))
	var out_dir := ProjectSettings.globalize_path("res://").path_join("../artifacts/neuro-prototype").simplify_path()
	DirAccess.make_dir_recursive_absolute(out_dir)
	var json := FileAccess.open(out_dir.path_join("benchmark.json"), FileAccess.WRITE)
	json.store_string(JSON.stringify(report, "  "))
	var md := FileAccess.open(out_dir.path_join("benchmark.md"), FileAccess.WRITE)
	md.store_string(_markdown(report))
	print(_markdown(report))
	quit()

## The memory scenario averaged over several individuals (seeds).
func _memory_average(kind: String, scare: bool) -> Dictionary:
	var next_day := 0.0
	var day_7 := 0.0
	var sample := {}
	for seed_value: int in MEMORY_SEEDS:
		sample = Scenarios.run("scare_then_return", kind, seed_value, scare)
		next_day += sample.near_place_next_day
		day_7 += sample.near_place_day_7
	sample.scenario = "scare_then_return (%d foxes%s)" % [MEMORY_SEEDS.size(), "" if scare else ", control without scare"]
	sample.near_place_next_day = next_day/MEMORY_SEEDS.size()
	sample.near_place_day_7 = day_7/MEMORY_SEEDS.size()
	return sample

## A run with a JSON save/restore of the brain halfway must replay identically.
func _save_load_equal(kind: String) -> bool:
	var plain := Sim.new()
	var restored := Sim.new()
	for sim: RefCounted in [plain, restored]:
		sim.add_fox("fox", Vector2.ZERO, kind, 11)
		sim.arena.add_player("p1", Vector2(0.0, 16.0))
	var steps := int(120.0/Sim.STEP)
	for i in range(steps):
		for sim: RefCounted in [plain, restored]:
			var p: Vector2 = sim.arena.players.p1.pos
			var target := Vector2(0.0, 2.0) if i<int(20.0/Sim.STEP) else Vector2(12.0, 12.0)
			sim.arena.move_player("p1", p.move_toward(target, 3.9*Sim.STEP), Sim.STEP, i<int(20.0/Sim.STEP))
			sim.step()
		if i==int(SAVE_AT_SECONDS/Sim.STEP):
			var fox: Dictionary = restored.foxes[0]
			var text := JSON.stringify(fox.brain.as_data(), "", true, true)
			var fresh: RefCounted = Sim.make_brain(kind, 999)
			fresh.from_data(JSON.parse_string(text))
			fox.brain = fresh
	return plain.digest()==restored.digest()

func _perf(kind: String, count: int, all_active: bool) -> Dictionary:
	var sim := Sim.new()
	sim.force_active = all_active
	sim.arena.bounds = Rect2(-PERF_SPAN, -PERF_SPAN, PERF_SPAN*2.0, PERF_SPAN*2.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = PERF_SEED
	var roll := func() -> float: return rng.randf()
	for i in range(PERF_WALLS):
		var a := Vector2(roll.call()-0.5, roll.call()-0.5)*PERF_SPAN*1.8
		sim.arena.walls.append([a, a+Vector2(roll.call()-0.5, roll.call()-0.5)*20.0])
	for i in range(count):
		sim.add_fox("f%d" % i, Vector2(roll.call()-0.5, roll.call()-0.5)*PERF_SPAN*1.8, kind, i+1)
	sim.arena.add_player("p1", Vector2.ZERO)
	var frames := int(PERF_SECONDS/Sim.STEP)
	var started := Time.get_ticks_usec()
	for i in range(frames):
		var p: Vector2 = sim.arena.players.p1.pos
		sim.arena.move_player("p1", p+Vector2(cos(i*0.01), sin(i*0.01))*1.9*Sim.STEP, Sim.STEP, false)
		sim.step()
	var total := Time.get_ticks_usec()-started
	return {"brain": kind, "foxes": count, "tiers": "all active (10 Hz)" if all_active else "LOD tiers",
		"brain_ticks": sim.brain_ticks, "usec_per_brain_tick": snappedf(float(sim.brain_usec)/maxf(1.0, sim.brain_ticks), 0.1),
		"brain_ms_per_frame": snappedf(float(sim.brain_usec)/1000.0/frames, 0.001),
		"sim_ms_per_frame": snappedf(float(total)/1000.0/frames, 0.001)}

func _markdown(report: Dictionary) -> String:
	var lines := ["# Neuro prototype benchmark", "", "## Scenarios", "",
		"| Scenario | Brain | first flee at (m) | closest (m) | actions (s) | extra |", "|---|---|---|---|---|---|"]
	for m: Dictionary in report.scenarios:
		var extra := ""
		if m.has("near_place_next_day"):
			extra = "near scare place: next day %.1f %%, day 7 %.1f %%" % [m.near_place_next_day*100.0, m.near_place_day_7*100.0]
		lines.append("| %s | %s | %s | %s | %s | %s |" % [m.scenario, m.brain, str(m.first_flee_distance), str(m.closest), JSON.stringify(m.actions), extra])
	lines.append_array(["", "## Determinism and save/load", "", "| Brain | same run twice | save/load mid-run | save size (bytes) |", "|---|---|---|---|"])
	for kind: String in KINDS:
		lines.append("| %s | %s | %s | %d |" % [kind, str(report.determinism[kind]), str(report.save_load[kind]), report.save_bytes[kind]])
	lines.append_array(["", "## Cost", "", "| Brain | foxes | tiers | brain ticks | µs/brain tick | brain ms/frame | sim ms/frame |", "|---|---|---|---|---|---|---|"])
	for p: Dictionary in report.perf:
		lines.append("| %s | %d | %s | %d | %.1f | %.3f | %.3f |" % [p.brain, p.foxes, p.tiers, p.brain_ticks, p.usec_per_brain_tick, p.brain_ms_per_frame, p.sim_ms_per_frame])
	return "\n".join(lines)+"\n"
