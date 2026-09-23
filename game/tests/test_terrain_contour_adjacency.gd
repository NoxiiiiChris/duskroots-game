extends SceneTree
const Adjacency = preload("res://scripts/world/terrain_contour_adjacency.gd")
const FourPatch = preload("res://scripts/world/terrain_contour_four_patch.gd")
const Composition = preload("res://scripts/world/terrain_contour_composition.gd")
const Components = preload("res://scripts/world/terrain_contour_components.gd")
const Incidence = preload("res://scripts/world/terrain_contour_incidence.gd")
const Connectivity = preload("res://scripts/world/terrain_contour_connectivity.gd")
const GOLDENS = {"north_south":{"origin":[-55,-2],"hashes":["5c4488d880632ba7f15c14dbc41180d2ae9c2204ad74e44f87f627b8cf97ff07","d00a2d9222afeb4c3463160b64d2bb4048bb218e9a72c60d74c21f2786bb3f1f"],"projection_hash":"f111c98f6687ab850784ab7a3b975265d3c0f84d1c369c3962a184cba541171f","segments":5,"points":6,"owners":5,"groups":1,"links":4,"source_hashes":["b8d348a9735af809a29bcb8944ae9248a7994d3865200795d2059470b8e3af0e","5307f477c23350b97309c414a0520b31cb00cd0f0d702252dc4871e0e0a2f44e"]},"east_west":{"origin":[-2,-490],"hashes":["af65501cd39b40764ff715b58b5ef7a57ce6b7170d8a0e8d249f19f2e2c3d31f","cf522baa28c518c21861ecda7716883124e434c11522e2d0e5bda0fbec7dd78f"],"projection_hash":"289762375cb74d06955a099d33faa2bb3d226bb6c93cd2a520910ec45bf6d9b0","segments":2,"points":3,"owners":2,"groups":1,"links":1,"source_hashes":["c72233717c8b37cb8b436d9a8fcbfece02e21b3f3dbc270da7f9db27fd62fbcc","71dc8ce09838128bbdbffdb341a8c64a0521fde3c08fe38db517fcc19f0d46ab"]},"multiple":{"origin":[-1022,-257],"hashes":["80d5a429b2cface95c8ae2c7a0f902a8416e3555bace536f66828e1ef492e434","14c3c7fe142f2e4f6d336befd73cc989b062057a6acd107c7567f7e10b1c5258"],"projection_hash":"087b9d3648387edfc4ddd53faa716dde6ae31b2ba85cef3c016d5a7c9955f397","segments":6,"points":8,"owners":6,"groups":2,"links":4,"source_hashes":["d515ef41dabe8363497dffa4d60110520ce743513ab36cee61abdd1fef88a02c","be0779fe6b48bc4356211ea70b6005af614486c6ab2e1a20be74f597af4e7746"]},"equality":{"origin":[25,-100],"hashes":["32605e1fa115f788abccbc98e6ab0bc67e175c7d4e45aa915568e17ecf0990a2","09a18dce35363aa72072cf42fa2d6fbd7b617aa41795ebcb86fcc5261cc2768c"],"projection_hash":"265218a19a235ef69a92c8447ee071430a42b7bbcea013f372ac0968b4ebb5ab","segments":4,"points":5,"owners":4,"groups":1,"links":3,"source_hashes":["8a26c37816e168a533f008d65eb31dd4deedd734f1b2123b92d2f386880f04e7","2afec3b9b42a1fbbfa8faab6cf99e210a15db96968e55df19d17200f1aba4c5f"]},"coincident":{"origin":[-204,-369],"hashes":["4f01b1c09299515b51e21f706db8f3ca40c14bbac4f8704f114ac8a3b8a6ee4c","740e2f4b5e2a10c3ae1275f2eef5289107f78735c93140910b83977c8d3c20e9"],"projection_hash":"85382e025ea0c20abe767733ade2ff7231d94cbd42dbdb29b5051777797dc82d","segments":0,"points":0,"owners":0,"groups":0,"links":0,"source_hashes":["f2d94ad40d4e0380628fd60a91c6e45ebb5f54985ec7116c5bd9e8e05729ddfb","7e6054faa98e97dc42fc0919e1ba071202f6bafbb8b7d14143a61b5bc4e1ac99"]},"empty":{"origin":[2,10],"hashes":["9842d51acc90f767881aa05561c40ee02e72f02895be946e2c0f065e2626bd77","bb9cd07fbd51b6366174ef543291ffab8431a80db02073274e8179c1c4e2d60e"],"projection_hash":"46aaa3fe375bfba54757b3de561a0a9ecab4f5dcb5bbf2c40f49ba4dbc5c1169","segments":0,"points":0,"owners":0,"groups":0,"links":0,"source_hashes":["290e0549f720a9d01850b3c107414cd2421b0572a5bed6e7e577f2debc3a55a2","f39711f2494f41713d9d00bb02cc19437ba14207fb252d1c2227582fb63bf44b"]},"far":{"origin":[7000000000000,-6999999999948],"hashes":["45d936b26ec750526a7fde889c381fd791d0e93dbe67a86af2c3162356a4646b","00fcb8808672bfb5a87c8a6c48c4352f7eca33d5b1183e1c6aa389158acade30"],"projection_hash":"d2b332d9503429458cdfb930ce212f7bc0bdc406c7dfa96720d2241928ad5b51","segments":6,"points":7,"owners":6,"groups":1,"links":5,"source_hashes":["490e65c06328fecebc6df5f883a06500daac0741487d18d9360186afaf0ee0c6","9bceb2c21c6291598fd2c94fcabd5069dbc15c702457851aad725d314c9ee60a"]},"west":{"origin":[-8796093022200,-8796093022176],"hashes":["5e8b4c903d3aabcb40457e41e6f11d95ff934e6b774d6eea8741508ab6dfe818","4c7f1532c7fccf80c3e643be6e99ae9c740b44f597b917ad105e3f62ca3fd241"],"projection_hash":"e54d3be5412d1454d41ae7e11177ad415d977fff5633e42855f32a3cfaeb4c73","segments":2,"points":4,"owners":2,"groups":2,"links":0,"source_hashes":["ccacbd5a93a2f0811d70b72fdbe16341a1065d93e67568ee026e2650e535c931","af9cd2532a32adca8ed0e82f9d4729bcef29c189d6fe50ddc0a0b6d426a29a2d"]},"east":{"origin":[8796093022204,-8796093022168],"hashes":["b2a8fb9195ca281ce3b1fe294782382165b0b763679d004656a8591ad3a57739","145f1e0bf8923538c2d736e8e6a3fa7ef4758adcbd3627964d6639838fdeb859"],"projection_hash":"c75b229a9fc0186aa9185815498924ced396bf52a999dc5a85af0ad09034870f","segments":2,"points":3,"owners":2,"groups":1,"links":1,"source_hashes":["db58e9cc4be88895d8008bdd3dd37360e916ab6f03e9d5c9ded9f872b93912b7","7f1f35b4a4db0e65605d998e12b9a28d880f4aae424871fc5d7f9ff957a0d71f"]},"north":{"origin":[-8796093022183,-8796093022200],"hashes":["5a5943dc7882d42c93b58096e1690c435a2398f42d34a695f1b3841dc64ca488","a6cdab924f8cf04439e22dfae6a2e553d7cf65a61a53c3d7a602491628d01a88"],"projection_hash":"07017447bad290fb057734c9273486bd4aac1b8f5afaebb3496b068a51c01069","segments":3,"points":4,"owners":3,"groups":1,"links":2,"source_hashes":["e1374d15f1fa82608b916f8acfccfbdfd119a108ca5b0a295c73e0b1db1776b3","8b77d5d3bfb96f31fa7e690340384870f2b238d129b877ea5681456a1f453d3e"]},"south":{"origin":[8796093022188,8796093022204],"hashes":["c22aab3821ddbdb57a9380c4c87f66b87c7f864843cef30e99429afcae8673ab","8a412fee439f823eea6c15b2aafefec33065e883a6ea01a21c1bf68c67cdb461"],"projection_hash":"36c7509d1da4c5ce60cd4701448043359219c32d71a81a7cd53f3e45ffe4b0f2","segments":5,"points":6,"owners":5,"groups":1,"links":4,"source_hashes":["3d50140f191eaf7f8cddfd7f7b8068e9b56c089d9e665024b1c298796eaa9f30","4a7570f6d8a5d3881c41ad085874dfc6f1077dacaefab5df3753400dc5d9518c"]},"min_corner":{"origin":[-8796093022200,-8796093022200],"hashes":["1f4be3bdab3542d58a16b37374001c4e0ab1d41f8a3aff43e77f9924f5d3f3ea","92ddc1bf88c72b5efbe6111474fff946610dfca3b677381f711325b347e027ac"],"projection_hash":"c0bfa3c002e6daf07eede62ed173cecc7433ed2adda144ca9443728a467075b3","segments":0,"points":0,"owners":0,"groups":0,"links":0,"source_hashes":["ef4110c55d8659a0ac418415c29c5ef574cc5a705765801ca549faabbd3db7ea","dfb8c8e8c19d74dbdc38a72350258e0f1d0ef97e1d730564596c6b8fbcd072df"]},"max_corner":{"origin":[8796093022204,8796093022204],"hashes":["139460b20b10f00281f589fcbd2b9b5c30352f7186e833cb565f7d4f795bbf1f","1f1a703395ccd45f213d6e4d62a7317f2a083ddc3d703d84fbfcd9f8ddf7ee5e"],"projection_hash":"c4f104fcf42d47e08aa8768b8603dd97aeda8e452f909fe483592a1635204e47","segments":0,"points":0,"owners":0,"groups":0,"links":0,"source_hashes":["ed93b56be16061cc3e2a0d210e5390bf85ded3dc5bede249179d8bfb8e42a6a9","8c6937e8da6a277853e53c8d6fb12ef41e053ec1d6de1ee6bb67efe44a6a3280"]}}
const IDENTITY = "a5416dd4d22585e7adc2a9f679b2cc3edbfdcd2b41a908e684726840a5349962"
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

func envelope(origin: Array, vertical: bool = false, config: WorldGenerationConfig = null, world: String = "overworld", value: WorldSeed = null) -> Dictionary:
	if config == null: config = cfg
	if value == null: value = seed
	return FourPatch.create(value,config,world).compose(square(origin,vertical,config,world,value))

func core(d: Dictionary) -> Dictionary:
	var out := d.duplicate(true); out.erase("source"); return out

func invariants(result: Dictionary, label: String) -> void:
	check(result.size()==9 and result.source.sources.size()==2,"One complete source "+label)
	check(result.index_key==(result.identity+"|"+result.square_key).sha256_text(),"Square-bound index "+label)
	check(result.square_key==result.source.square_key,"Existing square reference "+label)
	var originals: Dictionary = {}; var members: Dictionary = {}; var groups: Dictionary = {}
	for leaf: Dictionary in leaves(result.source.sources):
		for s: Dictionary in leaf.source.segments: originals[s.key] = s
		for m: Dictionary in leaf.components:
			for key: String in m.segment_keys: members[key] = m.key
	for group: Dictionary in result.source.components:
		for key: String in group.segment_keys: groups[key] = group.key
	var keys: Array = []; var owners: Dictionary = {}; var degree_sum := 0
	for s: Dictionary in result.segments:
		keys.append(s.key); degree_sum += s.degree
		check(s.size()==8 and originals.has(s.key),"Existing segment only "+label)
		for field: String in ["key","endpoint_keys","owner_address","owner_chunk"]:
			check(Incidence._exact(s[field],originals[s.key][field]),"Original segment field "+field)
		check(s.member_component_key==members[s.key] and s.component_key==groups[s.key],"Exact original memberships "+label)
		var expected: Array = []
		# Test by pairwise endpoint intersection, not the implementation's point lookup.
		for t: Dictionary in result.segments:
			var common: Array = []
			for p: String in s.endpoint_keys:
				if p in t.endpoint_keys: common.append(p)
			if t.key!=s.key and not common.is_empty(): expected.append({"segment_key":t.key,"point_keys":common})
		check(s.adjacent==expected and s.degree==expected.size(),"All and only DIRECT symmetric shared-endpoint neighbors "+label)
		if not owners.has(s.owner_address): owners[s.owner_address] = {"key":s.owner_address,"owner_chunk":s.owner_chunk,"segment_keys":[]}
		owners[s.owner_address].segment_keys.append(s.key)
	check(keys==Components._keys(originals),"Exact sorted segment coverage "+label)
	check(result.owners==Incidence._ordered(owners),"Exact sorted owner references "+label)
	var point_keys: Array = []; var sum_incidence := 0
	for p: Dictionary in result.points:
		point_keys.append(p.key); sum_incidence += p.degree
		var existing: Dictionary = {}
		for q: Dictionary in result.source.points:
			if q.key==p.key: existing=q
		var stripped := p.duplicate(true); stripped.erase("degree")
		check(Incidence._exact(stripped,existing),"Entire point observation/context unchanged "+label)
		var incident: Array = []
		for s: Dictionary in result.segments:
			if p.key in s.endpoint_keys: incident.append(s.key)
		check(incident==p.segment_keys and p.degree==incident.size(),"Observed point degree "+label)
	var expected_points: Array = []
	for p: Dictionary in result.source.points: expected_points.append(p.key)
	check(point_keys==expected_points and sum_incidence==2*result.segments.size(),"All existing endpoints indexed exactly "+label)
	check(degree_sum%2==0,"Undirected adjacency parity "+label)

func run() -> void:
	var factory := Adjacency.create(seed,cfg)
	check(factory!=null and factory.valid() and factory.identity()==IDENTITY,"Independent identity")
	for name: String in GOLDENS:
		var v: Dictionary = GOLDENS[name]; var alternatives: Array = []
		for partition in range(2):
			var input := envelope(v.origin,partition==1); var before := input.duplicate(true)
			var result := factory.index(input)
			check(not result.is_empty(),"Valid complete source "+name)
			if result.is_empty(): continue
			check(JSON.stringify(result).sha256_text()==v.hashes[partition],"Independent COMPLETE golden "+name+str(partition))
			check(JSON.stringify(core(result)).sha256_text()==v.projection_hash,"Independent canonical index golden "+name)
			check(result.segments.size()==v.segments and result.points.size()==v.points and result.owners.size()==v.owners,"Independent counts "+name)
			var links := 0
			for s: Dictionary in result.segments: links += s.degree
			check(links==2*v.links and result.source.components.size()==v.groups,"Independent groups/direct links "+name)
			check(input==before and Incidence._exact(result.source,input),"Full source and input retained "+name)
			check(JSON.stringify(result.source).sha256_text()==v.source_hashes[partition],"Frozen complete source golden "+name)
			invariants(result,name)
			alternatives.append(result.duplicate(true))
			check(factory.index(reverse_keys(input))==result,"Deep Dictionary insertion order "+name)
			check(Adjacency.create(seed,cfg).index(envelope(v.origin,partition==1))==result,"Fresh reconstruction "+name)
			if not result.segments.is_empty():
				result.segments[0].endpoint_keys.clear(); result.segments[0].adjacent.clear()
				check(result.source==before,"Index mutation does not mutate its source "+name)
				result.points[0].context.clear(); result.owners[0].segment_keys.clear()
			result.source.sources[0].sources[0].source.cells.clear()
			check(JSON.stringify(factory.index(input)).sha256_text()==v.hashes[partition],"Result/factory isolation "+name)
		if alternatives.size()==2:
			check(core(alternatives[0])==core(alternatives[1]) and alternatives[0].source!=alternatives[1].source,"Identical index / distinct preserved decompositions "+name)
		if name in ["west","east","north","south","equality"]:
			var status: String = "equality_unresolved" if name=="equality" else "domain_boundary"
			var observed := false
			for p: Dictionary in factory.index(envelope(v.origin)).points:
				for slot: Dictionary in p.context:
					if slot.status==status: observed=true
			check(observed,"Actual unresolved/domain observation "+name)
	var input := envelope([-55,-2]); var baseline := factory.index(input)
	# A five-segment group must not become a clique via transitive membership.
	check(baseline.segments.size()==5 and GOLDENS.north_south.links==4,"Nontransitive adjacency fixture")
	var shifted := factory.index(envelope([-54,-2]))
	check(not shifted.is_empty() and shifted.index_key!=baseline.index_key,"Different square changes index identity")
	for vertical in [false,true]:
		var original := square([-55,-2],vertical); var expected := factory.index(FourPatch.create(seed,cfg).compose(original))
		for pair_index in range(2):
			for leaf_index in range(2):
				for order: Array in permutations(original[pair_index].sources[leaf_index].source.cells):
					var rebuilt := original.duplicate(true)
					rebuilt[pair_index].sources[leaf_index] = Components.create(seed,cfg).membership(Incidence.create(seed,cfg).assemble(order))
					rebuilt[pair_index] = Composition.create(seed,cfg).compose(rebuilt[pair_index].sources)
					check(factory.index(FourPatch.create(seed,cfg).compose(rebuilt))==expected,"Every leaf cell permutation "+str(vertical)+str(pair_index)+str(leaf_index))
		for reverse_pair in [false,true]:
			for reverse_leaf in [false,true]:
				var rebuilt := original.duplicate(true)
				if reverse_pair: rebuilt.reverse()
				if reverse_leaf:
					for i in range(2):
						rebuilt[i].sources.reverse(); rebuilt[i]=Composition.create(seed,cfg).compose(rebuilt[i].sources)
				check(factory.index(FourPatch.create(seed,cfg).compose(rebuilt))==expected,"Rebuilt pair/source order")
	for size in [8,16,32,64]:
		var config := WorldGenerationConfig.from_data({"chunk_cells":size}); var f := Adjacency.create(seed,config)
		var lo: int = -ChunkCoord.LIMIT*size; var hi: int = (ChunkCoord.LIMIT+1)*size
		for origin: Array in [[-2,-490],[-55,-2],[lo,lo],[hi-4,hi-4],[lo,hi-4],[hi-4,lo]]:
			var one := f.index(envelope(origin,false,config)); var two := f.index(envelope(origin,true,config))
			check(not one.is_empty() and core(one)==core(two),"Chunk size/domain decomposition "+str(size)+str(origin))
	seed.domain_hash("unrelated","probe"); seed(4185)
	for i in range(8):
		randi(); factory.index(envelope([i-8,i-16]))
	check(factory.index(input)==baseline,"Random/query order isolation")
	var own_seed := WorldSeed.create("18446744073709551615"); var own_cfg := WorldGenerationConfig.from_data({"chunk_cells":8})
	var snapshot := Adjacency.create(own_seed,own_cfg)
	own_seed.value="1"; own_cfg._data["chunk_cells"]=16
	check(snapshot.index(input)==baseline,"Factory seed/config snapshots")
	input.sources.clear()
	check(factory.index(envelope([-55,-2]))==baseline,"Caller mutation isolation")
	invalid_cases(factory)
	print("TERRAIN CONTOUR ADJACENCY TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func invalid_cases(factory: TerrainContourAdjacency) -> void:
	var input := envelope([-55,-2])
	for bad: Variant in [null,0,"square",[],{},[input],square([-55,-2]),input.sources[0],input.sources[0].sources[0]]:
		check(factory.index(bad).is_empty(),"Reject wrong envelope/shape")
	for field: String in input:
		var bad := input.duplicate(true); bad.erase(field)
		check(factory.index(bad).is_empty(),"Reject missing source field "+field)
		bad=input.duplicate(true); bad[field]=null
		check(factory.index(bad).is_empty(),"Reject mistyped source field "+field)
	var bad := input.duplicate(true); bad.extra=true
	check(factory.index(bad).is_empty(),"Reject extra outer key")
	bad=input.duplicate(true); bad.version=1.0
	check(factory.index(bad).is_empty(),"Reject float version")
	for field: String in ["contract","identity","square_key"]:
		bad=input.duplicate(true); bad[field]="forged"
		check(factory.index(bad).is_empty(),"Reject forged "+field)
	for field: String in ["sources","patch_keys","interface_edges","points","components"]:
		bad=input.duplicate(true); bad[field].append(bad[field][0])
		check(factory.index(bad).is_empty(),"Reject duplicate "+field)
		bad=input.duplicate(true); bad[field].reverse()
		check(factory.index(bad).is_empty() if input[field].size()>1 else factory.index(bad)==factory.index(input),"Canonical order "+field)
	for slot in range(2):
		bad=input.duplicate(true); bad.points[0].context[slot].status="forged"
		check(factory.index(bad).is_empty(),"Reject top point context")
	bad=input.duplicate(true); bad.points[0].crossing.t[0]+=1
	check(factory.index(bad).is_empty(),"Reject exact rational forgery")
	bad=input.duplicate(true); bad.points[0].segment_keys.append("dangling")
	check(factory.index(bad).is_empty(),"Reject dangling endpoint incidence")
	for field: String in ["key","member_component_keys","segment_keys","point_keys","cell_keys","context_point_keys"]:
		bad=input.duplicate(true); bad.components[0][field]=null
		check(factory.index(bad).is_empty(),"Reject component reference "+field)
	# Each nested canonical envelope layer is checked, including unused observations.
	for pair_index in range(2):
		for field: String in input.sources[pair_index]:
			bad=input.duplicate(true); bad.sources[pair_index][field]=null
			check(factory.index(bad).is_empty(),"Reject nested pair field "+field)
		for leaf_index in range(2):
			for field: String in ["cells","cell_keys","corners","edges","segments","points","unresolved"]:
				bad=input.duplicate(true); bad.sources[pair_index].sources[leaf_index].source[field].append({})
				check(factory.index(bad).is_empty(),"Reject nested incidence "+field)
	bad=input.duplicate(true); bad.sources[0].sources[0].source.cells[0].source.tile.address.cell_x=-1
	check(factory.index(bad).is_empty(),"Reject invalid address")
	bad=input.duplicate(true); bad.sources[0].sources[0].source.cells[0].source.corners[0].height_mm+=1
	check(factory.index(bad).is_empty(),"Reject forged sampled height")
	bad=input.duplicate(true); bad.sources[0].sources[0].source.cells[0].source.edges[0].owner="forged"
	check(factory.index(bad).is_empty(),"Reject forged edge owner")
	for field: String in ["key","owner_address","owner_chunk","endpoint_keys"]:
		bad=input.duplicate(true)
		var changed := false
		for leaf: Dictionary in leaves(bad.sources):
			if not leaf.source.segments.is_empty() and not changed:
				leaf.source.segments[0][field]=null; changed=true
		check(changed and factory.index(bad).is_empty(),"Reject original segment forgery "+field)
	for origin: Array in [[2,10],[-204,-369],[25,-100]]:
		bad=envelope(origin); bad.sources[0].sources[0].source.unresolved.append({"status":"regular"})
		check(factory.index(bad).is_empty(),"Reject nonindexed unresolved forgery")
	check(factory.index(envelope([-55,-2],false,cfg,"other")).is_empty(),"Reject foreign world")
	check(factory.index(envelope([-55,-2],false,cfg,"overworld",WorldSeed.create("1"))).is_empty(),"Reject foreign seed")
	check(factory.index(envelope([-55,-2],false,WorldGenerationConfig.from_data({"chunk_cells":16}))).is_empty(),"Reject foreign config")
	bad=input.duplicate(true); bad.sources[1]=envelope([-55,-2],true).sources[1]
	check(factory.index(bad).is_empty(),"Reject mixed decomposition/gap/overlap")
	check(Adjacency.create(seed,cfg,"overworld",2)==null,"Reject unsupported version")
	check(Adjacency.create(null,cfg)==null and Adjacency.create(seed,null)==null,"Reject invalid factory")
	check(Adjacency.new().index(input).is_empty(),"Reject uninitialized factory")
