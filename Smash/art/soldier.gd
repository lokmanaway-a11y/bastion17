extends RefCounted
const Catalog = preload("res://game/catalog.gd")
## Model facing +Z. Positive X is the soldier's left.
const Shapes = preload("res://art/shapes.gd")
const Helmet = preload("res://art/helmet.gd")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const BLACK = Color("101620")
const BOOT = Color("222f3b")
const BASE = Color("374751")
const STRAP = Color("536169")
const VEST = Color("687d7e")
const SHELL = Color("a6b5ae")
const TRIM = Color("e4ead9")
const BRASS = Color("ffc165")
const GLOW = Color("6cfdeb00")
const STEEL = Color("758795")
const RAIL = Color("3b4755")

static func leg(side: int, accent: Color) -> ArrayMesh:
	var m := Shapes.new()
	var x := 0.045*side
	m.box(Vector3(0,-0.16,0),Vector3(.31,.38,.31),BASE,.065,Basis(Y,.05*side),.04)
	m.box(Vector3(0,-.17,0),Vector3(.33,.065,.33),BOOT,.06)
	m.box(Vector3(.13*side,-.16,.01),Vector3(.13,.21,.23),STRAP,.025,Basis.IDENTITY,.025)
	m.box(Vector3(x,-.48,0),Vector3(.26,.39,.29),BOOT,.055,Basis(X,.09),.02)
	m.box(Vector3(x,-.39,.12),Vector3(.25,.23,.14),VEST.lerp(accent,.24),.05,Basis(X,.1),.04)
	m.box(Vector3(x,-.39,.19),Vector3(.14,.08,.03),STRAP,.01)
	m.box(Vector3(x,-.56,.025),Vector3(.29,.1,.31),BASE,.05)
	m.box(Vector3(x,-.595,.026),Vector3(.292,.033,.314),accent,.05)
	m.box(Vector3(x,-.72,.05),Vector3(.30,.23,.47),BOOT,.07,Basis(Y,.18*side),.045)
	m.box(Vector3(x,-.82,.05),Vector3(.32,.08,.49),BLACK,.065,Basis(Y,.18*side))
	m.box(Vector3(x,-.74,.19),Vector3(.31,.11,.21),BASE,.06,Basis(Y,.18*side),.025)
	return m.mesh()

static func helmet(accent: Color, cls := 0, elite := false) -> ArrayMesh:
	return Helmet.closed(cls,accent,elite,SHELL.lerp(accent,.52))

static func _vest(m: Shapes, accent: Color):
	m.box(Vector3(0,.817,0),Vector3(.609,.224,.37),BOOT,.07,Basis.IDENTITY,.04)
	m.box(Vector3(0,1.22,0),Vector3(.719,.61,.43),BASE,.088,Basis.IDENTITY,.081)
	m.box(Vector3(0,1.215,.065),Vector3(.631,.487,.475),VEST.lerp(accent,.29),.079,Basis.IDENTITY,.061)
	m.box(Vector3(0,1.406,.268),Vector3(.307,.098,.067),BOOT,.02)
	m.box(Vector3(0,1.41,.303),Vector3(.215,.032,.014),accent)
	m.box(Vector3(0,1.495,.00),Vector3(.659,.122,.495),STRAP,.10,Basis.IDENTITY,.033)
	m.box(Vector3(0,.912,.012),Vector3(.69,.139,.456),BLACK,.059)
	m.box(Vector3(0,.912,.241),Vector3(.18,.112,.054),STEEL,.015)
	m.box(Vector3(0,.912,.272),Vector3(.105,.058,.02),BOOT)
	for side in [-1,1]:
		m.box(Vector3(.238*side,1.297,.055),Vector3(.087,.504,.47),BOOT,.027,Basis(Z,-.096*side),.03)
		m.box(Vector3(.235*side,1.33,.293),Vector3(.099,.112,.046),STRAP,.013)
		m.box(Vector3(.235*side,1.339,.321),Vector3(.06,.046,.017),BLACK)
		m.box(Vector3(.255*side,.897,.189),Vector3(.154,.173,.172),VEST,.034,Basis.IDENTITY,.018)
		m.box(Vector3(.256*side,.922,.272),Vector3(.132,.065,.041),STRAP)
	for i in [-1,0,1]:
		m.box(Vector3(.151*i,1.13,.299),Vector3(.139,.264,.141),STRAP,.022,Basis.IDENTITY,.016)
		m.box(Vector3(.151*i,1.215,.331),Vector3(.145,.076,.111),BASE,.019)
		m.box(Vector3(.151*i,1.191,.391),Vector3(.052,.109,.015),BOOT)
		m.box(Vector3(.151*i,1.169,.401),Vector3(.03,.034,.009),STEEL)
	# Pack and radio.
	m.box(Vector3(0,1.218,-.297),Vector3(.592,.572,.302),STRAP,.071,Basis.IDENTITY,.05)
	m.box(Vector3(0,1.335,-.43),Vector3(.48,.199,.092),BASE,.034,Basis.IDENTITY,.022)
	m.box(Vector3(0,1.337,-.478),Vector3(.288,.054,.021),accent)
	m.box(Vector3(-.272,1.327,-.299),Vector3(.131,.379,.172),BOOT,.023)
	m.tube(Vector3(-.27,1.45,-.293),Vector3(-.32,1.913,-.322),.018,BLACK,5)
	m.tube(Vector3(-.31,1.847,-.32),Vector3(-.32,1.913,-.322),.021,accent,5)

const LENGTHS = [.99, 1.12, 1.03, .69, 1.56, 1.24]

const PISTOL_LENGTHS := [.33, .29, .43, .28, .41, .32]
const LONG_LENGTHS := [
	[.69, .74, .83, .51, 1.07, .64],
	[.83, .91, .94, .57, 1.25, 1.08],
	[.91, 1.03, 1.00, .63, 1.39, 1.15],
	LENGTHS,
]
const LONG_PROFILES := [
	[3, 1, 2, 3, 0, 3],
	[0, 1, 2, 3, 4, 5],
	[0, 1, 2, 3, 4, 5],
	[0, 1, 2, 3, 4, 5],
]

static func weapon_length(cls: int, stage: int) -> float:
	return PISTOL_LENGTHS[cls] if stage == 0 else LONG_LENGTHS[stage-1][cls]

static func _pistol(m: Shapes, cls: int, accent: Color, length: float):
	var cylinder := cls == 2
	var slide: Color = [STEEL,BASE,STEEL,RAIL,Color("d5d4be"),Color("ad9976")][cls]
	var width := .17 if cls in [2,4] else .133
	m.box(Vector3(0,-.135,-.025),Vector3(width*.79,.259,.154),BLACK,.018,Basis(X,.22),.012)
	m.box(Vector3(0,-.239,-.048),Vector3(width*.92,.038,.162),RAIL,.012,Basis(X,.22))
	m.box(Vector3(0,-.061,.132),Vector3(width*.82,.079,.261),BLACK,.009)
	m.box(Vector3(0,-.13,.174),Vector3(width*.57,.031,.17),RAIL,.009)
	m.box(Vector3(0,-.09,.254),Vector3(width*.57,.12,.028),RAIL,.008)
	if cylinder:
		m.box(Vector3(0,.048,.155),Vector3(width,.068,length+.093),slide,.015,Basis.IDENTITY,.012)
		m.tube(Z*.021,Z*.171,.103,STEEL,9)
		m.tube(Z*.152,Z*length,.057,slide,8)
	else:
		m.box(Vector3(0,.044,(length-.13)*.5),Vector3(width,.103,length+.13),slide,.012,Basis.IDENTITY,.012)
		for j in 4:
			m.box(Vector3(0,.043,-.092+j*.029),Vector3(width+.011,.074,.011),RAIL,.002)
	m.tube(Vector3(0,.022,length-.011),Vector3(0,.022,length+.002),.037,BLACK,8)
	m.box(Vector3(0,.106,length-.043),Vector3(.026,.037,.045),BLACK,.004)
	m.box(Vector3(0,.123,length-.043),Vector3(.016,.01,.024),accent)

static func _weapon(m: Shapes, cls: int, accent: Color, stage := Catalog.FINAL_WEAPON_STAGE):
	var length := weapon_length(cls,stage)
	if stage == 0:
		_pistol(m,cls,accent,length)
		return
	var profile: int = LONG_PROFILES[stage-1][cls]
	var casing: Color = [Color("ad9976"),Color("925135"),STEEL,BASE,Color("d5d4be"),Color("828355")][cls]
	var long_gun := profile == 4 or profile == 5
	var butt := -.40 if long_gun else -.335

	m.box(Vector3(0,-.025,butt+.087),Vector3(.143,.186,.208),RAIL,.021,Basis.IDENTITY,.024)
	m.box(Vector3(0,-.033,butt-.018),Vector3(.156,.224,.036),BLACK,.011)
	m.box(Vector3(0,.01,-.169),Vector3(.10,.091,.268),casing,.011)
	m.box(Vector3(0,-.128,0),Vector3(.097,.255,.113),BLACK,.015,Basis(X,.27))
	m.box(Vector3(0,.005,.111),Vector3(.183,.186,.434),BLACK,.018,Basis.IDENTITY,.018)
	m.box(Vector3(0,.036,.105),Vector3(.198,.112,.419),casing if profile != 1 else RAIL,.015,Basis.IDENTITY,.015)
	m.box(Vector3(0,.012,.095),Vector3(.202,.059,.168),BOOT)
	m.box(Vector3(0,.027,.099),Vector3(.206,.012,.103),STEEL)
	m.box(Vector3(0,.1,.132),Vector3(.123,.038,.428),RAIL)
	m.tube(Z*.255,Z*length,.042 if long_gun else .035,BLACK)
	m.tube(Z*(length-.143),Z*length,.065,RAIL)
	m.tube(Z*(length-.061),Z*(length-.034),.068,accent)
	m.tube(Z*length,Z*(length+.002),.045,BLACK)
	if profile == 2:
		m.tube(Vector3(0,-.083,.235),Vector3(0,-.083,length-.09),.045,RAIL)
		m.box(Vector3(0,-.065,.522),Vector3(.15,.16,.41),BOOT,.031,Basis.IDENTITY,.019)
		for j in 6:
			m.box(Vector3(0,-.072,.369+j*.056),Vector3(.16,.16,.02),STRAP,.007)
		for j in 5:
			m.tube(Vector3(-.105,-.069,-.064+j*.055),Vector3(-.105,.075,-.064+j*.055),.026,Color("d8492b"))
			m.tube(Vector3(-.105,.056,-.064+j*.055),Vector3(-.105,.09,-.064+j*.055),.028,BRASS)
	elif profile == 5:
		m.box(Vector3(0,-.207,.216),Vector3(.335,.286,.248),BOOT,.042,Basis.IDENTITY,.024)
		m.box(Vector3(0,-.195,.214),Vector3(.35,.061,.265),casing,.021)
		for j in 6:
			m.tube(Vector3(-.126,-.035-j*.032,.26),Vector3(-.126,-.035-j*.032,.11),.014,BRASS)
	else:
		var angle := .31 if profile == 1 else .095
		m.box(Vector3(0,-.184,.19),Vector3(.112,.263,.14),BOOT,.019,Basis(X,-angle))
		m.box(Vector3(0,-.289,.155+angle*.34),Vector3(.125,.108,.146),RAIL,.022,Basis(X,-angle*1.6))
		m.box(Vector3(0,-.31,.153+angle*.37),Vector3(.127,.023,.151),accent,.011,Basis(X,-angle*1.6))
		m.box(Vector3(0,-.165,.194),Vector3(.115,.12,.08),STRAP,.009,Basis(X,-angle))
	var guard := length * (.5 if profile != 3 else .408)
	m.box(Vector3(0,.016,.264+guard*.5),Vector3(.158,.159,guard),casing,.021,Basis.IDENTITY,.02)
	for j in int(guard/.072):
		m.box(Vector3(0,.045,.309+j*.072),Vector3(.162,.041,.046),BOOT,.008)
		m.box(Vector3(0,.108,.309+j*.072),Vector3(.117,.022,.042),RAIL)
	m.box(Vector3(0,.042,.237+guard),Vector3(.168,.185,.054),BLACK,.013)
	m.box(Vector3(0,.158,.237+guard),Vector3(.043,.091,.054),STEEL)
	if profile == 4:
		m.box(Vector3(0,.143,.126),Vector3(.092,.132,.276),BLACK)
		m.tube(Vector3(0,.21,-.162),Vector3(0,.21,.418),.068,RAIL)
		m.tube(Vector3(0,.21,.256),Vector3(0,.21,.46),.107,BOOT)
		m.tube(Vector3(0,.21,.46),Vector3(0,.21,.467),.083,Color("ef604b00"))
		m.tube(Vector3(0,.21,-.164),Vector3(0,.21,-.065),.086,BLACK)
		m.tube(Vector3(0,.21,.395),Vector3(0,.21,.422),.109,accent)
		m.tube(Vector3(0,.21,.145),Vector3(0,.316,.145),.054,BASE)
		for side in [-1,1]:
			m.tube(Vector3(0,-.064,.93),Vector3(.067*side,-.123,length-.30),.024,RAIL)
	elif profile in [0,3,5]:
		m.box(Vector3(0,.173,.084),Vector3(.132,.126,.112),BLACK,.012,Basis.IDENTITY,.015)
		m.box(Vector3(0,.19,.083),Vector3(.096,.065,.114),Color("40c5b340"))
		m.box(Vector3(0,.127,.084),Vector3(.139,.031,.123),RAIL)

	if stage == 3 and cls == 0: # FAMAS carry handle.
		m.beam(Vector3(0,.11,-.071),Vector3(0,.248,-.03),.108,.066,BLACK,.012)
		m.box(Vector3(0,.251,.164),Vector3(.111,.051,.435),BLACK,.013)
		m.beam(Vector3(0,.248,.369),Vector3(0,.113,.429),.106,.075,BLACK,.012)
	elif stage == 1 and cls == 5: # P90 horizontal magazine.
		m.box(Vector3(0,.136,.152),Vector3(.175,.082,.53),casing,.021,Basis.IDENTITY,.016)
	elif stage == 2 and cls in [0, 5]: # Bullpup stocks and magazines.
		m.box(Vector3(0,-.055,-.255),Vector3(.201,.203,.32),casing,.027)
		m.box(Vector3(0,-.185,-.15),Vector3(.115,.224,.128),RAIL,.015,Basis(X,-.17))
	elif stage == 3 and cls == 5: # RPK drum and folding bipod.
		m.tube(Vector3(-.101,-.202,.21),Vector3(.101,-.202,.21),.151,casing,12)
		for side in [-1, 1]:
			m.beam(Vector3(.083 * side,-.05,.82),Vector3(.11 * side,-.16,.60),.04,.04,STEEL)
	if stage == Catalog.FINAL_WEAPON_STAGE:
		# Reinforced receivers and distinctive final-weapon hardware.
		m.box(Vector3(0,.044,.095),Vector3(.21,.089,.42),casing.lightened(.11),.014)
		for j in 3:
			m.box(Vector3(0,.076,.25+j*.055),Vector3(.218,.02,.025),accent,.003)
		if profile == 2:
			m.beam(Vector3(0,.10,-.31),Vector3(0,.144,.49),.091,.055,STEEL,.013)
		elif profile == 4:
			m.box(Vector3(0,.02,length-.075),Vector3(.177,.159,.155),STEEL,.027)
			for side in [-1, 1]:
				for slot in 3:
					m.box(Vector3(side*.09,.035,length-.04-slot*.045),Vector3(.012,.065,.022),BLACK)
		elif profile == 5:
			m.box(Vector3(.113,-.126,.19),Vector3(.16,.33,.32),casing,.027)
		elif profile == 1:
			m.box(Vector3(0,-.01,-.258),Vector3(.153,.164,.228),Color("925135"),.022)
		else:
			m.tube(Z*(length-.25),Z*length,.055,STEEL,8)

static func weapon(cls: int, accent: Color, stage := Catalog.FINAL_WEAPON_STAGE) -> ArrayMesh:
	var m := Shapes.new()
	_weapon(m,cls,accent,stage)
	return m.mesh()

static func torso(cls: int, accent: Color, menu: bool, include_weapon := true, elite := false, stage := Catalog.FINAL_WEAPON_STAGE) -> ArrayMesh:
	var m := Shapes.new()
	_vest(m,accent)
	var grip := Vector3(-.157,1.4,.372)
	var rot := Basis(Y,.13)
	if menu:
		grip = Vector3(-.209,1.26,.527)
		rot = Basis(Y,1.24)*Basis(X,.32)
	if include_weapon:
		m.transform = Transform3D(rot,grip)
		_weapon(m,cls,accent,stage)
		m.transform = Transform3D.IDENTITY
	if elite:
		# High ballistic collar and red shoulder rank make the faction legible from above.
		m.box(Vector3(0,1.43,-.11),Vector3(.765,.24,.455),BLACK,.064,Basis.IDENTITY,.035)
		for s in [-1,1]:
			m.box(Vector3(.418*s,1.49,.018),Vector3(.34,.145,.45),RAIL,.058,Basis(Z,.19*s),.026)
			m.box(Vector3(.418*s,1.565,.018),Vector3(.195,.034,.323),accent,.025,Basis(Z,.19*s))
			m.box(Vector3(.278*s,1.34,.311),Vector3(.151,.05,.025),accent,.006,Basis(Z,.26*s))
	for side in [-1,1]:
		var shoulder := Vector3(.394*side,1.381,.031)
		var elbow := Vector3(.516*side,1.081,.25)
		var palm := grip+rot*Vector3(0,-.115,0)
		if side == 1:
			var support := .333 if cls == 3 else .39
			if stage < Catalog.FINAL_WEAPON_STAGE:
				support = .12 if stage == 0 else minf(.39,weapon_length(cls,stage)*.48)
			palm = grip+rot*Vector3(.056,-.091,support)
			elbow = Vector3(.42,1.079,.433)
		var axis := (palm-elbow).normalized()
		m.beam(shoulder,elbow,.26,.267,BASE,.049)
		m.box(shoulder,Vector3(.291,.281,.369),SHELL.lerp(accent,.57),.061,Basis(Z,.29*side),.053)
		m.box(shoulder+Vector3(.035*side,-.079,.00),Vector3(.302,.074,.379),accent,.066,Basis(Z,.29*side))
		m.box(shoulder+Vector3(.137*side,.036,.00),Vector3(.03,.098,.16),STRAP,.009,Basis(Z,.29*side))
		m.box(shoulder+Vector3(.155*side,.036,.00),Vector3(.011,.026,.097),TRIM,0,Basis(Z,.29*side))
		m.box(elbow,Vector3(.237,.24,.254),VEST,.061,Basis.IDENTITY,.04)
		m.beam(elbow,palm,.196,.199,STRAP,.05)
		m.beam(palm-axis*.18,palm-axis*.092,.211,.211,BOOT,.038)
		m.box(palm,Vector3(.193,.167,.195),BOOT,.038,rot,.027)
		for j in 3:
			m.box(palm+rot*Vector3(.079*side,.047,.049-j*.05),Vector3(.068,.124,.047),BASE,.009,rot,.011)
	return m.mesh()
