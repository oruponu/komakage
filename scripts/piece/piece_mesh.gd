class_name PieceMesh

extends RefCounted


const THICKNESS = 28.0
const BEVEL = 2.2
const SIDE_COLOR = Color("a45c25")
const HALF_WIDTH = 63.0
const FACE_TEXTURE: Texture2D = preload("res://assets/images/yubae/maple.png")
const UV_SIZE = 128.0


static var OUTLINE := PackedVector2Array([Vector2(0, -64), Vector2(43, -51), Vector2(63, 63), Vector2(-63, 63), Vector2(-43, -51)])
static var _mesh: ArrayMesh = null
static var _far_face: StandardMaterial3D


static func get_mesh() -> ArrayMesh:
	if _mesh == null:
		_mesh = _build_mesh()
	return _mesh


# Keeps the light in the texture on the same edge of both players' pieces.
static func far_face() -> StandardMaterial3D:
	if _far_face == null:
		_far_face = _face_material()
		_far_face.uv1_scale = Vector3(-1, -1, 1)
		_far_face.uv1_offset = Vector3(1, 1, 0)
	return _far_face


static func _inset_outline() -> PackedVector2Array:
	var shrunk: Array[PackedVector2Array] = Geometry2D.offset_polygon(OUTLINE, -BEVEL, Geometry2D.JOIN_MITER)
	var inset := PackedVector2Array()
	for point in OUTLINE:
		var nearest := shrunk[0][0]
		for candidate in shrunk[0]:
			if candidate.distance_squared_to(point) < nearest.distance_squared_to(point):
				nearest = candidate
		inset.append(nearest)
	return inset


static func _build_mesh() -> ArrayMesh:
	var half := THICKNESS / 2.0
	var inset := _inset_outline()
	var count := OUTLINE.size()

	var faces := SurfaceTool.new()
	faces.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cap := Geometry2D.triangulate_polygon(inset)
	for i in range(0, cap.size(), 3):
		_add_triangle(faces, _top_point(inset[cap[i]], half), _top_point(inset[cap[i + 1]], half), _top_point(inset[cap[i + 2]], half), Vector3.UP, true)
		_add_triangle(faces, _top_point(inset[cap[i]], -half), _top_point(inset[cap[i + 1]], -half), _top_point(inset[cap[i + 2]], -half), Vector3.DOWN, true)

	var sides := SurfaceTool.new()
	sides.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		var j := (i + 1) % count
		var edge := OUTLINE[j] - OUTLINE[i]
		var outward := Vector3(edge.y, 0.0, -edge.x).normalized()
		var upper_normal := (outward + Vector3.UP).normalized()
		var lower_normal := (outward + Vector3.DOWN).normalized()
		var top_a := _top_point(inset[i], half)
		var top_b := _top_point(inset[j], half)
		var rim_top_a := _top_point(OUTLINE[i], half - BEVEL)
		var rim_top_b := _top_point(OUTLINE[j], half - BEVEL)
		var rim_bottom_a := _top_point(OUTLINE[i], -half + BEVEL)
		var rim_bottom_b := _top_point(OUTLINE[j], -half + BEVEL)
		var bottom_a := _top_point(inset[i], -half)
		var bottom_b := _top_point(inset[j], -half)
		_add_quad(sides, top_a, top_b, rim_top_b, rim_top_a, upper_normal)
		_add_quad(sides, rim_top_a, rim_top_b, rim_bottom_b, rim_bottom_a, outward)
		_add_quad(sides, rim_bottom_a, rim_bottom_b, bottom_b, bottom_a, lower_normal)

	var mesh := ArrayMesh.new()
	faces.commit(mesh)
	sides.commit(mesh)
	mesh.surface_set_material(0, _face_material())
	mesh.surface_set_material(1, _side_material())
	return mesh


static func _top_point(point: Vector2, height: float) -> Vector3:
	return Vector3(point.x, height, point.y)


static func _add_quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	_add_triangle(tool, a, b, c, normal, false)
	_add_triangle(tool, a, c, d, normal, false)


static func _add_triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3, textured: bool) -> void:
	var points := [a, b, c]
	if (c - a).cross(b - a).dot(normal) < 0.0:
		points = [a, c, b]
	for point: Vector3 in points:
		tool.set_normal(normal)
		if textured:
			# Mirror U to keep the same edge lit after a flip.
			tool.set_uv(Vector2(point.x * normal.y / UV_SIZE + 0.5, point.z / UV_SIZE + 0.5))
		tool.add_vertex(point)


static func _face_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = FACE_TEXTURE
	material.roughness = 0.8
	return material


static func _side_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = SIDE_COLOR
	material.roughness = 0.8
	return material
