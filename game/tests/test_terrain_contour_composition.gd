extends SceneTree
const Composition = preload("res://scripts/world/terrain_contour_composition.gd")
const Components = preload("res://scripts/world/terrain_contour_components.gd")
const Incidence = preload("res://scripts/world/terrain_contour_incidence.gd")
const Connectivity = preload("res://scripts/world/terrain_contour_connectivity.gd")
# Independent complete integer/Fraction/SHA256 goldens, union-find oracle.
const GOLDENS = {"north_south":{"origins":[[-55,-2],[-55,0]],"hash":"b46bfa127d12e3ea258ae4d62e16c7ea3a31541fb8d4ff67b18e7bbdc9c6d32d","source_hashes":["1fbd2a98e37253410c72aeeff0cc2d260b54356c6af78d46b9acaf4fc6e79188","39161e740b52abab9b0697ada2972ec1c80a966a0cf1861009b6878fa73d0709"],"joins":1,"groups":1},"east_west":{"origins":[[-2,-490],[0,-490]],"hash":"f9dc9335f95cd30ebdb3b6b9df09e05e1a5795e858c670dc195dded98a6a5f1a","source_hashes":["7370d478ffce8da6612b6c414c3a2eaa0235560227d047cce68be76ec18d373e","f7d25d85e82b2fb8f0feefe9281b6c0d78bc3942ceed59f17fc2a148970292e8"],"joins":1,"groups":1},"multiple":{"origins":[[-1022,-257],[-1020,-257]],"hash":"d30cb50d34a54f7a9e74fd42b113ee58a9e47d4d280d868ab847262ea6ed38a8","source_hashes":["87a03dfd2f4135f9da45ce727812634f6457ba16c59cbbf576b81a9fe70c65ac","63142849f9d665353b875d86309eda5c06b689d95c89b5c29bbb3559b9a391c3"],"joins":2,"groups":2},"equality":{"origins":[[24,-99],[26,-99]],"hash":"18bc55388e63601511f1035a6322ae74c9e6ed5b513288dc059278011d72ca8f","source_hashes":["08dae599c4df2f2829dd5afbe225254d4ba07b3294c3cf785c2c3f01a8ef7a17","7fa5f9ebe19b583f372c3568ba5ef277ff4c84fe3b6b031b3da5bd835ecd33bb"],"joins":0,"groups":1},"coincident":{"origins":[[-204,-369],[-202,-369]],"hash":"a55278b818ea50e36cd73178b05e6f3c384f4bfeca7cf7ed82f9a8e92cf09449","source_hashes":["32fbbe438487a51922ec0d5230ff71fcd6ea1e51d32e0c88e9371ac2242e69d0","fa42d5e1948216276eb76c1bd6705ea5571a36c27255f710ec99ec6965769b1c"],"joins":0,"groups":0},"empty":{"origins":[[2,10],[4,10]],"hash":"a269e4f7a4fb1cea7c713f4c6491a2e8075ac5e12850ccac285bec12ea708217","source_hashes":["62961b829bfcfdebf595e931af634574a958c5ebcfe6917dc9eaef862679dedd","28eafb9d096717cdc4e34b365e14731a8e693051605f99aecb784e5d566bba30"],"joins":0,"groups":0},"far":{"origins":[[7000000000000,-6999999999948],[7000000000002,-6999999999948]],"hash":"b4a39ad6c09642ccce1ce314b3499380c4ae3aa9baf60b9b5af6ea124e2aa5f2","source_hashes":["fad99343ac37f64eddc38504b1f36ab4ee10b7fe9a665a209ab344c48b6f4db0","5fbce7e9099a445f9f4fa0ce092120ca46c7ac64dcdf78603de3617c540a354c"],"joins":1,"groups":1},"west":{"origins":[[-8796093022200,-8796093022176],[-8796093022198,-8796093022176]],"hash":"01e9d8a6aba31db48367528f404abf77fcf13267ef220d0cdc4f426c9b877ffd","source_hashes":["3ab836f9edd5bed4e129c08e136e98c75877ac467ecf212c60ad0cbe00bd1ba0","9d11abc6aedbcea1bb3dab8a9374d604b3a6669b3406db0a5e930cd5a4a7d7a9"],"joins":0,"groups":1},"east":{"origins":[[8796093022204,-8796093022168],[8796093022206,-8796093022168]],"hash":"07913228fe80220aba5490774eea2d19c040919e65ea650d9943df141ef26042","source_hashes":["a92835d572978466d9fcca81512142b0e52a83c0c614c8519536c1d0fb8b05d7","78f010cf7bad41480a0ed6a8e3e2d0ecbafcc0200fa1ee2826a532239dbab9a2"],"joins":0,"groups":1},"north":{"origins":[[-8796093022183,-8796093022200],[-8796093022183,-8796093022198]],"hash":"a88248a930914b821514b13ed4379df4dd8ec8aa698b8515e1745d177cdc3ed1","source_hashes":["d123c133eb1aca0c2cef98fd7f30d870685faddd2859fb74d63d986ae3028ec1","c5ee607b86c889454233648f89475a942a923f934205adb825b6d4454cc2be25"],"joins":0,"groups":1},"south":{"origins":[[8796093022188,8796093022204],[8796093022188,8796093022206]],"hash":"f6a6e990649cbcc59d0f3fbb9c17b30f5cbead9b6f13decf0dcf4ff6b5ed836d","source_hashes":["722cab0d1fc069461aa466e75852b0f3598adfcd87384ebc4e149268d963472b","bb32f5588a4c24323ce2cff35425b60372fefb6f92ab512e90e856f80e347fe9"],"joins":0,"groups":1},"min_corner":{"origins":[[-8796093022200,-8796093022200],[-8796093022198,-8796093022200]],"hash":"80d27bf995577089040a96aaed7c5638c8fcbd163642306916d8a0ea6a7724e2","source_hashes":["1f3801ac1564311b78580b320a20f879afed5f76960c6e30943d1aa3e53ad5a6","e362a24fe65eded471d301269f1776c46a93ab2aae3dfa5426cc38fe37452aca"],"joins":0,"groups":0},"max_corner":{"origins":[[8796093022204,8796093022206],[8796093022206,8796093022206]],"hash":"08a411797487aa5db2a889f2621ce7543748bff10d3659444f510f218bda232a","source_hashes":["664630bb789bee146ed36ef56eb370b3e1d75a104c423c0b2d4b8d9067d43d88","40273b384cf76d8665f6f6370776473cfb6b48a91d48dc33e59f2bf6a84aaa94"],"joins":0,"groups":0},"interface_equality":{"origins":[[25,-100],[27,-100]],"hash":"71ade9ac21a2005758aef395be42b8ca42650216f803960d253bcb6e2dc61196","source_hashes":["e320daa8efa86ce7cd2834830a757ce39d906bbf34380c5e189d1a13d6087f9e","9f778882fc2090076598a84b88792c1347a0975a11e5957cf1b77ace4810db50"],"joins":0,"groups":1}}
const IDENTITY = "ccaaaeb8254d423a0c718b259e43fabfd301a3b421cb251b80c277fe4ef145d7"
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
	check(result.size() == 8 and result.sources.size() == 2 and result.interface_edges.size() == 2,"Bounded output shape "+label)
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
	for source: Dictionary in result.sources:
		check(source.source.cells.size() == 4,"Full source patch retained "+label)
		for member: Dictionary in source.components: expected_members.append(member.key)
		for segment: Dictionary in source.source.segments: expected_segments.append(segment.key)
	covered.sort(); expected_members.sort(); segments.sort(); expected_segments.sort()
	check(covered == expected_members and segments == expected_segments,"All and only existing membership/segments "+label)
	var sorted_ids := ids.duplicate(); sorted_ids.sort(); check(ids == sorted_ids,"Sorted group keys "+label)

func run() -> void:
	var data := Composition.create(seed,cfg)
	check(data != null and data.valid() and data.identity() == IDENTITY,"Independent composition identity")
	for name: String in GOLDENS:
		var v: Dictionary = GOLDENS[name]; var input := pair(v.origins); var before := input.duplicate(true)
		var result := data.compose(input)
		check(not result.is_empty(),"Accept golden pair "+name)
		if result.is_empty(): continue
		check(JSON.stringify(result).sha256_text() == v.hash,"Independent complete envelope "+name)
		check(input == before,"Input source immutable "+name)
		var source_hashes: Array = []
		for source: Dictionary in result.sources: source_hashes.append(JSON.stringify(source).sha256_text())
		check(source_hashes == v.source_hashes,"Both full original sources preserved "+name)
		var joins := 0
		for component: Dictionary in result.components:
			if component.member_component_keys.size() > 1: joins += 1
		check(joins == v.joins and result.components.size() == v.groups,"Independent join/group count "+name)
		invariants(result,name)
		input.reverse(); check(data.compose(input) == result,"Pair permutation "+name)
		check(data.compose(reverse_keys(input)) == result,"Dictionary insertion order "+name)
		check(Composition.create(seed,cfg).compose(pair(v.origins)) == result,"Fresh reconstruction "+name)
		for index in range(2):
			for permutation: Array in permutations(input[index].source.cells):
				var rebuilt := input.duplicate(true)
				rebuilt[index] = Components.create(seed,cfg).membership(Incidence.create(seed,cfg).assemble(permutation))
				check(data.compose(rebuilt) == result,"Source cell permutation "+name)
	var good := pair(GOLDENS.north_south.origins); var expected := data.compose(good)
	var regular_interface := false; var original_boundary := false
	for point: Dictionary in expected.points:
		if point.edge_key in expected.interface_edges and point.context[0].status == "regular" and point.context[1].status == "regular": regular_interface = true
	for source: Dictionary in expected.sources:
		for point: Dictionary in source.source.points:
			if point.edge_key in expected.interface_edges:
				for slot: Dictionary in point.context:
					if slot.status == "patch_boundary": original_boundary = true
	check(regular_interface and original_boundary,"Interface reconciled separately; original patch boundaries unchanged")
	var equality := data.compose(pair(GOLDENS.interface_equality.origins)); var unresolved_interface := false
	for point: Dictionary in equality.points:
		if point.edge_key in equality.interface_edges:
			for slot: Dictionary in point.context:
				if slot.status == "equality_unresolved": unresolved_interface = true
	check(unresolved_interface and equality.components.size() == 1,"Real interface equality remains unresolved, no invented join")
	for name: String in ["west","east","north","south"]:
		var boundary := data.compose(pair(GOLDENS[name].origins)); var found := false
		for point: Dictionary in boundary.points:
			for slot: Dictionary in point.context:
				if slot.status == "domain_boundary": found = true
		check(found,"Actual signed domain crossing "+name)
	for size: int in [8,16,32,64]:
		var config := WorldGenerationConfig.from_data({"chunk_cells":size}); var factory := Composition.create(seed,config)
		var lo: int = -ChunkCoord.LIMIT*size; var hi: int = (ChunkCoord.LIMIT+1)*size
		for origins: Array in [[[size-2,-2],[size,-2]],[[-2,size-2],[-2,size]],[[lo,lo],[lo+2,lo]],[[hi-4,hi-2],[hi-2,hi-2]],[[lo,hi-4],[lo,hi-2]],[[hi-2,lo],[hi-2,lo+2]],[[7000000000000,-6999999999948],[7000000000002,-6999999999948]]]:
			var input := pair(origins,config); var result := factory.compose(input)
			check(not result.is_empty(),"Partition and extreme valid "+str(size)+str(origins))
			input.reverse(); check(factory.compose(input) == result,"Partition reverse identity "+str(size))
		var frozen_id := factory.identity(); config._data.chunk_cells = 8 if size != 8 else 16
		check(factory.identity() == frozen_id,"Factory config snapshot "+str(size))
	for bad: Variant in [null,{},0,"pair",[],[good[0]],[good[0],good[1],good[0]],[good[0],good[0]],[{},good[1]]]:
		check(data.compose(bad).is_empty(),"Invalid pair envelope "+str(typeof(bad)))
	for origins: Array in [[[0,0],[1,0]],[[0,0],[3,0]],[[0,0],[2,1]],[[0,0],[2,2]],[[0,0],[1,1]],[[0,0],[100,100]]]:
		check(data.compose(pair(origins)).is_empty(),"Reject overlap/gap/offset/diagonal "+str(origins))
	var small := good.duplicate(true)
	small[0] = Components.create(seed,cfg).membership(Incidence.create(seed,cfg).assemble([good[0].source.cells[0]]))
	check(data.compose(small).is_empty(),"Reject valid but smaller components source")
	for foreign: Dictionary in [patch([-55,-2],cfg,"elsewhere"),patch([-55,-2],cfg,"overworld",WorldSeed.create("1")),patch([-55,-2],WorldGenerationConfig.from_data({"chunk_cells":16}))]:
		check(data.compose([foreign,good[1]]).is_empty(),"Reject mixed source identity")
	for mode in range(25):
		var bad := good.duplicate(true)
		match mode:
			0: bad[0].version = 1.0
			1: bad[0].identity = "forged"
			2: bad[0].contract = "r4-composition-v1"
			3: bad[0].extra = true
			4: bad[0].components[0].key = "forged"
			5: bad[0].components[0].segment_keys.append("dangling")
			6: bad[0].components[0].point_keys.clear()
			7: bad[0].components[0].cell_keys[0] = "wrong-owner"
			8: bad[0].components[0].context_point_keys.clear()
			9: bad[0].components.append(bad[0].components[0])
			10: bad[0].source.patch_key = "forged"
			11: bad[0].source.cells.reverse()
			12: bad[0].source.cell_keys.reverse()
			13: bad[0].source.edges.reverse()
			14: bad[0].source.corners[0].height_mm += 1
			15: bad[0].source.points[0].context[0].status = "saddle_unresolved"
			16: bad[0].source.points[0].context[0].address = "dangling"
			17: bad[0].source.points[0].crossing.t[0] += 1
			18: bad[0].source.segments[0].owner_chunk = "0,0"
			19: bad[0].source.segments[0].endpoint_keys[0] = "dangling"
			20: bad[0].source.unresolved.append({"address":"forged","level_mm":0,"status":"equality_unresolved"})
			21: bad[0].source.cells[0].source.tile.address.cell_x = 0.0
			22: bad[0].source.version = true
			23: bad[0].source.points[0].segment_keys.append("dangling")
			24: bad[0].source.edges[0].owner_chunk = "forged"
		check(data.compose(bad).is_empty(),"Strict recursive tamper rejection "+str(mode))
	check(Composition.create(null,cfg) == null and Composition.create(seed,null) == null and Composition.create(seed,cfg,"bad/world") == null and Composition.create(seed,cfg,"overworld",2) == null,"Invalid factory inputs")
	check(Composition.new().compose(good).is_empty(),"Unconfigured factory fails closed")
	for i in range(12):
		seed.domain_hash("unrelated",str(i)); randf(); data.compose(pair([[i,10],[i+2,10]]))
	check(data.compose(good) == expected,"Random domain/query order isolation")
	var changed := data.compose(good); changed.sources[0].source.cells.clear(); changed.points.clear(); changed.components.clear()
	check(data.compose(good) == expected,"Result mutation isolation")
	var supplied := good.duplicate(true); data.compose(supplied); supplied[0].components.clear()
	check(data.compose(good) == expected,"Caller mutation isolation")
	print("TERRAIN CONTOUR COMPOSITION TESTS: %d checks, %d failures" % [checks,failures])
	quit(0 if failures == 0 else 1)
