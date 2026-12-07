extends Control
## Odpowiedź autorki: ostatnie wspomnienie konduktora z dawnego życia, na samym początku pierwszej gry,
## zanim obudzi się w pokoju. Bar wieczorem: on za ladą wyciera szklanki i robi drinki, ona wchodzi
## i siada, rozmowa (słowa z story_v2.barMemory), ona się śmieje, on się śmieje, ciemność.
## Bez opisów: ruch i mina są tylko w animacji (grafikę autorka podmieni później).
## Klik: następna kwestia; Esc: pominięcie całości. Na końcu sygnał `finished`.

signal finished

const LOGICAL := Vector2i(480, 270)
const FADE_IN := 1.6
const T_DOOR := 5.0
const T_WALK := 5.6
const T_SIT := 10.2
const T_TALK := 11.6
const LAUGH := 3.6
const FADE_OUT := 2.2
const WALK_FROM := 34.0
const STOOL_X := 262.0
const BAR_X := 352.0
const COUNTER_Y := 168.0

var t := 0.0
var done := false
var lines: Array = []
var line_i := -1
var line_t := 0.0
var talk_end := -1.0
var vp: SubViewport
var painter: Node2D
var screen: TextureRect
var _box: PanelContainer
var _text: Label


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	var bm = Data.story.get("barMemory", {})
	if typeof(bm) == TYPE_DICTIONARY:
		for l in bm.get("lines", []):
			if typeof(l) == TYPE_DICTIONARY and str(l.get("text", "")) != "":
				lines.append(l)


static func available() -> bool:
	var bm = Data.story.get("barMemory", {})
	return typeof(bm) == TYPE_DICTIONARY and not bm.get("lines", []).is_empty()


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	vp = SubViewport.new()
	vp.size = LOGICAL
	vp.disable_3d = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	painter = Node2D.new()
	painter.draw.connect(_paint)
	vp.add_child(painter)
	screen = TextureRect.new()
	screen.texture = vp.get_texture()
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(screen)
	# kwestie na dole ekranu, jego (gracza) jego kolorem po prawej, jej po lewej
	_box = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.72)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	_box.add_theme_stylebox_override("panel", sb)
	_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_box.offset_bottom = -36
	_box.custom_minimum_size = Vector2(760, 0)
	_box.offset_left = -380
	_box.offset_right = 380
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.visible = false
	add_child(_box)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 20)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_text)
	grab_focus.call_deferred()


## Przewinięcie do chwili (testy, podglądy). Kwestie liczą się od T_TALK po kolei.
func seek(sec: float) -> void:
	t = 0.0
	line_i = -1
	line_t = 0.0
	talk_end = -1.0
	_step(sec)
	painter.queue_redraw()


func skip() -> void:
	if done:
		return
	done = true
	finished.emit()


func _line_len(i: int) -> float:
	if i < 0 or i >= lines.size():
		return 0.0
	return 1.8 + 0.055 * float(str(lines[i].text).length())


func _process(dt: float) -> void:
	if done:
		return
	_step(dt)
	painter.queue_redraw()


func _step(dt: float) -> void:
	t += dt
	if t >= T_TALK and talk_end < 0.0:
		if line_i < 0:
			line_i = 0
			line_t = t - T_TALK
		else:
			line_t += dt
		while line_i < lines.size() and line_t >= _line_len(line_i):
			line_t -= _line_len(line_i)
			line_i += 1
		if line_i >= lines.size():
			talk_end = t - line_t
	_show_line()
	if talk_end >= 0.0 and t >= talk_end + LAUGH + FADE_OUT:
		skip()


func _show_line() -> void:
	if _box == null:
		return
	var on := talk_end < 0.0 and line_i >= 0 and line_i < lines.size()
	_box.visible = on
	if not on:
		return
	var l: Dictionary = lines[line_i]
	var his := str(l.get("who", "")) == "on"
	var txt := "„%s”" % str(l.text)
	if _text.text != txt:
		_text.text = txt
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if his else HORIZONTAL_ALIGNMENT_LEFT
	_text.add_theme_color_override("font_color", Pal.GRACZ if his else Pal.KARTON_3)


## Klik: przed rozmową przeskakuje do niej, w rozmowie do następnej kwestii, potem do końca.
func _next() -> void:
	if t < T_TALK:
		_step(T_TALK - t)
	elif talk_end < 0.0:
		_step(maxf(0.0, _line_len(line_i) - line_t) + 0.001)
	elif t < talk_end + LAUGH:
		_step(talk_end + LAUGH - t)
	else:
		skip()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_next()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		if event.keycode == KEY_ESCAPE or (InputMap.has_action("pauza") and event.is_action("pauza")):
			skip()
		else:
			_next()


# ---------- rysowanie (proste piksele; grafika do podmiany przez autorkę) ----------

func _r(x: float, y: float, w: float, h: float, c: Color) -> void:
	painter.draw_rect(Rect2(roundf(x), roundf(y), w, h), c)


func _speaking(who: String) -> bool:
	return talk_end < 0.0 and line_i >= 0 and line_i < lines.size() and str(lines[line_i].get("who", "")) == who and fmod(line_t, 0.3) < 0.17


## Śmiech: ona od początku, on chwilę później; ramiona podskakują.
func _laugh(who: String) -> float:
	if talk_end < 0.0:
		return 0.0
	var lt := t - talk_end - (0.0 if who == "ona" else 1.1)
	if lt < 0.0 or lt > LAUGH - 0.6:
		return 0.0
	return 2.0 if fmod(lt, 0.28) < 0.14 else 0.0


func _paint() -> void:
	_r(0, 0, 480, 270, Color("#1e1612"))
	# ściana: boazeria
	_r(0, 0, 480, 150, Color("#2c2019"))
	for x in range(0, 480, 24):
		_r(x, 0, 1, 150, Color("#231913"))
	_r(0, 148, 480, 3, Color("#3a2a20"))
	_r(0, 151, 480, 119, Color("#21170f"))
	# okno: wieczór w mieście
	_r(78, 40, 92, 84, Color("#3a2a20"))
	_r(82, 44, 84, 76, Color("#16203a"))
	_r(82, 96, 84, 24, Color("#1d2846"))
	for b in [[88, 84, 14, 36], [106, 76, 18, 44], [128, 88, 12, 32], [144, 72, 18, 48]]:
		_r(b[0], b[1], b[2], b[3], Color("#0f1424"))
	for w in [[91, 90], [96, 98], [110, 82], [116, 94], [131, 96], [149, 80], [155, 90], [149, 104]]:
		_r(w[0], w[1], 2, 2, Color("#e9c071"))
	_r(123, 44, 2, 76, Color("#3a2a20"))
	_r(82, 81, 84, 2, Color("#3a2a20"))
	# drzwi po lewej
	var door := clampf((t - T_DOOR) / 0.6, 0.0, 1.0) * (1.0 - clampf((t - (T_WALK + 2.4)) / 0.6, 0.0, 1.0))
	_r(12, 70, 46, 100, Color("#3a2a20"))
	_r(15, 73, 40, 97, Color("#120d0a").lerp(Color("#c9a46a"), door * 0.55))
	_r(15, 73, 40 - 30.0 * door, 97, Color("#4a3426"))
	_r(15 + 33.0 - 30.0 * door, 120, 3, 3, Color("#c9a46a"))
	# półki z butelkami
	for sy in [62.0, 98.0]:
		_r(214, sy + 22, 236, 4, Color("#5a3d2b"))
		var cols := [Color("#b07a2e"), Color("#3f6b47"), Color("#6b3b22"), Color("#9fb3b8"), Color("#7a2b35"), Color("#c9a46a")]
		for i in 18:
			var bx := 220.0 + i * 13.0
			var c: Color = cols[(i * 7 + int(sy)) % cols.size()]
			var bh := 14.0 + float((i * 5 + int(sy)) % 3) * 3.0
			_r(bx, sy + 22 - bh, 7, bh, c.darkened(0.25))
			_r(bx + 2, sy + 22 - bh - 4, 3, 4, c.darkened(0.4))
			_r(bx + 1, sy + 24 - bh, 1, bh - 6, c.lightened(0.25))
	# lampy nad ladą
	for lx in [240.0, 330.0, 420.0]:
		_r(lx, 0, 1, 20, Color("#120d0a"))
		_r(lx - 8, 20, 17, 6, Color("#3a2a20"))
		painter.draw_circle(Vector2(lx, 30), 26.0, Color(0.95, 0.75, 0.4, 0.07))
		painter.draw_circle(Vector2(lx, 28), 10.0, Color(0.98, 0.8, 0.45, 0.12))
		_r(lx - 3, 26, 7, 2, Color("#f2c46b"))
	_paint_barman()
	# lada
	_r(196, COUNTER_Y - 4, 284, 6, Color("#a8754f"))
	_r(196, COUNTER_Y - 4, 284, 1, Color("#c6936a"))
	_r(196, COUNTER_Y + 2, 284, 62, Color("#5e3d29"))
	for x in range(206, 480, 34):
		_r(x, COUNTER_Y + 8, 26, 48, Color("#4f3322"))
	_r(196, COUNTER_Y + 62, 284, 4, Color("#2f2016"))
	# stołki
	for sx in [STOOL_X - 44.0, STOOL_X, STOOL_X + 44.0]:
		_r(sx - 9, 196, 18, 4, Color("#7a2b35"))
		_r(sx - 1, 200, 3, 30, Color("#3a3a3e"))
		_r(sx - 7, 228, 15, 2, Color("#3a3a3e"))
	_paint_woman()
	# szklanka przed nią (dopiero gdy usiadła)
	if t >= T_SIT + 1.0:
		_r(STOOL_X + 8, COUNTER_Y - 11, 6, 7, Color(0.75, 0.85, 0.88, 0.55))
		_r(STOOL_X + 9, COUNTER_Y - 8, 4, 4, Color("#b07a2e"))
	# zaciemnienie na wejściu i wyjściu
	var a := 0.0
	if t < FADE_IN:
		a = 1.0 - t / FADE_IN
	if talk_end >= 0.0 and t > talk_end + LAUGH:
		a = maxf(a, (t - talk_end - LAUGH) / FADE_OUT)
	if a > 0.0:
		_r(0, 0, 480, 270, Color(0, 0, 0, clampf(a, 0.0, 1.0)))


## On za ladą: koszula, kamizelka. Najpierw wyciera szklankę, potem robi drinka (shaker), w rozmowie znowu wyciera.
func _paint_barman() -> void:
	var x := BAR_X
	var jump := _laugh("on")
	var top := 104.0 - jump
	var skin := Color("#cbb8b0")
	# tułów
	_r(x - 13, top + 26, 26, 40 + jump, Color("#d9d4cc"))
	_r(x - 13, top + 26, 8, 40 + jump, Color("#1c1a1c"))
	_r(x + 5, top + 26, 8, 40 + jump, Color("#1c1a1c"))
	_r(x - 2, top + 26, 4, 6, Color("#1c1a1c"))
	# głowa
	_r(x - 7, top + 6, 14, 18, skin)
	_r(x - 8, top + 2, 16, 7, Color("#2a2228"))
	_r(x - 8, top + 8, 2, 6, Color("#2a2228"))
	_r(x + 3, top + 14, 2, 2, Color("#1c1a1c"))
	_r(x - 3, top + 14, 2, 2, Color("#1c1a1c"))
	var mouth := 2.0 if _speaking("on") or jump > 0.0 else 1.0
	_r(x - 2, top + 19, 5, mouth, Color("#6a4a48"))
	# ręce: wycieranie (koło), shaker (góra-dół)
	var making := t > 3.2 and t < 7.4
	if making:
		var sh := sin(t * 18.0) * 5.0
		_r(x + 9, top + 30 + sh, 6, 16, skin)
		_r(x + 8, top + 18 + sh, 8, 14, Color("#b9bcc4"))
		_r(x + 8, top + 18 + sh, 8, 2, Color("#e2e4ea"))
		_r(x - 16, top + 40, 6, 22, skin)
	else:
		var speed := 3.0 if t < T_TALK else 1.4
		var cx := cos(t * speed) * 3.0
		var cy := sin(t * speed) * 2.0
		# szklanka w lewej, ściereczka w prawej
		_r(x - 18, top + 38, 6, 14, skin)
		_r(x - 19, top + 30, 8, 10, Color(0.8, 0.88, 0.9, 0.7))
		_r(x - 12 + cx, top + 32 + cy, 7, 7, Color("#e8e2d6"))
		_r(x - 8 + cx, top + 38 + cy, 6, 12, skin)


## Ona: wchodzi drzwiami, idzie do stołka, siada bokiem do lady.
func _paint_woman() -> void:
	if t < T_WALK:
		return
	var walk := clampf((t - T_WALK) / (T_SIT - T_WALK), 0.0, 1.0)
	var x := lerpf(WALK_FROM, STOOL_X, walk)
	var sitting := t >= T_SIT
	var sit_k := clampf((t - T_SIT) / 0.4, 0.0, 1.0)
	var jump := _laugh("ona")
	var base := lerpf(232.0, 202.0, sit_k) if sitting else 232.0
	var top := base - 66.0 - jump
	var dress := Color("#7a2b35")
	var hair := Color("#3a2a24")
	var skin := Color("#d3bfb6")
	var step := int((t - T_WALK) * 6.0) % 2 if not sitting else 0
	# nogi
	if sitting:
		_r(x - 4, top + 50, 14, 6, Color("#1c1a1c"))
		_r(x + 8, top + 54, 4, 16, Color("#1c1a1c"))
	else:
		_r(x - 4 + step * 2, top + 50, 4, 16, Color("#1c1a1c"))
		_r(x + 1 - step * 2, top + 50, 4, 16, Color("#1c1a1c"))
	# sukienka i płaszcz
	_r(x - 7, top + 20, 14, 32, dress)
	_r(x - 7, top + 20, 3, 30, dress.darkened(0.3))
	# ręka na ladzie, gdy siedzi
	if sitting:
		_r(x + 5, top + 26, 12, 4, dress.darkened(0.15))
		_r(x + 15, top + 26, 4, 4, skin)
	# głowa i długie włosy
	_r(x - 5, top + 4, 11, 14, skin)
	_r(x - 7, top, 14, 6, hair)
	_r(x - 7, top + 4, 4, 20, hair)
	_r(x + 3, top + 9, 2, 2, Color("#1c1a1c"))
	var mouth := 2.0 if _speaking("ona") or jump > 0.0 else 1.0
	_r(x + 1, top + 14, 4, mouth, Color("#8a4a50"))
