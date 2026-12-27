extends Node3D
## Articulated models built once and shared by every apparition.
const Shape = preload("res://art/shapes.gd")
const LINEN := Color("e8e3d7")
const SHADE := Color("a2b3b0")
const HAIR := Color("222c31")
const BONE := Color("c4bcb0")
const ICE := Color("7897a4")
const STONE := Color("536a72")
const SLATE := Color("37484f")
const RUST := Color("a36547")
const GOLD := Color("d6b77b")
const EYE := Color("a0ffff00")
static var rigs := {}
var body: Node3D
var torso: MeshInstance3D
var head: MeshInstance3D
var arms: Array[MeshInstance3D] = []
var legs: Array[MeshInstance3D] = []
var species: String
var is_lady: bool

static func prepare(kind: String) -> void:
	var lady := kind in ["white_lady", "little_lady"]
	if not rigs.has(lady):
		rigs[lady] = _lady() if lady else _draugr()

func build(kind: String) -> void:
	species = kind
	is_lady = kind in ["white_lady", "little_lady"]
	prepare(kind)
	var rig: Array = rigs[is_lady]
	scale = Vector3.ONE * (.52 if kind == "little_lady" else 1.0)
	body = Node3D.new()
	add_child(body)
	torso = _part(rig[0], body, Vector3.ZERO)
	var head_offset := Vector3(0, 2.45, .05) if is_lady else Vector3(0, 2.07, .45)
	head = _part(rig[1], body, head_offset)
	for i in 2:
		var side := float(i * 2 - 1)
		var shoulder := Vector3(side * .43, 2.32, .03) if is_lady else Vector3(side * .82, 2.28, .04)
		arms.append(_part(rig[2 + i], body, shoulder))
		if not is_lady:
			legs.append(_part(rig[4], self, Vector3(side * .39, .87, .04)))

func pose(data: Dictionary, stride: float, phase: float, t: float) -> void:
	var swing := sin(phase * .82)
	var striking := smoothstep(0.0, .23, data.get("melee_time", 0.0))
	var charge := smoothstep(0.0, .62, data.get("windup", 0.0))
	if is_lady:
		var hover := sin(t * 3.9 + phase * .11)
		body.position.y = .07 + hover * .14
		body.rotation.x = .18 * stride + striking * .26
		body.rotation.z = .10 * hover
		head.rotation.z = -.16 * hover
		head.rotation.y = .14 * sin(t * 2.0 + phase)
		for i in 2:
			var side := float(i * 2 - 1)
			arms[i].rotation = Vector3(-.25 - .4 * stride - 1.04 * striking, side * .17 * swing, side * (.24 + hover * .10 + charge * .54))
	else:
		body.position.y = .085 * absf(swing) * stride
		body.rotation = Vector3(.10 + .14 * stride - .37 * charge + .45 * striking, .10 * swing * stride, .09 * swing * stride)
		head.rotation.x = -.3 * charge + .25 * striking
		for i in 2:
			var side := float(i * 2 - 1)
			arms[i].rotation.x = .20 * swing * side * stride - .59 * charge - .83 * striking
			arms[i].rotation.z = side * (.06 + .34 * charge)
			legs[i].rotation.x = .52 * swing * side * stride

static func _part(mesh: Mesh, parent: Node3D, at: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	parent.add_child(instance)
	return instance

static func _panel(mesh: Shape, a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	mesh.quad(a, b, c, c, tint)
	mesh.quad(c, b, a, a, tint.darkened(.13))

static func _lady() -> Array:
	var robe := Shape.new()
	robe.tube(Vector3.UP * 1.13, Vector3.UP * 2.42, .28, LINEN, 7, .37)
	for fold in 14:
		var angle := TAU * fold / 14.0
		var radial := Vector3(cos(angle), 0, sin(angle))
		var edge := Vector3(cos(angle + TAU / 14.0), 0, sin(angle + TAU / 14.0))
		var shoulder := Vector3.UP * (2.31 + .12 * sin(angle)) + radial * .35
		var waist := Vector3.UP * (1.42 + .08 * sin(angle * 2.0)) + radial * (.34 + .11 * cos(angle * 2.0))
		var skirt := Vector3.UP * (.93 + .14 * sin(angle * 3.0)) + radial * (.50 + .14 * cos(angle)) - Vector3.BACK * .17
		var hem := Vector3.UP * (.20 + .36 * absf(sin(angle * 2.5))) + (radial + edge) * .32 - Vector3.BACK * .30
		_panel(robe, shoulder, skirt, waist + edge * .26, LINEN.lerp(SHADE, .4 * absf(cos(angle))))
		_panel(robe, waist, waist + edge * .31, skirt + edge * .27, SHADE)
		_panel(robe, skirt, hem, skirt + edge * .36, LINEN)
	for i in 6:
		var side := float(i % 2 * 2 - 1)
		var index := float(floori(float(i) / 2.0))
		var pin := Vector3(side * (.18 + .09 * index), 2.38 - index * .11, -.20)
		var bend := Vector3(side * (.56 + .10 * index), 2.32 + index * .10, -.58 - .12 * index)
		var tip := Vector3(side * (.91 + index * .08), 1.73 - index * .23, -.76 - index * .47)
		_panel(robe, pin, bend, tip, SHADE.lightened(i * .05))
		_panel(robe, pin, tip, tip + Vector3(-side * .14, -.24, .12), LINEN.darkened(i * .06))
	var hood := Shape.new()
	hood.box(Vector3(0, .19, -.04), Vector3(.63, .60, .51), SHADE, .14, Basis.IDENTITY, .09)
	hood.tube(Vector3(0, .32, -.035), Vector3(.045, .78, -.16), .30, LINEN, 5, .012)
	hood.box(Vector3(0, .14, .205), Vector3(.43, .47, .12), HAIR, .09, Basis.IDENTITY, .038)
	hood.tube(Vector3(0, -.052, .265), Vector3(0, .30, .244), .061, BONE, 6, .17)
	hood.box(Vector3(0, .010, .332), Vector3(.098, .137, .022), HAIR, .022)
	for side in [-1, 1]:
		hood.box(Vector3(side * .084, .19, .379), Vector3(.095, .032, .020), EYE, .006, Basis(Vector3.BACK, side * .15))
		_panel(hood, Vector3(0, .69, .03), Vector3(side * .33, .18, .24), Vector3(side * .45, -.04, -.11), LINEN)
		for lock in 4:
			var at := Vector3(side * (.12 + lock * .04), .28 - lock * .05, .32 - lock * .056)
			var end := at + Vector3(side * (.042 + .038 * lock), -.77 - .11 * lock, .09)
			_panel(hood, at, at + Vector3(side * .11, -.13, -.05), end, HAIR.lightened(lock * .065))
	var rig := [robe.mesh(), hood.mesh()]
	for side in [-1, 1]:
		var arm := Shape.new()
		var elbow := Vector3(side * .22, -.47, .09)
		var wrist := Vector3(side * .31, -.84, .25)
		arm.tube(Vector3.ZERO, elbow, .135, LINEN, 5, .064)
		arm.tube(elbow, wrist, .085, BONE, 5, .039)
		arm.box(wrist, Vector3(.14, .21, .078), BONE, .019)
		for digit in 4:
			var finger := wrist + Vector3((digit - 1.5) * .031, -.065, .027)
			var bend := finger + Vector3(side * .06, -.091, .065)
			arm.tube(finger, bend, .019, BONE, 4, .014)
			arm.tube(bend, bend + Vector3(0, -.07, -.043), .014, HAIR, 4, .003)
		rig.append(arm.mesh())
	return rig

static func _draugr() -> Array:
	var torso := Shape.new()
	torso.box(Vector3(0, 1.45, .07), Vector3(1.11, 1.07, .78), SLATE, .22, Basis.IDENTITY, .12)
	torso.box(Vector3(0, 2.09, -.12), Vector3(1.65, 1.10, .99), STONE, .32, Basis.IDENTITY, .19)
	torso.box(Vector3(0, .99, -.02), Vector3(.98, .29, .75), RUST.darkened(.54), .14)
	for i in 6:
		var slat := Vector3((i - 2.5) * .14, .91, .369)
		torso.tube(slat, slat + Vector3(.075 * sin(i), -.49 - .15 * cos(i * 2), .052), .073, GOLD.darkened(.52), 4, .013)
	for side in [-1, 1]:
		torso.beam(Vector3(side * .62, 2.52, .23), Vector3(side * .36, 1.06, .48), .12, .12, RUST.darkened(.38), .02)
		for row in 3:
			var y := 1.24 + row * .20
			torso.tube(Vector3(side * .12, y, .43), Vector3(side * .48, y + .09, .40), .060, BONE.darkened(.16), 5, .032)
	for i in 6:
		var shard := Vector3((i - 2.5) * .26, 2.47 - absf(i - 2.5) * .087, -.24 + .12 * cos(i * 3.0))
		torso.tube(shard, shard + Vector3(.15 * sin(i), .28 + .24 * absf(cos(i)), -.10), .16, ICE, 4, 0.004)
	var head_mesh := Shape.new()
	head_mesh.box(Vector3(0, .10, 0), Vector3(.51, .52, .48), ICE, .12, Basis.IDENTITY, .062)
	head_mesh.box(Vector3(0, -.09, .227), Vector3(.35, .25, .085), SLATE.darkened(.52), .04)
	for side in [-1, 1]:
		head_mesh.box(Vector3(side * .108, .14, .251), Vector3(.12, .047, .032), EYE, .008, Basis(Vector3.BACK, side * .29))
		head_mesh.tube(Vector3(side * .157, -.165, .307), Vector3(side * .126, -.021, .306), .038, BONE, 4, .004)
	var rig := [torso.mesh(), head_mesh.mesh()]
	for side in [-1, 1]:
		var arm := Shape.new()
		var elbow := Vector3(side * .37, -.52, .09)
		var wrist := Vector3(side * .45, -1.02, .21)
		arm.box(Vector3.ZERO, Vector3(.75, .77, .77), STONE, .19, Basis.IDENTITY, .11)
		arm.tube(Vector3.ZERO, elbow, .36, ICE.darkened(.19), 6, .25)
		arm.tube(elbow, wrist, .28, STONE, 6, .24)
		arm.box(wrist, Vector3(.53, .42, .51), STONE, .12, Basis.IDENTITY, .06)
		for knuckle in 4:
			arm.box(wrist + Vector3((knuckle - 1.5) * .11, -.105, .229), Vector3(.10, .25, .16), ICE, .025)
		if side > 0:
			arm.box(Vector3(.04, .16, .213), Vector3(.72, .60, .43), RUST, .11, Basis(Vector3.BACK, -.29), .055)
			arm.tube(wrist + Vector3.UP * .17, wrist + Vector3.UP * .357, .29, RUST.darkened(.22), 6)
			for i in 4:
				var link := wrist + Vector3(.015 + sin(i) * .04, -.16 - i * .145, .32 - i * .095)
				var turn := Basis(Vector3.UP, PI * .5 * (i % 2))
				for j in 6:
					var a := TAU * j / 6.0
					var b := TAU * (j + 1) / 6.0
					arm.tube(link + turn * Vector3(cos(a) * .086, sin(a) * .133, 0), link + turn * Vector3(cos(b) * .086, sin(b) * .133, 0), .032, RUST.darkened(.27), 5)
		else:
			for i in 5:
				var nub := Vector3(-.12 - i * .065, .32 - .099 * i, .10 + sin(i) * .09)
				arm.tube(nub, nub + Vector3(-.17, .11, -.06), .102, ICE, 4, .001)
		rig.append(arm.mesh())
	var leg := Shape.new()
	leg.box(Vector3(0, -.26, 0), Vector3(.47, .57, .51), SLATE, .095, Basis.IDENTITY, .057)
	leg.box(Vector3(0, -.68, .06), Vector3(.41, .36, .51), STONE, .09, Basis.IDENTITY, .057)
	leg.box(Vector3(0, -.76, .13), Vector3(.46, .22, .72), SLATE, .092, Basis.IDENTITY, .038)
	rig.append(leg.mesh())
	return rig
