extends Control
## Nakładka omdlenia (QTE): ekran gaśnie, duża dłoń z liśćmi kwiatu. Każde kliknięcie to rozcieranie
## liści na skroniach (Cond.qte_click). Stan czyta z Cond.faint(): {state: none|warning|fainted, t, need, done, time}.

const K = preload("res://scenes/ui/theme_kit.gd")
const V = preload("res://scenes/ui/v2_kit.gd")

var state := "none"
var f: Dictionary = {}
var _rub := 0.0
var _bits: Array = []
var _top: Label
var _hint: Label
var _count: Label
var _vig: TextureRect
var _seed := 0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	visible = false


func _ready() -> void:
	var grad := Gradient.new()
	grad.set_color(0, Color(Pal.CZERN, 0.0))
	grad.set_color(1, Color(Pal.CZERN, 1.0))
	grad.add_point(0.55, Color(Pal.CZERN, 0.35))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.05, 1.05)
	gt.width = 128
	gt.height = 128
	_vig = TextureRect.new()
	_vig.texture = gt
	_vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vig.stretch_mode = TextureRect.STRETCH_SCALE
	_vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_vig)

	var col := K.vbox(6)
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.offset_left = -330
	col.offset_right = 330
	col.offset_top = 40
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top = K.lbl("", 34, Pal.KARTON_3, "gotyk", true)
	_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_top.add_theme_color_override("font_shadow_color", Pal.CZERN)
	_top.add_theme_constant_override("shadow_offset_y", 2)
	col.add_child(_top)
	_hint = K.lbl("", 15, Pal.KARTON, "maszyna", true)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_hint)
	add_child(col)

	_count = K.lbl("", 46, Pal.KARTON_3, "dane")
	_count.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_count.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_count.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_count.offset_left = -200
	_count.offset_right = 200
	_count.offset_bottom = -64
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_count)


func set_state(fd: Dictionary) -> void:
	var st := str(fd.get("state", "none"))
	if st != state:
		_seed = randi()
		if st == "warning":
			_bits.clear()
	state = st
	f = fd
	visible = st == "warning" or st == "fainted"
	if not visible:
		return
	var need := maxi(1, int(fd.get("need", 12)))
	var done := clampi(int(fd.get("done", 0)), 0, need)
	if st == "warning":
		_top.text = V.line(["faint", "warn"], _seed, "Robi ci się ciemno przed oczami")
		_hint.text = "Klikaj szybko! Rozcieraj liście kwiatu na skroniach. (Spacja też działa)"
		_count.text = "%d / %d" % [done, need]
		_count.visible = true
	else:
		_top.text = "Zemdlałeś"
		_hint.text = "Pociąg jedzie dalej bez ciebie."
		_count.visible = false
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		click()
		accept_event()


func click() -> void:
	if state != "warning":
		return
	V.c("qte_click")
	_rub = 1.0
	var c := _hand_center()
	for i in 5:
		var a := randf_range(-PI, 0.0)
		_bits.append({"p": c + Vector2(randf_range(-30, 30), randf_range(-70, -20)), "v": Vector2(cos(a), sin(a)) * randf_range(60, 190), "life": 0.7, "r": randf_range(2.5, 5.0), "rot": randf() * TAU})
	if _bits.size() > 80:
		_bits = _bits.slice(_bits.size() - 80)
	set_state(V.cd("faint"))


func _process(delta: float) -> void:
	if not visible:
		return
	_rub = maxf(0.0, _rub - delta * 4.0)
	for b in _bits:
		b.p += b.v * delta
		b.v.y += 260.0 * delta
		b.life -= delta
		b.rot += delta * 6.0
	_bits = _bits.filter(func(b): return b.life > 0.0)
	queue_redraw()


func _hand_center() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.58)


func _left() -> float:
	var tm := maxf(0.001, float(f.get("time", 4.0)))
	return clampf(1.0 - float(f.get("t", 0.0)) / tm, 0.0, 1.0)


func _draw() -> void:
	var dark := 0.62
	if state == "warning":
		dark = lerpf(0.55, 0.9, 1.0 - _left())
	elif state == "fainted":
		dark = 0.96
	draw_rect(Rect2(Vector2.ZERO, size), Color(Pal.CZERN, dark))
	if state != "warning":
		return
	var c := _hand_center()
	var wob := sin(Time.get_ticks_msec() / 28.0) * 10.0 * _rub
	_draw_hand(c + Vector2(wob, -_rub * 6.0), minf(size.x, size.y) / 720.0)
	for b in _bits:
		var col := Color(Pal.SNIEDZ, clampf(b.life / 0.7, 0.0, 1.0))
		_leaf(b.p, b.r, b.rot, col)
	# pasek czasu
	var w := minf(420.0, size.x * 0.6)
	var r := Rect2(Vector2(size.x * 0.5 - w * 0.5, size.y - 46.0), Vector2(w, 8.0))
	draw_rect(r, Color(Pal.KARTON_2, 0.25))
	var left := _left()
	draw_rect(Rect2(r.position, Vector2(w * left, 8.0)), Pal.KARTON_3 if left > 0.3 else Pal.ZLE)


## Dłoń (wnętrze, palce w górę) z garścią liści kwiatu.
func _draw_hand(c: Vector2, s: float) -> void:
	s = maxf(0.6, s)
	var skin := Pal.KARTON_2
	var shade := Pal.KARTON_2.darkened(0.25)
	var line := Pal.TUSZ_2
	# nadgarstek i dłoń
	draw_rect(Rect2(c + Vector2(-46, 60) * s, Vector2(92, 120) * s), shade)
	var palm := PackedVector2Array()
	for i in 24:
		var a := TAU * float(i) / 24.0
		palm.append(c + Vector2(cos(a) * 78.0, sin(a) * 70.0 + 18.0) * s)
	draw_colored_polygon(palm, skin)
	draw_polyline(palm + PackedVector2Array([palm[0]]), line, 2.0)
	# palce
	var fingers := [[-58, -40, 20, 88, -0.18], [-22, -70, 21, 108, -0.05], [16, -72, 21, 112, 0.04], [52, -52, 19, 94, 0.15]]
	for fd in fingers:
		var base: Vector2 = c + Vector2(fd[0], fd[1] + 60) * s
		var ang: float = fd[4]
		var len: float = float(fd[3]) * s
		var wd: float = float(fd[2]) * s
		var dir := Vector2(sin(ang), -cos(ang))
		var tip := base + dir * len
		var nrm := Vector2(dir.y, -dir.x) * wd * 0.5
		var poly := PackedVector2Array([base - nrm, base + nrm, tip + nrm, tip - nrm])
		draw_colored_polygon(poly, skin)
		draw_circle(tip, wd * 0.5, skin)
		draw_line(base - nrm, tip - nrm, line, 2.0)
		draw_line(base + nrm, tip + nrm, line, 2.0)
	# kciuk
	var tb := c + Vector2(70, 40) * s
	var tdir := Vector2(0.85, -0.55).normalized()
	var tt := tb + tdir * 70.0 * s
	var tn := Vector2(tdir.y, -tdir.x) * 11.0 * s
	draw_colored_polygon(PackedVector2Array([tb - tn, tb + tn, tt + tn, tt - tn]), skin)
	draw_circle(tt, 11.0 * s, skin)
	# liście kwiatu na dłoni
	var leaf := Pal.SNIEDZ
	var spin := Time.get_ticks_msec() / 900.0
	for i in 7:
		var a := float(i) / 7.0 * TAU + spin * 0.2
		var p := c + Vector2(cos(a) * 34.0, sin(a) * 26.0 + 20.0) * s
		_leaf(p, 22.0 * s, a + 0.6, leaf.darkened(0.15 * float(i % 3)))
	# kwiat (fiolet)
	draw_circle(c + Vector2(0, 18) * s, 13.0 * s, Pal.SUKNO.lightened(0.35))
	draw_circle(c + Vector2(0, 18) * s, 6.0 * s, Pal.KARTON_3)


func _leaf(p: Vector2, r: float, rot: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 12:
		var t := float(i) / 11.0
		var x := lerpf(-r, r, t)
		var y := sin(t * PI) * r * 0.42
		pts.append(p + Vector2(x, y).rotated(rot))
	for i in range(10, 0, -1):
		var t := float(i) / 11.0
		var x := lerpf(-r, r, t)
		var y := -sin(t * PI) * r * 0.42
		pts.append(p + Vector2(x, y).rotated(rot))
	if pts.size() >= 3:
		draw_colored_polygon(pts, col)
		draw_line(p + Vector2(-r, 0).rotated(rot), p + Vector2(r, 0).rotated(rot), col.darkened(0.35), 1.0)
