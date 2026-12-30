extends VBoxContainer
## Ekran „Zapisy”: 4 sloty. Pusty slot zaczyna nową grę, zajęty ją wczytuje.
## Usuwanie z potwierdzeniem w samym wierszu, bez okien systemowych.

const K = preload("res://scenes/ui/theme_kit.gd")

var ui
var _confirm := -1


func _init(main) -> void:
	ui = main
	add_theme_constant_override("separation", 10)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var last := int(Save.last_slot())
	for s in Save.slots():
		add_child(_row(s, last))
	var hint := K.lbl("Gra zapisuje się sama co kilkanaście sekund. Ręczny zapis: %s albo Esc → Zapisz grę." % Settings.key_text("zapisz"), 12, Pal.KARTON_2, "maszyna", true)
	add_child(hint)


func _row(s: Dictionary, last: int) -> Control:
	var i := int(s.slot)
	var empty: bool = s.get("empty", true)
	var box := K.panel(Color(Pal.CZERN, 0.55), 10, 8, 1, Pal.LAMPA if (i == last and not empty) else Pal.SCIANA_3)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _confirm == i and not empty:
		var v := K.vbox(6)
		v.add_child(K.lbl("Usunąć zapis %d? Punkty, opowieści i kolekcja z tego zapisu znikną na zawsze." % i, 14, Pal.KARTON_3, "maszyna", true))
		var h := K.hbox(8)
		h.alignment = BoxContainer.ALIGNMENT_END
		h.add_child(K.btn("Zostaw", "ghost_light", func():
			_confirm = -1
			rebuild()))
		h.add_child(K.btn("Usuń na zawsze", "dark", func():
			_confirm = -1
			ui.lobby_delete_slot(i)
			rebuild()))
		v.add_child(h)
		box.add_child(v)
		return box
	var h2 := K.hbox(10)
	box.add_child(h2)
	var num := K.lbl(str(i), 40, Pal.KARTON_2 if empty else Pal.LAMPA, "gotyk")
	num.custom_minimum_size = Vector2(34, 0)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h2.add_child(num)
	var main_btn: Button
	if empty:
		main_btn = K.btn("puste\nKliknij, żeby zacząć nową grę w tym miejscu.", "choice_dark", func(): ui.lobby_new_game(i))
	else:
		var sm: Dictionary = s.get("summary", {})
		var line1 := ""
		if bool(sm.get("done", false)):
			# gra ukończona: słowa autorki z ostatniej animacji
			line1 = "Ciąg dalszy nastąpi"
		elif bool(sm.get("inRun", false)):
			# numer przystanku z rozkładu (Save.slots: stop), jak w pauzie; bez niego dawny licznik
			line1 = "Przystanek %d · podróż %d · cykl %d" % [int(sm.get("stop", sm.get("station", 0))), int(sm.get("journey", 0)), int(sm.get("cycle", 0))]
		else:
			line1 = "Między pętlami"
		# „najdalej: stacja” pokazywało licznik przejechanych przystanków (po kilku godzinach np. 37), nie przystanek: usunięte
		var line2 := "Pętle: %d · punkty: %s" % [int(sm.get("loops", 0)), Pal.fmt(int(sm.get("echoes", 0)))]
		if i == last:
			line2 += " · ostatnio grany"
		main_btn = K.btn(line1 + "\n" + line2, "choice_dark", func(): ui.lobby_load_slot(i))
		main_btn.tooltip_text = "Wczytaj zapis %d" % i
	main_btn.add_theme_font_size_override("font_size", 14)
	h2.add_child(main_btn)
	if not empty:
		var del := K.btn("Usuń", "ghost_light", func():
			_confirm = i
			rebuild(), "Usuń ten zapis")
		del.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h2.add_child(del)
	return box
