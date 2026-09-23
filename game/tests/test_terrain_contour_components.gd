extends SceneTree
const Components = preload("res://scripts/world/terrain_contour_components.gd")
const Incidence = preload("res://scripts/world/terrain_contour_incidence.gd")
const Connectivity = preload("res://scripts/world/terrain_contour_connectivity.gd")
# Complete independent Python integer/Fraction/SHA256 goldens.
const GOLDENS = {"square":{"coords":[[-55,-1],[-54,-1],[-55,0],[-54,0]],"hash":"c4b747876e55d3e8d348fdde037c03aff6b17606364ae10caf39fc73d46d771b","source_hash":"9c991fe3696a5bf3cd9c6e04585180bf196596c1c71faf50418a12f93afce7ab","members":[["a4c97344274b6e85e3d9a6ff9dc7d9e088487ec83f2de0eacd4e277b94afc1d7/overworld/-7,-1/1,7/ground/-1250","a4c97344274b6e85e3d9a6ff9dc7d9e088487ec83f2de0eacd4e277b94afc1d7/overworld/-7,0/1,0/ground/-1250"]]},"vertical":{"coords":[[-1,-490],[0,-490]],"hash":"c088269f1760aba828580d791f94833e2030e44eb59dac27920df535036db0fb","source_hash":"15fcb02f32874765563056bc2764425c3d236b7071e95082c3f856dbc8a683b0","members":[["a4c97344274b6e85e3d9a6ff9dc7d9e088487ec83f2de0eacd4e277b94afc1d7/overworld/-1,-62/7,6/ground/-1750","a4c97344274b6e85e3d9a6ff9dc7d9e088487ec83f2de0eacd4e277b94afc1d7/overworld/0,-62/0,6/ground/-1750"]]},"equality":{"coords":[[26,-99],[27,-99]],"hash":"2c4dc53a7f47bdbc9c5d5f99823b75a6b8c186015b44450110e9558e5e4b3d16","source_hash":"45a682cae9dd8655fb808027f8f118c482ce6bb6e133226e85baea60e646db01","members":[["a4c97344274b6e85e3d9a6ff9dc7d9e088487ec83f2de0eacd4e277b94afc1d7/overworld/3,-13/3,5/ground/-750"]]},"far":{"coords":[[7000000000000,-6999999999948],[7000000000001,-6999999999948],[7000000000000,-6999999999947],[7000000000001,-6999999999947]],"hash":"5fbce7e9099a445f9f4fa0ce092120ca46c7ac64dcdf78603de3617c540a354c","source_hash":"2797ad17d52c53441aca9383fec602759932bde1ddbbdad16d883c9f91ef228d","members":[["a4c97344274b6e85e3d9a6ff9dc7d9e088487ec83f2de0eacd4e277b94afc1d7/overworld/875000000000,-874999999994/1,5/ground/-1000"]]},"minmin":{"coords":[[-8796093022200,-8796093022176],[-8796093022199,-8796093022176],[-8796093022200,-8796093022175],[-8796093022199,-8796093022175]],"hash":"3ab836f9edd5bed4e129c08e136e98c75877ac467ecf212c60ad0cbe00bd1ba0","source_hash":"5defc592962b1a8c7f10f67478a80fb279d375ac20d2155cbc185aa7fe0e8314","members":[["a4c97344274b6e85e3d9a6ff9dc7d9e088487ec83f2de0eacd4e277b94afc1d7/overworld/-1099511627775,-1099511627772/0,1/ground/250"]]},"minmax":{"coords":[[-8796093022200,8796093022175],[-8796093022199,8796093022175],[-8796093022200,8796093022176],[-8796093022199,8796093022176]],"hash":"7c384672e99987e60af34d3a7b0596219ff058d3da2d188d0a62a97768ba1f00","source_hash":"25d0ae30441d4351ae83f502e243802dc6654c977c01fc8e3ce7708f91de977b","members":[["a4c97344274b6e85e3d9a6ff9dc7d9e088487ec83f2de0eacd4e277b94afc1d7/overworld/-1099511627775,1099511627771/0,7/ground/-250","a4c97344274b6e85e3d9a6ff9dc7d9e088487ec83f2de0eacd4e277b94afc1d7/overworld/-1099511627775,1099511627772/0,0/ground/-250","a4c97344274b6e85e3d9a6ff9dc7d9e088487ec83f2de0eacd4e277b94afc1d7/overworld/-1099511627775,1099511627772/1,0/ground/-250"]]},"maxmin":{"coords":[[8796093022206,-8796093022168],[8796093022207,-8796093022168],[8796093022206,-8796093022167],[8796093022207,-8796093022167]],"hash":"78f010cf7bad41480a0ed6a8e3e2d0ecbafcc0200fa1ee2826a532239dbab9a2","source_hash":"2ab845911d1680a0cc8c2572b548cf5a09d58d6113700ccd99852a75aea305b9","members":[["a4c97344274b6e85e3d9a6ff9dc7d9e088487ec83f2de0eacd4e277b94afc1d7/overworld/1099511627775,-1099511627771/7,0/ground/-1500","a4c97344274b6e85e3d9a6ff9dc7d9e088487ec83f2de0eacd4e277b94afc1d7/overworld/1099511627775,-1099511627771/7,1/ground/-1500"]]},"maxmax":{"coords":[[8796093022206,8796093022199],[8796093022207,8796093022199],[8796093022206,8796093022200],[8796093022207,8796093022200]],"hash":"bdfdeb35bfb7a2bfd14669cee7f475ee021d86b8fa5275d2d23773312a8e39db","source_hash":"74ce0c5dcbf34c1c3ed9a745d801161363c11c914180e6a05545162a5f2dea1c","members":[["a4c97344274b6e85e3d9a6ff9dc7d9e088487ec83f2de0eacd4e277b94afc1d7/overworld/1099511627775,1099511627774/7,7/ground/-1500","a4c97344274b6e85e3d9a6ff9dc7d9e088487ec83f2de0eacd4e277b94afc1d7/overworld/1099511627775,1099511627775/6,0/ground/-1500","a4c97344274b6e85e3d9a6ff9dc7d9e088487ec83f2de0eacd4e277b94afc1d7/overworld/1099511627775,1099511627775/7,0/ground/-1500"]]},"unresolved_neighbor":{"coords":[[26,-99],[27,-99],[26,-98],[27,-98]],"hash":"08dae599c4df2f2829dd5afbe225254d4ba07b3294c3cf785c2c3f01a8ef7a17","source_hash":"6aa7024d5fd737db07583093159de2fc18df947ff558fa2b6244527164bfaa57","members":[["a4c97344274b6e85e3d9a6ff9dc7d9e088487ec83f2de0eacd4e277b94afc1d7/overworld/3,-13/3,5/ground/-750","a4c97344274b6e85e3d9a6ff9dc7d9e088487ec83f2de0eacd4e277b94afc1d7/overworld/3,-13/3,6/ground/-750"]]},"singleton":{"coords":[[-55,0]],"hash":"7e6102d1f87342ff36093266a92a127b7de285ac3354a2107f69fbe85e7ebdef","source_hash":"907db849a513f1666bb41ea7fab7774651e622acae0d7c83f8bf98caf902180b","members":[["a4c97344274b6e85e3d9a6ff9dc7d9e088487ec83f2de0eacd4e277b94afc1d7/overworld/-7,0/1,0/ground/-1250"]]},"coincident":{"coords":[[-204,-369]],"hash":"6d397eba28f95d3db07a72622319ca4464db090faaeb1eb39e6b03b9c53d350f","source_hash":"4323b9361102117d99e6c5fdf6b0d6ee085857bfdc85fcdb3ff4eac298319122","members":[]},"corner":{"coords":[[25,-100],[26,-100],[25,-99],[26,-99]],"hash":"9f778882fc2090076598a84b88792c1347a0975a11e5957cf1b77ace4810db50","source_hash":"5e8dfbbec3ffbd5e1789950ec1caac4edf94e99519e76bfab0f6b5d9a2f061de","members":[]},"empty":{"coords":[[0,0]],"hash":"cc202e499e67a7a91af64a37abe7a0fe231e42455eacf59953aa52226a6d8fda","source_hash":"607e42923fd43ca3ad022c6dacf690ae305ae93fa7bb0fa14852972a66b3af74","members":[]},"multiple":{"coords":[[-1022,-257],[-1021,-257],[-1022,-256],[-1021,-256]],"hash":"63142849f9d665353b875d86309eda5c06b689d95c89b5c29bbb3559b9a391c3","source_hash":"808b69c64943181703f519ed4237454c70de14004faee4c31c9ee34c1406a8ff","members":[["a4c97344274b6e85e3d9a6ff9dc7d9e088487ec83f2de0eacd4e277b94afc1d7/overworld/-128,-33/3,7/ground/1250"],["a4c97344274b6e85e3d9a6ff9dc7d9e088487ec83f2de0eacd4e277b94afc1d7/overworld/-128,-32/3,0/ground/1250"]]}}
const IDENTITY = "1738ca11edadd63e56b27261b1287078339fcec43b2b5d49c6ba5977d6afc168"
var checks := 0
var failures := 0
var cfg := WorldGenerationConfig.from_data({"chunk_cells":8})
var seed := WorldSeed.create("18446744073709551615")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)
	else: print("PASS: " + message)

func rows(coords: Array, config: WorldGenerationConfig = null, world: String = "overworld", value: WorldSeed = null) -> Array:
	if config == null: config = cfg
	if value == null: value = seed
	var data := Connectivity.create(value,config,world)
	var result: Array = []
	for pos: Array in coords: result.append(data.cell(WorldAddress.from_cells(world,pos[0],pos[1],"ground",config)))
	return result

func permutations(values: Array) -> Array:
	if values.is_empty(): return [[]]
	var result: Array = []
	for i in range(values.size()):
		var rest := values.duplicate(); var first: Variant = rest.pop_at(i)
		for tail: Array in permutations(rest): result.append([first]+tail)
	return result

func reversed_keys(value: Variant) -> Variant:
	if typeof(value) == TYPE_DICTIONARY:
		var out: Dictionary = {}; var keys: Array = value.keys(); keys.reverse()
		for key: Variant in keys: out[key] = reversed_keys(value[key])
		return out
	if typeof(value) == TYPE_ARRAY:
		var out: Array = []
		for item: Variant in value: out.append(reversed_keys(item))
		return out
	return value

func invariants(result: Dictionary, label: String) -> void:
	var covered: Array = []; var point_coverage: Array = []; var ids: Array = []
	for component: Dictionary in result.components:
		ids.append(component.key)
		check(not component.segment_keys.is_empty(), "No invented empty component " + label)
		for key: String in component.segment_keys:
			check(key not in covered, "Unique segment membership " + label); covered.append(key)
		for key: String in component.point_keys:
			check(key not in point_coverage, "Shared endpoint cannot split components " + label); point_coverage.append(key)
		for field: String in ["segment_keys","point_keys","cell_keys","context_point_keys"]:
			var sorted: Array = component[field].duplicate(); sorted.sort()
			check(sorted == component[field], "Canonical component field " + field + " " + label)
		check(component.size() == 5, "Membership only, no curve/path/closure labels " + label)
	var expected: Array = []
	for segment: Dictionary in result.source.segments: expected.append(segment.key)
	covered.sort(); check(covered == expected, "All and only existing segments " + label)
	var sorted_ids := ids.duplicate(); sorted_ids.sort()
	check(ids == sorted_ids, "Canonical component identity order " + label)

func run() -> void:
	var data := Components.create(seed,cfg)
	var assembly := Incidence.create(seed,cfg)
	check(data != null and data.valid() and data.identity() == IDENTITY, "Independent factory identity")
	for name: String in GOLDENS:
		var v: Dictionary = GOLDENS[name]; var cells := rows(v.coords)
		var patch := assembly.assemble(cells); var result := data.membership(patch)
		check(not result.is_empty(), "Accept independent patch " + name)
		if result.is_empty(): continue
		check(JSON.stringify(result).sha256_text() == v.hash, "Independent complete output golden " + name)
		check(JSON.stringify(result.source).sha256_text() == v.source_hash and result.source == patch, "Full unchanged source " + name)
		var members: Array = []
		for component: Dictionary in result.components: members.append(component.segment_keys)
		check(members == v.members, "Independent exact membership " + name)
		invariants(result,name)
		for permutation: Array in permutations(cells):
			check(data.membership(assembly.assemble(permutation)) == result, "Input cell permutation " + name)
		var coords: Array = v.coords.duplicate(true); coords.reverse()
		check(Components.create(seed,cfg).membership(Incidence.create(seed,cfg).assemble(rows(coords))) == result, "Fresh reverse reconstruction " + name)
		check(data.membership(reversed_keys(patch)) == result, "Dictionary insertion order irrelevant " + name)
	var square := assembly.assemble(rows(GOLDENS.square.coords)); var sq := data.membership(square)
	check(sq.components.size() == 1 and sq.components[0].segment_keys.size() == 2 and sq.components[0].cell_keys.size() == 2, "Negative N/S seam merges membership, preserves owners")
	check(sq.components[0].point_keys.size() == 3 and sq.components[0].context_point_keys.size() == 2, "Shared seam excludes fully regular point from context references")
	var vertical := data.membership(assembly.assemble(rows(GOLDENS.vertical.coords)))
	check(vertical.components.size() == 1 and vertical.components[0].segment_keys.size() == 2, "E/W seam membership")
	var multiple := data.membership(assembly.assemble(rows(GOLDENS.multiple.coords)))
	check(multiple.components.size() == 2 and multiple.components[0].point_keys.size() == 2 and multiple.components[1].point_keys.size() == 2, "Two independent nonempty components at region seam")
	var unresolved := data.membership(assembly.assemble(rows(GOLDENS.unresolved_neighbor.coords)))
	check(unresolved.source.unresolved.size() == 1 and unresolved.components[0].context_point_keys.size() == 2, "Unresolved neighbor context retained without inferred connection")
	var singleton := data.membership(assembly.assemble(rows([[27,-99]])))
	check(singleton.source.unresolved.is_empty(), "Absent neighbor never sampled for unresolved status")
	var coincident := data.membership(assembly.assemble(rows(GOLDENS.coincident.coords)))
	check(coincident.components.is_empty() and not coincident.source.unresolved.is_empty(), "Unattached coincident/equality observations survive")
	# Same segments with different coverage must not acquire a global contour ID.
	var pair := data.membership(assembly.assemble(rows([[-55,-1],[-55,0]])))
	check(pair.components[0].segment_keys == sq.components[0].segment_keys and pair.components[0].key != sq.components[0].key, "Component identity binds exact patch coverage")
	for name: String in ["minmin","minmax","maxmin","maxmax"]:
		var r := data.membership(assembly.assemble(rows(GOLDENS[name].coords)))
		var found := false
		for point: Dictionary in r.source.points:
			for slot: Dictionary in point.context:
				if slot.status == "domain_boundary":
					found = true; check(point.key in r.components[0].context_point_keys, "Actual domain crossing preserved " + name)
		check(found, "Nonempty signed outer boundary " + name)
	for size in [8,16,32,64]:
		var config := WorldGenerationConfig.from_data({"chunk_cells":size})
		var adapter := Components.create(seed,config); var inc := Incidence.create(seed,config)
		for name: String in ["square","vertical","multiple","far"]:
			var p := inc.assemble(rows(GOLDENS[name].coords,config)); var r := adapter.membership(p)
			check(not r.is_empty() and r.source == p and r.components.size() == GOLDENS[name].members.size(), "Partition independent membership count " + str(size) + " " + name)
		var low: int = -ChunkCoord.LIMIT*size; var high: int = (ChunkCoord.LIMIT+1)*size-2
		for x in [low,high]:
			for y in [low,high]:
				var r := adapter.membership(inc.assemble(rows([[x,y],[x+1,y],[x,y+1],[x+1,y+1]],config)))
				check(not r.is_empty() and r.source.corners.size() == 9, "Exact signed domain corner " + str([size,x,y]))
	# Every outer field and its exact type is validated, including unused observations.
	for invalid: Variant in [null,[],true,42,"patch",{},[square]]:
		check(data.membership(invalid).is_empty(), "Reject malformed input")
	for field: String in square:
		var bad := square.duplicate(true); bad.erase(field)
		check(data.membership(bad).is_empty(), "Reject absent field " + field)
		bad = square.duplicate(true); bad[field] = null
		check(data.membership(bad).is_empty(), "Reject wrong field type " + field)
	for field: String in ["cell_keys","cells","corners","edges","segments","points"]:
		var bad := square.duplicate(true); bad[field].reverse()
		check(data.membership(bad).is_empty(), "Reject noncanonical array order " + field)
		bad = square.duplicate(true); bad[field].append(bad[field][0])
		check(data.membership(bad).is_empty(), "Reject duplicate " + field)
	for value: Variant in [2,1.0,true,"1"]:
		var bad := square.duplicate(true); bad.version = value
		check(data.membership(bad).is_empty(), "Strict version integer")
	for path: Array in [["patch_key"],["identity"],["contract"],["cell_keys",0],["corners",0,"height_mm"],["edges",0,"delta_mm"],["segments",0,"owner_address"],["segments",0,"owner_chunk"],["segments",0,"endpoint_keys",0],["points",0,"segment_keys",0],["points",0,"edge_key"],["points",0,"crossing","t",0],["points",0,"context",0,"status"],["points",0,"context",0,"address"],["cells",0,"identity"],["cells",0,"source","tile","variant"]]:
		var bad := square.duplicate(true); var target: Variant = bad
		for i in range(path.size()-1): target = target[path[i]]
		target[path[-1]] = 999 if typeof(target[path[-1]]) == TYPE_INT else "forged"
		check(data.membership(bad).is_empty(), "Reject forged/dangling reference " + str(path))
	var bad := square.duplicate(true); bad.points[0].segment_keys.clear()
	check(data.membership(bad).is_empty(), "Reject missing endpoint incidence")
	bad = square.duplicate(true); bad.points[0].segment_keys.append(bad.points[0].segment_keys[0])
	check(data.membership(bad).is_empty(), "Reject duplicated endpoint incidence")
	bad = square.duplicate(true); bad.points[0].context.reverse()
	check(data.membership(bad).is_empty(), "Reject reversed context slots")
	bad = square.duplicate(true); bad.corners[0].height_mm = float(bad.corners[0].height_mm)
	check(data.membership(bad).is_empty(), "Numeric coercion rejected")
	bad = square.duplicate(true); bad.extra = {"deep":[[]]}
	check(data.membership(bad).is_empty(), "Unknown outer descendants rejected")
	bad = coincident.source.duplicate(true); bad.unresolved[0].status = "regular"
	check(data.membership(bad).is_empty(), "Forged unattached unresolved observation rejected")
	bad = coincident.source.duplicate(true); bad.unresolved.clear()
	check(data.membership(bad).is_empty(), "Missing unattached unresolved observation rejected")
	for coords: Array in [[],[[-55,0],[-55,0]],[[-55,0],[-54,1]],[[-55,0],[-54,0],[-55,1]],[[-55,0],[-54,0],[-53,0],[-52,0]]]:
		bad = square.duplicate(true); bad.cells = rows(coords)
		check(data.membership(bad).is_empty(), "Unsupported cell shape fails closed")
	var foreign := Incidence.create(WorldSeed.create("1"),cfg).assemble(rows(GOLDENS.square.coords,cfg,"overworld",WorldSeed.create("1")))
	check(data.membership(foreign).is_empty(), "Reject other seed")
	foreign.identity = square.identity
	check(data.membership(foreign).is_empty(), "Forging outer identity cannot admit foreign cells")
	for config: WorldGenerationConfig in [WorldGenerationConfig.from_data({"chunk_cells":16}),WorldGenerationConfig.from_data({"active_radius":1})]:
		foreign = Incidence.create(seed,config).assemble(rows(GOLDENS.square.coords,config))
		check(data.membership(foreign).is_empty(), "Reject other configuration identity")
	foreign = Incidence.create(seed,cfg,"other").assemble(rows(GOLDENS.square.coords,cfg,"other"))
	check(data.membership(foreign).is_empty(), "Reject other world")
	check(Components.create(null,cfg) == null and Components.create(seed,null) == null, "Reject null factory inputs")
	check(Components.create(seed,cfg,"bad/world") == null and Components.create(seed,cfg,"overworld",2) == null, "Reject world/version factory inputs")
	check(Components.new().identity() == "" and Components.new().membership(square).is_empty(), "Unconfigured factory fails closed")
	var rng := RandomNumberGenerator.new(); rng.seed = 741
	for i in range(16):
		seed.domain_hash("visual",str(i));seed.domain_hash("resources",str(i));randf()
		var x := rng.randi_range(-3000,3000); var y := rng.randi_range(-3000,3000)
		var p := assembly.assemble(rows([[x,y],[x+1,y],[x,y+1],[x+1,y+1]])); var r := data.membership(p)
		check(not r.is_empty() and data.membership(p) == Components.create(seed,cfg).membership(p), "Random addressed reconstruction isolation")
	check(data.membership(square) == sq, "Other domains and query order do not perturb membership")
	var pristine := square.duplicate(true); var output := data.membership(square)
	square.points[0].context.clear(); output.source.corners[0].height_mm = 999
	output.components[0].segment_keys.clear()
	check(JSON.stringify(data.membership(pristine)).sha256_text() == GOLDENS.square.hash, "Input/result mutations cannot poison factory")
	seed.value = "1"; cfg._data.chunk_cells = 16
	check(data.identity() == IDENTITY and JSON.stringify(data.membership(pristine)).sha256_text() == GOLDENS.square.hash, "Factory snapshots seed and configuration")
	print("TERRAIN CONTOUR COMPONENTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
