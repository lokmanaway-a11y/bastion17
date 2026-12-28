extends RefCounted

const Arena = preload("res://game/arena.gd")
const Shapes = preload("res://art/shapes.gd")
const Soldier = preload("res://art/soldier.gd")
const HOLOGRAM = preload("res://art/hologram.gdshader")
const CYAN := Color("65e9ff")
const AMBER := Color("ffc165")
const GREEN := Color("95efb0")
const VIOLET := Color("afb0ff")
static var meshes := {}
static var hologram_material: ShaderMaterial
static var status_materials := {}

static func hologram(record: Dictionary) -> Node3D:
	var cls: int = record.cls
	var key := "hologram_%d" % cls
	if not meshes.has(key):
		meshes[key] = [Soldier.torso(cls, CYAN, false), Soldier.helmet(CYAN, cls),
			Soldier.leg(-1, CYAN), Soldier.leg(1, CYAN)]
	if hologram_material == null:
		hologram_material = ShaderMaterial.new()
		hologram_material.shader = HOLOGRAM
	var actor := Node3D.new()
	for mesh: ArrayMesh in meshes[key]:
		var part := _part(mesh)
		part.material_override = hologram_material
		actor.add_child(part)
	return actor

static func beacon(radius: float) -> Node3D:
	if not meshes.has("beacon"):
		var body := Shapes.new()
		body.tube(Vector3.UP * .04, Vector3.UP * .13, .32, Color("314b46"), 8, .26)
		body.tube(Vector3.UP * .13, Vector3.UP * .44, .20, Color("426761"), 8, .15)
		body.tube(Vector3.UP * .42, Vector3.UP * .49, .151, GREEN.darkened(.63), 8, .123)
		body.tube(Vector3.UP * .49, Vector3.UP * .55, .108, Color(GREEN, 0), 8, .076)
		body.box(Vector3(0, .30, .198), Vector3(.20, .06, .016), Color(GREEN, 0), .017)
		body.box(Vector3(0, .30, .198), Vector3(.06, .20, .016), Color(GREEN, 0), .017)
		meshes.beacon = body.mesh()
	var fixture := Node3D.new()
	fixture.add_child(_part(meshes.beacon))
	var perimeter := _ring(GREEN, .22)
	perimeter.scale = Vector3(radius, 1, radius)
	fixture.add_child(perimeter)
	return fixture

static func drone() -> MeshInstance3D:
	if not meshes.has("drone"):
		var body := Shapes.new()
		var alloy := Color("568694")
		var shell := Color("263c49")
		body.box(Vector3.ZERO, Vector3(.35, .19, .32), shell, .088, Basis.IDENTITY, .036)
		body.box(Vector3(0, .091, -.01), Vector3(.26, .03, .239), alloy, .055)
		body.box(Vector3(0, .02, .168), Vector3(.197, .049, .026), Color(CYAN, 0), .015)
		for side in [-1, 1]:
			body.box(Vector3(.23 * side, 0, -.024), Vector3(.22, .04, .07), alloy, .01)
			var hub := Vector3(.33 * side, 0, -.024)
			body.tube(hub - Vector3.UP * .055, hub + Vector3.UP * .06, .133, shell, 9)
			body.arc(hub + Vector3.UP * .062, .135, .022, Color(CYAN, 0), 0.0, TAU, 12)
		meshes.drone = body.mesh()
	return _part(meshes.drone)

static func status(actor: Node3D, key: String, enabled: bool, color: Color, clock: float, height: float) -> void:
	var halo: MeshInstance3D = actor.get_node_or_null(key)
	if not enabled:
		if halo != null:
			halo.visible = false
		return
	if halo == null:
		halo = _ring(color, .72, false)
		halo.name = key
		actor.add_child(halo)
	halo.visible = true
	if not status_materials.has(color):
		status_materials[color] = _light(color, .72)
	halo.material_override = status_materials[color]
	halo.position.y = height + sin(clock * 5.0) * .075
	halo.scale = Vector3(.61, 1, .61)
	halo.rotation.y = clock * 1.7

static func ripple(parent: Node3D, pos: Vector2, radius: float, color: Color) -> void:
	var ring := _ring(color, .65)
	parent.add_child(ring)
	ring.position = Vector3(pos.x, Arena.ground_height(pos) + .075, pos.y)
	ring.scale = Vector3(.25, 1, .25)
	var motion := ring.create_tween().set_parallel()
	motion.tween_property(ring, "scale", Vector3(radius, 1, radius), .37).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.tween_property(ring.material_override, "albedo_color", Color(color, 0), .37)
	motion.chain().tween_callback(ring.queue_free)

static func tracer(parent: Node3D, start: Vector3, end: Vector3, color: Color, width := .026) -> void:
	if start.distance_squared_to(end) < .001:
		return
	if not meshes.has("tracer"):
		var model := Shapes.new()
		model.beam(Vector3.ZERO, Vector3.UP, 1, 1, Color.WHITE)
		meshes.tracer = model.mesh()
	var beam := _part(meshes.tracer)
	var delta := end - start
	var orientation := Basis(Quaternion(Vector3.UP, delta.normalized()))
	beam.transform = Transform3D(orientation.scaled_local(Vector3(width, delta.length(), width)), start)
	beam.material_override = _light(color, .78)
	parent.add_child(beam)
	var motion := beam.create_tween()
	motion.tween_property(beam.material_override, "albedo_color", Color(color, 0), .11)
	motion.tween_callback(beam.queue_free)

static func _ring(color: Color, opacity: float, continuous := true) -> MeshInstance3D:
	var key := "ring" if continuous else "segmented_ring"
	if not meshes.has(key):
		var model := Shapes.new()
		if continuous:
			model.arc(Vector3(0, .048, 0), 1.0, .029, Color.WHITE, 0.0, TAU, 36)
		else:
			for i in 3:
				var angle := TAU * i / 3.0
				model.arc(Vector3(0, .048, 0), 1.0, .085, Color.WHITE, angle, angle + .64, 5)
		meshes[key] = model.mesh()
	var part := _part(meshes[key])
	part.material_override = _light(color, opacity)
	return part

static func _light(color: Color, opacity: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color, opacity)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material

static func _part(mesh: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part
