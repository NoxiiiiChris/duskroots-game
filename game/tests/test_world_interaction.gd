extends SceneTree

var checks := 0
var failures := 0
var config := WorldGenerationConfig.new()

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)
	else: print("PASS: "+message)

func address(x: int = 0, y: int = 0, surface: String = "ground") -> WorldAddress:
	return WorldAddress.from_cells("overworld",x,y,surface,config)

func intent(id: String = "lower", revision: int = 0, request: String = "request-1", level: String = "ground") -> Dictionary:
	return {"request_id":request,"target_id":id,"address":address(0,0,level).as_data(config),
		"expected_revision":revision,"verb":"set_enabled","enabled":true}

func run() -> void:
	var state := WorldInteractionState.new(config)
	check(state.register_target("lower",address(),0),"Register lower stable object")
	check(state.register_target("upper",address(0,0,"bridge"),3000),"Register upper object at same horizontal address")
	check(not state.register_target("lower",address(),0),"Duplicate ID never replaces prior state")
	var before := state.snapshot()
	var result := state.apply(intent("upper",0,"upper-from-ground","bridge"),"player",address(0,1),Vector2.ZERO,0,"spike_probe",true)
	check(result.reason=="unreachable_surface" and state.snapshot()==before,"Wrong surface rejects without any mutation")
	result = state.apply(intent(),"player",address(0,1),Vector2.ZERO,3000,"spike_probe",true)
	check(result.reason=="unreachable_height" and state.snapshot()==before,"Forged same surface at wrong height still rejects")
	for bad: Variant in [null,[],{},1]:
		check(not state.apply(bad,"player",address(),Vector2.ZERO,0,"spike_probe",true).accepted,"Malformed intent fails closed")
	for change: Dictionary in [{"actor_id":"other"},{"tool_id":"spike_probe"},{"line_of_sight":true},{"position":[0,0,0]},
			{"enabled":1},{"expected_revision":0.0},{"expected_revision":-1},{"expected_revision":2147483648},
			{"request_id":"../evil"},{"target_id":""},{"verb":"harvest"},{"address":{}}]:
		var bad := intent()
		bad.merge(change,true)
		check(not state.apply(bad,"player",address(),Vector2.ZERO,0,"spike_probe",true).accepted,"Reject untrusted payload change: "+str(change.keys()))
	check(state.snapshot()==before,"All malformed requests preserve full state")
	for point: Vector2 in [Vector2(NAN,0),Vector2(INF,0),Vector2(-0.1,0),Vector2(1,0)]:
		check(state.apply(intent(),"player",address(),point,0,"spike_probe",true).reason=="invalid_actor_position","Reject invalid trusted-adapter offset")
	check(state.apply(intent(),"player",address(4,0),Vector2.ZERO,0,"spike_probe",true).reason=="out_of_range","Range checked before mutation")
	check(state.apply(intent(),"player",address(),Vector2.ZERO,0,"missing",true).reason=="tool_unavailable","Intent cannot grant diagnostic tool")
	check(state.apply(intent(),"player",address(),Vector2.ZERO,0,"spike_probe",false).reason=="occluded","Visibility is authority input and required")
	check(state.apply(intent(),"player",address(),Vector2.ZERO,0,"spike_probe",true,0).reason=="invalid_range","Invalid range cannot grant access")
	check(state.snapshot()==before,"Range/tool/visibility rejects are atomic")
	var wrong := intent()
	wrong.address = address(1,0).as_data(config)
	check(state.apply(wrong,"player",address(),Vector2.ZERO,0,"spike_probe",true).reason=="address_mismatch","Stable ID cannot be addressed at another cell")
	result = state.apply(intent(),"player",address(0,1),Vector2.ZERO,0,"spike_probe",true)
	check(result.accepted and result.world_revision==1 and state.target("lower").revision==1,"Valid lower intent commits state and revision once")
	check(state.target("lower").enabled and not state.target("upper").enabled,"Only addressed reachable object changes")
	var committed := state.snapshot()
	check(state.apply(intent(),"player",address(20,20),Vector2.ZERO,0,"missing",false)==result,"Same actor retry returns prior result, not another mutation")
	check(state.snapshot()==committed,"Idempotent retry leaves state unchanged")
	var altered := intent()
	altered.enabled = false
	check(state.apply(altered,"player",address(),Vector2.ZERO,0,"spike_probe",true).reason=="request_conflict","Reused request ID cannot change payload")
	check(state.apply(intent(),"another-player",address(),Vector2.ZERO,0,"spike_probe",true).reason=="stale_revision","Replay cache is actor-scoped")
	check(state.apply(intent("lower",0,"stale"),"player",address(),Vector2.ZERO,0,"spike_probe",true).reason=="stale_revision","Stale revision rejects")
	result = state.apply(intent("upper",0,"upper-ok","bridge"),"player",address(0,1,"bridge"),Vector2.ZERO,3000,"spike_probe",true)
	check(result.accepted and state.target("upper").enabled and state.target("lower").revision==1,"Upper actor changes only upper object")
	var exposed := state.target("upper")
	exposed.enabled = false
	exposed.address.cell_x = 9
	check(state.target("upper").enabled and state.target("upper").address.cell_x==0,"Read snapshots cannot mutate authority state")
	for i in range(70):
		var request := intent("lower",i+1,"bounded-"+str(i))
		check(state.apply(request,"player",address(),Vector2.ZERO,0,"spike_probe",true).accepted,"Bounded replay insertion "+str(i))
	check(state.replay_count()==64,"Replay memory remains hard bounded")
	check(state.apply(intent(),"player",address(),Vector2.ZERO,0,"spike_probe",true).reason=="stale_revision","Evicted old request cannot reapply old revision")
	state._revision = WorldMutationIntent.MAX_REVISION
	before = state.snapshot()
	check(state.apply(intent("lower",71,"overflow"),"player",address(),Vector2.ZERO,0,"spike_probe",true).reason=="revision_exhausted","Counter exhaustion fails closed")
	check(state.snapshot()==before,"Counter exhaustion preserves complete state")
	var bounded := WorldInteractionState.new(config)
	var all_registered := true
	for i in range(WorldInteractionState.CAPACITY):
		all_registered = bounded.register_target("bounded-"+str(i),address(),0) and all_registered
	check(all_registered and not bounded.register_target("over-capacity",address(),0),"Target registry capacity is hard bounded")
	check(not bounded.register_target("bad/target",address(),0),"Unsafe target identifiers cannot register")
	var empty := WorldInteractionState.new()
	check(not empty.register_target("lower",address(),0) and not empty.apply(intent(),"player",address(),Vector2.ZERO,0,"spike_probe",true).accepted,"Missing config fails closed")
	var distant := WorldInteractionState.new(config)
	var far := WorldAddress.create("overworld",ChunkCoord.create(ChunkCoord.LIMIT,ChunkCoord.LIMIT),0,0,"ground",config)
	check(distant.register_target("far",far,0),"Distant stable address registers without float conversion")
	var far_intent := intent("far")
	far_intent.address = far.as_data(config)
	check(distant.apply(far_intent,"player",address(),Vector2.ZERO,0,"spike_probe",true).reason=="out_of_range","Huge global distance rejects without float identity loss")
	var local_cells := far.global_cells(config)
	var adjacent := WorldAddress.from_cells("overworld",local_cells[0]+1,local_cells[1],"ground",config)
	check(distant.apply(far_intent,"player",adjacent,Vector2.ZERO,0,"spike_probe",true).accepted,"Interaction remains precise near distant integer origin")
	print("WORLD INTERACTION: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
