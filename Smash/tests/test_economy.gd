extends SceneTree

const Arena = preload("res://game/arena.gd")
const Catalog = preload("res://game/catalog.gd")
const Economy = preload("res://game/economy.gd")
const Simulation = preload("res://game/simulation.gd")

var _checks := 0
var _failures := 0

func _initialize() -> void:
	_test_market_and_prestige()
	_test_train()
	_test_projects()
	print("Économie du bastion — %d contrôles, %d échecs." % [_checks, _failures])
	quit(int(_failures > 0))

func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)

func _simulation() -> Simulation:
	var sim := Simulation.new()
	sim._rng.seed = 987
	sim.start({1: {"name": "Ada", "cls": 0}, 2: {"name": "Mina", "cls": 3}})
	sim.state.opened = [1, 2, 3, 4]
	sim._rebuild_geometry()
	return sim

func _interact(sim: Simulation, id: int, pos: Vector2) -> void:
	sim.state.players[id].pos = pos
	sim._soldiers[id].used = false
	sim._interact({id: {"action": true}})

func _test_market_and_prestige() -> void:
	var sim := _simulation()
	var state := sim.state
	var p: Dictionary = state.players[1]
	p.cash = 1000000
	var first_order: Dictionary = Economy.CHESTS[0]
	var initial: int = p.cash
	_interact(sim, 1, first_order.pos)
	_expect(p.cash == initial, "Le marchand absent ne débite rien")
	state.wave = 4
	sim._prepare_wave()
	_expect(state.economy.merchant_active, "Le marchand arrive à la manche cinq")
	for order: Dictionary in Economy.CHESTS:
		initial = p.cash
		_interact(sim, 1, order.pos)
		var loot: Dictionary = sim.events.back()
		_expect(p.cash == initial - order.price and loot.type == "loot" and loot.rarity == order.rarity,
			"Le coffre %s respecte son prix et sa rareté" % order.rarity)
		_expect(loot.scope == "personal" and loot.recipients == [1], "Le coffre acheté revient à son acheteur")
	sim._prepare_wave()
	_expect(not state.economy.merchant_active, "Le marchand repart à la manche six")
	initial = p.cash
	_interact(sim, 1, Economy.PRESTIGE_SITE)
	_expect(p.weapon_prestige == 0 and p.cash == initial, "Le prestige exige les améliorations maximales")
	for annex in [4, 1, 3, 2]:
		var stage: int = p.weapon_stage + 1
		initial = p.cash
		_interact(sim, 1, Arena.WEAPON_SITES[annex])
		_expect(p.weapon_annexes.has(annex) and p.weapon_stage == stage and p.cash == initial - Catalog.weapon_cost(stage),
			"Le coffre de l’annexe %d accorde le palier suivant" % annex)
		initial = p.cash
		_interact(sim, 1, Arena.WEAPON_SITES[annex])
		_expect(p.weapon_stage == stage and p.cash == initial, "Ce coffre n’accorde qu’un palier par joueur")
	for index in Catalog.UPGRADES.size():
		p.up[index] = Catalog.LEGS_MAX_LEVEL if index == Catalog.ARMORY_LEGS else Catalog.MAX_LEVEL
	state.opened.pop_back()
	initial = p.cash
	_interact(sim, 1, Economy.PRESTIGE_SITE)
	_expect(p.weapon_prestige == 0 and p.cash == initial, "Le prestige exige les quatre portes")
	state.opened.append(4)
	for step in Economy.PRESTIGE_PRICES.size():
		initial = p.cash
		_interact(sim, 1, Economy.PRESTIGE_SITE)
		_expect(p.weapon_prestige == step + 1 and p.cash == initial - Economy.PRESTIGE_PRICES[step]
			and is_equal_approx(Economy.damage_multiplier(p), 1.0 + 0.05 * (step + 1)),
			"Le prestige %d facture son prix et porte le bonus de dégâts à %d %%" % [step + 1, 5 * (step + 1)])
	initial = p.cash
	_interact(sim, 1, Economy.PRESTIGE_SITE)
	_expect(p.cash == initial and p.weapon_prestige == 5, "Le prestige s’arrête au cinquième palier")

func _test_train() -> void:
	var sim := _simulation()
	var state := sim.state
	var p: Dictionary = state.players[1]
	var q: Dictionary = state.players[2]
	var bunker_spawn := Vector2(30, 35.6)
	var goal: int = state.economy.train_goal
	_expect(goal == 70, "Deux soldats doivent charger le train avec 70 zombies")
	var solo := Simulation.new()
	solo.start({1: {"name": "Ada", "cls": 0}})
	_expect(solo.state.economy.train_goal == 50, "Le seuil en solo est de 50 zombies")
	sim._spawn("zombie", [p, q], Vector2.ZERO)
	sim._damage_enemy(1, sim._serial, 100000)
	sim._spawn("dog", [p, q], bunker_spawn)
	sim._damage_enemy(2, sim._serial, 100000)
	_expect(state.economy.train_kills == 0, "Les chiens et les morts hors du bunker n’alimentent pas le train")
	p.cash = 30000
	q.cash = 30000
	_interact(sim, 1, Arena.TRAIN_PANEL)
	_interact(sim, 1, Arena.TRAIN_BOARD)
	_expect(p.cash == 30000 and not state.escaped and state.economy.train_funded == 0,
		"Le train doit être chargé avant paiement ou départ")
	for index in goal:
		sim._spawn("runner" if index % 2 == 0 else "zombie", [p, q], bunker_spawn)
		sim._damage_enemy(1 + index % 2, sim._serial, 100000)
	_expect(Economy.train_charged(state) and state.economy.train_kills == goal
		and sim.events.any(func(event: Dictionary): return event.type == "train_charged"),
		"Les éliminations des deux joueurs alimentent la même jauge")
	_interact(sim, 2, Arena.TRAIN_BOARD)
	_expect(not state.escaped, "L’embarquement attend l’ouverture de la porte")
	var before: int = p.cash + q.cash
	for index in 29:
		_interact(sim, 1 + index % 2, Arena.TRAIN_PANEL)
	var gate := Arena.TRAIN_GATE.get_center()
	_expect(not Economy.train_gate_open(state) and sim._cast(gate - Vector2(2, 0), Vector2(4, 0), 1.0) < 1.0,
		"Le sas reste solide tant que son financement est incomplet")
	_interact(sim, 2, Arena.TRAIN_PANEL)
	_expect(Economy.train_gate_open(state) and p.cash + q.cash == before - 30000
		and sim._cast(gate - Vector2(2, 0), Vector2(4, 0), 1.0) == 1.0,
		"Trente versements collectifs de 1 000 crédits ouvrent le passage")
	before = p.cash + q.cash
	_interact(sim, 1, Arena.TRAIN_PANEL)
	_expect(p.cash + q.cash == before, "La porte ouverte ne prélève plus de crédits")
	q.pos = Vector2.ZERO
	state.phase = "fight"
	_interact(sim, 1, Arena.TRAIN_BOARD)
	_expect(state.phase == "escaping" and state.escaped and sim.events.back().type == "train_departure",
		"L’embarquement lance le départ synchronisé de l’escouade")
	sim.step(Economy.TRAIN_ESCAPE_DURATION * .5, {})
	_expect(state.phase == "escaping" and Economy.train_displacement(state) > 0.0, "Le train avance pendant le départ")
	sim.step(Economy.TRAIN_ESCAPE_DURATION * .5, {})
	_expect(state.phase == "over" and state.escaped and state.players.size() == 2, "La partie s’achève sur une victoire commune")

func _test_projects() -> void:
	var sim := _simulation()
	var state := sim.state
	var p: Dictionary = state.players[1]
	var q: Dictionary = state.players[2]
	p.cash = 170000
	q.cash = 170000
	for key: String in Economy.PROJECTS:
		var project: Dictionary = Economy.PROJECTS[key]
		var before: int = p.cash + q.cash
		for index in project.price / Economy.CONTRIBUTION:
			_interact(sim, 1 + index % 2, project.pos)
		_expect(p.cash + q.cash == before - project.price and Economy.project_complete(state, key),
			"Deux joueurs financent %s par versements de 1 000" % key)
		before = p.cash + q.cash
		_interact(sim, 2, project.pos)
		_expect(p.cash + q.cash == before, "Projet terminé sans débit supplémentaire")
	p.hp = 60
	p.regen_delay = 0.0
	sim._regenerate(p, sim._soldiers[1], 10.0)
	_expect(p.hp == floori(p.max_hp * .75), "L’infirmerie relève le plafond à 75 %")
	p.grenades = 0
	state.wave = 2
	sim._prepare_wave()
	_expect(p.grenades == 1, "L’usine livre une grenade à la manche trois")
	var prediction: String = state.economy.radar_kind
	var announced: int = state.economy.radar_wave
	while state.wave < announced:
		sim._prepare_wave()
	_expect(not prediction.is_empty() and state.boss_kind == prediction and state.wave == announced,
		"Le radar annonce le type et la manche du prochain boss réel")
	state.phase = "fight"
	_interact(sim, 1, Economy.PROJECTS.generator.pos)
	_expect(state.economy.generator_until == state.time + Economy.GENERATOR_DURATION,
		"Le générateur peut électrifier les passages en combat")
	sim._spawn("boss", [p, q])
	var eid: int = sim._serial
	var enemy: Dictionary = state.enemies[eid]
	enemy.pos = Arena.DOORS[0].rect.get_center()
	var hp_before: int = enemy.hp
	Economy.step(sim, .1)
	_expect(enemy.hp == hp_before - Economy.GENERATOR_DAMAGE, "Un ennemi dans le passage subit la décharge")
	Economy.step(sim, .1)
	_expect(enemy.hp == hp_before - Economy.GENERATOR_DAMAGE, "La décharge a un intervalle entre impulsions")
	_interact(sim, 1, Economy.BUNKER_SITE)
	var until: float = state.economy.bunker_until
	_expect(until == state.time + 15.0 and Economy.is_protected(state, p.pos), "Le bunker protège pendant quinze secondes")
	state.time += 2.0
	_interact(sim, 1, Economy.BUNKER_SITE)
	_expect(state.economy.bunker_until == until, "Le bunker n’est activable qu’une fois par manche")
	var player_hp: int = p.hp
	sim._hurt(p, 40)
	_expect(p.hp == player_hp, "La protection annule les dégâts dans l’abri")
	state.time = until
	sim._hurt(p, 40)
	_expect(p.hp < player_hp, "Le bunker cesse de protéger après quinze secondes")
