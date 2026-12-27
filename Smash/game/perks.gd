extends RefCounted

const DRONE_PERIOD := 0.8
const DRONE_DAMAGE := 25
const DRONE_RANGE := 28.0
const RICOCHET_RANGE := 6.0
const EXPLOSION_RADIUS := 2.5
const ELECTRIC_RADIUS := 5.0
const ELECTRIC_PERIOD := 15.0
const ARMOR_PERIOD := 25.0

static func reset(p: Dictionary) -> void:
	p.perks = {}
	p.perk_state = {}
	p.proximity_direction = Vector2.ZERO

static func level(p: Dictionary, perk: String) -> int:
	return p.perks.get(perk, 0)

static func acquire(p: Dictionary, perk: String, now: float) -> void:
	p.perks[perk] = level(p, perk) + 1
	match perk:
		"reactive_armor": p.perk_state.armor_ready = now + ARMOR_PERIOD
		"electric_discharge": p.perk_state.electric_ready = now + ELECTRIC_PERIOD
		"sentinel_drone": p.perk_state.drone_ready = now + DRONE_PERIOD

static func speed_factor(p: Dictionary, now: float) -> float:
	var factor := 1.0 + 0.04 * level(p, "military_boots")
	if p.perk_state.get("survival_until", 0.0) > now:
		factor *= 1.20
	if p.perk_state.get("adrenaline_until", 0.0) > now:
		factor *= 1.12
	if p.perk_state.get("last_stand_until", 0.0) > now:
		factor *= 1.15
	return factor

static func rate_factor(p: Dictionary, now: float) -> float:
	var factor := 1.0
	if level(p, "cold_blood") > 0 and p.hp < p.max_hp * 0.35:
		factor *= 1.15
	if p.perk_state.get("last_stand_until", 0.0) > now:
		factor *= 1.25
	return factor

static func on_hurt(p: Dictionary, now: float) -> void:
	if level(p, "survival_instinct") > 0 and p.perk_state.get("survival_ready", 0.0) <= now:
		p.perk_state.survival_until = now + 1.5
		p.perk_state.survival_ready = now + 10.0

static func on_ally_down(p: Dictionary, now: float) -> void:
	if p.life == "alive" and level(p, "last_stand") > 0 and p.perk_state.get("last_stand_ready", 0.0) <= now:
		p.perk_state.last_stand_until = now + 8.0
		p.perk_state.last_stand_ready = now + 45.0

static func on_kill(p: Dictionary, now: float) -> void:
	var progress: Dictionary = p.perk_state
	if level(p, "adrenaline") > 0:
		var recent: Array = progress.get("recent_kills", [])
		while not recent.is_empty() and recent.front() < now - 5.0:
			recent.pop_front()
		recent.append(now)
		if recent.size() == 10:
			progress.adrenaline_until = now + 4.0
			recent.clear()
		progress.recent_kills = recent
	if level(p, "vampirism") > 0:
		progress.vampirism_kills = (progress.get("vampirism_kills", 0) + 1) % 3
		if p.hp > 0 and p.hp < p.max_hp and progress.vampirism_kills == 0:
			var healed: Array = progress.get("vampirism_heals", [])
			while not healed.is_empty() and healed.front() <= now - 10.0:
				healed.pop_front()
			if healed.size() < 10:
				p.hp += 1
				healed.append(now)
			progress.vampirism_heals = healed
	if p.hp > 0 and level(p, "tactical_reload") > 0:
		progress.tactical_kills = (progress.get("tactical_kills", 0) + 1) % 20
		if progress.tactical_kills == 0:
			p.mag = mini(p.mag_size, p.mag + maxi(1, roundi(p.mag_size * 0.4)))
			p.reload = 0.0

static func slow_factor(e: Dictionary, now: float) -> float:
	return 0.75 if e.get("cryo_until", 0.0) > now else 1.0
