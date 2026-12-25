extends RefCounted
## Pakiet E2: kasowanie bez maszynki (myśl t46 i znak nad głową dopiero po rozebraniu), tabletki z kofeiną
## bez sojusznika (laboratorium otwarte przez przepis z kartki kn_sen), bez opisów gestów w minigrach
## przy stole demona i w incydentach w wagonie.


func run(t) -> void:
	_bare_hands(t)
	_lab_no_ally(t)
	_no_gestures(t)


## Autorka (17 grudnia): t46 „Tak to zrobiła.” przy pierwszym kasowaniu gołą ręką, czyli po rozebraniu maszynki.
func _bare_hands(t) -> void:
	t._fresh()
	Game.meta.loops = 10
	Game.start_run({"pet": "dog"})
	Game.meta.v2.found["scientist"] = true
	Game.meta.upgrades["k_bare"] = 1
	Game.meta.v2.thought = {}
	var v: Dictionary = Cond._v()
	v.thinkQ = []
	var p0: Dictionary = Game.run.passengers[0]
	var p1: Dictionary = Game.run.passengers[1]
	# umiejętność kupiona, maszynka jeszcze na nadgarstku: bez myśli, nad głową kasownik z diodą
	v.punching = [{"pid": p0.id, "t": 1.0, "dur": 2.0}]
	var pun: Array = Cond.view_v2().punching
	t.ok(Cond.bare_hands() and not Cond.device_apart() and pun.size() == 1 and String(pun[0].led) in ["green", "yellow", "red"],
		"E2: z maszynką nad głową kasownik z diodą (%s)" % str(pun))
	v.punching = []
	p0.ticket = true
	Ext.punch(int(p0.id), null, null)
	t.ok(not v.thinkQ.has("Tak to zrobiła.") and int(Game.meta.v2.thought.get("t46", 0)) == 0,
		"E2: po kupnie umiejętności, z maszynką na nadgarstku, bez myśli „Tak to zrobiła.” (%s)" % str(v.thinkQ))
	# po rozebraniu maszynki: pierwsze kasowanie gołą ręką daje myśl (raz), nad głową sam pasek
	v.deviceApart = true
	v.punching = [{"pid": p1.id, "t": 1.0, "dur": 2.0}]
	pun = Cond.view_v2().punching
	t.ok(pun.size() == 1 and String(pun[0].led) == "" and float(pun[0].frac) > 0.4,
		"E2: bez maszynki nad głową sam pasek postępu, bez kasownika i diody (%s)" % str(pun))
	v.punching = []
	p1.ticket = true
	Ext.punch(int(p1.id), null, null)
	t.ok(v.thinkQ.count("Tak to zrobiła.") == 1, "E2: pierwsze kasowanie gołą ręką: myśl „Tak to zrobiła.” (%s)" % str(v.thinkQ))
	p0.ticket = true
	Ext.punch(int(p0.id), null, null)
	t.ok(v.thinkQ.count("Tak to zrobiła.") == 1, "E2: myśl „Tak to zrobiła.” tylko raz")
	Game.meta.upgrades.erase("k_bare")
	Game.meta.v2.found.erase("scientist")


func _put(id: String, n: float) -> bool:
	if Data.items.has(id):
		Game.run.items[id] = n
		return true
	return Ext._inv_add(id, n)


## Autorka (19 grudnia): tabletki z kofeiną bez sojusznika (noAlly), gdy gracz zna przepis z kartki kn_sen.
## Prompt 31: przed etapem sojuszników w laboratorium nie ma innych przepisów.
func _lab_no_ally(t) -> void:
	t._fresh()
	var v: Dictionary = Cond._v()
	var ids := func() -> Array:
		return Cond.machine_recipes("lab").map(func(e): return String(e.def.id))
	t.ok(not Cond.ally_open() and not Cond.lab_open() and ids.call().is_empty(), "E2: przed sojusznikami i bez kartki laboratorium zamknięte (%s)" % str(ids.call()))
	Game.meta.v2.found["kn_sen"] = true
	t.ok(not Cond.ally_open() and Cond.lab_open() and not Cond.lab_ok().ok, "E2: kartka kn_sen otwiera laboratorium bez sojusznika")
	t.ok(ids.call() == ["tabl_kof"], "E2: przed sojusznikami w laboratorium tylko tabletki z kofeiną (%s)" % str(ids.call()))
	var rec: Dictionary = {}
	for def in Data.v2.machines.lab:
		if String(def.id) == "tabl_kof":
			rec = def
	var put_ok := true
	for k in (rec.get("in", {}) as Dictionary).keys():
		put_ok = _put(String(k), float(rec["in"][k])) and put_ok
	var e0: Array = Cond.machine_recipes("lab")
	t.ok(put_ok and e0.size() == 1 and bool(e0[0].ok) and String(e0[0].why) == "", "E2: tabletki z kofeiną da się zrobić bez sojusznika (%s)" % str(e0))
	var before := int(v.meds.get("tabl_kof", 0))
	t.ok(Cond.machine_start("lab", "tabl_kof"), "E2: laboratorium zaczyna tabletki z kofeiną")
	Cond._tick_machines(float(rec.get("time", 25)) + 1.0)
	t.ok(int(v.meds.get("tabl_kof", 0)) == before + int(rec.out.tabl_kof) and Cond.machine_queue("lab").is_empty(), "E2: laboratorium oddało tabletki z kofeiną bez sojusznika")
	# od etapu sojuszników reszta przepisów wraca (bez lekarza albo chemika z powodem), tabletki dalej bez sojusznika
	Game.meta.v2.allyOpen = true
	var all_ids: Array = ids.call()
	var kof_ok := false
	var others_why := true
	for e in Cond.machine_recipes("lab"):
		if String(e.def.id) == "tabl_kof":
			kof_ok = String(e.why) == "" or String(e.why) == "Brakuje materiałów"
		elif not bool(e.def.get("noAlly", false)) and not String(e.why).contains("sojusznik") and not String(e.why).begins_with("Potrzebny") and not String(e.why).begins_with("Nikt"):
			others_why = false
	t.ok(all_ids.size() > 1 and all_ids.has("tabl_kof") and kof_ok and others_why, "E2: po otwarciu sojuszników reszta laboratorium wymaga lekarza albo chemika (%s)" % str(all_ids))
	Game.meta.v2.found.erase("kn_sen")


## Autorka (18 grudnia): bez opisów, kto co robi (mina i ruch będą w animacji).
func _no_gestures(t) -> void:
	var src := ""
	for f in DirAccess.get_files_at("res://scenes/games"):
		if String(f).begins_with("mg_") and String(f).ends_with(".gd"):
			src += FileAccess.get_file_as_string("res://scenes/games/" + String(f))
	var left := []
	for bad in ["przestaje się śmiać", "prycha", "nieruchomieje", "Demon czeka"]:
		if src.find(bad) >= 0:
			left.append(bad)
	t.ok(src.length() > 1000 and left.is_empty(), "E2: minigry przy stole demona bez opisów miny i ruchu demona %s" % str(left))
	var kept := true
	for good in ["Demon odsłania bilet.", "Demon dobiera.", "Demon wybiera kopertę."]:
		kept = kept and src.find(good) >= 0
	t.ok(kept, "E2: zdania o stanie gry w minigrach zostają")
	var inc: Dictionary = Data.x.get("c", {}).get("incidents", {})
	var txt := JSON.stringify(inc)
	var gest := []
	for bad in ["macha nogami", "kiwają", "chichocz", "śmieją się", "patrzy w okno", "patrzą na ciebie", "bije brawo", "wzdycha", "podaje rękę",
			"oddycha z ulgą", "uśmiech", "płacze", "mruczy", "zasypia", "ledwo siedzi", "spojrzenie", "pokazuje ci", "mniejszy i cichszy", "bez słowa"]:
		if txt.find(bad) >= 0:
			gest.append(bad)
	var full := true
	for k in ["drunk", "drunkTaken", "fight", "fightStopped", "kids", "kidsSat", "ignored"]:
		full = full and not (inc.get(k, []) as Array).is_empty()
	t.ok(gest.is_empty() and full and txt.contains("Dzieci biegają przejściem"), "E2: incydenty w wagonie bez gestów, zdarzenia zostają %s" % str(gest))
