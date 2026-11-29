extends Control
## Pasek postępu (lojalność, zadania).

var frac := 0.0
var fill: Color = Pal.TUSZ
var back: Color = Pal.KARTON_2


func _init() -> void:
	custom_minimum_size = Vector2(0, 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), back)
	draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * clampf(frac, 0.0, 1.0), size.y)), fill)
