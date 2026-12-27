extends RefCounted
## Low-poly modelling primitives. Batch each rigid part into a single draw call.
const SURFACE = preload("res://art/surface.gdshader")
static var _material: ShaderMaterial
var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()
var transform := Transform3D.IDENTITY

func _point(p: Vector3, n: Vector3, c: Color):
	_vertices.append(transform * p)
	_normals.append(transform.basis * n)
	_colors.append(c)

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color):
	var n := (c-a).cross(b-a).normalized()
	var i := _vertices.size()
	_point(a, n, col)
	_point(b, n, col)
	_point(c, n, col)
	_point(d, n, col)
	_indices.append_array(PackedInt32Array([i, i+1, i+2, i, i+2, i+3]))

func _face(edge: PackedVector3Array, col: Color, top: bool):
	var first := _vertices.size()
	var n := (edge[2]-edge[0]).cross(edge[1]-edge[0]).normalized()
	for pt in edge:
		_point(pt, n if top else -n, col)
	for i in range(1, edge.size()-1):
		if top:
			_indices.append_array(PackedInt32Array([first, first+i, first+i+1]))
		else:
			_indices.append_array(PackedInt32Array([first, first+i+1, first+i]))

func bridge(a: PackedVector3Array, b: PackedVector3Array, col: Color):
	for j in a.size():
		var i := (j + 1) % a.size()
		quad(a[j], a[i], b[i], b[j], col)

func box(pos: Vector3, size: Vector3, col: Color, bevel := 0.0, rot := Basis.IDENTITY, chamfer := 0.0):
	var x := size.x * 0.5
	var y := size.y * 0.5
	var z := size.z * 0.5
	var r := minf(bevel, minf(x,z)*0.95)
	var h := minf(chamfer, minf(y, minf(x,z))*0.9)
	var edge := PackedVector3Array([Vector3(-x,0,-z),Vector3(x,0,-z),Vector3(x,0,z),Vector3(-x,0,z)])
	if r > 0.0:
		edge = PackedVector3Array([Vector3(-x+r,0,-z),Vector3(x-r,0,-z),Vector3(x,0,-z+r),Vector3(x,0,z-r),
				Vector3(x-r,0,z),Vector3(-x+r,0,z),Vector3(-x,0,z-r),Vector3(-x,0,-z+r)])
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	for pt in edge:
		low.append(pos + rot * (pt + Vector3(0,-y+h,0)))
		high.append(pos + rot * (pt + Vector3(0,y-h,0)))
	bridge(low, high, col)
	if h > 0.0:
		var bottom := PackedVector3Array()
		var top := PackedVector3Array()
		for pt in edge:
			var inset := pt * Vector3((x-h)/x, 0, (z-h)/z)
			bottom.append(pos + rot * (inset + Vector3(0,-y,0)))
			top.append(pos + rot * (inset + Vector3(0,y,0)))
		bridge(high, top, col)
		bridge(bottom, low, col)
		low = bottom
		high = top
	_face(high, col, true)
	_face(low, col, false)

func beam(a: Vector3, b: Vector3, width: float, depth: float, col: Color, bevel := 0.0):
	var rot := Basis(Quaternion(Vector3.UP, (b-a).normalized()))
	box((a+b)*0.5, Vector3(width, a.distance_to(b), depth), col, bevel, rot)

func tube(a: Vector3, b: Vector3, radius: float, col: Color, sides := 8, end_radius := -1.0):
	var rot := Basis(Quaternion(Vector3.UP, (b-a).normalized()))
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	for i in sides:
		var t := TAU*(i+0.5)/sides
		var pt := rot * Vector3(cos(t),0,sin(t))
		low.append(a + pt*radius)
		high.append(b + pt*(radius if end_radius < 0 else end_radius))
	bridge(low, high, col)
	_face(high, col, true)
	_face(low, col, false)

func arc(center: Vector3, radius: float, width: float, col: Color, start := 0.0, end := TAU, sides := 48):
	var previous := Vector3.ZERO
	for i in sides+1:
		var t := lerpf(start, end, float(i)/sides)
		var d := Vector3(cos(t),0,sin(t))
		if i:
			quad(center+previous*radius, center+d*radius, center+d*(radius-width), center+previous*(radius-width), col)
		previous = d

func mesh() -> ArrayMesh:
	var result := ArrayMesh.new()
	if _vertices.is_empty():
		return result
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SURFACE
	result.surface_set_material(0,_material)
	return result

func place(parent: Node3D, shadows := true) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh()
	if not shadows:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

const FALLOFF = preload("res://art/light_pool.gdshader")
static var _pools := {}

static func glow(parent: Node3D, at: Vector3, size: Vector2, color: Color, vertical := false) -> MeshInstance3D:
	if not _pools.has(color):
		var pool := ShaderMaterial.new()
		pool.shader = FALLOFF
		pool.set_shader_parameter("tint", color)
		var quad_mesh := QuadMesh.new()
		quad_mesh.material = pool
		_pools[color] = quad_mesh
	var node := MeshInstance3D.new()
	node.mesh = _pools[color]
	node.position = at
	if not vertical:
		node.rotation.x = -PI*.5
	node.scale = Vector3(size.x, size.y, 1)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node
