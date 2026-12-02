extends Node
## Test UI-GRA (wersja 0.2): drzewko, dziennik, kartki, apteczka, lustro, handel, piec, laboratorium, dron,
## QTE omdlenia, HUD v2, nowe zakładki i stół demona. Stan wymuszony na prawdziwym Cond.
## Uruchomienie: Godot --path . res://tests/ui_v2_tour.tscn -- --shot=<folder> [--nostage] [--main = w prawdziwym main.tscn]
## Zapis gry jest wyłączony.

const HostScript = preload("res://tests/ui_v2_host.gd")
const K = preload("res://scenes/ui/theme_kit.gd")
const V = preload("res://scenes/ui/v2_kit.gd")
const T = preload("res://scenes/ui/v2_tree.gd")
const PanelsScript = preload("res://scenes/ui/panels.gd")

var folder := ""
var host
var n := 0
var errors := []
var toasts := []


func _ready() -> void:
	var nostage := false
	var in_main := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			folder = a.substr(7)
		elif a == "--nostage":
			nostage = true
		elif a == "--main":
			in_main = true
	if folder == "":
		folder = OS.get_user_data_dir() + "/shots_v2"
	DirAccess.make_dir_recursive_absolute(folder)
	Save.enabled = false
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 900))
	if in_main:
		await _main_tour()
		print("V2TOUR_DONE shots=%d errors=%d" % [n, errors.size()])
		for e in errors:
			print("V2TOUR_ERR ", e)
		get_tree().quit()
		return
	_setup_state()
	host = HostScript.new()
	host.use_stage = not nostage
	add_child(host)
	await _wait(0.3)
	await _tour()
	print("V2TOUR_DONE shots=%d errors=%d" % [n, errors.size()])
	for e in errors:
		print("V2TOUR_ERR ", e)
	get_tree().quit()


func check(ok: bool, what: String) -> void:
	if not ok:
		errors.append(what)
		print("V2TOUR_FAIL ", what)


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
	print("SHOT ", path)


# ---------------------------------------------------------------- stan

func _setup_state() -> void:
	Game.meta = Game.new_meta()
	var m: Dictionary = Game.meta
	m.echoes = 160
	m.loops = 1
	m.bestStation = 12
	if not m.has("stats"):
		m.stats = {}
	m.stats["demonVisits"] = 2
	for kv in [["v_wagons", 2], ["v_auto", 1], ["v_auto_rate", 2], ["x_turbo", 1], ["k_speed", 3], ["k_batch", 1], ["v_drone", 2], ["v_mechdog", 1], ["v_cards_hand", 1], ["v_cards_dmg", 2], ["v_d9", 1], ["m_click", 2], ["v_traveler", 1]]:
		m.upgrades[kv[0]] = kv[1]
	Game.start_run({})
	Cond.ensure()
	var r = Game.run
	r.station = 7
	var v: Dictionary = r.v2
	v.stamina = 54.0
	v.cycle = 3
	v.illness = {"id": "goraczka", "severity": 0.55, "left": 2}
	v.meds = {"tabl_gor": 2, "oklad": 1, "masc": 1}
	m.v2.cures["goraczka"] = true
	m.v2.journalOpen = true
	var worlds := []
	for st in Data.stations:
		worlds.append(String(st.world))
	m.v2.journal[worlds[0]] = 3
	m.v2.journal[worlds[1]] = 1
	m.v2.journal[worlds[2]] = 5
	m.v2.banknotes = {"mosiadz_5": 1, "szklo_1": 3}
	v.pech = {"t": 22.0, "s": 0.3}
	v.auto.on = true
	v.turbo = true
	# bilety w bieżącym wagonie, dwa w trakcie kasowania
	var here := []
	for p in r.passengers:
		if int(p.get("wagon", 0)) == 0:
			here.append(p)
	for i in mini(4, here.size()):
		here[i].ticket = true
	if here.size() >= 2:
		v.punching = [{"pid": here[0].id, "t": 1.3, "dur": 2.4}, {"pid": here[1].id, "t": 0.5, "dur": 2.4}]
	# maszyny
	v.machines = {"piec": [{"rid": "czesci", "t": 8.0, "dur": 17.0}, {"rid": "plyty", "t": 0.0, "dur": 12.0}], "lab": [{"rid": "tabl_gor", "t": 5.0, "dur": 20.0}]}
	r.items.gwozdzie = 60.0
	r.items.sprezyny = 10.0
	# dron
	if Cond.has_method("_drone_compute"):
		Cond._drone_compute()
	v.drone.cd = 12.0
	Bus.v2_event.connect(func(k, i): toasts.append([k, i]))


func _btn(root: Node, prefix: String) -> Button:
	for c in root.get_children():
		if c is Button and c.visible and String(c.text).begins_with(prefix):
			return c
		var f := _btn(c, prefix)
		if f != null:
			return f
	return null


func _count_btns(root: Node, prefix: String) -> int:
	var k := 0
	for c in root.get_children():
		if c is Button and String(c.text).begins_with(prefix):
			k += 1
		k += _count_btns(c, prefix)
	return k


# ---------------------------------------------------------------- przejście

func _tour() -> void:
	var hud = host.hud
	# zakładki: Dziennik widoczny od stacji 6
	check(PanelsScript.tab_visible("log"), "Dziennik powinien być widoczny na stacji 7")
	Game.meta.v2.journalOpen = false
	Game.run.station = 3
	check(not PanelsScript.tab_visible("log"), "Dziennik nie powinien być widoczny na stacji 3")
	Game.run.station = 7
	Game.meta.v2.journalOpen = true

	# HUD + drzewko w Pamięci
	host.set_tab("mem")
	await _wait(0.3)
	await shot("hud_drzewko")
	check(hud._auto_btn.visible, "autoklik widoczny")
	check(hud._turbo_btn.visible, "turbo widoczne")
	check(hud._prev.visible and hud._next.visible, "strzałki wagonów")
	check(hud._ill_btn.visible, "choroba w HUD")
	check(hud._punch_slots.get_child_count() == 2, "2 sloty kasownika, jest %d" % hud._punch_slots.get_child_count())
	# zakup w drzewku
	T.branch = "kasownik"
	host.set_tab("mem")
	await _wait(0.1)
	var before := Prog.level("k_speed")
	var echo0 := int(Game.meta.echoes)
	var buy := _btn(host, "%s Ech" % Pal.fmt(Prog.cost("k_speed")))
	check(buy != null, "przycisk zakupu k_speed")
	if buy != null:
		buy.emit_signal("pressed")
		await _wait(0.1)
		check(Prog.level("k_speed") == before + 1, "k_speed kupiony")
		check(int(Game.meta.echoes) < echo0, "Echa zeszły")
	T.branch = "automaty"
	host.set_tab("mem")
	await _wait(0.2)
	await shot("drzewko_automaty")
	T.branch = "los"
	host.set_tab("mem")
	await _wait(0.2)
	await shot("drzewko_los")

	# nakładki
	for what in ["journal", "notes", "cabinet", "mirror", "furnace", "lab", "drone"]:
		hud.open(what)
		await _wait(0.25)
		check(host.overlay_visible(), "nakładka " + what)
		await shot("open_" + what)
	hud.close()
	check(not host.overlay_visible(), "zamknięcie nakładki")

	# apteczka: zażycie leku
	var had := int(Game.run.v2.meds.get("tabl_gor", 0))
	hud.open("cabinet")
	await _wait(0.1)
	var take := _btn(host._overlay, "Zażyj")
	check(take != null, "przycisk Zażyj")
	if take != null:
		take.emit_signal("pressed")
		await _wait(0.2)
		var now := 0
		for k in Game.run.v2.meds.keys():
			now += int(Game.run.v2.meds[k])
		check(now < had + 2, "lek zużyty")
		await shot("apteczka_po_leku")
	hud.close()

	# handel na postoju
	var r = Game.run
	r.phase = "stop"
	r.stopDur = 20.0
	r.stopLeft = 14.0
	Cond._gen_offers()
	r.items.pieniadze = 120.0
	Ext._inv_add("lisc", 6.0)
	check(Cond.trade_open(), "handlarz otwarty")
	hud.open("trade")
	await _wait(0.25)
	await shot("open_trade")
	var money0 := float(r.items.pieniadze)
	var kup := _btn(host._overlay, "Kup")
	check(kup != null, "przycisk Kup")
	if kup != null:
		kup.emit_signal("pressed")
		await _wait(0.2)
		check(float(r.items.pieniadze) < money0, "zakup u handlarza")
		await shot("handel_po_zakupie")
	hud.close()
	host.set_tab("wagon")
	await _wait(0.3)
	await shot("tab_wagon_handel")

	# dron: wysyłka
	Game.run.v2.drone.cd = 0.0
	Game.run.v2.drone.anim = 0.0
	hud.open("drone")
	await _wait(0.2)
	var send := _btn(host._overlay, "Wyślij drona")
	check(send != null and not send.disabled, "przycisk Wyślij drona aktywny")
	if send != null:
		send.emit_signal("pressed")
		await _wait(0.3)
		check(bool(Cond.drone_scan().get("busy", false)), "dron w drodze")
		await shot("dron_w_drodze")
	hud.close()
	r.phase = "travel"

	# zakładki
	for tb in ["work", "body", "log", "quest", "pet", "wagon"]:
		host.set_tab(tb)
		await _wait(0.3)
		await shot("tab_" + tb)

	# miejsca
	Cond.go("pokoj")
	await _wait(0.3)
	await shot("hud_pokoj")
	check(_btn(hud, "Połóż się") != null, "przycisk Połóż się w pokoju")
	Cond.go("toaleta")
	await _wait(0.3)
	await shot("hud_toaleta")
	Cond.set_wagon(1)
	await _wait(0.3)
	check(String(hud._wagon_btn.text).begins_with("Wagon 2/3"), "wagon 2/3, jest: " + hud._wagon_btn.text)

	# QTE omdlenia
	Game.run.v2.faint = {"state": "warning", "t": 1.6, "need": 12, "done": 4, "time": 4.0, "cd": 0.0}
	await _wait(0.2)
	check(hud.qte.visible, "QTE widoczne")
	for i in 3:
		hud.qte.click()
	check(int(Game.run.v2.faint.done) == 7, "QTE liczy kliknięcia (%d)" % int(Game.run.v2.faint.done))
	await _wait(0.1)
	await shot("qte_omdlenie")
	Game.run.v2.faint = {"state": "fainted", "t": 1.0, "need": 0, "done": 0, "time": 5.0, "cd": 0.0}
	await _wait(0.2)
	await shot("qte_zemdlal")
	Game.run.v2.faint = {"state": "none", "t": 0.0, "need": 0, "done": 0, "time": 0.0, "cd": 30.0}
	await _wait(0.1)
	check(not hud.qte.visible, "QTE schowane")

	# tosty v2
	var t0: int = host._toasts.get_child_count()
	Bus.v2_event.emit("echoes", {"n": 5, "why": "demon"})
	Bus.v2_event.emit("banknote", {"id": "szklo_20"})
	await _wait(0.1)
	check(host._toasts.get_child_count() > t0, "tosty z v2_event")
	await shot("hud_tosty")

	# ekran śmierci: drzewko w ciemnym arkuszu
	var sh := V.sheet("Pętla się domyka", 660, 1280)
	sh.body.add_child(K.title("Pamięć · %s Ech" % Pal.fmt(Game.meta.echoes), 21))
	var list := K.vbox(6)
	for row in host.panels.memory_rows(Pal.CZERN, func(): pass):
		list.add_child(row)
	sh.body.add_child(V.scroll(list, 380))
	host.show_overlay(sh.root)
	await _wait(0.25)
	await shot("smierc_drzewko")
	host.hide_overlay()

	# stół demona: rzut z notatkami szczęścia, potem karty
	r.demon = {"stage": "rolled", "dice": [6, 2], "sum": 8, "need": 8, "hunger": 1.0, "mode": "people", "line": "", "luck": ["Podróżnik przerzuca kość: 6 → 2"]}
	host.show_demon()
	await _wait(0.4)
	await shot("demon_rzut")
	Ext.to_cards(r.passengers.slice(0, 8))
	r.demon = {"stage": "cards", "need": 6, "dice": [3, 3], "sum": 6, "hunger": 1.0, "mode": "people", "line": ""}
	Ext.start_cards()
	host.demon.on_changed(r.demon)
	host.demon.render()
	await _wait(0.4)
	await shot("demon_karty")
	host.hide_demon()
	r.demon = null


# ---------------------------------------------------------------- w prawdziwym main.tscn (UI-LOBBY)

func _main_tour() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _wait(0.4)
	_setup_state()
	Game.meta["seenIntro"] = true
	main._enter_loaded()
	Cond.set_wagon(0)
	await _wait(0.6)
	var hud = main.get("hud")
	check(hud != null, "main.hud istnieje (V2Hud wstawiony)")
	if hud == null:
		return
	main.set_tab("mem")
	await _wait(0.4)
	await shot("main_hud_pamiec")
	Bus.v2_event.emit("echoes", {"n": 5, "why": "demon"})
	main.set_tab("work")
	await _wait(0.4)
	await shot("main_warsztat_tost")
	main._hud_open("cabinet")
	await _wait(0.3)
	await shot("main_apteczka")
	check(hud.is_modal_open(), "apteczka otwarta w main")
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.physical_keycode = KEY_ESCAPE
	ev.pressed = true
	Input.parse_input_event(ev)
	await _wait(0.2)
	check(not hud.is_modal_open(), "Esc zamyka nakładkę")
	check(not main.pause.visible, "Esc nie otwiera pauzy, gdy zamyka nakładkę")
	Game.run.v2.faint = {"state": "warning", "t": 1.0, "need": 12, "done": 2, "time": 4.0, "cd": 0.0}
	await _wait(0.3)
	await shot("main_qte")
	Game.run.v2.faint = {"state": "none", "t": 0.0, "need": 0, "done": 0, "time": 0.0, "cd": 30.0}
	Cond.go("toaleta")
	main.set_tab("body")
	await _wait(0.4)
	await shot("main_toaleta_cialo")
	Cond.set_wagon(0)
	main.set_tab("log")
	await _wait(0.4)
	await shot("main_dziennik")
