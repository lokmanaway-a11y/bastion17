extends Node3D
## Articulated non-human silhouettes. All instances share the meshes of each rig.
const Shape = preload("res://art/shapes.gd")
const SURFACE := preload("res://art/surface.gdshader")
const UP := Vector3.UP
const BACK := Vector3.BACK
const RIGHT := Vector3.RIGHT
const SOOT := Color("29242b")
const HIDE := Color("53434a")
const FLESH := Color("77333e")
const SINEW := Color("b05a54")
const BONE := Color("d0ba9b")
const MAW := Color("281620")
const EMBER := Color("ff403a00")
const EYE := Color("ffac5900")
static var rigs := {}
var kind := ""
var body := MeshInstance3D.new()
var skull := MeshInstance3D.new()
var jaw := MeshInstance3D.new()
var tail := MeshInstance3D.new()
var joints: Array[MeshInstance3D] = []
var last_absorbed := 0
var surge := 0.0
var growth := 1.0
var silhouette: ShaderMaterial

func build(species: String):
	kind = species
	if kind == "wendigo":
		scale = Vector3.ONE*1.52
	if not rigs.has(kind):
		match kind:
			"dog": rigs[kind] = _dog()
			"wendigo": rigs[kind] = _wendigo()
			"symbiote": rigs[kind] = _symbiote()
	var meshes: Array = rigs[kind]
	body.mesh = meshes[0]
	add_child(body)
	skull.mesh = meshes[1]
	body.add_child(skull)
	jaw.mesh = meshes[2]
	skull.add_child(jaw)
	tail.mesh = meshes[3]
	body.add_child(tail)
	for i in range(4,meshes.size()):
		var part := MeshInstance3D.new()
		part.mesh = meshes[i]
		add_child(part)
		joints.append(part)
	if kind == "wendigo":
		silhouette = ShaderMaterial.new()
		silhouette.shader = SURFACE
		for part: MeshInstance3D in [body,skull,jaw,tail]:
			part.material_override = silhouette
		for part in joints:
			part.material_override = silhouette

func set_penumbra(amount: float) -> void:
	silhouette.set_shader_parameter("silhouette_lift",amount * .37)

func pose(data: Dictionary, stride: float, phase: float, t: float, dt: float):
	var windup: float = data.get("windup",0.0)
	var tension := smoothstep(0.0,.65,windup)
	match kind:
		"dog": _dog_pose(stride,phase,t,tension)
		"wendigo":
			var dash: bool = data.get("dash_time", 0.0) > 0.0
			_wendigo_pose(1.0 if dash else stride, phase, t, tension)
			if dash:
				body.rotation.x = 1.04
				jaw.rotation.x = .55
		"symbiote":
			var eaten: int = data.get("absorbed",0)
			if eaten > last_absorbed:
				surge = 1.0
			last_absorbed = eaten
			surge = move_toward(surge,0.0,dt*1.6)
			growth = lerpf(growth,data.get("scale",1.0),1.0-exp(-dt*5.0))
			_symbiote_pose(stride,phase,t,tension)

func _dog_pose(stride: float, phase: float, t: float, tension: float):
	var gallop := phase*1.32
	var breath := cos(t*4.9)*.026
	body.position.y = breath+stride*(.017+.065*sin(gallop*2.0))
	body.rotation.x = .085*stride*sin(gallop)-tension*.105
	body.rotation.z = .045*cos(gallop)*stride
	skull.position = Vector3(0,1.06,.72)
	skull.rotation.x = .12+.15*sin(gallop+.3)*stride-tension*.23
	skull.rotation.y = .085*sin(t*3.1)
	jaw.position = Vector3(0,-.079,.062)
	jaw.rotation.x = .19+stride*(.14+.09*sin(gallop*1.5))+tension*.32
	tail.position = Vector3(0,.88,-.75)
	tail.rotation.y = .26*sin(gallop*.7+t)*(.6+stride)
	for leg in 4:
		var front := leg < 2
		var side := -1.0 if leg%2 == 0 else 1.0
		var step := gallop + (PI if leg in [1,2] else 0.0)
		var anchor := body.transform * Vector3(side*(.33 if front else .253),1.0 if front else .86,.47 if front else -.54)
		var instep := Vector3(side*(.39 if front else .30),.08+maxf(0.0,cos(step))*.185*stride,
			(.45 if front else -.65)+sin(step)*(.38 if front else .31)*stride)
		var bend := anchor.lerp(instep,.52)+Vector3(side*.039,0.012,-.20 if front else .19)
		_link(joints[leg*3],anchor,bend)
		_link(joints[leg*3+1],bend,instep)
		joints[leg*3+2].position = instep
		joints[leg*3+2].rotation.x = .24*maxf(0.0,cos(step))*stride

func _wendigo_pose(stride: float, phase: float, t: float, tension: float):
	var gait := phase*.83
	var crawl := smoothstep(.08,.64,stride)
	var crouch := crawl*(1.0-.82*tension)
	var twitch := pow(maxf(0.0,sin(t*1.6)),17.0)*sin(t*19.0)
	body.position = Vector3(.087*sin(gait)*crawl,.083*sin(gait*2)*crawl-.09*tension,-1.47*crouch)
	body.rotation.x = .88*crouch+.064*sin(gait*2.0)*crawl-.19*tension
	body.rotation.y = .12*cos(gait)*stride
	body.rotation.z = .071*sin(gait)*stride
	skull.position = Vector3(0,2.95,.36)
	skull.rotation.x = .22-body.rotation.x*.90+.055*sin(t*2.1)-tension*.27
	skull.rotation.y = .19*twitch-.12*sin(gait)*crawl
	skull.rotation.z = .13*sin(t*2.45)+.23*twitch
	jaw.position = Vector3(0,-.09,.135)
	jaw.rotation.x = .12+.065*sin(t*4.0)+tension*.45
	tail.position = Vector3(0,2.38,-.27)
	tail.rotation.x = .095*sin(gait+t)
	for j in 2:
		var s := -1.0 if j==0 else 1.0
		var step := gait+j*PI+j*.22
		var hip := body.transform * Vector3(s*.23,1.57,-.03)
		var hoof := Vector3(s*(.31+.087*crouch),.11+maxf(0.0,cos(step))*.28*stride,
			.04-.67*crouch+sin(step)*.55*stride)
		var knee := hip.lerp(hoof,.49)+Vector3(s*(.09+.13*crouch),0,.24+.16*crouch)
		_link(joints[j*6],hip,knee)
		_link(joints[j*6+1],knee,hoof)
		joints[j*6+2].position = hoof
		var shoulder := body.transform * Vector3(s*.45,2.63,.042)
		var fore_step := step+PI+.40
		var elbow := body.transform * Vector3(s*(.55+.24*tension),1.95+.25*tension,.20)
		var dangling := body.transform * Vector3(s*(.75+.28*tension),1.22+.68*tension,.37+.66*tension)
		var planted := Vector3(s*.67,.26+maxf(0.0,cos(fore_step))*.34*stride,1.13+sin(fore_step)*.66*stride)
		var wrist := dangling.lerp(planted,crouch)
		elbow = elbow.lerp(shoulder.lerp(wrist,.54)+Vector3(s*.19,.22,-.30),crouch)
		_link(joints[j*6+3],shoulder,elbow)
		_link(joints[j*6+4],elbow,wrist)
		joints[j*6+5].position = wrist
		joints[j*6+5].rotation = Vector3(-.2-tension*.89-.94*crouch,.21*s,-.18*s)

func _symbiote_pose(stride: float, phase: float, t: float, tension: float):
	var pulse := sin(t*3.7)
	var tissue := 1.0+.043*pulse+surge*.11
	scale = Vector3.ONE*growth
	body.scale = Vector3(tissue,1.0/tissue,tissue)
	body.position.y = .095*sin(phase)*stride-.25*tension
	body.rotation.z = sin(phase*.75)*stride*.13
	body.rotation.x = -.21*tension+.075*sin(t*4.2)
	skull.position = Vector3(0,1.96,1.01)
	skull.rotation.x = -.17-.21*tension+.11*sin(t*2.2)
	jaw.position = Vector3(0,-.23,-.047)
	jaw.rotation.x = .15+.15*sin(t*4.0)+.48*tension+.12*surge
	tail.position = Vector3(0,1.22,-1.03)
	tail.rotation.y = .26*sin(t*2.4)
	for j in 6:
		var side := -1.0 if j%2 == 0 else 1.0
		var rank := floorf(j*.5)
		var tick := phase*.66+j*1.15
		var source := body.transform * Vector3(side*(.87+.09*rank),1.47-.26*rank,.61-rank*.58)
		var spread := (.65+.37*rank)*tension
		var grasp := Vector3(side*(1.44+rank*.29+spread),.34+.42*maxf(0.0,cos(tick))*stride+.78*tension,
			.91-rank*.74+sin(tick)*.49*stride+.95*tension)
		var knot := source.lerp(grasp,.60)+Vector3(side*.32,.23+sin(t*3+j)*.102,-.26)
		_link(joints[j*3],source,knot)
		_link(joints[j*3+1],knot,grasp)
		joints[j*3+2].position = grasp
		joints[j*3+2].rotation = Vector3(-.21-tension*.86,.26*side,.13*side)

static func _link(part: MeshInstance3D, source: Vector3, end: Vector3):
	var axis := end-source
	part.transform = Transform3D(Basis(Quaternion(UP,axis.normalized()))*Basis.from_scale(Vector3(1,axis.length(),1)),source)

static func _oval(m: Shape, at: Vector3, radii: Vector3, color: Color, sides := 10, rows := 6, rot := Basis.IDENTITY):
	var rings: Array[PackedVector3Array] = []
	for row in rows:
		var angle := lerpf(-PI*.476,PI*.476,float(row)/(rows-1))
		var edge := PackedVector3Array()
		for j in sides:
			var arc := TAU*(j+.5)/sides
			var local := Vector3(cos(arc)*cos(angle),sin(angle),sin(arc)*cos(angle))*radii
			edge.append(at+rot*local)
		rings.append(edge)
		if row:
			m.bridge(rings[row-1],edge,color)
	m._face(rings[0],color,false)
	m._face(rings.back(),color,true)

static func _chain(m: Shape, points: Array, widths: Array, color: Color, sides := 6):
	for j in range(1,points.size()):
		m.tube(points[j-1],points[j],widths[j-1],color,sides,widths[j])

static func _phalanx(width: float, start: Color, finish: Color, tendon := .0) -> ArrayMesh:
	var m := Shape.new()
	_oval(m,Vector3(0,.32,0),Vector3(width,.43,width*1.14),start,8,5)
	m.tube(UP*.35,UP*.985,width*.72,finish,7,width*.42)
	if tendon > 0.0:
		_chain(m,[Vector3(0,.10,tendon),Vector3(tendon*.37,.52,tendon*.90),Vector3(-tendon*.15,.96,tendon*.36)],
			[width*.31,width*.22,.009],SINEW,5)
	return m.mesh()

static func _dog() -> Array:
	var back := Shape.new()
	_oval(back,Vector3(0,.91,-.06),Vector3(.34,.32,.72),HIDE,12,7,Basis(RIGHT,-.12))
	_oval(back,Vector3(0,1.03,.37),Vector3(.43,.39,.45),SOOT,14,7)
	_oval(back,Vector3(0,.91,-.5),Vector3(.31,.265,.36),HIDE.darkened(.18))
	_oval(back,Vector3(0,1.12,.625),Vector3(.322,.27,.39),HIDE.darkened(.25),10,6,Basis(RIGHT,-.30))
	_oval(back,Vector3(.045,.79,.27),Vector3(.313,.259,.334),FLESH.darkened(.26))
	for j in 7:
		var z := -.64+j*.159
		var y := 1.14+.17*float(j)/7
		var sway := sin(j*2.17)*.055
		_chain(back,[Vector3(sway,y-.09,z+.07),Vector3(sway*.2,y+.053,z),Vector3(sway*2,y+(.13 if j%2==0 else .19),z-.17)],
			[.094,.067,.002],HIDE.lightened(.12) if j%3 else BONE.darkened(.48),6)
	for s in [-1,1]:
		_oval(back,Vector3(s*.292,.98,.423),Vector3(.211,.347,.308),HIDE.darkened(.05),8,5)
		for j in 4:
			var z := -.33+j*.146
			var magnitude := .31+.033*j
			_chain(back,[Vector3(s*.21,1.15,z+.088),Vector3(s*magnitude,1.09,z),Vector3(s*(magnitude+.02),.93,z-.036),Vector3(s*.244,.81,z-.092)],
				[.038,.051,.041,.013],BONE.darkened(.21+.025*j),7)
		_chain(back,[Vector3(s*.32,.78,.26),Vector3(s*.398,.88,.414),Vector3(s*.376,1.07,.59)], [.035,.050,.013],SINEW,6)
	var head := Shape.new()
	_oval(head,Vector3(0,.096,.10),Vector3(.335,.26,.332),SOOT,12,7)
	_oval(head,Vector3(0,.018,.368),Vector3(.244,.138,.294),HIDE.lightened(.06),10,6,Basis(RIGHT,.061))
	_oval(head,Vector3(0,-.035,.584),Vector3(.213,.106,.114),SOOT.darkened(.25),10,5)
	_oval(head,Vector3(0,-.084,.352),Vector3(.230,.059,.239),MAW,10,5)
	for s in [-1,1]:
		_oval(head,Vector3(s*.239,-.027,.239),Vector3(.107,.137,.2),FLESH.darkened(.19),8,5)
		_oval(head,Vector3(s*.236,.133,.294),Vector3(.099,.053,.092),SOOT.darkened(.34),8,5,Basis(BACK,s*.26))
		_oval(head,Vector3(s*.249,.140,.331),Vector3(.065,.034,.057),EMBER,9,5,Basis(BACK,s*.26))
		_oval(head,Vector3(s*.264,.146,.352),Vector3(.025,.013,.024),EYE,7,4)
		_chain(head,[Vector3(s*.13,.190,.275),Vector3(s*.207,.19,.337),Vector3(s*.303,.213,.252)], [.067,.058,.024],HIDE,6)
		_chain(head,[Vector3(s*.205,.210,.014),Vector3(s*.263,.34,-.065),Vector3(s*(.339 if s>0 else .303),.365,-.198)], [.093,.051,.002],HIDE,6)
		for j in 5:
			var at := Vector3(s*(.205-.018*j),-.079,.34+j*.047)
			var length := .055 if j != 3 else .155
			_chain(head,[at,at+Vector3(s*.009,-length*.66,.011),at+Vector3(-s*.012,-length,-.014)], [.033 if j==3 else .025,.019,.001],BONE,7)
	var lower := Shape.new()
	_oval(lower,Vector3(0,-.076,.259),Vector3(.206,.078,.304),FLESH.darkened(.16),10,6)
	_oval(lower,Vector3(0,-.037,.256),Vector3(.151,.049,.245),MAW,10,5)
	for s in [-1,1]:
		for j in 5:
			var at := Vector3(s*(.177-j*.012),-.006,.209+j*.059)
			lower.tube(at,at+Vector3(-s*.014,.041+.017*(j%3),.007),.021,BONE,6,.002)
	var whip := Shape.new()
	_chain(whip,[Vector3.ZERO,Vector3(0,.12,-.25),Vector3(.088,.171,-.52),Vector3(.193,.086,-.72),Vector3(.268,-.035,-.81)], [.127,.087,.055,.029,.003],HIDE,8)
	var paw := Shape.new()
	_oval(paw,Vector3(0,-.023,.074),Vector3(.115,.073,.164),SOOT,9,5)
	for j in [-1,0,1]:
		var at := Vector3(j*.071,-.033,.151-.012*absf(j))
		_oval(paw,at,Vector3(.044,.045,.089),HIDE,7,5)
		paw.tube(at+BACK*.056,at+Vector3(.002,-.027,.116),.029,BONE.darkened(.17),6,.001)
	var front := _phalanx(.137,HIDE,SOOT,.125)
	var hock := _phalanx(.092,HIDE.darkened(.15),SOOT,.075)
	var haunch := _phalanx(.176,HIDE,SOOT,.142)
	var foreleg := _phalanx(.098,HIDE,SOOT,.086)
	var paw_mesh := paw.mesh()
	return [back.mesh(),head.mesh(),lower.mesh(),whip.mesh(),front,foreleg,paw_mesh,front,foreleg,paw_mesh,
		haunch,hock,paw_mesh,haunch,hock,paw_mesh]

static func _wendigo() -> Array:
	var torso := Shape.new()
	_oval(torso,Vector3(0,1.72,-.03),Vector3(.278,.49,.25),SOOT,10,6,Basis(RIGHT,.28))
	_oval(torso,Vector3(0,2.33,-.03),Vector3(.374,.57,.30),SOOT,11,7,Basis(RIGHT,.35))
	_oval(torso,Vector3(0,2.69,.035),Vector3(.455,.275,.25),HIDE.darkened(.24))
	_chain(torso,[Vector3(0,1.71,-.20),Vector3(0,2.21,-.19),Vector3(0,2.63,-.07),Vector3(0,2.91,.37)],
		[.117,.18,.17,.095],HIDE,9)
	for s in [-1,1]:
		_oval(torso,Vector3(s*.391,2.57,.026),Vector3(.201,.239,.201),SOOT,8,5)
		for j in 6:
			var y := 1.96+j*.123
			var x := .29+j*.027
			_chain(torso,[Vector3(s*.17,y+.073,-.23),Vector3(s*x,y,-.021),Vector3(s*(x*.70),y-.071,.233),Vector3(s*.071,y-.091,.246)],
				[.033,.042,.034,.013],BONE.darkened(.28-.016*j),6)
		for j in 8:
			var p := Vector3(s*(.22+.041*j),2.71-.035*j,-.048)
			_chain(torso,[p,p+Vector3(s*.087,.018,-.13),p+Vector3(s*.16,-.15,-.21-.026*(j%3))],
				[.095,.071,.003],SOOT.lightened(.02*(j%3)),5)
	var head := Shape.new()
	_oval(head,Vector3(0,.15,.036),Vector3(.24,.236,.227),BONE.darkened(.19),10,6,Basis(RIGHT,.1))
	_chain(head,[Vector3(0,.12,.08),Vector3(0,.045,.245),Vector3(0,-.121,.379),Vector3(0,-.207,.428)],
		[.192,.158,.09,.062],BONE,10)
	_oval(head,Vector3(0,-.182,.427),Vector3(.086,.048,.045),MAW,8,5,Basis(RIGHT,-.37))
	for s in [-1,1]:
		_oval(head,Vector3(s*.166,.123,.179),Vector3(.087,.072,.062),MAW,9,5,Basis(BACK,-s*.43))
		_oval(head,Vector3(s*.177,.134,.221),Vector3(.034,.024,.024),EMBER,8,5)
		_chain(head,[Vector3(s*.127,.178,.174),Vector3(s*.208,.176,.195),Vector3(s*.241,.103,.057)],
			[.068,.060,.027],BONE.lightened(.1),6)
		_chain(head,[Vector3(s*.219,.249,-.021),Vector3(s*.404,.39,-.10),Vector3(s*.615,.542,-.26),
			Vector3(s*1.013,.758,-.37),Vector3(s*1.19,1.065+(s+1)*.067,-.43),Vector3(s*1.13,1.27,-.55)],
			[.095,.086,.073,.05,.024,.001],BONE.darkened(.37),8)
		for j in 3:
			var root := Vector3(s*(.59+j*.168),.54+j*.114,-.244-j*.047)
			var tip := root+Vector3(s*(.017-.059*j),.49-.025*j,.13-.05*j)
			_chain(head,[root,root.lerp(tip,.63)+Vector3(-s*.05,.045,-.104),tip], [.058-.01*j,.033,.001],BONE.darkened(.29),7)
		var fang := Vector3(s*.083,-.172,.38)
		head.tube(fang,fang+Vector3(-s*.012,-.098,.041),.027,BONE,7,.001)
	var mandible := Shape.new()
	for s in [-1,1]:
		_chain(mandible,[Vector3(s*.142,-.033,.015),Vector3(s*.134,-.196,.13),Vector3(s*.069,-.177,.30),Vector3(0,-.166,.344)],
			[.041,.048,.032,.016],BONE.darkened(.15),7)
	var wisps := Shape.new()
	for j in range(-4,5):
		var x := j*.086
		_chain(wisps,[Vector3(x,.23,.06),Vector3(x*1.22,-.13,-.08),Vector3(x*1.38,-.68-.089*(j%3),-.22)],
			[.077,.059,.002],SOOT.darkened(.08),5)
	var hoof := Shape.new()
	_oval(hoof,Vector3(0,-.046,.075),Vector3(.115,.072,.172),SOOT,9,5)
	for s in [-1,1]:
		hoof.tube(Vector3(s*.055,-.02,.108),Vector3(s*.061,-.079,.22),.055,HIDE,7,.015)
	var talon := Shape.new()
	_oval(talon,Vector3(0,-.09,.02),Vector3(.108,.151,.093),HIDE,9,5)
	for j in range(-1,3):
		var a := Vector3(j*.044,-.155,.054)
		var length := .22-.037*absf(j)
		_chain(talon,[a,a+Vector3(j*.02,-length*.57,.074),a+Vector3(j*.025,-length,.144),a+Vector3(j*.022,-length*.97,.215)],
			[.032,.023,.014,.001],BONE.darkened(.20),6)
	var thigh := _phalanx(.134,SOOT,HIDE,.083)
	var shin := _phalanx(.108,HIDE,SOOT,.075)
	var arm := _phalanx(.142,HIDE,SOOT,.095)
	var wrist := _phalanx(.105,SOOT,HIDE,.068)
	var pad := hoof.mesh()
	var claw := talon.mesh()
	return [torso.mesh(),head.mesh(),mandible.mesh(),wisps.mesh(),thigh,shin,pad,arm,wrist,claw,thigh,shin,pad,arm,wrist,claw]

static func _symbiote() -> Array:
	var mass := Shape.new()
	var plum := Color("5d2442")
	var violet := Color("2e2137")
	_oval(mass,Vector3(0,1.29,-.13),Vector3(1.19,1.145,1.29),violet,16,9)
	_oval(mass,Vector3(-.37,1.88,-.26),Vector3(.83,.88,1.05),plum,13,7,Basis(BACK,-.24))
	_oval(mass,Vector3(.66,1.71,-.15),Vector3(.73,.79,.92),FLESH.darkened(.13),13,7,Basis(BACK,.49))
	_oval(mass,Vector3(0,.9,.70),Vector3(.91,.67,.70),plum,14,7)
	for j in 11:
		var phi := TAU*j/11.0
		var radial := Vector3(cos(phi),0,sin(phi))
		var knot := radial*(.84+.13*sin(j*2.9))+UP*(1.46+.47*cos(j*2.19))
		var tint := FLESH.lightened(.07*(j%3)) if j%2==0 else plum.lightened(.07*(j%4))
		_oval(mass,knot,Vector3(.474,.519,.442),tint,9,6,Basis(BACK,.45*sin(j)))
		var scab := knot+radial*.397+UP*.10
		_oval(mass,scab,Vector3(.155,.118,.145),violet,8,6)
		_oval(mass,scab+radial*.105+UP*.029,Vector3(.084,.073,.084),Color("e8566200"),8,5)
		_chain(mass,[radial*.31+UP*(2.62-.09*(j%3)),radial*.79+UP*(2.52-.08*(j%3)),
			radial*1.08+UP*(2.13-.11*(j%3)),knot+radial*.235], [.096,.127,.106,.025],SINEW.darkened(.12+.025*(j%4)),7)
	for j in 7:
		var a := (j-3)*.51
		var at := Vector3(sin(a)*.89,2.47+.12*cos(j*3),-.49-.22*cos(a))
		_chain(mass,[at,at+Vector3(.105,.32,-.103),at+Vector3(-.11,.57+.045*(j%3),-.205)], [.103,.059,.005],BONE.darkened(.23),8)
	var head := Shape.new()
	_oval(head,Vector3(0,.16,.185),Vector3(.751,.451,.48),violet,14,7)
	_oval(head,Vector3(0,-.033,.496),Vector3(.573,.297,.271),MAW,12,7)
	for s in [-1,1]:
		_oval(head,Vector3(s*.499,.16,.387),Vector3(.241,.272,.228),FLESH,10,6,Basis(BACK,-s*.54))
		for j in 3:
			var eye := Vector3(s*(.257+j*.143),.365-j*.062,.521-.039*j)
			_oval(head,eye,Vector3(.095,.057,.075),MAW,8,5)
			_oval(head,eye+Vector3(.005*s,.007,.062),Vector3(.051,.031,.033),EMBER,8,5)
			_oval(head,eye+Vector3(.016*s,.016,.081),Vector3(.02,.015,.017),EYE,8,5)
		for j in 5:
			var base := Vector3(s*(.048+j*.098),.113+.014*j,.704-.028*j)
			_chain(head,[base,base+Vector3(-s*.04,-.125,.029),base+Vector3(-s*.053,-.22+.012*j,.02)],
				[.046,.026,.004],BONE.darkened(.05*(j%3)),7)
	var jaw := Shape.new()
	_oval(jaw,Vector3(0,-.14,.36),Vector3(.631,.241,.439),plum,12,7)
	_oval(jaw,Vector3(0,-.016,.37),Vector3(.511,.072,.376),MAW,12,7)
	for i in range(-5,6):
		var at := Vector3(i*.09,-.002,.718-.024*absf(i))
		_chain(jaw,[at,at+Vector3(-i*.005,.074,.024),at+Vector3(-i*.008,.14+.019*(i%3),-.014)], [.043,.025,.002],BONE,6)
	var rear := Shape.new()
	for j in range(-2,3):
		var at := Vector3(j*.24,.3,-.13)
		_chain(rear,[at,at+Vector3(j*.13,.1,-.38),at+Vector3(j*.15,-.38,-.73),at+Vector3(j*.25,-.61,-1.03)],
			[.187,.137,.078,.008],plum,8)
	var claw := Shape.new()
	_oval(claw,Vector3(0,-.052,.065),Vector3(.207,.173,.307),FLESH,9,6)
	for j in [-1,0,1]:
		var at := Vector3(j*.117,-.049,.205)
		_chain(claw,[at,at+Vector3(j*.043,-.014,.196),at+Vector3(j*.055,-.107,.327)], [.074,.046,.006],BONE.darkened(.24),7)
	var thick := _phalanx(.277,plum,violet,.216)
	var thin := _phalanx(.173,FLESH,plum,.149)
	var foot := claw.mesh()
	var meshes := [mass.mesh(),head.mesh(),jaw.mesh(),rear.mesh()]
	for j in 6:
		meshes.append_array([thick,thin,foot])
	return meshes
