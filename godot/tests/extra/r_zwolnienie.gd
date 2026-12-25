extends RefCounted
## Pakiet F (autorka, 25 grudnia): zwolnienie pod klawiszem Z (T dalej przyspiesza). Węzeł w drzewku od 4. życia,
## jedno zwolnienie między przystankami, czas gry ×0,5 (także przy włączonym T), 10 s czasu gry i +2,5 s za poziom
## (5 poziomów, Prompt 20: 10–20 s), nie we śnie, przy omdleniu ani przy stole demona. Klawisz na liście
## w ustawieniach też dopiero od 4. życia.


func _start(loops: int, lvl: int) -> void:
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	Game.meta.loops = loops
	if lvl > 0:
		Game.meta.upgrades["x_slow"] = lvl
	Game.start_run({"pet": "dog"})
	Ext.ensure()
	var r = Game.run
	r.turn = false
	r.phase = "travel"
	r.t = 0.0
	r.legDur = 9999.0
	r.eventId = null


func _ids() -> Array:
	return Prog.nodes().map(func(u): return String(u.id))


## Numer przystanku, po którym pociąg przyjeżdża na przystanek danego rodzaju (safe, black, demon).
func _before(kind: String) -> int:
	var r = Game.run
	for n in range(maxi(2, int(r.station)), int(r.station) + 80):
		if Game.kind_of(Data.station_at(n + 1)) == kind:
			return n
	return -1


## Tyka grę krokami czasu rzeczywistego, dopóki zwolnienie trwa. Zwraca [czas gry, czas rzeczywisty].
func _run_out() -> Array:
	var r = Game.run
	var t0 := float(r.time)
	var real := 0.0
	var guard := 0
	while Cond.slow_active() and guard < 2000:
		Game.tick(0.1)
		real += 0.1
		guard += 1
	return [float(r.time) - t0, real]


func run(t) -> void:
	var keep_meta: Dictionary = Game.meta
	var keep_run = Game.run
	var keep_death = Game.death
	var keep_rng: int = Rng.r.state
	_data(t)
	_tree(t)
	_off(t)
	_on(t)
	_blocked(t)
	_old_save(t)
	_keys(t)
	Settings.reset_keys()
	Rng.r.state = keep_rng
	Game.death = keep_death
	Game.meta = keep_meta
	Game.run = keep_run


# ---------------------------------------------------------------- dane

func _data(t) -> void:
	var u := Prog.node("x_slow")
	var tu := Prog.node("x_turbo")
	t.ok(not u.is_empty() and String(u.get("branch", "")) == "pociag" and String(u.get("life", "")) == "slow" and int(u.get("max", 0)) == 5,
		"Zwolnienie: węzeł x_slow w gałęzi pociągu, 5 poziomów (Prompt 20), etap „slow”")
	t.ok(bool(u.get("gold", false)) == bool(tu.get("gold", false)) and bool(u.get("gold", false)), "Zwolnienie: złoty węzeł jak Przyspieszenie T")
	var tree_ids: Array = Data.tree.get("nodes", []).map(func(n): return String(n.id))
	t.ok(tree_ids.find("x_slow") == tree_ids.find("x_turbo") + 1, "Zwolnienie: w drzewku zaraz po Przyspieszeniu T")
	var s: Dictionary = Data.v2.get("slow", {})
	t.ok(is_equal_approx(float(s.get("mul", 0)), 0.5) and int(s.get("dur", 0)) == 10 and is_equal_approx(float(s.get("durStep", 0)), 2.5) and int(Data.v2.lives.get("slow", 0)) == 4,
		"Zwolnienie: v2_rules.slow (×0,5, 10 s, +2,5 s za poziom) i lives.slow = 4")


# ---------------------------------------------------------------- drzewko

func _tree(t) -> void:
	for loops in [0, 1, 2]:
		_start(loops, 0)
		Game.meta.echoes = 9999
		t.ok(not _ids().has("x_slow") and not Prog.can_buy("x_slow").ok and not Prog.buy("x_slow"),
			"Zwolnienie: w %d. życiu węzła nie ma w drzewku (ani do kupienia)" % (loops + 1))
	# ekran śmierci po 3. życiu: Game.die zwiększa meta.loops, punkty wydaje się na 4. życie
	_start(2, 0)
	Game.die("tribute")
	Game.meta.echoes = 9999
	t.ok(int(Game.meta.loops) == 3 and _ids().has("x_slow") and Prog.can_buy("x_slow").ok, "Zwolnienie: na ekranie śmierci po 3. życiu węzeł już jest (na 4. życie)")
	_start(3, 0)
	Game.meta.echoes = 9999
	t.ok(_ids().has("x_slow") and Prog.buy("x_slow") and Prog.level("x_slow") == 1, "Zwolnienie: w 4. życiu węzeł jest i da się go kupić")
	t.ok(Cond.slow_unlocked() and Cond.slow_ready(), "Zwolnienie: kupione w trakcie życia działa od razu")
	# kupiony węzeł widać zawsze (stary zapis)
	_start(1, 1)
	t.ok(_ids().has("x_slow"), "Zwolnienie: kupiony węzeł widać zawsze")


# ---------------------------------------------------------------- bez węzła

func _off(t) -> void:
	_start(3, 0)
	t.ok(not Cond.slow_unlocked() and not Cond.slow_ready() and not Cond.slow_start() and not Cond.slow_active(), "Zwolnienie: bez kupionego węzła Z nic nie robi")
	t.ok(Cond.time_scale() == 1.0 and bool(Game.run.v2.get("slowCharge", true)), "Zwolnienie: bez węzła czas płynie normalnie, ładunek nietknięty")
	var vv: Dictionary = Cond.view_v2()
	var sl = vv.get("slow")
	t.ok(typeof(sl) == TYPE_DICTIONARY and sl.has("on") and sl.has("ready") and sl.has("unlocked") and not bool(sl.unlocked) and not bool(sl.on),
		"Zwolnienie: stan dla interfejsu (slow: on, ready, unlocked)")
	# życie 0 (samouczek): nie ma zwolnienia, nawet z kupionym węzłem
	_start(3, 1)
	Game.run.v2.l0 = {"step": "room", "t": 0.0, "said": {}, "asked": 0, "hint": "", "ghost": false, "trig": {}}
	t.ok(Cond.life0() and not Cond.slow_unlocked() and not Cond.slow_start(), "Zwolnienie: w życiu 0 nie działa")
	Game.run.v2.erase("l0")


# ---------------------------------------------------------------- z węzłem

func _on(t) -> void:
	_start(3, 1)
	var r = Game.run
	var v: Dictionary = r.v2
	var evs := []
	var cb := func(kind, info): if kind == "slow": evs.append(bool(info.get("on", false)))
	Bus.v2_event.connect(cb)
	t.ok(Cond.slow_ready() and Cond.time_scale() == 1.0, "Zwolnienie: z węzłem gotowe, czas normalny")
	t.ok(Cond.slow_start() and Cond.slow_active() and is_equal_approx(Cond.time_scale(), 0.5) and evs == [true],
		"Zwolnienie: Z daje czas gry ×0,5 (time_scale %s)" % str(Cond.time_scale()))
	var vv: Dictionary = Cond.view_v2()
	t.ok(bool(vv.slow.on) and not bool(vv.slow.ready) and bool(vv.slow.unlocked), "Zwolnienie: interfejs widzi, że trwa")
	t.ok(not Cond.slow_start(), "Zwolnienie: drugie Z w trakcie nic nie robi")
	var tm := _run_out()
	t.ok(absf(float(tm[0]) - 10.0) < 0.15 and absf(float(tm[1]) - 20.0) < 0.35 and evs == [true, false],
		"Zwolnienie: poziom 1 kończy się po 10 s czasu gry (%.2f s gry, %.2f s naprawdę)" % [float(tm[0]), float(tm[1])])
	t.ok(not Cond.slow_active() and Cond.time_scale() == 1.0, "Zwolnienie: po końcu czas znowu normalny")
	t.ok(not Cond.slow_ready() and not Cond.slow_start(), "Zwolnienie: drugi raz nie działa przed przyjazdem na przystanek")
	_tick_game(5.0)
	t.ok(not Cond.slow_start(), "Zwolnienie: nadal nie działa w tej samej jeździe")
	# przyjazd na zwykły przystanek oddaje zwolnienie (także na postoju czas zwalnia)
	var n := _before("safe")
	t.ok(n > 0, "Zwolnienie: jest zwykły przystanek przed nami")
	if n > 0:
		r.station = n
		r.phase = "travel"
		Game.arrive()
		t.ok(String(r.phase) == "stop" and Cond.slow_ready() and Cond.slow_start() and is_equal_approx(Cond.time_scale(), 0.5),
			"Zwolnienie: po przyjeździe na przystanek znowu działa (też na postoju)")
		v.slowLeft = 0.0
	# T włączone: zwolnienie ma pierwszeństwo, potem wraca przyspieszenie
	Game.meta.upgrades["x_turbo"] = 2
	r.station = 40
	r.phase = "travel"
	v.turbo = true
	v.slowCharge = true
	var tmul := Cond.turbo_mul()
	t.ok(Cond.turbo() and tmul > 1.0 and is_equal_approx(Cond.time_scale(), tmul), "Zwolnienie: T działa (×%s)" % str(tmul))
	t.ok(Cond.slow_start() and is_equal_approx(Cond.time_scale(), 0.5), "Zwolnienie: przy włączonym T też ×0,5")
	_run_out()
	t.ok(Cond.turbo() and is_equal_approx(Cond.time_scale(), tmul), "Zwolnienie: po końcu zwolnienia wraca przyspieszenie T")
	v.turbo = false
	Game.meta.upgrades.erase("x_turbo")
	# poziom 2: 12,5 s czasu gry, poziom 3: 15 s, poziom 5: 20 s
	Game.meta.upgrades["x_slow"] = 2
	v.slowCharge = true
	t.ok(Cond.slow_start() and is_equal_approx(float(v.slowLeft), 12.5), "Zwolnienie: poziom 2 to 12,5 s")
	tm = _run_out()
	t.ok(absf(float(tm[0]) - 12.5) < 0.15, "Zwolnienie: poziom 2 kończy się po 12,5 s czasu gry (%.2f s)" % float(tm[0]))
	Game.meta.upgrades["x_slow"] = 3
	v.slowCharge = true
	t.ok(Cond.slow_start() and is_equal_approx(float(v.slowLeft), 15.0), "Zwolnienie: poziom 3 to 15 s")
	v.slowLeft = 0.0
	Game.meta.upgrades["x_slow"] = 5
	v.slowCharge = true
	t.ok(Cond.slow_start() and is_equal_approx(float(v.slowLeft), 20.0), "Zwolnienie: poziom 5 to 20 s")
	v.slowLeft = 0.0
	Bus.v2_event.disconnect(cb)


func _tick_game(sec: float) -> void:
	var t := 0.0
	while t < sec:
		Game.tick(0.1)
		t += 0.1


# ---------------------------------------------------------------- kiedy nie działa

func _blocked(t) -> void:
	_start(3, 1)
	var r = Game.run
	var v: Dictionary = r.v2
	# sen (od 2. życia; łóżko albo zaśnięcie na stojąco)
	v.sleep = {"left": 2, "serum": false, "forced": true, "n": 0}
	t.ok(Cond.sleeping() and not Cond.slow_start() and not Cond.slow_active() and bool(v.slowCharge), "Zwolnienie: we śnie nie działa (ładunek zostaje)")
	v.sleep = {}
	# omdlenie (ostrzeżenie i samo omdlenie)
	for st in ["warning", "fainted"]:
		v.faint.state = st
		t.ok(not Cond.slow_start() and not Cond.slow_active() and bool(v.slowCharge), "Zwolnienie: przy omdleniu (%s) nie działa" % st)
	v.faint.state = "none"
	# stół demona
	var n := _before("demon")
	t.ok(n > 0, "Zwolnienie: jest przystanek demona przed nami")
	if n > 0:
		r.station = n
		r.phase = "travel"
		Game.arrive()
		t.ok(String(r.phase) == "demon" and not Cond.slow_start() and not Cond.slow_active(), "Zwolnienie: przy stole demona nie działa")
		# zwolnienie zaczęte tuż przed stołem: przy stole czas i tak stoi
		v.slowLeft = 4.0
		var left := float(v.slowLeft)
		Game.tick(0.5)
		t.ok(Cond.time_scale() == 1.0 and is_equal_approx(float(v.slowLeft), left), "Zwolnienie: przy stole demona nic nie zwalnia i nie ubywa")
		v.slowLeft = 0.0
	# poza jazdą i postojem (np. tunel) nie działa
	_start(3, 1)
	Game.run.phase = "tunnel"
	t.ok(not Cond.slow_start(), "Zwolnienie: poza jazdą, postojem i czarnym przystankiem nie działa")
	# na czarnym przystanku działa
	_start(3, 1)
	Game.run.phase = "black"
	Game.run.blackT = 0.0
	Game.run.blackDur = 5.5
	Game.run.blackDone = true
	t.ok(Cond.slow_start() and is_equal_approx(Cond.time_scale(), 0.5), "Zwolnienie: na czarnym przystanku działa")
	# sen ma pierwszeństwo przed zwolnieniem (czas we śnie leci szybciej jak dotąd)
	Game.run.v2.sleep = {"left": 2, "serum": false, "forced": true, "n": 0}
	t.ok(Cond.time_scale() > 1.0, "Zwolnienie: we śnie czas leci jak dotąd")
	Game.run.v2.sleep = {}
	Game.run.v2.slowLeft = 0.0


# ---------------------------------------------------------------- stary zapis

func _old_save(t) -> void:
	_start(3, 1)
	var v: Dictionary = Game.run.v2
	v.erase("slowLeft")
	v.erase("slowCharge")
	t.ok(not Cond.slow_active() and Cond.slow_ready(), "Zwolnienie: stary zapis bez pól zwolnienia: gotowe")
	Game.tick(0.1)
	var vv: Dictionary = Cond.view_v2()
	t.ok(typeof(vv.get("slow")) == TYPE_DICTIONARY, "Zwolnienie: stary zapis: widok bez błędów")
	Cond.ensure()
	t.ok(v.has("slowLeft") and v.has("slowCharge") and bool(v.slowCharge), "Zwolnienie: ensure dopisuje pola zwolnienia")
	t.ok(Cond.slow_start(), "Zwolnienie: stary zapis: Z działa")
	# zapis i wczytanie w trakcie zwolnienia: czas zostaje liczbą, ładunek prawdą/fałszem
	var data = Save._normalize(JSON.parse_string(Save.serialize()), "")
	var v2: Dictionary = data.run.v2
	t.ok(typeof(v2.get("slowLeft")) == TYPE_FLOAT and is_equal_approx(float(v2.slowLeft), 10.0) and typeof(v2.get("slowCharge")) == TYPE_BOOL and not bool(v2.slowCharge),
		"Zwolnienie: zapis zachowuje trwające zwolnienie")
	v.slowLeft = 0.0


# ---------------------------------------------------------------- klawisz i ustawienia

func _keys(t) -> void:
	t.ok(InputMap.has_action("zwolnienie") and Settings.key_text("zwolnienie") == "Z", "Zwolnienie: akcja „zwolnienie” pod klawiszem Z")
	var labels: Array = Settings.LABELS.keys()
	t.ok(labels.find("zwolnienie") == labels.find("turbo") + 1 and String(Settings.LABELS.zwolnienie) == "Zwolnienie", "Zwolnienie: na liście klawiszy zaraz po Przyspieszeniu")
	var listed := func() -> bool:
		for a in Settings.actions():
			if String(a.action) == "zwolnienie":
				return true
		return false
	_start(2, 0)
	t.ok(not listed.call(), "Zwolnienie: w 3. życiu klawisza nie ma na liście w ustawieniach (Prompt 31)")
	_start(3, 0)
	t.ok(listed.call(), "Zwolnienie: od 4. życia klawisz jest na liście w ustawieniach")
	_start(1, 1)
	t.ok(listed.call(), "Zwolnienie: z kupionym węzłem klawisz jest na liście")
	var k := InputEventKey.new()
	k.physical_keycode = KEY_X
	Settings.rebind("zwolnienie", k)
	t.ok(Settings.key_text("zwolnienie") == "X", "Zwolnienie: klawisz da się zmienić")
	Settings.reset_keys()
	t.ok(Settings.key_text("zwolnienie") == "Z", "Zwolnienie: reset klawiszy przywraca Z")
	# stare ustawienia: gdy gracz dał już Z innej akcji, nowa akcja nie zabiera mu tego klawisza
	var z := InputEventKey.new()
	z.physical_keycode = KEY_Z
	t.ok(not Settings._key_used("zwolnienie", z), "Zwolnienie: domyślnie Z nie ma żadna inna akcja")
	Settings.rebind("okno", z)
	t.ok(Settings._key_used("zwolnienie", z), "Zwolnienie: rozpoznaje Z zajęte przez inną akcję")
	Settings.reset_keys()
	# Prompt 31: zamiana klawiszy w ustawieniach przed 4. życiem nie nazywa ukrytego zwolnienia
	var ms = load("res://scenes/ui/menu_settings.gd").new()
	_start(2, 0)
	ms.rebuild()
	ms.capture_key("okno", z)
	t.ok(Settings.key_text("okno") == "Z" and Settings.key_text("zwolnienie") != "Z" and not String(ms._info.text).contains("Zwolnienie"),
		"Zwolnienie: w 3. życiu zamiana klawisza Z bez nazwy zwolnienia (%s)" % String(ms._info.text))
	Settings.reset_keys()
	_start(3, 0)
	ms.rebuild()
	ms.capture_key("okno", z)
	t.ok(String(ms._info.text).contains("Zwolnienie"), "Zwolnienie: od 4. życia zamiana klawisza Z je nazywa")
	Settings.reset_keys()
	ms.free()
