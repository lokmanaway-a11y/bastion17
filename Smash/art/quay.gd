extends Node3D
## Décor du bastion, aligné sur le même plan que les collisions et la mini-carte.
const Arena = preload("res://game/arena.gd")
const Shapes = preload("res://art/shapes.gd")
const Details = preload("res://art/sector_details.gd")
const SectorProps = preload("res://art/sector_props.gd")
const Blizzard = preload("res://art/blizzard.gd")
const Exterior = preload("res://art/exterior.gd")
const Exploration = preload("res://art/exploration.gd")
const EconomyStations = preload("res://art/economy_stations.gd")
const FLOOR = preload("res://art/concrete.gdshader")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const DEEP := Color("121d24")
const DARK := Color("26313a")
const METAL := Color("485965")
const LIGHT := Color("788791")
const CHALK := Color("98afb0")
const CYAN := Color("65c6b600")
const ORANGE := Color("f6ae6500")
const RED := Color("fa564500")
const YELLOW := Color("b18b52")
const GREEN := Color("518070")
const HULL := Color("934a37")
const WALL_BASES := [Color("353f49"), Color("314544"), Color("556c7d"), Color("534941"), Color("493c37"),
	Color("503b2c"), Color("514438"), Color("25464a"), Color("384739")]
const WALL_CAPS := [Color("536773"), Color("456359"), Color("738c9e"), Color("766456"), Color("6b5550"),
	Color("9c7450"), Color("8b7154"), Color("5e9694"), Color("627a55")]
const WALL_HEIGHTS := [1.32, 1.49, 1.39, 1.88, 1.41, 1.6, 1.82, 1.62, 1.95]

const TRAIN_ASSEMBLY := -1

var doors := {}
var armory: Node3D
var weapon_vendors: Array[Node3D] = []
var _economy: Node3D

func _ready() -> void:
	_floor()
	Exploration.build(self)
	armory = Exploration.build_armory(self)
	weapon_vendors.append(Node3D.new())
	add_child(weapon_vendors[0])
	for sector in range(1, Arena.WEAPON_SITES.size()):
		weapon_vendors.append(Exploration.build_weapon_chest(self, sector))
	_economy = EconomyStations.new()
	add_child(_economy)
	Exterior.build(self)
	_perimeter()
	Details.build(self)
	for i in range(1, Arena.ROOMS.size()):
		var room: Dictionary = Arena.ROOMS[i]
		var at: Vector2 = room.sign
		Details.stencil(self, at, room.short, room.tint.darkened(.05), .017)
		for side in [-1, 1]:
			var bar := Shapes.new()
			var y := 0.62 if i != 4 else .61
			bar.box(Vector3(at.x, .031, at.y + y * side), Vector3(3.2, .019, .042), room.tint.darkened(.29))
			bar.place(self, false)
	for prop in Arena.PROPS:
		_prop(prop.kind, prop.rect)
	for door in Arena.DOORS:
		_door(door)
	for index in Arena.LINKS.size():
		_link(Arena.LINKS[index],Arena.DOORS.size()+index+1)
	_link({"rect": Arena.TRAIN_GATE, "rooms": [Arena.BUNKER, Arena.TRAIN_HANGAR]}, TRAIN_ASSEMBLY)
	for spawn in Arena.SPAWNS:
		_drain(spawn.pos, spawn.room)
	Blizzard.build(self, Arena.ROOMS[2].cells)

func _floor() -> void:
	_floor_tile(Rect2(-67, -54, 134, 108), -0.29, -1)
	for index in Arena.ROOMS.size():
		var material := ShaderMaterial.new()
		material.shader = FLOOR
		material.set_shader_parameter("sector", index)
		for cell: Rect2 in Arena.ROOMS[index].cells:
			_floor_tile(cell, 0.0, index, material)

func _floor_tile(rect: Rect2, height: float, sector: int, material: ShaderMaterial = null) -> void:
	if material == null:
		material = ShaderMaterial.new()
		material.shader = FLOOR
		material.set_shader_parameter("sector", sector)
	var tile := MeshInstance3D.new()
	var surface := PlaneMesh.new()
	surface.size = rect.size
	surface.material = material
	tile.mesh = surface
	tile.position = Vector3(rect.get_center().x, height, rect.get_center().y)
	tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tile)

func _perimeter() -> void:
	for i in Arena.WALL_GROUPS.size():
		var group := Shapes.new()
		var base: Color = WALL_BASES[i]
		var cap: Color = WALL_CAPS[i]
		for rect: Rect2 in Arena.WALL_GROUPS[i]:
			var axis := 0.0 if rect.size.x > rect.size.y else PI * .5
			var at := rect.get_center()
			var length := maxf(rect.size.x, rect.size.y)
			group.transform = Transform3D(Basis(Y, axis), Vector3(at.x, 0, at.y))
			_wall(group, length, i, base, cap)
		group.place(self)

func _wall(group: Shapes, length: float, i: int, base: Color, cap: Color) -> void:
	var height: float = WALL_HEIGHTS[i]
	group.box(Vector3(0, .13, 0), Vector3(length, .67, 1), DEEP, .05)
	group.box(Vector3(0, height * .48, 0), Vector3(length, height, .93), base, .041)
	group.box(Vector3(0, height, 0), Vector3(length, .132, .99), cap, .052)
	var n := maxi(1, roundi(length / 2.64))
	for j in n:
		var x := (j + .5 - n * .5) * length / n
		var stain := base.darkened(.20 + .095 * (j % 3))
		for s in [-1, 1]:
			group.box(Vector3(x, .41 + (j % 5) * .112, s * .47),
				Vector3(length / n * (.53 + .1 * (j % 3)), .16 + .14 * (j % 4), .022), stain, .052)
		if i == 2:
			group.box(Vector3(x, height + .075 + .021 * (j % 4), .02 * (j % 3)),
				Vector3(length / n * .91, .062 + .055 * (j % 3), .66 + .11 * (j % 2)),
				Color("a4bacd").darkened(.10 * (j % 2)), .133, Basis.IDENTITY, .018)
		elif i == 3:
			var rise := .24 if j % 4 == 1 else .09
			group.box(Vector3(x, height + rise * .29, 0),
				Vector3(length / n * .68, rise, .84), base.lightened(.11), .084)
			group.box(Vector3(x, height * .82, 0), Vector3(.19, height * .48, .98), cap, .038)
			if j % 3 == 2:
				group.box(Vector3(x, 2.34, 0), Vector3(.31, .87, .43), DARK, .05)
		else:
			group.box(Vector3(x, height * .52, 0), Vector3(.19, height * 1.04, .98), cap, .043)
			if (j + i) % 3 == 1:
				var tint := CYAN if i == 1 else ORANGE if i == 4 else YELLOW
				group.box(Vector3(x, height + .095, 0), Vector3(.26, .086, .56), DEEP, .031)
				group.box(Vector3(x, height + .143, 0), Vector3(.143, .025, .32), tint, .03)

func _drain(pos: Vector2, room: int) -> void:
	var grate := Shapes.new()
	var height := Arena.ground_height(pos)
	grate.transform.origin = Vector3(pos.x, height, pos.y)
	grate.box(Vector3(0, .028, 0), Vector3(1.34, .052, 1.18), DARK, .12)
	grate.box(Vector3(0, .059, 0), Vector3(1.17, .02, .94), Color("36242c"))
	for j in 7:
		grate.box(Vector3(-.50 + j * .169, .071, .013), Vector3(.055, .029, .939), METAL)
	for side in [-1, 1]:
		grate.box(Vector3(.608 * side, .069, 0), Vector3(.039, .035, .52), RED)
	grate.place(self, false)
	var glow := Color("f36c4565") if room != 2 else Color("ee644747")
	Shapes.glow(self, Vector3(pos.x, height + .087, pos.y), Vector2(2.94, 2.22), glow)

func _prop(kind:String,rect:Rect2):
	var m := Shapes.new()
	var at := rect.get_center()
	var x := rect.size.x
	var z := rect.size.y
	var yaw := 0.0
	var long_on_z := kind in ["truck", "snowcat", "wagon"]
	if (x < z and not long_on_z) or (x > z and long_on_z):
		yaw = -PI*.5
		x = rect.size.y
		z = rect.size.x
	if Exterior.obstacle(self, kind, rect, yaw, Vector2(x, z)):
		return
	m.transform = Transform3D(Basis(Y,yaw),Vector3(at.x,0,at.y))
	# Contrast line at contact with the ground.
	m.box(Vector3(0,.026,0),Vector3(x+.243,.024,z+.243),Color("223440"),.187)
	match kind:
		"cargo", "frozen_cargo":
			var paint := HULL if at.y < 0 else Color("367c8d")
			if at.x < -18:
				paint = Color("987445")
			if kind == "frozen_cargo":
				paint = Color("566b7a")
			m.box(Vector3(0,.831,0),Vector3(x,1.665,z),paint,.071)
			for i in 16:
				var p := (i-7.5)*x/17
				m.box(Vector3(p,.865,0),Vector3(.143,1.644,z+.087),paint.darkened(.19))
			for s in [-1,1]:
				m.box(Vector3(0,1.675,(z*.5-.073)*s),Vector3(x,.152,.126),paint.lightened(.13))
				m.box(Vector3((x*.5-.046)*s,.864,0),Vector3(.139,1.691,z+.056),paint.darkened(.25))
				for side in [-1,1]:
					m.box(Vector3((x*.5-.069)*s,.856,(z*.5-.058)*side),Vector3(.141,1.729,.201),DARK)
					m.box(Vector3((x*.5-.069)*s,1.755,(z*.5-.058)*side),Vector3(.127,.071,.172),YELLOW)
			m.box(Vector3(-x*.284,1.704,.43),Vector3(1.37,.042,.513),paint.darkened(.41))
			for i in 4:
				m.box(Vector3(-x*.284-.437+i*.294,1.73,.43),Vector3(.142,.017,.32),CHALK,0,Basis(Y,.34))
			m.box(Vector3(x*.386,1.173,z*.5+.054),Vector3(.89,.416,.017),CHALK)
			m.box(Vector3(x*.386,1.168,z*.5+.071),Vector3(.657,.098,.021),DARK)
			if kind == "frozen_cargo":
				m.box(Vector3(-x*.10,1.751,0),Vector3(x*.81,.18,z*.87),Color("8ca5b7"),.23,Basis.IDENTITY,.077)
				m.box(Vector3(-x*.37,1.83,-z*.11),Vector3(x*.24,.18,z*.75),Color("b1c8d6"),.24,Basis.IDENTITY,.081)
				for i in 6:
					var p := -x*.457 + i*x*.105
					var top := Vector3(p, 1.755, z*.458)
					m.tube(top, top - Y*(.236+.073*(i%3)), .071, Color("9cb5c5"), 6, .008)
		"crate":
			m.box(Vector3(0,.65,0),Vector3(x,1.3,z),Color("966543"),.057)
			m.box(Vector3(0,1.31,0),Vector3(x*.88,.04,z*.88),Color("6b492f"))
			m.beam(Vector3(-x*.423,1.39,z*.423),Vector3(x*.423,1.39,-z*.423),.135,.121,Color("d79f59"))
			for s in [-1,1]:
				m.box(Vector3(s*x*.418,.71,0),Vector3(.114,1.442,z+.027),Color("c08954"))
				m.box(Vector3(0,.72,s*z*.415),Vector3(x+.04,1.441,.127),Color("be8045"))
				m.box(Vector3(x*.28*s,.719,0),Vector3(.061,1.446,z+.051),DARK)
		"barrel":
			for p in [Vector3(-.377,0,.382),Vector3(.378,0,.38),Vector3(-.371,0,-.377),Vector3(.367,0,-.375)]:
				m.tube(p,p+Y*1.013,.366,HULL,12)
				for h in [.13,.817,1.021]:
					m.tube(p+Y*h,p+Y*(h+.044),.381,DARK,12)
				m.tube(p+Y*1.077,p+Y*1.095,.297,HULL,12)
				m.tube(p+Vector3(.135,1.095,.134),p+Vector3(.135,1.14,.134),.079,DARK)
				m.tube(p+Y*.35,p+Y*.571,.373,Color("d2c399"),12)
		"barrier":
			m.box(Vector3(0,.237,0),Vector3(x,.44,z),LIGHT,.084)
			m.box(Vector3(0,.791,0),Vector3(x,.726,z*.717),METAL,.078)
			m.box(Vector3(0,1.138,0),Vector3(x,.112,z*.719),DARK)
			for j in int(x/.47):
				m.box(Vector3(-x*.5+.297+j*.47,1.211,0),Vector3(.232,.044,z*.715),YELLOW,0,Basis(Y,.344))
			for s in [-1,1]:
				m.box(Vector3((x*.5-.16)*s,1.318,0),Vector3(.204,.28,.21),DARK)
				m.box(Vector3((x*.5-.16)*s,1.484,0),Vector3(.149,.15,.165),ORANGE)
		"truck":
			m.box(Vector3(0,.772,0),Vector3(x-.37,.798,z-.25),DARK,.103)
			for s in [-1,1]:
				for i in [-1,1]:
					var wheel := Vector3((x*.5-.391)*s,.558,z*.32*i)
					m.tube(wheel,wheel+X*.391*s,.55,DEEP,12)
					m.tube(wheel+X*.411*s,wheel+X*.44*s,.31,METAL)
				m.box(Vector3(x*.42*s,1.183,0),Vector3(.392,.316,z-.196),GREEN,.056)
				m.box(Vector3(x*.332*s,1.063,-z*.5),Vector3(.407,.219,.164),ORANGE,.031)
				m.box(Vector3(x*.332*s,1.063,z*.5),Vector3(.403,.243,.16),RED)
			m.box(Vector3(0,1.233,-z*.305),Vector3(x*.804,.543,z*.369),GREEN,.168)
			m.box(Vector3(0,1.628,-z*.117),Vector3(x*.823,.771,z*.292),DEEP,.139)
			m.box(Vector3(0,1.81,-z*.258),Vector3(x*.636,.375,.182),Color("37727a"),.011,Basis(X,.35))
			m.box(Vector3(0,2.073,-z*.098),Vector3(x*.856,.195,z*.264),GREEN,.074,Basis.IDENTITY,.042)
			m.box(Vector3(0,1.374,z*.276),Vector3(x*.736,1.038,z*.412),Color("7d8969"),.2,Basis.IDENTITY,.139)
			for i in 3:
				m.box(Vector3(0,1.417,z*(.132+.144*i)),Vector3(x*.752,1.014,.099),DARK,.041,Basis.IDENTITY,.034)
		"generator":
			m.box(Vector3(0,.181,0),Vector3(x,.337,z),DEEP,.114)
			m.box(Vector3(0,.82,0),Vector3(x-.17,1.382,z-.17),Color("bb7941"),.137)
			for s in [-1,1]:
				m.box(Vector3(0,.878,z*.456*s),Vector3(x*.724,.784,.074),DARK,.042)
				for j in 4:
					m.box(Vector3(0,.633+j*.154,z*.476*s),Vector3(x*.638,.044,.061),METAL)
				var pivot := Vector3(x*.211*s,1.49,0)
				var radius := minf(x*.178,z*.351)
				m.tube(pivot,pivot+Y*.123,radius,DARK,16)
				m.tube(pivot,pivot+Y*.168,radius*.23,LIGHT)
				for j in 3:
					m.box(pivot+Y*.132,Vector3(radius*.203,.044,radius*1.742),METAL,0,Basis(Y,j*PI/3))
			m.box(Vector3(0,1.556,0),Vector3(.128,.134,z*.8),DARK)
			m.box(Vector3(0,1.643,0),Vector3(.059,.034,z*.618),CYAN)
		_:
			SectorProps.build(m, kind, x, z, at)
	m.place(self)

func _door(door: Dictionary) -> void:
	var at: Vector2 = door.rect.get_center()
	var normal: Vector2 = door.entry
	var axis := 0.0 if normal.x == 0 else PI * .5
	var tint: Color = Arena.ROOMS[door.id].tint
	var frame := Shapes.new()
	frame.transform = Transform3D(Basis(Y, axis), Vector3(at.x, 0, at.y))
	for side in [-1, 1]:
		var post := Vector3(3.23 * side, 1.18, 0)
		frame.box(post, Vector3(.50, 2.34, .99), DEEP, .061)
		frame.box(post + Y * .57, Vector3(.51, .28, 1.02), tint.darkened(.17), .053)
		frame.box(post + Y * .92, Vector3(.53, .13, 1.06), METAL, .039)
		frame.box(post - Y * .89, Vector3(.55, .25, 1.03), METAL, .069)
		frame.box(post + Y * 1.21, Vector3(.57, .103, 1.15), DEEP, .054)
	frame.box(Vector3(0, 2.31, 0), Vector3(6.91, .23, .62), DEEP, .079)
	frame.box(Vector3(0, 2.443, 0), Vector3(2.83, .067, .41), tint.darkened(.12), .062)
	frame.place(self)

	var rail := Shapes.new()
	rail.transform = frame.transform
	for side in [-1, 1]:
		for i in 11:
			rail.box(Vector3((i - 5) * .482, .027, 1.04 * side),
				Vector3(.188, .018, .59), tint.darkened(.20), 0.0, Basis(Y, .52))
		rail.box(Vector3(0, .022, 1.43 * side), Vector3(5.85, .019, .051), METAL)
	rail.place(self, false)

	var board_at := at - normal * (3.15 if normal.x != 0.0 else 3.09)
	var board := Shapes.new()
	board.box(Vector3(board_at.x, .027, board_at.y), Vector3(5.86, .048, 1.07), DEEP, .26)
	for side in [-1, 1]:
		board.box(Vector3(board_at.x, .056, board_at.y + .405 * side),
			Vector3(5.19, .026, .035), tint.darkened(.22), .012)
	board.place(self, false)
	Details.stencil(self, board_at, "%02d   %s" % [door.id, Arena.ROOMS[door.id].short], tint, .0105, .091)

	var screen := Shapes.new()
	screen.transform.basis = frame.transform.basis
	screen.box(Vector3(0, .933, 0), Vector3(5.98, 1.863, .70), DARK, .032)
	for i in 7:
		var py := .18 + .247 * i
		var steel := Color("574d48") if i in [1, 5] else METAL.darkened(.21)
		screen.box(Vector3(0, py, 0), Vector3(5.80, .16, .82), steel, .024)
	for i in 12:
		screen.box(Vector3((i - 5.5) * .48, 1.891, 0), Vector3(.202, .039, .70), tint,
			0.0, Basis(Y, .435))
	for side in [-1, 1]:
		screen.box(Vector3(.115 * side, .94, 0), Vector3(.172, 1.864, .917), DEEP)
		screen.box(Vector3(.115 * side, .94, 0), Vector3(.05, 1.505, .924), ORANGE)
	var panel := screen.place(self)
	panel.position = frame.transform.origin

	var locked := Shapes.new()
	var unlocked := Shapes.new()
	locked.transform = frame.transform
	unlocked.transform = frame.transform
	for side in [-1, 1]:
		var light_at := Vector3(3.23 * side, 2.46, 0)
		locked.box(light_at, Vector3(.36, .081, .79), ORANGE, .056)
		unlocked.box(light_at, Vector3(.36, .081, .79), CYAN, .056)
	var closed_lamps := locked.place(self, false)
	var open_lamps := unlocked.place(self, false)
	for side in [-1, 1]:
		var glow_at := frame.transform * Vector3(3.23 * side, 2.51, 0)
		Shapes.glow(closed_lamps, glow_at, Vector2.ONE * 3.24, Color("f29a4e85"))
		Shapes.glow(open_lamps, glow_at, Vector2.ONE * 3.24, Color("66d7c68c"))
	open_lamps.hide()
	doors[door.id] = {"panel": panel, "closed": closed_lamps, "open": open_lamps, "rooms": [door.id]}

func _link(link: Dictionary, id: int) -> void:
	var rect: Rect2 = link.rect
	var center := rect.get_center()
	var width := maxf(rect.size.x,rect.size.y)
	var axis := 0.0 if rect.size.x > rect.size.y else PI*.5
	var at := Vector3(center.x,0,center.y)
	var frame := Shapes.new()
	frame.transform = Transform3D(Basis(Y,axis),at)
	var closed := Shapes.new()
	var opened := Shapes.new()
	closed.transform = frame.transform
	opened.transform = frame.transform
	for side in [-1,1]:
		var post := Vector3(side*(width*.5+.20),1.15,0)
		frame.box(post,Vector3(.43,2.30,.98),DEEP,.051)
		frame.box(post+Y*.88,Vector3(.46,.22,1.02),METAL,.043)
		closed.box(post+Y*1.04,Vector3(.31,.09,.78),ORANGE,.025)
		opened.box(post+Y*1.04,Vector3(.31,.09,.78),CYAN,.025)
		for i in roundi(width/.55):
			var x := (i+.5-roundi(width/.55)*.5)*.49
			frame.box(Vector3(x,.027,side*.87),Vector3(.23,.024,.32),YELLOW,0.0,Basis(Y,.52))
	frame.box(Vector3(0,2.24,0),Vector3(width+.83,.24,.68),METAL,.042)
	frame.place(self)
	var shutter := Shapes.new()
	shutter.transform.basis = frame.transform.basis
	shutter.box(Vector3(0,.92,0),Vector3(width,1.84,.81),DARK,.027)
	for i in 6:
		shutter.box(Vector3(0,.19+i*.29,0),Vector3(width-.16,.19,.91),METAL.darkened(.16),.026)
	shutter.box(Vector3(0,.69,0),Vector3(width-.14,.13,.94),YELLOW,.019)
	var panel := shutter.place(self)
	panel.position = at
	doors[id] = {"panel": panel, "closed": closed.place(self,false), "open": opened.place(self,false), "rooms": link.rooms}

func set_open(opened: Array, dt: float, train_gate_open := false) -> void:
	for id in doors:
		var assembly: Dictionary = doors[id]
		var panel: Node3D = assembly.panel
		var active := train_gate_open
		if id != TRAIN_ASSEMBLY:
			active = id in opened if id <= Arena.DOORS.size() else Arena.link_is_open(assembly,opened)
		panel.position.y = move_toward(panel.position.y, -2.14, dt * 5.5) if active else 0.0
		panel.visible = panel.position.y > -2.0
		assembly.closed.visible = not active
		assembly.open.visible = active

func set_economy(state: Dictionary, dt: float, sight = null, player_id := 0) -> void:
	_economy.render(state, dt, sight)
	var p: Dictionary = state.players.get(player_id, {})
	var annexes: Dictionary = p.get("weapon_annexes", {})
	for sector in range(1, weapon_vendors.size()):
		if weapon_vendors[sector].visible:
			var case: Node3D = weapon_vendors[sector].get_node("Case")
			case.open_amount(move_toward(case.amount, 1.0 if annexes.has(sector) else 0.0, dt * 4.0))
