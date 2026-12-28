extends RefCounted

# Plan du bastion en coordonnées X/Z. Chaque secteur assemble des parcelles fixes.
const BOUNDS := Rect2(-36, -45, 99, 92)
const MARKET := 5
const TRAIN_HANGAR := 6
const WORKSHOP := 7
const BUNKER := 8
const BUNKER_SAFE := Rect2(24.2, 34.5, 11.3, 10.0)
const TRAIN_CHAMBER := Rect2(24.5, 33.5, 19.0, 12.0)
const TRAIN_GATE := Rect2(43.5, 37, 1, 6)
const TRAIN_PANEL := Vector2(41.8, 41.3)
const TRAIN_HULL := Rect2(48.5, 34.65, 12.5, 3.65)
const TRAIN_BOARD := Vector2(52.4, 39.5)
const TRAIN_TRAVEL := 19.0
const TRAIN_TUNNEL := Rect2(62.5, 33.65, 1, 5.7)
const MARKET_STALL := Rect2(-15.45, -44.25, 4.9, 1.65)
const MARKET_STANDS := [Vector2(-20, -38), Vector2(-16, -38), Vector2(-12, -38), Vector2(-8, -38)]
const PRESTIGE_SITE := Vector2(-3.7, -41)
const PROJECT_SITES := [Vector2(2, 43), Vector2(6.5, 43), Vector2(11, 43), Vector2(15.5, 43), Vector2(20, 43)]
const BUNKER_CONSOLE := Vector2(27.5, 38.2)
const CONSOLE_FOOTPRINT := Rect2(-.765, -.515, 1.53, 1.03)
const ROOMS := [
	{"name": "Quai 17", "short": "QUAI 17", "rect": Rect2(-16, -13, 32, 26),
		"cells": [Rect2(-16, -13, 27, 5), Rect2(-16, -8, 32, 16), Rect2(-11, 8, 27, 5)],
		"tint": Color("e6b36c"), "sign": Vector2(0, -5.8)},
	{"name": "Centrale", "short": "CENTRALE", "rect": Rect2(-22, -30, 31, 17),
		"cells": [Rect2(-22, -30, 18, 4), Rect2(-22, -26, 31, 6), Rect2(-10, -20, 19, 7),
			Rect2(-26, -26, 4, 6), Rect2(9, -22, 8, 6)],
		"tint": Color("74d5b3"), "sign": Vector2(-1, -18.4)},
	{"name": "Hangar gelé", "short": "HANGAR GELÉ", "rect": Rect2(16, -16, 20, 28),
		"cells": [Rect2(25, -16, 11, 10), Rect2(16, -6, 20, 13), Rect2(21, 7, 15, 5),
			Rect2(17, -22, 14, 6), Rect2(16, 12, 11, 3)],
		"tint": Color("9cd8ff"), "sign": Vector2(22, 0)},
	{"name": "Terminal déserté", "short": "TERMINAL", "rect": Rect2(-9, 13, 30, 17),
		"cells": [Rect2(-9, 13, 16, 5), Rect2(-9, 18, 30, 8), Rect2(2, 26, 19, 4),
			Rect2(16, 15, 11, 3), Rect2(-19, 18, 10, 6)],
		"tint": Color("e4b089"), "sign": Vector2(-1.5, 17.4)},
	{"name": "Dépôt ferroviaire", "short": "DÉPÔT", "rect": Rect2(-36, -11, 20, 23),
		"cells": [Rect2(-24, -5, 8, 11), Rect2(-36, -11, 12, 17), Rect2(-36, 6, 9, 6),
			Rect2(-30, -26, 4, 6), Rect2(-30, -20, 6, 9), Rect2(-34, 12, 6, 6), Rect2(-34, 18, 15, 6)],
		"tint": Color("e99b73"), "sign": Vector2(-21.7, -.1)},
	{"name": "Marché noir", "short": "MARCHÉ NOIR", "rect": Rect2(-23, -45, 22, 15),
		"cells": [Rect2(-23, -45, 22, 15)], "requires": 1,
		"tint": Color("f7bf6d"), "sign": Vector2(-9, -34)},
	{"name": "Hangar d’évacuation", "short": "HANGAR D’ÉVACUATION", "rect": Rect2(44, 33, 19, 13),
		"cells": [Rect2(44, 33, 19, 13)], "requires": 3,
		"tint": Color("ffca78"), "sign": Vector2(55, 43.1)},
	{"name": "Ateliers du bastion", "short": "PROJETS DU BASTION", "rect": Rect2(-1, 30, 25, 17),
		"cells": [Rect2(-1, 30, 25, 17)], "requires": 3,
		"tint": Color("8bebd5"), "sign": Vector2(9, 35)},
	{"name": "Bunker", "short": "BUNKER", "rect": Rect2(24, 33, 20, 13),
		"cells": [Rect2(24, 33, 20, 13)], "requires": 3,
		"tint": Color("b0fb8d"), "sign": Vector2(32, 38.8)},
]
const STARTS := [Vector2(0, 0), Vector2(1.7, 1.3), Vector2(-1.7, 1.3), Vector2(0, -1.7)]
# Clear sites in the starting quay, available while every gate is closed.
const ARMORY_SITES := [Vector2(0, 9), Vector2(-11, -1.5), Vector2(11.5, 2.7), Vector2(-1, -8.5)]
const ARMORY_FOOTPRINT := Rect2(-1.31, .44, 2.62, .42)
const ARMORY_RANGE := 3.3
const ARMORY_HEIGHT_TOLERANCE := 0.58
const WEAPON_SITES := [Vector2.ZERO, Vector2(1.7, -19.5), Vector2(32.4, 2.8),
	Vector2(5.55, 24.3), Vector2(-23, -3.2)]
const WEAPON_RANGE := 2.4
const QUAY_CACHE_POS := Vector2(6.65, -9.80)
# The four bevels are ramps from the outer footprint to the rectangular deck.
# This is the same profile the renderer triangulates for the walkable surface.
const DECKS := [
	{"room": 0, "outer": Rect2(-3.3, 4.2, 6.6, 8.15), "top": Rect2(-1.85, 7.8, 3.7, 2.45), "rise": 1.28},
	{"room": 0, "outer": Rect2(4.05, -11.9, 5.25, 4.0), "top": Rect2(5.75, -10.52, 1.87, 1.37), "rise": 1.05},
	{"room": 1, "outer": Rect2(-20.4, -24.4, 10.4, 3.88), "top": Rect2(-17.05, -23.3, 4.2, 1.9), "rise": 1.18},
	{"room": 2, "outer": Rect2(25.55, -12.15, 8.15, 4.9), "top": Rect2(26.65, -10.6, 3.15, 2.45), "rise": 1.35},
	{"room": 3, "outer": Rect2(2.2, 24.7, 5.3, 4.75), "top": Rect2(3.55, 26.65, 2.55, 2.15), "rise": 1.27},
	{"room": 4, "outer": Rect2(-35.42, 0.02, 5.57, 2.43), "top": Rect2(-34.79, 0.57, 3.7, 1.24), "rise": .68},
]
const WALL_GROUPS := [
	# Brise-lames du quai et angles rentrants.
	[Rect2(-16, -13.5, 6, 1), Rect2(9, -13.5, 2, 1), Rect2(11, -8.5, 5, 1),
		Rect2(-11, 12.5, 2, 1), Rect2(7, 12.5, 9, 1), Rect2(-16, 7.5, 5, 1),
		Rect2(-11.5, 8, 1, 5), Rect2(-16.5, -13, 1, 8), Rect2(-16.5, 6, 1, 2),
		Rect2(10.5, -13, 1, 5), Rect2(15.5, -8, 1, 2), Rect2(15.5, 7, 1, 6)],
	# Enceinte de la centrale et recul du poste haute tension.
	[Rect2(-10, -13.5, 7, 1), Rect2(3, -13.5, 6, 1), Rect2(-22, -20.5, 12, 1),
		Rect2(-4, -26.5, 13, 1), Rect2(-22, -30.5, 10, 1), Rect2(-6, -30.5, 2, 1), Rect2(-22.5, -30, 1, 4),
		Rect2(-4.5, -30, 1, 4), Rect2(-10.5, -20, 1, 7),
		Rect2(8.5, -26, 1, 4), Rect2(8.5, -16, 1, 3),
		Rect2(-30, -26.5, 8, 1), Rect2(-26, -20.5, 4, 1),
		Rect2(9, -22.5, 22, 1), Rect2(9, -16.5, 16, 1)],
	# Aire exposée et aile nord du hangar.
	[Rect2(31, -16.5, 5, 1), Rect2(16, -6.5, 9, 1), Rect2(27, 11.5, 9, 1),
		Rect2(16, 6.5, 5, 1), Rect2(15.5, -6, 1, 3), Rect2(15.5, 3, 1, 4),
		Rect2(20.5, 7, 1, 5), Rect2(24.5, -16, 1, 10), Rect2(35.5, -16, 1, 13), Rect2(35.5, -3, 1, 15),
		Rect2(30.5, -22, 1, 6), Rect2(16, 11.5, 5, 1),
		Rect2(15.5, 12, 1, 6), Rect2(26.5, 12, 1, 6), Rect2(21, 17.5, 6, 1)],
	# Murs du terminal dont le toit s'est effondré.
	[Rect2(-9, 12.5, 6, 1), Rect2(3, 12.5, 4, 1), Rect2(7, 17.5, 9, 1),
		Rect2(-9, 25.5, 11, 1), Rect2(2, 29.5, 5, 1), Rect2(14, 29.5, 7, 1),
		Rect2(-9.5, 13, 1, 5), Rect2(-9.5, 24, 1, 2),
		Rect2(6.5, 13, 1, 5), Rect2(1.5, 26, 1, 4), Rect2(20.5, 18, 1, 12)],
	# Tête de ligne et murs de soutènement du dépôt.
	[Rect2(-36, -11.5, 6, 1), Rect2(-24, -5.5, 8, 1),
		Rect2(-36, 11.5, 2, 1), Rect2(-28, 11.5, 1, 1),
		Rect2(-27, 5.5, 11, 1), Rect2(-36.5, -11, 1, 23), Rect2(-24.5, -11, 1, 6),
		Rect2(-16.5, -5, 1, 2), Rect2(-16.5, 3, 1, 3), Rect2(-27.5, 6, 1, 6),
		Rect2(-30.5, -26, 1, 15), Rect2(-24.5, -20, 1, 9),
		Rect2(-34.5, 12, 1, 12), Rect2(-28.5, 12, 1, 6),
		Rect2(-28, 17.5, 19, 1), Rect2(-34, 23.5, 25, 1)],
	# Marché, hangar d’évacuation, ateliers et bunker.
	[Rect2(-23, -45.5, 22, 1), Rect2(-23.5, -45, 1, 15), Rect2(-1.5, -45, 1, 15),
		Rect2(-23, -30.5, 1, 1), Rect2(-4, -30.5, 3, 1)],
	[Rect2(44, 32.5, 19, 1), Rect2(44, 45.5, 19, 1), Rect2(62.5, 33, 1, .65), Rect2(62.5, 39.35, 1, 6.65)],
	[Rect2(-1, 29.5, 3, 1), Rect2(21, 29.5, 3, 1), Rect2(-1.5, 30, 1, 17),
		Rect2(-1, 46.5, 25, 1), Rect2(23.5, 30, 1, 7), Rect2(23.5, 42, 1, 5)],
	[Rect2(24, 32.5, 20, 1), Rect2(24, 45.5, 20, 1), Rect2(43.5, 33, 1, 4), Rect2(43.5, 43, 1, 3)]
]
const WALLS := WALL_GROUPS[0] + WALL_GROUPS[1] + WALL_GROUPS[2] + WALL_GROUPS[3] + WALL_GROUPS[4] \
	+ WALL_GROUPS[5] + WALL_GROUPS[6] + WALL_GROUPS[7] + WALL_GROUPS[8]
const DOORS := [
	{"id": 1, "name": "Centrale", "rect": Rect2(-3, -13.5, 6, 1), "entry": Vector2.UP,
		"perk": "Cadence +15 %", "price": 1125},
	{"id": 2, "name": "Hangar gelé", "rect": Rect2(15.5, -3, 1, 6), "entry": Vector2.RIGHT,
		"perk": "Temps de recharge −25 %", "price": 750},
	{"id": 3, "name": "Terminal déserté", "rect": Rect2(-3, 12.5, 6, 1), "entry": Vector2.DOWN,
		"perk": "Prime de manche ×2", "price": 1500},
	{"id": 4, "name": "Dépôt ferroviaire", "rect": Rect2(-16.5, -3, 1, 6), "entry": Vector2.LEFT,
		"perk": "Dégâts +15 %", "price": 900}
]
# The secondary shutters release when both sectors have been bought.
const LINKS := [
	{"rooms": [4, 1], "rect": Rect2(-26.5, -26, 1, 6)},
	{"rooms": [1, 2], "rect": Rect2(16.5, -22, 1, 6)},
	{"rooms": [2, 3], "rect": Rect2(16, 14.5, 11, 1)},
	{"rooms": [3, 4], "rect": Rect2(-19.5, 18, 1, 6)},
	{"rooms": [1, MARKET], "rect": Rect2(-12, -30.5, 6, 1)},
	{"rooms": [3, WORKSHOP], "rect": Rect2(7, 29.5, 7, 1)},
]
const PROPS := [
	# Quai de chargement, voies de tir croisées entre les portes.
	{"kind": "cargo", "rect": Rect2(-11.5, -7, 6.2, 2.5)},
	{"kind": "crate", "rect": Rect2(-6.9, -8.6, 1.6, 1.6)},
	{"kind": "barrel", "rect": Rect2(8.7, -5.7, 1.6, 1.6)},
	{"kind": "barrier", "rect": Rect2(4.5, -7.3, 4.4, 1.1)},
	{"kind": "truck", "rect": Rect2(6.7, 3.8, 2.9, 5.5)},
	{"kind": "crate", "rect": Rect2(9.6, 6.3, 1.5, 1.5)},
	{"kind": "generator", "rect": Rect2(-9.4, 5.1, 3.5, 2.3)},
	{"kind": "barrel", "rect": Rect2(-5.9, 5.1, 1.5, 1.5)},
	# Centrale. Les transformateurs scindent les lignes de vue du poste.
	{"kind": "transformer", "rect": Rect2(-18, -28.4, 5.7, 3.8)},
	{"kind": "busbank", "rect": Rect2(-5.8, -23.8, 6, 1.65)},
	{"kind": "generator", "rect": Rect2(3.35, -23.7, 3, 5.6)},
	{"kind": "barrel", "rect": Rect2(-7.3, -17.4, 1.6, 1.6)},
	# Chenillette et matériel gelé. Une traversée directe et un détour par l'aire nord.
	{"kind": "snowcat", "rect": Rect2(28.7, -7.2, 3.1, 6.4)},
	{"kind": "frozen_cargo", "rect": Rect2(22.8, 5, 6.8, 2.75)},
	{"kind": "frozen_cargo", "rect": Rect2(29, -14.7, 6.5, 2.5)},
	{"kind": "barrier", "rect": Rect2(19.2, -5.65, 3.4, 1.25)},
	# Ancien contrôle des billets, guichets et cloisons.
	{"kind": "counter", "rect": Rect2(-7.45, 19.7, 5.65, 1.45)},
	{"kind": "partition", "rect": Rect2(3.45, 19.1, .84, 5.15)},
	{"kind": "counter", "rect": Rect2(6.8, 22.05, 6.8, 1.45)},
	{"kind": "benches", "rect": Rect2(11.9, 27, 5.3, 1.45)},
	{"kind": "locker", "rect": Rect2(17.3, 18.5, 3.2, 1.55)},
	# Wagons immobilisés sur la voie ouest et rack de pièces sur le talus.
	{"kind": "wagon", "rect": Rect2(-33.15, -7.3, 3.15, 7)},
	{"kind": "wagon", "rect": Rect2(-33.15, 2.5, 3.15, 5.1)},
	{"kind": "rack", "rect": Rect2(-27.4, -9.75, 2.9, 4.3)},
	{"kind": "crate", "rect": Rect2(-25.8, 2.7, 1.8, 1.8)},
	# Objets du bunker, avec un parcours libre autour des deux piliers.
	{"kind": "generator", "rect": Rect2(31.7, 40.55, 2.2, 1.55)},
	{"kind": "generator", "rect": Rect2(36.8, 36.2, 2.2, 1.55)},
	{"kind": "crate", "rect": Rect2(60.4, 42.8, 1.65, 1.4)}
]
const EXTERIOR_PROPS := [
	{"kind": "pickup", "rect": Rect2(12.1, -12.4, 3.0, 2.1)},
	{"kind": "armored_pickup", "rect": Rect2(33.1, -20.0, 3.2, 2.1)},
	{"kind": "sports_car", "rect": Rect2(23.6, 18.4, 2.0, 3.7)},
	{"kind": "signal", "rect": Rect2(-4.05, 14.8, .55, .55)},
	{"kind": "tires", "rect": Rect2(31.75, -8.65, .92, .9)},
	{"kind": "pipes", "rect": Rect2(-27.9, -15.6, 2.25, 1.15)}
]
const DETAIL_POSTS := [
	Rect2(-19.62, -29.92, .34, .36),
	Rect2(24.77, -11.105, .46, .51), Rect2(35.77, -11.105, .46, .51),
	Rect2(7.39, 17.51, .42, .44), Rect2(12.44, 17.51, .42, .44),
	Rect2(16.59, 17.51, .42, .44), Rect2(20.24, 21.08, .42, .44),
	Rect2(-32.96, 11.115, 2.78, .45)
]
const SPAWNS := [
	{"room": 0, "pos": Vector2(-13.6, -10.6)}, {"room": 0, "pos": Vector2(8.15, -10.55)},
	{"room": 0, "pos": Vector2(-13.45, 5.45)}, {"room": 0, "pos": Vector2(13.45, 10.65)},
	{"room": 0, "pos": Vector2(-4.9, 10.65)}, {"room": 0, "pos": Vector2(4.9, -10.65)},
	{"room": 0, "pos": Vector2(13.45, -5.55)}, {"room": 0, "pos": Vector2(-13.45, -3.8)},
	{"room": 1, "pos": Vector2(-19.5, -27.6)}, {"room": 1, "pos": Vector2(-8.25, -27.55)},
	{"room": 1, "pos": Vector2(1.35, -24)}, {"room": 1, "pos": Vector2(-5, -14.55)},
	{"room": 2, "pos": Vector2(27.1, -12.9)}, {"room": 2, "pos": Vector2(33.55, 9.05)},
	{"room": 2, "pos": Vector2(33.55, 2.55)}, {"room": 2, "pos": Vector2(22.4, -2.95)},
	{"room": 3, "pos": Vector2(-6.65, 23.45)}, {"room": 3, "pos": Vector2(18.5, 27.1)},
	{"room": 3, "pos": Vector2(8.75, 26.35)}, {"room": 3, "pos": Vector2(15, 20.25)},
	{"room": 4, "pos": Vector2(-33.85, -8.95)}, {"room": 4, "pos": Vector2(-33.5, 9.6)},
	{"room": 4, "pos": Vector2(-28.5, .45)}, {"room": 4, "pos": Vector2(-22.3, 3.75)},
	{"room": MARKET, "pos": Vector2(-21, -33)}, {"room": MARKET, "pos": Vector2(-3, -37)},
	{"room": WORKSHOP, "pos": Vector2(2, 39)}, {"room": WORKSHOP, "pos": Vector2(21, 33)},
	{"room": BUNKER, "pos": Vector2(30, 35.6)}, {"room": BUNKER, "pos": Vector2(36, 43.25)},
	{"room": BUNKER, "pos": Vector2(41, 35.2)}
]

static func obstacles(opened: Array, armory_pos: Vector2, include_armory := true, train_gate_open := false) -> Array:
	var result := WALLS.duplicate()
	if include_armory:
		result.append(Rect2(armory_pos+ARMORY_FOOTPRINT.position, ARMORY_FOOTPRINT.size))
	for prop in PROPS + EXTERIOR_PROPS:
		result.append(prop.rect)
	result.append_array(DETAIL_POSTS)
	result.append(MARKET_STALL)
	for site: Vector2 in MARKET_STANDS:
		result.append(Rect2(site + Vector2(-1, -2.0), Vector2(2, .95)))
	for site: Vector2 in PROJECT_SITES + [PRESTIGE_SITE]:
		result.append(Rect2(site + Vector2(0, -1.30) + CONSOLE_FOOTPRINT.position, CONSOLE_FOOTPRINT.size))
	for site: Vector2 in [BUNKER_CONSOLE, TRAIN_PANEL + Vector2(0, 1.35)]:
		result.append(Rect2(site + CONSOLE_FOOTPRINT.position, CONSOLE_FOOTPRINT.size))
	result.append(TRAIN_HULL)
	result.append(TRAIN_TUNNEL)
	if not train_gate_open:
		result.append(TRAIN_GATE)
	for door in DOORS:
		if door.id not in opened:
			result.append(door.rect)
	for link in LINKS:
		if not link_is_open(link, opened):
			result.append(link.rect)
	return result

static func link_is_open(link: Dictionary, opened: Array) -> bool:
	return room_is_open(link.rooms[0], opened) and room_is_open(link.rooms[1], opened)

static func room_is_open(sector: int, opened: Array) -> bool:
	return sector == 0 or int(ROOMS[sector].get("requires", sector)) in opened

static func in_armory_range(pos: Vector2, armory_pos: Vector2, opened: Array) -> bool:
	return (pos.distance_squared_to(armory_pos) <= ARMORY_RANGE * ARMORY_RANGE
		and absf(ground_height(pos)-ground_height(armory_pos)) <= ARMORY_HEIGHT_TOLERANCE
		and cast_obstacles(obstacles(opened, armory_pos, false), pos, armory_pos - pos, 1.0) >= 1.0)

static func near_weapon_site(pos: Vector2, opened: Array) -> bool:
	return weapon_annex_at(pos, opened) > 0

static func weapon_annex_at(pos: Vector2, opened: Array) -> int:
	var sector := room_at(pos)
	if sector <= 0 or sector >= WEAPON_SITES.size() or sector not in opened:
		return 0
	var site: Vector2 = WEAPON_SITES[sector]
	if pos.distance_squared_to(site) <= WEAPON_RANGE * WEAPON_RANGE \
		and cast_obstacles(obstacles(opened, Vector2.ZERO, false), pos, site - pos, 1.0) >= 1.0:
		return sector
	return 0

# Distance to the nearest solid on the ray. A segment with reach 1 tests line of sight.
static func cast_obstacles(solids: Array, origin: Vector2, direction: Vector2, reach: float, padding := 0.0) -> float:
	var ix := 1.0 / direction.x if direction.x != 0.0 else 1e15
	var iy := 1.0 / direction.y if direction.y != 0.0 else 1e15
	var expansion := Vector2.ONE * padding
	for wall: Rect2 in solids:
		var low := wall.position - origin - expansion
		var high := wall.end - origin + expansion
		var near_x := (low.x if ix > 0 else high.x) * ix
		var far_x := (high.x if ix > 0 else low.x) * ix
		if near_x >= reach or far_x < 0.0:
			continue
		var near_y := (low.y if iy > 0 else high.y) * iy
		var entry := maxf(0.0, maxf(near_x, near_y))
		if entry >= reach:
			continue
		var far_y := (high.y if iy > 0 else low.y) * iy
		if entry <= minf(far_x, far_y):
			if entry == 0.0:
				return 0.0
			reach = entry
	return reach

static func room_at(pos: Vector2) -> int:
	for i in ROOMS.size():
		for cell: Rect2 in ROOMS[i].cells:
			if cell.has_point(pos):
				return i
	return 0

static func ground_height(pos: Vector2) -> float:
	for deck in DECKS:
		var outer: Rect2 = deck.outer
		if not outer.has_point(pos):
			continue
		var inner: Rect2 = deck.top
		var low := (pos - outer.position) / (inner.position - outer.position)
		var high := (outer.end - pos) / (outer.end - inner.end)
		return deck.rise * minf(1.0, minf(minf(low.x, low.y), minf(high.x, high.y)))
	return 0.0
