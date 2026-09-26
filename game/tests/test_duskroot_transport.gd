extends SceneTree
const Transport = preload("res://scripts/networking/duskroot_transport.gd")
const World = preload("res://scripts/gameplay/duskroot_world.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if ok:
		print("PASS: "+message)
	else:
		failures += 1
		push_error("FAIL: "+message)

func wait_until(condition: Callable) -> bool:
	var deadline := Time.get_ticks_msec()+4000
	while not condition.call() and Time.get_ticks_msec()<deadline:
		await process_frame
	return condition.call()

func intent(client: Node, sequence: int, verb: String = "unavailable") -> Dictionary:
	return {"id":sequence,"epoch":client.latest.epoch,"verb":verb,"revision":client.latest.state.revision,"actor_revision":client.latest.state.players[client.actor_id].revision}

func run() -> void:
	var world := World.new()
	world.set_position("local",Vector3.ZERO)
	var server := Transport.new()
	root.add_child(server)
	# Test authority supplies trusted positions; no movement packet exists yet.
	server.player_connected.connect(func(actor: String): world.set_position(actor,Vector3.ZERO))
	check(server.host(world)==OK,"ENet authority binds an ephemeral loopback port")
	var clients: Array[Node] = []
	for index in range(3):
		var client := Transport.new()
		root.add_child(client)
		clients.append(client)
		check(client.join("127.0.0.1",server.peer.host.get_local_port())==OK,"Client %d starts a real ENet connection" % index)
		check(await wait_until(func(): return not client.latest.is_empty()),"Client %d receives an authoritative snapshot" % index)
	if clients.any(func(client: Node): return client.latest.is_empty()):
		for client in clients:
			client.close()
		server.close()
		quit(1)
		return
	check(server.actors.size()==3 and world.state.players.size()==4,"Host plus three connected clients own distinct player slots")
	for client in clients:
		check(client.latest.state.players.size()==1 and client.latest.state.players.has(client.actor_id) and client.actor_id!="local" and client.latest.state.players[client.actor_id].revision==0 and client.latest.state.players[client.actor_id].keys().size()==4 and client.latest.state.players[client.actor_id].has("matter"),"Snapshot contains only recipient's minimal private record (revision, vitals, entity, matter memory since A3)")
		check(not client.latest.state.has("storage") and not client.latest.state.has("plots"),"Wire snapshot contains no removed state")
	var client: Node = clients[0]
	var request := intent(client,1)
	check(client.send_intent(request)==OK,"Client sends an intent over ENet")
	check(await wait_until(func(): return not client.last_response.is_empty()),"Real ENet intent reaches authority and returns a result")
	check(not client.last_response.ok and world.high_water.get(client.actor_id)==1 and not world.high_water.has("local"),"Sender binding owns sequence and unavailable verb cannot mutate another player")
	var state_before := world.state.duplicate(true)
	var result_before: Dictionary = client.last_response.duplicate(true)
	client.send_intent(request)
	await create_timer(0.25).timeout
	check(world.state==state_before and client.last_response==result_before and world.high_water[client.actor_id]==1,"Duplicate network request replays without additional mutation")
	var forged := intent(client,2)
	forged.actor = "local"
	var before: int = server.rejected_packets
	client.send_intent(forged)
	check(await wait_until(func(): return server.rejected_packets>before),"Packet-supplied actor identity is rejected")
	for old_field: String in ["plot","crop","item","quantity","inventory","storage_revision"]:
		var obsolete := intent(client,2)
		obsolete[old_field] = 1
		check(not Transport._valid_intent(obsolete),"Removed payload field fails closed: "+old_field)
	world.elapsed += 1.0
	world.tick(1.0)
	server.publish()
	check(await wait_until(func(): return client.latest.state.minute==world.state.minute),"Minimal authoritative clock replicates without legacy resource state")
	client.last_response.clear()
	var stale := intent(client,3)
	stale.epoch = "0".repeat(32)
	client.send_intent(stale)
	check(await wait_until(func(): return not client.last_response.is_empty()),"Stale-epoch rejection returns to remote client")
	check(not client.last_response.ok and client.last_response.message.contains("session"),"Remote actions obey fresh authority epoch")
	before = server.rejected_packets
	client.api.send_bytes(JSON.stringify({"version":Transport.VERSION,"kind":"snapshot","state":{}}).to_utf8_buffer(),1)
	check(await wait_until(func(): return server.rejected_packets>before),"Client cannot replace server state with a snapshot")
	var departed: String = client.actor_id
	client.close()
	check(await wait_until(func(): return not world.positions.has(departed)),"Real ENet disconnect removes authoritative presence")
	check(world.state.players[departed].revision==0 and world.state.players[departed].has("vitals"),"Disconnect preserves minimal private identity")
	server.close()
	check(await wait_until(func(): return not clients[1].active and not clients[2].active),"Host close ends remaining client sessions")
	for connection in clients:
		connection.queue_free()
	server.queue_free()
	await process_frame
	print("NETWORK: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
