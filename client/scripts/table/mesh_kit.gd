class_name MeshKit
extends RefCounted
## Flat shaded low poly shapes joined into one mesh, so a whole building is one draw call.
## With `ink` above zero each shape also gets a black line around it, as in a comic: the same
## shape a little larger and inside out, so only its rim shows.

static var _paint: ShaderMaterial

## Applied to every shape added while it is set.
var frame := Transform3D.IDENTITY
## Width of the line, in units of the world.
var ink := 0.0
## Snow may lie on what faces up, when there is snow.
var takes_snow := false

var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
## First point and width of the line of each shape.
var _shapes: Array[Vector2] = []


## Shared by everything: colours live in the vertices.
static func paint() -> ShaderMaterial:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://shaders/papel.gdshader")
	return _paint


## `base` is the centre of the bottom face. `taper` scales the top face.
func box(base: Vector3, size: Vector3, color: Color, taper := Vector2.ONE) -> MeshKit:
	_begin()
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
	quad(a[3], a[2], a[1], a[0], color)
	return self


## Ridge along X. With `hip` the ends slope too.
func roof(base: Vector3, size: Vector3, color: Color, hip := 0.0) -> MeshKit:
	_begin()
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
	quad(d, c, b, a, color)
	return self


## A skin over rings of the same number of points, from the rear one to the front one. Each ring
## goes from the foot of the right side (positive Z) over the top to the foot of the left one.
## `colors` has one for each strip between two points.
func loft(rings: Array[PackedVector3Array], colors: Array[Color]) -> MeshKit:
	_begin()
	for index: int in rings.size() - 1:
		var a := rings[index]
		var b := rings[index + 1]
		for strip: int in a.size() - 1:
			quad(a[strip], b[strip], b[strip + 1], a[strip + 1], colors[strip])
	return self


## Closes one end of a skin, in strips from the foot to the top.
func cap(ring: PackedVector3Array, colors: Array[Color], is_front: bool) -> MeshKit:
	var last := ring.size() - 1
	for strip: int in ring.size() / 2 - 1:
		if is_front:
			quad(ring[strip], ring[last - strip], ring[last - strip - 1], ring[strip + 1], colors[strip])
		else:
			quad(ring[last - strip], ring[strip], ring[strip + 1], ring[last - strip - 1], colors[strip])
	return self


func tube(base: Vector3, bottom: float, top: float, height: float, color: Color, sides := 8) -> MeshKit:
	_begin()
	var up := Vector3(0.0, height, 0.0)
	for side: int in sides:
		var from := Vector3.BACK.rotated(Vector3.UP, TAU * side / sides)
		var to := Vector3.BACK.rotated(Vector3.UP, TAU * (side + 1) / sides)
		quad(base + from * bottom, base + to * bottom, base + to * top + up, base + from * top + up, color)
		triangle(base + up, base + from * top + up, base + to * top + up, color)
	return self


func ball(center: Vector3, radius: Vector3, color: Color, sides := 7, rings := 4, from_ring := 0) -> MeshKit:
	_begin()
	for ring: int in range(from_ring, rings):
		for side: int in sides:
			var corners: Array[Vector3] = []
			for step: Vector2 in [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]:
				var polar := PI * (1.0 - (ring + 1.0 - step.y) / rings)
				var around := TAU * (side + step.x) / sides
				corners.append(center + radius * Vector3(sin(polar) * sin(around), cos(polar), sin(polar) * cos(around)))
			quad(corners[0], corners[1], corners[2], corners[3], color)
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
		_colors.append(Color(color, 0.5) if takes_snow else color)


func _begin() -> void:
	_shapes.append(Vector2(_points.size(), ink))


## Adds the rims. Every corner moves away from all the faces that meet in it.
func _outline() -> void:
	var total := _points.size()
	for index: int in _shapes.size():
		var width := _shapes[index].y
		if width <= 0.0:
			continue
		var from := int(_shapes[index].x)
		var to := int(_shapes[index + 1].x) if index + 1 < _shapes.size() else total
		var meeting: Dictionary[Vector3, PackedVector3Array] = {}
		for point: int in range(from, to):
			var corner := _points[point].snapped(Vector3.ONE * 0.0005)
			if not meeting.has(corner):
				meeting[corner] = PackedVector3Array()
			var known := false
			for normal: Vector3 in meeting[corner]:
				known = known or normal.dot(_normals[point]) > 0.98
			if not known:
				meeting[corner].append(_normals[point])
		var lowest := INF
		for corner: Vector3 in meeting:
			lowest = minf(lowest, corner.y)
		var moves: Dictionary[Vector3, Vector3] = {}
		for corner: Vector3 in meeting:
			var way := Vector3.ZERO
			for normal: Vector3 in meeting[corner]:
				way += normal
			way = way.normalized()
			moves[corner] = way * width / maxf(way.dot(meeting[corner][0]), 0.45)
			# The foot stays on the ground it stands on, where the line can be seen.
			if corner.y < lowest + 0.001:
				moves[corner].y = 0.005
		for first: int in range(from, to, 3):
			for point: int in [first, first + 2, first + 1]:
				_points.append(_points[point] + moves[_points[point].snapped(Vector3.ONE * 0.0005)])
				_normals.append(-_normals[point])
				_colors.append(Palette.INK)
	_shapes.clear()


func build(material: Material = paint()) -> ArrayMesh:
	_outline()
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
