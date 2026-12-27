extends Node
## Visibility uses the same footprints as hitscan, independently on each client.
## Extrude the far sides of each obstacle in a low-resolution mask. The source
## object stays readable, and the feather only affects the background.
const Arena = preload("res://game/arena.gd")
const Catalog = preload("res://game/catalog.gd")
const Mist = preload("res://art/mist.gdshader")
const BASE_RADIUS := 12.0
const WENDIGO_RADIUS := 3.7
const WENDIGO_VISIBLE_RANGE := 11.5
var eye := Vector2.ZERO
var solids := []
var shadow := SubViewport.new()
var caster := Node2D.new()
var veil := ColorRect.new()
var _camera: Camera3D
var _version := -1
var _armory_pos := Vector2.INF
var _extent := Vector2.ZERO
var _radius := 0.0
var _blackout := false
var _near := []
var _near_distance_squared := 0.0
var _scale := Vector2.ONE

func _ready() -> void:
	shadow.disable_3d = true
	shadow.transparent_bg = true
	shadow.render_target_update_mode = SubViewport.UPDATE_ONCE
	shadow.size = Vector2i(640,360)
	add_child(shadow)
	shadow.add_child(caster)
	caster.draw.connect(_cast_mask)
	add_child(veil)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = Mist
	mat.set_shader_parameter("mask",shadow.get_texture())
	veil.material = mat
	veil.hide()

func reset() -> void:
	_version = -1
	veil.hide()

func update(camera: Camera3D, origin: Vector2, opened: Array, armory_pos: Vector2, vision := Catalog.BASE_VISION, blackout := false) -> void:
	_camera = camera
	var extent := get_viewport().get_visible_rect().size
	var radius := WENDIGO_RADIUS if blackout else BASE_RADIUS*vision
	var geometry_changed := _version != opened.size() or armory_pos != _armory_pos
	if not geometry_changed and origin == eye and extent == _extent and radius == _radius and blackout == _blackout:
		return
	if geometry_changed:
		solids = Arena.obstacles(opened, armory_pos)
		_version = opened.size()
		_armory_pos = armory_pos
	eye = origin
	_extent = extent
	_radius = radius
	_blackout = blackout
	veil.show()
	if extent.y <= 0.0:
		return
	var center := Vector3(eye.x,Arena.ground_height(eye)+.65,eye.y)
	var screen_center := camera.unproject_position(center)
	var dx := absf(camera.unproject_position(center+Vector3.RIGHT).x-screen_center.x)
	var dy := absf(camera.unproject_position(center+Vector3.BACK).y-screen_center.y)
	var mat := veil.material as ShaderMaterial
	mat.set_shader_parameter("eye_uv",screen_center/extent)
	mat.set_shader_parameter("meters_per_uv",extent/Vector2(dx,dy))
	mat.set_shader_parameter("sight_radius",radius)
	mat.set_shader_parameter("blackout",blackout)
	veil.z_index = 1 if blackout else 0
	shadow.size = Vector2i(maxi(64,roundi(360.0*extent.x/extent.y)),360)
	_scale = Vector2(shadow.size)/extent
	_near_distance_squared = pow(maxf(radius, WENDIGO_VISIBLE_RANGE if blackout else 0.0) + 2.0, 2.0)
	_near.clear()
	for box: Rect2 in solids:
		if eye.distance_squared_to(eye.clamp(box.position,box.end)) < _near_distance_squared:
			_near.append(box)
	shadow.render_target_update_mode = SubViewport.UPDATE_ONCE
	caster.queue_redraw()

func mark_wendigo(actor_position := Vector3.INF) -> void:
	var uv := Vector2(-10, -10)
	if actor_position.is_finite():
		uv = _camera.unproject_position(actor_position + Vector3.UP * 1.7) / _extent
	(veil.material as ShaderMaterial).set_shader_parameter("wendigo_uv", uv)

func visible_at(target: Vector2, minimum_range := 0.0) -> bool:
	var ray := target - eye
	if ray.length_squared() > pow(maxf(_radius, minimum_range), 2.0):
		return false
	if ray.length_squared() < 0.00001:
		return true
	var inv := Vector2(1.0/(ray.x if absf(ray.x)>0.00001 else 0.00001),
			1.0/(ray.y if absf(ray.y)>0.00001 else 0.00001))
	for rect: Rect2 in _near:
		var a := (rect.position-eye)*inv
		var b := (rect.end-eye)*inv
		var near := maxf(minf(a.x,b.x),minf(a.y,b.y))
		var far := minf(maxf(a.x,b.x),maxf(a.y,b.y))
		if far >= maxf(0.0,near) and near < 0.9999:
			return false
	return true

func _cast_mask() -> void:
	if not is_instance_valid(_camera):
		return
	var c := _ground_screen(eye)
	for box: Rect2 in _near:
		var a := box.position-eye
		var b := box.end-eye
		var tl := _ground_screen(box.position)-c
		var br := _ground_screen(box.end)-c
		var tr := _ground_screen(Vector2(box.end.x,box.position.y))-c
		var bl := _ground_screen(Vector2(box.position.x,box.end.y))-c
		if a.x < -0.001: _edge(c,tl,bl)
		if b.x > 0.001: _edge(c,tr,br)
		if a.y < -0.001: _edge(c,tl,tr)
		if b.y > 0.001: _edge(c,bl,br)

func _ground_screen(p: Vector2) -> Vector2:
	return _camera.unproject_position(Vector3(p.x,Arena.ground_height(p),p.y))*_scale

func _edge(center: Vector2, a: Vector2, b: Vector2) -> void:
	if absf(a.cross(b)) < 0.2:
		return
	caster.draw_colored_polygon(PackedVector2Array([center+a,center+b,
		center+b.normalized()*2400.0,center+a.normalized()*2400.0]),Color.WHITE)
