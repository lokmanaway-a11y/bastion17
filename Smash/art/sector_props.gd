extends RefCounted

const Shapes = preload("res://art/shapes.gd")
const UP = Vector3.UP
const STEEL := Color("3b4b51")
const IRON := Color("1d272d")
const EDGE := Color("647780")
const RUST := Color("87533f")
const GLASS := Color("314c56")
const PAPER := Color("ac9f85")
const FROST := Color("9cafba")
const ICE := Color("c1e0f0")
const ELECTRIC := Color("77d8b600")
const GOLD := Color("d89b55")
const RED := Color("ea593c00")

static func build(m: Shapes, kind: String, x: float, z: float, at: Vector2) -> void:
	match kind:
		"transformer", "busbank":
			_power(m, x, z, kind == "transformer")
		"snowcat":
			_snowcat(m, x, z)
		"counter", "partition", "benches", "locker":
			_terminal(m, kind, x, z)
		"wagon", "rack":
			_rail(m, kind, x, z, at)

static func _power(m: Shapes, x: float, z: float, high: bool) -> void:
	m.box(Vector3(0, .19, 0), Vector3(x, .38, z), STEEL, .14)
	m.box(Vector3(0, .76, 0), Vector3(x * .96, .88, z * .91), IRON, .10)
	var bays := 4 if high else 6
	for i in bays:
		var px := (float(i) / float(bays - 1) - .5) * x * .81
		var deep := Vector3(px, 1.29, 0)
		m.box(Vector3(px, .78, 0), Vector3(x * .82 / bays, .78, z * .96), STEEL, .09)
		m.box(deep, Vector3(x * .82 / bays, .17, z * .88), EDGE, .08)
		if high:
			m.tube(deep, deep + UP * .79, .19, IRON, 12)
			for j in 5:
				m.tube(deep + UP * (.15 + j * .127), deep + UP * (.22 + j * .127),
					.30 - .019 * j, Color("a07c53"), 12)
			m.tube(deep + UP * .79, deep + UP * .91, .21, GOLD, 12)
		else:
			m.box(deep + UP * .15, Vector3(.33, .13, z * .61), IRON, .03)
			m.box(deep + UP * .225, Vector3(.087, .035, z * .31), ELECTRIC)
	for side: int in [-1, 1]:
		var radius := .098 if high else .053
		var line := Vector3(-x * .46, 1.16, z * .438 * side)
		m.tube(line, Vector3(x * .46, line.y, line.z), radius, RUST, 9)
		for j in 7:
			var px := (j - 3) * x * .107
			m.box(Vector3(px, .56, z * .474 * side), Vector3(.09, .43, .036), EDGE)
	if high:
		m.beam(Vector3(-x * .45, 2.23, 0), Vector3(x * .45, 2.23, 0), .13, .13, RUST)

static func _snowcat(m: Shapes, x: float, z: float) -> void:
	var paint := Color("856d4f")
	for side: int in [-1, 1]:
		var px := side * x * .35
		m.box(Vector3(px, .44, 0), Vector3(x * .29, .73, z), IRON, .18, Basis.IDENTITY, .13)
		for i in 12:
			var pz := (i - 5.5) * z / 12.7
			m.box(Vector3(px, .79, pz), Vector3(x * .30, .13, .15), STEEL, .021)
			if i in [3, 5, 6, 8, 10, 11]:
				m.box(Vector3(px - .08, .868, pz + .065), Vector3(x * .26, .051, .19), FROST, .037)
		for i in 4:
			var wheel := Vector3(px + side * x * .14, .39, (i - 1.5) * z / 4.77)
			m.tube(wheel, wheel + Vector3.RIGHT * .034 * side, .27, EDGE, 10)
		m.box(Vector3(px, .97, -z * .38), Vector3(.4, .25, .15), Color("a4c4cd88"), .035)
	m.box(Vector3(0, .91, 0), Vector3(x * .94, .46, z * .93), paint, .18)
	m.box(Vector3(0, 1.32, -z * .25), Vector3(x * .83, .67, z * .42), paint, .17, Basis.IDENTITY, .09)
	m.box(Vector3(0, 1.71, -z * .05), Vector3(x * .78, .68, z * .31), STEEL, .21, Basis.IDENTITY, .11)
	m.box(Vector3(0, 1.79, -z * .213), Vector3(x * .65, .31, .092), GLASS, .02, Basis(Vector3.RIGHT, -.21))
	m.box(Vector3(0, 2.10, -z * .053), Vector3(x * .77, .135, z * .31), FROST, .21)
	m.box(Vector3(x * .12, 2.177, -z * .035), Vector3(x * .45, .076, z * .22), ICE, .32)
	m.box(Vector3(0, 1.16, z * .255), Vector3(x * .78, .71, z * .34), STEEL, .17)
	m.box(Vector3(.16, 1.558, z * .23), Vector3(x * .61, .19, z * .31), FROST, .18)
	for i in 5:
		m.box(Vector3((i - 2) * x * .118, 1.26, -z * .464), Vector3(.075, .38, .022), IRON)

static func _terminal(m: Shapes, kind: String, x: float, z: float) -> void:
	var enamel := Color("5e5e56")
	var wood := Color("6c4c3b")
	match kind:
		"counter":
			m.box(Vector3(0, .31, 0), Vector3(x, .62, z * .91), enamel, .05)
			m.box(Vector3(0, .67, 0), Vector3(x, .14, z), wood, .04)
			for i in 4:
				var pos := Vector3(x * (.214 * i - .31), .39, z * .47)
				m.box(pos, Vector3(x * .19, .37, .055), STEEL, .031)
				m.box(pos + Vector3(0, .072, .029), Vector3(.24, .038, .034), EDGE)
				m.box(Vector3(pos.x, .747, -.26 + .13 * i), Vector3(.34, .018, .27), PAPER,
					.013, Basis(UP, .34 * i))
			m.box(Vector3(x * .24, .825, -.13), Vector3(.56, .15, .55), IRON, .052)
			m.box(Vector3(x * .24, 1.015, -.16), Vector3(.61, .37, .23), STEEL, .06, Basis(Vector3.RIGHT, .19))
			m.box(Vector3(x * .24, 1.036, -.037), Vector3(.51, .245, .02), GLASS, .032, Basis(Vector3.RIGHT, .19))
			m.box(Vector3(-x * .34, .88, .04), Vector3(.29, .28, .27), enamel, .02, Basis(UP, -.34))
		"partition":
			m.box(Vector3(0, .28, 0), Vector3(x, .56, z), wood, .04)
			for i in 8:
				var px := (i - 3.5) * x * .118
				var tall: float = [1.73, 1.26, 1.17, .7, .85, 1.17, 1.38, 1.71][i]
				m.box(Vector3(px, tall * .5, 0), Vector3(x * .108, tall, z * .74),
					enamel if i % 3 == 0 else wood, .02)
			m.beam(Vector3(-x * .46, .71, z * .36), Vector3(x * .38, 1.4, z * .36), .07, .07, RUST)
		"benches":
			m.box(Vector3(0, .19, 0), Vector3(x, .40, z * .87), IRON, .04)
			for i in 5:
				var px := (i - 2) * x * .197
				var seat := Color("6d493e") if i in [1, 4] else Color("506862")
				m.box(Vector3(px, .47, -.16), Vector3(x * .177, .23, z * .68), seat, .063)
				if i != 4:
					m.box(Vector3(px, .81, z * .30), Vector3(x * .172, .6, .18), seat,
						.049, Basis(Vector3.RIGHT, .18))
			m.box(Vector3(x * .33, .625, -.37), Vector3(.33, .065, .43), PAPER, .036, Basis(UP, -.63))
		"locker":
			m.box(Vector3(0, .77, 0), Vector3(x, 1.54, z), IRON, .073)
			for i in 4:
				var px := (i - 1.5) * x * .244
				var t := 1.37 if i == 2 else 1.54
				var offset := .06 if i == 2 else -.04
				m.box(Vector3(px, t * .5, z * .46 + offset), Vector3(x * .227, t, .077), enamel, .043)
				for k in 3:
					m.box(Vector3(px, 1.13 + .081 * k, z * .47 + offset + .04), Vector3(.28, .027, .015), IRON)
				m.box(Vector3(px + x * .072, .67, z * .47 + offset + .047), Vector3(.035, .153, .021), EDGE)

static func _rail(m: Shapes, kind: String, x: float, z: float, at: Vector2) -> void:
	if kind == "rack":
		m.box(Vector3(0, .20, 0), Vector3(x, .4, z), IRON, .09)
		for side: int in [-1, 1]:
			for edge: int in [-1, 1]:
				m.box(Vector3(x * .46 * side, .81, z * .45 * edge), Vector3(.13, 1.62, .14), RUST)
			m.box(Vector3(0, 1.57, z * .44 * side), Vector3(x, .13, .16), EDGE)
		for i in 5:
			var px := (i - 2) * x * .16
			var foot := Vector3(px, .75, -z * .40)
			m.tube(foot, Vector3(px, .75, z * .40), .14, STEEL, 9)
		for i in 4:
			var px := (i - 1.5) * x * .21
			var foot := Vector3(px, 1.29, -z * .37)
			m.tube(foot, Vector3(px, 1.29, z * .36), .16, RUST, 9)
		return

	var paint := Color("744b40") if at.y < 0 else Color("5d6758")
	m.box(Vector3(0, .48, 0), Vector3(x * .89, .41, z), IRON, .12)
	for side: int in [-1, 1]:
		for wheel: int in [-1, 1]:
			var p := Vector3(side * x * .30, .43, wheel * z * .33)
			m.tube(p, p + Vector3.RIGHT * side * .17, .38, IRON, 12)
			m.tube(p + Vector3.RIGHT * side * .172, p + Vector3.RIGHT * side * .192, .26, EDGE, 10)
		m.box(Vector3(0, .74, side * z * .471), Vector3(x, .21, .22), RUST)
		m.box(Vector3(side * x * .442, 1.13, 0), Vector3(.20, .84, z * .94), paint, .057)
		m.box(Vector3(side * x * .442, 1.563, 0), Vector3(.235, .09, z * .94), EDGE, .037)
		for i in 6:
			m.box(Vector3(side * x * .474, 1.15, (i - 2.5) * z * .16), Vector3(.093, .82, .102), IRON)
		m.box(Vector3(side * x * .35, 1.07, side * z * .478), Vector3(.15, .102, .036), RED)
	m.box(Vector3(0, 1.06, 0), Vector3(x * .81, .56, z * .83), paint.darkened(.29), .10)
	for i in 7:
		var pz := (i - 3) * z * .102
		m.box(Vector3(0, 1.35, pz), Vector3(x * .725, .042, .079), STEEL)
	if at.y > 0:
		m.box(Vector3(-.2, 1.53, -.17), Vector3(x * .58, .34, z * .72), Color("857b68"),
			.23, Basis(UP, -.033), .11)
