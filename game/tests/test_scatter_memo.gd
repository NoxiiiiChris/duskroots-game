extends SceneTree
## The scatter's memo changes no placement (performance package 1,
## 2026-10-09): a chunk's candidates are the same with a fresh memo per call,
## with one memo walked row by row and with one walked backwards, in single
## biomes and across a biome border; the starter Moosling's spot is searched
## once per world.

const SEED := "4242"
## The chunks compared, round the origin (16 m each).
const REACH := 3
const BIOMES := ["forest","grass","swamp"]
## Metres across of a stripe of the mixed-biome case.
const STRIPE_METRES := 24.0
const NO_CLEARING := Vector3(-100000.0,0.0,-100000.0)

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
	var seed := WorldSeed.create(SEED)
	var catalog := WorldPropCatalog.load_default()
	var coords: Array[ChunkCoord] = []
	for cy in range(-REACH,REACH+1):
		for cx in range(-REACH,REACH+1):
			coords.append(ChunkCoord.create(cx,cy))
	var cases := {}
	for biome: String in BIOMES:
		cases[biome] = func(_x: float, _z: float) -> String: return biome
	cases["striped"] = func(x: float, _z: float) -> String: return BIOMES[posmod(floori(x/STRIPE_METRES),BIOMES.size())]
	for case: String in cases:
		var at: Callable = cases[case]
		var plain := {}
		var total := 0
		for coord: ChunkCoord in coords:
			plain[coord.key()] = _print_of(WorldPropScatter.candidates(seed,catalog,coord,NO_CLEARING,0.0,at,at,true))
			total += int(plain[coord.key()].count("\n"))
		check(total>0,case+": the strip holds props")
		var forward := {}
		var same := true
		for coord: ChunkCoord in coords:
			same = same and plain[coord.key()]==_print_of(WorldPropScatter.candidates(seed,catalog,coord,NO_CLEARING,0.0,at,at,true,forward))
		check(same,case+": one memo walked forward places the same props")
		var backward := {}
		same = true
		for index in range(coords.size()-1,-1,-1):
			var coord := coords[index]
			same = same and plain[coord.key()]==_print_of(WorldPropScatter.candidates(seed,catalog,coord,NO_CLEARING,0.0,at,at,true,backward))
		check(same,case+": one memo walked backward places the same props")
		check(forward.size()>coords.size(),case+": the memo holds the neighbours too")
	# The spawn clearing is the placed chunk's own filter: the memo never carries it.
	var at: Callable = cases["forest"]
	var memo := {}
	var origin := ChunkCoord.create(0,0)
	var open := _print_of(WorldPropScatter.candidates(seed,catalog,origin,NO_CLEARING,0.0,at,at,true,memo))
	var cleared := _print_of(WorldPropScatter.candidates(seed,catalog,origin,Vector3(8.0,0.0,8.0),6.0,at,at,true,memo))
	check(cleared==_print_of(WorldPropScatter.candidates(seed,catalog,origin,Vector3(8.0,0.0,8.0),6.0,at,at,true)) and cleared!=open,
		"a clearing filters the same props with and without a memo")
	print("SCATTER MEMO: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

## Every candidate of a chunk as one line, in placement order.
func _print_of(candidates: Array[Dictionary]) -> String:
	var lines := PackedStringArray()
	for candidate: Dictionary in candidates:
		lines.append("%s|%s|%.6f|%.6f|%s|%s|%d" % [candidate.key,candidate.prop.id,candidate.x,candidate.z,candidate.flip,candidate.biome,candidate.priority])
	return "\n".join(lines)+"\n"
