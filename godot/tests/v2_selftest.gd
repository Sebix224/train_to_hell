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
	# Stare testy sprawdzają rzeczy bez tabeli życia (odpowiedź autorki: fabuła rozłożona na życia) i bez odstępów
	# między krokami zakończenia. Tabela i odstęp mają własny test na końcu (_lives_table).
	var keep_lives = Data.v2.get("lives")
	var keep_gap = Data.v2.ending.get("stepGap")
	var keep_emp = Data.v2.allies.get("empathy")
	var keep_l0 = Data.v2.life0.get("on")
	# życie 0 (samouczek z duchem) ma własny test (_life0); stare testy zaczynają od razu od 1. życia
	Data.v2.life0.on = false
	Data.v2.lives = {}
	Data.v2.ending.stepGap = 0
	# odpowiedź autorki: nie każdy może być sojusznikiem; stare testy zakładają, że każdy się zgadza (własny test niżej)
	Data.v2.allies.empathy = 1.0
	# rzadkie mini jumpscare'y losują co klatkę; stare testy liczą na stałą kolejność losowania (własny test niżej)
	var keep_scare := float(Data.v2.scares.every)
	Data.v2.scares.every = 0.0
	# ciemność w pociągu też losuje co klatkę i zabiera ludzi (własny test niżej)
	var keep_dark := float(Data.v2.dark.every)
	Data.v2.dark.every = 0.0
	# myśli konduktora (raz na grę, w kolejce) mają własny test na końcu (_thoughts)
	var keep_th = Data.story.get("thoughts", [])
	Data.story.thoughts = []
	_run_all()
	Data.story.thoughts = keep_th
	Data.v2.scares.every = keep_scare
	Data.v2.lives = keep_lives
	Data.v2.ending.stepGap = keep_gap
	Data.v2.allies.empathy = keep_emp
	_lives_table()
	_people_pool()
	Data.v2.life0.on = keep_l0
	_life0()
	_pets_scares()
	_dark(keep_dark)
	_sci_talk()
	_doc_talk()
	_cold()
	_curios()
	_body()
	_sleep()
	_pickables()
	_radio(keep_dark)
	_thoughts()
	_parts_10_11()
	_madman()
	_pacing()
	_extra()
	print("WYNIK: %s (%d sprawdzeń, %d błędów)" % ["OK" if errors == 0 else "BŁĘDY", checks, errors])
	get_tree().quit(1 if errors > 0 else 0)


## Świeża gra. Domyślnie pociąg już zawrócił (turn = false), żeby testy mogły ustawiać numer przystanku.
## Autorka, 18 grudnia: senność, objawy, sen z przespanymi przystankami (więcej daniny u demona), serum, tabletki z kofeiną.
func _sleep() -> void:
	_fresh()
	var v = Game.run.v2
	ok(not Cond.sleep_on(), "1. życie: bez senności")
	Game.meta.loops = 1
	v.erase("l0")
	ok(Cond.sleep_on() and Cond.sleepy() == 0.0, "od 2. życia senność od zera")
	Game.run.phase = "travel"
	v.sleepy = 80.0
	var ps: Dictionary = Cond._ps()
	ps.lidsT = 0.05
	Cond._tick_sleep(0.1, 0.1)
	ok(float(ps.get("lids", 0.0)) > 0.0 and not Cond.on_click() and Cond.pstate().lids >= 0.0, "powieki opadają, klik nie trafia")
	ps.lids = 0.0
	v.sleepy = 99.99
	Cond._tick_sleep(1.0, 1.0)
	ok(Cond.sleeping() and bool(v.sleep.forced) and not Cond.can_act() and Cond.time_scale() > 1.0, "przy pełnej senności zasypia tam, gdzie stoi; czas leci szybciej")
	Game.run.phase = "stop"
	var bp: Dictionary = Game.make_passenger("", false)
	bp.board = true
	bp.ticket = true
	Game.run.passengers.append(bp)
	ok(not Cond.train_closed(), "śpiący nie kasuje: pociąg odjeżdża bez skasowanych biletów")
	Game.run.passengers.erase(bp)
	Game.run.phase = "travel"
	var n := int(v.sleep.left)
	for i in n - 1:
		Cond.sleep_arrive("safe")
	ok(Cond.sleeping(), "śpi przez kilka przystanków")
	Cond.sleep_arrive("safe")
	ok(not Cond.sleeping() and Cond.can_act() and Cond.sleep_debt() == n and bool(Game.meta.v2.get("sleptOnce", false)), "budzi się; przespane przystanki (%d) to dług u demona" % n)
	# serum to zastrzyk (autorka, 19 grudnia): sekunda animacji, potem sen tylko do następnego przystanku
	v.sleepy = 40.0
	v.meds["serum_sen"] = 1
	ok(Cond.use_med("serum_sen") and Cond.pstate().get("needle", 0.0) >= 0.0 and not Cond.sleeping() and not Cond.can_act(), "serum: najpierw zastrzyk (animacja)")
	Cond._tick_sleep(0.6, 0.6)
	ok(not Cond.sleeping(), "zastrzyk trwa sekundę")
	Cond._tick_sleep(0.6, 0.6)
	ok(Cond.sleeping() and bool(v.sleep.serum) and int(v.sleep.left) == 1 and int(v.meds.serum_sen) == 0, "serum: sen do następnego przystanku")
	Cond.sleep_arrive("safe")
	ok(not Cond.sleeping() and Cond.sleepy() == 0.0 and Cond.sleep_debt() == n, "po serum bez długu i bez senności")
	# demon budzi śpiącego i chce więcej
	v.sleepy = 40.0
	Cond.rest()
	ok(Cond.sleeping() and not bool(v.sleep.serum), "bez serum: długi sen")
	Cond.sleep_arrive("demon")
	ok(not Cond.sleeping() and Cond.sleep_debt() == n + 1, "demon budzi śpiącego")
	# tabletki z kofeiną: przepis z kartki kn_sen, senność spada, każda następna słabiej
	ok(not Cond.recipe_known("tabl_kof"), "bez kartki nie ma przepisu na tabletki")
	Game.meta.v2.found["kn_sen"] = true
	ok(Cond.recipe_known("tabl_kof"), "kartka kn_sen uczy przepisu na tabletki z kofeiną")
	var tk := Cond.machine_recipes("lab").filter(func(e): return String(e.get("id", e.get("def", {}).get("id", ""))) == "tabl_kof")
	ok(not tk.is_empty() and (Cond.lab_ok().ok or not String(tk[0].get("why", "")).contains("lekarz")), "tabletki bez sojusznika (autorka, 19 grudnia)")
	v.sleepy = 90.0
	v.meds["tabl_kof"] = 2
	Cond.use_med("tabl_kof")
	var a := 90.0 - Cond.sleepy()
	v.sleepy = 90.0
	Cond.use_med("tabl_kof")
	var b := 90.0 - Cond.sleepy()
	ok(a > 0.0 and b > 0.0 and b < a, "tabletki zmniejszają senność, następna słabiej (%.0f, %.0f)" % [a, b])
	v.meds["serum_sen"] = 1
	v.sleepy = 40.0
	Cond.rest()
	ok(Cond.sleeping() and not bool(v.sleep.serum) and int(v.meds.serum_sen) == 1, "łóżko nie bierze serum samo")


## Autorka, 19 grudnia: każdą rzecz do podniesienia da się podnieść (tabele znalezisk i walizki).
func _pickables() -> void:
	_fresh()
	var bad := []
	for t in Data.loot_tables.keys():
		for e in Data.loot_tables[t]:
			var id := String(e.id)
			if not Data.items.has(id):
				bad.append(t + ":" + id)
				continue
			var was := float(Game.run.items.get(id, 0.0))
			Game.collect_loot({"item": id, "qty": 1.0, "u": 0.5, "v": 0.5}, 0, 0)
			if float(Game.run.items.get(id, 0.0)) <= was:
				bad.append(t + ":" + id)
	var pool: Array = Cond.suit_rule("pool", [[]])
	for tier in pool:
		for e in tier:
			if Cond._suit_give(e) == "":
				bad.append("walizka:" + String(e.id))
	ok(bad.is_empty(), "wszystkie znaleziska i rzeczy z walizek da się podnieść %s" % str(bad))


## Testy w osobnych plikach (tests/extra/*.gd, funkcja run(t), gdzie t to ten test: t.ok, t._fresh, t._tick, t._ally_with),
## żeby kilka zmian robionych naraz nie zderzało się w tym pliku. Pliki idą w kolejności nazw.
func _extra() -> void:
	var dir := DirAccess.open("res://tests/extra")
	if dir == null:
		return
	var names: Array = []
	for f in dir.get_files():
		if String(f).ends_with(".gd"):
			names.append(String(f))
	names.sort()
	for f in names:
		var sc = load("res://tests/extra/" + f)
		if sc == null or not (sc is GDScript) or not sc.can_instantiate():
			ok(false, "nie wczytano tests/extra/" + f + " (błąd w skrypcie)")
			continue
		var o = sc.new()
		if o.has_method("run"):
			o.run(self)
		else:
			ok(false, "tests/extra/%s bez funkcji run(t)" % f)


func _fresh(upgrades: Dictionary = {}, keep_start: bool = false) -> void:
	Game.meta = Game.new_meta()
	for k in upgrades.keys():
		Game.meta.upgrades[k] = upgrades[k]
	Game.start_run({"pet": "dog"})
	if not keep_start:
		Game.run.turn = false
		Game.run.phase = "travel"


## Odpowiedź autorki: Albumu nie ma; kto uczy robić rzeczy, jest sojusznikiem (tu: wpis sojusznika z fachem).
func _ally_with(job: String) -> Dictionary:
	var p: Dictionary = Game.make_passenger(job)
	Cond.allies().append({"pid": int(p.id), "a": "", "b": "", "look": (p.look as Dictionary).duplicate(true), "name": "", "bg": "black",
		"job": job, "home": "", "age": 30})
	return p


func _tick(sec: float, step: float = 0.1) -> void:
	var t := 0.0
	while t < sec:
		Game.tick(step)
		t += step



## Prompty 26, 28 i 29: krótkie zdania, opis mówiącego, rozmowy w tle, aparat z walizki.
## Odpowiedzi autorki przy Promptach 30–31: strzykawki, krwotok, strach, presja, omdlenie mija przystanek.
func _p30_states() -> void:
	_fresh()
	var r = Game.run
	var v: Dictionary = r.v2
	# rozmowy pasażerów: zdania pasują do płci mówiącego
	var man := {"look": {"gender": "m"}}
	var woman := {"look": {"gender": "f"}}
	var bad_m := 0
	var bad_f := 0
	for i in 60:
		if Cond.chat_line(man).contains("wstałam"):
			bad_m += 1
		if Cond.chat_line(woman).contains("zostawiłem"):
			bad_f += 1
	ok(bad_m == 0 and bad_f == 0, "rozmowy: mężczyzna nie mówi „wstałam”, kobieta nie mówi „zostawiłem” (%d/%d)" % [bad_m, bad_f])
	v.trAttacks = 5
	var t := Game.make_passenger("")
	t.traitor = true
	var A: Dictionary = Data.v2.traitors.attack
	var keep := A.duplicate()
	A.steal = 0.0
	A.sabotage = 0.0
	A.pet = 0.0
	A.knife = 1.0
	ok(Cond.traitor_attack(t) == "knife", "Odp.: zdrajca atakuje nożem")
	for k in keep.keys():
		A[k] = keep[k]
	var st: Dictionary = Cond.pstate()
	ok(bool(st.bleed) and float(st.fear) >= 0.0 and Cond.info_known("bleed") and Cond.info_known("fear"), "Odp.: po nożu krwawienie i strach, wpisy w Informacjach")
	v.stamina = 50.0
	Cond._tick_pstate(10.0, 0.0)
	ok(float(v.stamina) < 50.0, "Odp.: krwawienie zabiera siły")
	v.meds["masc_czarna"] = 1
	ok(Cond.use_med("masc_czarna") and bool(Cond.pstate().masc) and bool(Cond.pstate().bleed), "Odp.: maść spowalnia krwawienie tylko na chwilę")
	v.meds["strz_zielony"] = 1
	ok(Cond.use_med("strz_zielony") and not bool(Cond.pstate().bleed) and int(v.meds.strz_zielony) == 0, "Odp.: zielony zastrzyk zatrzymuje krwawienie, strzykawka zużyta")
	v.meds["strz_bialy"] = 1
	ok(Cond.use_med("strz_bialy") and float(Cond.pstate().fear) == 0.0, "Odp.: biały zastrzyk zabiera strach i czarne plamy")
	v.meds["strz_bialy"] = 1
	ok(not Cond.use_med("strz_bialy") and int(v.meds.strz_bialy) == 1, "Odp.: bez potrzeby zastrzyk zostaje")
	Cond.press_start()
	ok(float(Cond.pstate().press) > 0.0 and Cond.info_known("press"), "Odp.: presja (drżenie ekranu)")
	v.meds["strz_presja"] = 1
	ok(not Cond.use_med("strz_presja"), "Strzykawki: żółta (ból) nie zabiera presji")
	v.meds["strz_bialy"] = 1
	ok(Cond.use_med("strz_bialy") and float(Cond.pstate().press) == 0.0, "Strzykawki: biała (emocje) zabiera też presję")
	v.illness = {"id": "slabosc", "severity": 1.0}
	ok(Cond.use_med("strz_presja") and (v.illness as Dictionary).is_empty(), "Strzykawki: żółta (ból) leczy ból głowy i słabość")
	# zmęczenie: obraz co jakiś czas na chwilę się rozmywa, od początku gry
	var ph0 := String(r.phase)
	r.phase = "travel"
	var ps0: Dictionary = Cond._ps()
	ps0.erase("blur")
	ps0.blurT = 0.05
	Cond._tick_blur(0.1)
	var bd := float(ps0.get("blurDur", 0.0))
	Cond._tick_blur(bd * 0.5)
	ok(bd > 0.0 and float(Cond.pstate().blur) > 0.9, "Autorka: zmęczenie rozmywa obraz na chwilę")
	Cond._tick_blur(bd)
	ok(float(Cond.pstate().blur) == 0.0 and float(ps0.blurT) > 0.0, "Autorka: rozmycie mija i wraca później")
	r.phase = ph0
	# strach bez zastrzyku: utrata przytomności i ominięty przystanek
	var s0 := int(r.station)
	r.phase = "travel"
	r.t = 1.0
	Cond.fear_start()
	var fear_t := float(Data.v2.playerState.fearTime)
	Cond._tick_pstate(0.1, fear_t + 1.0)
	var skipped := Game.kind_of(Data.station_at(s0 + 1)) != "demon"
	ok(String(v.faint.state) == "fainted" and (not skipped or (int(r.station) == s0 + 1 and String(r.phase) == "travel")), "Odp.: bez białego zastrzyku gracz traci przytomność, przystanek mija bez niego")
	var said := []
	var cb := func(kind, info):
		if kind == "faint" and str(info.get("state", "")) == "woke":
			said.append(str(info.get("say", "")))
	Bus.v2_event.connect(cb)
	Cond._faint_wake()
	Bus.v2_event.disconnect(cb)
	ok(not said.is_empty() and said[0].begins_with("Bolała mnie wtedy głowa.") and Cond.info_known("faint"), "Odp.: po przebudzeniu komentarz gracza, wpis „Omdlenie” w Informacjach")
	if skipped:
		ok(said[0].ends_with("jakbym ominął przystanek."), "Odp.: „Wygląda to, jakbym ominął przystanek.”")
	var warn := []
	var cb2 := func(kind, info):
		if kind == "faint" and str(info.get("state", "")) == "warning":
			warn.append(str(info.get("say", "")))
	Bus.v2_event.connect(cb2)
	Cond._start_warning()
	Bus.v2_event.disconnect(cb2)
	ok(not warn.is_empty() and warn[0] == "Boli mnie głowa.", "Odp.: przed omdleniem gracz mówi „Boli mnie głowa.”")
	_syringes()
	_restart_station()
	_listen_more()
	_screens()


## Odpowiedź autorki: pierwsza gra 3 → 2 → 3, 4, 5 (demon); po śmierci od razu 2 → 3, 4, 5.
func _restart_station() -> void:
	Game.meta = Game.new_meta()
	Game.start_run({"pet": "dog"})
	ok(int(Game.run.station) == 0 and Data.stop_no(0) == 4 and Data.stop_no(Game.next_station_n()) == 3 and Data.stop_no(2) == 2 and Data.stop_no(3) == 3, "Prompt 32: pierwsza gra: start na 4., potem 3., zawraca na 2., potem 3, 4…")
	ok(Data.stop_no(17) == 17 and Data.stop_no(18) == 16 and Data.stop_no(32) == 2 and Data.stop_no(33) == 3 and Data.day_len() == 30, "Prompt 32: przystanki 2–17 tam i z powrotem")
	ok(String(Data.station_at(5).name) == "Bone Station" and String(Data.station_at(10).name) == "Forgotten Acts" and String(Data.station_at(24).kind) == "demon" and String(Data.station_at(29).name) == "Bone Station", "Prompt 32: demon tylko na 5. i 10. przystanku, w obie strony")
	var demon_n := 0
	for i in range(2, 32):
		if String(Data.station_at(i).kind) == "demon":
			demon_n += 1
	ok(demon_n == 4 and String(Data.station_at(6).name) == "Three Ravens" and String(Data.station_at(11).name) == "Abandoned Doors", "Prompt 32: w jednym dniu demon 4 razy; nazwy autorki po angielsku")
	Game.meta.loops = 1
	Game.start_run({"pet": "dog"})
	ok(int(Game.run.station) == 2 and Game.next_station_n() == 3 and Cond.room_open(), "po śmierci: start na 2., dalej 3, pokój otwarty do pierwszego przyjazdu")
	Game.arrive()
	ok(int(Game.run.station) == 3 and (not Cond.room_open() or Cond.worker_stop()), "po pierwszym przyjeździe pokój zamknięty")
	ok(Game.kind_of(Data.station_at(5)) == "demon", "demon na 5. przystanku")


## Odpowiedź autorki: rozmowy w tle krótkie, „Słuchaj dalej” wydłuża je, bez kliknięcia gracz odchodzi.
func _listen_more() -> void:
	_fresh()
	var r = Game.run
	Cond.ensure()
	var v: Dictionary = r.v2
	ok(Cond.sentences("Jadę do pracy. Albo z pracy. Po tylu przystankach człowiek przestaje rozróżniać.").size() == 3, "zdania wypowiedzi po kolei")
	var said := []
	var cb := func(kind, info):
		if kind == "pax_talk":
			said.append(info)
	Bus.v2_event.connect(cb)
	var keep: Array = Data.story.talks.list
	Data.story.talks.list = [{"parts": [["A", "Raz."], ["B", "Dwa."], ["A", "Trzy."]]}]
	r.phase = "travel"
	v.location = "wagon"
	v.talkT = 0.0
	Cond._tick_talk(0.1)
	ok(said.size() == 1 and String(said[0].text) == "Raz." and bool(said[0].more), "rozmowa w tle: najpierw jedno zdanie i „Słuchaj dalej”")
	ok(Cond.talk_more() and String(said[1].text) == "Dwa." and int(said[1].pid) != int(said[0].pid), "„Słuchaj dalej”: odzywa się druga osoba")
	ok(Cond.talk_more() and String(said[2].text) == "Trzy." and not bool(said[2].more) and not Cond.talk_more(), "rozmowa się kończy po ostatnim zdaniu")
	Cond.talk_leave()
	ok(Cond.talk_now().is_empty() and is_equal_approx(Cond.talk_wait(""), 3.0), "bez kliknięcia gracz odchodzi po 3 s (plus czas na przeczytanie)")
	Data.story.talks.list = keep
	Bus.v2_event.disconnect(cb)


## Odpowiedź autorki (#79): jej zdania łączone losowo w więcej wersji (warianty, klocki według tematu,
## słowa w klamrach), ostatnie się nie powtarzają; to samo dla monitora i wydruków.
func _mixer() -> void:
	_fresh()
	var r = Game.run
	Cond.ensure()
	var v: Dictionary = r.v2
	ok(Cond.mix_text(["Raz."]) == "Raz." and Cond.mix_text("Bez zmian.") == "Bez zmian.", "łączenie: jeden wariant albo zdanie bez zmian")
	ok(Cond.mix_text("Jem {jedzenie}.", {"words": {"jedzenie": ["chleb"]}}) == "Jem chleb.", "łączenie: słowo z listy autorki w klamrach")
	var stn := Cond.mix_text("Wysiadam na {przystanek}.")
	ok(stn != "Wysiadam na ." and stn.find("{") < 0 and stn.find("P6") < 0, "łączenie: {przystanek} to przystanek z nazwą (" + stn + ")")
	var p: Dictionary = r.passengers[0]
	var ctx := Cond._mix_ctx(p, {})
	ok(String(ctx.zawod) == Cond.job_name(String(p.get("job", ""))) and ctx.has("frakcja"), "łączenie: {zawod} i {frakcja} mówiącego")
	var keep_t: Dictionary = (Data.story.talks as Dictionary).duplicate(true)
	Data.story.talks.list = []
	Data.story.talks.mix = {"praca": {"A": ["A1.", "A2."], "B": ["B1.", "B2."], "A2": ["K1."]}}
	v.talkSeen = []
	var combos := {}
	var shape := true
	for i in 40:
		var t := Cond._authored_talk(p, [r.passengers[1]])
		shape = shape and t.parts.size() == 3 and String(t.parts[2][1]) == "K1." and String(t.parts[1][0]) == "B" and t.has("B")
		combos["%s|%s" % [t.parts[0][1], t.parts[1][1]]] = true
	ok(shape and combos.size() == 4, "klocki: początek, odpowiedź i koniec z jednego tematu, 2 × 2 = 4 różne rozmowy")
	ok((v.talkSeen as Array).size() <= 20, "pamięć ostatnich rozmów najwyżej 20")
	v.talkSeen = []
	var t1 := Cond._authored_talk(p, [r.passengers[1]])
	var t2 := Cond._authored_talk(p, [r.passengers[1]])
	ok(str(t1.parts) != str(t2.parts) or (v.talkSeen as Array).size() == 2, "kolejna rozmowa zwykle inna niż poprzednia")
	Data.story.talks.mix = {}
	Data.story.talks.list = [{"parts": [["A", ["W1.", "W2."]], ["B", "Odp {zawod}."]]}]
	var tw := Cond._authored_talk(p, [r.passengers[1]])
	var qb := Cond._passenger(int(tw.B))
	ok(["W1.", "W2."].has(String(tw.parts[0][1])) and String(tw.parts[1][1]) == "Odp %s." % Cond.job_name(String(qb.get("job", ""))), "rozmowa z wariantami; {zawod} drugiej osoby")
	Data.story.talks = keep_t
	var keep_m: Dictionary = (Data.story.monitor as Dictionary).duplicate(true)
	Data.story.monitor.list = []
	Data.story.monitor.mix = {"head": ["N1", "N2"], "lines": ["Z1.", "Z2.", "Z3."], "photo": ["F1"]}
	v.location = "pokoj"
	v.energy = 5
	ok(Cond.monitor_has() and Cond.monitor_read() and Cond.energy() == 4, "monitor z samych klocków autorki")
	var mn := Cond.monitor_now()
	ok(["N1", "N2"].has(String(mn.get("head", ""))) and (mn.get("lines", []) as Array).size() >= 1 and (mn.lines as Array).size() <= 3, "monitor: nagłówek i 1–3 zdania z klocków")
	Data.story.monitor = keep_m
	Cond.monitor_open(false)
	var keep_p: Dictionary = (Data.story.prints as Dictionary).duplicate(true)
	Data.story.prints.list = [{"kind": "książka", "head": ["G1", "G2"]}]
	var pp := Cond.print_pick()
	ok(String(pp.get("kind", "")) == "książka" and ["G1", "G2"].has(String(pp.get("head", ""))) and not pp.has("lines"), "wydruk: sama okładka (rodzaj i tytuł) z listy autorki")
	Data.story.prints = keep_p
	ok(Cond.print_pick().is_empty(), "bez treści autorki wydruk jest pusty")

## Odpowiedź autorki: ekraniki przy stolikach (sekunda życia pasażera dla Unmei), monitor w pokoju konduktora,
## druk po zbudowaniu maszyny do przekładania książek.
func _screens() -> void:
	_fresh()
	var r = Game.run
	# odpowiedź autorki (pkt 13): bez starych okienek-zdarzeń z wersji przeglądarkowej
	r.eventId = null
	r.timers.event = 0.0
	Game.maybe_event(1.0)
	ok(r.eventId == null, "stare losowe zdarzenia wyłączone")
	Cond.ensure()
	var v: Dictionary = r.v2
	r.phase = "travel"
	v.location = "wagon"
	v.screenT = 0.0
	Cond._tick_screens(0.1)
	var sc := Cond.screen_now()
	ok(not sc.is_empty() and int(v.get("screenSec", 0)) == 1, "ekranik: pasażer płaci sekundą życia")
	Cond._tick_screens(float(Data.v2.screens.time) + 0.1)
	ok(Cond.screen_now().is_empty(), "ekranik gaśnie po chwili")
	v.location = "pokoj"
	v.energy = 5
	var keep: Array = Data.story.monitor.list
	Data.story.monitor.list = []
	ok(not Cond.monitor_can_read() and not Cond.monitor_read() and Cond.energy() == 5, "monitor bez treści autorki nic nie pokazuje i nic nie kosztuje")
	Data.story.monitor.list = [{"head": "Nagłówek", "lines": ["Raz.", "Dwa.", "Trzy."]}]
	ok(Cond.monitor_read() and Cond.energy() == 4 and String(Cond.monitor_now().head) == "Nagłówek", "monitor: sekunda życia za jedno spojrzenie")
	Data.story.monitor.list = keep
	ok(not Cond.monitor_can_print(), "drukowanie dopiero po zbudowaniu maszyny")
	v.built = {"drukarka": true}
	r.items.kartki = 10.0
	Cond._give("tusz", 1.0)
	ok(Cond.monitor_can_print() and Cond.monitor_print(), "po zbudowaniu maszyny: wydruk z monitora " + str(Cond.machine_recipes("drukarka").map(func(e): return [e.def.id, e.why])))
	ok(not (v.get("printed", []) as Array).is_empty() and String(v.printed[-1].get("head", "")) == "Nagłówek", "wydruk dostaje treść z monitora")
	var wants: Array = (Data.v2.pax.trade.paperWants as Array).filter(func(w): return String(w.item) == "wydruk")
	ok(wants.size() == 1 and String(wants[0].machine) == "drukarka", "pasażerowie kupują wydruki dopiero, gdy jest maszyna")
	Cond.monitor_open(false)
	ok(Cond.monitor_now().is_empty(), "po odejściu monitor gaśnie")


## Odpowiedzi autorki: strach krótko, strzykawki białe, zielone i żółte, z walizek i z laboratorium,
## zielony lek dopiero po ulepszeniu w drzewku.
func _syringes() -> void:
	_fresh()
	var r = Game.run
	Cond.ensure()
	var v: Dictionary = r.v2
	ok(float(Data.v2.playerState.fearTime) <= 12.0, "odp.: strach trwa krótko (%d s)" % int(Data.v2.playerState.fearTime))
	ok(Cond.med_name("strz_presja") == "Strzykawka z żółtym lekiem", "odp.: trzecia strzykawka jest żółta")
	ok(String(Data.story.info.press.text).contains("żółty") and not String(Data.story.info.bleed.text).contains("zielon"), "wpisy: żółty zastrzyk; o zielonym dopiero gdy gracz go ma")
	Game.meta.v2.allyOpen = true   # laboratorium (poza tabletkami z kartki) jest od etapu sojuszników
	var ids := func() -> Array:
		return Cond.machine_recipes("lab").map(func(e): return String(e.def.id))
	Game.meta.v2.erase("syrSeen")
	ok(not ids.call().has("strz_bialy"), "przepis na strzykawkę dopiero, gdy gracz jakąś znalazł")
	Cond._give("strz_bialy", 1)
	Cond._give("strz_zielony", 1)
	ok(ids.call().has("strz_bialy") and not ids.call().has("strz_zielony") and Cond.info_known("green"), "białą strzykawkę zrobisz z przedmiotów; zielonej bez naukowca nie")
	var tree_ids := func() -> Array:
		return Prog.nodes().map(func(u): return String(u.id))
	ok(not tree_ids.call().has("v_green"), "zielonego leku nie ma w drzewku, zanim naukowiec go wynajdzie")
	Cond.allies().append({"pid": -77, "job": "biochemik"})
	ok(ids.call().has("strz_zielony") and tree_ids.call().has("v_green"), "naukowiec-sojusznik wynajduje zielony lek (przepis); węzeł widać w drzewku")
	Cond.allies().pop_back()
	ok(not ids.call().has("strz_zielony"), "bez naukowca i bez węzła zielonego nie zrobisz")
	Game.meta.upgrades["v_green"] = 1
	ok(ids.call().has("strz_zielony"), "węzeł z drzewka: gracz robi zielony lek sam")
	Game.meta.upgrades.erase("v_green")
	Cond.learned_jobs().erase("biochemik")
	var seen := false
	Game.meta.loops = 2
	for i in 40:
		v.meds.erase("strz_zielony")
		Cond._open_suitcase()
		if int(v.meds.get("strz_zielony", 0)) > 0:
			seen = true
	ok(not seen, "bez naukowca zielonej strzykawki nie ma w walizkach")


func _p26_29() -> void:
	var TF = load("res://scenes/ui/text_fmt.gd")
	ok(TF.lines("Jadę do pracy. Albo z pracy.") == "Jadę do pracy.\nAlbo z pracy.", "Prompt 26: każde zdanie w osobnej linii")
	ok(TF.lines("Strój jak z lat 50.: grochy, np. Kowal.") == "Strój jak z lat 50.: grochy, np. Kowal.", "skróty i liczby nie łamią zdania")
	var sp: Array = TF.split_small("Weź kartkę. (Przeczytasz ją w pokoju.)")
	ok(str(sp[0]) == "Weź kartkę." and str(sp[1]) == "(Przeczytasz ją w pokoju.)", "Prompt 26: tekst w nawiasie idzie mniejszą czcionką")
	_fresh()
	var r = Game.run
	Cond.ensure()
	var p := Game.make_passenger("")
	p.look.gender = "f"
	p.look.age = 1
	p.look.era = 7
	ok(Cond.speaker(p) == "Pani z dziwną czapką", "Prompt 28: opis mówiącego wielką literą (Pani z dziwną czapką)")
	p.look.gender = "m"
	p.look.age = 2
	p.look.era = 0
	p.look.glasses = 1
	ok(Cond.speaker(p) == "Starszy pan w okularach", "opis z wyglądu: Starszy pan w okularach")
	var q: Dictionary = {}
	for c in r.passengers:
		if not Cond.pax_special(c) and not bool(c.get("scientist", false)) and not bool(c.get("bear", false)):
			q = c
			break
	if not q.is_empty():
		var said := Cond.speak(q.id)
		ok(str(said.get("name", "")) == Cond.speaker(q) and str(said.get("name", "")) != str(q.name), "rozmowa pokazuje opis mówiącego, nie numer")
		r.items.film = 3.0
		r.items.aparat = 0.0
		ok(not Cond.photo_ok(q) and not Game.photo(q.id), "Prompt 29: bez aparatu nie ma zdjęć")
		r.items.aparat = 1.0
		var jo0 := bool(Game.meta.v2.get("journalOpen", false))
		var kn0 := bool(Game.meta.v2.found.get("kn_pax", false))
		Game.meta.v2.journalOpen = true
		Game.meta.v2.found["kn_pax"] = true
		ok(Cond.photo_ok(q), "z aparatem zdjęcie jest możliwe")
		# odpowiedź autorki: zdjęcie nigdy nie zabiera pasażera; zapisuje, jak wygląda i skąd jest, we wpisie dziennika
		var film0 := float(r.items.film)
		ok(Cond.pax_entry(q).is_empty(), "przed zdjęciem nie ma wpisu")
		ok(Game.photo(q.id), "Zrób zdjęcie")
		ok(r.passengers.has(q), "po zdjęciu pasażer dalej jedzie")
		ok(is_equal_approx(float(r.items.film), film0 - 1.0), "zdjęcie kosztuje jedną kliszę")
		var qe := Cond.pax_entry(q)
		ok(not (qe.get("photo", {}) as Dictionary).is_empty(), "zdjęcie wkleja się do wpisu w dzienniku")
		ok(str(q.get("home", "")) == "" or str(qe.get("text", "")).contains("Pochodzi stąd"), "wpis mówi, skąd ktoś jest")
		ok(Game.run.workers.is_empty(), "Albumu nie ma: nikt nie trafia do Albumu")
		ok(not Cond.photo_ok(q), "drugie zdjęcie niepotrzebne, dopóki osoba wygląda tak samo")
		q.look.glasses = 1 - int(q.look.get("glasses", 0))
		ok(Cond.photo_ok(q), "po zmianie wyglądu można zrobić nowe zdjęcie")
		var one: Array = Cond.pax_log().filter(func(e): return int(e.pid) == int(q.id))
		ok(one.size() == 1 and bool(one[0].get("canPhoto", false)), "wpis pokazuje przycisk Zrób zdjęcie")
		Game.meta.v2.journalOpen = jo0
		if not kn0:
			Game.meta.v2.found.erase("kn_pax")
	# odpowiedź autorki: charakterystyczne szczegóły, żeby odróżniać osoby
	var lk := {"gender": "m", "hair": 5, "glasses": 1, "beard": 1, "hat": 1, "bag": 2}
	var det := Cond.look_details(lk)
	ok(det.begins_with("Znaki szczególne:") and det.contains("siwe włosy") and det.contains("okulary") and det.contains("broda") and det.contains("cylinder") and det.contains("plecak"), "znaki szczególne z wyglądu: " + det)
	ok(not Cond.look_details({"hair": 0}).contains("okulary"), "bez okularów nie ma okularów w opisie")
	# odpowiedź autorki: dużo znaków szczególnych, także nowe (blizny, kolczyki, tatuaże)
	var mk_all := (1 << Sprites.MARKS.size()) - 1
	var det_all := Cond.look_details({"marks": mk_all})
	ok(det_all.contains("blizna") and det_all.contains("kolczyk") and det_all.contains("tatuowana") and det_all.contains("piegi"), "znaki szczególne: blizny, kolczyki, tatuaże, piegi")
	ok((Data.story.pax.details.marks as Array).size() == Sprites.MARKS.size(), "każdy znak ma słowo w opisie")
	ok(Sprites.look_hash({"marks": 1}) != Sprites.look_hash({"marks": 2}), "inne znaki to inny wygląd (nowe zdjęcie)")
	var with_marks := 0
	var mous_f := 0
	for i in 200:
		var lkm: Dictionary = Game.make_look()
		if int(lkm.get("marks", 0)) != 0:
			with_marks += 1
		if Sprites.has_mark(lkm, "moustache") and (String(lkm.gender) == "f" or int(lkm.get("beard", 0)) == 1):
			mous_f += 1
	ok(with_marks > 150, "większość osób ma znak szczególny (%d/200)" % with_marks)
	ok(mous_f == 0, "wąsy tylko u mężczyzn bez brody")
	var img_a := Sprites.new_img(40, 40)
	var img_b := Sprites.new_img(40, 40)
	var lk_base := {"gender": "f", "age": 1, "skin": 1, "hair": 0, "hairStyle": 0, "top": 0, "topStyle": 0, "pants": 0, "hat": -1, "glasses": 0, "beard": 0, "era": 0}
	var lk_mk := lk_base.duplicate()
	lk_mk.marks = mk_all
	Sprites._paint_bust(img_a, lk_base)
	Sprites._paint_bust(img_b, lk_mk)
	ok(img_a.get_data() != img_b.get_data(), "znaki szczególne widać na portrecie")
	r.items.aparat = 0.0
	Game.meta.v2.journalOpen = false
	ok(not Cond.camera_due(), "aparat dopiero po dzienniku")
	Game.meta.v2.journalOpen = true
	ok(Cond.camera_due(), "po dzienniku aparat czeka w walizce")
	Cond._open_suitcase()
	ok(Cond.has_camera() and not Cond.camera_due(), "Prompt 29: aparat znaleziony w walizce pasażera")
	Cond._open_suitcase()
	ok(absf(float(r.items.aparat) - 1.0) < 0.01, "drugi aparat się nie pojawia")
	Game.meta.v2.journalOpen = false
	# Prompt 28: rozmowy w tle (bez zatrzymania gry)
	var talks := []
	var cb := func(k, info):
		if k == "pax_talk":
			talks.append(info)
	Bus.v2_event.connect(cb)
	r.phase = "travel"
	r.v2.location = "wagon"
	r.v2.talkT = 0.0
	Cond._tick_talk(0.1)
	Bus.v2_event.disconnect(cb)
	ok(not talks.is_empty() and str(talks[0].get("who", "")) != "" and str(talks[0].get("text", "")) != "", "Prompt 28: pasażer sam zaczyna rozmowę w tle")
	ok(float(r.v2.talkT) >= 25.0 and float(r.v2.talkT) <= 50.0, "odpowiedź autorki: rozmowy w tle częściej (co 25–50 s)")

func _run_all() -> void:
	_allies()
	_tales()
	_mixer()
	_ending()
	_ending_nopw()
	_p26_29()
	_p30_states()
	_prompt7()
	_answers_p21()
	# --- Start i stan
	_fresh()
	var r = Game.run
	ok(r.has("v2"), "run.v2 istnieje")
	ok(Game.meta.has("v2"), "meta.v2 istnieje")
	ok(r.pet != null and r.pet.kind == "dog", "zwierzak to pies")
	# autorka (18 grudnia): wszyscy siedzą, 15 miejsc w wagonie, więc 30 osób jedzie w dwóch wagonach
	ok(Cond.location() == "wagon" and Cond.wagon() == 0 and Cond.wagons() == ceili(float(Game.S.capacity) / 15.0), "start w wagonie 1, wagonów tyle, ile trzeba na miejsca (%d)" % Cond.wagons())
	var all_seated := true
	for p in r.passengers:
		if not Cond.pax_visible(p):
			all_seated = false
	ok(all_seated, "wszyscy pasażerowie siedzą (nikt nie stoi ani nie jest schowany w tłoku)")
	ok(Game.view().has("v2") and String(Game.view().v2.petName) != "" and Game.view().v2.petName != "Coco", "view.v2: zwierzak gracza to nie Coco")

	# --- Start: 3. przystanek, zawrót na 2., kartki poprzedniego konduktora
	_fresh({}, true)
	r = Game.run
	ok(Data.stop_no(int(r.station)) == 4 and r.phase == "stop", "budzisz się na 4. przystanku")
	ok(Data.stop_no(Game.next_station_n()) == 3 and Cond.cycle() == 0, "jedziesz na 3. przystanek, koniec trwającego cyklu")
	ok(Cond.notes().is_empty(), "na starcie w kieszeni nie ma kartek")
	Cond.find_note("kartka1")
	ok(Cond.notes().size() == 1 and String(Cond.notes()[0].text).find("Coco") >= 0, "kartka 1 znaleziona w pokoju")
	_tick(15.0)
	ok(r.phase == "travel", "pociąg rusza z 4. przystanku")
	r.t = 999.0
	_tick(0.2)
	ok(Data.stop_no(int(r.station)) == 3 and Cond.cycle() == 0, "3. przystanek, ten sam cykl")
	r.phase = "travel"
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
	ok(int(Game.S.capacity) == mini(200, int(Game.S.seatCap) * 2), "pojemność ×2 przy ulepszeniu „Dodatkowy wagon”")
	var nw := Cond.wagons()
	ok(nw == ceili(float(Game.S.capacity) / 15.0), "wagonów tyle, ile trzeba na pojemność (%d)" % nw)
	var per := []
	per.resize(nw)
	per.fill(0)
	for p in r.passengers:
		per[int(p.wagon)] += 1
	ok(per[0] > 0 and per[1] > 0, "pasażerowie w wagonach %s" % str(per))
	var seats_ok := true
	for w in nw:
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
	Cond.set_wagon(nw - 1)
	Cond.door(1)
	ok(Cond.location() == "toaleta", "drzwi prawe z ostatniego wagonu → toaleta")
	ok(Game.view().passengers.is_empty(), "w toalecie nie widać pasażerów")
	Cond.door(-1)
	ok(Cond.location() == "wagon" and Cond.wagon() == nw - 1, "z toalety do ostatniego wagonu")
	Cond.set_wagon(0)
	Cond.door(-1)
	ok(Cond.location() == "wagon", "pokój zamknięty poza dłuższym postojem")
	r.station = 11
	r.phase = "stop"
	Cond.door(-1)
	ok(Cond.location() == "pokoj", "na dłuższym postoju: drzwi lewe z wagonu 1 → pokój")
	Cond.door(1)
	ok(Cond.location() == "wagon" and Cond.wagon() == 0, "z pokoju do wagonu 1")
	r.phase = "travel"

	# --- Kasowanie
	_fresh()
	r = Game.run
	ok(is_equal_approx(Cond.punch_dur(), 3.0), "kasowanie 3 s")
	var p0: Dictionary = r.passengers[0]
	var p1: Dictionary = r.passengers[1]
	p0.gapa = false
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
	ok(recs.is_empty(), "laboratorium: przed sojusznikami nie widać przepisów, których konduktor nie umie (P31)")
	Game.meta.v2.allyOpen = true
	recs = Cond.machine_recipes("lab")
	ok(not recs.is_empty() and not recs[0].ok and String(recs[0].why).find("lekarz") >= 0, "laboratorium wymaga lekarza albo chemika")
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
	ok(not Cond.lab_ok().ok, "bez sojusznika lekarza albo chemika laboratorium stoi")
	_ally_with("biochemik")
	ok(Cond.lab_ok().ok, "odpowiedź autorki: robić leki uczy sojusznik biochemik")
	Ext._inv_add("lisc", 10)
	r.items.alkohol = 2.0
	r.items.olej = 2.0
	r.items.sloik = 2.0
	Game.meta.v2.cures.erase("oparzenia")
	ok(not Cond.machine_start("lab", "masc"), "laboratorium nie robi nieznanego leku")
	Cond.learn_cure("oparzenia")
	# Prompt 18: maść wymaga destylatora
	ok(not Cond.machine_start("lab", "masc"), "maść bez destylatora się nie robi")
	r.v2.built.destylator = true
	ok(Cond.machine_start("lab", "masc"), "maść w laboratorium")
	r.items.gwozdzie = 100.0
	r.items.sprezyny = 20.0
	# Prompt 19: metal przetapia spawacz albo kowal (po odpowiedzi autorki: sojusznik)
	ok(not Cond.machine_start("piec", "czesci"), "piec bez sojusznika spawacza ani kowala stoi")
	var kowal_p: Dictionary = Game.make_passenger("kowal")
	Cond.place(kowal_p)
	r.passengers.append(kowal_p)
	ok(not Cond.machine_ready("piec"), "kowal, który jest tylko pasażerem, nie pracuje dla konduktora")
	r.passengers.erase(kowal_p)
	_ally_with("kowal")
	ok(Cond.machine_start("piec", "czesci"), "piec rusza z sojusznikiem kowalem")
	var czesci0 := float(r.items.czesci)
	_tick(40.0, 0.5)
	ok(float(r.items.czesci) > czesci0, "piec oddał części")
	ok(int(r.v2.meds.get("masc", 0)) >= 1, "laboratorium oddało maść")

	# --- Prompt 18: tworzenie przedmiotów
	_fresh()
	r = Game.run
	Cond.ensure()
	r.items.ubrania = 4.0
	ok(Ext.combine("nic"), "nić z rozprutych ubrań")
	ok(float(r.items.nic) >= 3.0, "nić leży w zapasach")
	r.items.kartki = 6.0
	ok(not Ext.combine("notes"), "Odpowiedź autorki: notes bez igły się nie szyje")
	r.items.igla = 1.0
	ok(Ext.combine("notes"), "notes: 6 kartek i nić")
	ok(float(r.items.igla) >= 1.0, "igła jest narzędziem, zostaje")
	r.items.miazga = 1.0
	ok(not Ext.combine("kartki_m") , "kartki z miazgi tylko z prasą do papieru")
	r.v2.built["prasa_m"] = true
	ok(Ext.combine("kartki_m"), "kartki z miazgi na prasie do papieru")
	r.items.stal = 2.0
	ok(not Ext.combine("igla"), "igły tylko z foremkami")
	r.v2.built["foremki"] = true
	ok(Ext.combine("igla"), "igły z foremek")
	ok(not Ext.combine("bandaz") or Game.mu("v_medpower") > 0, "bandaż na początku się tylko znajduje")
	Game.meta.upgrades.v_medpower = 1
	r.items.tkanina = 1.0
	ok(Ext.combine("bandaz") and float(r.items.bandaz) >= 2.0, "bandaż z tkaniny po ulepszeniu medycznym")
	var q18_shown := Ext.recipes_shown()
	var q18_has_rdzen := false
	for rc in q18_shown:
		if String(rc.def.id) == "stabilizator":
			q18_has_rdzen = true
	ok(not q18_has_rdzen, "przepis na stabilizator dopiero z wymiany")
	# bez spoilerów: przepisy z sojusznikiem nie są pokazywane, zanim sojusznicy się otworzą
	var q18_keep := bool(Game.meta.v2.get("allyOpen", false))
	Game.meta.v2.erase("allyOpen")
	r.items.stal = 1.0
	r.items.kable = 1.0
	var q18_job := false
	if not Cond.ally_open():
		for rc in Ext.recipes_shown():
			if rc.def.has("needs"):
				q18_job = true
		ok(not q18_job, "przed sojusznikami nie widać przepisów z sojusznikiem")
		Game.meta.v2.allyOpen = true
		for rc in Ext.recipes_shown():
			if String(rc.def.id) == "zlacze":
				q18_job = true
		ok(q18_job, "po otwarciu sojuszników widać złącze do kikuta")
	if not q18_keep:
		Game.meta.v2.erase("allyOpen")
	ok(Data.find_by_id(Data.x.builds, "b_limb").cost.has("zlacze"), "ręka zastępcza ze złączem do kikuta")
	ok(Data.find_by_id(Data.x.builds, "b_train").cost.has("chlodziwo"), "silnik pociągu z chłodziwem")

	# --- Prompt 19: maszyny odkrywane po kolei, od pasażerów
	Game.meta.v2.mKnown = {}
	r.station = 7
	r.v2.erase("mFoundAt")
	Cond.allies().clear()
	_ally_with("kucharz")
	ok(not Cond.machine_discover() and not Cond.machine_known("sol"), "odpowiedź autorki: najpierw piec, maszyna do soli czeka")
	_ally_with("kowal")
	var q18_logs := []
	var q18_mcb := func(t, _k): q18_logs.append(t)
	Bus.log_msg.connect(q18_mcb)
	ok(Cond.machine_discover() and Cond.machine_known("piec"), "kowal: piec pierwszy")
	Bus.log_msg.disconnect(q18_mcb)
	ok(q18_logs.has("Brawo, odkryłeś maszynę, która spala i topi."), "osiągnięcie z komunikatem")
	ok(not Cond.machine_discover() and not Cond.machine_known("foremki"), "jedna maszyna na przystanek")
	ok(Cond.machine_ready("piec") and not Cond.machine_built("piec"), "sojusznik kowal przetapia bez własnego pieca")
	r.station = 8
	ok(not Cond.machine_discover(), "kolejna maszyna dopiero po kilku przystankach")
	r.stats.stations = int(r.stats.get("stations", 0)) + 4
	ok(Cond.machine_discover() and Cond.machine_known("foremki"), "potem foremki")
	r.station = 9
	r.stats.stations = int(r.stats.stations) + 4
	ok(not Cond.machine_discover() and not Cond.machine_known("sol"), "destylator przed maszyną do soli (bez lekarza czeka)")
	Game.meta.v2.mKnown["destylator"] = true
	r.station = 10
	r.stats.stations = int(r.stats.stations) + 4
	ok(Cond.machine_discover() and Cond.machine_known("sol"), "kucharz: maszyna do soli po destylatorze")
	r.items.plyty = 10.0
	r.items.kable = 5.0
	Ext._inv_add("szklo", 5)
	ok(Cond.machine_build("sol") and Cond.machine_built("sol"), "maszyna do soli zbudowana")
	r.items.woda = 4.0
	ok(not Cond.machine_start("sol", "sol"), "ze zwykłej wody soli nie ma (autorka, 19 grudnia)")
	r.items.woda_morska = 4.0
	ok(Cond.machine_start("sol", "sol"), "sól z odparowanej wody morskiej")
	_tick(30.0, 0.5)
	ok(float(r.items.sol) >= 1.0, "maszyna oddała sól")
	var q18_jm := Cond.journal_machines()
	ok(Cond.journal_unlocked() == false or q18_jm.size() >= 2, "dziennik: maszyny")
	# Prompt 18: przełożona książka za dużą i rzadką wymianę
	var q18_eb: Dictionary = r.passengers[2]
	q18_eb.need = {"kind": "ebook", "item": "druk", "n": 1, "price": 60, "t": 900.0}
	r.items.druk = 1.0
	var q18_cash := float(r.items.get("pieniadze", 0))
	var q18_res := Cond.dialog_choose(q18_eb.id, "ebook_give")
	ok(q18_eb.need == null and String(q18_res.text) != "" and float(r.items.druk) == 0.0, "wymiana za wydrukowaną książkę")
	ok(float(r.items.pieniadze) == q18_cash + 60.0, "odpowiedź autorki: wydruk reszty książki za uczciwą cenę")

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
	Cond.allies().clear()
	ok(not Cond.lab_ok().ok, "bez sojusznika laboratorium stoi")
	_ally_with("lekarz")
	ok(Cond.lab_ok().ok, "sojusznik lekarz uczy robić leki")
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
	ok(Cond.scratched() and String(r.v2.lady.stage) == "using", "konduktor się drapie, pani smaruje ręce maścią")
	var lady := {}
	for p in r.passengers:
		if bool(p.get("lady", false)):
			lady = p
	ok(not lady.is_empty() and not bool(lady.get("chat", false)), "starsza pani nie podchodzi do konduktora (bez wykrzyknika)")
	ok(not Cond.is_traveler(lady), "starsza pani nie jest podróżnikiem")
	ok(Cond.lady_view(lady) == "use", "widok: pani smaruje ręce")
	ok(not Cond.lady_steal(), "nie da się ukraść maści, gdy pani siedzi")
	var lt := float(r.v2.lady.t)
	r.v2.lady.t = float(Cond._rule(["flower", "useT"], 6.0)) * 0.5
	ok(absf(Cond.lady_k() - 0.5) < 0.05, "postęp smarowania do podpowiedzi (sucha skóra, kwiat)")
	r.v2.lady.t = lt
	_tick(float(Cond._rule(["flower", "useT"], 6.0)) + 0.5)
	ok(String(r.v2.lady.stage) == "nap" and Cond.lady_view(lady) == "nap", "pani drzemie, torebka otwarta na kolanach")
	_tick(float(Cond._rule(["flower", "napT"], 20.0)) + 0.5)
	ok(String(r.v2.lady.stage) == "using" and Cond.lady_view(lady) == "use", "bez kradzieży pani budzi się i znów smaruje ręce")
	_tick(float(Cond._rule(["flower", "useT"], 6.0)) + 0.5)
	ok(Cond.lady_steal() and int(r.v2.meds.get("masc_kwiat", 0)) == 3 and Cond.flower_known(), "kradzież z torebki: maść z kwiatem i wiedza o kwiecie")
	ok(not Cond.lady_steal() and Cond.lady_view(lady) == "napped", "torebka pusta, pani drzemie dalej")
	var wh: Dictionary = Cond.talk_now()
	ok(wh.is_empty() or (String(wh.text) in ["Widziałaś?", "Widziałeś?"] and bool(wh.more)), "sąsiedzi pani szepczą po kradzieży")
	Cond.talk_leave()
	# na czarnym przystanku pani czeka (gra stoi), więc tykamy, aż się obudzi (najwyżej 2 minuty)
	for i in 120:
		if String(r.v2.lady.stage) == "search":
			break
		_tick(1.0)
	ok(String(r.v2.lady.stage) == "search" and Cond.lady_view(lady) == "search", "pani budzi się i szuka maści w torebce")
	for i in 120:
		if String(r.v2.lady.stage) != "search":
			break
		_tick(1.0)
	ok(String(r.v2.lady.stage) == "done" and Cond.lady_view(lady) == "", "potem zostaje zwykłą pasażerką")
	ok(Cond.use_med("masc_kwiat") and not Cond.scratched(), "maść goi zadrapanie")
	r.phase = "stop"
	var flower_id := Cond.spawn_flower()
	var lisc0 := Ext.inv_count("lisc")
	ok(Cond.collect_pickup(flower_id) and Ext.inv_count("lisc") >= lisc0 + 2.0, "kwiat z peronu daje liście")
	var masc0 := int(r.v2.meds.get("masc_kwiat", 0))
	r.v2.lady = {"stage": "none", "t": 0.0, "pid": 0}
	Cond._lady_arrive()
	r.v2.lady.t = 0.0
	_tick(0.2)
	r.station = 3
	Cond.on_arrive("safe")
	ok(String(r.v2.lady.stage) == "using" and int(r.v2.meds.get("masc_kwiat", 0)) == masc0, "nikt nie wciska maści: bez kradzieży jej nie ma")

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
	var st_keep := int(r.station)
	r.station = 41
	Cond.toggle_turbo()
	var tsc := Cond.time_scale()
	ok(tsc > 1.0 and is_equal_approx(tsc, Cond.turbo_mul()), "przyspieszenie T ×%s" % str(tsc))
	var t0 := float(r.time)
	Game.tick(0.1)
	ok(is_equal_approx(float(r.time) - t0, 0.1 * tsc), "czas gry przyspieszony")
	Cond.toggle_turbo()
	r.station = st_keep
	r.v2.drone.cd = 0.0
	# autorka: dron startuje tylko na postoju (pakiet D)
	r.phase = "stop"
	ok(Cond.drone_launch(), "dron startuje")
	r.phase = "travel"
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
	# Prompt 16: dziennik leży w wagonie od 6. przystanku, po pierwszej grze z demonem; trzeba go podnieść
	r.station = 5
	r.phase = "travel"
	r.t = 999.0
	Demon.st().meet = 0
	_tick(0.2)
	var jp := -1
	for q in r.v2.pickups:
		if String(q.get("kind", "")) == "journal":
			jp = int(q.id)
	ok(int(r.station) == 6 and jp < 0 and not Cond.journal_unlocked(), "P16: bez spotkania z demonem dziennika nie ma")
	Demon.st().meet = 1
	Cond.on_arrive("safe")
	for q in r.v2.pickups:
		if String(q.get("kind", "")) == "journal":
			jp = int(q.id)
	ok(jp >= 0 and not Cond.journal_unlocked(), "P16: dziennik leży w wagonie na 6. przystanku")
	ok(Cond.collect_pickup(jp) and Cond.journal_unlocked(), "P16: podniesiony dziennik się otwiera")
	ok(Cond.journal_story().size() >= 1 and String(Cond.journal_story()[0].text).begins_with("Jestem na siódmym przystanku"), "P16/P17: pierwsza strona w dzienniku od początku")
	var cats0 := []
	for c in Cond.journal_cats():
		cats0.append(String(c.id))
	ok(cats0 == ["fabula"], "P16: na początku tylko fabuła (%s)" % str(cats0))
	var c6 := Cond.cycle()
	r.station = 31
	r.phase = "travel"
	r.t = 999.0
	_tick(0.2)
	ok(int(r.station) == 32 and Data.stop_no(32) == 2 and Cond.cycle() == c6 + 1, "Prompt 32: nowy dzień na 2. przystanku, po jeździe do 17. i z powrotem")
	ok(Cond.day_half(3) == "work" and Cond.day_half(20) == "home", "do pracy i z powrotem")
	ok(Cond.journal()[0].total == 1 and int(Cond.journal()[0].locked) >= 1, "P16: dziennik: jedna strona na przystanek na start")
	r.items.kartki = 10.0
	r.items.nic = 0.0
	ok(not Cond.journal_sew(), "Autorka: bez nici nie da się doszyć strony")
	r.items.nic = 20.0
	ok(not Cond.journal_sew(), "Odpowiedź autorki: bez igły nie da się doszyć strony")
	r.items.igla = 1.0
	ok(Cond.journal_sew() and Cond.journal()[0].total == 2, "P16: doszyta strona (kartka papieru i nici)")
	ok(int(Cond.journal_sew_cost().nic) > 2 and int(Cond.journal_sew_cost().kartki) == 1, "P16: kolejna strona potrzebuje więcej nici")
	Game.meta.upgrades.v_journal = 2
	ok(Cond.journal()[0].total == 4, "Gruby dziennik dokłada strony")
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
	ok(int(Game.meta.echoes) == e0, "P20: wizyta u demona nie daje punktów sama z siebie")
	# Prompt 20: punkty biegu
	r.v2.passed = 10
	r.v2.storyPts = 0.0
	r.v2.bestAtStart = 30
	r.station = 11
	r.echoBonus = 0
	ok(is_equal_approx(float(Cond.run_points().total), 10.0), "P20: punkt za każdy przejechany przystanek")
	r.v2.bestAtStart = 11
	ok(is_equal_approx(float(Cond.run_points().total), 15.0), "P20: +50% przy rekordzie")
	Cond.story_point(true)
	Cond.story_point(false)
	ok(is_equal_approx(float(Cond.run_points().story), 1.5), "P20: 1 punkt za część fabularną, pół za mniejszą")
	var tb: Array = Data.tree.get("branches", [])
	ok(tb.size() == 8 and String(tb[0].name) == "Kasowanie biletów" and String(tb[7].name) == "Autokliker", "P20: osiem kategorii drzewka")
	var bad_lv := []
	# Prompt 31: Prog.nodes() chowa węzły z etapów, które jeszcze nie były; tu sprawdzamy całe drzewko
	for u in Data.meta_upgrades.filter(func(d): return not bool(d.get("hidden", false)) and not Prog.late(d) and Prog.sci_ok(d)):
		var mx := int(u.get("max", 1))
		if mx > 10 or (mx < 5 and mx > 1 and not ["v_kids", "v_clicks"].has(String(u.id))):
			bad_lv.append(String(u.id))
	ok(bad_lv.is_empty(), "P20: ulepszenia mają od 5 do 10 poziomów " + str(bad_lv))
	Game.meta.upgrades.v_traveler = 5
	Game.meta.upgrades.v_dice = 5
	var dice := [6, 6]
	Cond.adjust_dice(dice)
	ok(int(dice[0]) <= 6 and int(dice[1]) <= 6, "kości po przerzucie")
	ok(Game.meta_cost(Data.find_by_id(Data.meta_upgrades, "v_meat")) > 0, "węzeł v_meat istnieje")

	# --- Ładunek: nie w Warsztacie, składają go naukowcy-sojusznicy (odpowiedź autorki)
	_fresh()
	r = Game.run
	Game.meta.v2.found["scientist"] = true
	var klucz := Data.find_by_id(Data.train_parts, "klucz")
	ok(not Cond.part_visible("klucz") and Game.part_block(klucz) != "", "Ładunku nie buduje się w Warsztacie")
	ok(klucz.base.has("detonator") and klucz.base.has("rdzen") and klucz.base.size() == 10, "Ładunek: dziesięć części wybuchu (Prompt 18)")

	# --- Naukowiec przy ok. 75% ulepszeń i karteczka (skrawek o maszynie)
	_fresh()
	r = Game.run
	ok(not Cond.explosion_known() and not Cond.end_active(), "przed skrawkiem nie ma końca gry")
	ok(Cond.tree_frac() < 0.75 and not Cond.end_note_due(), "skrawek dopiero przy 75% ulepszeń")
	var tu_ok := true
	Game.meta.knowledge["nauka"] = true
	for f in Data.story.fragments:
		if String(f.get("gate", {}).get("needFlag", "")) == "explosion" and Game.next_fragment() != null and String(Game.next_fragment().id) == String(f.id):
			tu_ok = false
	ok(tu_ok, "fragmenty o wybuchu czekają na karteczkę")
	for p in r.passengers:
		p.ticket = false
	var sn := 20
	while Game.kind_of(Data.station_at(sn + 1)) == "demon":
		sn += 1
	r.station = sn
	r.phase = "travel"
	r.t = 999.0
	_tick(0.2)
	var sci := {}
	for p in r.passengers:
		if bool(p.get("scientist", false)):
			sci = p
	ok(sci.is_empty(), "bez 75% ulepszeń naukowiec nie wsiada")
	var pct_was := float(Data.v2.ending.notePct)
	Data.v2.ending.notePct = 0.0   # tu bez kupowania drzewka: próg w regułach
	r.phase = "travel"
	r.t = 999.0
	_tick(0.2)
	Data.v2.ending.notePct = pct_was
	for p in r.passengers:
		if bool(p.get("scientist", false)):
			sci = p
	ok(not sci.is_empty() and sci.ticket, "przy progu ulepszeń naukowiec wsiada z biletem")
	ok(int(sci.get("wagon", -1)) == Cond.wagon(), "naukowiec w wagonie konduktora")
	Game.remove_random_passengers(999)
	ok(r.passengers.has(sci), "naukowiec nie znika na czarnym przystanku")
	Game.add_passengers(3)
	r.blackDone = true  # czarny przystanek już był: nikt więcej nie znika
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
	ok(Cond.end_active() and not Cond.charge_ready(), "po skrawku trwa koniec gry, Ładunku jeszcze nie ma")
	ok(Cond.found_notes().size() == 1 and String(Cond.found_notes()[0].back) == "Szukaj więcej notek.", "notatka: z tyłu „Szukaj więcej notek.”")

	# --- Dłuższy postój i pokój (Prompt 4)
	_fresh({}, true)
	r = Game.run
	ok(Cond.room_open(), "na starcie pokój otwarty")
	Cond.go("pokoj")
	_tick(15.0)
	r.t = 999.0
	_tick(0.2)
	ok(Data.stop_no(int(r.station)) == 3 and not Cond.room_open() and Cond.location() == "wagon", "po pierwszym przyjeździe pokój się zamyka, gracz wraca do wagonu")
	var locked := [false]
	var cb_lock := func(kind, _i): if kind == "room_locked": locked[0] = true
	Bus.v2_event.connect(cb_lock)
	Cond.go("pokoj")
	Bus.v2_event.disconnect(cb_lock)
	ok(locked[0] and Cond.location() == "wagon", "pokój zamknięty: komunikat")
	ok(Cond.is_worker_station(11) and Cond.is_worker_station(21) and not Cond.is_worker_station(10) and not Cond.is_worker_station(12), "dłuższy postój co 10 przystanków (11, 21…)")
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
	ok(float(r.stopDur) >= float(Game.S.stopDur) * 2.9, "dłuższy postój trwa dłużej")
	Cond.go("pokoj")
	ok(Cond.location() == "pokoj", "wejście do pokoju [K]")
	# Prompt 28: zanim pociąg ruszy, jest zamknięty i trzeba skasować bilety wsiadających
	if Cond.board_left() == 0:
		for bp in r.passengers:
			if Cond.pax_visible(bp) and not Cond.pax_special(bp):
				bp.ticket = true
				bp.board = true
				break
	ok(Cond.train_closed(), "Prompt 28: przed odjazdem pociąg jest zamknięty")
	_tick(float(r.stopLeft) + 0.5, 0.5)
	Game.depart_now()
	ok(r.phase == "stop", "zamknięty pociąg nie odjeżdża (ani sam, ani przyciskiem)")
	for bp in r.passengers:
		if bool(bp.get("board", false)):
			bp.ticket = false
	ok(not Cond.train_closed(), "skasowane bilety otwierają pociąg")
	_tick(1.0, 0.5)
	ok(r.phase == "travel" and Cond.location() == "wagon", "po postoju gracz wraca do wagonu")
	ok(r.passengers.all(func(bp): return not bp.has("board")), "po odjeździe nikt nie czeka już na bilet przy wsiadaniu")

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
	var hp: Dictionary = _pw(1)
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
	for q in r.passengers:
		if q.id != hp.id and q.need == null and not Cond.is_traveler(q) and not bool(q.get("bear", false)) and not bool(q.get("lady", false)) and not bool(q.get("ftWoman", false)):
			cp = q
			break
	cp.chat = true
	ok(Cond.speak(cp.id).kind == "chat", "pasażer chce porozmawiać")
	ok(String(Cond.dialog_choose(cp.id, "talk").text) != "" and not bool(cp.chat), "rozmowa na dole ekranu")
	# energia życiowa zostaje jako Echa
	Cond.add_energy(99)
	ok(Cond.energy_echoes() >= 3, "energia życiowa daje Echa")
	# autorka: przy 100 s demon zabiera sekundy, pasek liczy od 0
	var efull := [0]
	var ef_cb := func(k, _i):
		if k == "energy_full":
			efull[0] += 1
	Bus.v2_event.connect(ef_cb)
	Cond.add_energy(3)
	ok(Cond.energy() == 2 and efull[0] == 1, "pasek energii: przy 100 s demon zabiera, liczy od 0 (%d s)" % Cond.energy())
	Bus.v2_event.disconnect(ef_cb)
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
	Game.meta.stats.demonVisits = 5
	ok(not Prog.can_buy("v_auto").ok, "P15: autokliker zablokowany mimo 5 spotkań, dopóki nie było sceny 5")
	Demon.st().scenes["s5"] = true
	ok(Prog.can_buy("v_auto").ok, "P15: autokliker po scenie 5 z demonem")
	var hidden_ok := true
	for n in Prog.nodes():
		if String(n.id) in ["m_offline", "a_loot", "v_auto_tickets", "v_auto_kids"]:
			hidden_ok = false
	ok(hidden_ok, "bez nagród offline i bez automatu łupu w drzewku")
	ok(Prog.buy("v_auto") and Prog.level("v_auto") == 1, "zakup autoklikera")
	ok(not Prog.can_buy("x_turbo").ok, "Autorka: przyspieszenie T zablokowane przed 25. przystankiem")
	Game.meta.bestStation = 25
	ok(Prog.can_buy("x_turbo").ok, "Autorka: przyspieszenie T po dotarciu do 25. przystanku")
	Game.meta.upgrades.x_turbo = 2
	Game.run.station = 20
	ok(not Cond.turbo_unlocked(), "Autorka: T nie działa przed 25. przystankiem")
	Game.run.station = 26
	var tm_early := Cond.turbo_mul()
	Game.run.station = 41
	var tm_full := Cond.turbo_mul()
	ok(Cond.turbo_unlocked() and tm_early > 1.0 and tm_early < tm_full, "Autorka: delikatne od 25. (×%s), mocniejsze od 40. (×%s)" % [str(tm_early), str(tm_full)])
	Game.meta.upgrades.erase("x_turbo")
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
	ok(Cond.wagon() == 2 and int(Game.view().v2.wagons) == Cond.wagons() and Cond.wagons() >= 3, "gra działa po wczytaniu")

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
	_prompt8()
	_prompt9()
	_prompt10()
	_prompt11()
	_prompt12()
	_prompt13()
	_prompt24()


# ---------------------------------------------------------------- Prompt 7: pasażerowie

func _prompt7() -> void:
	_fresh()
	var r = Game.run
	ok(r.passengers.size() >= 30, "P7: 30 pasażerów na start (autorka, 18 grudnia; jest %d)" % r.passengers.size())
	ok(int(Game.S.capacity) >= 30 and int(Game.S.capacity) <= 200, "P7: pojemność między 30 a 200 (%d)" % int(Game.S.capacity))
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
	ok(not Game.auto_pay() and r.passengers.size() >= 30, "P7: automat nie oddaje ludzi, gdy brakuje mięsa")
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
	var now := int(r.stats.stations)
	var red: Dictionary = r.passengers[0]
	red.gapa = true
	red.ticket = true
	var e0 := Cond.energy()
	Ext.punch(red.id, null, null)
	ok(red.get("stow") != null and Cond.energy() == e0 and Cond.led_state() == "red", "P7: czerwona dioda: gapowicz, nie oddał sekundy życia")
	var grn: Dictionary = r.passengers[1]
	grn.gapa = false
	grn.boardS = now
	grn.toWork = true
	grn.ticket = true
	Ext.punch(grn.id, null, null)
	ok(Cond.led_state() == "green" and Cond.ticket_kind(grn) == "paid", "P7: zielona dioda: wsiadł tu, jedzie do pracy")
	var yel: Dictionary = r.passengers[2]
	yel.gapa = false
	yel.boardS = now - 3
	yel.toWork = false
	yel.ticket = true
	Ext.punch(yel.id, null, null)
	ok(Cond.led_state() == "yellow", "P7: żółta dioda: w drugiej połowie cyklu wraca z pracy")
	ok(Cond.ticket_kind(grn) == Cond.ticket_kind(grn) and Cond.ticket_kind(yel) == "home", "P7: dioda bez losowania (zawsze ta sama dla tej samej osoby)")
	# Prompt 32: każdy wysiada na swoim przystanku pracy albo domu
	var here := Cond._here_stop()
	for q1 in r.passengers:
		q1.boardS = now
		q1.traitor = false
		q1.toWork = true
		q1.stopH = 0
		q1.stopW = 0
	yel.stopW = here
	var trq: Dictionary = r.passengers[3]
	trq.stopW = here
	trq.traitor = true
	var n1: int = r.passengers.size()
	ok(Cond.commute_leave() == 1 and r.passengers.size() == n1 - 1 and Ext._passenger(yel.id).is_empty(), "Prompt 32: wysiada na swoim przystanku pracy")
	ok(not Ext._passenger(trq.id).is_empty(), "P7: zdrajca nie wysiada (nie ma domu)")
	ok(not r.offTrain.is_empty() and int(r.offTrain[-1].id) == int(yel.id) and not bool(yel.toWork), "Prompt 32: czeka na przystanku pracy na powrót pociągu")
	ok(Cond.commute_board() == 0, "Prompt 32: nie wsiada od razu z powrotem")
	r.stats.stations = int(r.stats.stations) + 1
	# bez losowego gapowicza (8%), żeby sprawdzić samą diodę
	var sb := float(Data.v2.pax.stowBoard)
	Data.v2.pax.stowBoard = 0.0
	ok(Cond.commute_board() >= 1 and not Ext._passenger(yel.id).is_empty() and Cond.ticket_kind(yel) == "home", "Prompt 32: przy następnym przejeździe wsiada na tym samym przystanku i jedzie do domu (dioda żółta)")
	Data.v2.pax.stowBoard = sb
	_fresh()
	r = Game.run
	var spread := {}
	for q2 in r.passengers:
		spread[Cond.pax_rode(q2)] = true
	ok(spread.size() >= 3, "P7: pasażerowie startowi wsiedli na różnych przystankach")
	var gapy := 0
	for k in 400:
		var mp := Game.make_passenger()
		if bool(mp.gapa):
			gapy += 1
	ok(gapy > 10 and gapy < 70, "P7: część wsiadających to gapowicze (%d/400)" % gapy)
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
	ok(not r.v2.get("paxLog", {}).has(str(int(pj.id))), "P16: bez kartki o pasażerach kategoria jest zamknięta")
	Game.meta.v2.found["kn_pax"] = true
	ok(Cond.journal_pax_open(), "P16/P17: kartka otwiera kategorię Pasażerowie")
	pj.chat = true
	var said := Cond.speak(pj.id)
	ok(not r.v2.get("paxLog", {}).has(str(int(pj.id))), "Odpowiedź autorki: rozmowa sama nie wpisuje do dziennika")
	ok(bool(said.get("noteBtn", false)), "Prompt 29: rozmowa daje przycisk Dodaj do notatnika")
	Cond.pax_note_add(pj.id)
	ok(r.v2.paxLog.has(str(int(pj.id))) and String(r.v2.paxLog[str(int(pj.id))].text).contains("Pochodzi"), "P7: wpis w dzienniku po przycisku: kim jest i skąd")
	ok(Cond.pax_noted(pj), "pasażer oznaczony jako wpisany")


# ---------------------------------------------------------------- sojusznicy z hasłami (odpowiedź autorki)

## Odpowiedź autorki: sojusznicy są później, gdy w fabule przyda się pomoc w budowaniu (np. ręki)
## czy części, których konduktor jeszcze nie umie zrobić.
func _ally_gate() -> void:
	_fresh()
	var r = Game.run
	Game.meta.v2.journalOpen = true
	Game.meta.v2.found["kn_pax"] = true
	for k in r.items.keys():
		if typeof(r.items[k]) == TYPE_FLOAT or typeof(r.items[k]) == TYPE_INT:
			r.items[k] = 0.0
	var p := {}
	for x in r.passengers:
		if not Cond.is_traveler(x) and not Cond.pax_special(x) and not bool(x.get("traitor", false)) and not bool(x.get("liar", false)) and x.get("stow") == null:
			p = x
			break
	Cond.pax_note_add(p.id)
	ok(not Cond.ally_open() and Cond.ally_need_now() == "" and not Cond.ally_open_check(), "Sojusznicy później: na początku ich nie ma")
	ok(not Cond.can_ally(p) and Cond.ally_add(p.id) == "no", "Sojusznicy później: w dzienniku nie ma jeszcze przycisku")
	var eng := {"id": "rama_x", "final": false}
	ok(Game.part_block(eng) == "Nie umiesz tego zrobić." and not String(Cond.lab_ok().why).contains("sojusznik") and not Cond.machine_why("piec").contains("sojusznik"), "Sojusznicy później: przed nimi bez słowa „sojusznik”")
	# części pociągu z Warsztatu nie otwierają sojuszników (materiały na nie są od pierwszej minuty)
	var part: Dictionary = Data.train_parts[0]
	for k in Game.part_cost(part).keys():
		r.items[k] = float(Game.part_cost(part)[k])
	ok(Cond.ally_need_now() == "", "Sojusznicy później: materiały na część pociągu to jeszcze za mało")
	# złącze (część ręki zastępczej): konduktor ma składniki, brakuje tylko fachu
	Cond._give("stal", 1.0)
	Cond._give("kable", 1.0)
	var why := [""]
	var cb := func(k, i):
		if k == "ally_open":
			why[0] = String(i.get("why", ""))
	Bus.v2_event.connect(cb)
	_tick(2.5)
	ok(not Cond.ally_open() and why[0] == "" and Cond.ally_need_now() == "recipe", "Sojusznicy później: same materiały na część z fachem to jeszcze za mało (nie od tak)")
	Ext.on_body_taken("prawa_reka")
	ok(Cond.ally_open() and why[0] == "deficit", "Sojusznicy później: demon zabrał rękę, trzeba ją zbudować")
	ok(Cond.can_ally(p) and Game.part_block(eng) == "Potrzebny sojusznik: inżynier", "Sojusznicy później: teraz przycisk i powód z sojusznikiem")
	Game.start_run({"pet": "dog"})
	ok(Cond.ally_open(), "Sojusznicy później: zostają otwarci w kolejnych życiach")
	# ręka: demon zabrał część ciała
	_fresh()
	why[0] = ""
	Ext.on_body_taken("prawa_reka")
	ok(Cond.ally_open() and why[0] == "deficit", "Sojusznicy później: otwierają się, gdy trzeba zbudować rękę")
	# skrawek naukowca: potrzeba kogoś, kto umie budować
	_fresh()
	why[0] = ""
	Game.meta.v2.found["scientist"] = true
	ok(Cond.ally_open_check() and why[0] == "end", "Sojusznicy później: otwierają się przy skrawku o maszynie")
	Bus.v2_event.disconnect(cb)
	# stare zapisy z sojusznikami
	_fresh()
	Cond.learned_jobs()["lekarz"] = true
	ok(Cond.ally_open(), "Sojusznicy później: stary zapis z nauką od sojusznika ma ich otwartych")


func _allies() -> void:
	_ally_gate()
	_allies_before_pw()
	_fresh()
	var r = Game.run
	Game.meta.v2.journalOpen = true
	Game.meta.v2.found["kn_pax"] = true
	Game.meta.v2.allyPw = true
	var plain := []
	for p in r.passengers:
		if not Cond.is_traveler(p) and not bool(p.get("scientist", false)) and not bool(p.get("bear", false)):
			plain.append(p)
	var p: Dictionary = plain[0]
	var p2: Dictionary = plain[1]
	var q: Dictionary = plain[2]
	ok(not Cond.can_ally(p), "Sojusznicy: tylko z notatnika")
	Cond.pax_note_add(p.id)
	Cond.pax_note_add(p2.id)
	ok(Cond.can_ally(p) and Cond.journal_counts().get("sojusznicy", 0) == 0, "Sojusznicy: można zrobić sojusznika, karty jeszcze nie ma")
	ok(Cond.ally_pairs_free().size() >= 1, "Sojusznicy: hasło z listy (przykład autorki)")
	ok(Cond.ally_add(p.id, "Zjadłem kromkę.", "Wolę z dżemem.") == "", "Sojusznicy: hasło zapisane")
	ok(Cond.ally_pairs_free().is_empty(), "Sojusznicy: zajęte hasło znika z listy")
	ok(Cond.ally_add(p2.id, "zjadłem kromkę", "Coś innego.") == "used", "Sojusznicy: hasła nie mogą się powtarzać")
	ok(Cond.ally_add(p2.id, "Raz.", "raz") == "same" and Cond.ally_add(p2.id, "", "Dwa.") == "empty", "Sojusznicy: dwa różne zdania")
	ok(Cond.ally_add(p2.id, "Pada deszcz.", "Mam parasol.") == "", "Sojusznicy: drugi sojusznik z własnym hasłem")
	ok(int(Cond.journal_counts().get("sojusznicy", 0)) == 2 and Cond.ally_list().size() == 2, "Sojusznicy: karta w dzienniku")
	# odpowiedź autorki: kto uczy robić rzeczy, musi być sojusznikiem; sam pasażer z fachem nie wystarcza
	var tj := String(p.job) if String(p.job) != String(q.job) else "inzynier"
	ok(Cond.ally_job(String(p.job)), "Sojusznicy: fach sojusznika się liczy")
	if String(q.job) != String(p.job) and String(q.job) != String(p2.job):
		ok(not Cond.ally_job(String(q.job)), "Sojusznicy: pasażer z fachem, który nie jest sojusznikiem, niczego nie uczy")
	ok(tj != "", "Sojusznicy: fach do sprawdzenia")
	var al_ph: Array = Cond.ally_list()
	ok((al_ph[0].get("photo", {}) as Dictionary).is_empty(), "Sojusznicy: bez zdjęcia karta ma postać z pytajnikiem")
	r.items.aparat = 1.0
	r.items.film = 2.0
	ok(Game.photo(p.id) and not (Cond.ally_list()[0].get("photo", {}) as Dictionary).is_empty(), "Sojusznicy: zdjęcie wkleja się też na kartę sojusznika")
	var eng := {"id": "rama_x", "final": false}
	var al_keep: Array = Cond.allies().duplicate()
	var lj_keep: Dictionary = Cond.learned_jobs().duplicate()
	Cond.allies().clear()
	Cond.learned_jobs().clear()
	ok(Game.part_block(eng) == "Potrzebny sojusznik: inżynier", "budowę w Warsztacie odblokowuje sojusznik inżynier")
	var ep: Dictionary = Game.make_passenger("inzynier")
	Cond.allies().append({"pid": int(ep.id), "a": "", "b": "", "look": ep.look, "name": "", "bg": "black", "job": "inzynier", "home": "", "age": 30})
	ok(Game.part_block(eng) == "", "sojusznik inżynier, nawet gdy wysiadł: konduktor już umie i ma narzędzia")
	var plyn := {}
	for rc in Ext.recipes():
		if String(rc.def.id) == "plyn":
			plyn = rc
	if not plyn.is_empty():
		ok(String(plyn.why).begins_with("Potrzebny sojusznik") or String(plyn.why) == "Brakuje składników" or bool(plyn.ok), "przepis z fachem: sojusznik zamiast Albumu (" + String(plyn.why) + ")")
	Cond.allies().clear()
	Cond.learned_jobs().clear()
	ok(not Cond.lab_ok().ok and String(Cond.lab_ok().why).contains("sojusznik"), "laboratorium bez sojusznika lekarza albo chemika")
	Cond.allies().append_array(al_keep)
	Cond.learned_jobs().merge(lj_keep)
	# odpowiedź autorki: czego konduktor nauczył się od sojusznika, zostaje po śmierci
	var lj_run: Dictionary = Game.run
	var lj_m: Dictionary = Game.meta.duplicate(true)
	Cond.learned_jobs().clear()
	_ally_with("lekarz")
	ok(Cond.lab_ok().ok and bool(Cond.learned_jobs().get("lekarz", false)), "Nauka: sojusznik lekarz uczy laboratorium")
	Game.start_run({"pet": "dog"})
	ok(Cond.allies().is_empty() and Cond.lab_ok().ok, "Nauka: po śmierci sojuszników nie ma, laboratorium konduktor dalej umie")
	ok(not Cond.ally_job("kowal") or bool(lj_m.v2.get("learned", {}).get("kowal", false)), "Nauka: fachu, którego nikt nie uczył, nie ma")
	Game.meta = lj_m
	Game.run = lj_run
	# sojusznik podchodzi i mówi swoje zdanie; gracz wybiera odpowiedź
	p.allyCall = true
	p.chat = true
	var d := Cond.speak(p.id)
	var ids := []
	for o in d.options:
		ids.append(String(o.id))
	ok(String(d.text) == "Zjadłem kromkę." and ids.size() == 2 and String(ids[0]).begins_with("ally_b"), "Sojusznicy: sojusznik mówi hasło, do wyboru odpowiedzi")
	var right := int(p.allyOpts.find("Wolę z dżemem."))
	var res := Cond.dialog_choose(p.id, "ally_b%d" % right)
	ok(bool(res.close) and not bool(p.allyCall) and not bool(p.chat), "Sojusznicy: dobra odpowiedź, rozmawiają")
	p.allyCall = true
	p.chat = true
	Cond.speak(p.id)
	res = Cond.dialog_choose(p.id, "ally_b%d" % (1 - int(p.allyOpts.find("Wolę z dżemem."))))
	ok(String(res.text) == "" and bool(res.close), "Sojusznicy: zła odpowiedź, bez rozmowy")
	# konduktor mówi hasło: sojusznik odpowiada (w następnym przejeździe; po dobrej odpowiedzi hasło już padło)
	p.allyLeg = -1
	p.chat = true
	d = Cond.speak(p.id)
	var has_ask := false
	for o in d.options:
		if String(o.id) == "ally_ask":
			has_ask = true
	ok(has_ask, "Sojusznicy: konduktor może powiedzieć hasło")
	res = Cond.dialog_choose(p.id, "ally_ask")
	ok(String(res.text) == "Wolę z dżemem.", "Sojusznicy: sojusznik odpowiada na hasło")
	# podobny z wyglądu nie zna hasła: Zostaw albo Wywal
	q.liar = true
	q.chat = true
	q.need = null
	q.impost = int(p.id)
	q.look = (p.look as Dictionary).duplicate(true)
	d = Cond.speak(q.id)
	ok(not d.get("noteBtn", false) or bool(d.get("noted", false)), "Sojusznicy: podszywający się nie ma przycisku zapisu, którego sojusznik nie ma")
	res = Cond.dialog_choose(q.id, "ally_ask")
	d = Cond.speak(q.id)
	ids = []
	for o in d.options:
		ids.append(String(o.id))
	ok(String(res.text) == "…" and ids == ["ally_keep", "ally_out"], "Sojusznicy: podszywający się nie odpowiada, Zostaw albo Wywal")
	Cond.dialog_choose(q.id, "ally_out")
	ok(not r.passengers.has(q), "Sojusznicy: Wywal wyrzuca z pociągu")
	# na czarnym przystanku kłamca albo zdrajca upodabnia się do sojusznika
	var keep := float(Data.v2.allies.impostChance)
	Data.v2.allies.impostChance = 1.0
	for x in r.passengers:
		x.erase("impost")
	plain[3].liar = true
	Cond._ally_arrive()
	var imp := {}
	for x in r.passengers:
		if x.has("impost"):
			imp = x
	Data.v2.allies.impostChance = keep
	ok(not imp.is_empty() and S_look_same(imp.look, Cond.ally_of(int(imp.impost)).look), "Sojusznicy: podszywający się wygląda jak sojusznik")


## Odpowiedź autorki: zanim są hasła, raz ktoś wygląda dokładnie jak sojusznik i okazuje się zdrajcą; wtedy konduktor
## wymyśla hasła. Zwierzę z czujnością daje szansę, że podszywający się zdradzi się.
func _allies_before_pw() -> void:
	_fresh()
	var r = Game.run
	Game.meta.v2.journalOpen = true
	Game.meta.v2.found["kn_pax"] = true
	Game.meta.v2.allyOpen = true
	var plain := []
	for x in r.passengers:
		if not Cond.is_traveler(x) and not Cond.pax_special(x) and not bool(x.get("traitor", false)) and not bool(x.get("liar", false)) and x.get("stow") == null:
			plain.append(x)
	var p: Dictionary = plain[0]
	Cond.pax_note_add(p.id)
	ok(not Cond.ally_pw_open(), "Hasła: na początku ich nie ma")
	# w świecie jest tylko jeden konduktor: nikt z pasażerów nie ma tego fachu
	var kond := 0
	for i in 400:
		if String(Game.make_passenger().get("job", "")) == "konduktor":
			kond += 1
	ok(kond == 0, "Pasażerowie: żaden nie jest konduktorem")
	ok(Cond.ally_add(p.id, "Zjadłem kromkę.", "Wolę z dżemem.") == "" and String(Cond.ally_of(p.id).a) == "" and not Cond.ally_list()[0].needPw, "Hasła: sojusznik najpierw bez hasła")
	p.allyCall = true
	p.chat = true
	p.need = null
	var d := Cond.speak(p.id)
	var ids := []
	for o in d.options:
		ids.append(String(o.id))
	ok(ids.has("talk") and not ids.has("ally_ask") and not String(ids[0]).begins_with("ally_b"), "Hasła: sojusznik bez hasła po prostu rozmawia")
	p.chat = false
	p.allyCall = false
	# przed hasłami nie ma zwykłych podszywających się, tylko ten jeden raz (na czarnym przystanku)
	r.stats.stations = int(r.stats.stations) + int(Cond._rule(["allies", "firstAfter"], 1))
	r.pet.sk = {"watch": 4, "hunt": 0, "collect": 0}
	Cond._ally_arrive()
	var imp := {}
	var n := 0
	for x in r.passengers:
		if x.has("impost"):
			imp = x
			n += 1
	ok(n == 1 and bool(imp.get("impFirst", false)) and bool(imp.get("liar", false)) and not bool(imp.get("traitor", false)) and S_look_same(imp.look, p.look) and bool(imp.get("chat", false)), "Hasła: raz kłamca wygląda dokładnie jak sojusznik i podchodzi")
	imp.need = null
	d = Cond.speak(imp.id)
	ok(String(d.name) == Cond.speaker(p) and String(d.info) == Cond.pax_info(p) and String(d.bg) == Cond.portrait_bg(p), "Hasła: ten sam opis co sojusznik w dzienniku")
	var e := {}
	Cond.decorate_view_pax(e, imp)
	ok(not e.has("stress"), "Hasła: zwierzę nie psuje tej chwili")
	Cond._ally_arrive()
	n = 0
	for x in r.passengers:
		if x.has("impost"):
			n += 1
	ok(n == 1, "Hasła: tylko jeden taki")
	var loops0 := int(Game.meta.loops)
	var res := Cond.dialog_choose(imp.id, "talk")
	ok(bool(res.close) and String(res.text) == "" and bool(r.over) and Game.death != null and String(Game.death.reason) == "impost" and not bool(imp.get("impFirst", false)), "Hasła: kłamca w twarzy sojusznika zabija konduktora")
	ok(not Cond.ally_pw_open() and bool(Game.meta.v2.get("pwNext", false)), "Hasła: myśl konduktora dopiero w następnym życiu")
	ok(bool(Game.meta.v2.get("tales", {}).get("liar", false)) and int(Game.death.gain) >= 6, "Punkty +5: kłamca w twarzy sojusznika")
	# dalej ten sam wagon jako tło testu (tak jak następne życie)
	r.over = false
	Game.death = null
	Game.meta.loops = loops0
	var said := [""]
	var pw_cb := func(k, i):
		if k == "ally_pw":
			said[0] = String(i.get("say", ""))
	Bus.v2_event.connect(pw_cb)
	Cond._tick_allies(0.0)
	ok(not Cond.ally_pw_open(), "Hasła: myśl chwilę po starcie")
	Cond._tick_allies(float(Data.v2.allies.pwSayAfter) + 0.1)
	Bus.v2_event.disconnect(pw_cb)
	ok(Cond.ally_pw_open() and Cond.info_known("allyPw") and said[0].begins_with("To nie był") and said[0].contains("Muszę coś wymyślić, aby nie dać się znowu nabrać…") and not Game.meta.v2.has("pwNext"), "Hasła: konduktor wymyśla hasła (zdanie autorki, wpis w Informacjach)")
	Cond._ally_arrive()
	ok(not Cond._v().has("impFirst") or not bool(Cond._passenger(int(Cond._v().impFirst)).get("impFirst", false)), "Hasła: scena się nie powtarza")
	# teraz dawny sojusznik dostaje hasło
	ok(Cond.ally_needs_pw(p) and bool(Cond.ally_list()[0].needPw) and not Cond.can_ally(p), "Hasła: sojusznik bez hasła czeka na hasło")
	ok(Cond.ally_add(p.id, "Zjadłem kromkę.", "Wolę z dżemem.") == "" and String(Cond.ally_of(p.id).b) == "Wolę z dżemem." and Cond.allies().size() == 1 and not Cond.ally_needs_pw(p), "Hasła: hasło dla dawnego sojusznika")
	# zwierzę z czujnością: szansa według poziomu
	ok(is_equal_approx(Cond.pet_sniff(), float(Data.v2.allies.petSniff[3])), "Zwierzę: szansa według czujności")
	r.pet.sk.watch = 0
	ok(Cond.pet_sniff() == 0.0, "Zwierzę: bez czujności nic")
	imp.allyLeg = -1
	d = Cond.speak(imp.id)
	ids = []
	for o in d.options:
		ids.append(String(o.id))
	ok(ids.has("ally_ask") and not String(d.text).contains("warczy"), "Hasła: teraz można sprawdzić hasłem")
	var keep: Array = Data.v2.allies.petSniff
	Data.v2.allies.petSniff = [1.0, 1.0, 1.0, 1.0]
	r.pet.sk.watch = 1
	p.allyLeg = -1
	p.chat = false
	d = Cond.speak(p.id)
	ok(not String(d.text).contains("warczy"), "Zwierzę: na prawdziwego sojusznika nie warczy")
	imp.erase("sniffLeg")
	d = Cond.speak(imp.id)
	ids = []
	for o in d.options:
		ids.append(String(o.id))
	Data.v2.allies.petSniff = keep
	ok(String(d.text).contains("warczy") and ids == ["ally_keep", "ally_out"], "Zwierzę: warczy na podszywającego się, Zostaw albo Wywal")
	Cond.dialog_choose(imp.id, "ally_out")
	ok(not r.passengers.has(imp), "Zwierzę: Wywal wyrzuca podszywającego się")
	# kolejna gra: konduktor pamięta o hasłach; odpowiedź autorki: świat się nie zmienia, sojusznicy zostają
	var n_al := Cond.allies().size()
	Cond.world_store()
	Game.start_run({"pet": "dog"})
	ok(Cond.ally_pw_open() and Cond.allies().size() == n_al and n_al > 0, "Hasła: w kolejnej grze od razu z hasłem, sojusznicy zostają")


## Odpowiedź autorki: +5 punktów raz na całą grę za sytuacje z małą historią (bez komunikatu w trakcie gry).
func _tales() -> void:
	_fresh()
	var r = Game.run
	var seen := []
	var cb := func(k, i):
		if k == "tale":
			seen.append(String(i.id))
	Bus.v2_event.connect(cb)
	# niedźwiedź: układ dobity
	var bear: Dictionary = Game.make_passenger()
	bear.bear = true
	Cond._bear_choose(bear, "bear_ok")
	Cond._bear_choose(bear, "bear_ok")
	ok(Cond.tale_points() == 5 and seen == ["bear"], "Punkty +5: niedźwiedź, raz")
	# rzut podróżnika przeżyty (liczba 2: dwie kości zawsze dają co najmniej 2)
	Cond._v().curse = {"n": 2, "name": ""}
	Cond._tv_roll()
	ok(Cond.tale_points() == 10 and seen.has("dice"), "Punkty +5: przeżyty rzut podróżnika")
	# pierwszy zdrajca wyrzucony (inny zdrajca nic nie daje)
	var other: Dictionary = Game.make_passenger()
	other.traitor = true
	other.trWhy = "chat"
	other.marks = {"traitor": true}
	r.passengers.append(other)
	Cond.throw_off(other.id)
	ok(Cond.tale_points() == 10, "Punkty +5: zwykły zdrajca nic nie daje")
	var t: Dictionary = Game.make_passenger()
	t.traitor = true
	t.trWhy = "first"
	t.marks = {"traitor": true}
	r.passengers.append(t)
	Cond.throw_off(t.id)
	ok(Cond.tale_points() == 15 and seen.has("traitor"), "Punkty +5: pierwszy zdrajca wyrzucony")
	# gapowicz zatrzymany w pociągu i oddany w daninie
	var g: Dictionary = Game.make_passenger()
	Cond.on_tribute_given([g])
	ok(Cond.tale_points() == 15, "Punkty +5: zwykły pasażer w daninie nic nie daje")
	g.stowTaken = true
	Cond.on_tribute_given([g])
	ok(Cond.tale_points() == 20 and seen.has("stow"), "Punkty +5: zatrzymany gapowicz oddany demonowi")
	# szósta sytuacja: pierwsza zbudowana ręka zastępcza (noga nic nie daje)
	r.body.prawa_noga = "gone"
	Ext._finish_build({"key": "prawa_noga", "part": "prawa_noga", "target": "limb", "label": "Prawa noga"})
	ok(Cond.tale_points() == 20, "Punkty +5: noga nic nie daje")
	r.body.lewa_reka = "gone"
	Ext._finish_build({"key": "lewa_reka", "part": "lewa_reka", "target": "limb", "label": "Lewa ręka"})
	ok(Cond.tale_points() == 25 and seen.has("hand") and String(r.body.lewa_reka) == "ok", "Punkty +5: pierwsza ręka zastępcza")
	Bus.v2_event.disconnect(cb)
	# po śmierci: doliczone bez mnożnika
	var pts := Cond.run_points()
	var base := maxi(1, int(round(float(pts.total) * float(Game.S.echoMul))))
	Game.die("tribute")
	ok(Game.death != null and int(Game.death.gain) == base + 25, "Punkty +5: doliczone po śmierci, bez mnożnika")
	# raz na całą grę: w kolejnym życiu te same sytuacje nic nie dają
	Game.start_run({"pet": "dog"})
	Cond.tale("bear")
	Cond.tale("dice")
	ok(Cond.tale_points() == 0, "Punkty +5: raz na całą grę")
	Cond.tale("liar")
	ok(Cond.tale_points() == 5, "Punkty +5: kłamca liczy się osobno")


## Odpowiedź autorki: fabuła rozłożona na życia (tabela), hasła po podróżniku, demon nieobecny od połowy 9. części,
## punkt tańszy o 3% od bezpiecznego momentu, kroki zakończenia rozłożone.
func _life(n: int) -> void:
	Game.meta.loops = n - 1


func _lives_table() -> void:
	_fresh()
	var r = Game.run
	ok(Cond.life_no() == 1, "Życia: pierwsza gra to 1. życie")
	# zdrajcy i podróżnik od 3. życia
	var p: Dictionary = Game.make_passenger("rolnik")
	r.passengers.append(p)
	ok(not Cond.make_traitor(p, "chat"), "Życia: w 1. życiu nie ma zdrajców")
	r.station = 40
	ok(not Cond.traveler_ok(), "Życia: w 1. życiu nie ma podróżnika")
	_life(3)
	ok(not Cond.make_traitor(p, "chat"), "Zdrajcy: kolejni dopiero po pierwszym")
	Cond._v().trFirst = true
	ok(Cond.make_traitor(p, "chat") and Cond.traveler_ok(), "Życia: zdrajcy i podróżnik od 3. życia")
	# mężczyzna w niedźwiedzim polarze od 4. życia
	_life(3)
	r.v2.erase("bearPid")
	Cond._bear_arrive()
	ok(int(r.v2.get("bearPid", 0)) == 0, "Życia: w 3. życiu nie ma mężczyzny w niedźwiedzim polarze")
	_life(4)
	Cond._bear_arrive()
	ok(int(r.v2.get("bearPid", 0)) != 0, "Życia: mężczyzna w niedźwiedzim polarze od 4. życia")
	# kartki o zdrajcach i o zupie od 3. życia
	_life(1)
	var nf: Dictionary = Game.meta.v2.found
	var seen_zdr := false
	for i in 40:
		var id := Cond._next_cnote()
		if id == "":
			break
		if id in ["kn_zdr", "kn_zupa"]:
			seen_zdr = true
		nf[id] = true
	ok(not seen_zdr, "Życia: kartki o zdrajcach i o zupie nie w 1. życiu")
	_life(3)
	var nx := Cond._next_cnote()
	ok(nx in ["kn_zdr", "kn_zupa", "kn_sen"] or nf.has("kn_zdr"), "Życia: kartki o zdrajcach i o zupie od 3. życia")
	# sceny demona 3–7 według życia
	_fresh()
	r = Game.run
	var dm := Demon.st()
	dm.scenes = {"s1": true, "s2": true}
	dm.since = 10
	r.station = 60
	var keep_need = Data.v2.demon.scenes.duplicate()
	for k in Data.v2.demon.scenes.keys():
		Data.v2.demon.scenes[k] = 0
	r.demon = {"sceneDone": ""}
	ok(Demon.scene_due("after") == "", "Życia: scena 3 nie przed 6. życiem")
	_life(6)
	ok(Demon.scene_due("after") == "s3", "Życia: scena 3 w 6. życiu")
	dm.scenes.s3 = true
	dm.scenes.s4 = true
	dm.s4Loop = 0
	ok(Demon.scene_due("after") == "", "Życia: scena 5 nie przed 7. życiem")
	_life(7)
	ok(Demon.scene_due("after") == "s5", "Życia: scena 5 w 7. życiu")
	Data.v2.demon.scenes = keep_need
	# kłamca raz, myśl zaraz po nim, hasła dopiero od 5. życia (po podróżniku)
	_fresh()
	var said := []
	var cb := func(k, i):
		if k in ["ally_pw", "ally_pw_wait"]:
			said.append(k)
	Bus.v2_event.connect(cb)
	Cond.tale("liar")
	Game.meta.v2.pwNext = true
	_life(2)
	Game.start_run({"pet": "dog"})
	Game.run.phase = "travel"
	Cond.ally_add(int(Game.make_passenger("lekarz").id))
	for i in 10:
		Cond._tick_allies(1.0)
	ok(said == ["ally_pw_wait"] and not Cond.ally_pw_open(), "Hasła po podróżniku: w życiu po kłamcy jest tylko myśl")
	Cond._ally_first_impost()
	ok(not Game.run.v2.has("impFirst"), "Hasła po podróżniku: kłamca nie wraca przed hasłami")
	_life(5)
	Game.start_run({"pet": "dog"})
	Game.run.phase = "travel"
	Cond._tick_allies(1.0)
	ok(Cond.ally_pw_open() and said.size() == 2, "Hasła po podróżniku: hasła od 5. życia")
	Bus.v2_event.disconnect(cb)
	# zakończenie i przesłuchania według życia
	_life(10)
	ok(not Cond.life_ok("ending") and Cond.life_ok("interrog"), "Życia: przesłuchania od 9., zakończenie nie przed 11. życiem")
	_life(11)
	ok(Cond.life_ok("ending"), "Życia: zakończenie od 11. życia")
	# punkt tańszy o 3% od śmierci kończącej 3. życie
	_life(2)
	ok(is_equal_approx(Cond.point_cost(), 1.0), "Punkty 3%: 2. życie bez zmian")
	_life(3)
	ok(is_equal_approx(Cond.point_cost(), 0.97), "Punkty 3%: koniec 3. życia, punkt za 97%")
	_life(5)
	ok(is_equal_approx(Cond.point_cost(), 0.97 * 0.97 * 0.97), "Punkty 3%: kolejne śmierci, coraz taniej")
	# demon nieobecny od połowy 9. części (po drugim przesłuchaniu)
	_fresh()
	ok(not Cond.demon_absent(), "Demon: przed przesłuchaniami jest obecny")
	Game.meta.story.seen["zd1"] = true
	ok(not Cond.demon_absent(), "Demon: po pierwszym przesłuchaniu jeszcze obecny")
	Game.meta.story.seen["zd2"] = true
	var spoke := []
	var cb2 := func(k, i):
		if k == "demon_say":
			spoke.append(i)
	Bus.v2_event.connect(cb2)
	Demon._say("Ha, ha, ha.", "laugh", true)
	Bus.v2_event.disconnect(cb2)
	ok(Cond.demon_absent() and spoke.is_empty() and Game.say("greet") == "", "Demon: od połowy 9. części nie mówi i się nie śmieje")
	ok(Sprites.demon(96, "away") != null and Sprites.EYES.has("away"), "Demon: nieobecny wygląd (oczy w dół, bez błysku)")
	# 9. część rozłożona na życie: fragmenty z przesłuchań co lives.interrogGap przystanków
	_life(9)
	Game.start_run({"pet": "dog"})
	Game.meta.story.seen.erase("zd1")
	Game.meta.story.seen.erase("zd2")
	Game.meta.x.erase("zdAtS")
	Game.meta.x.asked = 2
	if not Game.meta.has("stats"):
		Game.meta.stats = {}
	Game.meta.stats.stations = 1000
	Game.run.x.prison = [{"id": 9901, "name": "x", "look": {}, "from": "", "asked": -1}]
	Game.run.station = 3
	Ext.interrogate(9901)
	var zd_a := bool(Game.meta.story.seen.get("zd1", false))
	Game.meta.x.asked = 5
	Game.meta.stats.stations = 1010
	Game.run.station = 4
	Ext.interrogate(9901)
	var zd_b := bool(Game.meta.story.seen.get("zd2", false))
	Game.meta.x.asked = 8
	Game.meta.stats.stations = 1000 + int(Data.v2.lives.interrogGap)
	Game.run.station = 6
	Ext.interrogate(9901)
	ok(zd_a and not zd_b and bool(Game.meta.story.seen.get("zd2", false)), "Przesłuchania: drugi fragment dopiero po lives.interrogGap przystankach")
	# 11. część bardziej rozłożona: po oddaniu części naukowiec czeka ending.stepGap przystanków
	var e := Cond._endg()
	e.stepAtS = int(Game.meta.stats.stations)
	ok(Cond.end_step_wait() == int(Data.v2.ending.stepGap) and int(Data.v2.ending.stepGap) > 0, "Koniec: przerwa między krokami")
	Game.meta.stats.stations = int(Game.meta.stats.stations) + int(Data.v2.ending.stepGap)
	ok(Cond.end_step_wait() == 0, "Koniec: po przerwie naukowiec mówi dalej")


func S_look_same(a: Dictionary, b: Dictionary) -> bool:
	return Sprites.look_hash(a) == Sprites.look_hash(b)


# ---------------------------------------------------------------- Prompt 8: pierwszy demon, podróżnik, zdrajcy

func _pax_by(key: String, val) -> Dictionary:
	for p in Game.run.passengers:
		if p.get(key) == val:
			return p
	return {}


func _prompt8() -> void:
	# --- Pierwszy demon w nowym zapisie: test na ślepo, lekarz z walizką, śmierć w wagonie
	_fresh()
	var r = Game.run
	var cases := 0
	for p in r.passengers:
		if int(p.look.get("suitcase", 0)) == 1:
			cases += 1
	ok(cases == 6, "P8: w pierwszej grze 6 osób wozi walizki")
	var bag_ok := true
	var band_ok := true
	var doc_ok := true
	var kinds := {}
	var bad_who := ""
	for p in r.passengers:
		var b := int(p.look.get("bag", 0))
		kinds[b] = true
		bag_ok = bag_ok and b >= 1 and b <= 3
		var one_ok: bool = ((b == 3) == (Cond.job_band(String(p.job)) >= 0)) and (b != 3 or int(p.look.band) == Cond.job_band(String(p.job)))
		if not one_ok and band_ok:
			bad_who = "%s bag=%d band=%s keys=%s" % [String(p.job), b, str(p.look.get("band")), str(p.keys())]
		band_ok = band_ok and one_ok
		if int(p.look.get("suitcase", 0)) == 1:
			doc_ok = doc_ok and b == 3 and int(p.look.band) == 0
	ok(bag_ok and kinds.has(1), "P30: każdy pasażer ma walizkę albo duży plecak")
	ok(band_ok, "P30: czarna walizka z opaską tylko u fachów ze sprzętem, kolor według zawodu " + bad_who)
	ok(doc_ok, "P30: walizka lekarza z pierwszej gry jest czarna z zieloną opaską")
	ok(not Cond.bands_known() and Cond.info_list().is_empty(), "P30: na początku gracz nie zna znaczenia kolorów")
	var cook := Game.make_passenger("kucharz")
	var smith := Game.make_passenger("kowal")
	var tailor := Game.make_passenger("krawiec")
	var pick := Game.make_passenger("kieszonkowiec")
	ok(int(cook.look.bag) == 3 and int(cook.look.band) == 2 and int(smith.look.band) == 4 and int(tailor.look.band) == 7 and int(pick.look.bag) != 3, "odp.: kucharz żółta, kowal brązowa, krawiec pomarańczowa, kieszonkowiec bez czarnej walizki")
	var groups: Dictionary = Data.v2.luggage.bands
	ok(groups.size() == 8 and (groups.green as Array).has("lekarz") and (groups.pink as Array).has("chemik") and not (groups.green as Array).has("kucharz"), "autorka: kolor = dziedzina (zielony medycyna, różowy chemia)")
	var med := Game.make_passenger("mechanik")
	med.look.gender = "m"
	Cond._band_learn(med)
	ok(not Cond.info_known("bandBlue"), "w pierwszej grze kolory dopiero po historii z umierającym")
	ok(not Cond.journal_unlocked(), "P8: w pierwszej grze nie ma dziennika")
	Game.enter_demon()
	Game.demon_act("continue")
	Game.demon_act("roll")
	var d: Dictionary = r.demon
	ok(bool(d.get("test", false)) and String(d.mode) == "tribute" and not bool(d.meat.accepted) and int(d.need) >= 2 and int(d.need) <= 3, "P8: pierwsza danina to test: ludzie, bez mięsa, 2–3 osoby")
	Game.demon_act("continue")
	var ids := []
	for i in int(d.need):
		ids.append(r.passengers[i].id)
	Game.demon_act("pay", {"ids": ids, "meat": 0, "bound": 0})
	ok(String(d.stage) == "laugh" and bool(Game.meta.v2.get("firstTestDone", false)), "P8: demon wybucha śmiechem i nic nie mówi")
	ok(String(r.v2.ft.stage) == "given" and int(r.v2.ft.doc.look.get("suitcase", 0)) == 1 and int(r.v2.ft.doc.look.get("bag", 0)) == 3 and int(r.v2.ft.doc.look.get("band", -1)) == 0, "P8: jeden z oddanych był lekarzem z walizką")
	Game.demon_act("continue")
	ok(String(d.stage) == "scene" and String(d.scene) == "s1", "P15: po śmiechu przy pierwszej transakcji scena 1")
	ok(String(Demon.pages("s1")[0].text) == "Wiesz, że śmiejesz się nieszczerze?" and String(Demon.pages("s1")[0].who) == "player", "P15: scena 1 zaczyna gracz")
	while int(d.get("scenePage", 0)) < Demon.pages("s1").size() - 1:
		Game.demon_act("next")
	Game.demon_act("continue")
	ok(r.demon == null and not Cond.first_test() and Demon.seen("s1"), "P8: demon odchodzi, test się nie powtarza")
	Cond._ft_arrive()
	Cond._ft_depart()
	var woman := _pax_by("ftWoman", true)
	ok(not woman.is_empty() and String(woman.look.gender) == "f" and bool(woman.chat), "P8: po następnym przystanku kobieta pyta o lekarza")
	var sp := Cond.speak(woman.id)
	ok(String(sp.kind) == "story" and String(sp.text).contains("zieloną opaską"), "odp.: kobieta pyta o lekarza i o pasażerów z zieloną opaską")
	Cond.dialog_choose(woman.id, "ft_remember")
	sp = Cond.speak(woman.id)
	ok(String(sp.name) == String(r.v2.ft.doc.name), "P8: gracz przypomina sobie oddaną osobę")
	Cond.dialog_choose(woman.id, "ft_lead")
	var dying := Cond._passenger(int(r.v2.ft.dying))
	ok(not dying.is_empty(), "P8: kobieta prowadzi do umierającego")
	var res := Cond.dialog_choose(woman.id, "ft_kneel")
	ok(not r.passengers.has(dying) and String(r.v2.ft.stage) == "done" and String(res.text) != "", "P8: pasażer umiera w wagonie")
	ok(typeof(Game.meta.v2.get("ftLook")) == TYPE_DICTIONARY, "twarz kobiety zapamiętana do zdjęcia (ciekawostka)")
	var il := Cond.info_list()
	var t0 := String(il[0].text) if il.size() > 0 else ""
	ok(Cond.bands_known() and il.size() == 2 and String(il[0].id) == "bandGreen" and (t0 == "Facet z czarną walizką i zieloną opaską okazał się lekarzem." or t0 == "Kobieta z czarną walizką i zieloną opaską okazała się lekarką.") and String(il[1].id) == "bandAsk", "odp.: wpis o lekarzu z zieloną opaską i o kobiecie, która pytała (bez listy kolorów): " + t0)
	Cond._band_learn(med)
	ok(Cond.info_known("bandBrown") and not Cond.info_known("bandYellow") and String(Cond.info_list()[2].text) == "Facet z czarną walizką i brązową opaską okazał się mechanikiem.", "odp.: kolejny kolor, gdy gracz pozna fach kogoś z czarną walizką")

	# --- Podróżnik
	_fresh()
	r = Game.run
	var T: Dictionary = Data.v2.traveler
	var keep := T.duplicate(true)
	T.appear = 0.0
	T.barter = 0.0
	var pid := Cond.tv_board()
	var tv := Cond._passenger(pid)
	ok(String(tv.get("job", "")) == "podroznik" and int(tv.look.get("gear", 0)) == 1 and bool(tv.chat), "P8: podróżnik wsiada z plecakiem i wykrzyknikiem")
	sp = Cond.speak(pid)
	ok(String(sp.kind) == "traveler" and sp.options.size() >= 3, "P8: podróżnik ma rzeczy zza przystanków (%d)" % sp.options.size())
	var p0 := Cond.tv_price(10.0)
	r.stats.stations = int(r.stats.stations) + 30
	ok(Cond.tv_price(10.0) > p0, "P8: ceny rosną razem z grą (%d → %d)" % [p0, Cond.tv_price(10.0)])
	r.items.plyty = 999.0
	r.items.zloto = 99.0
	r.items.proteza = 50.0
	var e0: Dictionary = tv.tvStock[0]
	var have0 := Cond.tv_have(String(e0.item))
	Cond.dialog_choose(pid, "tv_order_0")
	sp = Cond.speak(pid)
	var opts := []
	for o in sp.options:
		opts.append(String(o.id))
	ok(opts.has("tv_pay_plyty") and opts.has("tv_credit") and not opts.has("tv_pay_proteza"), "P8: płaci się zdobytym towarem; protezy dopiero po odblokowaniu")
	Game.meta.upgrades.v_limbs = 1
	var has_prot := false
	for g in Cond.tv_goods(30.0):
		if String(g.item) == "proteza":
			has_prot = true
	ok(has_prot, "P8: po odblokowaniu proteza też jest towarem")
	Game.meta.upgrades.v_limbs = 0
	T.agree = 0.0
	res = Cond.dialog_choose(pid, "tv_pay_plyty")
	sp = Cond.speak(pid)
	var still := false
	for o in sp.options:
		if String(o.id) == "tv_pay_plyty":
			still = true
	ok(not bool(res.close) and not still, "P8: podróżnik nie zawsze się zgadza (odrzucony towar znika z wyboru)")
	T.agree = 1.0
	var z0 := float(r.items.zloto)
	res = Cond.dialog_choose(pid, "tv_pay_zloto")
	ok(bool(res.close) and float(r.items.zloto) < z0 and bool(tv.get("tvKeep", false)), "P8: zapłata towarem, podróżnik bierze zlecenie")
	var o1: Dictionary = Cond.tv_orders().back()
	have0 = Cond.tv_have(String(e0.item))
	Cond._tv_stop()
	ok(not r.passengers.has(tv) and String(o1.stage) == "away", "P8: wysiada i idzie w nieznane")
	r.stats.stations = int(o1.back)
	Cond._tv_stop()
	ok(Cond.tv_have(String(e0.item)) >= have0 + float(e0.n) - 0.01 and Cond.tv_orders().is_empty(), "P8: wraca z rzeczą (%s ×%d)" % [String(e0.item), int(e0.n)])
	# kredyt: wraca po zapłatę jak po pożyczkę
	pid = Cond.tv_board()
	tv = Cond._passenger(pid)
	Cond.speak(pid)
	Cond.dialog_choose(pid, "tv_order_0")
	res = Cond.dialog_choose(pid, "tv_credit")
	var o2: Dictionary = Cond.tv_orders().back()
	ok(not bool(o2.paid) and not (o2.promise as Dictionary).is_empty() and String(res.text).contains("×"), "P8: zamówienie na kredyt z obietnicą")
	tv.boardS = int(r.stats.stations) - 9
	ok(Cond.commute_leave() >= 0 and r.passengers.has(tv), "P8: podróżnik z interesem nie wysiada z dojazdami")
	Cond._tv_stop()
	r.stats.stations = int(o2.back)
	Cond._tv_stop()
	ok(String(o2.stage) == "owed" and int(o2.due) > int(r.stats.stations), "P8: po powrocie przyjdzie po zapłatę za kilka przystanków")
	r.stats.stations = int(o2.due)
	Cond._tv_stop()
	var dp := _pax_by("tvOid", int(o2.oid))
	ok(String(o2.stage) == "due" and not dp.is_empty() and bool(dp.chat), "P8: podróżnik wraca po swoje")
	var pr: Dictionary = o2.promise
	Cond._give(String(pr.item), float(pr.n))
	sp = Cond.speak(dp.id)
	ok(String(sp.options[0].id) == "tv_repay" and bool(sp.options[0].ok), "P8: można oddać obiecane")
	Cond.dialog_choose(dp.id, "tv_repay")
	ok(String(o2.stage) == "done", "P8: dług spłacony")
	# kara: pół na pół liczba albo zabrany towar (wybiera konduktor)
	var seen_curse := false
	var seen_take := false
	for i in 40:
		var oo := {"oid": 900 + i, "base": 10.0, "stage": "due", "promise": {"item": "plyty", "n": 5}, "name": "X"}
		r.v2.curse = {}
		Cond._tv_penalty(oo, false)
		if Cond.curse_n() > 0:
			seen_curse = true
		elif String(oo.stage) == "take":
			seen_take = true
	ok(seen_curse and seen_take, "P8: kara pół na pół: liczba albo zabrana rzecz")
	r.v2.curse = {}
	var w0 := Cond.tv_curse_weights()
	ok(absf(float(w0[2]) - float(w0[12])) < 0.001, "P8: na początku każda liczba tak samo prawdopodobna")
	Game.meta.upgrades.v_traveler = 3
	var w1 := Cond.tv_curse_weights()
	ok(float(w1[12]) < float(w1[2]) * 0.3, "P8: ulepszony podróżnik rzadziej mówi wysokie liczby")
	Game.meta.upgrades.v_traveler = 0
	# NPC: podróżnik załatwia pasażerom, czego szukali
	T.barter = 1.0
	pid = Cond.tv_board()
	var needy: Dictionary = r.passengers[0]
	needy.need = {"item": "ubrania", "n": 2, "t": 40.0}
	Cond._tv_barter()
	ok(needy.need == null, "P8: podróżnik przynosi pasażerowi, czego szukał")
	# liczba na dwie kości rozstrzyga się na następnym przystanku
	r.v2.curse = {"n": 2}
	Cond._tv_roll()
	ok(bool(r.v2.curseRoll.ok) and float(r.v2.get("curseDie", 0.0)) <= 0.0, "P8: wystarczająco oczek, przeżyłeś")
	r.v2.curse = {"n": 13}
	Cond._tv_roll()
	_tick(3.0)
	ok(bool(r.over) and Game.death != null and String(Game.death.reason) == "traveler", "P8: za mało oczek: śmierć")
	Game.death = null
	for k in keep.keys():
		T[k] = keep[k]

	# --- Zdrajcy: pierwszy sam, kolejni z zaniedbań (maks. 6), trzy ataki
	_fresh()
	r = Game.run
	var TR: Dictionary = Data.v2.traitors
	var keep2 := TR.duplicate(true)
	for p in r.passengers:
		p.traitor = false
	r.station = 7
	Cond._tr_first()
	ok(Cond.traitor_count() == 0, "P8: przed 8. przystankiem nie ma zdrajcy")
	r.station = 8
	Cond._tr_first()
	var first := _pax_by("trWhy", "first")
	ok(Cond.traitor_count() == 1 and not first.is_empty() and int(first.wagon) == Cond.wagon(), "P8: pierwszy zdrajca pojawia się sam, w wagonie konduktora")
	Cond._tr_first()
	ok(Cond.traitor_count() == 1, "P8: pierwszy pojawia się raz")
	# Odpowiedź autorki: pierwszy zdrajca dyskretny, bez wpisów w pasku; w następnej grze inny
	var k1 := String(first.get("trKind", ""))
	ok(k1 in ["steal", "punch", "window"], "Autorka: pierwszy zdrajca ma jeden sposób przeszkadzania (%s)" % k1)
	var tr_msgs := []
	var on_tr_log := func(t, _k): tr_msgs.append(String(t))
	Bus.log_msg.connect(on_tr_log)
	r.v2.energy = 50
	Cond.traitor_attack(first)
	Bus.log_msg.disconnect(on_tr_log)
	ok(tr_msgs.is_empty() and not bool(first.get("traitorHint", false)), "Autorka: pierwszy zdrajca nie zostawia śladów w pasku %s" % str(tr_msgs))
	r.v2.sabPunch = 0.0
	r.x.window.jamT = 0.0
	ok(String(Game.meta.v2.get("trFirstLast", "")) == k1, "Autorka: zapamiętany sposób pierwszego zdrajcy")
	Cond._v().trFirst = true
	Cond._v().erase("trFirstS")
	TR.neglectChat = 5.0
	var cp: Dictionary = {}
	for p in r.passengers:
		if not bool(p.traitor) and Cond.pax_visible(p) and p.need == null:
			cp = p
			break
	cp.chat = true
	cp.chatT = 0.05
	_tick(0.2)
	ok(bool(cp.traitor) and String(cp.get("trWhy", "")) == "chat", "P8: zignorowana rozmowa: pasażer przechodzi na drugą stronę")
	TR.neglectKids = 5.0
	var c0 := Cond.traitor_count()
	Cond.on_kids_ignored()
	ok(Cond.traitor_count() == c0 + 1 and not _pax_by("trWhy", "kids").is_empty(), "P8: nieuspokojone dzieci: ktoś z dorosłych zostaje zdrajcą")
	for p in r.passengers:
		Cond.make_traitor(p, "black")
	ok(Cond.traitor_count() == 6, "P8: najwyżej 6 zdrajców")
	var t1 := cp
	r.v2.energy = 50
	TR.attack = {"steal": 1.0, "sabotage": 0.0, "pet": 0.0, "knife": 0.0}
	ok(Cond.traitor_attack(t1) == "steal" and Cond.energy() < 50, "P8: atak 1: kradnie sekundy z biletów (%d s zostało)" % Cond.energy())
	TR.attack = {"steal": 0.0, "sabotage": 1.0, "pet": 0.0, "knife": 0.0}
	var seen := {}
	var d0 := Cond.punch_dur()
	for i in 30:
		seen[Cond.traitor_attack(t1)] = true
		if seen.has("punch") and seen.has("window"):
			break
	ok(seen.has("punch") and seen.has("window"), "P8: atak 2: sabotaż kasownika albo okna")
	ok(Cond.punch_sabotaged() and Cond.punch_dur() > d0 * 1.5, "P8: zasypany kasownik kasuje wolniej")
	r.phase = "travel"
	r.x.window.open = false
	Ext.toggle_window()
	ok(Cond.window_jammed() and not bool(r.x.window.open), "P8: okno z klinem się nie otwiera")
	r.v2.sabPunch = 0.05
	r.x.window.jamT = 0.05
	_tick(0.2)
	ok(not Cond.punch_sabotaged() and not Cond.window_jammed(), "P8: sabotaż mija")
	# autorka (11 grudnia): zwierzę nie umiera, w danych attack.pet = 0; tu tylko gałąź w kodzie (pet > 0 w teście, potem przywrócone)
	TR.attack = {"steal": 0.001, "sabotage": 0.0, "pet": 1.0, "knife": 0.0}
	r.v2.trAttacks = 0
	ok(Cond.traitor_attack(t1) != "pet" and r.pet != null, "P8 (gałąź w kodzie): zwierzak ginie dopiero po wcześniejszych atakach")
	r.v2.trAttacks = 2
	ok(Cond.traitor_attack(t1) == "pet" and r.pet == null, "P8 (gałąź w kodzie, pet > 0 tylko w teście): zdrajca zabija zwierzaka")
	_tick(1.0)
	ok(not bool(r.over), "P8: gra toczy się dalej bez zwierzaka")
	for k in keep2.keys():
		TR[k] = keep2[k]


# ---------------------------------------------------------------- Prompt 9 i 15: demon

var _said: Array = []


func _on_said(kind: String, info: Dictionary) -> void:
	if kind == "demon_say":
		_said.append(info)


func _prompt9() -> void:
	# --- teksty: demon nie opowiada fragmentów, gracz nie wybiera odpowiedzi
	var only_prison := true
	for f in Data.story.fragments:
		if String(f.get("source", "")) != "prison" or f.has("reply"):
			only_prison = false
	ok(only_prison, "P9: zostały tylko historie zdrajców, bez wyborów odpowiedzi")
	var quiet := true
	for k in Data.story.lines.keys():
		for l in Data.story.lines[k]:
			if String(l).find("Siedemnast") >= 0 or String(l).find("I tak nie wiesz") >= 0:
				quiet = false
	ok(quiet, "P9: przy stole tylko narracja (bez dawnych kwestii demona)")
	# odpowiedź autorki przy Prompcie 32: bez opisów, kto co robi (to pokaże animacja); zostaje tylko „G117.”
	var no_desc := true
	for k in Data.story.lines.keys():
		for l in Data.story.lines[k]:
			if String(l) != "" and not String(l).begins_with("„"):
				no_desc = false
	ok(no_desc, "P32: przy stole bez opisów, co kto robi")
	# odpowiedź autorki: bez opisów gestów w całej grze i bez zdania o „innych” na miejscu konduktora
	var gone_ok := true
	var all_txt := JSON.stringify(Data.story) + JSON.stringify(Data.x.get("c", {}))
	# minigry przy stole demona (zdania w dymku demona)
	for mg in DirAccess.get_files_at("res://scenes/games"):
		if String(mg).begins_with("mg_") and String(mg).ends_with(".gd"):
			all_txt += FileAccess.get_file_as_string("res://scenes/games/" + String(mg))
	for bad in ["siedzieli na nim inni", "siedzieli inni", "kiwa na ciebie", "Odwraca się do okna", "Demon patrzy na nich", "Bierze swoje, przelicza", "zdejmuje plecak", "Kręci głową", "Demon prycha", "Demon zjada", "uśmiecha się pod kapturem"]:
		if all_txt.find(bad) >= 0:
			gone_ok = false
			print("  zostało: ", bad)
	ok(gone_ok, "P32: bez opisów gestów (kto co robi) i bez zdania o „innych”")
	var bar_txt := []
	for l in Data.story.get("barMemory", {}).get("lines", []):
		bar_txt.append(String(l.who) + ":" + String(l.text))
	ok(bar_txt.size() == 11 and bar_txt[0] == "on:Często panią tu ostatnio widuję." and bar_txt[2] == "ona:To już szósty raz." and bar_txt[9] == "on:No i co tam wydedukowałaś?" and bar_txt[10] == "ona:Zacznę od tego, co mamy wspólnego.", "Odp.: wspomnienie z baru, słowa autorki bez opisów")
	ok(not String(Data.story.intro.pages[-1]).contains("„3”") and String(Data.story.intro.pages[-1]).contains("„4”"), "P32: wstęp kończy się na 4. przystanku, bez rozkładu")
	ok(String(Demon.pages("s3")[1].text) == "Możesz mówić do mnie Unmei.", "P25: scena 3 słowo w słowo")
	ok(Demon.pages("s7").size() >= 5 and String(Demon.pages("s7")[0].text).begins_with("Unmei, tyle gadasz"), "P15: scena 7 przy rzucie kośćmi")

	# --- zwykłe spotkanie: bez nagrody, demon się śmieje i odchodzi
	_fresh()
	var r = Game.run
	Game.meta.v2.firstTestDone = true
	Demon.st().scenes["s1"] = true
	Game.meta.knowledge.clear()
	r.station = 5
	Game.enter_demon()
	var d: Dictionary = r.demon
	ok(String(d.outfit) in ["suit", "golf", "hawaii"], "P9: demon w garniturze, stroju do golfa albo hawajskim")
	Game.demon_act("continue")
	ok(String(d.stage) == "roll", "P9: rzut kośćmi")
	Game.demon_act("roll")
	if String(d.mode) == "game":
		d.mode = "tribute"
		d.meat = {"accepted": false, "per": 50}
	Game.demon_act("continue")
	var odd := float(r.items.osobliwosci)
	var ids := []
	for i in int(d.need):
		ids.append(r.passengers[i].id)
	Game.demon_act("pay", {"ids": ids, "meat": 0, "bound": 0})
	ok(String(d.stage) == "farewell" and float(r.items.osobliwosci) == odd, "P9: po daninie demon odchodzi i niczego nie daje")
	Game.demon_act("continue")
	ok(r.demon == null, "P9: pożegnanie kończy spotkanie")

	# --- życie: widać dopiero przy grze w karty, leczy się sekundami i ludźmi
	_fresh()
	r = Game.run
	ok(not Demon.hp_visible(), "P9: przed grą w karty nie widać życia demona")
	Demon.on_cards_seen()
	ok(Demon.hp_visible() and int(Demon.hp()) == 1000, "P9: demon ma 1000 życia")
	Demon.st().hp = 500.0
	Cond.add_energy(60)
	ok(absf(Demon.hp() - 600.0) < 0.5, "P9: minuta sekund leczy 100 pkt (%s)" % str(Demon.hp()))
	Game.meta.upgrades["v_dm_heal"] = 2
	Demon.st().hp = 500.0
	Cond.add_energy(60)
	ok(absf(Demon.hp() - 580.0) < 0.5, "P9: drzewko zmniejsza leczenie o 10%% na poziom (%s)" % str(Demon.hp()))
	Game.meta.upgrades.erase("v_dm_heal")
	Game.meta.x.deck = []
	var two: Array = r.passengers.slice(0, 2)
	Ext.to_cards(two)
	Demon.st().hp = 950.0
	var ea: Dictionary = Demon.eat_card()
	ok(Ext.deck().size() == 1 and int(ea.get("heal", 0)) == 120 and Demon.hp() > 1000.0, "P9: faza 1: zjada jedną postać i dodaje sobie życia ponad 1000")
	ok(Demon.on_tribute(two) > 0, "P9: oddani ludzie też go leczą")
	Demon.st().hp = 5.0
	var hit: Dictionary = Demon.card_hit(100000.0, 1500.0)
	ok(bool(hit.reform) and Demon.hp() > 0.0, "P9: przy zerze rozpada się w dym i wraca (nie umiera)")

	# --- sceny: kolejność, odstępy, poziomy drzewka
	_fresh()
	r = Game.run
	Game.meta.v2.dm = {}
	var dm: Dictionary = Demon.st()
	Game.meta.v2.firstTestDone = true
	r.station = 5
	Game.enter_demon()
	ok(Demon.scene_due("after") == "s1", "P15: scena 1 po pierwszej transakcji")
	Demon.finish("s1")
	ok(Demon.phase() == 1 and Demon.speaker() == "Demon losu", "P15: po scenie 1 emocje, imię jeszcze nieznane")
	r.demon = null
	dm.since = 3
	r.station = 5
	Game.enter_demon()
	ok(Demon.scene_due("after") == "", "P15: scena 2 dopiero od 10. przystanku")
	r.station = 10
	dm.since = 2
	ok(Demon.scene_due("after") == "", "P15: między scenami co najmniej 3 spotkania")
	dm.since = 3
	ok(Demon.scene_due("after") == "s2", "P15: scena 2 na 10. przystanku")
	Demon.finish("s2")
	ok(Game.known("przeszlosc"), "P15: scena 2 odblokowuje temat")
	r.demon.sceneDone = ""
	dm.since = 5
	ok(Demon.scene_due("after") == "", "P15: scena 3 czeka na 25 poziomów drzewka")
	r.station = 25
	Game.meta.upgrades["v_cards_dmg"] = 6
	Game.meta.upgrades["v_dice"] = 5
	Game.meta.upgrades["v_d9"] = 5
	Game.meta.upgrades["v_traveler"] = 4
	Game.meta.upgrades["v_meat"] = 3
	Game.meta.upgrades["v_cards_hand"] = 2
	r.station = 20
	ok(Demon.scene_due("after") == "", "Rozmowa fabularna nie przed 25. przystankiem")
	r.station = 25
	ok(Demon.tree_levels() >= 25 and Demon.scene_due("after") == "s3", "P15: scena 3 po ok. 25 poziomach (%d)" % Demon.tree_levels())
	Demon.finish("s3")
	ok(Game.known("ukochana") and Demon.speaker() == "Unmei", "P15: po scenie 3 demon to Unmei")
	r.demon.sceneDone = ""
	Game.meta.upgrades["v_dm_heal"] = 5
	Game.meta.upgrades["v_medpower"] = 5
	dm.since = 3
	ok(Demon.tree_levels() >= 35 and Demon.scene_due("after") == "s4", "P15: scena 4 po ok. 35 poziomach")
	Demon.finish("s4")
	r.demon.sceneDone = ""
	for id in ["m_click", "m_crit", "m_items", "m_film", "m_pass"]:
		Game.meta.upgrades[id] = 3
	dm.since = 3
	ok(Demon.tree_levels() >= 45 and Demon.scene_due("after") == "", "P15: scena 5 dopiero w następnej grze")
	Game.meta.loops = int(Game.meta.loops) + 1
	ok(Demon.scene_due("after") == "s5", "P15: scena 5 w następnej grze")
	ok(not Prog.can_buy("v_auto").ok or Demon.seen("s5"), "P15: autokliker przed sceną 5 zablokowany")
	Demon.finish("s5")
	ok(Game.known("demon") and int(dm.s6Left) == 4, "P15: po scenie 5 temat i 4 przystanki komentarzy")
	Game.meta.echoes = 1000
	ok(Prog.can_buy("v_auto").ok, "P15: po scenie 5 autokliker do kupienia")
	r.demon = null

	# --- scena 6: komentarze w tle na 4 kolejnych przystankach
	_said.clear()
	Bus.v2_event.connect(_on_said)
	Cond.journal_unlocked()
	Game.meta.v2.journalOpen = true
	for i in 4:
		Demon.on_arrive("safe")
		ok(bool(dm.s6Now), "P15: scena 6 trwa na przystanku %d" % (i + 1))
		r.phase = "travel"
		Demon.on_notebook()
		Demon.on_notebook()
	var nb := 0
	for e in _said:
		if Data.story.demon.s6.notebook.has(String(e.text)):
			nb += 1
	ok(nb == 4, "P15: komentarz o notatniku raz na przystanek, tylko przy używaniu notesu (%d)" % nb)
	Demon.on_arrive("safe")
	ok(not bool(dm.s6Now), "P15: po 4 przystankach komentarze się kończą")
	_said.clear()
	Demon.on_notebook()
	ok(_said.is_empty(), "P15: poza sceną 6 nie ma komentarza o notatniku")
	Bus.v2_event.disconnect(_on_said)

	# --- scena 6a i 7
	r.station = 30
	Game.enter_demon()
	dm.since = 3
	for id in ["m_meat", "m_lead", "v_immunity", "v_wagons"]:
		Game.meta.upgrades[id] = 3
	Game.meta.upgrades["m_pet"] = 3
	ok(Demon.tree_levels() >= 60 and Demon.scene_due("after") == "s6a", "P15: scena 6a po ok. 60 poziomach")
	Demon.finish("s6a")
	r.demon.sceneDone = ""
	dm.since = 3
	dm.since5 = 5
	for n in Data.meta_upgrades:
		if not bool(n.get("hidden", false)):
			Game.meta.upgrades[n.id] = int(n.max)
	ok(Demon.scene_due("roll") == "", "P15: między scenami 5 i 7 co najmniej 6 spotkań")
	dm.since5 = 6
	ok(Demon.scene_due("roll") == "s7", "P15: scena 7 przy rzucie, po ok. 80 poziomach")
	Demon.finish("s7")
	r.demon = null
	Game.enter_demon()
	ok(String(r.demon.memory) != "" and Demon.phase() == 2, "P15: po scenie 7 demon wspomina przeszłość (scena 8)")

	# --- notatnik: trzy zapisane śmiechy to temat „Śmiech”; opisy demona w dzienniku
	_fresh()
	Game.meta.v2.journalOpen = true
	Game.meta.knowledge.erase("dziecinstwo")
	Demon.st().laughs = 0
	r = Game.run
	for i in 3:
		r.station = 6 + i
		Demon.save_note(Demon.laugh_text(), "laugh")
	ok(Game.known("dziecinstwo") and Demon.saved().size() == 3, "P9: trzy zapisane śmiechy odblokowują temat")
	Game.meta.stats.demonVisits = 1
	Demon.st().jMeet = 1
	Demon.st().meet = 1
	ok(Demon.observations().is_empty(), "P16: opisy demona dopiero po spotkaniu z dziennikiem")
	Demon.st().meet = 3
	ok(Demon.observations().size() >= 4, "P9: opisy demona w dzienniku")

	# --- kartki: nauka po scenie 5, komplet kartek to temat; wybrańca nie ma (decyzja autorki)
	_fresh()
	Game.meta.v2.dm = {}
	var no_wy := true
	for n in Data.story.conductorNotes:
		if String(n.get("topic", "")) == "wybraniec":
			no_wy = false
		if String(n.get("topic", "")) != "nauka":
			Game.meta.v2.found[String(n.id)] = true
	ok(no_wy, "Autorka: bez kartek o wybrańcu")
	ok(Cond._next_cnote() == "", "P9: kartki o nauce czekają na scenę 5")
	Demon.st().scenes["s5"] = true
	ok(Cond._next_cnote().begins_with("kn_na"), "P9: po scenie 5 są kartki o nauce")
	for i in 3:
		Cond._collect_note("wagon")
	ok(Game.known("nauka"), "P9: komplet kartek o nauce to temat")
	# kartka o tabletkach na zmęczenie dopiero w drugiej grze
	_fresh()
	var sen: Dictionary = {}
	for n in Data.story.conductorNotes:
		if String(n.id) == "kn_sen":
			sen = n
	ok(not sen.is_empty() and String(sen.text).contains("Mei") and String(sen.text).contains("tabletki"), "Autorka: kartka o tabletkach na zmęczenie (jej tekst)")
	Game.meta.loops = 0
	ok(Cond._next_cnote() != "kn_sen", "Autorka: w pierwszej grze nie ma kartki o tabletkach")
	Game.meta.loops = 1
	for k in ["kn_kier", "kn_tory", "kn_zupa", "kn_demon", "kn_zdr", "kn_pax"]:
		Game.meta.v2.found[k] = true
	ok(Cond._next_cnote() == "kn_sen", "Autorka: kartka o tabletkach w drugiej grze (po kartkach z pierwszej)")
	Game.meta.loops = 0


# ---------------------------------------------------------------- Prompt 10: przystanki

func _prompt10() -> void:
	_fresh()
	var r = Game.run
	Game.meta.v2.journalOpen = true
	# --- fragmenty o przystankach: losowe, w dzienniku na swoich miejscach, brakujące jako dziury
	var lines: Array = Data.story.journal.stations.mosiadz
	ok(lines.size() == 7, "P10: 7 fragmentów o przystanku (świat, zwyczaje, zagrożenie, znaleziska)")
	var no_demon := true
	for w in Data.story.journal.stations.keys():
		for l in Data.story.journal.stations[w]:
			if String(l).find("Demon mówi") >= 0 or String(l).find("raz na dzień") >= 0:
				no_demon = false
	ok(no_demon, "P9: fragmenty o przystankach nie wkładają demonowi słów w usta")
	Game.meta.v2.journal = {"szklo": 3}
	Game.meta.v2.journalIdx = {}
	ok(Cond.journal_found("szklo") == [0, 1, 2], "P10: stary zapis (liczba fragmentów) odtwarza listę")
	Game.meta.v2.journalIdx = {"mosiadz": [0, 3]}
	var jm := {}
	for e in Cond.journal():
		if String(e.world) == "mosiadz":
			jm = e
	ok(int(jm.frags) == 2 and String(jm.text).find("[…]") >= 0 and String(jm.text).begins_with(String(lines[0])), "P10: brakujące kawałki widać w dzienniku jako dziury")
	Game.meta.v2.journalIdx = {}
	Game.meta.v2.journal = {}
	var orders := {}
	for i in 12:
		Game.meta.v2.journalIdx = {}
		Game.meta.v2.journal = {}
		Cond._journal_add("czern2")
		var got := Cond.journal_found("czern2")
		if not got.is_empty():
			orders[int(got[0])] = true
	ok(orders.size() >= 3, "P10: fragmenty przychodzą w losowej kolejności (%d różnych pierwszych)" % orders.size())
	Game.meta.v2.journalIdx = {}
	Game.meta.v2.journal = {}
	for i in 20:
		Cond._journal_add("kosci")
	ok(Cond.journal_found("kosci").size() == Cond.journal_pages(), "P10: fragmentów nie więcej niż stron w dzienniku")

	# --- dron: przedmioty i kwiaty na następnym przystanku, przystanek ma dokładnie to
	Game.meta.v2.flower = true
	r.station = 2
	r.v2.plan = {}
	var p3: Dictionary = Cond._plan(3)
	ok((p3.get("items", []) as Array).size() >= 6 and p3.has("flower"), "P10: plan przystanku zna przedmioty i kwiat")
	p3.flower = true
	var ft := Cond.planned_find_text(3)
	ok(ft.find("Na peronie:") >= 0 and ft.find("kwiat") >= 0, "P10: dron widzi przedmioty i kwiat (%s)" % ft)
	Game.meta.upgrades["v_drone"] = 1
	Game.calc()
	Cond._drone_compute()
	var sc: Array = r.v2.drone.scan.stations
	ok(not sc.is_empty() and int(sc[0].n) == 3 and String(sc[0].find) == ft, "P10: raport drona o następnym przystanku")
	var first := String(p3.items[0])
	Game.arrive()
	ok(String(r.phase) == "stop" and int(r.station) == 3, "P10: dojazd na przystanek 3")
	var flower_here := false
	for pu in r.v2.pickups:
		if String(pu.get("kind", "")) == "flower":
			flower_here = true
	ok(flower_here, "P10: kwiat, który widział dron, rośnie na peronie")
	r.loot.clear()
	r.lootGap = 0.0
	Game.tick(0.05)
	ok(not r.loot.is_empty() and String(r.loot[0].item) == first, "P10: na peronie leży to, co widział dron")
	# --- ludzie na peronie
	var fl: Dictionary = Game.view().get("flow", {})
	ok(int(fl.get("st", -1)) == 3 and fl.has("off") and fl.has("on"), "P10: widok zna wysiadających i wsiadających na peronie")
	# --- czarne przystanki: drugi i przedostatni w cyklu
	ok(String(Data.station_at(2).kind) == "black" and String(Data.station_at(4).kind) == "black" and String(Data.station_at(5).kind) == "demon", "P10: czarne przystanki to drugi i przedostatni, demon na piątym")


# ---------------------------------------------------------------- Prompt 11: zwierzę i imię

func _prompt11() -> void:
	Game.meta = Game.new_meta()
	Game.start_run({})
	var r = Game.run
	var evs := []
	var on_ev := func(k, _i): evs.append(String(k))
	Bus.v2_event.connect(on_ev)
	ok(r.pet == null and Cond.pet_find_state() == "wait" and Cond.pet_name() == "", "P11: na starcie pętli nie ma zwierzęcia")
	ok(String(Game.view().v2.petKind) == "none", "P11: widok bez zwierzęcia")
	# Prompt 32: start na 4., przez 3. na 2. przystanek (czarny): gracz woła i wybiera
	Game.arrive()
	ok(Data.stop_no(int(r.station)) == 3 and r.pet == null, "Prompt 32: na 3. przystanku jeszcze bez zwierzęcia")
	Game.arrive()
	ok(int(r.station) == 2 and String(r.phase) == "black", "P11: pierwszy przystanek pętli to 2. (czarny)")
	_tick(8.0)
	ok(Cond.pet_find_state() == "choose" and evs.has("pet_find"), "P11: na 2. przystanku pojawiają się zwierzęta do wyboru")
	_tick(20.0)
	ok(int(r.station) == 2 and String(r.phase) == "black" and Cond.pet_holds(), "P11: pociąg czeka, aż gracz wybierze zwierzę")
	ok(not Cond.pet_choose("smok"), "P11: tylko pies, kot albo królik")
	ok(Cond.pet_choose("rabbit") and r.pet != null and String(r.pet.kind) == "rabbit", "P11: wybrany królik siada przy graczu")
	ok(String(r.pet.name) == "" and Cond.pet_name() == "Królik", "P11: zwierzę nie ma domyślnego imienia")
	_tick(3.0)
	ok(String(r.phase) == "travel", "P11: po wyborze jedziecie dalej")
	ok(not Cond.pet_needs_name(), "P11: imię nie od razu po wyborze")
	# imię nie na 2. przystanku: przychodzi na 3., po skasowaniu tam biletów
	r.x.timers.ticket = 999.0
	for p in r.passengers:
		p.ticket = false
	r.passengers[0].wagon = Cond.wagon()
	r.passengers[0].ticket = true
	Ext.punch(r.passengers[0].id, null, null)
	_tick(1.0)
	ok(not Cond.pet_needs_name() and not evs.has("pet_name"), "P11: imię nie zaraz po 2. przystanku")
	Game.arrive()
	ok(int(r.station) == 3 and String(r.phase) == "stop", "P11: dojazd na 3. przystanek")
	for p in r.passengers:
		p.ticket = false
	r.passengers[0].wagon = Cond.wagon()
	r.passengers[0].ticket = true
	r.passengers[1].wagon = Cond.wagon() + 1
	r.passengers[1].ticket = true
	r.x.timers.ticket = 999.0
	_tick(1.0)
	ok(not Cond.pet_needs_name() and not evs.has("pet_name"), "P11: imię dopiero, gdy bilety skasowane")
	Ext.punch(r.passengers[0].id, null, null)
	_tick(1.0)
	ok(Cond.pet_needs_name() and evs.has("pet_name"), "P11: na 3. przystanku po skasowaniu biletów gracz nadaje imię (bilet w innym wagonie nie blokuje)")
	var names: Array = Cond.pet_name_suggestions()
	ok(names.size() == 18 and names.has("Pimpek") and names.has("Fiołek") and names.has("Hachiko") and not names.has("Coco"), "P11: 18 propozycji imion autorki, bez Coco")
	var rn := Cond.pet_random_name()
	ok(names.has(rn), "P11: losuj daje imię z propozycji")
	ok(not Cond.pet_set_name("   "), "P11: puste imię nie przechodzi")
	ok(Cond.pet_set_name("  Kostek  ") and String(r.pet.name) == "Kostek" and not Cond.pet_needs_name() and evs.has("pet_named"), "P11: własne imię nadane")
	ok(String(Game.make_pet("dog").name) == "", "P11: nowy zwierzak zawsze bez imienia")
	# umiejętności ukryte do ulepszenia czegoś innego
	ok(not Cond.pet_skills_open() and not Cond.pet_skill_buy("collect"), "P11: gracz wcześniej nie wie, co potrafi zwierzę")
	Game.meta.upgrades["m_pet"] = 1
	_tick(1.2)
	ok(Cond.pet_skills_open() and evs.has("pet_skills") and bool(Game.meta.v2.petSkills), "P11: umiejętności pojawiają się po ulepszeniu czegoś innego")
	var sk: Dictionary = Data.story.petSkills
	ok(String(sk.collect.levels[0]).find("podłogi") >= 0 and (sk.watch.levels as Array).size() == 4, "P11: umiejętności z opisem")
	Bus.v2_event.disconnect(on_ev)
	# odpowiedź autorki: to samo zwierzę zawsze jest z graczem, także po śmierci (bez wyboru na 2. przystanku)
	Game.start_run({})
	r = Game.run
	ok(r.pet != null and String(r.pet.kind) == "rabbit" and String(r.pet.name) == "Kostek" and Cond.pet_find_state() == "done" and not Cond.pet_holds(), "Zwierzę: po śmierci to samo zwierzę od początku życia")
	ok(not bool(r.v2.get("petNameAsk", false)), "Zwierzę: z imieniem nie pyta o nie znowu")
	Game.meta.v2.petName = ""
	Game.start_run({})
	r = Game.run
	ok(r.pet != null and String(r.pet.kind) == "rabbit" and bool(r.v2.get("petNameAsk", false)), "Zwierzę: zginęło bez imienia, więc imię znów na 3. przystanku")
	# wyzwanie bez zwierzęcia: nic się nie pojawia
	Game.meta = Game.new_meta()
	Game.start_run({"challengeId": "c_nopet", "pet": "dog"})
	ok(Cond.pet_find_state() == "none", "P11: w wyzwaniu bez zwierzęcia nie ma wyboru")


# ---------------------------------------------------------------- Prompt 12: drzewko umiejętności zwierzaka

func _prompt12() -> void:
	var own: Dictionary = Data.v2.pet.own
	ok(own.dog == "watch" and own.cat == "hunt" and own.rabbit == "collect", "P12: pies czujność, kot polowanie, królik zbieranie")
	ok(String(Data.pet_branches.collect.name) == "Zbieranie przedmiotów" and String(Data.pet_branches.hunt.name) == "Zabijanie zwierząt" and String(Data.pet_branches.watch.name) == "Czujność", "P12: wspólne podstawy")
	# --- pies: czujność
	_fresh({"m_pet": 1})
	var r = Game.run
	r.pet.bond = 100000.0
	ok(Cond.pet_skill_cost("watch") == 30 and Cond.pet_skill_cost("hunt") == 60, "P12: gałąź innego zwierzęcia kosztuje podwójnie")
	ok(Cond.pet_skill_max("watch") == 4 and Cond.pet_skill_max("hunt") == 2, "P12: własna gałąź 4 poziomy, cudza do 2.")
	for i in 4:
		Cond.pet_skill_buy("watch")
	ok(Cond.pet_skill("watch") == 4 and not Cond.pet_skill_buy("watch"), "P12: 4 poziomy czujności")
	ok(Cond.pet_skill_buy("hunt") and Cond.pet_skill_buy("hunt") and not Cond.pet_skill_buy("hunt"), "P12: cudza gałąź tylko do 2. poziomu")
	r.pet.sk.watch = 1
	var liar: Dictionary = _pw(3)
	liar.liar = true
	liar.traitor = false
	var calm: Dictionary = _pw(4)
	calm.liar = false
	calm.traitor = false
	calm.stressN = false
	calm.need = null
	var tr: Dictionary = _pw(5)
	tr.traitor = true
	tr.liar = false
	var vp := func(pid):
		for e in Game.view().passengers:
			if e.id == pid:
				return e
		return {}
	# odpowiedź autorki: nic na tacy. Jeden znak dla każdego spiętego, zwierzę zauważa tylko część z nich.
	var marked := func(lvl: int) -> Dictionary:
		r.pet.sk.watch = lvl
		var out := {"tense": 0, "seen": 0, "calm": 0, "two": 0, "marks": 0}
		var st0 := int(r.stats.stations)
		for leg in 40:
			r.stats.stations = st0 + leg
			for e in Game.view().passengers:
				var q := Cond._passenger(int(e.id))
				if q.is_empty() or bool(q.get("impFirst", false)):
					continue
				if Cond.pax_stress(q) > 0:
					out.tense += 1
					if int(e.get("stress", 0)) > 0:
						out.seen += 1
				elif int(e.get("stress", 0)) > 0:
					out.calm += 1
				if int(e.get("stress", 0)) >= 2:
					out.two += 1
				if e.has("petMark"):
					out.marks += 1
		r.stats.stations = st0
		return out
	var m1: Dictionary = marked.call(1)
	var m4: Dictionary = marked.call(4)
	var f1 := float(m1.seen) / maxf(1.0, float(m1.tense))
	var f4 := float(m4.seen) / maxf(1.0, float(m4.tense))
	ok(int(m1.calm) == 0 and int(m4.calm) == 0, "Czujność: spokojnych zwierzę nie oznacza")
	ok(int(m1.two) == 0 and int(m4.two) == 0 and int(m1.marks) == 0 and int(m4.marks) == 0, "Czujność: jeden znak, bez kłamcy i zdrajcy nad głową")
	ok(f1 > 0.2 and f1 < 0.5 and f4 > 0.6 and f4 < 0.8 and f4 > f1, "Czujność: zauważa część spiętych (poz. 1 %.2f, poz. 4 %.2f, najwyżej ok. 70%%)" % [f1, f4])
	ok(Cond.pax_stress(tr) == 2 and Cond.pax_stress(liar) == 2 and Cond.pax_stress(calm) == 0, "Czujność: zdrajca i kłamca są spięci, spokojny nie")
	# warczenie w rozmowie: z szansą, czasem też na niewinnego spiętego
	var inno: Dictionary = _pw(6)
	inno.liar = false
	inno.traitor = false
	inno.stressN = true
	inno.need = null
	var rate := func(q: Dictionary, lvl: int) -> float:
		r.pet.sk.watch = lvl
		var n := 0
		var st0 := int(r.stats.stations)
		for leg in 400:
			r.stats.stations = st0 + leg + 1
			if Cond.pet_react(q):
				n += 1
		r.stats.stations = st0
		return float(n) / 400.0
	var rt4: float = rate.call(tr, 4)
	var ri4: float = rate.call(inno, 4)
	var rc4: float = rate.call(calm, 4)
	var rt2: float = rate.call(tr, 2)
	ok(rt4 > 0.5 and rt4 < 0.7 and ri4 > 0.07 and ri4 < 0.25 and rc4 == 0.0 and rt2 < rt4, "Czujność: warczy w rozmowie z szansą (zdrajca %.2f, niewinny spięty %.2f, spokojny %.2f, poz. 2 %.2f)" % [rt4, ri4, rc4, rt2])
	r.pet.sk.watch = 4
	r.stats.stations = int(r.stats.stations) + 1000
	tr.reactLeg = -1
	var dd := Cond.speak(tr.id)
	ok(String(dd.get("small", "")) == ("%s warczy." % Cond.pet_name()) if bool(tr.get("petReact", false)) else not dd.has("small"), "Czujność: warczenie w rozmowie jako mała linijka")
	for p in r.passengers:
		if p.id != tr.id:
			p.traitor = false
	r.x.timers.traitor = 5.0
	r.x.erase("trNext")
	Cond._tick_pet_warn()
	ok(int(r.x.get("trNext", -1)) == int(tr.id), "P12: poz. 4 czasem ostrzega przed atakiem (bez numeru)")
	ok(not String(Data.story.petSkills.warn).contains("{no}"), "Czujność: ostrzeżenie nie wskazuje, kto")
	# --- kot: polowanie
	_fresh({"m_pet": 1})
	r = Game.run
	r.pet = Game.make_pet("cat")
	r.pet.bond = 100000.0
	ok(Cond.pet_skill_cost("hunt") == 30 and Cond.pet_skill_max("hunt") == 4 and Cond.pet_skill_max("watch") == 2, "P12: kot ma własną gałąź polowania")
	Cond.pet_skill_buy("hunt")
	ok(is_equal_approx(Cond.pet_meat_mul({"kind": "szczur"}, false), float(Data.v2.pet.rats)) and Cond.pet_meat_mul({"kind": "szczur"}, true) == 1.0, "P12: poz. 1 kot poluje na szczury (mięso)")
	r.x.window.open = true
	r.x.flyers = []
	Ext._spawn_flyer("bird")
	var m0 := float(r.items.get("mieso", 0.0))
	_tick(2.0)
	var birds := 0
	for f in r.x.flyers:
		if String(f.kind) == "bird":
			birds += 1
	ok(birds == 0 and float(r.items.get("mieso", 0.0)) > m0, "P12: poz. 1 kot łapie ptaki (mięso)")
	ok(Cond.pet_dps_mul({"kind": "dzik"}) == 1.0, "P12: większa zwierzyna dopiero od 2. poziomu")
	Cond.pet_skill_buy("hunt")
	ok(Cond.pet_dps_mul({"kind": "dzik"}) > 1.0 and Cond.pet_meat_mul({"kind": "kruk"}, false) > 1.0, "P12: poz. 2 większa zwierzyna")
	var fpx := {"need": {"n": 200}}
	var fp0 := Cond.food_price(fpx, false)
	Cond.pet_skill_buy("hunt")
	ok(Cond.food_price(fpx, false) > fp0, "P12: poz. 3 lepsze mięso (cena w handlu)")
	Cond.pet_skill_buy("hunt")
	r.station = 3
	r.phase = "stop"
	var rare0 := 0.0
	for k in ["zloto", "film"]:
		rare0 += float(r.items.get(k, 0.0))
	var rd := 0.0
	for i in 20:
		Cond.on_pet_stop("safe")
	for k in ["zloto", "film"]:
		rd += float(r.items.get(k, 0.0))
	ok(rd > rare0, "P12: poz. 4 kot poluje na przystanku i przynosi rzadką zdobycz")
	# --- królik: zbieranie
	_fresh({"m_pet": 1})
	r = Game.run
	r.pet = Game.make_pet("rabbit")
	r.pet.bond = 100000.0
	r.pet.collect = 4
	ok(is_equal_approx(Cond.pet_fetch_mul(), 3.0), "P12: ulepszona podstawa zbierania: zamiast 1 kartki 3")
	r.pet.collect = 0
	Cond.pet_skill_buy("collect")
	r.phase = "travel"
	r.loot = [{"id": Game.next_uid(), "item": "kartki", "qty": 1.0, "u": 0.5, "v": 0.5, "ttl": 99.0, "maxTtl": 99.0}]
	r.lootGap = 999.0
	var k0 := float(r.items.get("kartki", 0.0))
	r.v2.petFloorT = 0.0
	_tick(6.5)
	ok(float(r.items.get("kartki", 0.0)) > k0, "P12: poz. 1 królik zbiera z podłogi")
	Cond.pet_skill_buy("collect")
	r.phase = "stop"
	r.loot = []
	var bag_rule := float(Data.v2.pet.bag)
	Data.v2.pet.bag = 1.0
	Cond.on_pet_stop("safe")
	Data.v2.pet.bag = bag_rule
	var bag := {}
	for l in r.loot:
		if bool(l.get("bag", false)):
			bag = l
	ok(not bag.is_empty(), "P12: poz. 2 królik wskazuje walizkę na przystanku")
	var taken0 := int(r.stats.lootTaken)
	Game.collect_loot(bag, 0, 0)
	ok(int(r.stats.lootTaken) == taken0 + 1, "P12: walizkę się otwiera (rzadkie rzeczy)")
	Cond.pet_skill_buy("collect")
	Game.meta.v2.flower = true
	var lv0 := Ext.inv_count("lisc")
	var lr := float(Data.v2.pet.leaves)
	Data.v2.pet.leaves = 1.0
	Cond.on_pet_stop("safe")
	Data.v2.pet.leaves = lr
	ok(Ext.inv_count("lisc") > lv0, "P12: poz. 3 królik znajduje ukryte liście kwiatu")
	Cond.pet_skill_buy("collect")
	var c0 := float(r.items.get("czesci", 0.0))
	var pr := float(Data.v2.pet.parts)
	Data.v2.pet.parts = 1.0
	Cond.on_pet_stop("safe")
	Data.v2.pet.parts = pr
	ok(float(r.items.get("czesci", 0.0)) > c0, "P12: poz. 4 królik rozpoznaje przydatne części")
	# --- maszyna zamiast zwierzęcia: słabsza wersja jednej umiejętności, wymaga części
	_fresh({"m_pet": 1})
	r = Game.run
	ok(not Cond.mech_available(), "P12: maszyna dopiero po ulepszeniu")
	Game.meta.upgrades["v_mechdog"] = 1
	r.items.czesci = 1.0
	ok(not Cond.mech_build(), "P12: maszyna wymaga części")
	r.items.czesci = 5.0
	ok(Cond.mech_build() and Cond.mech_built() and not Cond.mech_active(), "P12: maszyna zbudowana, działa, gdy brakuje zwierzęcia")
	r.petLost = String(r.pet.kind)
	r.pet = null
	ok(Cond.mech_active() and Cond.mech_branch() == "watch" and Cond.pet_power("watch") == 1 and Cond.pet_power("hunt") == 0, "P12: maszyna za psa: słabsza czujność")
	var hits := 0
	var all := 0
	for p in r.passengers:
		p.liar = true
		all += 1
	for e in Game.view().passengers:
		if int(e.get("stress", 0)) > 0:
			hits += 1
	ok(hits > 0 and hits < all, "P12: maszyna wyczuwa tylko część ludzi (%d/%d)" % [hits, all])


# ---------------------------------------------------------------- Prompt 24: punkty bez wiedzy gracza

func _prompt24() -> void:
	_fresh()
	var msgs := []
	var evs := []
	var on_log := func(t, _k): msgs.append(String(t))
	var on_ev := func(k, _i): evs.append(String(k))
	Bus.log_msg.connect(on_log)
	Bus.v2_event.connect(on_ev)
	var e0 := int(Game.meta.echoes)
	Cond.on_leave_demon()
	Bus.log_msg.disconnect(on_log)
	Bus.v2_event.disconnect(on_ev)
	var quiet := not evs.has("echoes")
	for m in msgs:
		if m.find("Ech") >= 0:
			quiet = false
	ok(quiet and int(Game.meta.echoes) >= e0, "P24: po wizycie u demona żadnego komunikatu o punktach")
	ok(String(Data.story.pax.stow.thanksEcho).find("Ech") < 0, "P24: wdzięczny gapowicz nie mówi o punktach")
	ok(not Data.story.get("wake", {}).has("howto"), "Autorka: bez opisu „Jak grać”")


## Spotkanie z demonem aż do rzutu (bez testu z lekarzem i bez scen).
func _demon_to_roll() -> Dictionary:
	var r = Game.run
	Game.meta.v2.firstTestDone = true
	r.station = 5
	Game.enter_demon()
	var guard := 0
	while String(r.demon.stage) != "rolled" and guard < 12:
		guard += 1
		Game.demon_act("roll" if String(r.demon.stage) == "roll" else "continue")
	return r.demon


func _prompt13() -> void:
	# --- fazy liczone w numerze przystanku: 5 kości, od 10 minigry, od 20 karty (z dziennikiem)
	_fresh()
	var r = Game.run
	r.station = 5
	ok(Demon.game_phase() == 1, "Faza 1 na 5. przystanku")
	r.station = 10
	ok(Demon.game_phase() == 2 and Demon.games_open() == ["dice"], "Od 10. przystanku minigra: najpierw kości (%s)" % str(Demon.games_open()))
	r.station = 15
	ok(Demon.game_phase() == 2 and Demon.games_open() == ["dice"], "Na 15. przystanku dalej kości")
	r.station = 20
	Game.meta.v2.journalOpen = false
	ok(Demon.game_phase() == 2, "Bez dziennika nie ma kart nawet na 20. przystanku")
	Game.meta.v2.journalOpen = true
	ok(Demon.game_phase() == 3 and Demon.games_open().size() == 2, "Karty od 20. przystanku, kolejna minigra (%s)" % str(Demon.games_open()))
	r.station = 35
	ok(Demon.games_open().size() == 5, "Wszystkie minigry od 35. przystanku")
	Game.meta.v2.journalOpen = false
	r.station = 5
	# podróżnicy nie od razu (bez puli ludzi: tu pasażerowie nie siadają w wagonie, więc pula oddawałaby ciągle tę samą osobę;
	# pula ma własny test w _people_pool)
	var keep_pool = Data.v2.people.size
	Data.v2.people.size = 0
	var tv := 0
	for i in 200:
		if Cond.is_traveler(Game.make_passenger()):
			tv += 1
	ok(tv == 0, "Podróżnicy nie wsiadają przed 15. przystankiem")
	r.station = 16
	tv = 0
	for i in 400:
		if Cond.is_traveler(Game.make_passenger()):
			tv += 1
	ok(tv > 0, "Od 15. przystanku podróżnicy wsiadają (%d)" % tv)
	Data.v2.people.size = keep_pool
	r.station = 3

	# --- faza 1: dwie fioletowe kości, tylu pasażerów, ile oczek; demon zjada jednego z oddanych
	_fresh()
	r = Game.run
	Rng.set_seed(1313)
	var d := _demon_to_roll()
	var pips := 0
	for v in d.dice:
		pips += int(v)
	ok(String(d.stage) == "rolled" and d.dice.size() == 2, "P13: faza 1: rzut dwiema kośćmi")
	ok(int(d.need) == maxi(2, pips + int(r.mods.diceMod)) + d.traitors.size() * 2, "P13: faza 1: tylu pasażerów, ile oczek (%d / %d)" % [int(d.need), pips])
	ok(String(d.mode) == "tribute" and not Demon.hp_visible(), "P13: faza 1: bez gry i bez widocznego życia")
	Game.demon_act("continue")
	var deck0 := Ext.deck().size()
	var ids := []
	for i in mini(int(d.need), r.passengers.size()):
		ids.append(r.passengers[i].id)
	var names := []
	for p in r.passengers.slice(0, ids.size()):
		names.append(String(p.name))
	Game.demon_act("pay", {"ids": ids, "meat": 0, "bound": 0})
	ok(Ext.deck().size() == deck0, "P13/P14: w fazie 1 nikt nie staje się kartą")
	ok(names.has(String(d.eaten.get("name", ""))) and int(d.eaten.get("heal", -1)) == 0, "P13: demon zjada jednego z oddanych (życie jeszcze ukryte)")

	# --- faza 2: dodatkowa gra kośćmi o pasażerów albo kończynę
	_fresh()
	r = Game.run
	Demon.test_phase = 2
	var kinds := {}
	for i in 30:
		r.demon = null
		var s: Dictionary = Game.pick_stake(6)
		kinds[String(s.get("kind", ""))] = true
	ok(kinds.has("pax") and kinds.has("limb") and kinds.size() == 2, "P13: faza 2: stawką są pasażerowie albo kończyny (%s)" % str(kinds.keys()))
	Game.meta.loops = 0
	r.demonVisits = 1
	d = _demon_to_roll()
	ok(String(d.mode) == "game" and String(d.gameId) == "dice" and d.stake != null and String(d.stake.kind) in ["pax", "limb"], "P13: faza 2: gra kośćmi z demonem")
	ok(not Ext.cards_available(), "P13: w fazie 2 nie ma jeszcze kart")
	if String(d.stake.kind) == "pax":
		Game.demon_act("continue")
		Game.demon_act("continue")
		r.demon.stage = "game"
		Game.demon_act("result", {"win": false})
		ok(String(r.demon.stage) == "tribute" and int(r.demon.need) == int(d.stake.n), "P13: przegrana o pasażerów: oddajesz tylu, ilu wypadło, sam wybierasz")
	Demon.test_phase = 0

	# --- faza 3: karty, życie demona; gracz wybiera, kto stanie się kartą
	_fresh()
	r = Game.run
	Demon.test_phase = 3
	Game.meta.x.deck = []
	d = _demon_to_roll()
	ok(Demon.hp_visible(), "P13: w fazie 3 widać życie demona")
	if String(d.mode) != "tribute":
		d.mode = "tribute"
		d.meat = {"accepted": false, "per": 4}
	d.need = 3
	d.stage = "tribute"
	ids = []
	for i in 3:
		ids.append(r.passengers[i].id)
	var given: Array = r.passengers.slice(0, 3)
	Game.demon_act("pay", {"ids": ids, "meat": 0, "bound": 0})
	ok(String(r.demon.stage) == "card_pick" and r.demon.cardPick.size() == 3 and Ext.deck().is_empty(), "P14: po daninie wybór, kto stanie się kartą")
	var pick: Dictionary = given[1]
	Game.demon_act("pick", {"pid": int(pick.id)})
	ok(Ext.deck().size() == 1 and String(Ext.deck()[0].name) == String(pick.name), "P14: kartą staje się tylko wybrany pasażer")
	ok(String(r.demon.carded) == String(pick.name) and String(r.demon.eaten.get("name", "")) != String(pick.name) and String(r.demon.eaten.get("name", "")) != "", "P14: demon zjada jednego z pozostałych")
	ok(String(r.demon.stage) in ["farewell", "scene", "shortage"], "P14: po wyborze spotkanie idzie dalej")
	ok(Ext.deck()[0].has("faction") and Ext.deck()[0].has("home"), "P14: karta zna miejsce i frakcję pasażera")
	Demon.test_phase = 0


# ---------------------------------------------------------------- odpowiedzi autorki do Promptów 21–22

func _answers_p21() -> void:
	# --- Prompt 22: mini samouczek, kartka 1 pod łóżkiem
	_fresh()
	var r = Game.run
	Cond.ensure()
	Cond.place_first_note()
	ok(Cond.tutorial_on() and Cond.tutorial_text() == "Szukaj wskazówek, a wszystko stanie się jaśniejsze", "P22: napis samouczka")
	var tut := {}
	for pu in r.v2.pickups:
		if bool(pu.get("tut", false)):
			tut = pu
	ok(not tut.is_empty() and String(tut.where) == "room" and String(tut.note) == "kartka1", "P22: kartka 1 leży w pokoju")
	Cond.go("pokoj")
	var seen := []
	Bus.v2_event.connect(func(k, info): seen.append([k, info]))
	ok(Cond.collect_pickup(tut.get("id", -1)), "P22: klik w kartkę")
	var note_ev := {}
	for e in seen:
		if e[0] == "note":
			note_ev = e[1]
	ok(String(note_ev.get("title", "x")) == "" and String(note_ev.get("found", "x")) == "" and String(note_ev.get("pocket", "x")) == "", "P22: sama notatka, bez tytułu i opisu")
	ok(not Cond.tutorial_on(), "P22: napis znika po kartce")

	# --- Walizki na przystankach
	_fresh()
	r = Game.run
	Cond.ensure()
	ok(Cond.suitcase_tier() == 0, "walizki: na start najprostsze rzeczy")
	Game.meta.bestStation = 12
	ok(Cond.suitcase_tier() == 1, "walizki: dalej w fabule lepsze rzeczy")
	Game.meta.bestStation = 0
	Game.meta.loops = 1
	ok(Cond.suitcase_tier() == 1, "walizki: kolejne podejście po śmierci odblokowuje rzeczy")
	Game.meta.loops = 0
	r.loot = []
	var suit := {}
	# szansa najwyżej 85%: kilka prób, żeby test nie zależał od jednego rzutu
	for tries in 8:
		r.v2.paxLost = 20
		Cond.maybe_suitcase()
		for l in r.loot:
			if bool(l.get("suit", false)):
				suit = l
		if not suit.is_empty():
			break
	ok(not suit.is_empty() and int(r.v2.paxLost) == 0, "walizka po zniknięciu pasażerów (szansa rośnie)")
	var tier0 := []
	for e in Cond.suit_rule("pool", [[]])[0]:
		tier0.append(String(e.id))
	ok(tier0.has("bandaz") and tier0.has("igla") and tier0.has("tabl_glowa"), "walizki: bandaże, igły i leki z etykietą")
	var meds0 := 0
	for k in r.v2.meds.keys():
		meds0 += int(r.v2.meds[k])
	var items0 := 0.0
	for k in r.items.keys():
		items0 += float(r.items[k])
	Cond._open_suitcase()
	var meds1 := 0
	for k in r.v2.meds.keys():
		meds1 += int(r.v2.meds[k])
	var items1 := 0.0
	for k in r.items.keys():
		items1 += float(r.items[k])
	ok(meds1 > meds0 or items1 > items0 or not r.x.inv.is_empty(), "walizka daje rzeczy")

	# --- Odjazd nie zabiera klikniętej rzeczy
	_fresh()
	r = Game.run
	Cond.ensure()
	r.phase = "stop"
	r.loot = [{"id": 777, "item": "gwozdzie", "qty": 2.0, "u": 0.5, "v": 0.7, "ttl": 20.0, "maxTtl": 20.0}]
	Game.depart_now()
	ok(r.loot.size() == 1, "odjazd nie zabiera leżącej rzeczy")

	# --- Leki: tabletki na głowę, maści
	_fresh()
	r = Game.run
	Cond.ensure()
	ok(String(Cond._rule(["meds", "tabl_glowa", "illness"], "")) == "slabosc", "tabletki na ból głowy i słabość")
	ok(bool(Cond._rule(["meds", "masc_czarna", "bleed"], false)) and bool(Cond._rule(["meds", "wyciag", "wound"], false)), "maść z czarnego kwiatu na krwotok, maść z wyciągu na rany")
	r.v2.meds["wyciag"] = 3
	ok(Cond.faint_med() != "wyciag", "wyciąg nie jest lekiem na omdlenie")
	r.v2.meds["masc_czarna"] = 1
	r.v2.meds["wyciag"] = 1
	ok(not Cond.use_med("masc_czarna"), "maść z czarnego kwiatu bez krwotoku zostaje")
	Ext._add_deficit("limb_t", "reka", "limb", "Ręka")
	ok(Ext.bleeding_key() == "limb_t", "krwotok po zabranej ręce")
	ok(Cond.use_med("masc_czarna") and String(r.x.deficits.limb_t.state) == "stasis", "maść z czarnego kwiatu zatrzymuje krwotok w czasie")
	ok(int(r.x.deficits.limb_t.until) - int(r.station) == int(Data.v2.playerState.mascStations) and int(Data.v2.playerState.mascStations) <= 2, "odp. autorki: maść trzyma krwotok krótko (%d przystanki)" % int(Data.v2.playerState.mascStations))
	var until0 := int(r.x.deficits.limb_t.until)
	ok(Cond.use_med("wyciag") and int(r.x.deficits.limb_t.until) > until0, "maść z wyciągu goi ranę szybciej")
	ok(not Ext.try_take_heart(), "serce: opcja demona na później")

	# --- Skrytka za obrazem (przetrwa śmierć) i skrzynia
	_fresh()
	r = Game.run
	Cond.ensure()
	r.items.kartki = 8.0
	r.v2.location = "wagon"
	ok(Cond.stash_put("kartki", 5) == 0, "skrytka tylko w pokoju")
	r.v2.location = "pokoj"
	if Cond.location() == "pokoj":
		ok(not Cond.stash_open() and Cond.stash_put("kartki", 5) == 0, "odpowiedź autorki: skrytka za obrazem dopiero po pierwszej śmierci")
		Game.meta.loops = 1
		ok(Cond.stash_put("kartki", 5) == 5 and absf(float(r.items.kartki) - 3.0) < 0.01, "5 kartek za obrazem")
		ok(Cond.chest_put("kartki", 3) == 3, "skrzynia przyjmuje nadmiar")
		r.items.igla = 2.0
		ok(not Cond.needle_lose(0.0) and Cond.needle_lose(1.0) and absf(float(r.items.igla) - 1.0) < 0.01, "odpowiedź autorki: igła do szycia może się zgubić")
		r.items.igla = 0.0
		ok(not Cond.needle_lose(1.0), "bez igły nie ma czego zgubić")
		var st := int(Game.meta.v2.stash.get("kartki", 0))
		Game.start_run({"pet": "dog"})
		Cond.ensure()
		ok(st == 5 and int(Game.meta.v2.stash.get("kartki", 0)) == 5, "skrytka przetrwa śmierć")
		ok(Cond.chest().is_empty(), "skrzynia jest w tej pętli")
		r = Game.run
		r.v2.location = "pokoj"
		ok(Cond.stash_take("kartki") == 5, "kartki ze skrytki w nowym podejściu")
		r.v2.chest = {"kartki": {"n": 10, "since": 1}}
		r.station = 10
		var tr := Game.make_passenger("kowal")
		tr.traitor = true
		r.passengers.append(tr)
		for i in 12:
			Cond.chest_theft()
		ok(int(r.v2.chest.get("kartki", {"n": 0}).n) < 10, "zdrajca podbiera rzeczy leżące za długo w skrzyni")
		Game.meta.upgrades.x_lock = 1
		r.v2.chest = {"kartki": {"n": 10, "since": 1}}
		for i in 12:
			Cond.chest_theft()
		ok(int(r.v2.chest.kartki.n) == 10, "kłódka chroni skrzynię")
	else:
		ok(false, "nie da się wejść do pokoju w teście skrytki")

	# --- Karty: żywioły w kole
	var beats := {"woda": "ogien", "ogien": "powietrze", "ziemia": "blyskawica", "powietrze": "lawa", "blyskawica": "woda", "lod": "ziemia", "lawa": "lod"}
	var all_ok := true
	for k in beats.keys():
		if Ext.elem_beats(k) != beats[k]:
			all_ok = false
	ok(all_ok, "karty: koło żywiołów jak u autorki")
	ok(Ext.elem_combo("ogien", "powietrze") != "" and Ext.elem_combo("woda", "ogien") == "", "karty: łączenia z sensem fizycznym")


## i-ty pasażer w bieżącym wagonie (od odpowiedzi autorki ludzie jadą w kilku wagonach).
func _pw(i: int) -> Dictionary:
	var here: Array = Game.run.passengers.filter(func(q): return int(q.wagon) == Cond.wagon())
	return here[mini(i, here.size() - 1)]


# ---------------------------------------------------------------- zakończenie (odpowiedź autorki)

func _ending() -> void:
	_fresh()
	var r = Game.run
	Game.meta.v2.journalOpen = true
	Game.meta.v2.found["kn_pax"] = true
	Game.meta.v2.found["scientist"] = true
	var sci: Dictionary = {}
	var plain: Dictionary = {}
	for p in r.passengers:
		if Cond.is_traveler(p) or bool(p.get("scientist", false)) or bool(p.get("bear", false)):
			continue
		if sci.is_empty() and not plain.is_empty():
			sci = p
		elif plain.is_empty():
			plain = p
	sci.job = "uczony"
	sci.need = null
	plain.job = "kucharz"
	ok(Cond.is_scientist(sci) and not Cond.is_scientist(plain), "Koniec: uczony to naukowiec, kucharz nie")
	Cond.pax_note_add(sci.id)
	Cond.pax_note_add(plain.id)
	Game.meta.v2.allyPw = true
	Cond.ally_add(sci.id, "Zjadłem kromkę.", "Wolę z dżemem.")
	Cond.ally_add(plain.id, "Pada deszcz.", "Mam parasol.")
	# skrawek pokazuje się tylko naukowcowi-sojusznikowi, po haśle
	sci.allyLeg = int(r.stats.stations)
	plain.allyLeg = int(r.stats.stations)
	ok(_opt_ids(Cond.speak(sci.id)).has("end_scrap") and not _opt_ids(Cond.speak(plain.id)).has("end_scrap"), "Koniec: skrawek pokazujesz naukowcowi-sojusznikowi")
	sci.allyLeg = -1
	ok(not _opt_ids(Cond.speak(sci.id)).has("end_scrap"), "Koniec: najpierw hasło")
	sci.allyLeg = int(r.stats.stations)
	ok(String(Game.meta.v2.get("ghost2", "")) == "" and not Cond.ghost2_try() and not Cond.ghost2_on(), "Duch: nie pojawia się, zanim konduktor dowie się o maszynie do wybuchu")
	var res := Cond.dialog_choose(sci.id, "end_scrap")
	ok(String(res.text) == "To może spowodować wybuch, gdy się zbuduje tę maszynę. Ale widzisz, nie ma tu paru ważnych informacji.", "Koniec: naukowiec o wybuchu (zdanie autorki)")
	ok(Cond.end_journal().is_empty() and not Cond.end_learned("nawijarka"), "Koniec: po skrawku jeszcze nie wiadomo, co zbierać")
	# odpowiedź autorki: duch pojawia się drugi raz, wyraźniejszy, ze zdaniem autorki
	var gsay := [""]
	var gcb := func(k, i):
		if k == "ghost_say":
			gsay[0] = String(i.get("text", ""))
	Bus.v2_event.connect(gcb)
	ok(String(Game.meta.v2.get("ghost2", "")) == "due" and not Cond.ghost2_on(), "Duch: po skrawku czeka, aż gracz zamknie rozmowę")
	ok(Cond.ghost2_try() and Cond.ghost2_on() and bool(Game.view().v2.ghost) and bool(Game.view().v2.ghostClear), "Duch: pojawia się drugi raz, wyraźniejszy")
	ok(gsay[0] == "Farmazony, bajka, gdybanie, ryzyko, które sprowadziły na nas klęskę, śmierć. Nadzieja zabija. Młody człowieku, nie idź tędy.", "Duch: zdanie autorki")
	ok(not Cond.ghost2_try(), "Duch: tylko raz")
	_tick(0.3)
	ok(float(Cond._v().ghost2T) < float(Data.v2.ghost2.dur), "Duch: widać go chwilę")
	Cond._v().ghost2T = 0.0
	ok(not Cond.ghost2_on() and not bool(Game.view().v2.ghost), "Duch: znika")
	Bus.v2_event.disconnect(gcb)
	# kartki o wybuchu i tunelu rozłożone na kroki Ładunku (needStep), nie wszystkie naraz po skrawku
	var q_e: Dictionary = Cond._endg()
	var q_found: Dictionary = Game.meta.v2.found.duplicate()
	for d in Cond._cnotes():
		if not d.has("needStep"):
			Game.meta.v2.found[String(d.id)] = true
	ok(Cond._next_cnote() == "", "Koniec: kartki o wybuchu i tunelu czekają na kroki Ładunku")
	q_e.step = 3
	ok(Cond._next_cnote() == "kn12", "Koniec: kartka o ramie i stykach dopiero po 3. kroku")
	q_e.step = 0
	Game.meta.v2.found = q_found
	# w drodze do pracy naukowiec sam podchodzi i mówi, co teraz zebrać
	sci.toWork = true
	sci.boardS = int(r.stats.stations)
	sci.chat = false
	sci.wagon = Cond.wagon()
	ok(Cond._end_wants(sci), "Koniec: naukowiec w drodze do pracy ma coś do powiedzenia")
	r.phase = "travel"
	r.v2.endCallT = 0.0
	r.v2.allyT = 999.0
	Cond._tick_allies(0.1)
	ok(bool(sci.get("allyCall", false)) and bool(sci.chat), "Koniec: naukowiec podchodzi sam")
	Cond.speak(sci.id)
	var right := int(sci.allyOpts.find("Wolę z dżemem."))
	res = Cond.dialog_choose(sci.id, "ally_b%d" % right)
	ok(String(res.text).begins_with("Najpierw dwie cewki") and not bool(res.close), "Koniec: po haśle mówi, co zebrać, i wyjaśnia nawijarkę")
	ok(Cond.end_learned("nawijarka") and Cond.machine_known("nawijarka") and Cond.end_learned("cewki"), "Koniec: nawijarka i cewki znane po opisie naukowca")
	ok(not Cond._end_wants(sci), "Koniec: raz na przejazd")
	var ej := Cond.end_journal()
	ok(not ej.is_empty() and ej.rows.size() == 2 and int(ej.rows[0].n) == 2, "Koniec: w dzienniku lista do zebrania")
	ok(not _opt_ids(Cond.speak(sci.id)).has("end_give"), "Koniec: bez części nie ma czego oddać")
	# części: cewki tylko z nawijarki
	var rc_ok := false
	for rc in Ext.recipes():
		if String(rc.def.id) == "cewki":
			rc_ok = not rc.ok and String(rc.why).find("Nawijarka") >= 0
	ok(rc_ok, "Koniec: cewki robi się na nawijarce")
	ok(not Cond.end_learned("tokarka"), "Koniec: tokarka jeszcze nieznana")
	var hidden := true
	for rc in Ext.recipes():
		if String(rc.def.id) == "rdzen":
			hidden = false
	ok(hidden, "Koniec: przepisu na rdzeń nie widać, dopóki go nie opiszą")
	# przegląd końca gry (20 grudnia): część można oddać od razu, naukowcy ją zatrzymują
	Cond._give("cewki", 1.0)
	ok(_opt_ids(Cond.speak(sci.id)).has("end_give"), "Koniec: część zebranych rzeczy też można oddać")
	res = Cond.dialog_choose(sci.id, "end_give")
	ok(int(Game.meta.v2.endg.step) == 0 and int(Game.meta.v2.endg.got.get("cewki", 0)) == 1 and Cond._have_n("cewki") == 0.0 and String(res.text).find("Przewody") >= 0, "Koniec: oddana część zostaje u naukowców (w zapisie gry, też po śmierci) %s" % str(res.text))
	Cond._give("cewki", 1.0)
	Cond._give("przewody_wn", 1.0)
	ok(_opt_ids(Cond.speak(sci.id)).has("end_give"), "Koniec: zebrane części można oddać")
	res = Cond.dialog_choose(sci.id, "end_give")
	ok(int(Game.meta.v2.endg.step) == 1 and Cond._have_n("cewki") == 0.0 and String(res.text).find("broń") >= 0, "Koniec: części oddane, naukowiec ma teorię")
	# kolejne kroki aż do Ładunku (bez ostatniego: tunel na końcu)
	var tunnel_at := -1
	var steps: Array = Data.v2.ending.steps
	for i in range(1, steps.size()):
		sci.allyLeg = -1
		res = Cond.dialog_choose(sci.id, "ally_ask")
		ok(String(res.text).begins_with("Wolę z dżemem.\n") and String(res.text).length() > 30, "Koniec: krok %d powiedziany po haśle" % (i + 1))
		var st: Dictionary = steps[i]
		if String(st.id) == "s6":
			# osłona poszła do s5, a rdzeń potrzebuje drugiej: ołów dalej na sprzedaż
			var pt0 = Game.meta.v2.get("paxTrade", false)
			Game.meta.v2.paxTrade = true
			var nd0 = plain.need
			var lead := false
			for j in 400:
				if Cond.trade_need(plain) and plain.need != null and String(plain.need.get("item", "")) == "olow":
					lead = true
					break
			plain.need = nd0
			Game.meta.v2.paxTrade = pt0
			ok(lead, "Koniec: w kroku z rdzeniem pasażerowie dalej sprzedają ołów (druga osłona)")
		if st.has("build"):
			r.v2.built[String(st.build)] = true
		for k in st.get("need", {}).keys():
			Cond._give(String(k), float(st.need[k]))
		res = Cond.dialog_choose(sci.id, "end_give")
		if String(res.text).find("tunel") >= 0:
			tunnel_at = i
	ok(Cond.charge_ready() and String(res.text) == "Ładunek jest gotowy.", "Koniec: Ładunek złożony przez naukowców")
	ok(tunnel_at == steps.size() - 2, "Koniec: teoria o tunelu dopiero na końcu")
	ok(Cond._end_options(sci).is_empty() and not Cond._end_wants(sci), "Koniec: po złożeniu naukowiec nie ma już nic do roboty")
	# przy stole demona można pokazać Ładunek (autorka, 25 grudnia: tylko na Bone Station, licznik 5 bez przesunięcia)
	for t in Game.BASE_TOPICS:
		Game.meta.knowledge[t] = true
	r.station = 5
	Game.enter_demon()
	ok(bool(r.demon.canFinal), "Koniec: Ładunek do pokazania przy stole demona na Bone Station")
	r.demon = null
	# pod koniec gry coraz więcej ataków, które da się przejść
	ok(Cond.end_attack_mul() > 1.5, "Koniec: ataki częstsze z każdym krokiem")
	var st0 := Cond.stamina()
	Cond.end_attack("headache")
	ok(Cond.pstate().blur >= 0.0 and float(Cond.pstate().blurPx) > 6.0 and Cond.stamina() < st0 and Cond.stamina() > 0.0, "Koniec: ból głowy rozmywa mocniej i męczy")
	Cond.end_attack("scratch")
	ok(float(Cond.pstate().scratch) > 0.0, "Koniec: zadrapanie")
	ok(Game.meta.v2.info.has("headache") and Game.meta.v2.info.has("scratch"), "Koniec: wpisy w Informacjach")



## Naukowiec-sojusznik sprzed pomysłu z hasłami też mówi, co zebrać (inaczej koniec gry by stanął).
func _ending_nopw() -> void:
	_fresh()
	var r = Game.run
	Game.meta.v2.journalOpen = true
	Game.meta.v2.found["kn_pax"] = true
	Game.meta.v2.found["scientist"] = true
	_tick(2.5)
	var sci: Dictionary = {}
	for p in r.passengers:
		if not Cond.is_traveler(p) and not bool(p.get("scientist", false)) and not bool(p.get("bear", false)):
			sci = p
			break
	sci.job = "inzynier"
	sci.need = null
	Cond.pax_note_add(sci.id)
	ok(Cond.ally_open(), "Koniec: skrawek otwiera sojuszników")
	ok(not Cond.ally_pw_open() and Cond.ally_add(sci.id) == "", "Koniec bez haseł: sojusznik bez hasła")
	ok(_opt_ids(Cond.speak(sci.id)).has("end_scrap"), "Koniec bez haseł: skrawek pokazujesz od razu")
	Cond.dialog_choose(sci.id, "end_scrap")
	sci.allyLeg = -1
	var d := Cond.speak(sci.id)
	ok(String(d.text).begins_with("Najpierw dwie cewki") and Cond.end_learned("nawijarka"), "Koniec bez haseł: naukowiec mówi, co zebrać")
	Cond._give("cewki", 2.0)
	Cond._give("przewody_wn", 1.0)
	ok(_opt_ids(Cond.speak(sci.id)).has("end_give"), "Koniec bez haseł: zebrane części można oddać")

func _opt_ids(d: Dictionary) -> Array:
	var out := []
	for o in d.get("options", []):
		out.append(String(o.id))
	return out


## Odpowiedź autorki: zawsze ci sami ludzie (pula na całą grę); dziennik i sojusznicy zostają po śmierci.
func _people_pool() -> void:
	_fresh()
	var r = Game.run
	var P: Dictionary = Game.meta.v2.people
	ok(r.passengers.size() > 0 and P.p.size() >= r.passengers.size(), "Pula: pasażerowie trafiają do puli")
	var a: Dictionary = r.passengers[0]
	var b: Dictionary = r.passengers[1]
	Game.meta.v2.journalOpen = true
	Game.meta.v2.found["kn_pax"] = true
	ok(Cond.pax_note_add(int(a.id)), "Pula: wpis w dzienniku")
	Cond.people_gone(b)
	r.passengers.erase(b)
	var nos := {}
	for p in r.passengers:
		nos[int(p.id)] = int(p.no)
	for p in r.passengers.duplicate():
		r.passengers.erase(p)
		r.offTrain.append(p)
	Game.die("tribute")
	Game.start_run({"pet": "dog"})
	var back := 0
	var same_no := true
	var b_back := false
	for p in Game.run.passengers:
		if nos.has(int(p.id)):
			back += 1
			same_no = same_no and nos[int(p.id)] == int(p.no)
		if int(p.id) == int(b.id):
			b_back = true
	ok(back > 0 and same_no, "Pula: po śmierci wracają ci sami ludzie z tymi samymi numerami (%d)" % back)
	ok(not b_back and P.gone.has(str(int(b.id))), "Pula: kto zginął, nie wraca")
	ok(Cond.pax_noted(a), "Pula: wpis w dzienniku zostaje po śmierci")
	var keep_size = Data.v2.people.size
	Data.v2.people.size = P.p.size()
	var before: int = P.p.size()
	for p in Game.run.passengers.duplicate().slice(0, 8):
		Game.run.passengers.erase(p)
	Game.add_passengers(8)
	ok(P.p.size() == before, "Pula: pełna, nikt nowy nie dochodzi")
	Data.v2.people.size = keep_size
	# podróżnik z puli nie wsiada przed swoim przystankiem
	var tv_rec := {"id": 990001, "no": 990001, "job": "podroznik", "reg": true, "look": Game.make_look()}
	P.p["990001"] = tv_rec
	var keep_st = Game.run.station
	Game.run.station = 5
	var tv_early := false
	for i in 60:
		tv_early = tv_early or Cond.is_traveler(Cond.people_draw())
	Game.run.station = keep_st
	P.p.erase("990001")
	ok(not tv_early, "Pula: podróżnik z puli nie wsiada przed 15. przystankiem")
	# nie każdy może być sojusznikiem (empatia); kto odmówi, odmawia na całą grę
	Game.meta.v2.allyOpen = true
	var q: Dictionary = Game.run.passengers[3]
	q.empathy = false
	Cond.pax_note_add(int(q.id))
	ok(Cond.can_ally(q) and Cond.ally_add(int(q.id)) == "refuse" and not Cond.can_ally(q) and Cond.ally_of(int(q.id)).is_empty(), "Sojusznik: bez empatii odmawia")
	ok(str(Cond.pax_entry(q).get("facts", [])).contains("Odmówi"), "Sojusznik: odmowa we wpisie")
	ok(bool(Game.meta.v2.people.p[str(int(q.id))].get("allyNo", false)), "Sojusznik: odmowa zostaje na całą grę")
	var q2: Dictionary = Game.run.passengers[4]
	q2.empathy = true
	Cond.pax_note_add(int(q2.id))
	ok(Cond.ally_add(int(q2.id), "Raz.", "Dwa.") == "" and not Cond.ally_of(int(q2.id)).is_empty(), "Sojusznik: z empatią się zgadza")
	# kłamca zabił już raz: potem, także przed hasłami, kłamcy przychodzą w twarzy sojusznika i tylko kłamią
	Game.meta.v2.erase("allyPw")
	var tl: Dictionary = Game.meta.v2.get("tales", {})
	tl["liar"] = true
	Game.meta.v2.tales = tl
	var keep_ic = Data.v2.allies.impostChance
	Data.v2.allies.impostChance = 1.0
	for p in Game.run.passengers:
		if int(p.id) != int(q2.id) and not Cond.pax_special(p):
			p.liar = true
			break
	Cond._ally_arrive()
	Data.v2.allies.impostChance = keep_ic
	var imp_n := 0
	var imp_first := false
	for p in Game.run.passengers:
		if p.has("impost"):
			imp_n += 1
			imp_first = imp_first or bool(p.get("impFirst", false))
	ok(not Cond.ally_pw_open() and imp_n > 0 and not imp_first, "Kłamca: po jedynym zabójstwie przychodzi w twarzy sojusznika i tylko kłamie, także przed hasłami")


## Odpowiedź autorki: życie 0, samouczek z duchem (5. przystanek → 4., „Nie uciekniesz.”), numer życia bez zmian.
func _life0() -> void:
	var evs := []
	var rec := func(kind: String, info: Dictionary): evs.append([kind, String(info.get("text", ""))])
	Bus.v2_event.connect(rec)
	Game.meta = Game.new_meta()
	Game.start_run({})
	var r = Game.run
	ok(Cond.life0() and Data.stop_no(int(r.station)) == 5 and r.phase == "stop" and Cond.location() == "pokoj", "Życie 0: start w pokoju na 5. przystanku")
	_tick(2.0)
	ok(_l0_said(evs, "self_say", "Co tu się dzieje"), "Życie 0: pierwsza myśl")
	ok(Cond.view_v2().get("ghost", false) == false, "Życie 0: ducha nie ma, zanim konduktor wyjdzie z pokoju")
	Cond.go("wagon")
	_tick(0.5)
	ok(Cond.view_v2().get("ghost", false) == true and _l0_said(evs, "ghost_say", "Tylko ty mnie widzisz"), "Życie 0: duch w wagonie")
	_tick(4.0)
	ok(Cond.tutorial_on() and Cond.tutorial_text().contains("skasuj bilet"), "Życie 0: napis o kasowaniu")
	ok(r.phase == "stop" and Cond.train_closed(), "Życie 0: pociąg stoi na 5. przystanku")
	for p in r.passengers:
		if bool(p.get("ticket", false)) and int(p.wagon) == Cond.wagon():
			Cond.punch_start(p.id)
			break
	_tick(5.0)
	ok(_l0_said(evs, "ghost_say", "Ignorujesz mnie"), "Życie 0: po pierwszym bilecie duch")
	_tick(4.0)
	ok(not r.loot.is_empty() and Cond.tutorial_text().contains("podłodze"), "Życie 0: coś leży na podłodze")
	Game.click_loot(r.loot[0].id, 0, 0)
	_tick(0.5)
	ok(_l0_said(evs, "ghost_say", "rozglądaj się"), "Życie 0: po podniesieniu duch")
	_tick(4.0)
	ok(Cond.tutorial_text().contains("okno"), "Życie 0: napis o oknie")
	Ext.toggle_window(-1)
	_tick(0.3)
	ok(_l0_said(evs, "scare", "") and not _l0_said(evs, "ghost_say", "Za oknem"), "Życie 0: najpierw plama w oknie")
	_tick(1.0)
	ok(_l0_said(evs, "ghost_say", "Za oknem coś jest"), "Życie 0: sekundę później duch")
	_tick(40.0)
	ok(_l0_said(evs, "ghost_say", "miłosierdziem") and _l0_said(evs, "ghost_say", "I służ") and _l0_said(evs, "self_say", "Dlaczego obudziłem się") and _l0_said(evs, "ghost_say", "Patrz, jak się gapią"), "Życie 0: duch o miłosierdziu, myśl, „Patrz, jak się gapią”")
	var qs := []
	for p in r.passengers:
		if bool(p.get("l0q", false)):
			qs.append(p)
	ok(qs.size() == 5 and _l0_said(evs, "ghost_say", "Rozmawiaj, dużo rozmawiaj"), "Życie 0: pięciu z wykrzyknikiem (%d)" % qs.size())
	var answers := []
	for p in qs:
		var sp := Cond.speak(p.id)
		var opt: Dictionary = sp.options[0] if not sp.get("options", []).is_empty() else {}
		answers.append([String(opt.get("label", "")), String(Cond.dialog_choose(p.id, "l0_ask").get("text", ""))])
	ok(answers.size() == 5 and answers[0][0] == "Wiesz, dlaczego tu jestem?" and answers[0][1] == "Nie wiem. Nikt nie wie." and answers[4][0] == "Czy my w ogóle żyjemy?" and answers[4][1].begins_with("My tak, ale ty"), "Życie 0: pytania po kolei i odpowiedzi")
	_tick(5.0)
	ok(r.phase == "demon" and Cond.first_test() and String(r.demon.get("line", "")) == "Czy muszę to robić?" and String(r.demon.get("lineWho", "")) == "player", "Życie 0: danina na ślepo, konduktor pyta")
	ok(Game.say("roll") == "" and Demon.scene_due("after") == "", "Życie 0: demon milczy, bez sceny")
	Game.demon_act("continue")
	ok(String(r.demon.get("line", "")) == "Dlaczego mnie wybrałeś?", "Życie 0: „Dlaczego mnie wybrałeś?”")
	Game.demon_act("roll")
	Game.demon_act("continue")
	var ids := []
	for p in r.passengers.slice(0, int(r.demon.need)):
		ids.append(int(p.id))
	Game.demon_act("pay", {"ids": ids, "meat": 0, "bound": 0})
	ok(String(r.demon.get("stage", "")) == "laugh" and String(r.demon.get("line", "")) == "", "Życie 0: po daninie demon nic nie mówi")
	Game.demon_act("continue")
	ok(r.phase == "travel" and String(Cond._l0().step) == "ride", "Życie 0: odjazd 5 → 4")
	_tick(10.0)
	var w: Dictionary = {}
	for p in r.passengers:
		if bool(p.get("ftWoman", false)):
			w = p
	ok(not w.is_empty(), "Życie 0: kobieta pyta o lekarza w tej jeździe")
	if not w.is_empty():
		for opt in ["ft_remember", "ft_lead", "ft_kneel"]:
			Cond.speak(w.id)
			Cond.dialog_choose(w.id, opt)
	_tick(60.0)
	ok(_l0_said(evs, "self_say", "Muszę stąd uciec"), "Życie 0: myśl o ucieczce")
	ok(r.over and Game.death == null and _l0_said(evs, "l0_end", "Nie uciekniesz."), "Życie 0: na 4. przystanku „Nie uciekniesz.” bez ekranu punktów")
	ok(int(Game.meta.loops) == 0 and bool(Game.meta.v2.life0Done) and int(Game.meta.v2.tutPt) == 1 and int(Game.meta.echoes) == 0, "Życie 0: numer życia bez zmian, punkt czeka na pierwszą śmierć")
	var seen_ids := {}
	for p in r.passengers:
		seen_ids[int(p.id)] = true
	Game.start_run({})
	r = Game.run
	Cond.place_first_note()
	var back := 0
	for p in r.passengers:
		if seen_ids.has(int(p.id)):
			back += 1
	var has_note := false
	for pu in r.v2.pickups:
		if String(pu.get("note", "")) == "kartka1":
			has_note = true
	ok(not Cond.life0() and Data.stop_no(int(r.station)) == 4 and Cond.life_no() == 1 and has_note, "Życie 1: start na 4. przystanku z kartką 1")
	ok(back > 0, "Życie 1: ci sami ludzie co w życiu 0 (%d)" % back)
	ok(not Cond.first_test() and not Cond.demon_quiet(), "Życie 1: bez testu na ślepo, demon znowu mówi")
	var e0 := int(Game.meta.echoes)
	Game.die("tribute")
	ok(int(Game.meta.loops) == 1 and int(Game.meta.v2.tutPt) == 0 and int(Game.death.gain) >= 2 and int(Game.meta.echoes) > e0, "Punkt za samouczek przy pierwszej prawdziwej śmierci")
	Bus.v2_event.disconnect(rec)


func _l0_said(evs: Array, kind: String, part: String) -> bool:
	for e in evs:
		if String(e[0]) == kind and (part == "" or String(e[1]).contains(part)):
			return true
	return false


## Odpowiedź autorki: 20 i 50 pogłaskań to osiągnięcia (tylko w Kolekcji); rzadkie mini jumpscare'y.
func _pets_scares() -> void:
	_fresh()
	var r = Game.run
	if r.pet == null:
		r.pet = {"bond": 0.0, "moodT": 0.0, "collect": 0, "hunt": 0, "watch": 0}
	var e0 := int(Game.meta.echoes)
	var evs := []
	var rec := func(kind: String, info: Dictionary): evs.append([kind, info.duplicate()])
	Bus.v2_event.connect(rec)
	for i in 5:
		Game.click_pet()
	ok(int(Game.meta.v2.get("pets", 0)) == 1, "Głaskanie: szybkie klikanie to jedno pogłaskanie")
	for i in 18:
		r.pet.moodT = 0.0
		Game.click_pet()
	ok(int(Game.meta.v2.pets) == 19 and Cond.achievements().is_empty(), "Głaskanie: 19 pogłaskań bez osiągnięcia")
	r.pet.moodT = 0.0
	Game.click_pet()
	var a := Cond.achievements()
	ok(a.size() == 1 and String(a[0].name) == "20 pogłaskań", "Głaskanie: 20 pogłaskań to osiągnięcie")
	var toast := false
	for e in evs:
		if String(e[0]) == "achievement" and String(e[1].get("text", "")) != "":
			toast = true
	ok(not toast, "Głaskanie: w trakcie gry bez komunikatu")
	for i in 30:
		r.pet.moodT = 0.0
		Game.click_pet()
	a = Cond.achievements()
	ok(a.size() == 2 and String(a[1].name) == "50 pogłaskań", "Głaskanie: 50 pogłaskań to drugie osiągnięcie")
	ok(int(Game.meta.echoes) == e0, "Głaskanie: bez punktów")
	var pets := int(Game.meta.v2.pets)
	Game.die("tribute")
	Game.start_run({"pet": "dog"})
	ok(int(Game.meta.v2.pets) == pets and Cond.achievements().size() == 2, "Głaskanie: licznik i osiągnięcia zostają po śmierci")
	# mini jumpscare'y
	r = Game.run
	r.phase = "travel"
	var keep := float(Data.v2.scares.every)
	Data.v2.scares.every = 0.5
	evs.clear()
	r.time = 0.0
	_tick(5.0)
	var scared := func() -> bool:
		for e in evs:
			if String(e[0]) == "scare" and bool(e[1].get("mini", false)):
				return true
		return false
	ok(not scared.call(), "Jumpscare: nigdy w pierwszych 10 minutach życia")
	r.time = 700.0
	_tick(10.0)
	ok(scared.call(), "Jumpscare: potem rzadko w trakcie gry")
	Data.v2.scares.every = keep
	Bus.v2_event.disconnect(rec)


# ---------------------------------------------------------------- odpowiedź autorki: ciemność w pociągu

func _dark(every: float) -> void:
	Data.v2.dark.every = every
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	Game.meta.loops = 1
	Game.start_run({"pet": "dog"})
	var r = Game.run
	r.turn = false
	r.phase = "travel"
	var evs := []
	var rec := func(kind: String, info: Dictionary): evs.append([kind, info.duplicate()])
	Bus.v2_event.connect(rec)
	var darked := func() -> bool:
		for e in evs:
			if String(e[0]) == "dark":
				return true
		return false
	ok(not Cond.life_ok("dark"), "Ciemność: nie w 2. życiu")
	Data.v2.dark.every = 1.0
	r.time = 2000.0
	_tick(5.0)
	ok(not darked.call(), "Ciemność: dopiero od 3. życia")
	Game.meta.loops = 2
	r.time = 100.0
	_tick(5.0)
	ok(Cond.life_ok("dark") and not darked.call(), "Ciemność: nigdy na początku życia")
	r.time = 2000.0
	r.phase = "stop"
	_tick(5.0)
	ok(not darked.call(), "Ciemność: nie na postoju, tylko w czasie jazdy")
	# odstępy: odliczanie, nie rzut monetą (nigdy dwie ciemności tuż po sobie)
	var keep_pax: Array = r.passengers.duplicate(true)
	Data.v2.dark.every = 300.0
	r.time = 2000.0
	var starts := []
	evs.clear()
	for i in 1500:
		r.phase = "travel"
		r.eventId = null
		Cond._tick_dark(1.0)
		if darked.call():
			starts.append(float(i))
			evs.clear()
	var min_gap := 1e9
	for i in range(1, starts.size()):
		min_gap = minf(min_gap, float(starts[i]) - float(starts[i - 1]))
	ok(starts.size() >= 3 and starts.size() <= 8 and min_gap >= 180.0, "Ciemność: mniej więcej co `every` s jazdy, nigdy dwie tuż po sobie (%d razy, najmniejszy odstęp %d s)" % [starts.size(), int(min_gap)])
	r.passengers = keep_pax
	Cond._dark_store().erase("darkWait")
	Cond._v().darkT = 0.0
	evs.clear()
	Data.v2.dark.every = 0.0
	# sojusznik w wagonie, reszta zwykłych pasażerów
	r.phase = "travel"
	Game.meta.v2.journalOpen = true
	var al: Dictionary = {}
	for p in r.passengers:
		if Cond._dark_ok(p) and Cond.people_ok(p) and int(p.get("wagon", 0)) == Cond.wagon() and not Cond._people().gone.has(str(int(p.id))):
			al = p
			break
	Cond.people_keep(al)
	Cond.allies().append({"pid": int(al.id), "a": "Zjadłem kromkę.", "b": "Wolę z dżemem.", "look": (al.look as Dictionary).duplicate(true), "name": "", "bg": "black",
		"job": String(al.get("job", "")), "home": "", "age": 30})
	al.allyNo = false
	var n0: int = r.passengers.size()
	Data.v2.dark.ally = 1.0
	Data.v2.dark.back = 1.0
	Cond.dark_start()
	ok(darked.call() and Cond.dark_on(), "Ciemność: gaśnie światło")
	_tick(0.4)
	ok(float(Game.view().blackout) > 0.9, "Ciemność: w widoku ciemno")
	_tick(2.5)
	var taken := []
	for e in evs:
		if String(e[0]) == "dark_take":
			taken = e[1].ids
	var gone: int = n0 - r.passengers.size()
	ok(gone >= 2 and gone <= 4 and taken.size() == gone, "Ciemność: znika garstka pasażerów (%d)" % gone)
	ok(taken.has(int(al.id)) and Cond._passenger(int(al.id)).is_empty(), "Ciemność: czasem sojusznik")
	ok(not Cond.dark_on() and float(Game.view().blackout) == 0.0, "Ciemność: światło wraca")
	var P: Dictionary = Cond._people()
	var key := str(int(al.id))
	ok(P.p.has(key) and int(P.p[key].get("darkBack", -1)) > int(Game.meta.stats.stations) and not P.gone.has(key), "Ciemność: sojusznik wróci po jakimś czasie")
	ok(not Cond.ally_of(al.id).is_empty(), "Ciemność: do powrotu karta sojusznika zostaje")
	# zanim minie czas, nie wraca
	var drawn := false
	for i in 200:
		var q := Cond.people_draw(String(al.get("job", "")))
		if not q.is_empty() and int(q.id) == int(al.id):
			drawn = true
	ok(not drawn, "Ciemność: nie wraca przed czasem")
	Game.meta.stats.stations = int(P.p[key].darkBack) + 1
	var back := {}
	for i in 400:
		var q2 := Cond.people_draw(String(al.get("job", "")))
		if not q2.is_empty() and int(q2.id) == int(al.id):
			back = q2
			break
	ok(not back.is_empty() and not back.has("darkBack") and not P.p[key].has("darkBack"), "Ciemność: wraca po swoim czasie")
	ok(Cond.ally_of(al.id).is_empty() and not bool(back.get("allyNo", false)), "Ciemność: kto wraca, nie pamięta (już nie sojusznik)")
	# reszta znika na zawsze
	Data.v2.dark.back = 0.0
	Data.v2.dark.ally = 0.0
	evs.clear()
	Cond.dark_start()
	_tick(3.0)
	for e in evs:
		if String(e[0]) == "dark_take":
			taken = e[1].ids
	var forever := true
	for id in taken:
		if not P.gone.has(str(int(id))):
			forever = false
	ok(not taken.is_empty() and forever, "Ciemność: inni znikają na zawsze")
	Data.v2.dark.ally = 0.2
	Data.v2.dark.back = 0.5
	Bus.v2_event.disconnect(rec)
	Data.v2.dark.every = every


## Rozmowa z naukowcem (wersja autorki z 11 grudnia, z dopiskami): wsiada raz, konduktor sam go zagaduje.
func _sci_talk() -> void:
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	Game.meta.loops = 3
	Game.start_run({"pet": "dog"})
	var r = Game.run
	r.turn = false
	r.phase = "travel"
	var evs := []
	var rec := func(kind: String, info: Dictionary): evs.append([kind, info.duplicate()])
	Bus.v2_event.connect(rec)
	var n0: int = r.passengers.size()
	Cond.sci_talk_board()
	ok(r.passengers.size() == n0, "Naukowiec: nie wsiada, zanim trzeba coś zbudować")
	Game.meta.v2.allyOpen = true
	Game.meta.v2.journalOpen = true
	Game.meta.v2.found["kn_pax"] = true   # dziennik pasażerów otwarty (przed sojusznikami jest zawsze)
	r.time = 0.0
	Cond.sci_talk_board()
	ok(not r.passengers.any(func(q): return bool(q.get("sciTalk", false))), "Naukowiec: nie w pierwszych minutach życia")
	r.time = 300.0
	Cond.sci_talk_board()
	var sci: Dictionary = {}
	for p in r.passengers:
		if bool(p.get("sciTalk", false)):
			sci = p
	ok(not sci.is_empty() and String(sci.look.gender) == "m" and String(sci.job) == "inzynier", "Naukowiec: wsiada mężczyzna, inżynier")
	ok(not sci.is_empty() and int(sci.wagon) == Cond.wagon() and bool(sci.get("chat", false)), "Naukowiec: siedzi w wagonie konduktora, z wykrzyknikiem")
	ok(not sci.is_empty() and int(sci.look.get("bag", 0)) == 3 and int(sci.look.get("band", -1)) == Cond.job_band("inzynier") and Cond.BANDS[Cond.job_band("inzynier")] == "blue", "Naukowiec: czarna walizka z niebieską opaską")
	Cond.sci_talk_board()
	var cnt := 0
	for p in r.passengers:
		if bool(p.get("sciTalk", false)):
			cnt += 1
	ok(cnt == 1, "Naukowiec: tylko jeden naraz")
	ok(Cond.pax_special(sci), "Naukowiec: nie wysiada przed rozmową")
	var d := Cond.speak(sci.id)
	ok(String(d.get("kind", "")) == "sciTalk" and String(d.get("text", "")) == "", "Naukowiec: zaczyna konduktor")
	var o0: Array = d.get("options", [])
	ok(o0.size() == 1 and bool(o0[0].get("me", false)) and String(o0[0].label).contains("Zielona opaska"), "Naukowiec: konduktor pyta o opaskę")
	var pages := 0
	var mama := false
	var co_ok := true
	var last := ""
	for i in 30:
		d = Cond.speak(sci.id)
		var ops: Array = d.get("options", [])
		if String(d.get("text", "")) != "":
			pages += 1
			if String(d.text).contains("mama i babcia"):
				mama = true
		if ops.is_empty():
			break
		last = String(ops[0].label)
		if last.contains("{co}"):
			co_ok = false
		if bool(Cond.dialog_choose(sci.id, String(ops[0].id)).get("close", false)):
			break
	ok(mama, "Naukowiec: mówi o starszej pani konduktor z opowieści mamy i babci")
	ok(co_ok and pages >= 5, "Naukowiec: konduktor mówi, czego szuka (%d stron)" % pages)
	ok(last == "Do widzenia.", "Naukowiec: konduktor kończy samym „Do widzenia.”")
	var said := ""
	for e in evs:
		if String(e[0]) == "self_say":
			said = String(e[1].get("text", ""))
	ok(said == String(Data.story.sciTalk.after), "Naukowiec: potem konduktor mówi coś pod nosem")
	ok(bool(sci.get("sciDone", false)) and String(Game.meta.v2.sciTalk) == "done" and not Cond.pax_special(sci), "Naukowiec: rozmowa skończona")
	ok(Cond.pax_noted(sci) and Cond.can_ally(sci), "Naukowiec: w dzienniku i może zostać sojusznikiem")
	ok(int(sci.get("stopW", -1)) == int(Data.stop_no(Game.next_station_n())), "Naukowiec: wysiada na następnym przystanku")
	var n1: int = r.passengers.size()
	Cond.sci_talk_board()
	ok(r.passengers.size() == n1, "Naukowiec: raz na całą grę")
	Bus.v2_event.disconnect(rec)


## Autorka (18 grudnia): pierwsza utrata ręki lub nogi: „Pomocy! Jest tu lekarz?”. Lekarz zatrzymuje krwotok;
## sojusznikiem zostaje tylko według zasad, inaczej myśl „Lekarz w wagonie by się przydał.”
func _doc_talk() -> void:
	for with_doc in [true, false]:
		Game.meta = Game.new_meta()
		Game.meta.v2 = {}
		Cond._ensure_meta()
		Game.meta.v2.life0Done = true
		Game.meta.loops = 3
		Game.start_run({"pet": "dog"})
		var r = Game.run
		r.turn = false
		r.phase = "travel"
		Game.meta.v2.allyOpen = true
		Game.meta.v2.journalOpen = true
		Game.meta.v2.found["kn_pax"] = true
		var doc: Dictionary = {}
		for p in r.passengers:
			if String(p.get("job", "")) == "lekarz":
				p.job = "kucharz"
			if with_doc and doc.is_empty() and not Cond.pax_special(p) and not bool(p.get("traitor", false)) and not bool(p.get("impost", false)) and not bool(p.get("gapa", false)) and p.get("stow") == null:
				doc = p
				p.job = "lekarz"
				p.empathy = true
		Ext.on_body_taken("prawa_reka")
		ok(bool(r.v2.get("docDue", false)) and Ext.bleeding_key() != "", "Lekarz: po utracie ręki konduktor zawoła")
		Cond._tick_doc()
		ok(not bool(r.v2.get("docDue", false)) and bool(Game.meta.v2.get("docDone", false)), "Lekarz: raz na grę")
		var t47 := String(Data.story.thoughts.filter(func(x): return String(x.id) == "t47")[0].text)
		if not with_doc:
			ok(Cond._v().thinkQ.has(t47), "Lekarz: nie ma lekarza, myśl „Lekarz w wagonie by się przydał.”")
			continue
		ok(bool(doc.get("docTalk", false)) and int(doc.wagon) == Cond.wagon() and bool(doc.get("chat", false)) and Cond.pax_special(doc), "Lekarz: przychodzi do wagonu konduktora")
		var d := Cond.speak(doc.id)
		ok(String(d.get("kind", "")) == "docTalk" and String(d.text).contains("Proszę się nie ruszać") and String(d.options[0].label) == "Pomagasz mi?", "Lekarz: pierwsza kwestia")
		Cond.dialog_choose(doc.id, "doc_next")
		d = Cond.speak(doc.id)
		ok(String(d.text).contains("Nie pytam czyje") and String(d.options[0].id) == "doc_end", "Lekarz: druga kwestia")
		Cond.dialog_choose(doc.id, "doc_end")
		ok(Ext.bleeding_key() == "" and bool(doc.get("docDone", false)) and Cond.pax_noted(doc), "Lekarz: krwotok zatrzymany, wpis w dzienniku")
		ok(not Cond.ally_of(doc.id).is_empty() and not Cond._v().thinkQ.has(t47), "Lekarz: zostaje sojusznikiem według zasad")
		Ext.on_body_taken("lewa_reka")
		ok(not bool(r.v2.get("docDue", false)), "Lekarz: drugi raz już nie woła")


## Autorka (18 grudnia): chłodnia od 2. życia, myśl t48 przy pierwszym wejściu do toalety, chowanie ciał.
func _cold() -> void:
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	Game.meta.loops = 0
	Game.start_run({"pet": "dog"})
	Cond.go("toaleta")
	ok(not Cond.cold_open() and not Cond.cold_known(), "Chłodnia: w 1. życiu jej nie ma")
	Game.meta.loops = 1
	Game.start_run({"pet": "dog"})
	var r = Game.run
	Cond._v().thinkQ = []
	Cond.go("toaleta")
	var t48 := String(Data.story.thoughts.filter(func(x): return String(x.id) == "t48")[0].text)
	ok(Cond.cold_known() and Cond._v().thinkQ.has(t48), "Chłodnia: po 1. śmierci konduktor ją znajduje, myśl t48")
	Game.meta.v2.firstTestDone = true
	var chance: float = Data.v2.suddenDeath.chance
	Data.v2.suddenDeath.chance = 1.0
	var got := {}
	var rec := func(kind: String, info: Dictionary):
		if kind == "sudden_death":
			got.clear()
			got.merge(info)
	Bus.v2_event.connect(rec)
	Cond.sudden_death()
	ok(bool(got.get("cold", false)) and Cond.cold_hide() and Cond.bodies().size() == 1, "Chłodnia: „Schowaj ciało” po nagłej śmierci")
	Cond._v().sdLast = -999
	Cond.sudden_death()
	Cond.cold_hide()
	Cond._v().sdLast = -999
	got.clear()
	Cond.sudden_death()
	ok(Cond.bodies().size() == 2 and not bool(got.get("cold", true)), "Chłodnia: mieści dwa ciała")
	Bus.v2_event.disconnect(rec)
	Data.v2.suddenDeath.chance = chance
	r.demon = {"short": 2, "stage": "shortage"}
	ok(Cond.cold_give() and not Cond.cold_can_give() and Cond.bodies().size() == 1, "Chłodnia: u demona ciało raz na wizytę")
	r.demon = null
	r.stats.stations = int(r.stats.stations) + 30
	Cond.cold_tick()
	ok(Cond.bodies().is_empty(), "Chłodnia: ciało psuje się po dniu")


## Autorka (18 grudnia): ciekawostki w miejscach i w krótkiej rozmowie (właściwe zdania); teksty tylko od autorki.
func _body() -> void:
	_fresh()
	var v = Game.run.v2
	Game.meta.loops = 1
	v.erase("l0")
	ok(Cond.body_on() and Cond.hunger() == 0.0 and Cond.thirst() == 0.0, "głód i pragnienie: start życia od zera")
	var said := []
	var cb := func(kind, info):
		if kind == "self_say":
			said.append(String(info.get("text", "")))
	Bus.v2_event.connect(cb)
	Game.run.phase = "travel"
	for i in 60 * 26:
		Cond._tick_body(1.0)
	Bus.v2_event.disconnect(cb)
	ok(said.has("Muszę się czegoś napić.") and said.has("Muszę coś zjeść."), "myśli konduktora przy głodzie i pragnieniu (%s)" % str(said))
	ok(Cond.thirst() >= 80.0 and Cond.body_mul() > 1.0, "pragnienie męczy szybciej")
	v.thirst = 100.0
	ok(Cond.body_drain() > 0.0, "przy pustym gardle siły uciekają same")
	ok(not Cond.body_use("thirst"), "bez wody nie ma czego pić")
	Cond._give("woda", 2.0)
	ok(Cond.body_item("thirst") == "woda" and Cond.body_use("thirst") and Cond.thirst() == 40.0 and Cond.body_n("woda") == 1.0, "woda z zapasów gasi pragnienie")
	Ext._inv_add("kanapka", 1.0)
	var h := Cond.hunger()
	ok(Cond.body_use("hunger") and Cond.hunger() < h, "kanapka zaspokaja głód")
	# Kucharz (pytanie autorki, 19 grudnia): umie proste dania, ale potrzebne są składniki
	var why_zupa := func() -> String:
		for rc in Ext.recipes():
			if String(rc.def.id) == "zupa":
				return "" if bool(rc.ok) else String(rc.why)
		return "brak"
	Cond.learned_jobs().erase("kucharz")
	ok(why_zupa.call() != "" and why_zupa.call() != "Brakuje składników", "Jedzenie: zupy uczy kucharz-sojusznik")
	Cond.learned_jobs()["kucharz"] = true
	ok(why_zupa.call() == "Brakuje składników", "Jedzenie: kucharz umie, ale trzeba mieć składniki")
	for k in [["warzywa", 2.0], ["woda", 1.0], ["sol", 1.0]]:
		Cond._give(k[0], k[1])
	ok(why_zupa.call() == "" and Ext.combine("zupa") and Cond.body_n("zupa") == 2.0, "Jedzenie: zupa warzywna z warzyw, wody i soli")
	while Cond.body_n("kanapka") >= 1.0:
		Cond.body_use("hunger")
	v.hunger = 90.0
	ok(Cond.body_item("hunger") == "zupa" and Cond.body_use("hunger") and Cond.hunger() == 40.0, "Jedzenie: zupa syci")
	# Przegląd środka gry (19 grudnia): smar z łoju, gdy nie ma oleju (łożyska do maszyn końca gry)
	var sm0: float = Cond._have_n("smar")
	Cond._give("mieso", 40.0)
	ok(Ext.combine("smar_l") and Cond._have_n("smar") == sm0 + 1.0, "Smar z łoju: z samego mięsa, bez oleju")


func _curios() -> void:
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	Game.meta.loops = 2
	Game.start_run({"pet": "dog"})
	var r = Game.run
	r.turn = false
	r.phase = "travel"
	var keep: Dictionary = (Data.story.curios as Dictionary).duplicate(true)
	ok((keep.list as Array).size() == 11, "Ciekawostki: 7 zdjęć i 4 notatki autorki")
	# autorka, 18 grudnia: zdjęcie dziewczyny jak kobieta z pierwszego testu, dopiero po śmierci pasażera
	Data.story.curios.list = (keep.list as Array).filter(func(x): return String(x.id) == "c_ft")
	var keep_ch0 = Data.v2.curios.duplicate()
	Data.v2.curios.chance = 1.0
	ok(Cond.curio_try("mirror").is_empty(), "zdjęcie kobiety: nie przed pierwszym testem")
	Game.meta.v2.ftLook = {"gender": "f"}
	var cft := Cond.curio_try("mirror")
	ok(String(cft.get("id", "")) == "c_ft" and not Cond.curio_face(cft).is_empty() and not (Cond.curios()[0].face as Dictionary).is_empty(), "zdjęcie kobiety z jej twarzą")
	Game.meta.v2.erase("ftLook")
	Game.meta.v2.curios = {}
	Data.v2.curios = keep_ch0
	Data.story.curios.list = []
	ok(Cond.curio_try("mirror").is_empty() and Cond.curios().is_empty(), "Ciekawostki: bez tekstów autorki nic się nie pokazuje")
	var keep_ch = Data.v2.curios.duplicate()
	Data.v2.curios.chance = 1.0
	Data.v2.curios.talkChance = 1.0
	Data.story.curios.list = [{"id": "c1", "where": "mirror", "title": "T1", "text": "X1."},
		{"id": "c2", "where": "talk", "title": "T2", "text": "X2.", "lines": [{"him": "A?", "ok": "Dobre.", "bad": ["Złe."]}, {"him": "B?", "ok": "Dobre 2.", "bad": ["Złe 2."]}]}]
	var c := Cond.curio_try("mirror")
	ok(String(c.get("id", "")) == "c1" and Cond.curio_try("mirror").is_empty() and Cond.curios().size() == 1, "Ciekawostki: z lustra, raz na całą grę")
	var pa: Dictionary = {}
	var pb: Dictionary = {}
	for p in r.passengers:
		if Cond.pax_special(p) or p.get("need") != null or bool(p.get("traitor", false)) or p.has("impost") or bool(p.get("gapa", false)):
			continue
		if pa.is_empty():
			pa = p
		elif pb.is_empty():
			pb = p
	var d := Cond.speak(pa.id)
	ok(String(d.get("kind", "")) == "curio" and String(d.text).contains("A?") and d.options.size() == 2, "Ciekawostki: krótka rozmowa, do wyboru dobre i złe zdanie")
	Cond.dialog_choose(pa.id, "curio_bad")
	ok(bool(pa.get("curioDone", false)) and not Cond.curios_found().has("c2"), "Ciekawostki: złe zdanie kończy rozmowę")
	d = Cond.speak(pb.id)
	Cond.dialog_choose(pb.id, "curio_ok")
	d = Cond.speak(pb.id)
	ok(String(d.text).contains("B?"), "Ciekawostki: drugi krok rozmowy")
	Cond.dialog_choose(pb.id, "curio_ok")
	ok(Cond.curios_found().has("c2") and Cond.curios().size() == 2, "Ciekawostki: właściwe zdania dają ciekawostkę do Kolekcji")
	# autorka (18 grudnia): „Gdzie” bez przypisania = każde miejsce poza rozmową; zdjęcie: podpis z tyłu i data
	Data.story.curios.list = [{"id": "z1", "form": "zdjecie", "where": "", "title": "", "shows": "S.", "back": "Tył.", "date": "13.07.1589"}]
	ok(Cond._curio_pool("talk").is_empty() and Cond._curio_pool("toilet").size() == 1, "Ciekawostki: puste miejsce = wszędzie poza rozmową")
	# autorka (18 grudnia): omeny mgła, szron, pęknięcie, cisza, pośpiech (+ tłok, puste ławki); bez omenów z wersji 0.1
	var oids := []
	for o in Data.omens:
		oids.append(String(o.id))
	ok(oids.size() == 7 and oids.has("peknienie") and oids.has("zima") and not oids.has("uczta") and not oids.has("szostki") and not oids.has("hazard"), "Omeny: 7, z pęknięciem, bez mięsa i gier z wersji 0.1")
	var om0 := String(Game.run.omenId)
	Game.run.omenId = "pospiech"
	ok(String(Game.omen().get("id", "")) == ("" if Cond.life0() else "pospiech") and String(Game.view().get("omen", "?")) == String(Game.omen().get("id", "")), "Omen w widoku (bez nazwy), w samouczku żadnego")
	Game.run.omenId = om0
	var cz := Cond.curio_try("cold")
	var got: Array = Cond.curios().filter(func(x): return String(x.id) == "z1")
	ok(String(cz.get("id", "")) == "z1" and got.size() == 1 and String(got[0].text) == "Tył." and String(got[0].date) == "13.07.1589", "Ciekawostki: zdjęcie z podpisem i datą z tyłu")
	Data.story.curios = keep
	Data.v2.curios = keep_ch


## Radio (autorka wybrała 3. pomysł): zostaje po ciemności, szumi przed następną, czysty dźwięk chroni wagon,
## głosy w szumie, opowieść naukowcom wzmacnia radio.
func _radio(every: float) -> void:
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	Game.meta.loops = 3
	Game.start_run({"pet": "dog"})
	var r = Game.run
	r.turn = false
	r.phase = "travel"
	r.time = 2000.0
	var evs := []
	var rec := func(kind: String, info: Dictionary): evs.append([kind, info.duplicate()])
	Bus.v2_event.connect(rec)
	var stage := func(st: String) -> bool:
		for e in evs:
			if String(e[0]) == "radio" and String(e[1].get("stage", "")) == st:
				return true
		return false
	Data.v2.dark.every = 0.0
	ok(not Cond.radio_has() and Cond.radio_view().is_empty(), "Radio: na początku go nie ma")
	Cond.dark_start()
	_tick(3.0)
	var rl: Array = r.loot.filter(func(l): return bool(l.get("radio", false)))
	ok(rl.size() == 1 and stage.call("drop"), "Radio: po ciemności zostaje na podłodze")
	Cond._radio_drop()
	ok(r.loot.filter(func(l): return bool(l.get("radio", false))).size() == 1, "Radio: tylko jedno na podłodze")
	Game.click_loot(rl[0].id, 0, 0)
	ok(Cond.radio_has() and Cond.radio_lvl() == 1 and stage.call("found"), "Radio: gracz je podnosi")
	ok(r.loot.filter(func(l): return bool(l.get("radio", false))).is_empty(), "Radio: znika z podłogi")
	# szum przed ciemnością
	Cond._dark_store().darkWait = 100.0
	Data.v2.dark.every = 5000.0
	r.eventId = null
	Cond._tick_dark(1.0)
	Cond._tick_radio(1.0)
	ok(not Cond.radio_on(), "Radio: cicho, gdy do ciemności daleko")
	Cond._dark_store().darkWait = 20.0
	Cond._tick_radio(1.0)
	ok(Cond.radio_on() and stage.call("hiss") and not Cond.radio_tuned(), "Radio: szumi przed ciemnością")
	ok(bool(Cond.radio_view().get("on", false)), "Radio: widok pokazuje szum")
	# głos w szumie
	Data.v2.radio.voice = 1.0
	Cond._tick_radio(7.0)
	ok(String(Cond.radio_view().get("voice", "")) != "" and int(Game.meta.v2.radio.voices) == 1, "Radio: w szumie słychać głos")
	ok(Game.meta.v2.info.has("radioVoices"), "Radio: wpis w „Informacjach” o głosach")
	Cond._tick_radio(6.0)
	ok(String(Cond.radio_view().get("voice", "")) == "", "Radio: głos milknie")
	# strojenie i ochrona
	Cond.radio_tune(float(Cond._v().radioT))
	ok(Cond.radio_tuned() and float(Cond.radio_view().sig) > 0.99, "Radio: gałką łapie się czysty dźwięk")
	Data.v2.radio.protect = [1.0, 1.0, 1.0]
	Data.v2.dark.ally = 0.0
	Data.v2.dark.back = 0.0
	var w := Cond.wagon()
	var mine: int = r.passengers.filter(func(p): return int(p.get("wagon", 0)) == w).size()
	evs.clear()
	Cond.dark_start()
	ok(stage.call("safe") and not Cond.radio_on(), "Radio: przy czystym dźwięku wagon konduktora chroniony")
	_tick(3.0)
	var taken := []
	for e in evs:
		if String(e[0]) == "dark_take":
			taken = e[1].ids
	ok(not taken.is_empty() and Game.meta.v2.info.has("radio") and Game.meta.v2.info.has("radioTune"), "Radio: w innych wagonach ludzie znikają, wpisy w „Informacjach”")
	ok(r.passengers.filter(func(p): return int(p.get("wagon", 0)) == w).size() == mine, "Radio: w chronionym wagonie nikt nie znika")
	# bez strojenia: ochrony nie ma
	Cond._dark_store().darkWait = 10.0
	Cond._tick_radio(1.0)
	evs.clear()
	Cond.dark_start()
	ok(stage.call("miss"), "Radio: bez strojenia nic nie chroni")
	_tick(3.0)
	# opowieść naukowcom
	Game.meta.v2.allyOpen = true
	var sci: Dictionary = {}
	for p in r.passengers:
		if Cond.is_scientist(p):
			sci = p
			break
	if sci.is_empty():
		sci = Game.make_passenger("uczony")
		Cond.place(sci)
		r.passengers.append(sci)
	ok(not Cond.radio_tell_ok(sci), "Radio: obcemu naukowcowi się nie opowiada")
	Cond.allies().append({"pid": int(sci.id), "a": "", "b": "", "look": (sci.look as Dictionary).duplicate(true), "name": "", "bg": "black",
		"job": String(sci.job), "home": "", "age": 30})
	ok(Cond.radio_tell_ok(sci), "Radio: sojusznik-naukowiec może usłyszeć o głosach")
	var d := Cond.speak(sci.id)
	var has_opt := false
	for o in d.get("options", []):
		if String(o.id) == "radio_tell":
			has_opt = true
	ok(has_opt, "Radio: opcja „Opowiedz o głosach z radia”")
	var res := Cond.dialog_choose(sci.id, "radio_tell")
	ok(String(res.get("text", "")) != "" and Cond.radio_lvl() == 2, "Radio: naukowiec myśli i radio łapie czyściej")
	ok(not Cond.radio_tell_ok(sci), "Radio: każdemu naukowcowi tylko raz")
	# po śmierci radio zostaje
	Game.die("tribute")
	Game.start_run({"pet": "dog"})
	ok(Cond.radio_has() and Cond.radio_lvl() == 2 and not Cond.radio_on(), "Radio: zostaje po śmierci")
	Data.v2.radio.protect = [0.45, 0.6, 0.75]
	Data.v2.radio.voice = 0.4
	Data.v2.dark.ally = 0.2
	Data.v2.dark.back = 0.5
	Data.v2.dark.every = every
	Bus.v2_event.disconnect(rec)


## Myśli konduktora wybrane przez autorkę: raz na grę, w swojej chwili, po kolei.
func _thoughts() -> void:
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	Game.meta.v2.thought = {"t36": -1}
	Game.meta.loops = 3
	Game.start_run({"pet": "dog"})
	var r = Game.run
	r.turn = false
	r.phase = "travel"
	var said := []
	var rec := func(kind: String, info: Dictionary):
		if kind == "self_say":
			said.append(String(info.get("text", "")))
	Bus.v2_event.connect(rec)
	var txt := func(id: String) -> String:
		for t in Data.story.thoughts:
			if String(t.id) == id:
				return String(t.text)
		return ""
	r.time = 5.0
	Cond._tick_think(0.1)
	ok(said.has(txt.call("t3")), "Myśli: „Znowu ten pokój.” na starcie 3. życia")
	Cond._v().thinkT = 0.0
	Cond._ev("ally_no", {"pid": 1})
	Cond._ev("ally_no", {"pid": 2})
	Cond._ev("cycle", {"n": 2})
	Cond._ev("cycle", {"n": 3})
	Cond._ev("note", {"id": "kartka2"})
	Cond._ev("note", {"id": "kn_kier"})
	ok(Cond._v().thinkQ.size() == 3, "Myśli: raz na grę, w swojej chwili (%d w kolejce)" % Cond._v().thinkQ.size())
	Cond._tick_think(0.1)
	Cond._tick_think(1.0)
	ok(said.size() == 2 and said[1] == txt.call("t4"), "Myśli: jedna naraz, następna po chwili")
	for i in 3:
		Cond._tick_think(6.1)
	ok(said.has(txt.call("t19")) and said.has("Ktoś tu był przede mną. Co to za chora gra."), "Myśli: dzień 3. i kartka poprzedniego konduktora")
	Cond._ev("ally", {"pid": 1, "pw": true})
	Cond._ev("ally", {"pid": 2, "pw": true})
	Cond._ev("radio", {"stage": "hiss"})
	ok(Cond._v().thinkQ == [txt.call("t9"), txt.call("t10")], "Myśli: pierwszy sojusznik, potem hasła; szum dopiero za drugim razem")
	Cond._ev("radio", {"stage": "hiss"})
	ok(Cond._v().thinkQ.size() == 3, "Myśli: „Znowu ten szum.”")
	Cond._v().thinkQ = []
	Game.meta.loops = 2
	Cond._ev("throw", {"pid": 3, "guilty": true})
	Cond._ev("throw", {"pid": 4, "guilty": true})
	ok(Cond._v().thinkQ == [txt.call("t23")], "Myśli: pierwsze wyrzucenie; selekcja dopiero od 4. życia")
	Game.meta.loops = 3
	Cond._ev("throw", {"pid": 5, "guilty": false})
	Cond._ev("throw", {"pid": 6, "guilty": true})
	ok(Cond._v().thinkQ.size() == 2 and Cond._v().thinkQ[1] == txt.call("t37"), "Myśli: selekcja przy wyrzuceniu winnego od 4. życia")
	Game.meta.v2.thought.erase("t36")
	Cond._v().atSeen = {}
	Cond._tick_think(0.1)
	ok(Cond._v().thinkQ.has(txt.call("t36")), "Myśli: zdanie z początku gry")
	Bus.v2_event.disconnect(rec)

func _pacing() -> void:
	# przegląd początku gry (19 grudnia): odstęp między kartkami konduktorów
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	Game.start_run({"pet": "dog"})
	var r = Game.run
	r.time = 100.0
	ok(Cond.note_gap_ok(), "Kartki: pierwsza bez czekania")
	Cond._v().noteAt = 100.0
	r.time = 200.0
	ok(not Cond.note_gap_ok(), "Kartki: następna nie od razu")
	r.time = 100.0 + float(Cond._rule(["notesGap"], 150.0))
	ok(Cond.note_gap_ok(), "Kartki: następna po odstępie")


func _madman() -> void:
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	Game.meta.loops = 1
	Game.start_run({"pet": "dog"})
	var r = Game.run
	var find := func() -> Dictionary:
		for q in Game.run.passengers:
			if bool(q.get("madman", false)):
				return q
		return {}
	ok(Cond.madman_board(true).is_empty(), "Obłąkaniec: nie przed kartką „nie ma kierowcy”")
	Game.meta.v2.found["kn_kier"] = true
	# bez zdań nie wsiada (sprawdzane na pustej liście, więc też wtedy, gdy autorka wpisze swoje); dalej zdania
	# zastępcze, a na końcu wracają te z danych
	var keep_lines: Array = Data.story.get("madman", [])
	Data.story.madman = []
	ok(Cond.madman_board(true).is_empty(), "Obłąkaniec: bez zdań autorki nie wsiada")
	Data.story.madman = ["Test jeden.", "Test dwa.", "Test trzy."]
	Game.meta.loops = 0
	ok(Cond.madman_board(true).is_empty(), "Obłąkaniec: nie w 1. życiu")
	Game.meta.loops = 1
	var p: Dictionary = Cond.madman_board(true)
	var lines: Array = Data.story.madman
	ok(not p.is_empty() and String(p.look.gender) == "m" and bool(p.chat) and not bool(p.traitor) and not bool(p.liar), "Obłąkaniec: wsiada od 2. życia, mężczyzna, chce mówić, nie zdrajca ani kłamca")
	ok(not Cond.can_ally(p) and not Cond.people_ok(p) and not Cond._tr_ok(p), "Obłąkaniec: nie sojusznik, nie w puli, nie zdrajca")
	ok(Cond.madman_board(true).is_empty(), "Obłąkaniec: tylko jeden naraz")
	var out: Dictionary = Cond.speak(p.id)
	var out2: Dictionary = Cond.speak(p.id)
	ok(String(out.text) == "„%s”" % String(lines[0]) and String(out2.text) == String(out.text) and out.options.is_empty() and not bool(p.chat), "Obłąkaniec: pierwsza kwestia, jedna na przejazd, bez opcji")
	var id0 := int(p.id)
	var look0: Dictionary = (p.look as Dictionary).duplicate(true)
	r.stats.stations = int(p.madOff)
	Cond.madman_tick(false)
	ok(find.call().is_empty(), "Obłąkaniec: wysiada po kilku przystankach")
	p = Cond.madman_board(true)
	out = Cond.speak(p.id)
	ok(int(p.id) == id0 and p.look == look0 and String(out.text) == "„%s”" % String(lines[1]), "Obłąkaniec: ten sam człowiek, następna kwestia")
	Game.meta.v2.madmanSaid = lines.size()
	r.passengers.erase(p)
	p = Cond.madman_board(true)
	out = Cond.speak(p.id)
	ok(lines.has(String(out.text).trim_prefix("„").trim_suffix("”")), "Obłąkaniec: po wszystkich kwestiach losowa")
	Cond.people_gone(p)
	r.passengers.erase(p)
	ok(bool(Game.meta.v2.get("madmanGone", false)) and Cond.madman_board(true).is_empty(), "Obłąkaniec: oddany albo zabity już nie wraca")
	Data.story.madman = keep_lines

func _parts_10_11() -> void:
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	Game.meta.loops = 9
	Game.start_run({"pet": "dog"})
	var r = Game.run
	r.time = 400.0
	Cond.bar_talk_board()
	var w: Dictionary = {}
	for p in r.passengers:
		if bool(p.get("barTalk", false)):
			w = p
	ok(not w.is_empty() and String(w.look.gender) == "f", "Część 10: kobieta z baru wsiada w 10. życiu")
	Cond._bar_talk_choose(w, "bar_next")
	Cond._bar_talk_choose(w, "bar_next")
	var out := {"options": []}
	Cond._bar_talk_speak(w, out)
	ok(String(out.get("think", "")).begins_with("Co tu się, kurwa, dzieje") and String(out.text).begins_with("„Bardzo przepraszam") and String(out.options[0].label).begins_with("Proszę wybaczyć"), "Część 10: jej odpowiedź, myśl i przeprosiny")
	Cond._bar_talk_choose(w, "bar_next")
	ok(String(Game.meta.v2.barTalk) == "done" and bool(w.get("barDone", false)), "Część 10: rozmowa raz na grę")
	Game.meta.v2.lastStop = 13
	Game.meta.v2.lastDir = -1
	Game.start_run({"pet": "dog"})
	var n := int(Game.run.station)
	ok(Data.stop_no(n) == 13 and Data.route_dir(n) == -1 and Data.stop_no(n + 1) == 12, "Odrodzenie: pociąg rusza z przystanku, na którym konduktor zginął")
	# limit sojuszników naraz i „Pożegnaj się” w dzienniku (autorka: niepotrzebnego można wymienić)
	Game.meta.loops = 3
	Game.start_run({"pet": "dog"})
	Game.meta.v2.allyOpen = true
	Game.meta.v2.journalOpen = true
	Game.meta.v2.found["kn_pax"] = true
	var cand := []
	for x in Game.run.passengers:
		if not Cond.is_traveler(x) and not Cond.pax_special(x) and not bool(x.get("traitor", false)) and not bool(x.get("liar", false)) and x.get("stow") == null:
			x.empathy = true   # zgadza się zostać sojusznikiem (bez losowania)
			cand.append(x)
	var mx := int(Cond.ally_rule("max", 6))
	var errs := []
	for i in mx:
		Cond.pax_note_add(cand[i].id)
		errs.append(Cond.ally_add(cand[i].id))
	Cond.pax_note_add(cand[mx].id)
	ok(Cond.allies().size() == mx and not Cond.can_ally(cand[mx]), "Sojusznicy: najwyżej %d naraz (%d, %s)" % [mx, Cond.allies().size(), str(errs)])
	ok(Cond.ally_drop(cand[0].id) and Cond.allies().size() == mx - 1 and Cond.can_ally(cand[mx]), "Sojusznicy: „Pożegnaj się” zwalnia miejsce dla kogoś innego")
	# zdjęcie konduktora ze strzelbą: za obrazem od 7. życia, myśl autorki raz
	Game.meta.loops = 5
	Game.start_run({"pet": "dog"})
	Game.meta.v2.erase("oldPhoto")
	ok(not Cond.stash_look() and not Cond.old_photo(), "Zdjęcie konduktora: w 6. życiu jeszcze go nie ma")
	Game.meta.loops = 6
	Game.start_run({"pet": "dog"})
	Game.meta.v2.thought = {}
	Cond._v().thinkQ = []
	ok(Cond.stash_look() and Cond.old_photo() and Cond._v().thinkQ.size() == 1 and String(Cond._v().thinkQ[0]).begins_with("Ten facet ze strzelbą"), "Zdjęcie konduktora: w 7. życiu za obrazem, z myślą")
	ok(Cond.stash_look() and Cond._v().thinkQ.size() == 1, "Zdjęcie konduktora: myśl tylko raz, zdjęcie zostaje")
	# umiejętność „bez maszynki” (pomysł autorki): po skrawku, poza 75%; rozbiórka z inżynierem i naukowcem
	Game.meta.loops = 10
	Game.start_run({"pet": "dog"})
	Game.meta.v2.found.erase("scientist")
	Game.meta.upgrades.erase("k_bare")
	var has_bare := func() -> bool:
		for nd in Prog.nodes():
			if String(nd.id) == "k_bare":
				return true
		return false
	var fr0 := Cond.tree_frac()
	ok(not has_bare.call() and not Prog.unlocked("k_bare"), "Bez maszynki: niewidoczne przed skrawkiem")
	Game.meta.v2.found["scientist"] = true
	ok(has_bare.call(), "Bez maszynki: widoczne po skrawku")
	Game.meta.upgrades["k_bare"] = 1
	ok(is_equal_approx(Cond.tree_frac(), fr0), "Bez maszynki: nie liczy się do 75% drzewka")
	Cond.allies().clear()
	Cond.learned_jobs().erase("inzynier")
	ok(not Cond.device_can_apart(), "Rozbiórka: bez inżyniera i naukowca nie")
	var eng: Dictionary = Game.run.passengers[0]
	eng.job = "inzynier"
	Cond.allies().append({"pid": int(eng.id), "a": "", "b": "", "job": "inzynier"})
	ok(Cond.device_can_apart(), "Rozbiórka: z inżynierem-sojusznikiem w pociągu można")
	var got: Array = Cond.device_take_apart()
	var all_in := not got.is_empty()
	for g in got:
		all_in = all_in and (Cond.end_rule("apartParts", []) as Array).has(String(g.id)) and Cond._have_n(String(g.id)) >= 1.0
	ok(all_in and Cond.device_apart() and not Cond.device_can_apart() and Cond.device_take_apart().is_empty(), "Rozbiórka: działające części w ekwipunku, raz na życie (%s)" % str(got))
	Game.start_run({"pet": "dog"})
	ok(not Cond.device_apart(), "Rozbiórka: po przebudzeniu konduktor znów ma maszynkę")
	Game.meta.upgrades.erase("k_bare")
	Game.meta.v2.found.erase("scientist")
	# bez maszynki: przy pierwszym kasowaniu myśl „Tak to zrobiła.” (raz)
	Game.meta.loops = 10
	Game.start_run({"pet": "dog"})
	Game.meta.v2.found["scientist"] = true
	Game.meta.upgrades["k_bare"] = 1
	Game.meta.v2.thought = {}
	Cond._v().thinkQ = []
	Cond._v().deviceApart = true   # myśl dopiero po rozebraniu maszynki (kasowanie gołą ręką)
	var bp: Dictionary = Game.run.passengers[0]
	bp.ticket = true
	Ext.punch(int(bp.id), null, null)
	ok(Cond._v().thinkQ.has("Tak to zrobiła."), "Bez maszynki: konduktor rozumie, jak zabiła kobieta (%s)" % str(Cond._v().thinkQ))
	Game.meta.upgrades.erase("k_bare")
	Game.meta.v2.found.erase("scientist")
	# nagłe śmierci w wagonie (autorka): po pierwszym teście, z odstępem
	Game.meta.loops = 3
	Game.start_run({"pet": "dog"})
	Game.meta.v2.firstTestDone = true
	var n0: int = Game.run.passengers.size()
	var sdr: Dictionary = Data.v2.suddenDeath
	var ch0 = sdr.chance
	sdr.chance = 1.0
	Cond._v().erase("sdLast")
	var dead: Dictionary = Cond.sudden_death()
	ok(not dead.is_empty() and Game.run.passengers.size() == n0 - 1 and not Game.run.passengers.has(dead), "Nagła śmierć: pasażer umiera w wagonie")
	ok(Cond.sudden_death().is_empty(), "Nagła śmierć: odstęp między śmierciami")
	# listy autorki (SWIATY.md): wygląd świata przy każdej wizycie, obcy język w rozmowach w tle
	var lk1 := Cond.world_look("safe")
	var lk2 := Cond.world_look("black")
	ok(Data.v2.worlds.colors.has(lk1.colors) and Data.v2.worlds.sky.has(lk1.sky) and (lk1.doors as Array).size() >= 2 and not bool(lk1.black) and bool(lk2.black), "Światy: losowanie z list autorki, drzwi na peronie, czarny przystanek")
	var ft := Cond.foreign_text("Dzień dobry, panie.")
	ok(ft != "Dzień dobry, panie." and ft.length() == "Dzień dobry, panie.".length() and ft.ends_with(".") and ft == Cond.foreign_text("Dzień dobry, panie."), "Światy: rozmowa w obcym języku")
	sdr.chance = ch0
	# część 11: konduktor mówi do demona na głos (w cudzysłowie, nie jako myśl)
	Game.meta.loops = 10
	Game.start_run({"pet": "dog"})
	Game.meta.v2.thought = {}
	Cond._v().thinkQ = []
	Cond.think("t42")
	Cond.think("t43")
	var q: Array = Cond._v().thinkQ
	ok(q.size() == 2 and String(q[0]) == "„Czemu mnie nie zatrzymujesz?”" and String(q[1]).begins_with("„Zawsze są"), "Część 11: na głos do demona")
	Game.meta.loops = 0
	Game.start_run({"pet": "dog"})
	ok(int(Game.run.get("stopOff", 0)) == 0, "Pierwsze życie: bez przesunięcia")

