extends Node
## Przejście przez wszystkie ekrany UI ze zrzutami.
## Uruchomienie: Godot --path . res://tests/ui_tour.tscn -- --shot=<folder> --tour [--quick] [--x = tylko rozbudowa] [--lobby = tylko lobby i start]
## Zapis gry jest wyłączony, więc test nie nadpisuje prawdziwych zapisów (sloty tylko czyta).
## Zmiana klawisza w teście zapisuje settings.cfg, więc na końcu klawisze wracają do domyślnych.

var folder := ""
var quick := false
var xonly := false
var lobby_only := false
var main
var errors := []
var n := 0
var _orig_slot := 1


func _ready() -> void:
	# życie 0 (samouczek z duchem) ma osobną wycieczkę: ui_v2_tour --life0
	Data.v2.life0.on = false
	Data.v2.dark.every = 0.0
	Data.v2.sleep.rise = 0.0  # senność rośnie w długim teście i powieki blokują klawisze (sen ma własne testy)
	# banknoty kładą się same (autorka, 25 grudnia: dużo); tu bez nich, bo każdy położony zmienia losowanie reszty wycieczki
	# (np. ciekawostka otwiera się w środku sprawdzania klawiszy); banknoty sprawdza ui_v2_tour i tests/extra/r_banknoty.gd
	Data.v2.banknotes.chance = 0.0
	Data.v2.curios.chance = 0.0  # wylosowana ciekawostka zasłania ekran i blokuje klawisze (ma własne testy)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			folder = a.substr(7)
		elif a == "--quick":
			quick = true
		elif a == "--x":
			xonly = true
		elif a == "--lobby":
			lobby_only = true
	if folder == "":
		folder = OS.get_user_data_dir() + "/shots"
	DirAccess.make_dir_recursive_absolute(folder)
	Save.enabled = false
	Settings.persist = false
	_orig_slot = Save.last_slot()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 900))
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _wait(0.4)
	if xonly:
		await _xtour()
	elif lobby_only:
		await _lobby_tour()
	else:
		await _tour()
	# profil (ostatni slot) wraca do stanu sprzed testu
	Save.current = _orig_slot
	Save._write_profile()
	if OS.get_cmdline_user_args().has("--soak"):
		await _soak()
	print("TOUR_DONE shots=%d errors=%d" % [n, errors.size()])
	if OS.get_cmdline_user_args().has("--orphans"):
		for i in 3:
			await get_tree().process_frame
		print("ORPHANS:")
		Node.print_orphan_nodes()
	for e in errors:
		print("TOUR_ERR ", e)
	get_tree().quit()


func check(ok: bool, what: String) -> void:
	if not ok:
		errors.append(what)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	n += 1
	var path := "%s/%02d_%s.png" % [folder, n, name]
	img.save_png(path)
	print("SHOT ", path, " ", img.get_size())


func press_in(root: Node, text: String) -> bool:
	var b := _find_button(root, text)
	if b == null:
		errors.append("brak przycisku: " + text)
		print("TOUR_MISS ", text)
		return false
	b.emit_signal("pressed")
	await _wait(0.15)
	return true


## Wciska widoczny, aktywny przycisk, którego tekst zaczyna się od `text`.
func press(text: String) -> bool:
	var b := _find_button(main, text)
	if b == null:
		errors.append("brak przycisku: " + text)
		print("TOUR_MISS ", text)
		return false
	b.emit_signal("pressed")
	await _wait(0.15)
	return true


func _find_button(node: Node, text: String) -> Button:
	for c in node.get_children():
		if c is CanvasItem and not c.visible:
			continue
		if c is Button and not c.disabled and c.text.begins_with(text):
			return c
		var f := _find_button(c, text)
		if f != null:
			return f
	return null


func _arrive_at(station_before: int) -> void:
	var r = Game.run
	r.phase = "travel"
	r.eventId = null
	r.demon = null
	r.station = station_before
	# od 2. przebudzenia rozkład zaczyna się tam, gdzie konduktor zginął; test liczy od zwykłego początku
	r.stopOff = 0
	# start pętli jedzie najpierw z 3. na 2. przystanek; test skacze dalej po kolei
	if r.has("turn"):
		r.turn = false
	r.t = float(r.legDur) - 0.05


func _tour() -> void:
	if not main.api_ready:
		await shot("title_stub")
		main.toggle_settings()
		await shot("settings_stub")
		return
	await _lobby_tour()
	var r = Game.run
	if r == null:
		errors.append("po starcie nowej gry nie ma pętli")
		return
	Cond.go("wagon")
	# Prompt 11: zwierzę gracz znajduje na 2. przystanku; tu od razu, żeby zakładki miały co pokazać
	if r.pet == null and Cond.has_method("pet_choose"):
		r.petFind = "choose"
		Cond.pet_choose("cat")
		Cond.pet_set_name("Sadza")
	for i in 12:
		Game.click_car(150 + i * 15, 120 + i * 3)
	for k in ["gwozdzie", "kartki", "sprezyny", "kable", "plyty", "pieniadze", "ubrania"]:
		r.items[k] = 600.0
	r.items.film = 4.0
	r.items.mieso = 60.0
	r.items.osobliwosci = 6.0
	r.items.zloto = 3.0
	await _wait(0.6)
	await shot("game_wagon")
	await _input_test()
	await _p5_test()
	if quick:
		await _sizes()
		return
	# odpowiedź autorki: Albumu nie ma; budować uczy sojusznik inżynier
	_ensure_allies(["inzynier"])
	r.body.prawa_noga = "lost"
	r.body.watroba = "proteza"
	if r.pet != null:
		r.pet.bond = 150.0
	for t in ["pet", "work", "body", "mem"]:
		main.set_tab(t)
		await _wait(0.3)
		await shot("tab_" + t)
	main.set_tab("work")
	await press("Kup")
	await press("Zbuduj")
	await _wait(0.3)
	await shot("tab_work_after")
	main.set_tab("wagon")
	await _wait(0.3)

	# demon: danina (pierwszy test na ślepo pokazuje ui_v2_tour)
	Game.meta.v2.firstTestDone = true
	# odklejenie przy stole (losowe) pokazuje ui_v2_tour; tu zasłaniałoby „Usiądź”
	Data.v2.drift.chance = 0.0
	_arrive_at(4)
	await _wait(2.6)
	await shot("demon_greet")
	await press("Usiądź")
	if Game.run.demon.stage == "betrayal":
		await shot("demon_betrayal")
		await press("Dalej")
	await press("Niech rzuca")
	await _wait(1.0)
	await shot("demon_rolled")
	await press("Dalej")
	await _wait(0.2)
	await shot("demon_tribute")
	# mięso demon przyjmuje albo nie (losowo)
	if _find_button(main, "+") != null:
		await press("+")
	# Prompt 7: demon nie wybiera za gracza, więc test wybiera ludzi sam (klik w karty osób)
	_pick_tribute()
	await _wait(0.2)
	await shot("demon_tribute_wybrani")
	await press("Zastosuj")
	await _wait(0.2)
	# Prompt 15: po pierwszej transakcji scena 1 (bez wyborów odpowiedzi), potem demon odchodzi
	await shot("demon_scene1")
	for i in 6:
		if _find_button(main, "Dalej") != null:
			await press("Dalej")
	await shot("demon_scene1_end")
	await press("Wracaj do wagonu")
	await _wait(0.5)

	# demon: gra i ratunek
	r.items.proteza = 1.0
	r.items.organ = 1.0
	r.items.czesci = 1.0
	# Prompt 13: gra kośćmi z demonem pojawia się w fazie 2 (ok. 8 kupionych poziomów)
	Demon.test_phase = 2
	_arrive_at(9)
	await _wait(2.6)
	await press("Usiądź")
	if Game.run.demon.stage == "betrayal":
		await press("Dalej")
	await press("Niech rzuca")
	await _wait(0.9)
	# stawka kończyną, żeby pokazać ratunek protezą (o pasażerów gra się tak samo)
	if r.demon.get("stake") != null and String(r.demon.stake.kind) == "pax":
		r.demon.stake = {"kind": "limb", "id": "lewa_reka", "label": Data.body_parts["lewa_reka"].name}
	# gra albo danina wychodzi z rzutu (losowo); tu test pokazuje grę
	r.demon.mode = "game"
	if r.demon.get("stake") == null:
		r.demon.stake = {"kind": "limb", "id": "lewa_reka", "label": Data.body_parts["lewa_reka"].name}
	await press("Dalej")
	await shot("demon_game_offer")
	await press("Zagraj")
	await _wait(0.8)
	await shot("demon_game")
	if r.demon != null and r.demon.stage == "game":
		Game.demon_act("result", {"win": false})
	await _wait(0.2)
	await shot("demon_rescue")
	await press("Odratuj")
	await press("Dalej")
	await shot("demon_farewell")
	r.cycles = r.journeyCycles
	await press("Wracaj do wagonu")
	Demon.test_phase = 0
	await _wait(1.3)

	# postój i czarna stacja
	_arrive_at(10)
	await _wait(1.2)
	await shot("stop")
	# Prompt 28: zanim pociąg ruszy, jest zamknięty i trzeba skasować bilety wsiadających
	if Cond.train_closed():
		if main._depart.visible:
			errors.append("odjazd widoczny przy zamkniętym pociągu")
		if String(main._leg.label_text).find("zamknięty") < 0:
			errors.append("brak napisu „Pociąg zamknięty”")
		await shot("stop_pociag_zamkniety")
		for bp in r.passengers:
			if bool(bp.get("board", false)):
				bp.ticket = false
		await _wait(0.4)
	await press("Odjazd")
	_arrive_at(11)
	await _wait(2.2)
	await shot("black")
	await _wait(4.0)

	# odpowiedź autorki (pkt 13): stare okienka-zdarzenia są wyłączone, więc w jeździe żadne się nie pojawia
	r.phase = "travel"
	r.timers.event = 0.0
	await _wait(0.4)
	check(r.eventId == null and _find_choice() == null, "bez starych okienek-zdarzeń w jeździe")
	await shot("bez_zdarzen")

	# ustawienia
	main.toggle_settings()
	await shot("settings")
	main.toggle_settings()

	# wyjście do lobby i powrót (jak „Graj”, ale ze stanu w pamięci) z bocznicą offline
	main.open_pause()
	await press_in(main.pause, "Wyjdź do lobby")
	await _wait(0.2)
	if main.mode != "lobby":
		errors.append("Wyjdź do lobby nie pokazało lobby")
	await shot("lobby_with_run")
	# nagród offline nie ma: nic nie zbiera się samo podczas nieobecności gracza
	Game.meta.savedAt = Game.now_sec() - 3 * 3600.0
	main._enter_loaded()
	await _wait(0.2)
	if main._overlay.visible:
		errors.append("po powrocie pokazał się ekran nagród offline")
	await shot("back_no_offline")

	# śmierć przez "Zakończ pętlę" i nowa pętla
	# Prompt 27: „Zakończ pętlę” z dawnej zakładki Pamięć jest w menu pauzy
	main.open_pause()
	await _wait(0.2)
	await press_in(main.pause, "Zakończ pętlę")
	await _wait(0.2)
	await shot("abandon_confirm")
	await press_in(main._overlay, "Zakończ")
	await _wait(0.3)
	await shot("death")
	if main._overlay.find_child("DeathLobby", true, false) == null:
		errors.append("P20: brak „wróć do lobby” na ekranie przegranej")
	# autorka (18 grudnia): bez arkusza między życiami, „Graj dalej” od razu budzi konduktora
	await press("Graj dalej")
	await _wait(0.5)
	await shot("after_death_wake")
	r = Game.run
	check(int(r.station) == 2, "po śmierci nowa pętla zaczyna się od 2. przystanku")
	# na 2. przystanku gracz wybiera zwierzę (Prompt 11); tu od razu, żeby okno nie zostało nad stołem demona
	if r.pet == null:
		r.petFind = "choose"
		main.hud._pet_pick("cat")
		Cond.pet_set_name("Sadza")
	check(r.pet != null, "zwierzę wybrane na 2. przystanku nowej pętli")
	Cond.go("wagon")

	# finał
	for t in Game.BASE_TOPICS:
		Game.meta.knowledge[t] = true
	for f in Data.story.fragments:
		Game.meta.story.seen[f.id] = true
	# odpowiedź autorki: Ładunek składają naukowcy-sojusznicy z części zebranych przez gracza
	Cond._ensure_meta()
	Game.meta.v2.endg = {"given": true, "step": 8, "said": 8, "done": true, "learned": {}}
	_arrive_at(4)
	await _wait(2.6)
	await press("Pokaż Ładunek")
	# odpowiedź autorki: bez ostatnich gier; zbudowany sprzęt → portal i wybuch → opis → animacja łąki
	check(bool(Game.meta.part1Done) and String(Game.run.demon.stage) == "victory", "finał: Ładunek kończy grę bez gier z demonem")
	await shot("victory")
	await press("Odpal Ładunek")
	await shot("ending_first")
	# autorka (17 grudnia): przez portal ucieka tylko demon, wybuch wyrzuca gracza w inny świat
	check(_all_texts(main._overlay).find("Minus staje się plusem") >= 0 and _all_texts(main._overlay).find("Przechodzisz") < 0, "finał: wybuch, gracz nie przechodzi przez portal")
	await press("Dalej")
	await shot("ending_last")
	check(_all_texts(main._overlay).find("śmiejąc się") >= 0, "finał autorki: demon przechodzi przez portal, śmiejąc się")
	await press("Dalej")
	check(_all_texts(main._overlay).find("Czyżby on tego chciał?") >= 0, "finał: myśl konduktora, gdy demon przechodzi przez portal")
	await shot("ending_mysl")
	await press("Dalej")
	var mw = main._overlay_slot.get_child(0) if main._overlay_slot.get_child_count() > 0 else null
	check(mw != null and mw.has_signal("finished") and mw.get("T_END") != null, "animacja łąki po stronach zakończenia")
	if mw != null and mw.get("T_END") != null:
		for at in [1.0, 6.5, 11.0, 13.6, 16.0, 19.9]:
			mw.t = at
			await _wait(0.15)
			await shot("ending_meadow_%02d" % int(at))
		# autorka (24 grudnia): łąka kończy się czarnym ekranem, „Ciąg dalszy nastąpi” dopiero po napisach
		check(_find_button(mw, "Koniec") == null and _all_texts(main._overlay).find("Ciąg dalszy") < 0, "łąka: na końcu sam czarny ekran, bez napisu i przycisku")
		mw.t = float(mw.T_END)
		await _wait(0.3)
	var cr = main._overlay_slot.get_child(0) if main._overlay_slot.get_child_count() > 0 else null
	check(cr != null and cr.has_method("skip"), "po łące czarny ekran i napisy końcowe")
	if cr != null and cr.has_method("skip"):
		check(cr._list.position.y >= cr.size.y - 1.0, "napisy: najpierw czarny ekran")
		cr.seek(0.04)
		await _wait(0.2)
		await shot("ending_credits_godot")
		cr.seek(0.5)
		await _wait(0.2)
		await shot("ending_credits_mid")
		var ct := _all_texts(cr)
		check(ct.find("This game uses Godot Engine, available under the following license:") >= 0 and ct.find("The FreeType Project") >= 0 and ct.find("SIL Open Font License, Version 1.1") >= 0 and ct.find("Marck Script") >= 0 and ct.find("https://github.com/godotengine/godot (") >= 0, "napisy: Godot, FreeType, fonty (OFL), źródła Godota")
		# prawdziwe kliknięcie przyspiesza przewijanie
		var c: Vector2 = cr.get_global_rect().get_center()
		var y0: float = cr._y
		for pressed in [true, false]:
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = pressed
			ev.position = c
			ev.global_position = c
			get_viewport().push_input(ev, true)
			await get_tree().process_frame
		await _wait(0.3)
		check(cr._y - y0 > 0.3 * cr.size.y * cr.SPEED * 2.0, "napisy: kliknięcie przyspiesza przewijanie")
		# Esc: od razu „Ciąg dalszy nastąpi” (pauza się nie otwiera)
		await key(KEY_ESCAPE)
		await _wait(0.2)
		check(cr.phase == "next" and not main.pause.visible and _all_texts(cr).find(String(Data.story.ending.next)) >= 0, "Esc w napisach: od razu „Ciąg dalszy nastąpi”")
		await _wait(1.8)
		await shot("ending_next")
		check(_find_button(cr, "Koniec") != null, "„Ciąg dalszy nastąpi” z przyciskiem „Koniec”")
		await press("Koniec")
	await _wait(0.8)
	check(main.lobby_visible(), "po „Ciąg dalszy nastąpi” powrót do menu")
	main._enter_loaded()
	await _wait(0.8)
	await shot("after_ending")
	var mw2 = main._overlay_slot.get_child(0) if main._overlay_slot.get_child_count() > 0 else null
	check(Game.run == null and mw2 != null and mw2.has_signal("finished"), "ukończona gra: po wczytaniu znowu ostatnia animacja, bez dalszej jazdy po wybuchu")
	await _xtour()
	await _sizes()


func _find_choice() -> Button:
	return _find_variation(main, ["ChoiceDemon", "Choice", "ChoiceDark"])


func _find_variation(node: Node, vars: Array) -> Button:
	for c in node.get_children():
		if c is CanvasItem and not c.visible:
			continue
		if c is Button and not c.disabled and vars.has(c.theme_type_variation):
			return c
		var f := _find_variation(c, vars)
		if f != null:
			return f
	return null


func _sizes() -> void:
	for sz in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		DisplayServer.window_set_size(sz)
		await _wait(0.6)
		main.set_tab("wagon")
		await shot("size_%dx%d" % [sz.x, sz.y])
	DisplayServer.window_set_size(Vector2i(1600, 900))


## Prawdziwe zdarzenia: klik myszą w scenę, spacja, klawisz 3 (zakładka), M (dźwięk).
func _input_test() -> void:
	var r = Game.run
	var c0 := int(r.stats.clicks)
	var c: Vector2 = main.stage.get_global_rect().get_center() + Vector2(0, -40)
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = c
		ev.global_position = c
		get_viewport().push_input(ev, true)
		await get_tree().process_frame
	var c1 := int(r.stats.clicks)
	# Spacja kasuje bilet najbliższego pasażera z biletem w bieżącym wagonie
	Cond.go("wagon")
	r.v2.punching.clear()
	var tp: Dictionary = {}
	for p in r.passengers:
		if int(p.get("wagon", 0)) == Cond.wagon() and not bool(p.get("scientist", false)):
			tp = p
			break
	if not tp.is_empty():
		tp.ticket = true
	await key(KEY_SPACE)
	var spaced: bool = not Cond.punching().is_empty()
	# Prompt 27: bez zakładek 1–9; I otwiera i zamyka ekwipunek w okienku na środku
	await key(KEY_3)
	var tab3: String = main.tab
	await key(KEY_I)
	var inv_open: bool = main.sheet_open() and main.tab == "inv"
	await shot("p27_ekwipunek_I")
	await key(KEY_I)
	print("INPUT mouse_click=%s space_punch=%s tab3=%s inv=%s" % [str(c1 > c0 or Game.run.stats.kills > 0), str(spaced), tab3, str(inv_open)])
	if tab3 != "wagon":
		errors.append("klawisz 3 nadal przełącza zakładki")
	if not inv_open or main.sheet_open():
		errors.append("I nie otwiera i nie zamyka ekwipunku")
	if not spaced:
		errors.append("spacja nie zaczęła kasować biletu")
	main.set_tab("wagon")


# ================================================================ ROZBUDOWA (EXPANSION.md)

func _find_card(node: Node) -> Button:
	for c in node.get_children():
		if c is CanvasItem and not c.visible:
			continue
		if c is Button and not c.disabled and c.text == "" and c.custom_minimum_size.x >= 90.0 and c.custom_minimum_size.y > 140.0:
			return c
		var f := _find_card(c)
		if f != null:
			return f
	return null


func _xtour() -> void:
	print("XTOUR start ext_ready=", FileAccess.get_file_as_string("res://autoload/ext.gd").begins_with("# EXT_READY"))
	Game.meta = Game.new_meta()
	Game.meta.seenIntro = true
	Game.meta.upgrades["x_prison"] = 1
	Game.meta.upgrades["x_tempo"] = 2
	Game.run = null
	main.hide_overlay()
	main.start_run("dog", "")
	Cond.go("wagon")
	await _wait(0.6)
	var r = Game.run
	Ext.ensure()
	for k in ["gwozdzie", "kartki", "sprezyny", "kable", "plyty", "pieniadze", "ubrania"]:
		r.items[k] = 600.0
	r.items.film = 6.0
	r.items.mieso = 80.0
	r.items.osobliwosci = 8.0
	r.items.zloto = 3.0
	# ekwipunek
	if not Ext.inv_unlocked():
		Ext._unlock_inv()
	await _wait(0.3)
	await shot("x_inv_unlock_toast")
	var inv: Dictionary = r.x.inv
	for k in ["notes", "lisc", "szklo", "fiolka_stazy", "sznur", "herbata"]:
		inv[k] = {"notes": 9.0, "lisc": 12.0, "szklo": 4.0, "fiolka_stazy": 2.0, "sznur": 2.0, "herbata": 1.0}[k]
	# sojusznicy, którzy uczą (odpowiedź autorki: kto uczy robić rzeczy, musi być sojusznikiem)
	_ensure_allies(["biolog", "lekarz", "inzynier"])
	# miejsca w Atlasie
	var places: Array = Data.x.c.get("places", [])
	for i in mini(14, places.size()):
		Game.meta.x.places[places[i * 7 % places.size()].id] = true
	# talia
	var donors: Array = r.passengers.slice(0, 8)
	Ext.to_cards(donors.duplicate(true))
	# znaczniki w wagonie
	if r.passengers.size() > 3:
		r.passengers[0].ticket = true
		r.passengers[1].ticket = true
		var st: Array = Ext.stow_pool()
		if not st.is_empty():
			r.passengers[2].stow = st[0].id
	for i in 3:
		Ext._spawn_incident()
	# pociąg: więzienie i chłodnia
	r.train["wiezienie"] = {"level": 1, "broken": false}
	r.train["chlodnia"] = {"level": 2, "broken": false}
	Game.calc()
	main.set_tab("wagon")
	await _wait(0.5)
	await shot("x_wagon")
	# gapowicz
	var stow_pid := -1
	for p in r.passengers:
		if p.get("stow") != null:
			stow_pid = int(p.id)
	if stow_pid >= 0:
		# Prompt 28: gapowicz mówi na dole ekranu, w prostokącie rozmowy (opis mówiącego i krótkie zdania)
		main._on_stage_clicked({"type": "stow", "id": stow_pid}, Vector2(200, 150))
		await _wait(0.2)
		if not main.dialog_open():
			errors.append("gapowicz nie zaczął rozmowy na dole ekranu")
		await shot("x_stow")
		await press_in(main._dialog, "Wyrzuć")
		await _wait(0.2)
		# odpowiedź autorki: bez narracji po wyrzuceniu pasażera
		if main.dialog_open() and int(main._dlg_pid) == stow_pid:
			errors.append("po wyrzuceniu gapowicza została narracja")
		await shot("x_judge")
		main.close_dialog()
	# Prompt 28: czerwona dioda zaczyna rozmowę sama
	var rp: Dictionary = {}
	for p in r.passengers:
		if p.get("stow") == null and not Cond.pax_special(p):
			rp = p
			break
	if not rp.is_empty() and Cond.stow_from_ticket(rp):
		await _wait(0.3)
		if not main.dialog_open() or int(main._dlg_pid) != int(rp.id):
			errors.append("czerwona dioda nie zaczęła rozmowy")
		await shot("p28_czerwona_dioda_rozmowa")
		main.close_dialog()
	# Prompt 28: rozmowa w tle (gra się nie zatrzymuje)
	r.phase = "travel"
	r.v2.talkT = 0.0
	Cond._tick_talk(0.1)
	await _wait(0.2)
	if not main._speech.visible or not main.playing():
		errors.append("rozmowa w tle nie pokazała się albo zatrzymała grę")
	await shot("p28_rozmowa_w_tle")
	main._speech.visible = false
	# rozmowa (Prompt 7: pasażerów nie ma na liście; rozmowa jak po kliknięciu „Porozmawiaj” pod wykrzyknikiem)
	main.do_talk(int(r.passengers[3].id))
	await _wait(0.3)
	await shot("x_talk")
	# kliknięcia sceny (bilet, okno) i klawisz W
	r.phase = "travel"
	var tp = null
	for p in r.passengers:
		if p.get("ticket", false) and int(p.get("wagon", 0)) == Cond.wagon():
			tp = p
	if tp != null:
		main._on_stage_clicked({"type": "ticket", "id": int(tp.id)}, Vector2(200, 150))
		var punching := false
		for pp in Cond.punching():
			if int(pp.get("pid", -1)) == int(tp.id):
				punching = true
		if tp.get("ticket", false) and not punching:
			errors.append("klik w bilet nie skasował biletu ani nie zaczął kasowania")
	var w0: bool = Ext.window().open
	main._on_stage_clicked({"type": "window", "id": 1}, Vector2(180, 80))
	if Ext.window().open == w0:
		errors.append("klik w okno nie przełączył okna")
	await key(KEY_W)
	if Ext.window().open != w0:
		errors.append("klawisz W nie przełączył okna")
	await key(KEY_I)
	if main.tab != "inv":
		errors.append("klawisz I nie otworzył Ekwipunku")
	main.set_tab("wagon")
	print("XINPUT ticket/window/W/9 sprawdzone")
	# okno i zagrożenie
	r.phase = "travel"
	r.x.window.open = true
	r.x.window.threat = 0.7
	r.x.window.threatOn = true
	await _wait(0.3)
	await shot("x_window_threat")
	r.x.window.open = false
	r.x.window.threat = 0.0
	r.x.window.threatOn = false
	# złapany zdrajca -> związać, drugi -> więzienie (Prompt 31: oskarżać można dopiero w życiu zdrajców)
	var loops_tr := int(Game.meta.loops)
	Game.meta.loops = maxi(loops_tr, int(Data.v2.lives.get("traitors", 1)) - 1)
	var t1: Dictionary = r.passengers[r.passengers.size() - 1]
	r.passengers[r.passengers.size() - 1].traitor = true
	Ext.accuse(t1.id)
	await _wait(0.6)
	await shot("x_caught")
	await press_in(main._overlay, "Zwiąż")
	var t2: Dictionary = r.passengers[r.passengers.size() - 1]
	t2.traitor = true
	# oskarżyć można raz na przystanek
	r.x.accS = -1
	Ext.accuse(t2.id)
	await _wait(0.6)
	await press_in(main._overlay, "Zamknij w więzieniu")
	Game.meta.loops = loops_tr
	# złapani i więzienie: na karcie „Pasażerowie” w dzienniku (Albumu nie ma)
	Game.meta.v2.journalOpen = true
	Game.meta.v2.found["kn_pax"] = true
	Cond.pax_note_add(r.passengers[0].id)
	main.hud.open_journal("pasazerowie")
	await _wait(0.4)
	await shot("x_wiezienie_w_dzienniku")
	# autorka (1 stycznia): do zdrajców się idzie; rozmowa na dole ekranu
	main.hud.close()
	var loops_c: int = int(Game.meta.loops)
	Game.meta.loops = maxi(loops_c, 3)
	Cond.go("cela")
	await _wait(0.4)
	if Cond.location() != "cela" or (r.x.prison as Array).is_empty():
		errors.append("nie da się wejść do więzienia")
	else:
		main._on_stage_clicked({"type": "cell", "id": r.x.prison[0].id}, Vector2(80, 100))
	await _wait(0.3)
	await shot("x_interrogate")
	Cond.go("wagon")
	Game.meta.loops = loops_c
	main.close_dialog()
	await _wait(0.3)
	# ciało: ubytki
	r.body.lewa_reka = "lost"
	Ext.on_body_taken("lewa_reka")
	Ext.give_train()
	r.x.heart = "deficit"
	Ext._add_deficit("heart", "serce", "heart", "Serce")
	main.set_tab("body")
	await _wait(0.4)
	main._scroll.scroll_vertical = 100000
	await _wait(0.2)
	await shot("x_body")
	await press("Stabilizuj")
	await _wait(0.3)
	main._scroll.scroll_vertical = 100000
	await _wait(0.2)
	await shot("x_body_after")
	# ekwipunek
	main.set_tab("inv")
	await _wait(0.4)
	await shot("x_inv")
	await press("Połącz")
	await _wait(0.3)
	main._scroll.scroll_vertical = 900
	await _wait(0.2)
	await shot("x_inv_mid")
	main._scroll.scroll_vertical = 100000
	await _wait(0.2)
	await shot("x_inv_end")
	main.set_tab("wagon")
	await _wait(0.2)

	# demon: danina z kartami i związanym zdrajcą, potem brak ludzi
	r.x.deficits.clear()
	r.x.heart = "ok"
	r.body.lewa_reka = "ok"
	# Prompt 13/14: karty w fazie 3 (ok. 15 kupionych poziomów)
	Demon.test_phase = 3
	_arrive_at(4)
	await _wait(2.6)
	await press("Usiądź")
	if Game.run.demon.stage == "betrayal":
		await press("Dalej")
	await press("Niech rzuca")
	await _wait(0.9)
	await press("Dalej")
	await _wait(0.3)
	await shot("x_tribute")
	await press("Zagraj kartami")
	await _wait(0.3)
	await shot("x_cards")
	var cb := _find_card(main.demon)
	if cb != null:
		cb.emit_signal("pressed")
		await _wait(0.35)
		await shot("x_card_roll")
		await _wait(1.0)
		await shot("x_card_played")
	else:
		errors.append("brak karty w ręce")
	cb = _find_card(main.demon)
	if cb != null:
		cb.emit_signal("pressed")
		await _wait(1.4)
		await shot("x_card_played2")
	# demon przy 35%: pasek spada, a po chwili sam się napełnia do 9027
	Demon.st().hp = 9027.0
	main.demon._hp_anim = {"before": 4100.0, "low": 3120.0, "t0": Time.get_ticks_msec()}
	main.demon.render()
	await _wait(1.6)
	if not " ".join(_all_text(main.demon._hp_box)).contains("3120"):
		errors.append("pasek demona nie spada do 35%")
	await shot("x_demon_35")
	await _wait(2.8)
	if not " ".join(_all_text(main.demon._hp_box)).contains("9027"):
		errors.append("pasek demona nie wraca do 9027")
	await shot("x_demon_9027")
	await press("Wróć do daniny")
	if Game.run.demon != null and Game.run.demon.stage == "tribute":
		await _wait(0.2)
		if _find_button(main, "+") != null:
			await press("+")
		while r.passengers.size() > 1:
			r.passengers.pop_back()
		main.demon.render()
		_pick_tribute()
		await _wait(0.2)
		await shot("x_tribute_after_cards")
		await press("Zastosuj")
		await _wait(0.3)
		# Prompt 14: gracz wybiera, kto z oddanych stanie się kartą
		if Game.run.demon != null and Game.run.demon.stage == "card_pick":
			await shot("x_card_pick")
			var pk: Array = Game.run.demon.cardPick
			var pb = main.demon.find_child("Pick%d" % int(pk[0].id), true, false) if not pk.is_empty() else null
			if pb != null:
				pb.emit_signal("pressed")
			else:
				errors.append("brak przycisku wyboru karty")
			await _wait(0.3)
		if Game.run.demon != null and Game.run.demon.stage == "shortage":
			await shot("x_shortage")
			await press("Oddaj część pociągu")
			await _wait(0.3)
	await shot("x_after_tribute")
	Demon.test_phase = 0
	print("XTOUR stage=", Game.run.demon.stage if Game.run != null and Game.run.demon != null else "none")
	# rozdzielczość 1280×720
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await _wait(0.5)
	main.hide_demon()
	main.set_tab("inv")
	await _wait(0.3)
	await shot("x_inv_1280")
	DisplayServer.window_set_size(Vector2i(1600, 900))
	await _wait(0.3)


## Długa gra: zakładki i klikanie, żeby sprawdzić, czy liczba osieroconych węzłów rośnie.
func _soak() -> void:
	var before: float = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var tabs := ["wagon", "pet", "work", "body", "mem", "inv", "help"]
	var t0 := Time.get_ticks_msec()
	var i := 0
	while Time.get_ticks_msec() - t0 < 45000:
		if main.has_method("set_tab"):
			main.set_tab(tabs[i % tabs.size()])
		if Game.run != null and not Game.run.over:
			for k in 5:
				Game.click_car(200, 120)
		i += 1
		await _wait(0.4)
	var after: float = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	print("SOAK orphans %d -> %d, tab switches %d, run_over=%s" % [int(before), int(after), i, str(Game.run == null or Game.run.over)])


# ================================================================ LOBBY I START (wersja 0.2)

## Klawisz jak z klawiatury: kod i kod fizyczny (akcje InputMap są na kodach fizycznych).
func key(code: int, ctrl: bool = false) -> void:
	for pressed in [true, false]:
		var k := InputEventKey.new()
		k.keycode = code
		k.physical_keycode = code
		k.ctrl_pressed = ctrl
		k.pressed = pressed
		get_viewport().push_input(k, true)
		await get_tree().process_frame


func _cond_ready() -> bool:
	return FileAccess.get_file_as_string("res://autoload/cond.gd").begins_with("# COND_READY")


## Wszystkie teksty etykiet pod węzłem (do sprawdzeń treści).
func _all_texts(n: Node) -> String:
	var out := ""
	if n is Label:
		out += String(n.text) + "
"
	for c in n.get_children():
		out += _all_texts(c)
	return out


## Sekcja banknotów w Kolekcji: tytuł, same obrazki (n banknotów, z własnym pierwszy), poza tytułem i przyciskiem
## „Własny banknot” żadnego napisu (autorka: bez liczby, bez podpisów, bez zdania wstępu).
func _check_bn_section(coll: Node, n: int, own: bool) -> void:
	var grid = coll.find_child("BnGrid", true, false)
	if coll.find_child("BnTitle", true, false) == null or grid == null:
		errors.append("kolekcja: brak sekcji banknotów przy %d banknotach" % n)
		return
	var want := n + (1 if own else 0)
	if grid.get_child_count() != want:
		errors.append("kolekcja: %d obrazków banknotów zamiast %d" % [grid.get_child_count(), want])
	for c in grid.get_children():
		if not (c.get_child(0) is TextureRect) or (c.get_child(0) as TextureRect).texture == null:
			errors.append("kolekcja: banknot bez obrazka (%s)" % c.name)
		if c.tooltip_text != "" or (c.get_child(0) as Control).tooltip_text != "":
			errors.append("kolekcja: banknot z dymkiem (%s)" % c.name)
	if _all_texts(grid) != "":
		errors.append("kolekcja: podpisy pod banknotami: " + _all_texts(grid))
	var texts := _all_texts(coll)
	for bad in ["Znane banknoty", "Czasem w kieszeni", "daleki świat", "×", "Światów jest więcej"]:
		if texts.find(bad) >= 0:
			errors.append("kolekcja: zbędny napis przy banknotach: " + bad)
	# między tytułem banknotów a następną sekcją nic poza tytułem i przyciskiem
	var started := false
	for c in coll.get_children():
		if String(c.name) == "BnTitle":
			started = true
			continue
		if not started:
			continue
		if String(c.name) == "BnGrid":
			break
		if String(c.name) == "OwnRow" or String(c.name) == "OwnPanel":
			continue
		errors.append("kolekcja: zbędny element w sekcji banknotów: %s %s" % [c.name, _all_texts(c).strip_edges()])


func _lobby_tour() -> void:
	main.show_lobby()
	await _wait(0.5)
	if main.mode != "lobby":
		errors.append("start nie pokazał lobby")
	await shot("lobby")
	# Pobudka po intro: powieki nad pokojem, menu dopiero po niej
	main.lobby.play_wakeup()
	if not main.lobby.waking:
		errors.append("pobudka nie wystartowała")
	main.lobby.wake_seek(0.3)
	await shot("lobby_wake_dark")
	main.lobby.wake_seek(1.4)
	await shot("lobby_wake_slit")
	main.lobby.wake_seek(3.5)
	await shot("lobby_wake_open")
	if main.lobby._menu_nodes[1].modulate.a > 0.01:
		errors.append("menu widać w trakcie pobudki")
	await key(KEY_ESCAPE)
	if main.lobby.waking:
		errors.append("Esc nie pominął pobudki")
	await _wait(1.0)
	if main.lobby._menu_nodes[1].modulate.a < 0.99:
		errors.append("menu nie pojawiło się po pobudce")
	await shot("lobby_after_wake")
	# Zapisy (prawdziwe sloty tylko do odczytu)
	await press_in(main.lobby, "Zapisy")
	await _wait(0.2)
	await shot("lobby_saves")
	var del := _find_button(main.lobby, "Usuń")
	if del != null:
		del.emit_signal("pressed")
		await _wait(0.15)
		await shot("lobby_saves_confirm")
		await press_in(main.lobby, "Zostaw")
	await key(KEY_ESCAPE)
	if main.lobby.sub != "":
		errors.append("Esc nie zamknął Zapisów")
	# Kolekcja: banknoty (autorka, 25 grudnia: sekcja od pierwszego banknotu, same obrazki, bez liczby, bez podpisów),
	# własny banknot, osiągnięcia i poznane przystanki z miniaturą
	Cond._ensure_meta()
	var mv2: Dictionary = Game.meta.v2
	var bk_bn = mv2.bnotes.duplicate(true)
	var bk_own = mv2.get("bnOwn")
	var bk_stats = mv2.get("stats", {}).duplicate(true)
	var bk_j = mv2.journal.duplicate()
	mv2.erase("bnOwn")
	mv2.bnotes = []
	mv2.journal = {"mosiadz": 3, "szklo": 1}
	# odpowiedź autorki: osiągnięcia za głaskanie, widać tylko zdobyte
	var bk_achv = mv2.get("achv", {}).duplicate()
	mv2.achv = {"pet20": true}
	await press_in(main.lobby, "Kolekcja")
	await _wait(0.2)
	await shot("lobby_collection_empty")
	var coll = main.lobby._panel_body.get_child(0) if main.lobby._panel_body.get_child_count() > 0 else null
	if coll == null or not coll.has_method("banknote_list"):
		errors.append("brak ekranu kolekcji")
	elif coll.find_child("BnTitle", true, false) != null or coll.find_child("BnGrid", true, false) != null or _all_texts(coll).find("Banknoty") >= 0:
		errors.append("kolekcja: sekcja banknotów bez żadnego banknotu")
	# 12 banknotów, jakie losuje gra (prawdziwe i z innych światów); własne losowanie, żeby nie ruszać reszty wycieczki
	mv2.bnotes = []
	var bn_state := Rng.r.state
	while mv2.bnotes.size() < 12 and not Cond.banknote_new().is_empty():
		pass
	Rng.r.state = bn_state
	var bns: Array = mv2.bnotes.duplicate(true)
	# 10 banknotów: obrazki, własny banknot
	mv2.bnotes = bns.slice(0, 10)
	await press_in(main.lobby, "Kolekcja")
	await _wait(0.2)
	coll = main.lobby._panel_body.get_child(0) if main.lobby._panel_body.get_child_count() > 0 else null
	if coll != null and coll.has_method("banknote_list"):
		_check_bn_section(coll, 10, false)
		if coll.find_child("OwnBtn", true, false) == null:
			errors.append("kolekcja: przy 10 banknotach brak przycisku „Własny banknot”")
		await press_in(coll, "Własny banknot")
		await _wait(0.2)
		await shot("lobby_collection_own")
		var panel_own = coll.find_child("OwnPanel", true, false)
		if panel_own == null:
			errors.append("kolekcja: „Własny banknot” nie otworzył składania")
		else:
			var rows_t := _all_texts(panel_own)
			for w in ["Kształt", "Ramka", "Wzór", "Środek", "Kolor"]:
				if rows_t.find(w) < 0:
					errors.append("składanie: brak rzędu " + w)
			var shape0 := str(coll.own_sel.get("shape", ""))
			var nb = panel_own.find_child("Own_shape_next", true, false)
			if nb != null:
				nb.emit_signal("pressed")
				await _wait(0.15)
			var shape1 := str(coll.own_sel.get("shape", ""))
			if shape1 == shape0:
				errors.append("składanie: ▶ nie zmienił kształtu")
			await shot("lobby_collection_own_next")
			await press_in(panel_own, "Zapisz")
			await _wait(0.2)
			if str(Cond.own_banknote().get("shape", "")) != shape1:
				errors.append("składanie: „Zapisz” nie zapisał własnego banknotu (%s)" % str(Cond.own_banknote()))
			var grid = coll.find_child("BnGrid", true, false)
			if grid == null or grid.get_child_count() == 0 or String(grid.get_child(0).name) != "BnOwn":
				errors.append("kolekcja: własny banknot nie jest pierwszy")
			if coll.find_child("OwnPanel", true, false) != null:
				errors.append("kolekcja: składanie zostało otwarte po zapisie")
	# 12 banknotów i własny: same obrazki, bez liczby i bez zdania wstępu
	mv2.bnotes = bns
	await press_in(main.lobby, "Kolekcja")
	await _wait(0.2)
	await shot("lobby_collection")
	coll = main.lobby._panel_body.get_child(0) if main.lobby._panel_body.get_child_count() > 0 else null
	if coll == null or not coll.has_method("banknote_list"):
		errors.append("brak ekranu kolekcji")
	else:
		_check_bn_section(coll, 12, true)
		var texts := _all_texts(coll)
		if texts.find("???") >= 0 or texts.find("Nieznany przystanek") >= 0 or texts.find("Zebrane:") >= 0:
			errors.append("kolekcja pokazuje nieznane przystanki")
		if texts.find("Kolejne przystanki poznasz w drodze") < 0:
			errors.append("kolekcja: brak zdania o kolejnych przystankach")
		if texts.find("20 pogłaskań") < 0 or texts.find("50 pogłaskań") >= 0:
			errors.append("kolekcja: osiągnięcia (widać tylko zdobyte)")
	main.lobby._scroll.scroll_vertical = 100000
	await _wait(0.1)
	await shot("lobby_collection_stations")
	mv2.bnotes = bk_bn
	if bk_own == null:
		mv2.erase("bnOwn")
	else:
		mv2.bnOwn = bk_own
	mv2.stats = bk_stats
	mv2.journal = bk_j
	mv2.achv = bk_achv
	# Ustawienia i zmiana klawisza
	await press_in(main.lobby, "Ustawienia")
	await _wait(0.2)
	await shot("lobby_settings")
	var sp = main.lobby.settings_panel
	if sp == null:
		errors.append("brak panelu ustawień w lobby")
	else:
		sp._key_btns["turbo"].emit_signal("pressed")
		await _wait(0.1)
		await shot("lobby_settings_capture")
		await key(KEY_Y)
		if Settings.key_text("turbo") != "Y":
			errors.append("zmiana klawisza turbo na Y nie zadziałała (%s)" % Settings.key_text("turbo"))
		var kq := InputEventKey.new()
		kq.physical_keycode = KEY_Q
		kq.keycode = KEY_Q
		sp.capture_key("turbo", kq)
		if Settings.key_text("turbo") != "Q" or Settings.key_text("wagon_lewo") != "Y":
			errors.append("zamiana klawiszy nie zadziałała: turbo=%s wagon_lewo=%s" % [Settings.key_text("turbo"), Settings.key_text("wagon_lewo")])
		await _wait(0.1)
		await shot("lobby_settings_swap")
		sp._key_btns["okno"].emit_signal("pressed")
		await key(KEY_ESCAPE)
		if sp.capturing != "" or main.lobby.sub != "settings":
			errors.append("Esc przy zmianie klawisza nie anulował samej zmiany")
		await press_in(main.lobby, "Przywróć domyślne")
		if Settings.key_text("turbo") != "T" or Settings.key_text("wagon_lewo") != "Q":
			errors.append("przywracanie domyślnych klawiszy nie zadziałało")
		print("KEYS turbo=%s wagon_lewo=%s" % [Settings.key_text("turbo"), Settings.key_text("wagon_lewo")])
	await key(KEY_ESCAPE)
	if main.lobby.sub != "":
		errors.append("Esc nie zamknął Ustawień")

	# autorka: „Nowa gra” w menu; gdy wszystkie zapisy są zajęte, pyta, czy zastąpić ostatnio grany
	main.lobby.show_sub("new")
	await _wait(0.2)
	await shot("lobby_new_game_full")
	if _all_texts(main.lobby._panel_body).find("Wszystkie zapisy są zajęte") < 0:
		errors.append("nowa gra: brak pytania o zastąpienie zapisu")
	await press_in(main.lobby, "Zostaw")
	if main.lobby.sub != "":
		errors.append("nowa gra: „Zostaw” nie zamknął pytania")
	# „Nowa gra”: w pierwszym pustym zapisie (zapis i tak jest wyłączony); gdy pustego nie ma, w 4.
	var has_empty := false
	for s in Save.slots():
		if s.empty:
			has_empty = true
	await press_in(main.lobby, "Nowa gra")
	if not has_empty:
		main.lobby_new_game(4)
	await _wait(0.4)
	# odpowiedź autorki: przed pobudką wspomnienie z baru (animacja z rozmową, bez opisów)
	if main.mode != "memory" or main._bar == null:
		errors.append("nowa gra nie zaczęła się od wspomnienia z baru")
		return
	for sec in [2.5, 8.0, 12.0, 26.0, 44.0]:
		main._bar.seek(sec)
		await shot("bar_%02d" % int(sec))
	main._bar.seek(main._bar.talk_end + 1.0 if main._bar.talk_end >= 0.0 else 60.0)
	await shot("bar_smiech")
	main._on_escape()
	await _wait(0.4)
	if main.mode != "wake" or main._wake == null:
		errors.append("po wspomnieniu z baru nie ma przebudzenia")
		return
	await shot("wake_dark")
	await _wait(1.6)
	await shot("wake_voice")
	main._wake.skip_voice()
	await _wait(0.5)
	if main._wake.step != "click":
		errors.append("po głosie nie ma przycisku do klikania (%s)" % main._wake.step)
	await shot("wake_click_0")
	for i in 7:
		await press_in(main._wake, "KLIKAJ")
	await shot("wake_click_7")
	for i in 8:
		await press_in(main._wake, "KLIKAJ")
	# Autorka: bez opisu „Jak grać” (podpowiedzi nie od niej): po kliknięciach od razu pokój
	await _wait(3.2)
	if main._wake != null and _find_button(main._wake, "Sięgnij do kieszeni") != null:
		errors.append("start ma znowu kartki z kieszeni")
	# Prompt 22: bez okienka „Pokój w pociągu” i bez przycisku „Rozejrzyj się”; pokój przechodzi w grę sam
	if main._wake != null and _find_button(main._wake, "Rozejrzyj się") != null:
		errors.append("pokój ma znowu okienko z opisem i przyciskiem Rozejrzyj się")
	await shot("wake_room")
	await _wait(2.0)
	# Prompt 11: zwierzęcia nie wybiera się na starcie, gracz znajduje je na 2. przystanku
	if main.mode != "game" or Game.run == null:
		errors.append("po pokoju nie zaczęła się pętla")
		return
	if _cond_ready() and Cond.location() != "pokoj":
		errors.append("gra nie zaczyna się w pokoju (%s)" % Cond.location())
	if Game.run.pet != null:
		errors.append("na starcie pętli jest już zwierzę (%s)" % str(Game.run.pet.kind))
	if Cond.has_method("pet_find_state") and Cond.pet_find_state() != "wait":
		errors.append("zwierzę nie czeka na 2. przystanek (%s)" % Cond.pet_find_state())
	if main.panels.has_method("pet_tab_name") and main._tab_btns.has("pet"):
		main.refresh_panel(true)
		if main._tab_btns["pet"].text != "Zwierzak":
			errors.append("zakładka bez zwierzęcia ma imię (%s)" % main._tab_btns["pet"].text)
	# Prompt 22: mini samouczek: kartka 1 pod łóżkiem w morskim kółku, napis na dole, klik pokazuje samą notatkę
	if Cond.has_method("place_first_note"):
		await _wait(0.3)
		if main.hud != null and main.hud.note_open():
			errors.append("kartka 1 otwiera się sama, zamiast leżeć pod łóżkiem")
		if not Cond.tutorial_on():
			errors.append("brak mini samouczka na starcie")
		var cap = main.hud.get("tut_lbl") if main.hud != null else null
		# napis stoi pod spodem, póki widać myśl konduktora po przebudzeniu
		var sp_vis: bool = main.get("_speech") != null and main._speech.visible
		if cap == null or cap.text != Cond.tutorial_text() or (not cap.visible and not sp_vis):
			errors.append("brak napisu samouczka na dole ekranu")
		await shot("tutorial_room")
		var hit: Dictionary = main.stage.train.pick(Vector2(104, 218)) if main.stage.get("train") != null else {}
		if String(hit.get("type", "")) != "pickup":
			errors.append("kartki pod łóżkiem nie da się kliknąć (%s)" % str(hit))
		else:
			main._on_stage_clicked(hit, Vector2(300, 400))
		await _wait(0.4)
		if main.hud == null or not main.hud.note_open():
			errors.append("klik w kartkę pod łóżkiem nie pokazał notatki")
		else:
			if main.hud.note_step() != "front":
				errors.append("kartka 1 ma okienko przed notatką (%s)" % main.hud.note_step())
			if _all_texts(main._overlay).find("konduktora") >= 0:
				errors.append("kartka 1 ma podpis o konduktorze")
			await shot("note_kartka1")
			if _find_button(main._overlay, "Odwróć") != null:
				errors.append("kartka bez tyłu ma przycisk Odwróć")
			await press_in(main._overlay, "Zamknij")
			await _wait(0.2)
			if main.hud.note_open():
				errors.append("kartka 1 nie zamyka się")
		await _wait(0.3)
		if Cond.tutorial_on() or (cap != null and cap.visible):
			errors.append("napis samouczka nie znika po kartce")
		# odpowiedź autorki: skrytka za obrazem (przetrwa śmierć) i skrzynia w pokoju
		var tv = main.stage.train
		# odpowiedź autorki: skrzynka za obrazem pojawia się po pierwszej śmierci
		var loops0 := int(Game.meta.get("loops", 0))
		Game.meta.loops = 0
		await _wait(0.2)
		if String(tv.pick(load("res://scenes/train/world_art.gd").ROOM_PAINTING.get_center()).get("type", "")) == "stash":
			errors.append("skrytka za obrazem przed pierwszą śmiercią")
		Game.meta.loops = maxi(1, loops0)
		await _wait(0.2)
		for kind in ["stash", "chest"]:
			var wa = load("res://scenes/train/world_art.gd")
			var rect: Rect2 = wa.ROOM_PAINTING if kind == "stash" else wa.ROOM_CHEST
			var h: Dictionary = tv.pick(rect.get_center())
			if String(h.get("type", "")) != kind:
				errors.append("%s: nie da się kliknąć (%s)" % [kind, str(h)])
				continue
			# autorka: od 7. życia za obrazem leży zdjęcie konduktora ze strzelbą
			var keep_loops := int(Game.meta.loops)
			if kind == "stash":
				Game.meta.loops = 6
			main._on_stage_clicked(h, Vector2(300, 300))
			await _wait(0.3)
			Game.meta.loops = keep_loops
			if not main._overlay.visible:
				errors.append("%s: brak okienka" % kind)
				continue
			if kind == "stash" and main._overlay.find_child("OldPhoto", true, false) == null:
				errors.append("skrytka: brak zdjęcia konduktora w 7. życiu")
			if kind == "stash":
				var put := _find_button(main._overlay, "Odłóż")
				if put != null:
					put.emit_signal("pressed")
					await _wait(0.3)
			await shot("room_" + kind)
			await press_in(main._overlay, "Zamknij")
			await _wait(0.2)
	await _wait(0.3)
	await shot("room")
	# Kartka 2 przychodzi sama na 3. przystanku (gra startuje na 4., jedzie na 3. i 2., wraca na 3.)
	if Cond.has_method("find_note") and Game.has_method("next_station_n"):
		var before_notes := 0
		if Cond.has_method("notes"):
			before_notes = Cond.notes().size()
		for i in 3:
			if int(Game.run.station) == 3 and i > 0:
				break
			Game.run.eventId = null
			# Prompt 32: na przystankach wsiadają wracający z pracy; pociąg czeka na skasowanie ich biletów
			for bp in Game.run.passengers:
				if bool(bp.get("board", false)):
					bp.ticket = false
			if Game.run.phase == "stop":
				Game.depart_now()
			if Game.run.phase == "black" or Game.run.phase == "demon":
				Game.run.phase = "travel"
			Game.run.t = float(Game.run.legDur) + 1.0
			Game.tick(0.05)
			await _wait(0.25)
		if main.hud.note_open():
			await shot("note_kartka2_found")
			if main.hud.note_step() == "pocket":
				await press_in(main._overlay, "Weź kartkę")
			await _wait(0.3)
			await shot("note_kartka2")
			await press_in(main._overlay, "Zamknij")
		else:
			errors.append("na 3. przystanku nie pojawiła się druga kartka (stacja %d)" % int(Game.run.station))
		if Cond.has_method("notes") and Cond.notes().size() <= before_notes:
			errors.append("kartka 2 nie trafiła do znalezionych")
		main.hud.open("notes")
		await _wait(0.3)
		await shot("notes_section")
		var nt := _all_texts(main._overlay)
		if nt.find("poprzednich konduktorów") < 0:
			errors.append("sekcja kartek nie mówi o poprzednich konduktorach")
		if nt.find("Znalezione:") < 0:
			errors.append("sekcja kartek nie ma licznika znalezionych")
		if nt.find("Twoje pismo") >= 0:
			errors.append("sekcja kartek nadal mówi „Twoje pismo”")
		main.hud.close()
		Cond.go("pokoj")
		await _wait(0.2)

	# Pauza: czas stoi, zapis, ustawienia, Esc wraca
	var t0 := float(Game.run.time)
	await key(KEY_ESCAPE)
	if not main.pause.visible:
		errors.append("Esc nie otworzył pauzy")
	await _wait(0.5)
	if absf(float(Game.run.time) - t0) > 0.001:
		errors.append("czas gry płynie w pauzie")
	await shot("pause")
	await press_in(main.pause, "Zapisz grę")
	await shot("pause_saved")
	await press_in(main.pause, "Ustawienia")
	await _wait(0.1)
	await shot("pause_settings")
	await key(KEY_ESCAPE)
	if not main.pause.visible or main.pause._view != "menu":
		errors.append("Esc w ustawieniach pauzy nie wrócił do menu pauzy")
	await key(KEY_ESCAPE)
	if main.pause.visible:
		errors.append("drugi Esc nie zamknął pauzy")
	# Ctrl+S
	main.clear_log()
	await get_tree().process_frame
	await key(KEY_S, true)
	await _wait(0.4)
	if not _has_toast("Zapisano"):
		errors.append("Ctrl+S nie pokazał tostu o zapisie")
	await shot("ctrl_s")
	await _place_keys()


## Sojusznicy z fachem potrzebni dalej w teście (odpowiedź autorki: Albumu nie ma, uczą sojusznicy).
func _ensure_allies(jobs: Array) -> void:
	var r = Game.run
	if r == null:
		return
	for job in jobs:
		if Cond.ally_job(str(job)):
			continue
		var p: Dictionary = Game.make_passenger(job)
		Cond.place(p)
		r.passengers.append(p)
		Cond.allies().append({"pid": int(p.id), "a": "", "b": "", "look": (p.look as Dictionary).duplicate(true), "name": "", "bg": "black",
			"job": str(job), "home": "", "age": 30})


## Klawisz akcji z InputMap (po zmianie w ustawieniach też działa).
func _action_key(action: String, fallback: int) -> int:
	if InputMap.has_action(action):
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey:
				return ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
	return fallback


## Pierwszy przystanek z dłuższym postojem (Cond.is_worker_station).
func _worker_station() -> int:
	if Cond.has_method("is_worker_station"):
		for n in range(2, 80):
			if Cond.is_worker_station(n):
				return n
	return 11


## Dojazd na dłuższy dłuższy postój (prawdziwy przyjazd, z banerem i tostem).
func _arrive_worker_stop() -> void:
	var r = Game.run
	var n := _worker_station()
	r.eventId = null
	r.turn = false
	r.station = n - 1
	r.phase = "travel"
	r.demon = null
	r.t = float(r.legDur) + 1.0
	await _wait(0.4)


func _has_toast(part: String) -> bool:
	# Prompt 7: tosty trafiają do paska wiadomości pod sceną
	for c in main._ticker.get_children():
		if c is Label and not c.is_queued_for_deletion() and c.text.findn(part) >= 0:
			return true
	return false


## Q/E/K/U i turbo (sprawdzane, gdy pełny Cond już jest). Pokój: tylko na dłuższym postoju.
func _place_keys() -> void:
	if not _cond_ready():
		print("PLACES pominięte: Cond to jeszcze zaślepka")
		return
	var rk := _action_key("pokoj", KEY_K)
	if rk != KEY_K:
		errors.append("klawisz pokoju to nie K (%s)" % OS.get_keycode_string(rk))
	var gated := Cond.has_method("room_open")
	var r = Game.run
	if gated:
		# Poza dłuższym postojem pokój jest zamknięty: K i Q z pierwszego wagonu nie wpuszczają
		r.turn = false
		r.eventId = null
		r.phase = "travel"
		r.t = 0.0
		Cond.go("wagon")
		Cond.set_wagon(0)
		await _wait(0.1)
		await key(rk)
		var locked_k := Cond.location()
		await key(KEY_Q)
		var locked_q := "%s%d" % [Cond.location(), Cond.wagon()]
		await _wait(0.2)
		print("ROOM locked K=%s Q=%s open=%s" % [locked_k, locked_q, str(Cond.room_open())])
		if Cond.room_open():
			errors.append("pokój otwarty w trakcie jazdy")
		if locked_k != "wagon" or locked_q != "wagon0":
			errors.append("zamknięty pokój wpuścił gracza: K=%s Q=%s" % [locked_k, locked_q])
		if not _has_toast("postoj") and not _has_toast("pokój"):
			errors.append("brak tostu przy zamkniętym pokoju")
		await shot("room_locked")
		# Dłuższy postój: pokój otwarty
		await _arrive_worker_stop()
		print("ROOM worker station=%d stop=%s open=%s" % [int(r.station), str(Cond.worker_stop()), str(Cond.room_open())])
		if not Cond.worker_stop() or not Cond.room_open():
			errors.append("na dłuższym postoju (przystanek %d) pokój się nie otworzył" % int(r.station))
		await shot("worker_stop")
		# autorka (24 grudnia): chwila ciszy w pokoju na dłuższym postoju
		Cond.go("pokoj")
		await _wait(0.3)
		if not Cond.quiet_ok():
			errors.append("brak chwili ciszy na dłuższym postoju")
		else:
			main.hud._quiet()
			await _wait(0.5)
			if main.hud.visible or not main.held() or Cond.quiet_ok():
				errors.append("chwila ciszy: interfejs widoczny albo gra nie stoi")
			await shot("quiet")
			await _wait(float(Data.v2.quiet.sec))
			if not main.hud.visible:
				errors.append("chwila ciszy: interfejs nie wrócił")
	Cond.go("wagon")
	Cond.set_wagon(0)
	await key(rk)
	var a := Cond.location()
	await key(rk)
	var b := Cond.location()
	await key(KEY_O)
	var c := Cond.location()
	await key(KEY_Q)
	var d := "%s%d" % [Cond.location(), Cond.wagon()]
	for i in 8:
		await key(KEY_Q)
	var e := Cond.location()
	await key(KEY_E)
	var f := "%s%d" % [Cond.location(), Cond.wagon()]
	print("PLACES K=%s K=%s O=%s Q=%s Q..=%s E=%s wagony=%d" % [a, b, c, d, e, f, Cond.wagons()])
	if a != "pokoj" or b != "wagon" or c != "toaleta" or d != "wagon%d" % (Cond.wagons() - 1) or e != "pokoj" or f != "wagon0":
		errors.append("klawisze miejsc działają źle: K=%s K=%s O=%s Q=%s Q..=%s E=%s" % [a, b, c, d, e, f])
	if gated:
		# Koniec postoju: gracz w pokoju wraca sam do wagonu
		Cond.go("pokoj")
		await _wait(0.1)
		await shot("worker_stop_room")
		Game.run.eventId = null
		Game.run.stopLeft = 0.05
		# Prompt 28: pociąg rusza dopiero po skasowaniu biletów wsiadających
		for bp in Game.run.passengers:
			if bool(bp.get("board", false)):
				bp.ticket = false
		await _wait(0.5)
		print("ROOM after stop phase=%s loc=%s open=%s" % [str(Game.run.phase), Cond.location(), str(Cond.room_open())])
		if Cond.location() == "pokoj":
			errors.append("po końcu postoju gracz został w zamkniętym pokoju")
		Cond.go("wagon")
	var t0: bool = Cond.turbo()
	await key(KEY_T)
	if Cond.turbo_unlocked() and Cond.turbo() == t0:
		errors.append("T nie przełączył turbo")
	if Cond.turbo() != t0:
		Cond.toggle_turbo()
	# Zwolnienie Z (25 grudnia): bez węzła drzewka nic; z węzłem czas zwalnia, w panelu sama litera klawisza
	Game.run.eventId = null
	await key(KEY_Z)
	if Cond.slow_active():
		errors.append("Z zwolnił czas bez węzła drzewka")
	Game.meta.upgrades["x_slow"] = 1
	await key(KEY_Z)
	await _wait(0.3)
	print("SLOW phase=%s on=%s scale=%s tag=%s" % [str(Game.run.phase), str(Cond.slow_active()), str(Cond.time_scale()), str(main.hud._slow_tag.visible)])
	if not Cond.slow_active() or not is_equal_approx(Cond.time_scale(), float(Data.v2.slow.mul)):
		errors.append("Z z węzłem nie zwolnił czasu")
	elif not main.hud._slow_tag.visible or main.hud._slow_tag.text != "Z":
		errors.append("brak znacznika zwolnienia (litera Z) w panelu")
	await shot("zwolnienie")
	Game.run.v2.slowLeft = 0.0
	Game.meta.upgrades.erase("x_slow")
	await _wait(0.3)
	if main.hud._slow_tag.visible:
		errors.append("znacznik zwolnienia został po jego końcu")



## Prompt 5: wykrzyknik → rozmowa na dole ekranu (prośba i czat), zakładka Pomoc, klik w okno.
func _p5_test() -> void:
	var r = Game.run
	Cond.go("wagon")
	var here: Array = []
	for p in r.passengers:
		if int(p.get("wagon", 0)) == Cond.wagon() and not bool(p.get("scientist", false)):
			here.append(p)
	if here.size() < 3:
		errors.append("za mało pasażerów w wagonie do testu rozmowy")
		return
	var p: Dictionary = here[0]
	p.need = {"item": "ubrania", "n": 2, "t": 40.0}
	p.needLine = "Zimno mi. Ma pan coś do okrycia?"
	r.items.ubrania = 600.0
	await _wait(0.4)
	var ex := false
	for e in Game.view().passengers:
		if int(e.id) == int(p.id) and bool(e.get("exclaim", false)):
			ex = true
	if not ex:
		errors.append("brak wykrzyknika nad pasażerem z prośbą")
	await shot("p5_exclaim")
	main._on_stage_clicked({"type": "exclaim", "id": p.id}, Vector2(200, 150))
	await _wait(0.3)
	if not main.dialog_open():
		errors.append("wykrzyknik nie otworzył rozmowy na dole")
	if main.overlay_visible():
		errors.append("rozmowa otworzyła osobny ekran zamiast pasa na dole")
	await shot("p5_dialog_need")
	var t0 := float(r.time)
	await _wait(0.5)
	if float(r.time) <= t0:
		errors.append("gra stoi w czasie rozmowy")
	await press_in(main._dialog, "Daj")
	await _wait(0.2)
	if p.get("need") != null:
		errors.append("„Daj” w rozmowie nie spełnił prośby")
	await shot("p5_dialog_thanks")
	await key(KEY_ESCAPE)
	if main.dialog_open() or main.pause.visible:
		errors.append("Esc nie zamknął rozmowy albo otworzył pauzę")
	if main.pause.visible:
		main.pause.close()
	# czat: pasażer bez prośby
	var q: Dictionary = here[1]
	q.need = null
	q.chat = true
	main.open_dialog(int(q.id))
	await _wait(0.2)
	await shot("p5_dialog_chat")
	if main.dialog_open() and _find_button(main._dialog, "Porozmawiaj") != null:
		await press_in(main._dialog, "Porozmawiaj")
		await _wait(0.2)
		await shot("p5_dialog_chat_answer")
	main.close_dialog()
	if main.dialog_open():
		errors.append("close_dialog nie schował rozmowy")
	# zakładka Pomoc
	var h1: Dictionary = here[2]
	h1.need = {"item": "pieniadze", "n": 12, "t": 30.0}
	h1.needLine = "Brakuje mi na powrót. Pomoże pan?"
	main.set_tab("help")
	await _wait(0.4)
	if main.tab != "help":
		errors.append("nie ma zakładki Pomoc")
	if _find_button(main, "Daj") == null:
		errors.append("w zakładce Pomoc brak przycisku „Daj”")
	await shot("p5_help_tab")
	main.set_tab("wagon")
	await _wait(0.2)
	# okno otwiera się kliknięciem okna
	r.phase = "travel"
	r.x.window.open = false
	r.x.window.jamT = 0.0
	main._on_stage_clicked({"type": "window"}, Vector2(120, 60))
	if not bool(r.x.window.open):
		errors.append("klik w okno go nie otworzył")
	await _wait(0.3)
	await shot("p5_window_open")
	main._on_stage_clicked({"type": "window"}, Vector2(120, 60))
	await _wait(0.2)
	if bool(r.x.window.open):
		errors.append("drugi klik w okno go nie zamknął")
	# klikanie pustego wagonu nic nie daje
	var before := 0.0
	for k in r.items.keys():
		before += float(r.items[k])
	for i in 10:
		Game.click_car(200 + i * 5, 140)
	var after := 0.0
	for k in r.items.keys():
		after += float(r.items[k])
	if after > before + 0.001:
		errors.append("klikanie pustego wagonu wciąż coś daje")


## Wybiera brakujących ludzi przy daninie tak, jak zrobiłby to gracz (Prompt 7: nic nie dzieje się samo).
func _pick_tribute() -> void:
	var dt = main.demon
	var d: Dictionary = Game.run.demon
	var need_p := int(d.need) - int(dt.tribute_meat) - int(floor(int(dt.tribute_bound) * 0.5))
	# zdrajca liczy się za pół osoby (Ext.traitor_value), więc test bierze najpierw zwykłych pasażerów
	var got := 0.0
	for pass_traitors in [false, true]:
		for p in Game.run.passengers:
			if got >= float(need_p):
				break
			if bool(p.get("traitor", false)) != pass_traitors or dt.tribute_sel.has(int(p.id)):
				continue
			dt.tribute_sel[int(p.id)] = true
			got += Ext.traitor_value(p)
	dt.render()


func _all_text(n: Node) -> Array:
	var out := []
	for c in n.get_children():
		if c is Label:
			out.append(c.text)
		out.append_array(_all_text(c))
	return out
