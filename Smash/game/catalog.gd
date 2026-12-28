extends RefCounted

# Cadence en coups/minute. Le cône est exprimé en radians de chaque côté de la visée.
const CLASSES := [
	{"name":"Assaut", "weapon":"M4A1", "desc":"Tir précis et polyvalent à moyenne portée.",
	"color":Color("56e6ce"), "damage":28, "rpm":630, "pellets":1, "spread":0.028,
	"reach":23.0, "pierce":0, "mag":30, "reload":1.55, "speed":6.2, "hp":110},
	{"name":"Fusilier", "weapon":"AK-47", "desc":"Des impacts puissants avec plus de dispersion.",
	"color":Color("ff955e"), "damage":46, "rpm":440, "pellets":1, "spread":0.060,
	"reach":22.0, "pierce":0, "mag":30, "reload":2.05, "speed":5.9, "hp":115},
	{"name":"Briseur", "weapon":"SPAS-12", "desc":"Huit plombs par coup pour dégager le passage.",
	"color":Color("ffce66"), "damage":24, "rpm":104, "pellets":8, "spread":0.265,
	"reach":10.5, "pierce":0, "mag":8, "reload":2.2, "speed":6.1, "hp":145},
	{"name":"Éclaireur", "weapon":"MP5", "desc":"Mobilité et cadence élevées au contact.",
	"color":Color("80bcff"), "damage":19, "rpm":950, "pellets":1, "spread":0.067,
	"reach":16.0, "pierce":0, "mag":40, "reload":1.15, "speed":7.7, "hp":95},
	{"name":"Tireur", "weapon":"M82", "desc":"Un seul tir peut traverser quatre cibles.",
	"color":Color("c7a2ff"), "damage":215, "rpm":66, "pellets":1, "spread":0.001,
	"reach":42.0, "pierce":3, "mag":8, "reload":2.5, "speed":6.5, "hp":100},
	{"name":"Soutien", "weapon":"M249", "desc":"Longues rafales, blindage lourd et mobilité réduite.",
	"color":Color("b1e878"), "damage":26, "rpm":730, "pellets":1, "spread":0.089,
	"reach":21.0, "pierce":0, "mag":100, "reload":3.35, "speed":5.2, "hp":150}
]
const SELECTABLE_CLASSES := [0, 1, 3, 5]
const SKINS := {
	0: [
		{"name":"Patrouille", "color":Color("56e6ce")},
		{"name":"Givre", "color":Color("9fcaff")},
		{"name":"Phares", "color":Color("f7ad54")},
		{"name":"Corail", "color":Color("ed7b85")},
	],
	1: [
		{"name":"Fonderie", "color":Color("ff955e")},
		{"name":"Sauge", "color":Color("bacf84")},
		{"name":"Glacier", "color":Color("81c9dd")},
		{"name":"Ardoise", "color":Color("a997d9")},
	],
	3: [
		{"name":"Brume", "color":Color("80bcff")},
		{"name":"Quartz", "color":Color("d8a4db")},
		{"name":"Balise", "color":Color("eed474")},
		{"name":"Écume", "color":Color("7ae3bb")},
	],
	5: [
		{"name":"Lichen", "color":Color("b1e878")},
		{"name":"Secours", "color":Color("f18d65")},
		{"name":"Banquise", "color":Color("bfd8e5")},
		{"name":"Profondeurs", "color":Color("6fa4ed")},
	],
}
const FINAL_WEAPON_STAGE := 4
const WEAPON_PRICES := [450, 900, 1425, 2050]
const WEAPON_STAGES := [
	[
		{"weapon":"M9", "damage":23, "rpm":345, "pellets":1, "spread":0.040, "reach":15.0, "pierce":0, "mag":15, "reload":1.35},
		{"weapon":"MP7", "damage":20, "rpm":660, "pellets":1, "spread":0.055, "reach":17.0, "pierce":0, "mag":20, "reload":1.43},
		{"weapon":"AUG A3", "damage":23, "rpm":650, "pellets":1, "spread":0.046, "reach":19.0, "pierce":0, "mag":24, "reload":1.48},
		{"weapon":"FAMAS", "damage":25, "rpm":645, "pellets":1, "spread":0.038, "reach":21.0, "pierce":0, "mag":25, "reload":1.52},
	],
	[
		{"weapon":"Glock 18", "damage":22, "rpm":425, "pellets":1, "spread":0.075, "reach":13.0, "pierce":0, "mag":17, "reload":1.4},
		{"weapon":"AKS-74U", "damage":30, "rpm":410, "pellets":1, "spread":0.081, "reach":17.0, "pierce":0, "mag":24, "reload":1.7},
		{"weapon":"AEK-971", "damage":34, "rpm":420, "pellets":1, "spread":0.075, "reach":18.5, "pierce":0, "mag":27, "reload":1.78},
		{"weapon":"AK-74", "damage":38, "rpm":430, "pellets":1, "spread":0.070, "reach":20.0, "pierce":0, "mag":30, "reload":1.86},
	],
	[
		{"weapon":"Revolver", "damage":46, "rpm":185, "pellets":1, "spread":0.035, "reach":14.0, "pierce":0, "mag":6, "reload":1.65},
		{"weapon":"Mossberg 500", "damage":20, "rpm":82, "pellets":6, "spread":0.230, "reach":8.5, "pierce":0, "mag":5, "reload":1.9},
		{"weapon":"Benelli M3", "damage":21, "rpm":89, "pellets":6, "spread":0.240, "reach":9.0, "pierce":0, "mag":6, "reload":1.97},
		{"weapon":"Remington 1100", "damage":22, "rpm":95, "pellets":7, "spread":0.250, "reach":9.5, "pierce":0, "mag":6, "reload":2.04},
	],
	[
		{"weapon":"G18C", "damage":16, "rpm":620, "pellets":1, "spread":0.096, "reach":11.0, "pierce":0, "mag":19, "reload":1.08},
		{"weapon":"MAC-10", "damage":17, "rpm":735, "pellets":1, "spread":0.105, "reach":12.5, "pierce":0, "mag":25, "reload":1.18},
		{"weapon":"MP9", "damage":18, "rpm":770, "pellets":1, "spread":0.093, "reach":13.0, "pierce":0, "mag":28, "reload":1.19},
		{"weapon":"Uzi", "damage":18, "rpm":815, "pellets":1, "spread":0.082, "reach":14.0, "pierce":0, "mag":32, "reload":1.20},
	],
	[
		{"weapon":"Desert Eagle", "damage":61, "rpm":170, "pellets":1, "spread":0.014, "reach":18.0, "pierce":0, "mag":7, "reload":1.55},
		{"weapon":"SKS", "damage":92, "rpm":142, "pellets":1, "spread":0.009, "reach":27.0, "pierce":1, "mag":10, "reload":1.85},
		{"weapon":"M14", "damage":117, "rpm":123, "pellets":1, "spread":0.006, "reach":31.0, "pierce":1, "mag":10, "reload":1.99},
		{"weapon":"SVD", "damage":138, "rpm":106, "pellets":1, "spread":0.004, "reach":35.0, "pierce":2, "mag":10, "reload":2.15},
	],
	[
		{"weapon":"FN Five-seveN", "damage":20, "rpm":440, "pellets":1, "spread":0.042, "reach":14.0, "pierce":0, "mag":20, "reload":1.25},
		{"weapon":"P90", "damage":20, "rpm":610, "pellets":1, "spread":0.069, "reach":16.5, "pierce":0, "mag":50, "reload":2.1},
		{"weapon":"L86 LSW", "damage":23, "rpm":635, "pellets":1, "spread":0.074, "reach":18.0, "pierce":0, "mag":60, "reload":2.4},
		{"weapon":"RPK", "damage":25, "rpm":655, "pellets":1, "spread":0.079, "reach":19.0, "pierce":0, "mag":75, "reload":2.7},
	],
]
const UPGRADES := ["Vitesse", "Cadence", "Perforation", "Dégâts", "Visière", "Torse", "Jambières"]
const UPGRADE_EFFECTS := ["+8 %", "+20 %", "+1 cible", "+15 %", "+15 % vision", "+12 PV · 8 % rés.", "+6 % vitesse"]
const WEAPON_DAMAGE := 3
const ARMORY_HELMET := 4
const ARMORY_TORSO := 5
const ARMORY_LEGS := 6
const BASE_SPEED_FACTOR := 1.18
const SPEED_PER_LEVEL := 0.08
const RATE_PER_LEVEL := 0.20
const BASE_VISION := 0.8
const HELMET_VISION_PER_LEVEL := 0.15
const TORSO_HP_PER_LEVEL := 12
const TORSO_RESISTANCE_PER_LEVEL := 0.08
const LEGS_SPEED_PER_LEVEL := 0.06
const LEGS_MAX_LEVEL := 6
const RELOAD_FACTOR := 0.60
const MAX_LEVEL := 8
const PRICES := [
	[220, 550, 1200, 2150, 2900, 3750, 4700, 5800],
	[260, 620, 1250, 2100, 2850, 3700, 4600, 5700],
	[500, 1050, 1800, 2800, 3650, 4600, 5700, 6900],
	[300, 650, 1250, 2150, 2900, 3800, 4800, 5950],
	[240, 550, 1100, 1750, 2350, 3050, 3850, 4800],
	[300, 700, 1350, 2350, 3150, 4100, 5200, 6500],
	[260, 610, 1200, 1950, 2650, 3450, 4350, 5400],
]
const BONUSES := {
	"heal":{"name":"Soin", "color":Color("8cf29a"), "duration":0.0},
	"shield":{"name":"Bouclier", "color":Color("57baff"), "duration":8.0},
	"fury":{"name":"Frénésie", "color":Color("ff8044"), "duration":10.0},
	"cash":{"name":"Crédits ×2", "color":Color("ffde55"), "duration":16.0},
	"freeze":{"name":"Gel", "color":Color("8cfff9"), "duration":5.0}
}

static func cost(index:int, level:int) -> int:
	if level < 0 or level >= (LEGS_MAX_LEVEL if index == ARMORY_LEGS else MAX_LEVEL) or index < 0 or index >= PRICES.size():
		return -1
	return PRICES[index][level]

static func weapon_cost(stage: int) -> int:
	return WEAPON_PRICES[stage - 1] if stage > 0 and stage <= FINAL_WEAPON_STAGE else -1

static func weapon_spec(cls: int, stage: int) -> Dictionary:
	return CLASSES[cls] if stage == FINAL_WEAPON_STAGE else WEAPON_STAGES[cls][stage]

static func skin_id(cls: int, skin: int) -> int:
	return skin if SKINS.has(cls) and skin >= 0 and skin < SKINS[cls].size() else 0

static func skin_color(cls: int, skin: int) -> Color:
	return SKINS[cls][skin_id(cls,skin)].color if SKINS.has(cls) else CLASSES[cls].color
