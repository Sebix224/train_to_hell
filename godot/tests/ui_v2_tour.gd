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
	Data.v2.curios.chance = 0.0  # wylosowana ciekawostka zasłania ekran (ma własne testy)
	var nostage := false
	var in_main := false
	var life0 := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			folder = a.substr(7)
		elif a == "--nostage":
			nostage = true
		elif a == "--main":
			in_main = true
		elif a == "--life0":
			life0 = true
	if folder == "":
		folder = OS.get_user_data_dir() + "/shots_v2"
	DirAccess.make_dir_recursive_absolute(folder)
	Save.enabled = false
	# wycieczka pokazuje sceny bez czekania na kolejne życia; podział fabuły na życia
	# (v2_rules.lives) sprawdza v2_selftest._lives_table
	Data.v2.lives = {}
	# nie każdy zgadza się zostać sojusznikiem (empatia); wycieczka pokazuje ekrany sojusznika, więc wszyscy się zgadzają
	Data.v2.allies.empathy = 1.0
	# życie 0 (samouczek z duchem) ma osobną wycieczkę (--life0)
	Data.v2.life0.on = false
	# ciemność w pociągu tylko tam, gdzie wycieczka ją pokazuje (bez tabeli życia byłaby od razu)
	Data.v2.dark.every = 0.0
	# senność nie rośnie sama w czasie wycieczki (powieki blokowałyby kliknięcia); zrzuty senności ustawiają ją ręcznie
	Data.v2.sleep.rise = 0.0
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 900))
	if life0:
		await _life0_tour()
		print("V2TOUR_DONE shots=%d errors=%d" % [n, errors.size()])
		for e in errors:
			print("V2TOUR_ERR ", e)
		get_tree().quit()
		return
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
	for kv in [["v_wagons", 2], ["v_auto", 1], ["v_auto_rate", 2], ["x_turbo", 1], ["k_speed", 3], ["k_batch", 1], ["v_drone", 2], ["v_cards_hand", 1], ["v_cards_dmg", 2], ["v_d9", 1], ["m_click", 2], ["v_traveler", 1]]:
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
	# Prompt 32: światy są losowe przy stałych przystankach, więc bierzemy je z puli trasy
	var worlds := []
	for w in Data.v2.get("route", {}).get("worlds", []):
		worlds.append(String(w))
	m.v2.journal[worlds[0]] = 3
	m.v2.journal[worlds[1]] = 1
	m.v2.journal[worlds[2]] = 5
	# dwa podniesione banknoty (autorka, 25 grudnia: kolekcja w meta.v2.bnotes); własne losowanie, żeby nie ruszać reszty wycieczki
	var bn_rng := RandomNumberGenerator.new()
	bn_rng.seed = 5
	m.v2.bnotes = [Cond._bn_norm(Cond._bn_roll(bn_rng), "bn1"), Cond._bn_norm(Cond._bn_roll(bn_rng), "bn2")]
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
	# Prompt 16: dziennik nie jest zakładką, otwiera się z prawego dolnego rogu albo klawiszem P
	var has_log := false
	for tb in PanelsScript.TABS:
		if String(tb[0]) == "log":
			has_log = true
	check(not has_log, "P16: dziennik nie jest zakładką po prawej")
	Game.meta.v2.journalOpen = false
	hud.open("journal")
	await _wait(0.1)
	check(not host.overlay_visible(), "P16: bez znalezionego dziennika nic się nie otwiera")
	Game.meta.v2.journalOpen = true

	# HUD + drzewko w Pamięci
	host.set_tab("mem")
	await _wait(0.3)
	await shot("hud_drzewko")
	check(hud._auto_btn.visible, "autoklik widoczny")
	check(hud._turbo_btn.visible == Cond.turbo_unlocked(), "turbo widoczne dopiero od 25. przystanku")
	check(hud._prev.visible and hud._next.visible, "strzałki wagonów")
	check(not hud._ill_btn.visible and not hud._cycle_lbl.visible and not hud._pech_lbl.visible, "autorka, 18 grudnia: bez podpisanych stanów w panelu (choroba, cykl, pech)")
	check(hud._punch_slots.get_child_count() == 2, "2 sloty kasownika, jest %d" % hud._punch_slots.get_child_count())
	# zakup w drzewku
	T.branch = "kasownik"
	host.set_tab("mem")
	await _wait(0.1)
	var before := Prog.level("k_speed")
	var echo0 := int(Game.meta.echoes)
	var buy := _btn(host, "%s pkt" % Pal.fmt(Prog.cost("k_speed")))
	check(buy != null, "przycisk zakupu k_speed")
	if buy != null:
		buy.emit_signal("pressed")
		await _wait(0.1)
		check(Prog.level("k_speed") == before + 1, "k_speed kupiony")
		check(int(Game.meta.echoes) < echo0, "punkty zeszły")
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

	# dron: wysyłka (autorka: dron tylko na postoju)
	r.phase = "stop"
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
	for tb in ["work", "body", "pet", "wagon"]:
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
	check(String(hud._wagon_btn.text).begins_with("Wagon 2/%d" % Cond.wagons()), "wagon 2/%d, jest: %s" % [Cond.wagons(), hud._wagon_btn.text])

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
	# Prompt 6: litera albo strzałka zamiast przycisku; zły klawisz nic nie daje
	Game.run.v2.faint = {"state": "warning", "t": 1.0, "need": 12, "done": 2, "time": 4.0, "cd": 0.0, "mode": "key", "key": "G", "med": "lisc", "symptom": "Ból głowy rozsadza ci skronie."}
	await _wait(0.2)
	hud.qte.click("click")
	hud.qte.click("key:F")
	check(int(Game.run.v2.faint.done) == 2, "QTE: mysz i zły klawisz nie liczą się przy literze")
	hud.qte.click("key:G")
	check(int(Game.run.v2.faint.done) == 3, "QTE: właściwa litera się liczy")
	check(hud.qte._hint.text.find("G") >= 0, "podpowiedź pokazuje literę")
	await _wait(0.1)
	await shot("qte_litera")
	Game.run.v2.faint = {"state": "warning", "t": 2.2, "need": 18, "done": 5, "time": 4.0, "cd": 0.0, "mode": "arrow", "key": "left", "med": "", "symptom": "W uszach dzwoni, jakby ktoś uderzył w szynę tuż obok."}
	await _wait(0.2)
	hud.qte.click("arrow:left")
	check(int(Game.run.v2.faint.done) == 6, "QTE: strzałka się liczy")
	check(hud.qte._hint.text.find("gołymi") >= 0, "bez liści: gołe palce")
	await _wait(0.1)
	await shot("qte_strzalka_bez_lisci")
	Game.run.v2.faint = {"state": "warning", "t": 0.6, "need": 6, "done": 1, "time": 4.0, "cd": 0.0, "mode": "click", "key": "", "med": "krople", "symptom": "Pulsuje ci za oczami. Światło lamp kłuje."}
	await _wait(0.2)
	await shot("qte_krople")
	Game.run.v2.faint = {"state": "none", "t": 0.0, "need": 0, "done": 0, "time": 0.0, "cd": 30.0}
	await _wait(0.1)
	check(not hud.qte.visible, "QTE schowane")

	# tosty v2
	var t0: int = host._toasts.get_child_count()
	Bus.v2_event.emit("journal", {"world": "", "frags": 1, "total": 5})
	await _wait(0.1)
	check(host._toasts.get_child_count() > t0, "tosty z v2_event")
	await shot("hud_tosty")
	# autorka (25 grudnia): banknot sam się nie pokazuje, leży na podłodze i gracz musi go podnieść
	await _banknote_tour(hud)

	# ekran śmierci: drzewko w ciemnym arkuszu
	var sh := V.sheet("Pętla się domyka", 660, 1280)
	sh.body.add_child(K.title("Punkty: %s" % Pal.fmt(Game.meta.echoes), 21))
	var list := K.vbox(6)
	for row in host.panels.memory_rows(Pal.CZERN, func(): pass):
		list.add_child(row)
	sh.body.add_child(V.scroll(list, 380))
	host.show_overlay(sh.root)
	await _wait(0.25)
	await shot("smierc_drzewko")
	host.hide_overlay()

	# Prompt 1: naukowiec z 22. przystanku, scena chwytu, zgaszone światła, karteczka
	if Cond.has_method("scene") and Cond.has_method("_sci_board"):
		await _scientist_tour(hud)

	# Prompt 4: ikonka pokoju, dłuższy postój, kartki w wagonie i za oknem
	if Cond.has_method("room_open") and Cond.has_method("spawn_pickup"):
		await _room_tour(hud)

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


# ---------------------------------------------------------------- banknot na podłodze (autorka, 25 grudnia)

## Banknot sam się nie pokazuje: leży na podłodze wagonu (co ok. 2 s krótko błyska), gracz musi go kliknąć.
## Po podniesieniu bez okienka i bez napisu (krótko się unosi i znika), trafia do kolekcji. Bez tego samego co dawniej
## okienka z nazwą i nominałem.
func _banknote_tour(hud) -> void:
	var r = Game.run
	var keep_phase = r.phase
	var keep_bn: Array = (Game.meta.v2.bnotes as Array).duplicate(true)
	var keep_stats: Dictionary = (Game.meta.v2.get("stats", {}) as Dictionary).duplicate(true)
	var keep_achv: Dictionary = (Game.meta.v2.get("achv", {}) as Dictionary).duplicate(true)
	r.phase = "travel"
	r.demon = null
	Cond.go("wagon")
	Cond.set_wagon(0)
	for p in (r.v2.pickups as Array).duplicate():
		if String(p.get("kind", "")) == "banknote":
			r.v2.pickups.erase(p)
	var before := Cond.banknote_count()
	var t0: int = host._toasts.get_child_count()
	var pid := Cond.spawn_banknote("wagon")
	await _wait(0.3)
	var seen := {}
	for pk in Game.view().v2.get("pickups", []):
		if int(pk.id) == pid:
			seen = pk
	check(pid > 0 and String(seen.get("kind", "")) == "banknote" and not (seen.get("bn", {}) as Dictionary).is_empty(), "banknot leży na podłodze wagonu (view.v2.pickups)")
	check(Cond.banknote_count() == before and host._toasts.get_child_count() == t0 and not _has_text(hud, "banknot"), "banknot: bez kliknięcia nie ma go w kolekcji i nic się o nim nie pokazuje")
	var tv = host.stage.get("train")
	if tv != null and not seen.is_empty():
		# zrzut w chwili błysku (co ok. 2 s), żeby było widać, jak wygląda
		var wait_t := 0.0
		while fmod(float(tv.time) + float(pid) * 0.53, 2.0) > 0.12 and wait_t < 2.5:
			await get_tree().process_frame
			wait_t += get_process_delta_time()
		await shot("banknot_na_podlodze")
		var q: Vector2 = tv._pickup_pos(seen, false)
		var hit: Dictionary = tv.pick(q - Vector2(0, 4))
		check(String(hit.get("type", "")) == "pickup" and int(hit.get("id", -1)) == pid and String(hit.get("kind", "")) == "banknote", "banknot da się kliknąć na podłodze (%s)" % str(hit))
		check(Cond.collect_pickup(pid), "klik podnosi banknot")
		await _wait(0.12)
		await shot("banknot_podniesiony")
		var gone := true
		for pk in Game.view().v2.get("pickups", []):
			if int(pk.id) == pid:
				gone = false
		check(gone and Cond.banknote_count() == before + 1, "banknot po kliknięciu w kolekcji i znika z podłogi")
		check(host._toasts.get_child_count() == t0 and not _has_text(hud, "banknot") and hud.find_child("BanknoteFind", true, false) == null, "banknot po podniesieniu bez okienka i bez napisu")
		await _wait(0.6)
		check(tv.bn_fx.is_empty(), "banknot: animacja podniesienia kończy się po ok. 0,5 s")
		# ograniczony ruch: bez animacji podniesienia
		var keep_rm: bool = Game.reduced_motion
		Game.reduced_motion = true
		var pid2 := Cond.spawn_banknote("wagon")
		await _wait(0.2)
		check(Cond.collect_pickup(pid2), "klik podnosi drugi banknot")
		await _wait(0.05)
		check(tv.bn_fx.is_empty(), "banknot bez animacji podniesienia przy ograniczonym ruchu")
		Game.reduced_motion = keep_rm
	r.phase = keep_phase
	Game.meta.v2.bnotes = keep_bn
	Game.meta.v2.stats = keep_stats
	Game.meta.v2.achv = keep_achv


# ---------------------------------------------------------------- pokój i kartki (Prompt 4)

func _last_toast() -> String:
	var n: int = host._toasts.get_child_count()
	if n == 0:
		return ""
	var p = host._toasts.get_child(n - 1)
	if p.get_child_count() > 0 and p.get_child(0) is Label:
		return String(p.get_child(0).text)
	return ""


## Przeczytaj kartkę w nakładce do końca (znalezienie → przód → zamknij).
func _read_note(hud, label: String) -> void:
	await _wait(0.3)
	if hud.note_step() == "pocket":
		await shot(label + "_znaleziona")
		var take := _btn(host._overlay, "Weź kartkę")
		if take == null:
			take = _btn(host._overlay, "Wyjmij kartkę")
		if take != null:
			take.emit_signal("pressed")
		await _wait(0.3)
	await shot(label)
	var cl := _btn(host._overlay, "Zamknij")
	if cl != null:
		cl.emit_signal("pressed")
	await _wait(0.2)


func _room_tour(hud) -> void:
	var r = Game.run
	r.turn = false
	r.erase("wake")   # po śmierci pokój jest otwarty tylko do pierwszego przystanku
	r.eventId = null
	r.phase = "travel"
	r.demon = null
	Cond.go("wagon")
	Cond.set_wagon(0)
	await _wait(0.4)
	check(not Cond.room_open(), "w trakcie jazdy pokój zamknięty")
	check(hud._room_btn.icon != null and String(hud._room_btn.text).find("K") >= 0, "ikonka pokoju z klawiszem K: " + String(hud._room_btn.text))
	check(hud._room_btn.modulate.a < 0.7, "ikonka pokoju przygaszona poza postojem")
	check(String(hud._room_btn.tooltip_text) == "Pokój zamknięty", "krótka podpowiedź: pokój zamknięty")
	Cond.go("pokoj")
	await _wait(0.2)
	check(Cond.location() == "wagon", "zamknięty pokój nie wpuszcza")
	var lt := _last_toast()
	check(lt.findn("pokoj") >= 0 or lt.findn("pokój") >= 0 or lt.findn("postoj") >= 0 or lt.findn("drzwi") >= 0, "tost przy zamkniętym pokoju: " + lt)
	await shot("pokoj_zamkniety")
	# dłuższy postój: pokój otwarty, ikonka pulsuje
	var n := 11
	for k in range(2, 80):
		if Cond.is_worker_station(k):
			n = k
			break
	r.station = n
	r.phase = "stop"
	r.stopLeft = 60.0
	Bus.v2_event.emit("worker_stop", {"on": true, "text": ""})
	await _wait(0.6)
	check(Cond.worker_stop() and Cond.room_open(), "dłuższy postój otwiera pokój (przystanek %d)" % n)
	check(hud._room_btn.modulate.a > 0.6, "ikonka pokoju wyraźna na postoju")
	await shot("dluzszy_postoj")
	# listy autorki: wygląd świata losowany przy każdej wizycie; drzwi na peronie, pogoda, to, co lata, oczy nad czarnym przystankiem
	var lk := Cond.world_look("stop")
	check(lk.has("colors") and (lk.doors as Array).size() >= 2, "wygląd świata: kolory i drzwi na peronie")
	lk.colors = "czerwien_niebieski"
	lk.sky = "deszcz"
	lk.air = "ptaki"
	lk.moonShape = "sierp"
	r.v2.look = lk
	Game.calc()
	await _wait(0.8)
	await shot("swiat_deszcz_drzwi")
	lk = lk.duplicate(true)
	lk.colors = "czern_bez_roz"
	lk.sky = "snieg"
	lk.air = "nietoperze"
	lk.black = true
	r.v2.look = lk
	Game.calc()
	await _wait(0.8)
	await shot("swiat_czarny_oczy")
	Cond.go("pokoj")
	await _wait(0.3)
	check(Cond.location() == "pokoj", "na postoju można wejść do pokoju")
	await shot("pokoj_na_postoju")
	# kartka w wagonie
	Cond.go("wagon")
	Cond.set_wagon(0)
	if Cond.notes_left():
		var before: int = Cond.notes().size()
		var pid: int = Cond.spawn_pickup("wagon")
		await _wait(0.3)
		var seen := false
		for pk in Game.view().v2.get("pickups", []):
			if int(pk.id) == pid:
				seen = true
		check(seen, "kartka w wagonie w view.v2.pickups")
		await shot("kartka_w_wagonie")
		check(Cond.collect_pickup(pid), "klik w kartkę w wagonie")
		check(hud.note_open(), "nakładka kartki z wagonu")
		await _read_note(hud, "kartka_wagon")
		check(Cond.notes().size() == before + 1, "kartka z wagonu wśród znalezionych")
	else:
		print("V2TOUR: brak nieznalezionych kartek w story (conductorNotes)")
	# kartka za oknem
	r.phase = "travel"
	r.t = 1.0
	r.legDur = 400.0
	if Cond.notes_left():
		var before2: int = Cond.notes().size()
		r.x.window.open = true
		Ext._spawn_flyer("note")
		var fid = r.x.flyers[r.x.flyers.size() - 1].id
		await _wait(0.3)
		await shot("kartka_za_oknem")
		Ext.click_flyer(fid, null, null)
		check(hud.note_open(), "nakładka kartki złapanej za oknem")
		await _read_note(hud, "kartka_okno")
		check(Cond.notes().size() == before2 + 1, "kartka zza okna wśród znalezionych")
		r.x.window.open = false
	# sekcja kartek
	hud.open("notes")
	await _wait(0.3)
	await shot("kartki_poprzednich")
	hud.close()
	Bus.v2_event.emit("worker_stop", {"on": false, "text": ""})
	await _wait(0.2)


# ---------------------------------------------------------------- naukowiec (Prompt 1)

func _scientist_tour(hud) -> void:
	var r = Game.run
	r.phase = "travel"
	Cond.set_wagon(0)
	Game.meta.v2.erase("found")
	Cond._ensure_meta()
	if Game.meta.v2.has("found"):
		Game.meta.v2.found.erase("scientist")
	# Warsztat: Ładunek ukryty, dopóki gracz nie zna karteczki
	host.set_tab("work")
	await _wait(0.2)
	check(not Cond.part_visible("klucz"), "Ładunek ukryty przed karteczką")
	check(_btn(host, "Ładunek") == null and not _has_text(host, "Ładunek egzotyczny"), "Ładunku nie widać w Warsztacie")
	# naukowiec wsiada do wagonu gracza
	for p in r.passengers:
		p.ticket = false
	r.v2.punching = []
	Cond._sci_board()
	var sci := {}
	for p in r.passengers:
		if bool(p.get("scientist", false)):
			sci = p
	check(not sci.is_empty() and sci.get("ticket", false), "naukowiec w wagonie z biletem")
	host.set_tab("wagon")
	await _wait(0.6)
	await shot("naukowiec_w_wagonie")
	# chwyt
	r.v2.sci.stage = "grab"
	r.v2.sci.t = 1.9
	await _wait(0.25)
	check(hud.scene_ov.visible and hud.scene_ov.stage == "grab", "scena chwytu widoczna")
	check(String(hud.scene_ov._quote.text).find("Tylko w tobie jest nadzieja.") >= 0, "cytat naukowca")
	await shot("naukowiec_chwyt")
	r.v2.sci.t = 0.3
	await _wait(0.2)
	await shot("naukowiec_chwyt_poczatek")
	# zgaszone światła
	r.v2.sci.stage = "dark"
	r.v2.sci.t = 0.4
	await _wait(0.2)
	check(hud.scene_ov.stage == "dark", "zgaszone światła")
	await shot("naukowiec_ciemnosc")
	# światła wracają, naukowca nie ma, gracz kasuje resztę biletów
	Cond._sci_vanish()
	await _wait(0.05)
	await shot("naukowiec_mignięcie")
	await _wait(0.5)
	check(not hud.scene_ov.visible, "scena schowana po powrocie świateł")
	var left := 0
	for p in r.passengers:
		if bool(p.get("scientist", false)):
			left += 1
	check(left == 0, "naukowca nie ma")
	Cond._tick_sci()
	await _wait(0.3)
	# Prompt 22: sama karteczka, bez okienka z kieszenią i bez tytułu
	check(hud.note_open() and hud.note_step() == "front", "karteczka: od razu przód")
	check(_btn(host._overlay, "Wyjmij kartkę") == null, "bez przycisku Wyjmij kartkę")
	await shot("karteczka_przod")
	var flip := _btn(host._overlay, "Odwróć")
	check(flip != null, "przycisk Odwróć")
	if flip != null:
		flip.emit_signal("pressed")
		await _wait(0.35)
	check(hud.note_step() == "back", "karteczka: tył")
	check(_has_text(host._overlay, "Szukaj więcej notek."), "tył: Szukaj więcej notek.")
	await shot("karteczka_tyl")
	var cl := _btn(host._overlay, "Zamknij")
	if cl != null:
		cl.emit_signal("pressed")
		await _wait(0.2)
	check(not hud.note_open(), "karteczka zamknięta")
	# kartki z kieszeni pokazują znalezioną notatkę, Warsztat pokazuje Ładunek
	hud.open("notes")
	await _wait(0.3)
	check(_has_text(host._overlay, "Szukaj więcej notek."), "znaleziona karteczka w kartkach")
	await shot("kartki_z_notatka")
	hud.close()
	# odpowiedź autorki: Ładunku nie ma w Warsztacie; skrawek daje się naukowcowi, który jest sojusznikiem
	check(not Cond.part_visible("klucz") and Cond.end_active(), "po skrawku koniec gry, Ładunku nie ma w Warsztacie")
	Game.meta.v2.journalOpen = true
	Game.meta.v2.found["kn_pax"] = true
	var ns: Dictionary = {}
	for p in r.passengers:
		if int(p.get("wagon", 0)) == Cond.wagon() and not Cond.is_traveler(p) and not bool(p.get("bear", false)) and p.get("need") == null:
			ns = p
			break
	ns.job = "uczony"
	ns.chat = false
	Cond.pax_note_add(ns.id)
	Game.meta.v2.allyPw = true
	Game.meta.v2.allyOpen = true
	Cond.ally_add(ns.id, "Gdzie jest kreda?", "W kieszeni płaszcza.")
	ns.allyLeg = int(r.stats.stations)
	# rozmowa ze zrzutami jest w wycieczce --main (tu nie ma okienka rozmowy)
	check(_opt_has(Cond.speak(ns.id), "end_scrap"), "skrawek do pokazania naukowcowi-sojusznikowi")
	var sr: Dictionary = Cond.dialog_choose(ns.id, "end_scrap")
	check(String(sr.get("text", "")).find("nie ma tu paru ważnych informacji") >= 0, "naukowiec: brakuje ważnych informacji")
	ns.allyLeg = -1
	var ar: Dictionary = Cond.dialog_choose(ns.id, "ally_ask")
	check(String(ar.get("text", "")).find("nawijarce") >= 0, "naukowiec mówi, co zebrać, i wyjaśnia nawijarkę")
	hud.open_journal("sojusznicy")
	await _wait(0.3)
	check(_has_text(host._overlay, "Do zebrania") and _has_text(host._overlay, "Cewki"), "dziennik: do zebrania")
	await shot("dziennik_do_zebrania")
	hud.close()
	# Warsztat z nawijarką, zadrapania i ból głowy (efekty ekranu) są w wycieczce --main
	check(Cond.end_learned("nawijarka") and Cond.end_learned("cewki"), "po opisie naukowca nawijarka i cewki znane")


func _find_part(root: Node, txt: String) -> Control:
	for c in root.get_children():
		if (c is Label or c is Button) and String(c.text).find(txt) >= 0 and c.is_visible_in_tree():
			return c
		var f := _find_part(c, txt)
		if f != null:
			return f
	return null


func _scroll_to(c: Control) -> void:
	if c == null:
		return
	var n: Node = c.get_parent()
	while n != null and not (n is ScrollContainer):
		n = n.get_parent()
	if n != null:
		(n as ScrollContainer).ensure_control_visible(c)
		(n as ScrollContainer).scroll_vertical += 260


func _opt_has(d: Dictionary, id: String) -> bool:
	for o in d.get("options", []):
		if String(o.get("id", "")) == id:
			return true
	return false


func _find_text(root: Node, txt: String) -> Control:
	for c in root.get_children():
		if (c is Label or c is Button) and String(c.text) == txt and c.is_visible_in_tree():
			return c
		var f := _find_text(c, txt)
		if f != null:
			return f
	return null


func _has_label(root: Node, txt: String) -> bool:
	for c in root.get_children():
		if (c is Label or c is Button) and String(c.text).strip_edges() == txt and c.is_visible_in_tree():
			return true
		if _has_label(c, txt):
			return true
	return false


func _has_text(root: Node, txt: String) -> bool:
	for c in root.get_children():
		if (c is Label or c is Button) and String(c.text).find(txt) >= 0 and c.is_visible_in_tree():
			return true
		if _has_text(c, txt):
			return true
	return false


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
	Bus.v2_event.emit("journal", {"world": "", "frags": 1, "total": 5})
	main.set_tab("work")
	await _wait(0.4)
	await shot("main_warsztat_tost")
	# autorka (25 grudnia): banknot sam się nie pokazuje; leży na podłodze wagonu, gracz musi go kliknąć (prawdziwy klik
	# w main), po podniesieniu bez okienka i bez napisu, trafia do kolekcji
	var auto_on := _calm(main)
	main.set_tab("wagon")
	await _wait(0.3)
	var tv = main.stage.get("train")
	# najwyżej jeden banknot leży naraz: ten, który mógł się położyć sam w trakcie wycieczki, sprzątamy
	for p in (Game.run.v2.pickups as Array).duplicate():
		if String(p.get("kind", "")) == "banknote":
			Game.run.v2.pickups.erase(p)
	var bn_before := Cond.banknote_count()
	var bn_pid := Cond.spawn_banknote("wagon")
	await _wait(0.3)
	var bn_seen := {}
	for pk in Game.view().v2.get("pickups", []):
		if int(pk.id) == bn_pid:
			bn_seen = pk
	check(bn_pid > 0 and not bn_seen.is_empty(), "main: banknot leży na podłodze wagonu")
	await shot("main_banknot_na_podlodze")
	if tv != null and not bn_seen.is_empty():
		var bq: Vector2 = tv._pickup_pos(bn_seen, false)
		var bhit: Dictionary = tv.pick(bq - Vector2(0, 4))
		check(String(bhit.get("type", "")) == "pickup" and int(bhit.get("id", -1)) == bn_pid, "main: banknot da się kliknąć (%s)" % str(bhit))
		var tk = main.get("_ticker")
		var tk_n: int = tk.get_child_count() if tk != null else 0
		var tk_last := String(tk.get_child(tk_n - 1).text) if tk_n > 0 else ""
		# autoklik w tej chwili nie kasuje (jego napis w pasku nie ma nic wspólnego z banknotem)
		var bn_auto: bool = bool(Game.run.v2.auto.on)
		Game.run.v2.auto.on = false
		Game.run.v2.punching = []
		main._on_stage_clicked(bhit, Vector2(300, 400))
		await _wait(0.1)
		Game.run.v2.auto.on = bn_auto
		check(Cond.banknote_count() == bn_before + 1, "main: kliknięty banknot w kolekcji")
		var tk_n2: int = tk.get_child_count() if tk != null else 0
		var tk_last2 := String(tk.get_child(tk_n2 - 1).text) if tk_n2 > 0 else ""
		check(tk_n2 == tk_n and tk_last2 == tk_last and not main._dialog.visible and hud.find_child("BanknoteFind", true, false) == null,
			"main: po podniesieniu banknotu bez okienka i bez napisu (%s)" % tk_last2)
		await shot("main_banknot_podniesiony")
	Game.run.v2.auto.on = auto_on
	main.set_tab("work")
	await _wait(0.3)
	# odpowiedź autorki: sojusznicy później i bez spoilerów; zanim są, w Warsztacie nie ma sekcji
	# „Pociąg” ani „Laboratorium”, a w Apteczce nie ma przycisku Laboratorium
	if not Cond.ally_open():
		check(not _has_label(main, "Pociąg") and not _has_label(main, "Laboratorium") and not _has_text(main, "sojusznik"), "main: przed sojusznikami Warsztat bez sekcji Pociąg i Laboratorium")
		await _wait(0.3)
		await shot("warsztat_przed_sojusznikami")
		main._hud_open("cabinet")
		await _wait(0.3)
		check(main._overlay.visible and _has_label(main._overlay, "Lustro") and not _has_label(main._overlay, "Laboratorium") and not _has_text(main._overlay, "laboratorium"), "main: przed sojusznikami Apteczka bez Laboratorium")
		hud.close()
		await _wait(0.2)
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
	# Prompt 6: zadrapanie i starsza pani z maścią (2. przystanek), kwiat na peronie
	main.set_tab("wagon")
	main.hide_overlay()
	Game.run.phase = "travel"
	Cond._lady_scratch()
	await _wait(0.3)
	var lady_pid := int(Game.run.v2.lady.pid)
	check(lady_pid > 0 and Cond.scratched(), "zadrapanie i starsza pani w wagonie")
	Game.run.v2.lady.t = 999.0
	await _wait(6.0)
	var lcr = main.stage.train.crowd
	check(lcr.map.has(lady_pid) and lcr.map[lady_pid].lady == "use", "starsza pani siedzi i smaruje ręce")
	# podpowiedź: łuski suchej skóry na początku, kwiat nad głową w połowie
	Game.run.v2.lady.t = float(Cond._rule(["flower", "useT"], 6.0)) * 0.8
	await _wait(0.15)
	await shot("starsza_pani_sucha_skora")
	Game.run.v2.lady.t = float(Cond._rule(["flower", "useT"], 6.0)) * 0.45
	await _wait(0.15)
	await shot("starsza_pani_masc")
	Game.run.v2.lady.t = 0.0
	await _wait(1.0)
	check(String(Game.run.v2.lady.stage) == "nap", "starsza pani drzemie")
	check(lcr.bags.has(lady_pid) and bool(lcr.bags[lady_pid].open) and lcr.map[lady_pid].act == "doze", "torebka otwarta na kolanach drzemiącej pani")
	await shot("starsza_pani_drzemka")
	check(Cond.lady_steal(), "kradzież maści z torebki")
	await _wait(0.3)
	check(int(Game.run.v2.meds.get("masc_kwiat", 0)) >= 1 and Cond.flower_known(), "maść z kwiatem w apteczce")
	# autorka, 18 grudnia: sąsiedzi odwracają wzrok, pani po przebudzeniu szuka w torebce
	var nav := 0
	for nid in lcr.map:
		if lcr.map[nid].avert:
			nav += 1
	check(nav > 0 or lcr.map.size() < 3, "sąsiedzi pani odwracają wzrok po kradzieży")
	var wh: Dictionary = Cond.talk_now()
	check(wh.is_empty() or String(wh.text) in ["Widziałaś?", "Widziałeś?"], "szept sąsiadów po kradzieży")
	await shot("starsza_pani_sasiedzi")
	Game.run.v2.lady.t = 0.0
	await _wait(0.5)
	check(String(Game.run.v2.lady.stage) == "search" and lcr.map[lady_pid].lady == "search", "pani szuka maści w torebce")
	await shot("starsza_pani_szuka")
	# autorka (18 grudnia): omeny widać delikatnie na szybach (szron, mgła, pęknięcie), bez nazwy
	var om_keep := String(Game.run.omenId)
	for oid in ["zima", "mgla", "peknienie"]:
		Game.run.omenId = oid
		await _wait(0.4)
		check(Cond.life0() or String(Game.view().get("omen", "")) == oid, "omen %s w widoku" % oid)
		await shot("omen_" + oid)
	Game.run.omenId = om_keep
	# autorka, 18 grudnia: senność bez liczb: powieki opadają, sen to ciemność
	var sps: Dictionary = Cond._ps()
	sps.lids = float(Cond._rule(["sleep", "lidsTime"], 1.3)) * 0.5
	sps.lidsT = 99.0
	await _wait(0.05)
	await shot("sennosc_powieki")
	sps.lids = 0.0
	# autorka, 19 grudnia: serum to zastrzyk (sekundowa animacja), potem sen
	sps.needle = 0.45
	await _wait(0.05)
	check(float(Cond.pstate().get("needle", 0.0)) > 0.3, "serum: animacja zastrzyku")
	await shot("serum_zastrzyk")
	sps.needle = 0.0
	Game.run.v2.sleep = {"left": 3, "serum": false, "forced": false, "n": 0}
	await _wait(0.3)
	check(not Cond.can_act() and float(Cond.pstate().get("dark", 0.0)) > 0.5, "sen: ciemność i bez klikania")
	await shot("sen")
	Game.run.v2.sleep = {}
	await _wait(0.2)
	# autorka (18 grudnia): ciekawostki — zdjęcie (przód, „Odwróć”: podpis i data) i notatka
	main.ov.show_curio({"id": "c_z2", "form": "zdjecie", "title": "", "text": "Zdjęcie tył.", "date": "13.07.1589"})
	await _wait(0.4)
	await shot("ciekawostka_zdjecie")
	check(_has_text(main, "Odwróć"), "zdjęcie z przyciskiem Odwróć")
	main.hide_overlay()
	var cn: Array = (Data.story.curios.list as Array).filter(func(x): return String(x.id) == "c_z2")
	main.ov.show_curio({"id": "c_z2", "form": "zdjecie", "title": "", "text": String(cn[0].back), "date": String(cn[0].date)})
	await _wait(0.3)
	for b in main.find_children("*", "Button", true, false):
		if (b as Button).text == "Odwróć" and b.is_visible_in_tree():
			(b as Button).pressed.emit()
			break
	await _wait(0.3)
	await shot("ciekawostka_zdjecie_tyl")
	check(_has_text(main, "13.07.1589"), "tył zdjęcia z datą")
	main.hide_overlay()
	# autorka (25 grudnia): zdjęcie pociągu bez dachu
	main.ov.show_curio({"id": "c_z7", "form": "zdjecie", "title": "", "text": "", "date": "", "art": "dach"})
	await _wait(0.4)
	check(not main.find_children("CurioArt", "TextureRect", true, false).is_empty(), "zdjęcie bez dachu ma rysunek")
	await shot("ciekawostka_dach")
	main.hide_overlay()
	var nn: Array = (Data.story.curios.list as Array).filter(func(x): return String(x.id) == "c_n2")
	main.ov.show_curio({"id": "c_n2", "form": "notatka", "title": "", "text": String(nn[0].text)})
	await _wait(0.4)
	await shot("ciekawostka_notatka")
	main.hide_overlay()
	# autorka, 18 grudnia: zdjęcie dziewczyny, która wygląda dokładnie jak kobieta z pierwszego testu
	var fw_look: Dictionary = (Game.run.passengers[0].look as Dictionary).duplicate(true)
	fw_look.gender = "f"
	main.ov.show_curio({"id": "c_ft", "form": "zdjecie", "title": "", "text": "", "date": "", "face": fw_look})
	await _wait(0.4)
	await shot("ciekawostka_zdjecie_kobieta")
	main.hide_overlay()
	Game.run.phase = "stop"
	var fid: int = Cond.spawn_flower()
	await _wait(0.4)
	check(fid > 0, "kwiat na peronie")
	await shot("kwiat_na_peronie")
	var leaves0 := Ext.inv_count("lisc")
	check(Cond.collect_pickup(fid) and Ext.inv_count("lisc") > leaves0, "zerwany kwiat daje liście")
	main._hud_open("cabinet")
	await _wait(0.3)
	await shot("apteczka_masc_kwiat")
	# autorka (30 grudnia): bandaż i odkażacz razem opatrują zadrapania
	Cond.scratch_add(2)
	Cond._give("bandaz", 2)
	Cond._give("odkazacz", 1)
	main._hud_open("cabinet")
	await _wait(0.4)
	await shot("apteczka_opatrunek")
	check(_has_text(main, "Bandaż i odkażacz") and Cond.dress_ok(), "opatrunek w apteczce")
	Cond._take_n("odkazacz", 1)
	Cond.scratch_add(-2)
	# brudny bandaż: „Zmień” w apteczce i obrazek przy lewym brzegu; po pomyłce w oskarżeniu wagon patrzy krzywo, potem odwraca wzrok
	Cond._v().band = {"s": int(Game.run.stats.stations) - 3, "changed": false}
	main._hud_open("cabinet")
	await _wait(0.4)
	await shot("apteczka_brudny_bandaz")
	check(_has_text(main, "bandaż do zmiany") and Cond.dress_ok(), "brudny bandaż w apteczce")
	Cond._take_n("bandaz", 2)
	main.hud.close()
	Cond._v().glare = 25.0
	Cond._v().glareW = Cond.wagon()
	await _wait(0.6)
	await shot("pomylka_krzywo")
	Cond._v().glare = 15.0
	await _wait(0.4)
	await shot("pomylka_wzrok")
	Cond._v().glare = 0.0
	Cond._v().erase("band")
	hud.close()
	Game.run.phase = "travel"
	Cond.go("toaleta")
	main.set_tab("body")
	await _wait(0.4)
	await shot("main_toaleta_cialo")
	Cond.set_wagon(0)
	main.set_tab("wagon")
	await _p16_tour(main)
	await _p7_tour(main)
	await _p8_tour(main)
	await _p9_tour(main)
	await _p10_tour(main)
	await _p11_tour(main)
	await _p13_tour(main)
	await _dark_ghost_tour(main)
	await _new_room_tour(main)


# ---------------------------------------------------------------- odpowiedzi autorki: ciemność w pociągu, duch drugi raz

func _new_room_tour(main) -> void:
	# nowe pomieszczenie za toaletą: puste, z bilardem, z rzeczami; montaż ręki w zakładce Ciało
	main.close_dialog()
	Game.run.v2.thinkQ = []
	var loops0 = Game.meta.loops
	Game.meta.loops = maxi(1, int(loops0))
	Game.meta.v2.newRoom = 0
	Cond.go("toaleta")
	await _wait(0.4)
	await shot("nowe_drzwi")
	Cond.door(1)
	await _wait(0.4)
	main.close_dialog()
	await shot("nowe_puste")
	Cond.door(-1)
	Cond.door(1)
	for q in [["reka", 0], ["bandaz", 4], ["noga", 2]]:
		Game.run.v2.pickups.append({"id": Game.next_uid(), "where": "nowe", "kind": "thing", "item": q[0], "spot": q[1]})
	await _wait(0.4)
	main.close_dialog()
	await shot("nowe_bilard")
	check(Cond.location() == "nowe" and Cond.new_room_pool() and Cond.pickups_here().size() == 3, "nowe pomieszczenie z bilardem")
	for q in Cond.pickups_here():
		Cond.collect_pickup(q.id)
	# zapiski i dwa zdjęcia pokoju
	Game.run.items.kartki = 3
	main._on_stage_clicked({"type": "table"}, Vector2(240, 190))
	await _wait(0.3)
	var ed = main._overlay.find_child("WishText", true, false)
	check(ed != null, "zapiski: kartka do pisania")
	if ed != null:
		ed.text = "potrzebuję igły"
	await shot("nowe_kartka")
	if ed != null:
		ed.text_submitted.emit(ed.text)
	await _wait(0.3)
	check(String(Cond.wish().get("item", "")) == "igla", "zapiski: kartka zostaje na bilardzie")
	Game.run.v2.pickups.append({"id": Game.next_uid(), "where": "nowe", "kind": "photo", "curio": "c_p1", "spot": 1})
	Game.run.x.prison = [{"id": 9921, "name": Game.run.passengers[0].name, "look": Game.run.passengers[0].look, "from": "", "asked": -1}]
	Game.run.train["wiezienie"] = {"level": 2, "broken": false}
	await _wait(0.4)
	await shot("nowe_kartka_lezy")
	for id in ["c_p1", "c_p2"]:
		main._on_v2_talk("curio", {"id": id, "form": "zdjecie", "title": "", "text": "", "date": "", "face": {}, "art": "lodowka1" if id == "c_p1" else "lodowka2"})
		await _wait(0.3)
		await shot("nowe_zdjecie_%s" % id)
		main.hide_overlay()
	Cond.door(1)
	await _wait(0.4)
	check(Cond.location() == "cela", "więzienie za nowym pomieszczeniem")
	main._on_stage_clicked({"type": "cell", "id": 9921}, Vector2(80, 100))
	await _wait(0.3)
	await shot("wiezienie")
	Game.run.x.prison = []
	Game.run.train.erase("wiezienie")
	Game.run.v2.erase("wish")
	Game.run.v2.pickups.clear()
	Cond.go("nowe")
	var arm0 = Game.run.body.lewa_reka
	Game.run.body.lewa_reka = "lost"
	main.set_tab("body")
	await _wait(0.4)
	main._scroll.scroll_vertical = 100000
	await _wait(0.2)
	await shot("nowe_reka_cialo")
	Game.run.body.lewa_reka = arm0
	main.set_tab("wagon")
	Cond.set_wagon(0)
	Game.meta.loops = loops0


func _dark_ghost_tour(main) -> void:
	main.close_dialog()
	var r = Game.run
	r.over = false
	r.phase = "travel"
	Cond.go("wagon")
	Cond.set_wagon(0)
	main.set_tab("wagon")
	await _wait(0.4)
	var n0: int = r.passengers.size()
	Cond.dark_start()
	await _wait(0.9)
	check(Cond.dark_on() and float(Game.view().blackout) > 0.8, "Ciemność: gaśnie światło w wagonie")
	await shot("ciemnosc_w_pociagu")
	await _wait(2.4)
	check(not Cond.dark_on() and r.passengers.size() < n0, "Ciemność: po ciemności brakuje kilku pasażerów (%d → %d)" % [n0, r.passengers.size()])
	await shot("ciemnosc_puste_miejsca")
	await _radio_sci_tour(main)


# ---------------------------------------------------------------- 11 grudnia: rozmowa z naukowcem, radio

func _radio_sci_tour(main) -> void:
	main.close_dialog()
	var r = Game.run
	r.over = false
	r.phase = "travel"
	r.eventId = null
	Cond.go("wagon")
	Cond.set_wagon(0)
	main.set_tab("wagon")
	var keep_every := float(Data.v2.dark.every)
	Data.v2.dark.every = 0.0
	# duch z poprzedniego kroku mówi jeszcze kilka sekund
	for i in 60:
		if not Cond.ghost2_on():
			break
		await _wait(0.25)
	await _wait(0.6)
	# radio na podłodze po ciemności
	r.loot.clear()
	Cond._radio_drop()
	await _wait(0.5)
	var rl: Array = r.loot.filter(func(l): return bool(l.get("radio", false)))
	check(rl.size() == 1, "Radio: leży na podłodze")
	# na zrzucie wyżej na podłodze, żeby pasek mówiącego go nie zasłonił
	if rl.size() == 1:
		rl[0].u = 0.42
		rl[0].v = 0.5
		await _wait(0.3)
	await shot("radio_na_podlodze")
	Game.click_loot(rl[0].id, 0, 0)
	await _wait(0.3)
	check(Cond.radio_has(), "Radio: podniesione")
	# szum przed ciemnością
	Cond._dark_store().darkWait = 15.0
	Data.v2.radio.voice = 0.0
	Cond._tick_radio(0.1)
	await _wait(0.5)
	check(main._radio_box.visible and _has_text(main, "Radio szumi"), "Radio: szumi, widać gałkę")
	await shot("radio_szumi")
	# głos w szumie
	Cond._v().radioVoice = String(Data.story.radio.voices[1])
	Cond._v().radioVoiceT = 5.0
	await _wait(0.4)
	check(_has_text(main, "tu pociąg"), "Radio: głos w szumie")
	await shot("radio_glos")
	Cond.radio_tune(float(Cond._v().radioT))
	await _wait(0.4)
	check(_has_text(main, "Czysty dźwięk"), "Radio: czysty dźwięk")
	await shot("radio_czysty_dzwiek")
	Cond._v().radioOn = false
	Cond._v().radioVoice = ""
	Cond._dark_store().erase("darkWait")
	Game.meta.v2.radio.voices = 1
	# naukowiec wsiada na przystanku i konduktor go zagaduje
	Game.meta.v2.allyOpen = true
	Game.meta.v2.erase("sciTalk")
	# naukowiec wsiada dopiero po 240 s życia i 3 przystankach od otwarcia sojuszników (przegląd 19 grudnia)
	r.time = maxf(float(r.time), 300.0)
	Cond._v().erase("allyOpenS")
	Cond.sci_talk_board()
	var sci: Dictionary = {}
	for p in r.passengers:
		if bool(p.get("sciTalk", false)) and not bool(p.get("sciDone", false)):
			sci = p
	check(not sci.is_empty(), "Naukowiec: wsiadł")
	await _wait(0.5)
	await shot("naukowiec_w_wagonie")
	# gapowicz z autokliku przerwałby rozmowę (zależnie od losowania); ten krok sam ustawia gapowicza niżej
	for q in r.passengers:
		if int(q.id) != int(sci.id):
			q.stow = null
	main._stow_wait.clear()
	main.open_dialog(int(sci.id))
	await _wait(0.5)
	check(main.dialog_open() and _has_text(main, "Zielona opaska"), "Naukowiec: konduktor zaczyna od opaski")
	await shot("naukowiec_rozmowa_1")
	var n := 2
	var mama := false
	for i in 20:
		if not main.dialog_open():
			break
		var d := Cond.speak(sci.id)
		var ops: Array = d.get("options", [])
		if ops.is_empty():
			break
		main._dialog_pick(String(ops[0].id))
		await _wait(0.4)
		if main.dialog_open():
			if _has_text(main, "mama i babcia"):
				mama = true
			await shot("naukowiec_rozmowa_%d" % n)
			n += 1
	check(mama, "Naukowiec: mama i babcia")
	await _wait(0.3)
	# (gapowicz z czerwonej diody, który czekał, może się teraz pokazać: liczy się, że rozmowa z naukowcem jest zamknięta)
	check(not (main.dialog_open() and main._dlg_pid == int(sci.id)) and bool(sci.get("sciDone", false)), "Naukowiec: po „Do widzenia.” rozmowa zamknięta")
	if main.dialog_open():
		main.close_dialog()
	await shot("naukowiec_mysl_pod_nosem")
	# opowieść o głosach naukowcowi-sojusznikowi
	Cond.allies().append({"pid": int(sci.id), "a": "", "b": "", "look": (sci.look as Dictionary).duplicate(true), "name": "", "bg": "black",
		"job": String(sci.job), "home": "", "age": 30})
	main.open_dialog(int(sci.id))
	await _wait(0.5)
	check(_btn(main._dialog, String(Data.story.radio.tell)) != null, "Radio: opcja opowiedzenia naukowcowi")
	# przegląd 20 grudnia: gapowicz (czerwona dioda) w trakcie rozmowy nie zastępuje jej, czeka na koniec
	var stw: Dictionary = {}
	for p in r.passengers:
		if int(p.id) != int(sci.id) and p.get("stow") == null and not bool(p.get("sciTalk", false)):
			stw = p
			break
	var stories: Array = Ext.stow_pool()
	if not stw.is_empty() and not stories.is_empty():
		stw.stow = stories[0].id
		Bus.v2_event.emit("stow", {"pid": int(stw.id)})
		await _wait(0.3)
		check(_btn(main._dialog, String(Data.story.radio.tell)) != null, "Gapowicz w trakcie rozmowy: rozmowa z naukowcem zostaje")
	await shot("radio_opowiedz_naukowcowi")
	main._dialog_pick("radio_tell")
	await _wait(0.5)
	check(Cond.radio_lvl() == 2, "Radio: naukowiec myśli, radio łapie czyściej")
	await shot("radio_naukowiec_mysli")
	main.close_dialog()
	if not stw.is_empty() and not stories.is_empty():
		await _wait(0.3)
		check(main.dialog_open() and _btn(main._dialog, "Wyrzuć") != null, "Gapowicz w trakcie rozmowy: po jej końcu jego rozmowa")
		await shot("gapowicz_po_rozmowie")
		stw.stow = null
		main.close_dialog()
	# część 10: kobieta z baru nie pamięta konduktora (myśl pod jej słowami)
	var keep_loops := int(Game.meta.loops)
	var keep_time := float(r.time)
	Game.meta.loops = 9
	r.time = maxf(keep_time, 400.0)
	Game.meta.v2.erase("barTalk")
	Cond.bar_talk_board()
	var bar: Dictionary = {}
	for p in r.passengers:
		if bool(p.get("barTalk", false)):
			bar = p
	check(not bar.is_empty(), "Bar: kobieta wsiadła")
	main.open_dialog(int(bar.id))
	await _wait(0.5)
	check(_has_text(main, "Pamięta mnie pani"), "Bar: konduktor zaczyna")
	main._dialog_pick(String(Cond.speak(bar.id).options[0].id))
	await _wait(0.4)
	main._dialog_pick(String(Cond.speak(bar.id).options[0].id))
	await _wait(0.4)
	check(_has_text(main, "Nie pamięta mnie?"), "Bar: myśl konduktora")
	await shot("bar_kobieta_mysl")
	main.close_dialog()
	# gwizd przy odjeździe (animacja, bez dźwięku)
	var wfx: Control = main.whistle()
	await _wait(0.45)
	check(is_instance_valid(wfx) and wfx.is_inside_tree(), "Gwizd: animacja przy odjeździe")
	await shot("gwizd_odjazd")
	Game.meta.loops = keep_loops
	r.time = keep_time
	Data.v2.radio.voice = 0.4
	Data.v2.dark.every = keep_every


# ---------------------------------------------------------------- Prompt 7: pasażerowie

func _p7_tour(main) -> void:
	var r = Game.run
	Game.meta.v2.found["kn_pax"] = true   # Prompt 16/17: notes pasażerów po kartce, która go otwiera
	check(Game.run.passengers.size() >= 30, "na starcie co najmniej 30 pasażerów (jest %d)" % r.passengers.size())
	check(int(Game.S.capacity) <= 200, "limit pociągu najwyżej 200")
	check(not String(r.passengers[0].name).contains(" ") or String(r.passengers[0].name).begins_with("Pasaż"), "pasażer bez imienia: %s" % r.passengers[0].name)
	# pierwszy wagon pełny (wszyscy siedzą, odpowiedź autorki), reszta w następnych
	Cond.set_wagon(0)
	var i := 0
	var per := Cond.seats_per_wagon()
	for p in r.passengers:
		p.wagon = i / per
		p.seat = i % per
		p.ticket = false
		p.need = null
		p.chat = false
		i += 1
	r.v2.punching = []
	r.phase = "travel"
	r.t = 0.0
	main.set_tab("wagon")
	main.clear_log()
	# tłum od razu na miejscach (bez wchodzenia przez drzwi), żeby zrzut pokazał pełny wagon
	var crowd = main.stage.train.crowd
	crowd.map.clear()
	crowd.first = true
	await _wait(0.5)
	await shot("p7_wagon_tlum")
	check(crowd.map.size() >= per - 2, "w wagonie widać tłum (%d osób)" % crowd.map.size())
	check(not _has_text(main._scroll, String(r.passengers[5].name)), "pasażerowie nie są wypisani w zakładce Wagon")
	# wykrzyknik: rozmowa z fachem i pochodzeniem, wpis do dziennika
	var p1: Dictionary = r.passengers[2]
	p1.chat = true
	await _wait(0.3)
	main.open_dialog(int(p1.id))
	await _wait(0.3)
	await shot("p7_rozmowa_info")
	# Prompt 26/28 i odpowiedź autorki: w rozmowie bez fachu; do dziennika tylko przyciskiem „Zapisz w notatniku”
	check(main.dialog_open() and _btn(main._dialog, "Zapisz w notatniku") != null, "rozmowa z przyciskiem Zapisz w notatniku")
	var nb := _btn(main._dialog, "Zapisz w notatniku")
	if nb != null:
		nb.emit_signal("pressed")
	main.close_dialog()
	check(r.v2.get("paxLog", {}).has(str(int(p1.id))), "wpis w dzienniku po przycisku")
	# kłamca w prośbie: oddane przepada, a gra nie mówi, że to kłamca (autorka, 30 grudnia)
	var p2: Dictionary = r.passengers[3]
	p2.need = {"item": "pieniadze", "n": 5, "t": 40.0, "lie": true}
	r.items.pieniadze = 100.0
	main.open_dialog(int(p2.id))
	await _wait(0.2)
	main._dialog_pick("give")
	await _wait(0.2)
	main.close_dialog()
	check(not bool(p2.get("marks", {}).get("liar", false)) and p2.need == null, "kłamca dostał rzecz, bez znaku w notesie")
	Cond.pax_mark(int(p1.id), "traitor")
	main.hud.open_journal("pasazerowie")
	await _wait(0.5)
	var sec := _find_text(main._overlay, "Pasażerowie")
	check(sec != null, "dziennik ma kategorię Pasażerowie")
	await shot("p7_dziennik_pasazerowie")
	# odpowiedź autorki: sojusznicy później (na chwilę gra bez nich, żeby pokazać wpis sprzed nich)
	var m2: Dictionary = Game.meta.v2
	var keep_open := bool(m2.get("allyOpen", false))
	var keep_pw := bool(m2.get("allyPw", false))
	var keep_learn: Dictionary = (m2.get("learned", {}) as Dictionary).duplicate()
	var keep_al: Array = Cond.allies().duplicate()
	var keep_def: Dictionary = (r.x.deficits as Dictionary).duplicate(true)
	m2.erase("allyOpen")
	m2.erase("allyPw")
	m2.learned = {}
	Cond.allies().clear()
	r.x.deficits.clear()
	main.hud.close()
	main.hud.open_journal("pasazerowie")
	await _wait(0.4)
	check(not Cond.ally_open() and main._overlay.find_child("AllyMake", true, false) == null, "dziennik: przed sojusznikami nie ma przycisku Sojusznik")
	await shot("dziennik_przed_sojusznikami")
	# demon zabrał rękę: trzeba zbudować nową, a konduktor tego nie umie — są sojusznicy
	Ext.on_body_taken("lewa_reka")
	main.hud.close()
	main.hud.open_journal("pasazerowie")
	await _wait(0.4)
	check(Cond.ally_open() and main._overlay.find_child("AllyMake", true, false) != null, "dziennik: po zabraniu ręki jest przycisk Sojusznik")
	await shot("sojusznicy_otwarci")
	main.hud.close()
	main._hud_open("cabinet")
	await _wait(0.3)
	check(_has_label(main._overlay, "Laboratorium"), "po otwarciu sojuszników Apteczka ma Laboratorium")
	main.hud.close()
	main.hud.open_journal("pasazerowie")
	await _wait(0.3)
	r.x.deficits = keep_def
	m2.learned = keep_learn
	if keep_pw:
		m2.allyPw = true
	if keep_open:
		m2.allyOpen = true
	Cond.allies().append_array(keep_al)
	check(_has_text(main, "Wyrzuć z pociągu"), "w dzienniku można wyrzucić kłamcę albo zdrajcę")
	# odpowiedź autorki: bez zdjęcia postać z pytajnikiem; „Zrób zdjęcie” wkleja zdjęcie, pasażer jedzie dalej
	check(main._overlay.find_child("PaxNoPhoto", true, false) != null, "wpis bez zdjęcia: postać z pytajnikiem")
	check(main._overlay.find_child("AlbumTab", true, false) == null and not _has_text(main._overlay, "Album"), "Albumu nie ma")
	var cam0 := float(r.items.get("aparat", 0))
	var film0 := float(r.items.get("film", 0))
	r.items.aparat = 1.0
	r.items.film = 2.0
	main.hud.close()
	main.hud.open_journal("pasazerowie")
	await _wait(0.4)
	var pbtn: Node = main._overlay.find_child("PaxPhotoBtn", true, false)
	check(pbtn != null, "wpis ma przycisk Zrób zdjęcie")
	await shot("zdjecie_przed")
	if pbtn != null:
		pbtn.emit_signal("pressed")
	await _wait(0.4)
	check(r.passengers.has(p1) or r.passengers.has(p2), "po zdjęciu pasażer dalej jedzie")
	check(main._overlay.find_child("PaxPhoto", true, false) != null, "zdjęcie wklejone do wpisu")
	check(main._overlay.find_child("PaxNoPhoto", true, false) != null, "drugi wpis dalej z pytajnikiem")
	check(_has_text(main._overlay, "Znaki szczególne:"), "opis ze znakami szczególnymi")
	await shot("zdjecie_wklejone")
	r.items.aparat = cam0
	r.items.film = film0
	main.hud.close()
	# sojusznicy (odpowiedź autorki): hasło z listy albo własne, karta w dzienniku, sojusznik podchodzi z hasłem
	var pa: Dictionary = r.passengers[5]
	var pb: Dictionary = r.passengers[6]
	Cond.pax_note_add(int(pa.id))
	Cond.pax_note_add(int(pb.id))
	# odpowiedź autorki: zanim są hasła, sojusznik jest bez hasła; raz kłamca wygląda dokładnie jak on i zabija konduktora
	Game.meta.v2.erase("allyPw")
	check(Cond.ally_add(int(pa.id)) == "" and String(Cond.ally_of(int(pa.id)).get("a", "x")) == "", "main: sojusznik najpierw bez hasła")
	main.hud.open_journal("sojusznicy")
	await _wait(0.4)
	check(main._overlay.find_child("AllyPw", true, false) == null, "main: przed pomysłem z hasłami nie ma przycisku Hasło")
	await shot("sojusznik_bez_hasla")
	main.hud.close()
	var imp1: Dictionary = r.passengers[8]
	imp1.need = null
	imp1.liar = true
	Cond._impost(imp1, Cond.ally_of(int(pa.id)))
	imp1.impFirst = true
	r.v2.impFirst = int(imp1.id)
	main.open_dialog(int(imp1.id))
	await _wait(0.3)
	check(_has_text(main._dialog, Cond.speaker(pa)), "main: wygląda dokładnie jak sojusznik")
	await shot("pierwszy_podszywa_sie")
	var loops0 := int(Game.meta.loops)
	var echoes0 := int(Game.meta.echoes)
	var tot0 := int(Game.meta.totalEchoes)
	main._dialog_pick("talk")
	await _wait(0.5)
	check(bool(r.over) and Game.death != null and String(Game.death.reason) == "impost" and main.overlay_visible() and not main.dialog_open(), "main: kłamca zabija konduktora (ekran śmierci)")
	await shot("klamca_zabija")
	# dalej ten sam wagon, tak jak następne życie (konduktor myśli chwilę po starcie)
	main.hide_overlay()
	r.over = false
	Game.death = null
	Game.meta.loops = loops0
	Game.meta.echoes = echoes0
	Game.meta.totalEchoes = tot0
	Cond._tick_allies(0.0)
	Cond._tick_allies(float(Data.v2.allies.get("pwSayAfter", 3.5)) + 0.1)
	await _wait(0.4)
	check(Cond.ally_pw_open() and _has_text(main, "Muszę coś wymyślić"), "main: w następnym życiu konduktor wymyśla hasła")
	await shot("konduktor_wymysla_hasla")
	r.passengers.erase(imp1)
	main.hud.open_journal("sojusznicy")
	await _wait(0.4)
	var pwb = main._overlay.find_child("AllyPw", true, false)
	check(pwb != null, "main: dawny sojusznik czeka na hasło")
	await shot("sojusznik_czeka_na_haslo")
	if pwb != null:
		pwb.emit_signal("pressed")
		await _wait(0.4)
	main.hud.open_ally(int(pa.id))
	await _wait(0.4)
	await shot("sojusznik_haslo")
	var pair := _btn(main._overlay, "„Zjadłem kromkę.”")
	check(pair != null, "hasło do wyboru z listy (przykład autorki)")
	if pair != null:
		pair.emit_signal("pressed")
	await _wait(0.4)
	check(Cond.allies().size() == 1 and _has_text(main, "Sojusznicy"), "po wyborze hasła karta Sojusznicy w dzienniku")
	main.hud.open_ally(int(pb.id))
	await _wait(0.4)
	var ea = main._overlay.find_child("AllyA", true, false)
	var eb = main._overlay.find_child("AllyB", true, false)
	var sv = main._overlay.find_child("AllySave", true, false)
	check(ea != null and eb != null and sv != null and _btn(main._overlay, "„Zjadłem") == null, "własne hasło; zajęte znika z listy")
	if ea != null and eb != null and sv != null:
		ea.text = "Zjadłem kromkę."
		eb.text = "Coś innego."
		sv.emit_signal("pressed")
		await _wait(0.2)
		check(Cond.allies().size() == 1 and _has_text(main, "Takie hasło już jest."), "hasła się nie powtarzają")
		ea.text = "Pada deszcz."
		eb.text = "Mam parasol."
		sv.emit_signal("pressed")
		await _wait(0.4)
	check(Cond.allies().size() == 2, "drugi sojusznik z własnym hasłem")
	await shot("dziennik_sojusznicy")
	check(_has_text(main, "„Wolę z dżemem.”") and _has_text(main, "„Mam parasol.”"), "karta Sojusznicy pokazuje hasła")
	main.hud.close()
	pa.allyCall = true
	pa.chat = true
	pa.need = null
	main.open_dialog(int(pa.id))
	await _wait(0.3)
	await shot("sojusznik_podchodzi")
	check(_has_text(main, "Zjadłem kromkę.") and _btn(main._dialog, "Wolę z dżemem.") != null, "sojusznik mówi hasło, gracz wybiera odpowiedź")
	main.close_dialog()
	var fake: Dictionary = r.passengers[7]
	fake.liar = true
	fake.need = null
	fake.chat = true
	fake.impost = int(pa.id)
	fake.look = (pa.look as Dictionary).duplicate(true)
	main.open_dialog(int(fake.id))
	await _wait(0.2)
	main._dialog_pick("ally_ask")
	await _wait(0.3)
	await shot("podszywa_sie")
	check(_btn(main._dialog, "Zostaw") != null and _btn(main._dialog, "Wywal") != null, "podobny bez hasła: Zostaw albo Wywal")
	main.close_dialog()
	# zwierzę z czujnością daje szansę, że podszywający się zdradzi się (tu szansa 100%, żeby był zrzut)
	var tmp_pet := r.pet == null
	if tmp_pet:
		r.pet = Game.make_pet("dog")
	if r.pet != null:
		var keep_sk = (r.pet.get("sk", {}) as Dictionary).duplicate() if typeof(r.pet.get("sk")) == TYPE_DICTIONARY else {}
		var keep_sn: Array = Data.v2.allies.petSniff
		Data.v2.allies.petSniff = [1.0, 1.0, 1.0, 1.0]
		r.pet.sk = {"watch": 2, "hunt": 0, "collect": 0}
		fake.allyFake = false
		fake.erase("sniffLeg")
		fake.chat = true
		main.open_dialog(int(fake.id))
		await _wait(0.3)
		check(_has_text(main._dialog, "warczy") and _btn(main._dialog, "Wywal") != null, "main: zwierzę warczy na podszywającego się")
		await shot("zwierze_warczy")
		main.close_dialog()
		Data.v2.allies.petSniff = keep_sn
		r.pet.sk = keep_sk
		if tmp_pet:
			r.pet = null
	else:
		print("V2TOUR_NOTE brak zwierzęcia, bez zrzutu warczenia")
	# zakończenie: skrawek dla sojusznika naukowca i co zebrać (stan przywracany po zrzutach)
	var had_sci: bool = Game.meta.v2.found.has("scientist")
	var old_endg = Game.meta.v2.get("endg")
	var old_job: String = String(pa.get("job", ""))
	var old_mk: Dictionary = (Game.meta.v2.get("mKnown", {}) as Dictionary).duplicate() if typeof(Game.meta.v2.get("mKnown")) == TYPE_DICTIONARY else {}
	Game.meta.v2.found["scientist"] = true
	Game.meta.v2.endg = {"given": false, "step": 0, "said": -1, "done": false, "learned": {}}
	pa.job = "uczony"
	pa.allyCall = false
	pa.allyLeg = int(r.stats.stations)
	main.open_dialog(int(pa.id))
	await _wait(0.3)
	check(_btn(main._dialog, "Pokaż skrawek") != null, "main: skrawek do pokazania naukowcowi-sojusznikowi")
	await shot("skrawek_naukowcowi")
	main._dialog_pick("end_scrap")
	await _wait(0.3)
	check(_has_text(main._dialog, "nie ma tu paru ważnych informacji"), "main: naukowiec o wybuchu")
	await shot("naukowiec_o_wybuchu")
	main.close_dialog()
	main._hold = 0.0
	# autorka: duch mówi swoje zdanie po tym, jak konduktor dowie się o maszynie do wybuchu (tu, a nie gdzie indziej)
	await _wait(1.2)
	check(Cond.ghost2_on() and bool(Game.view().v2.ghostClear) and _has_text(main, "Farmazony"), "Duch: drugi raz, wyraźniejszy, zaraz po skrawku u naukowca")
	await shot("duch_drugi_raz")
	for _g in 60:
		if not Cond.ghost2_on():
			break
		await _wait(0.25)
	await _wait(0.6)
	pa.allyLeg = -1
	main.open_dialog(int(pa.id))
	await _wait(0.2)
	main._dialog_pick("ally_ask")
	await _wait(0.3)
	check(_has_text(main._dialog, "nawijarce"), "main: naukowiec mówi, co zebrać")
	await shot("naukowiec_co_zebrac")
	main.close_dialog()
	main._hold = 0.0
	main.set_tab("work")
	await _wait(0.4)
	check(_has_text(main, "Nawijarka"), "main: Warsztat pokazuje nawijarkę po opisie naukowca")
	_scroll_to(_find_part(main, "Nawijarka"))
	await _wait(0.3)
	await shot("warsztat_nawijarka")
	main.set_tab("wagon")
	await _wait(0.2)
	Cond.end_attack("scratch")
	await _wait(0.3)
	await shot("koniec_zadrapanie")
	Cond.end_attack("headache")
	await _wait(2.5)
	check(float(Cond.pstate().blurPx) > 6.0, "main: ból głowy rozmywa mocniej")
	await shot("koniec_bol_glowy")
	var ps0: Dictionary = Cond._ps()
	ps0.scratch = 0.0
	ps0.blur = -1.0
	ps0.blurBig = false
	pa.job = old_job
	pa.allyLeg = -1
	if not had_sci:
		Game.meta.v2.found.erase("scientist")
	if old_endg == null:
		Game.meta.v2.erase("endg")
	else:
		Game.meta.v2.endg = old_endg
	if typeof(Game.meta.v2.get("mKnown")) == TYPE_DICTIONARY:
		for mid in ["nawijarka", "szlifierka", "tokarka", "wielokrazek"]:
			if not old_mk.has(mid):
				Game.meta.v2.mKnown.erase(mid)
	var n0: int = r.passengers.size()
	check(not Cond.throw_off(int(r.passengers[10].id)).size() > 0, "nie da się wyrzucić kogoś bez oznaczenia")
	Cond.pax_mark(int(p2.id), "liar")
	check(not Cond.throw_off(int(p2.id)).is_empty() and r.passengers.size() == n0 - 1, "wyrzucenie kogoś zaznaczonego w notesie")
	# dioda kasownika
	main.set_tab("wagon")
	var p3: Dictionary = r.passengers[4]
	p3.ticket = true
	p3.gapa = false
	p3.boardS = int(r.stats.stations) - 3
	p3.toWork = false   # Prompt 32: wraca z pracy do domu
	r.v2.auto.on = false
	r.v2.punching = []
	check(Cond.punch_start(int(p3.id)), "kasowanie biletu z żółtą diodą (%s)" % _why(p3))
	for e in r.v2.punching:
		if int(e.pid) == int(p3.id):
			e.t = float(e.dur) * 0.5
	await _wait(0.05)
	await shot("p7_dioda_kasownika")
	r.v2.auto.on = true
	Ext.punch(int(p3.id), null, null)
	r.v2.punching = []
	check(Cond.led_state() == "yellow", "żółta dioda: wraca z pracy do domu")
	# gapowicz przygarnięty bez mięsa: demon zabiera czas
	var p4: Dictionary = r.passengers[6]
	var stories: Array = Ext._lines(["stowaways"])
	p4.stow = stories[0].id
	r.items.mieso = 0.0
	var res: Dictionary = Ext.judge(int(p4.id), true)
	check(String(res.get("deal", "")) != "" and Cond.collect_blocked(), "gapowicz bez mięsa: demon zabiera czas na zbieranie")
	main.refresh_panel(true)
	await _wait(0.3)
	await shot("p7_demon_zabral_czas")
	r.v2.noCollect = 0.0
	# mężczyzna w niedźwiedzim polarze i zegarek
	Game.meta.v2.paxTrade = false
	Game.meta.v2.watch = false
	# (sam przystanek 17 sprawdza v2_selftest; tu tylko scena, w jeździe i w jasnym wagonie)
	r.t = 0.0
	Cond._bear_arrive()
	var bpid := int(r.v2.get("bearPid", 0))
	var bear := Ext._passenger(bpid)
	check(not bear.is_empty(), "mężczyzna w polarze wsiada")
	# mniej ludzi w wagonie, a on stoi w pierwszym rzędzie, żeby było widać błysk i „?”
	for q in r.passengers:
		if int(q.get("seat", 0)) >= 22 and int(q.id) != bpid:
			q.wagon = 1
	bear.wagon = Cond.wagon()
	bear.seat = 25
	var crowd2 = main.stage.train.crowd
	crowd2.map.clear()
	crowd2.first = true
	await _wait(0.5)
	await shot("p7_niedzwiedz_zegarek")
	main.open_dialog(bpid)
	await _wait(0.3)
	await shot("p7_niedzwiedz_1")
	main._dialog_pick("bear_ask")
	await _wait(0.3)
	await shot("p7_niedzwiedz_2")
	main._dialog_pick("bear_what")
	await _wait(0.3)
	await shot("p7_niedzwiedz_3")
	check(_has_text(main, "czasu"), "mężczyzna chce czasu")
	main._dialog_pick("bear_ok")
	await _wait(0.3)
	await shot("p7_zegarek_tyka")
	main.close_dialog()
	check(Cond.trade_unlocked() and bool(Game.meta.v2.watch), "handel odblokowany, zegarek tyka")
	# handel: głodny pasażer, kanapka od łowcy
	var p5: Dictionary = r.passengers[8]
	p5.need = {"kind": "food", "item": "mieso", "n": 20, "t": 45.0}
	p5.needLine = "Zjadłbym coś, konduktorze. Zapłacę."
	r.items.mieso = 60.0
	Ext._inv_add("kanapka", 1.0)
	main.open_dialog(int(p5.id))
	await _wait(0.3)
	await shot("p7_handel_jedzenie")
	var cash0 := float(r.items.pieniadze)
	main._dialog_pick("sell_sandwich")
	await _wait(0.2)
	main.close_dialog()
	check(float(r.items.pieniadze) > cash0 and p5.need == null, "kanapka sprzedana")
	# danina: lista z filtrami, gwiazdki przydatnych, nic nie jest wybrane za gracza
	r.phase = "demon"
	r.demon = {"stage": "tribute", "need": 6, "hunger": 1.0, "meat": {"accepted": true, "per": 40}, "traitors": [], "line": "", "mode": "tribute", "dice": [3, 3], "sum": 6}
	main.show_demon()
	main.demon.on_changed(r.demon)
	await _wait(0.5)
	check(main.demon.tribute_sel.is_empty(), "demon nie wybiera za gracza")
	check(not _has_text(main.demon, "Wybierz za mnie"), "brak przycisku „Wybierz za mnie”")
	await shot("p7_danina_filtry")
	main.demon.tribute_filter.useful = 2
	main.demon.render()
	await _wait(0.3)
	await shot("p7_danina_bez_przydatnych")
	main.hide_demon()
	r.demon = null
	r.phase = "travel"
	await _odklejenie(main)


# ---------------------------------------------------------------- Prompt 8: pierwszy demon, podróżnik, zdrajcy

## Ustawia osobę w pierwszym rzędzie bieżącego wagonu i odświeża tłum (bez wchodzenia przez drzwi).
func _front(main, p: Dictionary, seat: int) -> void:
	for q in Game.run.passengers:
		if int(q.get("seat", 0)) >= 22 and int(q.id) != int(p.id):
			q.wagon = 1
	p.wagon = Cond.wagon()
	p.seat = seat
	var crowd = main.stage.train.crowd
	crowd.map.clear()
	crowd.first = true
	await _wait(0.5)


func _key_press(code: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	await _wait(0.15)
	var up := InputEventKey.new()
	up.keycode = code
	up.physical_keycode = code
	up.pressed = false
	Input.parse_input_event(up)
	await _wait(0.1)


## Prompt 16 i 17: dziennik na 6. przystanku, prawy dolny róg i P, kategorie, kartki konduktorów, doszywanie stron.
func _p16_tour(main) -> void:
	var r = Game.run
	var hud = main.hud
	var bk_found: Dictionary = Game.meta.v2.found.duplicate()
	Game.meta.v2.journalOpen = false
	Game.meta.v2.found = {}
	Game.meta.v2.jSeen = {}
	Game.meta.v2.erase("jCount")
	Demon.st().meet = maxi(1, int(Demon.st().meet))
	r.timers.event = 999.0
	r.phase = "stop"
	r.station = 6
	Cond.go("wagon")
	Cond.set_wagon(0)
	r.v2.pickups = []
	Cond.on_arrive("safe")
	var jid := -1
	for q in Cond.pickups_here():
		if String(q.get("kind", "")) == "journal":
			jid = int(q.id)
	check(jid >= 0, "P16: dziennik leży w wagonie na 6. przystanku")
	await _wait(0.5)
	check(not hud._book.visible, "P16: bez dziennika nie ma przycisku w rogu")
	await shot("p16_dziennik_na_podlodze")
	check(Cond.collect_pickup(jid) and Cond.journal_unlocked(), "P16: dziennik podniesiony")
	r.phase = "travel"
	await _wait(0.6)
	check(hud._book.visible, "P16: przycisk dziennika w prawym dolnym rogu")
	if hud._book.visible:
		var br: Rect2 = hud._book.get_global_rect()
		var hr: Rect2 = hud.get_global_rect()
		check(br.end.x > hr.end.x - 40 and br.end.y > hr.end.y - 40, "P16: przycisk w prawym dolnym rogu sceny")
	await shot("p16_dziennik_w_rogu")
	await _key_press(KEY_P)
	for _i in 10:
		await _wait(0.2)
		if hud.is_modal_open():
			break
	check(hud.is_modal_open() and _has_text(main._overlay, "Jestem na siódmym przystanku"), "P16/P17: P otwiera dziennik, pierwsza strona jest w środku")
	await shot("p16_dziennik_pierwsza_strona")
	await _key_press(KEY_P)
	check(not hud.is_modal_open(), "P16: P zamyka dziennik")
	# kartki z Promptu 17, po kolei; ostatnia otwiera kategorię Pasażerowie
	for i in 6:
		Cond._collect_note("wagon")
	hud.close()
	await _wait(0.3)
	check(Cond.journal_pax_open(), "P17: kartka otwiera kategorię Pasażerowie")
	# Prompt 16: „Dziennik: nowy wpis (…)” małym napisem tuż obok ikony dziennika (z lewej) przez kilka sekund;
	# w trakcie rozmowy (pasek z czyimiś słowami) napis czeka i wraca po niej
	var auto_p16 := _calm(main)
	Cond._v().thinkQ = []
	Cond.journal_counts_sync()
	for _i in 20:
		main._speech.visible = false
		await _wait(0.2)
		if hud._jnew.is_visible_in_tree():
			break
	check(hud._jnew.is_visible_in_tree() and String(hud._jnew.text).begins_with("Dziennik: nowy wpis ("), "P16: napis o nowym wpisie w dzienniku")
	if hud._jnew.is_visible_in_tree():
		var jr: Rect2 = hud._jnew.get_global_rect()
		var bkr: Rect2 = hud._book.get_global_rect()
		check(jr.end.x <= bkr.position.x and jr.end.x >= bkr.position.x - 16.0 and absf(jr.get_center().y - bkr.get_center().y) <= 3.0, "P16: napis tuż obok ikony dziennika (z lewej), nie na środku")
		# na postoju nad ikoną stoi przycisk „Odjazd”: napis nie może na niego wchodzić
		check(not jr.intersects(main._depart.get_global_rect()), "P16: napis nie zasłania przycisku „Odjazd”")
	await shot("p16_nowy_wpis")
	main._speech_t = 5.0
	main._speech.visible = true
	await _wait(0.3)
	check(not hud._jnew.is_visible_in_tree(), "P16: napis nie w trakcie rozmowy")
	main._speech.visible = false
	await _wait(0.3)
	check(hud._jnew.is_visible_in_tree(), "P16: napis wraca po rozmowie")
	Game.run.v2.auto.on = auto_p16
	hud.open_journal("fabula")
	await _wait(0.4)
	check(_has_text(main._overlay, "Sprawdzałem kilka razy: nie ma kierowcy"), "P17: kartki dosłownie w fabule")
	await shot("p17_kartki_w_fabule")
	hud.close()
	# frakcje poznane w rozmowie (dopiero po pierwszej grze w karty)
	var px: Dictionary = r.passengers[3]
	Cond.speak(px.id)
	check(Cond.journal_factions().is_empty(), "Autorka: frakcji nie zapisuje się przed pierwszą grą w karty")
	main.close_dialog()
	Game.meta.v2.facOpen = true
	px.spoke = false
	Cond.speak(px.id)
	# wpis (i jego frakcja) powstaje tylko przyciskiem „Zapisz w notatniku”
	Cond.pax_note_add(px.id)
	main.close_dialog()
	# maszyny: odkryte od pasażerów (Prompt 19) i zrobione przepisy z tym, z czego są
	Cond.journal_made("czesci")
	Cond.journal_made("proteza")
	# odpowiedź autorki: maszyny po kolei (piec, foremki, destylator, maszyna do soli…)
	Game.meta.v2.mKnown = {"piec": true, "foremki": true, "destylator": true}
	r.v2.erase("mFoundAt")
	var kp: Dictionary = Game.make_passenger("kucharz")
	Cond.allies().append({"pid": int(kp.id), "a": "", "b": "", "look": (kp.look as Dictionary).duplicate(true), "name": "", "bg": "black", "job": "kucharz", "home": "", "age": 30})
	check(Cond.machine_discover() and Cond.machine_known("sol"), "P19: sojusznik kucharz uczy maszyny do soli")
	Cond.allies().pop_back()
	await _wait(0.2)
	await _key_press(KEY_U)
	await _wait(0.4)
	check(hud.is_modal_open() and hud.jcat == "maszyny", "P16: U otwiera opis kraftingu (Maszyny)")
	check(_has_text(main._overlay, "Części zapasowe"), "P16: maszyna z przepisem")
	await shot("p16_maszyny")
	hud.open_journal("frakcje")
	await _wait(0.3)
	check(_find_text(main._overlay, "Frakcje") != null, "P16: kategoria Frakcje po rozmowie")
	await shot("p16_frakcje")
	r.items.kartki = 60.0
	r.items.nic = 30.0
	r.items.igla = 1.0   # odpowiedź autorki: stronę doszywa się igłą
	hud.open_journal("frakcje")
	await _wait(0.2)
	var sew = main._overlay.find_child("JournalSew", true, false)
	check(sew != null and not sew.disabled, "P16: można doszyć stronę z papieru")
	if sew != null:
		sew.emit_signal("pressed")
		await _wait(0.3)
	check(Cond.journal_sewn() >= 1, "P16: doszyta strona")
	hud.close()
	await _key_press(KEY_I)
	check(main.tab == "inv", "P16: I otwiera ekwipunek")
	# Prompt 18: zapasy i łączenie w ekwipunku
	r.x.invOpen = true
	r.items.ubrania = 6.0
	r.items.ryz = 2.0
	r.items.olej = 1.0
	r.items.sadza = 1.0
	main.set_tab("wagon")
	await _wait(0.1)
	main.set_tab("inv")
	await _wait(0.4)
	check(_has_text(main, "Zapasy") and _has_text(main, "Nić z ubrań"), "P18: zapasy i przepisy w ekwipunku")
	await shot("p18_ekwipunek")
	# Prompt 19: maszyna do zbudowania w Warsztacie
	main.set_tab("work")
	await _wait(0.4)
	check(_has_text(main, "Maszyna do soli"), "P19: maszyna w Warsztacie")
	await shot("p19_warsztat_maszyna")
	main.set_tab("wagon")
	Game.meta.v2.found.merge(bk_found)
	await _wait(0.3)


func _p8_tour(main) -> void:
	var r = Game.run
	main.close_dialog()
	main.clear_log()
	# --- Pierwsza gra w nowym zapisie: test na ślepo
	Game.meta.loops = 0
	Game.meta.v2.firstTestDone = false
	Game.meta.v2.journalOpen = false
	r.station = 5
	r.demonVisits = 1
	for q in r.passengers:
		q.wagon = 0
	var cnt := 0
	for q in r.passengers:
		if cnt < 6:
			q.look.suitcase = 1
		cnt += 1
	check(Cond.first_test() and not Cond.journal_unlocked(), "pierwsza danina w nowym zapisie to test, bez dziennika")
	r.phase = "demon"
	r.demon = {"stage": "tribute", "need": 2, "hunger": 1.0, "meat": {"accepted": false, "per": 40}, "traitors": [], "line": "", "mode": "tribute", "dice": [1, 2], "sum": 3, "test": true}
	main.show_demon()
	main.demon.on_changed(r.demon)
	await _wait(0.5)
	await shot("p8_test_karty_pytajniki")
	check(_has_text(main.demon, "?"), "karty pasażerów z pytajnikami")
	var pay := _btn(main.demon, "Zastosuj")
	check(pay != null and pay.disabled, "demon czeka, aż gracz wybierze ludzi")
	for q in r.passengers:
		if main.demon.tribute_sel.size() >= 2:
			break
		main.demon.tribute_sel[int(q.id)] = true
	main.demon.render()
	await _wait(0.2)
	pay = _btn(main.demon, "Zastosuj")
	check(pay != null and not pay.disabled, "po wyborze można oddać")
	if pay != null:
		pay.emit_signal("pressed")
	await _wait(0.4)
	main.demon.on_changed(r.demon)
	await _wait(0.3)
	await shot("p8_demon_smiech")
	check(r.demon != null and String(r.demon.stage) == "laugh", "demon wybucha śmiechem i nic nie mówi")
	# Prompt 15: po śmiechu scena 1 (gracz pyta o nieszczery śmiech, demon nie odpowiada)
	var nx := _btn(main.demon, "Dalej")
	if nx != null:
		nx.emit_signal("pressed")
	await _wait(0.3)
	main.demon.on_changed(r.demon)
	await _wait(0.2)
	await shot("p15_scena1_gracz")
	check(r.demon != null and String(r.demon.stage) == "scene" and _has_text(main.demon, "nieszczerze"), "scena 1: gracz pyta o nieszczery śmiech")
	for i in 4:
		nx = _btn(main.demon, "Dalej")
		if nx == null:
			break
		nx.emit_signal("pressed")
		await _wait(0.2)
		main.demon.on_changed(r.demon)
	await shot("p15_scena1_koniec")
	var back := _btn(main.demon, "Wracaj do wagonu")
	if back != null:
		back.emit_signal("pressed")
	await _wait(0.4)
	main.hide_demon()
	r.demon = null
	r.phase = "travel"
	r.t = 0.0
	r.station = 6
	Cond._ft_arrive()
	Cond._ft_depart()
	var woman := Ext._passenger(int(r.v2.ft.get("woman", 0)))
	check(not woman.is_empty(), "po następnym przystanku kobieta pyta o lekarza")
	if not woman.is_empty():
		await _front(main, woman, 24)
		await shot("p8_kobieta_wykrzyknik")
		main.open_dialog(int(woman.id))
		await _wait(0.3)
		await shot("p8_kobieta_pyta")
		check(_has_text(main, "opask"), "pyta o lekarza z opaską na walizce")
		main._dialog_pick("ft_remember")
		await _wait(0.3)
		await shot("p8_wspomnienie_walizka")
		main._dialog_pick("ft_lead")
		await _wait(0.3)
		await shot("p8_umierajacy")
		main._dialog_pick("ft_kneel")
		await _wait(0.3)
		await shot("p8_smierc_w_pociagu")
		check(String(r.v2.ft.stage) == "done", "pasażer umiera w wagonie")
		main.close_dialog()
	Game.meta.v2.journalOpen = true
	r.station = 12
	# --- Podróżnik
	var T: Dictionary = Data.v2.traveler
	var keep := T.duplicate(true)
	T.appear = 0.0
	T.barter = 0.0
	T.agree = 1.0
	r.items.plyty = 120.0
	r.items.zloto = 4.0
	var pid := Cond.tv_board()
	var tv := Ext._passenger(pid)
	check(not tv.is_empty() and int(tv.look.get("gear", 0)) == 1, "podróżnik z plecakiem wsiada")
	await _front(main, tv, 23)
	await shot("p8_podroznik_plecak")
	main.open_dialog(pid)
	await _wait(0.3)
	await shot("p8_podroznik_oferta")
	check(_has_text(main, "Podróżnik"), "rozmowa z podróżnikiem")
	main._dialog_pick("tv_order_0")
	await _wait(0.3)
	await shot("p8_podroznik_zaplata")
	check(_btn(main, "Na kredyt") != null and _btn(main, "Daj:") != null, "płaci się towarem albo na kredyt")
	main._dialog_pick("tv_credit")
	await _wait(0.3)
	await shot("p8_podroznik_kredyt")
	main.close_dialog()
	var o: Dictionary = Cond.tv_orders().back()
	r.phase = "stop"
	Cond._tv_stop()
	r.stats.stations = int(o.back)
	Cond._tv_stop()
	r.stats.stations = int(o.due)
	Cond._tv_stop()
	var dp := {}
	for q in r.passengers:
		if int(q.get("tvOid", -1)) == int(o.oid):
			dp = q
	check(not dp.is_empty() and String(o.stage) == "due", "podróżnik wraca po zapłatę")
	r.phase = "travel"
	if not dp.is_empty():
		await _front(main, dp, 22)
		main.open_dialog(int(dp.id))
		await _wait(0.3)
		await shot("p8_podroznik_po_swoje")
		var pr: Dictionary = o.promise
		Cond._tv_take(String(pr.item), Cond.tv_have(String(pr.item)))
		main.open_dialog(int(dp.id))
		await _wait(0.2)
		main._dialog_pick("tv_cant")
		await _wait(0.3)
		await shot("p8_podroznik_kara")
		if String(o.stage) == "take":
			check(_btn(main, "Oddaj:") != null, "kara: konduktor wybiera, co oddać")
			var b := _btn(main, "Oddaj:")
			if b != null:
				b.emit_signal("pressed")
			await _wait(0.3)
			await shot("p8_podroznik_zabral")
		else:
			check(Cond.curse_n() > 0, "kara: podróżnik mówi liczbę (%s, etap %s)" % [_why(dp), String(o.stage)])
		main.close_dialog()
	r.v2.curse = {"n": 2, "name": "x"}
	main.clear_log()
	Cond._tv_roll()
	await _wait(0.4)
	await shot("p8_kosci_podroznika")
	check(bool(r.v2.curseRoll.ok), "rzut dwiema kośćmi rozstrzyga liczbę podróżnika")
	for k in keep.keys():
		T[k] = keep[k]
	# --- Zdrajcy
	var TR: Dictionary = Data.v2.traitors
	var keep2 := TR.duplicate(true)
	for q in r.passengers:
		q.traitor = false
	r.v2.trFirst = false
	r.v2.trFirstAt = 8
	r.station = 8
	main.clear_log()
	Cond._tr_first()
	var t1 := {}
	for q in r.passengers:
		if bool(q.get("traitor", false)):
			t1 = q
	check(not t1.is_empty(), "pierwszy zdrajca pojawia się sam")
	# dalej pokaz ataków głośnego zdrajcy (pierwszy przeszkadza po cichu)
	t1.erase("trKind")
	r.v2.energy = 40
	TR.attack = {"steal": 1.0, "sabotage": 0.0, "pet": 0.0}
	Cond.traitor_attack(t1)
	TR.attack = {"steal": 0.0, "sabotage": 1.0, "pet": 0.0}
	for i in 20:
		if Cond.window_jammed():
			break
		Cond.traitor_attack(t1)
	r.phase = "travel"
	r.x.window.open = false
	Ext.toggle_window()
	check(Cond.window_jammed() and not bool(r.x.window.open), "okno z klinem się nie otwiera")
	await _wait(0.4)
	await shot("p8_zdrajca_ataki")
	r.v2.trAttacks = 3
	TR.attack = {"steal": 0.001, "sabotage": 0.0, "pet": 1.0}
	Cond.traitor_attack(t1)
	check(r.pet == null, "zdrajca zabija zwierzaka")
	await _wait(0.4)
	await shot("p8_zdrajca_zwierzak")
	# autorka: pasek energii; przy 100 s fioletowe światło i pasek od 0
	r.v2.energy = Cond.energy_full() - 1
	await _wait(0.4)
	await shot("energia_99")
	r.v2.energy = Cond.energy_full() - 1   # w czasie zrzutu kasowanie mogło dodać sekundy
	Cond.add_energy(1)
	check(Cond.energy() == 0, "pasek energii: przy 100 s demon zabiera sekundy")
	await _wait(0.2)
	await shot("energia_swiatlo")
	await _wait(1.2)
	await shot("energia_od_zera")
	for k in keep2.keys():
		TR[k] = keep2[k]


# ---------------------------------------------------------------- Prompt 9 i 15: demon

func _find_label(node: Node, txt: String) -> Control:
	for c in node.get_children():
		if c is Label and String(c.text).find(txt) >= 0:
			return c
		var f = _find_label(c, txt)
		if f != null:
			return f
	return null


func _p9_tour(main) -> void:
	var r = Game.run
	main.close_dialog()
	main.clear_log()
	Game.meta.v2.firstTestDone = true
	Game.meta.v2.journalOpen = true
	var dm: Dictionary = Demon.st()
	# --- galeria: cień bez rogów, czarne oczy; garnitur, golf, hawajski
	var gal := Control.new()
	gal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Pal.SUKNO
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gal.add_child(bg)
	var x := 20
	for o in ["suit", "golf", "hawaii"]:
		var y := 20
		for m in ["calm", "grin", "angry"]:
			var t := TextureRect.new()
			t.texture = Sprites.demon(132, m, o)
			t.position = Vector2(x, y)
			gal.add_child(t)
			y += 140
		var full := TextureRect.new()
		full.texture = Sprites.demon_full("calm", o)
		full.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		full.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		full.size = Vector2(76 * 2.4, 178 * 2.4)
		full.position = Vector2(x + 140, 20)
		gal.add_child(full)
		x += 400
	main.add_child(gal)
	await _wait(0.3)
	await shot("p9_demon_wyglad")
	gal.queue_free()
	await _wait(0.1)

	# --- stół: rzut fioletowymi kośćmi, demon zjada kartę, życie widać od gry w karty
	Demon.on_cards_seen()
	dm.hp = 640.0
	r.phase = "demon"
	r.demon = {"stage": "rolled", "dice": [5, 2], "sum": 7, "need": 7, "hunger": 1.0, "mode": "tribute", "line": Demon.line("rollMid"), "luck": [], "outfit": "suit", "portal": "ziemia"}
	main.show_demon()
	main.demon.on_changed(r.demon)
	await _wait(0.9)
	await shot("p9_demon_kosci_zycie")
	check(_has_text(main.demon, "Życie demona"), "życie demona przy rzucie (faza 3)")

	# --- scena 3: kto mówi, ten jest w dolnym pasku (imię i tekst)
	r.demon = {"stage": "scene", "scene": "s3", "scenePage": 2, "sceneAfter": "leave", "line": "", "outfit": "golf", "dice": [1, 1], "need": 0}
	main.demon.on_changed(r.demon)
	await _wait(0.3)
	await shot("p15_scena3_unmei")
	check(_has_text(main.demon, "Unmei") and _has_text(main.demon, "Demon losu"), "scena 3: imię mówiącego na dole")
	r.demon.scene = "s7"
	r.demon.scenePage = 4
	r.demon.sceneAfter = "roll"
	dm.scenes["s3"] = true
	main.demon.on_changed(r.demon)
	await _wait(0.3)
	await shot("p15_scena7")

	# --- pożegnanie: śmiech do zapisania w notatniku
	r.demon = {"stage": "farewell", "line": Demon.line("farewell"), "laughText": "Ha, ha, ha.", "outfit": "hawaii", "dice": [1, 1], "need": 0, "portal": "woda"}
	main.demon.on_changed(r.demon)
	await _wait(0.3)
	await shot("p9_pozegnanie_zapisz")
	check(_btn(main.demon, "Zapisz w notatniku") != null, "przycisk „Zapisz w notatniku” przy śmiechu")
	var sv := _btn(main.demon, "Zapisz w notatniku")
	if sv != null:
		sv.emit_signal("pressed")
	await _wait(0.2)
	check(Demon.saved().size() >= 1, "śmiech zapisany w notatniku")
	main.hide_demon()
	r.demon = null
	r.phase = "travel"

	# --- komentarz w tle (scena 6) w dolnym pasku, bez zmiany tła
	dm.scenes["s5"] = true
	dm.s6Left = 4
	dm.meet = maxi(1, int(dm.meet))  # komentarze w tle są dopiero po spotkaniach z demonem
	Demon.on_arrive("safe")
	r.phase = "travel"
	Demon.on_notebook()
	await _wait(0.4)
	await shot("p15_komentarz_w_tle")
	check(main._speech != null and main._speech.visible, "komentarz demona na dole ekranu")

	# --- dziennik: opisy demona
	Game.run.timers.event = 999.0
	dm.meet = int(dm.get("jMeet", 0)) + 3
	main.hud.open_journal("demon")
	await _wait(0.5)
	var lab = _find_text(main._overlay, "Opisy demona")
	await _wait(0.3)
	await shot("p9_dziennik_opisy_demona")
	check(lab != null, "dziennik: kategoria „Opisy demona”")
	main.hud.close()

	# --- finał: portal (Finał autorki na ostatniej stronie)
	main.ov.ending_page = 1
	main.ov.show_ending()
	await _wait(0.4)
	await shot("p9_final_portal")
	check(_has_text(main._overlay, "portal"), "finał: demon otwiera portal")
	# autorka (24 grudnia): dalej łąka → czarny ekran → napisy końcowe → zwiastun (pusty pominięty) → „Ciąg dalszy nastąpi”.
	# Tu bez animacji (napisy stronami); „Koniec” i powrót do menu sprawdza ui_tour.
	# W grze zakończenie leci przy stole demona (gra wtedy stoi); tu pociąg jedzie, więc gra stoi na czas napisów,
	# żeby dalsza część wycieczki zastała ten sam stan (siły, omdlenia).
	var keep_rm := bool(Game.reduced_motion)
	var keep_hold: float = main._hold
	main._hold = 999.0
	Game.reduced_motion = true
	for i in 2:
		var nb := _btn(main._overlay, "Dalej")
		check(nb != null, "finał: „Dalej” na stronie zakończenia")
		if nb != null:
			nb.emit_signal("pressed")
		await _wait(0.2)
	var mw = main._overlay_slot.get_child(0) if main._overlay_slot.get_child_count() > 0 else null
	check(mw != null and mw.get("T_END") != null, "finał: po stronach animacja łąki")
	if mw != null and mw.get("T_END") != null:
		mw.t = float(mw.T_END)
		await _wait(0.3)
	var cr = main._overlay_slot.get_child(0) if main._overlay_slot.get_child_count() > 0 else null
	check(cr != null and cr.has_method("skip") and bool(cr.reduced), "finał: po łące napisy końcowe (bez animacji: stronami)")
	if cr != null and cr.has_method("skip"):
		await _wait(0.4)
		await shot("p9_napisy_strona")
		check(_has_text(cr, "This game uses Godot Engine") and cr._y == 0.0, "napisy bez animacji: pierwsza strona od Godota, bez przewijania")
		var p0: int = cr._page
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = true
		cr._gui_input(ev)
		await _wait(0.2)
		check(cr._page == p0 + 1, "napisy bez animacji: kliknięcie to następna strona")
		await _key_press(KEY_ESCAPE)
		check(cr.phase == "next" and not main.pause.visible, "napisy: Esc przeskakuje do „Ciąg dalszy nastąpi”")
		await _wait(1.8)
		check(_btn(cr, "Koniec") != null and cr._mid.modulate.a == 1.0, "„Ciąg dalszy nastąpi” bez rozjaśniania, z przyciskiem „Koniec”")
	Game.reduced_motion = keep_rm
	main._hold = keep_hold
	main.hide_overlay()
	# Prompt 10 zaczyna się w następnej klatce (w tej samej klatce co hide_overlay stary kod zgłaszał błąd silnika
	# „Lambda capture … was freed”; w grze po „Koniec” od razu jest menu)
	await get_tree().process_frame


# ---------------------------------------------------------------- Prompt 10: przystanki

func _p10_tour(main) -> void:
	var r = Game.run
	main.close_dialog()
	main.hide_demon()
	r.demon = null
	# żadne losowe zdarzenie nie zasłoni zrzutów peronu
	r.eventId = null
	r.timers.event = 999.0
	Cond.set_wagon(0)
	main.set_tab("wagon")
	Game.meta.v2.flower = true
	# --- dron: co leży na następnym peronie i czy rośnie kwiat
	r.phase = "travel"
	r.turn = false
	r.t = 0.0
	r.station = 7
	r.v2.plan = {}
	var p8: Dictionary = Cond._plan(8)
	p8.flower = true
	Game.meta.upgrades["v_drone"] = maxi(1, int(Game.meta.upgrades.get("v_drone", 0)))
	Game.calc()
	# autorka: dron tylko na postoju (pociąg stoi; bez odjazdu w czasie zrzutu)
	r.phase = "stop"
	r.stopLeft = 30.0
	r.v2.drone.cd = 0.0
	r.v2.drone.anim = 0.0
	check(Cond.drone_ready(), "dron gotowy na postoju")
	Cond._drone_compute()
	main.hud.open("drone")
	await _wait(0.4)
	await shot("p10_dron_peron")
	check(_has_text(main, "Na peronie:"), "P10: dron pokazuje, co leży na następnym peronie")
	main.hud.close()
	await _wait(0.2)
	# --- ludzie na peronie: wysiadający idą do miasta, wsiadający przychodzą od miasta
	r.phase = "travel"
	Game.arrive()
	r.flow = {"off": 6, "on": 6, "st": int(r.station)}
	await _wait(2.6)
	await shot("p10_peron_ludzie")
	check(String(r.phase) == "stop" and not Game.view().get("flow", {}).is_empty(), "P10: na przystanku widać ruch na peronie")
	if main._tip_panel.visible and main.hud != null:
		check(not main._tip_panel.get_global_rect().intersects(main.hud._loc.get_global_rect()), "P23: podpowiedź zadania nie chowa się pod tabliczką wagonów")
	await _wait(3.2)
	await shot("p10_peron_ludzie_2")
	# --- dziennik: potargane fragmenty o przystankach z dziurami
	Game.meta.v2.journalIdx = {"szklo": [0, 2, 5], "mosiadz": [1, 6], "czern1": [3]}
	Game.meta.v2.jSewn = 6
	main.hud.open_journal("przystanki")
	await _wait(0.4)
	await shot("p10_dziennik_fragmenty")
	check(_has_text(main, "[…]"), "P10: brakujące kawałki fragmentów widać jako dziury")
	main.hud.close()


# ---------------------------------------------------------------- Prompt 11 i 12: zwierzę, imię, umiejętności

func _p11_tour(main) -> void:
	var r = Game.run
	# bez autokliku: kasowanie czerwonej diody otwierałoby losową rozmowę z gapowiczem w trakcie wyboru zwierzęcia
	var auto_p11 := _calm(main)
	if main.hud.is_modal_open():
		main.hud.close()
	main._hold = 0.0   # bez 5-sekundowej pauzy po dzienniku z poprzedniej części wycieczki
	r.eventId = null
	r.timers.event = 999.0
	r.demon = null
	# losowe omdlenie (gorączka z wcześniejszej części) nie może przerwać wyboru i imienia
	r.v2.faint = {"state": "none", "t": 0.0, "need": 0, "done": 0, "time": 0.0, "cd": 999.0}
	r.v2.illness = {}
	# losowy atak zdrajcy (piasek w kasowniku, zabrane zwierzę) też nie
	for p in r.passengers:
		p.traitor = false
	r.v2.erase("sabPunch")
	Cond.set_wagon(0)
	main.set_tab("wagon")
	# --- 2. przystanek: gracz woła, pojawiają się zwierzęta, wybiera jedno
	r.pet = null
	r.petFind = "wait"
	r.phase = "travel"
	# trasa 17 przystanków: licznik przystanków rośnie o 1 przy każdym przyjeździe
	r.station = 1
	r.v2.faint = {"state": "none", "t": 0.0, "need": 0, "done": 0, "time": 0.0, "cd": 999.0}  # losowe omdlenie zasłania wybór
	Game.arrive()
	await _wait(2.4)
	check(int(r.station) == 2 and Cond.pet_holds(), "P11: na 2. przystanku pojawiają się zwierzęta")
	var cards := 0
	for k in ["dog", "cat", "rabbit"]:
		if main.find_child("Pet_" + k, true, false) != null:
			cards += 1
	check(cards == 3, "P11: okno wyboru: pies, kot, królik (%d)" % cards)
	await shot("p11_wybor_zwierzecia")
	main.hud.close()
	await _wait(0.6)
	check(main.find_child("Pet_dog", true, false) != null, "P11: okno wyboru wraca, dopóki gracz nie wybierze")
	var rb = main.find_child("Pet_rabbit", true, false)
	if rb != null:
		rb.emit_signal("pressed")
	await _wait(0.4)
	check(r.pet != null and String(r.pet.kind) == "rabbit" and String(r.pet.name) == "", "P11: królik wybrany, bez imienia")
	await _wait(2.0)
	check(String(r.phase) == "travel", "P11: po wyborze pociąg jedzie dalej")
	await shot("p11_krolik_w_wagonie")
	# --- imię na 3. przystanku, po skasowaniu biletów
	r.v2.faint = {"state": "none", "t": 0.0, "need": 0, "done": 0, "time": 0.0, "cd": 999.0}
	Game.arrive()
	r.stopLeft = 90.0
	await _wait(0.6)
	if main.overlay_visible():
		main.hide_overlay()
	check(int(r.station) == 3 and main.find_child("PetName", true, false) == null, "P11: na 3. przystanku okno imienia dopiero po biletach (przystanek %d, %s, bilety %d)" % [int(r.station), _why({}), r.passengers.filter(func(p): return bool(p.get("ticket", false))).size()])
	# losowy atak zdrajcy (piasek w kasowniku, zabrane zwierzę) nie może trafić w ten fragment wycieczki
	for p in r.passengers:
		p.traitor = false
	r.v2.erase("sabPunch")
	r.v2.punching.clear()
	for p in r.passengers:
		p.ticket = false
	r.passengers[0].ticket = true
	Ext.punch(r.passengers[0].id, null, null)
	# okno imienia może przyjść chwilę później (obciążona maszyna): czekamy do 3 s
	var ed = null
	for _i in 15:
		await _wait(0.2)
		ed = main.find_child("PetName", true, false)
		if ed != null:
			break
	check(ed != null and String(ed.text) == "", "P11: po skasowaniu biletów okno imienia, pole puste")
	check(_btn(main, "Pimpek") != null and _btn(main, "Fiołek") != null, "P11: propozycje imion")
	await shot("p11_imie_propozycje")
	var dice = main.find_child("Losuj", true, false)
	if dice != null:
		dice.emit_signal("pressed")
	await _wait(0.2)
	check(ed != null and Cond.pet_name_suggestions().has(String(ed.text)), "P11: kostka losuje imię z propozycji")
	if ed != null:
		ed.text = "Kostek"
		ed.text_changed.emit("Kostek")
	await _wait(0.2)
	await shot("p11_imie_wpisane")
	var okb := _btn(main, "Nadaj imię")
	if okb != null:
		okb.emit_signal("pressed")
	await _wait(0.4)
	check(r.pet != null and String(r.pet.name) == "Kostek" and not main.hud.is_modal_open(), "P11: imię nadane")
	if r.pet == null:
		Game.run.v2.auto.on = auto_p11
		return
	# --- zakładka zwierzaka: umiejętności (już po ulepszeniu czegoś innego)
	r.pet.bond = 400.0
	Cond.pet_skill_buy("collect")
	Cond.pet_skill_buy("collect")
	Cond.pet_skill_buy("hunt")
	main.set_tab("pet")
	await _wait(0.5)
	check(_has_text(main, "Umiejętności") and _has_text(main, "Zbieranie"), "P12: zakładka zwierzaka z drzewkiem umiejętności")
	await shot("p12_zakladka_krolik")
	# --- królik na przystanku wskazuje walizkę
	main.set_tab("wagon")
	r.phase = "stop"
	r.station = 3
	r.stopLeft = 60.0
	r.loot.clear()
	var bag_rule := float(Data.v2.pet.bag)
	Data.v2.pet.bag = 1.0
	Cond.on_pet_stop("safe")
	Data.v2.pet.bag = bag_rule
	await _wait(0.5)
	var has_bag := false
	for l in r.loot:
		if bool(l.get("bag", false)):
			has_bag = true
			l.ttl = 60.0
	check(has_bag, "P12: walizka na przystanku")
	await shot("p12_walizka")
	r.loot.clear()
	# --- pies: stres, kłamca, zdrajca nad głową
	r.phase = "travel"
	r.pet = Game.make_pet("dog", "Burek")
	r.pet.sk = {"watch": 4, "hunt": 0, "collect": 0}
	var front: Array = []
	for p in r.passengers:
		if int(p.get("wagon", 0)) == Cond.wagon() and int(p.get("seat", 0)) < 22 and not bool(p.get("scientist", false)):
			front.append(p)
	for p in front:
		p.liar = false
		p.traitor = false
		p.stressN = false
	if front.size() >= 6:
		front[0].stressN = true
		front[1].liar = true
		front[2].traitor = true
		front[3].stressN = true
		front[4].stressN = true
		front[5].stressN = true
	main.stage.train.crowd.map.clear()
	main.stage.train.crowd.first = true
	await _wait(0.6)
	var marks := 0
	var bad := 0
	for e in Game.view().passengers:
		if int(e.get("stress", 0)) == 1:
			marks += 1
		if e.has("petMark") or int(e.get("stress", 0)) > 1:
			bad += 1
	check(marks >= 1 and bad == 0, "Czujność: jeden znak nad spiętymi, bez wskazywania kłamcy i zdrajcy (%d)" % marks)
	await shot("p12_pies_znaki")
	main.set_tab("pet")
	await _wait(0.4)
	await shot("p12_zakladka_pies")
	main.set_tab("wagon")
	Game.run.v2.auto.on = auto_p11


# ---------------------------------------------------------------- Prompt 13/14: przystanek demona, fazy, wybór karty

func _p13_tour(main) -> void:
	var r = Game.run
	main.close_dialog()
	if main.hud.is_modal_open():
		main.hud.close()
	r.eventId = null
	r.timers.event = 999.0
	var dm: Dictionary = Demon.st()
	var hp_was := bool(dm.hpSeen)
	# --- faza 1: piąty przystanek, demon przy stole, puste krzesło, portal po lewej; życia jeszcze nie widać
	dm.hpSeen = false
	Demon.test_phase = 1
	r.phase = "demon"
	r.station = 5
	r.demon = {"stage": "rolled", "dice": [4, 3], "sum": 7, "need": 7, "hunger": 1.0, "mode": "tribute", "line": Demon.line("rollMid"), "luck": [], "outfit": "suit", "portal": "ziemia", "phase": 1}
	main.show_demon()
	main.demon.on_changed(r.demon)
	await _wait(0.9)
	await shot("p13_przystanek_demona_rzut")
	check(not _has_text(main.demon, "Życie demona"), "P13: w fazie 1 nie widać życia demona")
	check(main.demon._stop != null and main.demon._stop.visible, "P13: stół demona stoi na tle przystanku")
	# --- portal: krajobraz za szczeliną według frakcji
	var gal := Control.new()
	gal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Pal.CZERN
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gal.add_child(bg)
	var x := 20.0
	for f in Data.x.factions:
		var t := TextureRect.new()
		t.texture = main.demon._stop._portal_tex(String(f.id))
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.size = Vector2(100 * 1.5, 128 * 1.5)
		t.position = Vector2(x, 120)
		gal.add_child(t)
		var l := Label.new()
		l.text = String(f.name)
		l.position = Vector2(x + 50, 320)
		gal.add_child(l)
		x += 175.0
	main.add_child(gal)
	await _wait(0.3)
	await shot("p13_portal_frakcje")
	gal.queue_free()
	await _wait(0.1)
	# --- scena fabularna na tle przystanku, w dolnej części ekranu
	r.demon = {"stage": "scene", "scene": "s1", "scenePage": 0, "sceneAfter": "leave", "line": "", "outfit": "suit", "dice": [1, 1], "need": 0, "portal": "lod"}
	main.demon.on_changed(r.demon)
	await _wait(0.4)
	await shot("p13_scena_na_przystanku")
	# --- faza 2: dodatkowa gra kośćmi o pasażerów
	Demon.test_phase = 2
	r.demon = {"stage": "game_offer", "dice": [5, 2], "sum": 7, "need": 7, "hunger": 1.0, "mode": "game", "gameId": "dice", "stake": {"kind": "pax", "n": 7, "label": "Pasażerowie ×7"}, "line": Demon.line("gameInvite"), "luck": [], "outfit": "golf", "portal": "powietrze", "phase": 2}
	main.demon.on_changed(r.demon)
	await _wait(0.4)
	await shot("p13_faza2_gra_koscmi")
	check(_has_text(main.demon, "Pasażerowie ×7"), "P13: w fazie 2 gra kośćmi o pasażerów")
	# --- faza 3: wybór, kto stanie się kartą (widać, skąd jest i kim był)
	Demon.test_phase = 3
	dm.hpSeen = true
	dm.hp = 720.0
	var picks := []
	for p in r.passengers.slice(0, 3):
		picks.append(p.duplicate(true))
	r.demon = {"stage": "card_pick", "cardPick": picks, "dice": [6, 2], "sum": 8, "need": 3, "short": 0, "hunger": 1.0, "mode": "tribute", "line": Demon.line("paid"), "luck": [], "outfit": "suit", "portal": "lawa", "phase": 3, "eaten": {}, "carded": ""}
	main.demon.on_changed(r.demon)
	await _wait(0.4)
	await shot("p14_wybor_karty")
	check(_has_text(main.demon, "Kto stanie się kartą?"), "P14: ekran wyboru karty")
	var deck0 := Ext.deck().size()
	var pb: Button = main.demon.find_child("Pick%d" % int(picks[1].id), true, false)
	check(pb != null, "P14: przycisk wyboru pasażera")
	if pb != null:
		pb.emit_signal("pressed")
	await _wait(0.4)
	check(Ext.deck().size() == deck0 + 1 and String(r.demon.get("carded", "")) == String(picks[1].name), "P14: wybrany pasażer staje się kartą")
	if r.demon != null and String(r.demon.stage) == "scene":
		r.demon.stage = "farewell"
		r.demon.laughText = ""
		main.demon.on_changed(r.demon)
		await _wait(0.3)
	await shot("p14_po_wyborze_zjada")
	check(_has_text(main.demon, "Karta:") and _has_text(main.demon, "Zjedzony"), "P14: po wyborze widać kartę i zjedzonego")
	Demon.test_phase = 0
	dm.hpSeen = hp_was
	r.demon = null
	r.phase = "travel"
	main.hide_demon()


## Odpowiedź autorki: życie 0 (samouczek z duchem) w prawdziwym main.tscn, od pokoju na 5. przystanku
## do ekranu „Nie uciekniesz.” i startu 1. życia na 4. przystanku.
var _l0_evs := []


func _l0_seen(kind: String, part: String) -> bool:
	for e in _l0_evs:
		if String(e[0]) == kind and (part == "" or String(e[1]).contains(part)):
			return true
	return false


## Czeka (w czasie gry), aż padną słowa danego rodzaju; potem chwilę, żeby było je widać na zrzucie.
func _l0_wait_for(kind: String, part: String, max_s: float, what: String) -> void:
	var t := 0.0
	while not _l0_seen(kind, part) and t < max_s:
		await _wait(0.1)
		t += 0.1
	check(_l0_seen(kind, part), "life0: " + what)
	await _wait(0.5)


func _life0_tour() -> void:
	Data.v2.life0.on = true
	Bus.v2_event.connect(func(k, i): _l0_evs.append([String(k), String(i.get("text", ""))]))
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _wait(0.4)
	Game.meta = Game.new_meta()
	Game.meta["seenIntro"] = true
	Game.meta["seenBar"] = true
	main.start_run("", "", "")
	await _wait(0.3)
	check(Cond.life0() and Data.stop_no(int(Game.run.station)) == 5 and Cond.location() == "pokoj", "life0: pokój na 5. przystanku")
	await _l0_wait_for("self_say", "Co tu się dzieje", 4.0, "pierwsza myśl")
	await shot("l0_01_pokoj_mysl")
	Cond.go("wagon")
	await _l0_wait_for("ghost_say", "Tylko ty mnie widzisz", 3.0, "duch w wagonie")
	check(Cond.l0_ghost_on(), "life0: duch widoczny")
	await shot("l0_02_duch")
	var t := 0.0
	while not Cond.tutorial_text().contains("skasuj bilet") and t < 8.0:
		await _wait(0.1)
		t += 0.1
	check(Cond.tutorial_text().contains("skasuj bilet"), "life0: napis o bilecie")
	await _wait(0.4)
	await shot("l0_03_napis_bilet")
	for p in Game.run.passengers:
		if bool(p.get("ticket", false)) and int(p.wagon) == Cond.wagon():
			Cond.punch_start(p.id)
			break
	await _l0_wait_for("ghost_say", "Ignorujesz mnie", 8.0, "„Ignorujesz mnie.”")
	await shot("l0_04_ignorujesz_mnie")
	t = 0.0
	while Game.run.loot.is_empty() and t < 8.0:
		await _wait(0.1)
		t += 0.1
	check(not Game.run.loot.is_empty(), "life0: coś na podłodze")
	await _wait(0.4)
	await shot("l0_05_napis_podloga")
	if not Game.run.loot.is_empty():
		Game.click_loot(Game.run.loot[0].id, 0, 0)
	await _l0_wait_for("ghost_say", "rozglądaj się", 3.0, "„Szukaj dobrze, rozglądaj się.”")
	await shot("l0_06_szukaj_dobrze")
	t = 0.0
	while not Cond.tutorial_text().contains("okno") and t < 8.0:
		await _wait(0.1)
		t += 0.1
	check(Cond.tutorial_text().contains("okno"), "life0: napis o oknie")
	await _wait(0.4)
	await shot("l0_07_napis_okno")
	Ext.toggle_window(-1)
	await _wait(0.3)
	check(_l0_seen("scare", "") and not _l0_seen("ghost_say", "Za oknem"), "life0: najpierw plama w oknie")
	await shot("l0_08_plama_w_oknie")
	await _l0_wait_for("ghost_say", "Za oknem coś jest", 3.0, "„Za oknem coś jest.”")
	await shot("l0_09_za_oknem")
	await _l0_wait_for("ghost_say", "miłosierdziem", 10.0, "duch o miłosierdziu")
	await shot("l0_10_milosierdzie")
	await _l0_wait_for("ghost_say", "I służ", 15.0, "„Zapamiętuj, ucz się… I służ.”")
	await shot("l0_11_i_sluz")
	await _l0_wait_for("self_say", "Dlaczego obudziłem się", 8.0, "druga myśl")
	await shot("l0_12_mysl_dlaczego")
	await _l0_wait_for("ghost_say", "Patrz, jak się gapią", 8.0, "„Patrz, jak się gapią”")
	await shot("l0_13_patrz_jak_sie_gapia")
	await _l0_wait_for("ghost_say", "Rozmawiaj", 8.0, "„Rozmawiaj, dużo rozmawiaj.”")
	var qs := []
	for p in Game.run.passengers:
		if bool(p.get("l0q", false)):
			qs.append(p)
	check(qs.size() == 5, "life0: pięciu z wykrzyknikiem (%d)" % qs.size())
	await shot("l0_14_wykrzykniki")
	for i in qs.size():
		var p: Dictionary = qs[i]
		if int(p.wagon) != Cond.wagon():
			Cond.set_wagon(int(p.wagon))
			await _wait(0.3)
		main.open_dialog(int(p.id))
		await _wait(0.4)
		if i == 0 or i == 4:
			await shot("l0_%d_pytanie_%d" % [15 + (i / 4) * 2, i + 1])
		var opts: Array = Cond.speak(p.id).get("options", [])
		var b: Button = _btn(main, String(opts[0].get("label", "?"))) if not opts.is_empty() else null
		if b != null:
			b.pressed.emit()
		else:
			Cond.dialog_choose(p.id, "l0_ask")
			main.close_dialog()
		await _wait(0.5)
		if i == 0 or i == 4:
			await shot("l0_%d_odpowiedz_%d" % [16 + (i / 4) * 2, i + 1])
		main.close_dialog()
		await _wait(0.2)
	check(int(Cond._l0().get("asked", 0)) == 5, "life0: pięć pytań zadanych (%d)" % int(Cond._l0().get("asked", 0)))
	Cond.set_wagon(0)
	t = 0.0
	while Game.run.phase != "demon" and t < 10.0:
		await _wait(0.1)
		t += 0.1
	check(Game.run.phase == "demon", "life0: danina u demona")
	await _wait(1.4)
	await shot("l0_19_demon_czy_musze")
	Game.demon_act("continue")
	await _wait(0.5)
	await shot("l0_20_demon_dlaczego_mnie")
	Game.demon_act("roll")
	await _wait(0.8)
	Game.demon_act("continue")
	await _wait(0.5)
	await shot("l0_21_danina_na_slepo")
	var ids := []
	for p in Game.run.passengers.slice(0, int(Game.run.demon.need)):
		ids.append(int(p.id))
	Game.demon_act("pay", {"ids": ids, "meat": 0, "bound": 0})
	await _wait(0.5)
	await shot("l0_22_demon_milczy")
	Game.demon_act("continue")
	# myśli po daninie (pierwszy test jest zawsze w samouczku), potem kobieta
	await _l0_wait_for("self_say", "Oddałem człowieka", 4.0, "myśl t1 po daninie")
	await shot("l0_22a_mysl_oddalem")
	await _l0_wait_for("self_say", "Czego on ode mnie chce", 6.0, "myśl t21")
	t = 0.0
	var w := {}
	while w.is_empty() and t < 12.0:
		await _wait(0.1)
		t += 0.1
		for p in Game.run.passengers:
			if bool(p.get("ftWoman", false)) and String(Cond._ft().get("stage", "")) == "ask":
				w = p
	check(not w.is_empty(), "life0: kobieta pyta o lekarza w jeździe 5 → 4")
	await _wait(0.5)
	if not w.is_empty():
		if int(w.wagon) != Cond.wagon():
			Cond.set_wagon(int(w.wagon))
			await _wait(0.3)
		await shot("l0_23_przejazd_kobieta")
		main.open_dialog(int(w.id))
		await _wait(0.4)
		await shot("l0_24_kobieta_pyta")
		main.close_dialog()
		for opt in ["ft_remember", "ft_lead", "ft_kneel"]:
			Cond.speak(w.id)
			Cond.dialog_choose(w.id, opt)
	await _l0_wait_for("self_say", "Patrzyła na mnie", 8.0, "myśl t44 (pierwsza nieufność do kobiety)")
	await shot("l0_24a_mysl_nieufnosc")
	await _l0_wait_for("self_say", "Muszę stąd uciec", 10.0, "myśl o ucieczce")
	await shot("l0_25_mysl_ucieczka")
	t = 0.0
	while not _l0_seen("l0_end", "") and t < 20.0:
		await _wait(0.1)
		t += 0.1
	check(Game.run.over and int(Game.meta.loops) == 0 and bool(Game.meta.v2.get("life0Done", false)), "life0: koniec bez zmiany numeru życia")
	await _wait(2.6)
	check(_has_label(main, "Nie uciekniesz."), "life0: ekran „Nie uciekniesz.”")
	await shot("l0_26_nie_uciekniesz")
	if main.get("_l0_end") != null:
		main.get("_l0_end").finish()
	await _wait(1.5)
	check(not Cond.life0() and Data.stop_no(int(Game.run.station)) == 4, "life0: 1. życie na 4. przystanku")
	await shot("l1_27_start")
	# odpowiedź autorki: rzadki mini jumpscare w trakcie gry (tu wywołany od razu)
	Cond.set_wagon(0)
	await _wait(0.4)
	check(main.scare_ok(), "mini jumpscare: zwykła gra")
	main.scare(false, 0.5)
	await _wait(0.18)
	await shot("l1_28_mini_jumpscare")


## Bez losowej rozmowy z gapowiczem w trakcie sprawdzania (autoklik kasuje też czerwoną diodę i otwiera rozmowę,
## a banknot i napis dziennika słusznie czekają, aż się skończy). Zwraca, czy autoklik był włączony.
func _calm(main) -> bool:
	var was := bool(Game.run.v2.auto.get("on", false))
	Game.run.v2.auto.on = false
	main._stow_wait.clear()
	main.close_dialog()
	main._stow_wait.clear()
	main.close_dialog()
	return was


## Odklejenie (autorka, 25 grudnia): przy stole demona „Skup się” albo „Przypomnij sobie”, potem wspomnienie bez słów.
func _odklejenie(main) -> void:
	var r = Game.run
	var keep = Data.story.get("memoryScenes", [])
	Game.meta.v2.memSeen = []
	var ch = Data.v2.drift.chance
	Data.v2.drift.chance = 1.0
	r.v2.driftN = 0
	r.phase = "travel"
	Game.enter_demon()
	main.show_demon()
	main.demon.on_changed(r.demon)
	await _wait(0.8)
	check(_has_text(main.demon, "Skup się") and _has_text(main.demon, "Przypomnij sobie"), "odklejenie: dwa przyciski przy stole demona")
	await shot("odklejenie_stol")
	Game.demon_act("remember")
	await _wait(2.0)
	await shot("odklejenie_wspomnienie")
	await _wait(5.5)
	check(not _has_text(main.demon, "Wracaj do wagonu"), "odklejenie: najpierw myśl konduktora, demon jeszcze jest")
	await shot("odklejenie_mysl")
	await _wait(5.2)
	check(_has_text(main.demon, "Wracaj do wagonu"), "odklejenie: demona nie ma, można wracać")
	await shot("odklejenie_pusto")
	main.hide_demon()
	r.demon = null
	r.phase = "travel"
	Data.story.memoryScenes = keep
	Data.v2.drift.chance = ch
	Game.meta.v2.memSeen = []


## Stan gry do komunikatu błędu: dlaczego konduktor nie mógł czegoś zrobić.
func _why(p: Dictionary) -> String:
	var r = Game.run
	return "faza %s, omdlenie %s, scena %s, sen %s, miejsce %s, wagon %d/%d, bilet %s, kasuje %d/%d" % [String(r.phase), String(r.v2.faint.state), str(Cond.scene_active()),
		str(Cond.sleeping()), Cond.location(), int(p.get("wagon", 0)), int(r.v2.wagon), str(p.get("ticket", false)), r.v2.punching.size(), Cond.punch_slots()]
