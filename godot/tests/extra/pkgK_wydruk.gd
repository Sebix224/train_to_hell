extends RefCounted
## Pakiet K. Okładka wydruku (autorka, 18 grudnia: książka, gazeta albo inna rzecz, którą wybiera pasażer; widać tylko
## okładkę, 1 strona) i osiągnięcia jak na Steamie (autorka, 18 grudnia: np. 100 skasowanych biletów).
## Wszystko, co test zmienia w Data, przywraca.

const PrintCover = preload("res://scenes/ui/print_cover.gd")


func run(t) -> void:
	_covers(t)
	_achievements(t)


## Gra od 1. życia (bez samouczka z duchem), w drodze.
func _start() -> void:
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	Game.start_run({"pet": "dog"})
	Game.run.turn = false
	Game.run.phase = "travel"
	Cond._v().location = "wagon"


## Zwykły pasażer (bez ról specjalnych) w bieżącym wagonie, inny niż podani.
func _plain(skip: Array = []) -> Dictionary:
	for q in Game.run.passengers:
		if skip.has(int(q.id)) or Cond.pax_special(q) or Cond.is_traveler(q) or bool(q.get("traitor", false)) or bool(q.get("liar", false)) \
				or q.has("impost") or bool(q.get("ftWoman", false)) or bool(q.get("l0q", false)):
			continue
		q.wagon = Cond.wagon()
		q.curioDone = true
		return q
	return {}


func _covers(t) -> void:
	_start()
	var r = Game.run
	var v: Dictionary = r.v2
	var P: Dictionary = Data.story.prints
	var keep_list = P.get("list", [])
	var keep_mix = P.get("mix", {})
	var T: Dictionary = Data.v2.pax.trade
	var keep_t := {}
	for k in ["food", "sell", "paper", "ebook", "paperWants"]:
		keep_t[k] = T.get(k)
	Game.meta.v2.paxTrade = true
	v.built = {"drukarka": true}
	# pasażer zawsze chce wydruku
	T.food = 0.0
	T.sell = 0.0
	T.ebook = 0.0
	T.paper = 1.0
	T.paperWants = (keep_t.paperWants as Array).filter(func(w): return String(w.item) == "wydruk")
	P.list = []
	P.mix = {}

	# bez tekstów autorki wszystko jak dotąd: bez okładki, bez pustych stron
	var p := _plain()
	p.need = null
	t.ok(Cond.trade_need(p) and String(p.need.item) == "wydruk" and not p.need.has("cover"), "Wydruk: bez list autorki prośba bez okładki")
	var d: Dictionary = Cond.speak(p.id)
	t.ok(String(d.get("kind", "")) == "trade" and not d.has("cover"), "Wydruk: bez list autorki rozmowa bez okładki")
	t.ok(PrintCover.page(d.get("cover")) == null and PrintCover.page({"kind": " ", "head": ""}) == null, "Wydruk: pusta okładka nie rysuje pustej strony")
	v.location = "pokoj"
	r.items.kartki = 40.0
	Cond._give("tusz", 6.0)
	t.ok(Cond.monitor_print() and (v.printed as Array).size() == 1 and Cond.print_last().is_empty(), "Wydruk: bez list autorki wydruk bez okładki")

	# z okładką autorki (tymczasową): pasażer wybiera okładkę, widać ją w rozmowie
	P.list = [{"kind": "gazeta", "head": "Tytuł próbny"}]
	var want := {"kind": "gazeta", "head": "Tytuł próbny"}
	v.location = "wagon"
	var q := _plain([int(p.id)])
	q.need = null
	t.ok(Cond.trade_need(q) and String(q.need.item) == "wydruk" and _same(q.need.get("cover"), want), "Wydruk: pasażer wybiera okładkę (rodzaj i tytuł)")
	d = Cond.speak(q.id)
	var ids := (d.get("options", []) as Array).map(func(o): return String(o.id))
	t.ok(String(d.get("kind", "")) == "trade" and _same(d.get("cover"), want) and ids.has("sell_paper"), "Wydruk: okładka w rozmowie przy oddaniu wydruku")
	var pg = PrintCover.page(d.get("cover"))
	t.ok(pg != null and String(pg.name) == "PrintCover", "Wydruk: okładka to jedna strona")
	if pg != null:
		pg.free()
	var cash := float(r.items.get("pieniadze", 0))
	Cond._give("wydruk", 1.0)
	var res: Dictionary = Cond.dialog_choose(q.id, "sell_paper")
	t.ok(bool(res.get("close", false)) and q.need == null and float(r.items.get("pieniadze", 0)) > cash and float(r.items.get("wydruk", 0)) < 1.0, "Wydruk: pasażer płaci za wydruk")
	# inne prośby o papier bez okładki
	T.paperWants = (keep_t.paperWants as Array).filter(func(w): return String(w.item) == "kartki")
	q.need = null
	t.ok(Cond.trade_need(q) and String(q.need.item) == "kartki" and not q.need.has("cover") and not Cond.speak(q.id).has("cover"), "Wydruk: kartki bez okładki")
	q.need = null

	# wydruk z monitora i z okienka maszyny dostaje okładkę; w ekwipunku widać ostatnią
	v.location = "pokoj"
	v.machines.erase("drukarka")
	t.ok(Cond.monitor_print() and _same(Cond.print_last(), want), "Wydruk: z pustego monitora okładka z list autorki")
	Cond.monitor_open(true)
	v.monitor = {"lines": ["Raz."]}
	v.machines.erase("drukarka")
	t.ok(Cond.monitor_print() and _same(Cond.print_last(), want), "Wydruk: z monitora bez nagłówka okładka z list autorki")
	v.monitor = {"head": "Nagłówek z monitora", "lines": ["Raz."]}
	v.machines.erase("drukarka")
	t.ok(Cond.monitor_print() and _same(Cond.print_last(), {"kind": "", "head": "Nagłówek z monitora"}), "Wydruk: z monitora okładka z jego nagłówkiem")
	Cond.monitor_open(false)
	var n0 := (v.printed as Array).size()
	v.machines.erase("drukarka")
	t.ok(Cond.machine_start("drukarka", "wydruk") and (v.printed as Array).size() == n0 + 1 and _same(Cond.print_last(), want), "Wydruk: z okienka maszyny też z okładką")
	t.ok(_same(Cond.print_cover({"kind": "książka", "head": ""}), {"kind": "książka", "head": ""}) and Cond.print_cover({}).is_empty() and Cond.print_cover(null).is_empty() \
			and _same(Cond.print_cover({"kind": null, "head": 7}), {"kind": "", "head": "7"}) and _same(Cond.print_cover({"kind": "książka", "head": 1984.0}), {"kind": "książka", "head": "1984"}), \
			"Wydruk: okładka to rodzaj i tytuł (tytuł-liczba z JSON bez „.0”)")

	P.list = keep_list
	P.mix = keep_mix
	for k in keep_t.keys():
		T[k] = keep_t[k]


## Ta sama okładka (słownik z tymi samymi polami).
func _same(a, b: Dictionary) -> bool:
	return typeof(a) == TYPE_DICTIONARY and a == b


func _punch(t, p: Dictionary, gapa: bool) -> void:
	p.gapa = gapa
	p.ticket = true
	p.wagon = Cond.wagon()
	t.ok(Cond.punch_start(p.id), "Osiągnięcia: start kasowania")
	Cond._tick_punch(Cond.punch_dur() + 0.1)


func _achievements(t) -> void:
	_start()
	var m: Dictionary = Game.meta.v2
	t.ok(String(Data.story.achievements.get("tickets100", "")) == "100 skasowanych biletów", "Osiągnięcia: nazwa autorki")
	t.ok(Cond.stat_value("tickets") == 0 and not m.has("stats") and Cond.achievements().is_empty(), "Osiągnięcia: nowa gra bez licznika biletów")
	var evs := []
	var rec := func(kind: String, info: Dictionary): evs.append([kind, info.duplicate()])
	Bus.v2_event.connect(rec)
	var a := _plain()
	_punch(t, a, false)
	t.ok(not bool(a.ticket) and Cond.stat_value("tickets") == 1, "Osiągnięcia: skasowany bilet liczy się na całą grę")
	var g := _plain([int(a.id)])
	_punch(t, g, true)
	t.ok(not bool(g.ticket) and Cond.stat_value("tickets") == 1, "Osiągnięcia: czerwona dioda (gapowicz) to nie bilet")
	m.stats.tickets = 98
	var b := _plain([int(a.id), int(g.id)])
	_punch(t, b, false)
	t.ok(Cond.stat_value("tickets") == 99 and Cond.achievements().is_empty(), "Osiągnięcia: 99 biletów to jeszcze nic")
	var c := _plain([int(a.id), int(g.id), int(b.id)])
	_punch(t, c, false)
	var got := Cond.achievements()
	t.ok(got.size() == 1 and String(got[0].id) == "tickets100" and String(got[0].name) == "100 skasowanych biletów", "Osiągnięcia: 100 skasowanych biletów")
	var loud := false
	var seen := false
	for e in evs:
		if String(e[0]) == "achievement":
			seen = seen or String(e[1].get("id", "")) == "tickets100"
			loud = loud or String(e[1].get("text", "")) != "" or not bool(e[1].get("hidden", false))
	t.ok(seen and not loud, "Osiągnięcia: bez komunikatu w trakcie gry")
	Bus.v2_event.disconnect(rec)
	Game.die("tribute")
	Game.start_run({"pet": "dog"})
	t.ok(Cond.stat_value("tickets") == 100 and Cond.achievements().size() == 1, "Osiągnięcia: licznik i osiągnięcie zostają po śmierci")
	# ogólny warunek {"stat", "n"} (tymczasowa definicja)
	var defs: Dictionary = Data.v2.achievements
	defs["tmpK"] = {"stat": "tmpK", "n": 2}
	Cond.stat_add("tmpK")
	var one: bool = not Game.meta.v2.achv.has("tmpK")
	Cond.stat_add("tmpK")
	t.ok(one and Game.meta.v2.achv.has("tmpK"), "Osiągnięcia: ogólny warunek licznika")
	defs.erase("tmpK")
	Game.meta.v2.achv.erase("tmpK")
	# stary zapis: bez licznika biletów, głaskanie jak dotąd, kolejność z listy
	Game.meta = Game.new_meta()
	Game.meta.v2 = {"pets": 49, "achv": {"pet20": true}}
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	Game.start_run({"pet": "dog"})
	Cond.pet_petted()
	got = Cond.achievements()
	t.ok(got.size() == 2 and String(got[1].id) == "pet50" and Cond.stat_value("tickets") == 0, "Osiągnięcia: stary zapis, 50. pogłaskanie daje osiągnięcie")
	Game.meta.v2.stats = {"tickets": 100.0}
	Cond.achv_check()
	got = Cond.achievements()
	t.ok(got.map(func(e): return String(e.id)) == ["pet20", "pet50", "tickets100"], "Osiągnięcia: w Kolekcji w kolejności z listy")
