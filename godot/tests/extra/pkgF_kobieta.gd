extends RefCounted
## Pakiet F: kobieta z pierwszego testu (SCHEMATY.md pkt 8, odpowiedzi autorki z 17 grudnia).
## Myśli t1, t21 i t44 w samouczku, zmarły zawsze mężczyzną, kobieta nie wraca do puli, po śmierci pasażera
## bez opisu, pytanie innych o zmarłego (szept) tylko z tekstami autorki i od 2. życia.


func run(t) -> void:
	var keep_on = Data.v2.life0.get("on")
	_life0(t)
	_dead_man(t)
	_whisper(t)
	Data.v2.life0.on = keep_on


## Samouczek: pierwszy test, myśli po daninie i po śmierci pasażera, kobieta znika z puli, świadkowie.
func _life0(t) -> void:
	var evs := []
	var rec := func(kind: String, info: Dictionary): evs.append([kind, String(info.get("text", ""))])
	Bus.v2_event.connect(rec)
	Data.v2.life0.on = true
	Game.meta = Game.new_meta()
	Game.start_run({})
	var r = Game.run
	t.ok(Cond.life0(), "F: samouczek (życie 0)")
	# od razu do daniny (kroki ducha sprawdza _life0 w v2_selftest)
	var l: Dictionary = Cond._l0()
	l.ghost = false
	Cond._l0_step("demon0")
	t._tick(4.0)
	t.ok(r.phase == "demon" and Cond.first_test(), "F: danina na ślepo w samouczku")
	Game.demon_act("continue")
	Game.demon_act("roll")
	Game.demon_act("continue")
	var ids := []
	for p in r.passengers.slice(0, int(r.demon.need)):
		ids.append(int(p.id))
	Game.demon_act("pay", {"ids": ids, "meat": 0, "bound": 0})
	Game.demon_act("continue")
	t.ok(r.phase == "travel" and String(Cond._l0().step) == "ride", "F: odjazd 5 → 4")
	for s in ["ride", "ride2", "ride3", "woman", "ft44", "think3", "out"]:
		t.ok(Cond.L0_ORDER.find(s) > Cond.L0_ORDER.find("win"), "F: krok samouczka %s w kolejności kroków (okno dalej widać)" % s)
	t._tick(2.0)
	t.ok(_said(evs, "Oddałem człowieka") and not _said(evs, "Czego on") and Cond.l0_reached("win"), "F: myśl t1 po daninie, w samouczku")
	t._tick(4.0)
	t.ok(_said(evs, "Czego on ode mnie chce") and String(Cond._ft().get("stage", "")) == "given", "F: myśl t21 po t1, kobieta jeszcze nie pyta")
	t._tick(6.0)
	var ft := Cond._ft()
	var w := Cond._passenger(int(ft.get("woman", 0)))
	var dy := Cond._passenger(int(ft.get("dying", 0)))
	t.ok(String(ft.get("stage", "")) == "ask" and not w.is_empty() and not dy.is_empty(), "F: kobieta pyta o lekarza po myślach")
	if w.is_empty() or dy.is_empty():
		Bus.v2_event.disconnect(rec)
		return
	t.ok(not Cond._fem(dy) and String(dy.name) == Game.make_name("m", int(dy.get("no", 0))), "F: umierający to mężczyzna")
	var P: Dictionary = Game.meta.v2.people
	var wkey := str(int(w.id))
	t.ok(not P.p.has(wkey) and P.gone.has(wkey), "F: kobiety z testu nie ma w puli ludzi (już nie wraca)")
	var dkey := str(int(dy.id))
	var dbs := int(dy.get("boardS", -999))
	var dname := String(dy.name)
	for opt in ["ft_remember", "ft_lead", "ft_kneel"]:
		Cond.speak(w.id)
		Cond.dialog_choose(w.id, opt)
	t.ok(String(ft.stage) == "done" and Cond.speak(w.id).is_empty(), "F: po śmierci pasażera kobieta bez rozmowy (bez opisu, bez pustego okna)")
	var dead = Game.meta.v2.get("ftDead", {})
	t.ok(typeof(dead) == TYPE_DICTIONARY and String(dead.get("name", "")) == dname, "F: gra pamięta zmarłego")
	var wit: Dictionary = Game.meta.v2.get("ftWit", {})
	var wit_ok: bool = not wit.has(wkey) and not wit.has(dkey) and int(w.get("boardS", -1)) == dbs
	for k in wit.keys():
		var q := Cond._passenger(int(k))
		if q.is_empty() or int(q.get("boardS", -1000)) != dbs:
			wit_ok = false
	var same := 0
	for q in r.passengers:
		if int(q.id) != int(w.id) and int(q.get("boardS", -1000)) == dbs:
			same += 1
	t.ok(wit_ok and wit.size() == same, "F: świadkowie to ci, którzy wsiadali ze zmarłym na tym samym peronie (%d); kobieta też tam wsiadała" % wit.size())
	t._tick(0.2)
	t.ok(not _said(evs, "Patrzyła na mnie") and String(Cond._l0().step) == "ft44" and Cond.l0_reached("win"), "F: t44 nie od razu po śmierci")
	t._tick(4.0)
	t.ok(_said(evs, "Patrzyła na mnie, nie na niego") and int(Game.meta.v2.thought.get("t44", 0)) == -1, "F: myśl t44 w samouczku, zapisana jako pokazana")
	t.ok(not _said(evs, "Muszę stąd uciec") and not r.over, "F: myśl o ucieczce dopiero po t44, pociąg czeka")
	t._tick(40.0)
	t.ok(_said(evs, "Muszę stąd uciec") and r.over and bool(Game.meta.v2.get("life0Done", false)), "F: potem myśl o ucieczce i koniec samouczka")
	t.ok(_count(evs, "Patrzyła na mnie") == 1 and _count(evs, "Oddałem człowieka") == 1 and _count(evs, "Czego on ode mnie chce") == 1, "F: każda myśl raz")
	t.ok(not _said(evs, "Nie zdążyłem"), "F: bez myśli t2 (powtarza „Nie zdążyłeś…”)")
	Bus.v2_event.disconnect(rec)
	# 1. życie: kobieta nie wsiada
	Game.start_run({})
	var back := false
	for q in Game.run.passengers:
		if int(q.id) == int(w.id):
			back = true
	t.ok(not back and not Cond.life0(), "F: w 1. życiu kobiety z testu nie ma")


## Gdy w wagonie nie ma mężczyzn, umierający i tak jest mężczyzną (płeć i numer jak u kobiety).
func _dead_man(t) -> void:
	Data.v2.life0.on = false
	t._fresh()
	var r = Game.run
	var v = Cond._v()
	Cond.set_wagon(0)
	for p in r.passengers:
		p.wagon = 0
		p.look.gender = "f"
		p.name = Game.make_name("f", int(p.get("no", 0)))
	v.ft = {"stage": "given", "arr": 1, "doc": {"name": "", "look": {}, "f": false}, "woman": 0, "dying": 0}
	Cond._ft_ask()
	var dy := Cond._passenger(int(v.ft.get("dying", 0)))
	var w := Cond._passenger(int(v.ft.get("woman", 0)))
	t.ok(String(v.ft.stage) == "ask" and not dy.is_empty() and not Cond._fem(dy) and String(dy.name) == Game.make_name("m", int(dy.get("no", 0))), "F: bez mężczyzn w wagonie umierający i tak jest mężczyzną")
	t.ok(not w.is_empty() and Cond._fem(w) and not Game.meta.v2.people.p.has(str(int(w.id))), "F: kobieta z testu poza pulą także poza samouczkiem")


## Pytanie innych o zmarłego (pkt 5): przycisk tylko z tekstami autorki, od 2. życia; świadek szepcze, inni nie wiedzą.
func _whisper(t) -> void:
	Data.v2.life0.on = false
	var ft: Dictionary = Data.story.firstTest
	var keep := {}
	for k in ["whoAsk", "whisper", "whisperNo", "whisperThink"]:
		keep[k] = ft.get(k)
	var R: Dictionary = Data.v2.firstTest
	var keep_ch = R.get("witChance")
	t._fresh()
	var r = Game.run
	var v = Cond._v()
	var pool := []
	for p in r.passengers:
		if not Cond.pax_special(p) and not Cond.is_traveler(p) and not p.has("impost") and p.need == null:
			pool.append(p)
	var a: Dictionary = pool[0]
	var b: Dictionary = pool[1]
	var c: Dictionary = pool[2]
	var d: Dictionary = pool[3]
	var e: Dictionary = pool[4]
	var f: Dictionary = pool[5]
	for p in r.passengers:
		p.chat = false
		p.curioDone = true
	for p in [a, b, f]:
		p.wagon = Cond.wagon()
		p.chat = true
	Game.meta.loops = 1
	Game.meta.v2.ftDead = {"name": "Pasażer nr 1"}
	Game.meta.v2.ftWit = {str(int(a.id)): true, str(int(c.id)): true, str(int(d.id)): true}
	ft.whoAsk = ""
	ft.whisper = []
	ft.whisperNo = []
	ft.whisperThink = ""
	t.ok(_label(Cond.speak(a.id), "ft_who") == "", "F: bez tekstów autorki nie ma pytania o zmarłego")
	ft.whoAsk = "TEST_KTO"
	ft.whisper = ["TEST_SZEPT", "TEST_SZEPT2"]
	Game.meta.v2.erase("ftClue")
	ft.whisperNo = ["TEST_NIE"]
	ft.whisperThink = "TEST_MYSL"
	Game.meta.loops = 0
	t.ok(_label(Cond.speak(a.id), "ft_who") == "", "F: w 1. życiu tylko nieufność, bez pytania o zmarłego")
	Game.meta.loops = 1
	var sa := Cond.speak(a.id)
	var opts: Array = sa.get("options", [])
	t.ok(_label(sa, "ft_who") == "TEST_KTO" and String(opts[opts.size() - 1].get("label", "")) == "Innym razem", "F: od 2. życia przycisk z napisem autorki, przed „Innym razem”")
	var ra := Cond.dialog_choose(a.id, "ft_who")
	t.ok(String(ra.get("text", "")) == "TEST_SZEPT" and not bool(ra.get("close", true)) and (v.thinkQ as Array).count("TEST_MYSL") == 1, "F: świadek mówi szept, potem raz myśl")
	t.ok(_label(Cond.speak(a.id), "ft_who") == "" and not bool(a.chat), "F: tego samego nie pyta drugi raz")
	var rb := Cond.dialog_choose(b.id, "ft_who")
	t.ok(String(rb.get("text", "")) == "TEST_NIE", "F: ktoś inny odpowiada zdaniem z whisperNo")
	t.ok(_label(Cond.speak(f.id), "ft_who") == "", "F: najwyżej firstTest.askMax pytań na życie w zwykłych rozmowach")
	# raz na życie świadek z puli wsiada do wagonu konduktora z „!”
	r.passengers.erase(c)
	r.passengers.erase(d)
	for p in r.passengers:
		p.chat = false
	R.witChance = 1.0
	r.phase = "stop"
	Cond._ft_arrive()
	var cw := Cond._passenger(int(c.id))
	var dw := Cond._passenger(int(d.id))
	var wb: Dictionary = cw if not cw.is_empty() else dw
	t.ok(not wb.is_empty() and int(wb.wagon) == Cond.wagon() and Cond.pax_visible(wb) and bool(wb.get("chat", false)) and bool(wb.get("ticket", false)), "F: świadek wsiada do wagonu konduktora z „!” (i biletem do skasowania)")
	if not wb.is_empty():
		t.ok(_label(Cond.speak(wb.id), "ft_who") == "TEST_KTO", "F: świadek, który wsiadł, ma przycisk mimo limitu pytań")
		t.ok(String(Cond.dialog_choose(wb.id, "ft_who").get("text", "")) == "TEST_SZEPT2" and (v.thinkQ as Array).count("TEST_MYSL") == 1, "F: kolejny szept bez drugiej myśli")
		wb.chat = false
	Cond._ft_arrive()
	t.ok(Cond._passenger(int(c.id)).is_empty() or Cond._passenger(int(d.id)).is_empty(), "F: drugi świadek nie wsiada w tym samym życiu")
	# kto wrócił z ciemności, nie pamięta peronu
	Game.meta.v2.ftWit[str(int(e.id))] = true
	Cond._dark_forget(e)
	t.ok(not Cond.ft_witness(e), "F: kto wrócił z ciemności, już nie jest świadkiem")
	# nikt, kto coś wie, nie został: konduktor już nie pyta
	Game.meta.v2.ftWit = {str(int(a.id)): true}
	v.ftAsk = 0
	t.ok(_label(Cond.speak(f.id), "ft_who") == "", "F: gdy nie żyje nikt, kto coś wie, przycisku nie ma")
	for k in keep.keys():
		ft[k] = keep[k]
	R.witChance = keep_ch


func _said(evs: Array, part: String) -> bool:
	return _count(evs, part) > 0


func _count(evs: Array, part: String) -> int:
	var n := 0
	for e in evs:
		if String(e[0]) == "self_say" and String(e[1]).contains(part):
			n += 1
	return n


func _label(sp: Dictionary, id: String) -> String:
	for o in sp.get("options", []):
		if String(o.get("id", "")) == id:
			return String(o.get("label", ""))
	return ""
