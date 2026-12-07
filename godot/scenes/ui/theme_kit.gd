extends RefCounted
## Motyw UI (bilety, tusz, sukno) i fabryka kontrolek. Odpowiednik style.css.

const TextFmt = preload("res://scenes/ui/text_fmt.gd")
const TicketScript = preload("res://scenes/ui/ticket.gd")
const MeterScript = preload("res://scenes/ui/meter.gd")
const DashedBox = preload("res://scenes/ui/dashed_box.gd")

static var _theme: Theme = null


# ---------------------------------------------------------------- motyw

static func flat(bg: Color, border_w: int = 0, border: Color = Color(0, 0, 0, 0), px: float = 10, py: float = 5) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_border_width_all(border_w)
	s.border_color = border
	s.content_margin_left = px
	s.content_margin_right = px
	s.content_margin_top = py
	s.content_margin_bottom = py
	s.anti_aliasing = false
	return s


static func _dashed(color: Color, px: float, py: float) -> StyleBox:
	var s = DashedBox.new()
	s.color = color
	s.content_margin_left = px
	s.content_margin_right = px
	s.content_margin_top = py
	s.content_margin_bottom = py
	return s


## Jedna odmiana przycisku: tło normalne/hover/wciśnięte, kolory tekstu i wygląd wyłączony.
static func _button(t: Theme, type: String, bg: Color, hover: Color, press: Color, fg: Color, fg_hover: Color, disabled_ink: Color, border: Color = Color(0, 0, 0, 0), px: float = 10, py: float = 5, size: int = 13) -> void:
	if type != "Button":
		t.set_type_variation(type, "Button")
	var bw := 1 if border.a > 0 else 0
	t.set_stylebox("normal", type, flat(bg, bw, border, px, py))
	t.set_stylebox("hover", type, flat(hover, bw, border, px, py))
	t.set_stylebox("pressed", type, flat(press, bw, border, px, py))
	t.set_stylebox("hover_pressed", type, flat(press, bw, border, px, py))
	t.set_stylebox("disabled", type, _dashed(disabled_ink, px, py))
	var focus := flat(Color(0, 0, 0, 0), 2, Pal.LAMPA, px, py)
	focus.draw_center = false
	t.set_stylebox("focus", type, focus)
	t.set_color("font_color", type, fg)
	t.set_color("font_hover_color", type, fg_hover)
	t.set_color("font_pressed_color", type, fg_hover)
	t.set_color("font_hover_pressed_color", type, fg_hover)
	t.set_color("font_focus_color", type, fg)
	t.set_color("font_disabled_color", type, disabled_ink)
	t.set_font("font", type, Pal.font("maszyna_b"))
	t.set_font_size("font_size", type, size)


static func build_theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = Pal.font("maszyna")
	t.default_font_size = 14
	t.set_color("font_color", "Label", Pal.KARTON)
	t.set_stylebox("panel", "PanelContainer", StyleBoxEmpty.new())

	var clear := Color(0, 0, 0, 0)
	var dim := Color(0, 0, 0, 0.25)
	var light_dis := Color(Pal.KARTON_2, 0.55)
	# przyciski na kartonie
	_button(t, "Button", Pal.TUSZ, Pal.SUKNO, Pal.SUKNO_2, Pal.KARTON_3, Pal.KARTON_3, Pal.TUSZ_2)
	_button(t, "BtnLamp", Pal.LAMPA, Pal.KARTON_3, Pal.KARTON_2, Pal.TUSZ, Pal.TUSZ, Pal.TUSZ_2)
	_button(t, "BtnGhost", clear, Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.1), Pal.INK, Pal.BIEL, Pal.INK_2, Pal.INK_2)
	# przyciski na ciemnym tle
	_button(t, "BtnDark", Pal.TUSZ, Pal.SUKNO, Pal.SUKNO_2, Pal.KARTON_3, Pal.KARTON_3, light_dis)
	_button(t, "BtnLampDark", Pal.LAMPA, Pal.KARTON_3, Pal.KARTON_2, Pal.TUSZ, Pal.TUSZ, light_dis)
	_button(t, "BtnGhostLight", clear, Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.1), Pal.KARTON, Pal.KARTON_3, light_dis, Pal.KARTON_2)
	# duże
	_button(t, "BtnBig", Pal.TUSZ, Pal.SUKNO, Pal.SUKNO_2, Pal.KARTON_3, Pal.KARTON_3, light_dis, clear, 20, 9, 16)
	# menu w lobby i pauzie: sam napis gotykiem, podświetlenie lampą
	_button(t, "BtnMenu", clear, Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.09), Pal.KARTON, Pal.LAMPA, light_dis, clear, 14, 4, 36)
	t.set_font("font", "BtnMenu", Pal.font("gotyk"))
	var mfocus := flat(Color(0, 0, 0, 0), 0, clear, 14, 4)
	mfocus.draw_center = false
	t.set_stylebox("focus", "BtnMenu", mfocus)
	# klawisz w ustawieniach
	_button(t, "BtnKey", Pal.SCIANA_2, Pal.SCIANA_3, Pal.SCIANA, Pal.KARTON_3, Pal.LAMPA, light_dis, Pal.KARTON_2, 8, 3, 13)
	_button(t, "BtnLampBig", Pal.LAMPA, Pal.KARTON_3, Pal.KARTON_2, Pal.TUSZ, Pal.TUSZ, light_dis, clear, 20, 9, 16)
	_button(t, "BtnGhostBig", clear, Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.1), Pal.KARTON, Pal.KARTON_3, light_dis, Pal.KARTON_2, 20, 9, 16)
	# wybory w nakładkach
	_button(t, "Choice", Pal.PAPIER_3, Pal.PAPIER_HOVER, Pal.PAPIER_2, Pal.INK, Pal.BIEL, Pal.INK_2, clear, 12, 9, 14)
	_button(t, "ChoiceDark", Pal.SCIANA, Pal.SCIANA_3, Pal.SCIANA_2, Pal.KARTON, Pal.KARTON_3, light_dis, clear, 12, 9, 14)
	_button(t, "ChoiceDemon", Color(0, 0, 0, 0.25), Color(0, 0, 0, 0.4), Color(0, 0, 0, 0.5), Pal.KARTON_3, Pal.LAMPA, light_dis, clear, 12, 9, 14)
	_button(t, "ChoiceOn", Pal.FIOLET_2, Pal.FIOLET_2, Pal.FIOLET, Pal.BIEL, Pal.BIEL, Pal.INK_2, Pal.LAMPA, 12, 9, 14)
	# zakładki
	_button(t, "Tab", Pal.CZERN, Pal.SCIANA_2, Pal.SCIANA, Pal.KARTON_2, Pal.KARTON_3, light_dis, clear, 4, 7, 11)
	var on := flat(Pal.SCIANA, 0, clear, 4, 7)
	on.border_width_bottom = 3
	on.border_color = Pal.LAMPA
	t.set_type_variation("TabOn", "Button")
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		t.set_stylebox(st, "TabOn", on)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(c, "TabOn", Pal.LAMPA)
	t.set_font("font", "TabOn", Pal.font("maszyna_b"))
	t.set_font_size("font_size", "TabOn", 11)
	# portrety do wyboru (danina, pracownicy)
	_button(t, "Person", Pal.PAPIER_3, Pal.PAPIER_HOVER, Pal.PAPIER_2, Pal.INK, Pal.BIEL, Pal.INK_2, Pal.PAPIER_3, 4, 4, 11)
	_button(t, "PersonOn", Pal.FIOLET_2, Pal.FIOLET_2, Pal.FIOLET, Pal.BIEL, Pal.BIEL, Pal.INK_2, Pal.LAMPA, 4, 4, 11)
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		var sb: StyleBoxFlat = t.get_stylebox(st, "PersonOn")
		sb.set_border_width_all(2)

	# podpowiedzi
	var tip := flat(Pal.CZERN, 1, Pal.LAMPA, 9, 6)
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", Pal.KARTON_3)
	t.set_font_size("font_size", "TooltipLabel", 13)
	t.set_font("font", "TooltipLabel", Pal.font("maszyna"))

	# paski przewijania
	for sb_type in ["VScrollBar", "HScrollBar"]:
		var track := flat(Pal.SCIANA_2, 0, clear, 3, 3)
		var grab := flat(Pal.KARTON_2, 0, clear, 3, 3)
		var grab_h := flat(Pal.LAMPA, 0, clear, 3, 3)
		t.set_stylebox("scroll", sb_type, track)
		t.set_stylebox("scroll_focus", sb_type, track)
		t.set_stylebox("grabber", sb_type, grab)
		t.set_stylebox("grabber_highlight", sb_type, grab_h)
		t.set_stylebox("grabber_pressed", sb_type, grab_h)

	# suwak i pola wyboru w ustawieniach
	var slider := flat(Pal.SCIANA_3, 0, clear, 0, 3)
	t.set_stylebox("slider", "HSlider", slider)
	var area := flat(Pal.LAMPA, 0, clear, 0, 3)
	t.set_stylebox("grabber_area", "HSlider", area)
	t.set_stylebox("grabber_area_highlight", "HSlider", area)
	t.set_color("font_color", "CheckBox", Pal.KARTON)
	t.set_color("font_hover_color", "CheckBox", Pal.KARTON_3)
	t.set_color("font_pressed_color", "CheckBox", Pal.LAMPA)
	t.set_color("font_hover_pressed_color", "CheckBox", Pal.LAMPA)
	t.set_color("font_focus_color", "CheckBox", Pal.KARTON)
	t.set_icon("checked", "CheckBox", _check_icon(true))
	t.set_icon("unchecked", "CheckBox", _check_icon(false))
	t.set_icon("checked_disabled", "CheckBox", _check_icon(true))
	t.set_icon("unchecked_disabled", "CheckBox", _check_icon(false))
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var e := StyleBoxEmpty.new()
		e.content_margin_left = 4
		e.content_margin_right = 4
		e.content_margin_top = 4
		e.content_margin_bottom = 4
		t.set_stylebox(st, "CheckBox", e)

	_theme = t
	return t


static func _check_icon(on: bool) -> ImageTexture:
	var s := 18
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for i in s:
		for w in 2:
			img.set_pixel(i, w, Pal.KARTON_2)
			img.set_pixel(i, s - 1 - w, Pal.KARTON_2)
			img.set_pixel(w, i, Pal.KARTON_2)
			img.set_pixel(s - 1 - w, i, Pal.KARTON_2)
	if on:
		for x in range(5, s - 5):
			for y in range(5, s - 5):
				img.set_pixel(x, y, Pal.LAMPA)
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------- fabryka

static func lbl(text: String, size: int = 14, color: Color = Pal.KARTON, role: String = "maszyna", wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if role != "maszyna":
		l.add_theme_font_override("font", Pal.font(role))
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Tekst na bilecie (tusz).
## Prompt 26: opisy mają zdania oddzielone (każde w swojej linii).
static func ink(text: String, size: int = 12, bold: bool = false, wrap: bool = true) -> Label:
	return lbl(TextFmt.lines(text) if wrap else text, size, Pal.INK_2 if not bold else Pal.INK, "maszyna_b" if bold else "maszyna", wrap)


static func head(text: String, size: int = 14) -> Label:
	var l := lbl(text, size, Pal.INK, "maszyna_b", true)
	return l


static func title(text: String, size: int = 21, color: Color = Pal.LAMPA) -> Label:
	var l := lbl(text, size, color, "gotyk", true)
	return l


static func data_lbl(text: String, size: int = 19, color: Color = Pal.INK) -> Label:
	return lbl(text, size, color, "dane")


## kind: "" | lamp | ghost | dark | lamp_dark | ghost_light | big | lamp_big | ghost_big | choice | choice_dark | choice_demon | choice_on | tab | tab_on | person | person_on | menu | key
## Odpowiedź autorki: każde okno, które da się zamknąć, ma krzyżyk w prawym górnym rogu (myszką).
## Krzyżyk robi to samo co przycisk zamykania tego okna („Zamknij”, „Wróć”, „Dalej”) albo `cb`.
## Bez takiego przycisku (np. okno, w którym trzeba coś wybrać) krzyżyka nie widać.
static func close_x(panel: Control, cb: Callable = Callable()) -> Button:
	var b := btn("✕", "ghost_light", Callable(), "Zamknij")
	b.name = "CloseX"
	b.custom_minimum_size = Vector2(30, 30)
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		if cb.is_valid():
			cb.call()
			return
		var c := close_target(panel)
		if c != null:
			c.emit_signal("pressed"))
	panel.add_child(b)
	if not cb.is_valid():
		var upd := func():
			if is_instance_valid(b):
				b.visible = close_target(panel) != null
		b.ready.connect(upd, CONNECT_DEFERRED)
		if panel is Container:
			panel.sort_children.connect(func(): upd.call_deferred())
	return b


const CLOSE_WORDS := ["Zamknij", "Wróć", "Dalej", "Gotowe", "Wracaj"]


## Przycisk, który zamyka okno (pierwszy widoczny i aktywny z CLOSE_WORDS).
static func close_target(n: Node) -> Button:
	for c in n.get_children():
		if c is Button and c.name != "CloseX" and c.is_visible_in_tree() and not c.disabled:
			for w in CLOSE_WORDS:
				if String(c.text).begins_with(w):
					return c
		var d := close_target(c)
		if d != null:
			return d
	return null


static func btn(text: String, kind: String = "", cb: Callable = Callable(), tip: String = "") -> Button:
	var b := Button.new()
	b.text = text
	var map := {
		"": "", "lamp": "BtnLamp", "ghost": "BtnGhost", "dark": "BtnDark", "lamp_dark": "BtnLampDark",
		"ghost_light": "BtnGhostLight", "big": "BtnBig", "lamp_big": "BtnLampBig", "ghost_big": "BtnGhostBig",
		"choice": "Choice", "choice_dark": "ChoiceDark", "choice_demon": "ChoiceDemon", "choice_on": "ChoiceOn",
		"tab": "Tab", "tab_on": "TabOn", "person": "Person", "person_on": "PersonOn",
		"menu": "BtnMenu", "key": "BtnKey",
	}
	b.theme_type_variation = map.get(kind, "")
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	b.focus_mode = Control.FOCUS_NONE
	if kind == "menu":
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if kind.begins_with("choice"):
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if tip != "":
		b.tooltip_text = tip
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


static func ticket(alt: bool = false, notch: Color = Pal.SCIANA) -> PanelContainer:
	var t = TicketScript.new()
	t.bg = Pal.PAPIER_2 if alt else Pal.PAPIER
	t.notch = notch
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return t


static func hbox(sep: int = 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	return h


static func vbox(sep: int = 4) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	return v


static func flow(hsep: int = 9, vsep: int = 3) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", hsep)
	f.add_theme_constant_override("v_separation", vsep)
	f.mouse_filter = Control.MOUSE_FILTER_PASS
	return f


static func grow() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Wiersz "lewo ... prawo".
static func spread(left: Control, right: Control) -> HBoxContainer:
	var h := hbox(8)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(left)
	h.add_child(right)
	return h


static func panel(bg: Color, px: float = 10, py: float = 6, border_w: int = 0, border: Color = Color(0, 0, 0, 0)) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", flat(bg, border_w, border, px, py))
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p


static func tex(t: Texture2D, px: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(px, px)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func icon(id: String, px: float = 18) -> TextureRect:
	return tex(Sprites.item_icon(id, 32), px)


static func portrait(look: Dictionary, px: float = 44, faded: bool = false, bg: String = "") -> PanelContainer:
	var p := panel(Pal.PAPIER_3, 0, 0)
	p.add_child(tex(Sprites.portrait(look, 64, faded, bg), px))
	return p


## Wpis w dzienniku: wklejone zdjęcie albo postać z pytajnikiem (odpowiedź autorki).
static func photo_slot(photo: Dictionary, px: float = 44, faded: bool = false, bg: String = "") -> PanelContainer:
	if photo.is_empty():
		var p := panel(Pal.PAPIER_3, 0, 0)
		p.add_child(tex(Sprites.unknown_portrait(64, faded), px))
		return p
	return portrait(photo, px, faded, bg)


## kind: "" | warn | job
static func tag(text: String, kind: String = "", tip: String = "") -> PanelContainer:
	var bg := Pal.TUSZ
	var fg := Pal.KARTON
	if kind == "warn":
		bg = Pal.KREW
		fg = Pal.KARTON_3
	elif kind == "job":
		bg = Pal.SNIEDZ
		fg = Pal.TUSZ
	var p := panel(bg, 5, 0)
	p.add_child(lbl(text, 11, fg))
	if tip != "":
		p.tooltip_text = tip
		p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


static func stamp(text: String) -> PanelContainer:
	var p := panel(Color(0, 0, 0, 0), 5, 0, 2, Pal.KREW)
	var l := lbl(text.to_upper(), 11, Pal.KREW, "maszyna_b")
	p.add_child(l)
	p.rotation = deg_to_rad(-4)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


static func meter(frac: float, fill: Color = Pal.TUSZ) -> Control:
	var m = MeterScript.new()
	m.frac = frac
	m.fill = fill
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return m


static func item_name(k: String) -> String:
	if k == "echoes":
		return "Punkty"
	return Cond.item_name(k)


## Lista kosztów; na czerwono to, czego brakuje.
static func costs(cost: Dictionary, light: bool = false) -> HFlowContainer:
	var f := flow(9, 3)
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var items: Dictionary = Game.run.items if Game.run != null else {}
	for k in cost.keys():
		var h := hbox(2)
		h.tooltip_text = item_name(k)
		h.mouse_filter = Control.MOUSE_FILTER_STOP
		h.add_child(icon(k, 16))
		var have: float = float(items.get(k, 0)) if Data.items.has(k) else Ext.inv_count(k)
		var ok: bool = have >= float(cost[k])
		var col := (Pal.KARTON_3 if light else Pal.TUSZ) if ok else (Pal.ZLE if light else Pal.KREW)
		h.add_child(data_lbl(Pal.fmt(cost[k]), 17, col))
		f.add_child(h)
	return f


static func rewards(rw: Dictionary, light: bool = false) -> HFlowContainer:
	var f := flow(9, 3)
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for k in rw.keys():
		var h := hbox(2)
		h.tooltip_text = item_name(k)
		h.mouse_filter = Control.MOUSE_FILTER_STOP
		h.add_child(icon("echa" if k == "echoes" else k, 16))
		h.add_child(data_lbl(Pal.fmt(rw[k]), 17, Pal.KARTON_3 if light else Pal.TUSZ))
		f.add_child(h)
	return f


static func sep_line(color: Color = Pal.TUSZ_2) -> Control:
	var c := ColorRect.new()
	c.color = Color(color, 0.5)
	c.custom_minimum_size = Vector2(0, 1)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c
