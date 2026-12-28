extends Node3D
## Armoury at the edge of the dock. Separate small set so the lobby needs no arena.
const Shapes = preload("res://art/shapes.gd")
const Soldier = preload("res://art/soldier.gd")
const Catalog = preload("res://game/catalog.gd")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const DEEP = Color("101e2b")
const METAL = Color("29495c")
const LIGHT = Color("537c84")
const CYAN = Color("55e4d500")
const AMBER = Color("ff763700")
const FORMATION := [Vector3(-1.11,.155,-.80),Vector3(1.03,.155,-1.03),Vector3(-1.97,.155,-1.63)]
var body: Node3D
var torso := MeshInstance3D.new()
var hat := MeshInstance3D.new()
var left := MeshInstance3D.new()
var right := MeshInstance3D.new()
var ring := MeshInstance3D.new()
var cache := {}
var clock := 0.0
var enter := 0.0
var squad_visible := false
var squad_models: Array[Node3D] = []

func _ready():
	_build_set()
	body = Node3D.new()
	add_child(body)
	body.add_child(torso)
	body.add_child(hat)
	body.add_child(left)
	body.add_child(right)
	body.position.y = .155
	left.position = Vector3(.185,.86,.046)
	right.position = Vector3(-.185,.86,-.046)
	add_child(ring)
	for slot in FORMATION:
		var model := Node3D.new()
		model.position = slot
		model.scale = Vector3.ONE*.88
		model.hide()
		add_child(model)
		for offset in [left.position,right.position,Vector3.ZERO,Vector3(0,1.477,.043)]:
			var part := MeshInstance3D.new()
			part.position = offset
			model.add_child(part)
		squad_models.append(model)
	get_viewport().size_changed.connect(_layout_squad)
	_layout_squad()
	for at in [Vector3(-1.6,2.4,-1.3), Vector3(1.4,1.52,-.9)]:
		var light := OmniLight3D.new()
		light.omni_range = 3.3
		light.light_energy = 2.8
		light.light_color = Color("6cfde1") if at.x < 0 else Color("ff8953")
		light.position = at
		add_child(light)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-19,-147,0)
	fill.light_color = Color("56e8ff")
	fill.light_energy = .64
	add_child(fill)

func _layout_squad() -> void:
	var extent := get_viewport().get_visible_rect().size
	if extent.y <= 0.0:
		return
	var compression := minf(1.0,extent.aspect()*9.0/16.0)
	for i in squad_models.size():
		squad_models[i].position.x = FORMATION[i].x*compression

func _build_set():
	var m := Shapes.new()
	# Armoured door and steel runways.
	m.box(Vector3(0,-.143,0),Vector3(25,.28,20),METAL)
	for i in range(-10,6):
		m.box(Vector3(i*.77,-.026,0),Vector3(.756,.052,14),Color("223948"))
	for i in range(-4,3):
		m.box(Vector3(0,.002,i*1.14),Vector3(19,.003,.012),DEEP)
	for side in [-1,1]:
		var x = 1.54*side
		m.box(Vector3(x,.003,0),Vector3(.159,.006,12),DEEP)
		m.box(Vector3(x,.007,0),Vector3(.019,.003,12),LIGHT)
		for j in 17:
			m.box(Vector3(x,.01,j*.5-5),Vector3(.117,.006,.02),LIGHT)
		m.box(Vector3(x*1.18,.007,0),Vector3(.056,.003,12),Color("a87a4d"))
	# Distant harbour structure.
	m.box(Vector3(0,2.27,-8),Vector3(24,7,.2),METAL)
	for i in range(-12,10):
		var h := 2.35+sin(i*4.21)*.89
		m.box(Vector3(i*.62,h*.5,-6.41),Vector3(.602,h,.72),DEEP)
		if i % 2:
			m.box(Vector3(i*.62,h+.28,-6.41),Vector3(.056,.67,.086),DEEP)
			m.box(Vector3(i*.62,h+.64,-6.41),Vector3(.063,.044,.086),AMBER)
		for j in 3:
			m.box(Vector3(i*.62-.17+j*.16,h-.16,-6.03),Vector3(.096,.044,.014),LIGHT)
	for i in range(-5,5):
		m.box(Vector3(0,i*.28,-3.3),Vector3(21,.032,.066),DEEP)
	for i in range(-9,6):
		m.box(Vector3(i*.56,.73,-3.3),Vector3(.04,1.46,.079),DEEP)
	m.box(Vector3(0,.52,-3.1),Vector3(22,.88,.4),METAL)
	m.box(Vector3(0,.93,-3.07),Vector3(22,.08,.54),DEEP)
	for i in 12:
		m.box(Vector3(i-7,.601,-2.868),Vector3(.921,.447,.087),DEEP,.039)
	m.box(Vector3(0,.793,-2.816),Vector3(4.4,.016,.027),Color("308a9d00"))
	for side in [-1,1]:
		var x := 1.77 * float(side)
		m.box(Vector3(x,1.66,-3),Vector3(.513,4.22,.75),DEEP,.081)
		m.box(Vector3(x,1.72,-2.612),Vector3(.305,3.54,.12),METAL,.032)
		m.box(Vector3(x,1.796,-2.547),Vector3(.179,3.02,.08),DEEP)
		for j in 4:
			m.box(Vector3(x,.892+j*.56,-2.477),Vector3(.031,.445,.012),CYAN)
		m.beam(Vector3(x,2.031,-2.994),Vector3(x*.4,3.203,-2.994),.247,.354,DEEP)
		m.box(Vector3(x*2.7,1.822,-3.14),Vector3(5.841,4.542,.7),DEEP)
		for i in 6:
			m.box(Vector3(x*1.26,1+i*.206,-2.735),Vector3(.48,.111,.117),METAL)
		for i in 3:
			m.tube(Vector3(x*1.05+i*.148*side,.0,-2.44),Vector3(x*1.05+i*.148*side,3.96,-2.44),.068,METAL)
		Shapes.glow(self,Vector3(x,1.931,-2.44),Vector2(.58,6),Color("24dade65"),true)
		Shapes.glow(self,Vector3(x*.37,2.12,-4.43),Vector2(7.5,6),Color("2a869e80"),true)
	m.box(Vector3(0,3.442,-3),Vector3(12,1.107,.764),DEEP)
	m.box(Vector3(0,2.917,-2.63),Vector3(3.203,.082,.043),METAL)
	for j in 3:
		m.box(Vector3((j-1)*.84,2.913,-2.593),Vector3(.761,.023,.042),CYAN)
	Shapes.glow(self,Vector3(0,2.89,-2.58),Vector2(5.74,.65),Color("67fff747"),true)
	# Equipment at the edges.
	for pose in [Vector3(-1.98,.17,-1.43), Vector3(-1.81,-.13,-1.47), Vector3(-2.01,-.35,-.3), Vector3(1.94,.27,-1.04)]:
		var h := .33 if pose.y == .17 else 0.0
		m.transform = Transform3D(Basis(Y,pose.y),Vector3(pose.x,h,pose.z))
		m.box(Vector3(0,.266,0),Vector3(.973,.53,.694),METAL,.068,Basis.IDENTITY,.061)
		m.box(Vector3(0,.436,0),Vector3(.985,.112,.716),DEEP,.061)
		for s in [-1,1]:
			m.box(Vector3(.335*s,.267,0),Vector3(.068,.567,.731),DEEP,.017)
			m.box(Vector3(.335*s,.391,.375),Vector3(.083,.138,.052),LIGHT,.013)
		m.box(Vector3(0,.224,.348),Vector3(.339,.103,.015),DEEP)
		m.box(Vector3(0,.224,.36),Vector3(.219,.025,.014),AMBER)
	m.transform = Transform3D.IDENTITY
	for side in [-1,1]:
		var x := float(side)*1.356
		m.box(Vector3(x,.13,-.748),Vector3(.145,.26,.145),DEEP,.022)
		m.box(Vector3(x,.203,-.748),Vector3(.15,.059,.15),AMBER,.021)
		Shapes.glow(self,Vector3(x,.196,-.66),Vector2(.78,.78),Color("ff7220aa"),true)
		Shapes.glow(self,Vector3(x,.016,-.513),Vector2(.63,2.27),Color("fb732973"))
	# Circular deployment pad.
	m.tube(Vector3(0,.01,0),Vector3(0,.097,0),1.248,DEEP,48,1.188)
	m.tube(Vector3(0,.097,0),Vector3(0,.142,0),1.136,METAL,48,1.111)
	m.tube(Vector3(0,.142,0),Vector3(0,.154,0),1.022,Color("263743"),48)
	m.arc(Vector3(0,.144,0),1.104,.011,LIGHT)
	m.arc(Vector3(0,.156,0),.912,.013,LIGHT)
	for i in 64:
		var angle := TAU*i/64
		m.box(Basis(Y,angle)*Vector3(0,.158,.961),Vector3(.016,.006,.067 if i%4==0 else .03),LIGHT,0,Basis(Y,angle))
	m.place(self)
	Shapes.glow(self,Vector3(0,.12,0),Vector2(4.15,3.3),Color("2feedd50"))

func _meshes(cls: int, skin: int) -> Array:
	var key := Vector2i(cls,skin)
	if cache.has(key):
		return cache[key]
	var accent := Catalog.skin_color(cls,skin)
	var r := Shapes.new()
	for i in 8:
		r.arc(Vector3(0,.098,0),1.177,.032,Color(accent,0.0),TAU*i/8+.07,TAU*(i+1)/8-.07,8)
	var meshes := [Soldier.leg(1,accent), Soldier.leg(-1,accent), Soldier.torso(cls,accent,true), Soldier.helmet(accent,cls), r.mesh()]
	cache[key] = meshes
	return meshes


func select(cls: int, skin: int, squad: Array[Dictionary] = []):
	var meshes := _meshes(cls,skin)
	left.mesh = meshes[0]
	right.mesh = meshes[1]
	torso.mesh = meshes[2]
	hat.mesh = meshes[3]
	ring.mesh = meshes[4]
	squad_visible = not squad.is_empty()
	for i in squad_models.size():
		var model := squad_models[i]
		model.visible = i < squad.size()
		if model.visible:
			var parts := _meshes(squad[i].cls,squad[i].skin)
			for j in 4:
				var part: MeshInstance3D = model.get_child(j)
				part.mesh = parts[j]
	enter = 1.0

func _process(dt):
	if not visible:
		return
	clock += dt
	enter = maxf(0,enter-dt*3)
	var breathing := sin(clock*2.18)*.012
	body.rotation.y = -.136+sin(clock*.665)*.069-.28*enter*enter
	torso.position.y = breathing
	hat.position = Vector3(0,1.477+breathing,.043)
	hat.rotation.y = -.149+sin(clock*1.11)*.19
	hat.rotation.x = .032+cos(clock*1.78)*.036
	ring.rotation.y = clock*.14
	for i in squad_models.size():
		var model := squad_models[i]
		if model.visible:
			model.rotation.y = .12*sin(clock*.7+i)-signf(model.position.x)*.16
