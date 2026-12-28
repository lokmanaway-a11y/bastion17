extends SceneTree

const Arena = preload("res://game/arena.gd")
const Economy = preload("res://game/economy.gd")
const Simulation = preload("res://game/simulation.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
	var sim := Simulation.new()
	sim._rng.seed = 17
	sim.start({1: {"name": "Ada", "cls": 0}})
	_test_footprint(sim)
	_test_gates(sim)
	_test_armory(sim)
	_test_weapon_sites(sim)
	_test_depot_pursuit(sim)
	_test_pursuit(sim)
	print("Carte — %d contrôles, %d échecs." % [checks, failures])
	quit(1 if failures else 0)

func _expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func _test_footprint(sim: Simulation) -> void:
	sim.state.opened = [1, 2, 3, 4]
	sim.state.economy.train_funded = Economy.TRAIN_PRICE
	sim._rebuild_geometry()
	for start: Vector2 in Arena.STARTS:
		_expect(Arena.room_at(start) == 0 and _has_clearance(sim, start, Simulation.PLAYER_RADIUS),
			"Départ joueur libre %s" % start)
	for spawn: Dictionary in Arena.SPAWNS:
		var pos: Vector2 = spawn.pos
		_expect(spawn.room == Arena.room_at(pos), "Secteur exact du point %s" % pos)
		_expect(_has_clearance(sim, pos, Simulation.BOSS_RADIUS), "Dégagement du boss %s" % pos)
	var grid: AStarGrid2D = sim._grid
	var reach := _reachable_grid_cells(grid)
	var mapped := {}
	for room: Dictionary in Arena.ROOMS:
		for cell: Rect2 in room.cells:
			for x in range(int(cell.position.x * 2), int(cell.end.x * 2)):
				for y in range(int(cell.position.y * 2), int(cell.end.y * 2)):
					var id := Vector2i(x, y)
					if not grid.is_point_solid(id):
						mapped[id] = true
	_expect(reach.size() == mapped.size() and reach.has_all(mapped.keys()),
		"Toutes les parcelles libres sont reliées entre elles, sans fuite hors du plan (%d / %d)" % [reach.size(), mapped.size()])

func _reachable_grid_cells(grid: AStarGrid2D) -> Dictionary:
	var reach := {Vector2i.ZERO: true}
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	var index := 0
	while index < queue.size():
		var id := queue[index]
		index += 1
		for step: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var neighbor := id + step
			if grid.is_in_boundsv(neighbor) and not grid.is_point_solid(neighbor) and not reach.has(neighbor):
				reach[neighbor] = true
				queue.append(neighbor)
	return reach

func _has_clearance(sim: Simulation, pos: Vector2, radius: float) -> bool:
	for solid: Rect2 in sim._solids:
		if solid.grow(radius).has_point(pos):
			return false
	return true

func _test_armory(sim: Simulation) -> void:
	var armory := Vector2(-11, -1.5)
	sim.state.opened = []
	sim.state.armory_pos = armory
	sim._rebuild_geometry()
	var player: Dictionary = sim.state.players[1]
	player.cash = 10000
	for heading: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		player.pos = armory + heading * 1.5
		player.aim = heading
		var before: int = player.up[4]
		sim._try_upgrade(1, 4)
		_expect(Arena.in_armory_range(player.pos, armory, []) and player.up[4] == before + 1,
			"Interaction avec l'armurerie de chaque côté, même dos tourné")
	_expect(not Arena.in_armory_range(Vector2(17, 0), Vector2(15, 0), []),
		"Un sas fermé bloque la ligne jusqu'à l'armurerie")
	_expect(Arena.in_armory_range(Vector2(17, 0), Vector2(15, 0), [2]),
		"Le sas ouvert dégage la ligne jusqu'à l'armurerie")
	_expect(not Arena.in_armory_range(Vector2(0, 11.9), Vector2(0, 9), []),
		"Le dénivelé limite l'interaction avec l'armurerie surélevée")

func _test_weapon_sites(sim: Simulation) -> void:
	sim.state.opened = [1,2,3,4]
	sim._rebuild_geometry()
	_expect(not Arena.near_weapon_site(Vector2.ZERO, sim.state.opened), "Le quai ne vend aucun palier")
	for sector in range(1, Arena.WEAPON_SITES.size()):
		var site: Vector2 = Arena.WEAPON_SITES[sector]
		var cell := Vector2i((site/sim.CELL).round())
		_expect(Arena.room_at(site) == sector and Arena.near_weapon_site(site,sim.state.opened),
			"Le point de vente appartient au secteur %d et y est utilisable" % sector)
		_expect(_has_clearance(sim,site,Simulation.BOSS_RADIUS)
			and not sim._grid.get_id_path(Vector2i.ZERO,cell).is_empty(),
			"Le point de vente du secteur %d laisse les itinéraires libres" % sector)
		_expect(not Arena.near_weapon_site(site,[]),
			"Le point de vente suit l’accès au secteur %d" % sector)

func _test_gates(sim: Simulation) -> void:
	sim.state.economy.train_funded = 0
	for mask in 16:
		var opened := []
		for door: Dictionary in Arena.DOORS:
			if mask & (1 << (door.id - 1)):
				opened.append(door.id)
		sim.state.opened = opened
		sim._rebuild_geometry()
		for door: Dictionary in Arena.DOORS:
			var center: Vector2 = door.rect.get_center()
			var direct := sim._cast(center - door.entry * 2.0, door.entry * 4.0, 1.0, Simulation.BOSS_RADIUS)
			_expect((direct == 1.0) == (door.id in opened), "Traversée de %s selon le masque %d" % [door.name, mask])
		for link: Dictionary in Arena.LINKS:
			var rect: Rect2 = link.rect
			var center := rect.get_center()
			var normal := Vector2.DOWN if rect.size.x > rect.size.y else Vector2.RIGHT
			var direct := sim._cast(center-normal*1.5,normal*3.0,1.0,Simulation.BOSS_RADIUS)
			_expect((direct == 1.0) == Arena.link_is_open(link, opened),
				"Liaison %s selon le masque %d" % [str(link.rooms), mask])
		for spawn: Dictionary in Arena.SPAWNS:
			var accessible := Arena.room_is_open(spawn.room, opened)
			var grid: AStarGrid2D = sim._boss_grid
			var cell := sim._nearest_free(grid, spawn.pos)
			var path := grid.get_id_path(cell, Vector2i.ZERO)
			_expect((not path.is_empty()) == accessible, "Accès au point %s selon le masque %d" % [spawn.pos, mask])

func _test_depot_pursuit(sim: Simulation) -> void:
	var player: Dictionary = sim.state.players[1]
	player.shield = 60.0
	for scenario: Array in [
		["big_brother", Vector2(-28.08, 3.78), Vector2(-33.12, -8.36)],
		["symbiote", Vector2(-34.38, -4.95), Vector2(-26.87, -2.46)]
	]:
		sim.state.opened = [4]
		sim._rebuild_geometry()
		player.pos = scenario[2]
		sim._spawn(scenario[0], [player], scenario[1])
		var enemy: Dictionary = sim.state.enemies[sim._serial]
		var brain: Dictionary = sim._brains[sim._serial]
		var clear := true
		for i in 720:
			sim._hunt(enemy, brain, player, [player], enemy.pos.distance_to(player.pos), Vector2.ZERO, 1.0 / 60)
			clear = clear and _has_clearance(sim, enemy.pos, brain.radius - 0.001)
			if brain.attack > 0.0 or enemy.windup > 0.0:
				break
		_expect(clear and (brain.attack > 0.0 or enemy.windup > 0.0),
			"Le %s contourne les wagons sans traverser un obstacle" % scenario[0])
		sim.state.enemies.clear()
		sim._brains.clear()
	sim.state.opened = []
	sim._rebuild_geometry()
	player.pos = Vector2(-12.0, 0)
	sim._spawn("big_brother", [player], Vector2(-20, 0))
	var enemy: Dictionary = sim.state.enemies[sim._serial]
	var brain: Dictionary = sim._brains[sim._serial]
	for i in 180:
		sim._hunt(enemy, brain, player, [player], enemy.pos.distance_to(player.pos), Vector2.ZERO, 1.0 / 60)
	_expect(enemy.pos.x <= -16.5 - brain.radius and brain.attack == 0.0, "Le sas fermé arrête un gros ennemi")
	sim.state.opened = [4]
	sim._rebuild_geometry()
	for i in 360:
		sim._hunt(enemy, brain, player, [player], enemy.pos.distance_to(player.pos), Vector2.ZERO, 1.0 / 60)
		if brain.attack > 0.0:
			break
	_expect(enemy.pos.x > -15.5 and brain.attack > 0.0, "Le gros ennemi emprunte le sas dès son ouverture")
	sim.state.enemies.clear()
	sim._brains.clear()

func _test_pursuit(sim: Simulation) -> void:
	sim.state.opened = [1, 2, 3, 4]
	sim.state.economy.train_funded = Economy.TRAIN_PRICE
	sim._rebuild_geometry()
	var target: Dictionary = sim.state.players[1]
	var positions: Array[Vector2] = [Vector2.ZERO]
	for i in range(1, Arena.ROOMS.size()):
		positions.append(Arena.ROOMS[i].sign)
	target.shield = 60.0
	for kind in ["zombie", "runner", "dog", "boss", "elite"]:
		for spawn: Dictionary in Arena.SPAWNS:
			for destination in positions:
				target.pos = destination
				sim._spawn(kind, [target])
				var enemy: Dictionary = sim.state.enemies[sim._serial]
				enemy.pos = spawn.pos
				var ai: Dictionary = sim._brains[sim._serial]
				ai.attack = 0.0
				for i in 900:
					var distance: float = enemy.pos.distance_to(target.pos)
					sim._hunt(enemy, ai, target, [target], distance, Vector2.ZERO, 1.0 / 15)
					if ai.attack > 0 or enemy.windup > 0:
						break
				_expect(ai.attack > 0 or enemy.windup > 0, "Poursuite %s de %s à %s" % [kind, spawn.pos, destination])
				sim.state.enemies.clear()
				sim._brains.clear()
