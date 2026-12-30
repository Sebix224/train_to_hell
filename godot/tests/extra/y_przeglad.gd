extends RefCounted
## Przegląd gry (autorka, 30 grudnia): zadrapania się liczą, bandaż z odkażaczem opatrują, klisza i alkohol z prawdziwych
## składników, osiągnięcia jako puste pola, nie wiadomo, kto jest zdrajcą ani kłamcą.

const MenuCollection := preload("res://scenes/ui/menu_collection.gd")


func run(t) -> void:
	_wounds(t)
	_cuts(t)
	_accuse(t)
	_clues(t)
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
	Ext._inv_add("bandaz", 1)
	t.ok(not Cond.dress(), "Rany: sam bandaż nie wystarczy")
	Ext._inv_add("odkazacz", 1)
	t.ok(Cond.dress() and Cond.scratches() == 0 and Ext.inv_count("bandaz") == 0.0 and Ext.inv_count("odkazacz") == 0.0, "Rany: bandaż i odkażacz razem goją wszystkie zadrapania")
	# nóż zdrajcy
	Cond.bleed_start()
	Ext._inv_add("bandaz", 1)
	Ext._inv_add("odkazacz", 1)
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
	Ext._inv_add("bandaz", 2)
	Ext._inv_add("odkazacz", 1)
	t.ok(Cond.dress() and Cond.band_state() == 1 and not bool(Cond.pstate().bleed) and not Cond.dress_ok(), "Bandaż zostaje na ranie, czysty")
	st.stations = int(st.stations) + 3
	Cond._band_stop()
	t.ok(Cond.band_state() == 2 and Cond.dress_ok(), "Po 3 przystankach bandaż jest brudny")
	t.ok(Cond.dress() and Cond.band_state() == 1 and Ext.inv_count("bandaz") == 0.0, "Zmiana zużywa 1 bandaż, bez odkażacza")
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
