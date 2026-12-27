extends RefCounted

const STREAKS = preload("res://art/snow_streaks.gdshader")
const MIST = preload("res://art/snow_mist.gdshader")

static func build(parent: Node3D, fields: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1702
	for field: Rect2 in fields:
		var center := Vector3(field.get_center().x, 0.0, field.get_center().y)

		var haze_material := ShaderMaterial.new()
		haze_material.shader = MIST
		haze_material.set_shader_parameter("field_size", field.size)
		haze_material.render_priority = -2
		var haze_mesh := PlaneMesh.new()
		haze_mesh.size = field.size
		haze_mesh.material = haze_material
		var haze := MeshInstance3D.new()
		haze.mesh = haze_mesh
		haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		haze.position = center + Vector3.UP * .45
		parent.add_child(haze)

		var particle_material := ShaderMaterial.new()
		particle_material.shader = STREAKS
		particle_material.set_shader_parameter("field_size", field.size)
		particle_material.render_priority = -1
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		quad.material = particle_material
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_custom_data = true
		batch.mesh = quad
		batch.instance_count = roundi(field.get_area() * 1.73)
		for index in batch.instance_count:
			batch.set_instance_transform(index, Transform3D.IDENTITY)
			batch.set_instance_custom_data(index, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))

		var flakes := MultiMeshInstance3D.new()
		flakes.multimesh = batch
		flakes.custom_aabb = AABB(Vector3(-field.size.x * .5, 0.0, -field.size.y * .5),
			Vector3(field.size.x, 4.4, field.size.y)).grow(.75)
		flakes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flakes.position = center
		parent.add_child(flakes)
