class_name GiftBoxes
extends Node3D
## The presents that the Christmas train left on the board, and how each one opens. Which spaces
## have one is up to the server; here they only stand, shine and burst.

const SHREDS := 26
const BURST_SECONDS := 1.1
const GLOW := Color("ffd24a")
## Clear of the name of the street and of whoever stands on it.
const PLACE := Vector3(0.18, 0.0, -0.13)

## While the train goes around, the show says where each box is.
var is_filmed := false

var _boxes: Dictionary[int, Node3D] = {}
var _golden := MatchData.NOBODY
## Boxes that somebody took in the last news and still did not get to.
var _expected: Dictionary[int, bool] = {}
var _time := 0.0

static var _halo: StandardMaterial3D


func clear() -> void:
	for box: Node3D in _boxes.values():
		box.queue_free()
	_boxes.clear()
	_expected.clear()


func refresh(data: MatchData, world_of: Callable) -> void:
	if is_filmed:
		return
	var wanted := data.gifts()
	for space: int in _boxes.keys():
		if space not in wanted and not _expected.has(space):
			_boxes[space].queue_free()
			_boxes.erase(space)
	show_all(wanted, data.golden_gift(), world_of)
	Table.set_snow(1.0 if data.has_train() else 0.0)


func show_all(wanted: Array[int], golden: int, world_of: Callable) -> void:
	_golden = golden
	for index: int in wanted.size():
		var space := wanted[index]
		if _boxes.has(space):
			continue
		var is_golden := space == _golden
		var box := TrainModel.gift(index, is_golden)
		box.position = world_of.call(space) + PLACE
		box.rotation.y = 0.35 * sin(index * 2.7)
		if is_golden:
			box.add_child(_shine())
		add_child(box)
		_boxes[space] = box


func box_of(space: int) -> Node3D:
	return _boxes.get(space)


func spaces() -> Array[int]:
	return _boxes.keys()


## It stays there until somebody walks up to it.
func expect(space: int) -> void:
	if _boxes.has(space):
		_expected[space] = true


## Jumps, bursts and leaves shreds of paper.
func open(space: int) -> void:
	_expected.erase(space)
	var box := _boxes.get(space) as Node3D
	if box == null:
		return
	_boxes.erase(space)
	if Preferences.calm:
		box.queue_free()
		return
	var tween := box.create_tween()
	tween.tween_property(box, ^"position:y", 0.75, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(box, ^"rotation:y", box.rotation.y + TAU, 0.42)
	tween.parallel().tween_property(box, ^"scale", Vector3.ONE * 1.7, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_burst.bind(box.position + Vector3(0, 0.6, 0), space))
	tween.tween_callback(box.queue_free)


func _process(delta: float) -> void:
	_time += delta
	if is_filmed or Preferences.calm:
		return
	for space: int in _boxes:
		if _expected.has(space):
			continue
		# One after the other, they jump a little to be noticed.
		var turn := fposmod(_time * 0.55 - space * 0.13, 1.0)
		var jump := sin(clampf(turn / 0.16, 0.0, 1.0) * PI)
		_boxes[space].position.y = jump * 0.16
		_boxes[space].scale = Vector3(1.0 + jump * 0.06, 1.0 - jump * 0.05 + (0.1 if turn < 0.16 else 0.0) * jump, 1.0 + jump * 0.06)


## A light behind the golden one, which can be seen from far away.
static func _shine() -> MeshInstance3D:
	if _halo == null:
		_halo = StandardMaterial3D.new()
		_halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_halo.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_halo.albedo_texture = FestiveLights.disc([Color(Color.WHITE, 0.85), Color(Color.WHITE, 0.25), Color(Color.WHITE, 0.0)], [0.0, 0.4, 1.0])
		_halo.albedo_color = GLOW
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 1.3
	quad.material = _halo
	var shine := MeshInstance3D.new()
	shine.mesh = quad
	shine.position.y = 0.16
	return shine


func _burst(at: Vector3, salt: int) -> void:
	var shreds := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 0.06)
	var paper := StandardMaterial3D.new()
	paper.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paper.vertex_color_use_as_albedo = true
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = paper
	shreds.mesh = quad
	shreds.amount = SHREDS
	shreds.one_shot = true
	shreds.explosiveness = 0.95
	shreds.lifetime = BURST_SECONDS
	shreds.direction = Vector3.UP
	shreds.spread = 70.0
	shreds.initial_velocity_min = 1.6
	shreds.initial_velocity_max = 3.4
	shreds.gravity = Vector3(0, -4.2, 0)
	shreds.angle_max = 360.0
	shreds.angular_velocity_min = -400.0
	shreds.angular_velocity_max = 400.0
	var colors := Gradient.new()
	colors.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	colors.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75])
	colors.colors = PackedColorArray([Palette.CLOCK, Kit.CREAM, TrainModel.WRAPS[posmod(salt, 6)], TrainModel.WRAPS[posmod(salt + 2, 6)]])
	shreds.color_initial_ramp = colors
	shreds.position = at
	add_child(shreds)
	shreds.emitting = true
	shreds.finished.connect(shreds.queue_free)
