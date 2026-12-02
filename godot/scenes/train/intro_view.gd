extends Control
## Intro bez słów: widok z okna jadącego pociągu. Normalny świat (domy, ptaki, lasy), przystanek,
## ludzie wysiadają, pociąg rusza, błysk w linii horyzontu i ten sam przystanek oddala się w innym świecie:
## granatowo-fioletowe lasy, ptaki lecą do góry nogami, rozbite słońce z unoszącymi się odłamkami.
## Pomijane kliknięciem albo Esc. Po końcu (albo pominięciu) sygnał `finished`.

signal finished

const ArtScript = preload("res://scenes/train/world_art.gd")
const LOGICAL := Vector2i(480, 270)
const WIN := Rect2i(56, 28, 368, 168)
const V0 := 160.0             # prędkość pociągu (piksele bliskiego planu na sekundę)
const T_DECEL := 8.0
const D_DECEL := 3.5
const T_GO := 16.0
const A_GO := 4.0
const T_FLASH := 17.3
const T_END := 26.5
const FADE_IN := 1.2
const FADE_OUT := 1.6
const PEOPLE := 5

var t := 0.0
var done := false
var vp: SubViewport
var painter: Node2D
var screen: TextureRect
var S: Node
var art
var tex := {}
var _plat_p := 0.0
var _people: Array = []
var _birds: Array = []


func _ready() -> void:
	S = get_node("/root/Sprites")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	vp = SubViewport.new()
	vp.size = LOGICAL
	vp.disable_3d = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.snap_2d_transforms_to_pixel = true
	add_child(vp)
	painter = Node2D.new()
	painter.draw.connect(_paint)
	vp.add_child(painter)
	screen = TextureRect.new()
	screen.texture = vp.get_texture()
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(screen)
	art = ArtScript.new()
	_build()
	_plat_p = _s(T_DECEL + D_DECEL) + 240.0
	var r := RandomNumberGenerator.new()
	r.seed = 1913
	for i in PEOPLE:
		_people.append({"start": 12.0 + i * 0.75 + r.randf() * 0.3, "speed": r.randf_range(15.0, 21.0), "kind": i % 4, "lane": i % 2})
	for i in 6:
		_birds.append({"x": r.randf_range(0.0, 480.0), "y": r.randf_range(44.0, 92.0), "vx": r.randf_range(14.0, 26.0), "ph": r.randf() * TAU})
	grab_focus.call_deferred()


## Przewinięcie do chwili (testy, podglądy).
func seek(sec: float) -> void:
	t = clampf(sec, 0.0, T_END)
	painter.queue_redraw()


func skip() -> void:
	if done:
		return
	done = true
	finished.emit()


func _process(dt: float) -> void:
	if done:
		return
	t += dt
	painter.queue_redraw()
	if t >= T_END:
		skip()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		accept_event()
		skip()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or (InputMap.has_action("pauza") and event.is_action("pauza")):
			get_viewport().set_input_as_handled()
			skip()


# ---------- ruch pociągu ----------


## Droga pociągu w pikselach bliskiego planu: jazda, hamowanie, postój, ruszanie.
func _s(tt: float) -> float:
	if tt <= T_DECEL:
		return V0 * tt
	var s8 := V0 * T_DECEL
	if tt <= T_DECEL + D_DECEL:
		var u := (tt - T_DECEL) / D_DECEL
		return s8 + V0 * D_DECEL * (u - u * u / 2.0)
	var s_stop := s8 + V0 * D_DECEL / 2.0
	if tt <= T_GO:
		return s_stop
	if tt <= T_GO + A_GO:
		var w := (tt - T_GO) / A_GO
		return s_stop + V0 * A_GO * w * w / 2.0
	return s_stop + V0 * A_GO / 2.0 + V0 * (tt - T_GO - A_GO)


func _speed(tt: float) -> float:
	return (_s(tt + 0.02) - _s(tt)) / 0.02


func _alien() -> bool:
	return t >= T_FLASH + 0.18


# ---------- rysowanie ----------


func _layer(tx: Texture2D, off: float) -> void:
	var x := -floorf(fmod(off, 480.0))
	if x > 0.0:
		x -= 480.0
	painter.draw_texture(tx, Vector2(x, WIN.position.y))
	painter.draw_texture(tx, Vector2(x + 480.0, WIN.position.y))


func _paint() -> void:
	var ci := painter
	var s := _s(t)
	var alien := _alien()
	var k := "a" if alien else "n"
	var moving := _speed(t) > 8.0
	var bump := 1.0 if moving and int(s / 46.0) % 4 == 0 and fmod(s, 46.0) < 6.0 else 0.0
	ci.draw_rect(Rect2(0, 0, 480, 270), Color.BLACK)
	ci.draw_texture_rect(tex["sky_" + k], Rect2(WIN.position.x, WIN.position.y, WIN.size.x, WIN.size.y), false)
	if alien:
		var parts: Dictionary = art.sun_parts("#e4dcff", true)
		var sp := Vector2(150, 70)
		ci.draw_texture(parts.core, (sp + parts.off).round())
		var shards: Array = parts.shards
		for i in shards.size():
			var bob := Vector2(sin(t * 0.8 + i * 1.9) * 2.5, cos(t * 0.6 + i * 1.3) * 3.0)
			ci.draw_texture(shards[i], (sp + parts.spots[i] * 1.3 + bob).round())
	else:
		ci.draw_texture(tex.sun_n, Vector2(318, 50))
	_layer(tex["clouds_" + k], s * 0.05 + t * 4.0)
	_layer(tex["hills_" + k], s * 0.12)
	_layer(tex["town_" + k], s * 0.32)
	_draw_birds(alien)
	_layer(tex["forest_" + k], s * 0.6)
	_layer(tex["near_" + k], s * 0.9)
	var px := _plat_p - s
	if px > -200.0 and px < 680.0:
		ci.draw_texture(tex["plat_" + k], Vector2(roundf(px) - 150.0, WIN.position.y + 68.0 + bump))
		if not alien:
			_draw_people(px)
	_draw_flash()
	ci.draw_texture(tex.frame, Vector2(0, 0))
	# odblask na szybie przesuwa się lekko z ruchem
	var a := 0.0
	if t < FADE_IN:
		a = 1.0 - t / FADE_IN
	elif t > T_END - FADE_OUT:
		a = (t - (T_END - FADE_OUT)) / FADE_OUT
	if a > 0.0:
		ci.draw_rect(Rect2(0, 0, 480, 270), Color(0, 0, 0, clampf(a, 0.0, 1.0)))


func _draw_birds(alien: bool) -> void:
	for i in _birds.size():
		var b: Dictionary = _birds[i]
		var x := fmod(float(b.x) + t * float(b.vx) * (0.6 if alien else 1.0) - _s(t) * 0.25, 560.0)
		if x < 0.0:
			x += 560.0
		x -= 40.0
		var y := float(b.y) + sin(t * 1.3 + float(b.ph)) * 3.0
		var f := int(t * (5.0 if alien else 7.0) + float(b.ph) * 3.0) % 2
		var key := ("bird_a%d" if alien else "bird_n%d") % f
		painter.draw_texture(tex[key], Vector2(roundf(x), roundf(WIN.position.y + y - 28.0)))


func _draw_people(px: float) -> void:
	var ground := WIN.position.y + 68.0 + 86.0
	for i in _people.size():
		var p: Dictionary = _people[i]
		var tt := t - float(p.start)
		if tt <= 0.0:
			continue
		# wychodzą z drzwi (lewy brzeg okna) i idą peronem do schodów
		var x := px - 150.0 + 18.0 + tt * float(p.speed)
		var stairs := px - 150.0 + 262.0
		var a := 1.0
		if x > stairs:
			a = clampf(1.0 - (x - stairs) / 14.0, 0.0, 1.0)
		if a <= 0.0:
			continue
		var f := int(tt * 6.0) % 2
		var y := ground - 15.0 - float(p.lane) * 3.0 - (x - stairs if x > stairs else 0.0) * 0.5
		painter.draw_texture(tex["pp%d_%d" % [int(p.kind), f]], Vector2(roundf(x), roundf(y)), Color(1, 1, 1, a))


func _draw_flash() -> void:
	var d := t - T_FLASH
	if d < 0.0 or d > 0.75:
		return
	var y := WIN.position.y + 122.0
	var k := 1.0 - absf(d - 0.18) / 0.57 if d > 0.18 else d / 0.18
	k = clampf(k, 0.0, 1.0)
	var h := roundf(1.0 + k * 9.0)
	var x0 := float(WIN.position.x)
	var w := float(WIN.size.x)
	painter.draw_rect(Rect2(x0, y - h * 2.0, w, h * 4.0), Color(0.78, 0.7, 1.0, 0.18 * k))
	painter.draw_rect(Rect2(x0, y - h, w, h * 2.0), Color(0.88, 0.84, 1.0, 0.55 * k))
	painter.draw_rect(Rect2(x0, y - 1.0, w, 2.0), Color(1, 1, 1, minf(1.0, k * 1.4)))
	# poszarpane iskry wzdłuż linii
	for i in 18:
		var sx := x0 + fmod(i * 47.0 + d * 900.0, w)
		painter.draw_rect(Rect2(roundf(sx), roundf(y - 2.0 - (i % 3) * h * 0.4), 3, 1), Color(1, 1, 1, 0.8 * k))


# ---------- tekstury (raz) ----------


func _build() -> void:
	tex.frame = _frame()
	for alien in [false, true]:
		var k := "a" if alien else "n"
		tex["sky_" + k] = _sky(alien)
		tex["clouds_" + k] = _clouds(alien)
		tex["hills_" + k] = _hills(alien)
		tex["town_" + k] = _town(alien)
		tex["forest_" + k] = _forest(alien)
		tex["near_" + k] = _near(alien)
		tex["plat_" + k] = _platform(alien)
		for f in 2:
			tex["bird_%s%d" % [k, f]] = _bird(alien, f)
	var sun: Image = S.new_img(26, 26)
	S.E(sun, Color(0.96, 0.95, 0.92, 0.18), 13, 13, 13, 13)
	S.E(sun, Color("#f6f4ee"), 13, 13, 10, 10)
	S.E(sun, Color("#fbfaf7"), 11, 11, 6, 6)
	tex.sun_n = S.tex(sun)
	var coats := [["#5d6470", "#3a3e46"], ["#7a6e66", "#4a433e"], ["#56606e", "#2e333c"], ["#8a8580", "#4e4a46"]]
	for kind in 4:
		for f in 2:
			tex["pp%d_%d" % [kind, f]] = _person(Color(coats[kind][0]), Color(coats[kind][1]), f, kind)


func _sky(alien: bool) -> Texture2D:
	var a := Color("#0f1430") if alien else Color("#8197b8")
	var b := Color("#4a2f78") if alien else Color("#dadee6")
	var img: Image = S.new_img(1, WIN.size.y)
	for y in WIN.size.y:
		var k := roundf(float(y) / WIN.size.y * 10.0) / 10.0
		img.set_pixel(0, y, a.lerp(b, k))
	return S.tex(img)


func _clouds(alien: bool) -> Texture2D:
	var img: Image = S.new_img(480, WIN.size.y)
	var r := RandomNumberGenerator.new()
	r.seed = 5 if alien else 4
	var c := Color(0.42, 0.29, 0.6, 0.45) if alien else Color(0.94, 0.95, 0.97, 0.75)
	var c2 := Color(0.3, 0.2, 0.46, 0.35) if alien else Color(0.82, 0.85, 0.9, 0.7)
	for i in 7:
		var cx := r.randi_range(0, 480)
		var cy := r.randi_range(12, 60)
		for j in 4:
			var ex := cx + j * 9 - 12
			S.E(img, c2, ex % 480, cy + 2, 9, 4)
			S.E(img, c, ex % 480, cy, 8, 4 if not alien else 2)
	return S.tex(img)


func _hills(alien: bool) -> Texture2D:
	var img: Image = S.new_img(480, WIN.size.y)
	var c := Color("#2a2050") if alien else Color("#97a2ab")
	for x in 480:
		var h := 26 + roundi(sin(x * 0.0262) * 9 + sin(x * 0.071) * 4)
		S.R(img, c, x, 120 - h, 1, h + 48)
	return S.tex(img)


func _town(alien: bool) -> Texture2D:
	var img: Image = S.new_img(480, WIN.size.y)
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var wall := Color("#3a3150") if alien else Color("#a39a92")
	var roof := Color("#221c34") if alien else Color("#7b6f69")
	var win := Color("#c3aef0") if alien else Color("#5c5752")
	var x := 10
	while x < 460:
		var w := 18 + r.randi_range(0, 18)
		var h := 14 + r.randi_range(0, 18)
		var base := 132
		S.R(img, wall, x, base - h, w, h + 10)
		S.P(img, roof, [x - 2, base - h, x + w / 2.0, base - h - 9, x + w + 2, base - h])
		var wy := base - h + 4
		while wy < base - 2:
			var wx := x + 3
			while wx < x + w - 3:
				if r.randf() < (0.5 if alien else 0.8):
					S.R(img, win, wx, wy, 2, 3)
				wx += 6
			wy += 6
		if r.randf() < 0.18:
			# wieża
			S.R(img, wall, x + w / 2 - 3, base - h - 26, 6, 18)
			S.P(img, roof, [x + w / 2.0 - 5, base - h - 26, x + w / 2.0, base - h - 38, x + w / 2.0 + 5, base - h - 26])
		x += w + 26 + r.randi_range(0, 40)
	return S.tex(img)


func _forest(alien: bool) -> Texture2D:
	var img: Image = S.new_img(480, WIN.size.y)
	var r := RandomNumberGenerator.new()
	r.seed = 9
	var c1 := Color("#1e2350") if alien else Color("#5d6c62")
	var c2 := Color("#3a2a66") if alien else Color("#4b584f")
	var trunk := Color("#120e22") if alien else Color("#3e3833")
	var x := -4
	while x < 484:
		var h := 18 + r.randi_range(0, 20)
		var w := 8 + r.randi_range(0, 6)
		var base := 150
		var c := c1 if r.randf() < 0.55 else c2
		S.R(img, trunk, (x + w / 2) % 480, base - 4, 2, 6)
		for j in 3:
			var ty := base - 4 - j * (h / 3)
			S.P(img, c, [x, ty, x + w / 2.0, ty - h / 2.0, x + w, ty])
		if alien and r.randf() < 0.3:
			S.R(img, Color("#c3aef0"), x + w / 2, base - h / 2, 1, 1)
		x += w - 2 + r.randi_range(0, 5)
	S.R(img, c2, 0, 148, 480, 20)
	return S.tex(img)


func _near(alien: bool) -> Texture2D:
	var img: Image = S.new_img(480, WIN.size.y)
	var ground := Color("#17131f") if alien else Color("#6c7066")
	var ground2 := Color("#100d16") if alien else Color("#5a5e55")
	S.R(img, ground, 0, 156, 480, 12)
	S.R(img, ground2, 0, 162, 480, 6)
	for x in range(0, 480, 9):
		S.R(img, ground2, x, 156, 2, 2)
	var pole := Color("#08070b") if alien else Color("#3a3430")
	for x in [40, 280]:
		S.R(img, pole, x, 18, 3, 140)
		S.R(img, pole, x - 10, 26, 23, 2)
		S.R(img, pole, x - 8, 34, 19, 2)
	for i in 480:
		var y := 27 + roundi(abs(sin(float(i) / 240.0 * PI)) * 7.0)
		S.R(img, Color(pole.r, pole.g, pole.b, 0.6), i, y, 1, 1)
	return S.tex(img)


func _platform(alien: bool) -> Texture2D:
	var img: Image = S.new_img(300, 100)
	var slab := Color("#2c2638") if alien else Color("#8d8882")
	var edge := Color("#6a54a0") if alien else Color("#c9c4bc")
	var post := Color("#0e0c14") if alien else Color("#4e4843")
	var roof := Color("#3a2a5e") if alien else Color("#6e5f58")
	# peron
	S.R(img, slab, 0, 84, 300, 16)
	S.R(img, edge, 0, 84, 300, 2)
	S.R(img, S.shade(slab, -0.25), 0, 95, 300, 5)
	# wiata
	S.R(img, roof, 60, 22, 150, 6)
	S.R(img, S.shade(roof, -0.3), 60, 28, 150, 2)
	for x in [66, 134, 200]:
		S.R(img, post, x, 28, 4, 56)
	# ławka
	S.R(img, post, 110, 72, 40, 3)
	S.R(img, post, 112, 75, 2, 9)
	S.R(img, post, 146, 75, 2, 9)
	# tablica bez napisu
	S.R(img, post, 150, 30, 30, 12)
	S.R(img, Color("#c3aef0") if alien else Color("#d8d4cc"), 151, 31, 28, 10)
	S.R(img, post, 155, 35, 20, 2)
	# latarnia
	S.R(img, post, 236, 30, 2, 54)
	S.R(img, post, 232, 28, 10, 3)
	S.R(img, Color("#e4dcff") if alien else Color("#f2f0ea"), 234, 31, 6, 3)
	# schody w dół na końcu peronu
	for i in 5:
		S.R(img, S.shade(slab, -0.1 * i), 262 + i * 6, 84 + i * 3, 38 - i * 6, 3)
	return S.tex(img)


func _bird(alien: bool, f: int) -> Texture2D:
	var img: Image = S.new_img(9, 5)
	var c := Color("#0c0a12") if alien else Color("#2c2a2e")
	if f == 0:
		S.R(img, c, 0, 0, 2, 1)
		S.R(img, c, 2, 1, 2, 1)
		S.R(img, c, 4, 2, 1, 1)
		S.R(img, c, 5, 1, 2, 1)
		S.R(img, c, 7, 0, 2, 1)
	else:
		S.R(img, c, 0, 2, 2, 1)
		S.R(img, c, 2, 2, 5, 1)
		S.R(img, c, 7, 2, 2, 1)
		S.R(img, c, 4, 3, 1, 1)
	if alien:
		img.flip_y()   # ptaki lecą do góry nogami
	return S.tex(img)


func _person(coat: Color, dark: Color, f: int, kind: int) -> Texture2D:
	var img: Image = S.new_img(8, 16)
	var skin := Color("#cbb8b0")
	var hair: Color = [Color("#2a2228"), Color("#5c4e56"), Color("#8c8e99"), Color("#362b31")][kind]
	S.E(img, hair, 4, 2, 2, 2)
	S.R(img, skin, 3, 3, 2, 1)
	S.R(img, coat, 2, 5, 5, 6)
	S.R(img, dark, 6, 5, 1, 6)
	if kind == 1:
		S.R(img, dark, 1, 6, 1, 4)
	if f == 0:
		S.R(img, dark, 2, 11, 2, 5)
		S.R(img, dark, 5, 11, 2, 4)
	else:
		S.R(img, dark, 3, 11, 2, 4)
		S.R(img, dark, 4, 11, 2, 5)
	return S.tex(img)


## Wnętrze przedziału wokół dużego okna: aksamitne zasłony, parapet, stolik z biletem i kasownikiem.
func _frame() -> Texture2D:
	var g: Image = S.new_img(480, 270)
	S.R(g, art.K("wall"), 0, 0, 480, 270)
	for x in range(0, 480, 14):
		S.R(g, art.K("line"), x, 0, 1, 230)
		S.R(g, art.K("wall_l"), x + 1, 0, 1, 230)
	art._band(g, 0, 0, 480, 40, Color.BLACK, 0.6, 0.0)
	art._band(g, 0, 190, 480, 80, Color.BLACK, 0.0, 0.6)
	art._band(g, 0, 0, 90, 270, Color.BLACK, 0.5, 0.0, false)
	art._band(g, 390, 0, 90, 270, Color.BLACK, 0.0, 0.5, false)
	art._window(g, WIN.position.x, WIN.position.y, WIN.size.x, WIN.size.y, false)
	# zasłony po bokach
	art._curtain(g, WIN.position.x - 4, WIN.position.y - 2, 16, 150)
	art._curtain(g, WIN.position.x + WIN.size.x - 12, WIN.position.y - 2, 16, 150)
	S.R(g, art.K("velvet_d"), WIN.position.x - 6, WIN.position.y - 4, WIN.size.x + 12, 7)
	S.R(g, art.K("velvet"), WIN.position.x - 6, WIN.position.y - 4, WIN.size.x + 12, 5)
	S.R(g, art.K("velvet_l"), WIN.position.x - 6, WIN.position.y - 4, WIN.size.x + 12, 1)
	var sx := WIN.position.x - 6
	while sx < WIN.position.x + WIN.size.x + 6:
		S.R(g, art.K("silver"), sx + 3, WIN.position.y + 3, 1, 1)
		sx += 7
	# stolik pod oknem: bilet, kasownik i filiżanka
	S.R(g, art.K("wood_d"), 120, 226, 240, 6)
	S.R(g, art.K("wood"), 120, 226, 240, 4)
	S.R(g, art.K("wood_l"), 120, 226, 240, 1)
	S.R(g, art.K("paper"), 200, 220, 18, 7)
	S.R(g, Color("#9e97ad"), 202, 222, 10, 1)
	S.R(g, Color("#9e97ad"), 202, 224, 7, 1)
	S.R(g, Color("#0a090d"), 214, 221, 2, 2)
	S.R(g, art.K("silver"), 236, 222, 14, 3)
	S.R(g, Color("#4a3a6a"), 248, 223, 10, 2)
	S.R(g, Color("#e2deea"), 290, 216, 10, 10)
	S.R(g, Color("#c4c0cc"), 298, 218, 4, 4)
	S.R(g, Color("#3a2460"), 291, 217, 8, 2)
	return S.tex(g)
