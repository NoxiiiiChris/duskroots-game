extends RefCounted
## Promo location scout (tests/capture_promo_clip.gd -- scout): finds open,
## flat spots per landscape near the spawn and saves one wide still of each at
## its planned time of day, so the best places for a clip can be picked by eye.
## Beats name the frames: "<kind>_<n>".

## Landscapes to scout: the biomes a spot must stand in, whether open water
## lies within WATER_NEAR_CELLS, and the time of day (minutes) it is seen at.
const KINDS := {
	"meadow_lake":{"biomes":["grass","grove"],"water":true,"minute":400},
	"forest":{"biomes":["forest"],"water":false,"minute":540},
	"grove":{"biomes":["grove"],"water":false,"minute":1380},
	"stone":{"biomes":["stone"],"water":false,"minute":720},
	"ash":{"biomes":["ash"],"water":false,"minute":900},
	# Stream cells dropping at least FALL_MIN_STEPS to a stream neighbour (waterfalls).
	"fall":{"biomes":[],"water":false,"minute":1050,"fall":true},
}
## Smallest waterfall drop (0.25 m steps); falls are narrow, so their search visits every cell.
const FALL_MIN_STEPS := 8
## Candidates per landscape, at least this far apart (m).
const CANDIDATES := 3
const CANDIDATE_SPACING := 90.0
## Search: every SEARCH_STEP-th cell in rings out to SEARCH_CELLS from the spawn.
const SEARCH_CELLS := 260
const SEARCH_STEP := 3
## A spot is open when its (2*OPEN_CELLS+1)^2 cells are dry ground on one level.
const OPEN_CELLS := 1
const WATER_NEAR_CELLS := 3
## Frames to settle at a spot before its still (light, streaming, sprite).
const STILL_SETTLE := 90

var cap
var app: Node

func _init(capture: Object) -> void:
	cap = capture
	app = capture.app

func run() -> bool:
	# shot=<kind> scouts one landscape only.
	var kinds: Array = [cap.shot] if KINDS.has(cap.shot) else KINDS.keys()
	var spots := _find(kinds,1 if kinds.has("fall") else SEARCH_STEP)
	var total := 0
	for kind: String in spots: total += (spots[kind] as Array).size()
	print("Scout: %d spots %s" % [total,JSON.stringify(spots.keys())])
	if total==0: return false
	for kind: String in spots:
		var n := 0
		for at: Vector3 in spots[kind]:
			await cap.go(at)
			await cap.land()
			app.session.world.state.minute = int(KINDS[kind].minute)
			app.player.facing = "south"
			for i in range(STILL_SETTLE): await cap.step()
			print("Scout %s_%d at %s" % [kind,n,app.player.global_position])
			cap.recording = true
			cap.mark("%s_%d %.0f,%.0f" % [kind,n,at.x,at.z])
			await cap.step()
			cap.recording = false
			n += 1
	return true

## {kind: [positions]} nearest first, CANDIDATE_SPACING apart.
func _find(kinds: Array, search_step: int) -> Dictionary:
	var generator: TerracedWorldGenerator = app.world_root.runtime.generator
	var field := TerracedWorldGenerator.Field.new(generator)
	var metres := generator.cell_metres()
	var spawn: Vector3 = app.player.position
	var cx := floori(spawn.x/metres)
	var cy := floori(spawn.z/metres)
	var found := {}
	for kind: String in kinds: found[kind] = []
	for ring in range(0,SEARCH_CELLS,search_step):
		for dy in range(-ring,ring+1,search_step):
			for dx in range(-ring,ring+1,search_step):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var x := cx+dx
				var y := cy+dy
				var biome := field.climate(x,y)
				for kind: String in kinds:
					var rule: Dictionary = KINDS[kind]
					var list: Array = found[kind]
					if list.size()>=CANDIDATES: continue
					var at := Vector3((x+0.5)*metres,field.level(x,y)*TerracedWorldGenerator.STEP_METRES,(y+0.5)*metres)
					if rule.get("fall",false):
						var foot: Variant = _fall_foot(field,x,y)
						if foot==null: continue
						at = Vector3(((foot as Vector2i).x+0.5)*metres,field.level(foot.x,foot.y)*TerracedWorldGenerator.STEP_METRES,((foot as Vector2i).y+0.5)*metres)
					elif not (rule.biomes as Array).has(biome) or not _open(field,x,y) or (bool(rule.water) and not _water_near(field,x,y)):
						continue
					var apart := true
					for other: Vector3 in list:
						if Vector2(other.x-at.x,other.z-at.z).length()<CANDIDATE_SPACING: apart = false
					if apart: list.append(at)
	return found

## The cell below a waterfall starting at (x, y): a stream neighbour at least
## FALL_MIN_STEPS lower, or null.
func _fall_foot(field: TerracedWorldGenerator.Field, x: int, y: int) -> Variant:
	if field.stream(x,y)==0: return null
	for step: Vector2i in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]:
		var n := Vector2i(x,y)+step
		if (field.stream(n.x,n.y)!=0 or field.is_water(n.x,n.y)) and field.level(x,y)-field.level(n.x,n.y)>=FALL_MIN_STEPS:
			return n
	return null

func _open(field: TerracedWorldGenerator.Field, x: int, y: int) -> bool:
	var own := field.level(x,y)
	for dy in range(-OPEN_CELLS,OPEN_CELLS+1):
		for dx in range(-OPEN_CELLS,OPEN_CELLS+1):
			if field.is_water(x+dx,y+dy) or field.stream(x+dx,y+dy)!=0 or field.level(x+dx,y+dy)!=own: return false
	return true

func _water_near(field: TerracedWorldGenerator.Field, x: int, y: int) -> bool:
	for dy in range(-WATER_NEAR_CELLS,WATER_NEAR_CELLS+1):
		for dx in range(-WATER_NEAR_CELLS,WATER_NEAR_CELLS+1):
			if field.is_water(x+dx,y+dy): return true
	return false
