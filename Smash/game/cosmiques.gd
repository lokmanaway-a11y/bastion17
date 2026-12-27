extends RefCounted

const COOLDOWNS := {
	"gravity_pulse": 25.0,
	"holographic_decoy": 35.0,
	"spectral_phase": 30.0,
	"rescue_beacon": 60.0,
	"cosmic_overcharge": 45.0,
	"temporal_wave": 40.0,
}
const GRAVITY_RADIUS := 4.0
const GRAVITY_PUSH := 3.0
const BEACON_RADIUS := 5.0
const BEACON_PULSES := 6
const TEMPORAL_RADIUS := 5.0

static func reset(p: Dictionary) -> void:
	p.active_perk = ""
	p.active_cd = 0.0
	p.active_cooldowns = {}
	p.spectral_time = 0.0
	p.overcharge_time = 0.0

static func acquire(p: Dictionary, perk: String) -> void:
	if p.get("active_perk", "").is_empty() and (perk == "roll" or COOLDOWNS.has(perk)):
		p.active_perk = perk
		p.active_cd = 0.0

static func cycle(p: Dictionary) -> void:
	if p.roll_time > 0.0 or phase(p) or overcharge(p):
		return
	var equipped: Array[String] = []
	if p.roll_unlocked:
		equipped.append("roll")
	for perk: String in COOLDOWNS:
		if p.perks.has(perk):
			equipped.append(perk)
	if not equipped.is_empty():
		p.active_perk = equipped[(equipped.find(p.active_perk) + 1) % equipped.size()]
		_update_active_cd(p)

static func step_player(p: Dictionary, dt: float) -> void:
	p.spectral_time = maxf(0.0, p.spectral_time - dt)
	p.overcharge_time = maxf(0.0, p.overcharge_time - dt)
	for perk: String in p.active_cooldowns.keys():
		var remaining := maxf(0.0, p.active_cooldowns[perk] - dt)
		if remaining == 0.0:
			p.active_cooldowns.erase(perk)
		else:
			p.active_cooldowns[perk] = remaining
	_update_active_cd(p)

static func _update_active_cd(p: Dictionary) -> void:
	p.active_cd = p.roll_cooldown if p.active_perk == "roll" else p.active_cooldowns.get(p.active_perk, 0.0)

static func activate(sim, id: int) -> void:
	var p: Dictionary = sim.state.players[id]
	var perk: String = p.active_perk
	if p.hp <= 0 or p.grabbed_by != 0 or p.roll_time > 0.0 or not COOLDOWNS.has(perk):
		return
	if not p.perks.has(perk) or p.active_cooldowns.has(perk):
		return
	p.active_cooldowns[perk] = COOLDOWNS[perk]
	_update_active_cd(p)
	var visual := {"type": "cosmic_active", "kind": perk, "id": id, "pos": p.pos}
	match perk:
		"gravity_pulse":
			visual.radius = GRAVITY_RADIUS
			for enemy: Dictionary in sim.state.enemies.values():
				if is_zombie(enemy) and sim._near(p.pos, enemy.pos, GRAVITY_RADIUS, 0.95):
					var direction: Vector2 = p.pos.direction_to(enemy.pos)
					if direction == Vector2.ZERO:
						direction = p.aim
					enemy.pos = sim._slide(enemy.pos, direction * GRAVITY_PUSH, enemy.radius)
		"holographic_decoy":
			sim._serial += 1
			sim.state.throwables[sim._serial] = {
				"kind": "decoy", "cosmic": true, "pos": p.pos, "aim": p.aim,
				"cls": p.cls, "ttl": 4.0, "armed": true, "owner": id
			}
		"spectral_phase":
			p.spectral_time = 2.0
		"rescue_beacon":
			if not sim.state.has("beacons"):
				sim.state.beacons = {}
			sim.state.beacons[id] = {"pos": p.pos, "pulses": BEACON_PULSES, "until_pulse": 1.0, "radius": BEACON_RADIUS}
		"cosmic_overcharge":
			p.overcharge_time = 5.0
		"temporal_wave":
			visual.radius = TEMPORAL_RADIUS
			for enemy: Dictionary in sim.state.enemies.values():
				if is_zombie(enemy) and sim._near(p.pos, enemy.pos, TEMPORAL_RADIUS, 0.95):
					enemy.temporal_until = sim.state.time + 4.0
	sim.events.append(visual)

static func step_world(sim, dt: float) -> void:
	var beacons: Dictionary = sim.state.get("beacons", {})
	for owner: int in beacons.keys():
		var beacon: Dictionary = beacons[owner]
		if sim.state.players.get(owner, {}).get("life", "dead") == "dead":
			beacons.erase(owner)
			continue
		beacon.until_pulse -= dt
		while beacon.until_pulse <= 0.000001 and beacon.pulses > 0:
			beacon.until_pulse += 1.0
			beacon.pulses -= 1
			for p: Dictionary in sim.state.players.values():
				if p.hp > 0 and p.hp < p.max_hp and sim._near(p.pos, beacon.pos, BEACON_RADIUS, 0.95):
					p.hp = mini(p.max_hp, p.hp + 5)
		if beacon.pulses == 0:
			beacons.erase(owner)

static func phase(p: Dictionary) -> bool:
	return p.get("spectral_time", 0.0) > 0.0

static func overcharge(p: Dictionary) -> bool:
	return p.get("overcharge_time", 0.0) > 0.0

static func is_zombie(e: Dictionary) -> bool:
	return e.kind in ["zombie", "runner", "dog"]

static func slow_factor(e: Dictionary, time: float) -> float:
	return 0.5 if e.get("temporal_until", 0.0) > time else 1.0
