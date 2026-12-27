extends RefCounted
## A hand-built face under the pressure seal, visible during the first movements.
const Shapes = preload("res://art/shapes.gd")
const Helmet = preload("res://art/helmet.gd")
const SKIN = Color("b8866d")
const CHEEK = Color("bc8e73")
const SHADE = Color("9a695a")
const HAIR = Color("38302f")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK

static func build() -> ArrayMesh:
	var m := Shapes.new()
	m.tube(Vector3(0,-.032,-.019),Vector3(0,.172,.003),.117,SHADE,12,.134)
	Helmet.loft(m,[Vector4(.053,.081,.099,.085),Vector4(.083,.138,.151,.062),Vector4(.151,.182,.172,.046),Vector4(.249,.204,.188,.043),Vector4(.34,.202,.191,.035),Vector4(.427,.19,.177,.024),Vector4(.482,.143,.146,.013),Vector4(.514,.071,.085,.007)],[SHADE,SKIN,SKIN,CHEEK,SKIN,SKIN,HAIR],18)
	# Tight crew cut with a temple fade.
	Helmet.loft(m,[Vector4(.39,.202,.18,.018),Vector4(.431,.196,.181,.019),Vector4(.488,.153,.149,.01),Vector4(.522,.08,.096,.008),Vector4(.526,.046,.066,.005)],[Color("50403a"),HAIR,HAIR,HAIR],18)
	for s_i in [-1,1]:
		var s := float(s_i)
		m.box(Vector3(.19*s,.25,.034),Vector3(.059,.095,.07),SHADE,.022,Basis(Z,-s*.1),.019)
		# The brow, lids and cheekbones follow the curvature of the head.
		Helmet.plate(m,[Vector2(.029,.312),Vector2(.063,.332),Vector2(.126,.327),Vector2(.153,.311),Vector2(.112,.304),Vector2(.056,.309)],.244,.30,SHADE,s)
		Helmet.plate(m,[Vector2(.031,.307),Vector2(.064,.323),Vector2(.128,.32),Vector2(.15,.31),Vector2(.109,.313),Vector2(.053,.303)],.251,.3,HAIR,s,.003)
		Helmet.plate(m,[Vector2(.038,.286),Vector2(.069,.298),Vector2(.10,.302),Vector2(.135,.291),Vector2(.111,.281),Vector2(.074,.275)],.246,.31,Color("614b48"),s,.004)
		Helmet.plate(m,[Vector2(.042,.285),Vector2(.073,.294),Vector2(.10,.298),Vector2(.13,.291),Vector2(.097,.284),Vector2(.072,.28)],.249,.31,Color("ced0bc"),s,.002)
		var eye := Vector3(.085*s,.289,.251-.085*.31)
		m.tube(eye,eye+Z*.005,.0095,Color("384b47"),10)
		m.tube(eye+Z*.005,eye+Z*.007,.005,Color("25292b"),10)
		m.box(eye+Vector3(-.003,.003,.008),Vector3(.0026,.0026,.002),Color("f6ead500"))
		Helmet.plate(m,[Vector2(.062,.253),Vector2(.134,.28),Vector2(.158,.272),Vector2(.125,.247),Vector2(.085,.234)],.239,.32,CHEEK,s,.005)
		Helmet.plate(m,[Vector2(.004,.302),Vector2(.021,.284),Vector2(.032,.219),Vector2(.018,.203),Vector2(.002,.216)],.26,.19,CHEEK,s,.022)
		Helmet.plate(m,[Vector2(.006,.224),Vector2(.041,.217),Vector2(.038,.202),Vector2(.018,.199)],.273,.22,SHADE,s,.016)
		Helmet.plate(m,[Vector2(.011,.203),Vector2(.028,.208),Vector2(.035,.205),Vector2(.023,.2)],.277,.22,Color("785345"),s,.003)
		Helmet.plate(m,[Vector2(.001,.158),Vector2(.017,.165),Vector2(.06,.156),Vector2(.047,.151),Vector2(.004,.153)],.235,.30,Color("946559"),s,.004)
		Helmet.plate(m,[Vector2(.001,.151),Vector2(.053,.153),Vector2(.032,.144),Vector2(.007,.142)],.236,.30,Color("b67c69"),s,.004)
	# A short old cut over one brow gives the unmasked pilot an identity.
	m.beam(Vector3(.103,.329,.218),Vector3(.12,.348,.211),.004,.003,Color("d4a08b"))
	return m.mesh()
