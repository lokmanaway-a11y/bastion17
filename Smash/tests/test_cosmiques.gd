extends SceneTree

const Cosmiques = preload("res://game/cosmiques.gd")
const Simulation = preload("res://game/simulation.gd")

var failures := 0

func _initialize() -> void:
	var sim := Simulation.new()
	sim.start({1: {"name": "Ada", "cls": 0}, 2: {"name": "Max", "cls": 0}, 3: {"name": "Noé", "cls": 0}})
	var player: Dictionary = sim.state.players[1]
	var ally: Dictionary = sim.state.players[2]
	var distant: Dictionary = sim.state.players[3]
	Cosmiques.reset(player)
	player.pos = Vector2.ZERO
	player.hp = 5
	player.perks = {}
	for perk: String in Cosmiques.COOLDOWNS:
		player.perks[perk] = 1
	ally.pos = Vector2(0, 1)
	ally.hp = 10
	distant.pos = Vector2(0, 6)
	distant.hp = 10
	_simulate_actives(sim, player, ally, distant)
	print("Capacités cosmiques — %d échecs." % failures)
	quit(1 if failures else 0)

func _simulate_actives(sim: Simulation, player: Dictionary, ally: Dictionary, distant: Dictionary) -> void:
	var zombie := _enemy(sim, "zombie", Vector2(-1, 0))
	var boss := _enemy(sim, "wendigo", Vector2(1, 0))
	Cosmiques.acquire(player, "gravity_pulse")
	Cosmiques.activate(sim, 1)
	_expect(zombie.pos.x < -1.0 and boss.pos == Vector2(1, 0) and player.active_cd == 25.0, "Impulsion limitée aux zombies, recharge de 25 secondes")
	Cosmiques.cycle(player)
	Cosmiques.activate(sim, 1)
	var decoy: Dictionary = sim.state.throwables.values().front()
	_expect(decoy.armed and decoy.cosmic and decoy.ttl == 4.0 and player.active_cd == 35.0, "Leurre opérationnel pendant 4 secondes")
	sim._step_throwables(4.0)
	_expect(sim.state.throwables.is_empty(), "Le leurre disparaît")
	Cosmiques.cycle(player)
	Cosmiques.activate(sim, 1)
	_expect(Cosmiques.phase(player) and player.active_cd == 30.0, "Phase et recharge de 30 secondes")
	Cosmiques.cycle(player)
	_expect(player.active_perk == "spectral_phase", "L'effet personnel reste le seul équipé pendant son exécution")
	Cosmiques.step_player(player, 2.0)
	_expect(not Cosmiques.phase(player), "La phase expire après 2 secondes")
	Cosmiques.cycle(player)
	Cosmiques.activate(sim, 1)
	_expect(player.active_cd == 60.0, "La balise se recharge en 60 secondes")
	Cosmiques.step_world(sim, 5.5)
	_expect(player.hp == 30 and ally.hp == 35 and distant.hp == 10, "La balise soigne les soldats proches de 5 PV par seconde")
	Cosmiques.step_world(sim, 0.5)
	_expect(ally.hp == 40 and sim.state.beacons.is_empty(), "La balise expire après sa sixième impulsion")
	Cosmiques.cycle(player)
	Cosmiques.activate(sim, 1)
	_expect(Cosmiques.overcharge(player) and player.active_cd == 45.0, "La surcharge se recharge en 45 secondes")
	Cosmiques.step_player(player, 5.0)
	_expect(not Cosmiques.overcharge(player), "La surcharge expire après 5 secondes")
	Cosmiques.cycle(player)
	Cosmiques.activate(sim, 1)
	_expect(Cosmiques.slow_factor(zombie, 3.9) == 0.5 and Cosmiques.slow_factor(boss, 3.9) == 1.0 and player.active_cd == 40.0,
		"L'onde ralentit de moitié les zombies, les boss restent immunisés")
	_expect(Cosmiques.slow_factor(zombie, 4.0) == 1.0, "L'onde expire après 4 secondes")
	player.roll_unlocked = true
	Cosmiques.cycle(player)
	_expect(player.active_perk == "roll", "La roulade fait partie des actifs équipables")
	Cosmiques.cycle(player)
	_expect(player.active_perk == "gravity_pulse" and player.active_cd == 18.0, "Les recharges persistent après un changement de capacité")
	Cosmiques.reset(player)
	_expect(player.active_perk.is_empty() and player.active_cooldowns.is_empty(), "La réinitialisation efface les actifs cosmiques")

func _enemy(sim: Simulation, kind: String, pos: Vector2) -> Dictionary:
	sim._spawn(kind, sim._living())
	var enemy: Dictionary = sim.state.enemies[sim._serial]
	enemy.pos = pos
	return enemy

func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)
