extends RefCounted
## Meshes of the walkable ramps share their four corner planes with Arena.
const Shape = preload("res://art/shapes.gd")
const Arena = preload("res://game/arena.gd")
const Soldier = preload("res://art/soldier.gd")
const FONT = preload("res://ui/fonts/BarlowCondensed-Bold.ttf")
const SURFACES := [Color("566363"),Color("567c6c"),Color("819cab"),Color("8a7467"),Color("81624d")]
const COATINGS := [Color("c8a05a"),Color("70d4a3"),Color("c0dfea"),Color("dfa56e"),Color("d98c63")]
const EDGE := Color("283238")
const ARMORY_LIGHT := Color("66e6ca00")

static func build(parent: Node3D):
	var surface := Shape.new()
	var hardware := Shape.new()
	for deck in Arena.DECKS:
		_platform(surface,hardware,deck)
	surface.place(parent,false)
	hardware.place(parent,false)

static func _corners(rect: Rect2, y: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(rect.position.x,y,rect.position.y),Vector3(rect.end.x,y,rect.position.y),
		Vector3(rect.end.x,y,rect.end.y),Vector3(rect.position.x,y,rect.end.y)])

static func _platform(surface: Shape, detail: Shape, deck: Dictionary):
	var room: int = deck.room
	var top: Rect2 = deck.top
	var rise: float = deck.rise
	var apron := _corners(deck.outer,.012)
	var landing := _corners(top,rise+.012)
	var coat: Color = COATINGS[room]
	var panel: Color = SURFACES[room]
	surface.quad(landing[0],landing[1],landing[2],landing[3],panel)
	for side in 4:
		var next := (side+1)%4
		var a := apron[side]
		var b := apron[next]
		var c := landing[next]
		var d := landing[side]
		surface.quad(a,b,c,d,panel.darkened(.24+.065*(side%2)))
		var strips := clampi(ceili((a.distance_to(d)+b.distance_to(c))*.45),2,8)
		for j in range(1,strips+1):
			var u := float(j)/(strips+1)
			_strip(detail,a,b,c,d,.038,.962,u,u+.012,EDGE.lightened(.18))
			_strip(detail,a,b,c,d,.055,.945,u+.012,u+.028,panel.lightened(.13))
		_strip(detail,a,b,c,d,.04,.96,.04,.074,coat.darkened(.16))
		for s in [.08,.87]:
			_strip(detail,a,b,c,d,s,s+.045,.10,.95,coat)
		for j in 3:
			var u := .24+j*.16
			var center := _sample(a,b,c,d,.5,u)+Vector3.UP*.009
			var flanks := [_sample(a,b,c,d,.39,u-.105),_sample(a,b,c,d,.61,u-.105)]
			for flank in flanks:
				detail.beam(flank+Vector3.UP*.009,center,.078,.023,coat)
		var edge := landing[side].lerp(landing[next],.5) + Vector3.UP*.022
		var axis := (landing[next]-landing[side]).normalized()
		detail.beam(edge-axis*(landing[side].distance_to(landing[next])*.481),
			edge+axis*(landing[side].distance_to(landing[next])*.481),.14,.078,EDGE,.012)
		for j in 5:
			var p := landing[side].lerp(landing[next],(j+.5)/5.0)+Vector3.UP*.103
			detail.beam(p-axis*.079,p+axis*.079,.021,.044,Color(coat,0.0),.005)
	var center := Vector3(top.get_center().x,rise+.017,top.get_center().y)
	for j in range(-2,3):
		var p := center + Vector3(j*top.size.x*.16,0,0)
		detail.beam(p-Vector3.BACK*top.size.y*.32,p+Vector3.BACK*top.size.y*.32,.017,.024,panel.darkened(.115))

static func _sample(a: Vector3,b: Vector3,c: Vector3,d: Vector3,u: float,v: float) -> Vector3:
	return a.lerp(b,u).lerp(d.lerp(c,u),v)

static func _strip(mesh: Shape,a: Vector3,b: Vector3,c: Vector3,d: Vector3,x0: float,x1: float,y0: float,y1: float,color: Color):
	var offset := Vector3.UP*.008
	mesh.quad(_sample(a,b,c,d,x0,y0)+offset,_sample(a,b,c,d,x1,y0)+offset,
		_sample(a,b,c,d,x1,y1)+offset,_sample(a,b,c,d,x0,y1)+offset,color)

static func build_armory(parent: Node3D) -> Node3D:
	var armory := Node3D.new()
	armory.name = "Armory"
	parent.add_child(armory)
	var unit := Node3D.new()
	armory.add_child(unit)
	unit.position.z = .62
	unit.scale = Vector3(1.24, 1.28, 1.0)
	var frame := Shape.new()
	var black := Color("222f35")
	var green := Color("456b64")
	var steel := Color("718881")
	var amber := Color("d4aa65")
	frame.box(Vector3(0,.20,0),Vector3(2.42,.34,.52),black,.079,Basis.IDENTITY,.044)
	frame.box(Vector3(0,.46,0),Vector3(2.22,.13,.47),steel,.064)
	frame.box(Vector3(0,.97,-.032),Vector3(1.95,.98,.14),black,.040)
	frame.box(Vector3(0,.985,.058),Vector3(1.81,.89,.075),green,.031)
	frame.box(Vector3(0,1.53,0),Vector3(2.04,.21,.37),black,.048,Basis.IDENTITY,.029)
	for side in [-1,1]:
		frame.beam(Vector3(side*1.04,.28,0),Vector3(side*1.04,1.55,0),.13,.37,steel,.025)
		frame.box(Vector3(side*1.04,1.55,0),Vector3(.19,.132,.404),amber,.035)
		frame.box(Vector3(side*.902,1.43,.168),Vector3(.114,.037,.023),ARMORY_LIGHT,.008)
		frame.box(Vector3(side*.92,.493,.045),Vector3(.23,.092,.349),green,.040,Basis.IDENTITY,.024)
		for j in 4:
			frame.box(Vector3(side*.76,.552,.098-j*.033),Vector3(.17,.032,.022),amber,.007)
	for j in 7:
		frame.box(Vector3(0,.585+j*.117,.105),Vector3(1.72,.026,.033),steel.darkened(.27))
	for j in 4:
		frame.box(Vector3(-.69+j*.46,.26,.267),Vector3(.318,.126,.041),green,.027)
	frame.box(Vector3(0,1.57,.196),Vector3(1.59,.094,.035),ARMORY_LIGHT,.046)
	frame.box(Vector3(0,1.92,.025),Vector3(2.42,.51,.33),black,.086)
	frame.box(Vector3(0,2.17,.025),Vector3(2.35,.055,.34),ARMORY_LIGHT,.017)
	for side in [-1,1]:
		frame.box(Vector3(side*1.13,1.92,.174),Vector3(.080,.39,.029),ARMORY_LIGHT,.017)
		frame.box(Vector3(side*1.13,1.28,.174),Vector3(.036,.53,.029),ARMORY_LIGHT,.012)
	frame.place(unit)
	for j in 3:
		var mesh := MeshInstance3D.new()
		mesh.mesh = Soldier.weapon([0,2,4][j],amber)
		mesh.position = Vector3(-.14-.11*j,.71+.265*j,.197)
		mesh.rotation.y = PI*.5
		mesh.scale = Vector3.ONE*.72
		unit.add_child(mesh)
	_station_sign(unit, "ARMURERIE", Vector3(0,2.4,0), Color("d6fff0"), .010)
	var zone := Shape.new()
	for quadrant in 4:
		var angle := quadrant*TAU/4
		zone.arc(Vector3.UP*.039,1.67,.11,ARMORY_LIGHT,angle+.14,angle+PI*.5-.14,12)
	zone.place(armory,false)
	Shape.glow(armory,Vector3.UP*.027,Vector2(5.2,4.8),Color("5af4beb1"))
	return armory

static func build_weapon_vendor(parent: Node3D, sector: int) -> Node3D:
	var vendor := Node3D.new()
	vendor.name = "WeaponVendor%d" % sector
	parent.add_child(vendor)
	var site: Vector2 = Arena.WEAPON_SITES[sector]
	vendor.position = Vector3(site.x, Arena.ground_height(site), site.y)
	var amber := Color("ffc86600")
	var steel := Color("414852")
	var frame := Shape.new()
	frame.box(Vector3(0,.09,0), Vector3(1.16,.16,1.03), steel, .08)
	frame.box(Vector3(0,.7,0), Vector3(.73,1.21,.69), Color("242b31"), .1)
	frame.box(Vector3(0,1.22,0), Vector3(.91,.18,.88), amber, .05)
	frame.box(Vector3(0,1.35,0), Vector3(.69,.10,.65), steel, .03)
	for direction in [-1, 1]:
		frame.box(Vector3(direction*.373,.78,0), Vector3(.018,.46,.12), amber, .009)
		frame.box(Vector3(0,.78,direction*.351), Vector3(.12,.46,.018), amber, .009)
	frame.place(vendor)
	var ring := Shape.new()
	for quadrant in 4:
		var angle := quadrant*TAU/4
		ring.arc(Vector3.UP*.034,1.15,.095,amber,angle+.18,angle+PI*.5-.18,10)
	ring.place(vendor,false)
	Shape.glow(vendor, Vector3.UP*.024, Vector2(3.2,3.2), Color("ffac587d"))
	_station_sign(vendor, "VENTE D’ARMES", Vector3.UP*2.03, Color("ffe1a3"), .009)
	return vendor

static func _station_sign(parent: Node3D, label: String, position: Vector3,
	color: Color, pixel_size: float) -> void:
	var sign := Label3D.new()
	sign.text = label
	sign.font = FONT
	sign.font_size = 42
	sign.pixel_size = pixel_size
	sign.modulate = color
	sign.outline_size = 10
	sign.outline_modulate = Color("182029")
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position = position
	parent.add_child(sign)
