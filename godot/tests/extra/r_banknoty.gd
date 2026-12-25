extends RefCounted
## Pakiet A1: banknoty (autorka, 25 grudnia): banknot sam się nie pokazuje, gracz musi go podnieść (kliknąć); ma ich być
## dużo (ok. 100–120 na całą grę). SCHEMATY.md pkt 9: waluty autorki, sklejanie nowych walut, wygląd z jej list,
## zasada bez powtórek (najwyżej 2 z 8 cech takie same jak u każdego banknotu w kolekcji), własny banknot, osiągnięcia.

const HudScript = preload("res://scenes/ui/v2_hud.gd")


## Zastępczy „main” dla HUD-u: zbiera tosty.
class FakeUi:
	var toasts: Array = []

	func toast(text: String) -> void:
		toasts.append(text)


var _evs: Array = []
var _logs: Array = []


func _on_ev(kind: String, info: Dictionary) -> void:
	if kind == "banknote":
		_evs.append(info)


func _on_log(text: String, _kind: String) -> void:
	_logs.append(text)


## Gra po życiu 0 (samouczek z duchem), konduktor w wagonie, pociąg w drodze.
func _start() -> void:
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	Game.meta.loops = 1
	Game.start_run({"pet": "dog"})
	Game.run.turn = false
	Game.run.phase = "travel"
	Game.run.v2.location = "wagon"


func _bn_pickups() -> Array:
	var out := []
	for p in Game.run.v2.pickups:
		if String(p.get("kind", "")) == "banknote":
			out.append(p)
	return out


func _shared(a: Dictionary, b: Dictionary) -> int:
	var n := 0
	for k in Cond.BN_FEATS:
		var x = int(a.get(k, 0)) if k == "nom" else str(a.get(k, ""))
		var y = int(b.get(k, 0)) if k == "nom" else str(b.get(k, ""))
		if x == y:
			n += 1
	return n


func run(t) -> void:
	var keep_rules: Dictionary = (Data.v2.banknotes as Dictionary).duplicate(true)
	var keep_l0 = Data.v2.life0.get("on")
	Bus.v2_event.connect(_on_ev)
	Bus.log_msg.connect(_on_log)
	_data(t)
	_life0(t)
	_floor(t)
	_stop_and_hooks(t)
	_no_repeat(t)
	_kinds(t)
	_old_save(t)
	_own(t)
	_hud(t)
	Bus.v2_event.disconnect(_on_ev)
	Bus.log_msg.disconnect(_on_log)
	Data.v2.banknotes = keep_rules
	Data.v2.life0.on = keep_l0


## Listy autorki w danych, częstość, dawne dane (nazwy światów z opisami, dalekie światy) usunięte.
func _data(t) -> void:
	var d: Dictionary = Data.story.get("banknotes", {})
	t.ok((d.get("real", []) as Array).size() == 4 and (d.get("invented", []) as Array).size() == 15, "banknoty: 4 prawdziwe waluty i 15 wymyślonych przez autorkę")
	t.ok((d.get("shapes", []) as Array).size() == 11 and (d.get("frames", []) as Array).size() == 6 and (d.get("patterns", []) as Array).size() == 5 and (d.get("states", []) as Array).size() == 5,
		"banknoty: listy wyglądu autorki (kształt, ramka, wzór w tle, stan)")
	t.ok(not d.has("mosiadz") and not Data.story.has("farWorlds"), "banknoty: bez dawnych nazw światów z opisami i bez dalekich światów")
	var ch := float(Data.v2.banknotes.get("chance", 0.0))
	t.ok(ch >= 0.003 * 3.0, "banknoty: dużo częściej niż dawniej (szansa %s, dawniej 0.003)" % ch)
	var names := []
	for k in ["bn1", "bn10", "bn50", "bn100", "bnOwn"]:
		names.append(String(Data.story.get("achievements", {}).get(k, "")))
	t.ok(names == ["Pierwszy banknot", "10 banknotów", "50 banknotów", "100 banknotów", "Własny banknot"] and Data.v2.achievements.has("bnOwn"),
		"banknoty: osiągnięcia z listy autorki %s" % str(names))
	t.ok(Save.INT_KEYS.has("nom"), "banknoty: nominał z zapisu wraca jako liczba całkowita")


## W życiu 0 (samouczek z duchem) banknotów nie ma.
func _life0(t) -> void:
	Data.v2.life0.on = true
	t._fresh({}, true)
	var in_l0: bool = Cond.life0()
	t.ok(in_l0, "banknoty: test zaczyna się w życiu 0")
	Game.run.v2.location = "wagon"
	t.ok(Cond.maybe_banknote("wagon", 1.0e6) == 0 and Cond.spawn_banknote("stop") == 0 and _bn_pickups().is_empty(), "banknoty: w życiu 0 żaden się nie kładzie")


## Banknot leży na podłodze bieżącego wagonu, aż gracz go kliknie; najwyżej jeden naraz; znika po ttl sekundach.
func _floor(t) -> void:
	_start()
	_evs.clear()
	_logs.clear()
	var pid := Cond.maybe_banknote("wagon", 1.0e6)
	var here: Array = Cond.pickups_here().filter(func(q): return String(q.kind) == "banknote")
	t.ok(pid > 0 and here.size() == 1 and int(here[0].id) == pid and String(here[0].where) == "wagon", "banknoty: leży na podłodze wagonu (pickups_here)")
	t.ok(here.size() == 1 and not (here[0].get("bn", {}) as Dictionary).is_empty(), "banknoty: na podłodze leży już wylosowany banknot (bn)")
	t.ok(Cond.banknote_count() == 0 and _evs.is_empty(), "banknoty: bez kliknięcia nie ma go w kolekcji i nic się nie pokazuje")
	t.ok(Cond.maybe_banknote("wagon", 1.0e6) == 0 and Cond.spawn_banknote("stop") == 0 and _bn_pickups().size() == 1, "banknoty: najwyżej jeden leży naraz")
	var lying: Dictionary = _bn_pickups()[0] if _bn_pickups().size() == 1 else {}
	t.ok(is_equal_approx(float(lying.get("ttl", 0.0)), float(Data.v2.banknotes.get("ttl", 60))), "banknoty: na podłodze wagonu ttl jak kartka (%s s)" % str(lying.get("ttl")))
	var floor_bn: Dictionary = (lying.get("bn", {}) as Dictionary).duplicate(true)
	# demon zabrał czas: jak kartki, banknotu nie da się podnieść
	Game.run.v2.noCollect = 10.0
	t.ok(not Cond.collect_pickup(pid) and _bn_pickups().size() == 1 and Cond.banknote_count() == 0, "banknoty: gdy demon zabrał czas, jak kartki nie da się podnieść")
	Game.run.v2.noCollect = 0.0
	# klik: w kolekcji, znika z podłogi, bez napisu
	t.ok(Cond.collect_pickup(pid), "banknoty: klik podnosi banknot")
	var got := Cond.banknote_list()
	t.ok(Cond.banknote_count() == 1 and _bn_pickups().is_empty() and Cond.pickups_here().filter(func(q): return String(q.kind) == "banknote").is_empty(),
		"banknoty: po kliknięciu jest w kolekcji i znika z podłogi")
	var same := got.size() == 1 and String(got[0].cur) == String(floor_bn.get("cur", "?")) and String(got[0].shape) == String(floor_bn.get("shape", "?")) \
		and String(got[0].color) == String(floor_bn.get("color", "?")) and int(got[0].nom) == int(floor_bn.get("nom", -1))
	t.ok(same, "banknoty: do kolekcji trafia ten, który leżał na podłodze")
	t.ok(_evs.size() == 1 and String(_evs[0].get("id", "")) == "bn1" and bool(_evs[0].get("first", false)) and _evs[0].has("u") and _evs[0].has("v"),
		"banknoty: zdarzenie banknote (id, first, miejsce do animacji) %s" % str(_evs))
	var bad_log := _logs.filter(func(l): return String(l).findn("banknot") >= 0)
	t.ok(bad_log.is_empty(), "banknoty: po podniesieniu bez napisu w logu %s" % str(bad_log))
	t.ok(Game.meta.v2.get("achv", {}).has("bn1") and Cond.achievements().any(func(a): return String(a.name) == "Pierwszy banknot"), "banknoty: osiągnięcie „Pierwszy banknot” po pierwszym podniesieniu")
	t.ok(Cond.banknote_get("bn1").get("id", "") == "bn1" and Cond.banknote_get("bn99").is_empty() and Cond.banknotes().has("bn1"), "banknoty: banknote_get i banknotes() (id: 1)")
	got[0].cur = "zmienione"
	t.ok(String(Cond.banknote_get("bn1").cur) != "zmienione", "banknoty: banknote_list zwraca kopie")
	# drugi: first = false; ttl: niepodniesiony znika z podłogi
	_evs.clear()
	var pid2 := Cond.spawn_banknote("wagon")
	t.ok(Cond.collect_pickup(pid2) and _evs.size() == 1 and not bool(_evs[0].get("first", true)), "banknoty: drugi banknot bez first")
	var pid3 := Cond.spawn_banknote("wagon")
	Cond._tick_pickups(30.0)
	t.ok(_bn_pickups().size() == 1, "banknoty: po 30 s jeszcze leży")
	Cond._tick_pickups(31.0)
	t.ok(pid3 > 0 and _bn_pickups().is_empty() and Cond.banknote_count() == 2, "banknoty: niepodniesiony znika z podłogi wagonu po ttl")


## Peron przy drzwiach (znika po odjeździe) i miejsca, w których gra kładzie banknot: skasowany bilet, przyjazd na
## bezpieczny przystanek, stół demona.
func _stop_and_hooks(t) -> void:
	_start()
	Game.run.phase = "stop"
	var pid := Cond.spawn_banknote("stop")
	var p: Dictionary = _bn_pickups()[0] if _bn_pickups().size() == 1 else {}
	t.ok(pid > 0 and String(p.get("where", "")) == "stop" and not p.has("ttl") and [0.06, 0.94].any(func(u): return is_equal_approx(float(p.get("u", 0.0)), u)),
		"banknoty: na peronie przy drzwiach, bez ttl")
	Cond._tick_pickups(300.0)
	t.ok(_bn_pickups().size() == 1, "banknoty: na peronie leży do odjazdu")
	Cond.on_depart()
	t.ok(_bn_pickups().is_empty() and Cond.banknote_count() == 0, "banknoty: po odjeździe banknot z peronu znika")
	# przyjazd na bezpieczny przystanek
	Data.v2.banknotes.chance = 1.0
	Game.run.phase = "stop"
	Cond.on_stop(1.0)
	t.ok(_bn_pickups().size() == 1 and String(_bn_pickups()[0].where) == "stop", "banknoty: przyjazd na bezpieczny przystanek kładzie banknot na peronie")
	Game.run.v2.pickups.clear()
	# stół demona
	Game.run.phase = "travel"
	Cond.on_leave_demon()
	t.ok(_bn_pickups().size() == 1 and String(_bn_pickups()[0].where) == "wagon" and int(_bn_pickups()[0].wagon) == Cond.wagon(), "banknoty: po stole demona banknot na podłodze bieżącego wagonu")
	Game.run.v2.pickups.clear()
	# skasowany bilet (szansa ×0.5)
	Data.v2.banknotes.chance = 2.0
	var q: Dictionary = Game.make_passenger("", false)
	q.ticket = true
	q.wagon = Cond.wagon()
	Game.run.passengers.append(q)
	Cond._punch(q)
	Cond._tick_punch(30.0)
	t.ok(not bool(q.get("ticket", true)) and _bn_pickups().size() == 1 and String(_bn_pickups()[0].where) == "wagon", "banknoty: po skasowanym bilecie banknot na podłodze wagonu")
	Data.v2.banknotes.chance = 0.0
	Game.run.v2.pickups.clear()
	t.ok(Cond.maybe_banknote("wagon", 1000.0) == 0, "banknoty: szansa 0, nic się nie kładzie")


## Zasada bez powtórek autorki: każda para banknotów ma najwyżej 2 z 8 cech takie same; wartości z list autorki.
func _no_repeat(t) -> void:
	_start()
	for i in 60:
		Cond.banknote_new()
	var list := Cond.banknote_list()
	var worst := 0
	var pair := ""
	for i in list.size():
		for j in range(i + 1, list.size()):
			var s := _shared(list[i], list[j])
			if s > worst:
				worst = s
				pair = "%s/%s" % [list[i].id, list[j].id]
	t.ok(list.size() == 60 and worst <= 2, "banknoty: 60 banknotów, każda para ma najwyżej 2 wspólne cechy (najwięcej %d: %s)" % [worst, pair])
	var d: Dictionary = Data.story.banknotes
	var noms: Array = []
	for n in Data.v2.banknotes.nominals:
		noms.append(int(n))
	var odd: Array = []
	for n in Data.v2.banknotes.odd:
		odd.append(int(n))
	var bad := []
	for i in list.size():
		var b: Dictionary = list[i]
		var center := String(b.center)
		var ok_center := center == "face" or center == "sign" or (center.begins_with("thing:") and not Cond.banknote_word(center.substr(6)).is_empty() and String(Cond.banknote_word(center.substr(6)).thing) != "")
		var ok_nom := noms.has(int(b.nom)) or (not bool(b.real) and odd.has(int(b.nom)))
		if String(b.id) != "bn%d" % (i + 1) or String(b.cur) == "" or String(b.minor) == "" or not ok_center or not ok_nom \
				or not (d.shapes as Array).has(b.shape) or not (d.frames as Array).has(b.frame) or not (d.patterns as Array).has(b.pattern) \
				or not (d.states as Array).has(b.state) or String(b.color) == "" or typeof(b.nom) != TYPE_INT:
			bad.append(b)
	t.ok(bad.is_empty(), "banknoty: id po kolei, wartości z list autorki %s" % str(bad.slice(0, 2)))
	t.ok(int(Game.meta.v2.stats.get("banknotes", 0)) == 60 and Game.meta.v2.achv.has("bn10") and Game.meta.v2.achv.has("bn50") and not Game.meta.v2.achv.has("bn100"),
		"banknoty: licznik do osiągnięć (10 i 50 banknotów)")


## Rodzaje walut: sklejone z 2 albo 3 słów (drobne od ostatniego słowa), prawdziwe (znak waluty, bez dziwnych nominałów).
func _kinds(t) -> void:
	t.ok(Cond.banknote_glue(["Snow", "Rune"]) == "Snowrune" and Cond.banknote_glue(["Oak", "Fry"]) == "Oakfry" and Cond.banknote_glue(["Yinyang", "Crown", "Lu"]) == "Yinyangcrownlu",
		"banknoty: sklejanie nazw (Snow + Rune = Snowrune, Oak + Fry = Oakfry)")
	var bad := []
	for kind in ["glued2", "glued3"]:
		Data.v2.banknotes.kinds = {kind: 1.0}
		for i in 20:
			var b := Cond._bn_roll(Rng.r)
			var w: Array = b.get("words", [])
			var n := 2 if kind == "glued2" else 3
			var distinct := {}
			for x in w:
				distinct[x] = true
			var last := Cond.banknote_word(String(w[w.size() - 1])) if not w.is_empty() else {}
			if w.size() != n or distinct.size() != n or String(b.cur) != Cond.banknote_glue(w) or String(b.minor) != String(last.get("minor", "?")) or bool(b.real):
				bad.append(b)
			var cols := []
			for x in w:
				cols.append(String(Cond.banknote_word(String(x)).color))
			var c := String(b.color)
			var ok_col := cols.has(c)
			if c.begins_with("gradient:"):
				var two := c.substr(9).split("|")
				ok_col = two.size() == 2 and cols.has(two[0]) and (cols.has(two[1]) or two[1] == "ciemny") and two[0] != two[1]
			if not ok_col:
				bad.append(b)
	t.ok(bad.is_empty(), "banknoty: sklejone waluty z 2 i 3 różnych słów, drobne od ostatniego słowa, kolor ze słów %s" % str(bad.slice(0, 2)))
	bad.clear()
	Data.v2.banknotes.kinds = {"real": 1.0}
	var reals := {}
	for e in Data.story.banknotes.real:
		reals[String(e.name)] = e
	var noms: Array = []
	for n in Data.v2.banknotes.nominals:
		noms.append(int(n))
	for i in 40:
		var b := Cond._bn_roll(Rng.r)
		var e: Dictionary = reals.get(String(b.cur), {})
		var c := String(b.color)
		if e.is_empty() or String(b.center) != "sign" or not bool(b.real) or not (b.words as Array).is_empty() or not noms.has(int(b.nom)) \
				or String(b.minor) != String(e.minor) or not (c == String(e.color) or c == "gradient:%s|ciemny" % e.color):
			bad.append(b)
	t.ok(bad.is_empty(), "banknoty: prawdziwe waluty mają na środku znak waluty i zwykłe nominały %s" % str(bad.slice(0, 2)))
	Data.v2.banknotes.kinds = {"invented": 1.0}
	var faces := 0
	var things := 0
	for i in 60:
		var b := Cond._bn_roll(Rng.r)
		var e := Cond.banknote_word(String(b.words[0]))
		if String(b.center) == "face":
			faces += 1
		elif String(b.center) == "thing:" + String(e.word) and String(e.thing) != "":
			things += 1
		if String(e.thing) == "" and String(b.center) != "face":
			bad.append(b)
		if String(b.cur) != String(e.name):
			bad.append(b)
	t.ok(bad.is_empty() and faces > 0 and things > 0 and faces + things == 60, "banknoty: wymyślona waluta: rzecz z nazwy albo twarz, bez rzeczy tylko twarz (%d/%d)" % [things, faces])


## Stare zapisy: {"mosiadz_5": 2} to 2 nowe banknoty i licznik 2; zawsze tak samo; losowanie gry nietknięte.
func _old_save(t) -> void:
	var lists := []
	for k in 2:
		Game.meta = Game.new_meta()
		Game.meta.v2 = {"banknotes": {"mosiadz_5": 2}}
		var st := Rng.r.state
		Cond._ensure_meta()
		t.ok(Rng.r.state == st, "banknoty: zamiana starego zapisu nie rusza losowania gry")
		lists.append(Cond.banknote_list())
	var l: Array = lists[0]
	t.ok(l.size() == 2 and Cond.banknote_count() == 2 and int(Game.meta.v2.stats.get("banknotes", 0)) == 2 and not Game.meta.v2.has("banknotes"),
		"banknoty: stary zapis {mosiadz_5: 2} to 2 banknoty i licznik 2")
	t.ok(str(lists[0]) == str(lists[1]), "banknoty: stary zapis zamienia się zawsze tak samo")
	t.ok(l.size() == 2 and _shared(l[0], l[1]) <= 2 and String(l[0].id) == "bn1" and String(l[1].id) == "bn2", "banknoty: zamienione banknoty z zasadą bez powtórek")
	t.ok(Game.meta.v2.get("achv", {}).has("bn1"), "banknoty: po zamianie starego zapisu osiągnięcie za pierwszy banknot")
	Game.meta = Game.new_meta()
	Game.meta.v2 = {"banknotes": {}}
	Cond._ensure_meta()
	t.ok(Cond.banknote_count() == 0 and not Game.meta.v2.has("banknotes") and typeof(Game.meta.v2.get("bnotes")) == TYPE_ARRAY, "banknoty: pusty stary zapis to pusta kolekcja")


## Własny banknot: składa się z części posiadanych banknotów; od 2 banknotów; pierwszy zapis daje osiągnięcie.
func _own(t) -> void:
	_start()
	Data.v2.banknotes.kinds = {"invented": 1.0}
	t.ok(not Cond.own_banknote_ok() and not Cond.set_own_banknote({}), "własny banknot: bez banknotów nie da się")
	Cond.banknote_new()
	t.ok(not Cond.own_banknote_ok(), "własny banknot: przy 1 banknocie nie da się")
	Cond.banknote_new()
	t.ok(Cond.own_banknote_ok(), "własny banknot: od 2 banknotów")
	var parts := Cond.own_banknote_parts()
	t.ok(parts.keys() == ["shape", "frame", "pattern", "center", "color"] and not (parts.center as Array).has("sign"), "własny banknot: części (kształt, ramka, wzór, środek, kolor) %s" % str(parts))
	var pick := {}
	for k in parts.keys():
		pick[k] = String(parts[k][parts[k].size() - 1])
	var wrong := pick.duplicate()
	wrong.shape = "kształt, którego nie ma"
	t.ok(not Cond.set_own_banknote(wrong) and Cond.own_banknote().is_empty(), "własny banknot: część spoza posiadanych banknotów odrzucona")
	t.ok(Cond.set_own_banknote(pick) and Cond.own_banknote() == pick, "własny banknot: zapisany z posiadanych części")
	t.ok(Game.meta.v2.achv.has("bnOwn") and Cond.achievements().any(func(a): return String(a.name) == "Własny banknot"), "własny banknot: osiągnięcie")
	pick.shape = String(parts.shape[0])
	Cond.set_own_banknote(pick)
	t.ok(int(Game.meta.v2.stats.get("bnOwn", 0)) == 1 and String(Cond.own_banknote().shape) == pick.shape, "własny banknot: zmiana bez drugiego osiągnięcia")


## HUD: znaleziony banknot nie pokazuje się (bez okienka i bez tostu); tost dziennika zostaje bez nazwy świata.
func _hud(t) -> void:
	_start()
	var ui := FakeUi.new()
	var hud = HudScript.new(ui)
	hud._on_v2("banknote", {"id": "bn1", "first": true, "u": 0.5, "v": 0.5, "where": "wagon"})
	t.ok(ui.toasts.is_empty() and not hud.has_method("bn_push") and hud.find_child("BanknoteFind", true, false) == null, "HUD: podniesiony banknot bez okienka i bez tostu")
	var worlds: Array = Data.v2.get("route", {}).get("worlds", ["mosiadz"])
	hud._on_v2("journal", {"world": String(worlds[0]), "frags": 1, "total": 5})
	var tj := String(ui.toasts.back()) if not ui.toasts.is_empty() else ""
	t.ok(tj == "Nowy fragment w dzienniku.", "HUD: tost dziennika bez nazwy świata (%s)" % tj)
	hud.free()
