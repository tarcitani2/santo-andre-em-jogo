class_name Traffic
extends Node3D
## Cars, a trolleybus and an articulated bus on the street of the loop, and a train behind it.

const LANE := 2.0
const CAR_COLORS: Array[Color] = [Color("fff3da"), Color("98c8ff"), Color("ff8a6b"), Color("8b8fa6"), Color("ffd34d"), Color("5fae7d")]
const SPEED := 1.5
const TRAIN_SPEED := 6.5
const TRAIN_EVERY := 24.0
const TRAIN_REACH := 48.0

var _circuit: Circuit
var _cars: Array[MeshInstance3D] = []
var _places: PackedFloat32Array = []
var _train: MeshInstance3D
var _train_time := TRAIN_EVERY - 6.0


func build(circuit: Circuit, rail_z: float) -> void:
	_circuit = circuit
	var length := circuit.length(LANE)
	var count := clampi(int(length / 9.0), 4, 14)
	for index: int in count:
		var kit := _draw_bus(index == 0) if index in [0, count / 2] else _draw_car(CAR_COLORS[index % CAR_COLORS.size()])
		var car := kit.node()
		add_child(car)
		_cars.append(car)
		_places.append(length * index / count)
	_train = _draw_train().node()
	_train.position = Vector3(-TRAIN_REACH, 0, rail_z)
	add_child(_train)


## Cars run against the walk, so they cross in front of whoever is on the pavement.
func _process(delta: float) -> void:
	for index: int in _cars.size():
		_places[index] -= SPEED * delta
		var here := _circuit.along(_places[index], LANE)
		var ahead := _circuit.along(_places[index] - 0.6, LANE)
		if not here.is_equal_approx(ahead):
			_cars[index].look_at_from_position(here, ahead, Vector3.UP, true)
	_train_time = fposmod(_train_time + delta, TRAIN_EVERY)
	_train.position.x = -TRAIN_REACH + _train_time * TRAIN_SPEED
	_train.visible = _train.position.x < TRAIN_REACH + 12.0


## Vehicles face +Z.
func _draw_car(color: Color) -> MeshKit:
	var kit := MeshKit.new()
	kit.box(Vector3(0, 0.08, 0), Vector3(0.56, 0.22, 1.1), color)
	kit.box(Vector3(0, 0.3, -0.05), Vector3(0.52, 0.2, 0.62), Palette.SLATE, Vector2(0.82, 0.68))
	kit.box(Vector3(0, 0.5, -0.05), Vector3(0.42, 0.03, 0.42), color)
	_draw_wheels(kit, 0.27, [-0.34, 0.34])
	return kit


func _draw_bus(trolley: bool) -> MeshKit:
	var kit := MeshKit.new()
	var cars := 1 if trolley else 2
	for part: int in cars:
		var z := -part * 1.75
		kit.box(Vector3(0, 0.1, z), Vector3(0.68, 0.34, 1.65), Palette.PAPER if trolley else Palette.STRIKE)
		kit.box(Vector3(0, 0.44, z), Vector3(0.69, 0.28, 1.6), Palette.SLATE)
		kit.box(Vector3(0, 0.72, z), Vector3(0.68, 0.14, 1.65), Color("2e86de") if trolley else Palette.PAPER)
		_draw_wheels(kit, 0.32, [z - 0.5, z + 0.5])
	if trolley:
		for side: float in [-0.12, 0.12]:
			kit.frame = Transform3D(Basis(Vector3.RIGHT, -0.55), Vector3(side, 0.86, -0.1))
			kit.box(Vector3.ZERO, Vector3(0.035, 1.0, 0.035), Palette.INK)
	else:
		kit.box(Vector3(0, 0.16, -0.875), Vector3(0.6, 0.6, 0.14), Palette.INK)
	return kit


func _draw_wheels(kit: MeshKit, half_width: float, axles: Array[float]) -> void:
	for axle: float in axles:
		for side: float in [-half_width, half_width]:
			kit.box(Vector3(side, 0.0, axle), Vector3(0.09, 0.2, 0.22), Palette.INK)


func _draw_train() -> MeshKit:
	var kit := MeshKit.new()
	for index: int in 5:
		var x := -index * 2.6
		kit.box(Vector3(x, 0.2, 0), Vector3(2.45, 0.85, 0.95), Color("d8382f"), Vector2(1.0, 0.9))
		kit.box(Vector3(x, 0.55, 0), Vector3(2.2, 0.3, 0.97), Palette.SLATE)
		kit.box(Vector3(x, 0.98, 0), Vector3(2.46, 0.09, 0.9), Palette.PAPER)
		kit.box(Vector3(x, 0.06, 0), Vector3(2.0, 0.14, 0.7), Palette.INK)
	return kit
