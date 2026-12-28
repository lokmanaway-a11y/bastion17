extends RefCounted

const Arena = preload("res://game/arena.gd")
const Catalog = preload("res://game/catalog.gd")
const Loot = preload("res://game/loot.gd")

const MERCHANT_INTERVAL := 5
const MERCHANT_SITE := Vector2(-13, -43)
const CHESTS := [
	{"rarity": "common", "price": 3000, "pos": Vector2(-20, -39)},
	{"rarity": "epic", "price": 8000, "pos": Vector2(-16, -39)},
	{"rarity": "legendary", "price": 20000, "pos": Vector2(-12, -39)},
	{"rarity": "cosmic", "price": 50000, "pos": Vector2(-8, -39)},
]
const PRESTIGE_SITE := Vector2(-3.7, -41)
const PRESTIGE_PRICES := [10000, 20000, 40000, 80000, 160000]
const CASINO_SITE := Vector2(46, -3)
const CASINO_COST := 5000
const CASINO_REFUND := 2500
const CASINO_JACKPOT := 100000
const CASINO_ODDS := {
	"empty": 30, "refund": 25, "common": 20, "epic": 15, "legendary": 7, "cosmic": 2, "jackpot": 1,
}
const PROJECTS := {
	"infirmary": {"name": "Infirmerie", "price": 30000, "pos": Vector2(2, 43), "color": Color("74f5a2"), "effect": "Régénération jusqu’à 75 %"},
	"factory": {"name": "Usine", "price": 45000, "pos": Vector2(6.5, 43), "color": Color("ffa86d"), "effect": "Une grenade toutes les 3 manches"},
	"generator": {"name": "Générateur", "price": 60000, "pos": Vector2(11, 43), "color": Color("77d8ff"), "effect": "Électrifie les passages pendant 10 s"},
	"radar": {"name": "Radar", "price": 80000, "pos": Vector2(15.5, 43), "color": Color("9fe4de"), "effect": "Annonce le prochain boss"},
	"bunker": {"name": "Bunker", "price": 100000, "pos": Vector2(20, 43), "color": Color("c4f98b"), "effect": "Abri sûr pendant 15 s"},
}
const BUNKER_SITE := Vector2(27.5, 39.5)
const CONTRIBUTION := 1000
const BUNKER_DURATION := 15.0
const GENERATOR_DURATION := 10.0
const GENERATOR_DAMAGE := 100
const INTERACT_RANGE := 2.2

static func start(state: Dictionary) -> void:
	state.economy = {
		"merchant_active": false, "projects": {}, "radar_wave": 0, "radar_kind": "",
		"next_boss_wave": 0, "next_boss_kind": "", "bunker_until": 0.0, "bunker_wave": 0,
		"generator_until": 0.0, "generator_wave": 0, "generator_pulse": 0.0, "generator_owner": 0,
		"casino_at": -10.0, "casino_result": "",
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

static func casino_result(roll: int) -> String:
	for result: String in CASINO_ODDS:
		roll -= CASINO_ODDS[result]
		if roll <= 0:
			return result
	return "empty"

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
	var solids := Arena.obstacles(state.opened, state.armory_pos)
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
		Arena.CASINO:
			if _can_use(state, p, CASINO_SITE):
				return {"kind": "casino"}
		Arena.WORKSHOP:
			for id: String in PROJECTS:
				if _can_use(state, p, PROJECTS[id].pos):
					return {"kind": "project", "project": id}
		Arena.BUNKER:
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
		"casino":
			return {"text": "Roulette · Miser %d crédits" % CASINO_COST,
				"action": true, "price": CASINO_COST, "color": Arena.ROOMS[Arena.CASINO].tint}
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
		"casino":
			if _pay(sim, id, CASINO_COST):
				_play_casino(sim, id)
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

static func _play_casino(sim, id: int) -> void:
	var state: Dictionary = sim.state
	var result := casino_result(sim._rng.randi_range(1, 100))
	state.economy.casino_at = state.time
	state.economy.casino_result = result
	match result:
		"empty":
			sim._notice(id, "Roulette · Aucun gain")
		"refund", "jackpot":
			var gain := CASINO_REFUND if result == "refund" else CASINO_JACKPOT
			state.players[id].cash += gain
			sim._notice(id, "Roulette · %s+%d crédits" % ["Jackpot ! " if result == "jackpot" else "", gain])
		_:
			_buy_reward(sim, id, result, CASINO_SITE)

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
