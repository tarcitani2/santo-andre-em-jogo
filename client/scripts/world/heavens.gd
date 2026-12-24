class_name Heavens
extends Node3D
## Painted sky: flat bands of three colours, one big disc and clouds cut with a knife. It turns slowly and
## goes with the hour, or with the mood when a dispute heats up.

const RADIUS := 120.0
const CLOUDS := 16
const DRIFT := 0.006

var _dome: MeshInstance3D
var _disc: MeshInstance3D
var _clouds: MeshInstance3D
var _paint: ShaderMaterial
var _disc_paint: StandardMaterial3D
var _cloud_paint: StandardMaterial3D


func _ready() -> void:
	_paint = ShaderMaterial.new()
	_paint.shader = preload("res://shaders/ceu.gdshader")
	var sphere := SphereMesh.new()
	sphere.radius = RADIUS
	sphere.height = RADIUS * 2.0
	sphere.flip_faces = true
	_dome = _add(sphere, _paint)
	_disc_paint = _flat()
	var disc := MeshKit.new()
	disc.tube(Vector3.ZERO, 13.0, 13.0, 0.1, Color.WHITE, 40)
	_disc = _add(disc.build(_disc_paint), null)
	_cloud_paint = _flat()
	var random := RandomNumberGenerator.new()
	random.seed = 1553
	var kit := MeshKit.new()
	for index: int in CLOUDS:
		var angle := TAU * index / CLOUDS + random.randf_range(-0.12, 0.12)
		var size := random.randf_range(10.0, 26.0)
		kit.frame = Transform3D(Basis(Vector3.UP, angle), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, random.randf_range(26.0, 62.0), -RADIUS * 0.9))
		_draw_cloud(kit, size, random.randf_range(0.14, 0.24))
	_clouds = _add(kit.build(_cloud_paint), null)


func _process(delta: float) -> void:
	_clouds.rotate_y(DRIFT * delta)


func paint(top: Color, middle: Color, low: Color, disc: Color, cloud: Color, disc_height: float) -> void:
	_paint.set_shader_parameter(&"top", top)
	_paint.set_shader_parameter(&"middle", middle)
	_paint.set_shader_parameter(&"low", low)
	_disc_paint.albedo_color = disc
	_cloud_paint.albedo_color = cloud
	var direction := Vector3(0.55, disc_height, -0.8).normalized()
	_disc.position = direction * RADIUS * 0.94
	_disc.basis = Basis(Quaternion(Vector3.UP, -direction))


## A blade with two notches, the same gesture of the lettering.
func _draw_cloud(kit: MeshKit, size: float, thick: float) -> void:
	var points: Array[Vector2] = [
		Vector2(-1.0, -0.3), Vector2(-0.35, 0.6), Vector2(-0.2, 0.25), Vector2(0.25, 1.0), Vector2(0.3, 0.45), Vector2(1.1, 0.2), Vector2(0.35, -0.2), Vector2(0.1, 0.0), Vector2(-0.3, -0.45)]
	var shape := PackedVector2Array()
	for point: Vector2 in points:
		shape.append(point * Vector2(size, size * thick * 2.0))
	var order := Geometry2D.triangulate_polygon(shape)
	for index: int in range(0, order.size(), 3):
		var corner: Array[Vector3] = []
		for step: int in 3:
			corner.append(Vector3(shape[order[index + step]].x, shape[order[index + step]].y, 0.0))
		kit.triangle(corner[0], corner[1], corner[2], Color.WHITE)
		kit.triangle(corner[0], corner[2], corner[1], Color.WHITE)


func _flat() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.disable_fog = true
	return material


func _add(mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	if material != null:
		instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance
