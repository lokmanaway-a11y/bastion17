extends Node3D

const Shape = preload("res://art/shapes.gd")
const Arena = preload("res://game/arena.gd")
const Economy = preload("res://game/economy.gd")
const Loot = preload("res://game/loot.gd")
const Chest = preload("res://art/chest.gd")
const FONT = preload("res://ui/fonts/BarlowCondensed-Bold.ttf")
const DARK := Color("222832")
const METAL := Color("505f67")
const GOLD := Color("ffbc6a00")
const VIOLET := Color("e979db00")
const MINT := Color("a0ffa600")

var _market: Node3D
var _merchant: Node3D
var _market_lamp: Label3D
var _casino: Node3D
var _wheel: Node3D
var _casino_label: Label3D
var _projects := {}
var _bunker: Node3D
var _bunker_label: Label3D
var _bunker_field: Node3D
var _passages: Array[Dictionary] = []

func _ready() -> void:
	_build_market()
	_build_casino()
	_build_projects()
	_build_passages()

func render(state: Dictionary, dt: float, sight) -> void:
	var data: Dictionary = state.get("economy", {})
	if data.is_empty():
		return
	_market.visible = Arena.room_is_open(Arena.MARKET, state.opened)
	_merchant.visible = data.merchant_active
	_market_lamp.text = "MARCHAND MYSTÉRIEUX" if data.merchant_active else "MARCHAND ABSENT"
	_market_lamp.modulate = Color("ffd79e") if data.merchant_active else Color("aa9788")
	_casino.visible = Arena.room_is_open(Arena.CASINO, state.opened) and _in_sight(sight, Economy.CASINO_SITE)
	if _casino.visible:
		_render_casino(state, dt)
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

func _render_casino(state: Dictionary, dt: float) -> void:
	var data: Dictionary = state.economy
	var elapsed: float = state.time - data.casino_at
	if elapsed < 1.15:
		_wheel.rotation.y = fposmod(_wheel.rotation.y + dt * (12.0 - elapsed * 8.0), TAU)
		_casino_label.text = "LA ROULETTE TOURNE"
	elif elapsed < 4.5:
		match data.casino_result:
			"empty": _casino_label.text = "AUCUN GAIN"
			"refund": _casino_label.text = "+2 500 CRÉDITS"
			"jackpot": _casino_label.text = "JACKPOT · +100 000"
			_: _casino_label.text = "COFFRE %s" % Loot.RARITIES[data.casino_result].name.to_upper()
	else:
		_casino_label.text = "ROULETTE · 5 000"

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
	var booth := _root(_market, Economy.MERCHANT_SITE)
	var frame := Shape.new()
	frame.box(Vector3(0, .45, -.25), Vector3(3.2, .9, .8), Color("554237"), .1)
	frame.box(Vector3(0, .94, -.25), Vector3(3.46, .10, 1.1), METAL, .1)
	for side in [-1, 1]:
		frame.beam(Vector3(side * 1.54, .02, -.7), Vector3(side * 1.54, 2.45, -.7), .13, .13, METAL)
		frame.box(Vector3(side * 1.48, 2.34, -.36), Vector3(.35, .15, .12), GOLD, .04)
	frame.box(Vector3(0, 2.46, -.7), Vector3(3.46, .12, 1.26), Color("714931"), .13)
	frame.box(Vector3(0, 2.36, -.04), Vector3(3.4, .11, .13), Color("8c6743"))
	frame.place(booth)
	_merchant = _root(booth, Vector2(0, -.54))
	var figure := Shape.new()
	figure.tube(Vector3.UP * .25, Vector3.UP * 1.63, .49, Color("302d33"), 7, .34)
	figure.tube(Vector3.UP * 1.55, Vector3.UP * 2.03, .32, Color("4d4140"), 8, .27)
	figure.tube(Vector3.UP * 2.02, Vector3.UP * 2.16, .27, Color("4d4140"), 8, .13)
	figure.box(Vector3(0, 1.85, .222), Vector3(.38, .13, .13), DARK, .05)
	for side in [-1, 1]:
		figure.box(Vector3(.09 * side, 1.87, .295), Vector3(.07, .018, .02), GOLD, .006)
	figure.place(_merchant)
	Shape.glow(_merchant, Vector3(0, .018, .5), Vector2(5.2, 4.3), Color("ffc56b90"))
	_market_lamp = _label(booth, "MARCHAND ABSENT", 2.83, GOLD, .01)
	for item: Dictionary in Economy.CHESTS:
		var root := _root(_market, item.pos)
		var rarity: Dictionary = Loot.RARITIES[item.rarity]
		var case := Chest.new()
		root.add_child(case)
		var ring := Shape.new()
		ring.arc(Vector3.UP * .023, 1.05, .06, Color(rarity.color, 0.0), 0.0, TAU, 22)
		ring.place(root, false)
		_label(root, "%s\n%d" % [rarity.name.to_upper(), item.price], 1.43, rarity.color)
	var prestige := _root(_market, Economy.PRESTIGE_SITE)
	_console(prestige, GOLD)
	_label(prestige, "PRESTIGE", 1.83, GOLD)

func _build_casino() -> void:
	_casino = _root(self, Economy.CASINO_SITE)
	var table := Shape.new()
	table.tube(Vector3.UP*.1, Vector3.UP*.94, .64, DARK, 10, .95)
	table.tube(Vector3.UP*.91, Vector3.UP*1.04, 1.43, Color("504461"), 18)
	table.tube(Vector3.UP*1.02, Vector3.UP*1.09, 1.32, Color("19544d"), 18)
	table.arc(Vector3.UP*1.095, 1.36, .055, VIOLET, 0.0, TAU, 28)
	table.tube(Vector3(0,1.10,-1.23), Vector3(0,1.29,-1.23), .11, GOLD, 5, .045)
	table.place(_casino)
	_wheel = _root(_casino, Vector2.ZERO)
	var disc := Shape.new()
	disc.tube(Vector3.UP*1.10, Vector3.UP*1.16, 1.16, Color("171b2c"), 20)
	var slots := [VIOLET, Color("34304100"), Color("61ddd100"), Color("252c3900")]
	for index in 24:
		var angle := TAU * index / 24.0
		disc.arc(Vector3.UP*1.17, 1.10, .29, slots[index % slots.size()], angle, angle + .23, 3)
	disc.tube(Vector3.UP*1.16, Vector3.UP*1.32, .21, GOLD, 8, .10)
	disc.place(_wheel)
	Shape.glow(_casino, Vector3.UP*.024, Vector2(7.7, 7.7), Color("df67c48d"))
	_casino_label = _label(_casino, "ROULETTE · 5 000", 2.0, VIOLET, .010)

func _build_projects() -> void:
	for id: String in Economy.PROJECTS:
		var info: Dictionary = Economy.PROJECTS[id]
		var root := _root(self, info.pos)
		_console(root, Color(info.color, 0.0))
		var ledger := Shape.new()
		ledger.box(Vector3(0, .025, 1.08), Vector3(2.46, .035, .21), DARK, .07)
		ledger.place(root, false)
		var fill := Shape.new()
		fill.box(Vector3(1.16, .038, 1.08), Vector3(2.32, .039, .124), Color(info.color, 0.0), .044)
		var bar := fill.place(root, false)
		bar.position.x = -1.16
		_projects[id] = {"root": root, "fill": bar, "label": _label(root, info.name.to_upper(), 1.90, info.color)}
	_bunker = _root(self, Economy.BUNKER_SITE)
	_console(_bunker, MINT)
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
