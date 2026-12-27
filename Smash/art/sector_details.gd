extends RefCounted

const Arena = preload("res://game/arena.gd")
const Shapes = preload("res://art/shapes.gd")
const FONT = preload("res://ui/fonts/BarlowCondensed-Bold.ttf")
const UP = Vector3.UP
const STEEL := Color("394b54")
const IRON := Color("1b2b34")
const EDGE := Color("617481")
const OLD_PAINT := Color("a18156")
const RUST := Color("775044")
const COLD := Color("94adbe")
const PAPER := Color("877b69")

static func build(root: Node3D) -> void:
	var floor := Shapes.new()
	var frame := Shapes.new()
	_quay(root, floor, frame)
	_central(root, floor, frame)
	_hangar(root, floor, frame)
	_terminal(root, floor, frame)
	_rail(root, floor, frame)
	_mooring(frame)
	floor.place(root, false)
	frame.place(root)

static func stencil(root: Node3D, at: Vector2, text: String, ink: Color, px := .011, height := .069) -> Label3D:
	var label := Label3D.new()
	label.font = FONT
	label.font_size = 56
	label.pixel_size = px
	label.outline_size = 8
	label.modulate = ink
	label.outline_modulate = Color("10181e")
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.text = text
	label.rotation.x = -PI * .5
	label.position = Vector3(at.x, height, at.y)
	root.add_child(label)
	return label

static func lamp(root: Node3D, at: Vector3, color: Color, reach: float, power: float) -> void:
	var bulb := OmniLight3D.new()
	bulb.position = at
	bulb.light_color = color
	bulb.light_energy = power
	bulb.omni_range = reach
	bulb.omni_attenuation = 1.65
	bulb.shadow_enabled = false
	root.add_child(bulb)
	Shapes.glow(root, Vector3(at.x, .048, at.z), Vector2.ONE * reach * 2.0, Color(color, .20))

static func _ground_plate(m: Shapes, at: Vector2, size: Vector2, color: Color) -> void:
	m.box(Vector3(at.x, .014, at.y), Vector3(size.x, .024, size.y), color, .09)
	for x: int in [-1, 1]:
		for z: int in [-1, 1]:
			var bolt := Vector3(at.x + x * (size.x * .5 - .13), .036, at.y + z * (size.y * .5 - .11))
			m.tube(bolt, bolt + UP * .016, .038, EDGE, 6)

static func _quay(root: Node3D, m: Shapes, frame: Shapes) -> void:
	var paint := Color("a68858")
	var conduit := Color("48545a")
	m.arc(Vector3(0, .027, 0), 3.55, .082, STEEL, 0.0, TAU, 56)
	for i in 4:
		var angle := i * PI * .5
		m.arc(Vector3(0, .032, 0), 3.37, .095, paint, angle + .27, angle + 1.30, 10)
		m.arc(Vector3(0, .03, 0), 3.60, .065, EDGE, angle - .1, angle + .1, 5)
	m.arc(Vector3(0, .024, 0), 1.45, .05, paint, .23, TAU - .23, 36)
	for x: int in [-1, 1]:
		for z: int in [-1, 1]:
			for i in 7:
				var p := Vector3(x * (4.1 + i * .73), .027, z * 2.31)
				m.box(p, Vector3(.43 - i * .01, .012, .049), paint)
			for i in 4:
				m.box(Vector3(x * 2.31, .024, z * (4.05 + i * .82)), Vector3(.059, .012, .49), paint)
	m.beam(Vector3(-10.2, .02, -4.43), Vector3(-7.3, .02, 4.3), .018, .15, conduit)
	m.beam(Vector3(7.7, .02, -3.48), Vector3(12.32, .02, 3.21), .018, .11, conduit)
	stencil(root, Vector2(0, -.09), "17", Color("c29c65"), .029)
	for i in 12:
		var offset := float(i) - 5.5
		var mark := Vector3(-9.67 + offset * .414, .027, -3.4 - sin(offset * .49) * .31)
		m.box(mark, Vector3(.21 + .02 * (i % 7), .012, .065), Color("766254"),
			.02, Basis(UP, float(i % 4) * .38))
		m.box(Vector3(5.5 + offset * .47, .023, 5.0 + offset * offset * .043),
			Vector3(.29, .012, .083), IRON, .033, Basis(UP, -.083 * offset))
	for p in [Vector2(-13.1, 2.15), Vector2(12.3, 5.57)]:
		_ground_plate(m, p, Vector2(1.7, .5), IRON)
		m.box(Vector3(p.x, .049, p.y), Vector3(1.20, .033, .074), Color("e6ad6300"))
		lamp(root, Vector3(p.x, 1.68, p.y), Color("ffbc7c"), 6.2, .85)

	# Piles du quai sous le plancher, au-dessus de l'eau.
	for px: float in [-13.7, -9.4, -4.8, 3.8, 7.7, 12.35]:
		var north := px < 7.9
		var p := Vector3(px, -.51, -14.1 if north else 13.83)
		if north and px > -10.0 and px < 8.5:
			continue
		frame.tube(p, p + UP * 1.13, .30, IRON, 10)
		frame.tube(p + UP * .87, p + UP * 1.17, .355, STEEL, 10)

static func _central(root: Node3D, m: Shapes, frame: Shapes) -> void:
	var trace := Color("82764e")
	_ground_plate(m, Vector2(-4.8, -20.83), Vector2(7.02, .83), IRON)
	_ground_plate(m, Vector2(-14.55, -23.09), Vector2(3.55, .63), IRON)
	for i in 17:
		m.box(Vector3(-7.97 + .382 * i, .046, -20.83), Vector3(.10, .023, .70), EDGE)
	for i in 9:
		m.box(Vector3(-16.05 + .37 * i, .045, -23.09), Vector3(.074, .022, .52), EDGE)
	for side: int in [-1, 1]:
		m.box(Vector3(-5.1, .027, -18.4 + side * .87), Vector3(3.42, .014, .052), trace)
		for j in 8:
			m.box(Vector3(-6.48 + j * .39, .027, -18.4 + side * .55),
				Vector3(.13, .021, .436), trace, 0.0, Basis(UP, .56))
	var cable := PackedVector3Array([Vector3(-19.1, .063, -23.6), Vector3(-15.2, .056, -22.56),
		Vector3(-11.4, .061, -21.37), Vector3(-6.1, .07, -21.28), Vector3(-.25, .079, -21.31)])
	for side: int in [-1, 1]:
		for i in range(1, cable.size()):
			var offset := Vector3(0, 0, .112 * side)
			m.tube(cable[i - 1] + offset, cable[i] + offset, .036, RUST, 6)
	var p := Vector3(-19.45, .0, -29.74)
	frame.box(p + UP * .9, Vector3(.34, 1.8, .36), STEEL, .036)
	frame.box(p + UP * 1.78, Vector3(.68, .18, .42), IRON)
	frame.box(p + UP * 1.87, Vector3(.55, .028, .29), Color("8edabb00"))
	lamp(root, Vector3(-12.2, 1.72, -24.9), Color("87dabe"), 8.4, 1.35)
	lamp(root, Vector3(5.5, 1.77, -19.3), Color("85d6ba"), 6.2, 1.10)

static func _hangar(root: Node3D, m: Shapes, frame: Shapes) -> void:
	for i in 9:
		var pz := -3.48 + i * 1.31
		for side: int in [-1, 1]:
			m.box(Vector3(28.1 + side * 4.68, .026, pz), Vector3(.071, .018, .57), COLD)
	for i in 7:
		var px := 19.22 + i * .66
		m.box(Vector3(px, .032, -3.89), Vector3(.375, .018, .048), Color("737f82"))
		m.box(Vector3(px, .032, 3.81), Vector3(.375, .018, .048), Color("737f82"))
	for i in 24:
		var pz := -10.7 + i * .701
		for side: int in [-1, 1]:
			var px := 29.7 + side * 1.05 - pow(float(i) / 11.0, 2) * .278
			if i % 7 != 2:
				m.box(Vector3(px, .032, pz), Vector3(.11 + side * .025, .02, .42), STEEL,
					.028, Basis(UP, -.052 * i))
	# Ancien portique du hangar. La traverse haute ne couvre pas l'aire de combat.
	for px in [25.0, 36.0]:
		frame.box(Vector3(px, 1.49, -10.85), Vector3(.46, 2.98, .51), STEEL, .08)
		frame.box(Vector3(px, 2.88, -10.85), Vector3(.65, .26, .67), EDGE, .047)
		frame.box(Vector3(px, 3.029, -10.85), Vector3(.46, .10, .41), COLD, .062)
	frame.beam(Vector3(25.0, 2.93, -10.85), Vector3(36.0, 2.93, -10.85), .23, .36, STEEL)
	for j in 8:
		var px := 25.55 + j * 1.39
		frame.beam(Vector3(px, 2.9, -10.88), Vector3(px + .63, 3.29, -10.88), .07, .081, EDGE)
	frame.beam(Vector3(25, 3.29, -10.88), Vector3(36, 3.29, -10.88), .083, .131, STEEL)
	for p in [Vector3(26.65, 2.20, -8.65), Vector3(34.85, 2.12, 6.45)]:
		lamp(root, p, Color("a3d8ff"), 7.0, 1.20)
		_ground_plate(m, Vector2(p.x, p.z), Vector2(1.18, .41), STEEL)
		m.box(Vector3(p.x, .047, p.z), Vector3(.82, .041, .058), Color("a1deff00"))

static func _terminal(root: Node3D, m: Shapes, frame: Shapes) -> void:
	for x: int in [-1, 1]:
		for i in 5:
			m.box(Vector3(2.42 * x, .025, 14.19 + i * .60), Vector3(.057, .018, .36), OLD_PAINT)
	for x: float in [9.56, 14.62, 18.77]:
		_ground_plate(m, Vector2(x, 18.33), Vector2(1.21, .29), IRON)
		m.box(Vector3(x, .05, 18.33), Vector3(.86, .034, .059), Color("e1a15e00"))
	for i in 18:
		var pos := Vector3(7.9 + i * .65, .024, 18.83 + sin(i * 2.78) * .38)
		var rotor := Basis(UP, .82 * i)
		m.box(pos, Vector3(.23, .028, .41), PAPER, .04, rotor)
		if i % 3 == 2:
			m.box(pos + Vector3(.22, .023, -.17), Vector3(.32, .057, .15), RUST, .04, rotor)
	# Charpente mise à nu autour de l'ancien hall d'attente.
	for x: float in [7.6, 12.65, 16.8, 20.45]:
		var z := 17.73 if x < 20.0 else 21.3
		frame.box(Vector3(x, 1.57, z), Vector3(.42, 3.14, .44), IRON, .036)
		frame.box(Vector3(x, 2.93, z), Vector3(.56, .26, .60), RUST, .042)
		var end := Vector3(x + .24, 2.76, z + 1.73 if x < 20.0 else z - 1.18)
		frame.beam(Vector3(x, 3.02, z), end, .13, .16, STEEL)
	frame.beam(Vector3(7.55, 3.09, 17.76), Vector3(20.3, 3.09, 17.76), .18, .18, IRON)
	for i in 4:
		var px := 11.2 + i * 1.42
		frame.beam(Vector3(px, 3.14, 17.79), Vector3(px + .069, 2.86, 18.9 + i % 2 * .31),
			.36, .052, RUST)
	for i in 15:
		var p := Vector3(-8.72 + .088 * (i % 5), .03, 14.55 + i * .704)
		m.box(p, Vector3(.23 + .046 * (i % 4), .049, .18), Color("545948"),
			.032, Basis(UP, .56 * i))
		if i % 4 == 2:
			m.box(p + Vector3(.37, .014, -.19), Vector3(.14, .077, .38), RUST, .024, Basis(UP, i * .79))
	var wire := PackedVector3Array([Vector3(12.65, 3.0, 17.92), Vector3(14.03, 2.62, 18.31),
		Vector3(15.71, 2.48, 18.21), Vector3(16.8, 3.03, 17.92)])
	for i in range(1, wire.size()):
		frame.tube(wire[i - 1], wire[i], .028, IRON, 6)
	frame.box(Vector3(16.72, 2.55, 17.995), Vector3(1.45, .18, .22), IRON, .041)
	frame.box(Vector3(16.72, 2.48, 18.05), Vector3(1.16, .055, .15), Color("df9d6100"))
	lamp(root, Vector3(16.72, 2.42, 18.26), Color("ecab76"), 8.9, 1.24)
	lamp(root, Vector3(-6.1, 1.37, 22.56), Color("b58265"), 5.2, .83)

static func _rail(root: Node3D, m: Shapes, frame: Shapes) -> void:
	for i in 41:
		var pz := -10.73 + i * .543
		var color := IRON.lerp(RUST, float((i * 13) % 7) * .086)
		m.box(Vector3(-31.57, .025, pz), Vector3(2.64, .051, .19), color, .046)
		for side: int in [-1, 1]:
			m.box(Vector3(-31.57 + side * .927, .057, pz), Vector3(.266, .034, .29), STEEL, .03)
	for side: int in [-1, 1]:
		var px := -31.57 + side * .928
		m.box(Vector3(px, .076, .28), Vector3(.106, .065, 21.85), RUST, .018)
		m.box(Vector3(px, .115, .28), Vector3(.083, .027, 21.87), EDGE, .013)
	# Déviation désaffectée de la voie jusqu'au butoir intérieur.
	for side: int in [-1, 1]:
		var start := Vector3(-31.57 + side * .928, .10, -2.44)
		var knee := Vector3(-29.83 + side * .928, .10, 1.65)
		var end := Vector3(-28.5 + side * .928, .10, 4.77)
		m.beam(start, knee, .053, .088, RUST)
		m.beam(knee, end, .053, .088, EDGE)
	for j in 11:
		m.box(Vector3(-25.65, .036, -3.97 + j * .85), Vector3(.048, .017, .52), OLD_PAINT)
	var buffers := Vector3(-31.57, 0.0, 11.34)
	frame.box(buffers + UP * .37, Vector3(2.43, .74, .41), STEEL, .12)
	frame.box(buffers + UP * .823, Vector3(2.78, .29, .45), IRON, .11)
	for side: int in [-1, 1]:
		var at := buffers + UP * .83 + Vector3(side * .92, 0, -.232)
		frame.tube(at, at + Vector3.FORWARD * .12, .23, RUST, 12)
		frame.tube(at + Vector3.FORWARD * .12, at + Vector3.FORWARD * .18, .18, EDGE, 12)
	lamp(root, Vector3(-25.6, 1.96, -2.35), Color("e6996d"), 7.9, 1.12)
	lamp(root, Vector3(-31.72, 1.52, 9.94), Color("eda782"), 6.6, .99)

static func _mooring(frame: Shapes) -> void:
	# La vedette abandonnée reste sous le quai, visible derrière son parapet.
	frame.transform = Transform3D(Basis(UP, -.35), Vector3(17.3, -.24, -12.98))
	var bow := Color("222f36")
	var green := Color("30463f")
	frame.box(Vector3(0, .23, 0), Vector3(7.7, .74, 2.67), bow, .88, Basis.IDENTITY, .125)
	frame.box(Vector3(-.21, .59, 0), Vector3(7.08, .27, 2.34), RUST.darkened(.44), .71)
	frame.box(Vector3(-.18, .759, 0), Vector3(6.48, .105, 2.02), green.darkened(.25), .61)
	for i in 15:
		var px := (i - 7) * .374
		frame.box(Vector3(px, .82, 0), Vector3(.045, .032, 2.07), bow)
	frame.box(Vector3(-1.11, 1.12, 0), Vector3(2.26, .62, 1.74), green, .24, Basis.IDENTITY, .21)
	frame.box(Vector3(-.02, 1.15, 0), Vector3(.041, .268, 1.42), Color("1e3b46"), .024)
	frame.box(Vector3(-1.26, 1.48, 0), Vector3(2.12, .176, 1.83), bow, .26)
	frame.box(Vector3(-2.87, .87, .16), Vector3(.58, .227, .762), STEEL.darkened(.39), .056)
	for z: int in [-1, 1]:
		for i in 3:
			var px := -1.02 + i * .93
			frame.tube(Vector3(px, .53, 1.25 * z), Vector3(px, 1.14, 1.25 * z),
				.173, IRON, 12)
		frame.beam(Vector3(1.97, .82, z * .86), Vector3(3.2, .82, z * .48), .047, .044, STEEL.darkened(.29))
	frame.transform = Transform3D.IDENTITY
	for p: Vector2 in [Vector2(12.13, -9.05), Vector2(14.98, -8.99), Vector2(13.45, 14.27)]:
		frame.tube(Vector3(p.x, -.3, p.y), Vector3(p.x, .61, p.y), .226, IRON, 9)
		frame.tube(Vector3(p.x, .61, p.y), Vector3(p.x, .74, p.y), .289, STEEL, 9)
