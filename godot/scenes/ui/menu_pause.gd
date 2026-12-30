extends Control
## Pauza (Esc): Kontynuuj, Zapisz grę, Ustawienia, Wyjdź do lobby, Wyjdź do pulpitu.
## Gdy jest widoczna, main nie liczy czasu gry.

const K = preload("res://scenes/ui/theme_kit.gd")
const SettingsScript = preload("res://scenes/ui/menu_settings.gd")

var ui
var settings_panel
var _box: VBoxContainer
var _status: Label
var _view := "menu"


func _init(main) -> void:
	ui = main
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(Pal.CZERN, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cc)
	var p := K.panel(Pal.CZERN, 28, 22, 1, Pal.KARTON_2)
	p.custom_minimum_size = Vector2(460, 0)
	cc.add_child(p)
	_box = K.vbox(6)
	p.add_child(_box)
	K.close_x(p, func(): back())


func open(view: String = "menu") -> void:
	visible = true
	_view = view
	_render()


func close() -> void:
	visible = false
	settings_panel = null
	_clear()


func is_open() -> bool:
	return visible


## Esc: z ustawień wraca do menu pauzy, z menu wraca do gry.
func back() -> void:
	if settings_panel != null and settings_panel.capturing != "":
		return
	if _view == "settings":
		open("menu")
	else:
		ui.resume_from_pause()


func refresh_settings() -> void:
	if visible and _view == "settings" and settings_panel != null:
		settings_panel.rebuild()


func say(text: String) -> void:
	if _status != null:
		_status.text = text


func _clear() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	_status = null


func _render() -> void:
	_clear()
	settings_panel = null
	if _view == "settings":
		var p: PanelContainer = _box.get_parent()
		p.custom_minimum_size = Vector2(minf(620.0, ui.get_viewport_rect().size.x - 40.0), 0)
		_box.add_child(K.title("Ustawienia", 34, Pal.KARTON))
		settings_panel = SettingsScript.new(clampf(ui.get_viewport_rect().size.y - 420.0, 160.0, 320.0))
		settings_panel.changed.connect(func(): ui.on_settings_changed())
		_box.add_child(settings_panel)
		var h := K.hbox(8)
		h.alignment = BoxContainer.ALIGNMENT_END
		h.add_child(K.btn("Wróć  [Esc]", "lamp_dark", func(): open("menu")))
		_box.add_child(h)
		return
	var p2: PanelContainer = _box.get_parent()
	p2.custom_minimum_size = Vector2(460, 0)
	_box.add_child(K.title("Pauza", 48, Pal.KARTON_3))
	var r = Game.run
	if r != null and not r.get("over", false):
		_box.add_child(K.lbl("Przystanek %d · podróż %d · zapis %d" % [Data.stop_no(int(r.station)), int(r.journey), int(Save.current)], 13, Pal.KARTON_2))
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 6)
	_box.add_child(sp)
	_box.add_child(_item("Kontynuuj", func(): ui.resume_from_pause()))
	_box.add_child(_item("Zapisz grę", func(): ui.save_manual()))
	_box.add_child(_item("Ustawienia", func(): open("settings")))
	# Prompt 27: „Zakończ pętlę” z dawnej zakładki Pamięć
	if r != null and not r.get("over", false):
		_box.add_child(_item("Zakończ pętlę", func():
			ui.resume_from_pause()
			ui.ask_abandon()))
	_box.add_child(_item("Wyjdź do lobby", func(): ui.exit_to_lobby()))
	_box.add_child(_item("Wyjdź do pulpitu", func(): ui.quit_game()))
	_status = K.lbl("", 13, Pal.LAMPA, "maszyna", true)
	_box.add_child(_status)
	_box.add_child(K.lbl("Esc wraca do gry · %s zapisuje" % Settings.key_text("zapisz"), 12, Pal.KARTON_2))


func _item(text: String, cb: Callable) -> Button:
	var b := K.btn(text, "menu", cb)
	b.add_theme_font_size_override("font_size", 30)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b
