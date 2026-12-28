extends SceneTree
# Integration test with an actual ENet server and three separate client processes.
# Start one copy with -- host, then three copies with -- 2, -- 3, -- 4.
const Session = preload("res://game/network.gd")
const Simulation = preload("res://game/simulation.gd")
const Catalog = preload("res://game/catalog.gd")
const Arena = preload("res://game/arena.gd")
const Economy = preload("res://game/economy.gd")
const START_CASH := 5000
var net := Session.new()
var sim := Simulation.new()
var server := false
var slot := 0
var frames := 0
var finished := false
var received_shots := false
var checks := false
var purchased := false
var disconnected := false
var ticks := 0
var count := 4
var use_ws := false
var reject := false
var opened := false
var bought_weapon := false
var contributed := false
var awards := 0
var reward := ""
var seen_reward := false
var held_again := false
var last_mag := -1
var thrown := false
var grenade_seen := false
var decoy_seen := false
var knife_seen := false
var inventory_seen := false
var expected_drop := 9001

func _initialize():
	var args := OS.get_cmdline_user_args()
	count = int(args[1]) if args.size() > 1 else 4
	use_ws = args.has("ws")
	reject = args.has("reject")
	server = args[0] == "host"
	slot = 1 if server else int(args[0])
	net.name = "Session"
	root.add_child(net)
	net.failed.connect(_failed)
	net.room_changed.connect(_room)
	net.started.connect(_start)
	net.received.connect(_receive)
	net.awards.connect(func(events):
		for e in events:
			if e.drop == expected_drop:
				awards += 1
				reward = e.reward
	)
	net.departed.connect(_leave)
	call_deferred("_connect_room")

func _connect_room():
	if server:
		if use_ws:
			net.tunnel("P1",0,"abcd123456",1)
		else:
			net.create("P1",0,1)
	else:
		var code := "ffffffffff" if reject else "abcd123456"
		net.join("P%s"%slot,4,"ws://127.0.0.1:27118#"+code if use_ws else "127.0.0.1",3)

func _room():
	if reject:
		_fail("Wrong code admitted")
		return
	if server:
		for entry in net.roster.values():
			if entry.cls not in Catalog.SELECTABLE_CLASSES:
				_fail("Unavailable class admitted")
				return
		if net.roster.size() != count:
			return
		for entry in net.roster.values():
			var player_slot: int = entry.name.trim_prefix("P").to_int()
			if entry.cls != Catalog.SELECTABLE_CLASSES[player_slot-1] or entry.skin != player_slot%4:
				return
		sim.start(net.roster)
		sim.state.armory_pos = Arena.ARMORY_SITES[2]
		sim._rebuild_geometry()
		for p in sim.state.players.values():
			p.cash = START_CASH
			p.pos = sim.state.armory_pos
			if p.name == "P2":
				p.grenades = 2
				sim._apply_chest_reward(p,"cosmic","decoy")
		net.launch(sim.state)
	elif net.roster[net.local_id].cls != Catalog.SELECTABLE_CLASSES[slot-1]:
		net._choose.rpc_id(1,2,slot%4)
		net.select(Catalog.SELECTABLE_CLASSES[slot-1],slot%4)

func _start(snapshot):
	if snapshot.players.size() != count:
		_fail("Wrong player count at launch")
		return
	for player in snapshot.players.values():
		var player_slot: int = player.name.trim_prefix("P").to_int()
		if player.cls != Catalog.SELECTABLE_CLASSES[player_slot-1] or player.skin != player_slot%4:
			_fail("Class or skin differs from the lobby")
			return
	print("START ",slot," / ",net.epoch)
	frames = 0
	if net.epoch == 2 and not server:
		if not finished or not checks or not received_shots or not seen_reward or awards != 1 or not held_again or not grenade_seen or not decoy_seen or not knife_seen or not inventory_seen:
			print([finished,checks,received_shots,seen_reward,awards,held_again,grenade_seen,decoy_seen,knife_seen,inventory_seen])
			_fail("Incomplete match, snapshot, upgrade, awards, sustained fire, knife or throwable replication")
		else:
			print("PASS client ",slot)
			net.close()
			quit()

func _receive(snapshot, effects):
	frames += 1
	for e in effects:
		if e.type == "shot" and e.id == net.local_id:
			received_shots = true
		elif e.type == "explosion" and e.kind == "grenade" and e.radius > 0.0:
			grenade_seen = true
		elif e.type == "decoy_start" and e.kind == "decoy":
			decoy_seen = true
		elif e.type == "knife" and snapshot.players[e.id].name == "P2":
			knife_seen = true
	if snapshot.phase == "over":
		finished = true
	var p: Dictionary = snapshot.players[net.local_id]
	if snapshot.time > 0.6 and not opened and slot == 2:
		net.send_input(Vector2.ZERO,Vector2.UP,false,-1,false,true,false)
		opened = true
	if snapshot.time > 0.9 and not bought_weapon and slot == 2 and snapshot.opened.has(2):
		net.send_input(Vector2.ZERO,Vector2.UP,false,-1,false,true,false)
		bought_weapon = true
	if snapshot.time > 1.0 and not thrown and slot == 2:
		net.send_input(Vector2.ZERO,Vector2.UP,false,-1,false,false,false,false,true,true,true)
		thrown = true
	if snapshot.time > 1.65 and not contributed and slot == 2:
		net.send_input(Vector2.ZERO,Vector2.UP,false,-1,false,true,false)
		contributed = true
	if snapshot.time > 1.45 and last_mag < 0:
		last_mag = p.mag
	if snapshot.time > 1.85 and last_mag == p.mag:
		held_again = true
	for player in snapshot.players.values():
		if player.name == "P2" and not reward.is_empty() and player.loot_reward == reward:
			seen_reward = true
		if player.name == "P2" and player.grenades == 1 and player.decoys == 0:
			inventory_seen = true
	var cost := Catalog.cost(0,0)+Catalog.cost(1,0)+Catalog.cost(2,0)+Catalog.cost(3,0)
	var peer_purchased := false
	for player in snapshot.players.values():
		if player.name == "P2":
			peer_purchased = player.weapon_stage == 1 and player.weapon_annexes.has(2)
	if slot == 2:
		cost += Arena.DOORS[1].price + Catalog.weapon_cost(1) + Economy.CONTRIBUTION
	if frames > 5 and p.up.slice(0,4) == [1,1,1,1] and p.cash == START_CASH-cost and snapshot.opened.has(2) and peer_purchased and snapshot.economy.projects.get("infirmary", 0) == Economy.CONTRIBUTION:
		checks = true

func _leave(id):
	if net.epoch != 2:
		_fail("Premature disconnect")
	else:
		sim.remove_player(id)
		if net.roster.size() == 1 and sim.state.players.size() == 1:
			print("PASS host")
			disconnected = true

func _physics_process(dt):
	if Time.get_ticks_msec() > 18000:
		_fail("Timeout")
	if disconnected:
		net.close()
		quit()
	if net.epoch != 1:
		return false
	if not server:
		if not finished:
			if not purchased:
				# Four consecutive purchases in one client frame.
				for index in 4:
					net.send_input(Vector2.RIGHT,Vector2.UP,false,index,false)
				purchased = true
			else:
				net.send_input(Vector2.RIGHT,Vector2.UP,false,-1,false,false,frames > 3 and frames < 23)
		return false
	ticks += 1
	if ticks == 1:
		sim.state.timer = 0.1
		sim.state.freeze = 12.0
	if ticks in [28, 48, 89]:
		for p in sim.state.players.values():
			if p.name != "P2":
				continue
			match ticks:
				28: p.pos = Arena.DOORS[1].rect.get_center() + Vector2.LEFT * 1.5
				48: p.pos = Arena.WEAPON_SITES[2]
				89:
					sim.state.opened.append(3)
					sim._rebuild_geometry()
					p.pos = Economy.PROJECTS.infirmary.pos
	if ticks == 35:
		for p in sim.state.players.values():
			if p.name == "P2":
				sim.state.drops[expected_drop] = {"kind":"chest","pos":p.pos,"ttl":12.0,"scope":"personal","owner":0,"rarity":"cosmic"}
	net.prepare_inputs()
	if ticks >= 28:
		for id in sim.state.players:
			if sim.state.players[id].name == "P2" and net.inputs.has(id):
				net.inputs[id].move = Vector2.ZERO
	sim.step(dt,net.inputs)
	if ticks == 130:
		sim.state.phase = "over"
	if ticks%3 == 0 and ticks < 130 or ticks == 130:
		net.broadcast(sim.state,sim.events)
		sim.events.clear()
	if ticks == 150:
		sim.start(net.roster)
		net.launch(sim.state)
	return false

func _fail(reason):
	printerr("FAIL ",slot," ",reason)
	quit(1)

func _failed(reason: String):
	if reject and reason.contains("l’hôte"):
		print("PASS wrong code rejected")
		quit()
	else:
		_fail(reason)
