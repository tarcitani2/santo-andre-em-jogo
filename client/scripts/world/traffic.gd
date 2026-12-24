class_name Traffic
extends Node3D
## Cars and a trolleybus around the board, and a train that passes now and then.

const CAR_COLORS: Array[Color] = [Color("e9edf2"), Color("9fb2c4"), Color("5d6b80"), Color("8fc3a1"), Color("d9a0c0"), Color("f3f3f0")]
const SPEED := 1.15
const TRAIN_SPEED := 5.0
const TRAIN_EVERY := 26.0
const TRAIN_REACH := 46.0

var _cars: Array[MeshInstance3D] = []
var _places: PackedFloat32Array = []
var _train: MeshInstance3D
var _train_time := TRAIN_EVERY - 7.0
var _half := 0.0


func build(road: float, width: float, rail: float) -> void:
	_half = road + width * 0.22
	var length := _half * 8.0
	var count := clampi(int(length / 6.5), 4, 12)
	for index: int in count:
		var kit := _draw_trolleybus() if index == 0 else _draw_car(CAR_COLORS[index % CAR_COLORS.size()])
		var car := kit.node()
		add_child(car)
		_cars.append(car)
		_places.append(length * index / count)
	_train = _draw_train().node()
	_train.position = Vector3(-TRAIN_REACH, 0, rail)
	add_child(_train)


func _process(delta: float) -> void:
	for index: int in _cars.size():
		_places[index] = fposmod(_places[index] + SPEED * delta, _half * 8.0)
		var here := _on_ring(_places[index])
		var ahead := _on_ring(_places[index] + 0.45)
		_cars[index].position = here
		if not here.is_equal_approx(ahead):
			_cars[index].look_at_from_position(here, ahead, Vector3.UP, true)
	_train_time = fposmod(_train_time + delta, TRAIN_EVERY)
	_train.position.x = -TRAIN_REACH + _train_time * TRAIN_SPEED
	_train.visible = _train.position.x < TRAIN_REACH


## Distance along a square, starting at the front left corner.
func _on_ring(distance: float) -> Vector3:
	var side := _half * 2.0
	var along := fposmod(distance, side * 4.0)
	var rest := fposmod(along, side)
	match int(along / side):
		0:
			return Vector3(-_half + rest, 0, _half)
		1:
			return Vector3(_half, 0, _half - rest)
		2:
			return Vector3(_half - rest, 0, -_half)
	return Vector3(-_half, 0, -_half + rest)


## Vehicles face +Z.
func _draw_car(color: Color) -> MeshKit:
	var kit := MeshKit.new()
	kit.box(Vector3(0, 0.03, 0), Vector3(0.36, 0.15, 0.74), color)
	kit.box(Vector3(0, 0.18, -0.04), Vector3(0.33, 0.14, 0.42), Color("3d4b5e"), Vector2(0.82, 0.7))
	_draw_wheels(kit, 0.18, [-0.23, 0.23])
	return kit


func _draw_trolleybus() -> MeshKit:
	var kit := MeshKit.new()
	kit.box(Vector3(0, 0.05, 0), Vector3(0.44, 0.2, 1.7), Palette.PLATE)
	kit.box(Vector3(0, 0.25, 0), Vector3(0.45, 0.2, 1.66), Color("3d4b5e"))
	kit.box(Vector3(0, 0.45, 0), Vector3(0.44, 0.08, 1.7), Palette.ENAMEL)
	for side: float in [-0.09, 0.09]:
		kit.frame = Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(side, 0.52, 0.1))
		kit.box(Vector3.ZERO, Vector3(0.025, 0.7, 0.025), Palette.ASPHALT)
	kit.frame = Transform3D.IDENTITY
	_draw_wheels(kit, 0.2, [-0.55, 0.55])
	return kit


func _draw_wheels(kit: MeshKit, half_width: float, axles: Array[float]) -> void:
	for axle: float in axles:
		for side: float in [-half_width, half_width]:
			kit.box(Vector3(side, -0.02, axle), Vector3(0.06, 0.14, 0.15), Palette.ASPHALT)


func _draw_train() -> MeshKit:
	var kit := MeshKit.new()
	for index: int in 5:
		var x := -index * 2.5
		var color := Color("aeb9c6") if index > 0 else Palette.BRUSH
		kit.box(Vector3(x, 0.12, 0), Vector3(2.35, 0.75, 0.85), color, Vector2(1.0, 0.88))
		kit.box(Vector3(x, 0.45, 0), Vector3(2.1, 0.24, 0.87), Color("3d4b5e"))
		kit.box(Vector3(x, 0.02, 0), Vector3(1.9, 0.12, 0.7), Palette.ASPHALT)
	return kit
