extends Node
## One authenticated-by-connection peer on a trusted LAN. Host owns simulation.
signal changed
signal match_started(config: Dictionary)
signal match_ended(reason: String)
const Protocol=preload("res://scripts/lan_protocol.gd")
const Game=preload("res://scripts/gameplay_rules.gd")
const IDLE="IDLE"
const HOSTING="HOSTING"
const CONNECTING="CONNECTING"
const LOBBY="LOBBY"
const LOADING="LOADING"
const PLAYING="PLAYING"
var state:=IDLE
var is_host:=false
var remote_id:=0
var local_manifest:Dictionary={}
var opponent:Dictionary={}
var settings:Dictionary={}
var match_node:Node3D
var status:="Choose Host or Join."
var endpoint:=""
var port:=Protocol.PORT
var connection: ENetMultiplayerPeer
var deadline:=0
var last_snapshot_ms:=0
var last_input_sequence:=-1
var last_action_sequence:=-1
var input_sequence:=0
var action_sequence:=0
var last_action_ms:=0
var action_tokens:=8.0
var movement_tokens:=45.0
var last_move_ms:=0
var shutting_down:=false
var host_loaded:=false
var guest_loaded:=false

func _ready() -> void:
	multiplayer.peer_connected.connect(_peer_connected)
	multiplayer.peer_disconnected.connect(_peer_disconnected)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_connection_failed)
	multiplayer.server_disconnected.connect(_server_disconnected)

func build_manifest() -> Dictionary:
	return Protocol.manifest(SquadStore.active_formation,Game.home_roster(SquadStore.active_formation,SquadStore.get_lineup(),SquadStore.available_table()),ClubStore.get_profile())

func addresses() -> PackedStringArray:
	var output:=PackedStringArray()
	for ip in IP.get_local_addresses():
		if Protocol.local_ipv4(ip,false) and not ip in output:
			output.append(ip)
	output.sort()
	return output

func announce(text: String) -> void:
	status=text
	changed.emit()

func prepare() -> bool:
	if state!=IDLE:
		return false
	local_manifest=build_manifest()
	if local_manifest.is_empty():
		announce("Your squad or club data is invalid. Check your local saves.")
		return false
	return true

func host(p: int=Protocol.PORT) -> bool:
	if p<1024 or p>65535 or not prepare():
		return false
	var peer:=ENetMultiplayerPeer.new()
	var result:=peer.create_server(p,1,3)
	if result!=OK:
		announce("Cannot host on UDP %d (%s). Close another host and retry."%[p,error_string(result)])
		return false
	connection=peer
	is_host=true
	port=p
	remote_id=0
	state=HOSTING
	multiplayer.multiplayer_peer=peer
	announce("Waiting for one friend on the same Wi-Fi or hotspot.")
	return true

func join(address: String,p: int=Protocol.PORT) -> bool:
	if p<1024 or p>65535 or not Protocol.local_ipv4(address):
		announce("Enter a local IPv4 address, e.g. 192.168.1.20.")
		return false
	if not prepare():
		return false
	var peer:=ENetMultiplayerPeer.new()
	var result:=peer.create_client(address.strip_edges(),p,3)
	if result!=OK:
		announce("Could not connect (%s). Check the address and Wi-Fi."%error_string(result))
		return false
	connection=peer
	is_host=false
	endpoint=address.strip_edges()
	port=p
	state=CONNECTING
	deadline=Time.get_ticks_msec()+10000
	multiplayer.multiplayer_peer=peer
	announce("Connecting to %s…"%endpoint)
	return true

func _peer_connected(id: int) -> void:
	if is_host and state==HOSTING and remote_id==0:
		var packet_peer:=connection.get_peer(id)
		if packet_peer==null or not Protocol.local_ipv4(packet_peer.get_remote_address()):
			connection.disconnect_peer(id)
			return
		remote_id=id
		deadline=Time.get_ticks_msec()+8000
		announce("Friend connected. Checking squad and version…")

func _connected() -> void:
	if not is_host and state==CONNECTING:
		remote_id=1
		_receive_manifest.rpc_id(1,local_manifest)
		announce("Connected. Checking match data…")

func _peer_disconnected(id: int) -> void:
	if not shutting_down and is_host and id==remote_id:
		close("Friend disconnected. Match ended.")

func _connection_failed() -> void:
	if not shutting_down:
		close("Could not reach host. Check Wi-Fi, host IP and UDP port.")

func _server_disconnected() -> void:
	if not shutting_down:
		close("Host disconnected. Match ended.")

func _process(_delta: float) -> void:
	if state==IDLE:
		return
	var now:=Time.get_ticks_msec()
	if deadline>0 and now>deadline:
		close("Connection or loading timed out. Try again.")
	elif not is_host and state==PLAYING and last_snapshot_ms>0 and now-last_snapshot_ms>10000:
		close("Match synchronization timed out. Check the local network.")

func close(reason: String="Disconnected.") -> void:
	if shutting_down:
		return
	shutting_down=true
	var active:=state!=IDLE
	if connection!=null:
		connection.close()
	multiplayer.multiplayer_peer=null
	connection=null
	state=IDLE
	remote_id=0
	is_host=false
	endpoint=""
	opponent={}
	settings={}
	match_node=null
	deadline=0
	last_snapshot_ms=0
	host_loaded=false
	guest_loaded=false
	last_input_sequence=-1
	last_action_sequence=-1
	input_sequence=0
	action_sequence=0
	shutting_down=false
	announce(reason)
	if active:
		match_ended.emit(reason)

func from_guest() -> bool:
	return is_host and remote_id>1 and multiplayer.get_remote_sender_id()==remote_id

@rpc("any_peer","call_remote","reliable",0)
func _receive_manifest(data: Dictionary) -> void:
	if not from_guest() or state!=HOSTING:
		return
	var cleaned:=Protocol.clean_manifest(data)
	if cleaned.is_empty():
		_rejected.rpc_id(remote_id,"Incompatible or invalid squad data. Use the same Phase 9 build.")
		close("Friend has incompatible or invalid match data.")
		return
	opponent=cleaned
	state=LOBBY
	deadline=0
	_accept_manifest.rpc_id(remote_id,local_manifest)
	announce("Ready • "+opponent.club.name)

@rpc("authority","call_remote","reliable",0)
func _accept_manifest(data: Dictionary) -> void:
	if is_host or state!=CONNECTING:
		return
	opponent=Protocol.clean_manifest(data)
	if opponent.is_empty():
		close("Host match data is incompatible.")
		return
	state=LOBBY
	deadline=0
	announce("Connected to "+opponent.club.name+". Waiting for host to start.")

@rpc("authority","call_remote","reliable",0)
func _rejected(reason: String) -> void:
	if not is_host:
		close(reason.left(160))

func start_match() -> bool:
	if not is_host or state!=LOBBY or opponent.is_empty():
		return false
	settings={"home":local_manifest.duplicate(true),"away":opponent.duplicate(true)}
	state=LOADING
	deadline=Time.get_ticks_msec()+20000
	host_loaded=false
	guest_loaded=false
	announce("Loading both stadiums…")
	match_started.emit(settings)
	if state==LOADING:
		_begin_match.rpc_id(remote_id,settings)
	return true

@rpc("authority","call_remote","reliable",0)
func _begin_match(config: Dictionary) -> void:
	if is_host or state!=LOBBY:
		return
	var home:=Protocol.clean_manifest(config.get("home"))
	var away:=Protocol.clean_manifest(config.get("away"))
	if home.is_empty() or away.is_empty() or home!=opponent or away!=local_manifest:
		close("Host fixture data did not match the lobby.")
		return
	settings={"home":home,"away":away}
	state=LOADING
	deadline=Time.get_ticks_msec()+20000
	announce("Loading match…")
	match_started.emit(settings)

func attach_match(node: Node3D) -> void:
	if state!=LOADING:
		return
	match_node=node
	if is_host:
		host_loaded=true
		_try_begin()
	else:
		_guest_ready.rpc_id(1)

@rpc("any_peer","call_remote","reliable",0)
func _guest_ready() -> void:
	if from_guest() and state==LOADING:
		guest_loaded=true
		_try_begin()

func _try_begin() -> void:
	if is_host and state==LOADING and host_loaded and guest_loaded and is_instance_valid(match_node):
		state=PLAYING
		deadline=0
		last_input_sequence=-1
		last_action_sequence=-1
		last_action_ms=Time.get_ticks_msec()
		last_move_ms=last_action_ms
		action_tokens=8.0
		movement_tokens=45.0
		_run_match.rpc_id(remote_id)
		announce("LAN match running")

@rpc("authority","call_remote","reliable",0)
func _run_match() -> void:
	if not is_host and state==LOADING and is_instance_valid(match_node):
		state=PLAYING
		deadline=0
		last_snapshot_ms=Time.get_ticks_msec()
		announce("LAN match running")

func send_input(epoch: int, vector: Vector2, sprint: bool, press: bool, tackle: bool) -> void:
	if is_host or state!=PLAYING:
		return
	input_sequence+=1
	_guest_input.rpc_id(1,input_sequence,epoch,vector,sprint,press,tackle)

@rpc("any_peer","call_remote","unreliable_ordered",1)
func _guest_input(seq: int, epoch: int, vector: Vector2, sprint: bool, press: bool, tackle: bool) -> void:
	if not from_guest() or state!=PLAYING or not is_instance_valid(match_node):
		return
	if seq<=last_input_sequence or seq>2147483647 or not Protocol.valid_vector(vector) or epoch!=match_node.match_epoch:
		return
	var now:=Time.get_ticks_msec()
	movement_tokens=minf(45.0,movement_tokens+float(now-last_move_ms)*0.045)
	last_move_ms=now
	if movement_tokens<1.0:
		return
	movement_tokens-=1.0
	last_input_sequence=seq
	match_node.receive_input(vector.limit_length(1.0),sprint,press,tackle)

func send_action(epoch: int, action: String) -> void:
	if is_host or state!=PLAYING or not action in Protocol.ACTIONS:
		return
	action_sequence+=1
	_guest_action.rpc_id(1,action_sequence,epoch,action)

@rpc("any_peer","call_remote","reliable",2)
func _guest_action(seq: int, epoch: int, action: String) -> void:
	if not from_guest() or state!=PLAYING or not is_instance_valid(match_node):
		return
	if seq<=last_action_sequence or seq>2147483647 or not action in Protocol.ACTIONS or epoch!=match_node.match_epoch:
		return
	var now:=Time.get_ticks_msec()
	action_tokens=minf(8.0,action_tokens+float(now-last_action_ms)*0.012)
	last_action_ms=now
	if action_tokens<1.0:
		return
	action_tokens-=1.0
	last_action_sequence=seq
	match_node.receive_action(action)

func publish(data: Dictionary) -> void:
	if is_host and state==PLAYING and remote_id>1:
		_world_snapshot.rpc_id(remote_id,data)

@rpc("authority","call_remote","unreliable_ordered",1)
func _world_snapshot(data: Dictionary) -> void:
	if not is_host and state==PLAYING and is_instance_valid(match_node):
		if match_node.accept_snapshot(data):
			last_snapshot_ms=Time.get_ticks_msec()

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_PAUSED and state!=IDLE:
		# Suspend closes the session rather than running an invisible match.
		close.call_deferred("Local session ended because the app was backgrounded.")
