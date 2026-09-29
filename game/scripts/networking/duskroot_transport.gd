class_name DuskrootTransport
extends Node

# JSON packets avoid object deserialization. Only this boundary maps peer IDs
# to domain actors; actor names and world positions are never accepted on wire.
const World = preload("res://scripts/gameplay/duskroot_world.gd")
const Schema = preload("res://scripts/gameplay/save_schema.gd")
const VERSION := 2
const MAX_PACKET := 16384
const INTENT_KEYS := World.INTENT_KEYS
signal snapshot_received(snapshot: Dictionary)
signal action_result(response: Dictionary)
signal session_ended(reason: String)
signal player_connected(actor: String)
var api := SceneMultiplayer.new()
var peer: ENetMultiplayerPeer
var world: RefCounted
var actors: Dictionary = {}
var actor_id := ""
var latest: Dictionary = {}
var last_response: Dictionary = {}
var hosting := false
var active := false
var rejected_packets := 0
var rate_windows: Dictionary = {}
var next_guest := 1
var snapshot_elapsed := 0.0
var connect_elapsed := 0.0

func _init() -> void:
	api.server_relay = false
	api.allow_object_decoding = false
	api.peer_connected.connect(_peer_connected)
	api.peer_disconnected.connect(_peer_disconnected)
	api.peer_packet.connect(_packet)
	api.connection_failed.connect(_connection_failed)
	api.server_disconnected.connect(_server_disconnected)

func _ready() -> void:
	# Custom SceneMultiplayer needs a tree root even for manually polled JSON.
	api.root_path = get_path()

func host(authority: RefCounted, port: int = 0, bind_address: String = "127.0.0.1") -> Error:
	if active or port<0 or port>65535 or authority.state.players.size()!=1:
		return ERR_INVALID_PARAMETER
	peer = ENetMultiplayerPeer.new()
	peer.set_bind_ip(bind_address)
	var error := peer.create_server(port,3)
	if error!=OK:
		return error
	world = authority
	hosting = true
	active = true
	actor_id = "local"
	api.multiplayer_peer = peer
	return OK

func join(address: String, port: int) -> Error:
	if active or address.is_empty() or address.length()>253 or port<1 or port>65535:
		return ERR_INVALID_PARAMETER
	peer = ENetMultiplayerPeer.new()
	var error := peer.create_client(address,port)
	if error!=OK:
		return error
	active = true
	hosting = false
	connect_elapsed = 0.0
	api.multiplayer_peer = peer
	return OK

func close(reason: String = "Session closed.") -> void:
	if not active:
		return
	active = false
	if hosting:
		for actor: String in actors.values():
			world.disconnect_player(actor)
	peer.close()
	api.multiplayer_peer = OfflineMultiplayerPeer.new()
	actors.clear()
	rate_windows.clear()
	latest.clear()
	actor_id = ""
	session_ended.emit(reason)

func _exit_tree() -> void:
	close()

func _process(delta: float) -> void:
	if not active:
		return
	api.poll()
	if not active:
		return
	if not hosting and latest.is_empty():
		connect_elapsed += delta
		if connect_elapsed>10.0:
			close("Connection timed out.")
	if hosting:
		snapshot_elapsed += delta
		if snapshot_elapsed>=0.1:
			snapshot_elapsed = 0.0
			publish()

func _peer_connected(id: int) -> void:
	if not hosting:
		return
	# Retained offline slots cannot be claimed by a fresh anonymous connection.
	# Reconnect identity is deliberately not inferred from an ENet peer number.
	if world.state.players.size()>=4:
		peer.disconnect_peer(id)
		return
	var actor := "guest_%d" % next_guest
	next_guest += 1
	world.add_player(actor)
	actors[id] = actor
	player_connected.emit(actor)
	publish()

func _peer_disconnected(id: int) -> void:
	if hosting and actors.has(id):
		world.disconnect_player(actors[id])
		actors.erase(id)
		rate_windows.erase(id)
		publish()

func _connection_failed() -> void:
	close("Could not connect to the host.")

func _server_disconnected() -> void:
	close("The host disconnected. Shared progress remains on the host.")

func send_intent(intent: Dictionary) -> Error:
	if not active or hosting or latest.is_empty():
		return ERR_UNCONFIGURED
	return _send(1,{"version":VERSION,"kind":"intent","intent":intent})

func _send(id: int, message: Dictionary) -> Error:
	var bytes := JSON.stringify(message).to_utf8_buffer()
	if bytes.size()>MAX_PACKET:
		return ERR_INVALID_DATA
	return api.send_bytes(bytes,id,MultiplayerPeer.TRANSFER_MODE_RELIABLE)

func publish() -> void:
	if not active or not hosting:
		return
	# Running status effects carry their current remaining time.
	world.sync_effects()
	for id: int in actors:
		var actor: String = actors[id]
		var view: Dictionary = world.state.duplicate(true)
		view.players = {actor:world.state.players[actor].duplicate(true)}
		_send(id,{"version":VERSION,"kind":"snapshot","actor":actor,"epoch":world.epoch,"state":view})

func _packet(sender: int, bytes: PackedByteArray) -> void:
	if bytes.size()>MAX_PACKET:
		rejected_packets += 1
		return
	if hosting:
		if not actors.has(sender):
			return
		var second := int(Time.get_ticks_msec()/1000)
		var rate: Array = rate_windows.get(sender,[second,0])
		if rate[0]!=second:
			rate = [second,0]
		rate[1] += 1
		rate_windows[sender] = rate
		if rate[1]>20:
			rejected_packets += 1
			return
	elif sender!=1:
		return
	var parser := JSON.new()
	if parser.parse(bytes.get_string_from_utf8())!=OK or not parser.data is Dictionary:
		rejected_packets += 1
		return
	var message: Dictionary = parser.data
	if message.get("version")!=VERSION:
		rejected_packets += 1
		return
	if hosting:
		if message.get("kind")!="intent" or not _valid_intent(message.get("intent")):
			rejected_packets += 1
			return
		var response: Dictionary = world.request(actors[sender],message.intent)
		_send(sender,{"version":VERSION,"kind":"result","id":message.intent.id,"response":response})
		publish()
	elif message.get("kind")=="snapshot":
		var actor = message.get("actor")
		if not actor is String or not message.get("epoch") is String or message.epoch.length()!=32 or not Schema.validate(message.get("state")):
			rejected_packets += 1
			return
		if message.state.players.size()!=1 or not message.state.players.has(actor):
			rejected_packets += 1
			return
		Schema.normalize(message.state)
		actor_id = actor
		latest = message
		snapshot_received.emit(latest.duplicate(true))
	elif message.get("kind")=="result":
		var response = message.get("response")
		if response is Dictionary and response.get("ok") is bool and response.get("message") is String and World.whole(response.get("revision"),0,2147483647):
			last_response = response
			action_result.emit(response.duplicate(true))

static func _valid_intent(value: Variant) -> bool:
	if not value is Dictionary or value.size()>INTENT_KEYS.size() or not value.has_all(["id","epoch","verb","revision","actor_revision"]):
		return false
	for key in value:
		if not key in INTENT_KEYS:
			return false
		if key in ["epoch","verb"]:
			if not value[key] is String or value[key].length()>64:
				return false
		elif not World.whole(value[key],0,2147483647):
			return false
	return true
