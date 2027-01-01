extends Node
## Symulacja balansu (port dev/sim.html). Uruchom bez okna:
## Godot --headless --path . res://tests/sim.tscn -- --loops=40 --seed=1 --cps=4
## Dodatkowo --selftest sprawdza zapis i wczytanie stanu.

const JOB_PRIORITY := ["inzynier", "zlomiarz", "rzeznik", "straznik", "mechanik", "lekarz", "hazardzista", "kucharz", "konduktor", "krawiec", "uczony", "fotograf", "zlotnik", "kieszonkowiec", "pomocnik"]
const GAME_WIN := {"dice": 0.5, "highlow": 0.42, "oczko": 0.43, "koperty": 0.66, "bilety": 0.6}

var cps := 4.0
var rich := 0.0      # --rich=0.76: na start punkty, żeby drzewko miało tyle (szybki test końca gry)
var enddbg := false  # --enddbg: wypisuje zmiany stanu końca gry
var storylog := false  # --storylog: pierwsze wystąpienie każdej rzeczy fabularnej (życie, minuta całej gry)
var _story_seen := {}
const STORY_KINDS := ["demon_scene", "note", "lore", "info", "journal", "pet_found", "pet_named", "bear_done", "ally", "ally_pw", "ally_pw_wait", "demon_absent",
	"ally_open", "machine_found", "scientist", "end_scrap", "end_step", "deficit", "illness", "traveler", "traitor", "caught",
	"first_test", "unlock", "theory", "tale", "ghost_say", "sci_talk", "radio"]
var _end_sig := ""
var quit_run := false
var saveload := 0.0   # --saveload=S: co S sekund gry zapis i wczytanie (sprawdzenie zapisu w środku gry)
var _sl_acc := 0.0
var _sl_n := 0
var _sl_diffs := {}
var evn := {}   # ile razy każde zdarzenie v2 (rzadkie sytuacje)
var ev_life := {}   # w którym życiu pierwszy raz
var loops := 40
var betrayals := 0
var xstats := {"cards": 0, "cardDmgNeed": 0, "tickets": 0, "inc": 0, "stow": 0, "caught": 0}
## Życie demona (autorka, 30 grudnia: 10 000, przy 35% zjada ludzi i wraca do 9027): wizyty z kartami i ile razy tak było.
var dmlog := []
var react := 0.7   # jak często bot reaguje na nowe rzeczy w wagonie
var endlog := []   # [krok, minuta całej gry]
var game_t := 0.0   # czas całej gry (wszystkie pętle)
var v2s := {"sleeps": 0, "sleepSerum": 0, "forced": 0, "faints": 0, "saved": 0, "ill": 0, "meds": 0, "theory": 0, "banknotes": 0, "bnLaid": 0, "punched": 0, "rest": 0.0, "trade": 0, "smelt": 0}


func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	cps = float(args.get("cps", "4"))
	Bus.v2_event.connect(_on_v2)
	loops = int(args.get("loops", "40"))
	rich = float(args.get("rich", "0"))
	enddbg = args.has("enddbg")
	storylog = args.has("storylog")
	saveload = float(args.get("saveload", "0"))
	Bus.knowledge.connect(func(t): _story("temat", String(t.get("id", t.get("name", "")))))
	Rng.set_seed(int(args.get("seed", "1234")))
	if args.has("selftest"):
		selftest()
	else:
		Save.enabled = false
		var t0 := Time.get_ticks_msec()
		simulate()
		print("Czas symulacji: %d ms" % (Time.get_ticks_msec() - t0))
	get_tree().quit()


## Pierwsze wystąpienie rzeczy fabularnej: życie, minuta całej gry, rodzaj i id.
func _story(kind: String, id: String) -> void:
	if not storylog:
		return
	var key := kind + ":" + id
	if _story_seen.has(key):
		return
	_story_seen[key] = true
	print("  [fabuła życie %d, %d min] %s %s" % [int(Game.meta.loops) + 1, int(game_t / 60.0), kind, id])


func _on_v2(kind: String, info: Dictionary) -> void:
	evn[kind] = int(evn.get(kind, 0)) + 1
	if not ev_life.has(kind):
		ev_life[kind] = int(Game.meta.loops) + 1
	if storylog and (kind == "dark_take" or kind == "dark_back"):
		print("  [ciemność życie %d, %d min] %s %s" % [int(Game.meta.loops) + 1, int(game_t / 60.0), kind, str(info.get("ids", info.get("pid", ""))) + (" sojusznik" if bool(info.get("ally", false)) else "")])
	if storylog and STORY_KINDS.has(kind):
		var id := ""
		for f in ["id", "key", "what", "why", "topic", "step", "kind", "item", "stage"]:
			if info.has(f) and str(info[f]) != "":
				id = str(info[f])
				break
		_story(kind, id)
	match kind:
		"demon_say":
			# gracz zapisuje w notatniku śmiech demona, gdy może (Prompt 15: trzy zapisane śmiechy to temat)
			if bool(info.get("save", false)) and String(info.get("kind", "")) == "laugh":
				Demon.save_note(String(info.get("text", "")), "laugh")
		"sleep":
			if bool(info.get("on", false)) and bool(info.get("forced", false)):
				v2s.forced += 1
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
			# podniesiony banknot (autorka, 25 grudnia: leży, aż gracz go kliknie)
			v2s.banknotes += 1
		"pickup":
			if String(info.get("kind", "")) == "banknote":
				v2s.bnLaid += 1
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
	# pod koniec gry piec robi to, czego chcą naukowcy (inaczej kolejka stoi zapchana częściami)
	if not (Cond.end_active() and not Cond.charge_ready()) and Cond.machine_start("piec", "czesci"):
		v2s.smelt += 1
	if Cond.drone_ready():
		Cond.drone_launch()
	# Prompt 5: mężczyzna w niedźwiedzim polarze, od 3. przystanku 1. życia (zegarek za darmowe przejazdy, potem handel)
	for p in r.passengers:
		if bool(p.get("bear", false)) and int(p.get("bearStep", 0)) < 3:
			for opt in ["bear_ask", "bear_what", "bear_ok"]:
				Cond.speak(p.id)
				Cond.dialog_choose(p.id, opt)
	# Rozmowa z naukowcem z niebieską opaską: gracz czyta wszystkie strony
	for p in r.passengers:
		if bool(p.get("sciTalk", false)) and not bool(p.get("sciDone", false)):
			for _i in 12:
				var ids := _ids(Cond.speak(p.id))
				if ids.is_empty():
					break
				if bool(Cond.dialog_choose(p.id, String(ids[0])).get("close", false)):
					break
	# Radio szumi: gracz kręci gałką (nie zawsze trafia)
	if Cond.radio_on() and not Cond.radio_tuned() and Rng.chance(react * 0.5):
		Cond.radio_tune(float(Cond._v().get("radioT", 0.5)))
	# Głosy z radia: gracz opowiada o nich sojusznikowi-naukowcowi
	for p in r.passengers:
		if Cond.radio_tell_ok(p):
			Cond.dialog_choose(p.id, "radio_tell")
			break
	# Nowe pomieszczenie: bot zagląda, bierze to, co się pojawiło, i wraca do wagonu
	if Cond.new_room_open() and Cond.location() == "wagon" and Rng.chance(react * 0.01):
		Cond.go("nowe")
		# zapiski: bot czasem zostawia kartkę z tym, co mu się przyda
		if Cond.wish().is_empty() and Cond.wish_ok() and Rng.chance(0.3):
			Cond.wish_write(["bandaż", "odkażacz", "igła", "tkanina"][Rng.irange(0, 3)])
		for q in Cond.pickups_here():
			Cond.collect_pickup(q.id)
		Cond.set_wagon(Cond.wagon())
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
			Ext.judge(p.id, Rng.chance(0.65))
			xstats.stow += 1
		if (int(p.drunk) != 0 or int(p.fight) != 0) and Rng.chance(react):
			Ext.click_incident(p.id, 0, 0)
			xstats.inc += 1
	# nie wiadomo, kto jest zdrajcą: raz na przystanek bot zgaduje, czasem trafnie
	# --calm: bot nikogo nie oskarża (domyślnie oskarża w ciemno prawie na każdym przystanku, a to zniechęca sojuszników)
	if not OS.get_cmdline_user_args().has("--calm") and Ext.accuse_ok() and not r.passengers.is_empty() and Rng.chance(react * 0.2):
		var tr: Array = r.passengers.filter(func(q): return bool(q.traitor))
		Ext.accuse((Rng.pick(tr) if not tr.is_empty() and Rng.chance(0.4) else Rng.pick(r.passengers)).id)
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
	for rid in ["sznur", "notes", "szklo", "herbata", "ksiazka"]:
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
	bot_allies()
	for p in r.passengers.duplicate():
		if p.need != null:
			Game.give_need(p.id)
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
	for k in r.body.keys():
		Game.fit_found(k)
		Game.fit_body(k)


## Odpowiedź autorki: Albumu nie ma; kto uczy robić rzeczy, jest sojusznikiem. Bot zapisuje w dzienniku
## i bierze za sojusznika po jednej osobie z potrzebnym fachem, a sojusznikom robi zdjęcia.
var _pw_n := 0
const ALLY_JOBS := ["inzynier", "lekarz", "biochemik", "chemik", "kowal", "spawacz", "kucharz", "uczony"]

func bot_allies() -> void:
	var r = Game.run
	if not Cond.journal_pax_open():
		return
	var need_sci := Cond.end_active() and not Cond.charge_ready() and _end_sci().is_empty()
	# limit sojuszników (autorka): gdy potrzebny naukowiec, a miejsc nie ma, gracz wywala kogoś z dziennika
	if need_sci and Cond.allies().size() >= int(Cond.ally_rule("max", 6)):
		for a in Cond.allies():
			var q: Dictionary = Cond._passenger(int(a.pid))
			if q.is_empty() or not Cond.is_scientist(q):
				Cond.ally_drop(int(a.pid))
				break
	for p in r.passengers.duplicate():
		var job := String(p.get("job", ""))
		var want := ALLY_JOBS.has(job) and not Cond.ally_job(job)
		if need_sci and Cond.is_scientist(p) and int(p.wagon) == Cond.wagon():
			want = true
		if not want or bool(p.get("traitor", false)) or p.has("impost"):
			continue
		if not Cond.pax_noted(p):
			Cond.pax_note_add(p.id)
		if not Cond.can_ally(p):
			continue
		if Cond.ally_pw_open():
			# gracz bierze hasło z listy albo wpisuje własne
			var pairs: Array = Cond.ally_pairs_free()
			if not pairs.is_empty():
				Cond.ally_add(p.id, String(pairs[0].a), String(pairs[0].b))
			else:
				_pw_n += 1
				Cond.ally_add(p.id, "Pytanie %d" % _pw_n, "Odzew %d" % _pw_n)
		else:
			Cond.ally_add(p.id)
		break
	for a in Cond.allies():
		var ap := Cond._passenger(int(a.pid))
		if not ap.is_empty() and Cond.photo_ok(ap):
			Game.photo(ap.id)
			break


# ---------------------------------------------------------------- koniec gry (odpowiedź autorki)
# Skrawek o maszynie przy ~75% drzewka, naukowiec-sojusznik mówi, co zebrać (kroki s1–s8),
# gracz wytwarza, buduje, kupuje i oddaje części, a gotowy Ładunek pokazuje przy stole demona.

## Naukowiec-sojusznik, który jedzie teraz pociągiem (prawdziwy, nie podszywający się).
func _end_sci() -> Dictionary:
	for a in Cond.allies():
		var p := Cond._passenger(int(a.pid))
		if not p.is_empty() and Cond.is_scientist(p) and not p.has("impost"):
			return p
	return {}


func _ids(d: Dictionary) -> Array:
	var out := []
	for o in d.get("options", []):
		if bool(o.get("ok", true)):
			out.append(String(o.id))
	return out


func _end_debug() -> void:
	var e: Dictionary = Game.meta.get("v2", {}).get("endg", {})
	var sci := _end_sci()
	var sig := "sci=%s known=%s given=%s said=%s step=%s ally=%s scis_on_board=%d" % [String(Cond._sci().stage), str(Cond.explosion_known()), str(e.get("given", "-")), str(e.get("said", "-")), str(e.get("step", "-")), "tak" if not sci.is_empty() else "nie", Game.run.passengers.filter(func(q): return Cond.is_scientist(q)).size()]
	var s := Cond.end_step()
	if not s.is_empty():
		var hv := []
		for k in s.get("need", {}).keys():
			hv.append("%s %d/%d" % [k, int(Cond._have_n(String(k))), int(s.need[k])])
			for rc in Ext.recipes():
				if String(rc.def.id) == String(k) and not bool(rc.ok):
					hv.append("(%s)" % String(rc.why))
		if s.has("build"):
			hv.append("%s %s" % [s.build, str(Cond.machine_built(String(s.build)))])
		sig += " " + ", ".join(hv)
	if sig != _end_sig:
		_end_sig = sig
		var inv := []
		for k in ["gwozdzie", "plyty", "stal", "sruby", "kola", "lozyska", "smar", "olej", "mieso", "kable", "szklo", "butelka", "osobliwosci", "zloto", "sprezyny", "czesci"]:
			inv.append("%s %d" % [k, int(Cond._have_n(k))])
		var ms := []
		for d in Cond.machine_defs():
			if Cond.machine_known(String(d.id)):
				ms.append(String(d.id) + ("+" if Cond.machine_built(String(d.id)) else ""))
		sig += "\n      piec=%s maszyny: %s | %s" % [str(Cond.machine_ready("piec")), " ".join(ms), ", ".join(inv)]
		print("  [koniec %d min] %s" % [int(game_t / 60.0), sig])


func bot_end() -> void:
	if enddbg:
		_end_debug()
	if not Cond.end_active() or Cond.charge_ready() or Game.run.phase == "demon":
		return
	var sci := _end_sci()
	if not sci.is_empty():
		if Cond.location() == "wagon" and int(sci.wagon) != Cond.wagon():
			Cond.set_wagon(int(sci.wagon))
		var d := Cond.speak(sci.id)
		var ids := _ids(d)
		if ids.has("end_scrap"):
			Cond.dialog_choose(sci.id, "end_scrap")
			endlog.append(["skrawek", int(game_t / 60.0)])
		elif sci.has("allyOpts"):
			# naukowiec podszedł sam i mówi hasło: gracz wybiera odzew z dziennika
			var af := Cond.ally_face(sci)
			var bs: Array = sci.allyOpts
			for i in bs.size():
				if Cond._pw_norm(bs[i]) == Cond._pw_norm(af.get("b", "")):
					Cond.dialog_choose(sci.id, "ally_b%d" % i)
					break
		elif ids.has("ally_ask"):
			Cond.dialog_choose(sci.id, "ally_ask")
		if _ids(Cond.speak(sci.id)).has("end_give"):
			var st := String(Cond.end_step().get("id", ""))
			Cond.dialog_choose(sci.id, "end_give")
			endlog.append([st, int(game_t / 60.0)])
	# zbieranie tego, co kazali naukowcy
	var e: Dictionary = Game.meta.v2.get("endg", {})
	var s := Cond.end_step()
	if s.is_empty() or int(e.get("said", -1)) < int(e.get("step", 0)):
		return
	if s.has("build"):
		_want_machine(String(s.build), 0)
	for k in s.get("need", {}).keys():
		_want(String(k), float(s.need[k]), 0)
	# pasażerowie sprzedający to, czego brakuje (ołów)
	for p in Game.run.passengers.duplicate():
		if p.need != null and String(p.need.get("kind", "")) == "sell" and _wanted.has(String(p.need.item)):
			Cond.dialog_choose(p.id, "buy")
	_wanted.clear()


var _wanted := {}

## Zdobywa przedmiot jak gracz: przepis z ekwipunku, maszyna (piec, warsztat) albo zakup od pasażera.
func _want(item: String, n: float, depth: int) -> void:
	if depth > 7 or Cond._have_n(item) >= n:
		return
	_wanted[item] = true
	# najpierw przepis, który da się zrobić od razu (np. smar z łoju, gdy nie ma oleju)
	for rc in Ext.recipes():
		if rc.def.out.has(item) and rc.ok:
			Ext.combine(String(rc.def.id))
			return
	for rc in Ext.recipes():
		var def: Dictionary = rc.def
		if not def.out.has(item):
			continue
		if def.has("machine") and not Cond.machine_built(String(def.machine)):
			_want_machine(String(def.machine), depth + 1)
		for t in def.get("tools", {}).keys():
			_want(String(t), float(def.tools[t]), depth + 1)
		for k in def.in.keys():
			_want(String(k), float(def.in[k]), depth + 1)
		return
	var M: Dictionary = Data.v2.get("machines", {})
	for mid in M.keys():
		for def in M[mid]:
			if not (def.get("out", {}) as Dictionary).has(item):
				continue
			if def.has("machine") and not Cond.machine_built(String(def.machine)):
				_want_machine(String(def.machine), depth + 1)
			if Cond.machine_ready(String(mid)) and Cond.machine_start(String(mid), String(def.id)):
				return
			for k in def.get("in", {}).keys():
				_want(String(k), float(def["in"][k]), depth + 1)
			return


func _want_machine(id: String, depth: int) -> void:
	if Cond.machine_built(id) or not Cond.machine_known(id):
		return
	var cost: Dictionary = Cond.machine_def(id).get("cost", {})
	if Ext._have(cost):
		Cond.machine_build(id)
		return
	for k in cost.keys():
		_want(String(k), float(cost[k]), depth + 1)


## Życie 0 (samouczek z duchem): bot robi to, o co prosi napis, i pyta ludzi z wykrzyknikiem;
## kasowanie i podnoszenie z podłogi robi zwykły bot (bot_v2 i klikanie).
func bot_life0() -> void:
	var l: Dictionary = Cond._l0()
	if l.is_empty():
		return
	if Cond.location() == "pokoj" and l.said.has("think1"):
		Cond.set_wagon(0)
	if String(l.get("hint", "")) == "window" and Rng.chance(react * 0.2):
		Ext.toggle_window(-1)
	for p in Game.run.passengers:
		if bool(p.get("l0q", false)) and Rng.chance(react * 0.2):
			Cond.speak(p.id)
			Cond.dialog_choose(p.id, "l0_ask")
	if String(Cond._ft().get("stage", "")) == "ask":
		for p in Game.run.passengers:
			if bool(p.get("ftWoman", false)):
				for opt in ["ft_remember", "ft_lead", "ft_kneel"]:
					Cond.speak(p.id)
					Cond.dialog_choose(p.id, opt)


func bot_demon() -> void:
	var r = Game.run
	var d: Dictionary = r.demon
	match String(d.stage):
		"greet":
			if enddbg and Cond.charge_ready():
				var miss := []
				for t in Game.BASE_TOPICS:
					if not Game.known(t):
						miss.append(t)
				print("  [demon %d min, przystanek %d] canFinal=%s brak tematów: %s" % [int(game_t / 60.0), Data.stop_no(int(r.station)), str(d.canFinal), str(miss)])
			# autorka (25 grudnia): Ładunek tylko na Bone Station (canFinal liczy Game.enter_demon)
			if d.canFinal:
				endlog.append(["Ładunek", int(game_t / 60.0), "przystanek %d" % Data.stop_no(int(r.station))])
			Game.demon_act("final" if d.canFinal else "continue")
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
			if float(r.items.osobliwosci) >= 1.0:
				Game.demon_act("osobliwosc")
			elif Ext.can_give_train():
				Game.demon_act("train")
			else:
				Game.demon_act("body")
		"cards":
			var h := Ext.hand()
			if Ext.cards_left() > 0 and not h.is_empty() and int(d.need) > 0:
				var res := Ext.play_card(h[0].cid)
				xstats.cards += 1
				dmlog.append([Cond.life_no(), int(game_t / 60.0), int(res.get("hpLow", 0.0)) if bool(res.get("reform", false)) else int(Demon.hp()), int(res.get("hpDmg", 0)), 1 if bool(res.get("reform", false)) else 0])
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
		game_t += dt
		if r.over:
			break
		if saveload > 0.0:
			_sl_acc += dt
			if _sl_acc >= saveload and r.phase != "demon" and r.eventId == null:
				_sl_acc = 0.0
				_roundtrip()
				r = Game.run
				m = Game.meta
		# Omdlenie: szybkie rozcieranie liści (człowiek ~7 kliknięć na sekundę)
		var fs: String = Cond.faint().state
		if fs == "warning":
			for k in 2:
				if Rng.chance(0.35):
					Cond.qte_click()
			continue
		if fs == "fainted":
			continue
		if Cond.life0():
			bot_life0()
		# Głodny albo spragniony bot je i pije, co ma (autorka, 18 grudnia)
		for need in ["hunger", "thirst"]:
			if (Cond.hunger() if need == "hunger" else Cond.thirst()) >= 60.0 and Cond.body_use(need):
				v2s[need] = int(v2s.get(need, 0)) + 1
		# Senność (od 2. życia): bot bierze tabletkę z kofeiną, a gdy powieki opadają, idzie spać (z serum, jeśli ma)
		if Cond.sleeping():
			continue
		if Cond.sleepy() >= 70.0 and int(Game.run.v2.meds.get("tabl_kof", 0)) > 0:
			Cond.use_med("tabl_kof")
		if Cond.sleepy() >= 72.0 and Cond.can_act():
			# serum to zastrzyk: sekunda animacji, potem sen do następnego przystanku
			if int(Game.run.v2.meds.get("serum_sen", 0)) > 0 and Cond.use_med("serum_sen"):
				v2s.sleeps += 1
				v2s.sleepSerum += 1
				continue
			Cond.rest()
			if Cond.sleeping():
				v2s.sleeps += 1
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
			bot_end()
		if m.part1Done:
			break
	# życie trwa za długo (limit bota): gracz naciska „Zakończ” (w grze to samo co Game.die("tribute"))
	quit_run = not r.over and not m.part1Done
	if quit_run:
		Game.die("tribute")
	return r


func simulate() -> void:
	Game.meta = Game.new_meta()
	if rich > 0.0:
		var guard := 0
		while Cond.tree_frac() < rich and guard < 1000:
			guard += 1
			Game.meta.echoes = 1000000
			_buy_tree()
		Game.meta.echoes = 0
		# tabela żyć autorki: kartka o maszynie od 11. życia, więc szybki test końca startuje od 11. życia
		Game.meta.loops = maxi(int(Game.meta.loops), int(Cond._rule(["lives", "ending"], 11)) - 1)
		print("Na start drzewko: ", snappedf(Cond.tree_frac(), 0.01))
	var total := 0.0
	print("loop st j min gain why pass ally meat osob click lost seen kn won lostG tree end")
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
			0 if Game.meta.part1Done else (Game.death.gain if Game.death != null else 0), "KONIEC_GRY" if Game.meta.part1Done else (("zakoncz" if quit_run else Game.death.reason) if Game.death != null else "END"),
			r.passengers.size(), Cond.allies().size(), int(r.items.mieso), int(r.items.osobliwosci),
			snappedf(float(Game.S.click), 0.1), lost, Game.meta.story.seen.size(), Game.meta.knowledge.size(),
			r.stats.gamesWon, r.stats.gamesLost, snappedf(Cond.tree_frac(), 0.01), int(Game.meta.get("v2", {}).get("endg", {}).get("step", -1))]
		print(" ".join(row.map(func(x): return str(x))))
	var deck_n: int = Ext.deck().size()
	print("Rozbudowa: ", xstats, " talia=", deck_n)
	print("Wersja 0.2: ", v2s, " banknoty w kolekcji=", Cond.banknote_count(), " cykl=", Cond.cycle())
	print("Koniec gry (krok, minuta całej gry): ", endlog, " Ładunek=", Cond.charge_ready(), " wszystkie tematy=", Game._all_known())
	if saveload > 0.0:
		print("Zapis i wczytanie: %d razy, różnice typów: %s" % [_sl_n, str(_sl_diffs)])
	var evs := []
	for k in evn.keys():
		evs.append("%s %d (od %d.)" % [k, evn[k], ev_life[k]])
	var dml := {}
	for q in dmlog:
		var e: Dictionary = dml.get(q[0], {"karty": 0, "min": 10500, "obrażenia": 0, "35%": 0, "minuty": []})
		e.karty += 1
		e.min = mini(int(e.min), int(q[2]))
		e["obrażenia"] += int(q[3])
		if int(q[4]) == 1:
			e["35%"] += 1
			e.minuty.append(int(q[1]))
		dml[q[0]] = e
	print("Życie demona (życie konduktora: karty, najmniej życia, obrażenia, ile razy spadło do 35% i w której minucie gry): ", dml)
	evs.sort()
	print("Zdarzenia: ", ", ".join(evs))
	print("Łącznie jazdy: %d min, koniec gry: %s, zdrady: %d, Punkty: %d" % [int(total / 60.0), str(Game.meta.part1Done), betrayals, int(Game.meta.totalEchoes)])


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
	var photo_ok: bool = not Cond.photo_ok(Game.run.passengers[0]) or Game.photo(pid)
	Game.resume()
	for i in 100:
		Game.tick(0.1)
	print("SELFTEST load=%s pass %d->%d id_int=%s look_int=%s photo=%s phase=%s station=%s" % [str(ok), before, after, str(t1), str(t2), str(photo_ok), Game.run.phase, str(Game.run.station)])
	Save.wipe()


## Zapis do JSON i wczytanie jak w Save.load_slot, bez dysku; potem gra toczy się dalej na wczytanych danych.
func _roundtrip() -> void:
	_sl_n += 1
	var old_run = Game.run
	var old_meta = Game.meta
	var data = Save._normalize(JSON.parse_string(Save.serialize()), "")
	var blank := Game.new_meta()
	for k in data.meta.keys():
		blank[k] = data.meta[k]
	Game.meta = blank
	Game.run = data.get("run")
	Game.death = null
	_tdiff(old_run, Game.run, "run")
	_tdiff(old_meta, Game.meta, "meta")
	Game.resume()


func _tdiff(a, b, path: String) -> void:
	var ta := typeof(a)
	var tb := typeof(b)
	if ta == TYPE_DICTIONARY and tb == TYPE_DICTIONARY:
		for k in a.keys():
			if typeof(k) != TYPE_STRING and typeof(k) != TYPE_STRING_NAME:
				_tnote("klucz %s w %s" % [type_string(typeof(k)), _pat(path)])
				continue
			if not b.has(k):
				_tnote("brak " + _pat(path + "." + String(k)))
				continue
			_tdiff(a[k], b[k], path + "." + String(k))
		return
	if ta == TYPE_ARRAY and tb == TYPE_ARRAY:
		for i in mini(a.size(), b.size()):
			_tdiff(a[i], b[i], path + "[]")
		return
	if ta != tb and not (ta == TYPE_STRING_NAME and tb == TYPE_STRING):
		_tnote("%s: %s->%s" % [_pat(path), type_string(ta), type_string(tb)])


func _pat(path: String) -> String:
	var re := RegEx.new()
	re.compile("\\.[0-9]+")
	return re.sub(path, ".#", true)


func _tnote(k: String) -> void:
	_sl_diffs[k] = int(_sl_diffs.get(k, 0)) + 1
