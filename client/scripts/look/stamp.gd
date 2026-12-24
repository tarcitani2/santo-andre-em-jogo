class_name Stamp
extends SubViewport
## A drawing with thousands of strokes that rarely changes. It is painted once, at the real
## pixels of the screen, and from then on it costs a single picture per frame.

## Children of it are painted too, and each one keeps its strokes until it asks for new ones.
var canvas := Control.new()
var _margin := 0.0


static func create(paint := Callable(), margin := 0.0) -> Stamp:
	var stamp := Stamp.new()
	stamp.disable_3d = true
	stamp.transparent_bg = true
	stamp.size_2d_override_stretch = true
	stamp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	stamp._margin = margin
	if paint.is_valid():
		stamp.canvas.draw.connect(paint.bind(stamp.canvas))
	stamp.canvas.position = Vector2.ONE * margin
	stamp.add_child(stamp.canvas)
	return stamp


## Paints again, for an area of this size in the units of the interface.
func refresh(area: Vector2) -> void:
	var whole := (area + Vector2.ONE * _margin * 2.0).max(Vector2.ONE * 2.0)
	var zoom := (get_parent() as Control).get_viewport().get_stretch_transform().get_scale()
	size_2d_override = Vector2i(whole.ceil())
	size = Vector2i((Vector2(size_2d_override) * zoom).ceil())
	canvas.size = area
	canvas.queue_redraw()
	render_target_update_mode = SubViewport.UPDATE_ONCE


func draw_on(target: CanvasItem) -> void:
	target.draw_texture_rect(get_texture(), Rect2(Vector2.ONE * -_margin, Vector2(size_2d_override)), false)
