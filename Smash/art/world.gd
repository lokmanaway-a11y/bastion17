extends Node3D
const Arena = preload("res://game/arena.gd")
const Economy = preload("res://game/economy.gd")
const Catalog = preload("res://game/catalog.gd")
const Hangar = preload("res://art/hangar.gd")
const Actor = preload("res://art/actor.gd")
const Folklore = preload("res://art/folklore.gd")
const Quay = preload("res://art/quay.gd")
const Markers = preload("res://art/markers.gd")
const Shapes = preload("res://art/shapes.gd")
const Sight = preload("res://art/sight.gd")
const Chest = preload("res://art/chest.gd")
const Gear = preload("res://art/field_gear.gd")
const PerkVisuals = preload("res://art/perk_visuals.gd")
const VIEW_SIZE := 18.9
const EARLY_ENEMY_MODELS := [
	["zombie", ""], ["zombie", ""], ["zombie", ""], ["zombie", "wrapped"],
	["dog", ""], ["dog", "two_headed"],
]
var sight := Sight.new()
var markers := Markers.new()
var stains := []
var stain_mesh:ArrayMesh
var quay:Quay
var heroes := {}
var mobs := {}
var drops := {}
var throwables := {}
var beacons := {}
var active := Node3D.new()

var camera := Camera3D.new()
var sun := DirectionalLight3D.new()
var env := Environment.new()
var hangar := Hangar.new()
var in_menu := true

func _ready():
	var sky := WorldEnvironment.new()
	sky.environment = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("101e2b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("aecfe6")
	env.ambient_light_energy = .50
	add_child(sky)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_enabled = true
	sun.shadow_bias = .04
	sun.shadow_normal_bias = 1.0
	sun.light_energy = .99
	sun.light_color = Color("ffedce")
	sun.rotation_degrees = Vector3(-49,-39,0)
	add_child(sun)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	add_child(camera)
	add_child(hangar)
	add_child(active)
	add_child(sight)
	add_child(markers)
	markers.sight = sight
	markers.camera = camera
	markers.heroes = heroes
	markers.mobs = mobs
	get_viewport().size_changed.connect(_resize)
	get_tree().process_frame.connect(_warm_play_assets, CONNECT_ONE_SHOT)

func _resize():
	if in_menu:
		var size := get_viewport().get_visible_rect().size
		var offset := .24 if hangar.squad_visible else .20
		var focus := Vector3(-camera.size*size.x/size.y*offset,1.21,0)
		camera.position = focus + Vector3(0,3.8,12)
		camera.look_at(focus)

func show_menu(cls: int, skin := 0, squad: Array[Dictionary] = []):
	in_menu = true
	sight.reset()
	hangar.visible = true
	active.visible = false
	markers.visible = false
	if quay:
		quay.visible = false
	hangar.select(cls,skin,squad)
	camera.size = 3.78
	camera.far = 26.0
	sun.light_energy = .93
	env.ambient_light_energy = .50
	sun.rotation_degrees = Vector3(-49,-39,0)
	sun.directional_shadow_max_distance = 23.0
	_resize()

func _prepare_quay() -> void:
	if quay == null:
		quay = Quay.new()
		quay.hide()
		add_child(quay)

func _warm_play_assets() -> void:
	_prepare_quay()
	if DisplayServer.get_name() != "headless":
		await _warm_enemy_materials()
	for class_id in Catalog.SELECTABLE_CLASSES:
		await get_tree().process_frame
		if not in_menu:
			return
		Actor.prepare_soldier(class_id)
	await get_tree().process_frame
	if in_menu:
		Folklore.prepare("white_lady")
	await get_tree().process_frame
	if in_menu:
		Folklore.prepare("draugr")

func _warm_enemy_materials() -> void:
	# Preload brings in the resources. Drawing one model per frame also warms
	# the mesh, texture and material paths before it first appears in combat.
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.size = Vector2i(64, 64)
	viewport.msaa_3d = get_viewport().msaa_3d
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	var preview_camera := Camera3D.new()
	preview_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	preview_camera.size = 4.0
	preview_camera.position = Vector3(0, 3.2, 6.0)
	viewport.add_child(preview_camera)
	preview_camera.look_at(Vector3.UP)
	preview_camera.make_current()
	var preview_light := sun.duplicate() as DirectionalLight3D
	viewport.add_child(preview_light)
	for id in EARLY_ENEMY_MODELS.size():
		await get_tree().process_frame
		var model: Array = EARLY_ENEMY_MODELS[id]
		# Consecutive IDs select each of the three base zombie models.
		var actor := Actor.new()
		actor.setup(model[0], {"pos": Vector2.ZERO, "variant": model[1]}, id)
		viewport.add_child(actor)
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		actor.queue_free()
	viewport.queue_free()

func show_game():
	in_menu = false
	hangar.visible = false
	camera.size = VIEW_SIZE
	camera.far = 54.0
	sun.light_energy = .64
	env.ambient_light_energy = .33
	sun.rotation_degrees = Vector3(-44,-52,0)
	sun.directional_shadow_max_distance = 64.0

	_prepare_quay()
	quay.visible = true
	quay.set_open([],0.0)
	for node in active.get_children():
		node.queue_free()
	active.visible = true
	markers.visible = true
	markers.clear_all()
	stains.clear()
	heroes.clear()
	mobs.clear()
	drops.clear()
	throwables.clear()
	beacons.clear()
	_follow(Vector2.ZERO)

func _follow(pos:Vector2):
	var focus := Vector3(pos.x,Arena.ground_height(pos)+1.33,pos.y)
	camera.position = focus+Vector3(0,32,21)
	camera.look_at(focus)

func aim_direction(screen_pos:Vector2,local_id:int) -> Vector2:
	if not heroes.has(local_id):
		return Vector2.ZERO
	var actor:Actor = heroes[local_id]
	var center := camera.unproject_position(actor.position+Vector3.UP*1.35)
	if center.distance_squared_to(screen_pos)<256.0:
		return Vector2.ZERO
	var ray := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	var p := ray+dir*((actor.position.y+1.35-ray.y)/dir.y)
	return (Vector2(p.x,p.z)-actor.root_pos).normalized()

func aim_position(direction: Vector2, local_id: int) -> Vector2:
	if not heroes.has(local_id):
		return get_viewport().get_visible_rect().get_center()
	var actor: Actor = heroes[local_id]
	var reach := direction.normalized()*5.4
	return camera.unproject_position(actor.position+Vector3(reach.x,1.35,reach.y))

func _entities(group:Dictionary,data:Dictionary,dt:float,t:float,local_id:int,networked:bool):
	for id in group.keys():
		if not data.has(id):
			group[id].queue_free()
			group.erase(id)
	for id in data:
		var record:Dictionary = data[id]
		if not group.has(id):
			var actor := Actor.new()
			actor.setup(record.get("kind","soldier"),record,id)
			active.add_child(actor)
			group[id] = actor
		group[id].track(record,dt,t,id==local_id,networked)

func render(state:Dictionary,local_id:int,dt:float,networked := false):
	if in_menu or state.is_empty():
		return
	var armory: Vector2 = state.armory_pos
	quay.armory.position = Vector3(armory.x,Arena.ground_height(armory),armory.y)
	var train_gate_open := Economy.train_gate_open(state)
	quay.set_open(state.opened,dt,train_gate_open)
	_entities(heroes,state.players,dt,state.time,local_id,networked)
	_entities(mobs,state.enemies,dt,state.time,-1,networked)
	var viewer := local_id
	if state.players[local_id].life == "dead":
		for id in heroes:
			if state.players[id].hp > 0:
				viewer = id
				break
	var escaped: bool = state.get("escaped", false)
	var eye: Vector2 = heroes[viewer].root_pos
	var focus := Arena.TRAIN_HULL.get_center() + Vector2(Economy.train_displacement(state) * .55, 1.05) if escaped else eye
	_follow(focus)
	var blackout: bool = state.get("wendigo_active",false)
	sight.update(camera,eye,state.opened,armory,state.players[viewer].get("vision",Catalog.BASE_VISION),blackout,train_gate_open)
	sight.veil.visible = not escaped
	markers.visible = not escaped
	for id in heroes:
		var actor: Actor = heroes[id]
		var player: Dictionary = state.players[id]
		actor.visible = not escaped and player.life != "dead" and (id == viewer or sight.visible_at(actor.root_pos))
		actor.pose(player,dt,state.time)
		_present_player_perks(actor, player, state.time)
	for id in mobs:
		var actor: Actor = mobs[id]
		var enemy: Dictionary = state.enemies[id]
		var wendigo: bool = enemy.kind == "wendigo"
		actor.visible = sight.visible_at(actor.root_pos, Sight.WENDIGO_VISIBLE_RANGE if wendigo else 0.0)
		if not actor.visible:
			continue
		var target := Vector3.INF
		var victim: Actor = heroes.get(enemy.get("capture_target",0))
		if victim:
			target = victim.position + Vector3.UP * 1.36
		actor.pose(enemy,dt,state.time,target)
		_present_enemy_perks(actor, enemy, state.time)
		if wendigo:
			var distance := eye.distance_to(actor.root_pos)
			var penumbra := smoothstep(Sight.WENDIGO_RADIUS * .89,Sight.WENDIGO_RADIUS,distance) if blackout else 0.0
			actor.creature.set_penumbra(penumbra)
	quay.set_economy(state, dt, sight, local_id)
	for sector in quay.weapon_vendors.size():
		var vendor: Node3D = quay.weapon_vendors[sector]
		vendor.visible = (sector == 0 or sector in state.opened) and sight.visible_at(Arena.WEAPON_SITES[sector])
	_render_throwables(state.get("throwables",{}),state.time,dt)
	_render_beacons(state.get("beacons", {}))
	for id in drops.keys():
		if not state.drops.has(id):
			drops[id].queue_free()
			drops.erase(id)

	for id in state.drops:
		var record:Dictionary = state.drops[id]
		if not drops.has(id):
			drops[id] = _pickup(record)
		var node:Node3D = drops[id]
		var reserved: int = record.get("owner",0)
		node.visible = (reserved in [0,local_id] and sight.visible_at(record.pos)
			and (record.ttl>2 or fmod(state.time,.36)>.11))
		var height := Arena.ground_height(record.pos)
		if record.kind == "chest":
			node.rotation.y = -0.30+sin(state.time*1.35)*.13
			node.position.y = height+.10 + sin(state.time*3.1)*.056
		else:
			node.rotation.y = state.time*2.7
			node.position.y = height+.79+sin(state.time*4.6)*.103
	for stain in stains:
		stain.visible = sight.visible_at(Vector2(stain.position.x,stain.position.z))
	markers.update_markers(state,local_id,dt)

func _render_throwables(records: Dictionary, time: float, dt: float):
	for id in throwables.keys():
		if not records.has(id):
			throwables[id].queue_free()
			throwables.erase(id)
	for id in records:
		var record: Dictionary = records[id]
		var p: Vector2 = record.pos
		if record.get("cosmic", false):
			if not throwables.has(id):
				var hologram := PerkVisuals.hologram(record)
				hologram.position = Vector3(p.x, Arena.ground_height(p) + .065, p.y)
				hologram.rotation.y = atan2(record.aim.x, record.aim.y)
				active.add_child(hologram)
				throwables[id] = hologram
			throwables[id].visible = sight.visible_at(p)
			continue
		var flight: float = record.get("flight",0.0)
		var cycle := 1.0-clampf(flight/maxf(.001,record.get("flight_duration",.5)),0.0,1.0)
		var bounce := sin(PI*cycle)*1.44+(1.0-cycle)*1.02
		var floor_y := Arena.ground_height(p)
		var decoy: bool = record.kind == "decoy"
		var base_height := .06 if decoy else .22
		var at := Vector3(p.x,floor_y+base_height+bounce,p.y)
		if not throwables.has(id):
			var item := Gear.throwable(record.kind)
			active.add_child(item)
			item.position = at
			throwables[id] = item
		var node: Node3D = throwables[id]
		node.position = node.position.lerp(at,1.0-exp(-dt*38.0))
		if flight > 0.0:
			node.rotation = Vector3(cycle*TAU,cycle*5.2,cycle*2.1)
		elif decoy:
			node.rotation = Vector3(-.26,.15*sin(time*2.8),.035*sin(time*6.2))
		else:
			node.rotation = Vector3(0,.39*sin(time*1.8),0)
		node.visible = sight.visible_at(p)

func _render_beacons(records: Dictionary) -> void:
	for id in beacons.keys():
		if not records.has(id):
			beacons[id].queue_free()
			beacons.erase(id)
	for id in records:
		var record: Dictionary = records[id]
		var pos: Vector2 = record.pos
		if not beacons.has(id):
			var beacon := PerkVisuals.beacon(record.radius)
			beacon.position = Vector3(pos.x, Arena.ground_height(pos), pos.y)
			active.add_child(beacon)
			beacons[id] = beacon
		beacons[id].visible = sight.visible_at(pos)

func _present_player_perks(actor: Actor, player: Dictionary, time: float) -> void:
	var drone: MeshInstance3D = actor.get_node_or_null("SentinelDrone")
	var drone_active: bool = player.hp > 0 and player.get("perks", {}).has("sentinel_drone")
	if drone_active and drone == null:
		drone = PerkVisuals.drone()
		drone.name = "SentinelDrone"
		actor.add_child(drone)
	if drone != null:
		drone.visible = drone_active
		drone.position = Vector3(.91, 1.86 + .085 * sin(time * 4.0), -.12)
	var phased: bool = player.get("spectral_time", 0.0) > 0.0
	var overcharged: bool = player.get("overcharge_time", 0.0) > 0.0
	PerkVisuals.status(actor, "CosmicEffect", player.hp > 0 and (phased or overcharged),
		PerkVisuals.CYAN if phased else PerkVisuals.AMBER, time, .45)

func _present_enemy_perks(actor: Actor, enemy: Dictionary, time: float) -> void:
	var burning: bool = enemy.get("burn_until", 0.0) > time
	var frozen: bool = enemy.get("cryo_until", 0.0) > time
	var slowed: bool = enemy.get("temporal_until", 0.0) > time
	var shocked: bool = enemy.get("electric_until", 0.0) > time
	var tint := PerkVisuals.AMBER if burning else PerkVisuals.CYAN if frozen else PerkVisuals.VIOLET
	PerkVisuals.status(actor, "PerkEffect", burning or frozen or slowed or shocked, tint, time, .35)

func fx(events:Array):
	if in_menu:
		return
	markers.fx(events)
	for e in events:
		if e.type=="kill" and sight.visible_at(e.pos):
			_remains(e.pos,1.83 if e.kind in ["raclure","wendigo","symbiote"] else randf_range(.53,.961))
		elif e.type=="hit" and e.get("bleeding",false) and sight.visible_at(e.pos) and randf()<.31:
			_remains(e.pos,randf_range(.26,.43))
		elif e.has("pos") and sight.visible_at(e.pos):
			_perk_fx(e)

func _perk_fx(event: Dictionary) -> void:
	match event.type:
		"cosmic_active":
			if event.has("radius"):
				var tint := PerkVisuals.CYAN if event.kind == "gravity_pulse" else PerkVisuals.VIOLET
				PerkVisuals.ripple(active, event.pos, event.radius, tint)
		"explosive_charge":
			PerkVisuals.ripple(active, event.pos, event.radius, PerkVisuals.AMBER)
		"reactive_armor":
			PerkVisuals.ripple(active, event.pos, event.radius, PerkVisuals.CYAN)
		"electric_discharge":
			for target: Vector2 in event.targets:
				_perk_tracer(event.pos, target, PerkVisuals.VIOLET, .65)
		"ricochet":
			_perk_tracer(event.pos, event.end, PerkVisuals.AMBER, 1.15)
		"sentinel_shot":
			_perk_tracer(event.pos, event.end, PerkVisuals.CYAN, 1.86)
		"shot":
			for target: Vector2 in event.get("perk_ends", []):
				_perk_tracer(event.pos, target, PerkVisuals.AMBER, 1.25)

func _perk_tracer(origin: Vector2, target: Vector2, color: Color, lift: float) -> void:
	if sight.visible_at(target):
		var start := Vector3(origin.x, Arena.ground_height(origin) + lift, origin.y)
		var end := Vector3(target.x, Arena.ground_height(target) + 1.05, target.y)
		PerkVisuals.tracer(active, start, end, color)

func _pickup(record: Dictionary) -> Node3D:
	var kind: String = record.kind
	var pos: Vector2 = record.pos
	var at := Vector3(pos.x,Arena.ground_height(pos),pos.y)
	if kind == "chest":
		var team: bool = record.get("scope","personal") == "team"
		var chest: Node3D
		if team:
			chest = Gear.team_chest(active)
		else:
			chest = Chest.new()
			active.add_child(chest)
		chest.position = at
		Shapes.glow(chest,Vector3(0,.12,0),Vector2(3.43,3.43),Color("55edcba9") if team else Color("ffb328c8"))
		var ring := Shapes.new()
		for q in 4:
			ring.arc(Vector3(0,.126,0),1.12,.058,Color("78ffd800") if team else Color("ffcf5700"),q*PI*.5+.11,(q+1)*PI*.5-.11,12)
		ring.place(chest,false)
		return chest
	var accent:Color = Catalog.BONUSES[kind].color
	var m := Shapes.new()
	var lit := Color(accent,0)
	m.box(Vector3.ZERO,Vector3(.65,.66,.65),Color("163343"),.088,Basis.IDENTITY,.068)
	for s in [-1,1]:
		m.box(Vector3(0,.27*s,0),Vector3(.66,.079,.66),lit,.081)
		m.box(Vector3(.327*s,0,0),Vector3(.022,.098,.307),lit)
		m.box(Vector3(0,0,.327*s),Vector3(.307,.098,.022),lit)
	match kind:
		"heal":
			for s in [-1,1]:
				m.box(Vector3(.327*s,0,0),Vector3(.022,.338,.106),lit)
				m.box(Vector3(0,0,.327*s),Vector3(.106,.338,.022),lit)
			m.box(Vector3(0,.345,0),Vector3(.126,.04,.424),lit)
			m.box(Vector3(0,.345,0),Vector3(.424,.04,.126),lit)
		"shield":
			m.arc(Vector3(0,.345,0),.223,.071,lit,0,TAU,6)
		"cash":
			m.arc(Vector3(0,.345,0),.213,.076,lit,.57,TAU-.57,11)
		"freeze":
			for i in 3:
				m.box(Vector3(0,.345,0),Vector3(.064,.037,.473),lit,0,Basis(Vector3.UP,i*PI/3))
		"fury":
			for i in [-1,0,1]:
				m.box(Vector3(i*.14,.345,0),Vector3(.069,.034,.331),lit,0,Basis(Vector3.UP,.334))
	m.arc(Vector3(0,-.572,0),.671,.039,lit)
	var node := m.place(active)
	node.position = at
	Shapes.glow(node,Vector3(0,-.564,0),Vector2(3.43,3.43),Color(accent,.599))
	return node

func _remains(p:Vector2,size:float):
	if not stain_mesh:
		var m := Shapes.new()
		m.tube(Vector3.ZERO,Vector3.UP*.004,.39,Color("622330"),11)
		for j in 17:
			var a := Vector3(randf_range(-.71,.71),.003,randf_range(-.65,.65))
			m.tube(a,a+Vector3.UP*.003,randf_range(.037,.191),Color("752731").darkened((j%3)*.07),7)
		stain_mesh = m.mesh()
	var stain := MeshInstance3D.new()
	stain.mesh = stain_mesh
	stain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stain.position = Vector3(p.x,Arena.ground_height(p)+.041+randf()*.012,p.y)
	stain.rotation.y = randf()*TAU
	stain.scale = Vector3.ONE*size
	active.add_child(stain)
	stains.append(stain)
	if stains.size()>42:
		stains.pop_front().queue_free()
