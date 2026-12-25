# EXT_READY
extends Node
## Rozbudowa gry (EXPANSION.md): podróż między stacjami, szacunek, ekwipunek i łączenie, okno, bilety,
## gapowicze, incydenty, rozmowy, zdrajcy i więzienie, nauka (ubytki, fiolki, budowy), karty i gra kartami.
## Stan: Game.run.x i Game.meta.x. Istniejąca logika w game.gd woła tu tylko punktowe haki.

const DECK_MAX := 40
const HAND := 5
const PLAYS := 2
const CARD_VALUE := 1500.0
const INV_BASE := 6
const MAX_TICKETS := 3
const STASIS_STATIONS := 6


func _ready() -> void:
	Bus.gain.connect(_on_gain)


# =====================================================================
# Stan
# =====================================================================

func _ensure_meta() -> void:
	var m: Dictionary = Game.meta
	if not m.has("x") or typeof(m.x) != TYPE_DICTIONARY:
		m.x = {}
	var defs := {"deck": [], "places": {}, "invSeen": false, "asked": 0, "cid": 1}
	for k in defs.keys():
		if not m.x.has(k):
			m.x[k] = defs[k]


func ensure() -> void:
	_ensure_meta()
	var r = Game.run
	if r == null:
		return
	if not r.has("x") or typeof(r.x) != TYPE_DICTIONARY:
		r.x = {}
	var x: Dictionary = r.x
	var defs := {
		"respect": 30.0, "inv": {}, "invOpen": bool(Game.meta.x.invSeen) or Game.mu("x_inv") > 0, "pt": 0,
		"window": {"open": false, "threat": 0.0, "threatOn": false, "threatWorld": "", "attackT": 0.0, "cool": 25.0, "nextFly": 3.0},
		"flyers": [], "kids": [], "incidents": [], "caught": [], "bound": [], "prison": [], "deficits": {},
		"heart": "ok", "tempo": 1.0, "cardsPlayed": 0, "cardFree": 0, "hand": [], "cardPool": 0.0, "talked": {},
		"timers": {"ticket": 4.0, "stow": 40.0, "incident": 25.0, "traitor": 45.0},
	}
	for k in defs.keys():
		if not x.has(k):
			x[k] = defs[k]
	for p in r.passengers:
		decorate_passenger(p, true)
	Cond.ensure()


func _x():
	var r = Game.run
	if r == null:
		return null
	if not r.has("x"):
		ensure()
	return r.x


func _c() -> Dictionary:
	return Data.x.get("c", {})


func _lines(path: Array) -> Array:
	var v = _c()
	for k in path:
		if typeof(v) != TYPE_DICTIONARY or not v.has(k):
			return []
		v = v[k]
	return v if typeof(v) == TYPE_ARRAY else []


func _line(path: Array, fallback: String) -> String:
	var l := _lines(path)
	return String(Rng.pick(l)) if not l.is_empty() else fallback


func _log(text: String, kind: String = "info") -> void:
	Bus.log_msg.emit(text, kind)


func _ev(kind: String, info: Dictionary) -> void:
	Bus.x_event.emit(kind, info)


func respect() -> float:
	var x = _x()
	return float(x.respect) if x != null else 30.0


func _respect(delta: float) -> void:
	var x = _x()
	if x == null or delta == 0.0:
		return
	# Zaufanie (drzewko): szacunek rośnie szybciej i spada wolniej
	var lvl := Game.mu("v_respect")
	delta *= (1.0 + 0.25 * lvl) if delta > 0.0 else maxf(0.2, 1.0 - 0.2 * lvl)
	x.respect = clampf(float(x.respect) + delta, 0.0, 100.0)
	_ev("respect", {"delta": delta})


func _pt(n: int) -> void:
	var x = _x()
	if x != null:
		x.pt = int(x.pt) + n


func _on_gain(g: Dictionary) -> void:
	if Game.run == null or Game.run.over:
		return
	match String(g.get("source", "")):
		"click":
			_pt(1)
		"kill":
			if g.get("byPlayer", false):
				_pt(2)
		"loot":
			_pt(1)


# =====================================================================
# Haki wołane z game.gd
# =====================================================================

func calc_hook(S: Dictionary) -> void:
	S.qty = float(S.qty) * (1.0 + 0.1 * Game.mu("x_collect"))
	S.click = float(S.click) * (1.0 + 0.05 * Game.mu("x_explore"))
	S.autoPower = maxf(1.0, float(S.click) * 0.4)
	S.dmg = 1.0 + Game.gear_lvl("wnyki") + sqrt(float(S.click)) * 0.5
	S.stopDur = float(S.stopDur) + 2.0 * Game.mu("x_stop")
	S.fareMul = float(S.fareMul) * (1.0 + respect() / 200.0)
	Cond.calc_hook(S)


func leg_duration(base: float) -> float:
	var v := base
	var l := Game.mu("x_variance")
	if l > 0:
		v = Rng.irange(22 - 3 * l, 34 + 5 * l) * float(Game.S.legMul)
	var x = _x()
	if x != null:
		v *= float(x.tempo)
	return v


func stop_loot_bonus() -> int:
	return 2 * Game.mu("x_explore")


func on_stop(_fare: float) -> void:
	if respect() >= 60.0:
		Game.add_passengers(1)


func on_arrive(_kind: String) -> void:
	var r = Game.run
	var x = _x()
	if x == null:
		return
	x.window.open = false
	x.window.threat = 0.0
	x.window.threatOn = false
	x.flyers.clear()
	x.kids.clear()
	for inc in x.incidents:
		for p in r.passengers:
			if int(p.drunk) == int(inc.id):
				p.drunk = 0
			if int(p.fight) == int(inc.id):
				p.fight = 0
	x.incidents.clear()
	_progress_deficits()
	if not x.invOpen and int(r.station) >= 3:
		_unlock_inv()


func on_black(came: int) -> void:
	var r = Game.run
	if r == null or came <= 0:
		return
	var n: int = r.passengers.size()
	for i in range(maxi(0, n - came), n):
		# Prompt 7: niski szacunek to więcej zdrajców, ale nigdy więcej niż 6 naraz
		if Rng.chance(0.1 * maxf(0.2, 1.0 - 0.15 * Game.mu("v_traitors")) * Cond.traitor_mul()):
			Cond.make_traitor(r.passengers[i], "black")


func on_depart() -> void:
	pass


func on_leave_demon() -> void:
	var x = _x()
	if x == null:
		return
	x.pt = 0
	x.cardsPlayed = 0
	x.cardFree = 0
	x.hand = []
	x.cardPool = 0.0
	x.lastFac = ""


func random_place() -> String:
	var pl := _lines(["places"])
	return String(Rng.pick(pl).id) if not pl.is_empty() else ""


func decorate_passenger(p: Dictionary, only_missing: bool = false) -> void:
	var d := {"ticket": false, "stow": null, "traitor": false, "drunk": 0, "fight": 0, "traitorHint": false}
	if not only_missing or not p.has("home"):
		p.home = random_place()
	dress_faction(p)
	for k in d.keys():
		if not only_missing or not p.has(k):
			p[k] = d[k]


## Odpowiedź autorki (pkt 17): ubrania pasażera pasują do mody frakcji jego domu (kolory i wzory w Sprites.FASHION).
## Lód lubi duże kapelusze.
func dress_faction(p: Dictionary) -> void:
	if typeof(p.get("look")) != TYPE_DICTIONARY:
		return
	var fac := ""
	for pl in _lines(["places"]):
		if String(pl.get("id", "")) == String(p.get("home", "")):
			fac = String(pl.get("faction", ""))
			break
	if fac == "" or String(p.look.get("fac", "")) == fac:
		return
	p.look.fac = fac
	if fac == "lod" and int(p.look.get("hat", -1)) < 0 and int(p.look.get("era", 0)) != 9 and Rng.chance(0.5):
		p.look.hat = Rng.irange(0, 3)


func decorate_view_passenger(e: Dictionary, p: Dictionary) -> void:
	e.ticket = bool(p.get("ticket", false))
	e.stow = p.get("stow") != null
	e.drunk = int(p.get("drunk", 0)) != 0
	e.fight = int(p.get("fight", 0)) != 0
	e.traitorHint = bool(p.get("traitorHint", false))


func view_x() -> Dictionary:
	var x = _x()
	if x == null:
		return {"window": {"open": false, "threat": 0.0, "threatWorld": "", "attack": 0.0}, "flyers": [], "kids": [], "respect": 30.0, "pt": 0}
	var w: Dictionary = x.window
	return {
		"window": {"open": w.open, "threat": float(w.threat), "threatWorld": w.threatWorld, "attack": clampf(float(w.attackT), 0.0, 1.0)},
		"flyers": x.flyers, "kids": x.kids, "respect": float(x.respect), "pt": int(x.pt),
	}


# =====================================================================
# Pętla podróży
# =====================================================================

func tick(dt: float) -> void:
	var r = Game.run
	var x = _x()
	if x == null:
		return
	if not x.invOpen and int(r.stats.clicks) >= 60:
		_unlock_inv()
	if r.phase == "travel":
		_tick_travel(dt)
	_tick_flyers(dt)
	_tick_kids(dt)
	_tick_incidents(dt)
	if float(x.window.attackT) > 0.0:
		x.window.attackT = float(x.window.attackT) - dt


func _free_passengers() -> Array:
	var out := []
	for p in Game.run.passengers:
		if not p.ticket and p.stow == null and int(p.drunk) == 0 and int(p.fight) == 0 and Cond.pax_visible(p) and not bool(p.get("freeRide", false)) and not bool(p.get("bear", false)):
			out.append(p)
	return out


func _tick_travel(dt: float) -> void:
	var r = Game.run
	var x: Dictionary = r.x
	var t: Dictionary = x.timers

	# Bilety do skasowania
	t.ticket = float(t.ticket) - dt
	if t.ticket <= 0.0:
		t.ticket = 4.0 + Rng.next() * 5.0
		var open_n := 0
		for p in r.passengers:
			if p.ticket:
				open_n += 1
		var free := _free_passengers()
		if open_n < MAX_TICKETS * Cond.wagons() and not free.is_empty() and not Cond.tickets_paused():
			var tp: Dictionary = Rng.pick(free)
			tp.ticket = true

	# Gapowicze
	t.stow = float(t.stow) - dt
	if t.stow <= 0.0:
		t.stow = 35.0 + Rng.next() * 35.0
		var free2 := []
		for fp in _free_passengers():
			if bool(fp.get("gapa", false)) and not Cond.pax_special(fp):
				free2.append(fp)
		var stories := stow_pool()
		if not free2.is_empty() and not stories.is_empty():
			var p: Dictionary = Rng.pick(free2)
			p.stow = Rng.pick(stories).id
			_ev("stow", {"pid": p.id})
			_log("%s nie ma biletu." % p.name, "info")

	# Incydenty
	t.incident = float(t.incident) - dt
	if t.incident <= 0.0:
		t.incident = 18.0 + Rng.next() * 17.0
		_spawn_incident()

	# Ukryci zdrajcy
	t.traitor = float(t.traitor) - dt
	if t.traitor <= 0.0:
		# odpowiedź autorki: pod koniec gry zdrajcy atakują częściej
		t.traitor = (30.0 + Rng.next() * 20.0) * (1.0 + 0.15 * Game.mu("v_traitors")) / Cond.end_attack_mul()
		_traitor_act()

	_tick_window(dt)


func _night() -> bool:
	return Cond.night()


func _tick_window(dt: float) -> void:
	var r = Game.run
	var w: Dictionary = r.x.window
	# Zagrożenie nadciąga niezależnie od tego, czy okno jest otwarte: gracz uczy się je czytać
	if not w.threatOn:
		w.cool = float(w.cool) - dt
		if w.cool <= 0.0:
			w.threatOn = true
			w.threat = 0.0
			w.threatWorld = Data.station_at(Game.next_station_n()).world
			if w.open:
				_ev("window", {"event": "threat", "text": _line(["window", "threat", w.threatWorld], "Coś zbliża się do okien.")})
	else:
		# Czujne okno (drzewko): zagrożenie widać dłużej, a atak bywa chybiony
		w.threat = float(w.threat) + dt / (5.0 + 1.5 * Game.mu("v_window"))
		if w.threat >= 1.0:
			if w.open and not Rng.chance(0.12 * Game.mu("v_window")):
				_attack()
			else:
				_ev("window", {"event": "thud", "text": _line(["window", "thud"], "Coś uderza w zamkniętą szybę i odpada.")})
				Bus.sfx.emit("thunk")
			w.threatOn = false
			w.threat = 0.0
			var cool := 25.0 + Rng.next() * 25.0
			if _night():
				cool *= 0.7
			if Data.station_at(Game.next_station_n()).kind == "black":
				cool *= 0.7
			w.cool = cool
	# Otwarte okno wpuszcza ptaki i liście
	if w.open:
		w.nextFly = float(w.nextFly) - dt
		if w.nextFly <= 0.0:
			w.nextFly = 3.0 + Rng.next() * 4.0
			if Rng.chance(Cond.window_note_chance()):
				_spawn_flyer("note")
			else:
				_spawn_flyer("bird" if Rng.chance(0.6) else "leaf")


func _attack() -> void:
	var r = Game.run
	var w: Dictionary = r.x.window
	w.attackT = 1.2
	w.open = false
	var text := _line(["window", "attack"], "Coś wdziera się przez okno.")
	var roll := Rng.next()
	var takeable := []
	for q in r.passengers:
		# osoby z fabuły znikają tylko z decyzji gracza (danina), inaczej przepadłyby ich sceny i zdania
		if not Cond.pax_special(q):
			takeable.append(q)
	if roll < 0.4 and not takeable.is_empty():
		var p: Dictionary = Rng.pick(takeable)
		Cond.people_gone(p)
		r.passengers.erase(p)
		text += " Zabiera: %s." % p.name
		_respect(-3.0)
	elif roll < 0.7 and not r.x.inv.is_empty():
		var k: String = Rng.pick(r.x.inv.keys())
		var n := ceilf(float(r.x.inv[k]) * 0.5)
		_inv_take(k, n)
		text += " Znika: %s ×%s." % [Data.item_name(k), Pal.fmt(n)]
	else:
		for i in 2:
			Game.spawn_vermin()
		text += " Do wagonu wpadają zwierzęta."
	_respect(-2.0)
	Cond.add_pech("window")
	_ev("window", {"event": "attack", "text": text})
	_log(text, "bad")
	Bus.sfx.emit("bad")


func toggle_window(_i: int = -1) -> void:
	var r = Game.run
	var x = _x()
	# życie 0: okno otwiera się też na 5. przystanku (samouczek)
	if x == null or (r.phase != "travel" and not (Cond.life0() and Cond.l0_reached("win"))) or r.over:
		return
	if not x.window.open and Cond.window_jammed():
		_log("Okno ani drgnie." if bool(x.window.get("jamQuiet", false)) else Cond.say_line(["traitors", "windowJam"], "Okno ani drgnie."), "bad")
		Bus.sfx.emit("bad")
		return
	x.window.open = not x.window.open
	if x.window.open:
		Cond.l0_on("window")
	_ev("window", {"event": "open" if x.window.open else "close", "text": _line(["window", "open"], "Otwierasz okno. Wpada zimne powietrze.") if x.window.open else "Zamykasz okno."})
	Bus.sfx.emit("door")


func window() -> Dictionary:
	var x = _x()
	if x == null:
		return {"open": false, "threat": 0.0, "warn": false}
	return {"open": x.window.open, "threat": float(x.window.threat), "warn": x.window.threatOn and float(x.window.threat) > 0.0}


func _spawn_flyer(kind: String) -> void:
	var x: Dictionary = Game.run.x
	var win := Rng.irange(0, 3)
	x.flyers.append({"id": Game.next_uid(), "kind": kind, "u": 0.1 + 0.27 * win + Rng.next() * 0.08, "w": 0.25 + Rng.next() * 0.15,
		"vx": (Rng.next() - 0.5) * 0.3, "vy": 0.04 + Rng.next() * 0.06 if kind == "leaf" else (Rng.next() - 0.5) * 0.1, "ttl": 7.0})
	if kind == "bird":
		_log(_line(["window", "bird"], "Przez okno wlatuje ptak."), "info")
	elif kind == "note":
		x.flyers[x.flyers.size() - 1].ttl = 9.0
		_log("Za oknem łopocze kartka zapisana cudzym pismem. Złap ją!", "good")


func _tick_flyers(dt: float) -> void:
	var fl: Array = Game.run.x.flyers
	for i in range(fl.size() - 1, -1, -1):
		var f: Dictionary = fl[i]
		f.ttl = float(f.ttl) - dt
		f.u = float(f.u) + float(f.vx) * dt
		f.w = float(f.w) + float(f.vy) * dt
		if f.kind == "bird":
			f.vy = clampf(float(f.vy) + (Rng.next() - 0.5) * 0.2 * dt, -0.12, 0.12)
		if f.u < 0.03 or f.u > 0.97:
			f.vx = -float(f.vx)
			f.u = clampf(float(f.u), 0.03, 0.97)
		if f.w < 0.08 or f.w > 0.95:
			f.vy = -float(f.vy) * 0.5
			f.w = clampf(float(f.w), 0.08, 0.95)
		if f.ttl <= 0.0:
			fl.remove_at(i)


func click_flyer(id, x, y) -> void:
	var r = Game.run
	if r == null or r.over:
		return
	if Cond.collect_blocked():
		Cond.blocked_note()
		return
	var fl: Array = r.x.flyers
	for i in fl.size():
		var f: Dictionary = fl[i]
		if f.id != id:
			continue
		fl.remove_at(i)
		if f.kind == "note":
			Cond.collect_window_note()
			_pt(2)
			return
		if f.kind == "bird":
			# Każda decyzja ma konsekwencje: zabicie ptaka, gdy masz mięso, przynosi pecha
			if float(r.items.mieso) >= 1.0:
				Cond.add_pech("bird", 3)   # po cichu (autorka, 19 grudnia)
			var n := float(Rng.irange(10, 20)) * float(Game.S.meatMul)
			Game.add("mieso", n)
			Bus.gain.emit({"item": "mieso", "n": n, "x": x, "y": y, "kind": "meat", "source": "kill", "byPlayer": true, "u": f.u, "v": 0.5})
		else:
			var n2 := float(Rng.irange(1, 3))
			if _inv_add("lisc", n2):
				Bus.gain.emit({"item": "lisc", "n": n2, "x": x, "y": y, "kind": "item", "source": "loot", "u": f.u, "v": 0.5})
		_pt(2)
		return


# =====================================================================
# Bilety i gapowicze
# =====================================================================

func _passenger(pid) -> Dictionary:
	for p in Game.run.passengers:
		if p.id == pid:
			return p
	return {}


func punch(pid, x, y) -> void:
	var r = Game.run
	if r == null or r.over:
		return
	var p := _passenger(pid)
	if p.is_empty() or not p.ticket:
		return
	p.ticket = false
	# pierwsze kasowanie gołą ręką, po rozebraniu maszynki: konduktor rozumie, jak zabiła kobieta z pierwszego testu (myśl raz na grę)
	if Cond.device_apart():
		Cond.think("t46")
	# Dioda kasownika (autorka, 17 grudnia): tylko skasowany (zielona) albo nie (czerwona: gapowicz, nie oddał sekundy życia)
	var kind := Cond.ticket_kind(p)
	Cond.show_led(kind)
	if kind == "none" and Cond.stow_from_ticket(p):
		r.stats.tickets = int(r.stats.get("tickets", 0)) + 1
		Bus.sfx.emit("bad")
		return
	# Bilet to nie papierek, tylko sekunda życia pasażera (bilet tam i z powrotem)
	Cond.add_energy(1)
	r.stats.tickets = int(r.stats.get("tickets", 0)) + 1
	_respect(0.5)
	_pt(5)
	var g := {"item": "energia", "n": 1, "x": x, "y": y, "kind": "energy", "source": "energy", "pid": pid}
	if x == null and Cond.location() == "wagon":
		g.u = clampf(0.08 + float(int(p.get("seat", 0)) % 12) * 0.075, 0.05, 0.95)
		g.v = 0.55
	Bus.gain.emit(g)
	Bus.sfx.emit("punch")


## Historie do losowania dla nowego gapowicza: bez wyłączonych ("off": true), bo przeczą decyzjom autorki.
## Wyłączone zostają w pliku, żeby stary zapis z takim p.stow dalej działał (stow_story, judge).
func stow_pool() -> Array:
	var out := []
	for s in _lines(["stowaways"]):
		if typeof(s) == TYPE_DICTIONARY and not bool(s.get("off", false)):
			out.append(s)
	return out


func stow_story(pid) -> Dictionary:
	var p := _passenger(pid)
	if p.is_empty() or p.stow == null:
		return {}
	for s in _lines(["stowaways"]):
		if s.id == p.stow:
			if not p.has("hunch"):
				p.hunch = _hunch(bool(s.get("honest", true)))
			return {"pid": pid, "name": p.name, "look": p.look, "story": s.story, "id": s.id, "hunch": p.hunch}
	return {}


## Barmańskie oko: lata za barem nauczyły gracza słuchać ludzi. Przeczucie trafia w ok. 70% razy.
func _hunch(honest: bool) -> String:
	var lines: Dictionary = Data.story.get("barman", {})
	var roll := Rng.next()
	var kind := "unsure"
	if roll < 0.7:
		kind = "honest" if honest else "liar"
	elif roll < 0.9:
		kind = "liar" if honest else "honest"
	var l: Array = lines.get(kind, [])
	if l.is_empty():
		return {"honest": "Słyszałeś takich za barem. Ten chyba mówi prawdę.", "liar": "Za barem tak brzmieli ci, którzy nie płacili. Coś tu nie gra.", "unsure": "Nie umiesz go rozgryźć."}[kind]
	return String(Rng.pick(l))


func judge(pid, let_pass: bool) -> Dictionary:
	var r = Game.run
	var p := _passenger(pid)
	if p.is_empty() or p.stow == null:
		return {}
	var story: Dictionary = {}
	for s in _lines(["stowaways"]):
		if s.id == p.stow:
			story = s
	var honest: bool = story.get("honest", true)
	p.stow = null
	p.gapa = false
	var res := {"honest": honest, "text": ""}
	if let_pass:
		if honest:
			_respect(3.0)
			_pt(10)
			# odpowiedź autorki: bez opisu tego, co gracz sam zrobił (przepuścił, wyrzucił)
			res.text = ""
		else:
			Cond.make_traitor(p, "stow")
			res.text = ""
		# Prompt 7: brakującą sekundę życia trzeba spłacić demonowi (mięsem albo czasem na zbieranie)
		res.deal = Cond.stow_deal(p)
		res.text = (String(res.text) + " " + String(res.deal)).strip_edges()
	else:
		Cond.people_gone(p)
		r.passengers.erase(p)
		# odpowiedź autorki: bez narracji po wyrzuceniu pasażera (bez „prawdy” i bez zdania o pieniądzach; pieniądze zostają)
		# wyrzucenie gapowicza nie ma żadnych skutków ze strony demona; ludzie w wagonie mają swoje zdanie
		if honest:
			_respect(-6.0)
			res.text = ""
		else:
			_respect(4.0)
			_pt(10)
			var cash := float(Rng.irange(8, 20))
			Game.add("pieniadze", cash)
	_ev("judge", res)
	return res


# =====================================================================
# Incydenty: pijący, kłótnie, dzieci
# =====================================================================

func _spawn_incident() -> void:
	var r = Game.run
	var x: Dictionary = r.x
	if x.incidents.size() >= 3:
		return
	var roll := Rng.next()
	var free := _free_passengers()
	if roll < 0.35 and not free.is_empty():
		var p: Dictionary = Rng.pick(free)
		var iid := Game.next_uid()
		p.drunk = iid
		x.incidents.append({"id": iid, "kind": "drunk", "pids": [p.id], "t": 0.0, "maxT": 25.0})
		_log("%s: %s" % [p.name, _line(["incidents", "drunk"], "Ktoś zaczyna pić z butelki.")], "info")
	elif roll < 0.65 and free.size() >= 2:
		var traitors := []
		for p in free:
			if p.traitor:
				traitors.append(p)
		var a: Dictionary = Rng.pick(traitors) if not traitors.is_empty() and Rng.chance(0.5) else Rng.pick(free)
		var b: Dictionary = a
		var guard := 0
		while b == a and guard < 10:
			b = Rng.pick(free)
			guard += 1
		if b == a:
			return
		_start_fight(a, b)
	else:
		var iid2 := Game.next_uid()
		var kids := []
		for i in Rng.irange(2, 3):
			var kid := {"id": Game.next_uid(), "u": Rng.next(), "vx": (0.18 + Rng.next() * 0.12) * (1.0 if Rng.chance(0.5) else -1.0), "sat": false, "t": 0.0, "inc": iid2, "need": maxi(1, 3 - Game.mu("v_kids"))}
			x.kids.append(kid)
			kids.append(kid.id)
		x.incidents.append({"id": iid2, "kind": "kids", "pids": kids, "t": 0.0, "maxT": 22.0})
		_log(_line(["incidents", "kids"], "Dzieci biegają przejściem."), "info")


func _start_fight(a: Dictionary, b: Dictionary) -> void:
	var iid := Game.next_uid()
	a.fight = iid
	b.fight = iid
	Game.run.x.incidents.append({"id": iid, "kind": "fight", "pids": [a.id, b.id], "t": 0.0, "maxT": 20.0})
	_log("%s i %s: %s" % [a.name, b.name, _line(["incidents", "fight"], "kłócą się coraz głośniej.")], "info")


func _tick_incidents(dt: float) -> void:
	var r = Game.run
	var x: Dictionary = r.x
	for i in range(x.incidents.size() - 1, -1, -1):
		var inc: Dictionary = x.incidents[i]
		inc.t = float(inc.t) + dt
		if inc.t < float(inc.maxT):
			continue
		x.incidents.remove_at(i)
		_ignored(inc)


func _ignored(inc: Dictionary) -> void:
	var r = Game.run
	match String(inc.kind):
		"drunk":
			var p := _passenger(inc.pids[0])
			if not p.is_empty():
				p.drunk = 0
				var others := _free_passengers()
				others.erase(p)
				if not others.is_empty() and r.phase == "travel":
					_start_fight(p, Rng.pick(others))
			_respect(-2.0)
		"fight":
			for pid in inc.pids:
				var q := _passenger(pid)
				if not q.is_empty():
					q.fight = 0
			# osoby z fabuły (np. obłąkaniec) znikają tylko z decyzji gracza: z kłótni z nimi wysiada ten drugi
			var outs: Array = inc.pids.filter(func(pid): return not Cond.pax_special(_passenger(pid)))
			var leaver: Dictionary = {}
			if not outs.is_empty():
				leaver = _passenger(Rng.pick(outs))
			if not leaver.is_empty():
				Cond.people_gone(leaver)
				r.passengers.erase(leaver)
				_log("%s wysiada z rozbitym nosem i nie wraca." % leaver.name, "bad")
			_respect(-5.0)
		"kids":
			var x: Dictionary = r.x
			for k in x.kids.duplicate():
				if k.inc == inc.id:
					x.kids.erase(k)
			var lost := float(r.items.kartki) * 0.05
			Game.add("kartki", -lost)
			_respect(-3.0)
			Cond.on_kids_ignored()
	_log(_line(["incidents", "ignored"], "Nikt nie zareagował. Wagon to zapamięta."), "bad")


func _resolve(inc: Dictionary, x, y) -> void:
	var r = Game.run
	r.x.incidents.erase(inc)
	for pid in inc.pids:
		var p := _passenger(pid)
		if not p.is_empty():
			p.drunk = 0
			p.fight = 0
	_pt(8)
	match String(inc.kind):
		"drunk":
			_respect(2.0)
			if _inv_add("butelka", 1):
				Bus.gain.emit({"item": "butelka", "n": 1, "x": x, "y": y, "kind": "item", "source": "loot"})
			_log(_line(["incidents", "drunkTaken"], "Zabierasz butelkę."), "good")
		"fight":
			_respect(3.0)
			_log(_line(["incidents", "fightStopped"], "Rozdzielasz kłócących się."), "good")
		"kids":
			_respect(1.0)
			_log(_line(["incidents", "kidsSat"], "Dzieci siedzą. Na chwilę."), "good")
	Bus.sfx.emit("good")


func _incident_by(id) -> Dictionary:
	for inc in Game.run.x.incidents:
		if inc.id == id:
			return inc
	for inc in Game.run.x.incidents:
		for pid in inc.pids:
			if pid == id:
				return inc
	return {}


## id: id incydentu albo pasażera (pijący, kłótnia).
func click_incident(id, x, y) -> void:
	var r = Game.run
	if r == null or r.over:
		return
	var inc := _incident_by(id)
	if inc.is_empty() or inc.kind == "kids":
		return
	_resolve(inc, x, y)


func use_herbata_on(iid) -> bool:
	var inc := _incident_by(iid)
	if inc.is_empty() or inv_count("herbata") < 1.0:
		return false
	_inv_take("herbata", 1)
	_respect(2.0)
	_resolve(inc, null, null)
	return true


func _tick_kids(dt: float) -> void:
	var x: Dictionary = Game.run.x
	for i in range(x.kids.size() - 1, -1, -1):
		var k: Dictionary = x.kids[i]
		k.t = float(k.t) + dt
		if k.sat:
			if k.t > 1.5:
				x.kids.remove_at(i)
			continue
		k.u = float(k.u) + float(k.vx) * dt
		if k.u < 0.02 or k.u > 0.98:
			k.vx = -float(k.vx)
			k.u = clampf(float(k.u), 0.02, 0.98)


func click_kid(id, x, y) -> void:
	var r = Game.run
	if r == null or r.over:
		return
	for k in r.x.kids:
		if k.id != id or k.sat:
			continue
		k.need = int(k.get("need", 1)) - 1
		if int(k.need) > 0:
			_pt(1)
			Bus.sfx.emit("tap")
			return
		k.sat = true
		k.t = 0.0
		_pt(3)
		_respect(0.5)
		var inc := _incident_by(k.inc)
		if not inc.is_empty():
			var all_sat := true
			for k2 in r.x.kids:
				if k2.inc == inc.id and not k2.sat:
					all_sat = false
			if all_sat:
				_resolve(inc, x, y)
		return


# =====================================================================
# Rozmowy
# =====================================================================

func can_talk(pid) -> bool:
	var r = Game.run
	if r == null or r.over:
		return false
	return int(r.x.talked.get(str(pid), -1)) != int(r.station)


func faction_of(place_id: String) -> String:
	var idx: Dictionary = Data.x.get("place_index", {})
	return String(idx[place_id].faction) if idx.has(place_id) else ""


func _hidden_traitors() -> Array:
	var out := []
	for p in Game.run.passengers:
		if p.traitor:
			out.append(p)
	return out


func talk(pid) -> Dictionary:
	var r = Game.run
	var p := _passenger(pid)
	if p.is_empty() or not can_talk(pid):
		return {}
	r.x.talked[str(pid)] = int(r.station)
	_pt(4)
	_respect(0.5)
	var res := {"pid": pid, "name": p.name, "kind": "chatter", "text": ""}
	if p.traitor:
		res.kind = "evasive"
		res.text = _line(["talk", "evasive"], "Takich rzeczy się nie pamięta.")
	else:
		var roll := Rng.next()
		var idx: Dictionary = Data.x.get("place_index", {})
		if roll < 0.4 and idx.has(String(p.home)):
			var pl: Dictionary = idx[p.home]
			Game.meta.x.places[pl.id] = true
			res.kind = "home"
			res.place = pl.id
			res.faction = pl.faction
			res.text = _line(["talk", "home"], "Pochodzę z {place}, {where}.").replace("{place}", pl.name).replace("{where}", pl.where)
		elif roll < 0.6:
			var fac := faction_of(String(p.home))
			if fac == "":
				fac = Rng.pick(Data.x.factions).id
			res.kind = "lore"
			res.faction = fac
			res.text = _line(["factionLore", fac], "Mówi o żywiołach swojego świata.")
		elif roll < 0.75:
			var tr := _hidden_traitors()
			if not tr.is_empty() and respect() >= 40.0:
				var t: Dictionary = Rng.pick(tr)
				t.traitorHint = true
				res.kind = "rumor"
				res.text = _line(["talk", "rumor"], "Uważaj na {name}.").replace("{name}", t.name)
			else:
				res.kind = "rumor"
				res.text = _line(["talk", "rumorVague"], "Ktoś tu nie jest tym, za kogo się podaje.")
		else:
			res.text = _line(["talk", "chatter"], "Mówi o pogodzie, której nie widać za oknem.")
		Cond.on_talk(res)
	_ev("talk", res)
	return res


# =====================================================================
# Zdrajcy, związani, więzienie
# =====================================================================

func accuse(pid) -> bool:
	# Prompt 31: zdrajcy są dopiero w swoim życiu (v2_rules.lives.traitors); wcześniej nie ma kogo oskarżać (bez kary szacunku)
	if not Cond.life_ok("traitors"):
		return false
	var r = Game.run
	var p := _passenger(pid)
	if p.is_empty() or bool(p.get("scientist", false)):
		return false
	if p.traitor:
		Cond.tale_traitor(p)
		Cond.people_gone(p)
		r.passengers.erase(p)
		Cond.journal_traitor(p)
		caught_add(p, "passenger")
		_respect(3.0)
		Bus.sfx.emit("good")
		return true
	_respect(-8.0)
	_log(_line(["traitor", "accuseWrong"], "Pomyłka."), "bad")
	Bus.sfx.emit("bad")
	return false


func caught_add(w: Dictionary, from: String) -> void:
	var x = _x()
	if x == null:
		return
	var t := {"id": w.id, "name": w.name, "look": (w.look if w.has("look") else {}).duplicate(), "from": from, "asked": -1}
	x.caught.append(t)
	_log(_line(["traitor", "caught"], "Zdrajca złapany."), "good")
	_ev("caught", {"id": w.id, "name": w.name})
	Cond.think("t15")


func caught() -> Array:
	var x = _x()
	return x.caught if x != null else []


func bind_cost_ok() -> bool:
	return inv_count("sznur") >= 1.0 or float(Game.run.items.kable) >= 3.0


func _pay_bind() -> bool:
	if inv_count("sznur") >= 1.0:
		_inv_take("sznur", 1)
		return true
	if float(Game.run.items.kable) >= 3.0:
		Game.add("kable", -3)
		return true
	return false


func prison_cap() -> int:
	if Game.run == null:
		return 0
	return 2 * Game.part_l("wiezienie")


func decide(id, what: String) -> bool:
	var x = _x()
	if x == null:
		return false
	var t := {}
	var from_prison := false
	for c in x.caught:
		if c.id == id:
			t = c
	if t.is_empty():
		for c in x.prison:
			if c.id == id:
				t = c
				from_prison = true
	if t.is_empty():
		return false
	match what:
		"bind":
			if not from_prison and not _pay_bind():
				return false
			x.bound.append(t)
		"prison":
			if from_prison or x.prison.size() >= prison_cap() or not _pay_bind():
				return false
			t.asked = -1
			x.prison.append(t)
		"free":
			pass
		_:
			return false
	if from_prison:
		x.prison.erase(t)
	else:
		x.caught.erase(t)
	return true


func bound_count() -> int:
	var x = _x()
	return x.bound.size() if x != null else 0


func consume_bound(n: int) -> void:
	var x = _x()
	for i in mini(n, x.bound.size()):
		x.bound.remove_at(0)


func traitor_value(p: Dictionary) -> float:
	return 0.5 if p.get("traitor", false) else 1.0


func interrogate(id) -> Dictionary:
	var r = Game.run
	var x = _x()
	for t in x.prison:
		if t.id != id:
			continue
		if int(t.asked) == int(r.station):
			return {}
		t.asked = int(r.station)
		var m: Dictionary = Game.meta.x
		var lines := _lines(["traitor", "interrogate"])
		var text := "Milczy."
		# Prompt 31: kwestie od 1. (wiedza o zdrajcach) dopiero w życiu przesłuchań (v2_rules.lives.interrog); wcześniej
		# zawsze kwestia 0, a licznik stoi, żeby w tym życiu kwestie szły po kolei od początku
		if not Cond.life_ok("interrog"):
			if not lines.is_empty():
				text = String(lines[0])
		else:
			m.asked = int(m.asked) + 1
			if not lines.is_empty():
				text = String(lines[mini(int(m.asked) - 1, lines.size() - 1)])
		var res := {"id": id, "text": text}
		if Rng.chance(0.3):
			if _inv_add("notes", 1):
				res.text += " (Zapisujesz to: +1 notes.)"
		# odpowiedź autorki: przesłuchania (temat „Zdrajcy”) to 9. część fabuły
		var st := int(Game.meta.get("stats", {}).get("stations", 0))
		var gap_ok := not m.has("zdAtS") or st - int(m.zdAtS) >= int(Cond._rule(["lives", "interrogGap"], 0))
		if int(m.asked) % 3 == 0 and Cond.life_ok("interrog") and gap_ok:
			var frags := []
			for f in Data.story.fragments:
				if f.get("source", "") == "prison" and not Game.meta.story.seen.get(f.id, false):
					frags.append(f)
			frags.sort_custom(func(a, b): return int(a.order) < int(b.order))
			if not frags.is_empty():
				m.zdAtS = st
				Game.meta.story.seen[frags[0].id] = true
				Cond.story_point(false)
				res.frag = frags[0].id
				if frags.size() == 1:
					Demon.learn(String(frags[0].topic))
				_ev("lore", {"topic": frags[0].topic, "frag": frags[0].id})
		_ev("interrogate", res)
		return res
	return {}


func _traitor_act() -> void:
	var r = Game.run
	var tr := _hidden_traitors()
	if tr.is_empty():
		return
	var t: Dictionary = Rng.pick(tr)
	# Prompt 12: pies ostrzegł przed tym zdrajcą (Cond._tick_pet_warn)
	if r.x.has("trNext"):
		for q in tr:
			if int(q.id) == int(r.x.trNext):
				t = q
		r.x.erase("trNext")
	# odpowiedź autorki: zwierzę wyczuwa, ale nie wskazuje (bez imienia i znaku nad głową); atak się nie udaje
	# (część 10: smutny konduktor nie słyszy zwierzaka, więc wtedy nie)
	if r.pet != null and int(r.pet.watch) > 0 and not Cond.bar_sad() and Rng.chance(float(Game.S.vigil) * 0.5):
		_log("%s jeży się." % Cond.pet_name(), "bad")
		return
	# Czujny wagon (drzewko): czasem zdrajca rezygnuje z ataku. Znaku nad głową już nie ma (autorka: nic na tacy),
	# więc bez cichego oznaczania (traitorHint blokowałby potem ślad w traitor_attack); pytanie do autorki czeka.
	if Rng.chance(0.1 * Game.mu("v_traitors")):
		return
	# Prompt 8: ataki (sekundy z biletów, sabotaż kasownika albo okna, nóż); zwierzaka zdrajca nie rusza
	Cond.traitor_attack(t)


# =====================================================================
# Ekwipunek i łączenie
# =====================================================================

func _unlock_inv() -> void:
	var x = _x()
	x.invOpen = true
	Game.meta.x.invSeen = true
	_ev("unlock", {"what": "inv"})
	_log("Otwiera się ekwipunek. Możesz w nim łączyć przedmioty.", "good")


func inv_unlocked() -> bool:
	var x = _x()
	return x != null and bool(x.invOpen)


func inv_slots() -> int:
	return INV_BASE + 2 * Game.mu("x_inv")


func inv_count(id: String) -> float:
	var x = _x()
	return float(x.inv.get(id, 0)) if x != null else 0.0


func has_slot_for(id: String) -> bool:
	var x = _x()
	if x == null:
		return false
	return inv_count(id) > 0.0 or x.inv.size() < inv_slots()


func _inv_add(id: String, n: float) -> bool:
	var x = _x()
	if not has_slot_for(id):
		_log("Brak miejsca w ekwipunku na: %s." % Data.item_name(id), "bad")
		return false
	x.inv[id] = inv_count(id) + n
	return true


func _inv_take(id: String, n: float) -> void:
	var x = _x()
	var left := inv_count(id) - n
	if left <= 0.0:
		x.inv.erase(id)
	else:
		x.inv[id] = left


func _have(cost: Dictionary) -> bool:
	for k in cost.keys():
		var have: float = float(Game.run.items.get(k, 0)) if Data.items.has(k) else inv_count(k)
		if have < float(cost[k]):
			return false
	return true


func _pay(cost: Dictionary) -> void:
	for k in cost.keys():
		if Data.items.has(k):
			Game.add(k, -float(cost[k]))
		else:
			_inv_take(k, float(cost[k]))


func recipes() -> Array:
	var out := []
	if Game.run == null:
		return out
	for def in Data.x.get("recipes", []):
		var why := ""
		var up: Dictionary = def.get("needsUp", {})
		var up_ok := true
		for k in up.keys():
			if Game.mu(String(k)) < int(up[k]):
				up_ok = false
		if bool(def.get("przepis", false)) and not Cond.recipe_known(String(def.id)):
			continue
		# zakończenie: części Ładunku i narzędzia dopiero wtedy, gdy opisze je naukowiec
		if bool(def.get("endLearn", false)) and not Cond.end_learned(String(def.id)):
			continue
		if not up_ok:
			why = "Potrzebne ulepszenie medyczne"
		elif def.has("needs") and not Cond.ally_job(String(def.needs.job)):
			# odpowiedź autorki: kto uczy robić rzeczy, musi być sojusznikiem
			why = Cond.job_why(Cond.job_name(String(def.needs.job)))
		elif def.has("machine") and not Cond.machine_built(String(def.machine)):
			why = "Potrzebne: " + Cond.machine_name(String(def.machine))
		elif not _have(def.get("tools", {})):
			why = "Potrzebna: " + ", ".join(def.get("tools", {}).keys().map(func(k): return Data.item_name(String(k))))
		elif not _have(def.in):
			why = "Brakuje składników"
		else:
			for k in def.out.keys():
				if not Data.items.has(k) and not has_slot_for(k):
					why = "Brak miejsca w ekwipunku"
		out.append({"def": def, "ok": why == "", "why": why})
	return out


## Prompt 18: w ekwipunku tylko przepisy, do których masz choć jeden składnik (albo już je robiłeś).
func recipes_shown() -> Array:
	var made: Dictionary = Game.meta.v2.get("made", {}) if typeof(Game.meta.get("v2")) == TYPE_DICTIONARY else {}
	var out := []
	var allies_open := Cond.ally_open()
	for rc in recipes():
		var def: Dictionary = rc.def
		if not allies_open and def.has("needs"):
			continue
		var any := bool(made.get(String(def.id), false))
		for k in def.in.keys():
			var have: float = float(Game.run.items.get(k, 0)) if Data.items.has(k) else inv_count(k)
			if have > 0.0:
				any = true
		if any:
			out.append(rc)
	return out


func combine(rid: String) -> bool:
	for r in recipes():
		if r.def.id != rid:
			continue
		if not r.ok:
			return false
		_pay(r.def.in)
		for k in r.def.out.keys():
			if Data.items.has(k):
				Game.add(k, float(r.def.out[k]))
			else:
				_inv_add(k, float(r.def.out[k]))
		Cond.journal_made(String(rid))
		Bus.sfx.emit("build")
		return true
	return false


# =====================================================================
# Nauka: ubytki, fiolki stazy, budowy
# =====================================================================

func _add_deficit(key: String, part: String, target: String, label: String) -> void:
	var r = Game.run
	r.x.deficits[key] = {"key": key, "part": part, "target": target, "label": label, "state": "open", "due": Game.next_station_n(), "until": 0, "build": null}
	var text := "%s: do następnej stacji musisz to zatrzymać fiolką stazy albo naukowym zamiennikiem." % label
	_log(text, "bad")
	_ev("deficit", {"key": key, "event": "new", "text": text})
	# odpowiedź autorki: sojusznicy są wtedy, gdy przyda się pomoc w budowaniu (np. ręki)
	Cond.ally_open_check()


func try_take_heart() -> bool:
	var x = _x()
	# Odpowiedź autorki: mechaniczne serce (i zabieranie serca) to opcja demona na później
	if not bool(Cond._rule(["demon", "takeHeart"], false)):
		return false
	if x == null or x.heart != "ok" or not Rng.chance(0.25):
		return false
	x.heart = "deficit"
	_add_deficit("heart", "serce", "heart", "Serce")
	_log("Demon bierze: Serce.", "bad")
	return true


func on_body_taken(part: String) -> void:
	var def: Dictionary = Data.body_parts[part]
	_add_deficit("body:" + part, part, "limb" if def.kind == "limb" else "innards", def.name)
	if def.kind == "limb":
		Cond.doc_on_limb()


func can_give_train() -> bool:
	return Game.run != null and not Game.built_parts().is_empty()


func give_train() -> bool:
	if not can_give_train():
		return false
	var part: String = Rng.pick(Game.built_parts())
	Game.run.train[part].broken = true
	var name: String = Data.find_by_id(Data.train_parts, part).name
	_log("Demon odrywa od pociągu: %s." % name, "bad")
	_add_deficit("train:" + part, part, "train", name)
	return true


func deficits() -> Array:
	var x = _x()
	if x == null:
		return []
	var out := []
	for k in x.deficits.keys():
		var d: Dictionary = x.deficits[k]
		var left: int = (int(d.due) if d.state == "open" else int(d.until)) - int(Game.run.station)
		var e := d.duplicate()
		e.stationsLeft = left
		out.append(e)
	return out


func stabilize(key: String) -> bool:
	var x = _x()
	if x == null or not x.deficits.has(key) or inv_count("fiolka_stazy") < 1.0:
		return false
	var d: Dictionary = x.deficits[key]
	if d.state != "open":
		return false
	_inv_take("fiolka_stazy", 1)
	d.state = "stasis"
	d.until = int(Game.run.station) + STASIS_STATIONS
	if d.target == "heart":
		x.heart = "stasis"
	var text := "%s zatrzymane w stazie na %d stacji." % [d.label, STASIS_STATIONS]
	_log(text, "good")
	_ev("deficit", {"key": key, "event": "stasis", "text": text})
	Bus.sfx.emit("good")
	return true


## Krwotok: otwarty ubytek ręki albo nogi (demon zabrał kończynę). Zwraca klucz albo "".
func bleeding_key() -> String:
	var x = _x()
	if x == null:
		return ""
	for k in x.deficits.keys():
		var d: Dictionary = x.deficits[k]
		if String(d.target) == "limb" and String(d.state) == "open":
			return String(k)
	return ""


## Maść z czarnego kwiatu: krwotok zatrzymany na krótko (`playerState.mascStations`).
func stop_bleeding(key: String) -> bool:
	var x = _x()
	if x == null or not x.deficits.has(key):
		return false
	var d: Dictionary = x.deficits[key]
	d.state = "stasis"
	# odpowiedź autorki: maść działa krótko (lepszy jest zielony lek z drzewka)
	d.until = int(Game.run.station) + int(Cond.ps_rule("mascStations", 2))
	_ev("deficit", {"key": key, "event": "stasis", "text": "%s: krwotok zatrzymany." % d.label})
	Bus.sfx.emit("good")
	return true


## Odpowiedź autorki: zastrzyk z zielonym lekiem zatrzymuje krwotok całkowicie (maść tylko na chwilę).
func close_bleeding(key: String) -> bool:
	var x = _x()
	if x == null or not x.deficits.has(key):
		return false
	var d: Dictionary = x.deficits[key]
	d.state = "closed"
	d.until = 1 << 30
	_ev("deficit", {"key": key, "event": "closed", "text": "%s: krwotok zatrzymany." % d.label})
	Bus.sfx.emit("good")
	return true


## Maść z wyciągu z kwiatu: rana po kończynie goi się szybciej (budowa zamiennika krócej o 1 stację,
## a bez budowy staza trwa o 2 stacje dłużej).
func heal_wound() -> bool:
	var x = _x()
	if x == null:
		return false
	for k in x.deficits.keys():
		var d: Dictionary = x.deficits[k]
		if String(d.target) != "limb" or String(d.state) != "stasis" or bool(d.get("healed", false)):
			continue
		d.healed = true
		if d.build != null:
			d.build.left = maxi(1, int(d.build.left) - 1)
		else:
			d.until = int(d.until) + 2
		return true
	return false


func builds_for(key: String) -> Array:
	var x = _x()
	var out := []
	if x == null or not x.deficits.has(key):
		return out
	var d: Dictionary = x.deficits[key]
	for b in Data.x.get("builds", []):
		if b.target != d.target:
			continue
		# Prompt 18: ręka zastępcza tylko w miejsce ręki
		if b.has("parts") and not Array(b.parts).has(String(d.part)):
			continue
		var why := ""
		if d.build != null:
			why = "Budowa już trwa"
		else:
			for job in b.needs.keys():
				if not Cond.ally_job(String(job)):
					why = Cond.job_why(Cond.job_name(String(job)))
					break
			if why == "" and not _have(b.cost):
				why = "Brakuje materiałów"
		out.append({"def": b, "ok": why == "", "why": why})
	return out


func start_build(key: String, bid: String) -> bool:
	for e in builds_for(key):
		if e.def.id != bid or not e.ok:
			continue
		_pay(e.def.cost)
		var left := maxi(1, int(e.def.stations) - Game.mu("v_rebuild"))
		Game.run.x.deficits[key].build = {"id": bid, "left": left}
		_log("Naukowcy zaczynają: %s. Gotowe za %d stacji." % [e.def.name, left], "good")
		Bus.sfx.emit("build")
		return true
	return false


func _progress_deficits() -> void:
	var r = Game.run
	var x: Dictionary = r.x
	for key in x.deficits.keys():
		var d: Dictionary = x.deficits[key]
		if d.build != null:
			d.build.left = int(d.build.left) - 1
			if int(d.build.left) <= 0:
				_finish_build(d)
				x.deficits.erase(key)
				continue
		var due: int = int(d.due) if d.state == "open" else int(d.until)
		if int(r.station) >= due:
			x.deficits.erase(key)
			_expire(d)
			if r.over:
				return


func _finish_build(d: Dictionary) -> void:
	var r = Game.run
	match String(d.target):
		"heart":
			r.x.heart = "mech"
		"train":
			if r.train.has(d.part):
				r.train[d.part].broken = false
		_:
			r.body[d.part] = "ok"
			if String(d.part) in ["prawa_reka", "lewa_reka"]:
				Cond.tale("hand")
	Game.calc()
	var text := "Gotowe: %s ma naukowy zamiennik." % d.label
	_log(text, "good")
	_ev("deficit", {"key": d.key, "event": "built", "text": text})
	Bus.sfx.emit("levelup")


func _expire(d: Dictionary) -> void:
	var r = Game.run
	var text := ""
	match String(d.target):
		"heart":
			text = "Serce nie wróciło na czas."
			_ev("deficit", {"key": d.key, "event": "expired", "text": text})
			Game.die("life")
			return
		"train":
			if r.train.has(d.part):
				r.train[d.part] = {"level": 0, "broken": false}
			text = "%s przepada na dobre." % d.label
		_:
			text = "%s: za późno na naukowy zamiennik. Zostaje proteza." % d.label
	Game.calc()
	_log(text, "bad")
	_ev("deficit", {"key": d.key, "event": "expired", "text": text})


# =====================================================================
# Tempo jazdy
# =====================================================================

func tempo_range() -> Vector2:
	var l := Game.mu("x_tempo")
	if l <= 0:
		return Vector2.ZERO
	# Prompt 20: kolejne poziomy poszerzają zakres
	return Vector2(maxf(0.4, 0.9 - 0.1 * l), 1.1 + 0.13 * l)


func set_tempo(v: float) -> void:
	var x = _x()
	var rg := tempo_range()
	if x == null or rg == Vector2.ZERO:
		return
	var nv := clampf(v, rg.x, rg.y)
	var r = Game.run
	if r.phase == "travel" and float(x.tempo) > 0.0:
		r.legDur = float(r.legDur) * nv / float(x.tempo)
	x.tempo = nv


# =====================================================================
# Karty
# =====================================================================

func deck() -> Array:
	_ensure_meta()
	return Game.meta.x.deck


## Prompt 31: gra w karty (talia, Atlas, węzły kart w drzewku) dopiero, gdy gracz do niej doszedł. Trwale: talia niepusta
## albo meta.v2.dm.hpSeen (Demon.on_meet zapisuje to przy pierwszym spotkaniu z demonem w fazie kart, Demon.game_phase() >= 3).
## now: także w fazie kart teraz, zanim demon pokaże karty.
func cards_seen(now: bool = false) -> bool:
	return not deck().is_empty() or Demon.hp_visible() or (now and Demon.game_phase() >= 3)


func to_cards(given: Array) -> void:
	_ensure_meta()
	var m: Dictionary = Game.meta.x
	for p in given:
		var fac := faction_of(String(p.get("home", "")))
		if fac == "":
			fac = Rng.pick(Data.x.factions).id
		m.deck.append({"cid": int(m.cid), "name": p.name, "look": p.look.duplicate(), "age": int(p.age), "home": p.get("home", ""), "faction": fac, "poison": 0})
		m.cid = int(m.cid) + 1
		_respect(-0.5)
	while m.deck.size() > DECK_MAX:
		m.deck.remove_at(0)


func _card(cid) -> Dictionary:
	for c in deck():
		if c.cid == cid:
			return c
	return {}


func _value() -> float:
	var d = Game.run.demon
	return CARD_VALUE * float(d.get("hunger", 1.0))


func cards_left() -> int:
	var x = _x()
	if x == null:
		return 0
	return maxi(0, PLAYS + int(x.cardFree) - int(x.cardsPlayed))


func cards_available() -> bool:
	var r = Game.run
	if r == null or r.demon == null or deck().is_empty():
		return false
	# Prompt 13: gra w karty pojawia się w fazie 3 (ok. 15 kupionych poziomów)
	if Demon.game_phase() < 3:
		return false
	if not (r.demon.stage in ["tribute", "cards"]) or int(r.demon.need) <= 0:
		return false
	return cards_left() > 0 and (r.x.hand.is_empty() or not hand().is_empty())


func start_cards() -> void:
	var x = _x()
	var d = Game.run.demon
	if x.hand.is_empty():
		var ids := []
		for c in Rng.shuffle(deck()).slice(0, HAND + Game.mu("v_cards_hand")):
			ids.append(c.cid)
		x.hand = ids
	if float(x.cardPool) <= 0.0:
		x.cardPool = float(d.need) * _value()
	# Odpowiedź autorki: żywioły pokonują się w kole. Demon na tę wizytę staje po stronie jednego żywiołu.
	if String(d.get("elem", "")) == "":
		var facs := []
		for f in Data.x.factions:
			facs.append(String(f.id))
		d.elem = String(Rng.pick(facs)) if not facs.is_empty() else ""
	Bus.sfx.emit("card")


## Żywioł, który pokonuje dany (albo "").
func elem_beats(fac: String) -> String:
	return String(Cond._rule(["elements", "beats", fac], ""))


func elem_name(fac: String) -> String:
	return String(Data.find_by_id(Data.x.factions, fac).get("name", fac))


## Łączenie z poprzednią kartą w tej wizycie (kolejność bez znaczenia). Zwraca nazwę albo "".
func elem_combo(a: String, b: String) -> String:
	if a == "" or b == "":
		return ""
	for c in Cond._rule(["elements", "combos"], []):
		if (String(c[0]) == a and String(c[1]) == b) or (String(c[0]) == b and String(c[1]) == a):
			return String(c[2])
	return ""


func end_cards() -> void:
	pass


func hand() -> Array:
	var x = _x()
	var out := []
	if x == null:
		return out
	for cid in x.hand:
		var c := _card(cid)
		if not c.is_empty():
			out.append(c)
	return out


func play_card(cid) -> Dictionary:
	var r = Game.run
	var x = _x()
	if r == null or r.demon == null or cards_left() <= 0:
		return {}
	var card := _card(cid)
	var in_hand := false
	for h in x.hand:
		if h == cid:
			in_hand = true
	if card.is_empty() or not in_hand:
		return {}
	var d: Dictionary = r.demon
	var fac: String = card.faction
	var lines := []
	var zyw := false
	var mult := 1.0

	# k9: los
	var d9 := Rng.irange(1, 9)
	var fate: Dictionary = Data.x.fate[d9 - 1]
	# Dobra ściana k9 (drzewko: Los): szansa na przerzut pecha, trucizny i śmierci
	if String(fate.id) in ["pech", "trucizna", "smierc"] and Rng.chance(0.15 * Game.mu("v_d9")):
		var old_name: String = fate.name
		d9 = Rng.irange(1, 9)
		fate = Data.x.fate[d9 - 1]
		lines.append("Dobra ściana: k9 przerzucona (%s → %s)." % [old_name, fate.name])
	if String(fate.id) == "pech":
		Cond.add_pech("card")
	# Pech z poprzednich decyzji: większa szansa na złą stronę k9 i słabsza k6
	var pech_hit := Cond.use_pech_roll()
	if pech_hit and not (String(fate.id) in ["pech", "trucizna", "rykoszet", "smierc"]) and Rng.chance(0.5):
		var bad := []
		for f9 in Data.x.fate:
			if String(f9.id) in ["pech", "trucizna", "rykoszet", "smierc"]:
				bad.append(f9)
		fate = Rng.pick(bad)
		d9 = int(fate.face)
	zyw = fate.id == "zywiol"

	# k6: obrażenia
	var d6 := Rng.irange(1, 6)
	# Szczęście w kościach (drzewko: Los) działa też na k6 kart
	if d6 <= 2 and Rng.chance(0.08 * Game.mu("v_dice")):
		var low := d6
		d6 = maxi(d6, Rng.irange(1, 6))
		if d6 != low:
			lines.append("Szczęśliwa ręka: k6 rzucona jeszcze raz (%d → %d)." % [low, d6])
	if pech_hit:
		d6 = maxi(1, d6 - 2)
	var raw := d6
	if fac == "powietrze" and d6 <= 2:
		d6 = Rng.irange(1, 6)
		lines.append("Podmuch: k6 rzucona jeszcze raz (%d → %d)." % [raw, d6])
	if fac == "ogien" and int(card.age) < 30:
		d6 += 4 if zyw else 2
		lines.append("Żar: +%d do k6." % (4 if zyw else 2))

	# Prompt 14: małe kości wieku: czerwona odejmuje, niebieska dodaje, ta, która poleciała dalej, działa pierwsza
	var red := 11 * Rng.irange(1, 9)
	var blue := 11 * Rng.irange(1, 9)
	var dist_r := 0.3 + Rng.next() * 0.7
	var dist_b := 0.3 + Rng.next() * 0.7
	var first := "red" if dist_r >= dist_b else "blue"
	var k_lod := 0.5 if fac == "lod" else 1.0
	if fac == "lod" and zyw:
		k_lod = 0.25
	var age_before := int(card.age)
	var age := age_before
	var died := false
	var why := ""
	var age_dead := ""
	var order := [["red", -red], ["blue", blue]] if first == "red" else [["blue", blue], ["red", -red]]
	for o in order:
		age += int(round(o[1] * k_lod))
		if age <= 0:
			died = true
			age_dead = "low"
			why = "Wiek spadł do zera. Ta osoba jeszcze się nie urodziła."
			break
		if age >= 120:
			died = true
			age_dead = "high"
			why = "Wiek przekroczył 120 lat. Karta rozsypuje się ze starości."
			break
	if fac == "lod":
		lines.append("Szron: kości wieku działają słabiej.")

	# Trucizna z poprzedniej gry
	if int(card.get("poison", 0)) > 0:
		mult *= 0.5
		card.poison = 0
		lines.append("Trucizna z poprzedniej gry: połowa obrażeń.")

	var pt := maxi(1, int(x.pt))
	var killed_by_fate := false
	match String(fate.id):
		"pech":
			mult *= 0.5
		"trucizna":
			card.poison = 1
			age -= 10
		"rykoszet":
			x.pt = int(int(x.pt) * 0.9)
		"smierc":
			if fac == "ziemia":
				lines.append("Korzenie: śmierć nie zabiera tej karty.")
			else:
				killed_by_fate = true
				died = true
				why = "Śmierć na k9."
		"szczescie":
			mult *= 2.0
		"echo":
			x.cardFree = int(x.cardFree) + 1
		"wielki_los":
			mult *= 3.0
			age += 20

	# Umiejętności żywiołów
	match fac:
		"woda":
			if int(x.cardsPlayed) == 1:
				mult *= 2.0 if zyw else 1.5
				lines.append("Przypływ: druga karta w tej wizycie.")
		"blyskawica":
			if Rng.chance(0.6 if zyw else 0.3):
				mult *= 2.0
				lines.append("Wyładowanie: podwójne obrażenia.")
		"lawa":
			var bonus := 0.1 * floorf(maxf(0.0, float(age)) / 10.0) * (2.0 if zyw else 1.0)
			mult *= 1.0 + bonus
			if bonus > 0.0:
				lines.append("Magma: +%d%% obrażeń." % int(round(bonus * 100)))
		"ziemia", "powietrze", "lod":
			if zyw:
				mult *= 1.5
		"ogien":
			pass

	# Koło żywiołów: karta przeciw żywiołowi demona i łączenie z poprzednią kartą
	var de := String(d.get("elem", ""))
	if de != "":
		if elem_beats(fac) == de:
			mult *= float(Cond._rule(["elements", "beatMul"], 1.5))
			lines.append("%s pokonuje %s." % [elem_name(fac), elem_name(de).to_lower()])
		elif elem_beats(de) == fac:
			mult *= float(Cond._rule(["elements", "loseMul"], 0.5))
			lines.append("%s pokonuje %s." % [elem_name(de), elem_name(fac).to_lower()])
	var combo := elem_combo(String(x.get("lastFac", "")), fac)
	if combo != "":
		mult *= float(Cond._rule(["elements", "comboMul"], 1.3))
		lines.append("%s." % combo)
	x.lastFac = fac
	mult *= 1.0 + 0.2 * Game.mu("v_cards_dmg")
	var dmg := 0
	if not killed_by_fate:
		dmg = int(round(d6 * pt * mult))
	var need_before := int(d.need)
	x.cardPool = maxf(0.0, float(x.cardPool) - dmg)
	var need_after := mini(need_before, int(ceil(float(x.cardPool) / _value() - 0.0001)))
	# Prompt 9: karta rani też demona. Przy zerze rozpada się w dym i składa z powrotem, a danina przepada.
	var hit: Dictionary = Demon.card_hit(float(dmg), _value())
	if bool(hit.get("reform", false)):
		need_after = 0
		x.cardPool = 0.0
	d.need = need_after
	x.cardsPlayed = int(x.cardsPlayed) + 1
	x.hand.erase(cid)
	if age_dead == "low":
		age = 0
	elif age_dead == "high":
		age = 120
	card.age = clampi(age, 0, 130)
	if died:
		deck().erase(card)
	lines.push_front("%s (%s): k6 = %d × %d PT × %s = %d obrażeń." % [card.name, Data.find_by_id(Data.x.factions, fac).get("name", fac), d6, pt, str(snappedf(mult, 0.01)).replace(".", ","), dmg])
	lines.append("Los: %s. %s" % [fate.name, fate.desc])
	lines.append("Wiek: %d → %d (najpierw %s)." % [age_before, int(card.age), "czerwona" if first == "red" else "niebieska"])
	if died:
		lines.append(why)
	lines.append("Danina: %d → %d." % [need_before, need_after])
	if int(hit.get("hp", 0)) > 0:
		lines.append(Demon.hp_text("hit", "Życie demona −{n}.").replace("{n}", str(int(hit.hp))))
	var res := {
		"cid": cid, "name": card.name, "faction": fac, "ability": Data.x.abilities.get(fac, {}),
		"d6": d6, "d6Raw": raw, "d9": d9, "fate": fate,
		"small": [{"color": "red", "val": red, "dist": dist_r}, {"color": "blue", "val": blue, "dist": dist_b}],
		"first": first, "ageBefore": age_before, "ageAfter": int(card.age), "pt": pt, "mult": mult, "dmg": dmg,
		"needBefore": need_before, "needAfter": need_after, "died": died, "why": why, "extra": fate.id == "echo", "lines": lines,
		"hpDmg": int(hit.get("hp", 0)), "reform": bool(hit.get("reform", false)), "reformEaten": hit.get("eaten", []),
		"demonElem": de, "combo": combo,
	}
	_ev("card", res)
	Bus.sfx.emit("dice")
	return res


func places_known() -> Array:
	_ensure_meta()
	var idx: Dictionary = Data.x.get("place_index", {})
	var out := []
	for id in Game.meta.x.places.keys():
		if idx.has(id):
			out.append(idx[id])
	return out
