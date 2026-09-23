extends SceneTree
const FourPatch = preload("res://scripts/world/terrain_contour_four_patch.gd")
const Composition = preload("res://scripts/world/terrain_contour_composition.gd")
const Components = preload("res://scripts/world/terrain_contour_components.gd")
const Incidence = preload("res://scripts/world/terrain_contour_incidence.gd")
const Connectivity = preload("res://scripts/world/terrain_contour_connectivity.gd")
const GOLDENS = {"north_south":{"origin":[-55,-2],"hashes":["b8d348a9735af809a29bcb8944ae9248a7994d3865200795d2059470b8e3af0e","5307f477c23350b97309c414a0520b31cb00cd0f0d702252dc4871e0e0a2f44e"],"source_hashes":[["97d94df6bb43b8485b49883d77212a390891c052c94d82a7b88d8e3ddbcd0c99","dff2bbf72ed41b1c486ae99eb236bc463fae962e7086634cd4a3fe03c5fbdb5d"],["b869d9d6085672d43d9fac8a3314f0982c8758e4642d6a31dde52e9cef7dfdee","b46bfa127d12e3ea258ae4d62e16c7ea3a31541fb8d4ff67b18e7bbdc9c6d32d"]],"joins":[1,0],"groups":1},"east_west":{"origin":[-2,-490],"hashes":["c72233717c8b37cb8b436d9a8fcbfece02e21b3f3dbc270da7f9db27fd62fbcc","71dc8ce09838128bbdbffdb341a8c64a0521fde3c08fe38db517fcc19f0d46ab"],"source_hashes":[["5a8ba9fd24c705f4e09522c6c55810350b9b1a30653142f244ac2c3530bff97f","f9dc9335f95cd30ebdb3b6b9df09e05e1a5795e858c670dc195dded98a6a5f1a"],["4ce584bb20e5b2d133464ad49bb2d5e704cd2ad5624ac3bb93f7b5c09d997896","d04f66af2a092ed0b98547e454cd4e3313b4b586315d73d7ec07fe192cb56481"]],"joins":[0,1],"groups":1},"multiple":{"origin":[-1022,-257],"hashes":["d515ef41dabe8363497dffa4d60110520ce743513ab36cee61abdd1fef88a02c","be0779fe6b48bc4356211ea70b6005af614486c6ab2e1a20be74f597af4e7746"],"source_hashes":[["e4709c3ef329819d7c4c1fa2368d253337deb4848b0e77b9ca567f5c79b0a273","d30cb50d34a54f7a9e74fd42b113ee58a9e47d4d280d868ab847262ea6ed38a8"],["a2b4137224f0b2791e97fa1e6ffd7a96600a31e20c55e77ff4efa1958404da45","a333b98c7d1800cccd74903f4faa94a4be4a6b840b5a02d8bb617556acad95df"]],"joins":[0,2],"groups":2},"equality":{"origin":[25,-100],"hashes":["8a26c37816e168a533f008d65eb31dd4deedd734f1b2123b92d2f386880f04e7","2afec3b9b42a1fbbfa8faab6cf99e210a15db96968e55df19d17200f1aba4c5f"],"source_hashes":[["f592afe3eb46ff878d01f48aa09536d2c49ac60b34e17754c4b1345f5e2b63ce","71ade9ac21a2005758aef395be42b8ca42650216f803960d253bcb6e2dc61196"],["e4c3fb5419432a381976b491ccb500407cf59e4323cdfffbd2cef196c133d37d","29c71b7bbd6ab4f8aa8f5d9d235863158326e593c073ba6a4406ac1210f7ab9c"]],"joins":[1,0],"groups":1},"coincident":{"origin":[-204,-369],"hashes":["f2d94ad40d4e0380628fd60a91c6e45ebb5f54985ec7116c5bd9e8e05729ddfb","7e6054faa98e97dc42fc0919e1ba071202f6bafbb8b7d14143a61b5bc4e1ac99"],"source_hashes":[["9a7d0b9c849fc278c673a43a2a43937da12c9fc67d65f0bb74608ce95ad0b3b5","a55278b818ea50e36cd73178b05e6f3c384f4bfeca7cf7ed82f9a8e92cf09449"],["3cb4f4c3ddbaa832333de07bf4bc12a18bb6ad05d53b8ff2eba5414d3c82c865","026c59dec06e578084e29ae5ee7618c96287bbd0f5193a264b2852cdea13db07"]],"joins":[0,0],"groups":0},"empty":{"origin":[2,10],"hashes":["290e0549f720a9d01850b3c107414cd2421b0572a5bed6e7e577f2debc3a55a2","f39711f2494f41713d9d00bb02cc19437ba14207fb252d1c2227582fb63bf44b"],"source_hashes":[["a269e4f7a4fb1cea7c713f4c6491a2e8075ac5e12850ccac285bec12ea708217","50760a30612a27378b750143803c3513fd918f627fdbd55c96c589eb0c0c9387"],["58919e9ca72b904a7fe88da446a92a9962e410fbe3ea30200c21135d5babf15f","8516deca8f69423d822745b8a49db63dce13a9ffb8b50a1f52b4c1c0f6daf848"]],"joins":[0,0],"groups":0},"far":{"origin":[7000000000000,-6999999999948],"hashes":["490e65c06328fecebc6df5f883a06500daac0741487d18d9360186afaf0ee0c6","9bceb2c21c6291598fd2c94fcabd5069dbc15c702457851aad725d314c9ee60a"],"source_hashes":[["a6b9a1d0eeca12dbd6a6d5786cff980359746a513d8fbfce1c4bfc74c489247e","b4a39ad6c09642ccce1ce314b3499380c4ae3aa9baf60b9b5af6ea124e2aa5f2"],["cf44099636511d9f9e0f3158deeec06208cf0a223307e6588c3d9b6aacb708b6","a713b0ea7f88238b2f8a9cf670421e9901c3d06dced8aedd1cede35d28a1051a"]],"joins":[1,1],"groups":1},"west":{"origin":[-8796093022200,-8796093022176],"hashes":["ccacbd5a93a2f0811d70b72fdbe16341a1065d93e67568ee026e2650e535c931","af9cd2532a32adca8ed0e82f9d4729bcef29c189d6fe50ddc0a0b6d426a29a2d"],"source_hashes":[["01e9d8a6aba31db48367528f404abf77fcf13267ef220d0cdc4f426c9b877ffd","bca908221195b27c98bf8ca4075eb76c66ca123e89b36fba60232b21b42d9025"],["c4baaf4c87c76841e8a17ac834a3d963767bf22c73988676272e33d45ad62182","f54ce9ff0f4a0c3400a08c0bead6053c4153744133439598ebf34b0c97b6fdd4"]],"joins":[0,0],"groups":2},"east":{"origin":[8796093022204,-8796093022168],"hashes":["db58e9cc4be88895d8008bdd3dd37360e916ab6f03e9d5c9ded9f872b93912b7","7f1f35b4a4db0e65605d998e12b9a28d880f4aae424871fc5d7f9ff957a0d71f"],"source_hashes":[["d8830f95b9d204b613f07fc4b73ce87fbeadbca50f0fec3b26edc96505f70e08","07913228fe80220aba5490774eea2d19c040919e65ea650d9943df141ef26042"],["0ef05957b5f7012d020475d4c63139e8339ced130b87d8df5584b341f375051e","90ff5a2c7e922f972827d9affd19f9da239815722f24bda9c519a31c5863b4c9"]],"joins":[0,0],"groups":1},"north":{"origin":[-8796093022183,-8796093022200],"hashes":["e1374d15f1fa82608b916f8acfccfbdfd119a108ca5b0a295c73e0b1db1776b3","8b77d5d3bfb96f31fa7e690340384870f2b238d129b877ea5681456a1f453d3e"],"source_hashes":[["d65469ff5e804d354ff456d000933cd039b8ab6412fd774e4197ed60e2309874","c0dbc4b7cac487ae8c87bcb0a6c64f197c051c94f05f0898e4d454e93d5bd4c8"],["a88248a930914b821514b13ed4379df4dd8ec8aa698b8515e1745d177cdc3ed1","60f46e16d2f76ac998b2971ef8862ca59a5ae2a0c06933888cd62741dcf5df2c"]],"joins":[0,1],"groups":1},"south":{"origin":[8796093022188,8796093022204],"hashes":["3d50140f191eaf7f8cddfd7f7b8068e9b56c089d9e665024b1c298796eaa9f30","4a7570f6d8a5d3881c41ad085874dfc6f1077dacaefab5df3753400dc5d9518c"],"source_hashes":[["8b37fec7c22a25fdab1c500cd3d5c8b268de753a1ee56a595b27d21fc1b50f6b","1d1941c412a461cfb16459f191d437dc8d049876ce9181f86de67813672686bb"],["d0f3a5a2c05738b2cb10abe962ffc6ef76b95296de992cbcf6511e534409745e","f6a6e990649cbcc59d0f3fbb9c17b30f5cbead9b6f13decf0dcf4ff6b5ed836d"]],"joins":[0,1],"groups":1},"min_corner":{"origin":[-8796093022200,-8796093022200],"hashes":["ef4110c55d8659a0ac418415c29c5ef574cc5a705765801ca549faabbd3db7ea","dfb8c8e8c19d74dbdc38a72350258e0f1d0ef97e1d730564596c6b8fbcd072df"],"source_hashes":[["80d27bf995577089040a96aaed7c5638c8fcbd163642306916d8a0ea6a7724e2","d86fd6a6c45a1d4f7f60ea9b2d43138aa4be33cdec7e3122d898fd133feec842"],["1cb720ccbcc7570379d1dd4db8ef8f2f9f91ffb3c86f1b7fec2c62969406c2b0","d307cd2e7b61bb783a9f26d5a3d564fb2a919c419da832e0b24d55982d2c8b98"]],"joins":[0,0],"groups":0},"max_corner":{"origin":[8796093022204,8796093022204],"hashes":["ed93b56be16061cc3e2a0d210e5390bf85ded3dc5bede249179d8bfb8e42a6a9","8c6937e8da6a277853e53c8d6fb12ef41e053ec1d6de1ee6bb67efe44a6a3280"],"source_hashes":[["08a411797487aa5db2a889f2621ce7543748bff10d3659444f510f218bda232a","ff685f73e36332cf887285e913b1982c90cd07ed3062525e6c8cf7f69c9a6fb5"],["425dc3b82a1c09f14c2b8a4486d97650fdf799252ad6c3a14c842b325a1e3794","8af5f20c2bab014e22deadc7c1855c202c7fcdc2e1b1aa4f9d67ed43becf1da2"]],"joins":[0,0],"groups":0}}
const IDENTITY = "fdc6d2621de594fc5bd12937b031e893d55fe8d8da6a90ef99b8d37defd34317"
var checks := 0
var failures := 0
var cfg := WorldGenerationConfig.from_data({"chunk_cells":8})
var seed := WorldSeed.create("18446744073709551615")
func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1; push_error("FAIL: "+message)
	else: print("PASS: "+message)

func patch(origin: Array, config: WorldGenerationConfig = null, world: String = "overworld", value: WorldSeed = null) -> Dictionary:
	if config == null: config = cfg
	if value == null: value = seed
	var cells: Array = []; var factory := Connectivity.create(value,config,world)
	for y in range(2):
		for x in range(2): cells.append(factory.cell(WorldAddress.from_cells(world,origin[0]+x,origin[1]+y,"ground",config)))
	return Components.create(value,config,world).membership(Incidence.create(value,config,world).assemble(cells))

func pair(origins: Array, config: WorldGenerationConfig = null) -> Array:
	return [patch(origins[0],config),patch(origins[1],config)]

func permutations(values: Array) -> Array:
	if values.is_empty(): return [[]]
	var out: Array = []
	for i in range(values.size()):
		var rest := values.duplicate(); var first: Variant = rest.pop_at(i)
		for tail: Array in permutations(rest): out.append([first]+tail)
	return out

func reverse_keys(value: Variant) -> Variant:
	if typeof(value) == TYPE_DICTIONARY:
		var out: Dictionary = {}; var keys: Array = value.keys(); keys.reverse()
		for key: Variant in keys: out[key] = reverse_keys(value[key])
		return out
	if typeof(value) == TYPE_ARRAY:
		var out: Array = []
		for item: Variant in value: out.append(reverse_keys(item))
		return out
	return value

func invariants(result: Dictionary, label: String) -> void:
	check(result.size() == 9 and result.sources.size() == 2 and result.patch_keys.size() == 4 and result.interface_edges.size() == 8,"Bounded output shape "+label)
	var covered: Array = []; var segments: Array = []; var ids: Array = []; var endpoints: Array = []
	for component: Dictionary in result.components:
		check(component.size() == 6 and not component.member_component_keys.is_empty(),"Membership only "+label)
		ids.append(component.key)
		for field: String in ["member_component_keys","segment_keys","point_keys","cell_keys","context_point_keys"]:
			var keys: Array = component[field]; var sorted := keys.duplicate(); sorted.sort()
			var unique: Dictionary = {}
			for key: String in keys: unique[key] = true
			check(keys == sorted and unique.size() == keys.size(),"Lexical unique "+field+" "+label)
		for member: String in component.member_component_keys:
			check(member not in covered,"Unique existing member "+label); covered.append(member)
		for key: String in component.segment_keys:
			check(key not in segments,"Unique original segment "+label); segments.append(key)
		for key: String in component.point_keys:
			check(key not in endpoints,"Shared point cannot split groups "+label); endpoints.append(key)
		var expected_context: Array = []
		for point: Dictionary in result.points:
			if point.key not in component.point_keys: continue
			if point.context[0].status != "regular" or point.context[1].status != "regular": expected_context.append(point.key)
		check(expected_context == component.context_point_keys,"Residual uncertainty explicit "+label)
	var expected_members: Array = []; var expected_segments: Array = []
	for source: Dictionary in leaves(result.sources):
		check(source.source.cells.size() == 4,"Full source patch retained "+label)
		for member: Dictionary in source.components: expected_members.append(member.key)
		for segment: Dictionary in source.source.segments: expected_segments.append(segment.key)
	covered.sort(); expected_members.sort(); segments.sort(); expected_segments.sort()
	check(covered == expected_members and segments == expected_segments,"All and only existing membership/segments "+label)
	var sorted_ids := ids.duplicate(); sorted_ids.sort(); check(ids == sorted_ids,"Sorted group keys "+label)

func leaves(pairs: Array) -> Array:
	var out: Array = []
	for p: Dictionary in pairs: out.append_array(p.sources)
	return out

func square(origin: Array, vertical: bool = false, config: WorldGenerationConfig = null, world: String = "overworld", value: WorldSeed = null) -> Array:
	if config == null: config = cfg
	if value == null: value = seed
	var ps: Array = []
	for y in [0,2]:
		for x in [0,2]: ps.append(patch([origin[0]+x,origin[1]+y],config,world,value))
	return pairs_from_leaves(ps,vertical,config,world,value)

func pairs_from_leaves(ps: Array, vertical: bool, config: WorldGenerationConfig = null, world: String = "overworld", value: WorldSeed = null) -> Array:
	if config == null: config = cfg
	if value == null: value = seed
	var c := Composition.create(value,config,world)
	return [c.compose([ps[0],ps[2]]),c.compose([ps[1],ps[3]])] if vertical else [c.compose([ps[0],ps[1]]),c.compose([ps[2],ps[3]])]

func core(d: Dictionary) -> Dictionary:
	var out := d.duplicate(true); out.erase("sources"); return out

func run() -> void:
	var factory := FourPatch.create(seed,cfg)
	check(factory != null and factory.valid() and factory.identity() == IDENTITY,"Independent square identity")
	for name: String in GOLDENS:
		var v: Dictionary = GOLDENS[name]; var alternatives: Array = []
		for index in range(2):
			var input := square(v.origin,index == 1); var before := input.duplicate(true)
			var result := factory.compose(input)
			check(not result.is_empty(),"Accept full square "+name+str(index))
			if result.is_empty(): continue
			alternatives.append(result)
			check(JSON.stringify(result).sha256_text() == v.hashes[index],"Independent complete envelope "+name+str(index))
			check(result.components.size() == v.groups,"Independent groups "+name)
			check(input == before,"Input and all nested sources immutable "+name)
			for i in range(2): check(JSON.stringify(result.sources[i]).sha256_text() == v.source_hashes[index][i],"Complete original pair retained "+name)
			var joins := 0
			for p: Dictionary in input[0].points:
				for q: Dictionary in input[1].points:
					if p.key == q.key: joins += 1
			check(joins == v.joins[index],"Independent actual inter-pair seam crossings "+name)
			invariants(result,name+str(index))
			input.reverse(); check(factory.compose(input) == result,"Pair permutation "+name)
			check(factory.compose(reverse_keys(input)) == result,"Deep Dictionary insertion "+name)
			check(FourPatch.create(seed,cfg).compose(square(v.origin,index==1)) == result,"Fresh reconstruction "+name)
			result.sources[0].sources[0].source.cells.clear(); result.points.clear(); result.components.clear()
			check(JSON.stringify(factory.compose(input)).sha256_text() == v.hashes[index],"Result isolation "+name)
		if alternatives.size() == 2:
			# Reconstruct after deliberately mutating returned sources above.
			check(core(factory.compose(square(v.origin))) == core(factory.compose(square(v.origin,true))),"Both decomposition projections equal "+name)
		if name in ["west","east","north","south"]:
			var domain := false
			for point: Dictionary in factory.compose(square(v.origin)).points:
				for slot: Dictionary in point.context:
					if slot.status == "domain_boundary": domain = true
			check(domain,"Actual domain crossing "+name)
	var input := square([-55,-2]); var baseline := factory.compose(input)
	# Every source-cell permutation, on each leaf of both decompositions.
	for vertical in [false,true]:
		var original := square([-55,-2],vertical); var expected := factory.compose(original)
		for pair_index in range(2):
			for leaf_index in range(2):
				for order: Array in permutations(original[pair_index].sources[leaf_index].source.cells):
					var rebuilt := original.duplicate(true)
					rebuilt[pair_index].sources[leaf_index] = Components.create(seed,cfg).membership(Incidence.create(seed,cfg).assemble(order))
					rebuilt[pair_index] = Composition.create(seed,cfg).compose(rebuilt[pair_index].sources)
					check(factory.compose(rebuilt) == expected,"Leaf cell permutation "+str(vertical)+str(pair_index)+str(leaf_index))
		for a in [false,true]:
			for b in [false,true]:
				var rebuilt := original.duplicate(true)
				if a: rebuilt[0].sources.reverse()
				if b: rebuilt[1].sources.reverse()
				for i in range(2): rebuilt[i] = Composition.create(seed,cfg).compose(rebuilt[i].sources)
				check(factory.compose(rebuilt) == expected,"Source pair reconstruction order")
	for size in [8,16,32,64]:
		var config := WorldGenerationConfig.from_data({"chunk_cells":size}); var f := FourPatch.create(seed,config)
		var lo: int = -ChunkCoord.LIMIT*size; var hi: int = (ChunkCoord.LIMIT+1)*size
		for origin: Array in [[-2,-490],[-55,-2],[lo,lo],[hi-4,hi-4],[lo,hi-4],[hi-4,lo]]:
			var one := f.compose(square(origin,false,config)); var two := f.compose(square(origin,true,config))
			check(not one.is_empty() and core(one)==core(two),"Partition/domain decomposition "+str(size)+str(origin))
	# Independent random domains and query order cannot alter the frozen factory.
	seed.domain_hash("unrelated", "probe")
	seed(9764)
	for i in range(8):
		randi(); factory.compose(square([i-8,i-16]))
	check(factory.compose(input)==baseline,"Random and query-order isolation")
	var own_seed := WorldSeed.create("18446744073709551615"); var own_cfg := WorldGenerationConfig.from_data({"chunk_cells":8})
	var snapshot := FourPatch.create(own_seed,own_cfg)
	own_seed.value = "1"
	own_cfg._data["chunk_cells"] = 16
	check(snapshot.compose(input)==baseline,"Factory snapshots seed/config")
	input[0].sources.clear()
	check(factory.compose(square([-55,-2]))==baseline,"Caller mutation cannot poison factory")
	invalid_cases(factory)
	print("TERRAIN CONTOUR FOUR PATCH TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func invalid_cases(factory: TerrainContourFourPatch) -> void:
	var input := square([-55,-2]); var p: Dictionary = input[0]
	for bad: Variant in [null,0,"pair",{},[],[p],[p,p],[p,p,p],[p,{}]]:
		check(factory.compose(bad).is_empty(),"Reject outer shape/duplicate")
	for offset: Array in [[0,0],[1,2],[0,3],[4,0],[4,2],[2,2],[-2,2]]:
		var other := Composition.create(seed,cfg).compose([patch([-55+offset[0],-2+offset[1]]),patch([-53+offset[0],-2+offset[1]])])
		check(factory.compose([p,other]).is_empty(),"Reject overlap/gap/stagger/strip "+str(offset))
	check(factory.compose([input[0],square([-55,-2],false,cfg,"other")[1]]).is_empty(),"Reject foreign world")
	check(factory.compose([input[0],square([-55,-2],false,cfg,"overworld",WorldSeed.create("1"))[1]]).is_empty(),"Reject foreign seed")
	check(factory.compose([input[0],square([-55,-2],false,WorldGenerationConfig.from_data({"chunk_cells":16}))[1]]).is_empty(),"Reject foreign config")
	for field: String in p:
		var bad := input.duplicate(true); bad[0].erase(field)
		check(factory.compose(bad).is_empty(),"Reject missing pair field "+field)
		bad = input.duplicate(true); bad[0][field] = null
		check(factory.compose(bad).is_empty(),"Reject mistyped pair field "+field)
	var bad := input.duplicate(true); bad[0].extra = true
	check(factory.compose(bad).is_empty(),"Reject excess field")
	bad = input.duplicate(true); bad[0].version = 1.0
	check(factory.compose(bad).is_empty(),"Reject float version")
	bad = input.duplicate(true); bad[0].sources.reverse()
	check(factory.compose(bad).is_empty(),"Reject noncanonical pair sources")
	for field: String in ["pair_key","identity","contract"]:
		bad=input.duplicate(true); bad[0][field]="forged"
		check(factory.compose(bad).is_empty(),"Reject forged "+field)
	for field: String in ["points","components","interface_edges"]:
		bad=input.duplicate(true); bad[0][field].append({})
		check(factory.compose(bad).is_empty(),"Reject appended pair data "+field)
	for level in [0,1]:
		bad=input.duplicate(true); bad[0].points[0].context[level].status="regular" if bad[0].points[0].context[level].status!="regular" else "patch_boundary"
		check(factory.compose(bad).is_empty(),"Reject forged pair context")
	bad=input.duplicate(true); bad[0].points[0].crossing.t[0] += 1
	check(factory.compose(bad).is_empty(),"Reject forged exact fraction")
	bad=input.duplicate(true); bad[0].components[0].member_component_keys.append("dangling")
	check(factory.compose(bad).is_empty(),"Reject dangling pair membership")
	for field: String in ["cells","cell_keys","corners","edges","segments","points","unresolved"]:
		bad=input.duplicate(true); bad[0].sources[0].source[field].append({})
		check(factory.compose(bad).is_empty(),"Reject forged nested leaf "+field)
	bad=input.duplicate(true); bad[0].sources[0].source.cells[0].source.tile.address.cell_x = -1
	check(factory.compose(bad).is_empty(),"Reject invalid address")
	bad=input.duplicate(true); bad[0].sources[0].source.cells[0].source.corners[0].height_mm += 1
	check(factory.compose(bad).is_empty(),"Reject forged sample")
	bad=input.duplicate(true); bad[0].sources[0].source.cells[0].source.edges[0].owner = "forged"
	check(factory.compose(bad).is_empty(),"Reject forged ownership")
	check(FourPatch.create(seed,cfg,"overworld",2)==null,"Reject version")
	check(FourPatch.create(null,cfg)==null and FourPatch.create(seed,null)==null,"Reject invalid factories")
	check(FourPatch.new().compose(input).is_empty(),"Reject uninitialized")
