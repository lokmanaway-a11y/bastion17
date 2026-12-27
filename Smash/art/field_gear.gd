extends RefCounted
const Shape = preload("res://art/shapes.gd")
const UP := Vector3.UP
const BACK := Vector3.BACK
const RIGHT := Vector3.RIGHT
const IRON := Color("25373c")
const STEEL := Color("809095")
const TEAL := Color("4fdccc00")
const AMBER := Color("ffb34a00")
static var meshes := {}

static func throwable(kind: String) -> MeshInstance3D:
	if not meshes.has(kind):
		meshes[kind] = _decoy() if kind=="decoy" else _grenade()
	var node := MeshInstance3D.new()
	node.mesh = meshes[kind]
	return node

static func team_chest(parent: Node3D) -> MeshInstance3D:
	if not meshes.has("team_chest"):
		var m := Shape.new()
		var paint := Color("507b7e")
		m.box(Vector3(0,.35,0),Vector3(1.70,.57,1.03),paint,.099,Basis.IDENTITY,.060)
		m.box(Vector3(0,.66,0),Vector3(1.79,.16,1.08),IRON,.123,Basis.IDENTITY,.030)
		m.box(Vector3(0,.763,0),Vector3(1.66,.14,.97),paint.lightened(.22),.117,Basis.IDENTITY,.040)
		for s in [-1,1]:
			m.box(Vector3(s*.621,.376,0),Vector3(.32,.709,1.085),IRON,.053,Basis.IDENTITY,.055)
			m.box(Vector3(s*.618,.638,.539),Vector3(.245,.063,.029),TEAL,.016)
			m.box(Vector3(0,.519,.477*s),Vector3(1.535,.059,.127),STEEL,.045)
			m.box(Vector3(0,.542,.542*s),Vector3(.885,.028,.022),TEAL,.009)
			m.box(Vector3(s*.621,.811,0),Vector3(.291,.059,.9),IRON,.047)
			m.box(Vector3(s*.622,.845,0),Vector3(.035,.014,.692),TEAL,.018)
			for j in [-1,1]:
				m.box(Vector3(s*.645,.077,j*.365),Vector3(.343,.153,.211),IRON,.036)
		m.box(Vector3(0,.343,.538),Vector3(.37,.269,.132),IRON,.034,Basis.IDENTITY,.019)
		for i in [-1,0,1]:
			m.tube(Vector3(i*.077,.36,.606),Vector3(i*.077,.36,.622),.023,TEAL,8,.014)
		m.arc(Vector3(0,.843,0),.224,.032,TEAL,.146,TAU-.146,6)
		m.box(Vector3(0,.846,0),Vector3(.209,.021,.040),TEAL,.013)
		m.box(Vector3(0,.847,0),Vector3(.042,.023,.163),TEAL,.013)
		meshes["team_chest"] = m.mesh()
	var node := MeshInstance3D.new()
	node.mesh = meshes["team_chest"]
	parent.add_child(node)
	return node

static func _grenade() -> ArrayMesh:
	var m := Shape.new()
	var olive := Color("647145")
	var rust := Color("ae6d42")
	m.tube(-UP*.221,-UP*.143,.138,IRON,9,.188)
	m.tube(-UP*.143,UP*.094,.188,olive,9,.169)
	m.tube(UP*.094,UP*.187,.169,olive.darkened(.16),9,.102)
	m.tube(UP*.187,UP*.268,.097,IRON,10,.080)
	m.tube(UP*.106,UP*.135,.157,AMBER,9,.151)
	for j in 8:
		var d := Vector3(cos(j*TAU/8),0,sin(j*TAU/8))
		m.beam(d*.178-UP*.115,d*.171+UP*.078,.066,.042,olive.darkened(.29),.014)
	m.beam(Vector3(0,.268,.025),Vector3(.159,.216,-.02),.060,.073,STEEL,.024)
	m.beam(Vector3(.151,.221,-.018),Vector3(.228,-.121,-.07),.077,.051,STEEL,.019)
	m.tube(Vector3(-.079,.246,.064),Vector3(-.239,.263,.040),.027,rust,8)
	m.arc(Vector3(-.293,.260,.043),.082,.025,STEEL,0,TAU,13)
	return m.mesh()

static func _plush(m: Shape, center: Vector3, radii: Vector3, tint: Color, tilt := 0.0):
	# A faceted ellipsoid for the stuffed fabric and soft facial features.
	m.transform = Transform3D(Basis(BACK,tilt) * Basis.from_scale(radii),center)
	var lower := -PI*.5
	for ring in range(1,7):
		var upper := -PI*.5+PI*ring/6.0
		m.tube(UP*sin(lower),UP*sin(upper),maxf(.001,cos(lower)),tint,12,maxf(.001,cos(upper)))
		lower = upper
	m.transform = Transform3D.IDENTITY

static func _decoy() -> ArrayMesh:
	var m := Shape.new()
	var fabric := Color("45adacd9")
	var cuff := Color("d2fff5d9")
	var cloth_skin := Color("f6b08ec8")
	var blush := Color("eb776dd3")
	var thread := Color("53303a")
	var bib := Color("ffe6c1d9")
	var pacifier := Color("f9bd51cf")
	_plush(m,Vector3(0,.42,0),Vector3(.46,.43,.33),fabric)
	for side in [-1,1]:
		_plush(m,Vector3(side*.32,.171,.218),Vector3(.20,.15,.25),fabric,side*.18)
		_plush(m,Vector3(side*.335,.171,.41),Vector3(.148,.107,.079),cuff,side*.18)
		_plush(m,Vector3(side*.43,.49,.038),Vector3(.156,.26,.165),fabric,side*.64)
		_plush(m,Vector3(side*.532,.359,.116),Vector3(.129,.13,.125),cloth_skin)
	_plush(m,Vector3(0,.526,.301),Vector3(.27,.239,.062),bib)
	for height in [.38,.46]:
		_plush(m,Vector3(0,height,.36),Vector3(.028,.028,.018),fabric)
	_plush(m,Vector3(0,1.005,.028),Vector3(.46,.441,.375),cloth_skin)
	for side in [-1,1]:
		_plush(m,Vector3(side*.434,1.009,.041),Vector3(.10,.145,.093),cloth_skin)
		_plush(m,Vector3(side*.475,1.009,.12),Vector3(.056,.085,.027),blush)
		_plush(m,Vector3(side*.21,1.101,.36),Vector3(.061,.083,.05),thread)
		_plush(m,Vector3(side*.21-.018,1.125,.406),Vector3(.022,.022,.013),bib)
		_plush(m,Vector3(side*.267,.967,.335),Vector3(.092,.058,.043),blush)
	_plush(m,Vector3(0,1.01,.402),Vector3(.067,.058,.055),cloth_skin)
	_plush(m,Vector3(0,.881,.382),Vector3(.136,.102,.049),pacifier)
	_plush(m,Vector3(0,.891,.431),Vector3(.052,.044,.034),cuff)
	m.transform = Transform3D(Basis(RIGHT,PI*.5),Vector3(0,.849,.447))
	m.arc(Vector3.ZERO,.073,.023,pacifier,0.0,TAU,13)
	m.transform = Transform3D.IDENTITY
	# A few short embroidered stitches form the curl on the forehead.
	var curl := [Vector3(-.105,1.342,.227),Vector3(-.059,1.369,.194),Vector3(.035,1.381,.182),
		Vector3(.099,1.349,.233),Vector3(.076,1.305,.281),Vector3(.024,1.311,.278)]
	for j in range(1,curl.size()):
		m.tube(curl[j-1],curl[j],.014,thread,6)
	return m.mesh()
