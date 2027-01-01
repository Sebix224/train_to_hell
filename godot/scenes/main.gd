extends Control
## Cały interfejs i pętla gry. Port ui.js + main.js + style.css.

const K = preload("res://scenes/ui/theme_kit.gd")
const PanelsScript = preload("res://scenes/ui/panels.gd")
const OverlaysScript = preload("res://scenes/ui/overlays.gd")
const DemonScript = preload("res://scenes/ui/demon_table.gd")
const RowListScript = preload("res://scenes/ui/row_list.gd")
const RouteScript = preload("res://scenes/ui/route_strip.gd")
const LegScript = preload("res://scenes/ui/leg_card.gd")
const X = preload("res://scenes/ui/x_widgets.gd")
const TextFmt = preload("res://scenes/ui/text_fmt.gd")
const LobbyScript = preload("res://scenes/ui/lobby.gd")
const WakeScript = preload("res://scenes/ui/lobby_wake.gd")
const BarScript = preload("res://scenes/ui/bar_memory.gd")
const IntroScript = preload("res://scenes/ui/lobby_intro.gd")
const PauseScript = preload("res://scenes/ui/menu_pause.gd")
const STAGE_PATH := "res://scenes/train/stage_view.tscn"
const HUD_PATH := "res://scenes/ui/v2_hud.gd"

const KIND_LABEL := {"safe": "bezpieczny przystanek", "black": "czarny przystanek", "demon": "tu czeka demon"}

var panels
var ov
var demon
var stage
## Pasek HUD v2 od UI-GRA (V2.md §6), jeśli istnieje.
var hud
var lobby
var pause
## intro | lobby | wake | game
var mode := "lobby"
var _wake
var _bar
var _hold := 0.0


## Krótkie zatrzymanie gry (np. dziennik). Sekundy z v2_rules.journalPause.
func hold_game(sec: float) -> void:
	_hold = maxf(_hold, sec)


func held() -> bool:
	return _hold > 0.0
var _intro

var api_ready := false
var tab := "wagon"
var _panel_t := 0.0
var _save_t := 15.0
var _hover_pid := -1
var _tour_mode := false

# węzły
var _route: Control
var _stats_box: HBoxContainer
var _stat_labels := []
var _sound_btn: Button
var _stage_wrap: Control
var _leg
var _tip_panel: PanelContainer
var _tip: Label
var _banner: VBoxContainer
var _banner_title: Label
var _banner_sub: Label
var _depart: Button
var _hover_lbl: PanelContainer
var _ticker: VBoxContainer
var _speech: PanelContainer
var _speech_who: Label
var _speech_text: Label
var _speech_save: Button
var _speech_more: Button = null
var _speech_t := 0.0
var _tab_btns := {}
var _lists := {}
var _scroll: ScrollContainer
var _overlay: Control
var _arc: AspectRatioContainer
var _stage_top: Control
var _overlay_slot: CenterContainer
## Prompt 27: zawartość dawnych zakładek otwiera się w okienku na środku (I, U, przyciski w pokoju i lustrze).
var _sheet: Control
var _sheet_title: Label
var _sheet_links: HBoxContainer
var _hud_bar: Control
var _bottom: VBoxContainer
## Prompt 27: pod grą jest tylko miejsce na rozmowę (prostokąt z mówiącym i zdaniem).
# rozbudowa
var _xbar: VBoxContainer
var _win_btn: Button
var _threat_box: Control
var _radio_box: Control
var _radio_lbl: Label
var _radio_fill: ColorRect
var _radio_slider: HSlider
var _radio_voice: Label
var _radio_drag := false
var _threat_fill: ColorRect
var _threat_lbl: Label
var _tempo_box: HBoxContainer
var _tempo_slider: HSlider
var _tempo_lbl: Label
var _tempo_drag := false
var _xt := 0.0
## Rozmowa na dole ekranu (wykrzyknik nad głową): pas pod sceną, gra toczy się dalej.
var _dialog: PanelContainer
var _dlg_box: HBoxContainer
var _dlg_pid := -1
var _stow_wait: Array = []   # gapowicze czekający, aż skończy się trwająca rozmowa
var _dlg_last := {}
var _dlg_token := 0


func _ready() -> void:
	theme = K.build_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	api_ready = Game.has_method("tick") and Game.has_method("start_run")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot") or a == "--tour":
			_tour_mode = true

	# Ostatni zapis od razu w pamięci: lobby pokazuje z niego kolekcję, „Graj” wczytuje go jeszcze raz.
	var loaded := false
	if Save.has_method("load_game"):
		loaded = Save.load_game()
	if not loaded and Game.has_method("new_meta"):
		Game.meta = Game.new_meta()
		Game.run = null
	if Game.run != null and Game.run.get("over", false):
		Game.run = null
	_sync_settings()

	panels = PanelsScript.new(self)
	ov = OverlaysScript.new(self)
	_build()
	_connect_bus()
	_set_cursor()
	if _tour_mode:
		show_lobby()
	elif not IntroScript.available():
		show_lobby()
		lobby.play_wakeup()
	else:
		show_intro()


# ---------------------------------------------------------------- ustawienia

## Ustawienia są globalne (autoload Settings). Kopia w Game.meta.settings zostaje dla starego kodu,
## który jeszcze stamtąd czyta (np. Audio przy pierwszej klatce).
func settings() -> Dictionary:
	if not Game.meta.has("settings") or typeof(Game.meta.settings) != TYPE_DICTIONARY:
		Game.meta["settings"] = {"muted": false}
	return Game.meta.settings


func _sync_settings() -> void:
	if typeof(Game.meta) != TYPE_DICTIONARY or Game.meta.is_empty():
		return
	var s := settings()
	for k in ["volume", "muted", "fullscreen", "reduced"]:
		s[k] = Settings.get_value(k)
	Game.reduced_motion = bool(Settings.get_value("reduced"))


## Wywoływane przez panel ustawień po każdej zmianie.
func on_settings_changed() -> void:
	_sync_settings()
	if _sound_btn != null:
		_update_sound_btn()
	_update_tab_tips()


## Zmiana z klawisza (M, F11): panel ustawień, jeśli otwarty, musi się przerysować.
func _settings_external_change() -> void:
	on_settings_changed()
	if pause != null:
		pause.refresh_settings()
	if lobby != null:
		lobby.refresh_settings()


func toggle_fullscreen() -> void:
	var full := DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN
	Settings.set_value("fullscreen", full)
	_settings_external_change()


func toggle_sound() -> void:
	Settings.set_value("muted", not bool(Settings.get_value("muted")))
	_settings_external_change()


func _update_sound_btn() -> void:
	var muted := bool(Settings.get_value("muted"))
	var key := Settings.key_text("dzwiek")
	_sound_btn.modulate = Color(1, 1, 1, 0.4 if muted else 1.0)
	_sound_btn.tooltip_text = ("Dźwięk wyłączony (%s)" if muted else "Dźwięk włączony (%s)") % key


## Kursor: stylizowany kasownik (Sprites.cursor_texture od GRAFIKI), jeśli już jest.
func _set_cursor() -> void:
	if not Sprites.has_method("cursor_texture"):
		return
	var t = Sprites.cursor_texture()
	if not (t is Texture2D):
		return
	var hs = Sprites.get("CURSOR_HOTSPOT")
	var h := Vector2.ZERO
	if typeof(hs) == TYPE_VECTOR2 or typeof(hs) == TYPE_VECTOR2I:
		h = Vector2(hs)
	for shape in [Input.CURSOR_ARROW, Input.CURSOR_POINTING_HAND]:
		Input.set_custom_mouse_cursor(t, shape, h)


# ---------------------------------------------------------------- budowa układu

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Pal.CZERN
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# Odpowiedź autorki: grafika pociągu na cały ekran. Górny pasek i rozmowa leżą na scenie.
	add_child(_build_left())
	_hud_bar = _build_hud()
	_hud_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	add_child(_hud_bar)
	_hud_bar.resized.connect(_fit_stage)
	_bottom = K.vbox(8)
	_bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bottom.offset_bottom = -12
	_bottom.alignment = BoxContainer.ALIGNMENT_END
	_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bottom)
	if _speech != null:
		_bottom.add_child(_speech)
	_bottom.add_child(_dialog)
	# Prompt 27: bez paska zakładek z prawej
	_sheet = _build_sheet(_build_right())
	add_child(_sheet)

	demon = DemonScript.new()
	demon.ui = self
	demon.visible = false
	add_child(demon)

	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.visible = false
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(Pal.CZERN, 0.86)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(dim)
	_overlay_slot = CenterContainer.new()
	_overlay_slot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(_overlay_slot)
	add_child(_overlay)

	pause = PauseScript.new(self)
	add_child(pause)
	lobby = LobbyScript.new(self)
	add_child(lobby)

	_update_sound_btn()
	_update_tab_tips()
	set_tab("wagon")


func _build_hud() -> Control:
	var hud := K.panel(Color(Pal.CZERN, 0.78), 14, 6)
	var sb: StyleBoxFlat = hud.get_theme_stylebox("panel")
	sb.border_width_bottom = 1
	sb.border_color = Color(Pal.SCIANA_3, 0.8)
	var row := K.hbox(18)
	hud.add_child(row)
	var brand := K.lbl("Train to Hell", 26, Pal.LAMPA, "gotyk")
	brand.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(brand)
	_route = RouteScript.new()
	_route.custom_minimum_size = Vector2(420, 40)
	_route.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_route)
	_stats_box = K.hbox(14)
	for t in ["przystanek", "podróż", "pasażerowie", "PT"]:
		var v := K.vbox(0)
		var num := K.lbl("0", 21, Pal.KARTON_3, "dane")
		v.add_child(num)
		v.add_child(K.lbl(t, 12, Pal.KARTON_2))
		_stat_labels.append(num)
		_stats_box.add_child(v)
	row.add_child(_stats_box)
	_sound_btn = K.btn("♪", "ghost_light", func(): toggle_sound())
	_sound_btn.custom_minimum_size = Vector2(32, 32)
	# dźwięki są na razie wyłączone, więc przycisk dźwięku się nie pokazuje
	_sound_btn.visible = not Audio.SOUND_OFF
	_sound_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_sound_btn)
	var menu := K.btn("≡", "ghost_light", func(): open_pause(), "Pauza i menu (Esc)")
	menu.custom_minimum_size = Vector2(32, 32)
	menu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(menu)
	return hud


func _build_left() -> Control:
	var arc := AspectRatioContainer.new()
	_arc = arc
	arc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	arc.ratio = 16.0 / 9.0
	arc.stretch_mode = AspectRatioContainer.STRETCH_FIT
	arc.alignment_vertical = AspectRatioContainer.ALIGNMENT_CENTER
	arc.mouse_filter = Control.MOUSE_FILTER_PASS
	arc.resized.connect(_fit_stage)

	_stage_wrap = Control.new()
	_stage_wrap.clip_contents = true
	_stage_wrap.mouse_filter = Control.MOUSE_FILTER_PASS
	arc.add_child(_stage_wrap)

	if ResourceLoader.exists(STAGE_PATH):
		stage = load(STAGE_PATH).instantiate()
	else:
		var ph := ColorRect.new()
		ph.color = Pal.CZERN
		var l := K.lbl("Scena wagonu (StageView) jeszcze nie istnieje", 14, Pal.KARTON_2)
		l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		ph.add_child(l)
		stage = ph
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage_wrap.add_child(stage)
	if stage.has_signal("clicked"):
		stage.clicked.connect(_on_stage_clicked)
	else:
		stage.gui_input.connect(_on_placeholder_input)
	if stage.has_signal("hovered"):
		stage.hovered.connect(func(pid): _hover_pid = int(pid))
	stage.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	# karta odcinka i wskazówka
	var top := K.hbox(8)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 8
	top.offset_right = -8
	top.offset_top = 8
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_wrap.add_child(top)
	_stage_top = top
	_leg = LegScript.new()
	top.add_child(_leg)
	top.add_child(K.grow())
	_tip_panel = K.panel(Color(Pal.CZERN, 0.8), 9, 5)
	var tsb: StyleBoxFlat = _tip_panel.get_theme_stylebox("panel")
	tsb.border_width_left = 3
	tsb.border_color = Pal.LAMPA
	_tip_panel.custom_minimum_size = Vector2(0, 0)
	_tip_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_tip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip = K.lbl("", 12, Pal.LAMPA, "maszyna", false)
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.custom_minimum_size = Vector2(260, 0)
	_tip_panel.add_child(_tip)
	_tip_panel.visible = false
	top.add_child(_tip_panel)

	# baner stacji
	_banner = K.vbox(0)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_banner.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.modulate = Color(1, 1, 1, 0)
	_banner_title = K.lbl("", 64, Pal.KARTON_3, "gotyk")
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_title.add_theme_color_override("font_shadow_color", Pal.CZERN)
	_banner_title.add_theme_constant_override("shadow_offset_y", 3)
	_banner_title.add_theme_constant_override("shadow_outline_size", 6)
	_banner_sub = K.lbl("", 14, Pal.LAMPA)
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub.add_theme_color_override("font_shadow_color", Pal.CZERN)
	_banner_sub.add_theme_constant_override("shadow_offset_y", 1)
	_banner.add_child(_banner_title)
	_banner.add_child(_banner_sub)
	_stage_wrap.add_child(_banner)

	# odjazd
	_depart = K.btn("Odjazd  [D]", "lamp_dark", func(): Game.depart_now(), "Odjazd")
	_depart.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_depart.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_depart.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_depart.offset_right = -10
	_depart.offset_bottom = -58   # Prompt 27: prawy dolny róg należy do ikony dziennika
	_depart.visible = false
	_stage_wrap.add_child(_depart)
	_build_xbar()

	# HUD v2 (UI-GRA): stamina, autokliker, turbo, cykl, miejsca, sloty kasowania, QTE omdlenia
	var hud_script = load(HUD_PATH) if ResourceLoader.exists(HUD_PATH) else null
	if hud_script is Script and hud_script.can_instantiate():
		hud = hud_script.new(self)
		if hud is Control:
			hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_stage_wrap.add_child(hud)
		else:
			hud = null

	# Prompt 9: dolny pasek wypowiedzi (komentarze demona w tle), bez zmiany całego tła
	_build_speech()

	# podpowiedź nad pasażerem
	_hover_lbl = K.panel(Color(Pal.CZERN, 0.88), 7, 3, 1, Pal.KARTON_2)
	_hover_lbl.add_child(K.lbl("", 12, Pal.KARTON_3))
	_hover_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_lbl.visible = false
	_stage_wrap.add_child(_hover_lbl)

	_dialog = _build_dialog()

	# Prompt 27: bez dziennika zdarzeń pod grą. Wpisy zostają tylko w pamięci (testy), nic ich nie pokazuje.
	_ticker = K.vbox(1)
	_ticker.visible = false
	_stage_wrap.add_child(_ticker)
	return arc


## Scena 16:9 zajmuje tyle, ile się da; pod nią stałe miejsce na rozmowę (Prompt 27).
func _fit_stage() -> void:
	if _stage_wrap == null or _hud_bar == null:
		return
	# Scena zajmuje cały ekran (16:9, przy innych proporcjach czarne pasy). Górny pasek leży na niej,
	# więc tabliczki sceny (HUD, karta odcinka) zaczynają się pod paskiem.
	var inset := maxf(0.0, _hud_bar.get_global_rect().end.y - _stage_wrap.get_global_rect().position.y)
	if hud != null and absf(hud.offset_top - inset) > 0.5:
		hud.offset_top = inset
	if _stage_top != null and absf(_stage_top.offset_top - (inset + 8.0)) > 0.5:
		_stage_top.offset_top = inset + 8.0
	if _xbar != null and absf(_xbar.offset_top - (inset + 100.0)) > 0.5:
		_xbar.offset_top = inset + 100.0
	# prostokąt rozmowy na dole sceny, wyśrodkowany
	var sw := clampf(_stage_wrap.size.x - 48.0, 320.0, 1100.0)
	for n in [_dialog, _speech]:
		if n != null and absf(n.custom_minimum_size.x - sw) > 0.5:
			n.custom_minimum_size.x = sw
	if _bottom != null:
		var gap := maxf(0.0, size.y - _stage_wrap.get_global_rect().end.y)
		if absf(_bottom.offset_bottom - (-12.0 - gap)) > 0.5:
			_bottom.offset_bottom = -12.0 - gap


func _build_right() -> Control:
	var p := K.panel(Pal.SCIANA, 0, 0)
	var psb: StyleBoxFlat = p.get_theme_stylebox("panel")
	psb.border_width_left = 2
	psb.border_color = Pal.CZERN
	psb.border_width_right = 2
	psb.border_width_top = 2
	psb.border_width_bottom = 2
	var col := K.vbox(0)
	p.add_child(col)
	var head := K.panel(Pal.CZERN, 12, 6)
	var hr := K.hbox(8)
	head.add_child(hr)
	_sheet_title = K.lbl("", 24, Pal.KARTON_3, "gotyk")
	_sheet_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hr.add_child(_sheet_title)
	_sheet_links = K.hbox(6)
	hr.add_child(_sheet_links)
	hr.add_child(K.btn("Zamknij  [Esc]", "lamp", func(): set_tab("wagon")))
	K.close_x(hr, func(): set_tab("wagon"))
	col.add_child(head)
	var tabs := GridContainer.new()
	tabs.columns = 5
	tabs.add_theme_constant_override("h_separation", 0)
	tabs.add_theme_constant_override("v_separation", 0)
	var tb := K.panel(Pal.CZERN, 0, 0)
	tb.add_child(tabs)
	tb.visible = false
	col.add_child(tb)
	var i := 0
	for t in PanelsScript.TABS:
		i += 1
		var id: String = t[0]
		var b := K.btn(t[1], "tab", func(): set_tab(id), "%s (%d)" % [t[1], i])
		b.set_meta("idx", i)
		b.set_meta("name", t[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var badge := K.panel(Pal.KREW_2, 3, 0)
		var bl := K.lbl("", 9, Pal.KARTON_3, "maszyna_b")
		badge.add_child(bl)
		badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		badge.offset_left = -15
		badge.offset_top = 1
		badge.offset_right = -1
		badge.visible = false
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(badge)
		b.set_meta("badge", badge)
		b.set_meta("badge_lbl", bl)
		_tab_btns[id] = b
		tabs.add_child(b)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	var mm := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		mm.add_theme_constant_override("margin_" + side, 10)
	mm.add_theme_constant_override("margin_right", 14)
	mm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(mm)
	var stack := K.vbox(0)
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mm.add_child(stack)
	for t in PanelsScript.TABS:
		var rl: VBoxContainer = RowListScript.new()
		rl.visible = false
		stack.add_child(rl)
		_lists[t[0]] = rl
	return p


## Okienko na środku ekranu z zawartością dawnej zakładki. Klik obok albo Esc zamyka.
func _build_sheet(panel: Control) -> Control:
	var root := Control.new()
	root.name = "Sheet"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.visible = false
	var dim := ColorRect.new()
	dim.color = Color(Pal.CZERN, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			set_tab("wagon"))
	root.add_child(dim)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -340.0
	panel.offset_right = 340.0
	panel.offset_top = 64.0
	panel.offset_bottom = -24.0
	root.add_child(panel)
	return root


func sheet_open() -> bool:
	return _sheet != null and _sheet.visible


func _sheet_name(id: String) -> String:
	if id == "pet":
		return PanelsScript.pet_tab_name()
	for t in PanelsScript.TABS:
		if t[0] == id:
			return t[1]
	return ""


## Przejścia między pokrewnymi okienkami (ekwipunek i warsztat to jedno miejsce pracy).
func _sheet_links_update(id: String) -> void:
	for c in _sheet_links.get_children():
		_sheet_links.remove_child(c)
		c.queue_free()
	var links := {"inv": [["work", "Warsztat"]], "work": [["inv", "Ekwipunek  [%s]" % Settings.key_text("ekwipunek")]]}
	for l in links.get(id, []):
		var to: String = l[0]
		_sheet_links.add_child(K.btn(l[1], "ghost_light", func(): set_tab(to)))


func _connect_bus() -> void:
	Bus.log_msg.connect(add_log)
	Bus.demon_changed.connect(func(d): demon.on_changed(d))
	Bus.death.connect(func(_i):
		hide_demon()
		close_dialog()
		ov.show_death())
	Bus.event_started.connect(func(ev): ov.show_event(ev))
	Bus.departed.connect(_on_departed)
	Bus.knowledge.connect(func(t): toast("Wiedza: %s. %s" % [t.get("name", ""), t.get("perkName", "")]))
	Bus.black_summary.connect(func(s): toast("Zniknęło %d. Pojawiło się %d. Wygląda inaczej: %d." % [int(s.gone), int(s.came), int(s.changed)]))
	Bus.exposed.connect(func(e): toast("Podmieniec zdemaskowany." if e.ok else "%s był sobą." % e.name))
	Bus.arrived.connect(_on_arrived)
	Bus.x_event.connect(_on_x_event)
	Bus.v2_event.connect(_on_v2_talk)


## Odpowiedź autorki: krótki jumpscare (czarna plama z potworną twarzą przebija się przez szybę).
func scare_ok() -> bool:
	var r = Game.run
	return r != null and not r.over and mode == "game" and String(r.phase) != "demon" and not dialog_open() and not pause.visible


func scare(big: bool = false, dur: float = 0.5) -> void:
	var j = load("res://scenes/ui/jumpscare.gd").new()
	j.big = big
	j.dur = dur
	add_child(j)
	Audio.sfx("bad")


## Życie 0: czarny ekran „Nie uciekniesz.” w kolorze ducha, bez punktów; kliknięcie zaczyna 1. życie.
var _l0_end: Control = null


func show_life0_end(text: String) -> void:
	if _l0_end != null:
		_l0_end.queue_free()
	mode = "l0end"
	_l0_end = load("res://scenes/ui/life0_end.gd").new()
	if text != "":
		_l0_end.text = text
	_l0_end.finished.connect(func():
		_l0_end.queue_free()
		_l0_end = null
		start_run("", "", ""))
	add_child(_l0_end)


func _cold_answer(hide: bool) -> void:
	if hide:
		Cond.cold_hide()
	else:
		Cond.cold_skip()
	hide_overlay()


## Prompt 28: czerwona dioda zaczyna rozmowę; pasażerowie czasem mówią sami, w tle (gra się nie zatrzymuje).
func _on_v2_talk(kind: String, info: Dictionary) -> void:
	if mode != "game":
		return
	match kind:
		"curio":
			# autorka (18 grudnia): ciekawostka o tym, co było kiedyś
			ov.show_curio(info)
		"sudden_death":
			# autorka (18 grudnia): ciało można schować w chłodni, gdy konduktor ją zna i jest miejsce
			if bool(info.get("cold", false)):
				ov.show_confirm(str(info.get("name", "")), "", "Zostaw", _cold_answer.bind(false), "Schowaj ciało", _cold_answer.bind(true))
		"self_say":
			# słowa samego konduktora (jego kolor), np. po znalezieniu skrawka o maszynie
			if str(info.get("text", "")) != "":
				show_speech({"text": str(info.text), "kind": "player"})
		"ghost_say":
			# życie 0: duch starszego konduktora (widzi go tylko gracz)
			if str(info.get("text", "")) != "":
				show_speech({"text": str(info.text), "kind": "ghost"})
		"scare":
			# mini jumpscare tylko w zwykłej grze: nie przy rozmowie, nie u demona, nie w menu
			if not bool(info.get("mini", false)) or scare_ok():
				scare(bool(info.get("big", false)), float(info.get("dur", 0.5)))
		"memory_scene":
			# autorka (25 grudnia): „Przypomnij sobie” przy stole demona; wspomnienie bez słów
			if str(info.get("when", "")) == "demon":
				demon.mem_on = true
				memory_fx(float(info.get("sec", 6.0)), int(info.get("idx", -1))).connect("finished", demon.memory_done)
			else:
				memory_fx(float(info.get("sec", 6.0)), int(info.get("idx", -1)))
		"l0_demon":
			get_tree().create_timer(0.8).timeout.connect(func():
				if Game.run != null and Game.run.get("demon") != null and not Game.run.over:
					show_demon())
		"l0_end":
			hide_demon()
			close_dialog()
			show_life0_end(str(info.get("text", "")))
		"stow":
			var pid := int(info.get("pid", -1))
			if pid >= 0:
				# przegląd 20 grudnia: gapowicz nie przerywa trwającej rozmowy (np. jedynej z naukowcem), czeka na jej koniec
				if dialog_open() and _dlg_pid != pid:
					if not _stow_wait.has(pid):
						_stow_wait.append(pid)
				else:
					open_stow.call_deferred(pid)
		"pax_talk":
			# odpowiedź drugiego pasażera zastępuje pierwszą wypowiedź w pasku
			if dialog_open() or (_speech != null and _speech.visible and not bool(info.get("reply", false))) or str(info.get("text", "")) == "":
				return
			show_speech({"who": str(info.get("who", "")), "text": str(info.text), "kind": "pax", "pid": int(info.get("pid", -1)), "save": Cond.journal_pax_open(), "talk": true, "more": bool(info.get("more", false))})


func _on_arrived(e: Dictionary) -> void:
	banner(e.st.name, "%s · przystanek %d" % [KIND_LABEL.get(e.kind, ""), Data.stop_no(int(e.station))])
	if e.kind == "demon":
		get_tree().create_timer(1.8).timeout.connect(func():
			if Game.run != null and Game.run.get("demon") != null and not Game.run.over:
				show_demon())


# ---------------------------------------------------------------- pętla

func _process(delta: float) -> void:
	var dt := minf(delta, 0.1)
	var r = Game.run
	_tick_speech(dt)
	# odpowiedź autorki: czytanie dziennika zatrzymuje grę na chwilę (5 s), Esc zatrzymuje całkiem
	if _hold > 0.0 and not pause.visible:
		_hold = maxf(0.0, _hold - dt)
	if mode == "game" and not pause.visible and api_ready and r != null and not r.over and _hold <= 0.0:
		Game.tick(dt)
		# odpowiedź autorki: duch pojawia się drugi raz, gdy nikt nie rozmawia (po pokazaniu skrawka naukowcowi)
		if not dialog_open():
			Cond.ghost2_try()
		_update_hud()
		_tick_pstate(dt)
		_panel_t -= dt
		if _panel_t <= 0.0:
			_panel_t = 0.25
			_auto_claim()
			refresh_panel(false)
		_save_t -= dt
		if _save_t <= 0.0:
			_save_t = 15.0
			Save.save()
		_update_xbar()
		_xt -= dt
		if _xt <= 0.0:
			_xt = 0.4
			if playing() and not Ext.caught().is_empty():
				ov.show_caught()
	_update_hover()


## Prompt 27: dzienny przydział odbiera się sam (zadania z wersji 0.1 usunięte, autorka 18 grudnia).
func _auto_claim() -> void:
	if bool(Game.daily_status().get("can", false)):
		Game.claim_daily()


func _update_hud() -> void:
	var r = Game.run
	var S: Dictionary = Game.S
	var rx = r.get("x")
	var ptv := int(rx.get("pt", 0)) if typeof(rx) == TYPE_DICTIONARY else 0
	var vals := [str(Data.stop_no(int(r.station))), str(int(r.journey)), "%d/%d" % [r.passengers.size(), int(S.get("capacity", 24))], str(ptv)]
	for i in vals.size():
		if _stat_labels[i].text != vals[i]:
			_stat_labels[i].text = vals[i]
	# Prompt 31: punkty trasy liczą się dopiero w kartach (faza 3), więc licznik nie pojawia się wcześniej
	var pt_box: Control = _stat_labels[3].get_parent()
	var pt_on: bool = Demon.game_phase() >= 3 and not Ext.deck().is_empty()
	if pt_box.visible != pt_on:
		pt_box.visible = pt_on

	var travel: bool = r.phase == "travel"
	var next_n: int = Game.next_station_n() if Game.has_method("next_station_n") else int(r.station) + 1
	var st: Dictionary = Data.station_at(next_n if travel else maxi(1, int(r.station)))
	var kind: String = st.kind
	if r.flags.get("allBlack", false) and kind == "safe":
		kind = "black"
	var frac := 0.0
	var label := ""
	match r.phase:
		"travel":
			frac = clampf(float(r.t) / maxf(0.001, float(r.legDur)), 0.0, 1.0)
			label = "Następny przystanek"
		"stop":
			frac = 1.0 - float(r.stopLeft) / maxf(0.001, float(r.stopDur))
			# Prompt 28: przed odjazdem pociąg jest zamknięty, aż bilety wsiadających są skasowane
			label = "Pociąg zamknięty" if Cond.train_closed() else "Postój"
		"black":
			frac = float(r.blackT) / maxf(0.001, float(r.blackDur))
			label = "Postój"
		"demon":
			frac = 1.0
			label = "Postój"
		_:
			frac = 1.0
			label = "Między światami"
	var tunnel: bool = r.phase == "tunnel"
	_leg.set_data(label, "Tunel" if tunnel else st.name, "" if tunnel else KIND_LABEL[kind], "safe" if (kind == "safe" or tunnel) else kind, frac)
	_depart.visible = r.phase == "stop" and not Cond.train_closed() and not Cond.l0_holds()

	# Autorka: bez podpowiedzi na scenie (zadania są w zakładce Zadania)
	var tip := ""
	if _tip.text != tip:
		_tip.text = tip
		_tip_panel.visible = tip != ""
	# Prompt 23 (nic nie zakrywa ekranu): podpowiedź mieści się między tabliczką miejsc a prawą krawędzią sceny
	if _tip_panel.visible and hud != null and is_instance_valid(hud) and hud.get("_loc") != null:
		var loc: Control = hud._loc
		var room := _stage_wrap.get_global_rect().end.x - 8.0 - (loc.get_global_rect().end.x + 8.0) - 21.0
		var tw := clampf(room, 150.0, 260.0)
		if absf(_tip.custom_minimum_size.x - tw) > 1.0:
			_tip.custom_minimum_size = Vector2(tw, 0)
			_tip_panel.reset_size()


func _update_hover() -> void:
	var r = Game.run
	if _hover_pid < 0 or r == null or _overlay.visible or demon.visible or mode != "game" or pause.visible or sheet_open():
		_hover_lbl.visible = false
		return
	var txt := ""
	for p in r.passengers:
		if int(p.id) == _hover_pid:
			# Prompt 28: opis mówiącego zamiast numeru i fachu (fach poznaje się w rozmowie)
			txt = Cond.speaker(p)
			break
	if txt == "":
		_hover_lbl.visible = false
		return
	var l: Label = _hover_lbl.get_child(0)
	l.text = txt
	_hover_lbl.visible = true
	_hover_lbl.reset_size()
	var mp := _stage_wrap.get_local_mouse_position() + Vector2(14, -26)
	mp.x = clampf(mp.x, 0, _stage_wrap.size.x - _hover_lbl.size.x)
	mp.y = clampf(mp.y, 0, _stage_wrap.size.y - _hover_lbl.size.y)
	_hover_lbl.position = mp


# ---------------------------------------------------------------- panele

## Widoczność zakładki: PanelsScript.tab_visible (UI-GRA), a bez niej stara reguła Ekwipunku.
func _tab_visible(id: String) -> bool:
	if panels != null and panels.has_method("tab_visible"):
		return bool(panels.tab_visible(id))
	return id != "inv" or Ext.inv_unlocked()


func _update_tab_tips() -> void:
	pass   # Prompt 27: bez zakładek i ich klawiszy 1–9


func set_tab(id: String) -> void:
	if id != "wagon" and not _tab_visible(id):
		return
	tab = id
	# Prompt 15, scena 6: demon komentuje, kiedy gracz zagląda do notesu
	if id == "log":
		Demon.on_notebook()
	for k in _tab_btns.keys():
		var b: Button = _tab_btns[k]
		b.theme_type_variation = "TabOn" if k == id else "Tab"
	for k in _lists.keys():
		_lists[k].visible = k == id
	_scroll.scroll_vertical = 0
	if _sheet != null:
		_sheet.visible = id != "wagon"
		_sheet_title.text = _sheet_name(id)
		_sheet_links_update(id)
	if id != "wagon":
		_hover_pid = -1
	refresh_panel(true)


func refresh_panel(_force: bool = false) -> void:
	var r = Game.run
	if not api_ready or r == null or r.over:
		return
	for k in _tab_btns.keys():
		var b: Button = _tab_btns[k]
		var n: int = panels.badge(k) + panels.xbadge(k)
		var vis: bool = k == "wagon" or _tab_visible(k)
		if b.visible != vis:
			b.visible = vis
			if not vis and tab == k:
				set_tab("wagon")
				return
		if k == "pet":
			var pn := PanelsScript.pet_tab_name()
			if b.text != pn:
				b.text = pn
				b.set_meta("name", pn)
		var badge: Control = b.get_meta("badge")
		badge.visible = n > 0
		var bl: Label = b.get_meta("badge_lbl")
		if bl.text != str(n):
			bl.text = str(n)
	if tab != "wagon" or _force:
		_lists[tab].sync(panels.specs(tab))


func clear_panels() -> void:
	for k in _lists.keys():
		_lists[k].clear_all()


# ---------------------------------------------------------------- dolny pasek wypowiedzi (Prompt 9)

func _build_speech() -> void:
	# Prompt 7 i 9: pasek jest pod sceną (nad dziennikiem zdarzeń), więc nie zakrywa wagonu
	_speech = K.panel(Color(0.03, 0.02, 0.05, 0.94), 14, 8, 1, Pal.FIOLET_2)
	_speech.mouse_filter = Control.MOUSE_FILTER_STOP
	_speech.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var v := K.vbox(2)
	_speech.add_child(v)
	var top := K.hbox(8)
	_speech_who = K.lbl("", 13, Pal.LAMPA, "maszyna_b")
	_speech_who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_speech_who)
	_speech_save = K.btn("Zapisz w notatniku", "ghost_light", Callable())
	top.add_child(_speech_save)
	v.add_child(top)
	_speech_text = K.lbl("", 16, Pal.KARTON_3, "maszyna", true)
	v.add_child(_speech_text)
	# odpowiedź autorki: rozmowa w tle wydłuża się, gdy gracz słucha; bez kliknięcia po chwili odchodzi
	_speech_more = K.btn(str(Data.story.get("talks", {}).get("more", "Słuchaj dalej")), "ghost_light", func():
		Cond.talk_more())
	_speech_more.size_flags_horizontal = Control.SIZE_SHRINK_END
	_speech_more.visible = false
	v.add_child(_speech_more)
	_speech.visible = false
	_speech.visibility_changed.connect(_on_speech_vis)


func _on_speech_vis() -> void:
	_fit_stage()


## info: {who, text, kind, save}. Znika sam po kilku sekundach (dłużej, gdy można zapisać).
func show_speech(info: Dictionary) -> void:
	if _speech == null:
		return
	var text := str(info.get("text", ""))
	if text == "":
		return
	var who := str(info.get("who", ""))
	var can := bool(info.get("save", false))
	var kind := str(info.get("kind", "comment"))
	var more := bool(info.get("more", false))
	if not bool(info.get("talk", false)):
		Cond.talk_leave()
	_speech_more.visible = more
	_speech_who.text = who
	_speech_who.visible = who != ""
	# odpowiedź autorki: pasażer w tle ma swój kolor, słowa gracza tylko swój, informacje inny
	var player := kind == "player"
	var ghost := kind == "ghost"
	_speech_who.add_theme_color_override("font_color", Pal.GRACZ if player else (Pal.MOWI_TLO if kind == "pax" else Pal.LAMPA))
	_speech_text.add_theme_color_override("font_color", Pal.GRACZ if player else (Pal.DUCH if ghost else (Pal.KARTON_3 if who != "" else Pal.INFO_ROZMOWA)))
	_speech_text.text = TextFmt.lines("„%s”" % text if (who != "" and not player) or ghost else text)
	_speech_save.visible = can
	_speech_save.disabled = false
	_speech_save.text = str(Data.story.get("demon", {}).get("save", "Zapisz w notatniku"))
	for c in _speech_save.pressed.get_connections():
		_speech_save.pressed.disconnect(c.callable)
	var spid := int(info.get("pid", -1))
	if can and kind == "pax":
		# Prompt 29: gracz sam decyduje, co zapisuje (rozmowa w tle trafia do wpisu pasażera)
		_speech_save.pressed.connect(func():
			var sp := _pax(spid)
			if not sp.is_empty() and Cond.journal_pax_open():
				Cond.pax_note(sp, "„%s”" % text, true)
				_speech_save.disabled = true
				_speech_save.text = str(Data.story.get("demon", {}).get("saved", "Zapisane w notatniku."))
				_speech_t = minf(_speech_t, 2.0)
				Audio.sfx("card"))
	elif can:
		_speech_save.pressed.connect(func():
			if Demon.save_note(text, kind):
				_speech_save.disabled = true
				_speech_save.text = str(Data.story.get("demon", {}).get("saved", "Zapisane w notatniku."))
				_speech_t = minf(_speech_t, 2.0)
				Audio.sfx("card")
				refresh_panel(true))
	_speech.visible = true
	_speech_t = 12.0 if can else 7.0
	if more:
		_speech_t = Cond.talk_wait(text)
	add_log("%s: „%s”" % [who, text] if who != "" else text, "info")


## Odpowiedź autorki: presja = drżenie obrazu, strach = czarne plamy, krwawienie = czerwone brzegi.
var _pfx: Control = null
var _shook := false


func _tick_pstate(_dt: float) -> void:
	if not Cond.has_method("pstate"):
		return
	var st: Dictionary = Cond.pstate()
	if _pfx == null and _stage_wrap != null:
		_pfx = load("res://scenes/ui/pstate_fx.gd").new()
		_stage_wrap.add_child(_pfx)
	if _pfx != null:
		_pfx.set_state(st)
	var p := float(st.get("press", 0.0))
	if stage != null and stage is Control:
		if p > 0.0:
			var a := 2.0 + 4.0 * p
			stage.position = Vector2(randf_range(-a, a), randf_range(-a, a))
			_shook = true
		elif _shook:
			stage.position = Vector2.ZERO
			_shook = false


func _tick_speech(delta: float) -> void:
	if _speech == null or not _speech.visible:
		return
	_speech_t -= delta
	if _speech_t <= 0.0:
		_speech.visible = false
		Cond.talk_leave()


# ---------------------------------------------------------------- ticker, tosty, baner

func add_log(text: String, kind: String) -> void:
	if _ticker_has(text):
		return
	var l := K.lbl(text, 12, Pal.SNIEDZ if kind == "good" else (Pal.ZLE if kind == "bad" else Pal.KARTON_2))
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ticker.add_child(l)
	while _ticker.get_child_count() > 8:
		var c := _ticker.get_child(0)
		_ticker.remove_child(c)
		c.queue_free()


func clear_log() -> void:
	for c in _ticker.get_children():
		c.queue_free()


## Prompt 7: napisy nie zakrywają ekranu. Komunikat trafia do paska wiadomości pod sceną (wyróżniony),
## zamiast wisieć nad pasażerami. Ten sam tekst nie powtarza się dwa razy z rzędu.
## Ten sam komunikat nie stoi w pasku dwa razy (tost i wpis w logu mówią często to samo).
func _ticker_has(text: String) -> bool:
	var n := _ticker.get_child_count()
	for k in range(n - 1, maxi(-1, n - 5), -1):
		var c = _ticker.get_child(k)
		if c is Label and not c.is_queued_for_deletion() and (c.text == text or c.text == "› " + text):
			return true
	return false


func _on_departed(_i) -> void:
	hide_demon()
	# śpiący konduktor gwizdu nie widzi
	if not Cond.sleeping():
		whistle()


## Wspomnienie konduktora: animacja bez słów na cały ekran; gra stoi, dopóki trwa.
func memory_fx(sec: float, idx: int) -> Control:
	var fx: Control = preload("res://scenes/ui/memory_fx.gd").new()
	fx.dur = sec
	fx.idx = idx
	hold_game(sec)
	add_child(fx)
	return fx


## Autorka (19 grudnia): gwizd przy odjeździe, jako animacja (dźwięki zrobimy później).
func whistle() -> Control:
	var fx: Control = preload("res://scenes/ui/whistle_fx.gd").new()
	_stage_wrap.add_child(fx)
	return fx


func toast(text: String) -> void:
	if text == "" or _ticker_has(text):
		return
	var l := K.lbl("› " + text, 12, Pal.LAMPA, "maszyna_b")
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.tooltip_text = text
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	_ticker.add_child(l)
	while _ticker.get_child_count() > 8:
		var c := _ticker.get_child(0)
		_ticker.remove_child(c)
		c.queue_free()


func banner(title: String, sub: String) -> void:
	_banner_title.text = title
	_banner_sub.text = sub
	var tw := _banner.create_tween()
	if Game.reduced_motion:
		_banner.modulate.a = 1.0
		tw.tween_interval(1.8)
		tw.tween_property(_banner, "modulate:a", 0.0, 0.2)
		return
	_banner.modulate.a = 0.0
	tw.tween_property(_banner, "modulate:a", 1.0, 0.34)
	tw.tween_interval(1.4)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.66)


# ---------------------------------------------------------------- nakładki

func show_overlay(node: Control) -> void:
	for c in _overlay_slot.get_children():
		_overlay_slot.remove_child(c)
		c.queue_free()
	_overlay_slot.add_child(node)
	_overlay.visible = true


func hide_overlay() -> void:
	for c in _overlay_slot.get_children():
		_overlay_slot.remove_child(c)
		c.queue_free()
	_overlay.visible = false


func overlay_visible() -> bool:
	return _overlay.visible


func show_demon() -> void:
	demon.visible = true
	demon.render()


func hide_demon() -> void:
	demon.visible = false
	demon.clear()


## Zgodność ze starym kodem: „ustawienia” to teraz pauza (w grze) albo podekran lobby.
func toggle_settings() -> void:
	if mode == "game":
		if pause.visible:
			pause.close()
		else:
			open_pause()
			pause.open("settings")
	elif mode == "lobby":
		if lobby.sub == "settings":
			lobby.close_sub()
		else:
			lobby.show_sub("settings")


func quit_game() -> void:
	_save_now()
	get_tree().quit()


# ---------------------------------------------------------------- intro, lobby, pauza

func show_intro() -> void:
	mode = "intro"
	lobby.visible = false
	_intro = IntroScript.new()
	_intro.finished.connect(_on_intro_done)
	add_child(_intro)


## Intro kończy się pobudką w pokoju w pociągu; dopiero potem pokazuje się menu.
func _on_intro_done() -> void:
	if _intro != null:
		_intro.queue_free()
		_intro = null
	show_lobby()
	lobby.play_wakeup()


func show_lobby() -> void:
	mode = "lobby"
	_hover_pid = -1
	close_dialog()
	pause.close()
	hide_demon()
	hide_overlay()
	lobby.modulate.a = 1.0
	lobby.open()


func lobby_visible() -> bool:
	return lobby != null and lobby.visible


## „Graj”: ostatni zapis, a jeśli slot jest pusty, nowa gra w nim.
func lobby_play() -> void:
	var i := int(Save.last_slot())
	if Save.load_slot(i):
		_enter_loaded()
	else:
		lobby_new_game(i)


func lobby_load_slot(i: int) -> void:
	if Save.load_slot(i):
		_enter_loaded()
	else:
		lobby.refresh()


## „Nowa gra” (autorka): gra od początku (wspomnienie z baru, życie 0). Zaczyna się w pierwszym pustym zapisie,
## stare gry zostają w „Zapisach”; gdy wszystkie są zajęte, lobby pyta, czy zastąpić ostatnio grany.
func lobby_fresh() -> void:
	for s in Save.slots():
		if bool(s.get("empty", true)):
			lobby_new_game(int(s.slot))
			return
	lobby.show_sub("new")


func lobby_restart_slot(i: int) -> void:
	lobby_delete_slot(i)
	lobby_new_game(i)


func lobby_new_game(i: int) -> void:
	Save.new_game(i)
	_sync_settings()
	start_wake()


func lobby_delete_slot(i: int) -> void:
	Save.delete_slot(i)
	if i == int(Save.current):
		Game.meta = Game.new_meta()
		Game.run = null
		Game.death = null
		_sync_settings()
	lobby.refresh()


func _enter_loaded() -> void:
	_sync_settings()
	lobby.visible = false
	mode = "game"
	hide_overlay()
	hide_demon()
	clear_log()
	clear_panels()
	if bool(Game.meta.get("part1Done", false)):
		# ukończony zapis: jeszcze raz ostatnia animacja, potem menu (nowa gra w „Nowa gra”)
		Game.run = null
		ov.show_meadow()
	elif Game.run != null and not Game.run.get("over", false):
		set_tab("wagon")
		resume_game()
	elif not Game.meta.get("seenIntro", false):
		start_wake()
	else:
		ov.show_loop_sheet()


## Nowa gra: ciemność, głos demona, klikanie, opis, pokój i wybór zwierzaka. Pierwszą kartkę
## poprzedniego konduktora gracz znajduje w pokoju już po starcie (Cond.find_note).
func start_wake() -> void:
	lobby.visible = false
	pause.close()
	hide_overlay()
	hide_demon()
	# odpowiedź autorki: zanim konduktor otworzy oczy, ostatnie wspomnienie z dawnego życia (bar)
	if _bar == null and BarScript.available() and not bool(Game.meta.get("seenBar", false)):
		mode = "memory"
		_bar = BarScript.new()
		_bar.finished.connect(_on_bar_done)
		add_child(_bar)
		return
	_open_wake()


func _on_bar_done() -> void:
	Game.meta["seenBar"] = true
	if _bar != null:
		_bar.queue_free()
		_bar = null
	_open_wake()


func _open_wake() -> void:
	mode = "wake"
	if _wake != null:
		_wake.queue_free()
	_wake = WakeScript.new(self)
	_wake.finished.connect(_on_wake_done)
	add_child(_wake)


func _on_wake_done() -> void:
	Game.meta["seenIntro"] = true
	# Prompt 11: zwierzę gracz znajdzie na 2. przystanku
	if _wake != null:
		_wake.queue_free()
		_wake = null
	mode = "game"
	start_run("", "", "")


func open_pause() -> void:
	if mode != "game":
		return
	_hover_pid = -1
	pause.open("menu")


func resume_from_pause() -> void:
	pause.close()


func save_manual() -> void:
	if mode != "game" or Game.meta.is_empty():
		return
	Save.save_slot(int(Save.current))
	var t := "Zapisano grę (zapis %d)." % int(Save.current)
	toast(t)
	pause.say(t)
	Audio.sfx("good")


func exit_to_lobby() -> void:
	_save_now()
	pause.close()
	show_lobby()


func _on_escape() -> void:
	match mode:
		"intro":
			if _intro != null:
				_intro.finish()
		"lobby":
			lobby.back()
		"memory":
			if _bar != null:
				_bar.skip()
		"wake":
			if _wake != null:
				_wake.skip_voice()
		"game":
			if pause.visible:
				pause.back()
			elif sheet_open():
				set_tab("wagon")
			elif dialog_open():
				close_dialog()
			else:
				open_pause()


func _key_capture() -> bool:
	for p in [lobby.settings_panel if lobby != null else null, pause.settings_panel if pause != null else null]:
		if p != null and is_instance_valid(p) and p.capturing != "":
			return true
	return false


# ---------------------------------------------------------------- przebieg gry

func start_intro_or_loop() -> void:
	if not Game.meta.get("seenIntro", false):
		start_wake()
	else:
		ov.show_loop_sheet()


func start_run(pet: String, challenge: String, pet_name: String = "") -> void:
	mode = "game"
	lobby.visible = false
	close_dialog()
	pause.close()
	hide_demon()
	hide_overlay()
	clear_log()
	clear_panels()
	var opts := {"challengeId": challenge if challenge != "" else null}
	if pet != "":
		opts.pet = pet
		opts.petName = pet_name
	Game.start_run(opts)
	# Konduktor budzi się w swoim pokoju
	if Cond.has_method("ensure"):
		Cond.ensure()
	Cond.go("pokoj")
	set_tab("wagon")
	after_start()
	# Prompt 22: pod łóżkiem leży kartka 1 z morskim kółkiem, na dole napis samouczka
	if Cond.has_method("place_first_note"):
		Cond.place_first_note()


func after_start() -> void:
	refresh_panel(true)
	_update_hud()
	if Game.daily_status().can:
		toast("Paczka od pasażerów czeka w Zadaniach.")



func resume_game() -> void:
	hide_overlay()
	Game.resume()
	var r = Game.run
	if r.phase == "demon" and r.get("demon") != null:
		show_demon()
	elif r.phase == "tunnel":
		Game.enter_tunnel()   # stary zapis stojący na ekranie tunelu (ekranu już nie ma)
	elif r.get("eventId") != null:
		var ev := Data.find_by_id(Data.events, str(r.eventId))
		if not ev.is_empty():
			ov.show_event(ev)
		else:
			r.eventId = null
	else:
		_mark_seen()
	refresh_panel(true)


func _mark_seen() -> void:
	if Game.meta.has("savedAt"):
		Game.meta["savedAt"] = Game.now_sec()


func claim_daily() -> void:
	var rw = Game.claim_daily()
	if rw != null:
		toast("Paczka od pasażerów: " + Game.reward_text(rw))
	Audio.sfx("coin")
	refresh_panel(true)


func ask_abandon() -> void:
	ov.show_confirm("Zakończyć pętlę?", "Zaczniesz od nowa.", "Zostań", func(): hide_overlay(), "Zakończ", func():
		hide_overlay()
		hide_demon()
		Game.die("tribute"))


## Zapis tylko w trakcie gry: w lobby slot mógł zostać właśnie usunięty.
func _save_now() -> void:
	if api_ready and mode == "game" and not Game.meta.is_empty():
		Save.save()


# ---------------------------------------------------------------- miejsca w pociągu

func _loc() -> String:
	return str(Cond.location()) if Cond.has_method("location") else "wagon"


func _cond_ready() -> bool:
	return FileAccess.get_file_as_string("res://autoload/cond.gd").begins_with("# COND_READY")


## Pociąg w linii: pokój ◄ wagon 1 … wagon N ► toaleta ► nowe pomieszczenie. Q/E i drzwi idą po kolei (Cond.door).
func move_place(d: int) -> void:
	if Cond.has_method("door"):
		Cond.door(d)
		return
	var loc := _loc()
	var n := maxi(1, int(Cond.wagons()))
	if loc == "pokoj":
		if d > 0:
			Cond.set_wagon(0)
		return
	if loc == "toaleta":
		if d < 0:
			Cond.set_wagon(n - 1)
		return
	var w := int(Cond.wagon()) + d
	if w < 0:
		Cond.go("pokoj")
	elif w >= n:
		Cond.go("toaleta")
	else:
		Cond.set_wagon(w)


## K / U: do pokoju albo toalety, a drugi raz z powrotem do wagonu. Pokój otwiera się tylko na
## dłuższym postoju (Cond sam odmawia i wysyła „room_locked”).
func go_place(loc: String) -> void:
	Cond.go("wagon" if _loc() == loc else loc)


func _door(hit: Dictionary, d: int) -> void:
	var to := str(hit.get("to", ""))
	if to == "":
		move_place(d)
	elif to == "wagon" and hit.has("wagon"):
		Cond.set_wagon(int(hit.wagon))
	else:
		Cond.go(to)


func _toggle_turbo() -> void:
	if not Cond.turbo_unlocked():
		return
	Cond.toggle_turbo()
	toast(("Przyspieszenie ×%s." % Pal.fmt(Cond.turbo_mul())) if Cond.turbo() else "Bez przyspieszenia.")


func _hud_open(what: String) -> void:
	if hud != null and hud.has_method("open"):
		hud.open(what)
	elif what == "journal":
		set_tab("log")


# ---------------------------------------------------------------- wejście

func _on_stage_clicked(hit: Dictionary, logical: Vector2) -> void:
	var r = Game.run
	if not api_ready or r == null or r.over or mode != "game" or pause.visible:
		return
	match str(hit.get("type", "car")):
		"vermin":
			Game.click_vermin(int(hit.id), logical.x, logical.y)
		"loot":
			Game.click_loot(int(hit.id), logical.x, logical.y)
			Cond.curio_try("lost")
		"pet", "coco":
			Game.click_pet()
		"lady_bag":
			# autorka (18 grudnia): konduktor kradnie maść z torebki starszej pani, gdy ona jest w toalecie
			Cond.lady_steal()
		"need", "exclaim":
			# wykrzyknik nad głową: rozmowa w dolnej części ekranu
			open_dialog(int(hit.id))
		"ticket":
			# Kasowanie trwa (Cond). Dopóki Cond jest zaślepką, działa stare kasowanie od razu.
			if not Cond.punch_start(int(hit.id), logical.x, logical.y) and not _cond_ready():
				Ext.punch(int(hit.id), logical.x, logical.y)
		"stow":
			# Prompt 28: gapowicz mówi na dole ekranu, w prostokącie rozmowy
			open_stow(int(hit.id))
		"drunk", "fight":
			var iid := _incident_of(int(hit.id), str(hit.type))
			if iid != 0:
				Ext.click_incident(iid, logical.x, logical.y)
		"kid":
			Ext.click_kid(int(hit.id), logical.x, logical.y)
		"flyer":
			Ext.click_flyer(int(hit.id), logical.x, logical.y)
		"pickup":
			# kartka poprzedniego konduktora leżąca w wagonie, na postoju albo w pokoju
			if Cond.has_method("collect_pickup"):
				Cond.collect_pickup(hit.get("id"))
		"window":
			# okno otwiera się kliknięciem okna (ryzykowne: coś może zaatakować)
			Ext.toggle_window(int(hit.get("id", -1)))
		"bed":
			Cond.rest()
		"stash", "chest":
			Cond.curio_try("stash" if str(hit.type) == "stash" else "room")
			ov.show_storage(str(hit.type))
		"journal":
			_hud_open("journal")
		"mirror":
			Cond.curio_try("mirror")
			_hud_open("mirror")
		"monitor":
			_hud_open("monitor")
		"table":
			ov.show_wish()
		"cell":
			do_interrogate(hit.get("id"))
		"cabinet":
			Cond.curio_try("cabinet")
			_hud_open("cabinet")
		"cold":
			Cond.cold_found()
			Cond.curio_try("cold")
			ov.show_cold()
		"door_left":
			_door(hit, -1)
		"door_right":
			_door(hit, 1)
		_:
			# klikanie byle czego nie daje punktów (Game.click_car nic nie zbiera)
			if _loc() == "wagon":
				Game.click_car(logical.x, logical.y)


func _on_placeholder_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var p: Vector2 = e.position / stage.size * Vector2(480, 270)
		_on_stage_clicked({"type": "car"}, p)


func playing() -> bool:
	var r = Game.run
	return mode == "game" and not pause.visible and api_ready and r != null and not r.over and not _overlay.visible and not demon.visible and not sheet_open()


func _input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed or e.echo:
		return
	if _key_capture():
		return
	var vp := get_viewport()
	if e.is_action_pressed("pelny_ekran"):
		toggle_fullscreen()
		vp.set_input_as_handled()
		return
	if e.is_action_pressed("dzwiek"):
		toggle_sound()
		vp.set_input_as_handled()
		return
	if e.is_action_pressed("pauza") or e.keycode == KEY_ESCAPE or e.physical_keycode == KEY_ESCAPE:
		_on_escape()
		vp.set_input_as_handled()
		return
	if mode != "game" or pause.visible:
		return
	# pisanie w polu tekstowym (imię zwierzęcia, hasło sojusznika) nie uruchamia skrótów gry
	var fo := vp.gui_get_focus_owner()
	if fo is LineEdit or fo is TextEdit:
		return
	if e.is_action_pressed("zapisz"):
		save_manual()
		vp.set_input_as_handled()
		return
	# Prompt 16: P zamyka otwarty dziennik (otwiera go HUD, gdy nic nie jest otwarte)
	if e.is_action_pressed("dziennik") and hud != null and hud.has_method("is_journal_open") and hud.is_journal_open():
		hud.close()
		vp.set_input_as_handled()
		return
	# Prompt 27: I otwiera i zamyka ekwipunek (okienko na środku)
	if e.is_action_pressed("ekwipunek") and (playing() or sheet_open()):
		set_tab("wagon" if tab == "inv" else "inv")
		vp.set_input_as_handled()
		return
	if not playing():
		return
	var done := true
	if e.is_action_pressed("szukaj"):
		punch_next()
	elif e.is_action_pressed("odjazd"):
		Game.depart_now()
	elif e.is_action_pressed("okno"):
		Ext.toggle_window(-1)
	elif e.is_action_pressed("turbo"):
		_toggle_turbo()
	elif e.is_action_pressed("zwolnienie") and Cond.slow_unlocked():
		Cond.slow_start()
	elif e.is_action_pressed("wagon_lewo"):
		move_place(-1)
	elif e.is_action_pressed("wagon_prawo"):
		move_place(1)
	elif e.is_action_pressed("pokoj"):
		go_place("pokoj")
	elif e.is_action_pressed("toaleta"):
		go_place("toaleta")
	else:
		done = false
	if done:
		vp.set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_save_now()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		# autorka (18 grudnia): nic nie zbiera się pod nieobecność; kto odchodzi, naciska Esc (pauza)
		if playing():
			_mark_seen()



# ================================================================ ROZBUDOWA (EXPANSION.md)

## Pasek na dole sceny: okno, zagrożenie za szybą, tempo jazdy.
func _build_xbar() -> void:
	_xbar = K.vbox(5)
	_xbar.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_xbar.offset_left = 12
	_xbar.offset_top = 100
	_xbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_win_btn = K.btn("Otwórz okno  [W]", "lamp_dark", func(): Ext.toggle_window(-1), "Okno")
	_win_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_xbar.add_child(_win_btn)
	_threat_box = K.panel(Color(Pal.CZERN, 0.8), 8, 4)
	_threat_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_threat_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_threat_box.tooltip_text = "Zagrożenie"
	var tv := K.vbox(2)
	_threat_lbl = K.lbl("Za oknem spokojnie", 11, Pal.KARTON_2)
	tv.add_child(_threat_lbl)
	var back := ColorRect.new()
	back.color = Pal.SCIANA_3
	back.custom_minimum_size = Vector2(120, 5)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_threat_fill = ColorRect.new()
	_threat_fill.color = Pal.KREW_2
	_threat_fill.size = Vector2(0, 5)
	_threat_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(_threat_fill)
	tv.add_child(back)
	_threat_box.add_child(tv)
	_xbar.add_child(_threat_box)
	# radio: szumi przed ciemnością; gałką łapie się czysty dźwięk (Cond: radio)
	_radio_box = K.panel(Color(Pal.CZERN, 0.85), 8, 4)
	_radio_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_radio_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_radio_box.name = "Radio"
	var rv := K.vbox(3)
	_radio_lbl = K.lbl(str(Data.story.get("radio", {}).get("hiss", "Radio szumi")), 11, Pal.KARTON_2)
	rv.add_child(_radio_lbl)
	var rback := ColorRect.new()
	rback.color = Pal.SCIANA_3
	rback.custom_minimum_size = Vector2(150, 5)
	rback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radio_fill = ColorRect.new()
	_radio_fill.color = Pal.KARTON_2
	_radio_fill.size = Vector2(0, 5)
	_radio_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rback.add_child(_radio_fill)
	rv.add_child(rback)
	_radio_slider = HSlider.new()
	_radio_slider.name = "RadioKnob"
	_radio_slider.min_value = 0.0
	_radio_slider.max_value = 1.0
	_radio_slider.step = 0.005
	_radio_slider.custom_minimum_size = Vector2(150, 18)
	_radio_slider.focus_mode = Control.FOCUS_NONE
	_radio_slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_radio_slider.drag_started.connect(func(): _radio_drag = true)
	_radio_slider.drag_ended.connect(func(_c): _radio_drag = false)
	_radio_slider.value_changed.connect(func(val): Cond.radio_tune(val))
	rv.add_child(_radio_slider)
	_radio_voice = K.lbl("", 11, Pal.INFO_ROZMOWA, "maszyna", true)
	_radio_voice.custom_minimum_size = Vector2(150, 0)
	_radio_voice.visible = false
	rv.add_child(_radio_voice)
	_radio_box.add_child(rv)
	_radio_box.visible = false
	_xbar.add_child(_radio_box)
	_tempo_box = K.hbox(6)
	_tempo_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var tp := K.panel(Color(Pal.CZERN, 0.8), 8, 4)
	tp.mouse_filter = Control.MOUSE_FILTER_STOP
	tp.tooltip_text = "Tempo"
	var th := K.hbox(6)
	_tempo_lbl = K.lbl("Tempo ×1,00", 11, Pal.KARTON_2)
	_tempo_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	th.add_child(_tempo_lbl)
	_tempo_slider = HSlider.new()
	_tempo_slider.custom_minimum_size = Vector2(110, 18)
	_tempo_slider.step = 0.05
	_tempo_slider.focus_mode = Control.FOCUS_NONE
	_tempo_slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_tempo_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tempo_slider.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_tempo_slider.drag_started.connect(func(): _tempo_drag = true)
	_tempo_slider.drag_ended.connect(func(_c): _tempo_drag = false)
	_tempo_slider.value_changed.connect(func(v):
		if Game.run != null and not Game.run.over:
			Ext.set_tempo(v))
	th.add_child(_tempo_slider)
	tp.add_child(th)
	_tempo_box.add_child(tp)
	_tempo_box.visible = false
	_xbar.add_child(_tempo_box)
	_stage_wrap.add_child(_xbar)


func _update_xbar() -> void:
	var r = Game.run
	if _xbar == null or r == null or r.over:
		return
	var w: Dictionary = Ext.window()
	var travel: bool = r.phase == "travel"
	_xbar.visible = (travel or r.phase == "stop") and _loc() == "wagon" and Cond.l0_reached("win")
	var open: bool = w.get("open", false)
	var txt := ("Zamknij okno  [W]" if open else "Otwórz okno  [W]")
	if _win_btn.text != txt:
		_win_btn.text = txt
	_win_btn.disabled = not travel and not Cond.life0()
	var thr := clampf(float(w.get("threat", 0.0)), 0.0, 1.0)
	var warn: bool = w.get("warn", false)
	_threat_fill.size = Vector2(120.0 * thr, 5)
	var lt := "Za oknem spokojnie"
	var col := Pal.KARTON_2
	if warn:
		lt = "Coś nadciąga!" if not open else "Coś nadciąga! Zamknij okno!"
		var blink := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 120.0)
		col = Pal.ZLE.lerp(Pal.LAMPA, blink if open else 0.0)
	elif open:
		lt = "Okno otwarte"
		col = Pal.SNIEDZ
	if _threat_lbl.text != lt:
		_threat_lbl.text = lt
	_threat_lbl.add_theme_color_override("font_color", col)
	_update_radio()
	var rg: Vector2 = Ext.tempo_range()
	var has_tempo := rg != Vector2.ZERO
	_tempo_box.visible = has_tempo
	if has_tempo:
		var rx = r.get("x")
		var tv := float(rx.get("tempo", 1.0)) if typeof(rx) == TYPE_DICTIONARY else 1.0
		if absf(_tempo_slider.min_value - rg.x) > 0.001 or absf(_tempo_slider.max_value - rg.y) > 0.001:
			_tempo_slider.set_block_signals(true)
			_tempo_slider.min_value = rg.x
			_tempo_slider.max_value = rg.y
			_tempo_slider.value = tv
			_tempo_slider.set_block_signals(false)
		if not _tempo_drag and absf(_tempo_slider.value - tv) > 0.001:
			_tempo_slider.set_value_no_signal(tv)
		var tl := "Tempo ×%s" % ("%.2f" % tv).replace(".", ",")
		if _tempo_lbl.text != tl:
			_tempo_lbl.text = tl


func _incident_of(pid: int, kind: String) -> int:
	for p in Game.run.passengers:
		if int(p.id) == pid:
			return int(p.get(kind, 0))
	return 0


func _pax_name(pid) -> String:
	for p in Game.run.passengers:
		if int(p.id) == int(pid):
			return str(p.name)
	return ""


func do_talk(pid: int) -> void:
	Ext.talk(pid)
	refresh_panel(true)


func do_accuse(pid: int) -> void:
	var nm := _pax_name(pid)
	if not Ext.accuse(pid):
		toast("%s nie jest zdrajcą." % nm)
	refresh_panel(true)


func do_interrogate(id) -> void:
	var res: Dictionary = Ext.interrogate(id)
	refresh_panel(true)
	if res.is_empty():
		return
	var text := str(res.get("text", ""))
	if res.has("frag"):
		var fr: Dictionary = Data.find_by_id(Data.story.fragments, str(res.frag))
		if not fr.is_empty():
			text += "\n\n" + "\n".join(fr.get("lines", []))
	elif Cond.location() == "cela":
		# autorka (1 stycznia): do zdrajców idzie się porozmawiać; zwykła kwestia na dole ekranu
		for c in Game.run.x.get("prison", []):
			if c.id == id:
				show_speech({"who": str(c.get("name", "")), "text": text, "kind": "pax"})
		return
	ov.show_note("Przesłuchanie", text, true)


func _on_x_event(kind: String, info: Dictionary) -> void:
	match kind:
		"unlock":
			if str(info.get("what", "")) == "inv":
				toast("Otwiera się Ekwipunek [9]. Możesz w nim łączyć przedmioty.")
			else:
				toast("Odblokowano: %s" % str(info.get("what", "")))
			refresh_panel(true)
		"stow":
			toast("W wagonie jest gapowicz.")
		"talk":
			var nm := str(info.get("name", ""))
			var line := "%s: „%s”" % [nm, str(info.get("text", ""))]
			toast(line)
			add_log(line, "info")
			# Prompt 31: Atlas (jak w Ekwipunku) dopiero od fazy kart
			if str(info.get("kind", "")) == "home" and Ext.cards_seen(true):
				var pl := X.place(info.get("place", ""))
				if not pl.is_empty():
					add_log("Atlas: %s." % X.faction(str(pl.get("faction", ""))).get("name", ""), "good")
		"caught":
			toast("Złapany zdrajca: %s." % str(info.get("name", "")))
		"window":
			var ev := str(info.get("event", ""))
			var t := str(info.get("text", ""))
			if ev in ["threat", "thud"]:
				toast(t)
				add_log(t, "bad" if ev == "threat" else "info")
			elif ev == "attack":
				toast(t)
			elif ev in ["open", "close"]:
				add_log(t, "info")
		"deficit":
			toast(str(info.get("text", "")))
		"judge":
			if str(info.get("text", "")) != "":
				add_log(str(info.get("text", "")), "good" if info.get("honest", true) else "info")
		"lore":
			var tp: Dictionary = Data.find_by_id(Data.story.topics, str(info.get("topic", "")))
			toast("Nowy fragment: %s." % str(tp.get("name", "")))
		"interrogate":
			add_log(str(info.get("text", "")), "info")



# ================================================================ ROZMOWA NA DOLE EKRANU (Prompt 5)

## Pas rozmowy pod sceną wagonu, w miejscu dziennika zdarzeń. Nie zatrzymuje gry.
func _build_dialog() -> PanelContainer:
	var p := K.panel(Pal.CZERN, 12, 8, 1, Pal.LAMPA)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.visible = false
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_dlg_box = K.hbox(12)
	p.add_child(_dlg_box)
	K.close_x(p, func(): close_dialog())
	return p


## Spacja: kasowanie biletu najbliższego pasażera z biletem w bieżącym wagonie (pierwszy wolny).
func punch_next() -> bool:
	var r = Game.run
	if r == null or _loc() != "wagon":
		return false
	var w := int(Cond.wagon()) if Cond.has_method("wagon") else 0
	var busy := {}
	if Cond.has_method("punching"):
		for e in Cond.punching():
			busy[int(e.get("pid", -1))] = true
	for p in r.passengers:
		if not bool(p.get("ticket", false)) or int(p.get("wagon", 0)) != w or busy.has(int(p.id)):
			continue
		if Cond.punch_start(int(p.id)):
			return true
		if not _cond_ready():
			Ext.punch(int(p.id), null, null)
			return true
	return false


func dialog_open() -> bool:
	return _dialog != null and _dialog.visible


## Wykrzyknik nad głową pasażera: otwiera rozmowę.
func open_dialog(pid: int) -> void:
	var d := _speak(pid)
	if d.is_empty():
		return
	_dlg_token += 1
	_dlg_pid = pid
	_render_dialog(d)


## Gapowicz (czerwona dioda albo znak nad głową): mówi, dlaczego nie ma biletu. Wyrzuć albo przepuść.
func open_stow(pid: int) -> void:
	var st: Dictionary = Ext.stow_story(pid)
	if st.is_empty():
		return
	var d := {"pid": pid, "name": Cond.speaker(_pax(pid)), "look": st.get("look", {}), "kind": "stow",
		"text": "„%s”" % str(st.get("story", "")),
		"options": [{"id": "stow_out", "label": "Wyrzuć", "ok": true}, {"id": "stow_pass", "label": "Przepuść", "ok": true}]}
	_dlg_token += 1
	_dlg_pid = pid
	_render_dialog(d)


func close_dialog() -> void:
	if _dialog == null:
		return
	_dialog.visible = false
	_dlg_pid = -1
	_dlg_last = {}
	_fit_stage()
	# gapowicz, który czekał na koniec rozmowy (jeśli dalej jest w pociągu i bez decyzji; inaczej open_stow nic nie robi)
	if Game.run == null:
		_stow_wait.clear()
	while not _stow_wait.is_empty():
		var wp := int(_stow_wait.pop_front())
		if not Ext.stow_story(wp).is_empty():
			open_stow.call_deferred(wp)
			break


func _pax(pid: int) -> Dictionary:
	var r = Game.run
	if r == null:
		return {}
	for p in r.passengers:
		if int(p.id) == pid:
			return p
	return {}


## Rozmowa z Cond.speak, a gdy go jeszcze nie ma: z prośby i rozmowy z rozbudowy.
func _speak(pid: int) -> Dictionary:
	if Cond.has_method("speak"):
		var d = Cond.speak(pid)
		if typeof(d) == TYPE_DICTIONARY and not d.is_empty():
			return d
		return {}
	var p := _pax(pid)
	if p.is_empty():
		return {}
	var need = p.get("need")
	var opts := []
	var text := ""
	var kind := "chat"
	if need != null:
		kind = "need"
		text = "%s (%s ×%d)" % [str(p.get("needLine", "Potrzebuję pomocy.")), Data.item_name(str(need.item)), int(need.n)]
		opts.append({"id": "give", "label": "Daj %s ×%d" % [Data.item_name(str(need.item)), int(need.n)], "ok": Game.has({need.item: need.n})})
	else:
		text = str(p.get("quirk", ""))
	if Ext.can_talk(pid):
		opts.append({"id": "talk", "label": "Porozmawiaj", "ok": true})
	opts.append({"id": "close", "label": "Odejdź", "ok": true})
	return {"pid": pid, "name": str(p.get("name", "")), "look": p.get("look", {}), "kind": kind, "text": text, "options": opts}


func _dialog_pick(opt_id: String) -> void:
	if _dlg_pid < 0:
		return
	var pid := _dlg_pid
	var res := {}
	if opt_id == "stow_out" or opt_id == "stow_pass":
		var jr: Dictionary = Ext.judge(pid, opt_id == "stow_pass")
		refresh_panel(true)
		# odpowiedź autorki: bez narracji po wyrzuceniu pasażera (bez „prawdy”); po „Przepuść” zostaje układ z demonem
		res = {"text": str(jr.get("text", "")), "close": true}
	elif Cond.has_method("dialog_choose"):
		var rr = Cond.dialog_choose(pid, opt_id)
		res = rr if typeof(rr) == TYPE_DICTIONARY else {}
	else:
		match opt_id:
			"give":
				res = {"text": "Dziękuję. Naprawdę." if Game.give_need(pid) else "Nie masz tyle."}
			"talk":
				var t = Ext.talk(pid)
				res = {"text": str(t.get("text", "")) if typeof(t) == TYPE_DICTIONARY else ""}
			_:
				res = {"close": true}
	if opt_id == "close":
		close_dialog()
		return
	if bool(res.get("close", false)):
		# odpowiedź (np. podziękowanie) zostaje chwilę na dole, potem panel sam się chowa
		if str(res.get("text", "")) == "":
			close_dialog()
			return
		var fin := _dlg_last.duplicate()
		fin.kind = "chat"
		fin.text = str(res.text)
		fin.small = str(res.get("small", ""))
		fin.options = [{"id": "close", "label": "Zamknij", "ok": true}]
		_render_dialog(fin)
		_dlg_token += 1
		if bool(res.get("stay", false)):
			return
		var tok := _dlg_token
		get_tree().create_timer(3.2).timeout.connect(func():
			if tok == _dlg_token and dialog_open():
				close_dialog())
		return
	var d := _speak(pid)
	if d.is_empty():
		d = _dlg_last.duplicate()
		d.options = [{"id": "close", "label": "Zamknij", "ok": true}]
	if str(res.get("text", "")) != "":
		d.text = str(res.text)
	_render_dialog(d)


const PrintCover = preload("res://scenes/ui/print_cover.gd")


func _render_dialog(d: Dictionary) -> void:
	_dlg_last = d
	for c in _dlg_box.get_children():
		_dlg_box.remove_child(c)
		c.queue_free()
	if typeof(d.get("look")) == TYPE_DICTIONARY and not d.look.is_empty():
		var por := K.portrait(d.look, 64, false, str(d.get("bg", "")))
		por.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		_dlg_box.add_child(por)
	var col := K.vbox(4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := K.hbox(8)
	head.add_child(K.lbl(str(d.get("name", "")), 15, Pal.MOWI_ROZMOWA, "maszyna_b"))
	if bool(d.get("useful", false)):
		var star := K.tex(Sprites.star_tex(), 14)
		star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		star.tooltip_text = "Przydatny"
		head.add_child(star)
	if str(d.get("kind", "")) == "need":
		head.add_child(K.tag("Prosi o pomoc", "warn"))
	elif str(d.get("kind", "")) == "trade":
		head.add_child(K.tag("Handel", ""))
	elif str(d.get("kind", "")) == "traveler":
		head.add_child(K.tag("Podróżnik", ""))
	col.add_child(head)
	# Prompt 26 i 28: w prostokącie tylko opis mówiącego i jego krótkie zdania (bez fachu i notatek; to gracz odkrywa sam)
	var parts: Array = TextFmt.split_small(str(d.get("text", "")))
	var tl := K.lbl(TextFmt.lines(str(parts[0])), 14, Pal.KARTON, "maszyna", true)
	tl.add_theme_constant_override("line_spacing", 3)
	col.add_child(tl)
	var small := ("%s\n%s" % [str(parts[1]), str(d.get("small", ""))]).strip_edges()
	if small != "":
		col.add_child(K.lbl(TextFmt.lines(small), 11, Pal.INFO_ROZMOWA, "maszyna", true))
	if str(d.get("think", "")) != "":
		col.add_child(K.lbl(str(d.think), 13, Pal.GRACZ, "maszyna", true))
	var btns := K.hbox(8)
	for o in d.get("options", []):
		var oid := str(o.get("id", "close"))
		var b := K.btn(str(o.get("label", oid)), "lamp" if oid == "give" else ("ghost" if oid == "close" else "lamp_dark"), func(): _dialog_pick(oid))
		b.disabled = not bool(o.get("ok", true))
		if bool(o.get("me", false)):
			# całe zdanie konduktora na przycisku (rozmowa z naukowcem): zawija się i ma kolor słów gracza
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size.x = 420
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				b.add_theme_color_override(fc, Pal.GRACZ)
		btns.add_child(b)
	# odpowiedź autorki: do dziennika tylko przez ten przycisk
	if bool(d.get("noteBtn", false)):
		var noted := bool(d.get("noted", false))
		var nb := K.btn("W notatniku" if noted else "Zapisz w notatniku", "lamp_dark", func():
			if Cond.pax_note_add(_dlg_pid):
				_dlg_last.noted = true
				_render_dialog(_dlg_last))
		nb.name = "NoteAdd"
		nb.disabled = noted
		btns.add_child(nb)
	var esc := K.lbl("[Esc]", 11, Pal.KARTON_2, "dane")
	esc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btns.add_child(esc)
	col.add_child(btns)
	# autorka (18 grudnia): wydruk, który wybrał pasażer: widać tylko okładkę (jedna strona), obok przycisków
	var cover := PrintCover.page(d.get("cover"))
	if cover != null:
		_dlg_box.add_child(cover)
	_dlg_box.add_child(col)
	_dialog.visible = true
	_fit_stage.call_deferred()


## Panel radia: widać go, gdy radio szumi przed ciemnością (albo słychać w nim głos).
func _update_radio() -> void:
	if _radio_box == null:
		return
	var rv: Dictionary = Cond.radio_view()
	var on := bool(rv.get("on", false))
	var voice := str(rv.get("voice", ""))
	_radio_box.visible = on or voice != ""
	if not _radio_box.visible:
		return
	var rs: Dictionary = Data.story.get("radio", {})
	var tuned := bool(rv.get("tuned", false))
	var lt := str(rs.get("clear", "Czysty dźwięk")) if tuned else str(rs.get("hiss", "Radio szumi"))
	if _radio_lbl.text != lt:
		_radio_lbl.text = lt
	var blink := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 160.0)
	_radio_lbl.add_theme_color_override("font_color", Pal.LILIA if tuned else Pal.KARTON_2.lerp(Pal.KARTON, blink))
	_radio_fill.size = Vector2(150.0 * float(rv.get("sig", 0.0)), 5)
	_radio_fill.color = Pal.LILIA if tuned else Pal.KARTON_2
	_radio_slider.editable = on
	if not _radio_drag:
		_radio_slider.set_value_no_signal(float(rv.get("pos", 0.5)))
	_radio_voice.visible = voice != ""
	if _radio_voice.text != voice:
		_radio_voice.text = voice
