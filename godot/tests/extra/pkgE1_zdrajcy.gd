extends RefCounted
## Pakiet E1 (zdrajcy i sojusznicy): zwierzę nie znika przez zdrajcę, bez znaku nad zdrajcą (rysunek, sprawdza wycieczka),
## część 10 (smutny konduktor nie słyszy zwierzaka, zdrajca zabija losowego sojusznika), sojusznicy to stali pasażerowie,
## miejsce na zdanie zaufania (story_v2 allies.yes / yesF).


func run(t) -> void:
	_pet_safe(t)
	_bar_sad(t)
	_bar_kill(t)
	_ally_regular(t)
	_ally_yes(t)


## Życie o numerze loops + 1, bez samouczka, pociąg już po zawróceniu (jak t._fresh).
func _life(loops: int) -> void:
	Game.meta = Game.new_meta()
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	Game.meta.loops = loops
	Game.start_run({"pet": "dog"})
	Game.run.turn = false
	Game.run.phase = "travel"


func _open_allies() -> void:
	Game.meta.v2.allyOpen = true
	Game.meta.v2.journalOpen = true
	Game.meta.v2.found["kn_pax"] = true


## Zwykli pasażerowie, którzy mogą zostać sojusznikami (gender: "m", "f" albo "" = każdy).
func _cands(gender: String = "") -> Array:
	var out := []
	for x in Game.run.passengers:
		if Cond.is_traveler(x) or Cond.pax_special(x) or bool(x.get("traitor", false)) or bool(x.get("liar", false)) or x.get("stow") != null:
			continue
		if not Cond.ally_of(x.id).is_empty():
			continue
		if gender != "" and String(x.get("look", {}).get("gender", "m")) != gender:
			continue
		out.append(x)
	return out


## Zgadza się (empatia bez losowania), wpis w dzienniku, przycisk „Sojusznik”.
func _make_ally(p: Dictionary) -> bool:
	p.empathy = true
	Cond.pax_note_add(p.id)
	return Cond.ally_add(p.id) == ""


## Autorka (11 grudnia): „to zawsze jest to samo zwierzę, nie umiera i zawsze jest z graczem”.
func _pet_safe(t) -> void:
	_life(2)
	var r = Game.run
	t.ok(float(Data.v2.traitors.attack.get("pet", -1.0)) == 0.0, "E1: w danych zdrajca nie zabija zwierzaka (traitors.attack.pet = 0)")
	var tr: Dictionary = Game.make_passenger("")
	tr.traitor = true
	r.v2.trAttacks = 10
	var seen := {}
	for i in 400:
		r.v2.energy = 50
		seen[Cond.traitor_attack(tr)] = true
	t.ok(not seen.has("pet") and r.pet != null and String(r.get("petLost", "")) == "" and not r.v2.has("petKilled"),
		"E1: zwierzę nigdy nie znika przez zdrajcę (ataki: %s)" % str(seen.keys()))


## Część 10 (autorka, 9 grudnia): kobieta z baru go nie pamięta, smutny nie słyszy zwierzaka.
func _bar_sad(t) -> void:
	_life(9)
	var r = Game.run
	r.time = 400.0
	Cond.bar_talk_board()
	var w: Dictionary = {}
	for p in r.passengers:
		if bool(p.get("barTalk", false)):
			w = p
	t.ok(not w.is_empty() and not Cond.bar_sad(), "E1: kobieta z baru wsiada, konduktor jeszcze nie jest smutny")
	if w.is_empty():
		return
	for i in 3:
		Cond._bar_talk_choose(w, "bar_next")
	t.ok(bool(w.get("barDone", false)) and Cond.bar_sad() and bool(r.v2.get("barSad", false)), "E1: po rozmowie z kobietą z baru konduktor jest smutny")
	# zdrajca w wagonie konduktora, pies z czujnością na 4. poziomie
	r.pet.sk.watch = 4
	for p in r.passengers:
		p.traitor = false
	var tr: Dictionary = {}
	for p in r.passengers:
		if int(p.get("wagon", 0)) == Cond.wagon() and not Cond.pax_special(p) and not bool(p.get("barTalk", false)) and not Cond.is_traveler(p):
			tr = p
			break
	tr.traitor = true
	# warczenie w rozmowie
	var react := func() -> int:
		var n := 0
		var st0 := int(r.stats.stations)
		for leg in 60:
			r.stats.stations = st0 + leg + 1
			if Cond.pet_react(tr):
				n += 1
		r.stats.stations = st0
		return n
	var sad_n: int = react.call()
	r.v2.barSad = false
	var ok_n: int = react.call()
	r.v2.barSad = true
	t.ok(sad_n == 0 and ok_n > 0, "E1: smutny nie słyszy warczenia w rozmowie (smutny %d, bez smutku %d z 60)" % [sad_n, ok_n])
	# węszenie przy kimś, kto wygląda jak sojusznik
	var sn_sad := Cond.pet_sniff()
	r.v2.barSad = false
	var sn_ok := Cond.pet_sniff()
	r.v2.barSad = true
	t.ok(sn_sad == 0.0 and sn_ok > 0.0, "E1: smutny: zwierzę nie zdradza podszywającego się (%.2f, bez smutku %.2f)" % [sn_sad, sn_ok])
	# ostrzeżenie przed atakiem (4. poziom czujności)
	r.x.timers.traitor = 5.0
	r.x.erase("trNext")
	Cond._tick_pet_warn()
	var warn_sad: bool = r.x.has("trNext")
	r.v2.barSad = false
	Cond._tick_pet_warn()
	var warn_ok: bool = r.x.has("trNext")
	r.x.erase("trNext")
	r.v2.barSad = true
	t.ok(not warn_sad and warn_ok, "E1: smutny: zwierzę nie ostrzega przed atakiem zdrajcy")
	# znak spięcia nad głowami (to, co wyczuwa zwierzę)
	var marks := func() -> int:
		var n := 0
		var st0 := int(r.stats.stations)
		for leg in 40:
			r.stats.stations = st0 + leg
			var e := {}
			Cond.decorate_view_pax(e, tr)
			if int(e.get("stress", 0)) > 0:
				n += 1
		r.stats.stations = st0
		return n
	var m_sad: int = marks.call()
	r.v2.barSad = false
	var m_ok: int = marks.call()
	r.v2.barSad = true
	t.ok(m_sad == 0 and m_ok > 0, "E1: smutny: bez znaku spięcia nad głowami (smutny %d, bez smutku %d z 40)" % [m_sad, m_ok])
	# zwierzę jeży się i udaremnia atak, ale nie wtedy, gdy konduktor jest smutny (tu bez sojuszników: zwykły atak)
	Game.S.vigil = 4.0
	var logs := []
	var on_log := func(text, _k): logs.append(String(text))
	Bus.log_msg.connect(on_log)
	r.v2.barSad = false
	var a0 := int(r.v2.get("trAttacks", 0))
	Ext._traitor_act()
	var bristled: bool = int(r.v2.get("trAttacks", 0)) == a0 and logs.any(func(s): return String(s).contains("jeży się"))
	logs.clear()
	r.v2.barSad = true
	Ext._traitor_act()
	Bus.log_msg.disconnect(on_log)
	t.ok(bristled and int(r.v2.get("trAttacks", 0)) == a0 + 1 and not logs.any(func(s): return String(s).contains("jeży się")),
		"E1: smutny: zwierzę nie jeży się i nie udaremnia ataku")
	Game.calc()
	t.ok(r.pet != null and Cond.bar_sad(), "E1: bez sojusznika w pociągu smutek trwa, zwierzę zostaje")
	Game.meta.loops = 10
	Game.start_run({"pet": "dog"})
	t.ok(not Cond.bar_sad(), "E1: smutek kończy się wraz z życiem")


## Część 10: „zdrajca zabija losowego sojusznika” (raz na grę, jak nagła śmierć w wagonie).
func _bar_kill(t) -> void:
	_life(9)
	var r = Game.run
	_open_allies()
	Game.meta.v2.coldKnown = true
	var c := _cands()
	if c.size() < 4:
		t.ok(false, "E1: za mało pasażerów do testu zabójstwa")
		return
	var al: Dictionary = c[0]
	var al2: Dictionary = c[2]
	t.ok(_make_ally(al), "E1: sojusznik jedzie pociągiem")
	for p in r.passengers:
		p.traitor = false
	var tr: Dictionary = c[1]
	tr.traitor = true
	# pierwszy, cichy zdrajca (kradnie sekundy bez śladu): zabójstwo i tak ma pierwszeństwo
	tr.trWhy = "first"
	tr.trKind = "steal"
	r.v2.energy = 50
	t.ok(Cond.traitor_attack(tr) != "ally" and not Cond._passenger(al.id).is_empty(), "E1: bez smutku zdrajca nie zabija sojusznika")
	r.v2.barSad = true
	r.passengers.erase(al)
	r.v2.energy = 50
	t.ok(Cond.traitor_attack(tr) != "ally" and Cond.bar_sad() and not Cond.ally_of(al.id).is_empty(), "E1: smutny, ale sojusznik nie jedzie: zwykły atak, smutek trwa")
	r.passengers.append(al)
	var key := str(int(al.id))
	var logs := []
	var evs := []
	var on_log := func(text, _k): logs.append(String(text))
	var on_ev := func(kind: String, info: Dictionary):
		if kind == "sudden_death":
			evs.append(info.duplicate())
	Bus.log_msg.connect(on_log)
	Bus.v2_event.connect(on_ev)
	r.v2.energy = 50
	# ślad w pasku („… był przy twoich rzeczach.”) na pewno, gdyby zdrajca nie był cichy (przywrócone niżej)
	var keep_clue = Data.v2.traitors.get("clue", 0.3)
	Data.v2.traitors.clue = 1.0
	var kind := Cond.traitor_attack(tr)
	Data.v2.traitors.clue = keep_clue
	Bus.log_msg.disconnect(on_log)
	Bus.v2_event.disconnect(on_ev)
	var P: Dictionary = Game.meta.v2.people
	var died := "Zmarła w wagonie." if String(al.look.gender) == "f" else "Zmarł w wagonie."
	var facts: Array = (Cond._v().paxLog.get(key, {}) as Dictionary).get("facts", [])
	t.ok(kind == "ally" and Cond._passenger(al.id).is_empty() and Cond.ally_of(al.id).is_empty() and P.gone.has(key) and not P.p.has(key),
		"E1: smutny konduktor: zdrajca zabija sojusznika z pociągu, ta osoba nie wraca")
	t.ok(facts.has(died) and logs.has("%s umiera w wagonie." % String(al.name)), "E1: wpis w dzienniku i istniejące zdanie o śmierci w wagonie %s" % str(facts))
	t.ok(evs.size() == 1 and bool(evs[0].get("cold", false)) and Cond.cold_hide() and Cond.bodies().size() == 1, "E1: ciało sojusznika można schować w chłodni")
	t.ok(bool(Game.meta.v2.get("barKill", false)) and not Cond.bar_sad() and Cond.energy() == 50, "E1: po zabójstwie smutek mija; cichy pierwszy zdrajca nie zabrał sekund")
	var TS: Dictionary = Data.story.get("traitors", {})
	var clues := [String(TS.get("clue", "")).replace("{name}", String(tr.name)), String(TS.get("clueF", "")).replace("{name}", String(tr.name))]
	t.ok(not bool(tr.get("traitorHint", false)) and not logs.has(clues[0]) and not logs.has(clues[1]),
		"E1: cichy pierwszy zdrajca po zabójstwie nie zostawia śladu w pasku %s" % str(logs))
	_make_ally(al2)
	r.v2.barSad = true
	r.v2.energy = 50
	t.ok(Cond.traitor_attack(tr) != "ally" and not Cond._passenger(al2.id).is_empty(), "E1: zdrajca zabija sojusznika tylko raz na grę")
	Game.meta.v2.erase("barKill")
	tr.traitor = false
	al2.traitor = true
	r.v2.energy = 50
	t.ok(Cond.traitor_attack(al2) != "ally" and not Cond._passenger(al2.id).is_empty(), "E1: sojusznik, który jest zdrajcą, nie zabija sam siebie")
	t.ok(r.pet != null, "E1: zwierzę zostaje z konduktorem")


## Autorka (9 grudnia): „sojusznicy to ci, którzy się powtarzają” (stali pasażerowie w puli ludzi).
func _ally_regular(t) -> void:
	_life(3)
	_open_allies()
	var P: Dictionary = Cond._people()
	var p: Dictionary = {}
	var q: Dictionary = {}
	for x in _cands():
		var rec: Dictionary = P.p.get(str(int(x.id)), {})
		if rec.is_empty():
			continue
		if p.is_empty() and not bool(rec.get("reg", false)):
			p = x
		elif q.is_empty() and bool(rec.get("reg", false)):
			q = x
	t.ok(not p.is_empty(), "E1: jest pasażer spoza stałych")
	if p.is_empty():
		return
	var key := str(int(p.id))
	var regs0 := int(P.regs)
	t.ok(_make_ally(p), "E1: pasażer spoza stałych zostaje sojusznikiem")
	t.ok(bool(P.p[key].get("reg", false)) and bool(p.get("reg", false)) and int(P.regs) == regs0 + 1, "E1: sojusznik zostaje stałym pasażerem (wsiada też w kolejnych życiach)")
	Cond.people_sync()
	t.ok(bool(P.p[key].get("reg", false)), "E1: po zapisie puli dalej stały")
	if not q.is_empty():
		var regs1 := int(P.regs)
		_make_ally(q)
		t.ok(not Cond.ally_of(q.id).is_empty() and int(P.regs) == regs1, "E1: stały pasażer jako sojusznik nie zmienia liczby stałych")
	Cond.world_store()
	Game.meta.loops = int(Game.meta.loops) + 1
	Game.start_run({"pet": "dog"})
	P = Cond._people()
	t.ok(bool((P.p.get(key, {}) as Dictionary).get("reg", false)) and not Cond.ally_of(int(p.id)).is_empty(), "E1: w następnym życiu sojusznik dalej stały, karta w dzienniku zostaje")


## Autorka (24 grudnia): moment zaufania. Puste listy = jak dotąd; zdanie (tymczasowe w teście) mówi ten pasażer.
func _ally_yes(t) -> void:
	var A: Dictionary = Data.story.allies
	var keep_m = A.get("yes", null)
	var keep_f = A.get("yesF", null)
	t.ok(typeof(keep_m) == TYPE_ARRAY and typeof(keep_f) == TYPE_ARRAY, "E1: miejsce na zdania autorki (allies.yes i yesF)")
	_life(3)
	_open_allies()
	var men := _cands("m")
	var women := _cands("f")
	if men.size() < 2 or women.size() < 2:
		t.ok(false, "E1: za mało pasażerów do testu zdania zaufania")
		return
	var got := []
	var on_ev := func(kind: String, info: Dictionary):
		if kind == "ally":
			got.append(info.duplicate())
	Bus.v2_event.connect(on_ev)
	A.yes = []
	A.yesF = []
	_make_ally(men[0])
	t.ok(got.size() == 1 and String(got[0].get("say", "x")) == "" and Cond.talk_now().is_empty(), "E1: bez zdań autorki sojusznik zgadza się bez słowa (jak dotąd)")
	A.yes = ["Zdanie testowe M."]
	A.yesF = ["Zdanie testowe K."]
	Game.meta.v2.thought = {}
	Cond._v().thinkQ = []
	Cond._v().thinkT = 0.0
	got.clear()
	_make_ally(men[1])
	var tn := Cond.talk_now()
	t.ok(got.size() == 1 and String(got[0].get("say", "")) == "Zdanie testowe M." and String(got[0].get("who", "")) == Cond.speaker(men[1])
		and int(tn.get("pid", -1)) == int(men[1].id) and String(tn.get("text", "")) == "Zdanie testowe M.", "E1: zdanie zaufania mówi ten pasażer (forma męska)")
	# myśl konduktora (np. „Ktoś mi zaufał…”) czeka, aż zdanie zniknie z paska
	var q0: int = (Cond._v().thinkQ as Array).size()
	var said := []
	var on_say := func(kind: String, info: Dictionary):
		if kind == "self_say":
			said.append(String(info.get("text", "")))
	Bus.v2_event.connect(on_say)
	Cond._tick_think(0.1)
	var held := said.is_empty()
	Cond.talk_leave()
	Cond._tick_think(0.1)
	Bus.v2_event.disconnect(on_say)
	t.ok(q0 >= 1 and held and said.size() == 1, "E1: myśl konduktora po zdaniu sojusznika, nie zamiast niego %s" % str(said))
	got.clear()
	_make_ally(women[0])
	t.ok(got.size() == 1 and String(got[0].get("say", "")) == "Zdanie testowe K.", "E1: zdanie zaufania w formie żeńskiej")
	A.yesF = []
	got.clear()
	_make_ally(women[1])
	t.ok(got.size() == 1 and String(got[0].get("say", "x")) == "", "E1: pusta lista dla płci osoby = bez słowa")
	Bus.v2_event.disconnect(on_ev)
	for kv in [["yes", keep_m], ["yesF", keep_f]]:
		if kv[1] == null:
			A.erase(kv[0])
		else:
			A[kv[0]] = kv[1]
