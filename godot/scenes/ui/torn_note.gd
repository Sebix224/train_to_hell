extends MarginContainer
## Prompt 26: notatka to dosłownie urwana kartka z notesu. Każda wygląda trochę inaczej
## (odcień papieru, poszarpana krawędź, linie albo kratka, dziurki po spirali, lekki obrót).
## Ciemny tusz na jasnym papierze: od razu widać, że to kartka, a nie rozmowa ani dziennik.

const TextFmt = preload("res://scenes/ui/text_fmt.gd")

var seed_n := 0
var paper := Pal.KARTON
var lined := true
var holes := false
var tear_top := true
var _jag: PackedFloat32Array = PackedFloat32Array()


static func make(key: String, title: String, text: String, back: String = "") -> Control:
	var n = load("res://scenes/ui/torn_note.gd").new()
	n.setup(key)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_PASS
	n.add_child(col)
	if title != "":
		var t := Label.new()
		t.text = title
		t.add_theme_font_override("font", Pal.font("maszyna_b"))
		t.add_theme_font_size_override("font_size", 15)
		t.add_theme_color_override("font_color", Pal.TUSZ)
		col.add_child(t)
	if text != "":
		var parts: Array = TextFmt.split_small(text)
		col.add_child(ink(TextFmt.lines(str(parts[0])), 15, "maszyna"))
		if str(parts[1]) != "":
			col.add_child(ink(str(parts[1]), 11, "maszyna"))
	if back != "":
		col.add_child(ink(back, 18, "gotyk"))
	return n


static func ink(text: String, px: int, font: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", Pal.font(font))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", Pal.TUSZ if px >= 13 else Pal.TUSZ_2)
	l.add_theme_constant_override("line_spacing", 6)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func setup(key: String) -> void:
	seed_n = absi(key.hash())
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var tints := [Pal.KARTON, Pal.KARTON_3, Pal.KARTON_2.lightened(0.25), Pal.SREBRO.lightened(0.35), Pal.LILIA.lightened(0.55)]
	paper = tints[rng.randi() % tints.size()]
	lined = rng.randf() < 0.7
	holes = rng.randf() < 0.45
	tear_top = rng.randf() < 0.75
	_jag.clear()
	for i in 64:
		_jag.append(rng.randf())
	rotation = deg_to_rad(rng.randf_range(-1.6, 1.6))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("margin_left", 30 if holes else 20)
	add_theme_constant_override("margin_right", 18)
	add_theme_constant_override("margin_top", 22)
	add_theme_constant_override("margin_bottom", 18)
	mouse_filter = Control.MOUSE_FILTER_PASS
	resized.connect(func(): pivot_offset = size * 0.5)
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 32.0 or h < 32.0:
		return
	var pts := PackedVector2Array()
	var steps := maxi(8, int(w / 9.0))
	# urwana krawędź (góra albo dół), pozostałe proste
	if tear_top:
		for i in steps + 1:
			var x := w * float(i) / float(steps)
			pts.append(Vector2(x, 2.0 + 7.0 * _jag[i % _jag.size()]))
		pts.append(Vector2(w, h))
		pts.append(Vector2(0, h))
	else:
		pts.append(Vector2(0, 0))
		pts.append(Vector2(w, 0))
		for i in range(steps, -1, -1):
			var x := w * float(i) / float(steps)
			pts.append(Vector2(x, h - 2.0 - 7.0 * _jag[i % _jag.size()]))
	# cień pod kartką
	var sh := PackedVector2Array()
	for p in pts:
		sh.append(p + Vector2(3, 4))
	draw_colored_polygon(sh, Color(Pal.CZERN, 0.55))
	draw_colored_polygon(pts, paper)
	# linie albo kratka
	var line_c := Color(Pal.GRANAT, 0.22)
	var y := 30.0
	while y < h - 8.0:
		draw_line(Vector2(6, y), Vector2(w - 6, y), line_c, 1.0)
		y += 19.0 if lined else 12.0
	if not lined:
		var x := 12.0
		while x < w - 6.0:
			draw_line(Vector2(x, 14), Vector2(x, h - 8), line_c, 1.0)
			x += 12.0
	else:
		# margines
		var mx := 24.0 if holes else 14.0
		draw_line(Vector2(mx, 10), Vector2(mx, h - 6), Color(Pal.KREW_2, 0.45), 1.0)
	# dziurki po spirali
	if holes:
		var hy := 22.0
		while hy < h - 10.0:
			draw_circle(Vector2(10, hy), 3.5, Pal.SCIANA_2)
			hy += 22.0
	# zagięty róg
	var c := 12.0
	draw_colored_polygon(PackedVector2Array([Vector2(w - c, h), Vector2(w, h - c), Vector2(w, h)]), Color(Pal.CZERN, 0.6))
	draw_colored_polygon(PackedVector2Array([Vector2(w - c, h), Vector2(w, h - c), Vector2(w - c, h - c)]), paper.darkened(0.18))
