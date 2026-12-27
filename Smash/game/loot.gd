extends RefCounted

const Catalog = preload("res://game/catalog.gd")
const CHEST_COLOR := Color("ffc857")
const CHEST_DROP_CHANCE := 0.01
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
const RELOAD_MAX_LEVEL := 3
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
	"reload_up": {"name": "Doigts agiles", "level": "reload_level", "max_level": RELOAD_MAX_LEVEL, "perk": RELOAD_MAX_LEVEL},
	"decoy": {"name": "Gros Bébé", "unlock": "decoy_unlocked", "stock": "decoys", "max_stock": MAX_DECOYS},
	"rear_shot": {"name": "Tir arrière", "level": "rear_level", "max_level": 1},
	"heavy_damage": {"name": "Munitions surchargées", "damage": 2},
	"double_shot": {"name": "Tir double", "level": "double_level", "max_level": 1},
	"minimap": {"name": "Radar tactique", "unlock": "minimap"},
	"fast_revive": {"name": "Réanimation rapide", "unlock": "fast_revive"},
	"gold_weapon": {"name": "Arme en or", "unlock": "gold"},
	"bowie": {"name": "Couteau Bowie", "unlock": "bowie"},
	"cosmic_weapon": {"name": "Saignement cosmique", "unlock": "cosmic"},
	"roll": {"name": "Roulade", "unlock": "roll_unlocked", "active": true},
	"extended_mag": {"name": "Chargeur étendu", "perk": 3},
	"military_boots": {"name": "Bottes militaires", "perk": 3},
	"reinforced_vest": {"name": "Gilet renforcé", "perk": 3},
	"stabilized_barrel": {"name": "Canon stabilisé", "perk": 3},
	"hazard_pay": {"name": "Prime de risque", "perk": 3},
	"individual_kit": {"name": "Trousse individuelle", "perk": 3},
	"armor_piercing": {"name": "Munitions perforantes", "perk": 3},
	"last_round": {"name": "Dernière balle", "perk": 3},
	"hardened": {"name": "Endurci", "perk": 3},
	"ricochet": {"name": "Ricochet", "perk": 1},
	"incendiary": {"name": "Munitions incendiaires", "perk": 1},
	"cold_blood": {"name": "Sang-froid", "perk": 1},
	"combat_medic": {"name": "Médecin de combat", "perk": 1},
	"down_sidearm": {"name": "Dernier recours", "perk": 1},
	"cryo": {"name": "Balles cryogéniques", "perk": 1},
	"survival_instinct": {"name": "Instinct de survie", "perk": 1},
	"side_shot": {"name": "Tir latéral", "perk": 1},
	"predator": {"name": "Prédateur", "perk": 1},
	"ammo_economy": {"name": "Économie de guerre", "perk": 1},
	"adrenaline": {"name": "Adrénaline", "perk": 1},
	"proximity_detector": {"name": "Détecteur de proximité", "perk": 1},
	"explosive_charge": {"name": "Charge explosive", "perk": 1},
	"sentinel_drone": {"name": "Drone sentinelle", "perk": 1},
	"second_chance": {"name": "Seconde chance", "perk": 1},
	"fan_shot": {"name": "Tir en éventail", "perk": 1},
	"magnetic_field": {"name": "Champ magnétique", "perk": 1},
	"vampirism": {"name": "Vampirisme", "perk": 1},
	"electric_discharge": {"name": "Décharge électrique", "perk": 1},
	"ghost_shooter": {"name": "Tireur fantôme", "perk": 1},
	"reactive_armor": {"name": "Armure réactive", "perk": 1},
	"last_stand": {"name": "Dernier rempart", "perk": 1},
	"tactical_reload": {"name": "Rechargement tactique", "perk": 1},
	"gravity_pulse": {"name": "Impulsion gravitationnelle", "perk": 1, "active": true},
	"holographic_decoy": {"name": "Leurre holographique", "perk": 1, "active": true},
	"spectral_phase": {"name": "Phase spectrale", "perk": 1, "active": true},
	"rescue_beacon": {"name": "Balise de secours", "perk": 1, "active": true},
	"cosmic_overcharge": {"name": "Surcharge cosmique", "perk": 1, "active": true},
	"temporal_wave": {"name": "Onde temporelle", "perk": 1, "active": true}
}
const REWARD_POOLS := {
	"common": ["damage", "supplies", "shield", "grenade", "reload_up", "extended_mag", "military_boots",
		"reinforced_vest", "stabilized_barrel", "hazard_pay", "individual_kit", "armor_piercing", "last_round", "hardened"],
	"epic": ["down_sidearm", "heavy_damage", "ricochet", "incendiary", "cold_blood", "combat_medic", "cryo",
		"survival_instinct", "side_shot", "predator", "ammo_economy", "adrenaline", "proximity_detector", "explosive_charge"],
	"legendary": ["rear_shot", "fast_revive", "minimap", "gold_weapon", "double_shot", "bowie", "sentinel_drone",
		"second_chance", "fan_shot", "magnetic_field", "vampirism", "electric_discharge", "ghost_shooter",
		"reactive_armor", "last_stand", "tactical_reload"],
	"cosmic": ["cosmic_weapon", "roll", "decoy", "gravity_pulse", "holographic_decoy", "spectral_phase",
		"rescue_beacon", "cosmic_overcharge", "temporal_wave"]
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
		if item.has("perk") and player.get("perks", {}).get(reward, 0) >= item.perk:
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
