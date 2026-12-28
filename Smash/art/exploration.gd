extends RefCounted
## Meshes of the walkable ramps share their four corner planes with Arena.
const Shape = preload("res://art/shapes.gd")
const Arena = preload("res://game/arena.gd")
const Soldier = preload("res://art/soldier.gd")
const Chest = preload("res://art/chest.gd")
const FONT = preload("res://ui/fonts/BarlowCondensed-Bold.ttf")
const SURFACES := [Color("343c40"),Color("567c6c"),Color("819cab"),Color("8a7467"),Color("81624d")]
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

static func build_weapon_chest(parent: Node3D, sector: int) -> Node3D:
	var station := Node3D.new()
	station.name = "WeaponChest%d" % sector
	parent.add_child(station)
	var site: Vector2 = Arena.WEAPON_SITES[sector]
	station.position = Vector3(site.x, Arena.ground_height(site), site.y)
	var amber := Color("ffc86600")
	var case := Chest.new()
	case.name = "Case"
	case.scale = Vector3.ONE * 1.15
	station.add_child(case)
	var ring := Shape.new()
	for quadrant in 4:
		var angle := quadrant*TAU/4
		ring.arc(Vector3.UP*.034,1.15,.095,amber,angle+.18,angle+PI*.5-.18,10)
	ring.place(station,false)
	Shape.glow(station, Vector3.UP*.024, Vector2(3.2,3.2), Color("ffac587d"))
	_station_sign(station, "COFFRE D’ARMES", Vector3.UP*1.65, Color("ffe1a3"), .009)
	return station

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

static func build_escape_train(parent: Node3D) -> Node3D:
	var hull := Arena.TRAIN_HULL
	var at := hull.get_center()
	var tunnel := Arena.TRAIN_TUNNEL
	var iron := Color("242e31")
	var slate := Color("526066")
	var ember := Color("e2ad61")
	var window := Color("8ed5d100")
	var tracks := Shape.new()
	for i in 41:
		tracks.box(Vector3(45.2 + i * .72, .033, at.y), Vector3(.20, .06, 3.2), Color("695743"), .027)
	for side in [-1, 1]:
		tracks.box(Vector3(59.6, .08, at.y + side * 1.18), Vector3(29.5, .079, .105), slate, .02)
		tracks.box(Vector3(59.6, .123, at.y + side * 1.18), Vector3(29.5, .022, .078), slate.lightened(.3), .008)
	for i in 23:
		tracks.box(Vector3(46.4 + i * .57, .025, 39.02), Vector3(.23, .028, .52), ember, .006, Basis(Vector3.UP, .54))
	tracks.place(parent, false)
	var portal := Shape.new()
	var x := tunnel.get_center().x
	portal.box(Vector3(x + 2.5, .035, at.y), Vector3(5.2, .07, 5.7), iron, .0)
	for side in [-1, 1]:
		portal.box(Vector3(x + 2.5, 1.72, at.y + side * 2.65), Vector3(5.4, 3.44, .47), slate, .09)
		portal.box(Vector3(x + 2.5, 2.75, at.y + side * 2.29), Vector3(5.6, .075, .12), ember, .012)
	portal.box(Vector3(x + 2.65, 3.58, at.y), Vector3(5.78, .54, 5.75), iron, .10)
	portal.box(Vector3(x + 5.65, 1.8, at.y), Vector3(.54, 3.6, 5.54), Color("111b20"), .07)
	portal.place(parent)

	var unit := Node3D.new()
	unit.name = "TrainDEvacuation"
	parent.add_child(unit)
	unit.position = Vector3(at.x, 0, at.y)
	var model := Shape.new()
	model.box(Vector3(-.12, .43, 0), Vector3(12.25, .48, 3.46), iron, .16)
	model.box(Vector3(-1.07, 1.48, 0), Vector3(10.27, 1.83, 3.54), Color("965632"), .26)
	model.box(Vector3(-1.08, 2.45, 0), Vector3(10.02, .44, 3.45), slate, .2)
	model.box(Vector3(4.79, 1.12, 0), Vector3(2.82, 1.1, 3.34), Color("ac7551"), .28)
	model.box(Vector3(5.99, .53, 0), Vector3(.47, .39, 3.28), slate, .08)
	for side in [-1, 1]:
		for px in [-4.8, -3.72, 2.2, 3.22]:
			model.tube(Vector3(px, .408, side * 1.21), Vector3(px, .408, side * 1.40), .365, iron, 14)
			model.tube(Vector3(px, .408, side * 1.40), Vector3(px, .408, side * 1.43), .236, slate, 12)
		var z: float = side * 1.765
		model.box(Vector3(-1.1, .95, z), Vector3(9.92, .16, .08), ember, .025)
		for px in [-5.16, -3.89, -.84, 1.03, 2.87]:
			model.box(Vector3(px, 1.83, z), Vector3(1.06, .65, .063), iron, .09)
			model.box(Vector3(px, 1.86, z + side * .04), Vector3(.89, .48, .026), window, .06)
		model.box(Vector3(-2.31, 1.49, z), Vector3(1.35, 1.71, .074), iron, .063)
		for dx in [-.29, .29]:
			model.box(Vector3(-2.31 + dx, 1.48, z + side * .045), Vector3(.54, 1.52, .056), slate, .045)
			model.box(Vector3(-2.31 + dx, 1.76, z + side * .083), Vector3(.37, .63, .024), window, .028)
		model.box(Vector3(-2.31, .48, z), Vector3(1.45, .16, .12), ember, .032)
		model.tube(Vector3(6.11, 1.12, side * .99), Vector3(6.23, 1.12, side * .99), .18, Color("fff0b400"), 12)
	model.box(Vector3(4.06, 1.97, 0), Vector3(.09, .69, 2.93), iron, .13)
	for side in [-1, 1]:
		model.box(Vector3(4.12, 1.98, side * .68), Vector3(.04, .50, 1.19), window, .09)
	for i in 5:
		model.box(Vector3(4.64 + i * .215, 1.67, 0), Vector3(.068, .034, 2.20), iron, .01)
	model.place(unit)
	_station_sign(unit, "BASTION 17", Vector3(-2, 2.75, .1), Color("ffe6bf"), .011)
	return unit
