extends Control
## Pasek postępu (lojalność, zadania).

var frac := 0.0
var fill: Color = Pal.INK
var back: Color = Pal.SCIANA_2
## Fioletowe światło na pasku (0..1), np. gdy pasek energii dojdzie do 100 s.
var glow := 0.0
var glow_col: Color = Pal.LILIA


func _init() -> void:
	custom_minimum_size = Vector2(0, 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if glow > 0.0:
		for i in 4:
			var g := 2.0 + 2.0 * i
			var c := glow_col
			c.a = 0.6 * glow / float(i + 1)
			draw_rect(Rect2(Vector2(-g, -g), size + Vector2(g, g) * 2.0), c)
	draw_rect(Rect2(Vector2.ZERO, size), back)
	draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * clampf(frac, 0.0, 1.0), size.y)), fill.lerp(glow_col, 0.6 * glow))
