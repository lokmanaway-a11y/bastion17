extends RefCounted

const Arena = preload("res://game/arena.gd")
const Catalog = preload("res://game/catalog.gd")
const Loot = preload("res://game/loot.gd")

const MERCHANT_INTERVAL := 5
const MERCHANT_SITE := Vector2(-13, -43.4)
const CHESTS := [
	{"rarity": "common", "price": 3000, "pos": Arena.MARKET_STANDS[0]},
	{"rarity": "epic", "price": 8000, "pos": Arena.MARKET_STANDS[1]},
	{"rarity": "legendary", "price": 20000, "pos": Arena.MARKET_STANDS[2]},
	{"rarity": "cosmic", "price": 50000, "pos": Arena.MARKET_STANDS[3]},
]
const PRESTIGE_SITE := Arena.PRESTIGE_SITE
const PRESTIGE_PRICES := [10000, 20000, 40000, 80000, 160000]
const TRAIN_PRICE := 30000
const TRAIN_COLOR := Color("ffca78")
const TRAIN_ESCAPE_DURATION := 4.0
const TRAIN_ZOMBIES := ["zombie", "runner", "big_brother", "draugr"]
const PROJECTS := {
	"infirmary": {"name": "Infirmerie", "price": 30000, "pos": Arena.PROJECT_SITES[0], "color": Color("74f5a2"), "effect": "Régénération jusqu’à 75 %"},
	"factory": {"name": "Usine", "price": 45000, "pos": Arena.PROJECT_SITES[1], "color": Color("ffa86d"), "effect": "Une grenade toutes les 3 manches"},
	"generator": {"name": "Générateur", "price": 60000, "pos": Arena.PROJECT_SITES[2], "color": Color("77d8ff"), "effect": "Électrifie les passages pendant 10 s"},
	"radar": {"name": "Radar", "price": 80000, "pos": Arena.PROJECT_SITES[3], "color": Color("9fe4de"), "effect": "Annonce le prochain boss"},
	"bunker": {"name": "Bunker", "price": 100000, "pos": Arena.PROJECT_SITES[4], "color": Color("c4f98b"), "effect": "Abri sûr pendant 15 s"},
}
const BUNKER_SITE := Vector2(27.5, 39.5)
const CONTRIBUTION := 1000
const BUNKER_DURATION := 15.0
const GENERATOR_DURATION := 10.0
const GENERATOR_DAMAGE := 100
const INTERACT_RANGE := 2.2

static func start(state: Dictionary, team_size: int) -> void:
	state.economy = {
		"merchant_active": false, "projects": {}, "radar_wave": 0, "radar_kind": "",
		"next_boss_wave": 0, "next_boss_kind": "", "bunker_until": 0.0, "bunker_wave": 0,
		"generator_until": 0.0, "generator_wave": 0, "generator_pulse": 0.0, "generator_owner": 0,
		"train_kills": 0, "train_goal": 50 + 20 * maxi(0, team_size - 1),
		"train_funded": 0, "train_departure_at": 0.0,
	}

static func start_player(p: Dictionary) -> void:
	p.weapon_annexes = {}
	p.weapon_prestige = 0

static func wave_started(sim, next_wave: int, next_kind := "") -> void:
	var state: Dictionary = sim.state
	state.economy.merchant_active = state.wave % MERCHANT_INTERVAL == 0
	update_radar(state, next_wave, next_kind)
	if project_complete(state, "factory") and state.wave % 3 == 0:
		for p: Dictionary in state.players.values():
			p.grenades = mini(Loot.MAX_GRENADES, p.grenades + 1)

static func update_radar(state: Dictionary, next_wave: int, next_kind: String) -> void:
	var data: Dictionary = state.economy
	data.next_boss_wave = next_wave
	data.next_boss_kind = next_kind
	if project_complete(state, "radar"):
		data.radar_wave = next_wave
		data.radar_kind = next_kind

static func project_complete(state: Dictionary, id: String) -> bool:
	return int(state.get("economy", {}).get("projects", {}).get(id, 0)) >= PROJECTS[id].price

static func regen_limit(state: Dictionary) -> float:
	return 0.75 if project_complete(state, "infirmary") else 0.5

static func is_protected(state: Dictionary, pos: Vector2) -> bool:
	return state.get("economy", {}).get("bunker_until", 0.0) > state.time and Arena.BUNKER_SAFE.has_point(pos)

static func damage_multiplier(p: Dictionary) -> float:
	return 1.0 + 0.05 * p.get("weapon_prestige", 0)

static func train_charged(state: Dictionary) -> bool:
	var data: Dictionary = state.get("economy", {})
	return int(data.get("train_kills", 0)) >= int(data.get("train_goal", 50))

static func train_gate_open(state: Dictionary) -> bool:
	return int(state.get("economy", {}).get("train_funded", 0)) >= TRAIN_PRICE

static func escape_progress(state: Dictionary) -> float:
	if not state.get("escaped", false):
		return 0.0
	return clampf((state.time - state.economy.train_departure_at) / TRAIN_ESCAPE_DURATION, 0.0, 1.0)

static func train_displacement(state: Dictionary) -> float:
	return Arena.TRAIN_TRAVEL * pow(escape_progress(state), 1.75)

static func record_train_kill(sim, id: int, enemy: Dictionary) -> void:
	var state: Dictionary = sim.state
	if train_charged(state) or not Arena.room_is_open(Arena.BUNKER, state.opened):
		return
	if enemy.kind not in TRAIN_ZOMBIES or not Arena.TRAIN_CHAMBER.has_point(enemy.pos):
		return
	state.economy.train_kills += 1
	if train_charged(state):
		sim.events.append({"type": "train_charged", "pos": Arena.TRAIN_PANEL, "id": id})
		for teammate: int in state.players:
			sim._notice(teammate, "Train alimenté · Financez la porte du hangar")

static func step(sim, _dt: float) -> void:
	var state: Dictionary = sim.state
	var data: Dictionary = state.economy
	if state.time >= data.generator_until or state.time < data.generator_pulse:
		return
	data.generator_pulse = state.time + 0.65
	var passages := electrified_passages(state.opened)
	for eid: int in state.enemies.keys():
		var pos: Vector2 = state.enemies[eid].pos
		for passage: Rect2 in passages:
			if passage.has_point(pos):
				sim._damage_enemy(data.generator_owner, eid, GENERATOR_DAMAGE)
				break

static func electrified_passages(opened: Array) -> Array[Rect2]:
	var passages: Array[Rect2] = []
	for door: Dictionary in Arena.DOORS:
		if door.id in opened:
			passages.append(door.rect.grow(0.9))
	for link: Dictionary in Arena.LINKS:
		if Arena.link_is_open(link, opened):
			passages.append(link.rect.grow(0.9))
	return passages

static func _can_use(state: Dictionary, p: Dictionary, site: Vector2) -> bool:
	var delta: Vector2 = site - p.pos
	if delta.length_squared() > INTERACT_RANGE * INTERACT_RANGE:
		return false
	var solids := Arena.obstacles(state.opened, state.armory_pos, true, train_gate_open(state))
	return Arena.cast_obstacles(solids, p.pos, delta, 1.0) >= 1.0

static func _station(state: Dictionary, p: Dictionary) -> Dictionary:
	var sector := Arena.room_at(p.pos)
	if not Arena.room_is_open(sector, state.opened):
		return {}
	match sector:
		Arena.MARKET:
			for chest: Dictionary in CHESTS:
				if _can_use(state, p, chest.pos):
					return {"kind": "market", "item": chest}
			if _can_use(state, p, PRESTIGE_SITE):
				return {"kind": "prestige"}
		Arena.WORKSHOP:
			for id: String in PROJECTS:
				if _can_use(state, p, PROJECTS[id].pos):
					return {"kind": "project", "project": id}
		Arena.TRAIN_HANGAR:
			if _can_use(state, p, Arena.TRAIN_BOARD):
				return {"kind": "train_board"}
		Arena.BUNKER:
			if _can_use(state, p, Arena.TRAIN_PANEL):
				return {"kind": "train_gate"}
			if _can_use(state, p, BUNKER_SITE):
				return {"kind": "bunker"}
	return {}

static func prompt(state: Dictionary, p: Dictionary) -> String:
	return prompt_details(state,p).get("text","")

static func prompt_details(state: Dictionary, p: Dictionary) -> Dictionary:
	if not state.has("economy") or p.get("life","dead") != "alive":
		return {}
	var annex := Arena.weapon_annex_at(p.pos,state.opened)
	if annex > 0:
		if p.weapon_annexes.has(annex):
			return {"text": "Coffre d’armes déjà utilisé"}
		var stage: int = p.weapon_stage + 1
		if stage > Catalog.FINAL_WEAPON_STAGE:
			return {"text": "Arme au dernier palier"}
		var price := Catalog.weapon_cost(stage)
		var weapon: String = Catalog.weapon_spec(p.cls,stage).weapon
		return {"text": "Coffre d’armes · Palier %d · %d crédits" % [stage,price],
			"detail": weapon, "action": true, "price": price, "color": Loot.CHEST_COLOR}
	var station := _station(state,p)
	match station.get("kind",""):
		"market":
			if not state.economy.merchant_active:
				return {"text": "Marchand absent · Retour à la manche %d" % (state.wave + MERCHANT_INTERVAL - state.wave % MERCHANT_INTERVAL)}
			var rarity: Dictionary = Loot.RARITIES[station.item.rarity]
			return {"text": "Coffre %s · %d crédits" % [rarity.name,station.item.price],
				"action": true, "price": station.item.price, "color": rarity.color}
		"prestige":
			var level: int = p.weapon_prestige
			var available := level < PRESTIGE_PRICES.size() and _prestige_available(state,p)
			return {"text": _prestige_prompt(state,p), "action": available,
				"price": PRESTIGE_PRICES[level] if available else 0, "color": Loot.CHEST_COLOR}
		"train_gate", "train_board":
			return _train_prompt(state, station.kind == "train_board")
		"project":
			var id: String = station.project
			var project: Dictionary = PROJECTS[id]
			if project_complete(state,id):
				if id == "generator":
					return _activation_details(state,id,"Électrifier les passages")
				return {"text": "%s · %s" % [project.name,project.effect], "color": project.color}
			var funded: int = state.economy.projects.get(id,0)
			var payment := mini(CONTRIBUTION,project.price-funded)
			return {"text": "%s · %d / %d · Donner %d" % [project.name,funded,project.price,payment],
				"detail": project.effect, "action": true, "price": payment, "color": project.color,
				"funded": funded, "goal": project.price, "project": id}
		"bunker":
			if project_complete(state,"bunker"):
				return _activation_details(state,"bunker","Activer la protection du bunker")
			return {"text": "Bunker · À financer aux ateliers", "color": PROJECTS.bunker.color}
	return {}

static func _train_prompt(state: Dictionary, boarding: bool) -> Dictionary:
	var data: Dictionary = state.economy
	if not train_charged(state):
		return {"text": "Alimenter le train · %d / %d zombies" % [data.train_kills, data.train_goal],
			"detail": "Éliminez des zombies dans le bunker", "color": TRAIN_COLOR}
	if not train_gate_open(state):
		var payment := mini(CONTRIBUTION, TRAIN_PRICE - int(data.train_funded))
		return {"text": "Porte du hangar · %d / %d crédits" % [data.train_funded, TRAIN_PRICE],
			"detail": "Donner %d crédits" % payment, "action": not boarding, "price": payment,
			"color": TRAIN_COLOR, "funded": data.train_funded, "goal": TRAIN_PRICE}
	if boarding:
		return {"text": "Embarquer et évacuer l’escouade", "action": true, "color": TRAIN_COLOR}
	return {"text": "Porte ouverte · Embarquez à bord du train", "color": TRAIN_COLOR}

static func _activation_details(state: Dictionary, key: String, action: String) -> Dictionary:
	return {
		"text": _activation_prompt(state,key,action),
		"action": state.phase == "fight" and state.economy[key+"_wave"] != state.wave,
		"color": PROJECTS[key].color,
	}

static func _activation_prompt(state: Dictionary, key: String, action: String) -> String:
	var seconds: float = state.economy[key + "_until"] - state.time
	if seconds > 0.0:
		return "%s · %d s restantes" % [PROJECTS[key].name, ceili(seconds)]
	if state.economy[key + "_wave"] == state.wave:
		return "%s · Recharge à la prochaine manche" % PROJECTS[key].name
	if state.phase != "fight":
		return "%s · Disponible en combat" % PROJECTS[key].name
	return action

static func _prestige_available(state: Dictionary, p: Dictionary) -> bool:
	if state.opened.size() < Arena.DOORS.size() or p.weapon_stage != Catalog.FINAL_WEAPON_STAGE:
		return false
	for index in Catalog.UPGRADES.size():
		if Catalog.cost(index, p.up[index]) >= 0:
			return false
	return true

static func _prestige_prompt(state: Dictionary, p: Dictionary) -> String:
	var level: int = p.weapon_prestige
	if level >= PRESTIGE_PRICES.size():
		return "Prestige maximal · +25 % dégâts"
	if not _prestige_available(state, p):
		return "Prestige · Ouvrir les 4 portes et terminer les améliorations"
	return "Prestige %d · +%d %% dégâts · %d crédits" % [level + 1, (level + 1) * 5, PRESTIGE_PRICES[level]]

static func interact(sim, id: int) -> bool:
	var state: Dictionary = sim.state
	var p: Dictionary = state.players[id]
	var annex := Arena.weapon_annex_at(p.pos, state.opened)
	if annex > 0:
		sim._try_buy_weapon(id, annex)
		return true
	var station := _station(state, p)
	if station.is_empty():
		return false
	sim._soldiers[id].used = true
	match station.kind:
		"market":
			if not state.economy.merchant_active:
				sim._notice(id, prompt(state, p))
			elif _pay(sim, id, station.item.price):
				_buy_reward(sim, id, station.item.rarity, station.item.pos)
		"prestige":
			var level: int = p.weapon_prestige
			if level >= PRESTIGE_PRICES.size() or not _prestige_available(state, p):
				sim._notice(id, _prestige_prompt(state, p))
			elif _pay(sim, id, PRESTIGE_PRICES[level]):
				p.weapon_prestige += 1
				sim._notice(id, "Prestige %d · +%d %% dégâts" % [p.weapon_prestige, 5 * p.weapon_prestige])
		"train_gate":
			_fund_train_gate(sim, id)
		"train_board":
			_board_train(sim, id)
		"project":
			_contribute(sim, id, station.project)
		"bunker":
			_activate(sim, id, "bunker", BUNKER_DURATION)
	return true

static func _pay(sim, id: int, price: int) -> bool:
	var p: Dictionary = sim.state.players[id]
	if p.cash < price:
		sim._notice(id, "Il manque %d crédits" % (price - p.cash))
		return false
	p.cash -= price
	sim.events.append({"type": "economy_payment", "id": id, "cost": price})
	return true

static func _buy_reward(sim, id: int, rarity: String, pos: Vector2) -> void:
	var drop: int = sim._drop_chest(pos, false, "personal", rarity)
	sim._open_chest(id, drop, sim.state.drops[drop])

static func _fund_train_gate(sim, id: int) -> void:
	var state: Dictionary = sim.state
	if not train_charged(state) or train_gate_open(state):
		sim._notice(id, _train_prompt(state, false).text)
		return
	var payment := mini(CONTRIBUTION, TRAIN_PRICE - int(state.economy.train_funded))
	if not _pay(sim, id, payment):
		return
	state.economy.train_funded += payment
	if train_gate_open(state):
		sim._rebuild_geometry()
		sim.events.append({"type": "train_gate_open", "id": id, "pos": Arena.TRAIN_GATE.get_center()})
		for teammate: int in state.players:
			sim._notice(teammate, "Porte du hangar ouverte · Embarquez à bord du train")

static func _board_train(sim, id: int) -> void:
	var state: Dictionary = sim.state
	if not train_charged(state) or not train_gate_open(state):
		sim._notice(id, _train_prompt(state, true).text)
		return
	if state.escaped or state.phase == "over":
		return
	state.escaped = true
	state.phase = "escaping"
	state.economy.train_departure_at = state.time
	state.wendigo_active = false
	sim.events.append({"type": "train_departure", "id": id, "pos": Arena.TRAIN_BOARD})

static func _contribute(sim, id: int, key: String) -> void:
	var state: Dictionary = sim.state
	var project: Dictionary = PROJECTS[key]
	if project_complete(state, key):
		if key == "generator":
			_activate(sim, id, key, GENERATOR_DURATION)
		else:
			sim._notice(id, "%s · %s" % [project.name, project.effect])
		return
	var projects: Dictionary = state.economy.projects
	var available: int = project.price - projects.get(key, 0)
	var payment := mini(CONTRIBUTION, available)
	if not _pay(sim, id, payment):
		return
	projects[key] = project.price - available + payment
	if project_complete(state, key):
		if key == "radar":
			update_radar(state, state.economy.next_boss_wave, state.economy.next_boss_kind)
		for teammate: int in state.players:
			sim._notice(teammate, "%s terminé · %s" % [project.name, project.effect])

static func _activate(sim, id: int, key: String, duration: float) -> void:
	var state: Dictionary = sim.state
	if not project_complete(state, key):
		sim._notice(id, "%s · À financer aux ateliers" % PROJECTS[key].name)
		return
	if state.phase != "fight" or state.economy[key + "_wave"] == state.wave:
		sim._notice(id, _activation_prompt(state, key, ""))
		return
	state.economy[key + "_wave"] = state.wave
	state.economy[key + "_until"] = state.time + duration
	if key == "generator":
		state.economy.generator_owner = id
		state.economy.generator_pulse = state.time
	sim.events.append({"type": "economy_activate", "id": id, "project": key, "duration": duration})
	for teammate: int in state.players:
		sim._notice(teammate, "%s actif pendant %d s" % [PROJECTS[key].name, int(duration)])
