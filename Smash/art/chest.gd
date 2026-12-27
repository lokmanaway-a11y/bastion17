extends Node3D
## An insulated Bastion recovery case. Origin at floor level; latch faces +Z.
const Shapes = preload("res://art/shapes.gd")
const Helmet = preload("res://art/helmet.gd")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const HINGE = Vector3(0,.622,-.427)
const GOLD = Color("d9a13f")
const LIGHT_GOLD = Color("f5ca6d")
const GILT = Color("ffe6a1")
const BRONZE = Color("946029")
const COPPER = Color("b97c35")
const IRON = Color("36434a")
const RUBBER = Color("1d272e")
const STEEL = Color("88999c")
const LINER = Color("263338")
const LAMP = Color("ffce6500")
const CYAN = Color("7df4e100")
static var base_mesh: ArrayMesh
static var lid_mesh: ArrayMesh
static var piston_mesh: ArrayMesh
static var sleeve_mesh: ArrayMesh
var lid := Node3D.new()
var cylinders: Array[MeshInstance3D] = []
var rods: Array[MeshInstance3D] = []
var amount := 0.0

func _ready():
	if not base_mesh:
		base_mesh = _base()
		lid_mesh = _lid()
		var m := Shapes.new()
		m.tube(Vector3.ZERO,Y,.019,STEEL,10)
		piston_mesh = Helmet.finish(m)
		m = Shapes.new()
		m.tube(Vector3.ZERO,Y,.035,IRON,10)
		m.tube(Y*.72,Y*.91,.038,COPPER,10)
		m.tube(Y*.9,Y,.034,GILT,10)
		sleeve_mesh = Helmet.finish(m)
	_part(self,base_mesh)
	add_child(lid)
	lid.position = HINGE
	_part(lid,lid_mesh).position = -HINGE
	for i in 2:
		cylinders.append(_part(self,sleeve_mesh))
		rods.append(_part(self,piston_mesh))
	open_amount(amount)

func open_amount(value: float):
	amount = clampf(value,0.0,1.0)
	if cylinders.is_empty():
		return
	lid.rotation.x = deg_to_rad(-103)*amount
	for j in 2:
		var s := -1.0 if j==0 else 1.0
		var foot := Vector3(.65*s,.355,-.325)
		var socket := lid.transform*(Vector3(.65*s,.638,-.016)-HINGE)
		var direction := (socket-foot).normalized()
		var axis := Basis(Quaternion(Y,direction))
		var joint := foot+direction*.245
		cylinders[j].transform = Transform3D(axis*Basis.from_scale(Vector3(1,.245,1)),foot)
		rods[j].transform = Transform3D(axis*Basis.from_scale(Vector3(1,joint.distance_to(socket),1)),joint)

static func _part(parent: Node3D, mesh: ArrayMesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	parent.add_child(node)
	return node

static func _rim(y: float, w: float, d: float, bevel: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(-w+bevel,y,-d),Vector3(w-bevel,y,-d),
		Vector3(w,y,-d+bevel),Vector3(w,y,d-bevel),Vector3(w-bevel,y,d),
		Vector3(-w+bevel,y,d),Vector3(-w,y,d-bevel),Vector3(-w,y,-d+bevel)])

static func _bolt(m: Shapes, at: Vector3, normal: Vector3, radius := .015):
	m.tube(at,at+normal*.006,radius,RUBBER,6)
	m.tube(at+normal*.005,at+normal*.009,radius*.66,STEEL,6)

static func _base() -> ArrayMesh:
	var m := Shapes.new()
	var floor_edge := _rim(.058,.679,.397,.077)
	m._face(floor_edge,RUBBER,false)
	# The continuous shell folds over the lip and back inside the case, leaving
	# a real cavity when the lid opens.
	var old := floor_edge
	var course := [
		[.102,.745,.454,.095,IRON], [.153,.755,.466,.103,BRONZE],
		[.19,.723,.44,.098,GOLD], [.477,.748,.461,.113,GOLD],
		[.51,.754,.47,.108,LIGHT_GOLD], [.544,.754,.47,.108,BRONZE],
		[.565,.771,.484,.116,IRON], [.598,.771,.484,.116,COPPER],
		[.611,.749,.463,.112,LIGHT_GOLD], [.611,.68,.394,.089,RUBBER],
		[.529,.675,.389,.087,IRON], [.221,.625,.338,.076,LINER],
		[.201,.58,.297,.069,IRON]]
	for step in course:
		var edge := _rim(step[0],step[1],step[2],step[3])
		m.bridge(old,edge,step[4])
		old = edge
	m._face(old,LINER,true)
	# Ribbed foam well, contacts and rolled insulation along the internal rim.
	for j in 9:
		m.box(Vector3((j-4)*.123,.207,0),Vector3(.088,.014,.512),RUBBER,.021)
	for s_i in [-1,1]:
		var s := float(s_i)
		m.box(Vector3(0,.532,.378*s),Vector3(1.151,.019,.016),LAMP,.006)
		for i in 4:
			m.box(Vector3((i-1.5)*.216,.223,s*.25),Vector3(.157,.027,.063),IRON,.013)
			m.box(Vector3((i-1.5)*.216,.239,s*.25),Vector3(.066,.007,.029),LIGHT_GOLD)
		for end in [-1,1]:
			var z: float = end*.328
			m.box(Vector3(s*.621,.059,z),Vector3(.249,.118,.218),RUBBER,.042,Basis.IDENTITY,.025)
			m.box(Vector3(s*.621,.114,z),Vector3(.246,.046,.215),IRON,.037)
		# Two inlaid front cheek plates surround the hexagonal lock.
		Helmet.plate(m,[Vector2(.205,.456),Vector2(.59,.456),Vector2(.648,.4),Vector2(.623,.224),Vector2(.34,.224),Vector2(.205,.324)],.472,0,BRONZE,s,.018)
		Helmet.plate(m,[Vector2(.226,.433),Vector2(.579,.433),Vector2(.614,.396),Vector2(.589,.255),Vector2(.347,.255),Vector2(.226,.338)],.48,0,LIGHT_GOLD,s,.01)
		Helmet.plate(m,[Vector2(.24,.421),Vector2(.572,.421),Vector2(.552,.4),Vector2(.26,.4)],.489,0,BRONZE,s,.006)
		for i in 3:
			m.box(Vector3((.359+i*.071)*s,.298,.487),Vector3(.022,.056,.011),BRONZE,0,Basis(Z,-s*.55))
		_bolt(m,Vector3(.594*s,.385,.482),Z,.012)
		# Side carrying handles are recessed so the bumpers take the impact.
		m.transform = Transform3D(Basis(Y,PI*.5*s),Vector3.ZERO)
		m.box(Vector3(0,.345,.739),Vector3(.618,.213,.04),BRONZE,.025,Basis.IDENTITY,.014)
		m.box(Vector3(0,.345,.759),Vector3(.522,.146,.015),IRON,.018)
		for end in [-1,1]:
			m.box(Vector3(.203*end,.345,.775),Vector3(.077,.101,.038),GOLD,.01)
			_bolt(m,Vector3(.205*end,.366,.788),Z,.012)
		m.tube(Vector3(-.193,.342,.783),Vector3(.193,.342,.783),.029,STEEL,8)
		m.tube(Vector3(-.142,.342,.783),Vector3(.142,.342,.783),.038,RUBBER,8)
		m.transform = Transform3D.IDENTITY
	# Front bulkhead and armoured lock socket.
	m.box(Vector3(0,.409,.462),Vector3(.405,.281,.054),IRON,.028,Basis.IDENTITY,.022)
	m.tube(Vector3(0,.417,.487),Vector3(0,.417,.516),.121,BRONZE,6,.102)
	m.tube(Vector3(0,.417,.516),Vector3(0,.417,.522),.085,RUBBER,6)
	m.tube(Vector3(0,.417,.522),Vector3(0,.417,.526),.041,CYAN,6)
	for i in [-1,1]:
		var s := float(i)
		m.box(Vector3(.477*s,.528,.471),Vector3(.353,.019,.014),IRON,.004)
		m.box(Vector3(.477*s,.528,.479),Vector3(.308,.009,.006),LAMP)
		# Fixed hinge leaves and pivot sockets.
		m.box(Vector3(.413*s,.519,-.46),Vector3(.159,.196,.059),IRON,.015)
		m.tube(Vector3(.413*s-.085,.62,-.427),Vector3(.413*s+.085,.62,-.427),.054,BRONZE,12)
		m.tube(Vector3(.627*s,.355,-.325),Vector3(.674*s,.355,-.325),.045,IRON,8)
	return Helmet.finish(m)

static func _lid() -> ArrayMesh:
	var m := Shapes.new()
	var seal := _rim(.608,.742,.453,.111)
	m._face(seal,RUBBER,false)
	var old := seal
	for step in [[.628,.762,.478,.116,IRON],[.661,.77,.482,.118,RUBBER],
			[.693,.761,.472,.119,LIGHT_GOLD],[.789,.736,.448,.124,GOLD],
			[.864,.668,.391,.109,LIGHT_GOLD],[.887,.614,.351,.103,BRONZE]]:
		var edge := _rim(step[0],step[1],step[2],step[3])
		m.bridge(old,edge,step[4])
		old = edge
	m._face(old,GOLD,true)
	# A raised crown of two ceramic plates flanks the aperture emblem.
	for i in [-1,1]:
		var s := float(i)
		m.box(Vector3(.433*s,.876,0),Vector3(.276,.09,.69),BRONZE,.063,Basis.IDENTITY,.032)
		m.box(Vector3(.428*s,.911,0),Vector3(.225,.053,.635),LIGHT_GOLD,.052,Basis.IDENTITY,.018)
		m.box(Vector3(.462*s,.938,0),Vector3(.027,.009,.465),IRON,.009)
		m.box(Vector3(.462*s,.944,-.026),Vector3(.013,.005,.329),LAMP,.005)
		for end in [-1,1]:
			var z:float = end*.273
			_bolt(m,Vector3(.381*s,.934,z),Y,.014)
		m.box(Vector3(.674*s,.786,0),Vector3(.108,.076,.578),BRONZE,.033,Basis(Z,-s*.44),.017)
		# Protective shoulder corner with a bright datum dash facing the player.
		m.box(Vector3(.574*s,.691,.413),Vector3(.175,.111,.133),IRON,.026,Basis.IDENTITY,.017)
		m.box(Vector3(.574*s,.7,.482),Vector3(.107,.018,.009),LAMP)
		m.box(Vector3(.494*s,.693,-.415),Vector3(.113,.109,.099),IRON,.015)
		m.tube(Vector3(.521*s-.051,.622,-.427),Vector3(.521*s+.051,.622,-.427),.049,LIGHT_GOLD,12)
		m.tube(Vector3(.607*s,.637,-.017),Vector3(.672*s,.637,-.017),.043,BRONZE,8)
		# Internals reveal a reinforcing frame and status lamps when the lid opens.
		m.box(Vector3(.468*s,.6,.003),Vector3(.214,.035,.68),IRON,.043)
		m.box(Vector3(.465*s,.578,.014),Vector3(.021,.014,.51),LAMP,.006)
		for j in 4:
			m.box(Vector3(.332*s,.586,-.224+j*.151),Vector3(.039,.023,.084),COPPER,.008)
	# Distinctive gold and graphite crest legible from the gameplay camera.
	m.box(Vector3(0,.898,0),Vector3(.409,.045,.409),IRON,.044,Basis(Y,PI*.25),.012)
	m.box(Vector3(0,.926,0),Vector3(.325,.029,.325),LIGHT_GOLD,.034,Basis(Y,PI*.25),.009)
	m.box(Vector3(0,.944,0),Vector3(.281,.019,.281),BRONZE,.027,Basis(Y,PI*.25),.005)
	for line in [[Vector2(-.087,-.048),Vector2(-.048,-.089)],[Vector2(-.048,-.089),Vector2(-.048,.077)],
			[Vector2(.005,-.073),Vector2(.097,-.073)],[Vector2(.097,-.073),Vector2(.034,.079)]]:
		var a:Vector2 = line[0]
		var b:Vector2 = line[1]
		m.beam(Vector3(a.x,.959,a.y),Vector3(b.x,.959,b.y),.025,.014,GILT,.002)
	# A solid tongue on the lid meets the lower lock in the closed pose.
	Helmet.plate(m,[Vector2(-.138,.731),Vector2(.138,.731),Vector2(.114,.547),Vector2(.045,.488),Vector2(-.045,.488),Vector2(-.114,.547)],.502,0,IRON,1,.057)
	Helmet.plate(m,[Vector2(-.101,.709),Vector2(.101,.709),Vector2(.083,.567),Vector2(0,.51),Vector2(-.083,.567)],.514,0,LIGHT_GOLD,1,.014)
	m.box(Vector3(0,.655,.524),Vector3(.13,.027,.009),RUBBER,.002)
	m.box(Vector3(0,.655,.529),Vector3(.096,.012,.006),CYAN)
	m.box(Vector3(0,.596,0),Vector3(.586,.038,.61),LINER,.044,Basis.IDENTITY,.012)
	for j in 4:
		m.box(Vector3(0,.572,-.186+j*.124),Vector3(.449,.014,.042),IRON,.009)
	return Helmet.finish(m)
