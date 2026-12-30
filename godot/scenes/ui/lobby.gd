extends Control
## Lobby: pokój konduktora w tle (rusza się tylko widok za oknem) i menu
## Graj · Nowa gra · Zapisy · Kolekcja · Ustawienia · Wyjdź. Podekrany otwierają się w panelu po prawej.

const K = preload("res://scenes/ui/theme_kit.gd")
const SettingsScript = preload("res://scenes/ui/menu_settings.gd")
const SavesScript = preload("res://scenes/ui/menu_saves.gd")
const CollectionScript = preload("res://scenes/ui/menu_collection.gd")
const ROOM_PATH := "res://scenes/train/room_view.tscn"
const TITLES := {"new": "Nowa gra", "saves": "Zapisy", "collection": "Kolekcja", "settings": "Ustawienia"}

var ui
var bg: Control
var sub := ""
var settings_panel
var _menu: VBoxContainer
var _play_sub: Label
var _panel: PanelContainer
var _panel_title: Label
var _panel_body: VBoxContainer
var _scroll: ScrollContainer
var _menu_btns := {}
## Pobudka po intro: powieki otwierają się nad pokojem, dopiero potem wjeżdża menu.
var waking := false
var _lids: Eyelids
var _menu_nodes: Array = []


func _init(main) -> void:
	ui = main
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build()


func _build() -> void:
	var base := ColorRect.new()
	base.color = Pal.CZERN
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)
	if ResourceLoader.exists(ROOM_PATH):
		bg = load(ROOM_PATH).instantiate()
		if "lobby" in bg:
			bg.set("lobby", true)
		if bg.has_method("set_lobby"):
			bg.call("set_lobby", true)
	else:
		bg = RoomFallback.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# przyciemnienie od lewej, żeby menu było czytelne
	var shade := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(Pal.CZERN, 0.92))
	g.set_color(1, Color(Pal.CZERN, 0.0))
	g.add_point(0.55, Color(Pal.CZERN, 0.7))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 4
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.anchor_bottom = 1.0
	shade.anchor_right = 0.62
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_menu_nodes.append(shade)

	var left := MarginContainer.new()
	left.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	left.offset_right = 520
	left.add_theme_constant_override("margin_left", 64)
	left.add_theme_constant_override("margin_top", 48)
	left.add_theme_constant_override("margin_bottom", 36)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(left)
	_menu_nodes.append(left)
	var col := K.vbox(4)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(col)
	var t := K.lbl("Train to Hell", 92, Pal.KARTON_3, "gotyk")
	t.add_theme_color_override("font_shadow_color", Pal.SUKNO)
	t.add_theme_constant_override("shadow_offset_y", 5)
	t.add_theme_constant_override("shadow_offset_x", 0)
	col.add_child(t)
	var tag := K.lbl("Nikt nie prowadzi tego pociągu. Kasownik w twojej dłoni.", 14, Pal.KARTON_2, "maszyna", true)
	tag.custom_minimum_size = Vector2(380, 0)
	col.add_child(tag)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 26)
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(sp)
	_menu = K.vbox(0)
	col.add_child(_menu)
	_menu_btns["play"] = _menu_item("Graj", func(): ui.lobby_play())
	_play_sub = K.lbl("", 12, Pal.KARTON_2)
	var pm := MarginContainer.new()
	pm.add_theme_constant_override("margin_left", 16)
	pm.add_theme_constant_override("margin_bottom", 6)
	pm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pm.add_child(_play_sub)
	_menu.add_child(pm)
	# autorka: „Nowa gra”, żeby zagrać od początku (main.lobby_fresh)
	_menu_btns["new"] = _menu_item("Nowa gra", func(): ui.lobby_fresh())
	_menu_btns["saves"] = _menu_item("Zapisy", func(): show_sub("saves"))
	_menu_btns["collection"] = _menu_item("Kolekcja", func(): show_sub("collection"))
	_menu_btns["settings"] = _menu_item("Ustawienia", func(): show_sub("settings"))
	_menu_btns["quit"] = _menu_item("Wyjdź", func(): ui.quit_game())

	var ver := K.lbl("wersja 0.2", 11, Pal.KARTON_2)
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	ver.offset_left = 20
	ver.offset_top = -26
	ver.offset_bottom = -8
	add_child(ver)
	_menu_nodes.append(ver)

	# panel podekranów
	_panel = K.panel(Color(Pal.CZERN, 0.9), 22, 18, 1, Pal.KARTON_2)
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -700
	_panel.offset_right = -48
	_panel.offset_top = 40
	_panel.offset_bottom = -40
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.visible = false
	add_child(_panel)
	var pv := K.vbox(10)
	_panel.add_child(pv)
	var head := K.hbox(8)
	_panel_title = K.title("", 34, Pal.KARTON)
	_panel_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_panel_title)
	var back_btn := K.btn("Wróć  [Esc]", "ghost_light", func(): close_sub())
	back_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(back_btn)
	K.close_x(head, func(): close_sub())
	pv.add_child(head)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pv.add_child(_scroll)
	var mm := MarginContainer.new()
	mm.add_theme_constant_override("margin_right", 12)
	mm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(mm)
	_panel_body = K.vbox(10)
	_panel_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mm.add_child(_panel_body)


func _menu_item(text: String, cb: Callable) -> Button:
	var b := K.btn(text, "menu", cb)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.custom_minimum_size = Vector2(260, 0)
	_menu.add_child(b)
	return b


func open() -> void:
	visible = true
	if waking:
		_end_wake(true)
	for n in _menu_nodes:
		n.modulate.a = 1.0
	close_sub()
	refresh()


## Pobudka po intro (bez słów): ciemność, powieki otwierają się od środka, mrugnięcia,
## przyciemnienie schodzi. Klik albo Esc pomija. Potem menu wjeżdża.
func play_wakeup() -> void:
	if waking:
		return
	waking = true
	close_sub()
	for n in _menu_nodes:
		n.modulate.a = 0.0
	_lids = Eyelids.new()
	_lids.reduced = Game.reduced_motion
	_lids.done.connect(func(): _end_wake(false))
	add_child(_lids)


func skip_wake() -> void:
	if waking and _lids != null:
		_lids.finish()


## Testy: ustawia chwilę pobudki (sekundy) i zatrzymuje ją tam.
func wake_seek(t: float) -> void:
	if _lids != null:
		_lids.seek(t)


func _end_wake(instant: bool) -> void:
	if not waking:
		return
	waking = false
	if _lids != null:
		_lids.queue_free()
		_lids = null
	for n in _menu_nodes:
		if instant or Game.reduced_motion:
			n.modulate.a = 1.0
		else:
			n.modulate.a = 0.0
			n.create_tween().tween_property(n, "modulate:a", 1.0, 0.8).set_trans(Tween.TRANS_SINE)


func refresh() -> void:
	var i := int(Save.last_slot())
	var info := ""
	for s in Save.slots():
		if int(s.slot) != i:
			continue
		if s.get("empty", true):
			info = "Nowa gra w zapisie %d" % i
		else:
			var sm: Dictionary = s.get("summary", {})
			if bool(sm.get("inRun", false)):
				info = "Zapis %d · przystanek %d · cykl %d" % [i, int(sm.get("stop", sm.get("station", 0))), int(sm.get("cycle", 0))]
			else:
				info = "Zapis %d · między pętlami" % i
	_play_sub.text = info
	# Tło: w pokoju śpi zwierzak, którego gracz wybrał ostatnio
	if bg != null and bg.has_method("set_pet") and Cond.has_method("last_pet"):
		var lp = Cond.call("last_pet")
		if typeof(lp) == TYPE_DICTIONARY and str(lp.get("kind", "")) != "":
			bg.call("set_pet", str(lp.kind))


func show_sub(id: String) -> void:
	sub = id
	settings_panel = null
	for c in _panel_body.get_children():
		_panel_body.remove_child(c)
		c.queue_free()
	_panel_title.text = TITLES.get(id, "")
	match id:
		"new":
			# wszystkie zapisy zajęte: nowa gra zastępuje ostatnio grany, po potwierdzeniu
			var li := int(Save.last_slot())
			_panel_body.add_child(K.lbl("Wszystkie zapisy są zajęte. Zacząć od nowa w zapisie %d (ostatnio grany)? Ta gra zniknie na zawsze." % li, 14, Pal.KARTON_3, "maszyna", true))
			var nh := K.hbox(8)
			nh.add_child(K.btn("Zostaw", "ghost_light", func(): close_sub()))
			nh.add_child(K.btn("Zacznij od nowa", "dark", func():
				close_sub()
				ui.lobby_restart_slot(li)))
			_panel_body.add_child(nh)
		"saves":
			_panel_body.add_child(SavesScript.new(ui))
		"collection":
			_panel_body.add_child(CollectionScript.new())
		"settings":
			settings_panel = SettingsScript.new(clampf(get_viewport_rect().size.y - 380.0, 200.0, 420.0))
			settings_panel.changed.connect(func(): ui.on_settings_changed())
			_panel_body.add_child(settings_panel)
	_scroll.scroll_vertical = 0
	_panel.visible = true
	for k in _menu_btns.keys():
		_menu_btns[k].add_theme_color_override("font_color", Pal.LAMPA if k == id else Pal.KARTON)


func close_sub() -> void:
	sub = ""
	settings_panel = null
	_panel.visible = false
	for c in _panel_body.get_children():
		_panel_body.remove_child(c)
		c.queue_free()
	for k in _menu_btns.keys():
		_menu_btns[k].remove_theme_color_override("font_color")
	refresh()


## Esc w lobby: zamyka podekran (chyba że ustawienia czekają na klawisz).
func back() -> void:
	if waking:
		skip_wake()
		return
	if settings_panel != null and settings_panel.capturing != "":
		return
	if sub != "":
		close_sub()


func refresh_settings() -> void:
	if sub == "settings" and settings_panel != null:
		settings_panel.rebuild()


## Powieki: dwie czarne zasłony (góra i dół) z łukowatą, miękką krawędzią nad pokojem w tle.
## Otwierają się od środka, dwa razy mrugają, a przyciemnienie powoli schodzi.
class Eyelids extends Control:
	signal done
	const DUR := 3.8
	const DUR_REDUCED := 1.3
	## [czas, otwarcie 0..1]
	const KEYS := [[0.0, 0.0], [0.7, 0.0], [1.45, 0.36], [1.65, 0.03], [1.85, 0.03], [2.55, 0.7], [2.72, 0.22], [3.8, 1.0]]
	var reduced := false
	var t := 0.0
	var _frozen := false
	var _done := false

	func _init() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _process(dt: float) -> void:
		if not _frozen:
			t += dt
		if t >= (DUR_REDUCED if reduced else DUR):
			finish()
		queue_redraw()

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and t > 0.2:
			accept_event()
			finish()

	func seek(v: float) -> void:
		t = v
		_frozen = true
		queue_redraw()

	func finish() -> void:
		if _done:
			return
		_done = true
		done.emit()

	func openness() -> float:
		if reduced:
			return smoothstep(0.15, DUR_REDUCED, t)
		for i in range(1, KEYS.size()):
			if t <= float(KEYS[i][0]):
				var a: Array = KEYS[i - 1]
				var b: Array = KEYS[i]
				var k := (t - float(a[0])) / maxf(0.001, float(b[0]) - float(a[0]))
				return lerpf(float(a[1]), float(b[1]), smoothstep(0.0, 1.0, k))
		return 1.0

	func _draw() -> void:
		var s := size
		var o := openness()
		var total := DUR_REDUCED if reduced else DUR
		# przyciemnienie (zaspany wzrok) schodzi do zera
		var haze := clampf(1.0 - (t - 0.6) / maxf(0.1, total - 0.6), 0.0, 1.0)
		if haze > 0.0:
			draw_rect(Rect2(Vector2.ZERO, s), Color(Pal.SUKNO_2, 0.82 * haze))
		if o >= 0.999:
			return
		var cx := s.x * 0.5
		var cy := s.y * 0.5
		var h := o * s.y * 0.62
		var rx := s.x * (0.45 + 0.6 * o)
		var n := 48
		var top := PackedVector2Array([Vector2(0, -4), Vector2(s.x, -4)])
		var bot := PackedVector2Array([Vector2(0, s.y + 4), Vector2(s.x, s.y + 4)])
		var curve_t := PackedVector2Array()
		var curve_b := PackedVector2Array()
		for i in range(n, -1, -1):
			var x := s.x * float(i) / float(n)
			var dx := (x - cx) / rx
			var off := h * sqrt(maxf(0.0, 1.0 - dx * dx))
			top.append(Vector2(x, maxf(cy - off, -4.0)))
			curve_t.append(Vector2(x, cy - off))
		for i in range(n, -1, -1):
			var x2 := s.x * float(i) / float(n)
			var dx2 := (x2 - cx) / rx
			var off2 := h * sqrt(maxf(0.0, 1.0 - dx2 * dx2))
			bot.append(Vector2(x2, minf(cy + off2, s.y + 4.0)))
			curve_b.append(Vector2(x2, cy + off2))
		var lid := Color(0.02, 0.015, 0.03, 1.0)
		draw_colored_polygon(top, lid)
		draw_colored_polygon(bot, lid)
		# miękka krawędź powiek: kilka pasm cienia w głąb otwarcia
		var feather := 10
		for k in range(1, feather + 1):
			var a := 0.55 * (1.0 - float(k) / float(feather + 1))
			var d := float(k) * maxf(2.0, s.y * 0.006)
			var pt := PackedVector2Array()
			var pb := PackedVector2Array()
			for p in curve_t:
				pt.append(p + Vector2(0, d))
			for p in curve_b:
				pb.append(p - Vector2(0, d))
			draw_polyline(pt, Color(lid, a), maxf(2.0, s.y * 0.006) + 1.0)
			draw_polyline(pb, Color(lid, a), maxf(2.0, s.y * 0.006) + 1.0)


## Zastępcze tło, dopóki nie ma scenes/train/room_view.tscn: ciemny pokój, łóżko i okno,
## za którym przesuwa się obcy świat.
class RoomFallback extends Control:
	var t := 0.0
	var _stars := []

	func _ready() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 70:
			_stars.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(0.3, 1.0)))

	func _process(dt: float) -> void:
		t += dt
		if is_visible_in_tree():
			queue_redraw()

	func _draw() -> void:
		var s := size
		draw_rect(Rect2(Vector2.ZERO, s), Pal.SCIANA_2)
		draw_rect(Rect2(0, s.y * 0.78, s.x, s.y * 0.22), Pal.CZERN)
		# okno
		var w := Rect2(s.x * 0.58, s.y * 0.16, s.x * 0.3, s.y * 0.36)
		draw_rect(w.grow(10), Pal.TUSZ)
		draw_rect(w, Pal.SUKNO_2)
		var speed := 0.0 if Game.reduced_motion else 0.04
		for st in _stars:
			var x := fposmod(st.x - t * speed * st.z, 1.0)
			var p := w.position + Vector2(x * w.size.x, st.y * w.size.y)
			draw_rect(Rect2(p, Vector2(2, 2)), Color(Pal.KARTON_3, 0.25 + 0.6 * st.z))
		# słońce albo księżyc pojawia się co jakiś czas w innym miejscu
		var cyc := int(t / 9.0)
		var ph := fmod(t, 9.0) / 9.0
		if cyc % 2 == 1:
			var cx := w.position.x + w.size.x * fposmod(0.2 + cyc * 0.37, 0.8) + w.size.x * 0.1
			var cy := w.position.y + w.size.y * (0.25 + 0.2 * sin(cyc))
			var a := sin(ph * PI)
			draw_circle(Vector2(cx, cy), w.size.y * 0.09, Color(Pal.KARTON_3, 0.7 * a))
		draw_line(Vector2(w.position.x + w.size.x * 0.5, w.position.y), Vector2(w.position.x + w.size.x * 0.5, w.end.y), Pal.TUSZ, 6)
		draw_line(Vector2(w.position.x, w.position.y + w.size.y * 0.5), Vector2(w.end.x, w.position.y + w.size.y * 0.5), Pal.TUSZ, 6)
		# łóżko i stolik
		draw_rect(Rect2(s.x * 0.5, s.y * 0.64, s.x * 0.34, s.y * 0.1), Pal.SCIANA_3)
		draw_rect(Rect2(s.x * 0.5, s.y * 0.6, s.x * 0.08, s.y * 0.05), Pal.KARTON_2.darkened(0.4))
		draw_rect(Rect2(s.x * 0.88, s.y * 0.62, s.x * 0.07, s.y * 0.16), Pal.TUSZ)
