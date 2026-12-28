extends RefCounted
## Rigid panels share their closed geometry between the deployment film and all soldiers.
const Shapes = preload("res://art/shapes.gd")
const ALLOY = preload("res://art/helmet_alloy.gdshader")
const GASKET = Color("17232c")
const GRAPHITE = Color("314451")
const STEEL = Color("657781")
const PAINT = Color("9baca8")
const EDGE = Color("d0d5c6")
const COPPER = Color("d7905c")
const Y = Vector3.UP
const X = Vector3.RIGHT
const Z = Vector3.BACK
static var alloy: ShaderMaterial

# Draw a raised, folded plate on the front plane. z diminishes toward the temples.
static func plate(m: Shapes, outline: PackedVector2Array, z: float, slope: float, color: Color, side := 1.0, thickness := .014):
	var front := PackedVector3Array()
	var back := PackedVector3Array()
	for xy in outline:
		var point := Vector3(xy.x*side,xy.y,z-absf(xy.x)*slope)
		front.append(point)
		back.append(point-Z*thickness)
	if (front[2]-front[0]).cross(front[1]-front[0]).z < 0:
		front.reverse()
		back.reverse()
	m._face(front,color,true)
	m._face(back,color,false)
	# Front face is clockwise viewed from the camera, so the wall order starts at the back.
	m.bridge(back,front,color.darkened(.22))

static func _ring(y: float, rx: float, rz: float, center_z: float, count: int) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in count:
		var angle := TAU*(i+.5)/count
		points.append(Vector3(rx*cos(angle),y,center_z+rz*sin(angle)))
	return points

# Profile entries are (height, half width, half depth, depth offset).
static func loft(m: Shapes, levels: Array, colors: Array, sides := 12):
	var last := PackedVector3Array()
	for j in levels.size():
		var level: Vector4 = levels[j]
		var row := _ring(level.x,level.y,level.z,level.w,sides)
		if j == 0:
			m._face(row,colors[0],false)
		else:
			m.bridge(last,row,colors[j-1])
		last = row
	m._face(last,colors.back(),true)

static func draw(m: Shapes, part: String, cls: int, accent: Color, elite := false, shell := PAINT):
	var armor := Color("555965") if elite else shell
	var stripe := Color("bd3d39") if elite else accent
	var light := Color("ff423800") if elite else Color(accent.lerp(Color("bdfff7"),.3),0)
	match part:
		"frame":
			# Rear pressure hood, comms hinges and segmented neck seal.
			m.box(Vector3(0,.271,-.101),Vector3(.51,.443,.335),GASKET,.085,Basis.IDENTITY,.095)
			for j in 3:
				m.tube(Vector3(0,.001+.026*j,0),Vector3(0,.022+.026*j,0),.171+.008*j,GRAPHITE,12)
			for sign_i in [-1,1]:
				var s := float(sign_i)
				var hub := Vector3(.238*s,.267,-.006)
				m.tube(hub,hub+X*.079*s,.136,GASKET,12)
				m.tube(hub+X*.077*s,hub+X*.1*s,.099,STEEL,10)
				m.tube(hub+X*.101*s,hub+X*.106*s,.055,GRAPHITE,8)
				m.box(hub+Vector3(.106*s,0,0),Vector3(.01,.024,.066),stripe)
			m.box(Vector3(0,.322,-.297),Vector3(.282,.075,.039),GRAPHITE,.015)
			m.box(Vector3(0,.321,-.321),Vector3(.16,.018,.009),light)
		"crown":
			loft(m,[Vector4(.35,.293,.311,-.012),Vector4(.396,.31,.324,-.016),Vector4(.513,.28,.284,-.037),Vector4(.584,.195,.211,-.041),Vector4(.607,.099,.131,-.046)],[GRAPHITE,armor,armor,STEEL])
			for sign_i in [-1,1]:
				var s := float(sign_i)
				plate(m,[Vector2(.016,.527),Vector2(.154,.516),Vector2(.254,.457),Vector2(.285,.384),Vector2(.136,.365),Vector2(.023,.403)],.329,.38,armor,s,.032)
				plate(m,[Vector2(.015,.404),Vector2(.136,.368),Vector2(.283,.389),Vector2(.283,.365),Vector2(.135,.343),Vector2(.018,.376)],.34,.38,GRAPHITE,s)
				# Recessed locks and datum marks break up the two forehead castings.
				plate(m,[Vector2(.033,.501),Vector2(.054,.498),Vector2(.042,.435),Vector2(.032,.42)],.338,.38,GRAPHITE,s,.004)
				plate(m,[Vector2(.173,.491),Vector2(.204,.476),Vector2(.222,.453),Vector2(.191,.468)],.338,.38,STEEL,s,.004)
				plate(m,[Vector2(.227,.421),Vector2(.264,.427),Vector2(.266,.417),Vector2(.229,.41)],.339,.38,stripe,s,.003)
				for k in 2:
					var bolt := Vector3((.128+.124*k)*s,.388+.012*k,.343-(.128+.124*k)*.38)
					m.tube(bolt,bolt+Z*.0035,.0067,GRAPHITE,6)
					m.box(bolt+Z*.004,Vector3(.007,.0019,.002),STEEL)
				# Ribs on the underside of the open crown.
				m.box(Vector3(.092*s,.345,-.035),Vector3(.048,.028,.38),GRAPHITE,.012)
				m.box(Vector3(.092*s,.327,-.02),Vector3(.021,.009,.29),STEEL,.004)
				m.box(Vector3(.118*s,.541,-.046),Vector3(.031,.086,.36),stripe,.008,Basis(Z,-s*.23),.012)
			# The foundry's 17 mark is cast into the starboard brow.
			for line in [[Vector2(.107,.468),Vector2(.107,.434)],[Vector2(.101,.461),Vector2(.107,.468)],[Vector2(.122,.467),Vector2(.145,.464)],[Vector2(.145,.464),Vector2(.13,.429)]]:
				var a:Vector2 = line[0]
				var b:Vector2 = line[1]
				m.beam(Vector3(a.x,a.y,.338-a.x*.38),Vector3(b.x,b.y,.338-b.x*.38),.0045,.0045,GRAPHITE)
			plate(m,[Vector2(-.04,.522),Vector2(.04,.522),Vector2(.019,.409),Vector2(0,.386),Vector2(-.019,.409)],.338,.12,STEEL)
			_class_module(m,cls,stripe,armor,light)
		"jaw":
			for sign_i in [-1,1]:
				var s := float(sign_i)
				plate(m,[Vector2(0,.262),Vector2(.118,.219),Vector2(.16,.117),Vector2(.087,.043),Vector2(0,.023)],.345,.26,GRAPHITE,s,.046)
				plate(m,[Vector2(.005,.235),Vector2(.091,.204),Vector2(.106,.152),Vector2(.039,.185)],.355,.29,armor,s)
				plate(m,[Vector2(.007,.109),Vector2(.126,.148),Vector2(.105,.081),Vector2(.023,.036)],.353,.33,STEEL,s)
				for j in 3:
					plate(m,[Vector2(.023,.167-j*.02),Vector2(.098,.145-j*.012),Vector2(.092,.135-j*.012),Vector2(.023,.157-j*.02)],.359,.29,GASKET,s,.005)
			m.box(Vector3(0,.057,.345),Vector3(.029,.033,.014),COPPER,.003)
		"left", "right":
			var s := -1.0 if part == "left" else 1.0
			# Rail behind the cheek, visible where the carrier swings away from the head.
			var pin := Vector3(.255*s,.253,-.007)
			var linkage := Vector3(.241*s,.208,.228)
			m.beam(pin,linkage,.043,.049,GRAPHITE,.008)
			m.tube(pin,linkage.lerp(pin,.44),.022,STEEL,8)
			m.beam(pin-Y*.047,linkage-Y*.038,.026,.028,COPPER,.005)
			plate(m,[Vector2(.091,.23),Vector2(.285,.327),Vector2(.294,.232),Vector2(.258,.132),Vector2(.129,.058),Vector2(.072,.072)],.343,.36,armor,s,.048)
			plate(m,[Vector2(.113,.212),Vector2(.279,.291),Vector2(.247,.211),Vector2(.14,.133)],.355,.36,STEEL,s)
			plate(m,[Vector2(.164,.126),Vector2(.248,.183),Vector2(.238,.155),Vector2(.162,.099)],.36,.36,GASKET,s,.009)
			m.tube(Vector3(.272*s,.207,.04),Vector3(.312*s,.207,.04),.101,GRAPHITE,10)
			m.tube(Vector3(.311*s,.207,.04),Vector3(.321*s,.207,.04),.075,armor,10)
			m.tube(Vector3(.32*s,.207,.04),Vector3(.324*s,.207,.04),.034,COPPER,6)
			# Black optical glass and a raised shutter rim.
			plate(m,[Vector2(.003,.367),Vector2(.127,.336),Vector2(.287,.366),Vector2(.281,.306),Vector2(.11,.248),Vector2(.001,.268)],.359,.31,GASKET,s,.031)
			plate(m,[Vector2(.007,.34),Vector2(.126,.321),Vector2(.265,.345),Vector2(.243,.308),Vector2(.097,.267),Vector2(.005,.28)],.365,.31,Color("214756"),s)
		"optics":
			for sign_i in [-1,1]:
				var s := float(sign_i)
				plate(m,[Vector2(.003,.298),Vector2(.106,.306),Vector2(.263,.339),Vector2(.24,.316),Vector2(.091,.283),Vector2(.003,.28)],.375,.31,light,s,.003)
				plate(m,[Vector2(.022,.295),Vector2(.131,.307),Vector2(.217,.325),Vector2(.125,.303),Vector2(.022,.29)],.378,.31,Color("ffe7cf00") if elite else Color("defffc00"),s,.002)

static func _class_module(m: Shapes, cls: int, stripe: Color, armor: Color, light: Color):
	match cls:
		0: # Paired runners on an assault helmet.
			for s in [-1,1]:
				m.box(Vector3(.107*s,.586,-.036),Vector3(.104,.086,.402),GRAPHITE,.022,Basis(X,-.055),.022)
				m.box(Vector3(.107*s,.629,.028),Vector3(.071,.018,.231),stripe,.006)
		1: # Asymmetric communications mast and forward brow.
			m.box(Vector3(-.255,.493,-.095),Vector3(.19,.178,.211),GRAPHITE,.042)
			m.beam(Vector3(-.28,.513,-.11),Vector3(-.35,.819,-.187),.061,.057,GRAPHITE,.012)
			m.box(Vector3(-.344,.782,-.178),Vector3(.061,.053,.054),stripe,.008)
			m.box(Vector3(0,.426,.276),Vector3(.531,.085,.202),armor,.049,Basis(X,-.13),.024)
		2: # Breacher with heavy twin cheek shields and a squared ridge.
			for s in [-1,1]:
				m.box(Vector3(.281*s,.32,.022),Vector3(.117,.30,.335),armor,.049,Basis(Z,s*.095),.032)
				m.box(Vector3(.333*s,.337,.027),Vector3(.018,.045,.244),stripe)
			m.box(Vector3(0,.563,-.019),Vector3(.171,.119,.46),GRAPHITE,.044,Basis.IDENTITY,.034)
		3: # Rear-swept sensor fins.
			for s in [-1,1]:
				m.beam(Vector3(.236*s,.43,-.026),Vector3(.38*s,.644,-.325),.106,.102,armor,.026)
				m.beam(Vector3(.274*s,.475,-.084),Vector3(.39*s,.661,-.322),.097,.03,stripe)
			m.box(Vector3(0,.478,.303),Vector3(.179,.074,.081),GRAPHITE,.023)
			m.box(Vector3(0,.479,.347),Vector3(.125,.023,.014),light,.007)
		4: # Range-finding optics sit to one side of the crown.
			m.box(Vector3(-.208,.44,.175),Vector3(.19,.132,.179),GRAPHITE,.032)
			m.tube(Vector3(-.21,.434,.213),Vector3(-.21,.434,.316),.074,STEEL,12)
			m.tube(Vector3(-.21,.434,.314),Vector3(-.21,.434,.321),.048,light,12)
		5: # Broad slab crown with three armoured ribs.
			m.box(Vector3(0,.431,.11),Vector3(.694,.159,.467),GRAPHITE,.05,Basis.IDENTITY,.058)
			for s in [-1,1]:
				m.box(Vector3(.305*s,.286,.042),Vector3(.177,.273,.352),armor,.046,Basis(Z,s*.072),.031)
				m.box(Vector3(.309*s,.282,.223),Vector3(.087,.043,.027),stripe,.009)
			for j in range(-1,2):
				m.box(Vector3(j*.192,.549-abs(j)*.032,-.007),Vector3(.171,.15,.481),armor,.037,Basis.IDENTITY,.037)
				m.box(Vector3(j*.192,.628-abs(j)*.032,-.041),Vector3(.094,.014,.302),stripe,.007)

static func finish(m: Shapes) -> ArrayMesh:
	if alloy == null:
		alloy = ShaderMaterial.new()
		alloy.shader = ALLOY
	var mesh := m.mesh()
	mesh.surface_set_material(0,alloy)
	return mesh

const PARTS = ["frame","crown","jaw","left","right","optics"]
static func closed(cls: int, accent: Color, elite := false, shell := PAINT) -> ArrayMesh:
	var m := Shapes.new()
	for part in PARTS:
		draw(m,part,cls,accent,elite,shell)
	return finish(m)
