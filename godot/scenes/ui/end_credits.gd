extends Control
## Napisy końcowe (autorka, 24 grudnia): po ostatniej animacji (łąka) czarny ekran z napisami przewijanymi w górę
## (Data.credits_rows(): sekcje autorki, potem część wymagana przez licencje), potem mini zwiastun drugiej gry
## (Data.trailer_lines(); pusty krok jest pomijany), na końcu „Ciąg dalszy nastąpi” i przycisk „Koniec” (sygnał finished).
## Kliknięcie przyspiesza przewijanie, Esc przeskakuje od razu do „Ciąg dalszy nastąpi”.
## Game.reduced_motion: bez przejść; napisy zmieniają się stronami zamiast płynąć.

signal finished

const WAIT := 1.0         # czarny ekran przed pierwszym napisem (bez animacji: WAIT_CALM)
const WAIT_CALM := 0.3
const SPEED := 0.085      # przewijanie: część wysokości ekranu na sekundę
const FAST := 6.0         # tyle razy szybciej po kliknięciu (i póki przycisk myszy jest wciśnięty)
const BOOST := 1.2        # sekundy przyspieszenia po jednym kliknięciu
const PAGE := 9.0         # bez animacji: sekundy na stronę napisów
const PAGE_TOP := 0.08    # bez animacji: górny margines strony (część wysokości ekranu)
const PAGE_STEP := 0.84   # bez animacji: o tyle przesuwa się kolejna strona (strony trochę na siebie zachodzą)
const TAIL := 0.8         # czarny ekran po ostatnim napisie
const FADE := 1.2         # rozjaśnianie „Ciąg dalszy nastąpi”
const LINE_FADE := 0.6    # zwiastun: rozjaśnianie i ściemnianie linii
const BTN_T := 1.6        # „Koniec” po tylu sekundach od „Ciąg dalszy nastąpi”
const GRID_SEP := 40.0

var phase := "credits"    # credits | trailer | next
var t := 0.0              # sekundy w bieżącej fazie (w napisach liczone od początku)
var text_next := "Ciąg dalszy nastąpi"
var text_end := "Koniec"
## Np. otwarta pauza: napisy stoją, a Esc należy do pauzy.
var blocked := Callable()
var reduced := false

var _rows: Array = []
var _trailer: Array = []
var _clip: Control
var _list: VBoxContainer
var _mid: Label
var _btn: Button = null
var _col := 0.0
var _y := 0.0             # przewijanie: o ile napisy przesunęły się w górę od dolnej krawędzi
var _page := 0            # bez animacji: numer strony
var _page_t := 0.0
var _tail := 0.0
var _boost := 0.0
var _hold := false
var _line := 0
var _done := false


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	reduced = bool(Game.reduced_motion)
	var E: Dictionary = Data.story.get("ending", {})
	text_next = str(E.get("next", text_next))
	text_end = str(E.get("end", text_end))
	_rows = Data.credits_rows()
	_trailer = Data.trailer_lines()
	_clip = Control.new()
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_clip)
	_build()
	_mid = Label.new()
	_mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mid.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mid.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mid.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mid.add_theme_color_override("font_color", Pal.KARTON_3)
	_mid.visible = false
	add_child(_mid)
	_place()


func _vs() -> Vector2:
	return get_viewport_rect().size


# ---------------------------------------------------------------- lista napisów

func _build() -> void:
	_col = clampf(_vs().x * 0.7, 560.0, 980.0)
	_list = VBoxContainer.new()
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_theme_constant_override("separation", 6)
	_list.custom_minimum_size = Vector2(_col, 0)
	_list.size = Vector2(_col, 0)
	_clip.add_child(_list)
	for r in _rows:
		var c := _row(r)
		if c != null:
			_list.add_child(c)


func _lbl(text: String, fs: int, col: Color, role: String, wrap: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", Pal.font(role))
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _row(r: Dictionary) -> Control:
	match str(r.get("k", "")):
		"head":
			return _lbl(str(r.t), 28, Pal.BIEL, "gotyk")
		"line":
			return _lbl(str(r.t), 18, Pal.KARTON, "maszyna")
		"sub":
			return _lbl(str(r.t), 15, Pal.SREBRO, "maszyna_b")
		"small":
			return _lbl(str(r.t), 14, Pal.INK_2, "maszyna")
		"block":
			# tekst licencji z własnymi końcami linii: wyrównany do lewej, cały blok na środku
			var b := _lbl(str(r.t), 13, Pal.INK_2, "maszyna", false)
			b.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			return b
		"gap":
			var g := Control.new()
			g.mouse_filter = Control.MOUSE_FILTER_IGNORE
			g.custom_minimum_size = Vector2(0, 72 if bool(r.get("big", false)) else 28)
			return g
		"grid":
			var grid := GridContainer.new()
			grid.columns = 2
			grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
			grid.add_theme_constant_override("h_separation", int(GRID_SEP))
			grid.add_theme_constant_override("v_separation", 16)
			var cw := (_col - GRID_SEP) * 0.5
			for it in r.get("items", []):
				var v := VBoxContainer.new()
				v.mouse_filter = Control.MOUSE_FILTER_IGNORE
				v.add_theme_constant_override("separation", 1)
				v.custom_minimum_size = Vector2(cw, 0)
				v.add_child(_lbl(str(it.get("name", "")), 14, Pal.SREBRO, "maszyna_b"))
				for l in it.get("lines", []):
					v.add_child(_lbl(str(l), 13, Pal.INK_2, "maszyna"))
				grid.add_child(v)
			return grid
	return null


## Wysokość wszystkich napisów.
func content_h() -> float:
	return _list.get_combined_minimum_size().y if _list != null else 0.0


## Ile stron napisów (bez animacji).
func pages() -> int:
	var h := _vs().y
	return 1 + maxi(0, ceili((content_h() + h * PAGE_TOP - h) / (h * PAGE_STEP)))


## Do testów i zrzutów: napisy w miejscu `frac` (0 = początek, 1 = koniec).
func seek(frac: float) -> void:
	if phase != "credits":
		return
	t = maxf(t, WAIT)
	var h := _vs().y
	if reduced:
		_page = clampi(int(round(frac * float(pages() - 1))), 0, pages() - 1)
		_page_t = 0.0
	else:
		_y = clampf(frac, 0.0, 1.0) * (content_h() + h)
	_place()


func _place() -> void:
	var vs := _vs()
	if _list != null:
		var y := vs.y - _y
		if reduced:
			y = vs.y * PAGE_TOP - float(_page) * vs.y * PAGE_STEP
		if t < (WAIT_CALM if reduced else WAIT):
			# czarny ekran: napisy czekają pod dolną krawędzią (widoczne dla układu, żeby znać ich wysokość)
			y = vs.y
		_list.position = Vector2(roundf((vs.x - _col) * 0.5), roundf(y))
		_list.visible = phase == "credits"
	if _mid != null:
		_mid.visible = phase != "credits"
		_mid.position = Vector2(vs.x * 0.15, 0)
		_mid.size = Vector2(vs.x * 0.7, vs.y)
	if _btn != null:
		_btn.position = Vector2(vs.x * 0.5 - 60, vs.y * 0.66)


# ---------------------------------------------------------------- przebieg

func _process(dt: float) -> void:
	var vs := _vs()
	if custom_minimum_size != vs:
		custom_minimum_size = vs
	if blocked.is_valid() and bool(blocked.call()):
		return
	t += dt
	match phase:
		"credits":
			_credits(dt)
		"trailer":
			_trailer_step()
		"next":
			if _btn == null and t >= BTN_T:
				_show_btn()
			_mid.modulate.a = 1.0 if reduced else clampf(t / FADE, 0.0, 1.0)
	_place()
	queue_redraw()


func _credits(dt: float) -> void:
	_boost = maxf(0.0, _boost - dt)
	if t < (WAIT_CALM if reduced else WAIT):
		return
	var h := _vs().y
	if reduced:
		_page_t += dt
		if _page_t >= PAGE:
			_page_t = 0.0
			if _page >= pages() - 1:
				_after_credits()
			else:
				_page += 1
		return
	if _y < content_h() + h:
		_y += h * SPEED * (FAST if (_hold or _boost > 0.0) else 1.0) * dt
		return
	_tail += dt
	if _tail >= TAIL:
		_after_credits()


func _after_credits() -> void:
	if _trailer.is_empty():
		_to_next()
		return
	phase = "trailer"
	t = 0.0
	_line = 0
	_show_line()


## Mini zwiastun (dopóki autorka nie zrobi animacji): jej linie po kolei na czarnym tle.
func _line_t() -> float:
	return maxf(3.0, 1.6 + 0.06 * String(_trailer[_line]).length()) if _line < _trailer.size() else 0.0


func _show_line() -> void:
	_mid.text = String(_trailer[_line])
	_mid.add_theme_font_size_override("font_size", int(clampf(_vs().y * 0.034, 18, 34)))
	_mid.modulate.a = 1.0 if reduced else 0.0


func _trailer_step() -> void:
	var lt := _line_t()
	if t >= lt:
		_line += 1
		t = 0.0
		if _line >= _trailer.size():
			_to_next()
			return
		_show_line()
		lt = _line_t()
	if not reduced:
		_mid.modulate.a = clampf(minf(t, lt - t) / LINE_FADE, 0.0, 1.0)


func _to_next() -> void:
	phase = "next"
	t = 0.0
	_mid.text = text_next
	_mid.add_theme_font_size_override("font_size", int(clampf(_vs().y * 0.05, 22, 54)))
	_mid.modulate.a = 1.0 if reduced else 0.0
	_place()


func _show_btn() -> void:
	if _btn != null:
		return
	_btn = Button.new()
	_btn.text = text_end
	_btn.focus_mode = Control.FOCUS_NONE
	_btn.custom_minimum_size = Vector2(120, 40)
	_btn.pressed.connect(_finish)
	add_child(_btn)
	_place()


## Esc: z napisów i zwiastuna od razu „Ciąg dalszy nastąpi” (przy nim od razu „Koniec”).
func skip() -> void:
	if phase != "next":
		_to_next()
	elif _btn == null:
		_show_btn()


func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()


func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton) or e.button_index != MOUSE_BUTTON_LEFT:
		return
	if not e.pressed:
		_hold = false
		return
	accept_event()
	match phase:
		"credits":
			# kliknięcie przyspiesza (bez animacji: następna strona)
			if reduced:
				_page_t = PAGE
			else:
				_hold = true
				_boost = BOOST
		"trailer":
			t = _line_t()
		"next":
			if t > 0.3:
				_show_btn()


func _input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed or e.echo:
		return
	if not (e.keycode == KEY_ESCAPE or e.physical_keycode == KEY_ESCAPE or e.is_action_pressed("pauza")):
		return
	if not is_visible_in_tree() or (blocked.is_valid() and bool(blocked.call())):
		return
	get_viewport().set_input_as_handled()
	skip()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Pal.CZERN)
