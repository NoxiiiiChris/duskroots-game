extends SceneTree
## Play at the fish (fish review tool, not a test): the real game on a
## developer seed (no catalogue world, nothing saved), the player set on the
## bank of the nearest water of `--water` (river first, then a brook) whose
## chunk plans fish (FishHabitat), then the game is the player's: the mouse
## pointer, the keys and the clock run as in play. `--here` only loads the
## world and leaves the player at its start (a clip from where play begins).
## `--probe=<file>` writes a line a second while it is played: where the
## player stands and what the frames cost (performance review, user
## 2026-10-26: the places it stutters).
## Usage: Godot --path game --script res://tests/play_fish_water.gd -- [--seed=<digits>] [--water=river,stream,lake,special] [--here] [--probe=<file>]
## Prints where the player stands and which fish the water's chunk plans.

const CoverSpot := preload("res://tests/cover_spot.gd")

const DEFAULT_SEED := "1"
const DEFAULT_WATERS := "river,stream"
## The world may take this long to get ready (ms; a loaded machine starts slowly).
const WAIT_MSEC := 180000
## Chunks round the start looked through for fish (rings) and the rings of
## 2 m cells round a group's anchor looked through for a dry bank.
const SEARCH_RINGS := 24
const BANK_RINGS := 4
## The morning it starts in (minute of the day).
const MORNING := 540
## The probe's line every so many seconds (µs).
const PROBE_USEC := 1000000
const PROBE_HEADER := "seconds\tx\ty\tz\tfps\tworst_ms\tprocess_ms\tphysics_ms\tdraw_calls\tobjects\tprimitives\tnodes\tfish\tactors\tlights"

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var seed_text := DEFAULT_SEED
	var waters := DEFAULT_WATERS.split(",")
	var here := "--here" in OS.get_cmdline_user_args()
	var probe := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="): seed_text = argument.trim_prefix("--seed=")
		elif argument.begins_with("--water="): waters = argument.trim_prefix("--water=").split(",")
		elif argument.begins_with("--probe="): probe = argument.trim_prefix("--probe=")
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.developer_seed = seed_text
	app.open_world(null)
	var waiting := Time.get_ticks_msec()
	while not app.world_ready and Time.get_ticks_msec()-waiting<WAIT_MSEC: await process_frame
	if not app.world_ready or app.world_root.status=="FAILED_FALLBACK":
		print("PLAY FISH: seed %s: the world did not get ready" % seed_text)
		return
	app.begin()
	if not probe.is_empty(): _probe(app,probe)
	if here:
		print("PLAY FISH: the player starts at %s" % app.player.global_position)
		return
	app.session.world.state.minute = MORNING
	var world: GeneratedWorld = app.world_root
	var found := _nearest(world,app.player.global_position,waters)
	if found.is_empty():
		print("PLAY FISH: no %s with fish within %d chunks" % [",".join(waters),SEARCH_RINGS])
		return
	var cell: Vector2i = found.cell
	var metres := world.runtime.generator.cell_metres()
	var anchor := (Vector2(cell)+Vector2(0.5,0.5))*metres
	var bank: Dictionary = world.open_spot_near(anchor.x,anchor.y,BANK_RINGS)
	var stand := Vector3(float(bank.get("x",anchor.x)),0.0,float(bank.get("z",anchor.y)))
	stand.y = float(world.authority.height(TerrainEdits.column_at(stand.x,stand.z)))*TerrainEdits.STEP_METRES
	await CoverSpot.go(self,app,stand)
	print("PLAY FISH: the player stands at %s by the %s at %s; its chunk plans %s" % [app.player.global_position,found.water,Vector3(anchor.x,0.0,anchor.y),found.groups])

## A line every PROBE_USEC while the game runs: the seconds since it began,
## where the player stands, the frames' rate and the worst of them, the
## engine's process and physics time, what was drawn, the fish, the actors
## and the effect lights shown.
func _probe(app: Node, path: String) -> void:
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file==null:
		print("PLAY FISH: no probe file at %s" % path)
		return
	file.store_line(PROBE_HEADER)
	var began := Time.get_ticks_usec()
	var from := began
	var last := began
	var worst := 0
	var frames := 0
	while is_instance_valid(app) and is_instance_valid(app.player):
		await process_frame
		var now := Time.get_ticks_usec()
		worst = maxi(worst,now-last)
		last = now
		frames += 1
		if now-from<PROBE_USEC: continue
		var at: Vector3 = app.player.global_position
		var fish := (app.mobs.fishes as FishSpawner).fishes.size() if app.mobs!=null else 0
		file.store_line("%.0f\t%.1f\t%.1f\t%.1f\t%.1f\t%.1f\t%.2f\t%.2f\t%d\t%d\t%d\t%d\t%d\t%d\t%d" % [
			float(now-began)/1000000.0,at.x,at.y,at.z,float(frames)*1000000.0/float(now-from),float(worst)/1000.0,
			Performance.get_monitor(Performance.TIME_PROCESS)*1000.0,Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0,
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
			fish,get_nodes_in_group(ActorContact.GROUP).size(),EffectLights.shown()])
		file.flush()
		from = now
		worst = 0
		frames = 0

## The nearest chunk round `from` whose plan holds a group in one of `waters`
## (in their order of preference): {cell, water, groups}; {} for none.
static func _nearest(world: GeneratedWorld, from: Vector3, waters: PackedStringArray) -> Dictionary:
	var centre := ChunkRuntimeCoordinator.coord_for_position(from)
	for water: String in waters:
		for ring in range(SEARCH_RINGS):
			for dy in range(-ring,ring+1):
				for dx in range(-ring,ring+1):
					if maxi(absi(dx),absi(dy))!=ring: continue
					var plan := FishHabitat.plan(world.runtime.generator,ChunkCoord.create(centre.x+dx,centre.y+dy))
					var here := plan.filter(func(group: Dictionary) -> bool: return str(group.water)==water)
					if here.is_empty(): continue
					var kinds := []
					for group: Dictionary in plan: kinds.append("%s x%d (%s)" % [group.kind,(group.members as Array).size(),group.water])
					return {"cell":here[0].cell,"water":water,"groups":", ".join(kinds)}
	return {}
