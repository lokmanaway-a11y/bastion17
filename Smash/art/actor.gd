extends Node3D
## Lightweight articulated rigs. Instances share their rigid meshes.
const Shapes = preload("res://art/shapes.gd")
const Soldier = preload("res://art/soldier.gd")
const Bestiary = preload("res://art/bestiary.gd")
const SoldierMotion = preload("res://art/soldier_motion.gd")
const Creature = preload("res://art/creature.gd")
const Folklore = preload("res://art/folklore.gd")
const Arena = preload("res://game/arena.gd")
const COSMIC_SHADER = preload("res://art/cosmic.gdshader")
const Catalog = preload("res://game/catalog.gd")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const DARK = Color("1e2130")
const LIGHT = Color("97b58a")
const EYE = Color("ff462c00")
const CLAW = Color("ecce9e")
const SKIN = Color("84b385")
const BONE = Color("dbcb9c")
const MAX_SNAPSHOT_BLEND := 0.10
static var cache := {}
static var weapon_cache := {}
static var weapon_poses := {}
static var weapon_finishes := {}
static var flash: StandardMaterial3D
var torso: MeshInstance3D
var hat: MeshInstance3D
var legs := []
var model := Node3D.new()
var kind := ""
var cls := 0
var skin := 0
var phase := 0.0
var kick := 0.0
var stride := 0.0
var weapon_stage := -1
var muzzle := 1.37
var root_pos := Vector2.ZERO
var hit := false
var size_factor := 1.0
var weapon: MeshInstance3D
var particles: Node3D
var weapon_finish := 0
var rolling := false
var down_pose := 0.0
var folklore: Folklore
var creature: Creature
var bestiary: Bestiary
var motion: SoldierMotion
var _speed := 0.0
var _snapshot_time := -1.0
var _snapshot_start := Vector2.ZERO
var _snapshot_target := Vector2.ZERO
var _snapshot_elapsed := 0.0
var _snapshot_duration := 0.0

func setup(key:String, data:Dictionary, entity_id := 0):
	kind = key
	cls = data.get("cls",0)
	skin = Catalog.skin_id(cls,data.get("skin",0))
	root_pos = data.pos
	position = Vector3(root_pos.x,Arena.ground_height(root_pos),root_pos.y)
	phase = float(get_instance_id()%37)*.49
	add_child(model)
	if kind in ["zombie", "runner", "dog", "raclure", "big_brother"]:
		bestiary = Bestiary.new()
		model.add_child(bestiary)
		bestiary.build(kind, data.get("variant", ""), entity_id)
		var radius: float = data.get("radius", .47)
		Shapes.glow(self, Vector3(0, .086, 0), Vector2.ONE * (1.05 + 1.55 * radius), Color("f63b323b"))
		return
	if kind in ["draugr", "white_lady", "little_lady"]:
		folklore = Folklore.new()
		model.add_child(folklore)
		folklore.build(kind)
		folklore.scale = Vector3.ONE * data.get("scale", folklore.scale.x)
		var radius: float = data.get("radius", .47)
		var color := Color("8ccddd45") if kind != "draugr" else Color("b3907035")
		Shapes.glow(self, Vector3.UP * .086, Vector2.ONE * (1.05 + 1.55 * radius), color)
		return
	if kind in ["wendigo", "symbiote"]:
		creature = Creature.new()
		model.add_child(creature)
		creature.build(kind)
		if kind == "symbiote":
			var radius: float = data.get("radius",.65)
			Shapes.glow(self,Vector3(0,.086,0),Vector2.ONE*(1.15+1.67*radius),Color("f63b323b"))
		return
	torso = MeshInstance3D.new()
	hat = MeshInstance3D.new()
	var id := _body_key(kind,cls,skin)
	size_factor = 1.88 if kind=="boss" else (.88 if kind=="runner" else 1.0)
	var hero := kind=="soldier"
	var elite := kind=="elite"
	_cache_body(kind,cls,skin)
	model.scale = Vector3.ONE*size_factor
	torso.mesh = cache[id][0]
	hat.mesh = cache[id][1]
	model.add_child(torso)
	model.add_child(hat)
	if hero or elite:
		weapon = MeshInstance3D.new()
		if elite:
			weapon.mesh = weapon_cache[id]
		weapon.position = Vector3(-.157,1.4,.372)
		weapon.rotation.y = .13
		torso.add_child(weapon)
	for j in range(2,cache[id].size()):
		var part := MeshInstance3D.new()
		part.mesh = cache[id][j]
		model.add_child(part)
		legs.append(part)
	Shapes.glow(self,Vector3(0,.121,0),Vector2(1.48,1.48)*size_factor,Color("ff250f55") if not hero else Color("4ff8e96b"))
	if hero or elite:
		motion = SoldierMotion.new()
		model.add_child(motion)
		motion.setup()
	if hero:
		_update_weapon_stage(data.get("weapon_stage",Catalog.FINAL_WEAPON_STAGE))
		var m := Shapes.new()
		var tint := Color(Catalog.skin_color(cls,skin),0)
		m.arc(Vector3(0,.117,0),.837,.052,tint,.0,TAU,36)
		m.arc(Vector3(0,.119,0),.931,.079,tint,PI*.435,PI*.565,7)
		m.place(self,false)
	elif not elite:
		Shapes.glow(hat,Vector3(0,.212,.367),Vector2(.996,.54),Color("ff2f0e88"),true)
	if flash==null:
		flash = StandardMaterial3D.new()
		flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		flash.albedo_color = Color("ffe6cd")

func track(data: Dictionary, dt: float, t: float, local: bool, networked: bool) -> void:
	var pos: Vector2 = data.pos
	var last := root_pos
	if networked:
		root_pos = _network_position(pos, dt, t)
	else:
		var blend := 1.0 if pos.distance_squared_to(root_pos) > 4.0 else 1.0-exp(-dt*(41.0 if local else 24.0))
		root_pos = root_pos.lerp(pos, blend)
	position = Vector3(root_pos.x,Arena.ground_height(root_pos),root_pos.y)
	var aim: Vector2 = data.aim
	if aim.length_squared()>.01:
		var yaw := atan2(aim.x,aim.y)
		rotation.y = yaw if local else lerp_angle(rotation.y,yaw,minf(1,dt*22))
	var distance := last.distance_to(root_pos)
	_speed = distance / dt if dt > 0.0 and distance < 2.0 else 0.0

func _network_position(pos: Vector2, dt: float, t: float) -> Vector2:
	if _snapshot_time < 0.0:
		_snapshot_time = t
		_snapshot_target = pos
		return pos
	if t > _snapshot_time:
		var interval := t - _snapshot_time
		_snapshot_start = root_pos
		# Fast travel and respawns should not sweep the camera across the map.
		_snapshot_duration = 0.0 if pos.distance_to(_snapshot_target) > maxf(2.0,interval * 18.0) else minf(interval, MAX_SNAPSHOT_BLEND)
		_snapshot_target = pos
		_snapshot_time = t
		_snapshot_elapsed = 0.0
	if _snapshot_duration == 0.0:
		return _snapshot_target
	_snapshot_elapsed += dt
	return _snapshot_start.lerp(_snapshot_target, minf(_snapshot_elapsed / _snapshot_duration, 1.0))

func pose(data:Dictionary,dt:float,t:float,target_position := Vector3.INF):
	var speed := _speed
	stride = lerpf(stride,clampf(speed*.39,0,1),minf(dt*14,1))
	phase += dt*(7.4+speed*1.666)/size_factor
	if bestiary:
		bestiary.pose(data, speed, dt, target_position)
		return
	if folklore:
		folklore.pose(data, stride, phase, t)
		return
	if creature:
		creature.pose(data,stride,phase,t,dt)
		return
	kick = move_toward(kick,0,dt*10)
	var bob := absf(cos(phase))*.063*stride + sin(t*2.7)*.014
	var hero := kind=="soldier"
	var grounded: bool = data.hp <= 0 or data.get("life", "") == "down"
	var roll_left: float = data.get("roll_time",0.0)
	if hero and roll_left > 0 and not grounded:
		rolling = true
		var roll_dir:Vector2 = data.get("roll_dir",data.aim)
		var progress := 1.0-clampf(roll_left/.38,0,1)
		var tuck := sin(PI*progress)
		var turn := Basis(Y,atan2(roll_dir.x,roll_dir.y)-rotation.y)
		var spin := turn * Basis(X,TAU*progress) * turn.inverse()
		model.basis = spin * Basis.from_scale(Vector3(1,1-.26*tuck,1))
		var pivot := Vector3.UP*.89
		model.position = pivot-model.basis*pivot+Vector3.UP*.11*tuck
	else:
		if rolling:
			model.transform = Transform3D.IDENTITY
			rolling = false
		down_pose = move_toward(down_pose, float(grounded), dt * (2.9 if grounded else 4.1))
		var fall := smoothstep(.16, 1.0, down_pose)
		var buckle := sin(PI * down_pose)
		model.rotation = Vector3(fall * 1.37, 0, -.24 * buckle + .17 * fall)
		model.position.y = .24 * fall - .12 * buckle
		model.position.z = .13 * fall
	for j in legs.size():
		var leg := legs[j] as MeshInstance3D
		var s := -1.0 if j%2==0 else 1.0
		var swing := sin(phase)*s*(1 if j<2 else -1)*stride
		leg.rotation.x = swing*.52
		leg.position = Vector3(s*.171,.854,0)
	torso.position = Vector3(0,bob,-.091*kick)
	torso.rotation = Vector3(-.065*kick, 0, 0)
	hat.position = Vector3(0,bob+1.477,.084)
	hat.rotation.y = sin(t*3)*.035
	if hero:
		var sidearm: bool = data.get("down_sidearm",false)
		_update_weapon_stage(0 if sidearm else data.get("weapon_stage",Catalog.FINAL_WEAPON_STAGE))
		var gilded: bool = data.get("gold",false) and weapon_stage == Catalog.FINAL_WEAPON_STAGE
		_update_weapon_finish(gilded,not sidearm and data.get("cosmic",false),t)
		var reload: float = data.sidearm_reload if sidearm else data.reload
		if reload > 0.0:
			var spec := Catalog.weapon_spec(cls,weapon_stage)
			var duration: float = spec.reload*Catalog.RELOAD_FACTOR if sidearm else data.get("reload_time",spec.reload)
			var lower := sin(PI*clampf(reload/duration,0,1))
			torso.rotation.x = lower*.23
			torso.position.z -= lower*.257
	elif kind=="elite":
		torso.rotation.y = -weapon.rotation.y
		if data.get("windup",0.0)>0:
			hat.rotation.y = 0
			torso.position.z -= .04
	else:
		torso.rotation.y = sin(phase)*.14*stride
		hat.position.z = .23
		hat.rotation.z = .19*sin(phase*.5)
		if kind=="boss" and data.windup>0:
			torso.rotation.x = -.23
			torso.position.z += .187
			hat.position.z = -.021
	if motion:
		motion.pose(legs, torso, hat, data, speed, dt)
		if grounded:
			torso.rotation.x += sin(t * 3.5) * .028 * down_pose
			legs[0].rotation.x += .23 * down_pose
			legs[1].rotation.z -= .13 * down_pose
	var hurt:bool = data.hurt>.081 if not hero else data.hurt>.24
	if hit != hurt:
		hit = hurt
		torso.material_override = flash if hit else null
		hat.material_override = flash if hit else null

func muzzle_position() -> Vector2:
	var point := weapon.to_global(Vector3(0,0,Soldier.weapon_length(cls,weapon_stage)))
	return Vector2(point.x,point.z)

static func prepare_soldier(class_id: int) -> void:
	_cache_body("soldier",class_id,0)
	_cache_weapon(class_id,0,0)

static func _body_key(kind_key: String, class_id: int, skin_id: int) -> String:
	return "%s:%d:%d" % [kind_key,class_id,skin_id]

static func _cache_body(key: String, class_id: int, skin_id: int) -> void:
	var id := _body_key(key,class_id,skin_id)
	if cache.has(id):
		return
	if key in ["soldier", "elite"]:
		var elite := key == "elite"
		var color := Color("ce5254") if elite else Catalog.skin_color(class_id,skin_id)
		cache[id] = [Soldier.torso(class_id, color, false, false, true) if elite else null,
			Soldier.helmet(color, class_id, elite), Soldier.leg(-1, color), Soldier.leg(1, color)]
		if elite:
			weapon_cache[id] = Soldier.weapon(class_id, color)
	else:
		cache[id] = _infected(key)

static func _cache_weapon(class_id: int, stage: int, skin_id: int) -> void:
	var key := Vector3i(class_id,stage,skin_id)
	if not weapon_poses.has(key):
		var accent := Catalog.skin_color(class_id,skin_id)
		weapon_poses[key] = [Soldier.torso(class_id, accent, false, false, false, stage), Soldier.weapon(class_id, accent, stage)]

func _update_weapon_stage(stage: int):
	stage = clampi(stage,0,Catalog.FINAL_WEAPON_STAGE)
	if stage == weapon_stage:
		return
	weapon_stage = stage
	var key := Vector3i(cls,stage,skin)
	_cache_weapon(cls,stage,skin)
	torso.mesh = weapon_poses[key][0]
	weapon.mesh = weapon_poses[key][1]
	muzzle = Soldier.weapon_length(cls,stage)+.36
	weapon_finish = -1
	if particles:
		particles.hide()
		particles.queue_free()
		particles = null

func _update_weapon_finish(gilded: bool, bleeding: bool, t: float):
	var finish := int(gilded)+2*int(bleeding)
	if finish != weapon_finish:
		weapon_finish = finish
		if finish and not weapon_finishes.has(finish):
			var material := ShaderMaterial.new()
			material.shader = COSMIC_SHADER
			material.set_shader_parameter("gilded",gilded)
			material.set_shader_parameter("bleeding",bleeding)
			weapon_finishes[finish] = material
		weapon.material_override = weapon_finishes.get(finish)
		if bleeding and not particles:
			particles = Node3D.new()
			weapon.add_child(particles)
			var m := Shapes.new()
			for j in 7:
				var phase_angle := TAU*j/7
				var p := Vector3(cos(phase_angle)*.16,sin(phase_angle)*.16,.16+j*(muzzle-.57)/7)
				var tint := Color("ff755f00") if j%2==0 else Color("fff3b100")
				m.tube(p-Y*.027,p,.013,tint,4,.028)
				m.tube(p,p+Y*.036,.028,tint,4,.001)
			m.place(particles,false)
		if particles:
			particles.visible = bleeding
	if bleeding:
		particles.rotation.z = t*2.7

static func _infected(kind:String) -> Array:
	var boss := kind=="boss"
	var runner := kind=="runner"
	var hide := Color("bd864f") if runner else (Color("a9726b") if boss else SKIN)
	var rags := Color("d45b26") if runner else (Color("7e2630") if boss else Color("743243"))
	var m := Shapes.new()
	m.box(Vector3(0,1.169,.065),Vector3(.564,.706,.426),rags,.116,Basis(X,.28),.042)
	m.box(Vector3(0,.902,-.021),Vector3(.574,.185,.366),DARK,.057)
	m.box(Vector3(0,1.385,.142),Vector3(.663,.305,.505),rags,.084,Basis(X,.258))
	m.box(Vector3(.072,1.403,.399),Vector3(.227,.266,.045),DARK,.018)
	m.box(Vector3(.072,1.425,.439),Vector3(.117,.147,.044),EYE,.021)
	for s in [-1,1]:
		var shoulder := Vector3(.35*s,1.407,.123)
		var elbow := Vector3(.397*s,1.079+s*.177,.451)
		var hand := Vector3(.354*s,1.16+s*.211,.846)
		m.beam(shoulder,elbow,.209,.208,rags,.031)
		m.beam(elbow,hand,.151,.16,hide,.031)
		m.box(hand,Vector3(.186,.143,.213),hide,.038)
		m.box(hand+Z*.107,Vector3(.139,.086,.093),CLAW,.024)
		m.box(shoulder,Vector3(.26,.26,.267),rags,.026)
		if boss:
			m.box(shoulder,Vector3(.493,.38,.511),DARK,.077,Basis.IDENTITY,.056)
			m.box(shoulder+Y*.151,Vector3(.511,.063,.527),EYE,.077)
			m.tube(shoulder+Y*.17,shoulder+Vector3(.224*s,.558,0),.145,BONE,5,.009)
			m.box(hand,Vector3(.471,.473,.44),Color("662431"),.084,Basis.IDENTITY,.051)
	var h := Shapes.new()
	h.box(Vector3(0,.246,.024),Vector3(.523,.507,.505),hide,.109,Basis.IDENTITY,.049)
	h.box(Vector3(0,.263,.257),Vector3(.463,.149,.124),DARK,.042)
	h.box(Vector3(0,.099,.272),Vector3(.314,.118,.053),Color("611836"),.018)
	h.box(Vector3(0,.138,.297),Vector3(.215,.039,.037),CLAW)
	h.box(Vector3(.104,.514,.033),Vector3(.181,.027,.257),Color("924344"),.039)
	for s in [-1,1]:
		h.box(Vector3(s*.109,.264,.321),Vector3(.146,.076,.031),EYE,.008,Basis(Z,.179*s))
		h.box(Vector3(s*.254,.277,.051),Vector3(.067,.104,.126),hide,.015)
	if boss:
		h.tube(Vector3(0,.387,0),Vector3(0,.551,0),.407,DARK,8,.343)
		h.box(Vector3(0,.556,0),Vector3(.142,.044,.616),EYE)
	var l := Shapes.new()
	l.box(Vector3(0,-.262,0),Vector3(.237,.551,.284),Color("343c57"),.036)
	l.box(Vector3(0,-.591,.015),Vector3(.204,.318,.216),hide,.028)
	l.box(Vector3(0,-.752,.071),Vector3(.242,.201,.369),DARK,.047)
	var leg := l.mesh()
	return [m.mesh(),h.mesh(),leg,leg]

