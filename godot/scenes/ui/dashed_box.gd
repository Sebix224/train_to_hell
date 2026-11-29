extends StyleBox
## Przerywana ramka: wygląd przycisku, którego nie da się kliknąć.

var color := Color("#5b4d38")
var dash := 4.0
var gap := 3.0
var width := 1.0


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var r := rect.grow(-width * 0.5)
	var a := r.position
	var b := Vector2(r.end.x, r.position.y)
	var c := r.end
	var d := Vector2(r.position.x, r.end.y)
	_line(to_canvas_item, a, b)
	_line(to_canvas_item, b, c)
	_line(to_canvas_item, c, d)
	_line(to_canvas_item, d, a)


func _line(ci: RID, a: Vector2, b: Vector2) -> void:
	var length := a.distance_to(b)
	if length <= 0.0:
		return
	var dir := (b - a) / length
	var t := 0.0
	while t < length:
		var e := minf(t + dash, length)
		RenderingServer.canvas_item_add_line(ci, a + dir * t, a + dir * e, color, width)
		t += dash + gap
