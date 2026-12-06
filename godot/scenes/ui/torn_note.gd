extends MarginContainer
## Prompt 26 i odpowiedź autorki: notatka to stara, zniszczona kartka wyrwana z notesu. Każda inna:
## papier żółty w linie, szary w kratkę, żółty gładki albo szary gładki; poszarpane brzegi, plamy,
## zagięcia; pismo atramentem (pióro), ołówkiem albo długopisem, różnymi charakterami pisma.
## Wszystko wynika z klucza kartki, więc ta sama kartka zawsze wygląda tak samo.

const TextFmt = preload("res://scenes/ui/text_fmt.gd")

## Papier (odpowiedź autorki): żółty w linie, szary w kratkę, żółty gładki, szary gładki.
const PAPERS := [
	{"id": "zolty_linia", "c": Color("#dccb8f"), "rule": "line"},
	{"id": "szary_kratka", "c": Color("#bdbab3"), "rule": "grid"},
	{"id": "zolty", "c": Color("#d8c48a"), "rule": ""},
	{"id": "szary", "c": Color("#c4c1ba"), "rule": ""},
]
## Narzędzie i charakter pisma: kolor śladu, font, wielkość, rozmycie (atrament się rozlewa, ołówek ściera).
const TOOLS := [
	{"id": "atrament", "font": "pioro", "px": 21, "c": Color("#1c2142"), "bleed": 0.32},
	{"id": "dlugopis", "font": "dlugopis", "px": 18, "c": Color("#22388c"), "bleed": 0.12},
	{"id": "dlugopis", "font": "dlugopis_2", "px": 23, "c": Color("#1f2a5e"), "bleed": 0.1},
	{"id": "olowek", "font": "olowek", "px": 25, "c": Color("#3b3b40", 0.86), "bleed": 0.16},
	{"id": "olowek", "font": "olowek_2", "px": 19, "c": Color("#45454b", 0.82), "bleed": 0.14},
]

var seed_n := 0
var paper := Color("#dccb8f")
var rule := "line"
var tool: Dictionary = TOOLS[0]
var spiral := false        # wyrwana ze spirali: lewy brzeg z półokrągłymi dziurkami
var tear_top := true       # poszarpana góra (inaczej dół)
var corner := -1           # oderwany róg: 0 lewy górny … 3 lewy dolny, -1 brak
var _jag := PackedFloat32Array()
var _stains := []          # [{p, r, ring}]
var _fold := {}            # {a, b}
var _specks := PackedVector2Array()
var _main: Label = null


static func make(key: String, title: String, text: String, back: String = "") -> Control:
	var n = load("res://scenes/ui/torn_note.gd").new()
	n.setup(key)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_PASS
	n.add_child(col)
	var t: Dictionary = n.tool
	if title != "":
		col.add_child(ink(title, int(t.px) + 3, String(t.font), t.c, float(t.bleed)))
	if text != "":
		var parts: Array = TextFmt.split_small(text)
		var main := ink(TextFmt.lines(str(parts[0])), int(t.px), String(t.font), t.c, float(t.bleed))
		n._main = main
		col.add_child(main)
		if str(parts[1]) != "":
			col.add_child(ink(str(parts[1]), maxi(12, int(t.px) - 6), String(t.font), Color(t.c, t.c.a * 0.85), float(t.bleed)))
	if back != "":
		col.add_child(ink(back, int(t.px) + 4, String(t.font), t.c, float(t.bleed)))
	return n


## Ślad pisma: kolor narzędzia i lekkie rozmycie (obwódka w tym samym kolorze, przezroczysta).
static func ink(text: String, px: int, font: String, c: Color = Color("#1c2142"), bleed: float = 0.2) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", Pal.font(font))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(c.r, c.g, c.b, bleed))
	l.add_theme_constant_override("outline_size", 2 if bleed > 0.2 else 1)
	l.add_theme_constant_override("line_spacing", 2)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func setup(key: String) -> void:
	seed_n = absi(key.hash())
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var pp: Dictionary = PAPERS[rng.randi() % PAPERS.size()]
	paper = Color(pp.c).darkened(rng.randf_range(0.0, 0.12))
	rule = String(pp.rule)
	tool = TOOLS[rng.randi() % TOOLS.size()]
	spiral = rng.randf() < 0.4
	tear_top = rng.randf() < 0.7
	corner = rng.randi() % 4 if rng.randf() < 0.45 else -1
	_jag.clear()
	for i in 160:
		_jag.append(rng.randf())
	_stains.clear()
	for i in rng.randi_range(0, 2):
		_stains.append({"p": Vector2(rng.randf_range(0.15, 0.85), rng.randf_range(0.15, 0.85)), "r": rng.randf_range(14.0, 34.0), "ring": rng.randf() < 0.6})
	_fold = {}
	if rng.randf() < 0.65:
		var horiz := rng.randf() < 0.6
		var t := rng.randf_range(0.3, 0.7)
		_fold = {"a": Vector2(0.0, t) if horiz else Vector2(t, 0.0), "b": Vector2(1.0, t + rng.randf_range(-0.06, 0.06)) if horiz else Vector2(t + rng.randf_range(-0.06, 0.06), 1.0)}
	_specks.clear()
	for i in 90:
		_specks.append(Vector2(rng.randf(), rng.randf()))
	rotation = deg_to_rad(rng.randf_range(-1.8, 1.8))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("margin_left", 40 if spiral else 28)
	add_theme_constant_override("margin_right", 26)
	add_theme_constant_override("margin_top", 30)
	add_theme_constant_override("margin_bottom", 26)
	mouse_filter = Control.MOUSE_FILTER_PASS
	resized.connect(func(): pivot_offset = size * 0.5)
	queue_redraw()


func _j(i: int) -> float:
	return _jag[i % _jag.size()]


func _outline(w: float, h: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var c := 26.0
	# góra
	var steps := maxi(10, int(w / 7.0))
	if corner == 0:
		pts.append(Vector2(0, c))
		pts.append(Vector2(c, 0))
	else:
		pts.append(Vector2(0, (3.0 + 8.0 * _j(0)) if tear_top else 0.0))
	for i in range(1, steps):
		var x := w * float(i) / float(steps)
		if (corner == 0 and x < c) or (corner == 1 and x > w - c):
			continue
		pts.append(Vector2(x, (2.0 + 9.0 * _j(i) * (0.5 + 0.5 * _j(i + 50))) if tear_top else 0.6 * _j(i)))
	if corner == 1:
		pts.append(Vector2(w - c, 0))
		pts.append(Vector2(w, c))
	else:
		pts.append(Vector2(w, (3.0 + 8.0 * _j(7)) if tear_top else 0.0))
	# prawy brzeg: lekko nierówny
	var vs := maxi(6, int(h / 14.0))
	for i in range(1, vs):
		var y := h * float(i) / float(vs)
		if (corner == 1 and y < c) or (corner == 2 and y > h - c):
			continue
		pts.append(Vector2(w - 1.5 * _j(i + 20), y))
	# dół
	if corner == 2:
		pts.append(Vector2(w, h - c))
		pts.append(Vector2(w - c, h))
	else:
		pts.append(Vector2(w, h - ((3.0 + 8.0 * _j(11)) if not tear_top else 0.0)))
	for i in range(steps - 1, 0, -1):
		var x := w * float(i) / float(steps)
		if (corner == 2 and x > w - c) or (corner == 3 and x < c):
			continue
		pts.append(Vector2(x, h - ((2.0 + 9.0 * _j(i + 80)) if not tear_top else 0.6 * _j(i + 3))))
	if corner == 3:
		pts.append(Vector2(c, h))
		pts.append(Vector2(0, h - c))
	else:
		pts.append(Vector2(0, h - ((3.0 + 8.0 * _j(13)) if not tear_top else 0.0)))
	# lewy brzeg: po spirali zostają wyrwane półkola, inaczej lekko nierówny
	var ylo := (c if corner == 0 else 14.0) + 6.0
	var yhi := (h - c if corner == 3 else h - 14.0) - 2.0
	for i in range(vs - 1, 0, -1):
		var y := h * float(i) / float(vs)
		if y < ylo or y > yhi:
			continue
		if spiral:
			pts.append(Vector2(4.0 + 6.0 * _j(i + 30), y))
			pts.append(Vector2(1.0 + 2.0 * _j(i + 31), y - 5.0))
		else:
			pts.append(Vector2(1.5 * _j(i + 40), y))
	return pts


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 48.0 or h < 48.0:
		return
	var pts := _outline(w, h)
	# cień pod kartką
	var sh := PackedVector2Array()
	for p in pts:
		sh.append(p + Vector2(4, 5))
	draw_colored_polygon(sh, Color(0, 0, 0, 0.5))
	# papier ciemnieje od brzegów do środka (stary, pożółkły)
	draw_colored_polygon(pts, paper.darkened(0.16))
	for step in [[-5.0, 0.08], [-12.0, 0.0]]:
		var inner := Geometry2D.offset_polygon(pts, step[0], Geometry2D.JOIN_ROUND)
		if inner.size() == 1 and inner[0].size() >= 3 and not Geometry2D.triangulate_polygon(inner[0]).is_empty():
			draw_colored_polygon(inner[0], paper.darkened(step[1]))
	# ziarno papieru i drobne zabrudzenia
	for i in _specks.size():
		var sp: Vector2 = _specks[i]
		draw_rect(Rect2(Vector2(sp.x * w, sp.y * h), Vector2(1 + (i % 3), 1)), Color(paper.darkened(0.35), 0.18))
	# linie albo kratka, dopasowane do wysokości wiersza pisma
	var lh := 26.0
	var top := 30.0
	if _main != null:
		lh = maxf(16.0, float(_main.get_line_height()) + 2.0)
		top = _main.position.y + _main.get_parent().position.y
	var rule_c := Color("#5f6f9a", 0.38) if rule == "line" else Color("#6e7584", 0.32)
	if rule == "line":
		var y := top + lh * 0.86
		while y > 18.0:
			y -= lh
		y += lh
		while y < h - 10.0:
			draw_line(Vector2(6, y), Vector2(w - 6, y), rule_c, 1.0)
			y += lh
		var mx := 32.0 if spiral else 20.0
		draw_line(Vector2(mx, 8), Vector2(mx, h - 6), Color("#a8434b", 0.42), 1.0)
	elif rule == "grid":
		var gs := 13.0
		var gy := 12.0
		while gy < h - 8.0:
			draw_line(Vector2(6, gy), Vector2(w - 6, gy), rule_c, 1.0)
			gy += gs
		var gx := 10.0
		while gx < w - 6.0:
			draw_line(Vector2(gx, 10), Vector2(gx, h - 8), rule_c, 1.0)
			gx += gs
	# plamy (kubek, woda) i zagięcie
	for st in _stains:
		var c := Vector2(st.p.x * w, st.p.y * h)
		var r: float = st.r
		if bool(st.ring):
			draw_arc(c, r, 0.0, TAU, 40, Color("#6b4a26", 0.2), 3.0)
			draw_arc(c, r - 2.5, 0.4, TAU - 0.6, 36, Color("#6b4a26", 0.1), 2.0)
		else:
			draw_circle(c, r, Color("#7a5a33", 0.07))
			draw_circle(c + Vector2(r * 0.3, -r * 0.2), r * 0.6, Color("#7a5a33", 0.07))
	if not _fold.is_empty():
		var a := Vector2(_fold.a.x * w, _fold.a.y * h)
		var b := Vector2(_fold.b.x * w, _fold.b.y * h)
		var n := (b - a).orthogonal().normalized()
		draw_line(a, b, Color(1, 1, 1, 0.22), 1.5)
		draw_line(a + n * 1.5, b + n * 1.5, Color(0, 0, 0, 0.14), 1.5)
	# pożółkłe, ciemniejsze brzegi
	var ring := pts.duplicate()
	ring.append(pts[0])
	draw_polyline(ring, Color(paper.darkened(0.3), 0.55), 5.0)
	draw_polyline(ring, Color(paper.darkened(0.5), 0.6), 1.5)
	# resztki dziurek po spirali
	if spiral:
		var hy := 22.0
		while hy < h - 14.0:
			draw_circle(Vector2(14, hy), 3.2, Color(0, 0, 0, 0.55))
			hy += 20.0
