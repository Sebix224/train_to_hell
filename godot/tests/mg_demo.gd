extends Control
## Podgląd gier z demonem i dźwięków.
## Ręcznie: S:\Godot_v4.4-stable_win64_console.exe --path . res://tests/mg_demo.tscn
## Zrzuty: ... res://tests/mg_demo.tscn -- --shot=<folder>   (przechodzi każdą grę i zapisuje PNG)

const ST := preload("res://scenes/games/mg_style.gd")

var mount: VBoxContainer
var say_label: Label
var result_label: Label
var game: Control
var rerolls: SpinBox
var peek: CheckBox
var odds: CheckBox
var edge: HSlider
var edge_label: Label
var stake_kind: OptionButton
var shot_dir := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot_dir = a.substr(7)
		if a == "--reduced":
			ST.force_reduced = true
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Pal.SUKNO_2
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := HBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 16)
	add_child(root)

	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(300, 0)
	side.add_theme_constant_override("separation", 6)
	side.theme = ST.theme()
	var side_m := MarginContainer.new()
	for k in ["margin_left", "margin_top", "margin_bottom"]:
		side_m.add_theme_constant_override(k, 12)
	side_m.add_child(side)
	root.add_child(side_m)

	side.add_child(ST.label("Gry z demonem", "gotyk", 26, Pal.LAMPA))
	for g in Minigames.list:
		var b := Button.new()
		b.text = g.name
		b.pressed.connect(func(): _start_game(g.id))
		side.add_child(b)

	side.add_child(ST.label("Perki", "maszyna_b", 15, Pal.KARTON))
	var rr := HBoxContainer.new()
	rr.add_child(ST.label("Przerzuty", "maszyna", 14))
	rerolls = SpinBox.new()
	rerolls.max_value = 3
	rr.add_child(rerolls)
	side.add_child(rr)
	peek = CheckBox.new()
	peek.text = "Podgląd"
	peek.add_theme_color_override("font_color", Pal.TUSZ)
	side.add_child(peek)
	odds = CheckBox.new()
	odds.text = "Dokładne szanse"
	odds.add_theme_color_override("font_color", Pal.TUSZ)
	side.add_child(odds)
	edge_label = ST.label("Przewaga: 0%", "maszyna", 14)
	side.add_child(edge_label)
	edge = HSlider.new()
	edge.max_value = 0.4
	edge.step = 0.05
	edge.value_changed.connect(func(v): edge_label.text = "Przewaga: %d%%" % roundi(v * 100))
	side.add_child(edge)
	stake_kind = OptionButton.new()
	for k in ["limb", "train", "innards", "life"]:
		stake_kind.add_item(k)
	side.add_child(stake_kind)

	side.add_child(ST.label("Dźwięki", "maszyna_b", 15, Pal.KARTON))
	var grid := GridContainer.new()
	grid.columns = 3
	for n in Audio.SFX_NAMES:
		var sb := Button.new()
		sb.text = n
		sb.add_theme_font_size_override("font_size", 12)
		sb.pressed.connect(func(): Audio.sfx(n))
		grid.add_child(sb)
	side.add_child(grid)
	var ag := GridContainer.new()
	ag.columns = 3
	for n in ["none"] + Audio.AMB_NAMES:
		var ab := Button.new()
		ab.text = n
		ab.add_theme_font_size_override("font_size", 12)
		ab.theme_type_variation = "MgGhost"
		ab.pressed.connect(func():
			Audio.auto_ambient = false
			Audio.ambient(n))
		ag.add_child(ab)
	side.add_child(ag)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	var rm := MarginContainer.new()
	rm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for k in ["margin_right", "margin_top", "margin_bottom"]:
		rm.add_theme_constant_override(k, 12)
	rm.add_child(right)
	root.add_child(rm)
	say_label = ST.label("Wybierz grę po lewej.", "gotyk", 22, Pal.KARTON_3, HORIZONTAL_ALIGNMENT_LEFT, true)
	right.add_child(say_label)
	result_label = ST.label("", "maszyna", 14, Pal.SNIEDZ)
	right.add_child(result_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	mount = VBoxContainer.new()
	mount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(mount)

	if shot_dir != "":
		_tour.call_deferred()


func _perks() -> Dictionary:
	return {"rerolls": int(rerolls.value), "peek": peek.button_pressed, "edge": edge.value, "showOdds": odds.button_pressed}


func _start_game(id: String, perks = null) -> void:
	if is_instance_valid(game):
		game.queue_free()
	var labels := {"limb": "Lewa ręka", "train": "Hamulce", "innards": "Wątroba", "life": "Życie"}
	var k := stake_kind.get_item_text(stake_kind.selected)
	var ctx := {
		"perks": perks if perks != null else _perks(),
		"stake": {"kind": k, "label": labels[k]},
		"say": func(t): say_label.text = t,
		"sfx": func(n): Audio.sfx(n),
	}
	game = Minigames.create(id, ctx)
	mount.add_child(game)
	result_label.text = ""
	game.finished.connect(func(win):
		result_label.text = "Wynik: " + ("wygrana" if win else "przegrana")
		game.queue_free())


# ---------------------------------------------------------------- tryb zrzutów

func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		print("krok: ", name)
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(shot_dir)
	img.save_png(shot_dir.path_join(name + ".png"))
	print("zrzut: ", name)


func _buttons(n: Node, out: Array) -> void:
	for ch in n.get_children():
		if ch is Button and ch.is_visible_in_tree() and not ch.disabled:
			out.append(ch)
		_buttons(ch, out)


func _autoplay(id: String, perks: Dictionary, tag: String) -> void:
	_start_game(id, perks)
	var g := game
	await get_tree().create_timer(0.8).timeout
	await _shot("%s_%s_1" % [id, tag])
	var mid := false
	for step in 40:
		if not is_instance_valid(g):
			break
		await get_tree().create_timer(1.0).timeout
		if not is_instance_valid(g):
			break
		var all := []
		_buttons(g, all)
		var dalej = null
		var action = null
		var widget = null
		var ghost = null
		for b in all:
			if b.text == "Dalej":
				dalej = b
			elif b.get_parent() == g.actions:
				if b.theme_type_variation == "MgGhost":
					if ghost == null:
						ghost = b
				elif action == null:
					action = b
			elif widget == null:
				widget = b
		if dalej:
			await _shot("%s_%s_3" % [id, tag])
			dalej.pressed.emit()
			break
		var pick = action if action else (widget if widget else ghost)
		if pick:
			if not mid and step >= 1:
				mid = true
				await _shot("%s_%s_2" % [id, tag])
			pick.pressed.emit()
	await get_tree().create_timer(0.3).timeout


func _tour() -> void:
	await get_tree().create_timer(0.5).timeout
	for id in ["dice", "highlow", "oczko", "koperty", "bilety"]:
		await _autoplay(id, {}, "base")
	for id in ["dice", "highlow", "oczko", "koperty", "bilety"]:
		await _autoplay(id, {"rerolls": 1, "peek": true, "edge": 0.2, "showOdds": true}, "perks")
	print("Audio gotowe: ", Audio.is_ready())
	get_tree().quit()
