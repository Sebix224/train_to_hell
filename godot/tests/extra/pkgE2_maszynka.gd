extends RefCounted
## Pakiet E2: kasowanie bez maszynki (myśl t46 i znak nad głową dopiero po rozebraniu), bez opisów gestów w minigrach
## przy stole demona i w incydentach w wagonie. Tabletek z kofeiną bez sojusznika już nie ma (autorka, 25 grudnia:
## przepis z kartki kn_sen daje sojusznik z laboratorium; test w r_przepis.gd).


func run(t) -> void:
	_bare_hands(t)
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
