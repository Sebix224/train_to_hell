extends VBoxContainer
## Ustawienia wspólne dla lobby i pauzy: dźwięk, ekran, ograniczenie ruchu i klawisze.
## Wszystko idzie przez autoload Settings (user://settings.cfg), nie przez zapis gry.

const K = preload("res://scenes/ui/theme_kit.gd")
const MODIFIERS := [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_CAPSLOCK]

signal changed

## Akcja, dla której czekamy na klawisz ("" = nie czekamy).
var capturing := ""
var _key_btns := {}
var _info: Label
var _vol_lbl: Label
var _keys_h := 260.0


func _init(keys_height: float = 260.0) -> void:
	_keys_h = keys_height
	add_theme_constant_override("separation", 8)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	capturing = ""
	_key_btns.clear()
	for c in get_children():
		remove_child(c)
		c.queue_free()

	var vol_row := K.hbox(10)
	vol_row.add_child(K.lbl("Głośność", 14, Pal.KARTON))
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = float(Settings.get_value("volume"))
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(200, 24)
	slider.focus_mode = Control.FOCUS_NONE
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_vol_lbl = K.lbl("%d%%" % int(round(slider.value * 100.0)), 14, Pal.KARTON_3, "dane")
	_vol_lbl.custom_minimum_size = Vector2(44, 0)
	slider.value_changed.connect(func(v):
		_vol_lbl.text = "%d%%" % int(round(v * 100.0))
		Settings.set_value("volume", v)
		changed.emit())
	vol_row.add_child(slider)
	vol_row.add_child(_vol_lbl)
	# dźwięki są na razie wyłączone (Audio.SOUND_OFF), więc bez głośności i wyciszania
	if not Audio.SOUND_OFF:
		add_child(vol_row)
		add_child(_check("Wycisz dźwięk  [%s]" % Settings.key_text("dzwiek"), bool(Settings.get_value("muted")), func(on):
			Settings.set_value("muted", on)
			changed.emit()))
	else:
		vol_row.queue_free()
	add_child(_check("Pełny ekran  [%s]" % Settings.key_text("pelny_ekran"), bool(Settings.get_value("fullscreen")), func(on):
		Settings.set_value("fullscreen", on)
		changed.emit()))
	add_child(_check("Ogranicz ruch (bez wstrząsów i animacji kości)", bool(Settings.get_value("reduced")), func(on):
		Settings.set_value("reduced", on)
		changed.emit()))

	var kh := K.hbox(8)
	kh.add_child(K.title("Klawisze", 21, Pal.KARTON))
	kh.add_child(K.grow())
	var reset := K.btn("Przywróć domyślne", "ghost_light", func():
		Settings.reset_keys()
		rebuild()
		_say("Przywrócono domyślne klawisze.")
		changed.emit())
	reset.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kh.add_child(reset)
	add_child(kh)

	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, _keys_h)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 4)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for a in Settings.actions():
		var l := K.lbl(str(a.label), 13, Pal.KARTON_2)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(l)
		var action: String = a.action
		var b := K.btn(str(a.key), "key", func(): _start_capture(action), "Kliknij i naciśnij nowy klawisz")
		b.custom_minimum_size = Vector2(130, 0)
		grid.add_child(b)
		_key_btns[action] = b
	var mm := MarginContainer.new()
	mm.add_theme_constant_override("margin_right", 12)
	mm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mm.add_child(grid)
	sc.add_child(mm)
	add_child(sc)

	_info = K.lbl("", 12, Pal.KARTON_2, "maszyna", true)
	add_child(_info)


func _check(text: String, on: bool, cb: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = on
	c.focus_mode = Control.FOCUS_NONE
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	c.toggled.connect(cb)
	return c


func _say(t: String) -> void:
	if _info != null:
		_info.text = t


func _start_capture(action: String) -> void:
	if capturing != "" and _key_btns.has(capturing):
		_key_btns[capturing].text = Settings.key_text(capturing)
	capturing = action
	_key_btns[action].text = "Naciśnij klawisz…"
	_say("Naciśnij nowy klawisz dla: %s. Esc anuluje." % Settings.LABELS.get(action, action))


## Programowo, np. w testach: przypisuje klawisz tak, jakby gracz go nacisnął.
func capture_key(action: String, ev: InputEventKey) -> void:
	_start_capture(action)
	_apply_capture(ev)


func _input(e: InputEvent) -> void:
	if capturing == "" or not is_visible_in_tree():
		return
	if not (e is InputEventKey) or not e.pressed or e.echo:
		return
	get_viewport().set_input_as_handled()
	if MODIFIERS.has(e.keycode) or MODIFIERS.has(e.physical_keycode):
		return
	if e.keycode == KEY_ESCAPE or e.physical_keycode == KEY_ESCAPE:
		var a := capturing
		capturing = ""
		if _key_btns.has(a):
			_key_btns[a].text = Settings.key_text(a)
		_say("Bez zmian.")
		return
	_apply_capture(e)


func _apply_capture(e: InputEventKey) -> void:
	var action := capturing
	capturing = ""
	if action == "":
		return
	var pk: int = e.physical_keycode if e.physical_keycode != 0 else e.keycode
	var old: InputEventKey = null
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			old = ev
			break
	# Ten sam klawisz ma już inna akcja: zamieniamy je miejscami.
	var swapped := ""
	for a in Settings.LABELS.keys():
		if a == action or not InputMap.has_action(a):
			continue
		for ev in InputMap.action_get_events(a):
			if ev is InputEventKey:
				var epk: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
				if epk == pk and ev.ctrl_pressed == e.ctrl_pressed and ev.alt_pressed == e.alt_pressed and ev.shift_pressed == e.shift_pressed:
					swapped = a
	if swapped != "" and old != null:
		Settings.rebind(swapped, old)
	Settings.rebind(action, e)
	for a in _key_btns.keys():
		_key_btns[a].text = Settings.key_text(a)
	# Prompt 31: akcji, której nie ma jeszcze na liście (np. zwolnienie przed 4. życiem), nie nazywamy
	if swapped != "" and _key_btns.has(swapped):
		_say("%s: %s. Zamienione z: %s (teraz %s)." % [Settings.LABELS.get(action, action), Settings.key_text(action), Settings.LABELS.get(swapped, swapped), Settings.key_text(swapped)])
	else:
		_say("%s: %s." % [Settings.LABELS.get(action, action), Settings.key_text(action)])
	changed.emit()
