extends Control
## Nakładka omdlenia (QTE): ekran gaśnie, duża dłoń z liśćmi kwiatu. Każde kliknięcie to rozcieranie
## liści na skroniach (Cond.qte_click). Stan czyta z Cond.faint():
## {state: none|warning|fainted, t, need, done, time, mode: click|key|arrow, key, med: krople|lisc|"", symptom}.
## Prompt 6: zamiast przycisku czasem trzeba wciskać literę albo strzałkę (widać ją na dużym klawiszu).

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
var _wrong := 0.0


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
		var sym := str(fd.get("symptom", ""))
		_top.text = sym if sym != "" else V.line(["faint", "warn"], _seed, "Robi ci się ciemno przed oczami")
		_hint.text = hint_text(fd)
		_count.text = "%d / %d" % [done, need]
		_count.visible = true
	else:
		_top.text = "Zemdlałeś"
		_hint.text = "Pociąg jedzie dalej bez ciebie."
		_count.visible = false
	queue_redraw()


## Podpowiedź pod objawem: czym się ratujesz i co trzeba wciskać.
static func hint_text(fd: Dictionary) -> String:
	var med := ""
	match str(fd.get("med", "lisc")):
		"krople":
			med = "Krople z kwiatu: kilka kropli na język."
		"wyciag":
			med = "Wyciąg z liści."
		"lisc":
			med = "Rozcieraj liść kwiatu na skroniach."
		_:
			med = "Nie masz liści. Rozcieraj skronie gołymi palcami, to trwa dłużej."
	var how := "Klikaj!"
	match str(fd.get("mode", "click")):
		"key":
			how = "Wciskaj szybko klawisz %s!" % str(fd.get("key", "")).to_upper()
		"arrow":
			var names := {"left": "w lewo", "right": "w prawo", "up": "w górę", "down": "w dół"}
			how = "Wciskaj szybko strzałkę %s!" % str(names.get(str(fd.get("key", "")), ""))
	return med + " " + how


func mode() -> String:
	return str(f.get("mode", "click"))


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		click("click")
		accept_event()


## input: "click" (mysz), "space", "key:F", "arrow:left". Zły klawisz miga na czerwono i nic nie daje.
func click(input: String = "click") -> void:
	if state != "warning":
		return
	var hit = V.c("qte_click", [input], true)
	if typeof(hit) == TYPE_BOOL and not hit:
		_wrong = 0.45
		queue_redraw()
		return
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
	_wrong = maxf(0.0, _wrong - delta)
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
	_draw_cap(c + Vector2(minf(230.0, size.x * 0.3), -10.0))
	# pasek czasu
	var w := minf(420.0, size.x * 0.6)
	var r := Rect2(Vector2(size.x * 0.5 - w * 0.5, size.y - 46.0), Vector2(w, 8.0))
	draw_rect(r, Color(Pal.KARTON_2, 0.25))
	var left := _left()
	draw_rect(Rect2(r.position, Vector2(w * left, 8.0)), Pal.KARTON_3 if left > 0.3 else Pal.ZLE)


## Duży klawisz z tym, co trzeba wciskać: przycisk myszy, litera albo strzałka. Wciśnięcie go „wgniata”.
func _draw_cap(c: Vector2) -> void:
	var r := Rect2(c - Vector2(46, 46) + Vector2(0, _rub * 5.0), Vector2(92, 92))
	var face := Pal.KARTON_3 if _wrong <= 0.0 else Pal.ZLE
	draw_rect(Rect2(r.position + Vector2(0, 8), r.size), Pal.TUSZ_2)
	draw_rect(r, face)
	draw_rect(r, Pal.TUSZ, false, 3.0)
	var ink := Pal.TUSZ
	var m := mode()
	var key := str(f.get("key", ""))
	var mid := r.get_center()
	if m == "arrow":
		var dirs := {"left": Vector2.LEFT, "right": Vector2.RIGHT, "up": Vector2.UP, "down": Vector2.DOWN}
		var dir: Vector2 = dirs.get(key, Vector2.RIGHT)
		var nrm := Vector2(-dir.y, dir.x)
		var tip := mid + dir * 30.0
		var back := mid - dir * 28.0
		draw_line(back, mid + dir * 4.0, ink, 12.0)
		draw_colored_polygon(PackedVector2Array([tip, mid + dir * 2.0 + nrm * 22.0, mid + dir * 2.0 - nrm * 22.0]), ink)
		return
	var font := get_theme_default_font()
	var txt := key.to_upper() if m == "key" else "KLIK"
	var fs := 58 if m == "key" else 26
	if font != null:
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		draw_string(font, Vector2(mid.x - tw.x * 0.5, mid.y + fs * 0.35), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	if m == "click":
		# zarys myszy z wciśniętym lewym przyciskiem
		var mr := Rect2(mid + Vector2(-12, -40), Vector2(24, 18))
		draw_rect(mr, ink, false, 2.0)
		draw_rect(Rect2(mr.position, Vector2(12, 8)), ink)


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
	var med := str(f.get("med", "lisc"))
	if med == "":
		return   # gołe palce: bez liści i kwiatu
	if med == "krople" or med == "wyciag":
		# buteleczka kropli z kwiatem na etykiecie
		var b := c + Vector2(0, 6) * s
		draw_rect(Rect2(b + Vector2(-16, -30) * s, Vector2(32, 52) * s), Pal.SREBRO.darkened(0.2))
		draw_rect(Rect2(b + Vector2(-7, -44) * s, Vector2(14, 14) * s), Pal.TUSZ_2)
		draw_rect(Rect2(b + Vector2(-12, -14) * s, Vector2(24, 20) * s), Pal.KARTON_3)
		_flower(b + Vector2(0, -4) * s, 7.0 * s)
		return
	# liście kwiatu na dłoni
	var leaf := Pal.SNIEDZ
	var spin := Time.get_ticks_msec() / 900.0
	for i in 7:
		var a := float(i) / 7.0 * TAU + spin * 0.2
		var p := c + Vector2(cos(a) * 34.0, sin(a) * 26.0 + 20.0) * s
		_leaf(p, 22.0 * s, a + 0.6, leaf.darkened(0.15 * float(i % 3)))
	# kwiat żółto-fioletowy (Prompt 6)
	_flower(c + Vector2(0, 18) * s, 13.0 * s)


## Żółto-fioletowy kwiat: fioletowe płatki, złoty środek (drobny detal, wyjątek od palety za słowami autora).
func _flower(p: Vector2, r: float) -> void:
	for i in 5:
		var a := TAU * float(i) / 5.0 - PI * 0.5
		draw_circle(p + Vector2(cos(a), sin(a)) * r * 0.7, r * 0.55, Pal.FIOLET.lightened(0.15))
	draw_circle(p, r * 0.42, Pal.ZLOTO)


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
