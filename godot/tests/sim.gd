extends Node
## Symulacja balansu (port dev/sim.html). Uruchom bez okna:
## Godot --headless --path . res://tests/sim.tscn -- --loops=40 --seed=1 --cps=4
## Dodatkowo --selftest sprawdza zapis i wczytanie stanu.

const JOB_PRIORITY := ["inzynier", "zlomiarz", "rzeznik", "straznik", "mechanik", "lekarz", "hazardzista", "kucharz", "konduktor", "krawiec", "uczony", "fotograf", "zlotnik", "kieszonkowiec", "pomocnik"]
const GAME_WIN := {"dice": 0.5, "highlow": 0.42, "oczko": 0.43, "koperty": 0.66, "bilety": 0.6}

var cps := 4.0
var loops := 40
var betrayals := 0
var xstats := {"cards": 0, "cardDmgNeed": 0, "tickets": 0, "inc": 0, "stow": 0, "caught": 0}
var react := 0.7   # jak często bot reaguje na nowe rzeczy w wagonie
var v2s := {"faints": 0, "saved": 0, "ill": 0, "meds": 0, "theory": 0, "banknotes": 0, "punched": 0, "rest": 0.0, "trade": 0, "smelt": 0}


func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	cps = float(args.get("cps", "4"))
	Bus.v2_event.connect(_on_v2)
	loops = int(args.get("loops", "40"))
	Rng.set_seed(int(args.get("seed", "1234")))
	if args.has("selftest"):
		selftest()
	else:
		Save.enabled = false
		var t0 := Time.get_ticks_msec()
		simulate()
		print("Czas symulacji: %d ms" % (Time.get_ticks_msec() - t0))
	get_tree().quit()


func _on_v2(kind: String, info: Dictionary) -> void:
	match kind:
		"demon_say":
			# gracz zapisuje w notatniku śmiech demona, gdy może (Prompt 15: trzy zapisane śmiechy to temat)
			if bool(info.get("save", false)) and String(info.get("kind", "")) == "laugh":
				Demon.save_note(String(info.get("text", "")), "laugh")
		"faint":
			if info.get("state") == "fainted":
				v2s.faints += 1
			elif info.get("state") == "saved":
				v2s.saved += 1
		"illness":
			if String(info.get("id", "")) != "":
				v2s.ill += 1
		"theory":
			v2s.theory += 1
		"banknote":
			v2s.banknotes += 1
		"punch":
			if info.get("done", false):
				v2s.punched += 1


## Bot wersji 0.2: wagony, kasowanie, leki, handel, piec i laboratorium.
func bot_v2() -> void:
	var r = Game.run
	# Idź do wagonu z największą liczbą biletów
	var info: Array = Cond.wagon_info()
	var best := Cond.wagon()
	for i in info.size():
		if int(info[i].tickets) > int(info[best].tickets):
			best = i
	if Cond.location() == "wagon" and best != Cond.wagon() and Rng.chance(react):
		Cond.set_wagon(best)
	for p in r.passengers:
		if p.ticket and int(p.wagon) == Cond.wagon() and Rng.chance(react):
			Cond.punch_start(p.id)
	var ill := Cond.illness()
	if not ill.is_empty():
		for m in Cond.meds():
			if m.cures == ill.id and int(m.have) > 0:
				Cond.use_med(m.id)
				v2s.meds += 1
				break
		if ill.known:
			Cond.machine_start("lab", ill.cure)
	if Cond.trade_open():
		for o in Cond.trade_offers():
			if not o.sold and float(r.items.pieniadze) > float(o.price) * 3.0 and (not ill.is_empty() and o.item == ill.get("cure", "") or o.item == "lisc"):
				if Cond.trade_buy(o.oid):
					v2s.trade += 1
	if Cond.machine_start("piec", "czesci"):
		v2s.smelt += 1
	if Cond.drone_ready():
		Cond.drone_launch()
	# Gracz klika to, co leży na podłodze (dziennik, kartki, kwiat)
	for q in Cond.pickups_here():
		if Rng.chance(react):
			Cond.collect_pickup(q.id)


func _buy_tree() -> void:
	var bought := true
	while bought:
		bought = false
		var opts := []
		for u in Prog.nodes():
			if not u.has("auto") and Prog.can_buy(u.id).ok:
				opts.append(u)
		if not opts.is_empty():
			opts.sort_custom(func(a, b): return Prog.cost(a.id) < Prog.cost(b.id))
			Prog.buy(opts[0].id)
			bought = true


func _job_rank(job: String) -> int:
	return JOB_PRIORITY.find(job)


func bot_ext() -> void:
	var r = Game.run
	var x: Dictionary = r.x
	for p in r.passengers.duplicate():
		if int(p.wagon) != Cond.wagon():
			continue
		if p.stow != null and Rng.chance(react):
			var honest: bool = true
			for st in Data.x.c.get("stowaways", []):
				if st.id == p.stow:
					honest = st.honest
			var guess_right := Rng.chance(0.65)
			Ext.judge(p.id, honest == guess_right)
			xstats.stow += 1
		if (int(p.drunk) != 0 or int(p.fight) != 0) and Rng.chance(react):
			Ext.click_incident(p.id, 0, 0)
			xstats.inc += 1
		if p.traitorHint:
			Ext.accuse(p.id)
	for k in x.kids.duplicate():
		if not k.sat and Rng.chance(react):
			Ext.click_kid(k.id, 0, 0)
	for f in x.flyers.duplicate():
		if Rng.chance(react):
			Ext.click_flyer(f.id, 0, 0)
	# Okno: otwarte, gdy nic nie nadciąga
	var w: Dictionary = x.window
	if r.phase == "travel":
		if w.open and w.threatOn and float(w.threat) > 0.4:
			Ext.toggle_window()
		elif not w.open and not w.threatOn:
			Ext.toggle_window()
	# Rozmowy
	for i in 2:
		var p2 = Rng.pick(r.passengers) if not r.passengers.is_empty() else null
		if p2 != null and Ext.can_talk(p2.id):
			Ext.talk(p2.id)
	for wk in r.workers:
		Ext.talk_worker(wk.id)
		for g in ["ksiazka", "notes"]:
			if wk.job in ["biolog", "lekarz", "inzynier"] and int(wk.rel) < 60:
				Ext.gift(wk.id, g)
	# Złapani zdrajcy
	for c in Ext.caught().duplicate():
		xstats.caught += 1
		if not Ext.decide(c.id, "prison"):
			if not Ext.decide(c.id, "bind"):
				Ext.decide(c.id, "free")
	for pr in x.prison:
		Ext.interrogate(pr.id)
	# Łączenie
	var need_vial := false
	for d0 in Ext.deficits():
		if d0.state == "open":
			need_vial = true
	for rid in ["sznur", "notes", "fiolka", "szklo", "herbata", "ksiazka"]:
		Ext.combine(rid)
	if need_vial or (Ext.inv_count("fiolka_stazy") < 1.0 and float(r.items.osobliwosci) >= 14.0):
		Ext.combine("plyn")
		Ext.combine("fiolka_stazy")
	# Ubytki
	for d in Ext.deficits():
		if d.state == "open":
			Ext.stabilize(d.key)
		for b in Ext.builds_for(d.key):
			if b.ok:
				Ext.start_build(d.key, b.def.id)


func bot_economy() -> void:
	var r = Game.run
	var S: Dictionary = Game.S
	while float(r.items.film) >= 1.0 and r.workers.size() < int(S.albumCap) and not r.flags.get("noPhotos", false):
		var best = null
		for p in r.passengers:
			if best == null or _job_rank(p.job) < _job_rank(best.job):
				best = p
		if best == null or best.job == "pomocnik":
			break
		if not Game.photo(best.id):
			break
	for p in r.passengers.duplicate():
		if p.need != null:
			Game.give_need(p.id)
	for w in r.workers.duplicate():
		if w.traitor and w.hinted:
			Game.expose(w.id)
	var all_known := true
	for t in Game.BASE_TOPICS:
		if not Game.known(t):
			all_known = false
	for w in r.workers.duplicate():
		if int(w.loyalty) < 50 and float(r.items.ubrania) >= 3.0:
			Game.gift_worker(w.id, "ubrania")
		if all_known and w.job == "inzynier" and int(w.level) < 2:
			Game.level_worker(w.id)
		if not all_known and float(r.items.osobliwosci) >= int(w.level) + 4 and float(r.items.pieniadze) > 25 * int(w.level):
			Game.level_worker(w.id)
	if r.pet != null:
		Game.click_pet()
		var br := ["hunt", "watch", "collect"]
		br.sort_custom(func(a, b): return Game.pet_cost(a) < Game.pet_cost(b))
		for b in br:
			Game.pet_buy(b)
	var gear: Array = Data.gear.duplicate()
	gear.sort_custom(func(a, b): return Game._sum(Game.gear_cost(a)) < Game._sum(Game.gear_cost(b)))
	for g in gear:
		Game.buy_gear(g.id)
	for p in Data.train_parts:
		Game.buy_part(p.id)
	for k in r.train.keys():
		if r.train[k].broken:
			Game.repair_part(k)
	for c in ["proteza", "organ", "czesci"]:
		if float(r.items[c]) < 1.0:
			Game.craft(c)
	if float(r.items.drugi_bilet) < 1.0 and float(r.items.osobliwosci) >= 8.0:
		Game.craft("drugi_bilet")
	for k in r.body.keys():
		Game.fit_body(k)
	for i in range(r.quests.size() - 1, -1, -1):
		if i < r.quests.size() and Game.quest_progress(r.quests[i]) >= int(r.quests[i].target):
			Game.claim_quest(i)


func bot_demon() -> void:
	var r = Game.run
	var d: Dictionary = r.demon
	match String(d.stage):
		"greet":
			Game.demon_act("final" if d.canFinal else "continue")
		"final_offer":
			Game.demon_act("accept")
		"betrayal":
			betrayals += 1
			Game.demon_act("continue")
		"roll":
			Game.demon_act("roll")
		"rolled":
			Game.demon_act("continue")
		"tribute":
			if Ext.cards_available():
				Game.demon_act("cards")
				return
			if Game.known("ukochana") and not r.usedHalve:
				Game.demon_act("halve")
			var meat := 0
			if d.meat.accepted:
				meat = mini(int(d.need), int(floor(float(r.items.mieso) / float(d.meat.per))))
			var ps: Array = r.passengers.duplicate()
			ps.sort_custom(func(a, b): return _job_rank(a.job) > _job_rank(b.job))
			var ids := []
			for p in ps.slice(0, maxi(0, int(d.need) - meat)):
				ids.append(p.id)
			Game.demon_act("pay", {"ids": ids, "meat": meat, "bound": Ext.bound_count()})
		"shortage":
			if r.workers.size() > 2:
				Game.demon_act("worker", {"id": r.workers[r.workers.size() - 1].id})
			elif float(r.items.osobliwosci) >= 1.0:
				Game.demon_act("osobliwosc")
			elif Ext.can_give_train():
				Game.demon_act("train")
			elif not r.workers.is_empty():
				Game.demon_act("worker", {"id": r.workers[0].id})
			else:
				Game.demon_act("body")
		"cards":
			var h := Ext.hand()
			if Ext.cards_left() > 0 and not h.is_empty() and int(d.need) > 0:
				var res := Ext.play_card(h[0].cid)
				xstats.cards += 1
				xstats.cardDmgNeed += int(res.get("needBefore", 0)) - int(res.get("needAfter", 0))
			else:
				Game.demon_act("done")
		"card_pick":
			# Prompt 14: kartą zostaje pierwszy z oddanych
			Game.demon_act("pick", {"pid": int(d.cardPick[0].id)})
		"game_offer":
			Game.demon_act("continue")
		"game", "final_game":
			var pk := Game.game_perks()
			var base: float = GAME_WIN[d.gameId] + float(pk.edge) * 0.5 + int(pk.rerolls) * 0.08
			Game.demon_act("result", {"win": Rng.chance(base)})
		"rescue":
			Game.demon_act("use")
		"farewell":
			if String(d.get("laughText", "")) != "":
				Demon.save_note(String(d.laughText), "laugh")
			Game.demon_act("continue")
		_:
			Game.demon_act("continue")


func play_loop():
	var m: Dictionary = Game.meta
	_buy_tree()
	Game.start_run({"pet": "dog"})
	var r = Game.run
	var dt := 0.1
	var click_acc := 0.0
	var econ := 0.0
	var guard := 0
	while not r.over and guard < 400000:
		guard += 1
		if r.phase == "demon":
			bot_demon()
			if r.phase != "demon":
				_buy_tree()
			continue
		if r.phase == "tunnel":
			Game.choose_boon(r.tunnel.choices[0])
			continue
		if r.eventId != null:
			var ev := Game.current_event()
			var idx := -1
			for i in ev.choices.size():
				if Game.can_choose(ev.choices[i]):
					idx = i
					break
			Game.event_choice(maxi(0, idx))
			if idx < 0:
				r.eventId = null
			continue
		Game.tick(dt)
		if r.over:
			break
		# Omdlenie: szybkie rozcieranie liści (człowiek ~7 kliknięć na sekundę)
		var fs: String = Cond.faint().state
		if fs == "warning":
			for k in 2:
				if Rng.chance(0.35):
					Cond.qte_click()
			continue
		if fs == "fainted":
			continue
		# Zmęczony bot idzie się położyć
		if Cond.stamina() < 12.0 and Cond.location() == "wagon":
			Cond.rest()
		if Cond.location() == "pokoj":
			v2s.rest += dt
			if Cond.stamina() >= 85.0:
				Cond.set_wagon(0)
			continue
		click_acc += cps * dt
		while click_acc >= 1.0:
			click_acc -= 1.0
			if not r.loot.is_empty():
				Game.click_loot(r.loot[0].id, 0, 0)
			elif not r.vermin.is_empty():
				Game.click_vermin(r.vermin[0].id, 0, 0)
			else:
				Game.click_car(0, 0)
		econ += dt
		if econ >= 1.5:
			econ = 0.0
			bot_economy()
			bot_ext()
			bot_v2()
		if m.part1Done:
			break
	return r


func simulate() -> void:
	Game.meta = Game.new_meta()
	var total := 0.0
	print("loop st j min gain why pass wrk meat osob click lost seen kn won lostG")
	for i in loops:
		if Game.meta.part1Done:
			break
		var r = play_loop()
		total += float(r.time)
		var lost := 0
		for s in r.body.values():
			if s == "lost":
				lost += 1
		var row := [i + 1, r.station, r.journey, snappedf(float(r.time) / 60.0, 0.1),
			Game.death.gain if Game.death != null else 0, Game.death.reason if Game.death != null else "END",
			r.passengers.size(), r.workers.size(), int(r.items.mieso), int(r.items.osobliwosci),
			snappedf(float(Game.S.click), 0.1), lost, Game.meta.story.seen.size(), Game.meta.knowledge.size(),
			r.stats.gamesWon, r.stats.gamesLost]
		print(" ".join(row.map(func(x): return str(x))))
	var deck_n: int = Ext.deck().size()
	print("Rozbudowa: ", xstats, " talia=", deck_n, " szacunek końcowy=", snappedf(Ext.respect(), 0.1))
	print("Wersja 0.2: ", v2s, " banknoty w kolekcji=", Cond.banknotes().size(), " cykl=", Cond.cycle())
	print("Łącznie jazdy: %d min, koniec części I: %s, zdrady: %d, Punkty: %d" % [int(total / 60.0), str(Game.meta.part1Done), betrayals, int(Game.meta.totalEchoes)])


func selftest() -> void:
	Save.enabled = true
	Game.meta = Game.new_meta()
	Game.start_run({"pet": "dog"})
	for i in 300:
		Game.tick(0.1)
		Game.click_car(0, 0)
	var before: int = Game.run.passengers.size()
	var pid = Game.run.passengers[0].id
	Save.save()
	Game.run = null
	var ok := Save.load_game()
	var after: int = Game.run.passengers.size()
	var t1 := typeof(Game.run.passengers[0].id) == TYPE_INT
	var t2 := typeof(Game.run.passengers[0].look.top) == TYPE_INT
	var photo_ok: bool = Game.photo(pid) or float(Game.run.items.film) < 1.0
	Game.resume()
	for i in 100:
		Game.tick(0.1)
	print("SELFTEST load=%s pass %d->%d id_int=%s look_int=%s photo=%s phase=%s station=%s" % [str(ok), before, after, str(t1), str(t2), str(photo_ok), Game.run.phase, str(Game.run.station)])
	Save.wipe()
