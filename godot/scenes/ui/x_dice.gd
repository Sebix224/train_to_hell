extends Control
## Kości gry kartami (EXPANSION.md §1, §7).
## kind: "d6" (pipsy), "d9" (dziewięciokąt z liczbą), "track" (dwie małe kości: czerwona odejmuje, niebieska dodaje wiek;
## lecą na różną odległość, dalsza działa pierwsza). Prompt 14: kolory czerwony i niebieski z woli autorki (wyjątek od palety).

const PIPS := {1: [4], 2: [0, 8], 3: [0, 4, 8], 4: [0, 2, 6, 8], 5: [0, 2, 4, 6, 8], 6: [0, 2, 3, 5, 6, 8]}
const RED := Color("#a8343f")   # czerwona: odejmuje wiek (Prompt 14)
const BLUE := Color("#3d63b8")  # niebieska: dodaje wiek (Prompt 14)

var kind := "d6"
var value := 1
var label := ""            # podpis pod kością (np. nazwa losu)
var red_val := 11
var blue_val := 11
var red_dist := 0.5
var blue_dist := 0.5
var first := "red"
var anim := 1.0:
	set(v):
		anim = v
		queue_redraw()

var _box: StyleBoxFlat


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box = StyleBoxFlat.new()
	_box.bg_color = Pal.KARTON_3
	_box.set_corner_radius_all(9)
	_box.shadow_color = Color(0, 0, 0, 0.5)
	_box.shadow_size = 6
	_box.shadow_offset = Vector2(0, 6)
	_box.border_width_bottom = 5
	_box.border_color = Pal.KARTON_2


static func make_die(k: String, v: int, lbl: String = "") -> Control:
	var d = load("res://scenes/ui/x_dice.gd").new()
	d.kind = k
	d.value = v
	d.label = lbl
	d.custom_minimum_size = Vector2(78, 96) if k != "track" else Vector2(340, 74)
	return d


static func make_track(small: Array, first_color: String) -> Control:
	var d = load("res://scenes/ui/x_dice.gd").new()
	d.kind = "track"
	d.first = first_color
	for s in small:
		if str(s.get("color", "")) == "red":
			d.red_val = int(s.get("val", 11))
			d.red_dist = clampf(float(s.get("dist", 0.5)), 0.0, 1.0)
		else:
			d.blue_val = int(s.get("val", 11))
			d.blue_dist = clampf(float(s.get("dist", 0.5)), 0.0, 1.0)
	d.custom_minimum_size = Vector2(360, 78)
	return d


func roll(delay: float = 0.0, dur: float = 0.75) -> void:
	if Game.reduced_motion:
		anim = 1.0
		return
	anim = 0.0
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_property(self, "anim", 1.0, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	match kind:
		"d6":
			_draw_d6()
		"d9":
			_draw_d9()
		"track":
			_draw_track()


func _face_rect() -> Rect2:
	var s := minf(size.x, size.y - 20.0)
	return Rect2(Vector2((size.x - s) * 0.5, 0), Vector2(s, s))


func _begin_tumble(r: Rect2) -> void:
	var e := anim
	var off := Vector2(0, -70.0 * (1.0 - e))
	var rot := deg_to_rad(-240.0) * (1.0 - e)
	draw_set_transform(r.get_center() + off, rot, Vector2.ONE)


func _draw_d6() -> void:
	var r := _face_rect()
	_begin_tumble(r)
	var s := r.size
	_box.draw(get_canvas_item(), Rect2(-s * 0.5, s))
	var pad := s.x * 0.15
	var cell := (s.x - pad * 2.0) / 3.0
	var pr := s.x * 0.085
	for pi in PIPS[clampi(value, 1, 6)]:
		var i: int = int(pi)
		var cx: float = -s.x * 0.5 + pad + cell * (i % 3) + cell * 0.5
		var cy: float = -s.y * 0.5 + pad + cell * (i / 3) + cell * 0.5 - 2.0
		draw_circle(Vector2(cx, cy), pr, Pal.KREW)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_label()


func _draw_d9() -> void:
	var r := _face_rect()
	_begin_tumble(r)
	var rad := r.size.x * 0.5
	var pts := PackedVector2Array()
	for i in 9:
		var a := -PI * 0.5 + TAU * float(i) / 9.0
		pts.append(Vector2(cos(a), sin(a)) * rad)
	var shadow := PackedVector2Array()
	for p in pts:
		shadow.append(p + Vector2(0, 5))
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.45))
	draw_colored_polygon(pts, Pal.KARTON_3)
	var loop := pts.duplicate()
	loop.append(pts[0])
	draw_polyline(loop, Pal.KARTON_2, 3.0)
	var f: Font = Pal.font("dane")
	var fs := int(rad * 1.05)
	var txt := str(clampi(value, 1, 9))
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, Vector2(-w * 0.5, fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Pal.KREW)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_label()


func _draw_label() -> void:
	if label == "":
		return
	var f: Font = Pal.font("maszyna_b")
	var fs := 12
	var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, Vector2((size.x - w) * 0.5, size.y - 4.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Pal.KARTON_3 if anim >= 1.0 else Color(Pal.KARTON_3, anim))


func _draw_track() -> void:
	var w := size.x
	var base_y := size.y - 18.0
	draw_line(Vector2(0, base_y + 14), Vector2(w, base_y + 14), Color(Pal.KARTON_2, 0.35), 1.0)
	for i in 6:
		var x := 8.0 + (w - 60.0) * float(i) / 5.0
		draw_line(Vector2(x, base_y + 10), Vector2(x, base_y + 18), Color(Pal.KARTON_2, 0.35), 1.0)
	_small(RED, "−%d" % red_val, red_dist, 0.0, first == "red")
	_small(BLUE, "+%d" % blue_val, blue_dist, 0.12, first == "blue")


func _small(col: Color, txt: String, dist: float, lag: float, is_first: bool) -> void:
	var e := clampf((anim - lag) / maxf(0.01, 1.0 - lag), 0.0, 1.0)
	var s := 40.0
	var w := size.x
	var x := lerpf(4.0, 8.0 + (w - 60.0) * dist, e)
	var hop := absf(sin(e * PI * 2.0)) * (1.0 - e) * 26.0
	var y := size.y - 18.0 - s * 0.5 - hop
	var rot := (1.0 - e) * deg_to_rad(-540.0) * (0.7 + dist)
	draw_set_transform(Vector2(x + s * 0.5, y), rot, Vector2.ONE)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(6)
	sb.border_width_bottom = 4
	sb.border_color = col.darkened(0.35)
	sb.draw(get_canvas_item(), Rect2(Vector2(-s, -s) * 0.5, Vector2(s, s)))
	var f: Font = Pal.font("dane")
	var fs := 20
	var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, Vector2(-tw * 0.5, 7), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Pal.TUSZ if col.get_luminance() > 0.5 else Pal.KARTON_3)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if is_first and e >= 1.0:
		var lf: Font = Pal.font("maszyna_b")
		var lt := "pierwsza"
		var lw := lf.get_string_size(lt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(lf, Vector2(x + s * 0.5 - lw * 0.5, y - s * 0.5 - 4.0), lt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Pal.LAMPA)
