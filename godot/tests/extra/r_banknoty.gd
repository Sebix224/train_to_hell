extends RefCounted
## Pakiet A1: banknoty (autorka, 25 grudnia): banknot sam się nie pokazuje, gracz musi go podnieść (kliknąć); ma ich być
## dużo i mają się dać zebrać wszystkie (100). SCHEMATY.md pkt 9: 24 nasze prawdziwe (wygląd stały) i waluty innych
## światów bez sklejania nazw, najczęściej twarz albo postać mityczna, zasada bez powtórek (najwyżej 3 z 8 cech takie same
## jak u każdego banknotu w kolekcji), własny banknot od 10, osiągnięcia.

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
	var real_n := 0
	for e in d.get("real", []):
		for n in e.noms:
			real_n += 1 if Sprites.BN_REAL.has("%s|%d" % [String(e.name), int(n)]) else -100
	var curs: Array = d.get("currencies", [])
	var by := {}
	for e in curs:
		by[String(e.name)] = String(e.pl)
	t.ok(real_n == 24 and by.size() == curs.size() and curs.filter(func(e): return bool(e.own)).size() == 19, "banknoty: 24 prawdziwe z rysunkiem i 19 nazw autorki, każda nazwa to jedna waluta (%d)" % curs.size())
	t.ok(["Orzech", "Insygnia", "Berło", "Metalówki"].all(func(n): return by.values().has(n)), "banknoty: Orzech, Insygnia, Berło i Metalówki")
	t.ok((d.myths as Array).all(func(m): return Sprites.BN_MYTHS.has(String(m))) and curs.all(func(e): return not e.has("thing") or String(e.thing) == "yin i yang" or Sprites.BN_THINGS.has(String(e.thing))),
		"banknoty: każda postać mityczna i każda rzecz ma rysunek")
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


## Zbieranie do końca: 24 prawdziwe i 76 z innych światów, potem nic więcej się nie kładzie. Każda para ma najwyżej 3
## z 8 cech takie same; środek i waluta z nominałem nigdy się nie powtarzają; większość z twarzą albo postacią mityczną.
func _no_repeat(t) -> void:
	_start()
	var total := Cond.banknote_total()
	while Cond.banknote_count() < 200 and not Cond.banknote_new().is_empty():
		pass
	var list := Cond.banknote_list()
	var real := list.filter(func(b): return bool(b.real))
	var worlds := list.filter(func(b): return not bool(b.real))
	t.ok(total == 100 and list.size() == 100 and real.size() == 24, "banknoty: da się zebrać wszystkie: %d, w tym %d prawdziwych" % [list.size(), real.size()])
	t.ok(Cond.spawn_banknote("wagon") == 0 and _bn_pickups().is_empty(), "banknoty: przy pełnej kolekcji żaden się nie kładzie")
	var worst := 0
	var pair := ""
	for i in worlds.size():
		for j in range(i + 1, worlds.size()):
			var s := _shared(worlds[i], worlds[j])
			if s > worst:
				worst = s
				pair = "%s/%s" % [worlds[i].id, worlds[j].id]
	t.ok(worst <= 3, "banknoty: każda para ma najwyżej 3 wspólne cechy (najwięcej %d: %s)" % [worst, pair])
	var seen := {}
	var per := {}
	var rep := []
	var faces := 0
	var bad := []
	var d: Dictionary = Data.story.banknotes
	var names: Array = (d.currencies as Array).map(func(e): return String(e.name))
	for i in list.size():
		var b: Dictionary = list[i]
		if String(b.id) != "bn%d" % (i + 1) or typeof(b.nom) != TYPE_INT:
			bad.append(b)
		var key := "%s %d" % [b.cur, b.nom]
		if seen.has(key):
			rep.append(key)
		seen[key] = true
		if bool(b.real):
			if String(b.center) != "real" or String(b.color) != "" or String(b.shape) != "prostokąt" or not Sprites.BN_REAL.has("%s|%d" % [b.cur, b.nom]):
				bad.append(b)
			continue
		per[b.cur] = int(per.get(b.cur, 0)) + 1
		var center := String(b.center)
		if seen.has(center):
			rep.append(center)
		seen[center] = true
		if center.begins_with("face:") or center.begins_with("myth:"):
			faces += 1
		elif not center.begins_with("thing:"):
			bad.append(b)
		if not names.has(b.cur) or not (d.shapes as Array).has(b.shape) or not (d.frames as Array).has(b.frame) or not (d.patterns as Array).has(b.pattern) \
				or not (d.states as Array).has(b.state) or String(b.color) == "":
			bad.append(b)
	t.ok(rep.is_empty() and per.values().max() <= 2, "banknoty: nic się nie powtarza (waluta z nominałem, środek), jednej waluty najwyżej 2 %s" % str(rep.slice(0, 3)))
	t.ok(bad.is_empty(), "banknoty: id po kolei, wartości z list %s" % str(bad.slice(0, 2)))
	t.ok(faces >= 60, "banknoty: większość ma twarz albo postać mityczną (%d z 76)" % faces)
	t.ok(int(Game.meta.v2.stats.get("banknotes", 0)) == 100 and ["bn10", "bn50", "bn100"].all(func(k): return Game.meta.v2.achv.has(k)), "banknoty: osiągnięcia 10, 50 i 100")
	# rysunek: każdy z kolekcji da się narysować i żadne dwa obrazki nie są takie same
	var imgs := {}
	for b in list:
		imgs[hash(Sprites.banknote_tex(b, 80).get_image().get_data())] = true
	t.ok(imgs.size() == 100, "banknoty: 100 różnych obrazków (%d)" % imgs.size())


## Stare zapisy: banknoty ze światów ({"mosiadz_5": 2}) i z pierwszej wersji wyglądu (sklejone nazwy) zamieniają się na
## tyle samo nowych, zawsze tak samo; losowanie gry nietknięte.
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
	t.ok(l.size() == 2 and int(Game.meta.v2.stats.get("banknotes", 0)) == 2 and not Game.meta.v2.has("banknotes") and str(lists[0]) == str(lists[1]),
		"banknoty: stary zapis {mosiadz_5: 2} to 2 banknoty i licznik 2, zawsze te same")
	Game.meta = Game.new_meta()
	Game.meta.v2 = {"bnotes": [{"id": "bn1", "cur": "Cloverfry", "words": ["Clover", "Fry"], "center": "face"}, {"id": "bn2", "cur": "Złoty", "real": true, "shape": "liść", "center": "sign"}, {"id": "bn3", "cur": "Lu", "center": "face"}], "stats": {"banknotes": 3}}
	Cond._ensure_meta()
	var names: Array = (Data.story.banknotes.currencies as Array).map(func(e): return String(e.name)) + ["Złoty", "Euro", "Dollar", "Yen"]
	var l2 := Cond.banknote_list()
	t.ok(l2.size() == 3 and l2.all(func(b): return names.has(String(b.cur))) and int(Game.meta.v2.stats.banknotes) == 3, "banknoty: sklejone nazwy ze starego zapisu znikają, liczba zostaje")
	Cond._ensure_meta()
	t.ok(str(Cond.banknote_list()) == str(l2), "banknoty: zamiana tylko raz")
	Game.meta = Game.new_meta()
	Game.meta.v2 = {"banknotes": {}}
	Cond._ensure_meta()
	t.ok(Cond.banknote_count() == 0 and not Game.meta.v2.has("banknotes") and typeof(Game.meta.v2.get("bnotes")) == TYPE_ARRAY, "banknoty: pusty stary zapis to pusta kolekcja")


## Własny banknot: składa się z części posiadanych banknotów; od 10 banknotów; pierwszy zapis daje osiągnięcie.
func _own(t) -> void:
	_start()
	t.ok(not Cond.own_banknote_ok() and not Cond.set_own_banknote({}), "własny banknot: bez banknotów nie da się")
	for i in 9:
		Cond.banknote_new()
	t.ok(not Cond.own_banknote_ok(), "własny banknot: przy 9 banknotach nie da się")
	Cond.banknote_new()
	t.ok(Cond.own_banknote_ok(), "własny banknot: od 10 banknotów")
	var parts := Cond.own_banknote_parts()
	t.ok(parts.keys() == ["shape", "frame", "pattern", "center", "color"] and not (parts.center as Array).has("real") and not (parts.color as Array).has(""), "własny banknot: części (kształt, ramka, wzór, środek, kolor) %s" % str(parts))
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
