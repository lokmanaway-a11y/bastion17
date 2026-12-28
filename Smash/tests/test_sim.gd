extends SceneTree

# godot --headless --path . --script res://tests/test_sim.gd
const Simulation = preload("res://game/simulation.gd")
const Catalog = preload("res://game/catalog.gd")
const Arena = preload("res://game/arena.gd")
const Loot = preload("res://game/loot.gd")
const DT := 1.0 / 60.0
const SQUAD := {1: {"name": "Ada", "cls": 0}, 19: {"name": "Max", "cls": 4}}
var checks := 0
var failures := 0

func _initialize() -> void:
	_test_schedule()
	_test_weapons()
	_test_progression()
	_test_perks()
	_test_routes()
	_test_team()
	_test_bleedout()
	_test_chests()
	_test_expedition_chests()
	_test_cosmic()
	_test_shot_cap_damage()
	_test_armory_regen()
	_test_fury()
	_test_knife()
	_test_throwables()
	_test_bosses()
	_test_raclure()
	_test_enemy_variants()
	_test_special_horde()
	_test_roll()
	_test_elites()
	_test_round()
	print("Simulation — %d contrôles, %d échecs." % [checks, failures])
	quit(1 if failures else 0)

func _expect(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)

func _sim(cls := 0) -> Simulation:
	var sim := Simulation.new()
	sim._rng.seed = 13
	sim.start({1: {"name": "Ada", "cls": cls}})
	return sim

func _test_schedule() -> void:
	var sim := _sim()
	var last_boss := 0
	var last_dogs := 0
	var last_elite_boss := 0
	var bosses := 0
	var boss_order: Array = []
	for wave in range(1, 200):
		_expect(sim.state.wave == wave and sim.state.phase == "break", "Préparation")
		_expect(is_equal_approx(sim.state.timer, lerpf(5.0, 8.0, clampf(float(wave - 1) / 9.0, 0.0, 1.0))), "Pause progressive de cinq à huit secondes")
		if sim.state.boss:
			_expect(wave - last_boss in [4, 5, 6], "Intervalle de boss")
			last_boss = wave
			bosses += 1
			if not sim.state.elite:
				boss_order.append(sim.state.boss_kind)
		if sim.state.elite:
			_expect(sim.state.boss and sim._pending.count("elite") == 3 and not sim._pending.has("boss"),
				"Escouade rare remplace un boss")
			_expect(bosses - last_elite_boss in [3, 4, 5], "Rencontre militaire espacée")
			last_elite_boss = bosses
		if sim.state.dogs:
			_expect(wave - last_dogs >= 2 and sim._next_dogs - wave in range(2, 9), "Intervalle de meutes")
			var count: int = sim._pending.size() - sim._pending.count(sim.state.boss_kind) - sim._pending.count("draugr") - sim._pending.count("white_lady")
			var expected := 0 if sim.state.boss_kind == "symbiote" else count
			_expect(sim._pending.count("dog") == expected, "Le Symbiote dispose de zombies à absorber")
			last_dogs = wave
		if sim.state.boss_kind == "wendigo":
			_expect(sim._pending == ["wendigo"] and not sim.state.dogs, "Le Wendigo constitue à lui seul sa manche")
		sim._prepare_wave()
	_expect(last_boss >= 194 and last_dogs >= 192, "Les manches spéciales se poursuivent")
	_expect(Simulation.LARGE_ENEMIES.all(func(kind): return boss_order.slice(0, 4).has(kind)),
		"Rotation de quatre boss distincts dès le premier cycle")
	var varied := false
	for i in range(4, boss_order.size() - 3, 4):
		var rotation := boss_order.slice(i, i + 4)
		_expect(Simulation.LARGE_ENEMIES.all(func(kind): return rotation.has(kind))
			and boss_order[i - 1] != rotation[0], "Les quatre grands boss reviennent, sans répétition immédiate")
		varied = varied or rotation != boss_order.slice(0, 4)
	_expect(varied and last_elite_boss > 10, "L'ordre des grands boss varie et les militaires reviennent")
	var first_cycles := {}
	for seed_value in [13, 17, 26, 42]:
		sim._rng.seed = seed_value
		sim.start({1: {"name": "Ada", "cls": 0}})
		var cycle: Array = sim._large_bosses.duplicate()
		first_cycles[str(cycle)] = true
		_expect(sim.state.economy.next_boss_kind == cycle.front(),
			"Le premier boss annoncé correspond au cycle mélangé")
	_expect(first_cycles.size() > 1, "Le premier cycle varie entre deux parties")

func _test_weapons() -> void:
	var pistols := ["M9", "Glock 18", "Revolver", "G18C", "Desert Eagle", "FN Five-seveN"]
	for cls in Catalog.CLASSES.size():
		var sim := _sim(cls)
		var p: Dictionary = sim.state.players[1]
		var spec := Catalog.weapon_spec(cls, 0)
		_expect(p.weapon_stage == 0 and p.weapon_name == pistols[cls], "Pistolet initial de chaque classe")
		var inputs := {1: {"aim": Vector2.RIGHT, "fire": true}}
		sim.step(DT, inputs)
		_expect(p.mag == spec.mag, "Aucune munition dépensée en préparation")
		sim.state.timer = 0.0
		inputs[1].fire = false
		sim.step(DT, inputs)
		sim.state.freeze = 20.0
		sim._spawn_timer = 20.0
		for i in 30:
			sim.step(DT, inputs)
		_expect(p.mag == spec.mag and sim.events.is_empty(), "La visée seule ne tire pas " + spec.weapon)
		inputs[1].fire = true
		for i in 30:
			sim.step(DT, inputs)
		_expect(p.mag == spec.mag - (1 + floori(29.0 * spec.rpm / 3600.0)), "Cadence " + spec.weapon)
		_expect(not sim.events.is_empty() and sim.events.front().ends.size() == spec.pellets, "Projectiles " + spec.weapon)
		inputs[1].fire = false
		var remaining: int = p.mag
		for i in 60:
			sim.step(DT, inputs)
		_expect(p.mag == remaining, "Relâcher le clic arrête le tir " + spec.weapon)
		inputs[1].fire = true
		p.mag = 1
		for i in 60:
			sim.step(DT, inputs)
			if p.mag == 0:
				break
		_expect(p.mag == 0 and is_equal_approx(p.reload, spec.reload * 0.6), "Recharge automatique 40 % plus courte")
		for i in ceili(spec.reload * 0.6 * 60) + 1:
			sim.step(DT, {})
		_expect(p.mag == spec.mag and p.reload == 0.0, "Fin de recharge")
		var names := [p.weapon_name]
		p.cash = 10000
		p.pos = Arena.WEAPON_SITES[0]
		sim._interact({1: {"action": true}})
		_expect(p.weapon_stage == 0 and p.cash == 10000, "Le vendeur exige une porte ouverte")
		for stage in range(1, Catalog.FINAL_WEAPON_STAGE + 1):
			sim.state.opened.append(stage)
			sim._prepare_wave()
			_expect(p.weapon_stage == stage - 1, "Les manches et les portes ne changent pas le palier acheté")
			p.pos = Arena.WEAPON_SITES[stage]
			var cash_before: int = p.cash
			sim._step_player(1, {}, DT)
			sim._interact({1: {"action": true}})
			var weapon := Catalog.weapon_spec(cls, stage)
			_expect(p.weapon_stage == stage and p.weapon_name == weapon.weapon and not names.has(weapon.weapon),
				"Arme distincte achetée au palier %d" % stage)
			_expect(p.cash == cash_before - Catalog.weapon_cost(stage), "Prix de la nouvelle arme")
			sim._step_player(1, {}, DT)
			sim._interact({1: {"action": true}})
			_expect(p.weapon_stage == stage and p.cash == cash_before - Catalog.weapon_cost(stage), "Un achat par annexe et par joueur")
			names.append(p.weapon_name)
			var reload_perk := 0.75 if stage >= 2 else 1.0
			_expect(p.mag == weapon.mag and is_equal_approx(p.reload_time, weapon.reload * Catalog.RELOAD_FACTOR * reload_perk),
				"Chargeur et rechargement du palier %d" % stage)
			sim.events.clear()
			sim.state.phase = "fight"
			sim._step_player(1, {"aim": Vector2.RIGHT, "fire": true}, DT)
			_expect(sim.events.front().weapon_stage == stage and sim.events.front().ends.size() == weapon.pellets
				and is_equal_approx(sim._soldiers[1].cooldown, 60.0 / (weapon.rpm * 1.15)), "Tir du palier %d" % stage)
	# M82 traversant 4 cibles, puis une cinquième avec l'amélioration.
	var sim := _sim(4)
	for i in 5:
		sim._spawn("zombie", sim._living())
		sim.state.enemies[sim._serial].pos = Vector2(2 + 2 * i, 0)
	var sniper: Dictionary = sim.state.players[1]
	sniper.aim = Vector2.RIGHT
	sim._fire(1, sniper, Catalog.CLASSES[4])
	_expect(sniper.kills == 4 and sniper.cash == 152 and sim.state.enemies.size() == 1, "Tir perforant")
	sniper.cash = 1000
	sniper.pos = sim.state.armory_pos
	sim._try_upgrade(1, 2)
	sniper.pos = Vector2.ZERO
	for i in 4:
		sim._spawn("zombie", sim._living())
		sim.state.enemies[sim._serial].pos = Vector2(2 + 2 * i, 0)
	sim._fire(1, sniper, Catalog.CLASSES[4])
	_expect(sniper.kills == 9, "Amélioration perforation")

func _test_progression() -> void:
	var sim := _sim()
	var p: Dictionary = sim.state.players[1]
	sim.step(DT, {1: {"upgrade": 0}})
	_expect(p.up[0] == 0 and p.cash == 0, "Crédits insuffisants")
	p.cash = 50000
	p.pos = Vector2.ZERO
	sim.step(DT, {1: {"move": Vector2.RIGHT}})
	var base_speed: float = p.pos.x / DT
	sim._try_upgrade(1, 0)
	_expect(p.up[0] == 0 and p.cash == 50000, "Les améliorations de base exigent l’armurerie")
	p.pos = sim.state.armory_pos
	sim._try_upgrade(1, 0)
	p.pos = Vector2.ZERO
	sim.step(DT, {1: {"move": Vector2.RIGHT}})
	_expect(is_equal_approx(p.pos.x / DT, base_speed * 1.08), "La touche 1 augmente la vitesse")
	p.up[0] = 0
	p.pos = sim.state.armory_pos
	for index in Catalog.UPGRADES.size():
		p.cash = 50000
		for level in (Catalog.LEGS_MAX_LEVEL if index == Catalog.ARMORY_LEGS else Catalog.MAX_LEVEL):
			var before: int = p.cash
			sim.step(DT, {1: {"upgrade": index}})
			_expect(p.up[index] == level + 1 and p.cash == before - Catalog.cost(index, level), "Prix et niveaux")
		var at_max: int = p.cash
		sim.step(DT, {1: {"upgrade": index}})
		_expect(p.cash == at_max, "Plafond d'amélioration")
	p.cash = 750
	p.pos = Vector2(14.5, 0)
	var movement := {1: {"move": Vector2.RIGHT}}
	for i in 20:
		sim.step(DT, movement)
	_expect(p.pos.x < 15.5 and sim._cast(p.pos, Vector2.RIGHT, 10.0) < 1.0, "Porte bloquante")
	movement[1].action = true
	for i in 30:
		sim.step(DT, movement)
	_expect(p.pos.x > 17 and p.cash == 0 and sim.state.opened == [2], "Achat unique et traversée")
	p.hp = 1
	for kind in Catalog.BONUSES:
		sim.state.drops[501] = {"kind": kind, "pos": p.pos, "ttl": 1.0}
		sim.step(DT, {})
		_expect(not sim.state.drops.has(501), "Bonus " + kind)
	_expect(p.hp == 36 and p.shield > 0 and p.cash_buff > 0 and p.fury > 0 and sim.state.freeze > 0, "Le soin apporte 35 PV et les autres effets s'activent")

func _test_perks() -> void:
	var sim := _sim()
	sim.start(SQUAD)
	var p: Dictionary = sim.state.players[1]
	p.cash = 5000
	for door in Arena.DOORS:
		p.pos = door.rect.get_center().move_toward(Vector2.ZERO, 1.5)
		sim._try_door(1)
		_expect(door.id in sim.state.opened, "Sas " + door.name)
	# All benefits apply to a teammate who paid nothing.
	var q: Dictionary = sim.state.players[19]
	var spec := Catalog.weapon_spec(q.cls, q.weapon_stage)
	sim._prepare_wave()
	_expect(q.cash == 150, "Prime du Terminal")
	sim.state.phase = "fight"
	sim._spawn("boss", sim._living())
	var boss: Dictionary = sim.state.enemies[sim._serial]
	boss.pos = q.pos + Vector2(3, 0)
	q.mag = 1
	sim._step_player(19, {"aim": Vector2.RIGHT, "fire": true}, DT)
	_expect(boss.max_hp - boss.hp == roundi(spec.damage * 1.15), "Dégâts du Dépôt")
	_expect(is_equal_approx(sim._soldiers[19].cooldown, 60.0 / (spec.rpm * 1.15)), "Cadence de la Centrale")
	_expect(is_equal_approx(q.reload, spec.reload * 0.6 * 0.75), "Recharge du Hangar")
	q.mag = 4
	q.reload = 0.0
	sim._step_player(19, {"reload": true}, DT)
	_expect(is_equal_approx(q.reload, spec.reload * 0.6 * 0.75), "Recharge manuelle du Hangar")

func _test_routes() -> void:
	var sim := _sim()
	sim.state.opened = [1, 2, 3, 4]
	sim._rebuild_geometry()
	var target: Dictionary = sim.state.players[1]
	target.shield = 60.0
	for kind in ["dog", "boss"]:
		for spawn in Arena.SPAWNS:
			sim._spawn(kind, [target])
			var enemy: Dictionary = sim.state.enemies[sim._serial]
			enemy.pos = spawn.pos
			var ai: Dictionary = sim._brains[sim._serial]
			for i in 420:
				sim._hunt(enemy, ai, target, [target], enemy.pos.length(), Vector2.ZERO, 1.0 / 15)
				if ai.attack > 0 or enemy.windup > 0:
					break
			_expect(ai.attack > 0 or enemy.windup > 0, "Trajet %s depuis %s" % [kind, spawn.pos])
			sim.state.enemies.clear()
			sim._brains.clear()

func _test_team() -> void:
	var sim := _sim()
	sim.start(SQUAD)
	var p: Dictionary = sim.state.players[1]
	var q: Dictionary = sim.state.players[19]
	sim.state.timer = 25.0
	q.up = [1, 2, 0, 0, 0, 0, 0]
	q.rear_shot = true
	sim._hurt(q, 200)
	for i in 60:
		sim.step(DT, {})
	_expect(q.life == "down" and q.revive == 0.0 and is_equal_approx(q.bleedout, 44.0), "La proximité seule ne réanime pas")
	var action := {1: {"action": true}}
	var remaining: float = q.bleedout
	for i in 120:
		sim.step(DT, action)
	_expect(q.reviver == 1 and p.reviving == 19 and is_equal_approx(q.revive, 2.0 / 7.0), "E maintenu réanime")
	_expect(q.bleedout == remaining, "Chronomètre gelé pendant le soin")
	sim.step(DT, {})
	_expect(q.revive == 0.0 and q.reviver == 0 and q.bleedout < remaining, "Interrompre E relance le décompte")
	sim._prepare_wave()
	_expect(q.life == "down" and q.hp == 0, "Transition sans réanimation automatique")
	sim.state.timer = 25.0
	for i in 419:
		sim.step(DT, action)
	_expect(q.life == "down", "La réanimation demande sept secondes")
	sim.step(DT, action)
	_expect(q.hp == 50 and q.shield > 0 and q.up == [1, 2, 0, 0, 0, 0, 0] and q.rear_shot, "Réanimation conserve la progression")
	_expect(sim.events.back().type == "revive" and sim.events.back().by == 1, "Événement de réanimation")
	sim._spawn("boss", sim._living())
	var boss: Dictionary = sim.state.enemies[sim._serial]
	boss.pos = Vector2(0, -1.5)
	sim._step_enemies(sim._living(), DT)
	_expect(boss.windup == 1.2 and p.hp == 110, "Annonce de l'attaque de zone")
	for i in 73:
		sim._step_enemies(sim._living(), DT)
	_expect(p.hp < 110 and q.hp == 50, "Attaque et bouclier")
	sim._hurt(p, 200)
	_expect(p.hp > 0, "Brève protection après dégâts")
	p.hurt = 0.0
	sim._hurt(p, 200)
	sim.remove_player(19)
	_expect(sim.state.phase == "over", "Déconnexion du dernier joueur debout")
	sim.start(SQUAD)
	_expect(sim.state.wave == 1 and sim.state.enemies.is_empty() and sim.events.is_empty(), "Nouvelle partie")

func _test_bleedout() -> void:
	var sim := _sim()
	sim.start(SQUAD)
	sim.state.timer = 100.0
	var p: Dictionary = sim.state.players[1]
	var q: Dictionary = sim.state.players[19]
	p.pos = Vector2(14.9, 0)
	q.pos = Vector2(16.7, 0)
	q.cls = 5
	q.cash = 650
	q.kills = 8
	q.up = [4, 3, 2, 1, 1, 1, 1]
	q.damage_up = 3
	q.minimap = true
	q.double_shot = true
	q.rear_shot = true
	q.fury = 10.0
	q.cash_buff = 15.0
	q.hp = Catalog.CLASSES[5].hp
	sim._apply_chest_reward(q, "cosmic", "roll")
	sim._apply_chest_reward(q, "cosmic", "cosmic_weapon")
	sim._hurt(q, 200)
	for i in 2699:
		sim.step(DT, {1: {"action": true}})
	_expect(q.life == "down" and q.revive == 0.0 and q.bleedout > 0.0, "Un mur bloque la réanimation durant 45 s")
	sim.step(DT, {1: {"action": true}})
	_expect(q.life == "dead" and q.hp == 0 and q.bleedout == 0.0, "Mort au bout de 45 s")
	_expect(q.up == [0, 0, 0, 0, 0, 0, 0] and q.damage_up == 0 and not q.cosmic, "La mort retire les améliorations et le saignement cosmique")
	_expect(not q.minimap and not q.double_shot and not q.rear_shot and not q.roll_unlocked, "La mort retire les déblocages")
	_expect(q.loot_rarity.is_empty() and q.mag_size == Catalog.weapon_spec(5, 0).mag, "La mort restaure le chargeur du palier")
	q.pos = p.pos
	sim.step(DT, {1: {"action": true}, 19: {"upgrade": 0, "fire": true, "aim": Vector2.LEFT}})
	_expect(q.life == "dead" and q.up[0] == 0 and q.cash == 650, "Un mort ne peut ni être secouru ni agir")
	sim._prepare_wave()
	_expect(q.life == "alive" and q.hp == Catalog.CLASSES[5].hp and q.pos == Arena.STARTS[1], "Un mort revient à la manche suivante")
	_expect(q.cash == 725 and q.kills == 8 and q.mag == Catalog.weapon_spec(5, 0).mag, "Retour avec crédits, score et équipement de base")

func _test_chests() -> void:
	var sim := _sim()
	sim.start(SQUAD)
	var p: Dictionary = sim.state.players[1]
	var q: Dictionary = sim.state.players[19]
	p.pos = Vector2(15.43, 0)
	q.pos = Vector2(18.0, 0)
	sim.state.drops[301] = {"kind": "chest", "pos": Vector2(16.55, 0), "ttl": 20.0, "scope": "personal"}
	sim.step(DT, {})
	_expect(sim.state.drops.has(301), "Un mur bloque le coffre")
	q.pos = Vector2(17.0, 0)
	sim.step(DT, {})
	_expect(not sim.state.drops.has(301) and sim.events.back().drop == 301, "Le coffre revient au premier joueur à portée")
	_expect(sim.events.back().id == 19 and q.loot_rarity != "" and p.loot_rarity == "", "Un seul bénéficiaire")
	p.pos = Vector2(0, 0)
	q.pos = Vector2(0, -0.5)
	sim.state.drops[302] = {"kind": "chest", "pos": q.pos, "ttl": 20.0, "scope": "team", "rarity": "cosmic"}
	sim.step(DT, {})
	var openings := sim.events.filter(func(event): return event.type == "loot")
	_expect(not sim.state.drops.has(302) and openings.size() == 2, "Ouverture unique lors de deux contacts concurrentes")
	_expect(openings.back().id == 1 and openings.back().drop == 302, "L'hôte tranche deux contacts au même tick")
	_expect(openings.back().recipients == [1, 19] and p.loot_reward == q.loot_reward, "Un seul résultat est partagé à toute l’équipe")
	_expect(bytes_to_var(var_to_bytes(openings)) == openings, "Événements de coffre sérialisables")
	sim.state.drops[303] = {"kind": "chest", "pos": p.pos, "ttl": 0.01}
	sim.step(DT, {})
	_expect(not sim.state.drops.has(303), "Expiration d'un coffre")

func _test_expedition_chests() -> void:
	for door: Dictionary in Arena.DOORS:
		var sim := _sim()
		sim.start(SQUAD)
		sim.state.drops.clear()
		var opener: Dictionary = sim.state.players[1]
		var explorer: Dictionary = sim.state.players[19]
		var center: Vector2 = door.rect.get_center()
		var pos: Vector2 = Loot.EXPEDITION_CHESTS[door.id]
		var cell := Vector2i((pos / Simulation.CELL).round())
		var label: String = door.name
		opener.pos = center - door.entry * 1.5
		_expect(sim._grid.get_id_path(Vector2i.ZERO, cell).is_empty(), "Coffre inaccessible avant l'ouverture de " + label)
		sim._try_door(1)
		_expect(sim.state.drops.is_empty() and sim.state.opened.is_empty(), "Aucun coffre sans achat de " + label)

		opener.cash = door.price
		sim._try_door(1)
		var event: Dictionary = sim.events.back()
		_expect(event.type == "door" and sim.state.drops.size() == 1, "Un coffre créé à l'achat de " + label)
		var chest: int = event.chest
		var drop: Dictionary = sim.state.drops[chest]
		_expect(drop.kind == "chest" and drop.expedition and drop.ttl == 120.0 and drop.pos == pos,
			"Position et délai du coffre de " + label)
		_expect(Arena.room_at(pos) == door.id and center.distance_to(pos) > 10.0, "Coffre dans le fond de " + label)
		_expect(not sim._grid.get_id_path(Vector2i.ZERO, cell).is_empty(),
			"Coffre accessible après ouverture du seul sas de " + label)
		var clearance := true
		# 1.25 m encloses the 1.64 × 1.04 model in any orientation, with a margin.
		for obstacle: Rect2 in sim._solids:
			if obstacle.grow(1.25).has_point(pos):
				clearance = false
				break
		_expect(clearance, "Dégagement du modèle de coffre dans " + label)
		_expect(Arena.SPAWNS.all(func(spawn): return spawn.pos.distance_to(pos) > 3.0),
			"Coffre à l'écart des apparitions dans " + label)

		explorer.pos = opener.pos
		explorer.cash = door.price
		sim._try_door(19)
		_expect(explorer.cash == door.price and sim.state.drops.keys() == [chest],
			"Le sas de %s ne produit qu'un coffre" % label)
		sim._step_drops(119.99)
		_expect(sim.state.drops.has(chest), "Coffre encore disponible pendant 120 s dans " + label)
		explorer.pos = pos
		sim.step(DT * 0.1, {})
		var award: Dictionary = sim.events.back()
		_expect(not sim.state.drops.has(chest) and award.type == "loot" and award.expedition and award.id == 19 and award.scope == "team",
			"Un coéquipier ouvre le coffre de " + label)
		_expect(Loot.RARITIES.has(award.rarity) and Loot.REWARDS.has(award.reward), "Table de tirage commune dans " + label)

		explorer.pos = opener.pos
		var expiring := sim._drop_chest(pos, true)
		sim._step_drops(119.99)
		_expect(sim.state.drops.has(expiring), "Coffre présent juste avant expiration dans " + label)
		sim._step_drops(0.02)
		_expect(not sim.state.drops.has(expiring), "Expiration après 120 s dans " + label)

func _test_cosmic() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var outcomes := {}
	for i in 100000:
		var rarity := Loot.roll_rarity(rng)
		outcomes[rarity] = outcomes.get(rarity, 0) + 1
	for rarity in Loot.RARITIES:
		_expect(absf(outcomes[rarity] / 1000.0 - Loot.RARITIES[rarity].weight) < 0.5,
			"Poids configuré sur 100 000 tirages pour " + rarity)
	_expect(Loot.RARITIES.cosmic.weight == 5, "Taux cosmique de 5 %")
	_expect(Loot.CHEST_DROP_CHANCE == 0.01, "Zombies et chiens laissent un coffre dans 1 % des cas")
	var boss_rarities := {}
	for i in 400:
		boss_rarities[Loot.roll_rarity(rng, "epic")] = true
	_expect(boss_rarities.size() == 3 and not boss_rarities.has("common"), "Coffres de boss épiques, légendaires ou cosmiques")
	print("Coffres — %d résultats cosmiques sur 100 000." % outcomes.cosmic)
	for cls in Catalog.CLASSES.size():
		var sim := _sim(cls)
		var p: Dictionary = sim.state.players[1]
		var spec: Dictionary = Catalog.CLASSES[cls]
		var old_mag: int = p.mag_size
		_expect(sim._apply_chest_reward(p, "cosmic", "cosmic_weapon") == "cosmic_weapon" and p.cosmic and not p.roll_unlocked and not p.gold,
			"Saignement cosmique à effet unique " + spec.weapon)
		_expect(p.mag_size == old_mag, "Le saignement conserve le chargeur " + spec.weapon)
		_expect(sim._apply_chest_reward(p, "legendary", "gold_weapon") == "shield" and not p.gold,
			"L'arme en or exige le dernier palier " + spec.weapon)
		p.weapon_stage = Catalog.FINAL_WEAPON_STAGE
		sim._sync_weapon(p)
		_expect(p.gold and not Loot.reward_is_available("gold_weapon", [p]) and p.up.all(func(level): return level == 0),
			"Le bonus cosmique transforme l’arme dès le dernier palier")
		sim._apply_chest_reward(p, "legendary", "gold_weapon")
		var modifiers: Dictionary = Loot.GOLD_WEAPONS[cls]
		_expect(p.gold and not p.roll_unlocked and p.mag_size == spec.mag + modifiers.get("mag", 0), "Profil de l'arme en or " + spec.weapon)
		_expect(is_equal_approx(p.reload_time, spec.reload * 0.6 * modifiers.get("reload", 1.0)), "Recharge de l'arme en or " + spec.weapon)
		sim._apply_chest_reward(p, "cosmic", "roll")
		_expect(p.roll_unlocked, "Roulade obtenue par un tirage distinct " + spec.weapon)
		sim._prepare_wave()
		sim._prepare_wave()
		_expect(not p.rear_shot and not p.double_shot, "Le tir arrière et le tir double s'obtiennent par coffre " + spec.weapon)
		sim._apply_chest_reward(p, "legendary", "rear_shot")
		sim._apply_chest_reward(p, "legendary", "double_shot")
		sim.state.phase = "fight"
		sim._step_player(1, {"aim": Vector2.RIGHT, "fire": true}, DT)
		_expect(sim.events.back().cosmic and sim.events.back().gold and sim.events.back().ends.size() == 4 * (spec.pellets + modifiers.get("pellets", 0)),
			"Projectiles d'or, doublés et arrière " + spec.weapon)
		_expect(p.mag == p.mag_size - 1, "Les tirs bonus n'utilisent qu'une munition")
		_expect(is_equal_approx(sim._soldiers[1].cooldown, 60.0 / (spec.rpm * modifiers.get("rpm", 1.0))),
			"Cadence d'or " + spec.weapon)
		for i in 3:
			sim._apply_chest_reward(p, "legendary", "rear_shot")
			sim._apply_chest_reward(p, "legendary", "double_shot")
		_expect(p.rear_level == 1 and p.double_level == 1, "Tirs bonus légendaires uniques " + spec.weapon)
		sim._fire(1, p, spec)
		_expect(sim.events.back().ends.size() <= Simulation.MAX_WEAPON_RAYS, "Le nombre de rayons est plafonné " + spec.weapon)
		var reload_time: float = p.reload_time
		for i in Loot.RELOAD_MAX_LEVEL + 1:
			sim._apply_chest_reward(p, "common", "reload_up")
		_expect(p.reload_level == 3 and is_equal_approx(p.reload_time, reload_time * 0.76), "Trois niveaux de recharge " + spec.weapon)
	var sim := _sim(4)
	var sniper: Dictionary = sim.state.players[1]
	sniper.weapon_stage = Catalog.FINAL_WEAPON_STAGE
	sim._sync_weapon(sniper)
	sim._apply_chest_reward(sniper, "cosmic", "cosmic_weapon")
	sim._apply_chest_reward(sniper, "legendary", "gold_weapon")
	sim._apply_chest_reward(sniper, "epic", "heavy_damage")
	sim.state.opened = [4]
	sim._rebuild_geometry()
	for i in 7:
		sim._spawn("zombie", sim._living())
		var target: Dictionary = sim.state.enemies[sim._serial]
		target.pos = Vector2(2 + 1.5 * i, 0)
		target.hp = 1000
	sniper.aim = Vector2.RIGHT
	sim._fire(1, sniper, Catalog.CLASSES[4])
	var hits := sim.events.filter(func(event): return event.type == "hit")
	_expect(hits.size() == 6 and hits.back().damage == roundi(215 * 1.5 * 1.3 * 1.15),
		"Perforation d'or et cumul des dégâts du coffre et du Dépôt")
	sim._step_enemies([sniper], Loot.BLEED_INTERVAL)
	var ticks := sim.events.filter(func(event): return event.type == "hit" and event.bleeding)
	_expect(ticks.size() == 6 and ticks.front().damage > 0, "Le cosmique fait saigner après l'impact")

func _test_shot_cap_damage() -> void:
	var sim := _sim(2)
	var p: Dictionary = sim.state.players[1]
	p.aim = Vector2.RIGHT
	var spec: Dictionary = Catalog.CLASSES[2]
	var front_id := _spawn_enemy_at(sim, "zombie", Vector2(2, 0))
	var rear_id := _spawn_enemy_at(sim, "zombie", Vector2(-2, 0))
	var front: Dictionary = sim.state.enemies[front_id]
	var rear: Dictionary = sim.state.enemies[rear_id]
	front.radius = 1.4
	rear.radius = 1.4
	p.double_level = 10
	for rear_level in range(11):
		p.rear_level = rear_level
		front.hp = 100000
		rear.hp = 100000
		sim.events.clear()
		sim._fire(1, p, spec)
		_expect(sim.events.front().ends.size() <= Simulation.MAX_WEAPON_RAYS, "Le plafond de rayons est respecté à chaque niveau")
		_expect(100000 - front.hp == 11 * spec.damage * spec.pellets, "Le cumul arrière préserve les dégâts avant")
		_expect(100000 - rear.hp == roundi(rear_level * 11 * spec.damage * spec.pellets * 0.5), "Les dégâts arrière sont réduits de moitié")

func _test_armory_regen() -> void:
	var sim := _sim()
	sim.start(SQUAD)
	var p: Dictionary = sim.state.players[1]
	var q: Dictionary = sim.state.players[19]
	p.cash = 5000
	sim._try_upgrade(1, Catalog.ARMORY_TORSO)
	_expect(p.cash == 5000 and p.up[Catalog.ARMORY_TORSO] == 0, "Achats d'armure limités à l'armurerie")
	p.pos = sim.state.armory_pos
	for index in range(Catalog.WEAPON_DAMAGE, Catalog.UPGRADES.size()):
		sim._try_upgrade(1, index)
	_expect(p.max_hp == 122 and is_equal_approx(p.vision, 0.8 * 1.15), "Armure équipée avec vision et points de vie")
	sim._try_upgrade(1, Catalog.ARMORY_HELMET)
	_expect(is_equal_approx(p.vision, 0.8 * pow(1.15, 2)), "La visière améliore la vision de 15 % à chaque niveau")
	p.pos = Vector2.ZERO
	sim._step_player(1, {"move": Vector2.RIGHT}, DT)
	_expect(is_equal_approx(p.pos.x / DT, 6.2 * 1.18 * 1.06), "Les jambières augmentent la vitesse de 6 %")
	sim._hurt(p, 100)
	_expect(p.hp == 30 and p.regen_delay == 5.0, "La résistance du torse réduit les dégâts")
	sim._step_player(1, {}, 4.9)
	_expect(p.hp == 30 and not p.regenerating, "Aucun soin avant le délai")
	sim._hurt(p, 10)
	sim._step_player(1, {}, 4.9)
	_expect(p.hp == 21, "Un nouveau coup réarme le délai")
	sim._step_player(1, {}, 2.0)
	_expect(p.hp > 21 and p.regenerating, "Un soldat blessé se régénère après cinq secondes")
	sim._step_player(1, {}, 20.0)
	_expect(p.hp == 61, "La régénération s'arrête à la moitié des PV avec armure")
	sim._apply_chest_reward(p, "legendary", "fast_revive")
	sim._hurt(q, 200)
	for i in 299:
		sim._revive_nearby({1: {"action": true}}, DT)
		p.reviving = 0
	_expect(q.hp == 0, "La réanimation rapide reste une action à tenir")
	sim._revive_nearby({1: {"action": true}}, DT)
	_expect(q.life == "alive" and p.revive_seconds == 5.0, "Secours légendaire en cinq secondes")

func _test_fury() -> void:
	var sim := _sim(2)
	var p: Dictionary = sim.state.players[1]
	_expect(sim.state.left == 19, "19 ennemis dès la manche 1 en solo")
	var cache: Dictionary = sim.state.drops.values().front()
	_expect(cache.pos == Arena.QUAY_CACHE_POS and cache.scope == "team" and cache.permanent, "Objectif d'exploration présent dans le quai")
	for i in 4:
		var eid := _spawn_enemy_at(sim, "zombie", Vector2.ZERO)
		sim._kill(1, eid, sim.state.enemies[eid])
	var drops: Array = sim.state.drops.values().filter(func(drop): return drop.kind == "fury")
	_expect(drops.is_empty(), "La quatrième élimination ne garantit pas la Frénésie")
	sim._drop_bonus(p.pos, "fury")
	p.mag = 0
	p.reload = 1.0
	sim._step_drops(DT)
	_expect(p.fury == 10.0 and p.mag == p.mag_size and p.reload == 0.0, "Frénésie annule et termine la recharge en cours")
	sim.state.phase = "fight"
	sim._step_player(1, {"move": Vector2.RIGHT, "aim": Vector2.RIGHT, "fire": true, "reload": true}, DT)
	var shot: Dictionary = sim.events.back()
	_expect(p.mag == p.mag_size and p.reload == 0.0, "Tir et recharge manuelle en Frénésie sans réduire le chargeur")
	_expect(shot.type == "shot" and shot.fury and shot.ends.size() == 1 and shot.radial_ends.size() == 7,
		"Sept rayons simples indépendants du tir de l'arme")
	for i in 7:
		var direction: Vector2 = shot.pos.direction_to(shot.radial_ends[i])
		_expect(direction.is_equal_approx(Vector2.RIGHT.rotated((i + 1) * TAU / 8.0)), "Rayon tous les 45 degrés")
	_expect(is_equal_approx(p.pos.x / DT, 6.1 * 1.18 * Simulation.FURY_SPEED_FACTOR), "Frénésie accélère temporairement le déplacement")
	sim._step_player(1, {"aim": Vector2.RIGHT, "fire": true}, 10.0)
	_expect(p.fury == 0.0 and p.mag == p.mag_size - 1, "Consommation normale à la fin de la Frénésie")

func _test_knife() -> void:
	var sim := _sim()
	var p: Dictionary = sim.state.players[1]
	sim.state.phase = "fight"
	var zombie := _spawn_enemy_at(sim, "zombie", Vector2(1.5, 0))
	var distant := _spawn_enemy_at(sim, "zombie", Vector2(4, 0))
	sim._step_player(1, {"aim": Vector2.RIGHT, "knife": true}, DT)
	sim._step_player(1, {"knife": true}, 0.5)
	_expect(sim.state.enemies[zombie].hp == 63 - Simulation.KNIFE_DAMAGE, "Un seul coup de couteau par appui")
	sim._step_player(1, {}, DT)
	sim._step_player(1, {"knife": true}, DT)
	_expect(not sim.state.enemies.has(zombie) and sim.state.enemies[distant].hp == 63, "Deux coups sur un zombie à portée")
	_expect(p.cash == 64 and p.mag == p.mag_size, "Le couteau donne plus de crédits sans dépenser de munition")
	sim._apply_chest_reward(p, "legendary", "bowie")
	sim.state.wave = 13
	zombie = _spawn_enemy_at(sim, "zombie", Vector2(1.5, 0))
	sim._step_player(1, {}, 0.5)
	sim._step_player(1, {"knife": true}, DT)
	_expect(not sim.state.enemies.has(zombie), "Le Bowie élimine un zombie en un coup à la manche 13")
	sim.state.wave = 14
	zombie = _spawn_enemy_at(sim, "zombie", Vector2(1.5, 0))
	sim._step_player(1, {}, 0.5)
	sim._step_player(1, {"knife": true}, DT)
	_expect(sim.state.enemies.has(zombie), "Le Bowie ne garantit plus une élimination à partir de la manche 14")

func _test_throwables() -> void:
	var sim := _sim()
	var p: Dictionary = sim.state.players[1]
	_expect(p.grenades == 1 and p.decoys == 0 and not p.decoy_unlocked, "Stock initial de grenade et leurre verrouillé")
	sim._step_player(1, {"aim": Vector2.RIGHT, "grenade": true}, DT)
	sim._step_player(1, {"grenade": true}, DT)
	_expect(p.grenades == 0 and sim.state.throwables.size() == 1, "Une seule grenade par appui même entre les manches")
	var grenade: Dictionary = sim.state.throwables.values().front()
	var victim := _spawn_enemy_at(sim, "zombie", grenade.target)
	var distant := _spawn_enemy_at(sim, "zombie", Vector2(-4, 0))
	sim._step_throwables(1.0)
	_expect(not sim.state.enemies.has(victim) and sim.state.enemies.has(distant), "Explosion létale à proximité avec portée limitée")
	_expect(sim.events.any(func(event): return event.type == "explosion") and p.hp == p.max_hp, "Explosion signalée sans dégâts alliés")
	sim._step_player(1, {"decoy": true}, DT)
	_expect(sim.state.throwables.is_empty(), "Gros Bébé indisponible avant le gain cosmique")
	sim._apply_chest_reward(p, "cosmic", "decoy")
	sim._step_player(1, {}, DT)
	sim._step_player(1, {"decoy": true}, DT)
	var decoy: Dictionary = sim.state.throwables.values().front()
	sim._step_throwables(decoy.flight_duration)
	_expect(decoy.armed and is_equal_approx(decoy.ttl, 10.0) and p.decoys == 0, "Gros Bébé actif dix secondes après atterrissage")
	var lured := _spawn_enemy_at(sim, "zombie", decoy.pos + Vector2.UP * 1.6)
	var zombie: Dictionary = sim.state.enemies[lured]
	var before: float = zombie.pos.distance_to(decoy.pos)
	sim._step_enemies(sim._living(), 0.2)
	_expect(zombie.pos.distance_to(decoy.pos) < before, "Le zombie poursuit le leurre")
	sim._step_throwables(10.0)
	_expect(sim.state.throwables.is_empty() and sim.events.back().type == "decoy_end", "Le leurre expire sans exploser")
	for i in 4:
		sim._prepare_wave()
	_expect(p.grenades == 1 and p.decoys == 0, "Une grenade récupérée à la manche 5")
	for i in 3:
		sim._prepare_wave()
	_expect(p.grenades == 1 and p.decoys == 1, "Un leurre récupéré sept manches après le gain")

func _test_bosses() -> void:
	var sim := _sim()
	sim.start(SQUAD)
	sim.state.opened = [1]
	sim._rebuild_geometry()
	while sim.state.boss_kind != "wendigo":
		sim._prepare_wave()
	sim.state.timer = 0.0
	sim.step(DT, {})
	var party := sim._living()
	_expect(sim.state.wendigo_active and sim.state.enemies.size() == 1 and sim.state.left == 1, "Le Wendigo ouvre seul son combat")
	_expect(Arena.room_at(party[0].pos) != Arena.room_at(party[1].pos) and sim.events.back().type == "wendigo_spawn",
		"Le combat sépare les joueurs dans les pièces ouvertes")
	var boss_cell := sim._nearest_free(sim._boss_grid, sim.state.enemies.values().front().pos)
	for player: Dictionary in party:
		var cell := sim._nearest_free(sim._boss_grid, player.pos)
		_expect(not sim._boss_grid.get_id_path(boss_cell, cell).is_empty(), "Le Wendigo peut poursuivre chaque joueur séparé")
	var hunter_id: int = sim.state.enemies.keys().front()
	sim._step_enemies(party, DT)
	var hunter: Dictionary = sim.state.enemies[hunter_id]
	var first_target: int = sim._brains[hunter_id].target
	hunter.windup = 0.0
	sim._brains[hunter_id].retarget = 0.0
	sim._step_enemies(party, DT)
	_expect(first_target != 0 and sim._brains[hunter_id].target != first_target, "Le Wendigo change de cible en équipe")
	sim.state.wave = 50
	var late_wendigo_id := _spawn_enemy_at(sim, "wendigo", Vector2(-5, 0))
	var late_wendigo: Dictionary = sim.state.enemies[late_wendigo_id]
	_expect(late_wendigo.max_hp > 220000 and late_wendigo.hp == late_wendigo.max_hp,
		"Le Wendigo dépasse 220 000 PV à la manche 50 à deux joueurs")
	sim = _sim()
	sim.state.wave = 5
	var p: Dictionary = sim.state.players[1]
	var wendigo_id := _spawn_enemy_at(sim, "wendigo", Vector2(-5, 0))
	var wendigo: Dictionary = sim.state.enemies[wendigo_id]
	var old_pos: Vector2 = wendigo.pos
	sim._step_enemies(sim._living(), DT)
	_expect(wendigo.max_hp == 6961 and wendigo.hp == wendigo.max_hp, "Le Wendigo commence avec 6 961 PV à la manche 5 en solo")
	_expect(wendigo.windup > 0.0 and wendigo.windup_target.x > old_pos.x + 3.0, "Le Wendigo annonce sa charge")
	p.pos = Vector2(0, -4)
	sim._step_enemies(sim._living(), 1.0)
	_expect(wendigo.dash_time > 0.0 and wendigo.pos == old_pos, "Le Wendigo ne se téléporte pas")
	sim._step_enemies(sim._living(), 1.0)
	_expect(wendigo.pos.is_equal_approx(wendigo.windup_target) and p.hp == p.max_hp, "La charge peut être esquivée latéralement")
	p.pos = Vector2(11.4, -5)
	sim.state.freeze = 10.0
	old_pos = wendigo.pos
	sim._step_enemies(sim._living(), DT)
	_expect(not wendigo.hidden and wendigo.pos != old_pos, "Le Wendigo reste visible et avance pendant le gel")
	var wendigo_ai: Dictionary = sim._brains[wendigo_id]
	var expected_chase_speed := maxf(wendigo_ai.base_speed, sim._player_move_speed(p)) * 0.85
	_expect(is_equal_approx(wendigo_ai.speed, expected_chase_speed), "Vitesse de poursuite réduite de 15 % après comparaison avec la cible")
	var hits := {}
	sim._shot_ray(Vector2.ZERO, Vector2.RIGHT, 15.0, 1, 21, hits)
	_expect(hits.get(wendigo_id, 0) == 42, "La balle perforante percute deux fois le Wendigo")
	sim._kill(1, wendigo_id, wendigo)
	var loot_drops: Array = sim.state.drops.values().filter(func(drop): return drop.kind == "chest" and not drop.get("permanent", false))
	_expect(not sim.state.wendigo_active and loot_drops.size() == 1 and loot_drops[0].scope == "team" and loot_drops[0].rarity != "common",
		"La fin du combat laisse un coffre d'équipe au moins épique")
	p.pos = Vector2(0, -4)
	var symbiote_id := _spawn_enemy_at(sim, "symbiote", Vector2(3, 0))
	var boss: Dictionary = sim.state.enemies[symbiote_id]
	var original_hp: int = boss.max_hp
	_expect(original_hp in range(4500, 5000), "Le Symbiote démarre à une difficulté cohérente au début")
	hits.clear()
	sim._shot_ray(Vector2.ZERO, Vector2.RIGHT, 15.0, 1, 21, hits)
	_expect(hits.get(symbiote_id, 0) == 42, "La balle perforante percute deux fois le Symbiote")
	var original_scale: float = boss.scale
	for i in Simulation.SYMBIOTE_MAX_FEEDS:
		_spawn_enemy_at(sim, "zombie", Vector2(3.7, 0))
		sim._feed_symbiote(symbiote_id, [], 0.5)
	_expect(boss.absorbed == 8 and boss.max_hp > original_hp + 2000 and boss.scale > original_scale * 2.0, "Le Symbiote absorbe la horde et grandit")
	_expect(boss.infested_room == 0 and boss.infested_radius > 12.0, "Le Symbiote envahit le Quai")
	sim._feed_symbiote(symbiote_id, [p], 1.0)
	_expect(p.hp < p.max_hp and sim.state.enemies.size() == 1, "L'infestation de la pièce blesse et les zombies absorbés disparaissent")
	sim = _sim()
	p = sim.state.players[1]
	p.pos = Vector2(0, 0)
	wendigo_id = _spawn_enemy_at(sim, "wendigo", Vector2(-4, 0))
	wendigo = sim.state.enemies[wendigo_id]
	sim._solids = [Rect2(2, -3, 1, 6)]
	sim._step_enemies(sim._living(), DT)
	sim._step_enemies(sim._living(), 1.0)
	sim._step_enemies(sim._living(), 1.0)
	_expect(wendigo.pos.x + Simulation.BOSS_RADIUS <= 2.0 and p.pos.x + Simulation.PLAYER_RADIUS <= 2.0
		and p.pos != Vector2.ZERO and p.hp < p.max_hp, "La charge repousse sa cible et le mur arrête les deux corps")

func _test_raclure() -> void:
	var wave_sim := Simulation.new()
	wave_sim.start({1: {"name": "Ada", "cls": 0}})
	wave_sim._next_boss = 2
	wave_sim._large_bosses = ["raclure"]
	wave_sim._next_dogs = 99
	wave_sim._next_special_wave = 99
	wave_sim._prepare_wave()
	_expect(wave_sim.state.boss_kind == "raclure" and wave_sim._pending.size() == 13,
		"La manche Raclure contient le boss et la moitié des 24 ennemis de la horde")
	var sim := _sim()
	sim.start(SQUAD)
	var p: Dictionary = sim.state.players[1]
	var ally: Dictionary = sim.state.players[19]
	p.pos = Vector2(8, 0)
	ally.pos = Vector2(9, -3)
	var boss_id := _spawn_enemy_at(sim, "raclure", Vector2.ZERO)
	var boss: Dictionary = sim.state.enemies[boss_id]
	var zombie_id := _spawn_enemy_at(sim, "zombie", Vector2(2, 2))
	sim._step_enemies(sim._living(), DT)
	_expect(p.grabbed_by == boss_id and boss.capture_target == 1 and boss.capture_arm == 0,
		"La Raclure capture au premier bras à moins de 10 m")
	_expect(sim._brains[zombie_id].aggro_boss == boss_id, "Le cri de la Raclure attire les zombies proches")
	var mag: int = p.mag
	sim.state.phase = "fight"
	sim._step_player(1, {"aim": Vector2.RIGHT, "move": Vector2.RIGHT, "fire": true, "grenade": true}, DT)
	_expect(p.pos == Vector2(8, 0) and p.mag == mag and p.grenades == 1, "La victime est immobilisée et ses actions sont bloquées")
	var weapon := Catalog.weapon_spec(ally.cls, 0).duplicate()
	weapon.spread = 0.0
	weapon.damage = boss.arm_hp[0]
	ally.pos = Vector2(4, -2)
	sim._step_enemies(sim._living(), Simulation.RACLURE_ARM_EXTENSION)
	var arm_mid: Vector2 = boss.arm_base.lerp(boss.arm_tip, 0.5)
	ally.aim = ally.pos.direction_to(arm_mid)
	sim._fire(19, ally, weapon)
	_expect(boss.arm_hp[0] == 0 and boss.hp == boss.max_hp and p.grabbed_by == 0, "Le tir allié coupe le bras et libère la victime")
	ally.pos = Vector2(9, -3)
	sim._step_enemies(sim._living(), 5.0)
	_expect(boss.capture_arm == 1 and boss.arm_hp[0] == 0, "Le bras détruit ne repousse pas")
	sim.remove_player(1)
	_expect(boss.capture_arm == -1 and boss.capture_target == 0, "Le départ de la victime nettoie la capture")
	sim = _sim()
	boss_id = _spawn_enemy_at(sim, "raclure", Vector2(-8, 0))
	boss = sim.state.enemies[boss_id]
	p = sim.state.players[1]
	sim._step_enemies(sim._living(), DT)
	sim._step_enemies(sim._living(), Simulation.RACLURE_SOLO_ESCAPE)
	_expect(p.grabbed_by == 0 and boss.capture_arm == -1 and boss.arm_hp == boss.arm_max_hp,
		"La capture solo se défait sans sectionner le bras")

func _test_enemy_variants() -> void:
	var sim := _sim()
	var blockers := 0
	var dogs := 0
	for i in 200:
		var eid := _spawn_enemy_at(sim, "zombie", Vector2(-4, 0))
		blockers += int(sim.state.enemies[eid].variant == "blocker")
		sim.state.enemies.erase(eid)
		sim._brains.erase(eid)
		eid = _spawn_enemy_at(sim, "dog", Vector2(-4, 0))
		dogs += int(sim.state.enemies[eid].variant == "two_headed")
		sim.state.enemies.erase(eid)
		sim._brains.erase(eid)
	_expect(blockers in range(8, 34) and dogs in range(8, 34), "Les variantes tactiques représentent environ 10 % des apparitions")
	var wrapped_id := _spawn_enemy_at(sim, "zombie", Vector2(-4, 0))
	sim.state.enemies[wrapped_id].variant = "wrapped"
	sim.wrapped_speed_interval = 0.25
	sim._step_enemies(sim._living(), DT)
	var slow_speed: float = sim._brains[wrapped_id].speed
	sim._step_enemies(sim._living(), sim.wrapped_speed_interval)
	_expect(sim._brains[wrapped_id].speed > slow_speed, "The Wrapped change de vitesse à l’intervalle configuré")

func _spawn_enemy_at(sim: Simulation, kind: String, pos: Vector2) -> int:
	sim._spawn(kind, sim._living())
	sim.state.enemies[sim._serial].pos = pos
	return sim._serial

func _test_special_horde() -> void:
	var sim := _sim()
	sim.start(SQUAD)
	var player: Dictionary = sim.state.players[1]
	var ally: Dictionary = sim.state.players[19]
	var anchor := Vector2(8, 0)
	for kind in Simulation.PERSONAL_CHEST_ENEMIES:
		sim._spawn(kind, sim._living(), anchor)
		var eid: int = sim._serial - (Simulation.WHITE_LADY_ESCORT if kind == "white_lady" else 0)
		var enemy: Dictionary = sim.state.enemies[eid]
		_expect(enemy.max_hp > 130 and sim._is_boss(enemy), "Variant résistant « %s »" % kind)
		if kind == "white_lady":
			var escort: Array = sim.state.enemies.values().filter(func(child): return child.kind == "little_lady")
			_expect(escort.size() == Simulation.WHITE_LADY_ESCORT and escort.all(func(child): return child.pos.distance_to(anchor) <= 1.25), "Petites dames à l’arrivée de la Dame Blanche")
		sim._kill(1, eid, enemy)
		var chest: Dictionary = sim.state.drops.values().back()
		_expect(chest.kind == "chest" and chest.scope == "personal" and chest.pos == anchor, "Coffre personnel garanti « %s »" % kind)
	sim.state.enemies.clear()
	sim._brains.clear()
	sim.state.phase = "fight"
	player.pos = Vector2.ZERO
	ally.pos = Vector2(-1, 0)
	sim._apply_chest_reward(player, "epic", "down_sidearm")
	var pistol := Catalog.weapon_spec(player.cls, 0)
	var primary_mag: int = player.mag
	sim._hurt(player, player.max_hp * 2)
	_expect(player.down_sidearm and player.sidearm_mag == pistol.mag, "Pistolet de départ disponible au sol")
	sim._step_player(1, {"aim": Vector2.RIGHT, "fire": true, "move": Vector2.UP}, DT)
	_expect(player.pos == Vector2.ZERO and player.mag == primary_mag and player.sidearm_mag == pistol.mag - 1 and sim.events.back().sidearm, "Tir au sol indépendant de l’arme équipée")
	sim._revive(1, 19)
	_expect(not player.down_sidearm and player.perks.has("down_sidearm"), "Pistolet rangé après la réanimation, bonus conservé")
	sim._die(1)
	_expect(not player.perks.has("down_sidearm"), "Le bonus au sol disparaît à la mort")

func _test_roll() -> void:
	var sim := _sim()
	var p: Dictionary = sim.state.players[1]
	sim.state.phase = "fight"
	sim._spawn_timer = 100.0
	var input := {1: {"aim": Vector2.UP, "move": Vector2.RIGHT, "roll": true}}
	sim.step(DT, input)
	_expect(p.roll_time == 0.0, "Pas de roulade avant déblocage")
	sim._apply_chest_reward(p, "cosmic", "roll")
	sim.step(DT, {})
	input[1].fire = true
	var hp: int = p.hp
	var mag: int = p.mag
	var origin: Vector2 = p.pos
	sim.step(DT, input)
	_expect(p.roll_dir == Vector2.RIGHT and p.roll_time > 0.0 and p.pos.x > origin.x, "La roulade suit le déplacement")
	sim._hurt(p, 40)
	_expect(p.hp == hp and p.mag == mag, "Invulnérable et aucun tir pendant la roulade")
	for i in ceili(Loot.ROLL_DURATION / DT):
		sim.step(DT, input)
	_expect(p.roll_time == 0.0 and p.roll_cooldown > 0.0 and p.mag < mag, "Le tir reprend après la roulade")
	sim._hurt(p, 40)
	_expect(p.hp == hp - 40, "La roulade terminée ne protège plus")
	sim.step(DT, {})
	sim.step(DT, input)
	_expect(p.roll_time == 0.0, "Temps de recharge de roulade")
	sim.step(DT, {})
	p.roll_cooldown = 0.0
	p.pos = Vector2(14.9, 0)
	for i in ceili(Loot.ROLL_DURATION / DT):
		sim.step(DT, input)
	_expect(p.pos.x <= 15.5 - Simulation.PLAYER_RADIUS + 0.0001, "La roulade respecte les murs et sas")

func _test_elites() -> void:
	var sim := _sim()
	var p: Dictionary = sim.state.players[1]
	p.pos = Vector2(14.6, 0)
	sim._spawn("elite", sim._living())
	var elite: Dictionary = sim.state.enemies[sim._serial]
	var brain: Dictionary = sim._brains[sim._serial]
	elite.pos = Vector2(12, 0)
	brain.attack = 0.0
	sim.state.freeze = 5.0
	sim._step_enemies(sim._living(), DT)
	_expect(elite.windup == Simulation.ELITE_WINDUP and elite.aim == Vector2.RIGHT, "Tir militaire annoncé même pendant le gel")
	p.pos = Vector2(17, 0)
	var hp: int = p.hp
	for i in ceili(Simulation.ELITE_WINDUP / DT) + 1:
		sim._step_enemies(sim._living(), DT)
	var behind_wall: Dictionary = sim.events.back()
	_expect(p.hp == hp and behind_wall.type == "elite_shot" and is_equal_approx(behind_wall.ends[0].x, 15.5),
		"Le tir annoncé s'arrête au mur")
	brain.attack = 0.0
	p.pos = Vector2(14.6, 0)
	sim._step_enemies(sim._living(), DT)
	p.pos = Vector2(14.6, 1.0)
	for i in ceili(Simulation.ELITE_WINDUP / DT) + 1:
		sim._step_enemies(sim._living(), DT)
	_expect(p.hp == hp, "Le joueur peut esquiver le tir télégraphié")
	brain.attack = 0.0
	sim._step_enemies(sim._living(), DT)
	for i in ceili(Simulation.ELITE_WINDUP / DT) + 1:
		sim._step_enemies(sim._living(), DT)
	_expect(p.hp < hp, "Un tir militaire dégagé atteint sa cible")
	sim._kill(1, sim._serial, elite)
	_expect(sim.state.drops.values().any(func(drop): return drop.kind == "chest"), "La dernière recrue de l'escouade laisse un coffre")

func _test_round() -> void:
	var sim := _sim(4)
	var p: Dictionary = sim.state.players[1]
	var total: int = sim.state.left
	_expect(total > 9, "Davantage de zombies dans la première manche")
	p.shield = 60.0
	for i in 3600:
		var aim := Vector2.ZERO
		var distance := INF
		for enemy in sim.state.enemies.values():
			var delta: Vector2 = enemy.pos - p.pos
			if delta.length_squared() < distance and sim._cast(p.pos, delta, 1.0) == 1.0:
				aim = delta.normalized()
				distance = delta.length_squared()
		sim.step(DT, {1: {"aim": aim, "fire": not aim.is_zero_approx()}})
		if sim.state.wave == 2:
			break
	_expect(sim.state.wave == 2 and sim.state.phase == "break" and p.kills == total, "Manche réelle complète")
	_expect(p.cash >= 75 + 38 * total and p.mag == 7 and p.reload == 0, "Prime et ravitaillement de fin de manche")
	_expect(bytes_to_var(var_to_bytes(sim.state)) == sim.state, "Sérialisation de l'état")
