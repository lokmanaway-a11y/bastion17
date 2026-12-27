extends RefCounted

const Catalog = preload("res://game/catalog.gd")
const CHEST_COLOR := Color("ffc857")
const CHEST_DROP_CHANCE := 0.02
const CHEST_RANGE := 1.15
const CHEST_LIFETIME := 32.0
const EXPEDITION_LIFETIME := 120.0
const EXPEDITION_CHESTS := {
	1: Vector2(-15, -22.25),
	2: Vector2(27, -9),
	3: Vector2(4.8, 27.75),
	4: Vector2(-34, 1)
}
const DAMAGE_PER_LEVEL := 0.15
const DAMAGE_MAX_LEVEL := 6
const RELOAD_PER_LEVEL := 0.08
const RELOAD_MAX_LEVEL := 6
const SHOT_MAX_LEVEL := 10
const ROLL_COOLDOWN := 4.5
const ROLL_DURATION := 0.38
const ROLL_SPEED := 15.0
const MAX_GRENADES := 3
const MAX_DECOYS := 2
const BLEED_DURATION := 4.0
const BLEED_INTERVAL := 0.5

# Weights are percentages of opened chests, independent of chest drops.
const RARITIES := {
	"common": {"name": "Commun", "color": Color("61abff"), "weight": 60},
	"epic": {"name": "Épique", "color": Color("bd86ff"), "weight": 25},
	"legendary": {"name": "Légendaire", "color": Color("ffdb54"), "weight": 10},
	"cosmic": {"name": "Cosmique", "color": Color("ff5c62"), "weight": 5}
}
const REWARDS := {
	"damage": {"name": "Munitions renforcées", "damage": 1},
	"supplies": {"name": "Soin de terrain", "heal": 35},
	"shield": {"name": "Bouclier", "shield": 8.0},
	"grenade": {"name": "Grenade explosive", "stock": "grenades", "max_stock": MAX_GRENADES},
	"reload_up": {"name": "Recharge rapide", "level": "reload_level", "max_level": RELOAD_MAX_LEVEL},
	"decoy": {"name": "Gros Bébé", "unlock": "decoy_unlocked", "stock": "decoys", "max_stock": MAX_DECOYS},
	"rear_shot": {"name": "Tir arrière", "level": "rear_level", "max_level": SHOT_MAX_LEVEL},
	"heavy_damage": {"name": "Munitions surchargées", "damage": 2},
	"double_shot": {"name": "Tir double", "level": "double_level", "max_level": SHOT_MAX_LEVEL},
	"minimap": {"name": "Radar tactique", "unlock": "minimap"},
	"fast_revive": {"name": "Réanimation rapide", "unlock": "fast_revive"},
	"gold_weapon": {"name": "Arme en or", "unlock": "gold"},
	"bowie": {"name": "Couteau Bowie", "unlock": "bowie"},
	"cosmic_weapon": {"name": "Saignement cosmique", "unlock": "cosmic"},
	"roll": {"name": "Roulade", "unlock": "roll_unlocked"}
}
const REWARD_POOLS := {
	"common": ["damage", "supplies", "shield", "grenade", "reload_up"],
	"epic": ["rear_shot", "heavy_damage"],
	"legendary": ["fast_revive", "minimap", "gold_weapon", "double_shot", "bowie"],
	"cosmic": ["cosmic_weapon", "roll", "decoy"]
}

# Same order as Catalog.CLASSES. Relative modifiers preserve the role of each weapon.
const GOLD_WEAPONS := [
	{"damage": 1.45, "reach": 1.20}, # M4A1
	{"damage": 1.55, "spread": 0.62}, # AK-47
	{"damage": 1.25, "pellets": 4}, # SPAS-12
	{"damage": 1.20, "rpm": 1.32, "reach": 1.35}, # MP5
	{"damage": 1.50, "pierce": 2}, # M82
	{"damage": 1.20, "mag": 35, "reload": 0.60} # M249
]

static func roll_rarity(rng: RandomNumberGenerator, minimum := "common") -> String:
	var rarities := RARITIES.keys()
	var eligible := rarities.slice(rarities.find(minimum))
	var total := 0
	for rarity in eligible:
		total += RARITIES[rarity].weight
	var roll := rng.randi_range(1, total)
	for rarity in eligible:
		roll -= RARITIES[rarity].weight
		if roll <= 0:
			return rarity
	return minimum

static func roll_reward(rarity: String, players: Array, rng: RandomNumberGenerator) -> String:
	var candidates: Array[String] = []
	for reward: String in REWARD_POOLS[rarity]:
		if reward_is_available(reward, players):
			candidates.append(reward)
	if candidates.is_empty():
		return "shield"
	return candidates[rng.randi_range(0, candidates.size() - 1)]

static func reward_is_available(reward: String, players: Array) -> bool:
	var item: Dictionary = REWARDS[reward]
	var unlock: String = item.get("unlock", "")
	for player: Dictionary in players:
		if not unlock.is_empty() and player.get(unlock, false):
			return false
		if item.has("level") and player.get(item.level, 0) >= item.max_level:
			return false
		if reward == "gold_weapon" and player.get("weapon_stage", 0) != Catalog.FINAL_WEAPON_STAGE:
			return false
		if item.has("damage") and player.damage_up >= DAMAGE_MAX_LEVEL:
			return false
		if item.has("heal") and player.hp <= 0:
			return false
		if item.has("stock") and player[item.stock] >= item.max_stock:
			return false
	return true
