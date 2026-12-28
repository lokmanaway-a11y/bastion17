extends Node
## One ENet or WebSocket host owns the match. Clients only submit their own controls.
## RPC channel 0 carries the lobby and reliable events. Channels 1 and 2
## carry snapshots and movement, so a lost frame cannot block a purchase.

const Catalog = preload("res://game/catalog.gd")
const PORT := 27117
const WS_PORT := 27118
const PROTOCOL := 3
const MAX_PLAYERS := 4
const TIMEOUT_MS := 8500
# Les actions ponctuelles réutilisent les RPC et canaux de jeu.
const GRENADE_REQUEST := -2
const DECOY_REQUEST := -3
const KNIFE_REQUEST := -4
const CYCLE_PERK_REQUEST := -5

signal room_changed
signal failed(reason: String)
signal started(snapshot: Dictionary)
signal received(snapshot: Dictionary, events: Array)
signal departed(id: int)
signal awards(events: Array)

var roster := {}
var inputs := {}
var online := false
var host := true
var local_id := 1
var address := ""
var epoch := 0
var _peer: MultiplayerPeer
var _trigger_sent := false
var _code := ""
var _pending := {}
var _connecting := false
var _deadline := 0
var _last_input := {}
var _playing := false

func _ready() -> void:
	# Clients only talk to the host. Suppress peer-to-peer configuration packets.
	multiplayer.server_relay = false
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_unreachable)
	multiplayer.server_disconnected.connect(_disconnected)
	multiplayer.peer_disconnected.connect(_lost_player)

func _process(_delta: float) -> void:
	if _connecting and Time.get_ticks_msec() > _deadline:
		_unreachable()
	if online and host:
		var now := Time.get_ticks_msec()
		for id in _last_input.keys():
			if now - _last_input[id] > 450:
				inputs.erase(id)
				_last_input.erase(id)

static func _lan_ip() -> String:
	var candidate := "127.0.0.1"
	for ip in IP.get_local_addresses():
		if ":" in ip or ip.begins_with("127.") or ip.begins_with("169.254."):
			continue
		if ip.begins_with("192.168.") or ip.begins_with("10."):
			return ip
		candidate = ip
	return candidate

static func _entry(nickname: String, cls: int, skin: int) -> Dictionary:
	var filtered := ""
	for ch in nickname.strip_edges():
		if ch.unicode_at(0) >= 32 and ch not in ["[","]","\u007f"]:
			filtered += ch
		if filtered.length() == 14:
			break
	if cls not in Catalog.SELECTABLE_CLASSES:
		cls = Catalog.SELECTABLE_CLASSES[0]
		skin = 0
	return {"name": filtered if filtered.strip_edges() != "" else "Soldat",
		"cls":cls, "skin":Catalog.skin_id(cls,skin)}

func solo(nickname: String, cls: int, skin := 0) -> void:
	close()
	roster[1] = _entry(nickname,cls,skin)

func create(nickname: String, cls: int, skin := 0) -> void:
	solo(nickname,cls,skin)
	_peer = ENetMultiplayerPeer.new()
	if _peer.create_server(PORT, MAX_PLAYERS-1) != OK:
		failed.emit("Port UDP %d indisponible. Ferme l’autre salon." % PORT)
		return
	online = true
	address = _lan_ip()
	multiplayer.multiplayer_peer = _peer
	room_changed.emit()

# Only loopback accepts plain WebSocket. cloudflared terminates TLS upstream.
func tunnel(nickname: String, cls: int, code := "", skin := 0) -> void:
	solo(nickname,cls,skin)
	var ws := WebSocketMultiplayerPeer.new()
	if ws.create_server(WS_PORT,"127.0.0.1") != OK:
		failed.emit("Port local 27118 indisponible.")
		return
	_peer = ws
	_code = Crypto.new().generate_random_bytes(5).hex_encode() if code.is_empty() else code
	address = "Tunnel · code #" + _code
	online = true
	multiplayer.multiplayer_peer = _peer
	room_changed.emit()

func join(nickname: String, cls: int, ip: String, skin := 0) -> void:
	close()
	address = ip.strip_edges()
	if address == "localhost":
		address = "127.0.0.1"
	var result: Error
	if address.begins_with("https://") or address.begins_with("wss://") or address.begins_with("ws://127.0.0.1:"):
		var url := address.replace("https://","wss://").split("#",false)
		if url.size() != 2 or url[1].length() != 10 or not url[1].is_valid_hex_number(false):
			failed.emit("Ajoute le code du salon à l’URL, par exemple #0123abcdef.")
			return
		_code = url[1].to_lower()
		address = url[0]
		var ws := WebSocketMultiplayerPeer.new()
		ws.handshake_timeout = 8.0
		result = ws.create_client(address)
		_peer = ws
	elif address.is_valid_ip_address():
		var enet := ENetMultiplayerPeer.new()
		result = enet.create_client(address,PORT)
		_peer = enet
	else:
		failed.emit("Saisis une IP ou l’adresse HTTPS du tunnel suivie de #code.")
		return
	host = false
	_pending = _entry(nickname,cls,skin)
	if result != OK:
		failed.emit("Impossible de joindre cette adresse.")
		return
	online = true
	_connecting = true
	_deadline = Time.get_ticks_msec()+TIMEOUT_MS
	multiplayer.multiplayer_peer = _peer

func close() -> void:
	_connecting = false
	_code = ""
	_playing = false
	online = false
	host = true
	if _peer:
		_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		_peer = null
	local_id = 1
	address = ""
	epoch = 0
	roster = {}
	inputs = {}
	_last_input.clear()

func _unreachable() -> void:
	if _connecting:
		failed.emit("Salon introuvable, complet ou partie déjà lancée.")

func _disconnected() -> void:
	if online and not host:
		failed.emit("Connexion à l’hôte interrompue.")

func _connected() -> void:
	if _connecting:
		local_id = multiplayer.get_unique_id()
		_register.rpc_id(1, PROTOCOL, _pending.name, _pending.cls, _code, _pending.skin)

@rpc("any_peer","call_remote","reliable")
func _register(version: int, nickname: String, cls: int, code: String, skin: int) -> void:
	if not host or not online:
		return
	var id := multiplayer.get_remote_sender_id()
	if version != PROTOCOL or code != _code or _playing or roster.size() >= MAX_PLAYERS or id in roster:
		_peer.disconnect_peer(id)
		return
	roster[id] = _entry(nickname,cls,skin)
	_broadcast_lobby()

func _lost_player(id: int) -> void:
	if host and online and roster.has(id):
		roster.erase(id)
		inputs.erase(id)
		_last_input.erase(id)
		if _playing:
			departed.emit(id)
		else:
			_broadcast_lobby()

func select(cls: int, skin := 0) -> void:
	if not online or _playing or local_id not in roster or cls not in Catalog.SELECTABLE_CLASSES:
		return
	if host:
		roster[1].cls = cls
		roster[1].skin = Catalog.skin_id(cls,skin)
		_broadcast_lobby()
	else:
		_choose.rpc_id(1,cls,skin)

@rpc("any_peer","call_remote","reliable")
func _choose(cls: int, skin: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if host and not _playing and id in roster and cls in Catalog.SELECTABLE_CLASSES:
		roster[id].cls = cls
		roster[id].skin = Catalog.skin_id(cls,skin)
		_broadcast_lobby()

func _broadcast_lobby() -> void:
	for id in roster:
		if id != 1:
			_update_lobby.rpc_id(id,roster)
	room_changed.emit()

@rpc("authority","call_remote","reliable")
func _update_lobby(players: Dictionary) -> void:
	if not host and local_id in players and not _playing:
		_connecting = false
		roster = players
		room_changed.emit()

func launch(snapshot: Dictionary) -> void:
	if not host:
		return
	epoch += 1
	inputs = {}
	_last_input.clear()
	_playing = true
	if online:
		_peer.refuse_new_connections = true
		for id in roster:
			if id != 1:
				_begin.rpc_id(id,epoch,snapshot)
	started.emit(snapshot)

@rpc("authority","call_remote","reliable")
func _begin(round_id: int, snapshot: Dictionary) -> void:
	if not host and local_id in snapshot.players:
		epoch = round_id
		_trigger_sent = false
		_playing = true
		started.emit(snapshot)

func send_input(move: Vector2, aim: Vector2, action: bool, upgrade: int, reload_pressed: bool, tapped := false, fire := false, roll := false, grenade := false, decoy := false, knife := false, cycle_perk := false) -> void:
	_control.rpc_id(1,epoch,move,aim,action)
	if fire != _trigger_sent:
		_trigger_sent = fire
		_trigger.rpc_id(1,epoch,fire,aim)
	if upgrade != -1 or reload_pressed or tapped or roll:
		_request.rpc_id(1,epoch,upgrade,reload_pressed,tapped,roll)
	if grenade:
		_request.rpc_id(1,epoch,GRENADE_REQUEST,false,false,false)
	if decoy:
		_request.rpc_id(1,epoch,DECOY_REQUEST,false,false,false)
	if knife:
		_request.rpc_id(1,epoch,KNIFE_REQUEST,false,false,false)
	if cycle_perk:
		_request.rpc_id(1,epoch,CYCLE_PERK_REQUEST,false,false,false)

# Reliable edges preserve a click even when press and release arrive in the same tick.
@rpc("any_peer","call_remote","reliable")
func _trigger(round_id: int, pressed: bool, aim: Vector2) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not host or not _playing or round_id != epoch or id not in roster:
		return
	if not aim.is_finite() or aim.length_squared() > 1.01:
		return
	var entry: Dictionary = inputs.get_or_add(id,{})
	entry.trigger = pressed
	if pressed:
		entry.click_aim = aim
	_last_input[id] = Time.get_ticks_msec()

@rpc("any_peer","call_remote","unreliable_ordered",2)
func _control(round_id: int, move: Vector2, aim: Vector2, action: bool) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not host or not _playing or round_id != epoch or id not in roster:
		return
	if not move.is_finite() or not aim.is_finite() or move.length_squared() > 1.01 or aim.length_squared() > 1.01:
		return
	var entry: Dictionary = inputs.get_or_add(id,{})
	entry.move = move
	entry.aim = aim
	entry.held = action
	_last_input[id] = Time.get_ticks_msec()

@rpc("any_peer","call_remote","reliable")
func _request(round_id: int, upgrade: int, reload_pressed: bool, tapped: bool, roll: bool) -> void:
	var id := multiplayer.get_remote_sender_id()
	if host and _playing and round_id == epoch and id in roster:
		var entry: Dictionary = inputs.get_or_add(id,{})
		if upgrade >= 0 and upgrade < Catalog.UPGRADES.size():
			var queue: Array = entry.get_or_add("purchases",[])
			if queue.size() < 12:
				queue.append(upgrade)
		elif upgrade == GRENADE_REQUEST:
			entry.grenade_pressed = true
		elif upgrade == DECOY_REQUEST:
			entry.decoy_pressed = true
		elif upgrade == KNIFE_REQUEST:
			entry.knife_pressed = true
		elif upgrade == CYCLE_PERK_REQUEST:
			entry.cycle_perk_pressed = true
		if roll:
			entry.roll_pressed = true
		if reload_pressed:
			entry.reload_pressed = true
		if tapped:
			entry.tapped = true

# Preserve quick taps and consecutive purchases across network polling intervals.
func prepare_inputs() -> void:
	for id in inputs:
		if id == 1:
			continue
		var entry: Dictionary = inputs[id]
		var queue: Array = entry.get_or_add("purchases",[])
		entry.upgrade = -1 if queue.is_empty() else queue.pop_front()
		entry.action = entry.get("held",false) or entry.get("tapped",false)
		entry.reload = entry.get("reload_pressed",false)
		entry.roll = entry.get("roll_pressed",false)
		entry.grenade = entry.get("grenade_pressed",false)
		entry.decoy = entry.get("decoy_pressed",false)
		entry.knife = entry.get("knife_pressed",false)
		entry.cycle_perk = entry.get("cycle_perk_pressed",false)
		entry.roll_pressed = false
		entry.grenade_pressed = false
		entry.decoy_pressed = false
		entry.knife_pressed = false
		entry.cycle_perk_pressed = false
		entry.fire = entry.get("trigger",false) or entry.has("click_aim")
		if entry.has("click_aim"):
			entry.aim = entry.click_aim
			entry.erase("click_aim")
		entry.tapped = false
		entry.reload_pressed = false

# Short-lived FX travel with the snapshot. Start and defeat must arrive even on a lossy link.
func broadcast(snapshot: Dictionary, effects: Array) -> void:
	if not online or not host or roster.size() <= 1:
		return
	if snapshot.phase == "over":
		for id in roster:
			if id != 1:
				_finish.rpc_id(id,epoch,snapshot,effects)
	else:
		var visuals := []
		var loot := []
		for event in effects:
			if event.type == "loot":
				loot.append(event)
			else:
				visuals.append(event)
		var payload := var_to_bytes([snapshot,visuals]).compress(FileAccess.COMPRESSION_DEFLATE)
		# A transport connection alone does not grant access to the match.
		for id in roster:
			if id == 1: continue
			if not loot.is_empty():
				_deliver.rpc_id(id,epoch,loot)
			_frame.rpc_id(id,epoch,payload)

@rpc("authority","call_remote","reliable")
func _deliver(round_id: int, loot: Array) -> void:
	if not host and _playing and epoch == round_id:
		awards.emit(loot)

@rpc("authority","call_remote","unreliable_ordered",1)
func _frame(round_id: int, packed: PackedByteArray) -> void:
	if not host and _playing and epoch == round_id:
		var data = bytes_to_var(packed.decompress_dynamic(512*1024,FileAccess.COMPRESSION_DEFLATE))
		if data is Array and data.size() == 2 and data[0] is Dictionary and data[1] is Array:
			received.emit(data[0],data[1])

@rpc("authority","call_remote","reliable")
func _finish(round_id: int, snapshot: Dictionary, effects: Array) -> void:
	if not host and _playing and epoch == round_id:
		_playing = false
		received.emit(snapshot,effects)
