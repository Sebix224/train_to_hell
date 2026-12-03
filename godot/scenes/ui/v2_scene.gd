extends Control
## Scena fabularna z Cond.scene() (Prompt 1): naukowiec chwyta konduktora za rękę i mówi
## „Tylko w tobie jest nadzieja.”, potem gasną światła na sekundę, a po powrocie mignięcie.
## stage: "" | grab | dark. Rysowane proceduralnie w szarościach i fiolecie. Blokuje wejście.

const K = preload("res://scenes/ui/theme_kit.gd")

const SKIN := Color("#b9b2c2")        # dłoń konduktora
const SKIN_OLD := Color("#d2ccd8")    # starsza, bledsza dłoń naukowca
const COAT := Color("#e6e3ee")        # biały fartuch
const COAT_SHADE := Color("#b9b5c6")

var stage := ""
var t := 0.0
var text := ""
var _flick := 0.0
var _quote: Label


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _ready() -> void:
	_quote = K.lbl("", 40, Pal.KARTON_3, "gotyk", true)
	_quote.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_quote.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_quote.offset_left = -520
	_quote.offset_right = 520
	_quote.offset_top = 54
	_quote.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_quote.add_theme_color_override("font_shadow_color", Pal.CZERN)
	_quote.add_theme_constant_override("shadow_offset_y", 3)
	_quote.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quote.visible = false
	add_child(_quote)


func active() -> bool:
	return stage != ""


## sc = Cond.scene(): {} albo {kind, stage, t, text}.
func set_scene(sc: Dictionary) -> void:
	var st := str(sc.get("stage", ""))
	if st == "" and stage == "dark":
		_flick = 0.42   # światła wracają z mignięciem
	stage = st
	t = clampf(float(sc.get("t", 0.0)), 0.0, 1.0)
	if st == "grab":
		text = str(sc.get("text", ""))
		_quote.text = "„%s”" % text if text != "" else ""
		_quote.visible_ratio = clampf(t / 0.45, 0.0, 1.0)
	_quote.visible = st == "grab"
	mouse_filter = Control.MOUSE_FILTER_STOP if st != "" else Control.MOUSE_FILTER_IGNORE
	visible = st != "" or _flick > 0.0
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if stage != "" and (e is InputEventMouseButton or e is InputEventMouseMotion):
		accept_event()


func _process(delta: float) -> void:
	if _flick > 0.0:
		_flick -= delta
		if _flick <= 0.0 and stage == "":
			visible = false
		queue_redraw()
	elif stage == "grab":
		queue_redraw()


func _draw() -> void:
	if stage == "dark":
		draw_rect(Rect2(Vector2.ZERO, size), Color(Pal.CZERN, 1.0))
		return
	if stage == "":
		if _flick > 0.0:
			# mignięcie: światło wraca nierówno
			var k := int((0.42 - _flick) * 22.0)
			var a := 0.0 if k % 3 == 1 else clampf(_flick / 0.42, 0.0, 1.0) * 0.9
			draw_rect(Rect2(Vector2.ZERO, size), Color(Pal.CZERN, a))
		return
	_draw_grab()


# ---------------------------------------------------------------- chwyt

func _ease(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)


func _draw_grab() -> void:
	var s := maxf(0.55, minf(size.x, size.y) / 720.0)
	var e := _ease(t / 0.8)
	draw_rect(Rect2(Vector2.ZERO, size), Color(Pal.CZERN, 0.8 + 0.14 * e))
	# lekkie drżenie przy szarpnięciu
	var shake := Vector2.ZERO
	if t > 0.12 and t < 0.5:
		var ms := Time.get_ticks_msec()
		shake = Vector2(sin(ms / 23.0), cos(ms / 31.0)) * 3.0 * s
	# naukowiec: sylwetka z okularami po prawej, przybliża się
	var hs := Vector2(size.x * 0.79, size.y * 0.40) + Vector2(-60.0 * e, 0.0) * s
	var hr := 108.0 * s * (1.0 + 0.14 * e)
	_draw_scientist(hs, hr, s)
	# punkt chwytu przesuwa się w stronę naukowca (przyciąganie)
	var c := Vector2(size.x * 0.46, size.y * 0.60) + Vector2(lerpf(-40.0, 110.0, e), lerpf(16.0, -20.0, e)) * s + shake
	var a := Vector2(-80.0 * s, size.y + 90.0 * s)
	var dir := (c - a).normalized()
	var perp := Vector2(-dir.y, dir.x)
	# ręka konduktora: rękaw munduru, srebrny mankiet, otwarta dłoń
	_thick(a, c - dir * 22.0 * s, 78.0 * s, Pal.SUKNO.lightened(0.08), Pal.TUSZ)
	_thick(c - dir * 40.0 * s, c - dir * 18.0 * s, 82.0 * s, Pal.SREBRO.darkened(0.2), Pal.TUSZ_2)
	var hand := c + dir * 40.0 * s
	_ellipse(hand, 46.0 * s, 36.0 * s, dir.angle(), SKIN, Pal.TUSZ_2)
	var spread := [-0.32, -0.1, 0.1, 0.3]
	for i in 4:
		var off := perp * (float(i) - 1.5) * 17.0 * s
		var fd := dir.rotated(float(spread[i]) * (1.0 - 0.6 * e))
		_finger(hand + dir * 26.0 * s + off, fd, (50.0 - absf(float(i) - 1.5) * 8.0) * s, 15.0 * s, SKIN, Pal.TUSZ_2)
	_finger(hand - perp * 30.0 * s, dir.rotated(-1.0), 36.0 * s, 16.0 * s, SKIN, Pal.TUSZ_2)
	# ręka naukowca: biały fartuch od ramienia sylwetki, dłoń zaciśnięta na nadgarstku
	var grip := c - dir * 4.0 * s
	var b := hs + Vector2(30.0, 250.0) * s
	var sd := (grip - b).normalized()
	_thick(b, grip - sd * 36.0 * s, 96.0 * s, COAT, COAT_SHADE)
	var mid := b.lerp(grip, 0.45)
	draw_line(mid - Vector2(-sd.y, sd.x) * 12.0 * s, mid + sd * 70.0 * s, COAT_SHADE, 2.0)
	_thick(grip - sd * 54.0 * s, grip - sd * 34.0 * s, 70.0 * s, Pal.TUSZ_2, Pal.TUSZ)
	_ellipse(grip - sd * 8.0 * s, 40.0 * s, 32.0 * s, sd.angle(), SKIN_OLD, Pal.TUSZ_2)
	# palce owinięte wokół nadgarstka (w poprzek ręki konduktora)
	var down := perp if perp.y > 0.0 else -perp
	for i in 4:
		var base := grip + dir * ((float(i) - 1.5) * 15.0 * s) - down * 14.0 * s
		var ln := (54.0 - absf(float(i) - 1.5) * 6.0) * s * (0.85 + 0.15 * e)
		_finger(base, down, ln, 14.0 * s, SKIN_OLD, Pal.TUSZ_2)
		draw_line(base + down * ln * 0.55 - dir * 6.0 * s, base + down * ln * 0.55 + dir * 6.0 * s, Pal.TUSZ_2, 1.5)
	_finger(grip - down * 18.0 * s + dir * 18.0 * s, -down.rotated(0.4), 30.0 * s, 15.0 * s, SKIN_OLD, Pal.TUSZ_2)


func _draw_scientist(hs: Vector2, hr: float, s: float) -> void:
	var dark := Color(Pal.CZERN.lightened(0.04), 0.96)
	# ramiona i fartuch
	var sh := PackedVector2Array([
		hs + Vector2(-hr * 1.9, hr * 3.2), hs + Vector2(-hr * 1.5, hr * 1.35), hs + Vector2(-hr * 0.45, hr * 0.95),
		hs + Vector2(hr * 0.45, hr * 0.95), hs + Vector2(hr * 1.5, hr * 1.35), hs + Vector2(hr * 1.9, hr * 3.2)])
	draw_colored_polygon(sh, Color(Pal.SCIANA_2, 0.98))
	# fartuch: jasne klapy na ciemnej sylwetce
	var lap_l := PackedVector2Array([hs + Vector2(-hr * 0.5, hr * 0.95), hs + Vector2(-hr * 0.08, hr * 2.4), hs + Vector2(-hr * 0.95, hr * 3.2), hs + Vector2(-hr * 1.35, hr * 1.3)])
	var lap_r := PackedVector2Array([hs + Vector2(hr * 0.5, hr * 0.95), hs + Vector2(hr * 0.08, hr * 2.4), hs + Vector2(hr * 0.95, hr * 3.2), hs + Vector2(hr * 1.35, hr * 1.3)])
	draw_colored_polygon(lap_l, Color(COAT_SHADE, 0.55))
	draw_colored_polygon(lap_r, Color(COAT_SHADE, 0.55))
	draw_polyline(sh, Color(COAT, 0.3), 2.0)
	# głowa
	draw_circle(hs, hr, dark)
	draw_arc(hs, hr, PI * 0.9, PI * 2.1, 40, Color(Pal.KARTON_2, 0.35), 2.0)
	# siwe włosy: miękkie, rzadkie kosmyki opadające przy skroniach (bez „aureoli” nad czubkiem)
	for side in [-1.0, 1.0]:
		for k in 3:
			var a0 := PI * (1.0 + 0.06 * k) if side < 0 else PI * (2.0 - 0.06 * k)
			var p0 := hs + Vector2(cos(a0), sin(a0)) * hr * 0.98
			var mid := p0 + Vector2(side * hr * 0.12, hr * 0.12)
			var p1 := p0 + Vector2(side * hr * 0.06, hr * (0.34 + 0.08 * k))
			draw_polyline(PackedVector2Array([p0, mid, p1]), Color(Pal.KARTON_2, 0.45), maxf(1.5, 2.0 * s))
	# okulary: dwa szkła z odblaskiem
	var gl := 0.27 * hr
	for side in [-1.0, 1.0]:
		var gc := hs + Vector2(side * hr * 0.36, hr * 0.02)
		draw_circle(gc, gl, Color(Pal.LILIA, 0.18))
		draw_arc(gc, gl, 0.0, TAU, 28, Pal.LILIA, maxf(2.0, 3.0 * s))
		draw_arc(gc, gl * 0.62, PI * 1.1, PI * 1.55, 8, Color(Pal.BIEL, 0.8), maxf(1.5, 2.0 * s))
	draw_line(hs + Vector2(-hr * 0.09, 0), hs + Vector2(hr * 0.09, 0), Pal.LILIA, maxf(2.0, 3.0 * s))


# ---------------------------------------------------------------- pomocniki rysowania

func _thick(a: Vector2, b: Vector2, w: float, col: Color, edge: Color) -> void:
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x) * w * 0.5
	draw_colored_polygon(PackedVector2Array([a + n, b + n, b - n, a - n]), col)
	draw_line(a + n, b + n, edge, 2.0)
	draw_line(a - n, b - n, edge, 2.0)


func _ellipse(c: Vector2, rx: float, ry: float, rot: float, col: Color, edge: Color) -> void:
	var pts := PackedVector2Array()
	for i in 28:
		var ang := TAU * float(i) / 28.0
		pts.append(c + Vector2(cos(ang) * rx, sin(ang) * ry).rotated(rot))
	draw_colored_polygon(pts, col)
	pts.append(pts[0])
	draw_polyline(pts, edge, 2.0)


func _finger(base: Vector2, dir: Vector2, length: float, w: float, col: Color, edge: Color) -> void:
	var tip := base + dir.normalized() * length
	_thick(base, tip, w, col, edge)
	draw_circle(tip, w * 0.5, col)
	draw_arc(tip, w * 0.5, dir.angle() - PI * 0.5, dir.angle() + PI * 0.5, 10, edge, 2.0)
