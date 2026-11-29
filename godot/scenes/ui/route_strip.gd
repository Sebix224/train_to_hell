extends Control
## Trasa pięciu stacji z markerem pociągu (HUD).


func _init() -> void:
	custom_minimum_size = Vector2(260, 40)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var line_col := Color(Pal.KARTON_2, 0.45)
	var x := 0.0
	while x < w:
		draw_line(Vector2(x, 12), Vector2(minf(x + 5.0, w), 12), line_col, 2.0)
		x += 9.0
	var r = Game.run
	var here := -1
	if r != null and r.phase != "travel":
		here = (int(r.station) - 1) % 5
	var font := Pal.font("maszyna")
	var compact := w < 420.0
	for i in 5:
		var st: Dictionary = Data.stations[i]
		var c := Vector2((i + 0.5) / 5.0 * w, 12)
		var on := here == i
		if on:
			draw_circle(c, 13, Color(Pal.LAMPA, 0.22))
		if st.kind == "demon":
			draw_rect(Rect2(c - Vector2(8, 8), Vector2(16, 16)), Pal.KREW_2)
			draw_rect(Rect2(c - Vector2(9, 9), Vector2(18, 18)), Pal.KREW_2, false, 1.0)
		elif st.kind == "black":
			draw_circle(c, 8, Pal.CZERN)
			draw_arc(c, 9, 0, TAU, 24, Pal.LAMPA, 1.0)
		else:
			draw_circle(c, 8, Pal.KARTON)
			draw_arc(c, 9, 0, TAU, 24, Pal.KARTON_2, 1.0)
		if not compact:
			var col := Pal.LAMPA if on else Pal.KARTON_2
			var tw := font.get_string_size(st.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string(font, Vector2(c.x - tw * 0.5, 36), st.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)
	if r != null:
		var travel: bool = r.phase == "travel"
		var pos := int(r.station) if travel else int(r.station) - 1
		var t := 0.0
		if travel:
			t = clampf(float(r.t) / maxf(0.001, float(r.legDur)), 0.0, 1.0)
		var p := fposmod(float(pos) - (1.0 if travel else 0.0) + 0.5 + t, 5.0)
		var mx := p / 5.0 * w
		draw_rect(Rect2(mx - 14, 4, 28, 16), Color(Pal.LAMPA, 0.18))
		draw_rect(Rect2(mx - 11, 7, 22, 10), Pal.LAMPA)
		draw_rect(Rect2(mx - 8, 9, 4, 3), Pal.TUSZ)
		draw_rect(Rect2(mx - 2, 9, 4, 3), Pal.TUSZ)
		draw_rect(Rect2(mx + 4, 9, 4, 3), Pal.TUSZ)
