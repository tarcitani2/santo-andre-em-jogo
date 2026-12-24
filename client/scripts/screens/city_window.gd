class_name CityWindow
extends TextureRect
## The opening through which every screen sees the city. The 3D is drawn only at this size, in
## real pixels, so the match does not pay for what the board covers.

var stage: Stage

@onready var _viewport: SubViewport = $City


func _ready() -> void:
	stage = $City/Stage
	texture = _viewport.get_texture()
	resized.connect(_fit)
	get_viewport().size_changed.connect(_fit)
	_fit()


func show_in(area: Rect2) -> void:
	position = area.position
	size = area.size


func _fit() -> void:
	var zoom := get_viewport().get_stretch_transform().get_scale()
	_viewport.size = Vector2i((size * zoom).round()).max(Vector2i(2, 2))
