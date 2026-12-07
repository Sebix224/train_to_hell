extends Control
## Prompt 32: trasa stałych przystanków 2–17 z markerem pociągu (HUD). Pociąg jedzie tam i z powrotem.


func _init() -> void:
	custom_minimum_size = Vector2(260, 40)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _process(_dt: float) -> void:
	queue_redraw()


func _x(no: int, w: float) -> float:
	var a := Data.route_first()
	var b := Data.route_last()
	return (float(no - a) + 0.5) / float(b - a + 1) * w


func _draw() -> void:
	var w := size.x
	var line_col := Color(Pal.KARTON_2, 0.45)
	var x := 0.0
	while x < w:
		draw_line(Vector2(x, 12), Vector2(minf(x + 5.0, w), 12), line_col, 2.0)
		x += 9.0
	var r = Game.run
	var here_no := -1
	if r != null and r.phase != "travel":
		here_no = Data.stop_no(int(r.station))
	var font := Pal.font("maszyna")
	for no in range(Data.route_first(), Data.route_last() + 1):
		var st: Dictionary = Data.stop_info(no)
		var c := Vector2(_x(no, w), 12)
		var on := here_no == no
		if on:
			draw_circle(c, 9, Color(Pal.LAMPA, 0.22))
		if st.kind == "demon":
			draw_rect(Rect2(c - Vector2(5, 5), Vector2(10, 10)), Pal.KREW_2)
		elif st.kind == "black":
			draw_circle(c, 5, Pal.CZERN)
			draw_arc(c, 6, 0, TAU, 16, Pal.LAMPA, 1.0)
		else:
			draw_circle(c, 5, Pal.KARTON)
			draw_arc(c, 6, 0, TAU, 16, Pal.KARTON_2, 1.0)
	# nazwa bieżącego albo następnego przystanku pod paskiem
	if r != null:
		var travel: bool = r.phase == "travel"
		var a_no := Data.stop_no(int(r.station))
		var b_no := Data.stop_no(Game.next_station_n())
		var t := 0.0
		if travel:
			t = clampf(float(r.t) / maxf(0.001, float(r.legDur)), 0.0, 1.0)
		var mx := lerpf(_x(a_no, w), _x(b_no, w), t)
		var label: String = String(Data.stop_info(b_no if travel else a_no).name)
		var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(font, Vector2(clampf(mx - tw * 0.5, 0.0, maxf(0.0, w - tw)), 36), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Pal.LAMPA)
		draw_rect(Rect2(mx - 12, 4, 24, 16), Color(Pal.LAMPA, 0.18))
		draw_rect(Rect2(mx - 9, 7, 18, 10), Pal.LAMPA)
		draw_rect(Rect2(mx - 6, 9, 3, 3), Pal.TUSZ)
		draw_rect(Rect2(mx - 1, 9, 3, 3), Pal.TUSZ)
		draw_rect(Rect2(mx + 4, 9, 3, 3), Pal.TUSZ)
