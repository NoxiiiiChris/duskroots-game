extends SceneTree
## Dig review (A4.7 review tool, not a test): the real game on a developer
## seed, digging and shaping at the nearest mountain cliff and lowland cliff
## through the real edit authority, as the rift tool sends it:
##   pit    a hard 1 m hole at the cliff foot, into the wall's line
##   notch  a soft passage cut into the cliff at its foot level
##   raise  earth filled against the wall up to 0.5 m below its rim
## Each stroke is one undo step. Prints the edit latency (submit to swap), then
## walks the player into the pit and out again (jumping), into the notch, and
## along the wall; then undoes all strokes and redoes one. Shots before, after,
## undone and redone.
## Usage: Godot --path game --script res://tests/capture_dig_review.gd -- [seed,seed,...]
## Writes artifacts/dig-review/seed_<seed>_<spot>_<stage>.png (1280x800).

const DEFAULT_SEEDS := ["1"]
const TALL_STEPS := 16
const LOW_STEPS := Vector2i(6,14)
const LOWLANDS := ["grass","grove","forest"]
const SEARCH_CELLS := 180
## Strokes: along the wall (m, from its middle), out from it (m, low side
## positive), target relative to the low ("low") or high ("high") level.
const STROKES := [
	{"name":"pit","along":Vector2(-1.25,1.25),"out":Vector2(-0.2,1.5),"from":"low","steps":-4,"fit":"cut","style":"hard"},
	{"name":"notch","along":Vector2(2.5,3.5),"out":Vector2(-2.0,1.0),"from":"low","steps":0,"fit":"cut","style":"soft"},
	{"name":"raise","along":Vector2(-4.0,-2.5),"out":Vector2(0.0,1.5),"from":"high","steps":-2,"fit":"fill","style":"hard"},
]
const HOP_METRES := 10.0
const HOP_LIFT := 2.0
const HOP_FRAMES := 30
const READY_FRAMES := 1200
const SETTLE_FRAMES := 600
const IDLE_FRAMES := 1200
const SHOT_FRAMES := 20
const WALK_FRAMES := 120
const ZOOM := 16.0
const NOON := 720
const DIG_MATERIAL := "earth"
## Player start (m out from the wall) for the walks; screen input threshold.
const WALK_START := 2.5
const INPUT_DEAD := 0.3

var app: Node
var world: GeneratedWorld
var serial := 0
var directory := ""

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var seeds: Array = DEFAULT_SEEDS
	for argument: String in OS.get_cmdline_user_args():
		if not argument.begins_with("--"): seeds = argument.split(",")
	root.size = Vector2i(1280,800)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	directory = ProjectSettings.globalize_path("res://../artifacts/dig-review")
	DirAccess.make_dir_recursive_absolute(directory)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	for seed_text: String in seeds:
		app.developer_seed = seed_text
		app.open_world(null)
		for i in range(READY_FRAMES):
			await process_frame
			if app.world_ready: break
		app.begin()
		app.session.time_frozen = true
		app.session.world.state.minute = NOON
		world = app.world_root
		app.session.world.credit_matter("local",{DIG_MATERIAL:2000})
		var generator: TerracedWorldGenerator = world.runtime.generator
		for tall: bool in [true,false]:
			var spot: Variant = _find(generator,app.player.position,tall)
			var name := "tall" if tall else "lowland"
			if spot==null:
				print("seed %s: no %s spot" % [seed_text,name])
				continue
			await _review(seed_text,name,spot)
	quit(0)

func _review(seed_text: String, name: String, spot: Dictionary) -> void:
	var wall: Vector2 = spot.wall
	var out: Vector2 = spot.out
	var start := wall+out*WALK_START
	await _go(Vector3(start.x,float(spot.low)*TerrainEdits.STEP_METRES,start.y))
	app.zoom_target = ZOOM
	app.camera.size = ZOOM
	var prefix := "%s/seed_%s_%s" % [directory,seed_text,name]
	await _shot(prefix+"_before")
	for stroke: Dictionary in STROKES:
		var level: int = (int(spot.low) if stroke.from=="low" else int(spot.high))+int(stroke.steps)
		var targets := _targets(spot,stroke,level)
		if targets.is_empty(): continue
		app.session.world.player_vitals("local").rift_energy = 100.0
		await _idle()
		var intent := {"intent_id":_id(),"actor":"local","op":"set","center":[targets[0][0],targets[0][1]],"size":1,
			"style":stroke.style,"base_revision":world.authority.revision(),"targets":targets,"fit":stroke.fit}
		if stroke.fit!="cut": intent["material"] = DIG_MATERIAL
		world.undo.begin("local")
		var result := world.submit_edit(intent)
		world.undo.end()
		await _settle()
		print("%s %s %s: %s %s, %d columns, edit visible after %.0f ms (worker %.0f ms)" % [seed_text,name,stroke.name,result.ok,result.reason,
			(result.changed as Array).size(),world.last_edit_latency_ms,world.last_rebuild_ms])
	await _shot(prefix+"_after")
	await _walks(seed_text,name,spot)
	for i in range(STROKES.size()):
		await _idle()
		var undone := world.submit_undo({"intent_id":_id(),"actor":"local","op":"undo"})
		await _settle()
		print("%s %s undo: %s %s, visible after %.0f ms" % [seed_text,name,undone.ok,undone.reason,world.last_edit_latency_ms])
	await _shot(prefix+"_undone")
	var redone := world.submit_undo({"intent_id":_id(),"actor":"local","op":"redo"})
	await _settle()
	print("%s %s redo: %s %s, visible after %.0f ms" % [seed_text,name,redone.ok,redone.reason,world.last_edit_latency_ms])
	await _shot(prefix+"_redone")

## Walks: into the pit and out (jumping), into the notch, along the wall.
func _walks(seed_text: String, name: String, spot: Dictionary) -> void:
	var wall: Vector2 = spot.wall
	var out: Vector2 = spot.out
	var along := Vector2(-out.y,out.x)
	var low := float(spot.low)*TerrainEdits.STEP_METRES
	var walks := [
		{"name":"into pit","from":wall+out*WALK_START,"toward":-out,"jump":false},
		{"name":"out of pit","from":Vector2.INF,"toward":out,"jump":true},
		{"name":"into notch","from":wall+out*WALK_START+along*3.0,"toward":-out,"jump":false},
		{"name":"along wall","from":wall+out*0.6-along*5.5,"toward":along,"jump":false},
	]
	for walk: Dictionary in walks:
		if walk.from!=Vector2.INF:
			app.player.position = Vector3(walk.from.x,low+0.3,walk.from.y)
			app.player.velocity = Vector3.ZERO
			for i in range(10): await physics_frame
		var began: Vector3 = app.player.position
		var lowest := began.y
		var deepest := INF
		_press(walk.toward,true)
		for i in range(WALK_FRAMES):
			if walk.jump: app.player.start_jump()
			await physics_frame
			var at: Vector3 = app.player.position
			lowest = minf(lowest,at.y)
			deepest = minf(deepest,(Vector2(at.x,at.z)-wall).dot(out))
		_press(walk.toward,false)
		var ended: Vector3 = app.player.position
		print("%s %s walk %s: moved %.2f m, height %.2f -> %.2f (lowest %.2f, low ground %.2f), closest to wall line %.2f m" % [seed_text,name,walk.name,
			Vector2(ended.x-began.x,ended.z-began.z).length(),began.y,ended.y,lowest,low,deepest])

func _press(toward: Vector2, down: bool) -> void:
	var screen := CardinalFacing.world_to_screen(Vector3(toward.x,0.0,toward.y))
	for pair: Array in [["move_right",screen.x>INPUT_DEAD],["move_left",screen.x<-INPUT_DEAD],["move_down",screen.y>INPUT_DEAD],["move_up",screen.y<-INPUT_DEAD]]:
		if down and pair[1]: Input.action_press(pair[0])
		else: Input.action_release(pair[0])

## Columns [x, z, level] of a stroke's rectangle beside the wall.
func _targets(spot: Dictionary, stroke: Dictionary, level: int) -> Array:
	var wall: Vector2 = spot.wall
	var out: Vector2 = spot.out
	var along := Vector2(-out.y,out.x)
	var targets := []
	var low := TerrainEdits.column_at(wall.x-6.0,wall.y-6.0)
	var high := TerrainEdits.column_at(wall.x+6.0,wall.y+6.0)
	for z in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			var offset := (Vector2(x,z)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES-wall
			var a := offset.dot(along)
			var o := offset.dot(out)
			if a>=stroke.along.x and a<=stroke.along.y and o>=stroke.out.x and o<=stroke.out.y: targets.append([x,z,level])
	return targets

## Nearest cell with a wall toward east or south (facing the camera): a tall
## mountain cliff or a lowland cliff; {wall, out, low, high} or null.
func _find(generator: TerracedWorldGenerator, around: Vector3, tall: bool) -> Variant:
	var field := TerracedWorldGenerator.Field.new(generator)
	var cell_metres := TerrainPresenter.CELL_METRES
	var centre := Vector2i(floori(around.x/cell_metres),floori(around.z/cell_metres))
	for ring in range(2,SEARCH_CELLS):
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var at := centre+Vector2i(dx,dy)
				var info := field.cell(at.x,at.y)
				if info.kind!="ground": continue
				if not tall and not LOWLANDS.has(str(info.biome)): continue
				for side: Vector2i in [Vector2i(1,0),Vector2i(0,1)]:
					var fits := true
					# A straight stretch: the cells beside have the same drop.
					for shift in range(-2,3):
						var across := Vector2i(side.y,side.x)*shift
						var high := field.cell(at.x+across.x,at.y+across.y)
						var low := field.cell(at.x+across.x+side.x,at.y+across.y+side.y)
						var drop := int(high.level)-int(low.level)
						if high.kind!="ground" or low.kind!="ground" or high.level!=info.level: fits = false
						elif tall and drop<TALL_STEPS: fits = false
						elif not tall and (drop<LOW_STEPS.x or drop>LOW_STEPS.y): fits = false
					if not fits: continue
					var low_cell := field.cell(at.x+side.x,at.y+side.y)
					return {"wall":(Vector2(at)+Vector2(0.5,0.5)+Vector2(side)*0.5)*cell_metres,"out":Vector2(side),
						"low":int(low_cell.level),"high":int(info.level)}
	return null

func _go(target: Vector3) -> void:
	while Vector2(app.player.position.x-target.x,app.player.position.z-target.z).length()>0.5:
		var next: Vector3 = app.player.position.move_toward(Vector3(target.x,app.player.position.y,target.z),HOP_METRES)
		next.y = maxf(target.y,app.player.position.y)+HOP_LIFT
		app.player.position = next
		app.player.velocity = Vector3.ZERO
		app.last_safe_position = next
		app.focus = next
		for i in range(HOP_FRAMES): await physics_frame
	for i in range(HOP_FRAMES): await physics_frame

## Waits until streaming, chunk jobs and cover builds rest, so a stroke's
## latency is the edit's own.
func _idle() -> void:
	for i in range(IDLE_FRAMES):
		if world.runtime.jobs.is_empty() and world.runtime.pending.is_empty() and world.jobs_idle(): return
		await process_frame
	print("world not idle after %d frames" % IDLE_FRAMES)

func _settle() -> void:
	for i in range(SETTLE_FRAMES):
		await process_frame
		if world.edits_settled(): break

func _shot(path: String) -> void:
	for i in range(SHOT_FRAMES): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path+".png")

func _id() -> String:
	serial += 1
	return "dig-review:%d" % serial
