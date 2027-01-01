extends RefCounted
## Przegląd gry (autorka, 30 grudnia): zadrapania się liczą, bandaż z odkażaczem opatrują, klisza i alkohol z prawdziwych
## składników, osiągnięcia jako puste pola, nie wiadomo, kto jest zdrajcą ani kłamcą.

const MenuCollection := preload("res://scenes/ui/menu_collection.gd")


func run(t) -> void:
	_wounds(t)
	_cuts(t)
	_accuse(t)
	_clues(t)
	_approved(t)
	_new_room(t)
	_wish(t)
	_cell(t)
	_recipes(t)
	_achievements(t)
	_unknown(t)
	Game.meta = Game.new_meta()


func _start(loops: int = 3) -> void:
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	Game.meta.v2.firstTestDone = true
	Game.meta.loops = loops
	Game.start_run({"pet": "dog"})
	Game.run.turn = false


func _wounds(t) -> void:
	_start()
	var v: Dictionary = Game.run.v2
	v.cycle = 3
	v.illness = {}
	t.ok(Cond.scratches() == 0 and not Cond.scratched() and not Cond.dress_ok(), "Rany: na początku bez zadrapań")
	Cond.scratch_add(2)
	Cond._scratch_infect()
	t.ok(Cond.scratches() == 2 and v.illness.is_empty(), "Rany: 2 zadrapania nic nie robią")
	Cond.scratch_add()
	v.cycle = 1
	Cond._scratch_infect()
	t.ok(v.illness.is_empty(), "Rany: gorączka nie wcześniej niż choroby w ogóle")
	v.cycle = 3
	Cond._scratch_infect()
	t.ok(String(v.illness.get("id", "")) == "goraczka", "Rany: 3 nieopatrzone zadrapania dają gorączkę")
	# razem, nie osobno
	Cond._give("bandaz", 1)
	t.ok(not Cond.dress(), "Rany: sam bandaż nie wystarczy")
	Cond._give("odkazacz", 1)
	t.ok(Cond.dress() and Cond.scratches() == 0 and Cond._have_n("bandaz") == 0.0 and Cond._have_n("odkazacz") == 0.0, "Rany: bandaż i odkażacz razem goją wszystkie zadrapania")
	# nóż zdrajcy
	Cond.bleed_start()
	Cond._give("bandaz", 1)
	Cond._give("odkazacz", 1)
	t.ok(bool(Cond._ps().bleed) and Cond.dress() and not bool(Cond._ps().bleed), "Rany: opatrunek zatrzymuje krwawienie")
	# maść goi jedno, stary zapis z samym `scratch`
	v.erase("scratches")
	v.scratch = true
	t.ok(Cond.scratches() == 1 and Cond.scratched(), "Rany: stary zapis z jednym zadrapaniem")
	Cond.scratch_add()
	v.meds["masc_kwiat"] = 1
	t.ok(Cond.use_med("masc_kwiat") and Cond.scratches() == 1, "Rany: maść goi jedno zadrapanie")


## Skaleczenie szkłem, bandaż do zmiany i lepsza maść.
func _cuts(t) -> void:
	_start()
	var v: Dictionary = Game.run.v2
	var st: Dictionary = Game.run.stats
	v.cycle = 3
	v.illness = {}
	Cond.cut_start()
	t.ok(bool(Cond.pstate().bleed), "Skaleczenie krwawi")
	Cond._tick_pstate(60.0, 0.1)
	t.ok(not bool(Cond.pstate().bleed) and Cond.scratches() == 1, "Skaleczenie samo zasycha i liczy się jak zadrapanie")
	Cond.scratch_add(-1)
	Cond.cut_start()
	Cond._give("bandaz", 2)
	Cond._give("odkazacz", 1)
	t.ok(Cond.dress() and Cond.band_state() == 1 and not bool(Cond.pstate().bleed) and not Cond.dress_ok(), "Bandaż zostaje na ranie, czysty")
	st.stations = int(st.stations) + 3
	Cond._band_stop()
	t.ok(Cond.band_state() == 2 and Cond.dress_ok(), "Po 3 przystankach bandaż jest brudny")
	t.ok(Cond.dress() and Cond.band_state() == 1 and Cond._have_n("bandaz") == 0.0, "Zmiana zużywa 1 bandaż, bez odkażacza")
	st.stations = int(st.stations) + 3
	Cond._band_stop()
	t.ok(Cond.band_state() == 0 and v.illness.is_empty(), "Rana zagojona po zmienionym bandażu")
	v.band = {"s": int(st.stations), "changed": false}
	st.stations = int(st.stations) + 5
	Cond._band_stop()
	t.ok(String(v.illness.get("id", "")) == "goraczka" and Cond.band_state() == 0, "Brudny bandaż za długo daje gorączkę")
	v.band = {"s": int(st.stations), "changed": false}
	v.meds["masc_czarna"] = 1
	t.ok(Cond.use_med("masc_czarna") and Cond.band_state() == 0, "Po maści bandaża nie trzeba zmieniać")
	# szkło gołymi rękami
	var W: Dictionary = Data.v2.wounds
	var keep = W.cutGlass
	W.cutGlass = 1.0
	Ext._inv_add("butelka", 3)
	t.ok(Ext.combine("szklo") and bool(Cond.pstate().bleed), "Rozbijanie butelek: można się skaleczyć")
	W.cutGlass = keep


## Oskarżenie niewinnego: wagon patrzy krzywo, sojusznik może zrezygnować (dopiero z tekstami autorki).
func _accuse(t) -> void:
	var A: Dictionary = Data.story.allies
	var keep := {}
	for k in ["leave", "leaveF", "stay", "stayF", "leaveNo", "leaveNoF"]:
		keep[k] = A.get(k)
	for temper in [0, 1, 2]:
		for texts in [false, true]:
			_start(4)
			var r = Game.run
			var w: Array = r.passengers.filter(func(q): return int(q.wagon) == Cond.wagon() and Cond.pax_visible(q) and not Cond.pax_special(q))
			var innocent: Dictionary = w[0]
			var al: Dictionary = w[1]
			for q in [innocent, al]:
				q.traitor = false
				q.chat = false
				q.need = null
			for k in keep.keys():
				# bez osobnych zdań dla kobiety: mówi wspólne
				A[k] = "TEST_" + k if texts and not String(k).ends_with("F") else ""
			Cond._ally_new(al, "", "")
			Cond.ally_of(al.id).temper = temper
			Ext.accuse(innocent.id)
			t.ok(Cond.glare_now() == "look", "Pomyłka: wagon patrzy krzywo")
			t.ok(bool(al.get("allyLeave", false)) == (texts and temper > 0), "Pomyłka: sojusznik (charakter %d, teksty %s)" % [temper, str(texts)])
			if not bool(al.get("allyLeave", false)):
				continue
			al.curioDone = false
			var d: Dictionary = Cond.speak(al.id)
			t.ok(String(d.text).begins_with("TEST_leave") and d.options.map(func(o): return String(o.id)) == ["ally_persuade", "ally_bye"], "Pomyłka: sojusznik chce zrezygnować")
			var res: Dictionary = Cond.dialog_choose(al.id, "ally_persuade")
			if temper == 1:
				t.ok(String(res.text).begins_with("TEST_stay") and not Cond.ally_of(al.id).is_empty() and not bool(al.chat), "Pomyłka: tego da się przekonać")
			else:
				t.ok(String(res.text).begins_with("TEST_leaveNo") and Cond.ally_of(al.id).is_empty() and bool(al.allyNo) and r.passengers.has(al), "Pomyłka: ten odchodzi, ale dalej jedzie jako pasażer")
			r.v2.glare = 10.0
			t.ok(Cond.glare_now() == "avert", "Pomyłka: potem odwracają wzrok")
	for k in keep.keys():
		A[k] = keep[k]


## Pytanie o zmarłego: każdy świadek mówi następną wskazówkę, a po ostatniej pytanie znika.
func _clues(t) -> void:
	_start(3)
	var ft: Dictionary = Data.story.firstTest
	var keep := [ft.whoAsk, ft.whisper, ft.whisperNo]
	ft.whoAsk = "TEST"
	ft.whisper = ["W1", "W2"]
	ft.whisperNo = ["N"]
	var m: Dictionary = Game.meta.v2
	var ps: Array = Game.run.passengers.filter(func(q): return not Cond.pax_special(q)).slice(0, 3)
	m.ftDead = {"name": "x"}
	m.ftWit = {}
	for q in ps:
		m.ftWit[str(int(q.id))] = true
		q.ftWitOn = true
	var got := []
	for q in ps:
		got.append(String(Cond._ft_who(q).get("text", "")))
	t.ok(got == ["W1", "W2", ""] and not Cond.ft_ask_open(), "Pytanie o zmarłego: wskazówki po kolei, bez powtórek %s" % str(got))
	ft.whoAsk = keep[0]
	ft.whisper = keep[1]
	ft.whisperNo = keep[2]


## Zdania zatwierdzone przez autorkę (30 grudnia) są w grze.
func _approved(t) -> void:
	_start(3)
	var ft: Dictionary = Data.story.firstTest
	t.ok(String(ft.whoAsk) == "Co się stało z tą osobą?" and ft.whisper.size() == 4 and ft.whisperNo.size() == 2, "Pytanie o zmarłego: zdania w grze")
	t.ok(Cond._ally_say("leave", "") != "" and Cond._ally_say("stay", "") != "" and Cond._ally_say("leaveNo", "") != "", "Sojusznik: zdania w grze")
	var secs := {}
	for it in Cond.monitor_list():
		secs[String(it.sec)] = true
	t.ok(secs.size() == 5 and secs.keys().all(func(s): return Data.story.monitor.sections.has(s)), "Monitor: po jednej rzeczy na dział")


## Nowe pomieszczenie: puste, za drugim razem bilard, potem nagle pojawiają się rzeczy, których brakuje.
func _new_room(t) -> void:
	_start(0)
	Cond.go("nowe")
	t.ok(not Cond.new_room_open() and Cond.location() == "wagon", "Nowe pomieszczenie: w 1. życiu zamknięte")
	_start(1)
	var r = Game.run
	var v: Dictionary = r.v2
	r.phase = "travel"
	Cond.set_wagon(Cond.wagons() - 1)
	Cond.door(1)
	Cond.door(1)
	t.ok(Cond.location() == "nowe" and not Cond.new_room_pool(), "Nowe pomieszczenie: za toaletą, za pierwszym razem puste")
	Cond._tick_new_room(9999.0)
	t.ok(Cond.pickups_here().is_empty(), "Nowe pomieszczenie: przed bilardem nic się nie pojawia")
	Cond.door(-1)
	t.ok(Cond.location() == "toaleta", "Nowe pomieszczenie: wraca się do toalety")
	Cond.door(1)
	t.ok(Cond.new_room_pool() and Cond.pickups_here().is_empty(), "Nowe pomieszczenie: za drugim razem bilard")
	Cond._tick_new_room(9999.0)
	t.ok(Cond.pickups_here().size() == 1, "Nowe pomieszczenie: coś się pojawia")
	for i in 10:
		Cond.new_room_spawn()
	var here: Array = Cond.pickups_here()
	var spots := {}
	for q in here:
		spots[int(q.spot)] = true
	t.ok(here.size() == 3 and spots.size() == 3, "Nowe pomieszczenie: najwyżej 3 rzeczy, każda gdzie indziej")
	var one: Dictionary = here[0]
	var had: float = Cond._have_n(String(one.item))
	t.ok(Cond.collect_pickup(one.id) and Cond._have_n(String(one.item)) == had + 1.0, "Nowe pomieszczenie: rzecz do ręki")
	# nigdy za dużo jednej rzeczy, a części ciała pojawiają się rzadziej niż reszta
	var body := 0
	var n := 0
	for i in 400:
		v.pickups.clear()
		var it: String = Cond.new_room_spawn()
		if it != "":
			n += 1
			body += 1 if it in ["reka", "noga", "organ"] else 0
			Cond._give(it, 1)
		if i % 20 == 19:
			for k in Data.v2.newRoom.things.keys() + Data.v2.newRoom.body.keys() + Data.v2.newRoom.random:
				if not Data.v2.newRoom.random.has(k):
					t.ok(Cond._have_n(k) <= maxf(float(Data.v2.newRoom.things.get(k, 0)), float(Data.v2.newRoom.body.get(k, 0))) or k in ["film"], "Nowe pomieszczenie: nie za dużo: %s" % k)
				while Cond._have_n(k) >= 1.0:
					Cond._take_n(k, 1)
	t.ok(n > 200 and body > 5 and body * 2 < n, "Nowe pomieszczenie: głównie inne rzeczy (%d z %d to części ciała)" % [body, n])
	# losowe rzeczy: także to, czego konduktor ma już dużo; każda istnieje w grze i ma obrazek
	var rnd: Array = Data.v2.newRoom.random
	for k in rnd:
		t.ok(Data.items.has(k) or Data.x.items.has(k), "Nowe pomieszczenie: %s jest w grze" % k)
		if Data.items.has(k):
			Game.run.items[k] = 50
	var many := {}
	for i in 300:
		v.pickups.clear()
		many[Cond.new_room_spawn()] = true
	t.ok(rnd.filter(func(k): return Data.items.has(k) and many.has(k)).size() > 15, "Nowe pomieszczenie: pojawia się też to, czego konduktor ma dużo")
	for k in rnd:
		if Data.items.has(k):
			Game.run.items[k] = 0
	# prawdziwa ręka zamiast utraconej
	r.body.lewa_reka = "lost"
	Ext.on_body_taken("lewa_reka")
	t.ok(not Game.fit_found("lewa_reka"), "Ręka: nie ma czego zamontować")
	Cond._give("reka", 1)
	t.ok(Game.fit_found("lewa_reka") and String(r.body.lewa_reka) == "ok" and not r.x.deficits.has("body:lewa_reka") and Cond._have_n("reka") == 0.0, "Ręka z nowego pomieszczenia działa jak własna")
	v.pickups.clear()


## Zapiski i dwa zdjęcia w nowym pomieszczeniu (autorka, 31 grudnia i 1 stycznia).
func _wish(t) -> void:
	_start(1)
	var r = Game.run
	var v: Dictionary = r.v2
	r.phase = "travel"
	for q in [["potrzebuję igły", "igla"], ["Bandaż!", "bandaz"], ["bandaże", "bandaz"], ["reke", "reka"], ["nogę", "noga"], ["sól", "sol"], ["makaron", "makaron"], ["mąki", "maka"],
		["kawę", "kawa"], ["słoik", "sloik"], ["organ", "organ"], ["owoce", "owoce"], ["suszone owoce", "suszone"], ["nici", "nic"], ["rdzeń", ""], ["detonator", ""], ["soczewki", ""],
		["złoto", ""], ["pieniądze", ""], ["czarny kwiat", ""], ["kim jesteś", ""], ["", ""]]:
		t.ok(Cond.wish_item(q[0]) == q[1], "Zapiski: „%s” → %s (jest %s)" % [q[0], q[1], Cond.wish_item(q[0])])
	Game.meta.v2.newRoom = 0
	r.items.kartki = 2
	Cond.go("nowe")
	t.ok(not Cond.wish_ok(), "Zapiski: bez bilardu nie ma gdzie położyć kartki")
	Cond.go("toaleta")
	Cond.go("nowe")
	t.ok(Cond.wish_ok() and not Cond.wish_write("  ") and Cond.wish_write("bandaż") and int(r.items.kartki) == 1, "Zapiski: kartka leży na bilardzie")
	t.ok(Cond.wish_write("igła, bandaż") and int(r.items.kartki) == 1 and String(Cond.wish().item) == "igla", "Zapiski: tę samą kartkę można poprawić, liczy się pierwsza rzecz")
	Cond.go("toaleta")
	Cond.go("nowe")
	t.ok(Cond.pickups_here().is_empty() and not Cond.wish().is_empty(), "Zapiski: od razu po wyjściu nic się nie dzieje")
	r.stats.stations = int(r.stats.stations) + 1
	t.ok(Cond.pickups_here().is_empty(), "Zapiski: rzecz pojawia się dopiero przy następnym przyjściu")
	Cond.go("toaleta")
	Cond.go("nowe")
	var h: Array = Cond.pickups_here()
	t.ok(h.size() == 1 and String(h[0].item) == "igla" and Cond.wish().is_empty(), "Zapiski: przy następnym przyjściu leży to, co na kartce")
	t.ok(Cond.wish_write("złoto") and String(Cond.wish().item) == "", "Zapiski: czego tu nie ma, to się nie pojawi")
	r.stats.stations = int(r.stats.stations) + 1
	Cond.go("toaleta")
	Cond.go("nowe")
	t.ok(Cond.pickups_here().size() == 1 and String(Cond.wish().text) == "złoto", "Zapiski: taka kartka dalej leży")
	Cond.go("toaleta")
	r.items.kartki = 0
	v.erase("wish")
	Cond.go("nowe")
	t.ok(not Cond.wish_ok(), "Zapiski: bez kartki nie ma na czym pisać")
	# zdjęcia
	var photos := func() -> Array: return Cond.pickups_here().filter(func(p): return String(p.get("kind", "")) == "photo").map(func(p): return String(p.curio))
	t.ok(photos.call().is_empty(), "Zdjęcia pokoju: jeszcze ich nie ma")
	Game.meta.v2.wishes = 2
	Cond.go("toaleta")
	Cond.go("nowe")
	Cond.go("toaleta")
	Cond.go("nowe")
	t.ok(photos.call() == ["c_p1"], "Zdjęcia pokoju: pierwsze leży raz %s" % str(photos.call()))
	for p in Cond.pickups_here():
		if String(p.get("kind", "")) == "photo":
			Cond.collect_pickup(p.id)
	Cond.go("toaleta")
	Cond.go("nowe")
	t.ok(Cond.curios_found().has("c_p1") and photos.call().is_empty(), "Zdjęcia pokoju: drugiego jeszcze nie ma")
	Game.meta.stats.stations = int(Game.meta.stats.stations) + 8
	Cond.go("toaleta")
	Cond.go("nowe")
	t.ok(photos.call() == ["c_p2"], "Zdjęcia pokoju: drugie dopiero później")
	for w in ["stash", "lost", "drone", "toilet", "cold", "cabinet", "mirror", "room", "talk"]:
		t.ok(not Cond._curio_pool(w).any(func(c): return String(c.id) in ["c_p1", "c_p2"]), "Zdjęcia pokoju: nigdzie indziej (%s)" % w)
	var one: Image = load("res://scenes/ui/curio_art.gd").image("lodowka1")
	var two: Image = load("res://scenes/ui/curio_art.gd").image("lodowka2")
	var diff := 0
	for yy in one.get_height():
		for xx in one.get_width():
			diff += 1 if one.get_pixel(xx, yy) != two.get_pixel(xx, yy) else 0
	t.ok(diff > 200 and diff < one.get_width() * one.get_height() / 3, "Zdjęcia pokoju: to samo miejsce, różnią się tylko ludzie i jedna rzecz (%d punktów)" % diff)
	Game.meta.v2.erase("wishes")
	Cond.curios_found().erase("c_p1")
	v.pickups.clear()


## Więzienie, do którego można pójść (autorka, 1 stycznia).
func _cell(t) -> void:
	_start(3)
	var r = Game.run
	r.phase = "travel"
	r.x.prison = []
	r.train.erase("wiezienie")
	Cond.go("nowe")
	Cond.door(1)
	t.ok(not Cond.cell_open() and Cond.location() == "nowe", "Więzienie: bez zbudowania nie ma drzwi")
	r.train["wiezienie"] = {"level": 1, "broken": false}
	Cond.door(1)
	t.ok(Cond.location() == "cela", "Więzienie: za nowym pomieszczeniem")
	r.x.prison = [{"id": 9912, "name": "x", "look": {}, "from": "", "asked": -1}]
	t.ok(String(Ext.interrogate(9912).get("text", "")) != "" and Ext.interrogate(9912).is_empty(), "Więzienie: rozmowa raz na przystanek")
	Cond.door(-1)
	t.ok(Cond.location() == "nowe", "Więzienie: wraca się tą samą drogą")
	r.x.prison = []
	r.train.erase("wiezienie")


func _recipes(t) -> void:
	_start()
	var film := func(): return Ext.recipes().filter(func(q): return String(q.def.id) == "film")
	Game.run.items.aparat = 0
	t.ok(film.call().is_empty() and not Data.crafts.any(func(c): return String(c.id) == "film"), "Klisza: bez aparatu nie ma przepisu, nie ma jej w Rzemiośle")
	Game.run.items.aparat = 1
	Game.run.items.film = 0
	Game.run.items.pieniadze = 20
	Ext._inv_add("szklo", 1)
	Game.run.items.klej = 1
	Game.run.items.sol = 1
	t.ok(film.call().size() == 1 and Ext.combine("film") and int(Game.run.items.film) == 1 and int(Game.run.items.pieniadze) == 5 and Ext.inv_count("szklo") == 0.0, "Klisza: szkło, klej, sól i srebro z monet")
	for rc in Data.v2.machines.destylator:
		t.ok(int(rc.in.get("butelka", 0)) == 1, "Alkohol: potrzebna butelka (%s)" % String(rc.id))


func _achievements(t) -> void:
	_start()
	var n := Cond.achievements_total()
	t.ok(n == 13, "Osiągnięcia: razem %d" % n)
	var defs: Dictionary = Data.v2.achievements
	for id in defs.keys():
		if String(id) != "_":
			t.ok(String(Data.story.achievements.get(id, "")) != "", "Osiągnięcia: %s ma nazwę" % id)
	Game.meta.stats.photos = 9
	Game.meta.stats.stations = 99
	Cond.achv_check()
	t.ok(Cond.achievements().is_empty(), "Osiągnięcia: 9 zdjęć i 99 przystanków to jeszcze nic")
	Game.meta.stats.photos = 10
	Game.meta.stats.stations = 100
	Cond.achv_check()
	t.ok(Cond.achievements().map(func(a): return String(a.id)) == ["photos10", "stations100"], "Osiągnięcia: 10 zdjęć i 100 przystanków")
	var c = MenuCollection.new()
	c.rebuild()
	var grid: Node = c.find_child("AchvGrid", true, false)
	var txt := _texts(grid, []) if grid != null else []
	t.ok(grid != null and grid.get_child_count() == n and txt == ["10 zdjęć", "100 przejechanych przystanków"], "Osiągnięcia: zdobyte z nazwą, reszta to puste pola %s" % str(txt))
	c.free()


func _texts(n: Node, out: Array) -> Array:
	if n is Label and String(n.text) != "":
		out.append(String(n.text))
	if n is Control and String(n.tooltip_text) != "":
		out.append(String(n.tooltip_text))
	for k in n.get_children():
		_texts(k, out)
	return out


func _unknown(t) -> void:
	_start(4)
	var r = Game.run
	t.ok(Cond.life_ok("traitors"), "Zdrajcy: życie ze zdrajcami")
	# jedno oskarżenie na przystanek
	var tr: Dictionary = r.passengers[1]
	tr.traitor = true
	r.passengers[2].traitor = false
	t.ok(Ext.accuse_ok() and not Ext.accuse(r.passengers[2].id) and not Ext.accuse_ok(), "Zdrajcy: jedno oskarżenie na przystanek")
	t.ok(not Ext.accuse(tr.id) and r.passengers.has(tr), "Zdrajcy: drugie oskarżenie na tym samym przystanku nic nie mówi")
	r.station = int(r.station) + 1
	t.ok(Ext.accuse(tr.id) and not r.passengers.has(tr), "Zdrajcy: na następnym przystanku można znowu")
	# zdrajca nie mówi zawsze wymijająco, a wymijająco mówi też czasem ktoś zwykły
	var kinds := {"t": {}, "p": {}}
	var a: Dictionary = r.passengers[3]
	var b: Dictionary = r.passengers[4]
	a.traitor = true
	b.traitor = false
	for i in 200:
		r.station = 20 + i
		for q in [[a, "t"], [b, "p"]]:
			q[0].erase("talked")
			q[0].talkS = -1
			var res: Dictionary = Ext.talk(q[0].id)
			if not res.is_empty():
				var k: String = "e" if String(res.get("kind", "")) == "evasive" else "n"
				kinds[q[1]][k] = int(kinds[q[1]].get(k, 0)) + 1
	t.ok(int(kinds.t.get("n", 0)) > 20 and int(kinds.t.get("e", 0)) > 20 and int(kinds.p.get("e", 0)) > 3 and int(kinds.p.get("n", 0)) > 50, "Zdrajcy: po rozmowie nie wiadomo, kto to %s" % str(kinds))
	var back := ""
	for c in Data.story.curios.list:
		if String(c.id) == "c_z7":
			back = String(c.back)
	t.ok(back == "Trzy pokolenia… Zajęło nam to trzy pokolenia, aby stworzyć bezpieczny dach.", "Tył zdjęcia pociągu bez dachu")
