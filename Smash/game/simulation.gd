extends RefCounted

# Fixed-step host simulation. Only state and events are network-visible.
const Arena = preload("res://game/arena.gd")
const Catalog = preload("res://game/catalog.gd")
const Loot = preload("res://game/loot.gd")
const Perks = preload("res://game/perks.gd")
const Cosmiques = preload("res://game/cosmiques.gd")
const Sight = preload("res://art/sight.gd")
const Economy = preload("res://game/economy.gd")
const CELL := 0.5
const PLAYER_RADIUS := 0.37
const MOB_RADIUS := 0.36
const BOSS_RADIUS := 0.78
const SMASH_RADIUS := 4.0
const REVIVE_SECONDS := 7.0
const FAST_REVIVE_SECONDS := 5.0
const MEDIC_REVIVE_SECONDS := 5.5
const REVIVE_RANGE := 2.2
const DOWN_SECONDS := 45.0
const FIRST_BREAK := 5.0
const LAST_BREAK := 8.0
const REGEN_DELAY := 5.0
const REGEN_RATE := 8.0
const GRENADE_RADIUS := 4.3
const GRENADE_DAMAGE := 210
const DECOY_DURATION := 10.0
const DECOY_RANGE := 25.0
const GRENADE_REFILL_INTERVAL := 5
const DECOY_REFILL_INTERVAL := 7
const KNIFE_REACH := 1.75
const KNIFE_COOLDOWN := 0.32
const KNIFE_DAMAGE := 36
const BOWIE_DAMAGE := 170
const KNIFE_CREDIT_BONUS := 35
const MAX_WEAPON_RAYS := 72
const REAR_DAMAGE_FACTOR := 0.5
const CREDIT_FACTOR := 0.75
const GROUND_HEAL := 35
const FURY_SPEED_FACTOR := 1.30
const FURY_DROP_CHANCE := 0.035
const BIG_BROTHER_CHANCE := 0.05
const PERSONAL_CHEST_ENEMIES := ["big_brother", "draugr", "white_lady"]
const HORDE_CELL := 3.0
const WHITE_LADY_ESCORT := 3
const STANDARD_BONUSES := ["heal", "shield", "cash", "freeze"]
const WENDIGO_CHASE_SPEED_FACTOR := 0.85
const WENDIGO_DASH_RANGE := 10.0
const WENDIGO_DASH_SPEED := 15.0
const WENDIGO_DASH_WINDUP := 0.72
const RACLURE_REACH := 10.0
const RACLURE_CRY_RANGE := 24.0
const RACLURE_SOLO_ESCAPE := 1.8
const RACLURE_ARM_RADIUS := 0.36
const RACLURE_ARM_EXTENSION := 0.14
const SYMBIOTE_GROWTH := 0.32
const SYMBIOTE_MAX_FEEDS := 8
const SYMBIOTE_BODY_RADIUS := 1.24
const ROUTE_CACHE_LIMIT := 1024
const LARGE_ENEMIES := ["wendigo", "symbiote", "boss", "raclure"]
const ELITE_RANGE := 14.0
const ELITE_WINDUP := 0.95
const KILL_REWARD := {"zombie": 50, "dog": 60, "runner": 60, "boss": 500, "wendigo": 575, "symbiote": 650, "raclure": 550, "elite": 220, "big_brother": 145, "draugr": 295, "white_lady": 325, "little_lady": 45}

var wrapped_speed_interval := 2.4

var state: Dictionary = {}
var events: Array = []
var _rng := RandomNumberGenerator.new()
var _soldiers: Dictionary = {}
var _brains: Dictionary = {}
var _solids: Array
var _grid: AStarGrid2D
var _boss_grid: AStarGrid2D
var _navigation_grids: Dictionary
var _route_paths: Dictionary
var _pending: Array[String] = []
var _serial := 0
var _spawn_timer := 0.0
var _next_boss := 0
var _next_dogs := 0
var _boss_count := 0
var _large_bosses: Array = []
var _last_large_boss := ""
var _next_elite_boss := 0
var _next_special_wave := 0
var _next_special_kind := ""
var _until_drop := 0

func start(roster: Dictionary) -> void:
	state = {
		"players": {}, "enemies": {}, "drops": {}, "throwables": {}, "beacons": {}, "opened": [],
		"wave": 0, "dogs": false, "boss": false, "boss_kind": "", "elite": false, "left": 0,
		"wendigo_active": false, "escaped": false,
		"armory_pos": Arena.ARMORY_SITES.pick_random(),
		"phase": "break", "timer": 0.0, "time": 0.0, "freeze": 0.0
	}
	Economy.start(state, roster.size())
	events.clear()
	_soldiers.clear()
	_brains.clear()
	_serial = 0
	_until_drop = _rng.randi_range(10, 16)
	_next_boss = _rng.randi_range(4, 6)
	_next_dogs = _rng.randi_range(2, 8)
	_boss_count = 0
	_large_bosses.clear()
	_last_large_boss = ""
	_next_elite_boss = _rng.randi_range(4, 5)
	_next_special_wave = _rng.randi_range(5, 7)
	_next_special_kind = "draugr"
	for id in roster:
		var cls: int = roster[id].cls
		var spec: Dictionary = Catalog.CLASSES[cls]
		var spawn: Vector2 = Arena.STARTS[state.players.size()]
		state.players[id] = {
			"name": roster[id].name, "cls": roster[id].cls,
			"skin": Catalog.skin_id(cls, roster[id].get("skin", 0)),
			"pos": spawn, "aim": Vector2.UP, "life": "alive",
			"hp": spec.hp, "cash": 0, "kills": 0, "mag": 0, "weapon_stage": 0,
			"reload": 0.0, "hurt": 0.0, "revive": 0.0, "reviver": 0,
			"reviving": 0, "bleedout": 0.0, "grabbed_by": 0, "velocity": Vector2.ZERO,
			"second_chance_used": false
		}
		var p: Dictionary = state.players[id]
		Economy.start_player(p)
		_reset_progression(p)
		_sync_weapon(p)
		p.mag = p.mag_size
		_soldiers[id] = {
			"cooldown": 0.0, "used": false, "notice": 0.0, "spawn": spawn,
			"roll_used": false, "cycle_used": false, "grenade_used": false, "decoy_used": false, "knife_used": false,
			"knife_cooldown": 0.0, "regen": 0.0
		}
	_rebuild_geometry()
	_prepare_wave()
	var quay_cache := _drop_chest(Arena.QUAY_CACHE_POS, false, "team", "epic")
	state.drops[quay_cache].permanent = true

func remove_player(id: int) -> void:
	if state.is_empty():
		return
	_release_player(id)
	state.players.erase(id)
	state.beacons.erase(id)
	_soldiers.erase(id)
	if not state.escaped and _living().is_empty() and not _second_chance_pending():
		state.phase = "over"

func _living() -> Array:
	var result := []
	for p: Dictionary in state.players.values():
		if p.hp > 0:
			result.append(p)
	return result

func step(dt: float, inputs: Dictionary) -> void:
	if state.is_empty() or state.phase == "over" or dt <= 0:
		return
	state.time += dt
	if state.phase == "escaping":
		if Economy.escape_progress(state) >= 1.0:
			state.phase = "over"
		return
	state.freeze = maxf(0.0, state.freeze - dt)
	Cosmiques.step_world(self, dt)
	Economy.step(self, dt)
	for id in state.players:
		_step_player(id, inputs.get(id, {}), dt)
	_revive_nearby(inputs, dt)
	_interact(inputs)
	if state.escaped:
		return
	_step_throwables(dt)
	_step_drops(dt)
	_step_sentinel_drones()
	_update_proximity()
	var alive := _living()
	if alive.is_empty():
		if not _second_chance_pending():
			state.phase = "over"
		return
	if state.phase == "break":
		state.timer = maxf(0.0, state.timer - dt)
		if state.timer > 0:
			return
		state.phase = "fight"
		Economy.update_radar(state, _next_boss, _planned_boss_kind())
		for p: Dictionary in alive:
			if Perks.level(p, "individual_kit") > 0:
				p.hp = mini(p.max_hp, p.hp + 15 * Perks.level(p, "individual_kit"))
		if state.boss_kind == "wendigo" and alive.size() > 1:
			_separate_players(alive)
	_spawn_timer -= dt
	var late_waves := maxi(0, state.wave - 9)
	var open_rooms := _open_room_count()
	if _spawn_timer <= 0.0 and not _pending.is_empty() and state.enemies.size() < mini(80, 44 + 4 * open_rooms + 2 * late_waves):
		_spawn(_pending.pop_back(), alive)
		var interval := maxf(0.06, 0.29 - state.wave * 0.018 - open_rooms * 0.005 - late_waves * 0.004)
		_spawn_timer = interval / sqrt(float(alive.size()))
	_step_enemies(alive, dt)
	state.left = _remaining_enemies()
	if _living().is_empty():
		if not _second_chance_pending():
			state.phase = "over"
	elif state.left == 0:
		_prepare_wave()

func _prepare_wave() -> void:
	state.wave += 1
	state.phase = "break"
	state.timer = lerpf(FIRST_BREAK, LAST_BREAK, clampf(float(state.wave - 1) / 9.0, 0.0, 1.0))
	state.boss = state.wave == _next_boss
	state.dogs = state.wave == _next_dogs
	state.elite = false
	state.boss_kind = ""
	state.wendigo_active = false
	# Independent schedules. A boss encounter can coincide with a pack of hounds.
	if state.boss:
		_next_boss += _rng.randi_range(4, 6)
		_boss_count += 1
		state.elite = _boss_count == _next_elite_boss
		if state.elite:
			_next_elite_boss += _rng.randi_range(3, 5)
			state.boss_kind = "elite"
		else:
			_refill_large_bosses()
			state.boss_kind = _large_bosses.pop_front()
			_last_large_boss = state.boss_kind
	if state.dogs:
		_next_dogs += _rng.randi_range(2, 8)
	_spawn_timer = 0.0
	_pending.clear()
	if state.boss_kind == "wendigo":
		state.dogs = false
	else:
		var late_waves := maxi(0, state.wave - 9)
		var room_count := _open_room_count()
		var base_count: int = 14 + (5 + room_count) * state.wave + 3 * room_count
		base_count += roundi(2.0 * pow(late_waves, 1.30))
		var count := roundi(base_count * (1.0 + 0.60 * (state.players.size() - 1)))
		if state.boss_kind == "raclure":
			count = ceili(count * 0.5)
		for i in count:
			if state.dogs and state.boss_kind != "symbiote":
				_pending.append("dog")
			elif _rng.randf() < BIG_BROTHER_CHANCE:
				_pending.append("big_brother")
			elif _rng.randf() < minf(0.62, 0.08 + state.wave * 0.07):
				_pending.append("runner")
			else:
				_pending.append("zombie")
	if state.wave >= _next_special_wave and state.boss_kind != "wendigo":
		_pending.insert(_pending.size() / 2, _next_special_kind)
		_next_special_kind = "white_lady" if _next_special_kind == "draugr" else "draugr"
		_next_special_wave = state.wave + _rng.randi_range(3, 5)
	if state.elite:
		for i in (2 + state.players.size()):
			_pending.append("elite")
	elif state.boss:
		_pending.append(state.boss_kind)
	state.left = _remaining_enemies()
	if state.wave == 1:
		Economy.wave_started(self, _next_boss, _planned_boss_kind())
		return
	for id in state.players:
		var p: Dictionary = state.players[id]
		p.cash += roundi((200 if state.opened.has(3) else 100) * CREDIT_FACTOR)
		if p.life == "dead":
			_respawn(id)
		elif p.life == "alive":
			p.mag = p.mag_size
			p.reload = 0.0
		if state.wave % GRENADE_REFILL_INTERVAL == 0 and not Economy.project_complete(state, "factory"):
			p.grenades = mini(Loot.MAX_GRENADES, p.grenades + 1)
		if p.decoy_unlocked and state.wave >= p.decoy_refill_wave:
			p.decoys = mini(Loot.MAX_DECOYS, p.decoys + 1)
			p.decoy_refill_wave = state.wave + DECOY_REFILL_INTERVAL
	var radar_wave: int = state.wave if state.boss else _next_boss
	var radar_kind: String = state.boss_kind if state.boss else _planned_boss_kind()
	Economy.wave_started(self, radar_wave, radar_kind)

func _open_room_count() -> int:
	var count: int = state.opened.size()
	for room in [Arena.MARKET, Arena.WORKSHOP, Arena.BUNKER]:
		if Arena.room_is_open(room, state.opened):
			count += 1
	return count

func _remaining_enemies() -> int:
	return state.enemies.size() + _pending.size() + WHITE_LADY_ESCORT * _pending.count("white_lady")

func _refill_large_bosses() -> void:
	if not _large_bosses.is_empty():
		return
	_large_bosses = LARGE_ENEMIES.duplicate()
	for i in range(_large_bosses.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var kind: String = _large_bosses[i]
		_large_bosses[i] = _large_bosses[j]
		_large_bosses[j] = kind
	if _large_bosses[0] == _last_large_boss:
		_large_bosses.append(_large_bosses.pop_front())

func _planned_boss_kind() -> String:
	if _boss_count + 1 == _next_elite_boss:
		return "elite"
	_refill_large_bosses()
	return _large_bosses.front()

func _reset_progression(p: Dictionary) -> void:
	p.up = []
	p.up.resize(Catalog.UPGRADES.size())
	p.up.fill(0)
	p.damage_up = 0
	p.weapon_prestige = 0
	p.reload_level = 0
	Perks.reset(p)
	Cosmiques.reset(p)
	p.shield = 0.0
	p.fury = 0.0
	p.cash_buff = 0.0
	p.cosmic = false
	p.gold = false
	p.rear_shot = false
	p.rear_level = 0
	p.double_shot = false
	p.double_level = 0
	p.bowie = false
	p.minimap = false
	p.fast_revive = false
	p.revive_seconds = REVIVE_SECONDS
	p.down_sidearm = false
	p.sidearm_mag = 0
	p.sidearm_reload = 0.0
	p.cosmic_weapon_pending = false
	p.regen_delay = 0.0
	p.regenerating = false
	p.grenades = 1
	p.decoy_unlocked = false
	p.decoys = 0
	p.decoy_refill_wave = 0
	p.loot_rarity = ""
	p.loot_reward = ""
	p.roll_unlocked = false
	p.roll_time = 0.0
	p.roll_cooldown = 0.0
	p.roll_dir = Vector2.ZERO
	_sync_equipment(p)

func _step_player(id: int, controls: Dictionary, dt: float) -> void:
	var p: Dictionary = state.players[id]
	var soldier: Dictionary = _soldiers[id]
	for key in ["hurt", "shield", "fury", "cash_buff"]:
		p[key] = maxf(0.0, p[key] - dt)
	p.reviving = 0
	p.velocity = Vector2.ZERO
	if not controls.get("action", false):
		soldier.used = false
	var roll_pressed: bool = controls.get("roll", false) and not soldier.roll_used
	soldier.roll_used = controls.get("roll", false)
	var cycle_pressed: bool = controls.get("cycle_perk", false) and not soldier.cycle_used
	soldier.cycle_used = controls.get("cycle_perk", false)
	var grenade_pressed: bool = controls.get("grenade", false) and not soldier.grenade_used
	var decoy_pressed: bool = controls.get("decoy", false) and not soldier.decoy_used
	var knife_pressed: bool = controls.get("knife", false) and not soldier.knife_used
	soldier.grenade_used = controls.get("grenade", false)
	soldier.decoy_used = controls.get("decoy", false)
	soldier.knife_used = controls.get("knife", false)
	p.roll_cooldown = maxf(0.0, p.roll_cooldown - dt)
	Cosmiques.step_player(p, dt)
	if p.hp == 0:
		if p.down_sidearm:
			_step_down_sidearm(id, p, soldier, controls, dt)
		return
	_regenerate(p, soldier, dt)
	soldier.notice = maxf(0.0, soldier.notice - dt)
	soldier.cooldown = soldier.cooldown - dt if soldier.cooldown > 0 else 0.0
	soldier.knife_cooldown = maxf(0.0, soldier.knife_cooldown - dt)
	if p.grabbed_by != 0:
		return
	if cycle_pressed:
		Cosmiques.cycle(p)
	var last_pos: Vector2 = p.pos
	var move: Vector2 = controls.get("move", Vector2.ZERO)
	move = move.limit_length() if move.is_finite() else Vector2.ZERO
	var aim: Vector2 = controls.get("aim", Vector2.ZERO)
	var has_aim := aim.is_finite() and not aim.is_zero_approx()
	if has_aim:
		p.aim = aim.normalized()
	if roll_pressed:
		if p.active_perk == "roll" and p.roll_unlocked and p.roll_cooldown <= 0.0:
			p.roll_dir = p.aim if move.is_zero_approx() else move.normalized()
			p.roll_cooldown = Loot.ROLL_COOLDOWN
			p.active_cd = p.roll_cooldown
			p.roll_time = Loot.ROLL_DURATION
			events.append({"type": "roll", "id": id, "pos": p.pos, "direction": p.roll_dir})
		elif not p.active_perk.is_empty():
			Cosmiques.activate(self, id)
	var rolling: bool = p.roll_time > 0.0
	if rolling:
		var roll_step := minf(dt, p.roll_time)
		p.pos = _slide(p.pos, p.roll_dir * Loot.ROLL_SPEED * roll_step, PLAYER_RADIUS)
		p.roll_time = maxf(0.0, p.roll_time - dt)
	elif not move.is_zero_approx():
		p.pos = _slide(p.pos, move * _player_move_speed(p) * dt, PLAYER_RADIUS)
	p.velocity = (p.pos - last_pos) / dt
	var upgrade: int = controls.get("upgrade", -1)
	if upgrade >= 0 and upgrade < Catalog.UPGRADES.size():
		_try_upgrade(id, upgrade)
	if not rolling:
		if grenade_pressed and p.grenades > 0:
			p.grenades -= 1
			_throw(id, p, "grenade")
		if decoy_pressed and p.decoy_unlocked and p.decoys > 0:
			p.decoys -= 1
			_throw(id, p, "decoy")
		if state.phase == "fight" and not Cosmiques.phase(p) and knife_pressed and soldier.knife_cooldown <= 0.0:
			_knife(id, p)
			soldier.knife_cooldown = KNIFE_COOLDOWN
	if p.fury > 0:
		p.mag = p.mag_size
		p.reload = 0.0
	elif p.reload > 0:
		p.reload = maxf(0.0, p.reload - dt)
		if p.reload <= 0:
			p.mag = p.mag_size
	var overcharged := Cosmiques.overcharge(p)
	if overcharged:
		p.reload = 0.0
	elif p.fury <= 0.0 and p.mag < p.mag_size and p.reload == 0 and (controls.get("reload", false) or p.mag == 0):
		p.reload = p.reload_time
	if not has_aim or not controls.get("fire", false):
		soldier.cooldown = maxf(0.0, soldier.cooldown)
		return
	if state.phase != "fight" or rolling or Cosmiques.phase(p) or p.reload > 0 or (p.mag <= 0 and not overcharged) or soldier.cooldown > 0:
		return
	var weapon_spec := Catalog.weapon_spec(p.cls, p.weapon_stage)
	var weapon := _gold_modifiers(p)
	var rpm: float = weapon_spec.rpm * weapon.get("rpm", 1.0) * (1.0 + Catalog.RATE_PER_LEVEL * p.up[1])
	rpm *= Perks.rate_factor(p, state.time)
	if overcharged:
		rpm *= 1.30
	if p.fury > 0:
		rpm *= 1.6
	if state.opened.has(1):
		rpm *= 1.15
	soldier.cooldown += 60.0 / rpm
	var last_bullet: bool = p.mag == 1
	if not overcharged and p.fury <= 0.0 and (Perks.level(p, "ammo_economy") == 0 or _rng.randf() >= 0.15):
		p.mag -= 1
		if p.mag == 0:
			p.reload = p.reload_time
	_fire(id, p, weapon_spec, last_bullet)

func _player_move_speed(p: Dictionary) -> float:
	var spec: Dictionary = Catalog.CLASSES[p.cls]
	var speed: float = spec.speed * Catalog.BASE_SPEED_FACTOR * (1.0 + Catalog.SPEED_PER_LEVEL * p.up[0] + Catalog.LEGS_SPEED_PER_LEVEL * p.up[Catalog.ARMORY_LEGS])
	speed *= Perks.speed_factor(p, state.time)
	return speed * FURY_SPEED_FACTOR if p.fury > 0.0 else speed

func _step_down_sidearm(id: int, p: Dictionary, soldier: Dictionary, controls: Dictionary, dt: float) -> void:
	var spec := Catalog.weapon_spec(p.cls, 0)
	if p.sidearm_reload > 0.0:
		p.sidearm_reload = maxf(0.0, p.sidearm_reload - dt)
		if p.sidearm_reload == 0.0:
			p.sidearm_mag = spec.mag
	if p.sidearm_mag == 0 or (p.sidearm_mag < spec.mag and controls.get("reload", false)):
		if p.sidearm_reload == 0.0:
			p.sidearm_reload = spec.reload * Catalog.RELOAD_FACTOR
	soldier.cooldown = maxf(0.0, soldier.cooldown - dt)
	var aim: Vector2 = controls.get("aim", Vector2.ZERO)
	if aim.is_finite() and not aim.is_zero_approx():
		p.aim = aim.normalized()
	else:
		return
	if state.phase != "fight" or p.sidearm_reload > 0.0 or soldier.cooldown > 0.0 or not controls.get("fire", false):
		return
	p.sidearm_mag -= 1
	soldier.cooldown = 60.0 / spec.rpm
	var direction: Vector2 = p.aim.rotated(_rng.randf_range(-spec.spread, spec.spread))
	var hits := {}
	var arm_hits := {}
	var end := _shot_ray(p.pos, direction, spec.reach, spec.pierce, spec.damage, hits, arm_hits, id)
	events.append({"type": "shot", "id": id, "pos": p.pos, "ends": [end], "weapon_stage": 0, "sidearm": true,
		"gold": false, "cosmic": false, "fury": false, "radial_ends": [], "perk_ends": []})
	for eid: int in arm_hits:
		_damage_arm(id, eid, arm_hits[eid])
	for eid: int in hits:
		_damage_enemy(id, eid, hits[eid])

func _regenerate(p: Dictionary, soldier: Dictionary, dt: float) -> void:
	var remaining_delay: float = p.regen_delay
	p.regen_delay = maxf(0.0, remaining_delay - dt)
	var limit := floori(p.max_hp * Economy.regen_limit(state))
	p.regenerating = p.regen_delay <= 0.0 and p.hp < limit
	if not p.regenerating:
		soldier.regen = 0.0
		return
	soldier.regen += maxf(0.0, dt - remaining_delay) * REGEN_RATE
	var healed := floori(soldier.regen)
	p.hp = mini(limit, p.hp + healed)
	soldier.regen -= healed
	p.regenerating = p.hp < limit

func _gold_modifiers(p: Dictionary) -> Dictionary:
	return Loot.GOLD_WEAPONS[p.cls] if p.gold and p.weapon_stage == Catalog.FINAL_WEAPON_STAGE else {}

func _sync_weapon(p: Dictionary) -> void:
	if p.cosmic_weapon_pending and p.weapon_stage == Catalog.FINAL_WEAPON_STAGE:
		p.gold = true
		p.cosmic = true
	var spec := Catalog.weapon_spec(p.cls, p.weapon_stage)
	var weapon := _gold_modifiers(p)
	p.weapon_name = spec.weapon
	p.mag_size = roundi((spec.mag + weapon.get("mag", 0)) * (1.0 + 0.10 * Perks.level(p, "extended_mag")))
	p.reload_time = spec.reload * Catalog.RELOAD_FACTOR * weapon.get("reload", 1.0)
	p.reload_time *= (1.0 - Loot.RELOAD_PER_LEVEL * p.reload_level) * (0.75 if state.opened.has(2) else 1.0)

func _sync_equipment(p: Dictionary) -> void:
	var spec: Dictionary = Catalog.CLASSES[p.cls]
	p.max_hp = spec.hp + Catalog.TORSO_HP_PER_LEVEL * p.up[Catalog.ARMORY_TORSO] + 10 * Perks.level(p, "reinforced_vest")
	p.vision = Catalog.BASE_VISION * pow(1.0 + Catalog.HELMET_VISION_PER_LEVEL, p.up[Catalog.ARMORY_HELMET])
	p.resistance = (Catalog.TORSO_RESISTANCE_PER_LEVEL * p.up[Catalog.ARMORY_TORSO]
		+ 0.05 * Perks.level(p, "hardened"))

func _interact(inputs: Dictionary) -> void:
	for id in state.players:
		var p: Dictionary = state.players[id]
		if p.life != "alive" or p.grabbed_by != 0 or p.reviving != 0 or _soldiers[id].used:
			continue
		if not inputs.get(id, {}).get("action", false):
			continue
		if not Economy.interact(self, id):
			_try_door(id)
		if state.escaped:
			return

func _try_buy_weapon(id: int, annex: int) -> void:
	var p: Dictionary = state.players[id]
	if p.life != "alive" or p.grabbed_by != 0:
		return
	_soldiers[id].used = true
	var next_stage: int = p.weapon_stage + 1
	if next_stage > Catalog.FINAL_WEAPON_STAGE:
		_notice(id, "Arme au dernier palier")
		return
	if not state.opened.has(annex):
		_notice(id, "Ouvrez l’annexe pour accéder au coffre d’armes")
		return
	if p.weapon_annexes.has(annex):
		_notice(id, "Vous avez déjà utilisé ce coffre d’armes")
		return
	var price := Catalog.weapon_cost(next_stage)
	if p.cash < price:
		_notice(id, "Il manque %d crédits" % (price - p.cash))
		return
	p.cash -= price
	p.weapon_stage = next_stage
	p.weapon_annexes[annex] = true
	_sync_weapon(p)
	p.mag = p.mag_size
	p.reload = 0.0
	_soldiers[id].cooldown = 0.0
	events.append({"type": "weapon_purchase", "id": id, "stage": next_stage, "annex": annex})

func _try_door(id: int) -> void:
	var p: Dictionary = state.players[id]
	for door: Dictionary in Arena.DOORS:
		if state.opened.has(door.id):
			continue
		var rect: Rect2 = door.rect
		var closest: Vector2 = p.pos.clamp(rect.position, rect.end)
		if closest.distance_to(p.pos) > 2.5:
			continue
		_soldiers[id].used = true
		if p.cash < door.price:
			_notice(id, "Il manque %d crédits" % (door.price - p.cash))
			return
		p.cash -= door.price
		state.opened.append(door.id)
		_rebuild_geometry()
		if door.id == 2:
			for teammate: Dictionary in state.players.values():
				_sync_weapon(teammate)
		var chest := _drop_chest(Loot.EXPEDITION_CHESTS[door.id], true, "team")
		events.append({"type": "door", "id": id, "door": door.id, "chest": chest})
		return

func _try_upgrade(id: int, index: int) -> void:
	var p: Dictionary = state.players[id]
	if p.life != "alive" or p.grabbed_by != 0:
		return
	if not Arena.in_armory_range(p.pos, state.armory_pos, state.opened):
		_notice(id, "Approchez de l’armurerie")
		return
	var price := Catalog.cost(index, p.up[index])
	if price < 0:
		_notice(id, "Niveau maximum")
	elif p.cash < price:
		_notice(id, "Il manque %d crédits" % (price - p.cash))
	else:
		p.cash -= price
		p.up[index] += 1
		var old_max: int = p.max_hp
		_sync_equipment(p)
		p.hp += p.max_hp - old_max
		events.append({"type": "upgrade", "id": id, "index": index})

func _notice(id: int, message: String) -> void:
	if _soldiers[id].notice <= 0:
		_soldiers[id].notice = 0.7
		events.append({"type": "notice", "id": id, "text": message})

func _fire(id: int, p: Dictionary, spec: Dictionary, last_bullet := false) -> void:
	var ends := []
	var radial_ends := []
	var perk_ends := []
	var hits := {}
	var arm_hits := {}
	var weapon := _gold_modifiers(p)
	var multiplier: float = (1.0 + Loot.DAMAGE_PER_LEVEL * (p.damage_up + p.up[Catalog.WEAPON_DAMAGE])) * weapon.get("damage", 1.0)
	if state.opened.has(4):
		multiplier *= 1.15
	var damage := roundi(spec.damage * multiplier * Economy.damage_multiplier(p))
	var shot_damage := roundi(damage * (1.0 + 0.50 * Perks.level(p, "last_round"))) if last_bullet else damage
	var pierce: int = spec.pierce + p.up[2] + weapon.get("pierce", 0)
	var pellets: int = spec.pellets + weapon.get("pellets", 0)
	var spread: float = spec.spread * weapon.get("spread", 1.0) * (1.0 - 0.12 * Perks.level(p, "stabilized_barrel"))
	var reach: float = spec.reach * weapon.get("reach", 1.0)
	var forward_requested := 1 + maxi(p.double_level, int(p.double_shot))
	var rear_requested := maxi(p.rear_level, int(p.rear_shot)) * forward_requested
	var budget := floori(float(MAX_WEAPON_RAYS) / pellets)
	var forward := mini(forward_requested, budget)
	var rear := rear_requested
	if rear > 0 and forward + rear > budget:
		forward = clampi(roundi(float(budget * forward_requested) / (forward_requested + rear_requested)), 1, budget - 1)
		rear = budget - forward
	var aims: Array[Vector2] = [p.aim, -p.aim]
	var requested: Array[int] = [forward_requested, rear_requested]
	var served: Array[int] = [forward, rear]
	for side in aims.size():
		var count := served[side]
		if count == 0:
			continue
		var step := minf(0.054, 0.56 / maxi(1, count - 1))
		var side_multiplier := REAR_DAMAGE_FACTOR if side == 1 else 1.0
		var damage_per_ray := shot_damage * requested[side] * side_multiplier / count
		var allocated_damage := 0
		for volley in count:
			var direction := aims[side].rotated((volley - (count - 1) * 0.5) * step)
			for pellet in pellets:
				# Round cumulative damage to keep each side's total across all rays.
				var cumulative_damage := roundi((volley * pellets + pellet + 1) * damage_per_ray)
				var ray_damage := cumulative_damage - allocated_damage
				allocated_damage = cumulative_damage
				# Sample one ray per sector so shotgun pellets fill the cone.
				var angle := spread * (2.0 * (pellet + _rng.randf()) / pellets - 1.0)
				ends.append(_shot_ray(p.pos, direction.rotated(angle), reach, pierce, ray_damage, hits, arm_hits, id, p))
	var main_hits := hits.duplicate()
	var bonus_hits := {}
	var impact: Vector2 = ends[0]
	_shot_perks(id, p, impact, reach, damage, shot_damage, main_hits, bonus_hits, arm_hits, perk_ends)
	if p.fury > 0.0:
		for i in range(1, 8):
			var direction: Vector2 = p.aim.rotated(i * TAU / 8.0)
			radial_ends.append(_shot_ray(p.pos, direction, minf(reach, 15.0), 0, maxi(15, roundi(damage * 0.45)), hits, arm_hits, id))
	events.append({
		"type": "shot", "id": id, "pos": p.pos, "ends": ends, "gold": p.gold,
		"weapon_stage": p.weapon_stage,
		"cosmic": p.cosmic, "fury": p.fury > 0.0, "radial_ends": radial_ends, "perk_ends": perk_ends
	})
	for eid: int in arm_hits:
		_damage_arm(id, eid, arm_hits[eid])
	for eid in hits:
		if p.cosmic:
			var brain: Dictionary = _brains[eid]
			if brain.bleed_time <= 0.0:
				brain.bleed_elapsed = 0.0
			brain.bleed_time = Loot.BLEED_DURATION
			brain.bleed_damage = maxi(4, roundi(hits[eid] * 0.12))
			brain.bleed_owner = id
		_damage_enemy(id, eid, hits[eid])
	for eid: int in bonus_hits:
		if state.enemies.has(eid):
			_damage_enemy(id, eid, bonus_hits[eid])

func _shot_perks(id: int, p: Dictionary, impact: Vector2, reach: float, weapon_damage: int, shot_damage: int, main_hits: Dictionary, bonus_hits: Dictionary, arm_hits: Dictionary, ends: Array) -> void:
	var progress: Dictionary = p.perk_state
	var nearest_hit: int = main_hits.keys().front() if not main_hits.is_empty() else 0
	if Perks.level(p, "side_shot") > 0:
		progress.side_shots = (progress.get("side_shots", 0) + 1) % 5
		if progress.side_shots == 0:
			for angle: float in [-PI / 2.0, PI / 2.0]:
				ends.append(_shot_ray(p.pos, p.aim.rotated(angle), reach, 0, roundi(shot_damage * 0.50), bonus_hits, arm_hits, id))
	if Perks.level(p, "fan_shot") > 0:
		for angle: float in [-20.0, 20.0]:
			ends.append(_shot_ray(p.pos, p.aim.rotated(deg_to_rad(angle)), reach, 0, roundi(shot_damage * 0.30), bonus_hits, arm_hits, id))
	if Perks.level(p, "explosive_charge") > 0:
		progress.explosive_shots = (progress.get("explosive_shots", 0) + 1) % 12
		if progress.explosive_shots == 0:
			events.append({"type": "explosive_charge", "id": id, "pos": impact, "radius": Perks.EXPLOSION_RADIUS})
			# Directly struck enemies count even if the ray stops at their body surface.
			for eid: int in _nearby_enemies(impact, Perks.EXPLOSION_RADIUS):
				bonus_hits[eid] = bonus_hits.get(eid, 0) + roundi(weapon_damage * 0.40)
	if nearest_hit != 0 and Perks.level(p, "ricochet") > 0 and _rng.randf() < 0.20:
		var origin: Vector2 = state.enemies[nearest_hit].pos
		for eid: int in _nearby_enemies(origin, Perks.RICOCHET_RANGE):
			if main_hits.has(eid):
				continue
			bonus_hits[eid] = bonus_hits.get(eid, 0) + roundi(main_hits[nearest_hit] * 0.50)
			events.append({"type": "ricochet", "id": id, "pos": origin, "end": state.enemies[eid].pos})
			break
	if progress.get("electric_ready", INF) <= state.time:
		progress.electric_ready = state.time + Perks.ELECTRIC_PERIOD
		var origin: Vector2 = state.enemies[nearest_hit].pos if nearest_hit != 0 else impact
		var targets: Array[Vector2] = []
		for eid: int in _nearby_enemies(origin, Perks.ELECTRIC_RADIUS).slice(0, 4):
			var enemy: Dictionary = state.enemies[eid]
			if not is_freeze_immune(enemy):
				enemy.electric_until = state.time + 0.7
			bonus_hits[eid] = bonus_hits.get(eid, 0) + roundi(weapon_damage * 0.50)
			targets.append(enemy.pos)
		if not targets.is_empty():
			events.append({"type": "electric_discharge", "id": id, "pos": origin, "targets": targets})
	for eid: int in main_hits:
		var enemy: Dictionary = state.enemies[eid]
		if Perks.level(p, "incendiary") > 0 and _rng.randf() < 0.15:
			var brain: Dictionary = _brains[eid]
			if enemy.get("burn_until", 0.0) <= state.time:
				brain.burn_next = state.time + 1.0
			enemy.burn_until = state.time + 3.0
			brain.burn_damage = maxi(1, roundi(main_hits[eid] * 0.10))
			brain.burn_owner = id
		if not is_freeze_immune(enemy) and Perks.level(p, "cryo") > 0 and _rng.randf() < 0.15:
			enemy.cryo_until = state.time + 2.0

func _nearby_enemies(origin: Vector2, reach: float) -> Array:
	var nearby: Array = []
	for eid: int in state.enemies:
		if _near(origin, state.enemies[eid].pos, reach, 1.15):
			nearby.append(eid)
	nearby.sort_custom(func(a, b): return origin.distance_squared_to(state.enemies[a].pos) < origin.distance_squared_to(state.enemies[b].pos))
	return nearby

func _step_sentinel_drones() -> void:
	if state.phase != "fight":
		return
	for id: int in state.players:
		var p: Dictionary = state.players[id]
		if p.hp <= 0 or Cosmiques.phase(p) or p.perk_state.get("drone_ready", INF) > state.time:
			continue
		var nearby := _nearby_enemies(p.pos, Perks.DRONE_RANGE)
		if nearby.is_empty():
			continue
		var eid: int = nearby.front()
		p.perk_state.drone_ready = state.time + Perks.DRONE_PERIOD
		events.append({"type": "sentinel_shot", "id": id, "pos": p.pos, "end": state.enemies[eid].pos})
		_damage_enemy(id, eid, Perks.DRONE_DAMAGE)

func _update_proximity() -> void:
	for p: Dictionary in state.players.values():
		p.proximity_direction = Vector2.ZERO
		if p.hp <= 0 or Perks.level(p, "proximity_detector") == 0:
			continue
		var shortest := 14.0 * 14.0
		for enemy: Dictionary in state.enemies.values():
			var offset: Vector2 = enemy.pos - p.pos
			var distance := offset.length_squared()
			if distance >= shortest or offset.is_zero_approx():
				continue
			var sight_range: float = Sight.BASE_RADIUS * p.vision
			if state.wendigo_active:
				sight_range = Sight.WENDIGO_VISIBLE_RANGE if enemy.kind == "wendigo" else Sight.WENDIGO_RADIUS
			if distance <= sight_range * sight_range and _cast(p.pos, offset, 1.0) >= 1.0:
				continue
			shortest = distance
			p.proximity_direction = Vector2.from_angle(roundf(offset.angle() / (PI / 4.0)) * (PI / 4.0))

func _knife(id: int, p: Dictionary) -> void:
	events.append({"type": "knife", "id": id, "pos": p.pos, "direction": p.aim, "bowie": p.bowie})
	var best := KNIFE_REACH
	var target_id := 0
	var hit_arm := false
	for eid: int in state.enemies:
		var enemy: Dictionary = state.enemies[eid]
		if enemy.kind == "raclure" and enemy.capture_target != 0 and enemy.capture_target != id:
			var arm_distance := _arm_hit_distance(p.pos, p.aim, best, enemy)
			if arm_distance < best and _cast(p.pos, p.aim, arm_distance) >= arm_distance:
				best = arm_distance
				target_id = eid
				hit_arm = true
		var offset: Vector2 = enemy.pos - p.pos
		var reach := minf(enemy.radius, 0.85) + KNIFE_REACH
		if offset.normalized().dot(p.aim) < 0.5 or not _near(p.pos, enemy.pos, reach, 0.65):
			continue
		var distance := offset.length() - minf(enemy.radius, 0.85)
		if distance < best:
			best = distance
			target_id = eid
			hit_arm = false
	if target_id == 0:
		return
	var enemy: Dictionary = state.enemies[target_id]
	var damage := BOWIE_DAMAGE if p.bowie else KNIFE_DAMAGE
	if hit_arm:
		_damage_arm(id, target_id, damage)
		return
	if p.bowie and enemy.kind == "zombie" and state.wave <= 13:
		damage = maxi(damage, enemy.max_hp)
	_damage_enemy(id, target_id, damage, false, KNIFE_CREDIT_BONUS)

func _shot_ray(origin: Vector2, direction: Vector2, reach: float, pierce: int, damage: int, hits: Dictionary, arm_hits: Dictionary = {}, shooter := 0, shooter_perks: Dictionary = {}) -> Vector2:
	var distance := _cast(origin, direction, reach)
	var targets := []
	for eid in state.enemies:
		var enemy: Dictionary = state.enemies[eid]
		var hit_distance := _body_hit_distance(enemy.pos - origin, direction, enemy.radius)
		if hit_distance < distance:
			targets.append([hit_distance, eid, false])
			if pierce > 0 and enemy.kind in ["wendigo", "symbiote"]:
				var inner_distance: float = (enemy.pos - origin).dot(direction)
				if inner_distance > hit_distance and inner_distance < distance:
					targets.append([inner_distance, eid, false])
		if enemy.kind == "raclure" and enemy.capture_target != 0 and enemy.capture_target != shooter:
			var arm_distance := _arm_hit_distance(origin, direction, distance, enemy)
			if arm_distance < distance:
				targets.append([arm_distance, eid, true])
	targets.sort_custom(func(a, b): return a[0] < b[0])
	var piercing := 0
	var ghost := false
	var predator := false
	if not shooter_perks.is_empty():
		var armor_chance := 0.10 * Perks.level(shooter_perks, "armor_piercing")
		piercing = int(armor_chance > 0.0 and _rng.randf() < armor_chance)
		ghost = Perks.level(shooter_perks, "ghost_shooter") > 0
		predator = Perks.level(shooter_perks, "predator") > 0
	var pierced := {}
	for j in targets.size():
		var eid: int = targets[j][1]
		var arm: bool = targets[j][2]
		var dealt := damage
		if j > pierce and not arm:
			if pierced.has(eid):
				continue
			if piercing > 0:
				piercing -= 1
			elif ghost:
				ghost = false
				dealt = roundi(dealt * 0.7)
			else:
				distance = targets[j][0]
				break
		var enemy: Dictionary = state.enemies[eid]
		if not arm and predator and enemy.hp < enemy.max_hp * 0.30:
			dealt = roundi(dealt * 1.15)
		var damage_by_target := arm_hits if arm else hits
		damage_by_target[eid] = damage_by_target.get(eid, 0) + dealt
		if not arm:
			pierced[eid] = true
		if j >= pierce and (arm or (piercing == 0 and not ghost)):
			distance = targets[j][0]
			break
	return origin + direction * distance

func _arm_start(e: Dictionary) -> Vector2:
	var side := Vector2(e.aim.y, -e.aim.x)
	return e.pos + side * (-1.158 if e.capture_arm == 0 else 1.158) - e.aim * 0.042

func _arm_hit_distance(origin: Vector2, direction: Vector2, reach: float, e: Dictionary) -> float:
	var start: Vector2 = e.arm_base
	var end: Vector2 = e.arm_tip
	if origin.distance_squared_to(Geometry2D.get_closest_point_to_segment(origin, start, end)) <= RACLURE_ARM_RADIUS * RACLURE_ARM_RADIUS:
		return 0.0
	var best := minf(_body_hit_distance(start - origin, direction, RACLURE_ARM_RADIUS), _body_hit_distance(end - origin, direction, RACLURE_ARM_RADIUS))
	var side := start.direction_to(end).orthogonal() * RACLURE_ARM_RADIUS
	for offset: Vector2 in [side, -side]:
		var intersection: Variant = Geometry2D.segment_intersects_segment(origin, origin + direction * reach, start + offset, end + offset)
		if intersection != null:
			best = minf(best, origin.distance_to(intersection))
	return best

func _damage_arm(id: int, eid: int, damage: int) -> void:
	var e: Dictionary = state.enemies[eid]
	var arm: int = e.capture_arm
	if arm < 0:
		return
	var pos: Vector2 = e.arm_base.lerp(e.arm_tip, 0.5)
	e.arm_hp[arm] = maxi(0, e.arm_hp[arm] - damage)
	events.append({"type": "hit", "id": id, "pos": pos, "damage": damage, "bleeding": false})
	if e.arm_hp[arm] == 0:
		events.append({"type": "raclure_arm_break", "id": eid, "arm": arm, "pos": pos})
		_release_capture(eid, e)

func _damage_enemy(id: int, eid: int, damage: int, bleeding := false, credit_bonus := 0) -> void:
	var enemy: Dictionary = state.enemies[eid]
	enemy.hp -= damage
	enemy.hurt = 0.12
	events.append({"type": "hit", "id": id, "pos": enemy.pos, "damage": damage, "bleeding": bleeding})
	if enemy.hp <= 0:
		_kill(id, eid, enemy, credit_bonus)

func _body_hit_distance(offset: Vector2, direction: Vector2, radius: float) -> float:
	var along := offset.dot(direction)
	var lateral := offset.cross(direction)
	if along < 0.0 or absf(lateral) > radius:
		return INF
	return maxf(0.0, along - sqrt(radius * radius - lateral * lateral))

func _kill(killer: int, eid: int, enemy: Dictionary, credit_bonus := 0) -> void:
	if enemy.kind == "raclure":
		_release_capture(eid, enemy)
	state.enemies.erase(eid)
	_brains.erase(eid)
	if enemy.kind == "wendigo":
		state.wendigo_active = false
	if state.players.has(killer):
		state.players[killer].kills += 1
		Perks.on_kill(state.players[killer], state.time)
	for id in state.players:
		var p: Dictionary = state.players[id]
		var reward: int = KILL_REWARD[enemy.kind] + credit_bonus if id == killer else 20
		p.cash += roundi(reward * CREDIT_FACTOR * (1.0 + 0.05 * Perks.level(p, "hazard_pay"))) * (2 if p.cash_buff > 0 else 1)
	events.append({"type": "kill", "pos": enemy.pos, "kind": enemy.kind, "id": killer})
	Economy.record_train_kill(self, killer, enemy)
	_until_drop -= 1
	if _until_drop <= 0:
		_until_drop = _rng.randi_range(10, 16)
		var kind: String = "fury" if _rng.randf() < FURY_DROP_CHANCE else STANDARD_BONUSES[_rng.randi_range(0, STANDARD_BONUSES.size() - 1)]
		_drop_bonus(enemy.pos, kind)
	var squad_defeated: bool = enemy.kind == "elite" and not _pending.has("elite")
	if squad_defeated:
		for foe in state.enemies.values():
			if foe.kind == "elite":
				squad_defeated = false
				break
	if enemy.kind in PERSONAL_CHEST_ENEMIES:
		_drop_chest(enemy.pos, false, "personal")
	elif enemy.kind in LARGE_ENEMIES or squad_defeated:
		_drop_chest(enemy.pos, false, "team", Loot.roll_rarity(_rng, "epic"))
	elif enemy.kind in ["zombie", "runner", "dog"] and _rng.randf() < Loot.CHEST_DROP_CHANCE:
		_drop_chest(enemy.pos)

func _drop_bonus(pos: Vector2, kind: String) -> void:
	_serial += 1
	state.drops[_serial] = {"pos": pos, "kind": kind, "ttl": 17.0}

func _drop_chest(pos: Vector2, expedition := false, scope := "personal", rarity := "") -> int:
	_serial += 1
	var drop := {"pos": pos, "kind": "chest", "ttl": Loot.CHEST_LIFETIME, "scope": scope, "owner": 0}
	if not rarity.is_empty():
		drop.rarity = rarity
	if expedition:
		drop.ttl = Loot.EXPEDITION_LIFETIME
		drop.expedition = true
	state.drops[_serial] = drop
	return _serial

func _step_drops(dt: float) -> void:
	for key in state.drops.keys():
		var drop: Dictionary = state.drops[key]
		if not drop.get("permanent", false):
			drop.ttl -= dt
			if drop.ttl <= 0:
				state.drops.erase(key)
				continue
		if drop.kind == "chest":
			var id := _first_contact(drop.pos, Loot.CHEST_RANGE)
			if id != 0:
				_open_chest(id, key, drop)
			continue
		var id := _first_contact(drop.pos, 1.25)
		if id == 0:
			_pull_bonus(drop, dt)
			id = _first_contact(drop.pos, 1.25)
		if id == 0:
			continue
		var p: Dictionary = state.players[id]
		var duration: float = Catalog.BONUSES[drop.kind].duration
		match drop.kind:
			"heal": p.hp = mini(p.max_hp, p.hp + GROUND_HEAL)
			"freeze": state.freeze = duration
			"cash": p.cash_buff = duration
			"fury":
				p.fury = duration
				p.mag = p.mag_size
				p.reload = 0.0
			_: p[drop.kind] = duration
		events.append({"type": "pickup", "id": id, "kind": drop.kind})
		state.drops.erase(key)

func _pull_bonus(drop: Dictionary, dt: float) -> void:
	var nearest := 25.0
	var target: Dictionary = {}
	for p: Dictionary in state.players.values():
		if p.life != "alive" or p.grabbed_by != 0 or Perks.level(p, "magnetic_field") == 0:
			continue
		var distance: float = p.pos.distance_squared_to(drop.pos)
		if distance <= nearest and _near(p.pos, drop.pos, 5.0, 0.65):
			nearest = distance
			target = p
	if not target.is_empty():
		drop.pos = drop.pos.move_toward(target.pos, 8.0 * dt)

func _first_contact(pos: Vector2, reach: float) -> int:
	for id: int in state.players:
		var p: Dictionary = state.players[id]
		if p.life == "alive" and p.grabbed_by == 0 and _near(p.pos, pos, reach, 0.65):
			return id
	return 0

func _near(from: Vector2, to: Vector2, reach: float, height_delta: float) -> bool:
	return from.distance_squared_to(to) <= reach * reach and absf(Arena.ground_height(from) - Arena.ground_height(to)) <= height_delta and _cast(from, to - from, 1.0) >= 1.0

func _open_chest(id: int, chosen: int, drop: Dictionary) -> void:
	state.drops.erase(chosen)
	var p: Dictionary = state.players[id]
	var scope: String = drop.get("scope", "personal")
	var recipients: Array = state.players.keys() if scope == "team" else [id]
	var members := recipients.map(func(member: int): return state.players[member])
	var rarity: String = drop.get("rarity", "")
	if rarity.is_empty():
		rarity = Loot.roll_rarity(_rng)
	var reward := Loot.roll_reward(rarity, members, _rng)
	for member: Dictionary in members:
		_apply_chest_reward(member, rarity, reward)
	events.append({
		"type": "loot", "id": id, "rarity": rarity, "reward": reward, "pos": drop.pos,
		"drop": chosen, "weapon": p.weapon_name,
		"roll_unlocked": reward == "roll", "expedition": drop.get("expedition", false),
		"scope": scope, "owner": 0 if scope == "team" else id, "recipients": recipients
	})

func _throw(id: int, p: Dictionary, kind: String) -> void:
	var direction: Vector2 = p.aim
	var distance := maxf(0.0, _cast(p.pos, direction, 7.5, 0.16) - 0.08)
	var target: Vector2 = p.pos + direction * distance
	var flight_duration := maxf(0.15, distance / 15.0)
	_serial += 1
	state.throwables[_serial] = {
		"kind": kind, "pos": p.pos, "origin": p.pos, "target": target,
		"flight": flight_duration, "flight_duration": flight_duration,
		"ttl": flight_duration + (DECOY_DURATION if kind == "decoy" else 0.0),
		"armed": false, "owner": id
	}
	events.append({"type": "throw", "kind": kind, "id": id, "pos": p.pos, "target": target})

func _step_throwables(dt: float) -> void:
	for uid: int in state.throwables.keys():
		var item: Dictionary = state.throwables[uid]
		item.ttl = maxf(0.0, item.ttl - dt)
		if not item.armed:
			item.flight = maxf(0.0, item.flight - dt)
			item.pos = item.origin.lerp(item.target, 1.0 - item.flight / item.flight_duration)
			if item.flight > 0.0:
				continue
			if item.kind == "grenade":
				_explode(item)
				state.throwables.erase(uid)
				continue
			item.armed = true
			events.append({"type": "decoy_start", "kind": item.kind, "id": item.owner, "pos": item.pos})
		if item.ttl <= 0.0:
			events.append({"type": "decoy_end", "kind": item.kind, "id": item.owner, "pos": item.pos})
			state.throwables.erase(uid)

func _explode(item: Dictionary) -> void:
	events.append({"type": "explosion", "kind": item.kind, "id": item.owner, "pos": item.pos, "radius": GRENADE_RADIUS})
	var damage := GRENADE_DAMAGE + roundi(38 * pow(maxi(0, state.wave - 1), 1.10))
	for eid: int in state.enemies.keys():
		var victim: Dictionary = state.enemies[eid]
		if victim.kind == "raclure" and victim.capture_target != 0 and victim.capture_target != item.owner:
			var arm_point := Geometry2D.get_closest_point_to_segment(item.pos, _arm_start(victim), state.players[victim.capture_target].pos)
			if _near(item.pos, arm_point, GRENADE_RADIUS, 1.8):
				var arm_fraction: float = item.pos.distance_to(arm_point) / GRENADE_RADIUS
				_damage_arm(item.owner, eid, roundi(damage * lerpf(1.0, 0.44, arm_fraction)))
		if _near(item.pos, victim.pos, GRENADE_RADIUS, 1.8):
			var fraction: float = item.pos.distance_to(victim.pos) / GRENADE_RADIUS
			_damage_enemy(item.owner, eid, roundi(damage * lerpf(1.0, 0.44, fraction)))

func _apply_chest_reward(p: Dictionary, rarity: String, reward: String) -> String:
	if not Loot.reward_is_available(reward, [p]):
		reward = "shield"
	var item: Dictionary = Loot.REWARDS[reward]
	if item.has("perk"):
		Perks.acquire(p, reward, state.time)
	var unlock: String = item.get("unlock", "")
	if not unlock.is_empty():
		p[unlock] = true
	if item.has("level"):
		p[item.level] += 1
	if item.get("active", false) or reward == "roll":
		Cosmiques.acquire(p, reward)
	if rarity == "cosmic":
		p.cosmic_weapon_pending = true
		_sync_weapon(p)
	if reward in ["rear_shot", "double_shot"]:
		p[reward] = true
	if reward in ["gold_weapon", "reload_up", "extended_mag"]:
		_sync_weapon(p)
		p.mag = mini(p.mag, p.mag_size)
		p.reload = minf(p.reload, p.reload_time)
	elif reward == "reinforced_vest":
		var old_max: int = p.max_hp
		_sync_equipment(p)
		if p.hp > 0:
			p.hp += p.max_hp - old_max
	elif reward == "hardened":
		_sync_equipment(p)
	elif reward == "fast_revive":
		p.revive_seconds = FAST_REVIVE_SECONDS
	elif reward == "combat_medic":
		p.revive_seconds = minf(p.revive_seconds, MEDIC_REVIVE_SECONDS)
	elif reward == "decoy":
		p.decoy_refill_wave = state.wave + DECOY_REFILL_INTERVAL
	if item.has("damage"):
		p.damage_up = mini(p.damage_up + item.damage, Loot.DAMAGE_MAX_LEVEL)
	if item.has("heal"):
		p.hp = mini(p.hp + item.heal, p.max_hp)
	if item.has("stock"):
		var stock: String = item.stock
		p[stock] = mini(p[stock] + 1, item.max_stock)
	if item.has("shield"):
		p.shield = maxf(p.shield, item.shield)
	p.loot_rarity = rarity
	p.loot_reward = reward
	return reward

func _can_revive(reviver: int, p: Dictionary, inputs: Dictionary) -> bool:
	if not state.players.has(reviver) or not inputs.get(reviver, {}).get("action", false):
		return false
	var teammate: Dictionary = state.players[reviver]
	return (teammate.life == "alive" and teammate.grabbed_by == 0 and teammate.reviving == 0 and teammate.roll_time <= 0.0
		and _near(teammate.pos, p.pos, REVIVE_RANGE, 0.65))

func _revive_nearby(inputs: Dictionary, dt: float) -> void:
	for id in state.players:
		var p: Dictionary = state.players[id]
		if p.life != "down":
			continue
		var ready: float = p.perk_state.get("second_chance_at", INF)
		if ready <= state.time + 0.000001:
			p.second_chance_used = true
			_revive(id, id, 0.30)
			continue
		var reviver: int = p.reviver
		if not _can_revive(reviver, p, inputs):
			reviver = 0
			for teammate_id in state.players:
				if _can_revive(teammate_id, p, inputs):
					reviver = teammate_id
					break
		p.reviver = reviver
		if reviver != 0:
			state.players[reviver].reviving = id
			p.revive += dt / state.players[reviver].revive_seconds
			if p.revive >= 1.0 - 0.00000001:
				_revive(id, reviver)
		else:
			p.revive = 0.0
			p.bleedout = maxf(0.0, p.bleedout - dt)
			if p.bleedout <= 0.00000001:
				_die(id)

func _second_chance_pending() -> bool:
	return state.players.values().any(func(p): return p.life == "down" and p.perk_state.has("second_chance_at"))

func _revive(id: int, reviver: int, fraction := 0.5) -> void:
	var p: Dictionary = state.players[id]
	p.life = "alive"
	p.revive = 0.0
	p.reviver = 0
	p.bleedout = 0.0
	p.hp = floori(p.max_hp * fraction)
	p.perk_state.erase("second_chance_at")
	p.down_sidearm = false
	p.sidearm_mag = 0
	p.sidearm_reload = 0.0
	p.regen_delay = 0.0
	p.shield = 2.0
	events.append({"type": "revive", "id": id, "by": reviver, "pos": p.pos})

func _die(id: int) -> void:
	var p: Dictionary = state.players[id]
	_release_player(id)
	state.beacons.erase(id)
	p.life = "dead"
	p.bleedout = 0.0
	p.revive = 0.0
	p.reviver = 0
	p.reload = 0.0
	p.mag = 0
	_reset_progression(p)
	_sync_weapon(p)
	events.append({"type": "death", "id": id, "pos": p.pos})

func _respawn(id: int) -> void:
	var p: Dictionary = state.players[id]
	p.life = "alive"
	p.pos = _soldiers[id].spawn
	p.hp = p.max_hp
	p.mag = p.mag_size
	p.hurt = 0.0
	p.shield = 2.0
	_soldiers[id].cooldown = 0.0
	_soldiers[id].knife_cooldown = 0.0
	events.append({"type": "respawn", "id": id, "pos": p.pos})

func _wendigo_sites() -> Array[Dictionary]:
	var sites: Array[Dictionary] = []
	var start := _nearest_free(_boss_grid, Arena.STARTS[0])
	for point: Dictionary in Arena.SPAWNS:
		if not Arena.room_is_open(point.room, state.opened):
			continue
		var cell := Vector2i((point.pos / CELL).round())
		if not _boss_grid.is_point_solid(cell) and not _boss_grid.get_id_path(start, cell).is_empty():
			sites.append(point)
	return sites

func _separate_players(alive: Array) -> void:
	var sites := _wendigo_sites()
	var chosen: Array[Vector2] = []
	var chosen_rooms: Array[int] = []
	for p: Dictionary in alive:
		if sites.is_empty():
			break
		var best_index := _rng.randi_range(0, sites.size() - 1)
		if not chosen.is_empty():
			var best_distance := -1.0
			var best_new_room := false
			for i in sites.size():
				var new_room := not chosen_rooms.has(sites[i].room)
				if best_new_room and not new_room:
					continue
				var distance := INF
				for other in chosen:
					distance = minf(distance, sites[i].pos.distance_squared_to(other))
				if new_room != best_new_room or distance > best_distance:
					best_index = i
					best_distance = distance
					best_new_room = new_room
		var site: Dictionary = sites.pop_at(best_index)
		p.pos = site.pos
		chosen.append(p.pos)
		chosen_rooms.append(site.room)

func _spawn(kind: String, alive: Array, spawn_pos := Vector2.INF, escort := 0) -> void:
	var pos := _spawn_site(kind, alive) if spawn_pos == Vector2.INF else spawn_pos
	var level: int = state.wave - 1
	var squad_scale: float = 1.0 + 0.68 * (state.players.size() - 1)
	var health := 63 + 15 * level + roundi(pow(level, 1.25))
	var speed := minf(5.5, 3.15 + level * 0.16) * _rng.randf_range(0.86, 1.20)
	var damage := 15 + mini(15, level)
	var late_waves := maxi(0, level - 8)
	var scale := 1.0
	var radius := 0.47
	var collision_radius := BOSS_RADIUS if kind in LARGE_ENEMIES else MOB_RADIUS
	var variant := ""
	match kind:
		"zombie":
			var roll := _rng.randf()
			if roll < 0.10:
				variant = "blocker"
			elif roll < 0.22:
				variant = "wrapped"
		"big_brother":
			health = roundi(health * 2.8 + 50)
			speed *= 0.84
			damage += 11
			radius = 0.74
			collision_radius = 0.57
			scale = 1.65
		"draugr":
			health = roundi((540 + 52 * level) * squad_scale)
			speed = minf(6.7, 4.1 + level * 0.13)
			damage += 22
			radius = 0.66
			collision_radius = 0.51
			scale = 1.32
		"white_lady":
			health = roundi((410 + 61 * level) * squad_scale)
			speed = minf(7.7, 4.4 + level * 0.16)
			damage += 20
			radius = 0.60
			collision_radius = 0.45
			scale = 1.24
		"little_lady":
			health = 46 + 10 * level
			speed = minf(8.0, 5.3 + level * 0.14)
			damage = 10 + mini(14, level)
			radius = 0.36
			collision_radius = 0.30
			scale = 0.62
		"dog":
			health = 38 + 9 * level
			speed = minf(6.7, 4.9 + level * 0.1)
			damage = 11 + mini(12, level)
			if _rng.randf() < 0.10:
				variant = "two_headed"
		"runner":
			health = 46 + 13 * level + roundi(pow(level, 1.20))
			speed = minf(6.8, 4.75 + level * 0.13) * _rng.randf_range(0.88, 1.15)
		"boss":
			health = roundi((1550 + state.wave * 205) * squad_scale)
			speed = minf(4.55, 2.6 + level * 0.12)
			damage = 48 + mini(22, level)
			radius = 0.88
		"wendigo":
			health = roundi((3000 + 415 * level + 31 * level * level) * squad_scale)
			speed = 7.7 * Catalog.BASE_SPEED_FACTOR
			damage = 33 + mini(35, level)
			radius = 0.94
		"symbiote":
			health = roundi((2200 + 255 * level + 18 * level * level) * squad_scale)
			speed = minf(3.9, 2.8 + level * 0.08)
			damage = 50 + mini(22, level)
			scale = 1.24
			radius = 1.20
		"raclure":
			health = roundi((1450 + 205 * state.wave + 6 * level * level) * squad_scale)
			speed = minf(3.45, 2.55 + level * 0.055)
			radius = 1.26
			collision_radius = 0.92
			scale = 5.0
		"elite":
			health = roundi((195 + state.wave * 23) * (1.0 + 0.18 * (state.players.size() - 1)))
			speed = minf(4.5, 3.2 + level * 0.07)
			damage = 26 + mini(14, level)
	if kind in LARGE_ENEMIES or kind == "elite":
		health = roundi(health * 1.35)
		damage = roundi(damage * 1.12)
	health += roundi(pow(late_waves, 1.24) * (12.0 if kind in LARGE_ENEMIES else 6.0))
	speed *= 1.0 + minf(0.25, late_waves * 0.014)
	damage += mini(28, late_waves)
	_serial += 1
	var eid := _serial
	state.enemies[eid] = {
		"kind": kind, "pos": pos, "aim": pos.direction_to(alive[0].pos),
		"hp": health, "max_hp": health, "hurt": 0.0, "windup": 0.0, "windup_target": pos, "fire_reach": 0.0,
		"radius": radius, "scale": scale, "absorbed": 0, "hidden": false, "variant": variant,
		"dash_time": 0.0, "melee_time": 0.0,
		"infested_room": -1, "infested_pos": pos, "infested_radius": 0.0
	}
	_brains[_serial] = {
		"speed": speed, "base_speed": speed, "damage": damage, "route": 0.0,
		"attack": _rng.randf_range(0.25, 1.10) if kind == "elite" else 0.0,
		"waypoint": pos, "radius": collision_radius, "escort": escort,
		"bleed_time": 0.0, "bleed_elapsed": 0.0, "bleed_damage": 0, "bleed_owner": 0,
		"feed_timer": 0.0, "food": 0, "infest_attack": 0.0, "age": 0.0, "aggro_boss": 0
	}
	if kind in ["zombie", "runner"]:
		_brains[_serial].pace_phase = _rng.randf_range(0.0, TAU)
		_brains[_serial].pace_frequency = _rng.randf_range(1.7, 3.1)
	if kind == "wendigo":
		_brains[_serial].target = 0
		_brains[_serial].retarget = 0.0
		_brains[_serial].dash_hits = []
		state.wendigo_active = true
		events.append({"type": "wendigo_spawn", "id": _serial, "pos": pos})
	elif kind == "raclure":
		var arm_health := roundi((105 + level * 18) * (1.0 + 0.20 * (state.players.size() - 1)))
		var raclure: Dictionary = state.enemies[_serial]
		raclure.capture_target = 0
		raclure.capture_arm = -1
		raclure.arm_base = pos
		raclure.arm_tip = pos
		raclure.arm_progress = 0.0
		raclure.arm_hp = [arm_health, arm_health]
		raclure.arm_max_hp = [arm_health, arm_health]
		_brains[_serial].next_arm = 0
		_brains[_serial].capture_time = 0.0

	elif kind == "white_lady":
		for index in WHITE_LADY_ESCORT:
			var offset := Vector2.from_angle(index * TAU / WHITE_LADY_ESCORT) * 1.25
			_spawn("little_lady", alive, _slide(pos, offset, MOB_RADIUS), eid)

func _spawn_site(kind: String, alive: Array) -> Vector2:
	var pos: Vector2 = Arena.STARTS[0]
	var best := -INF
	var sites: Array = _wendigo_sites() if kind == "wendigo" else Arena.SPAWNS
	var enemies: Array = state.enemies.values()
	var fighting_in_bunker := kind in Economy.TRAIN_ZOMBIES and not Economy.train_charged(state) \
		and alive.any(func(player: Dictionary): return Arena.TRAIN_CHAMBER.has_point(player.pos))
	for point: Dictionary in sites:
		if not Arena.room_is_open(point.room, state.opened):
			continue
		var distance := INF
		for p: Dictionary in alive:
			distance = minf(distance, point.pos.distance_to(p.pos))
		var score := _rng.randf_range(0, 7) - absf(distance - 14) * 0.35
		if fighting_in_bunker and point.room == Arena.BUNKER:
			score += 7.0
		if distance < 8:
			score -= (8 - distance) * 5
		for other: Dictionary in enemies:
			if other.pos.distance_squared_to(point.pos) < 2.25:
				score -= 10
		if score > best:
			pos = point.pos
			best = score
	return pos

func _step_enemies(alive: Array, dt: float) -> void:
	for eid: int in state.enemies.keys():
		_step_bleeding(eid, dt)
		if state.enemies.has(eid):
			_step_burn(eid)
	for eid: int in state.enemies.keys():
		if state.enemies.has(eid) and state.enemies[eid].kind == "symbiote":
			_feed_symbiote(eid, alive, dt)
	var ids: Array = state.enemies.keys()
	var pushes := _horde_separation(ids)
	var decoys: Array = state.throwables.values().filter(func(item): return item.kind == "decoy" and item.armed)
	for i in ids.size():
		var e: Dictionary = state.enemies[ids[i]]
		e.hurt = maxf(0.0, e.hurt - dt)
		e.melee_time = maxf(0.0, e.melee_time - dt)
		if not is_freeze_immune(e) and (state.freeze > 0.0 or e.get("electric_until", 0.0) > state.time):
			continue
		var ai: Dictionary = _brains[ids[i]]
		if e.variant == "wrapped":
			ai.age += dt
			var interval := maxf(0.1, wrapped_speed_interval)
			ai.speed = ai.base_speed * (0.66 if fposmod(ai.age, interval * 2.0) < interval else 1.48)
		elif e.kind in ["zombie", "runner"]:
			ai.age += dt
			var pace := 0.16 if e.kind == "runner" else 0.10
			ai.speed = ai.base_speed * (1.0 + pace * sin(ai.pace_phase + ai.age * ai.pace_frequency))
		var aggro_target := 0
		if ai.aggro_boss != 0:
			aggro_target = state.enemies.get(ai.aggro_boss, {}).get("capture_target", 0)
			if aggro_target == 0:
				ai.aggro_boss = 0
		if aggro_target == 0 and Cosmiques.is_zombie(e) and not decoys.is_empty():
			var lure := _nearest_decoy(e.pos, decoys, e.kind == "dog")
			if not lure.is_empty():
				_chase_point(e, ai, lure.pos, pushes[i], dt, 1.0)
				continue
		if ai.escort != 0 and state.enemies.has(ai.escort):
			var leader: Dictionary = state.enemies[ai.escort]
			var formation := Vector2.from_angle(float(ids[i] % WHITE_LADY_ESCORT) * TAU / WHITE_LADY_ESCORT)
			var destination := _slide(leader.pos, formation.rotated(leader.aim.angle()) * 1.45, ai.radius)
			if not alive.any(func(p): return e.pos.distance_squared_to(p.pos) < 4.0):
				_chase_point(e, ai, destination, pushes[i], dt, 0.25)
				continue
		if e.kind == "symbiote" and e.windup <= 0.0 and state.enemies.has(ai.food):
			_chase_point(e, ai, state.enemies[ai.food].pos, pushes[i], dt, 0.0)
			continue
		var nearest := INF
		var target: Dictionary = {}
		for id: int in state.players:
			var p: Dictionary = state.players[id]
			if p.hp == 0:
				continue
			var distance: float = p.pos.distance_to(e.pos)
			if distance < nearest or id == aggro_target:
				target = p
				nearest = distance
			if id == aggro_target:
				break
		if target.is_empty():
			return
		if e.kind == "wendigo":
			_hunt_wendigo(e, ai, target, alive, pushes[i], dt)
			continue
		if e.kind == "raclure":
			_hunt_raclure(ids[i], e, ai, target, alive, pushes[i], dt)
			continue
		_hunt(e, ai, target, alive, nearest, pushes[i], dt)

func _horde_separation(ids: Array) -> PackedVector2Array:
	var pushes := PackedVector2Array()
	pushes.resize(ids.size())
	var cells := {}
	var locations: Array[Vector2i] = []
	for index in ids.size():
		var p: Vector2 = state.enemies[ids[index]].pos
		var cell := Vector2i((p / HORDE_CELL).floor())
		locations.append(cell)
		if not cells.has(cell):
			cells[cell] = []
		cells[cell].append(index)
	for index in ids.size():
		var e: Dictionary = state.enemies[ids[index]]
		if not is_freeze_immune(e) and (state.freeze > 0.0 or e.get("electric_until", 0.0) > state.time):
			continue
		var radius: float = _brains[ids[index]].radius
		for x in range(-1, 2):
			for y in range(-1, 2):
				for neighbor: int in cells.get(locations[index] + Vector2i(x, y), []):
					if neighbor <= index:
						continue
					var offset: Vector2 = e.pos - state.enemies[ids[neighbor]].pos
					var spread: float = radius + _brains[ids[neighbor]].radius + 0.08
					if offset.length_squared() >= spread * spread:
						continue
					var overlap := spread - offset.length()
					var push := (offset.normalized() if offset != Vector2.ZERO else Vector2.RIGHT) * overlap * 7.0
					pushes[index] += push
					pushes[neighbor] -= push
	return pushes

static func is_freeze_immune(e: Dictionary) -> bool:
	return e.kind in LARGE_ENEMIES or e.kind in PERSONAL_CHEST_ENEMIES or e.kind == "elite"

func _is_boss(e: Dictionary) -> bool:
	return is_freeze_immune(e)

func _enemy_slow(e: Dictionary) -> float:
	return 1.0 if is_freeze_immune(e) else minf(Perks.slow_factor(e, state.time), Cosmiques.slow_factor(e, state.time))

func _step_burn(eid: int) -> void:
	var e: Dictionary = state.enemies[eid]
	var brain: Dictionary = _brains[eid]
	if not brain.has("burn_next"):
		return
	var until := minf(state.time, e.burn_until)
	if brain.burn_next <= until + 0.000001:
		var ticks := 1 + floori(until + 0.000001 - brain.burn_next)
		brain.burn_next += ticks
		_damage_enemy(brain.burn_owner, eid, brain.burn_damage * ticks, true)
	if e.burn_until <= state.time:
		brain.erase("burn_next")

func _step_bleeding(eid: int, dt: float) -> void:
	var ai: Dictionary = _brains[eid]
	if ai.bleed_time <= 0.0:
		return
	var elapsed := minf(dt, ai.bleed_time)
	ai.bleed_time = maxf(0.0, ai.bleed_time - elapsed)
	ai.bleed_elapsed += elapsed
	var ticks := floori((ai.bleed_elapsed + 0.000001) / Loot.BLEED_INTERVAL)
	if ticks > 0:
		ai.bleed_elapsed -= ticks * Loot.BLEED_INTERVAL
		_damage_enemy(ai.bleed_owner, eid, ai.bleed_damage * ticks, true)

func _nearest_decoy(pos: Vector2, decoys: Array, cosmic_only := false) -> Dictionary:
	var best := DECOY_RANGE * DECOY_RANGE
	var result := {}
	for item: Dictionary in decoys:
		if cosmic_only and not item.get("cosmic", false):
			continue
		var distance := pos.distance_squared_to(item.pos)
		if distance < best:
			best = distance
			result = item
	return result

func _route_velocity(pos: Vector2, destination: Vector2, ai: Dictionary, dt: float) -> Vector2:
	ai.route -= dt
	if ai.route <= 0.0:
		ai.route = _rng.randf_range(0.18, 0.31)
		ai.waypoint = _waypoint(pos, destination, ai.radius)
	var offset: Vector2 = ai.waypoint - pos
	return offset.limit_length(ai.speed * dt) / dt

func _chase_point(e: Dictionary, ai: Dictionary, destination: Vector2, push: Vector2, dt: float, stopping_range: float) -> void:
	var movement := push
	var direction: Vector2 = e.pos.direction_to(destination)
	if e.pos.distance_squared_to(destination) > stopping_range * stopping_range:
		var velocity := _route_velocity(e.pos, destination, ai, dt)
		direction = velocity.normalized()
		movement += velocity
	else:
		ai.route = 0.0
	if not direction.is_zero_approx():
		e.aim = direction
	e.pos = _slide(e.pos, movement.limit_length(ai.speed) * dt * _enemy_slow(e), ai.radius)

func _feed_symbiote(eid: int, alive: Array, dt: float) -> void:
	var e: Dictionary = state.enemies[eid]
	var ai: Dictionary = _brains[eid]
	var grown_radius := minf(SYMBIOTE_BODY_RADIUS, BOSS_RADIUS + e.absorbed * 0.075)
	if grown_radius > ai.radius and _cast(e.pos, Vector2.ZERO, 1.0, grown_radius) >= 1.0:
		ai.radius = grown_radius
		ai.route = 0.0
	ai.food = 0
	ai.feed_timer = maxf(0.0, ai.feed_timer - dt)
	ai.infest_attack = maxf(0.0, ai.infest_attack - dt)
	if e.infested_room >= 0 and ai.infest_attack <= 0.0:
		ai.infest_attack = 0.65
		for p: Dictionary in alive:
			if Arena.room_at(p.pos) == e.infested_room and _near(e.infested_pos, p.pos, e.infested_radius, 0.85):
				_hurt(p, 8 + e.absorbed * 2)
	if e.absorbed >= SYMBIOTE_MAX_FEEDS or e.windup > 0.0:
		return
	var room := Arena.room_at(e.pos)
	var best := 10.0
	for other_id: int in state.enemies:
		var other: Dictionary = state.enemies[other_id]
		if other.kind not in ["zombie", "runner"] or Arena.room_at(other.pos) != room:
			continue
		var distance: float = e.pos.distance_to(other.pos)
		if distance < best:
			best = distance
			ai.food = other_id
	if ai.food == 0 or ai.feed_timer > 0.0:
		return
	var prey: Dictionary = state.enemies[ai.food]
	if not _near(e.pos, prey.pos, minf(e.radius + 0.75, 4.5), 1.0):
		return
	state.enemies.erase(ai.food)
	_brains.erase(ai.food)
	ai.food = 0
	ai.feed_timer = 0.48
	var growth := roundi(prey.max_hp * 1.8) + 100
	e.hp += growth
	e.max_hp += growth
	e.absorbed += 1
	e.scale += SYMBIOTE_GROWTH
	e.radius += 0.32
	if e.absorbed == 4:
		e.infested_room = room
		e.infested_pos = e.pos
	if e.infested_room >= 0:
		e.infested_radius = 4.5 + float(e.absorbed - 4) * 2.1
	events.append({"type": "absorb", "kind": e.kind, "id": eid, "pos": prey.pos, "scale": e.scale})

func _hunt(e: Dictionary, ai: Dictionary, target: Dictionary, alive: Array, distance: float, push: Vector2, dt: float) -> void:
	ai.attack = maxf(0, ai.attack - dt)
	if e.kind == "elite":
		_hunt_elite(e, ai, target, alive, distance, push, dt)
		return
	if e.windup > 0:
		e.windup = maxf(0, e.windup - dt)
		if e.windup <= 0:
			var radius := SMASH_RADIUS
			if e.kind == "symbiote":
				radius += e.absorbed * 0.30
			events.append({"type": "smash", "kind": e.kind, "pos": e.pos, "radius": radius})
			for p: Dictionary in alive:
				if _near(e.pos, p.pos, radius, 1.15):
					_hurt(p, ai.damage)
			ai.attack = 2.4
		return
	var boss: bool = e.kind in LARGE_ENEMIES
	var direction: Vector2 = e.pos.direction_to(target.pos)
	var melee_range := 3.15 if boss else maxf(1.06, ai.radius + PLAYER_RADIUS + 0.20)
	if e.kind == "symbiote":
		melee_range += e.absorbed * 0.28
	var can_reach := _near(e.pos, target.pos, melee_range, 0.95)
	if can_reach and ai.attack == 0:
		if boss:
			e.windup = 1.2
			e.aim = direction
			e.windup_target = e.pos
			return
		if not (Cosmiques.is_zombie(e) and Cosmiques.phase(target)):
			_hurt(target, ai.damage)
		e.melee_time = 0.32
		ai.attack = 0.9 if e.kind == "dog" else 1.05
	var velocity := Vector2.ZERO
	if can_reach and distance < ai.radius + 0.53:
		ai.route = 0.0
		velocity = -direction * maxf(0, ai.radius + PLAYER_RADIUS - distance) * 4.0
	else:
		var destination: Vector2 = target.pos
		if ai.route <= dt and (e.variant == "blocker" or e.variant == "two_headed") and distance > 2.8:
			var lead := 0.78 if e.variant == "blocker" else 0.58
			destination = _slide(target.pos, (target.velocity * lead).limit_length(4.0), PLAYER_RADIUS)
		velocity = _route_velocity(e.pos, destination, ai, dt)
		direction = velocity.normalized()
	if not direction.is_zero_approx():
		e.aim = direction
	var motion := (velocity + push).limit_length(ai.speed) * dt * _enemy_slow(e)
	e.pos = _slide(e.pos, motion, ai.radius)

func _hunt_raclure(eid: int, e: Dictionary, ai: Dictionary, target: Dictionary, alive: Array, push: Vector2, dt: float) -> void:
	if e.capture_target != 0:
		var prisoner: Dictionary = state.players.get(e.capture_target, {})
		if prisoner.is_empty() or prisoner.hp <= 0:
			_release_capture(eid, e)
			return
		ai.capture_time += dt
		e.arm_base = _arm_start(e)
		e.arm_progress = minf(1.0, ai.capture_time / RACLURE_ARM_EXTENSION)
		e.arm_tip = e.arm_base.lerp(prisoner.pos, e.arm_progress)
		if ai.capture_time >= RACLURE_SOLO_ESCAPE:
			var free_ally := alive.any(func(p): return p.hp > 0 and p.grabbed_by == 0)
			if not free_ally:
				_release_capture(eid, e)
		return
	ai.attack = maxf(0.0, ai.attack - dt)
	var arm: int = ai.next_arm
	if e.arm_hp[arm] <= 0:
		arm = 1 - arm
	if e.arm_hp[arm] > 0 and ai.attack <= 0.0 and target.grabbed_by == 0 and target.roll_time <= 0.0 and not Economy.is_protected(state, target.pos) and _near(e.pos, target.pos, RACLURE_REACH, 0.95):
		var target_id: int = state.players.find_key(target)
		e.capture_target = target_id
		e.capture_arm = arm
		ai.next_arm = 1 - arm
		ai.capture_time = 0.0
		target.grabbed_by = eid
		target.velocity = Vector2.ZERO
		target.reviving = 0
		_soldiers[target_id].used = true
		var direction: Vector2 = e.pos.direction_to(target.pos)
		if direction != Vector2.ZERO:
			e.aim = direction
		e.arm_base = _arm_start(e)
		e.arm_tip = e.arm_base
		e.arm_progress = 0.0
		for other_id: int in state.enemies:
			var other: Dictionary = state.enemies[other_id]
			if other.kind in ["zombie", "runner"] and e.pos.distance_squared_to(other.pos) <= RACLURE_CRY_RANGE * RACLURE_CRY_RANGE:
				_brains[other_id].aggro_boss = eid
				_brains[other_id].route = 0.0
		events.append({"type": "raclure_grab", "id": eid, "target": target_id, "arm": arm, "pos": e.pos})
		return
	if ai.attack <= 0.0 and _near(e.pos, target.pos, 1.65, 0.95):
		_hurt(target, 24 + mini(24, state.wave))
		e.melee_time = 0.32
		ai.attack = 1.25
	_chase_point(e, ai, target.pos, push, dt, 1.05)

func _release_player(id: int) -> void:
	var player: Dictionary = state.players.get(id, {})
	var eid: int = player.get("grabbed_by", 0)
	if eid != 0 and state.enemies.has(eid):
		_release_capture(eid, state.enemies[eid])

func _release_capture(eid: int, e: Dictionary) -> void:
	var target_id: int = e.capture_target
	if target_id == 0:
		return
	if state.players.has(target_id):
		state.players[target_id].grabbed_by = 0
	e.capture_target = 0
	e.capture_arm = -1
	e.arm_progress = 0.0
	e.arm_tip = e.arm_base
	_brains[eid].attack = 4.5
	for ai: Dictionary in _brains.values():
		if ai.aggro_boss == eid:
			ai.aggro_boss = 0
			ai.route = 0.0
	events.append({"type": "raclure_release", "id": eid, "target": target_id, "pos": e.pos})

func _hunt_wendigo(e: Dictionary, ai: Dictionary, nearest: Dictionary, alive: Array, push: Vector2, dt: float) -> void:
	if e.dash_time > 0.0:
		_step_wendigo_dash(e, ai, dt)
		return
	if e.windup > 0.0:
		e.windup = maxf(0.0, e.windup - dt)
		if e.windup == 0.0:
			e.dash_time = e.pos.distance_to(e.windup_target) / WENDIGO_DASH_SPEED
			ai.dash_hits.clear()
			ai.attack = 4.2
			events.append({"type": "wendigo_dash", "pos": e.pos, "direction": e.aim})
		return
	ai.attack = maxf(0.0, ai.attack - dt)
	ai.retarget = maxf(0.0, ai.retarget - dt)
	var target: Dictionary = state.players.get(ai.target, {})
	if target.is_empty() or target.hp <= 0 or ai.retarget == 0.0:
		var next_target := nearest
		var best := INF
		for p: Dictionary in alive:
			if p.hp <= 0 or p == target:
				continue
			var distance: float = p.pos.distance_squared_to(e.pos)
			if distance < best:
				next_target = p
				best = distance
		target = next_target
		ai.target = state.players.find_key(target)
		ai.retarget = _rng.randf_range(4.2, 6.0)
		ai.route = 0.0
	var direction: Vector2 = e.pos.direction_to(target.pos)
	var step: float = _cast(e.pos, direction, WENDIGO_DASH_RANGE, ai.radius - 0.001)
	if ai.attack <= 0.0 and step >= 2.0 and not direction.is_zero_approx() and not Economy.is_protected(state, target.pos) and _near(e.pos, target.pos, WENDIGO_DASH_RANGE, 1.15):
		if step + ai.radius >= e.pos.distance_to(target.pos):
			e.aim = direction
			e.windup = WENDIGO_DASH_WINDUP
			e.windup_target = e.pos + direction * maxf(0.0, step - 0.002)
			events.append({"type": "wendigo_roar", "pos": e.pos, "direction": direction})
			return
	ai.contact = maxf(0.0, ai.get("contact", 0.0) - dt)
	if ai.contact <= 0.0 and _near(e.pos, target.pos, 1.45, 1.15):
		_wendigo_knockback(e, target, ai.damage, 2.15)
		ai.contact = 0.92
	ai.speed = maxf(ai.base_speed, _player_move_speed(target)) * WENDIGO_CHASE_SPEED_FACTOR
	_chase_point(e, ai, target.pos, push, dt, 0.95)

func _step_wendigo_dash(e: Dictionary, ai: Dictionary, dt: float) -> void:
	var start: Vector2 = e.pos
	var travel: float = WENDIGO_DASH_SPEED * minf(dt, e.dash_time)
	var step: float = _cast(start, e.aim, travel, ai.radius - 0.001)
	e.pos += e.aim * step
	e.dash_time = 0.0 if step < travel else maxf(0.0, e.dash_time - dt)
	for id: int in state.players:
		var p: Dictionary = state.players[id]
		if p.hp <= 0 or ai.dash_hits.has(id):
			continue
		var closest := Geometry2D.get_closest_point_to_segment(p.pos, start, e.pos)
		if _near(closest, p.pos, 1.45, 1.15):
			ai.dash_hits.append(id)
			_wendigo_knockback(e, p, ai.damage + 10, 4.0, closest)

func _wendigo_knockback(e: Dictionary, p: Dictionary, damage: int, force: float, origin := Vector2.INF) -> void:
	if p.roll_time > 0.0 or Economy.is_protected(state, p.pos):
		return
	var source: Vector2 = e.pos if origin == Vector2.INF else origin
	var direction := source.direction_to(p.pos)
	if direction.is_zero_approx():
		direction = e.aim
	var armor_ready: float = p.perk_state.get("armor_ready", INF)
	_hurt(p, damage)
	if p.grabbed_by == 0 and p.perk_state.get("armor_ready", INF) == armor_ready:
		p.pos = _slide(p.pos, direction * force, PLAYER_RADIUS)

func _hunt_elite(e: Dictionary, ai: Dictionary, target: Dictionary, alive: Array, distance: float, push: Vector2, dt: float) -> void:
	if e.windup > 0.0:
		e.fire_reach = _cast(e.pos, e.aim, ELITE_RANGE)
		e.windup = maxf(0.0, e.windup - dt)
		if e.windup == 0.0:
			_elite_shot(e, alive, ai.damage)
			e.fire_reach = 0.0
			ai.attack = _rng.randf_range(2.2, 2.8)
		return
	var direction: Vector2 = e.pos.direction_to(target.pos)
	var visible := distance < ELITE_RANGE and _cast(e.pos, target.pos - e.pos, 1.0) >= 1.0
	if visible and ai.attack <= 0.0 and not direction.is_zero_approx():
		e.aim = direction
		e.windup = ELITE_WINDUP
		e.fire_reach = _cast(e.pos, e.aim, ELITE_RANGE)
		return
	var movement := Vector2.ZERO
	if not visible or distance > 9.0:
		movement = _route_velocity(e.pos, target.pos, ai, dt)
	else:
		ai.route = 0.0
		if distance < 5.0:
			movement = -direction * ai.speed * 0.72
	if not direction.is_zero_approx():
		e.aim = direction
	e.pos = _slide(e.pos, (movement + push).limit_length(ai.speed) * dt, ai.radius)

func _elite_shot(e: Dictionary, alive: Array, damage: int) -> void:
	var distance: float = e.fire_reach
	var struck := {}
	for target: Dictionary in alive:
		if target.hp <= 0:
			continue
		var contact := _body_hit_distance(target.pos - e.pos, e.aim, PLAYER_RADIUS)
		if contact < distance:
			distance = contact
			struck = target
	events.append({
		"type": "elite_shot", "id": state.enemies.find_key(e), "kind": "elite",
		"pos": e.pos, "ends": [e.pos + e.aim * distance]
	})
	if not struck.is_empty():
		_hurt(struck, damage)

func _hurt(p: Dictionary, damage: int) -> void:
	if p.hp <= 0 or p.shield > 0 or p.hurt > 0 or p.roll_time > 0.0 or Economy.is_protected(state, p.pos):
		return
	if p.perk_state.get("armor_ready", INF) <= state.time:
		p.perk_state.armor_ready = state.time + Perks.ARMOR_PERIOD
		var radius := 3.0
		for eid: int in _nearby_enemies(p.pos, radius):
			var enemy: Dictionary = state.enemies[eid]
			if is_freeze_immune(enemy):
				continue
			var direction: Vector2 = p.pos.direction_to(enemy.pos)
			if direction.is_zero_approx():
				direction = p.aim
			enemy.pos = _slide(enemy.pos, direction * 1.2, _brains[eid].radius)
		events.append({"type": "reactive_armor", "id": state.players.find_key(p), "pos": p.pos, "radius": radius})
		return
	p.hp = maxi(0, p.hp - maxi(1, roundi(damage * (1.0 - p.resistance))))
	p.hurt = 0.3
	p.regen_delay = REGEN_DELAY
	p.regenerating = false
	Perks.on_hurt(p, state.time)
	var id: int = state.players.find_key(p)
	_soldiers[id].regen = 0.0
	if p.hp == 0:
		_release_player(id)
		p.life = "down"
		p.down_sidearm = Perks.level(p, "down_sidearm") > 0
		if p.down_sidearm:
			p.sidearm_mag = Catalog.weapon_spec(p.cls, 0).mag
			p.sidearm_reload = 0.0
			_soldiers[id].cooldown = 0.0
		p.bleedout = DOWN_SECONDS
		p.revive = 0.0
		p.reviver = 0
		p.reviving = 0
		if Perks.level(p, "second_chance") > 0 and not p.second_chance_used:
			p.perk_state.second_chance_at = state.time + 5.0
		for teammate: Dictionary in state.players.values():
			Perks.on_ally_down(teammate, state.time)
		events.append({"type": "down", "id": id, "pos": p.pos})

func _rebuild_geometry() -> void:
	_solids = Arena.obstacles(state.opened, state.armory_pos, true, Economy.train_gate_open(state))
	_grid = _make_grid(Arena.BOUNDS, MOB_RADIUS)
	_boss_grid = _make_grid(Arena.BOUNDS, BOSS_RADIUS)
	_navigation_grids = {MOB_RADIUS: _grid, BOSS_RADIUS: _boss_grid}
	_route_paths.clear()
	for brain: Dictionary in _brains.values():
		brain.route = 0.0

func _waypoint(pos: Vector2, dest: Vector2, radius: float) -> Vector2:
	var padding := radius - 0.001
	if _cast(pos, dest - pos, 1.0, padding) >= 1.0:
		return dest
	if not _navigation_grids.has(radius):
		_navigation_grids[radius] = _make_grid(Arena.BOUNDS, radius)
	var grid: AStarGrid2D = _navigation_grids[radius]
	var start_cell := _nearest_free(grid, pos, padding)
	var end_cell := _nearest_free(grid, dest, 0.0)
	if start_cell == Vector2i.MAX or end_cell == Vector2i.MAX:
		return pos
	var key := Vector4i(start_cell.x, start_cell.y, end_cell.x, end_cell.y)
	if not _route_paths.has(radius):
		_route_paths[radius] = {}
	var paths: Dictionary = _route_paths[radius]
	if not paths.has(key):
		if paths.size() >= ROUTE_CACHE_LIMIT:
			paths.clear()
		paths[key] = grid.get_point_path(start_cell, end_cell)
	var path: PackedVector2Array = paths[key]
	# Skip grid artefacts on open stretches, but never cut through a corner.
	for i in range(mini(path.size(), 8) - 1, -1, -1):
		if _cast(pos, path[i] - pos, 1.0, padding) >= 1.0:
			return path[i]
	return pos

# The same axis-aligned geometry drives shots, sliding collisions and pathfinding.
# Expanding walls by each body's half-width lets us sweep its centre point.
func _slide(from: Vector2, motion: Vector2, radius: float) -> Vector2:
	var next := from + motion
	for rect: Rect2 in _solids:
		var r := rect.grow(radius)
		if from.y <= r.position.y or from.y >= r.end.y:
			continue
		if motion.x > 0 and from.x <= r.position.x:
			next.x = minf(next.x, r.position.x)
		elif motion.x < 0 and from.x >= r.end.x:
			next.x = maxf(next.x, r.end.x)
	for rect: Rect2 in _solids:
		var r := rect.grow(radius)
		if next.x <= r.position.x or next.x >= r.end.x:
			continue
		if motion.y > 0 and from.y <= r.position.y:
			next.y = minf(next.y, r.position.y)
		elif motion.y < 0 and from.y >= r.end.y:
			next.y = maxf(next.y, r.end.y)
	return next

# Distance to nearest wall on a ray. Passing an unnormalised segment and
# a maximum of 1 tests line of sight without computing a square root.
func _cast(origin: Vector2, direction: Vector2, reach: float, padding := 0.0) -> float:
	return Arena.cast_obstacles(_solids, origin, direction, reach, padding)

func _make_grid(bounds: Rect2, radius: float) -> AStarGrid2D:
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(Vector2i((bounds.position / CELL).floor()), Vector2i((bounds.size / CELL).ceil()) + Vector2i.ONE)
	grid.cell_size = Vector2.ONE * CELL
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for rect: Rect2 in _solids:
		var area := rect.grow(radius + 0.04)
		var lo := Vector2i((area.position / CELL).ceil())
		var hi := Vector2i((area.end / CELL).floor())
		grid.fill_solid_region(Rect2i(lo, hi - lo + Vector2i.ONE).intersection(grid.region))
	return grid

func _nearest_free(grid: AStarGrid2D, pos: Vector2, padding := -1.0) -> Vector2i:
	var cell := Vector2i((pos / CELL).round())
	if grid.is_in_boundsv(cell) and not grid.is_point_solid(cell) and (
		padding < 0.0 or _cast(pos, Vector2(cell) * CELL - pos, 1.0, padding) >= 1.0):
		return cell
	var best := INF
	var result := Vector2i.MAX
	for x in range(cell.x - 3, cell.x + 4):
		for y in range(cell.y - 3, cell.y + 4):
			var candidate := Vector2i(x, y)
			if not grid.is_in_boundsv(candidate) or grid.is_point_solid(candidate):
				continue
			var d := pos.distance_squared_to(Vector2(candidate) * CELL)
			if d < best and (padding < 0.0 or _cast(pos, Vector2(candidate) * CELL - pos, 1.0, padding) >= 1.0):
				best = d
				result = candidate
	return result
