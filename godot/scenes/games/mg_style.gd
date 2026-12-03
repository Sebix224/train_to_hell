extends RefCounted
## Wygląd gier z demonem (port minigames.css): bordowe sukno, kartonowe przyciski, tekstury z cache.

## Wygrana (nazwa zostaje dla zgodności): jasny fiolet. Przegrana: szary atrament (Pal.TUSZ_2).
const WIN_GREEN := Color("#6b46b0")
const LOSE_GREY := Color("#4a4458")
const SHADOW := Color(0.04, 0.035, 0.055, 0.65)
const DEMON_PIP := Color("#c3aef0")

static var _theme: Theme
static var _tex := {}
static var _fv := {}


## Wymuszenie trybu bez animacji (testy). W grze decyduje Game.reduced_motion.
static var force_reduced := false


static func reduced() -> bool:
	return force_reduced or Game.get("reduced_motion") == true


static func font(role: String) -> Font:
	return Pal.font(role)


## Font z dodatkowym odstępem liter (CSS letter-spacing).
static func spaced(role: String, spacing: int) -> Font:
	var key := role + str(spacing)
	if not _fv.has(key):
		var fv := FontVariation.new()
		fv.base_font = Pal.font(role)
		fv.spacing_glyph = spacing
		_fv[key] = fv
	return _fv[key]


static func sb(bg: Color, border: Color = Color(0, 0, 0, 0), bw: int = 0, radius: int = 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	return s


static func _btn_box(bg: Color, border: Color, shadow_y: int, pressed: bool) -> StyleBoxFlat:
	var s := sb(bg, border, 1, 3)
	s.shadow_color = Color(0.04, 0.035, 0.055, 0.7)
	s.shadow_size = 1
	s.shadow_offset = Vector2(0, shadow_y)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 10 if pressed else 8
	s.content_margin_bottom = 6 if pressed else 8
	return s


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = Pal.font("maszyna")
	t.default_font_size = 15

	t.set_color("font_color", "Label", Pal.KARTON)
	t.set_font("font", "Label", Pal.font("maszyna"))
	t.set_font_size("font_size", "Label", 15)

	# Przycisk kartonowy (.mg-btn)
	var bf := Pal.font("maszyna_b")
	for ty in ["Button", "MgGhost"]:
		t.set_font("font", ty, bf)
		t.set_font_size("font_size", ty, 15)
	t.set_stylebox("normal", "Button", _btn_box(Pal.KARTON, Pal.TUSZ, 3, false))
	t.set_stylebox("hover", "Button", _btn_box(Pal.LAMPA, Pal.TUSZ, 3, false))
	t.set_stylebox("pressed", "Button", _btn_box(Pal.LAMPA, Pal.TUSZ, 1, true))
	t.set_stylebox("hover_pressed", "Button", _btn_box(Pal.LAMPA, Pal.TUSZ, 1, true))
	var dis := _btn_box(Color(Pal.KARTON_2, 0.55), Color(Pal.TUSZ, 0.5), 0, false)
	dis.shadow_size = 0
	t.set_stylebox("disabled", "Button", dis)
	var focus := sb(Color(0, 0, 0, 0), Pal.LAMPA, 3, 5)
	focus.draw_center = false
	focus.set_expand_margin_all(4)
	t.set_stylebox("focus", "Button", focus)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(c, "Button", Pal.TUSZ)
	t.set_color("font_disabled_color", "Button", Pal.TUSZ_2)

	# Przycisk widmowy (.mg-btn--ghost)
	t.set_type_variation("MgGhost", "Button")
	var g_normal := _btn_box(Color(0, 0, 0, 0), Pal.KARTON_2, 3, false)
	t.set_stylebox("normal", "MgGhost", g_normal)
	t.set_stylebox("hover", "MgGhost", _btn_box(Pal.LAMPA, Pal.KARTON_2, 3, false))
	t.set_stylebox("pressed", "MgGhost", _btn_box(Pal.LAMPA, Pal.KARTON_2, 1, true))
	t.set_stylebox("hover_pressed", "MgGhost", _btn_box(Pal.LAMPA, Pal.KARTON_2, 1, true))
	t.set_color("font_color", "MgGhost", Pal.KARTON)
	t.set_color("font_focus_color", "MgGhost", Pal.KARTON)
	for c in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(c, "MgGhost", Pal.TUSZ)

	# Przycisk rysowany samodzielnie (karta, koperta, bilet)
	t.set_type_variation("MgPlain", "Button")
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		t.set_stylebox(st, "MgPlain", empty)

	_theme = t
	return t


## Sukno: tło całej gry.
static func felt_box() -> StyleBoxFlat:
	var s := sb(Pal.SUKNO, Color(0.04, 0.035, 0.055, 0.55), 2, 8)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 14
	s.content_margin_bottom = 14
	return s


## Ramka stołu (.mg-table).
static func table_box() -> StyleBoxFlat:
	var s := sb(Color(0, 0, 0, 0.08), Color(Pal.LAMPA, 0.22), 1, 6)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	return s


static func result_box() -> StyleBoxFlat:
	var s := sb(Pal.KARTON, Pal.TUSZ, 2, 2)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 8
	s.content_margin_bottom = 10
	return s


# ---------------------------------------------------------------- tekstury

## Szum na sukno (feTurbulence z CSS): czarne ziarno z alfą do 0,34.
static func noise_tex() -> Texture2D:
	if _tex.has("noise"):
		return _tex.noise
	var n := 160
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var coarse := PackedFloat32Array()
	coarse.resize(41 * 41)
	for i in coarse.size():
		coarse[i] = r.randf()
	for y in n:
		for x in n:
			var cx := x / 4.0
			var cy := y / 4.0
			var x0 := int(cx) % 40
			var y0 := int(cy) % 40
			var fx := cx - floorf(cx)
			var fy := cy - floorf(cy)
			var a := lerpf(coarse[y0 * 41 + x0], coarse[y0 * 41 + x0 + 1], fx)
			var b := lerpf(coarse[(y0 + 1) * 41 + x0], coarse[(y0 + 1) * 41 + x0 + 1], fx)
			var v := lerpf(a, b, fy) * 0.5 + r.randf() * 0.5
			img.set_pixel(x, y, Color(0, 0, 0, v * 0.34))
	var tex := ImageTexture.create_from_image(img)
	_tex.noise = tex
	return tex


static func _radial(key: String, inner: Color, outer: Color, center: Vector2, radius: float) -> Texture2D:
	if _tex.has(key):
		return _tex[key]
	var g := Gradient.new()
	g.set_color(0, inner)
	g.set_color(1, outer)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = center
	gt.fill_to = center + Vector2(radius, 0)
	gt.width = 256
	gt.height = 256
	_tex[key] = gt
	return gt


## Zimna, liliowa poświata lampy nad stołem.
static func glow_tex() -> Texture2D:
	return _radial("glow", Color(0.76, 0.68, 0.94, 0.09), Color(0.76, 0.68, 0.94, 0.0), Vector2(0.5, 0.42), 0.66)


## Winieta (box-shadow inset 70px).
static func vignette_tex() -> Texture2D:
	if _tex.has("vig"):
		return _tex.vig
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	g.colors = PackedColorArray([Color(0.04, 0.035, 0.055, 0.0), Color(0.04, 0.035, 0.055, 0.08), Color(0.04, 0.035, 0.055, 0.6)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.08, 0.5)
	gt.width = 256
	gt.height = 256
	_tex.vig = gt
	return gt


static func _corner_alpha(x: int, y: int, w: int, h: int, r: float) -> float:
	var px := x + 0.5
	var py := y + 0.5
	var cx := clampf(px, r, w - r)
	var cy := clampf(py, r, h - r)
	var d := Vector2(px - cx, py - cy).length()
	return clampf(r - d + 0.5, 0.0, 1.0)


## Zaokrąglony prostokąt z gradientem (rysowany w 2x dla ostrości przy skalowaniu okna).
## kind: face | back | die | die_demon | env | env_flap | ticket
static func rounded(kind: String, w: int, h: int) -> Texture2D:
	var key := "%s_%d_%d" % [kind, w, h]
	if _tex.has(key):
		return _tex[key]
	var sw := w * 2
	var sh := h * 2
	var img := Image.create(sw, sh, false, Image.FORMAT_RGBA8)
	var radius := 12.0
	match kind:
		"die", "die_demon":
			radius = sw * 0.14
		"env", "ticket":
			radius = 6.0
		"env_flap":
			radius = 0.0
	for y in sh:
		for x in sw:
			var c := _pixel(kind, x, y, sw, sh)
			if radius > 0.0:
				c.a *= _corner_alpha(x, y, sw, sh, radius)
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	_tex[key] = tex
	return tex


static func _diag(x: int, y: int, w: int, h: int, deg: float) -> float:
	# Pozycja wzdłuż gradientu CSS o kącie deg (0 = w górę, 90 = w prawo), 0..1
	var a := deg_to_rad(deg)
	var dir := Vector2(sin(a), -cos(a))
	var half := absf(w * dir.x) * 0.5 + absf(h * dir.y) * 0.5
	var p := Vector2(x - w * 0.5, y - h * 0.5)
	return clampf((p.dot(dir) / maxf(1.0, half) + 1.0) * 0.5, 0.0, 1.0)


static func _pixel(kind: String, x: int, y: int, w: int, h: int) -> Color:
	match kind:
		"face":
			return Color("#e7e4ee").lerp(Pal.KARTON, _diag(x, y, w, h, 160))
		"back":
			var bw := 6
			if x < bw or y < bw or x >= w - bw or y >= h - bw:
				return Pal.KARTON_2
			var c := Pal.KREW
			# kratka: dwa ukośne wzory
			if posmod(x + y, 14) < 4:
				c = c.lerp(Pal.CZERN, 0.32)
			if posmod(x - y, 14) < 2:
				c = c.lerp(Pal.LAMPA, 0.22)
			return c
		"die":
			return Color("#e6e3ec").lerp(Pal.KARTON_2, _diag(x, y, w, h, 145))
		"die_demon":
			return Color("#2a2040").lerp(Pal.CZERN, _diag(x, y, w, h, 145))
		"env":
			return Pal.KARTON.lerp(Pal.KARTON_2, float(y) / h)
		"env_flap":
			return Color("#bdb7c9").lerp(Color("#a59fb3"), float(y) / h)
		"ticket":
			return Color("#dcd8e6").lerp(Pal.KARTON_2, _diag(x, y, w, h, 170))
	return Color.WHITE


# ---------------------------------------------------------------- rysowanie kolorów kart

## Rysuje symbol koloru (pik, kier, karo, trefl) jako kształt wektorowy.
static func draw_suit(ci: CanvasItem, suit: int, c: Vector2, s: float, col: Color) -> void:
	match suit:
		1: # kier
			ci.draw_circle(c + Vector2(-0.25 * s, -0.12 * s), 0.27 * s, col, true, -1.0, true)
			ci.draw_circle(c + Vector2(0.25 * s, -0.12 * s), 0.27 * s, col, true, -1.0, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.505 * s, -0.04 * s), c + Vector2(0.505 * s, -0.04 * s), c + Vector2(0, 0.5 * s)]), col)
		2: # karo
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -0.5 * s), c + Vector2(0.38 * s, 0), c + Vector2(0, 0.5 * s), c + Vector2(-0.38 * s, 0)]), col)
		0: # pik
			ci.draw_circle(c + Vector2(-0.24 * s, 0.1 * s), 0.25 * s, col, true, -1.0, true)
			ci.draw_circle(c + Vector2(0.24 * s, 0.1 * s), 0.25 * s, col, true, -1.0, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.48 * s, 0.03 * s), c + Vector2(0, -0.5 * s), c + Vector2(0.48 * s, 0.03 * s)]), col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, 0.12 * s), c + Vector2(0.17 * s, 0.5 * s), c + Vector2(-0.17 * s, 0.5 * s)]), col)
		3: # trefl
			ci.draw_circle(c + Vector2(0, -0.24 * s), 0.21 * s, col, true, -1.0, true)
			ci.draw_circle(c + Vector2(-0.24 * s, 0.08 * s), 0.21 * s, col, true, -1.0, true)
			ci.draw_circle(c + Vector2(0.24 * s, 0.08 * s), 0.21 * s, col, true, -1.0, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, 0.0), c + Vector2(0.16 * s, 0.5 * s), c + Vector2(-0.16 * s, 0.5 * s)]), col)


## Tekst wyśrodkowany w poziomie wokół punktu x; y to środek wysokości tekstu.
static func draw_text_center(ci: CanvasItem, f: Font, size: int, text: String, center: Vector2, col: Color) -> void:
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var asc := f.get_ascent(size)
	var desc := f.get_descent(size)
	var base := center.y + (asc - desc) * 0.5
	ci.draw_string(f, Vector2(center.x - w * 0.5, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


static func label(text: String, role: String = "maszyna", size: int = 15, col: Color = Pal.KARTON, align: int = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Pal.font(role))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = align
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
