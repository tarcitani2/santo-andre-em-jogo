class_name MeshKit
extends RefCounted
## Flat shaded low poly shapes joined into one mesh, so a whole building is one draw call.

static var _paint: StandardMaterial3D
static var _glow: StandardMaterial3D

## Applied to every shape added while it is set.
var frame := Transform3D.IDENTITY

var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()


## Shared by everything that is not glass: colours live in the vertices.
static func paint() -> StandardMaterial3D:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.roughness = 1.0
		_paint.metallic_specular = 0.15
	return _paint


## Windows and lamps. Stage raises the emission at night.
static func glow() -> StandardMaterial3D:
	if _glow == null:
		_glow = StandardMaterial3D.new()
		_glow.albedo_color = Color("5b7387")
		_glow.emission_enabled = true
		_glow.emission = Color("ffd98a")
		_glow.emission_energy_multiplier = 0.0
		_glow.roughness = 0.4
	return _glow


## `base` is the centre of the bottom face. `taper` scales the top face.
func box(base: Vector3, size: Vector3, color: Color, taper := Vector2.ONE) -> MeshKit:
	var low := Vector2(size.x, size.z) / 2.0
	var high := low * taper
	var a: Array[Vector3] = []
	var b: Array[Vector3] = []
	for corner: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		a.append(base + Vector3(low.x * corner.x, 0.0, low.y * corner.y))
		b.append(base + Vector3(high.x * corner.x, size.y, high.y * corner.y))
	for side: int in 4:
		var next := (side + 1) % 4
		quad(a[side], a[next], b[next], b[side], color)
	quad(b[0], b[1], b[2], b[3], color)
	return self


## Ridge along X. With `hip` the ends slope too.
func roof(base: Vector3, size: Vector3, color: Color, hip := 0.0) -> MeshKit:
	var half := size / 2.0
	var a := base + Vector3(-half.x, 0.0, half.z)
	var b := base + Vector3(half.x, 0.0, half.z)
	var c := base + Vector3(half.x, 0.0, -half.z)
	var d := base + Vector3(-half.x, 0.0, -half.z)
	var left := base + Vector3(-half.x + hip, size.y, 0.0)
	var right := base + Vector3(half.x - hip, size.y, 0.0)
	quad(a, b, right, left, color)
	quad(c, d, left, right, color)
	triangle(b, c, right, color)
	triangle(d, a, left, color)
	return self


func tube(base: Vector3, bottom: float, top: float, height: float, color: Color, sides := 8) -> MeshKit:
	var up := Vector3(0.0, height, 0.0)
	for side: int in sides:
		var from := Vector3.BACK.rotated(Vector3.UP, TAU * side / sides)
		var to := Vector3.BACK.rotated(Vector3.UP, TAU * (side + 1) / sides)
		quad(base + from * bottom, base + to * bottom, base + to * top + up, base + from * top + up, color)
		triangle(base + up, base + from * top + up, base + to * top + up, color)
	return self


func ball(center: Vector3, radius: Vector3, color: Color, sides := 7, rings := 4, from_ring := 0) -> MeshKit:
	for ring: int in range(from_ring, rings):
		for side: int in sides:
			var corners: Array[Vector3] = []
			for step: Vector2 in [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]:
				var polar := PI * (1.0 - (ring + 1.0 - step.y) / rings)
				var around := TAU * (side + step.x) / sides
				corners.append(center + radius * Vector3(sin(polar) * sin(around), cos(polar), sin(polar) * cos(around)))
			quad(corners[3], corners[2], corners[1], corners[0], color)
	return self


## Corners in counterclockwise order, as seen from outside.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> MeshKit:
	triangle(a, b, c, color)
	triangle(a, c, d, color)
	return self


func triangle(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var from := frame * a
	var normal := (frame * b - from).cross(frame * c - from)
	if normal.length_squared() < 1e-12:
		return
	normal = normal.normalized()
	# Godot draws the faces that are clockwise on screen.
	for point: Vector3 in [from, frame * c, frame * b]:
		_points.append(point)
		_normals.append(normal)
		_colors.append(color)


func build(material: Material = paint()) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	return mesh


func node(material: Material = paint()) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = build(material)
	return instance
