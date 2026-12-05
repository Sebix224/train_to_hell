extends Node
## Test logiki wersji 0.2 (Cond, Prog, Settings, zapis). Bez okna:
## Godot --headless --path . res://tests/v2_selftest.tscn
## Nie dotyka plików zapisu gracza (Save.enabled = false).

var errors := 0
var checks := 0


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		errors += 1
		print("BŁĄD: ", what)


func _ready() -> void:
	Save.enabled = false
	Settings.persist = false
	Rng.set_seed(42)
	_run_all()
	print("WYNIK: %s (%d sprawdzeń, %d błędów)" % ["OK" if errors == 0 else "BŁĘDY", checks, errors])
	get_tree().quit(1 if errors > 0 else 0)


## Świeża gra. Domyślnie pociąg już zawrócił (turn = false), żeby testy mogły ustawiać numer przystanku.
func _fresh(upgrades: Dictionary = {}, keep_start: bool = false) -> void:
	Game.meta = Game.new_meta()
	for k in upgrades.keys():
		Game.meta.upgrades[k] = upgrades[k]
	Game.start_run({"pet": "dog"})
	if not keep_start:
		Game.run.turn = false
		Game.run.phase = "travel"


func _tick(sec: float, step: float = 0.1) -> void:
	var t := 0.0
	while t < sec:
		Game.tick(step)
		t += step


func _run_all() -> void:
	_prompt7()
	# --- Start i stan
	_fresh()
	var r = Game.run
	ok(r.has("v2"), "run.v2 istnieje")
	ok(Game.meta.has("v2"), "meta.v2 istnieje")
	ok(r.pet != null and r.pet.kind == "dog", "zwierzak to pies")
	ok(Cond.location() == "wagon" and Cond.wagons() == 1, "start w wagonie 1 z 1")
	var all_w0 := true
	for p in r.passengers:
		if int(p.wagon) != 0:
			all_w0 = false
	ok(all_w0, "jeden wagon: wszyscy w wagonie 0")
	ok(Game.view().has("v2") and String(Game.view().v2.petName) != "" and Game.view().v2.petName != "Coco", "view.v2: zwierzak gracza to nie Coco")

	# --- Start: 3. przystanek, zawrót na 2., kartki poprzedniego konduktora
	_fresh({}, true)
	r = Game.run
	ok(int(r.station) == 3 and r.phase == "stop", "budzisz się na 3. przystanku")
	ok(Game.next_station_n() == 2 and Cond.cycle() == 0, "jedziesz na 2. przystanek, koniec trwającego cyklu")
	ok(Cond.notes().is_empty(), "na starcie w kieszeni nie ma kartek")
	Cond.find_note("kartka1")
	ok(Cond.notes().size() == 1 and String(Cond.notes()[0].text).find("Coco") >= 0, "kartka 1 znaleziona w pokoju")
	_tick(15.0)
	ok(r.phase == "travel", "pociąg rusza z 3. przystanku")
	r.t = 999.0
	_tick(0.2)
	ok(int(r.station) == 2 and Cond.cycle() == 1, "przystanek 2: nowy cykl")
	r.phase = "travel"
	r.t = 999.0
	_tick(0.2)
	ok(int(r.station) == 3 and Cond.notes().size() == 2, "kartka 2 na 3. przystanku")
	r.phase = "travel"
	r.t = 999.0
	_tick(0.2)
	ok(int(r.station) == 4, "potem 4. przystanek")
	Game.meta.v2.found.erase("kartka2")
	Game.start_run({"pet": "cat", "petName": "Mgiełka"})
	ok(Cond.pet_name() == "Mgiełka" and Cond.pet_kind() == "cat" and Cond.last_pet().kind == "cat", "własny zwierzak z imieniem")
	var again := [false]
	var cb_again := func(kind, info): if kind == "note": again[0] = bool(info.get("again", false))
	Bus.v2_event.connect(cb_again)
	Cond.find_note("kartka1")
	Bus.v2_event.disconnect(cb_again)
	ok(again[0], "w kolejnej pętli ta sama kartka (again)")

	# --- Wagony
	_fresh({"v_wagons": 1})
	r = Game.run
	Game.calc()
	ok(int(Game.S.capacity) == int(Game.S.seatCap) * 2, "pojemność ×2 przy 2 wagonach")
	var per := [0, 0]
	for p in r.passengers:
		per[int(p.wagon)] += 1
	ok(per[0] > 0 and per[1] > 0, "pasażerowie w obu wagonach %s" % str(per))
	var seats_ok := true
	for w in 2:
		var used := {}
		for p in r.passengers:
			if int(p.wagon) == w:
				if used.has(int(p.seat)):
					seats_ok = false
				used[int(p.seat)] = true
	ok(seats_ok, "miejsca unikalne w wagonie")
	var vis: int = Game.view().passengers.size()
	ok(vis == per[0], "widok pokazuje tylko wagon 0 (%d/%d)" % [vis, per[0]])
	Cond.set_wagon(1)
	ok(Game.view().passengers.size() == per[1], "widok wagonu 1")
	Cond.door(1)
	ok(Cond.location() == "toaleta", "drzwi prawe z ostatniego wagonu → toaleta")
	ok(Game.view().passengers.is_empty(), "w toalecie nie widać pasażerów")
	Cond.door(-1)
	ok(Cond.location() == "wagon" and Cond.wagon() == 1, "z toalety do ostatniego wagonu")
	Cond.set_wagon(0)
	Cond.door(-1)
	ok(Cond.location() == "wagon", "pokój zamknięty poza dłuższym postojem")
	r.station = 11
	r.phase = "stop"
	Cond.door(-1)
	ok(Cond.location() == "pokoj", "na postoju dla pracowników: drzwi lewe z wagonu 1 → pokój")
	Cond.door(1)
	ok(Cond.location() == "wagon" and Cond.wagon() == 0, "z pokoju do wagonu 1")
	r.phase = "travel"

	# --- Kasowanie
	_fresh()
	r = Game.run
	ok(is_equal_approx(Cond.punch_dur(), 3.0), "kasowanie 3 s")
	var p0: Dictionary = r.passengers[0]
	var p1: Dictionary = r.passengers[1]
	p0.ticket = true
	p1.ticket = true
	var cash0 := float(r.items.pieniadze)
	ok(Cond.punch_start(p0.id), "start kasowania")
	ok(not Cond.punch_start(p1.id), "jeden slot: drugi czeka")
	ok(not Cond.punch_start(p0.id), "nie kasuje dwa razy")
	_tick(1.5)
	ok(p0.ticket, "po 1,5 s jeszcze nie skasowany")
	ok(Game.view().v2.punching.size() == 1 and float(Game.view().v2.punching[0].frac) > 0.4, "pasek postępu")
	_tick(1.7)
	ok(not p0.ticket and Cond.energy() == 1 and is_equal_approx(float(r.items.pieniadze), cash0), "skasowany po 3 s: sekunda życia, nie pieniądze")
	Game.meta.upgrades.k_speed = 5
	Game.meta.upgrades.k_batch = 2
	ok(is_equal_approx(Cond.punch_dur(), 2.0), "k_speed 5: 2,0 s")
	ok(Cond.punch_slots() == 3, "k_batch 2: 3 sloty")

	# --- Wytrzymałość i omdlenia
	_fresh({"v_clicks": 1, "v_reaction": 1})
	r = Game.run
	var st0 := Cond.stamina()
	for i in 20:
		Cond.on_click()
	ok(Cond.stamina() < st0, "klikanie męczy")
	Ext._inv_add("lisc", 3)
	r.v2.stamina = 0.0
	r.v2.faint.cd = 0.0
	_tick(0.2)
	ok(Cond.faint().state == "warning", "zero sił → ostrzeżenie")
	ok(String(Cond.faint().mode) == "click" and String(Cond.faint().med) == "lisc", "pierwsze omdlenie: przycisk i liść")
	ok(String(Cond.faint().symptom) != "", "omdlenie zaczyna się objawem (np. ból głowy)")
	ok(int(Cond.faint().need) == 10 and is_equal_approx(float(Cond.faint().time), 5.0), "QTE: 10 kliknięć, 5 s (drzewko)")
	ok(not Game.clickable(), "przy omdleniu nie da się klikać wagonu")
	for i in 10:
		Cond.qte_click()
	ok(Cond.faint().state == "none" and Cond.stamina() >= 40.0, "ocucenie")
	ok(is_equal_approx(Ext.inv_count("lisc"), 2.0), "ocucenie zużywa liść")
	r.v2.stamina = 0.0
	r.v2.faint.cd = 0.0
	r.v2.energy = 100
	_tick(0.2)
	ok(Cond.faint().state == "warning", "drugie ostrzeżenie")
	var want := Cond.qte_expect()
	if want != "click":
		ok(not Cond.qte_click("click"), "przy literze albo strzałce klik myszą się nie liczy")
	ok(Cond.qte_click("wrong") == false and int(Cond.faint().done) == 0, "zły klawisz nic nie daje")
	ok(Cond.qte_click(want) and int(Cond.faint().done) == 1, "właściwy klawisz się liczy (%s)" % want)
	_tick(5.5)
	ok(Cond.faint().state == "fainted", "brak klikania → omdlenie")
	ok(int(r.v2.energy) < 100 and int(r.v2.energy) >= 74, "przegapione omdlenie zabiera część sekund (%d)" % int(r.v2.energy))
	ok(float(r.v2.pech.s) > 0.0, "omdlenie daje pecha")
	_tick(5.5)
	ok(Cond.faint().state == "none" and Cond.location() == "wagon", "pobudka na podłodze wagonu")
	Cond.rest()
	ok(Cond.location() == "wagon", "poza postojem nie da się iść spać")
	r.station = 11
	r.phase = "stop"
	r.stopLeft = 60.0
	Cond.rest()
	var before_rest := Cond.stamina()
	_tick(2.0)
	ok(Cond.stamina() > before_rest + 10.0, "łóżko regeneruje")

	# --- Choroby i leki
	_fresh()
	r = Game.run
	Cond._start_illness()
	var ill := Cond.illness()
	ok(not ill.is_empty() and ill.has("cure"), "choroba")
	ok(not ill.known, "lek nieznany na start")
	var cure: String = ill.cure
	ok(not Cond.use_med(cure), "bez leku nie da się leczyć")
	var recs := Cond.machine_recipes("lab")
	ok(not recs.is_empty() and not recs[0].ok and String(recs[0].why).find("biochemik") >= 0, "laboratorium wymaga biochemika")
	Cond.learn_cure(ill.id)
	ok(Cond.illness().known, "pasażer zdradził sposób")
	r.v2.meds[cure] = 2
	ok(Cond.use_med(cure), "lek użyty")
	ok(Cond.illness().is_empty() or float(Cond.illness().severity) < float(ill.severity), "lek działa")
	r.v2.illness = {"id": "oparzenia", "severity": 1.0, "left": 2}
	var click_ill := float(Game.calc().click)
	r.v2.illness = {}
	var click_ok := float(Game.calc().click)
	ok(click_ill < click_ok, "oparzenia osłabiają klik")

	# --- Laboratorium i piec
	var bio: Dictionary = Game.make_passenger("biochemik")
	r.workers.append(Game._new_worker(bio))
	ok(Cond.lab_ok().ok, "biochemik w Albumie")
	Ext._inv_add("lisc", 10)
	r.items.ubrania = 5.0
	ok(Cond.machine_start("lab", "masc") or not Cond.known_cure("oparzenia"), "laboratorium rusza (gdy lek znany)")
	Cond.learn_cure("oparzenia")
	ok(Cond.machine_start("lab", "masc"), "maść w laboratorium")
	r.items.gwozdzie = 100.0
	r.items.sprezyny = 20.0
	ok(Cond.machine_start("piec", "czesci"), "piec rusza")
	var czesci0 := float(r.items.czesci)
	_tick(40.0, 0.5)
	ok(float(r.items.czesci) > czesci0, "piec oddał części")
	ok(int(r.v2.meds.get("masc", 0)) >= 1, "laboratorium oddało maść")

	# --- Prompt 6: lek na omdlenie, objawy choroby, test co kilka cykli
	_fresh()
	r = Game.run
	Cond.ensure()
	Game.meta.v2.faints = 3
	r.v2.stamina = 0.0
	r.v2.faint.cd = 0.0
	_tick(0.2)
	var need_bare := int(Cond.faint().need)
	ok(String(Cond.faint().med) == "" and need_bare == 18, "bez liści trzeba więcej (%d)" % need_bare)
	r.v2.faint = {"state": "none", "t": 0.0, "need": 0, "done": 0, "time": 0.0, "cd": 0.0}
	r.v2.meds["krople"] = 1
	r.v2.stamina = 0.0
	_tick(0.2)
	ok(String(Cond.faint().med) == "krople" and int(Cond.faint().need) == 6, "krople z kwiatu: połowa kliknięć")
	for i in 6:
		Cond.qte_click()
	ok(Cond.faint().state == "none" and int(r.v2.meds.krople) == 0, "krople zużyte przy ocuceniu")
	ok(not Cond.use_med("krople"), "kropli nie zażywa się z apteczki")
	var pd0 := Cond.punch_dur()
	r.v2.illness = {"id": "oparzenia", "severity": 0.8, "left": 3}
	ok(Cond.punch_dur() > pd0, "choroba spowalnia kasowanie")
	r.v2.illness = {}
	r.v2.cycle = 5
	r.v2.illNext = 7
	Cond._cycle_illness()
	ok(r.v2.illness.is_empty() and int(r.v2.illNext) == 7, "test choroby nie w każdym cyklu")
	r.v2.cycle = 7
	Cond._cycle_illness()
	ok(int(r.v2.illNext) >= 9 and int(r.v2.illNext) <= 10, "następny test za 2-3 cykle")
	# laboratorium: lekarz wystarczy; krople z liści i fiolki
	ok(not Cond.lab_ok().ok, "bez specjalisty laboratorium stoi")
	r.workers.append(Game._new_worker(Game.make_passenger("lekarz")))
	ok(Cond.lab_ok().ok, "lekarz prowadzi laboratorium")
	Ext._inv_add("lisc", 4)
	Ext._inv_add("fiolka", 1)
	ok(Cond.machine_start("lab", "krople"), "krople z kwiatu w laboratorium")
	_tick(40.0, 0.5)
	ok(int(r.v2.meds.get("krople", 0)) == 2, "laboratorium oddało krople")

	# --- Prompt 6: starsza pani na 2. przystanku i kwiat na peronie
	_fresh()
	r = Game.run
	ok(not Cond.flower_known(), "na start gracz nie wie o kwiecie")
	Cond.maybe_flower()
	var fl0 := 0
	for pk in r.v2.pickups:
		if String(pk.get("kind", "")) == "flower":
			fl0 += 1
	ok(fl0 == 0, "kwiaty nie rosną, zanim gracz o nich usłyszy")
	Cond._lady_arrive()
	ok(String(r.v2.lady.stage) == "wait", "2. przystanek: czekamy na zadrapanie")
	r.phase = "travel"
	_tick(5.0)
	ok(Cond.scratched() and String(r.v2.lady.stage) == "offer", "konduktor się drapie")
	var lady := {}
	for p in r.passengers:
		if bool(p.get("lady", false)):
			lady = p
	ok(not lady.is_empty() and bool(lady.chat), "starsza pani z wykrzyknikiem")
	var sp := Cond.speak(lady.id)
	ok(String(sp.text).find("żółto-fioletowy") >= 0 and String(sp.options[0].id) == "lady_take", "starsza pani mówi tekst autora")
	var lady_res := Cond.dialog_choose(lady.id, "lady_take")
	ok(bool(lady_res.close) and int(r.v2.meds.get("masc_kwiat", 0)) == 3 and Cond.flower_known(), "maść z kwiatem i wiedza o kwiecie")
	ok(Cond.use_med("masc_kwiat") and not Cond.scratched(), "maść goi zadrapanie")
	r.phase = "stop"
	var flower_id := Cond.spawn_flower()
	var lisc0 := Ext.inv_count("lisc")
	ok(Cond.collect_pickup(flower_id) and Ext.inv_count("lisc") >= lisc0 + 2.0, "kwiat z peronu daje liście")
	r.v2.lady = {"stage": "none", "t": 0.0, "pid": 0}
	Cond._lady_arrive()
	r.v2.lady.t = 0.0
	_tick(0.2)
	r.station = 3
	Cond.on_arrive("safe")
	ok(String(r.v2.lady.stage) != "offer", "nieodebraną maść pani wciska przy następnym przystanku")

	# --- Autokliker, turbo, dron
	_fresh({"v_auto": 1, "v_auto_rate": 2, "x_turbo": 1, "v_drone": 2})
	r = Game.run
	ok(is_equal_approx(Cond.auto_rate(), 3.0), "autokliker 3/s")
	var items_before := 0.0
	for k in r.items.keys():
		items_before += float(r.items[k])
	r.loot.clear()
	for p in r.passengers:
		p.ticket = false
	var tp: Dictionary = r.passengers[0]
	tp.ticket = true
	_tick(1.0)
	ok(Cond.punching().size() == 1 or not tp.ticket, "autokliker kasuje bilety")
	var items_after := 0.0
	for k in r.items.keys():
		items_after += float(r.items[k])
	ok(items_after <= items_before + 0.01, "autokliker nie zbiera łupu")
	ok(Cond.time_scale() == 1.0, "turbo wyłączone")
	Cond.toggle_turbo()
	ok(Cond.time_scale() == 3.0, "turbo ×3")
	var t0 := float(r.time)
	Game.tick(0.1)
	ok(is_equal_approx(float(r.time) - t0, 0.3), "czas gry ×3")
	Cond.toggle_turbo()
	r.v2.drone.cd = 0.0
	ok(Cond.drone_launch(), "dron startuje")
	_tick(6.0)
	var scan := Cond.drone_scan()
	ok(scan.has("stations") and scan.stations.size() == 2, "dron widzi 2 stacje")
	ok(not Cond.drone_ready(), "dron się ładuje")

	# --- Handel, dziennik, cykl, banknoty
	_fresh()
	r = Game.run
	r.station = 2
	r.v2.plan["3"] = {"kind": "safe", "trader": true}
	r.t = 999.0
	_tick(0.2)
	ok(r.phase == "stop" and int(r.station) == 3, "postój na 3. przystanku")
	ok(Cond.trade_open() and Cond.trade_offers().size() >= 4, "handlarz na postoju")
	r.items.pieniadze = 1000.0
	var off: Dictionary = Cond.trade_offers()[0]
	ok(Cond.trade_buy(off.oid) and off.sold, "zakup u handlarza")
	ok(not Cond.journal_unlocked(), "dziennik zamknięty przed stacją 6")
	r.station = 5
	r.phase = "travel"
	r.t = 999.0
	_tick(0.2)
	ok(int(r.station) == 6 and Cond.journal_unlocked(), "dziennik od stacji 6")
	var c6 := Cond.cycle()
	r.phase = "travel"
	r.t = 999.0
	_tick(0.2)
	ok(int(r.station) == 7 and Cond.cycle() == c6 + 1, "nowy dzień na drugim przystanku cyklu (stacja 7)")
	ok(Cond.day_half(3) == "work" and Cond.day_half(6) == "home", "do pracy i z powrotem")
	ok(Cond.journal()[0].total == 3 and int(Cond.journal()[0].locked) >= 1, "dziennik: 3 strony na start")
	Game.meta.upgrades.v_journal = 2
	ok(Cond.journal()[0].total == 5, "Gruby dziennik dokłada strony")
	var j := Cond.journal()
	ok(j.size() == 5, "dziennik: 5 przystanków")
	var cash_bn := float(r.items.pieniadze)
	Cond.maybe_banknote("mosiadz", 1000.0)
	ok(Cond.banknotes().size() >= 1, "banknot w kolekcji")
	ok(is_equal_approx(float(r.items.pieniadze), cash_bn), "banknot nie jest pieniądzem")
	ok(Cond.banknote_defs().size() == Cond.banknotes().size(), "kolekcja pokazuje tylko znane banknoty")
	var fw := Cond.banknote_world("far4821")
	ok(String(fw.name) != "" and fw.name == Cond.banknote_world("far4821").name and fw.name != Cond.banknote_world("far77").name, "daleki świat ma stałą, własną nazwę")
	ok(String(Cond.banknote_world("sol").name) != "sol", "banknot ze świata pasażera ma nazwę")
	Game.meta.v2.banknotes["far123_5"] = 1
	var has_far := false
	for d in Cond.banknote_defs():
		if bool(d.far):
			has_far = true
	ok(has_far, "banknot z dalekiego świata w kolekcji")

	# --- Demon: Echa i kości
	_fresh()
	r = Game.run
	var e0 := int(Game.meta.echoes)
	r.demonVisits = 1
	r.demon = {"stage": "reward"}
	Game.leave_demon()
	ok(int(Game.meta.echoes) == e0 + 5, "+5 Ech za pierwszą wizytę")
	Game.meta.upgrades.v_traveler = 5
	Game.meta.upgrades.v_dice = 5
	var dice := [6, 6]
	Cond.adjust_dice(dice)
	ok(int(dice[0]) <= 6 and int(dice[1]) <= 6, "kości po przerzucie")
	ok(Game.meta_cost(Data.find_by_id(Data.meta_upgrades, "v_meat")) > 0, "węzeł v_meat istnieje")

	# --- Ładunek: technika, inżynieria, nauka
	_fresh()
	r = Game.run
	Game.meta.v2.found["scientist"] = true
	for t in Game.BASE_TOPICS:
		Game.meta.knowledge[t] = true
	var ing: Dictionary = Game._new_worker(Game.make_passenger("inzynier"))
	ing.level = 2
	r.workers = [ing]
	var klucz := Data.find_by_id(Data.train_parts, "klucz")
	ok(Game.part_block(klucz).find("nauka") >= 0, "Ładunek wymaga nauki")
	r.workers.append(Game._new_worker(Game.make_passenger("uczony")))
	ok(Game.part_block(klucz) == "", "z uczonym Ładunek do zbudowania")
	ok(klucz.base.has("czesci"), "Ładunek wymaga części")

	# --- Naukowiec na 22. przystanku i karteczka
	_fresh()
	r = Game.run
	var kl := Data.find_by_id(Data.train_parts, "klucz")
	ok(not Cond.explosion_known() and not Cond.part_visible("klucz"), "Ładunek ukryty przed karteczką")
	ok(Game.part_block(kl).find("możliwe") >= 0, "Ładunek nie do zbudowania przed karteczką")
	var tu_ok := true
	Game.meta.knowledge["nauka"] = true
	for f in Data.story.fragments:
		if String(f.get("gate", {}).get("needFlag", "")) == "explosion" and Game.next_fragment() != null and String(Game.next_fragment().id) == String(f.id):
			tu_ok = false
	ok(tu_ok, "fragmenty o wybuchu czekają na karteczkę")
	for p in r.passengers:
		p.ticket = false
	r.station = 21
	r.phase = "travel"
	r.t = 999.0
	_tick(0.2)
	var sci := {}
	for p in r.passengers:
		if bool(p.get("scientist", false)):
			sci = p
	ok(int(r.station) == 22 and not sci.is_empty() and sci.ticket, "naukowiec wsiada na 22. przystanku z biletem")
	ok(int(sci.get("wagon", -1)) == Cond.wagon(), "naukowiec w wagonie konduktora")
	Game.remove_random_passengers(999)
	ok(r.passengers.has(sci), "naukowiec nie znika na czarnym przystanku")
	Game.add_passengers(3)
	for p in r.passengers:
		if not bool(p.get("scientist", false)):
			p.ticket = false
	ok(not Game.photo(sci.id) and r.passengers.has(sci), "naukowca nie da się sfotografować")
	Game.meta.upgrades.v_auto = 1
	Game.meta.upgrades.v_auto_tickets = 1
	_tick(2.0)
	ok(sci.ticket and Cond.punching().is_empty(), "autokliker nie kasuje naukowca")
	Game.meta.upgrades.v_auto = 0
	Game.meta.upgrades.k_batch = 2
	var other: Dictionary = r.passengers[r.passengers.size() - 2]
	other.ticket = true
	other.wagon = Cond.wagon()
	ok(Cond.punch_start(sci.id), "kasujesz bilet naukowca")
	Cond.punch_start(other.id)
	_tick(3.2)
	ok(Cond.scene_active() and Cond.scene().stage == "grab", "scena: łapie za rękę")
	ok(String(Cond.scene().text) == "Tylko w tobie jest nadzieja.", "słowa naukowca dosłownie")
	ok(not Game.clickable(), "w scenie nie da się klikać")
	var tt := float(r.time)
	_tick(3.1)
	ok(Cond.scene().stage == "dark" and float(r.time) == tt, "gasną światła, gra stoi")
	var extra: Dictionary = r.passengers[r.passengers.size() - 1]
	extra.ticket = true
	_tick(1.1)
	ok(not Cond.scene_active() and not r.passengers.has(sci), "światła wracają, naukowca nie ma")
	ok(Cond.tickets_paused(), "nowe bilety wstrzymane do karteczki")
	var got_note := [false]
	var cb := func(kind, _info): if kind == "note": got_note[0] = true
	Bus.v2_event.connect(cb)
	_tick(0.5)
	ok(not got_note[0], "karteczka dopiero po skasowaniu wszystkich biletów")
	Cond.set_wagon(int(extra.wagon))
	Cond.punch_start(extra.id)
	_tick(3.5)
	ok(got_note[0] and Cond.explosion_known(), "karteczka w kieszeni: wybuch jest możliwy")
	Bus.v2_event.disconnect(cb)
	ok(Cond.part_visible("klucz") and Game.part_block(kl).find("możliwe") < 0, "Ładunek odkryty po karteczce")
	ok(Cond.found_notes().size() == 1 and String(Cond.found_notes()[0].back) == "Szukaj więcej notek.", "notatka: z tyłu „Szukaj więcej notek.”")

	# --- Dłuższy postój dla pracowników i pokój (Prompt 4)
	_fresh({}, true)
	r = Game.run
	ok(Cond.room_open(), "na starcie pokój otwarty")
	Cond.go("pokoj")
	_tick(15.0)
	r.t = 999.0
	_tick(0.2)
	ok(int(r.station) == 2 and not Cond.room_open() and Cond.location() == "wagon", "po zawrocie pokój się zamyka, gracz wraca do wagonu")
	var locked := [false]
	var cb_lock := func(kind, _i): if kind == "room_locked": locked[0] = true
	Bus.v2_event.connect(cb_lock)
	Cond.go("pokoj")
	Bus.v2_event.disconnect(cb_lock)
	ok(locked[0] and Cond.location() == "wagon", "pokój zamknięty: komunikat")
	ok(Cond.is_worker_station(11) and Cond.is_worker_station(21) and not Cond.is_worker_station(10) and not Cond.is_worker_station(12), "postój dla pracowników co 10 przystanków (11, 21…)")
	r.station = 10
	r.phase = "travel"
	r.t = 999.0
	r.demon = null
	_tick(0.2)
	if r.phase == "demon":
		r.demon = null
		r.phase = "travel"
		r.station = 10
		r.t = 999.0
		_tick(0.2)
	ok(int(r.station) == 11 and Cond.worker_stop() and Cond.room_open(), "przystanek 11: dłuższy postój, pokój otwarty")
	ok(float(r.stopDur) >= float(Game.S.stopDur) * 2.9, "postój dla pracowników trwa dłużej")
	Cond.go("pokoj")
	ok(Cond.location() == "pokoj", "wejście do pokoju [K]")
	_tick(float(r.stopLeft) + 0.5, 0.5)
	ok(r.phase == "travel" and Cond.location() == "wagon", "po postoju gracz wraca do wagonu")

	# --- Kartki do znalezienia wszędzie
	if Cond.notes_left():
		var n0 := Cond.notes().size()
		var pid := Cond.spawn_pickup("wagon")
		ok(Cond.pickups_here().size() >= 1, "kartka leży w wagonie")
		ok(Cond.collect_pickup(pid) and Cond.notes().size() == n0 + 1, "kartka z wagonu znaleziona")
		r.x.window.open = true
		r.phase = "travel"
		Ext._spawn_flyer("note")
		var fid = r.x.flyers[r.x.flyers.size() - 1].id
		Ext.click_flyer(fid, 0, 0)
		ok(Cond.notes().size() == n0 + 2, "kartka złapana za otwartym oknem")
		var expl_gated := true
		for d in Data.story.get("conductorNotes", []):
			if String(d.get("needFlag", "")) == "explosion" and bool(Game.meta.v2.found.get(String(d.id), false)):
				expl_gated = false
		ok(expl_gated, "kartki o wybuchu dopiero po naukowcu")
	else:
		print("(kartek poprzednich konduktorów jeszcze nie ma w danych — pomijam)")

	# --- Prompt 5: klikanie, energia, pech, rozmowy, pomoc
	_fresh()
	r = Game.run
	var items0 := 0.0
	for k in r.items.keys():
		items0 += float(r.items[k])
	for i in 30:
		Game.click_car(0, 0)
	var items1 := 0.0
	for k in r.items.keys():
		items1 += float(r.items[k])
	ok(is_equal_approx(items0, items1), "klikanie pustego wagonu nic nie daje")
	ok(Game.compute_offline() == null, "nic nie zbiera się podczas nieobecności")
	# ptak zabity, choć jest mięso → pech na kolejne rzuty
	r.items.mieso = 10.0
	r.x.window.open = true
	Ext._spawn_flyer("bird")
	Ext.click_flyer(r.x.flyers[r.x.flyers.size() - 1].id, 0, 0)
	ok(Cond.pech_rolls() >= 1, "zabicie ptaka przy mięsie daje pecha")
	var rolls0 := Cond.pech_rolls()
	r.demon = {"stage": "rolled", "traitors": []}
	r.demonVisits = 3
	Game.roll_dice()
	ok(Cond.pech_rolls() == rolls0 - 1, "pech obniża wynik następnego rzutu")
	r.demon = null
	# rozmowa z wykrzyknikiem i pomoc
	var hp: Dictionary = r.passengers[1]
	hp.ticket = false
	hp.need = {"item": "pieniadze", "n": 5, "t": 40.0}
	ok(Game.view().passengers.any(func(e): return e.id == hp.id and e.exclaim), "wykrzyknik nad głową przy prośbie")
	ok(Cond.helps().size() >= 1, "prośba w zakładce Pomoc")
	var dlg := Cond.speak(hp.id)
	ok(dlg.kind == "need" and dlg.options.size() >= 2, "rozmowa o prośbie")
	r.items.pieniadze = 100.0
	var res := Cond.dialog_choose(hp.id, "give")
	ok(hp.need == null and bool(res.close), "pomoc pasażerowi z rozmowy")
	var cp: Dictionary = r.passengers[2]
	cp.chat = true
	ok(Cond.speak(cp.id).kind == "chat", "pasażer chce porozmawiać")
	ok(String(Cond.dialog_choose(cp.id, "talk").text) != "" and not bool(cp.chat), "rozmowa na dole ekranu")
	# energia życiowa zostaje jako Echa
	Cond.add_energy(100)
	ok(Cond.energy_echoes() >= 4, "energia życiowa daje Echa")
	# autokliker otwiera okno (późniejsze ulepszenie)
	Game.meta.upgrades.v_auto = 1
	Game.meta.upgrades.v_auto_window = 1
	r.phase = "travel"
	r.x.window.open = false
	r.x.window.threatOn = false
	r.x.window.cool = 30.0
	_tick(1.5)
	ok(bool(r.x.window.open), "autokliker otwiera okno, gdy spokojnie")
	r.x.window.threatOn = true
	_tick(1.5)
	ok(not bool(r.x.window.open), "i zamyka, gdy coś nadciąga")

	# --- Barmańskie oko
	_fresh()
	r = Game.run
	var gp: Dictionary = r.passengers[0]
	var stories: Array = Data.x.c.get("stowaways", [])
	gp.stow = stories[0].id
	var st1 := Ext.stow_story(gp.id)
	ok(String(st1.get("hunch", "")) != "", "przeczucie przy gapowiczu")
	ok(Ext.stow_story(gp.id).hunch == st1.hunch, "przeczucie stałe dla gapowicza")

	# --- Drzewko
	Game.meta = Game.new_meta()
	Game.meta.echoes = 100
	ok(not Prog.can_buy("v_auto").ok, "autokliker zablokowany przed demonem")
	Game.meta.stats.demonVisits = 4
	ok(not Prog.can_buy("v_auto").ok, "autokliker jeszcze zablokowany po 4. scenie z demonem")
	Game.meta.stats.demonVisits = 5
	ok(Prog.can_buy("v_auto").ok, "autokliker po 5. scenie z demonem")
	var hidden_ok := true
	for n in Prog.nodes():
		if String(n.id) in ["m_offline", "a_loot", "v_auto_tickets", "v_auto_kids"]:
			hidden_ok = false
	ok(hidden_ok, "bez nagród offline i bez automatu łupu w drzewku")
	ok(Prog.buy("v_auto") and Prog.level("v_auto") == 1, "zakup autoklikera")
	ok(not Prog.can_buy("x_turbo").ok, "turbo zablokowane w 1. pętli")
	Game.meta.loops = 1
	ok(Prog.can_buy("x_turbo").ok, "turbo w 2. pętli")
	var branches := {}
	for b in Prog.branches():
		branches[b.id] = true
	var orphan := ""
	for n in Prog.nodes():
		if not n.has("branch") or not branches.has(String(n.branch)):
			orphan = n.id
	ok(orphan == "", "każdy węzeł ma gałąź (%s)" % orphan)

	# --- Zapis i wczytanie (bez plików)
	_fresh({"v_wagons": 2})
	r = Game.run
	r.v2.meds["masc"] = 3
	r.v2.illness = {"id": "goraczka", "severity": 0.5, "left": 2}
	Cond.set_wagon(2)
	var text := Save.serialize()
	var data = Save._normalize(JSON.parse_string(text), "")
	ok(typeof(data.run.v2.wagon) == TYPE_INT and int(data.run.v2.wagon) == 2, "wagon po wczytaniu to int")
	ok(typeof(data.run.passengers[0].wagon) == TYPE_INT, "wagon pasażera to int")
	ok(int(data.run.v2.meds.masc) == 3 and String(data.run.v2.illness.id) == "goraczka", "leki i choroba zapisane")
	Game.run = data.run
	Game.resume()
	_tick(1.0)
	ok(Cond.wagon() == 2 and Game.view().v2.wagons == 3, "gra działa po wczytaniu")

	# --- Ustawienia i klawisze
	ok(Settings.actions().size() >= 13, "akcje klawiszy")
	ok(InputMap.has_action("turbo") and InputMap.has_action("zapisz"), "akcje turbo i zapisz")
	var k := InputEventKey.new()
	k.physical_keycode = KEY_Y
	var old_key := Settings.key_text("turbo")
	Settings.rebind("turbo", k)
	ok(Settings.key_text("turbo") != old_key, "zmiana klawisza")
	Settings.reset_keys()
	ok(Settings.key_text("turbo") == old_key, "reset klawiszy")


# ---------------------------------------------------------------- Prompt 7: pasażerowie

func _prompt7() -> void:
	_fresh()
	var r = Game.run
	ok(r.passengers.size() >= 40, "P7: 40 pasażerów na start (jest %d)" % r.passengers.size())
	ok(int(Game.S.capacity) >= 40 and int(Game.S.capacity) <= 200, "P7: pojemność między 40 a 200 (%d)" % int(Game.S.capacity))
	Game.meta.upgrades["v_wagons"] = 4
	Game.meta.upgrades["v_seats"] = 0
	Game.calc()
	ok(int(Game.S.capacity) <= 200, "P7: limit pociągu 200 nawet z wagonami (%d)" % int(Game.S.capacity))
	Game.meta.upgrades.erase("v_wagons")
	Game.calc()
	var named := true
	var eras := {}
	for p in r.passengers:
		if not String(p.name).begins_with("Pasażer"):
			named = false
		eras[int(p.look.get("era", 0))] = true
	ok(named, "P7: pasażerowie bez imion (numer w pętli)")
	ok(eras.size() >= 5, "P7: różne style ubrań (%d stylów)" % eras.size())
	ok(Game.meat_price() >= 10, "P7: cena mięsa w małych kawałkach (%d za osobę)" % Game.meat_price())
	# danina: demon nic nie dobiera sam
	r.phase = "demon"
	r.demon = {"stage": "tribute", "need": 3, "hunger": 1.0, "meat": {"accepted": false, "per": 40}, "traitors": [], "line": ""}
	var n0: int = r.passengers.size()
	Game.demon_act("pay", {"ids": [r.passengers[0].id], "meat": 0, "bound": 0})
	ok(n0 - r.passengers.size() == 1 and int(r.demon.get("short", 0)) == 2, "P7: oddany tylko wybrany, brak 2 idzie do rozliczenia")
	_fresh()
	r = Game.run
	# automat daniny płaci wyłącznie mięsem
	r.phase = "demon"
	r.demon = {"stage": "rolled", "mode": "tribute", "need": 2, "hunger": 1.0, "meat": {"accepted": true, "per": 40}, "traitors": [], "line": ""}
	r.items.mieso = 10.0
	ok(not Game.auto_pay() and r.passengers.size() >= 40, "P7: automat nie oddaje ludzi, gdy brakuje mięsa")
	r.items.mieso = 100.0
	var np: int = r.passengers.size()
	ok(Game.auto_pay() and r.passengers.size() == np and float(r.items.mieso) < 100.0, "P7: automat płaci mięsem")
	_fresh()
	r = Game.run
	# notes: oznaczenia i wyrzucanie
	var p: Dictionary = r.passengers[0]
	ok(Cond.throw_off(p.id).is_empty(), "P7: bez oznaczenia nie da się wyrzucić")
	ok(Cond.pax_mark(p.id, "liar"), "P7: zaznaczenie kłamcy w notesie")
	var resp0 := Ext.respect()
	p.liar = false
	p.traitor = false
	var res := Cond.throw_off(p.id)
	ok(not res.is_empty() and not bool(res.guilty) and Ext.respect() < resp0 - 2.0, "P7: wyrzucenie niewinnego mocno obniża szacunek")
	ok(Cond.useful({"job": "inzynier"}) and not Cond.useful({"job": "pomocnik"}), "P7: inżynier jest przydatny (gwiazdka)")
	# kłamca w prośbie
	var q: Dictionary = r.passengers[1]
	q.need = {"item": "pieniadze", "n": 3, "t": 40.0, "lie": true}
	r.items.pieniadze = 50.0
	ok(Game.give_need(q.id) and bool(q.marks.get("liar", false)) and q.need == null, "P7: kłamca dostaje i trafia do notesu")
	ok(int(Game.meta.v2.get("liarJobs", {}).get(String(q.job), 0)) >= 1 and Cond.liar_pattern() != "", "P7: wzór kłamców (fach) zapamiętany")
	# zdrajcy: najwyżej 6
	for pp in r.passengers.slice(0, 6):
		pp.traitor = true
	ok(not Cond.traitor_room(), "P7: najwyżej 6 zdrajców")
	r.passengers.append(Game.make_passenger())
	Ext.on_black(1)
	ok(Cond.traitor_count() == 6, "P7: po czarnej stacji dalej 6 zdrajców")
	r.x.respect = 10.0
	ok(Cond.traitor_mul() > 1.0, "P7: niski szacunek to więcej zdrajców")
	r.x.respect = 80.0
	ok(Cond.traitor_mul() < 1.0, "P7: wysoki szacunek to mniej zdrajców")
	# gapowicz: wyrzucenie bez skutków u demona, przygarnięcie kosztuje mięso albo czas
	_fresh()
	r = Game.run
	var stories: Array = Ext._lines(["stowaways"])
	var g1: Dictionary = r.passengers[0]
	g1.stow = stories[0].id
	Ext.judge(g1.id, false)
	ok(not Cond.collect_blocked(), "P7: wyrzucenie gapowicza bez skutków ze strony demona")
	var yes := 0
	var blocked := 0
	for k in 40:
		var g: Dictionary = r.passengers[k + 1]
		g.stow = stories[0].id
		r.items.mieso = 100.0
		r.v2.noCollect = 0.0
		Ext.judge(g.id, true)
		if Cond.collect_blocked():
			blocked += 1
		elif float(r.items.mieso) < 100.0:
			yes += 1
			ok(absf(float(r.items.mieso) - 90.0) < 0.01, "P7: 1 sekunda = 10 kawałków mięsa")
		if r.passengers.size() < 45:
			r.passengers.append(Game.make_passenger())
	ok(yes > 5 and blocked > 5, "P7: demon zgadza się mniej więcej w połowie (%d tak, %d nie)" % [yes, blocked])
	r.v2.noCollect = 30.0
	var loot0: int = r.loot.size()
	r.loot.append({"id": 9999, "item": "kartki", "qty": 3.0, "u": 0.5, "v": 0.5, "ttl": 10.0, "age": 0.0})
	Game.click_loot(9999, null, null)
	ok(r.loot.size() == loot0 + 1, "P7: gdy demon zabrał czas, nie da się zbierać")
	r.loot.clear()
	_tick(31.0, 0.5)
	ok(not Cond.collect_blocked(), "P7: czas wraca")
	# nagrody od gapowiczów: echo w ok. 8%
	var echo := 0
	var items := 0
	for k in 400:
		var t := Game.make_passenger()
		t.stowTaken = true
		r.passengers = [t]
		var eb := int(r.echoBonus)
		var before := float(r.items.osobliwosci) + float(r.items.zloto) + float(r.items.film)
		Cond._stow_thanks()
		if int(r.echoBonus) > eb:
			echo += 1
		elif float(r.items.osobliwosci) + float(r.items.zloto) + float(r.items.film) > before:
			items += 1
	ok(echo >= 14 and echo <= 54, "P7: punkt do ulepszeń od gapowicza rzadko, ok. 8%% (%d/400)" % echo)
	ok(items > 40, "P7: rzadkie przedmioty od gapowiczów (%d/400)" % items)
	# dioda kasownika
	_fresh()
	r = Game.run
	var kinds := {}
	for k in 300:
		kinds[Cond.ticket_kind({})] = true
	ok(kinds.has("none") and kinds.has("home") and kinds.has("paid"), "P7: trzy stany diody")
	var red: Dictionary = r.passengers[0]
	red.ticket = true
	red.ticketKind = "none"
	var e0 := Cond.energy()
	Ext.punch(red.id, null, null)
	ok(red.get("stow") != null and Cond.energy() == e0 and Cond.led_state() == "red", "P7: czerwona dioda: brak sekundy, gapowicz")
	var yel: Dictionary = r.passengers[1]
	yel.ticket = true
	yel.ticketKind = "home"
	Ext.punch(yel.id, null, null)
	ok(bool(yel.get("goingHome", false)) and Cond.led_state() == "yellow", "P7: żółta dioda: wraca do domu")
	var n1: int = r.passengers.size()
	ok(Cond.leave_home() == 1 and r.passengers.size() == n1 - 1, "P7: wraca do domu i wysiada na przystanku")
	# 17. przystanek: zegarek i handel
	_fresh()
	r = Game.run
	ok(not Cond.trade_unlocked(), "P7: handel z pasażerami zamknięty na starcie")
	var probe: Dictionary = r.passengers[0]
	ok(not Cond.trade_need(probe), "P7: bez rozmowy na 17. przystanku nie ma próśb handlowych")
	r.station = 17
	Cond._bear_arrive()
	var bear := Ext._passenger(int(r.v2.bearPid))
	ok(not bear.is_empty() and bool(bear.get("bear", false)) and int(bear.look.era) == 9, "P7: mężczyzna w niedźwiedzim polarze wsiada")
	var sp := Cond.speak(bear.id)
	ok(String(sp.get("kind", "")) == "bear" and sp.options.size() >= 1, "P7: rozmowa o zegarku")
	Cond.dialog_choose(bear.id, "bear_ask")
	Cond.dialog_choose(bear.id, "bear_what")
	sp = Cond.speak(bear.id)
	ok(String(sp.text).contains("czasu"), "P7: chce czasu (darmowych przejazdów)")
	Cond.dialog_choose(bear.id, "bear_no")
	ok(Cond.trade_unlocked() and not bool(Game.meta.v2.get("watch", false)), "P7: „nie” też odblokowuje handel, ale bez sekretu")
	var got := false
	for k in 30:
		probe.need = null
		if Cond.trade_need(probe):
			got = true
			break
	ok(got, "P7: po rozmowie są prośby handlowe")
	probe.need = {"kind": "food", "item": "mieso", "n": 20, "t": 45.0}
	r.items.mieso = 50.0
	var money0 := float(r.items.pieniadze)
	var tr := Cond.dialog_choose(probe.id, "sell_meat")
	ok(float(r.items.pieniadze) > money0 and absf(float(r.items.mieso) - 30.0) < 0.01, "P7: sprzedaż mięsa głodnemu")
	probe.need = {"kind": "food", "item": "mieso", "n": 20, "t": 45.0}
	ok(Cond.food_price(probe, true) > Cond.food_price(probe, false), "P7: kanapka (lepsza jakość) warta więcej niż mięso")
	# dziennik: wpis dopiero po kliknięciu wykrzyknika
	var pj: Dictionary = r.passengers[2]
	Game.meta.v2.journalOpen = true
	ok(not r.v2.get("paxLog", {}).has(str(int(pj.id))), "P7: bez kliknięcia nie ma wpisu")
	pj.chat = true
	Cond.speak(pj.id)
	ok(r.v2.paxLog.has(str(int(pj.id))) and String(r.v2.paxLog[str(int(pj.id))].text).contains("Pochodzi"), "P7: wpis w dzienniku: kim jest i skąd")
