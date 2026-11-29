extends PanelContainer
## Kartonikowy bilet z wyciętymi półkolami po bokach.

var bg: Color = Pal.KARTON
var notch: Color = Pal.SCIANA
var radius := 6.0


func _init() -> void:
	var sb := StyleBoxEmpty.new()
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	add_theme_stylebox_override("panel", sb)
	mouse_filter = Control.MOUSE_FILTER_PASS


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), bg)
	draw_circle(Vector2(0, size.y * 0.5), radius, notch)
	draw_circle(Vector2(size.x, size.y * 0.5), radius, notch)
