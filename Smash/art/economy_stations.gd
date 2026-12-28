extends Node3D

const Shape = preload("res://art/shapes.gd")
const Arena = preload("res://game/arena.gd")
const Economy = preload("res://game/economy.gd")
const Loot = preload("res://game/loot.gd")
const Chest = preload("res://art/chest.gd")
const Exploration = preload("res://art/exploration.gd")
const FONT = preload("res://ui/fonts/BarlowCondensed-Bold.ttf")
const DARK := Color("222832")
const METAL := Color("505f67")
const GOLD := Color("ffbc6a00")
const MINT := Color("a0ffa600")

var _market: Node3D
var _merchant: Node3D
var _market_lamp: Label3D
var _train: Node3D
var _train_panel: Node3D
var _train_label: Label3D
var _boarding: Node3D
var _boarding_label: Label3D
var _projects := {}
var _bunker: Node3D
var _bunker_label: Label3D
var _bunker_field: Node3D
var _passages: Array[Dictionary] = []

func _ready() -> void:
	_build_market()
	_build_train()
	_build_projects()
	_build_passages()

func render(state: Dictionary, _dt: float, sight) -> void:
	var data: Dictionary = state.get("economy", {})
	if data.is_empty():
		return
	_market.visible = Arena.room_is_open(Arena.MARKET, state.opened)
	_merchant.visible = data.merchant_active
	_market_lamp.text = "MARCHAND MYSTÉRIEUX" if data.merchant_active else "MARCHAND ABSENT"
	_market_lamp.modulate = Color("ffd79e") if data.merchant_active else Color("aa9788")
	_render_train(state, sight)
	for id: String in _projects:
		var view: Dictionary = _projects[id]
		var project: Dictionary = Economy.PROJECTS[id]
		view.root.visible = Arena.room_is_open(Arena.WORKSHOP, state.opened) and _in_sight(sight, project.pos)
		if not view.root.visible:
			continue
		var balance: int = data.projects.get(id, 0)
		view.fill.scale.x = maxf(0.001, float(balance) / float(project.price))
		view.label.text = "%s\n%d / %d" % [project.name.to_upper(), balance, project.price] if balance < project.price else "%s\nOPÉRATIONNEL" % project.name.to_upper()
	_bunker.visible = Arena.room_is_open(Arena.BUNKER, state.opened)
	var bunker_active: bool = data.bunker_until > state.time
	_bunker_field.visible = bunker_active
	if bunker_active:
		_bunker_label.text = "ABRI ACTIF · %d s" % ceili(data.bunker_until - state.time)
	elif Economy.project_complete(state, "bunker"):
		_bunker_label.text = "ABRI · PRÊT" if state.wave != data.bunker_wave else "ABRI · EN RECHARGE"
	else:
		_bunker_label.text = "ABRI · À FINANCER"
	for trap: Dictionary in _passages:
		var open: bool = Arena.link_is_open(trap.link, state.opened) if trap.has("link") else trap.door in state.opened
		trap.arc.visible = open and data.generator_until > state.time and _in_sight(sight, trap.pos)
		if trap.arc.visible:
			trap.arc.scale.y = .68 + .31 * sin(state.time * 19.0 + trap.pos.x)

func _render_train(state: Dictionary, sight) -> void:
	var data: Dictionary = state.economy
	var open := Arena.room_is_open(Arena.BUNKER, state.opened)
	var ready := Economy.train_gate_open(state)
	var escaped: bool = state.get("escaped", false)
	_train.visible = open and Economy.escape_progress(state) < 1.0
	_train.position.x = Arena.TRAIN_HULL.get_center().x + Economy.train_displacement(state)
	_train_panel.visible = open and not escaped and _in_sight(sight, Arena.TRAIN_PANEL)
	_boarding.visible = ready and not escaped and _in_sight(sight, Arena.TRAIN_BOARD)
	_boarding_label.text = "EMBARQUEMENT"
	if ready:
		_train_label.text = "HANGAR OUVERT"
	elif Economy.train_charged(state):
		_train_label.text = "PORTE DU HANGAR\n%d / %d CRÉDITS" % [data.train_funded, Economy.TRAIN_PRICE]
	else:
		_train_label.text = "ALIMENTER LE TRAIN\n%d / %d ZOMBIES" % [data.train_kills, data.train_goal]

func _in_sight(sight, pos: Vector2) -> bool:
	return sight == null or sight.visible_at(pos)

func _root(parent: Node3D, at: Vector2) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.position = Vector3(at.x, 0, at.y)
	return node

func _label(parent: Node3D, text: String, height: float, color: Color, size := .008) -> Label3D:
	var label := Label3D.new()
	label.font = FONT
	label.text = text
	label.font_size = 40
	label.pixel_size = size
	label.modulate = Color(color, 1.0)
	label.outline_modulate = Color("141a22")
	label.outline_size = 9
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = height
	parent.add_child(label)
	return label

func _build_market() -> void:
	_market = _root(self, Vector2.ZERO)
	var booth := _root(_market, Arena.MARKET_STALL.get_center())
	var timber := Color("594136")
	var canvas := Color("885d3c")
	var frame := Shape.new()
	frame.box(Vector3(0, .47, .34), Vector3(4.9, .94, .94), timber, .055)
	frame.box(Vector3(0, .98, .31), Vector3(4.89, .11, 1.01), METAL, .075)
	frame.box(Vector3(0, 1.09, .817), Vector3(4.5, .068, .013), GOLD, .016)
	for side in [-1, 1]:
		for z in [-.73, .73]:
			frame.beam(Vector3(side * 2.37, .02, z), Vector3(side * 2.37, 2.68, z), .14, .14, METAL)
		frame.box(Vector3(side * 1.58, 1.15, .12), Vector3(.66, .23, .6), DARK, .05)
		frame.box(Vector3(side * 1.58, 1.27, .12), Vector3(.61, .055, .56), canvas, .02)
		frame.tube(Vector3(side * 2.0, 2.09, .74), Vector3(side * 2.0, 2.37, .74), .108, GOLD, 8)
	frame.box(Vector3(0, 2.68, 0), Vector3(4.9, .14, 1.65), canvas, .07)
	for i in 12:
		var color := Color("aa774c") if i % 2 == 0 else canvas
		frame.box(Vector3(-2.2 + i * .4, 2.57, .75), Vector3(.392, .15, .13), color, .034)
	frame.place(booth)
	_merchant = _root(booth, Vector2(0, -.32))
	var figure := Shape.new()
	figure.tube(Vector3.UP * .17, Vector3.UP * 1.62, .60, Color("352e38"), 7, .39)
	figure.tube(Vector3.UP * 1.51, Vector3.UP * 2.06, .37, Color("696355"), 8, .26)
	figure.tube(Vector3.UP * 2.05, Vector3.UP * 2.20, .26, Color("756351"), 8, .07)
	figure.box(Vector3(0, 1.86, .239), Vector3(.43, .22, .18), Color("171b24"), .055)
	figure.box(Vector3(0, 1.75, .32), Vector3(.43, .098, .075), Color("9d6049"), .035)
	for side in [-1, 1]:
		figure.box(Vector3(.092 * side, 1.90, .34), Vector3(.075, .027, .031), GOLD, .008)
		figure.beam(Vector3(side * .31, 1.58, .08), Vector3(side * .56, 1.10, .45), .18, .19, Color("4b4650"), .048)
		figure.box(Vector3(side * .58, 1.11, .47), Vector3(.165, .11, .24), Color("8c7460"), .035)
	figure.place(_merchant)
	Shape.glow(_merchant, Vector3(0, .018, .8), Vector2(7.5, 5.2), Color("ffc56b90"))
	_market_lamp = _label(booth, "MARCHAND ABSENT", 3.03, GOLD, .012)
	for item: Dictionary in Economy.CHESTS:
		var root := _root(_market, item.pos + Vector2(0, -1.525))
		var rarity: Dictionary = Loot.RARITIES[item.rarity]
		var trim := Color(rarity.color, 0.0)
		var stand := Shape.new()
		stand.box(Vector3(0, .37, 0), Vector3(1.86, .74, .83), DARK, .06)
		stand.box(Vector3(0, .76, 0), Vector3(2.0, .12, .95), METAL, .06)
		stand.box(Vector3(0, .44, .425), Vector3(1.57, .09, .035), trim, .023)
		stand.place(root)
		var case := Chest.new()
		root.add_child(case)
		case.position.y = .82
		Shape.glow(root, Vector3(0, .024, .67), Vector2(3.2, 2.8), Color(rarity.color, .57))
		_label(root, "%s\n%d CRÉDITS" % [rarity.name.to_upper(), item.price], 1.92, rarity.color, .009)
	var prestige := _root(_market, Economy.PRESTIGE_SITE)
	_console(_root(prestige, Vector2(0, -1.30)), GOLD)
	_label(prestige, "PRESTIGE", 1.83, GOLD)

func _build_train() -> void:
	_train = Exploration.build_escape_train(self)
	_train_panel = _root(self, Arena.TRAIN_PANEL)
	_console(_root(_train_panel, Vector2(0, 1.35)), GOLD)
	_train_label = _label(_train_panel, "ALIMENTER LE TRAIN", 2.12, GOLD, .011)
	var pad := Shape.new()
	for side in [-1, 1]:
		for i in 4:
			pad.box(Vector3(side * (1.14 - i * .32), .035, .20 + i * .19),
				Vector3(.092, .04, .40), GOLD, .012, Basis(Vector3.UP, side * .60))
	pad.place(_train_panel, false)
	_boarding = _root(self, Arena.TRAIN_BOARD)
	var marker := Shape.new()
	marker.arc(Vector3.UP * .037, .96, .105, MINT, 0.0, TAU, 30)
	for side in [-1, 1]:
		marker.beam(Vector3(side * .44, .044, .24), Vector3(0, .044, -.48), .12, .027, MINT, .01)
	marker.place(_boarding, false)
	Shape.glow(_boarding, Vector3.UP * .024, Vector2(3.2, 3.2), Color("afffb479"))
	_boarding_label = _label(_boarding, "EMBARQUEMENT", 1.82, MINT, .010)

func _build_projects() -> void:
	for id: String in Economy.PROJECTS:
		var info: Dictionary = Economy.PROJECTS[id]
		var root := _root(self, info.pos)
		_console(_root(root, Vector2(0, -1.30)), Color(info.color, 0.0))
		var ledger := Shape.new()
		ledger.box(Vector3(0, .025, 1.08), Vector3(2.46, .035, .21), DARK, .07)
		ledger.place(root, false)
		var fill := Shape.new()
		fill.box(Vector3(1.16, .038, 1.08), Vector3(2.32, .039, .124), Color(info.color, 0.0), .044)
		var bar := fill.place(root, false)
		bar.position.x = -1.16
		_projects[id] = {"root": root, "fill": bar, "label": _label(root, info.name.to_upper(), 1.90, info.color)}
	_bunker = _root(self, Economy.BUNKER_SITE)
	_console(_root(_bunker, Arena.BUNKER_CONSOLE - Economy.BUNKER_SITE), MINT)
	_bunker_label = _label(_bunker, "ABRI · À FINANCER", 1.84, MINT)
	var field := Shape.new()
	var rect := Arena.BUNKER_SAFE.grow(-.12)
	var x := rect.position.x
	var z := rect.position.y
	var x_end := rect.end.x
	var z_end := rect.end.y
	var corners := [Vector3(x,.043,z), Vector3(x_end,.043,z), Vector3(x_end,.043,z_end), Vector3(x,.043,z_end)]
	for edge in 4:
		var a: Vector3 = corners[edge]
		var b: Vector3 = corners[(edge + 1) % 4]
		field.beam(a,b,.12,.08,MINT,.005)
		for rung in 8:
			var foot := a.lerp(b, (rung + 1) / 9.0)
			field.beam(foot,foot + Vector3.UP * (.34 if rung % 2 == 0 else .18),.072,.07,MINT,.01)
	_bunker_field = field.place(self, false)
	_bunker_field.visible = false
	var center := rect.get_center()
	Shape.glow(_bunker_field, Vector3(center.x, .024, center.y), rect.size, Color("86e68f77"))

func _console(root: Node3D, lamp: Color) -> void:
	var frame := Shape.new()
	frame.box(Vector3(0,.085,0), Vector3(1.53,.17,1.03), METAL, .1)
	frame.box(Vector3(0,.57,0), Vector3(1.36,.95,.77), DARK, .07)
	frame.box(Vector3(0,1.10,-.04), Vector3(1.49,.21,.9), METAL, .09)
	frame.box(Vector3(0,1.17,.03), Vector3(1.19,.13,.69), Color("33444e"), .075)
	frame.box(Vector3(-.14,1.248,.04), Vector3(.69,.017,.31), lamp, .048)
	frame.box(Vector3(.42,1.248,.04), Vector3(.17,.032,.17), Color("ebbf7060"), .045)
	frame.box(Vector3(0,.71,.393), Vector3(.75,.066,.031), lamp, .02)
	frame.place(root)

func _build_passages() -> void:
	for door: Dictionary in Arena.DOORS:
		_passages.append({"door": door.id, "pos": door.rect.get_center(), "arc": _passage_arc(door.rect)})
	for link: Dictionary in Arena.LINKS:
		_passages.append({"link": link, "pos": link.rect.get_center(), "arc": _passage_arc(link.rect)})

func _passage_arc(rect: Rect2) -> Node3D:
	var root := _root(self, rect.get_center())
	if rect.size.x < rect.size.y:
		root.rotation.y = PI * .5
	var arc := Shape.new()
	var width := maxf(rect.size.x, rect.size.y)
	var previous := Vector3(-width * .5, .16, 0)
	for index in 12:
		var x := -width * .5 + width * (index + 1) / 12.0
		var next := Vector3(x, .12 + .24 * (index % 2), sin(index * 2.1) * .18)
		arc.beam(previous, next, .052, .052, Color("6ee4ff00"))
		previous = next
	arc.place(root, false)
	Shape.glow(root, Vector3.UP*.023, Vector2(width + 1.0, 2.4), Color("6deaffb0"))
	root.visible = false
	return root
