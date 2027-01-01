# COND_READY
extends Node
## Konduktor (wersja 0.2, V2.md §4): miejsca i wagony, kasowanie biletów w czasie, wytrzymałość i omdlenia,
## choroby i leki, autokliker, turbo, dron, handel, piec i laboratorium, dziennik, banknoty, pech, niebo, cykle.
## Stan: Game.run.v2 (bieżąca pętla) i Game.meta.v2 (trwały: banknoty, dziennik, znane leki).
## Reguły liczbowe: data/v2_rules.json (Data.v2).

const LOCS := ["wagon", "pokoj", "toaleta", "nowe", "cela"]
const QUEUE_MAX := 3
const NOTES_FALLBACK := [
	{"title": "Kartka pierwsza", "text": "Dostałem zwierzę. Wybrałem psa i nadałem mu imię Coco. Nigdy nie chciałem mieć zwierzaka, ale teraz to mój jedyny przyjaciel. Nawet mi pomaga. Nie wiem, skąd ma ten instynkt, ale słucha się i jest wychowany. Mój syn zawsze chciał mieć psa, a ja się na to nie zgadzałem…"},
	{"title": "Kartka druga", "text": "Chyba szaleję. Nie wiem, co się dzieje, ale czasami słyszę bicie dzwonu, jak w starych zegarach. Moja babcia miała taki zegar. Tęsknię za nią, za jej ciastami, obiadami i opowieściami. Czas był tam dziwny, niezgodny z zegarem, ale ten zegar zawsze dzwonił, a babcia przynosiła mi przepyszne desery. Nie wiem, co się z nią teraz dzieje i czy w ogóle jeszcze żyje. W jakim ja jestem czasie? Kiedy i gdzie jestem? Mam jednak nadzieję, że do niej dołączę, gdziekolwiek jest."},
]


# =====================================================================
# Stan
# =====================================================================

func _R() -> Dictionary:
	return Data.v2


func _rule(path: Array, def = null):
	var v = Data.v2
	for k in path:
		if typeof(v) != TYPE_DICTIONARY or not v.has(k):
			return def
		v = v[k]
	return v


func _ensure_meta() -> void:
	var m: Dictionary = Game.meta
	if not m.has("v2") or typeof(m.v2) != TYPE_DICTIONARY:
		m.v2 = {}
	var defs := {"journal": {}, "journalIdx": {}, "cures": {}, "journalOpen": false, "found": {}, "flower": false, "faints": 0, "stash": {}}
	for k in defs.keys():
		if not m.v2.has(k):
			m.v2[k] = defs[k]
	# banknoty (autorka, 25 grudnia): kolekcja w meta.v2.bnotes; stare zapisy zamieniają się raz
	if typeof(m.v2.get("bnotes")) != TYPE_ARRAY or int(m.v2.get("bnVer", 0)) != BN_VER:
		_bn_migrate(m.v2)
	_journal_fix_old(m.v2)
	# życie 0 (samouczek z duchem): stare zapisy, już po pierwszych przystankach, do niego nie wracają
	if not m.v2.has("life0Done"):
		var st = m.get("stats", {})
		m.v2.life0Done = int(m.get("loops", 0)) > 0 or bool(m.v2.get("firstTestDone", false)) or (typeof(st) == TYPE_DICTIONARY and int(st.get("stations", 0)) > 0)


## Odpowiedź autorki: dziennik „Informacje”. Wpis pojawia się po pierwszym omdleniu, stresie, chorobie itp.;
## gracz klika znak zapytania i czyta jedno krótkie zdanie, swój komentarz. Wiedza zostaje po śmierci.
## `vars` wstawia słowa w {klucz} (np. kto i jaki fach przy czarnych walizkach).
func info_unlock(id: String, vars: Dictionary = {}) -> void:
	_ensure_meta()
	var m: Dictionary = Game.meta.v2
	if typeof(m.get("info")) != TYPE_DICTIONARY:
		m.info = {}
	if m.info.has(id) or not Data.story.get("info", {}).has(id):
		return
	m.info[id] = m.info.size() + 1
	if not vars.is_empty():
		if typeof(m.get("infoVars")) != TYPE_DICTIONARY:
			m.infoVars = {}
		m.infoVars[id] = vars
	m.infoNew = true
	_ev("info", {"id": id})


func info_known(id: String) -> bool:
	return Game.meta != null and typeof(Game.meta.get("v2")) == TYPE_DICTIONARY and typeof(Game.meta.v2.get("info")) == TYPE_DICTIONARY and Game.meta.v2.info.has(id)


## Odkryte wpisy w kolejności odkrycia: [{id, topic, text}].
func info_list() -> Array:
	if Game.meta == null or typeof(Game.meta.get("v2")) != TYPE_DICTIONARY:
		return []
	var got: Dictionary = Game.meta.v2.get("info", {})
	var ids := got.keys()
	ids.sort_custom(func(a, b): return int(got[a]) < int(got[b]))
	var out := []
	for id in ids:
		var e: Dictionary = Data.story.get("info", {}).get(id, {})
		var txt := String(e.get("text", ""))
		var vars: Dictionary = Game.meta.v2.get("infoVars", {}).get(id, {}) if typeof(Game.meta.v2.get("infoVars")) == TYPE_DICTIONARY else {}
		for k in vars.keys():
			txt = txt.replace("{%s}" % k, String(vars[k]))
		out.append({"id": String(id), "topic": String(e.get("topic", "")), "text": txt})
	return out


func ensure() -> void:
	_ensure_meta()
	var r = Game.run
	if r == null:
		return
	if not r.has("v2") or typeof(r.v2) != TYPE_DICTIONARY:
		r.v2 = {}
	var v: Dictionary = r.v2
	var defs := {
		"location": "wagon", "wagon": 0, "punching": [], "stamina": float(_rule(["stamina", "max"], 100.0)),
		"idle": 0.0, "resting": false,
		"faint": {"state": "none", "t": 0.0, "need": 12, "done": 0, "time": 4.0, "cd": 30.0},
		"illness": {}, "meds": {}, "auto": {"on": true, "acc": 0.0}, "turbo": false, "slowLeft": 0.0, "slowCharge": true,
		"drone": {"cd": 0.0, "anim": 0.0, "scan": {}}, "plan": {}, "trade": {"station": -1, "offers": []},
		"machines": {"piec": [], "lab": []}, "built": {}, "cycle": 0, "pech": {"t": 0.0, "s": 0.0},
		"sky": {"sun": {"x": 0.3, "y": 0.2, "on": true}, "moon": {"x": 0.7, "y": 0.25, "on": false}, "next": 15.0},
		"petT": 60.0, "oid": 1,
		"sci": {"stage": "none", "t": 0.0, "pid": 0},
		"pickups": [], "pickT": 45.0, "energy": 0, "chatT": 20.0, "winT": 1.0,
		"lady": {"stage": "none", "t": 0.0, "pid": 0}, "scratch": false, "illNext": 0,
		"passed": 0, "storyPts": 0.0, "bestAtStart": int(Game.meta.get("bestStation", 0)),
		"paxDepart": -1, "paxLost": 0, "chest": {},
		"sleepy": 0.0, "sleep": {}, "slept": 0, "caf": 0,
	}
	for k in defs.keys():
		if not v.has(k):
			v[k] = defs[k]
	# odpowiedź autorki: drugiego biletu nie ma (stare zapisy)
	if typeof(r.get("items")) == TYPE_DICTIONARY:
		r.items.erase("drugi_bilet")
	for p in r.passengers:
		if not p.has("wagon"):
			p.wagon = 0


func _v():
	var r = Game.run
	if r == null:
		return null
	if not r.has("v2"):
		ensure()
	return r.v2


func _ev(kind: String, info: Dictionary = {}) -> void:
	Bus.v2_event.emit(kind, info)
	_think_on(kind, info)


func _log(text: String, kind: String = "info") -> void:
	Bus.log_msg.emit(text, kind)


func _story(path: Array) -> Array:
	var v = Data.story
	for k in path:
		if typeof(v) != TYPE_DICTIONARY or not v.has(k):
			return []
		v = v[k]
	return v if typeof(v) == TYPE_ARRAY else []


func _say(path: Array, fallback: String) -> String:
	var v = Data.story
	for k in path:
		if typeof(v) != TYPE_DICTIONARY or not v.has(k):
			return fallback
		v = v[k]
	if typeof(v) == TYPE_STRING:
		return v
	if typeof(v) == TYPE_ARRAY and not v.is_empty():
		return String(Rng.pick(v))
	return fallback


func mu(id: String) -> int:
	return Game.mu(id)


# =====================================================================
# Miejsca i wagony
# =====================================================================

func location() -> String:
	var v = _v()
	return String(v.location) if v != null else "wagon"


func go(loc: String) -> void:
	var v = _v()
	if v == null or not (loc in LOCS) or String(v.faint.state) == "fainted":
		return
	if String(v.location) == loc or (loc == "nowe" and not new_room_open()) or (loc == "cela" and not cell_open()):
		return
	if loc == "pokoj" and not room_open():
		var t := _say(["workerStop", "locked"], "Pokój jest zamknięty do dłuższego postoju.")
		_ev("room_locked", {"text": t})
		Bus.sfx.emit("thunk")
		return
	v.location = loc
	v.resting = false
	_ev("location", {"location": loc, "wagon": int(v.wagon)})
	Bus.sfx.emit("door")
	if loc == "toaleta":
		cold_found()
		curio_try("toilet")
	elif loc == "nowe":
		_ensure_meta()
		Game.meta.v2.newRoom = new_room_visits() + 1
		_wish_come()
		_room_photo_come()


func wagon() -> int:
	var v = _v()
	if v == null:
		return 0
	# łata: gdy pojemność pociągu spadnie w trakcie przejazdu, gracz trafia do ostatniego istniejącego wagonu
	var n := wagons()
	if int(v.wagon) >= n:
		v.wagon = n - 1
	return int(v.wagon)


## Wagony z drzewka (pojemność pociągu): 1 + v_wagons.
func train_wagons() -> int:
	return 1 + mu("v_wagons")


## Odpowiedź autorki: w wagonie tyle miejsc siedzących, ile się zmieści (pax.seats), i wszyscy siedzą.
## Wagonów, między którymi chodzi się strzałkami, jest tyle, ile trzeba na pojemność pociągu.
func seats_per_wagon() -> int:
	return maxi(1, int(pax_rule("seats", 15)))


func wagons() -> int:
	var seats := seats_per_wagon()
	var cap := seats
	if typeof(Game.S) == TYPE_DICTIONARY:
		cap = int(Game.S.get("capacity", seats))
	return maxi(1, ceili(float(cap) / float(seats)))


func set_wagon(i: int) -> void:
	var v = _v()
	if v == null or String(v.faint.state) == "fainted":
		return
	var ni := clampi(i, 0, wagons() - 1)
	var changed: bool = ni != int(v.wagon) or String(v.location) != "wagon"
	v.wagon = ni
	v.location = "wagon"
	v.resting = false
	if changed:
		_ev("location", {"location": "wagon", "wagon": ni})
		Bus.sfx.emit("door")


## Przejście przez drzwi: pokój ← wagon 1 … wagon N → toaleta → nowe pomieszczenie → więzienie (gdy zbudowane). dir = -1 (lewe) albo +1 (prawe).
func door(dir: int) -> void:
	var v = _v()
	if v == null:
		return
	match location():
		"pokoj":
			if dir > 0:
				set_wagon(0)
		"toaleta":
			if dir < 0:
				set_wagon(wagons() - 1)
			else:
				go("nowe")
		"nowe":
			go("toaleta" if dir < 0 else "cela")
		"cela":
			if dir < 0:
				go("nowe")
		_:
			var w := int(v.wagon) + dir
			if w < 0:
				go("pokoj")
			elif w >= wagons():
				go("toaleta")
			else:
				set_wagon(w)


## Pojemność jednego wagonu (Game.S.capacity to już suma wszystkich wagonów).
func seat_cap() -> int:
	return int(Game.S.get("seatCap", Game.S.get("capacity", 24)))


## Wsadza nowego pasażera do najluźniejszego wagonu.
func place(p: Dictionary) -> void:
	var r = Game.run
	var n := wagons()
	var counts := []
	counts.resize(n)
	counts.fill(0)
	for q in r.passengers:
		var w := int(q.get("wagon", 0))
		if w >= 0 and w < n:
			counts[w] += 1
	var best := 0
	for i in n:
		if counts[i] < counts[best]:
			best = i
	p.wagon = best
	var used := {}
	for q in r.passengers:
		if int(q.get("wagon", 0)) == best:
			used[int(q.seat)] = true
	var s := 0
	while used.has(s):
		s += 1
	p.seat = s


func wagon_info() -> Array:
	var r = Game.run
	var n := wagons()
	var out := []
	for i in n:
		out.append({"people": 0, "tickets": 0, "alert": 0})
	if r == null:
		return out
	for p in r.passengers:
		var w := int(p.get("wagon", 0))
		if w < 0 or w >= n:
			continue
		out[w].people += 1
		if p.get("ticket", false):
			out[w].tickets += 1
		if int(p.get("drunk", 0)) != 0 or int(p.get("fight", 0)) != 0 or p.get("stow") != null:
			out[w].alert += 1
	return out


# =====================================================================
# Kasowanie biletów
# =====================================================================

func punch_dur() -> float:
	var d := maxf(float(_rule(["punch", "min"], 1.0)), float(_rule(["punch", "base"], 3.0)) - float(_rule(["punch", "step"], 0.2)) * mu("k_speed"))
	d *= Game.body_v("prawa_reka", 1.0, 1.1, 1.35)
	if punch_sabotaged():
		d *= float(tr_rule("punchSlow", 1.8))
	var ill := illness()
	if not ill.is_empty():
		# Prompt 6: każda choroba cyklu spowalnia kasowanie, bezsenność najbardziej
		d *= 1.0 + float(_rule(["illnessSlow"], 0.25)) * float(ill.severity)
		if String(ill.effect) == "sleep":
			d *= 1.0 + 0.3 * float(ill.severity)
	return d


func punch_slots() -> int:
	return 1 + mu("k_batch")


func punching() -> Array:
	var v = _v()
	return v.punching if v != null else []


func _is_punching(pid) -> bool:
	for e in punching():
		if int(e.pid) == int(pid):
			return true
	return false


## Prompt 28: przed odjazdem pociąg jest zamknięty. Ci, którzy wsiedli (i siedzą na widoku), mają bilet do skasowania.
func board_tickets(ids: Array) -> int:
	var n := 0
	for id in ids:
		var p: Dictionary = Ext._passenger(id)
		if p.is_empty() or not pax_visible(p) or pax_special(p) or bool(p.get("freeRide", false)) or bool(p.get("bear", false)):
			continue
		p.ticket = true
		p.board = true
		n += 1
	return n


## Pociąg stoi zamknięty, dopóki wsiadający czekają na skasowanie biletu.
func train_closed() -> bool:
	var r = Game.run
	# śpiący konduktor nie kasuje: pociąg odjeżdża bez skasowanych biletów (konsekwencja snu)
	if r == null or String(r.get("phase", "")) != "stop" or tickets_paused() or sleeping():
		return false
	for p in r.passengers:
		if bool(p.get("board", false)) and bool(p.get("ticket", false)) and pax_visible(p):
			return true
	return false


func board_left() -> int:
	var r = Game.run
	if r == null:
		return 0
	var n := 0
	for p in r.passengers:
		if bool(p.get("board", false)) and bool(p.get("ticket", false)) and pax_visible(p):
			n += 1
	return n


func punch_start(pid, x = null, y = null) -> bool:
	var v = _v()
	if v == null or not can_act() or location() != "wagon":
		return false
	var p: Dictionary = Ext._passenger(pid)
	if p.is_empty() or not p.get("ticket", false) or int(p.get("wagon", 0)) != int(v.wagon):
		return false
	if not _punch(p, x, y):
		return false
	_spend(float(_rule(["punch", "stamina"], 1.2)))
	return true


func _punch(p: Dictionary, x = null, y = null) -> bool:
	var v = _v()
	if _is_punching(p.id):
		return false
	if v.punching.size() >= punch_slots():
		_ev("punch", {"full": true})
		return false
	v.punching.append({"pid": p.id, "t": 0.0, "dur": punch_dur(), "x": x, "y": y})
	Bus.sfx.emit("punch")
	return true


func _tick_punch(dt: float) -> void:
	var v: Dictionary = Game.run.v2
	for i in range(v.punching.size() - 1, -1, -1):
		var e: Dictionary = v.punching[i]
		var p: Dictionary = Ext._passenger(e.pid)
		if p.is_empty() or not p.get("ticket", false):
			v.punching.remove_at(i)
			continue
		e.t = float(e.t) + dt
		if float(e.t) >= float(e.dur):
			v.punching.remove_at(i)
			var led := ticket_kind(p)   # dioda sprzed skasowania (osiągnięcia niżej)
			Ext.punch(e.pid, e.get("x"), e.get("y"))
			maybe_banknote("wagon", 0.5)
			_ev("punch", {"pid": e.pid, "done": true})
			l0_on("punch")
			# osiągnięcia (autorka, 18 grudnia): skasowane bilety na całą grę; czerwona dioda (gapowicz) to nie bilet
			if led != "none" and not bool(p.get("ticket", false)):
				stat_add("tickets")
			if bool(p.get("scientist", false)):
				_sci_grab(p)
				return   # scena czyści listę kasowanych biletów


# =====================================================================
# Wytrzymałość i omdlenia
# =====================================================================

func stamina() -> float:
	var v = _v()
	return float(v.stamina) if v != null else 100.0


func resting() -> bool:
	var v = _v()
	return v != null and bool(v.resting)


func can_act() -> bool:
	var v = _v()
	return v == null or (String(v.faint.state) == "none" and not scene_active() and not sleeping() and float(_ps().get("needle", 0.0)) <= 0.0)


func _spend(n: float) -> void:
	var v = _v()
	if v == null:
		return
	var mult := 1.0 - 0.1 * mu("v_stamina")
	var ill := illness()
	if not ill.is_empty() and String(ill.effect) == "fever":
		mult *= 1.3
	mult *= body_mul()
	v.stamina = maxf(0.0, float(v.stamina) - n * mult)
	v.idle = 0.0
	v.resting = false


## Ręczne kliknięcie gracza (wagon, znalezisko, zwierzę). Zwraca false, gdy klik „nie trafia” (mdłości).
func on_click() -> bool:
	# senność: gdy powieki opadają albo konduktor przysypia na chwilę, klik nie trafia
	var ps0 := _ps()
	if float(ps0.get("lids", 0.0)) > 0.0 or float(ps0.get("micro", 0.0)) > 0.0 or float(ps0.get("needle", 0.0)) > 0.0:
		return false
	_spend(float(_rule(["stamina", "click"], 0.12)))
	var ill := illness()
	if not ill.is_empty() and String(ill.effect) == "miss" and Rng.chance(float(ill.power) * float(ill.severity)):
		_ev("miss", {})
		return false
	return true


func rest() -> void:
	var v = _v()
	if v == null or not can_act():
		return
	if location() != "pokoj":
		go("pokoj")
	if location() != "pokoj":
		return
	# senność (od 2. życia): zmęczony konduktor w łóżku zasypia naprawdę i przesypia przystanki
	if sleep_on() and float(v.get("sleepy", 0.0)) >= float(_rule(["sleep", "sleepAt"], 30.0)):
		_start_sleep(false)
		return
	v.resting = true
	_ev("rest", {"on": true})


# =====================================================================
# Senność i sen (autorka, 18 grudnia: gracz widzi zmęczenie, klika spanie, przesypia przystanki, konsekwencje u demona;
# serum pozwala spać krótko). Od 2. życia (kartka kn_sen z przepisem na tabletki też jest od 2. życia).
# Senność rośnie z czasem bez snu, bez liczby na ekranie: od blurAt częstsze rozmycie, od lidsAt opadają powieki
# (klik nie trafia), od microAt chwilowe zaśnięcie (czarny ekran), przy 100 konduktor zasypia tam, gdzie stoi.
# Sen bez serum: kilka przystanków (stops), sen z serum: do następnego przystanku. Każdy przespany przystanek bez serum
# to +debt do daniny u demona (nikt nie kasował biletów); demon budzi śpiącego przy swoim stole.
# =====================================================================

func sleep_on() -> bool:
	return Game.run != null and Game.meta != null and not life0() and life_no() >= int(_rule(["sleep", "fromLife"], 2))


func sleeping() -> bool:
	var v = _v()
	return v != null and typeof(v.get("sleep")) == TYPE_DICTIONARY and not v.sleep.is_empty()


func sleepy() -> float:
	var v = _v()
	return float(v.get("sleepy", 0.0)) if v != null else 0.0


func sleep_debt() -> int:
	var v = _v()
	return int(v.get("slept", 0)) * int(_rule(["sleep", "debt"], 1)) if v != null else 0


func _start_sleep(forced: bool, serum: bool = false) -> void:
	var v = _v()
	var rng: Array = _rule(["sleep", "forcedStops" if forced else "stops"], [3, 5])
	var n := 1 if serum else Rng.irange(rng[0], rng[1])
	v.sleep = {"left": n, "serum": serum, "forced": forced, "n": 0}
	v.punching = []
	v.resting = true
	var ps := _ps()
	ps.lids = 0.0
	ps.micro = 0.0
	_ensure_meta()
	if not serum:
		Game.meta.v2.sleptOnce = true
	_ev("sleep", {"on": true, "serum": serum, "forced": forced})


## Wołane z Game.arrive przed wejściem na przystanek. Demon budzi śpiącego przy stole.
func sleep_arrive(kind: String) -> void:
	var v = _v()
	if v == null or not sleeping():
		return
	var s: Dictionary = v.sleep
	s.n = int(s.get("n", 0)) + 1
	if not bool(s.serum):
		v.slept = int(v.get("slept", 0)) + 1
	s.left = int(s.left) - 1
	if int(s.left) <= 0 or kind == "demon":
		_wake_sleep()


func _wake_sleep() -> void:
	var v = _v()
	var s: Dictionary = v.sleep
	v.sleep = {}
	v.resting = false
	v.sleepy = 0.0 if bool(s.get("serum", false)) else float(_rule(["sleep", "wakeLeft"], 10.0))
	v.stamina = float(_rule(["stamina", "max"], 100.0))
	var ps := _ps()
	ps.blurT = _rand_range(ps_rule("blurEvery", [45, 100]))
	_ev("sleep", {"on": false, "serum": bool(s.get("serum", false)), "n": int(s.get("n", 0))})
	if bool(s.get("serum", false)):
		think("t_sen2")
	elif bool(s.get("forced", false)):
		think("t_sen3")
	else:
		think("t_sen1")


func _tick_sleep(dt: float, real: float) -> void:
	var r = Game.run
	var v: Dictionary = r.v2
	if not sleep_on():
		return
	if sleeping():
		return
	# autorka, 19 grudnia: serum to zastrzyk; sekunda animacji, potem sen do następnego przystanku
	var ps0 := _ps()
	if float(ps0.get("needle", 0.0)) > 0.0:
		ps0.needle = maxf(0.0, float(ps0.needle) - real)
		if float(ps0.needle) <= 0.0:
			_start_sleep(false, true)
		return
	if not (r.phase == "travel" or r.phase == "stop" or r.phase == "black") or String(v.faint.state) != "none":
		return
	var s := float(v.get("sleepy", 0.0))
	if bool(v.resting) and String(v.location) == "pokoj":
		s -= float(_rule(["sleep", "bedFall"], 0.5)) * dt
	else:
		s += float(_rule(["sleep", "rise"], 0.07)) * dt
	v.sleepy = clampf(s, 0.0, 100.0)
	var ps := _ps()
	for k in ["lids", "micro"]:
		if float(ps.get(k, 0.0)) > 0.0:
			ps[k] = maxf(0.0, float(ps[k]) - real)
	if float(v.sleepy) >= 100.0:
		think("t_sen0")
		_start_sleep(true)
		return
	if float(v.sleepy) >= float(_rule(["sleep", "lidsAt"], 75.0)):
		ps.lidsT = float(ps.get("lidsT", _rand_range(_rule(["sleep", "lidsEvery"], [16, 28])))) - real
		if float(ps.lidsT) <= 0.0:
			ps.lidsT = _rand_range(_rule(["sleep", "lidsEvery"], [16, 28]))
			ps.lids = float(_rule(["sleep", "lidsTime"], 1.3))
	if float(v.sleepy) >= float(_rule(["sleep", "microAt"], 92.0)):
		ps.microT = float(ps.get("microT", _rand_range(_rule(["sleep", "microEvery"], [18, 30])))) - real
		if float(ps.microT) <= 0.0:
			ps.microT = _rand_range(_rule(["sleep", "microEvery"], [18, 30]))
			ps.micro = float(_rule(["sleep", "microTime"], 2.5))
			v.punching = []


# =====================================================================
# Głód i pragnienie konduktora (autorka, 18 grudnia). Bez liczb na ekranie: myśl konduktora,
# szybsze zmęczenie i słabszy odpoczynek, a przy pustym żołądku albo gardle siły uciekają same (omdlenia).
# =====================================================================

func body_on() -> bool:
	var v = _v()
	return v != null and not life0() and bool(_rule(["body", "on"], true))


func hunger() -> float:
	var v = _v()
	return float(v.get("hunger", 0.0)) if v != null else 0.0


func thirst() -> float:
	var v = _v()
	return float(v.get("thirst", 0.0)) if v != null else 0.0


## Mnożnik zmęczenia: każda potrzeba powyżej progu „weak” dokłada weakMul.
func body_mul() -> float:
	if not body_on():
		return 1.0
	var weak := float(_rule(["body", "weak"], 80.0))
	var add := float(_rule(["body", "weakMul"], 0.5))
	var m := 1.0
	if hunger() >= weak:
		m += add
	if thirst() >= weak:
		m += add
	return m


## Siły uciekające na sekundę, gdy głód albo pragnienie dojdą do końca.
func body_drain() -> float:
	if not body_on():
		return 0.0
	var d := 0.0
	var st := float(_rule(["body", "starve"], 0.5))
	if hunger() >= 100.0:
		d += st
	if thirst() >= 100.0:
		d += st
	return d


func _tick_body(dt: float) -> void:
	var r = Game.run
	var v = _v()
	if not body_on() or scene_active() or String(v.faint.state) != "none":
		return
	if not (r.phase == "travel" or r.phase == "stop" or r.phase == "black"):
		return
	var warn := float(_rule(["body", "warn"], 60.0))
	for need in ["hunger", "thirst"]:
		var rate := float(_rule(["body", need + "Min"], 3.0)) / 60.0
		var was := float(v.get(need, 0.0))
		var now := minf(100.0, was + rate * dt)
		v[need] = now
		if was < warn and now >= warn and not bool(v.get(need + "Said", false)):
			v[need + "Said"] = true
			_ev("self_say", {"text": _say(["body", "hungry" if need == "hunger" else "thirsty"], "")})


## Co konduktor może zjeść (need "hunger") albo wypić ("thirst") z ekwipunku: pierwsza rzecz z listy, którą ma.
func body_item(need: String) -> String:
	var defs: Dictionary = _rule(["body", "food" if need == "hunger" else "drink"], {})
	for id in defs.keys():
		if body_n(String(id)) >= 1.0:
			return String(id)
	return ""


## Ile konduktor ma jedzenia albo picia: materiały (woda, warzywa, dania) leżą w zapasach, reszta w ekwipunku.
func body_n(id: String) -> float:
	return float(Game.run.items.get(id, 0)) if Data.items.has(id) else Ext.inv_count(id)


## Zjedz albo wypij jedną rzecz (need: "hunger" | "thirst"). Zwraca false, gdy nie ma czego.
func body_use(need: String) -> bool:
	var v = _v()
	var id := body_item(need)
	if v == null or id == "":
		return false
	var defs: Dictionary = _rule(["body", "food" if need == "hunger" else "drink"], {})
	if Data.items.has(id):
		Game.add(id, -1.0)
	else:
		Ext._inv_take(id, 1.0)
	v[need] = maxf(0.0, float(v.get(need, 0.0)) - float(defs.get(id, 50.0)))
	if float(v[need]) < float(_rule(["body", "warn"], 60.0)):
		v[need + "Said"] = false
	_ev("body", {"need": need, "id": id})
	return true


func faint() -> Dictionary:
	var v = _v()
	if v == null:
		return {"state": "none", "t": 0.0, "need": 12, "done": 0, "time": 4.0}
	return v.faint


const QTE_LETTERS := ["F", "G", "H", "J", "L", "Z", "X", "C", "V", "B", "N"]
const QTE_ARROWS := ["left", "right", "up", "down"]


## Lek na omdlenie, po który sięga konduktor: krople z kwiatu (z laboratorium), liść kwiatu albo nic.
func faint_med() -> String:
	var v = _v()
	if v != null and int(v.meds.get("krople", 0)) >= 1:
		return "krople"
	if Ext.inv_count("lisc") >= 1.0:
		return "lisc"
	return ""


## Jak trzeba się ratować: pierwsze omdlenie zawsze przyciskiem, potem przycisk, litera albo strzałka.
func _qte_input() -> Dictionary:
	_ensure_meta()
	var modes: Array = _rule(["faint", "modes"], ["click", "key", "arrow"])
	var mode := "click"
	if int(Game.meta.v2.get("faints", 0)) > 0 and not modes.is_empty():
		mode = String(Rng.pick(modes))
	match mode:
		"key":
			return {"mode": "key", "key": String(Rng.pick(QTE_LETTERS))}
		"arrow":
			return {"mode": "arrow", "key": String(Rng.pick(QTE_ARROWS))}
	return {"mode": "click", "key": ""}


func _start_warning() -> void:
	var v: Dictionary = Game.run.v2
	_ensure_meta()
	var need := maxi(4, int(_rule(["stamina", "qteNeed"], 12)) - 2 * mu("v_clicks"))
	var time := float(_rule(["stamina", "qteTime"], 4.0)) + mu("v_reaction")
	var med := faint_med()
	match med:
		"krople":
			need = maxi(3, int(ceil(float(need) * float(_rule(["faint", "dropsNeed"], 0.5)))))
		"":
			need = int(ceil(float(need) * float(_rule(["faint", "bareNeed"], 1.5))))
	var inp := _qte_input()
	var sym := _say(["faint", "symptom"], "Ból głowy rozsadza ci skronie.")
	v.faint = {"state": "warning", "t": 0.0, "need": need, "done": 0, "time": time, "cd": 0.0,
		"mode": String(inp.mode), "key": String(inp.key), "med": med, "symptom": sym}
	Game.meta.v2.faints = int(Game.meta.v2.get("faints", 0)) + 1
	v.resting = false
	v.punching.clear()
	if Game.run.has("x"):
		Game.run.x.window.open = false
	_ev("faint", {"state": "warning", "symptom": sym, "mode": String(inp.mode), "key": String(inp.key), "med": med, "say": _say(["faint", "say"], "Boli mnie głowa."),
		"text": _say(["faint", "warn"], "Ciemnieje ci przed oczami. Rozetrzyj liście na skroniach, szybko!")})
	Bus.sfx.emit("heartbeat")


## Czego oczekuje QTE: "click" (przycisk, LPM albo Spacja), "key:F" (litera) albo "arrow:left" (strzałka).
func qte_expect() -> String:
	var v = _v()
	if v == null or String(v.faint.state) != "warning":
		return ""
	var mode := String(v.faint.get("mode", "click"))
	if mode == "click":
		return "click"
	return "%s:%s" % [mode, String(v.faint.get("key", ""))]


## Jedno kliknięcie albo naciśnięcie w QTE. input: "click", "space", "key:F", "arrow:left".
## Zwraca true, gdy się liczy (zły klawisz nic nie daje).
func qte_click(input: String = "") -> bool:
	var v = _v()
	if v == null or String(v.faint.state) != "warning":
		return false
	var want := qte_expect()
	if input == "":
		input = want   # wywołanie bez argumentu (stare testy, symulacja): zawsze właściwe
	if input == "space":
		input = "click"
	if input != want:
		return false
	v.faint.done = int(v.faint.done) + 1
	if int(v.faint.done) >= int(v.faint.need):
		_faint_saved()
	return true


func _faint_saved() -> void:
	var v: Dictionary = Game.run.v2
	var power := 1.0 + 0.25 * mu("v_medpower")
	var st := float(_rule(["stamina", "saved"], 40.0)) * power
	match String(v.faint.get("med", "")):
		"krople":
			var mk := "krople"
			if int(v.meds.get(mk, 0)) >= 1:
				v.meds[mk] = int(v.meds[mk]) - 1
				st += 40.0 * power
		"lisc":
			if Ext.inv_count("lisc") >= 1.0:
				Ext._inv_take("lisc", 1)
				st += 20.0 * power
	v.stamina = minf(float(_rule(["stamina", "max"], 100.0)), st)
	v.faint = {"state": "none", "t": 0.0, "need": 0, "done": 0, "time": 0.0, "cd": 25.0}
	_ev("faint", {"state": "saved", "text": _say(["faint", "saved"], "Zapach liści wraca cię do wagonu. Jeszcze stoisz.")})
	Bus.sfx.emit("good")


func _faint_fail() -> void:
	var r = Game.run
	var v: Dictionary = r.v2
	v.faint = {"state": "fainted", "t": 0.0, "need": 0, "done": 0, "time": float(_rule(["stamina", "fainted"], 5.0)), "cd": 0.0}
	v.punching.clear()
	var text := _say(["faint", "fainted"], "Zemdlałeś.")
	# Prompt 6: przegapione omdlenie zabiera część zebranych sekund (energii z biletów)
	var en := int(v.get("energy", 0))
	if en > 0:
		var lr: Array = _rule(["faint", "energyLoss"], [0.15, 0.25])
		var lost := maxi(1, int(round(float(en) * (float(lr[0]) + Rng.next() * (float(lr[1]) - float(lr[0]))))))
		v.energy = en - lost
		text += " Uciekło ci %d %s zebranej energii." % [lost, _sec_word(lost)]
		_ev("energy", {"n": -lost, "why": "faint"})
	var roll := Rng.next()
	if roll < 0.35 and float(r.items.pieniadze) > 1.0:
		var cash := floorf(float(r.items.pieniadze) * (0.1 + Rng.next() * 0.15))
		Game.add("pieniadze", -cash)
		text += " Ktoś przeszukał ci kieszenie: brakuje %s pieniędzy." % Pal.fmt(cash)
	elif roll < 0.6 and r.has("x") and not r.x.inv.is_empty():
		var k: String = Rng.pick(r.x.inv.keys())
		var n := ceilf(float(r.x.inv[k]) * 0.5)
		Ext._inv_take(k, n)
		text += " Zniknęło: %s ×%s." % [Data.item_name(k), Pal.fmt(n)]
	add_pech("faint")
	# odpowiedź autorki: po przebudzeniu „Wygląda to, jakbym ominął przystanek”: przystanek mija bez gracza
	v.faintSkip = _faint_skip_stop()
	_ps().fear = -1.0
	_ev("faint", {"state": "fainted", "text": text})
	_log(text, "bad")
	Bus.sfx.emit("faint")


## Omdlenie mija przystanek: w drodze pociąg mija najbliższy przystanek bez postoju (poza przystankiem demona),
## na postoju pociąg odjeżdża bez gracza. Zwraca true, gdy gracz rzeczywiście ominął przystanek.
func _faint_skip_stop() -> bool:
	var r = Game.run
	match String(r.phase):
		"travel":
			if Game.kind_of(Data.station_at(Game.next_station_n())) == "demon":
				return false
			r.t = float(r.legDur)
			Game.arrive()
			if String(r.phase) == "stop" or String(r.phase) == "black":
				Game.depart()
				return true
			return false
		"stop", "black":
			Game.depart()
			return true
	return false


# ---------------------------------------------------------------- stany gracza (odpowiedź autorki o strzykawkach)
# Krwotok (nóż zdrajcy) zabiera siły; maść spowalnia go na chwilę, zielony zastrzyk zatrzymuje.
# Stres i strach: czarne plamy, bez białego zastrzyku na czas gracz traci przytomność.
# Presja: ekran drży; zastrzyk na presję pomaga zebrać myśli. Igła strzykawki się zużywa.

func ps_rule(key: String, def = null):
	return _rule(["playerState", key], def)


func _ps() -> Dictionary:
	var v = _v()
	if v == null:
		return {"bleed": false, "masc": 0.0, "fear": -1.0, "press": -1.0}
	if typeof(v.get("ps")) != TYPE_DICTIONARY:
		v.ps = {"bleed": false, "masc": 0.0, "fear": -1.0, "press": -1.0, "pressLeg": -1}
	return v.ps


## Dla interfejsu: krwawienie, czarne plamy (0..1), drżenie (0..1) i rozmycie ze zmęczenia (0..1).
func pstate() -> Dictionary:
	var ps := _ps()
	var ft := float(ps_rule("fearTime", 25.0))
	var pt := float(ps_rule("pressTime", 30.0))
	var blur := 0.0
	var bd := float(ps.get("blurDur", 0.0))
	if bd > 0.0 and float(ps.get("blur", -1.0)) >= 0.0:
		blur = sin(PI * clampf(1.0 - float(ps.blur) / bd, 0.0, 1.0))
	return {"bleed": bool(ps.bleed), "masc": float(ps.masc) > 0.0 or ps.has("cut"), "band": band_state(),
		"fear": (1.0 - clampf(float(ps.fear) / ft, 0.0, 1.0)) if float(ps.fear) >= 0.0 else 0.0,
		"press": clampf(float(ps.press) / pt, 0.0, 1.0) if float(ps.press) >= 0.0 else 0.0,
		"blur": blur, "blurPx": float(end_rule("headache", {}).get("px", 10.0)) if bool(ps.get("blurBig", false)) else float(ps_rule("blurPx", 6.0)),
		"scratch": clampf(float(ps.get("scratch", 0.0)) / maxf(0.01, float(end_rule("scratch", {}).get("time", 1.6))), 0.0, 1.0),
		"lids": sin(PI * clampf(1.0 - float(ps.get("lids", 0.0)) / maxf(0.1, float(_rule(["sleep", "lidsTime"], 1.3))), 0.0, 1.0)) if float(ps.get("lids", 0.0)) > 0.0 else 0.0,
		"dark": 1.0 if float(ps.get("micro", 0.0)) > 0.0 else (0.9 if sleeping() else 0.0),
		"needle": 1.0 - clampf(float(ps.get("needle", 0.0)) / maxf(0.1, float(_rule(["sleep", "needleTime"], 1.0))), 0.0, 1.0) if float(ps.get("needle", 0.0)) > 0.0 else 0.0}


## Odpowiedź autorki: zmęczenie od początku gry, bez wyjaśnienia. Co jakiś czas obraz na chwilę się rozmywa.
func _tick_blur(real: float) -> void:
	var r = Game.run
	if not (r.phase == "travel" or r.phase == "stop"):
		return
	var ps := _ps()
	if float(ps.get("blur", -1.0)) >= 0.0:
		ps.blur = float(ps.blur) - real
		if float(ps.blur) < 0.0:
			ps.blur = -1.0
			ps.blurBig = false
		return
	if not ps.has("blurT"):
		ps.blurT = _rand_range(ps_rule("blurEvery", [45, 100]))
	ps.blurT = float(ps.blurT) - real * (2.0 if sleep_on() and sleepy() >= float(_rule(["sleep", "blurAt"], 50.0)) else 1.0)
	if float(ps.blurT) > 0.0:
		return
	ps.blurT = _rand_range(ps_rule("blurEvery", [45, 100]))
	ps.blurDur = _rand_range(ps_rule("blurTime", [2.5, 4.5]))
	ps.blur = float(ps.blurDur)


func _rand_range(a) -> float:
	if typeof(a) == TYPE_ARRAY and a.size() >= 2:
		return float(a[0]) + Rng.next() * (float(a[1]) - float(a[0]))
	return float(a)


func bleed_start(text: String = "") -> void:
	var ps := _ps()
	ps.bleed = true
	ps.masc = 0.0
	ps.erase("cut")
	info_unlock("bleed")
	_ev("pstate", {"kind": "bleed", "on": true, "text": text})
	Bus.sfx.emit("bad")


func fear_start() -> void:
	var ps := _ps()
	if float(ps.fear) >= 0.0:
		return
	ps.fear = float(ps_rule("fearTime", 25.0))
	info_unlock("fear")
	_ev("pstate", {"kind": "fear", "on": true})
	Bus.sfx.emit("heartbeat")


func press_start() -> void:
	var ps := _ps()
	if float(ps.press) >= 0.0:
		return
	ps.press = float(ps_rule("pressTime", 30.0))
	info_unlock("press")
	_ev("pstate", {"kind": "press", "on": true, "text": _say(["pstate", "press"], "")})


## Autorka (17 grudnia): trzy strzykawki, każda na kilka rzeczy z jednej dziedziny (jak kolory opasek):
## `inject` to stany konduktora (strach, presja, krwotok), `ills` choroby, które zastrzyk leczy od razu.
func _inject(id: String, def: Dictionary) -> bool:
	var v = _v()
	var ps := _ps()
	var key := ""
	var whats: Array = def.inject if typeof(def.inject) == TYPE_ARRAY else [String(def.inject)]
	var done := []
	for what in whats:
		match String(what):
			"fear":
				if float(ps.fear) >= 0.0:
					ps.fear = -1.0
					key = "fearOk"
					done.append("fear")
			"bleed":
				var bk := Ext.bleeding_key()
				if bk != "":
					Ext.close_bleeding(bk)
					key = "bleedOk"
					done.append("bleed")
				elif bool(ps.bleed):
					ps.bleed = false
					ps.masc = 0.0
					ps.erase("cut")
					key = "bleedOk"
					done.append("bleed")
			"press":
				if float(ps.press) >= 0.0:
					ps.press = -1.0
					key = "pressOk"
					done.append("press")
	var ill := String(v.illness.get("id", "")) if typeof(v.get("illness")) == TYPE_DICTIONARY else ""
	var cured := ill != "" and (def.get("ills", []) as Array).has(ill)
	if key == "" and not cured:
		_ev("med", {"id": id, "ok": false, "text": _say(["pstate", "noNeed"], "Teraz nie potrzebujesz tego zastrzyku.")})
		return false
	v.meds[id] = int(v.meds[id]) - 1
	if key != "":
		_ev("med", {"id": id, "ok": true, "text": _say(["pstate", key], "Zastrzyk działa.")})
	for what in done:
		_ev("pstate", {"kind": what, "on": false})
	if cured:
		_cure()
	Bus.sfx.emit("good")
	return true


func _tick_pstate(dt: float, real: float) -> void:
	var r = Game.run
	var v: Dictionary = r.v2
	var ps := _ps()
	if String(v.faint.state) == "fainted":
		return
	_tick_blur(real)
	if float(ps.get("scratch", 0.0)) > 0.0:
		ps.scratch = maxf(0.0, float(ps.scratch) - real)
	if bool(ps.bleed):
		var k := float(ps_rule("mascPart", 0.5)) if float(ps.masc) > 0.0 else 1.0
		if ps.has("cut"):
			k *= float(_rule(["wounds", "cutPart"], 0.4))
		v.stamina = maxf(0.0, float(v.stamina) - float(ps_rule("bleedDrain", 1.2)) * k * dt)
		ps.masc = maxf(0.0, float(ps.masc) - dt)
		if ps.has("cut"):
			ps.cut = float(ps.cut) - dt
			if float(ps.cut) <= 0.0:
				_bleed_stop()
				scratch_add()
	if float(ps.fear) >= 0.0 and String(v.faint.state) == "none":
		ps.fear = float(ps.fear) - real
		if float(ps.fear) <= 0.0:
			ps.fear = -1.0
			_faint_fail()
			return
	if float(ps.press) >= 0.0:
		ps.press = float(ps.press) - real
		if float(ps.press) < 0.0:
			ps.press = -1.0
			_ev("pstate", {"kind": "press", "on": false})
	# presja: pod koniec przejazdu, gdy większość biletów jest jeszcze nieskasowana (czasem)
	if r.phase == "travel" and float(r.legDur) > 0.0 and float(r.t) / float(r.legDur) >= float(ps_rule("pressAt", 0.8)) and int(ps.get("pressLeg", -1)) != int(r.stats.stations):
		ps.pressLeg = int(r.stats.stations)
		var total := 0
		var open := 0
		for p in r.passengers:
			total += 1
			if bool(p.get("ticket", false)):
				open += 1
		if total > 0 and float(open) / float(total) >= float(ps_rule("pressUnpunched", 0.5)) and Rng.chance(float(ps_rule("pressChance", 0.12))):
			press_start()


func _sec_word(n: int) -> String:
	if n == 1:
		return "sekunda"
	if n % 10 >= 2 and n % 10 <= 4 and (n % 100 < 12 or n % 100 > 14):
		return "sekundy"
	return "sekund"


func _faint_wake() -> void:
	var v: Dictionary = Game.run.v2
	v.faint = {"state": "none", "t": 0.0, "need": 0, "done": 0, "time": 0.0, "cd": 30.0}
	v.stamina = float(_rule(["stamina", "woke"], 35.0))
	v.location = "wagon"
	_ev("location", {"location": "wagon", "wagon": int(v.wagon)})
	var woke := _say(["faint", "woke"], "")
	# odpowiedź autorki: po przebudzeniu komentarz gracza (jego kolorem), a w „Informacjach” wpis o omdleniu
	var said := _say(["faint", "wake" if bool(v.get("faintSkip", false)) else "wakeNoSkip"], "")
	v.faintSkip = false
	info_unlock("faint")
	# bez zwierzaka (jeszcze nie znaleziony albo zginął) żaden zwierzak nie siedzi obok
	if Game.run.pet == null and (woke.contains("zwierzak") or woke.contains("{pet}") or woke.contains("trąca cię nosem")):
		woke = ""
		var wl = Data.story.get("faint", {}).get("woke", [])
		for l in (wl if typeof(wl) == TYPE_ARRAY else []):
			if not String(l).contains("zwierzak") and not String(l).contains("{pet}"):
				woke = String(l)
				break
	_ev("faint", {"state": "woke", "text": woke.replace("{pet}", pet_name()), "say": said})


func _tick_stamina(dt: float, real: float) -> void:
	var r = Game.run
	var v: Dictionary = r.v2
	var f: Dictionary = v.faint
	match String(f.state):
		"warning":
			f.t = float(f.t) + real
			if float(f.t) >= float(f.time):
				_faint_fail()
			return
		"fainted":
			f.t = float(f.t) + real
			if float(f.t) >= float(f.time):
				_faint_wake()
			return
	var mx := float(_rule(["stamina", "max"], 100.0))
	var ill := illness()
	var sleep_k := 1.0
	if not ill.is_empty() and String(ill.effect) == "sleep":
		sleep_k = 1.0 - float(ill.power) * float(ill.severity)
	v.idle = float(v.idle) + dt
	var s := float(v.stamina)
	if String(v.location) == "wagon":
		s -= float(_rule(["stamina", "drain"], 0.05)) * dt * (1.0 - 0.1 * mu("v_stamina"))
	if not ill.is_empty() and String(ill.effect) == "fever":
		s -= float(ill.power) * float(ill.severity) * dt
	# głód i pragnienie: słabszy odpoczynek, a gdy całkiem pusto, siły uciekają same
	s -= body_drain() * dt
	sleep_k /= body_mul()
	if bool(v.resting) and String(v.location) == "pokoj":
		s += float(_rule(["stamina", "bedRegen"], 14.0)) * sleep_k * dt
	elif float(v.idle) > float(_rule(["stamina", "idleAfter"], 1.5)):
		s += float(_rule(["stamina", "idleRegen"], 2.0)) * sleep_k * dt
	v.stamina = clampf(s, 0.0, mx)
	f.cd = maxf(0.0, float(f.cd) - dt)
	if float(f.cd) > 0.0 or not (r.phase == "travel" or r.phase == "stop" or r.phase == "black") or r.eventId != null:
		return
	if float(v.stamina) <= 0.0:
		_start_warning()
		return
	var risk := 0.0
	if float(v.stamina) < float(_rule(["stamina", "riskBelow"], 20.0)):
		risk += float(_rule(["stamina", "riskPerSec"], 0.03)) * (1.0 - 0.1 * mu("v_stamina"))
	if not ill.is_empty():
		# Prompt 6: choroba cyklu = częstsze omdlenia (gorączka najbardziej)
		risk += float(_rule(["illnessFaint"], 0.003)) * float(ill.severity)
		if float(v.stamina) < 50.0:
			risk += float(_rule(["illnessFaint"], 0.003)) * float(ill.severity)
		if String(ill.effect) == "fever":
			risk += 0.004 * float(ill.severity)
	if risk > 0.0 and Rng.chance(risk * dt):
		_start_warning()


# =====================================================================
# Choroby i leki
# =====================================================================

func illness() -> Dictionary:
	var v = _v()
	if v == null or v.illness.is_empty():
		return {}
	var id := String(v.illness.id)
	var def: Dictionary = _rule(["illnesses", id], {})
	var st: Dictionary = Data.story.get("illness", {}).get(id, {})
	return {
		"id": id, "name": def.get("name", id), "severity": float(v.illness.severity), "cyclesLeft": int(v.illness.left),
		"known": known_cure(id), "cure": String(def.get("cure", "")), "alt": String(def.get("alt", "")),
		"effect": String(def.get("effect", "")), "power": float(def.get("power", 0.0)),
		"symptoms": st.get("symptom", []), "mirror": String(st.get("mirror", "")),
	}


func known_cure(ill_id: String) -> bool:
	_ensure_meta()
	return bool(Game.meta.v2.cures.get(ill_id, false))


func learn_cure(ill_id: String, text: String = "") -> void:
	_ensure_meta()
	if known_cure(ill_id):
		return
	Game.meta.v2.cures[ill_id] = true
	var name := String(_rule(["illnesses", ill_id, "name"], ill_id))
	_ev("theory", {"illness": ill_id, "text": text})
	_log("Wiesz już, jak leczyć: %s. Przepis trafia do laboratorium." % name.to_lower(), "good")


func _start_illness(which: String = "") -> void:
	var v: Dictionary = Game.run.v2
	var ids: Array = _rule(["illnesses"], {}).keys()
	if ids.is_empty():
		return
	var id: String = which if ids.has(which) else String(Rng.pick(ids))
	var cyc: Array = _rule(["illnessCycles"], [2, 3])
	var left := maxi(1, Rng.irange(int(cyc[0]), int(cyc[1])) - int(mu("v_immunity") / 2))
	v.illness = {"id": id, "severity": 0.35, "left": left}
	info_unlock("illness")
	var st: Dictionary = Data.story.get("illness", {}).get(id, {})
	var sym: Array = st.get("symptom", [])
	var text := String(Rng.pick(sym)) if not sym.is_empty() else "Coś jest nie tak z twoim ciałem. Skoki między światami zostawiają ślad."
	_ev("illness", {"id": id, "text": text})
	_log(text, "bad")
	Bus.sfx.emit("bad")


func _cure() -> void:
	var v: Dictionary = Game.run.v2
	var id := String(v.illness.get("id", ""))
	v.illness = {}
	_ev("illness", {"id": "", "cured": id, "text": "Objawy mijają. Lustro znowu pokazuje tylko zmęczenie."})


func use_med(id: String) -> bool:
	var v = _v()
	if v == null:
		return false
	var def: Dictionary = _rule(["meds", id], {})
	if def.is_empty() or int(v.meds.get(id, 0)) < 1:
		return false
	if def.has("inject"):
		return _inject(id, def)
	if bool(def.get("sleep", false)):
		# serum na sen: zastrzyk (sekunda animacji), potem konduktor idzie spać do następnego przystanku
		if not sleep_on() or sleeping() or float(_ps().get("needle", 0.0)) > 0.0 or not can_act():
			return false
		v.meds[id] = int(v.meds[id]) - 1
		_ps().needle = float(_rule(["sleep", "needleTime"], 1.0))
		v.punching = []
		_ev("med", {"id": id, "ok": true, "text": ""})
		return true
	if bool(def.get("awake", false)):
		# tabletki z kofeiną: senność spada, każda następna w tym życiu działa słabiej
		v.meds[id] = int(v.meds[id]) - 1
		var k := pow(float(_rule(["sleep", "tolerance"], 0.75)), float(v.get("caf", 0)))
		v.caf = int(v.get("caf", 0)) + 1
		v.sleepy = maxf(0.0, float(v.get("sleepy", 0.0)) - float(_rule(["sleep", "tablet"], 45.0)) * k)
		var ps := _ps()
		ps.blurT = _rand_range(ps_rule("blurEvery", [45, 100]))
		_ev("med", {"id": id, "ok": true, "text": ""})
		return true
	if bool(def.get("faint", false)):
		_ev("med", {"id": id, "ok": false, "text": "%s czekają na chwilę, gdy zacznie ci ciemnieć przed oczami. Sięgniesz po nie sam." % String(def.name)})
		return false
	# Odpowiedź autorki: maść z czarnego kwiatu zatrzymuje w czasie krwotok po ręce albo nodze zabranej przez demona,
	# maść z wyciągu z kwiatu goi rany (zadrapania) i przyspiesza gojenie po krwotoku.
	if bool(def.get("bleed", false)):
		var bk := Ext.bleeding_key()
		var ps := _ps()
		if bk == "" and (bool(ps.bleed) or band_state() > 0):
			# autorka (30 grudnia): maść jest lepsza niż bandaż: zatrzymuje krwawienie od razu, bandaża już nie trzeba zmieniać
			v.meds[id] = int(v.meds[id]) - 1
			v.erase("band")
			if bool(ps.bleed):
				_bleed_stop()
			_ev("med", {"id": id, "ok": true, "text": _say(["pstate", "masc"], "Krwawienie ustaje.")})
			return true
		if bk == "":
			_ev("med", {"id": id, "ok": false, "text": "Nic nie krwawi. Maść zostaje w apteczce."})
			return false
		v.meds[id] = int(v.meds[id]) - 1
		Ext.stop_bleeding(bk)
		_ev("med", {"id": id, "ok": true, "text": "Krwotok staje w miejscu."})
		return true
	if bool(def.get("wound", false)):
		if bool(v.get("scratch", false)):
			v.meds[id] = int(v.meds[id]) - 1
			scratch_add(-1)
			_ev("med", {"id": id, "ok": true, "text": "Smarujesz zadrapanie. Piecze chwilę, potem przestaje."})
			return true
		if Ext.heal_wound():
			v.meds[id] = int(v.meds[id]) - 1
			_ev("med", {"id": id, "ok": true, "text": "Rana goi się szybciej."})
			return true
		_ev("med", {"id": id, "ok": false, "text": "Nie masz rany do opatrzenia."})
		return false
	if (id == "masc_kwiat") and bool(v.get("scratch", false)):
		v.meds[id] = int(v.meds[id]) - 1
		scratch_add(-1)
		_ev("med", {"id": id, "ok": true, "text": "Smarujesz zadrapanie. Piecze chwilę, potem przestaje."})
		return true
	if v.illness.is_empty():
		_ev("med", {"id": id, "ok": false, "text": "Nic ci nie dolega. Lek zostaje w apteczce."})
		return false
	v.meds[id] = int(v.meds[id]) - 1
	var ill_id := String(v.illness.id)
	if String(def.get("illness", "")) != ill_id and not bool(def.get("any", false)) and not (def.get("also", []) as Array).has(ill_id):
		_ev("med", {"id": id, "ok": false, "text": "%s nie pomaga. To nie ta choroba." % String(def.name)})
		Bus.sfx.emit("bad")
		return true
	var power := float(def.get("power", 0.35 if id == "oklad" else 0.6)) * (1.0 + 0.25 * mu("v_medpower"))
	v.illness.severity = float(v.illness.severity) - power
	Game.meta.v2.cures[ill_id] = true
	if float(v.illness.severity) <= 0.0:
		_cure()
		_ev("med", {"id": id, "ok": true, "text": "%s działa. Choroba ustępuje." % String(def.name)})
	else:
		_ev("med", {"id": id, "ok": true, "text": "%s pomaga, ale objawy jeszcze wracają." % String(def.name)})
	Bus.sfx.emit("good")
	return true


func meds() -> Array:
	var v = _v()
	var out := []
	var defs: Dictionary = _rule(["meds"], {})
	for id in defs.keys():
		var d: Dictionary = defs[id]
		# Prompt 31: strzykawek nie widać w apteczce, zanim gracz jakąś znajdzie
		if d.has("inject") and (v == null or int(v.meds.get(id, 0)) < 1):
			continue
		var known: bool = known_cure(String(d.get("illness", ""))) or bool(d.get("faint", false)) or d.has("inject") or bool(d.get("any", false)) or bool(d.get("wound", false)) or bool(d.get("bleed", false)) or String(id) == "masc_kwiat"
		out.append({"id": id, "name": d.name, "have": int(v.meds.get(id, 0)) if v != null else 0, "known": known, "cures": String(d.get("illness", "")), "faint": bool(d.get("faint", false))})
	return out


## Ulepszenie z drzewka, które odblokowuje lek lub przepis (`"tree": id` w v2_rules).
## Autorka (18 grudnia): zielony lek („sci”) wynajduje naukowiec-sojusznik (wiedza zostaje po śmierci,
## `meta.v2.learned`). Potem gracz może odblokować go w drzewku (`v_green`) i robić sam, bez naukowca.
func tree_ok(def: Dictionary) -> bool:
	if bool(def.get("sci", false)) and not green_ok():
		return false
	return not def.has("tree") or mu(String(def.tree)) >= 1


## Zielony lek dostępny: wynaleziony i (naukowiec-sojusznik jest teraz albo węzeł v_green kupiony).
func green_ok() -> bool:
	if not sci_learned():
		return false
	if mu("v_green") >= 1:
		return true
	var sci: Array = end_rule("scientists", [])
	for a in allies():
		if sci.has(String(a.get("job", ""))):
			return true
	return false


func sci_learned() -> bool:
	for j in end_rule("scientists", []):
		if ally_job(String(j)):
			return true
	return false


func syringe_seen(id: String) -> bool:
	return Game.meta != null and typeof(Game.meta.get("v2")) == TYPE_DICTIONARY and bool(Game.meta.v2.get("syrSeen", {}).get(id, false))


func _mark_med(id: String) -> void:
	if _rule(["meds", id, "inject"]) == null:
		return
	_ensure_meta()
	if typeof(Game.meta.v2.get("syrSeen")) != TYPE_DICTIONARY:
		Game.meta.v2.syrSeen = {}
	Game.meta.v2.syrSeen[id] = true
	if id == "strz_zielony":
		info_unlock("green")


func med_name(id: String) -> String:
	return String(_rule(["meds", id, "name"], Data.item_name(id)))


## Wołane z Ext.talk: pasażer może zdradzić, jak leczyć chorobę.
func on_talk(res: Dictionary) -> void:
	var v = _v()
	if v == null or String(res.get("kind", "")) == "evasive":
		return
	var target := ""
	if not v.illness.is_empty() and not known_cure(String(v.illness.id)) and Rng.chance(0.35):
		target = String(v.illness.id)
	elif Rng.chance(0.06):
		var unknown := []
		for id in _rule(["illnesses"], {}).keys():
			if not known_cure(id):
				unknown.append(id)
		if not unknown.is_empty():
			target = Rng.pick(unknown)
	if target == "":
		return
	var th: Array = Data.story.get("illness", {}).get(target, {}).get("theory", [])
	var text := String(Rng.pick(th)) if not th.is_empty() else "Mówi, że zna sposób na to, co łapie się między światami."
	res.kind = "theory"
	res.text = text
	res.illness = target
	learn_cure(target, text)


# =====================================================================
# Autokliker, turbo i zwolnienie
# =====================================================================

func auto_unlocked() -> bool:
	return mu("v_auto") > 0


func auto_rate() -> float:
	if not auto_unlocked():
		return 0.0
	return float(_rule(["auto", "base"], 1.0)) + float(_rule(["auto", "step"], 1.0)) * mu("v_auto_rate")


func auto_on() -> bool:
	var v = _v()
	return auto_unlocked() and v != null and bool(v.auto.on)


func toggle_auto() -> void:
	var v = _v()
	if v == null or not auto_unlocked():
		return
	v.auto.on = not bool(v.auto.on)
	_ev("autoclick", {"on": v.auto.on})


func _tick_auto(dt: float) -> void:
	var r = Game.run
	var v: Dictionary = r.v2
	if not auto_on() or not Game.clickable() or collect_blocked():
		v.auto.acc = 0.0
		return
	v.auto.acc = float(v.auto.acc) + auto_rate() * dt
	var guard := 0
	while float(v.auto.acc) >= 1.0 and guard < 20:
		v.auto.acc = float(v.auto.acc) - 1.0
		guard += 1
		_auto_click()


func _auto_click() -> void:
	var r = Game.run
	var power := float(_rule(["auto", "power"], 0.6))
	# Autokliker obsługuje tylko drobne rzeczy: uspokajanie dzieci i kasowanie biletów (Prompt 5)
	if r.has("x"):
		for k in r.x.kids:
			if not k.sat:
				Ext.click_kid(k.id, null, null)
				return
	if punching().size() < punch_slots():
		for p in r.passengers:
			if p.get("ticket", false) and not _is_punching(p.id) and not bool(p.get("scientist", false)):
				if _punch(p):
					return


## Napis „+łup” na podłodze tylko wtedy, gdy gracz jest w wagonie (automaty pracują i pod jego nieobecność).
func _gain_here(res: Dictionary, u: float, v: float, source: String) -> void:
	var g := {"item": res.id, "n": res.n, "x": null, "y": null, "kind": "item", "source": source}
	if location() == "wagon":
		g.u = u
		g.v = v
	Bus.gain.emit(g)


## Odpowiedź autorki: T przyspiesza dopiero od 25. przystanku (delikatnie), mocniej od 40.;
## siłę podnoszą poziomy kupione za punkty po grze.
func turbo_unlocked() -> bool:
	var r = Game.run
	return mu("x_turbo") > 0 and r != null and int(r.station) >= int(_rule(["turbo", "from"], 25))


func turbo_mul() -> float:
	var r = Game.run
	var lv := mu("x_turbo")
	if r == null or lv <= 0:
		return 1.0
	var k := 1.0 if int(r.station) >= int(_rule(["turbo", "full"], 40)) else float(_rule(["turbo", "early"], 0.5))
	return 1.0 + float(_rule(["turbo", "step"], 0.3)) * lv * k


func turbo() -> bool:
	var v = _v()
	return turbo_unlocked() and v != null and bool(v.turbo)


func toggle_turbo() -> void:
	var v = _v()
	if v == null or not turbo_unlocked():
		return
	v.turbo = not bool(v.turbo)
	_ev("turbo", {"on": v.turbo})


## Zwolnienie Z (autorka, 25 grudnia: T dalej przyspiesza, zatrzymanie to za dużo, czasowe zwolnienie może być).
## Węzeł x_slow w drzewku od 4. życia (lives.slow, Prog.stage_seen): na chwilę wszystko dzieje się wolniej
## (v2_rules.slow.mul) przez dur + durStep × (poziom − 1) s czasu gry; jedno między przystankami (ładunek wraca w on_arrive).
func slow_unlocked() -> bool:
	return Game.run != null and not life0() and mu("x_slow") > 0


func slow_active() -> bool:
	var v = _v()
	return v != null and float(v.get("slowLeft", 0.0)) > 0.0


func slow_ready() -> bool:
	var v = _v()
	return slow_unlocked() and not slow_active() and v != null and bool(v.get("slowCharge", true))


## Klawisz Z. Tylko w jeździe, na postoju i na czarnym przystanku; nie we śnie, przy omdleniu, przy stole demona ani w scenie.
func slow_start() -> bool:
	var r = Game.run
	var v = _v()
	if v == null or bool(r.get("over", false)) or not slow_ready() or not can_act():
		return false
	if not (r.phase == "travel" or r.phase == "stop" or r.phase == "black"):
		return false
	if sleeping() or String(v.faint.state) != "none" or scene_active():
		return false
	v.slowLeft = float(_rule(["slow", "dur"], 10.0)) + float(_rule(["slow", "durStep"], 2.5)) * maxi(0, mu("x_slow") - 1)
	v.slowCharge = false
	_ev("slow", {"on": true})
	return true


## Zwolnienie mija w czasie gry (dt z Game.tick, już zwolniony).
func _tick_slow(dt: float) -> void:
	var v = _v()
	if v == null or float(v.get("slowLeft", 0.0)) <= 0.0:
		return
	v.slowLeft = maxf(0.0, float(v.slowLeft) - dt)
	if float(v.slowLeft) <= 0.0:
		_ev("slow", {"on": false})


## Mnożnik czasu symulacji (Game.tick). Turbo i zwolnienie nie działają przy omdleniu ani u demona; zwolnienie ma pierwszeństwo przed T.
func time_scale() -> float:
	var r = Game.run
	if r != null and sleeping() and (r.phase == "travel" or r.phase == "stop" or r.phase == "black"):
		return float(_rule(["sleep", "mul"], 8.0))
	if r == null or not can_act():
		return 1.0
	var moving: bool = r.phase == "travel" or r.phase == "stop" or r.phase == "black"
	if moving and slow_active():
		return float(_rule(["slow", "mul"], 0.5))
	if moving and turbo():
		return turbo_mul()
	return 1.0


# =====================================================================
# Plan stacji, dron
# =====================================================================

func _plan(n: int) -> Dictionary:
	var v = _v()
	var key := str(n)
	if v.plan.has(key):
		return v.plan[key]
	var st := Data.station_at(n)
	var kind := Game.kind_of(st) if Game.run != null else String(st.kind)
	var p := {"kind": kind}
	match kind:
		"safe":
			p.trader = Rng.chance(float(_rule(["trade", "chance"], 0.6)))
			# Prompt 10: co leży na peronie i czy rośnie kwiat, losowane z góry (dron to odkrywa)
			p.items = _plan_items(String(st.get("table", "car")) if st.get("table") != null else "car", 16)
			p.flower = flower_known() and Rng.chance(float(_rule(["flower", "chance"], 0.35)))
		"black":
			p.vanish = int(Rng.weighted([0, 1, 2, 3, 4, 5, 6, 7], func(k): return [1, 3, 5, 5, 3, 2, 1, 1][k]))
			p.items = _plan_items("czern", 6)
		"demon":
			p.hungry = Rng.chance(0.5)
	v.plan[key] = p
	# sprzątanie starych wpisów
	for k in v.plan.keys():
		if int(k) < n - 6:
			v.plan.erase(k)
	return p


func _plan_items(table: String, n: int) -> Array:
	var out := []
	if not Data.loot_tables.has(table):
		return out
	for i in n:
		out.append(String(Game.roll_entry(table).id))
	return out


## Następny zaplanowany przedmiot na tym przystanku ("" = brak planu, losuje się zwykle).
func next_planned_item(n: int) -> String:
	var p := _plan(n)
	var items: Array = p.get("items", [])
	if items.is_empty():
		return ""
	var id := String(items.pop_front())
	return id if Data.items.has(id) else ""


## Ile znalezisk pojawi się na przystanku (jak w Game.enter_stop / enter_black).
func planned_item_count(kind: String) -> int:
	if kind == "black":
		return 3
	return 6 + Game.gear_lvl("siatka") + Ext.stop_loot_bonus()


## Opis znalezisk z planu przystanku: nazwy przedmiotów (bez powtórzeń) i kwiat.
func planned_find_text(n: int) -> String:
	var p := _plan(n)
	var kind := String(p.get("kind", ""))
	if kind != "safe" and kind != "black":
		return ""
	var items: Array = p.get("items", [])
	var names := []
	for id in items.slice(0, planned_item_count(kind)):
		var nm := Data.item_name(String(id)).to_lower()
		if not names.has(nm):
			names.append(nm)
	var parts := []
	if not names.is_empty():
		parts.append(("Na peronie: %s." if kind == "safe" else "W ciemności: %s.") % ", ".join(names))
	if bool(p.get("flower", false)):
		parts.append("W szparze peronu rośnie żółto-fioletowy kwiat.")
	return " ".join(parts)


func planned_vanish(n: int) -> int:
	var p := _plan(n)
	return int(p.get("vanish", 2))


## Modyfikator szansy, że demon przyjmie mięso (dron widział, czy jest syty).
func demon_mood(n: int) -> float:
	var p := _plan(n)
	return -0.1 if bool(p.get("hungry", false)) else 0.1


func drone_unlocked() -> bool:
	return mu("v_drone") > 0


## Autorka (18 grudnia): dron ma sens tylko, gdy pociąg stoi na peronie (postój), więc startuje tylko wtedy.
func drone_ready() -> bool:
	var v = _v()
	return drone_unlocked() and v != null and str(Game.run.phase) == "stop" and float(v.drone.cd) <= 0.0 and float(v.drone.anim) <= 0.0


func drone_launch() -> bool:
	var v = _v()
	if not drone_ready():
		return false
	v.drone.anim = float(_rule(["drone", "scan"], 5.0))
	_ev("drone", {"state": "out"})
	Bus.sfx.emit("whoosh")
	return true


func drone_acc() -> float:
	var lvl := mu("v_drone")
	return clampf(float(_rule(["drone", "acc"], 0.55)) + float(_rule(["drone", "accStep"], 0.15)) * (lvl - 1) + 0.04 * mu("v_machines"), 0.0, 0.98)


func _drone_compute() -> void:
	var r = Game.run
	var v: Dictionary = r.v2
	var rng := mu("v_drone")
	var acc := drone_acc()
	var base := Game.next_station_n() - 1
	var out := []
	for i in range(1, rng + 1):
		var n := base + i
		var st := Data.station_at(n)
		var p := _plan(n)
		var right := Rng.chance(acc)
		var guess := ""
		match String(p.kind):
			"safe":
				var tr: bool = bool(p.get("trader", false))
				if not right:
					tr = not tr
				guess = "Na peronie stoi handlarz." if tr else "Handlarza nie widać."
			"black":
				var van := int(p.get("vanish", 2))
				if not right:
					van = maxi(0, van + (Rng.irange(1, 3) * (1 if Rng.chance(0.5) else -1)))
				guess = "Zniknie około %d osób." % van
			"demon":
				var h: bool = bool(p.get("hungry", false))
				if not right:
					h = not h
				guess = "Demon wygląda na głodnego. Mięso przyjmie niechętnie." if h else "Demon wygląda na sytego. Mięso przyjmie chętniej."
		# Prompt 10: dron odkrywa, co jest na następnym przystanku (przedmioty, kwiaty)
		var find := planned_find_text(n) if i == 1 else ""
		out.append({"n": n, "name": st.name, "kind": String(p.kind), "world": st.world, "guess": guess, "sure": acc, "find": find})
	v.drone.scan = {"stations": out, "acc": acc, "range": rng, "at": int(r.station)}
	v.drone.cd = float(_rule(["drone", "cooldown"], 40.0)) * pow(0.85, mu("v_machines"))
	_ev("drone", {"state": "done"})
	curio_try("drone")


func drone_scan() -> Dictionary:
	var v = _v()
	if v == null or not drone_unlocked():
		return {}
	var s: Dictionary = v.drone.scan.duplicate()
	s.busy = float(v.drone.anim) > 0.0
	s.cd = float(v.drone.cd)
	return s


func _tick_drone(dt: float) -> void:
	var v: Dictionary = Game.run.v2
	if float(v.drone.anim) > 0.0:
		v.drone.anim = float(v.drone.anim) - dt
		if float(v.drone.anim) <= 0.0:
			v.drone.anim = 0.0
			_drone_compute()
	elif float(v.drone.cd) > 0.0:
		v.drone.cd = maxf(0.0, float(v.drone.cd) - dt)


# =====================================================================
# Handel
# =====================================================================

func trade_open() -> bool:
	var r = Game.run
	var v = _v()
	return v != null and r.phase == "stop" and int(v.trade.station) == int(r.station) and not v.trade.offers.is_empty()


func _gen_offers() -> void:
	var r = Game.run
	var v: Dictionary = r.v2
	var stock: Array = _rule(["trade", "stock"], []).duplicate()
	var lvl := mu("v_trade")
	var offers := []
	var pick: Array = Rng.shuffle(stock).slice(0, 4)
	if mu("v_hunter") > 0:
		var hm = _rule(["trade", "hunterMeat"])
		if hm != null:
			pick.append(hm)
	for s in pick:
		var n := maxi(1, int(round(Rng.irange(int(s.n[0]), int(s.n[1])) * (1.0 + 0.1 * lvl))))
		var price := maxi(1, int(round(float(s.price) * n * (0.9 + Rng.next() * 0.3) * (1.0 - 0.1 * lvl))))
		offers.append({"oid": int(v.oid), "item": s.item, "name": item_name(s.item), "n": n, "price": price, "sold": false})
		v.oid = int(v.oid) + 1
	v.trade = {"station": int(r.station), "offers": offers}
	_ev("trade", {"open": true, "text": _say(["trader", "greet"], "Wszystko ma swoją cenę. Nawet to, czego nie ma.")})


func trade_offers() -> Array:
	var v = _v()
	if v == null or not trade_open():
		return []
	return v.trade.offers


func trade_buy(oid) -> bool:
	if not trade_open():
		return false
	var v = _v()
	for o in v.trade.offers:
		if int(o.oid) != int(oid) or o.sold:
			continue
		if float(Game.run.items.pieniadze) < float(o.price):
			_ev("trade", {"text": _say(["trader", "noMoney"], "Za mało.")})
			Bus.sfx.emit("bad")
			return false
		if not _give(String(o.item), float(o.n)):
			_log("Nie masz miejsca w ekwipunku na: %s." % String(o.name), "bad")
			return false
		Game.add("pieniadze", -float(o.price))
		o.sold = true
		_ev("trade", {"text": _say(["trader", "deal"], "")})
		Bus.sfx.emit("coin")
		return true
	return false


func sell_price(item: String) -> float:
	var base = _rule(["trade", "sell", item])
	if base == null:
		return 0.0
	return float(base) * (1.0 + 0.1 * mu("v_trade"))


## Co można sprzedać: [{item, name, have, price}] (price za sztukę).
func trade_sellable() -> Array:
	var out := []
	for item in _rule(["trade", "sell"], {}).keys():
		var have := _have_n(item)
		if have >= 1.0:
			out.append({"item": item, "name": item_name(item), "have": int(floor(have)), "price": sell_price(item)})
	return out


func trade_sell(item: String, n: int) -> bool:
	if not trade_open() or n <= 0:
		return false
	var price := sell_price(item)
	if price <= 0.0 or _have_n(item) < float(n):
		return false
	Ext._pay({item: n})
	var money := floorf(price * n)
	Game.add("pieniadze", money)
	_ev("trade", {"text": "Sprzedajesz: %s ×%d za %s." % [item_name(item), n, Pal.fmt(money)]})
	Bus.sfx.emit("coin")
	return true


func _have_n(item: String) -> float:
	if Data.items.has(item):
		return float(Game.run.items.get(item, 0))
	return Ext.inv_count(item)


## Daje przedmiot: lek do apteczki, zasób na półkę, resztę do ekwipunku.
func _give(item: String, n: float) -> bool:
	var v = _v()
	if _rule(["meds", item]) != null:
		v.meds[item] = int(v.meds.get(item, 0)) + int(n)
		_mark_med(item)
		return true
	if Data.items.has(item):
		Game.add(item, n)
		return true
	return Ext._inv_add(item, n)


## Zabiera przedmiot stamtąd, gdzie leży (półka albo ekwipunek; tak samo szuka _have_n).
func _take_n(item: String, n: float) -> void:
	if Data.items.has(item):
		Game.add(item, -n)
	else:
		Ext._inv_take(item, n)


func item_name(id: String) -> String:
	if _rule(["meds", id]) != null:
		return med_name(id)
	return Data.item_name(id)


# =====================================================================
# Piec i laboratorium
# =====================================================================

func lab_ok() -> Dictionary:
	if Game.run == null:
		return {"ok": false, "why": ""}
	# odpowiedź autorki: laboratorium w walizce; robić leki uczy sojusznik (lekarz, chemik albo biochemik)
	if not Game.has_job("biochemik") and not Game.has_job("lekarz") and not Game.has_job("chemik"):
		return {"ok": false, "why": job_why("lekarz albo chemik.")}
	return {"ok": true, "why": ""}


## Laboratorium widać od etapu sojuszników (P31: nic przed swoim etapem). Autorka (25 grudnia): przepis z kartki
## kn_sen (tabletki z kofeiną) też daje sojusznik z laboratorium, więc przed sojusznikami laboratorium nie ma.
func lab_open() -> bool:
	return ally_open()


func machine_speed(machine: String) -> float:
	return (1.0 + 0.15 * mu("v_smelt")) * (1.0 + 0.15 * mu("v_machines"))


func machine_recipes(machine: String) -> Array:
	var v = _v()
	var out := []
	if v == null:
		return out
	var q: Array = v.machines.get(machine, [])
	for def in _rule(["machines", machine], []):
		var why := ""
		# P31: laboratorium dopiero od etapu sojuszników
		if machine == "lab" and not ally_open():
			continue
		if bool(def.get("przepis", false)) and not recipe_known(String(def.id)):
			continue
		if bool(def.get("endLearn", false)) and not end_learned(String(def.id)):
			continue
		# serum na sen: przepis widać, gdy konduktor raz przespał przystanki bez serum
		if bool(def.get("afterSleep", false)) and not bool(Game.meta.v2.get("sleptOnce", false)):
			continue
		# Odpowiedź autorki: strzykawki robi się z przedmiotów; przepis widać, gdy gracz już taką znalazł,
		# a zielony lek dopiero od naukowca-sojusznika
		if not tree_ok(def) or (_rule(["meds", String(def.id), "inject"]) != null and not syringe_seen(String(def.id))):
			continue
		if not machine_ready(machine):
			why = machine_why(machine)
		elif machine == "lab" and not lab_ok().ok:
			why = lab_ok().why
		elif def.has("machine") and not machine_built(String(def.machine)):
			why = "Potrzebny: " + machine_name(String(def.machine))
		elif def.has("illness") and not known_cure(String(def.illness)):
			why = "Nikt jeszcze nie zdradził, jak to zrobić. Rozmawiaj z pasażerami."
		elif q.size() >= QUEUE_MAX:
			why = "Kolejka pełna"
		elif not Ext._have(def["in"]):
			why = "Brakuje materiałów"
		out.append({"def": def, "ok": why == "", "why": why, "time": float(def.time) / machine_speed(machine)})
	return out


func machine_start(machine: String, rid: String) -> bool:
	var v = _v()
	for e in machine_recipes(machine):
		if String(e.def.id) != rid or not e.ok:
			continue
		Ext._pay(e.def["in"])
		if not v.machines.has(machine):
			v.machines[machine] = []
		v.machines[machine].append({"rid": rid, "t": 0.0, "dur": float(e.time)})
		_ev("machine", {"machine": machine, "rid": rid, "done": false})
		Bus.sfx.emit("build")
		if machine == "drukarka" and rid == "wydruk":
			_print_add()
		return true
	return false


# =====================================================================
# Prompt 19: maszyny małe i przenośne, odkrywane po kolei od pasażerów
# =====================================================================

func machine_defs() -> Array:
	return _rule(["machineList"], [])


func machine_def(id: String) -> Dictionary:
	for d in machine_defs():
		if String(d.id) == id:
			return d
	return {}


func machine_name(id: String) -> String:
	if id == "lab":
		return "Laboratorium"
	return String(machine_def(id).get("name", id))


## Skrytka za obrazem (odpowiedź autorki): pojawia się po pierwszej śmierci gracza.
# odpowiedź autorki: igła do szycia może się losowo zgubić (sprawdzane na każdym przystanku)
func needle_lose(chance: float) -> bool:
	var r: Dictionary = Game.run
	if float(r.items.get("igla", 0)) < 1.0 or not Rng.chance(chance):
		return false
	r.items.igla = float(r.items.igla) - 1.0
	return true


func stash_open() -> bool:
	return int(Game.meta.get("loops", 0)) >= 1


## Autorka (17 grudnia): w skrytce za obrazem, od 7. życia (`lives.oldPhoto`), leży zdjęcie konduktora:
## mężczyzna z włosami do ramion, ze strzelbą, czyta gazetę. Przy pierwszym spojrzeniu myśl t45.
func old_photo() -> bool:
	_ensure_meta()
	return bool(Game.meta.v2.get("oldPhoto", false))


## Wołane, gdy gracz zagląda za obraz. Zwraca true, gdy zdjęcie tam leży.
func stash_look() -> bool:
	if Game.run == null or life0() or not stash_open():
		return false
	if not old_photo():
		if not life_ok("oldPhoto"):
			return false
		Game.meta.v2.oldPhoto = true
		think("t45")
		_ev("old_photo", {})
	return true


## Autorka (18 grudnia): po 1. śmierci konduktor przechodzi przez wagony i trafia na chłodnię (szafa przerobiona
## z lodówką sklepową) w toalecie, na końcu wagonów. Przy pierwszym wejściu myśl t48 (`v2_rules.cold`).
func cold_open() -> bool:
	return Game.run != null and not life0() and int(Game.meta.get("loops", 0)) >= 1


func cold_known() -> bool:
	_ensure_meta()
	return bool(Game.meta.v2.get("coldKnown", false))


func cold_found() -> void:
	if not cold_open() or cold_known():
		return
	Game.meta.v2.coldKnown = true
	think("t48")
	_ev("cold_found", {})


func bodies() -> Array:
	var v = _v()
	if v == null:
		return []
	if typeof(v.get("bodies")) != TYPE_ARRAY:
		v.bodies = []
	return v.bodies


func cold_space() -> bool:
	return cold_known() and bodies().size() < int(_rule(["cold", "cap"], 2))


## „Schowaj ciało” po nagłej śmierci (v.coldWait: kto właśnie zmarł).
func cold_hide() -> bool:
	var v = _v()
	if v == null or typeof(v.get("coldWait")) != TYPE_DICTIONARY or not cold_space():
		return false
	var b: Dictionary = v.coldWait
	b.at = int(Game.run.stats.stations)
	bodies().append(b)
	v.coldWait = null
	_ev("cold_hide", {"n": bodies().size()})
	return true


func cold_skip() -> void:
	var v = _v()
	if v != null:
		v.coldWait = null


## Ciało psuje się po dniu (2→17→2).
func cold_tick() -> void:
	var st := int(Game.run.stats.stations)
	var keep := int(_rule(["cold", "keep"], 30))
	var b := bodies()
	for i in range(b.size() - 1, -1, -1):
		if st - int(b[i].get("at", st)) >= keep:
			b.remove_at(i)


## U demona ciało z chłodni spłaca jedną brakującą osobę, raz na wizytę.
func cold_can_give() -> bool:
	var d = Game.run.demon if Game.run != null else null
	return d != null and not bodies().is_empty() and not bool(d.get("coldUsed", false))


func cold_give() -> bool:
	if not cold_can_give():
		return false
	bodies().pop_front()
	Game.run.demon.coldUsed = true
	return true


func machine_known(id: String) -> bool:
	_ensure_meta()
	var k = Game.meta.v2.get("mKnown")
	return typeof(k) == TYPE_DICTIONARY and bool(k.get(id, false))


func machine_built(id: String) -> bool:
	var v = _v()
	return v != null and bool(v.get("built", {}).get(id, false))


func _any_job(jobs: Array) -> bool:
	if Game.run == null:
		return false
	for j in jobs:
		if Game.has_job(String(j)):
			return true
	return false


## Maszyna pracuje, gdy jest zbudowana. Prompt 19: metal przetapia też spawacz albo kowal; po odpowiedzi
## autorki tylko sojusznik (kto uczy robić rzeczy, musi być sojusznikiem). Własny piec daje więcej.
func machine_ready(id: String) -> bool:
	if id == "lab" or machine_built(id):
		return true
	if id == "piec":
		return _any_job(machine_def("piec").get("from", []))
	return false


func machine_why(id: String) -> String:
	if id == "piec":
		return job_why("spawacz albo kowal.")
	return "Maszyna nie jest zbudowana."


func _machine_trigger(d: Dictionary) -> bool:
	for f in d.get("from", []):
		if String(f) == "ebook":
			if bool(Game.meta.v2.get("ebookSeen", false)):
				return true
		elif Game.run != null and Game.has_job(String(f)):
			return true
	return false


## Jedna nowa maszyna naraz, ściśle w kolejności z listy (odpowiedź autorki: piec, foremki, destylator,
## maszyna do soli, prasa do papieru, maszyna do przekładania książek). Następna czeka na poprzednią.
func machine_discover() -> bool:
	var v = _v()
	if v == null or int(v.get("mFoundAt", -1)) == int(Game.run.station):
		return false
	# przegląd początku gry: pięć maszyn wpadało w 3 minuty; kolejna dopiero po kilku przystankach
	var now := int(Game.run.stats.get("stations", 0))
	if v.has("mFoundS") and now - int(v.mFoundS) < int(_rule(["machineGap"], 4)):
		return false
	for d in machine_defs():
		if machine_known(String(d.id)) or (d.get("from", []) as Array).has("scientist"):
			continue
		if not _machine_trigger(d):
			return false
		_ensure_meta()
		if typeof(Game.meta.v2.get("mKnown")) != TYPE_DICTIONARY:
			Game.meta.v2.mKnown = {}
		Game.meta.v2.mKnown[String(d.id)] = true
		v.mFoundAt = int(Game.run.station)
		v.mFoundS = now
		# autorka (25 grudnia): bez napisu i banera po odkryciu; nowy wpis widać tylko przy dzienniku („Maszyny”)
		_ev("machine_found", {"id": d.id})
		return true
	return false


## Odkryte maszyny: {id, name, known, built, ready, cost, ok, why}
func machines_list() -> Array:
	var out := []
	for d in machine_defs():
		var id := String(d.id)
		if not machine_known(id):
			continue
		var built := machine_built(id)
		var why := ""
		if built:
			why = "Zbudowana"
		elif not Ext._have(d.get("cost", {})):
			why = "Brakuje części"
		out.append({"id": id, "name": String(d.name), "built": built, "ready": machine_ready(id), "cost": d.get("cost", {}), "ok": why == "", "why": why})
	return out


func machine_build(id: String) -> bool:
	var v = _v()
	var d := machine_def(id)
	if v == null or d.is_empty() or not machine_known(id) or machine_built(id) or not Ext._have(d.get("cost", {})):
		return false
	Ext._pay(d.get("cost", {}))
	v.built[id] = true
	if not v.machines.has(id):
		v.machines[id] = []
	_ev("machine", {"machine": id, "built": true})
	Bus.sfx.emit("build")
	return true


## Przepisy na leki i urządzenia: z kartki poprzedniego konduktora (pole `recipe`) albo z wymiany za przełożoną
## książkę (meta.v2.recipes).
func recipe_known(id: String) -> bool:
	_ensure_meta()
	# autorka (25 grudnia): przepis z kartki (kn_sen: tabletki z kofeiną) daje sojusznik z laboratorium. Znany, gdy gracz
	# ma kartkę i konduktor nauczył się laboratorium od sojusznika z fachem (lab_ok; nauka zostaje po śmierci w meta.v2.learned).
	for c in _cnotes():
		if String(c.get("recipe", "")) == id and bool(Game.meta.v2.get("found", {}).get(String(c.id), false)) and lab_ok().ok:
			return true
	var k = Game.meta.v2.get("recipes")
	return typeof(k) == TYPE_DICTIONARY and bool(k.get(id, false))


func learn_recipe() -> String:
	_ensure_meta()
	if typeof(Game.meta.v2.get("recipes")) != TYPE_DICTIONARY:
		Game.meta.v2.recipes = {}
	var locked := []
	for def in Data.x.get("recipes", []):
		if bool(def.get("przepis", false)) and not recipe_known(String(def.id)):
			locked.append([String(def.id), String(def.name)])
	for mid in _rule(["machines"], {}).keys():
		for def in _rule(["machines", mid], []):
			if bool(def.get("przepis", false)) and not recipe_known(String(def.id)):
				locked.append([String(def.id), String(def.name)])
	if locked.is_empty():
		return ""
	var pick: Array = Rng.pick(locked)
	Game.meta.v2.recipes[pick[0]] = true
	return pick[1]


func machine_queue(machine: String) -> Array:
	var v = _v()
	var out := []
	if v == null:
		return out
	for e in v.machines.get(machine, []):
		var def := _recipe(machine, String(e.rid))
		out.append({"rid": e.rid, "name": def.get("name", e.rid), "t": float(e.t), "dur": float(e.dur), "frac": clampf(float(e.t) / maxf(0.01, float(e.dur)), 0.0, 1.0)})
	return out


func _recipe(machine: String, rid: String) -> Dictionary:
	for def in _rule(["machines", machine], []):
		if String(def.id) == rid:
			return def
	return {}


func _tick_machines(dt: float) -> void:
	var v: Dictionary = Game.run.v2
	for machine in v.machines.keys():
		var q: Array = v.machines[machine]
		if q.is_empty():
			continue
		var e: Dictionary = q[0]
		# leki tylko z sojusznikiem z laboratorium (autorka, 25 grudnia: tabletki z kofeiną też)
		if machine == "lab" and not lab_ok().ok:
			continue
		e.t = float(e.t) + dt
		if float(e.t) < float(e.dur):
			continue
		var def := _recipe(machine, String(e.rid))
		var ok := true
		var mult := 2.0 if Rng.chance(0.08 * mu("v_machines")) else 1.0
		# Prompt 19: własny piec tworzy bardzo dużo rzeczy
		if machine == "piec" and machine_built("piec"):
			mult *= float(_rule(["machineBuiltMul"], 3.0))
		# butelkę można znów przetopić na szkło, więc zawsze jest jedna (inaczej szkło mnożyłoby się bez końca)
		if bool(def.get("single", false)):
			mult = 1.0
		for k in def.get("out", {}).keys():
			if not _give(k, float(def.out[k]) * mult):
				ok = false
		if ok and mult > 1.0:
			_log("Maszyna pracuje wydajniej niż zwykle: podwójna partia.", "good")
		if not ok:
			e.t = float(e.dur)
			continue
		q.remove_at(0)
		_ev("machine", {"machine": machine, "rid": e.rid, "done": true})
		journal_made(String(e.rid))
		_log("%s: gotowe — %s." % [machine_name(machine), String(def.get("name", e.rid))], "good")
		Bus.sfx.emit("good")


# =====================================================================
# Dziennik, banknoty, kartki, cykle
# =====================================================================

## Prompt 16: dziennik ma się dopiero po podniesieniu go z podłogi wagonu (od 6. przystanku, po pierwszej grze z demonem).
func journal_unlocked() -> bool:
	_ensure_meta()
	return bool(Game.meta.v2.journalOpen)


func journal() -> Array:
	_ensure_meta()
	var out := []
	var src: Dictionary = Data.story.get("journal", {}).get("stations", {})
	# Prompt 32: przystanki są stałe, światy wokół losowe, więc dziennik zbiera fragmenty o światach
	var wl: Array = Data.v2.get("route", {}).get("worlds", []).duplicate()
	if not wl.has("kosci"):
		wl.append("kosci")
	var names: Dictionary = Data.v2.get("route", {}).get("worldNames", {})
	for wid in wl:
		var st := {"world": String(wid), "name": String(names.get(wid, wid))}
		var lines: Array = src.get(st.world, [])
		var total := lines.size()
		var pages := mini(total, journal_pages())
		var idx := journal_found(String(st.world))
		var n := idx.size()
		# Prompt 10: fragmenty przychodzą losowo i potargane; w dzienniku układają się na swoich miejscach,
		# a brakujące kawałki widać jako dziury „[…]”.
		var shown := []
		var parts := PackedStringArray()
		var gap := false
		for i in total:
			if idx.has(i):
				if gap and not parts.is_empty():
					parts.append("[…]")
				shown.append(lines[i])
				parts.append(String(lines[i]))
				gap = false
			else:
				gap = true
		if gap and not parts.is_empty():
			parts.append("[…]")
		out.append({"world": st.world, "name": st.name, "frags": n, "total": pages, "all": total, "locked": total - pages, "text": " ".join(parts), "lines": shown})
	return out


## Numery znalezionych fragmentów przystanku (Prompt 10: losowa kolejność). Stare zapisy trzymały
## tylko liczbę pierwszych n fragmentów, więc z niej odtwarzamy listę.
func journal_found(world: String) -> Array:
	_ensure_meta()
	var m: Dictionary = Game.meta.v2
	if typeof(m.get("journalIdx")) != TYPE_DICTIONARY:
		m.journalIdx = {}
	if not m.journalIdx.has(world):
		var old := int(m.journal.get(world, 0))
		var arr := []
		for i in old:
			arr.append(i)
		if old > 0:
			m.journalIdx[world] = arr
		return arr
	var out := []
	for i in m.journalIdx[world]:
		out.append(int(i))
	return out


## Ile stron na przystanek mieści dziennik: jedna, plus doszyte z papieru, plus „Gruby dziennik” z drzewka.
func journal_pages() -> int:
	return 1 + journal_sewn() + mu("v_journal")


# ---------------------------------------------------------------- Prompt 16: dziennik

const J_CATS := ["fabula", "informacje", "pasazerowie", "sojusznicy", "demon", "frakcje", "maszyny", "przystanki"]
var _jsync := 0.0


func _jt(key: String, fb: String) -> String:
	var v = Data.story.get("journal", {}).get(key, fb)
	return String(v) if typeof(v) == TYPE_STRING else fb


## Dziennik leży na podłodze wagonu konduktora, dopóki go nie podniesie.
func _spawn_journal() -> void:
	var v = _v()
	if v == null or journal_unlocked():
		return
	for q in v.pickups:
		if String(q.get("kind", "")) == "journal":
			return
	var id := Game.next_uid()
	v.pickups.append({"id": id, "where": "wagon", "kind": "journal", "u": 0.5, "v": 0.62, "wagon": wagon()})
	_ev("pickup", {"id": id, "where": "wagon", "kind": "journal"})
	_log(_jt("lying", "Na podłodze leży dziennik."), "info")


func _collect_journal() -> bool:
	_ensure_meta()
	Game.meta.v2.journalOpen = true
	Demon.st().jMeet = int(Demon.st().meet)
	var t := _jt("unlock", "Dziennik. Pierwsza strona jest zapisana, resztę ktoś wyrwał.")
	_ev("journal", {"unlock": true, "text": t})
	_log(t, "good")
	Bus.sfx.emit("card")
	journal_counts_sync(true)
	return true


func journal_sewn() -> int:
	_ensure_meta()
	return int(Game.meta.v2.get("jSewn", 0))


## Nowa strona z papieru (kartek): koszt rośnie z każdą doszytą stroną.
## Odpowiedź autorki: stronę doszywa się nićmi (kartka papieru to sama strona).
func journal_sew_cost() -> Dictionary:
	var paper := int(_rule(["journal", "sewPaper"], 1))
	var base := int(_rule(["journal", "sewThread"], 2))
	var grow := int(_rule(["journal", "sewGrow"], 1))
	return {"kartki": paper, "nic": base + grow * journal_sewn()}


func journal_can_sew() -> bool:
	# odpowiedź autorki: igła do szycia (zostaje, nie zużywa się)
	return journal_unlocked() and journal_sewn() < int(_rule(["journal", "sewMax"], 8)) and Game.has(journal_sew_cost()) and float(Game.run.items.get("igla", 0)) >= 1.0


func journal_sew() -> bool:
	if not journal_can_sew():
		return false
	Game.spend(journal_sew_cost())
	Game.meta.v2.jSewn = journal_sewn() + 1
	_log(_jt("sew", "Doszywasz stronę."), "good")
	Bus.sfx.emit("card")
	return true


## Kategoria „Pasażerowie” otwiera się po kartce, która ją odblokowuje (ostatnia z Promptu 17).
func journal_pax_open() -> bool:
	if not journal_unlocked():
		return false
	for c in _cnotes():
		if String(c.get("unlocks", "")) == "pasazerowie" and bool(Game.meta.v2.found.get(String(c.id), false)):
			return true
	return false


## Strony fabuły: pierwsza strona, znalezione kartki i to, co demon powiedział w scenach.
func journal_story() -> Array:
	_ensure_meta()
	var out := []
	if not journal_unlocked():
		return out
	out.append({"title": _jt("firstTitle", "Pierwsza strona"), "text": _jt("firstPage", "")})
	# notes() ma już kartki kn_* (druga pętla po nich dawała każdą kartkę dwa razy; stare liczniki: _journal_fix_old)
	for nt in notes():
		out.append({"title": String(nt.get("title", "Kartka")), "text": String(nt.get("text", ""))})
	for sid in ["s1", "s2", "s3", "s4", "s5", "s6a", "s7"]:
		if not Demon.seen(sid):
			continue
		var said := PackedStringArray()
		for pg in Demon.pages(sid):
			if String(pg.get("who", "")) == "demon":
				said.append("„%s”" % String(pg.text))
		if not said.is_empty():
			out.append({"title": Demon.speaker(), "text": " ".join(said)})
	return out


## Frakcje poznane z rozmów (wpisane do dziennika): nazwa, miejsca i złapani zdrajcy.
func journal_factions() -> Array:
	_ensure_meta()
	var out := []
	var fk: Dictionary = Game.meta.v2.get("facKnown", {})
	for f in Data.x.get("factions", []):
		var fid := String(f.id)
		if not fk.has(fid):
			continue
		var e: Dictionary = fk[fid]
		out.append({"id": fid, "name": String(f.name), "places": e.get("places", []), "traitors": int(e.get("traitors", 0))})
	return out


## Odpowiedź autorki: frakcje zapisuje się dopiero po pierwszej grze w karty z demonem.
func factions_open() -> bool:
	return journal_unlocked() and bool(Game.meta.v2.get("facOpen", false))


func _fac_note(p: Dictionary) -> void:
	if not factions_open():
		return
	var pl := _place_info(String(p.get("home", "")))
	var fid := String(pl.get("faction", ""))
	if fid == "":
		return
	var m: Dictionary = Game.meta.v2
	if typeof(m.get("facKnown")) != TYPE_DICTIONARY:
		m.facKnown = {}
	var e: Dictionary = m.facKnown.get(fid, {"places": [], "traitors": 0})
	var nm := String(pl.get("name", ""))
	if nm != "" and not e.places.has(nm):
		e.places.append(nm)
	m.facKnown[fid] = e


## Złapany zdrajca: jego frakcja (jeśli z nim rozmawiano) dostaje kreskę w „Frakcjach”.
func journal_traitor(p: Dictionary) -> void:
	if not factions_open() or not faction_known(p):
		return
	_fac_note(p)
	var fid := pax_faction(p)
	var fk: Dictionary = Game.meta.v2.get("facKnown", {})
	if fk.has(fid):
		fk[fid].traitors = int(fk[fid].get("traitors", 0)) + 1


## Zapis w dzienniku, że coś zostało zbudowane albo zrobione (kategoria „Maszyny”).
func journal_made(id: String) -> void:
	_ensure_meta()
	var m: Dictionary = Game.meta.v2
	if typeof(m.get("made")) != TYPE_DICTIONARY:
		m.made = {}
	m.made[id] = true


## Prompt 19: odkryte maszyny i jak je zbudować (z jakich rzeczy, które też trzeba stworzyć),
## potem przepisy, które gracz już zrobił.
func journal_machines() -> Array:
	_ensure_meta()
	var out := []
	var made: Dictionary = Game.meta.v2.get("made", {})
	if not journal_unlocked():
		return out
	var src := {}
	for mid in _rule(["machines"], {}).keys():
		for rc in _rule(["machines", mid], []):
			src[String(rc.out.keys()[0])] = machine_name(String(mid))
	for rc in Data.x.get("recipes", []):
		src[String(rc.out.keys()[0])] = "Łączenie"
	for c in Data.crafts:
		src[String(c.id)] = "Warsztat"
	var add := func(id: String, name: String, need: Dictionary, where: String):
		var parts := PackedStringArray()
		for k in need.keys():
			var it := Data.item_name(String(k))
			var from := String(src.get(String(k), ""))
			parts.append(("%s ×%d" % [it, int(need[k])]) + ((" (%s)" % from) if from != "" else ""))
		out.append({"id": id, "name": name, "where": where, "need": ", ".join(parts)})
	for d in machine_defs():
		if machine_known(String(d.id)):
			add.call("m_" + String(d.id), String(d.name), d.get("cost", {}), "Maszyna")
	for mid in _rule(["machines"], {}).keys():
		for rc in _rule(["machines", mid], []):
			if bool(made.get(String(rc.id), false)):
				add.call(String(rc.id), String(rc.name), rc.get("in", {}), machine_name(String(mid)))
	for rc in Data.x.get("recipes", []):
		if bool(made.get(String(rc.id), false)):
			add.call(String(rc.id), String(rc.name), rc.get("in", {}), "Łączenie")
	for c in Data.crafts:
		if bool(made.get(String(c.id), false)):
			add.call(String(c.id), String(c.name), Game.craft_cost(c), "Warsztat")
	for d in Data.train_parts:
		if bool(made.get(String(d.id), false)):
			add.call(String(d.id), String(d.name), Game.part_cost(d), "Pociąg")
	return out


## Liczba wpisów w każdej kategorii (do powiadomień bez zdradzania treści).
func journal_counts() -> Dictionary:
	var out := {}
	if not journal_unlocked():
		return out
	var frags := 0
	for e in journal():
		frags += int(e.frags)
	out.fabula = journal_story().size()
	out.informacje = info_list().size()
	out.pasazerowie = pax_log().size() if journal_pax_open() else -1
	out.sojusznicy = allies().size() + (0 if end_journal().is_empty() else 1)
	out.demon = Demon.observations().size() + Demon.saved().size()
	out.frakcje = journal_factions().size()
	out.maszyny = journal_machines().size()
	out.przystanki = frags
	return out


## Kategorie do pokazania: [{id, name, n, fresh}]. Puste kategorie są ukryte (dziennik rośnie z grą).
func journal_cats() -> Array:
	_ensure_meta()
	var out := []
	var cn := journal_counts()
	var seen: Dictionary = Game.meta.v2.get("jSeen", {})
	var names: Dictionary = Data.story.get("journal", {}).get("cats", {})
	for c in J_CATS:
		var n := int(cn.get(c, -1))
		if n <= 0 and c != "fabula":
			continue
		out.append({"id": c, "name": String(names.get(c, c)), "n": n, "fresh": n > int(seen.get(c, 0))})
	return out


func journal_has_new() -> bool:
	for c in journal_cats():
		if bool(c.fresh):
			return true
	return false


## Gracz otworzył kategorię: wpisy uznane za przeczytane.
func journal_seen(cat: String) -> void:
	_ensure_meta()
	if typeof(Game.meta.v2.get("jSeen")) != TYPE_DICTIONARY:
		Game.meta.v2.jSeen = {}
	Game.meta.v2.jSeen[cat] = int(journal_counts().get(cat, 0))
	Demon.on_notebook()


## Powiadomienie o nowym wpisie: tylko nazwa kategorii, bez treści.
func journal_counts_sync(silent: bool = false) -> void:
	if not journal_unlocked():
		return
	var m: Dictionary = Game.meta.v2
	var cn := journal_counts()
	var last = m.get("jCount")
	var names: Dictionary = Data.story.get("journal", {}).get("cats", {})
	if typeof(last) == TYPE_DICTIONARY and not silent:
		for c in J_CATS:
			if int(cn.get(c, 0)) > int(last.get(c, 0)) and int(cn.get(c, 0)) > 0:
				_log(_jt("new", "Dziennik: nowy wpis ({cat}).").replace("{cat}", String(names.get(c, c))), "info")
				# pasek zdarzeń jest ukryty (Prompt 27): napis przy ikonie dziennika pokazuje HUD (v2_hud)
				_ev("journal_new", {"cat": String(names.get(c, c)), "id": c})
	m.jCount = cn


## Stare zapisy: kartki kn_* były w „Fabule” dwa razy (journal_story). Raz zmniejszamy zapisane liczniki
## przeczytanych stron (jSeen) i powiadomień (jCount) o te podwójne strony, żeby nowe strony dalej dostawały
## „•” i powiadomienie. Nowa gra: liczników jeszcze nie ma, zostaje tylko znacznik.
func _journal_fix_old(mv: Dictionary) -> void:
	if mv.has("jFabFix"):
		return
	mv.jFabFix = true
	var fd = mv.get("found", {})
	var dup := 0
	for c in _cnotes():
		if typeof(fd) == TYPE_DICTIONARY and bool(fd.get(String(c.id), false)):
			dup += 1
	if dup <= 0:
		return
	for key in ["jSeen", "jCount"]:
		var d = mv.get(key)
		if typeof(d) == TYPE_DICTIONARY and d.has("fabula"):
			d.fabula = maxi(0, int(d.fabula) - dup)


## Wspomnienia gracza: pamięta całe swoje dawne życie, ale nic o tym świecie.
func memories() -> Dictionary:
	var m = Data.story.get("memories")
	return m if typeof(m) == TYPE_DICTIONARY else {}


func _journal_add(world: String) -> void:
	var m: Dictionary = Game.meta.v2
	var add := 1
	if Rng.chance(0.2 * mu("v_journal")):
		add += 1
	var all: int = Data.story.get("journal", {}).get("stations", {}).get(world, []).size()
	if all == 0:
		return
	var total := mini(all, journal_pages())
	var have := journal_found(world)
	if have.size() >= total:
		return
	# Prompt 10: losowy, jeszcze nieznany kawałek informacji o przystanku
	var free := []
	for i in all:
		if not have.has(i):
			free.append(i)
	for k in mini(add, total - have.size()):
		if free.is_empty():
			break
		var pick: int = int(Rng.pick(free))
		free.erase(pick)
		have.append(pick)
	m.journalIdx[world] = have
	m.journal[world] = have.size()
	_ev("journal", {"world": world, "frags": have.size(), "total": total})


# ---------------------------------------------------------------- banknoty kolekcjonerskie

## Autorka (SCHEMATY.md pkt 9; 25 grudnia): banknoty kolekcjonerskie, dużo (ok. 100–120 na całą grę). Nie są pieniędzmi,
## nie mają historii ani opisów: liczy się tylko wygląd. Banknot leży na podłodze wagonu albo na peronie, aż gracz go
## podniesie (kliknie); sam się nie pokazuje. Kolekcja: meta.v2.bnotes, tablica słowników w kolejności znalezienia.
## Wartości to napisy z list autorki (story_v2.banknotes), nie numery, żeby jej zmiany list nie psuły zapisów:
## {id "bnN", cur, minor, words, real, shape, center ("thing:<słowo>", "face" albo "sign"), color (nazwa albo
## "gradient:<kolor1>|<kolor2>"), frame, pattern, nom, state}. Własny banknot: meta.v2.bnOwn.
## 8 cech do zasady bez powtórek (autorka: waluta, kształt, środek, kolor, ramka, wzór, nominał, stan).
const BN_FEATS := ["cur", "shape", "center", "color", "frame", "pattern", "nom", "state"]
## Części własnego banknotu (autorka: kształt, ramka, kropki albo kreski, twarz albo rzecz ze środka, kolor).
const BN_OWN_PARTS := ["shape", "frame", "pattern", "center", "color"]


func _bn_items(key: String) -> Array:
	var d = Data.story.get("banknotes", {})
	var a = d.get(key, []) if typeof(d) == TYPE_DICTIONARY else []
	return a if typeof(a) == TYPE_ARRAY else []


## Kolekcja (po _ensure_meta zawsze tablica).
func _bn_saved() -> Array:
	_ensure_meta()
	return Game.meta.v2.bnotes


func _bn_copy(b: Dictionary) -> Dictionary:
	var c: Dictionary = b.duplicate(true)
	c.nom = int(c.get("nom", 0))
	c.real = bool(c.get("real", false))
	return c


## Kolekcja banknotów: kopie słowników w kolejności znalezienia.
func banknote_list() -> Array:
	var out := []
	for b in _bn_saved():
		if typeof(b) == TYPE_DICTIONARY:
			out.append(_bn_copy(b))
	return out


## Banknot z kolekcji po id („bn7”); {} gdy go nie ma.
func banknote_get(id: String) -> Dictionary:
	for b in _bn_saved():
		if typeof(b) == TYPE_DICTIONARY and str(b.get("id", "")) == id:
			return _bn_copy(b)
	return {}


func banknote_count() -> int:
	return _bn_saved().size()


## Zgodność ze starszym kodem: {id: 1} dla każdego banknotu (każdy banknot w kolekcji jest inny).
func banknotes() -> Dictionary:
	var out := {}
	for b in _bn_saved():
		if typeof(b) == TYPE_DICTIONARY:
			out[str(b.get("id", ""))] = 1
	return out


## Nowy banknot w kolekcji (gracz podniósł go z podłogi albo z peronu): zasada bez powtórek, licznik do osiągnięć.
## pre: banknot wylosowany z zasadą bez powtórek, gdy się kładł; do kolekcji trafia dokładnie ten, który leżał
## (naraz leży najwyżej jeden, więc kolekcja od tamtej chwili się nie zmieniła). Bez pre losuje nowy.
func banknote_new(pre: Dictionary = {}) -> Dictionary:
	var list := _bn_saved()
	var b := {}
	if not pre.is_empty() and str(pre.get("cur", "")) != "":
		b = pre.duplicate(true)
	else:
		b = _bn_make(Rng.r, list)
	if b.is_empty():
		return {}
	b = _bn_norm(b, _bn_next_id(list))
	list.append(b)
	stat_add("banknotes")
	return _bn_copy(b)


## Banknot do zapisu: stała kolejność pól i właściwe typy.
func _bn_norm(b: Dictionary, id: String) -> Dictionary:
	return {"id": id, "cur": str(b.get("cur", "")), "real": bool(b.get("real", false)),
		"shape": str(b.get("shape", "")), "center": str(b.get("center", "")), "color": str(b.get("color", "")),
		"frame": str(b.get("frame", "")), "pattern": str(b.get("pattern", "")), "nom": int(b.get("nom", 1)), "state": str(b.get("state", ""))}


func _bn_next_id(list: Array) -> String:
	var hi := 0
	for b in list:
		if typeof(b) == TYPE_DICTIONARY:
			hi = maxi(hi, str(b.get("id", "")).trim_prefix("bn").to_int())
	return "bn%d" % (hi + 1)


## Wartość cechy do porównania (nominał jako liczba całkowita: liczby z JSON to float).
func _bn_val(b: Dictionary, k: String) -> String:
	if k == "nom":
		return str(int(b.get("nom", 0)))
	return str(b.get(k, ""))


## Kolekcja jako indeks: dla każdej z 8 cech słownik wartość → numery banknotów, które ją mają.
func _bn_index(list: Array) -> Array:
	var idx := []
	for k in BN_FEATS:
		var d := {}
		for i in list.size():
			var val: String = _bn_val(list[i], k) if typeof(list[i]) == TYPE_DICTIONARY else ""
			if not d.has(val):
				d[val] = []
			d[val].append(i)
		idx.append(d)
	return idx


## Ile najwięcej cech kandydat ma takich samych jak jeden banknot z kolekcji (x) i z iloma banknotami ma ich za dużo (y).
func _bn_worst(c: Dictionary, idx: Array, n: int, limit: int) -> Vector2i:
	var cnt := PackedInt32Array()
	cnt.resize(n)
	cnt.fill(0)
	var worst := 0
	var over := 0
	for j in BN_FEATS.size():
		var same = idx[j].get(_bn_val(c, BN_FEATS[j])) if j < idx.size() else null
		if same == null:
			continue
		for i in same:
			cnt[i] += 1
			worst = maxi(worst, cnt[i])
			if cnt[i] == limit + 1:
				over += 1
	return Vector2i(worst, over)


## Zasada bez powtórek (autorka): nowy banknot może mieć najwyżej maxShared z 8 cech takich samych jak każdy banknot
## w kolekcji (wzór, kolor i kształt mogą się powtarzać), nigdy tego samego obrazka na środku ani tej samej waluty
## z tym samym nominałem. Prawdziwe: każdy nominał raz. {} gdy kolekcja jest pełna (24 prawdziwe + invented).
func _bn_make(rng: RandomNumberGenerator, list: Array) -> Dictionary:
	var ctx := _bn_ctx(list)
	var real: Array = ctx.real
	var left := maxi(0, int(ctx.left))
	if (ctx.curs as Array).is_empty():
		left = 0
	if real.size() + left <= 0:
		return {}
	if rng.randi_range(1, real.size() + left) <= real.size():
		return _bn_real(_bn_one(rng, real))
	var limit := int(_rule(["banknotes", "maxShared"], 3))
	var idx := _bn_index(list)
	var best := {}
	var best_w := Vector2i(1 << 20, 1 << 20)
	for t in maxi(1, int(_rule(["banknotes", "tries"], 300))):
		var c := _bn_roll(rng, ctx)
		if c.is_empty():
			return {}
		if (ctx.pairs as Dictionary).has("%s|%d" % [c.cur, int(c.nom)]):
			continue
		var w := _bn_worst(c, idx, list.size(), limit)
		if w.x <= limit:
			return c
		if w.x < best_w.x or (w.x == best_w.x and w.y < best_w.y):
			best = c
			best_w = w
	return best


## Prawdziwy banknot [waluta, nominał]: stały wygląd (Sprites.BN_REAL).
func _bn_real(e: Array) -> Dictionary:
	return {"cur": str(e[0]), "real": true, "shape": "prostokąt", "center": "real", "color": "", "frame": "brak", "pattern": "brak", "nom": int(e[1]), "state": "nowy"}


## Ile banknotów jest w całej grze (tyle da się zebrać).
func banknote_total() -> int:
	var n := int(_rule(["banknotes", "invented"], 76))
	for e in _bn_items("real"):
		n += (e.get("noms", []) as Array).size()
	return n


func _bn_one(rng: RandomNumberGenerator, arr: Array):
	return arr[rng.randi_range(0, arr.size() - 1)] if not arr.is_empty() else null


## Numer z listy wag (losowanie z wagami).
func _bn_weighted(rng: RandomNumberGenerator, weights: Array) -> int:
	var total := 0.0
	var last := 0
	for i in weights.size():
		if float(weights[i]) > 0.0:
			total += float(weights[i])
			last = i
	if total <= 0.0:
		return rng.randi_range(0, maxi(0, weights.size() - 1))
	var x := rng.randf() * total
	for i in weights.size():
		if float(weights[i]) <= 0.0:
			continue
		x -= float(weights[i])
		if x < 0.0:
			return i
	return last


## Listy autorki i liczby z v2_rules, raz na całe losowanie, i to, czego w kolekcji jeszcze nie ma: prawdziwe nominały,
## waluty (najwyżej perCur banknotów jednej), postacie mityczne i rzeczy na środek (każda raz).
func _bn_ctx(list: Array = []) -> Dictionary:
	var have := {}
	var pairs := {}
	var centers := {}
	var inv := 0
	for b in list:
		if typeof(b) != TYPE_DICTIONARY:
			continue
		var cn := str(b.get("cur", ""))
		have[cn] = int(have.get(cn, 0)) + 1
		pairs["%s|%d" % [cn, int(b.get("nom", 0))]] = true
		centers[str(b.get("center", ""))] = true
		if not bool(b.get("real", false)):
			inv += 1
	var real := []
	for e in _bn_items("real"):
		for n in e.get("noms", []):
			if not pairs.has("%s|%d" % [str(e.name), int(n)]):
				real.append([str(e.name), int(n)])
	var per := int(_rule(["banknotes", "perCur"], 2))
	var curs := _bn_items("currencies").filter(func(e): return int(have.get(str(e.get("name", "")), 0)) < per)
	var myths := _bn_items("myths").filter(func(m): return not centers.has("myth:" + str(m)))
	var noms := []
	for k in ["nominals", "odd"]:
		for n in _rule(["banknotes", k], []):
			noms.append(int(n))
	# stan (autorka: pogniecione rzadkie): waga z v2_rules.banknotes.states, reszta stanów po równo
	var states := _bn_items("states")
	var rare = _rule(["banknotes", "states"], {})
	var fixed := 0.0
	var free := 0
	for st in states:
		if rare.has(str(st)):
			fixed += float(rare[str(st)])
		else:
			free += 1
	var each := maxf(0.0, 1.0 - fixed) / float(maxi(1, free))
	var sw := states.map(func(st): return float(rare[str(st)]) if rare.has(str(st)) else each)
	var shapes := _bn_items("shapes")
	var hw = _rule(["banknotes", "shapeW"], {})
	return {"real": real, "left": int(_rule(["banknotes", "invented"], 76)) - inv, "curs": curs, "pairs": pairs, "centers": centers, "myths": myths, "noms": noms,
		"shapes": shapes, "shapeW": shapes.map(func(x): return float(hw.get(str(x), 1.0))), "frames": _bn_items("frames"), "patterns": _bn_items("patterns"),
		"states": states, "stateW": sw, "colors": Sprites.BN_COLORS.keys().filter(func(x): return x != "ciemny"),
		"face": float(_rule(["banknotes", "face"], 0.62)), "grad": float(_rule(["banknotes", "gradient"], 0.5))}


## Jeden losowy banknot innego świata (kandydat), bez numeru i bez zapisu. Kolor losowy (autorka), na środku najczęściej
## twarz („face:<ziarno>”, każda inna) albo postać mityczna („myth:<nazwa>”), czasem rzecz z nazwy („thing:<nazwa>”).
func _bn_roll(rng: RandomNumberGenerator, ctx: Dictionary = {}) -> Dictionary:
	if ctx.is_empty():
		ctx = _bn_ctx()
	var e = _bn_one(rng, ctx.curs)
	if typeof(e) != TYPE_DICTIONARY:
		return {}
	var b := {"cur": str(e.get("name", "")), "real": false}
	b.shape = str(ctx.shapes[_bn_weighted(rng, ctx.shapeW)]) if not (ctx.shapes as Array).is_empty() else ""
	var thing := "thing:" + str(e.get("thing", ""))
	var myths: Array = ctx.myths
	b.center = "face:%d" % rng.randi_range(1, 999999)
	if bool(e.get("myth", false)) or rng.randf() >= float(ctx.face):
		if str(e.get("thing", "")) != "" and not (ctx.centers as Dictionary).has(thing) and rng.randf() < 0.5:
			b.center = thing
		elif not myths.is_empty():
			b.center = "myth:" + str(_bn_one(rng, myths))
			# postać mityczna jest duża: tylko na szerokich kształtach
			if not Sprites.BN_WIDE.has(b.shape):
				b.shape = str(_bn_one(rng, Sprites.BN_WIDE))
	var cols: Array = ctx.colors
	b.color = str(_bn_one(rng, cols))
	if rng.randf() < float(ctx.grad):
		var c2 := str(_bn_one(rng, cols))
		b.color = "gradient:%s|%s" % [b.color, "ciemny" if c2 == b.color else c2]
	b.frame = str(_bn_one(rng, ctx.frames)) if not (ctx.frames as Array).is_empty() else ""
	b.pattern = str(_bn_one(rng, ctx.patterns)) if not (ctx.patterns as Array).is_empty() else ""
	b.nom = int(_bn_one(rng, ctx.noms)) if not (ctx.noms as Array).is_empty() else 1
	b.state = str(ctx.states[_bn_weighted(rng, ctx.stateW)]) if not (ctx.states as Array).is_empty() else ""
	return b


## Stare zapisy: banknoty ze światów ({"świat_nominał": liczba}) i te z pierwszej wersji wyglądu (sklejone nazwy,
## prawdziwe waluty z losowym wyglądem; autorka, 25 grudnia: usunąć) raz zamieniają się na tyle samo nowych, zawsze tak
## samo dla tych samych wpisów (własne ziarno, bez ruszania Rng gry). Licznik do osiągnięć zostaje.
const BN_VER := 2


func _bn_migrate(m: Dictionary) -> void:
	var n := 0
	if typeof(m.get("bnotes")) == TYPE_ARRAY:
		n = (m.bnotes as Array).size()
	var old = m.get("banknotes")
	m.erase("banknotes")
	if typeof(old) == TYPE_DICTIONARY:
		for k in old.keys():
			n += maxi(0, int(old[k]))
	m.bnotes = []
	m.bnVer = BN_VER
	m.erase("bnOwn")
	if n <= 0:
		return
	var list: Array = m.bnotes
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	for i in n:
		var b := _bn_make(rng, list)
		if b.is_empty():
			break
		list.append(_bn_norm(b, _bn_next_id(list)))
	if typeof(m.get("stats")) != TYPE_DICTIONARY:
		m.stats = {}
	m.stats.banknotes = maxi(int(m.stats.get("banknotes", 0)), list.size())
	achv_check()


## Własny banknot (autorka): gracz składa go z części znalezionych banknotów (kształt, ramka, kropki albo kreski, twarz
## albo rzecz ze środka, kolor). Wartości bez powtórzeń, w kolejności znalezienia; z naszych prawdziwych części nie ma.
func own_banknote_parts() -> Dictionary:
	var out := {}
	for k in BN_OWN_PARTS:
		out[k] = []
	for b in _bn_saved():
		if typeof(b) != TYPE_DICTIONARY or bool(b.get("real", false)):
			continue
		for k in BN_OWN_PARTS:
			var val := str(b.get(k, ""))
			if val == "" or (out[k] as Array).has(val):
				continue
			out[k].append(val)
	return out


## Zapisany własny banknot ({shape, frame, pattern, center, color}) albo {}.
func own_banknote() -> Dictionary:
	_ensure_meta()
	var o = Game.meta.v2.get("bnOwn")
	return o.duplicate() if typeof(o) == TYPE_DICTIONARY else {}


## Własny banknot (autorka, 25 grudnia: po 10 znalezionych), gdy jest też z czego wziąć każdą część.
func own_banknote_ok() -> bool:
	if banknote_count() < int(_rule(["banknotes", "ownFrom"], 10)):
		return false
	var parts := own_banknote_parts()
	for k in BN_OWN_PARTS:
		if (parts[k] as Array).is_empty():
			return false
	return true


## Zapisuje własny banknot; każda część musi być z posiadanych banknotów. Pierwszy zapis daje osiągnięcie.
func set_own_banknote(d: Dictionary) -> bool:
	if not own_banknote_ok():
		return false
	var parts := own_banknote_parts()
	var own := {}
	for k in BN_OWN_PARTS:
		var val := str(d.get(k, ""))
		if val == "" or not (parts[k] as Array).has(val):
			return false
		own[k] = val
	var first := own_banknote().is_empty()
	Game.meta.v2.bnOwn = own
	if first:
		stat_add("bnOwn")
	return true


## Czy gdzieś leży banknot do podniesienia (najwyżej jeden naraz).
func banknote_lying() -> bool:
	var v = _v()
	if v == null:
		return false
	for p in v.get("pickups", []):
		if typeof(p) == TYPE_DICTIONARY and str(p.get("kind", "")) == "banknote":
			return true
	return false


## Autorka (25 grudnia): banknot nie pokazuje się sam, gracz musi go podnieść. Szansa v2_rules.banknotes.chance razy
## mult: po skasowanym bilecie (×0.5) i po stole demona (×4) na podłodze bieżącego wagonu, po przyjeździe na bezpieczny
## przystanek (×1.5) na peronie przy drzwiach. Zwraca id położonego banknotu albo 0.
func maybe_banknote(where: String = "wagon", mult: float = 1.0) -> int:
	if not Rng.chance(float(_rule(["banknotes", "chance"], 0.04)) * mult):
		return 0
	return spawn_banknote(where)


## Kładzie banknot do podniesienia: "wagon" (podłoga bieżącego wagonu, znika po ttl sekundach, jak kartka) albo "stop"
## (peron przy drzwiach, znika po odjeździe). Najwyżej jeden naraz; w życiu 0 (samouczek z duchem) żadnego.
## Wygląd losuje się już teraz (pickup.bn), żeby na podłodze leżał ten banknot, który trafi do kolekcji.
func spawn_banknote(where: String = "wagon") -> int:
	var v = _v()
	if v == null or life0() or banknote_lying() or not (where == "wagon" or where == "stop"):
		return 0
	var bn := _bn_make(Rng.r, _bn_saved())
	if bn.is_empty():
		return 0
	var id := Game.next_uid()
	var p := {"id": id, "where": where, "kind": "banknote", "u": 0.15 + Rng.next() * 0.7, "v": 0.2 + Rng.next() * 0.6, "wagon": wagon(), "bn": bn}
	if where == "wagon":
		p.ttl = float(_rule(["banknotes", "ttl"], 60.0))
	else:
		p.u = 0.06 if Rng.chance(0.5) else 0.94
	v.pickups.append(p)
	_ev("pickup", {"id": id, "where": where, "kind": "banknote"})
	return id


## Autorka (25 grudnia): podniesiony banknot trafia do kolekcji bez okienka, bez tostu i bez napisu (widać go
## w Kolekcji w menu). Zdarzenie "banknote" ma miejsce kliknięcia (u, v) do krótkiej animacji na podłodze.
func _collect_banknote(p: Dictionary) -> bool:
	var pre = p.get("bn")
	var b := banknote_new(pre if typeof(pre) == TYPE_DICTIONARY else {})
	if b.is_empty():
		return false
	_ev("banknote", {"id": str(b.id), "first": banknote_count() == 1, "where": str(p.get("where", "wagon")),
		"u": float(p.get("u", 0.5)), "v": float(p.get("v", 0.5))})
	return true


## Wszystkie kartki poprzedniego konduktora (dane), bez względu na to, czy gracz je znalazł.
func _kartki() -> Array:
	var n: Array = Data.story.get("notes", [])
	return n if n.size() >= 2 else NOTES_FALLBACK


func _kartka(id: String) -> Dictionary:
	var list := _kartki()
	var i := int(id.trim_prefix("kartka")) - 1
	if i < 0 or i >= list.size():
		return {}
	var d: Dictionary = list[i]
	return {"id": id, "title": String(d.get("title", "Kartka")), "text": String(d.get("text", "")),
		"found": String(d.get("found", "Znajdujesz kartkę zapisaną cudzym pismem."))}


## Kartki poprzednich konduktorów, które gracz już znalazł: [{id, title, text, found}].
## Najpierw dwie pierwsze (kartka1, kartka2), potem kn01… w kolejności z danych.
func notes() -> Array:
	_ensure_meta()
	var out := []
	for i in _kartki().size():
		var id := "kartka%d" % (i + 1)
		if bool(Game.meta.v2.found.get(id, false)):
			out.append(_kartka(id))
	for d in _cnotes():
		if bool(Game.meta.v2.found.get(String(d.id), false)):
			out.append(_cnote(String(d.id), "wagon"))
	return out


## Prompt 22: na starcie pod łóżkiem leży widoczna kartka 1, wokół niej świeci morskie kółko,
## a na dole ekranu jest napis samouczka. Kliknięcie pokazuje samą kartkę.
func place_first_note() -> void:
	var v = _v()
	# kartka 1 czeka na 1. życie (po życiu 0)
	if v == null or life0():
		return
	if typeof(v.get("notesRun")) == TYPE_DICTIONARY and v.notesRun.has("kartka1"):
		return
	for pu in v.pickups:
		if String(pu.get("note", "")) == "kartka1":
			return
	v.oid = int(v.get("oid", 1)) + 1
	v.pickups.append({"id": 900000 + int(v.oid), "where": "room", "kind": "note", "note": "kartka1", "tut": true, "u": 0.5, "v": 0.5})
	v.tutorial = true


func tutorial_on() -> bool:
	var v = _v()
	return v != null and (bool(v.get("tutorial", false)) or l0_hint_text() != "")


func tutorial_text() -> String:
	# życie 0: napis, jak się co klika
	var h := l0_hint_text()
	if h != "":
		return h
	return _say(["tutorial"], "Szukaj wskazówek, a wszystko stanie się jaśniejsze")


## Gracz znajduje kartkę poprzedniego konduktora (kartka1 w pokoju po przebudzeniu, kartka2 na 3. przystanku).
## W każdej pętli raz; `again`, gdy znalazł ją już w poprzedniej pętli.
func find_note(id: String) -> void:
	_ensure_meta()
	var d := _kartka(id)
	if d.is_empty():
		return
	var v = _v()
	if v != null:
		if not v.has("notesRun"):
			v.notesRun = {}
		if v.notesRun.has(id):
			return
		v.notesRun[id] = true
	var again := bool(Game.meta.v2.found.get(id, false))
	Game.meta.v2.found[id] = true
	if not again:
		story_point(false)
	# Prompt 22: sama kartka, bez opisu, tytułu i podpisu
	_ev("note", {"id": id, "title": "", "front": d.text, "back": "", "found": "", "pocket": "", "again": again})


## Zwierzak gracza (Prompt 11: gracz znajduje go na 2. przystanku; pies Coco należał do poprzedniego konduktora).
func pet_kind() -> String:
	var r = Game.run
	if r != null and r.pet != null:
		return String(r.pet.kind)
	return String(last_pet().kind)


func species_name(kind: String) -> String:
	return String(Data.pet_species.get(kind, {}).get("name", "Zwierzak"))


## Imię zwierzaka. Prompt 11: zwierzę nie ma domyślnego imienia, do nadania imienia nazywa się jak gatunek.
## Pusty napis, gdy w tej pętli nie ma zwierzaka (jeszcze nie znaleziony albo zginął).
func pet_name() -> String:
	var r = Game.run
	if r != null and r.pet != null:
		var n := String(r.pet.get("name", ""))
		return n if n != "" else species_name(String(r.pet.kind))
	if r == null:
		var lp := last_pet()
		return String(lp.name) if String(lp.name) != "" else species_name(String(lp.kind))
	return ""


## Ostatni zwierzak gracza (tło lobby).
func last_pet() -> Dictionary:
	_ensure_meta()
	return {"kind": String(Game.meta.v2.get("petKind", "dog")), "name": String(Game.meta.v2.get("petName", ""))}


func remember_pet() -> void:
	_ensure_meta()
	var r = Game.run
	if r == null or r.pet == null:
		return
	Game.meta.v2.petKind = String(r.pet.kind)
	Game.meta.v2.petName = String(r.pet.get("name", ""))


## Odpowiedź autorki: zwierzę jest zawsze to samo i zawsze z graczem. Gdy zginęło bez imienia (przed 3. przystankiem),
## konduktor nadaje je w tym życiu, jak przy pierwszym znalezieniu.
func pet_carry() -> void:
	var r = Game.run
	if r == null or r.pet == null or not bool(r.get("petCarry", false)) or String(r.pet.get("name", "")) != "":
		return
	_v().petNameAsk = true
	_v().petNameTk = int(r.stats.get("tickets", 0))


func _pet_rule(key: String, def = null):
	return _rule(["pet", key], def)


func _pet_say(path: Array, def: String) -> String:
	var v = Data.story
	for k in path:
		if typeof(v) != TYPE_DICTIONARY or not v.has(k):
			return def
		v = v[k]
	return String(v) if typeof(v) == TYPE_STRING else def


# ---------------------------------------------------------------- Prompt 11: znalezienie i imię

## Stan: wait (przed 2. przystankiem), choose (zwierzęta na peronie), done, none (wyzwanie bez zwierzaka).
func pet_find_state() -> String:
	var r = Game.run
	return String(r.get("petFind", "done")) if r != null else "none"


## Na 2. przystanku pociąg czeka, aż gracz wybierze zwierzę.
func pet_holds() -> bool:
	return pet_find_state() == "choose"


func _tick_pet_find() -> void:
	var r = Game.run
	if pet_find_state() != "wait" or int(r.station) != int(_pet_rule("station", 2)):
		return
	if not ((String(r.phase) == "black" and bool(r.get("blackDone", false))) or String(r.phase) == "stop"):
		return
	r.petFind = "choose"
	_log(_pet_say(["petFind", "call"], "Wołasz. Na peronie pojawiają się zwierzęta."), "info")
	_ev("pet_find", {})


func pet_choose(kind: String) -> bool:
	var r = Game.run
	if pet_find_state() != "choose" or not Data.pet_species.has(kind):
		return false
	r.pet = Game.make_pet(kind)
	r.petFind = "done"
	r.erase("petLost")
	_v().petNameAsk = true
	_v().petNameTk = int(r.stats.get("tickets", 0))
	remember_pet()
	Game.calc()
	_log(_pet_say(["petFind", "sit"], "{kind} jedzie z tobą.").replace("{kind}", species_name(kind)), "good")
	Bus.sfx.emit("pet")
	_ev("pet_found", {"kind": kind})
	return true


## Prompt 11: imię nadaje gracz po skasowaniu biletów. Żeby 2. przystanek nie był przeładowany (czarny przystanek,
## starsza pani, wybór zwierzęcia), imię przychodzi na 3. przystanku: po dojeździe skasowano tam bilety,
## w wagonie konduktora żaden nie czeka i nic się nie kasuje.
func _tick_pet_name() -> void:
	var r = Game.run
	var v: Dictionary = r.v2
	if not bool(v.get("petNameAsk", false)) or r.pet == null:
		return
	if String(r.pet.get("name", "")) != "":
		v.petNameAsk = false
		return
	var at := int(_pet_rule("nameStation", 3))
	if int(r.station) < at or (int(r.station) == at and String(r.phase) != "stop" and not v.has("petNameTk3")):
		return
	if not v.has("petNameTk3"):
		v.petNameTk3 = true
		v.petNameTk = int(r.stats.get("tickets", 0))
		return
	if not can_act() or not punching().is_empty() or pet_holds():
		return
	if int(r.stats.get("tickets", 0)) <= int(v.get("petNameTk", -1)):
		return
	var w := wagon()
	for p in r.passengers:
		if p.get("ticket", false) and int(p.get("wagon", 0)) == w:
			return
	v.petNameAsk = false
	v.petNameOpen = true
	_ev("pet_name", {})


func pet_needs_name() -> bool:
	var r = Game.run
	return r != null and r.pet != null and String(r.pet.get("name", "")) == "" and bool(r.v2.get("petNameOpen", false))


func pet_name_suggestions() -> Array:
	return _pet_rule("names", [])


func pet_random_name() -> String:
	var l: Array = pet_name_suggestions()
	return String(Rng.pick(l)) if not l.is_empty() else ""


func pet_set_name(n: String) -> bool:
	var r = Game.run
	var nm := n.strip_edges().substr(0, 18)
	if r == null or r.pet == null or nm == "":
		return false
	r.pet.name = nm
	r.v2.petNameAsk = false
	r.v2.petNameOpen = false
	remember_pet()
	_log(_pet_say(["petFind", "named"], "{kind} ma teraz imię: {name}.").replace("{kind}", species_name(String(r.pet.kind))).replace("{name}", nm), "good")
	_ev("pet_named", {"name": nm})
	return true


# ---------------------------------------------------------------- Prompt 11 i 12: umiejętności

## Prompt 11: umiejętności pojawiają się po ulepszeniu czegoś innego (tu: pierwsze ulepszenie w drzewku).
func pet_skills_open() -> bool:
	_ensure_meta()
	if bool(Game.meta.v2.get("petSkills", false)):
		return true
	if String(_pet_rule("skillsUnlock", "anyUpgrade")) == "always":
		return true
	var ups = Game.meta.get("upgrades", {})
	if typeof(ups) == TYPE_DICTIONARY:
		for k in ups.keys():
			if int(ups[k]) > 0:
				return true
	return false


func _tick_pet_skills(dt: float) -> void:
	var v: Dictionary = Game.run.v2
	v.petSkT = float(v.get("petSkT", 0.0)) - dt
	if float(v.petSkT) > 0.0:
		return
	v.petSkT = 1.0
	if Game.run.pet == null or bool(Game.meta.v2.get("petSkills", false)) or not pet_skills_open():
		return
	Game.meta.v2.petSkills = true
	_log(_pet_say(["petFind", "skills"], "Widać już, co potrafi {name}.").replace("{name}", pet_name()), "info")
	_ev("pet_skills", {})


## Gałąź główna gatunku (Prompt 12): pies czujność, kot polowanie, królik zbieranie.
func pet_own_branch(kind := "") -> String:
	var k := kind if kind != "" else pet_kind()
	return String(_pet_rule("own", {}).get(k, "watch"))


func pet_skill(branch: String) -> int:
	var r = Game.run
	if r == null or r.pet == null:
		return 0
	var sk = r.pet.get("sk", {})
	return int(sk.get(branch, 0)) if typeof(sk) == TYPE_DICTIONARY else 0


func pet_skill_max(branch: String) -> int:
	return int(_pet_rule("ownMax", 4)) if branch == pet_own_branch() else int(_pet_rule("otherMax", 2))


func pet_skill_cost(branch: String) -> int:
	var costs: Array = _pet_rule("skillCost", [30, 60, 120, 240])
	var i := clampi(pet_skill(branch), 0, costs.size() - 1)
	var c := int(costs[i])
	if branch != pet_own_branch():
		c *= int(_pet_rule("otherMul", 2))
	return c


func pet_skill_buy(branch: String) -> bool:
	var r = Game.run
	if r == null or r.pet == null or not pet_skills_open() or not ["watch", "hunt", "collect"].has(branch):
		return false
	if pet_skill(branch) >= pet_skill_max(branch):
		return false
	var c := pet_skill_cost(branch)
	if float(r.pet.bond) < c:
		return false
	if typeof(r.pet.get("sk")) != TYPE_DICTIONARY:
		r.pet.sk = {"watch": 0, "hunt": 0, "collect": 0}
	r.pet.bond = float(r.pet.bond) - c
	r.pet.sk[branch] = pet_skill(branch) + 1
	r.pet.bought = int(r.pet.bought) + 1
	r.stats.petLevels += 1
	Game.calc()
	Bus.sfx.emit("levelup")
	_ev("pet_skill", {"branch": branch, "lvl": pet_skill(branch)})
	return true


## Zwierzak jest przy konduktorze w wagonie (idzie z nim do pokoju i toalety).
func pet_here() -> bool:
	var r = Game.run
	return r != null and r.pet != null and location() == "wagon"


## Poziom umiejętności, który działa teraz (tylko gdy zwierzak jest przy tobie).
func pet_power(branch: String) -> int:
	return pet_skill(branch) if pet_here() else 0


# ---------------------------------------------------------------- Prompt 12: działanie umiejętności

## Stres pasażera: 2 = silny strach, że kłamstwo wyjdzie na jaw (kłamca albo zdrajca), 1 = zwykły stres, 0 = spokój.
func pax_stress(p: Dictionary) -> int:
	if bool(p.get("traitor", false)) or bool(p.get("liar", false)) or (p.get("need") != null and bool(p.need.get("lie", false))):
		return 2
	return 1 if bool(p.get("stressN", false)) else 0


## Znak nad głową w widoku wagonu (Game.view): zwierzę wyczuwa napięcie (odpowiedź autorki: nic na tacy).
## Jeden znak dla wszystkich spiętych: ten, kto boi się, że kłamstwo wyjdzie na jaw (kłamca, zdrajca), wygląda
## tak samo jak ten, kto boi się o życie albo myśli o czymś innym (p.stressN). Zwierzę zauważa tylko część
## spiętych (pet.sense według poziomu czujności, najwyżej ok. 70%), więc gracz i tak musi rozmawiać i decydować sam.
func decorate_view_pax(e: Dictionary, p: Dictionary) -> void:
	var lv := lady_view(p)
	if lv != "":
		e.lady = lv
		e.ladyK = lady_k()
	var w := pet_power("watch")
	# część 10: smutny konduktor nie słyszy zwierzaka
	if w <= 0 or bar_sad():
		return
	if pax_stress(p) <= 0 or bool(p.get("impFirst", false)):
		return
	var c: Array = _pet_rule("sense", [0.35, 0.5, 0.6, 0.7])
	var ch := float(c[clampi(w - 1, 0, c.size() - 1)])
	# ten sam wynik przez cały przejazd (bez losowania w rysowaniu); wyższy poziom widzi tych samych i więcej
	var leg := int(Game.run.stats.get("stations", 0))
	if _mix(int(p.id), leg) >= int(ch * 1000.0):
		return
	e.stress = 1


## Stały „los” 0..999 dla pary liczb (bez zużywania generatora przy rysowaniu).
func _mix(a: int, b: int) -> int:
	var x := (a * 73856093) ^ (b * 19349663)
	x = (x ^ (x >> 16)) * 0x45d9f3b
	x = (x ^ (x >> 16)) * 0x45d9f3b
	x = x ^ (x >> 16)
	return posmod(x, 1000)


## Odpowiedź autorki: zwierzę, które ma do tego węch (pies, własna gałąź czujności), ułatwia rozmowy:
## czasem warczy na kogoś, kto boi się, że coś wyjdzie na jaw (pet.react według poziomu, najwyżej ok. 60%),
## ale czasem też na kogoś, kto jest spięty z innego powodu (pet.reactFalse). Kot i królik mają czujność
## najwyżej do 2. poziomu, więc mniejsze szanse. Raz na przejazd na osobę; tylko żywe zwierzę przy konduktorze.
func pet_react(p: Dictionary) -> bool:
	if bar_sad():
		return false   # część 10: smutny konduktor nie słyszy zwierzaka
	var w := pet_skill("watch") if pet_here() else 0
	var s := pax_stress(p)
	if w <= 0 or s <= 0 or bool(p.get("impFirst", false)) or p.has("impost"):
		return false
	var leg := int(Game.run.stats.get("stations", 0))
	if int(p.get("reactLeg", -1)) != leg:
		p.reactLeg = leg
		var c: Array = _pet_rule("react", [0.15, 0.3, 0.45, 0.6])
		var ch := float(c[clampi(w - 1, 0, c.size() - 1)]) if s >= 2 else float(_pet_rule("reactFalse", 0.15))
		p.petReact = Rng.chance(ch)
	return bool(p.get("petReact", false))


## Pies na 4. poziomie czujności ostrzega przed atakiem zdrajcy (kilka sekund wcześniej).
func _tick_pet_warn() -> void:
	if bar_sad():
		return   # część 10: smutny konduktor nie słyszy zwierzaka
	var r = Game.run
	if pet_skill("watch") < 4 or not pet_here() or not r.has("x"):
		return
	var t: Dictionary = r.x.get("timers", {})
	if not t.has("traitor"):
		return
	if float(t.traitor) > float(_pet_rule("warn", 6.0)):
		r.x.erase("trNext")
		return
	if r.x.has("trNext"):
		return
	var pool := []
	for p in r.passengers:
		if bool(p.get("traitor", false)):
			pool.append(p)
	if pool.is_empty():
		return
	var tp: Dictionary = Rng.pick(pool)
	r.x.trNext = int(tp.id)
	# odpowiedź autorki: nic na tacy. Zwierzę ostrzega tylko z szansą (jak przy rozmowie) i nie wskazuje kogo.
	var c: Array = _pet_rule("react", [0.15, 0.3, 0.45, 0.6])
	if not Rng.chance(float(c[clampi(pet_skill("watch") - 1, 0, c.size() - 1)])):
		return
	_log(_pet_say(["petSkills", "warn"], "{pet} warczy. Zdrajca szykuje atak.").replace("{pet}", pet_name()), "bad")
	_ev("pet_warn", {})


## Mnożnik ilości tego, co przynosi zwierzak (podstawa zbierania: zamiast 1 kartki 3).
func pet_fetch_mul() -> float:
	var r = Game.run
	if r == null or r.pet == null:
		return 1.0
	return 1.0 + float(_pet_rule("collectQty", 0.5)) * float(r.pet.collect)


## Kot (polowanie): siła zwierzaka przeciw większej zwierzynie i mięso z upolowanych.
func pet_dps_mul(vm: Dictionary) -> float:
	if pet_power("hunt") >= 2 and float(Data.vermin.get(String(vm.get("kind", "")), {}).get("hp", 0)) >= float(_pet_rule("bigHp", 5)):
		return float(_pet_rule("bigDps", 2.0))
	return 1.0


func pet_meat_mul(vm: Dictionary, by_player: bool) -> float:
	if by_player:
		return 1.0
	var hp := float(Data.vermin.get(String(vm.get("kind", "")), {}).get("hp", 0))
	var h := pet_power("hunt")
	if h >= 2 and hp >= float(_pet_rule("bigHp", 5)):
		return float(_pet_rule("bigMeat", 1.5))
	if h >= 1 and pet_here() and hp < float(_pet_rule("bigHp", 5)):
		return float(_pet_rule("rats", 1.5))
	return 1.0


## Lepsza cena mięsa w handlu (kot, 3. poziom polowania).
func pet_trade_mul() -> float:
	return float(_pet_rule("tradeQ", 1.3)) if pet_skill("hunt") >= 3 else 1.0


func _tick_pet_skills_live(dt: float) -> void:
	var r = Game.run
	var v: Dictionary = r.v2
	if r.phase != "travel" and r.phase != "stop" and r.phase != "black":
		return
	# Kot łapie ptaki, które wlatują przez okno (poziom 1); maszyna tego nie robi.
	if pet_here() and pet_skill("hunt") >= 1 and r.has("x"):
		var fl: Array = r.x.get("flyers", [])
		for i in range(fl.size() - 1, -1, -1):
			var f: Dictionary = fl[i]
			if String(f.get("kind", "")) != "bird":
				continue
			f.petT = float(f.get("petT", 0.0)) + dt
			if float(f.petT) < float(_pet_rule("birdT", 1.5)):
				continue
			fl.remove_at(i)
			var n := float(Rng.irange(10, 20)) * float(Game.S.meatMul)
			Game.add("mieso", n)
			Bus.gain.emit({"item": "mieso", "n": n, "x": null, "y": null, "kind": "meat", "source": "pet", "u": float(f.get("u", 0.5)), "v": 0.5})
			_log(_pet_say(["petSkills", "bird"], "{pet} łapie ptaka.").replace("{pet}", pet_name()).replace("{n}", Pal.fmt(n)), "good")
	# Królik zbiera rzeczy z podłogi (poziom 1), na przystankach od poziomu 2; maszyna wolniej i tylko w drodze.
	var c := pet_power("collect")
	if c <= 0 or r.loot.is_empty():
		return
	if r.phase != "travel" and not (pet_here() and c >= 2):
		return
	v.petFloorT = float(v.get("petFloorT", 0.0)) + dt
	var every := float(_pet_rule("floorT", 6.0))
	if float(v.petFloorT) < every:
		return
	v.petFloorT = 0.0
	var l: Dictionary = r.loot[0]
	r.loot.remove_at(0)
	if pet_here() and not bool(l.get("bag", false)):
		l.qty = float(l.qty) * pet_fetch_mul()
	Game.collect_loot(l, null, null)


## Na przystankach, na których konduktor nie wysiada (bezpieczne i czarne): kot poluje, królik szuka.
func on_pet_stop(kind: String) -> void:
	var r = Game.run
	if not pet_here():
		return
	var pn := pet_name()
	if pet_skill("hunt") >= 4 and Rng.chance(float(_pet_rule("stopHunt", 0.5))):
		var rare := []
		for e in Data.loot_tables.get(Game.current_table(), []):
			if bool(Data.items.get(String(e.id), {}).get("rare", false)):
				rare.append(e)
		if not rare.is_empty():
			var e: Dictionary = Rng.pick(rare)
			var n := float(Rng.irange(e.min, e.max)) * (1.0 if bool(Data.items[e.id].get("flat", false)) else pet_fetch_mul())
			Game.add(String(e.id), n)
			_log(_pet_say(["petSkills", "stopHunt"], "{pet} wraca z rzadką zdobyczą.").replace("{pet}", pn).replace("{item}", Data.item_name(String(e.id))).replace("{n}", Pal.fmt(n)), "good")
	if kind == "safe" and pet_skill("collect") >= 2 and Rng.chance(float(_pet_rule("bag", 0.35))):
		r.loot.append({"id": Game.next_uid(), "item": "osobliwosci", "qty": 1.0, "bag": true, "u": 0.15 + Rng.next() * 0.7, "v": 0.6 + Rng.next() * 0.3, "ttl": 20.0, "maxTtl": 20.0})
		_log(_pet_say(["petSkills", "bag"], "{pet} wskazuje walizkę.").replace("{pet}", pn), "good")
	if kind == "safe" and pet_skill("collect") >= 3 and flower_known() and Rng.chance(float(_pet_rule("leaves", 0.4))):
		var nl := Rng.irange(1, 2)
		if Ext._inv_add("lisc", nl):
			_log(_pet_say(["petSkills", "leaves"], "{pet} wygrzebuje ukryte liście.").replace("{pet}", pn).replace("{n}", str(nl)), "good")
	if pet_skill("collect") >= 4 and Rng.chance(float(_pet_rule("parts", 0.3))):
		Game.add("czesci", 1.0)
		_log(_pet_say(["petSkills", "parts"], "{pet} wyciąga przydatne części.").replace("{pet}", pn).replace("{n}", "1"), "good")


## Walizka z przystanku: kilka rzeczy z większą szansą na rzadkie.
func open_bag(x, y, suit: bool = false) -> void:
	var items := []
	if suit:
		_open_suitcase()
		return
	var old_rare := float(Game.S.rare)
	Game.S.rare = old_rare * float(_pet_rule("bagRare", 4.0))
	for i in int(_pet_rule("bagRolls", 2)):
		var res := Game.roll_loot(Game.current_table() if Game.current_table() != "czern" else "car", maxf(1.0, float(Game.S.click)) * 2.0)
		items.append("%s ×%s" % [Data.item_name(String(res.id)), Pal.fmt(res.n)])
	Game.S.rare = old_rare
	_log(_pet_say(["petSkills", "bagOpen"], "W walizce: {items}.").replace("{items}", ", ".join(items)), "good")


func cycle() -> int:
	var v = _v()
	return int(v.cycle) if v != null else 0


# =====================================================================
# Pech i szczęście
# =====================================================================

## Pech: przez chwilę mniej łupu i krytyków, a z `rolls` > 0 także gorsze kolejne rzuty
## (danina, k6 kart, większa szansa na złą stronę k9).
func add_pech(_src: String = "", rolls: int = 0) -> void:
	var v = _v()
	if v == null:
		return
	# autorka, 19 grudnia: pech jest losowy i gracz nie dostaje o nim ani słowa
	if rolls > 0:
		v.pech.rolls = maxi(int(v.pech.get("rolls", 0)), rolls)
		_ev("pech", {"on": true, "rolls": int(v.pech.rolls)})
	var was := float(v.pech.s) > 0.0
	var dur = _rule(["pech", "dur"], [20, 70])
	v.pech.t = float(Rng.irange(int(dur[0]), int(dur[1]))) if typeof(dur) == TYPE_ARRAY else float(dur)
	v.pech.s = float(_rule(["pech", "power"], 0.3))
	if not was:
		_ev("pech", {"on": true})


## Zużywa jeden „pechowy” rzut, jeśli jakiś czeka. Zwraca true, gdy rzut ma pójść gorzej.
func use_pech_roll() -> bool:
	var v = _v()
	if v == null or int(v.pech.get("rolls", 0)) <= 0:
		return false
	v.pech.rolls = int(v.pech.rolls) - 1
	return true


func pech_rolls() -> int:
	var v = _v()
	return int(v.pech.get("rolls", 0)) if v != null else 0


func luck() -> Dictionary:
	var v = _v()
	var travel := 0.0
	if Game.run != null:
		travel = minf(0.8, 0.1 * mu("v_traveler"))
	return {
		"pech": float(v.pech.s) if v != null else 0.0, "pechT": float(v.pech.t) if v != null else 0.0,
		"dice": 0.08 * mu("v_dice"), "d9": 0.15 * mu("v_d9"), "traveler": travel,
		"cardsDmg": 0.2 * mu("v_cards_dmg"), "hand": mu("v_cards_hand"),
	}


## Kości daniny: dobra ręka przerzuca wysokie oczka, podróżnik przerzuca najwyższą kość.
func adjust_dice(dice: Array) -> Array:
	var lk := luck()
	var notes_out := []
	for i in dice.size():
		if int(dice[i]) >= 5 and Rng.chance(float(lk.dice)):
			var old := int(dice[i])
			dice[i] = mini(old, Rng.irange(1, 6))
			notes_out.append("Szczęśliwa ręka: %d → %d" % [old, int(dice[i])])
	if not dice.is_empty() and Rng.chance(float(lk.traveler)):
		var hi := 0
		for i in dice.size():
			if int(dice[i]) > int(dice[hi]):
				hi = i
		var old2 := int(dice[hi])
		dice[hi] = mini(old2, Rng.irange(1, 6))
		if int(dice[hi]) != old2:
			notes_out.append("Podróżnik przerzuca kość: %d → %d" % [old2, int(dice[hi])])
	return notes_out


# =====================================================================
# Haki wołane z Game i Ext
# =====================================================================

func calc_hook(S: Dictionary) -> void:
	var r = Game.run
	var v = _v()
	# Wagony: pojemność wagonu i suma
	S.seatCap = int(S.capacity)
	S.capacity = mini(int(pax_rule("limit", 200)), int(S.capacity) * train_wagons())
	# Specjaliści: łowca
	var hunt_k := 1.0 + 0.2 * mu("v_hunter")
	S.meatMul = float(S.meatMul) * hunt_k * (1.0 + 0.1 * mu("v_pet_base"))
	S.qty = float(S.qty) * (1.0 + 0.04 * mu("v_pet_base"))
	# Zwierzak idzie z tobą do pokoju i toalety, wtedy w wagonie nikt nie poluje
	var coco: float = float(S.petDps)
	if v != null and String(v.location) != "wagon":
		coco = 0.0
	# Kot, 3. poziom polowania: mięso lepszej jakości (lepszy przelicznik)
	if r != null and r.pet != null and pet_skill("hunt") >= 3:
		S.meatMul = float(S.meatMul) * float(_rule(["pet", "meatQ"], 1.3))
	S.petDps = coco
	if v == null:
		return
	# Umiejętności kończyn (drzewko: Ciało): sprawne ręce klikają mocniej
	var limbs := mu("v_limbs")
	if limbs > 0 and r != null:
		for hand in ["prawa_reka", "lewa_reka"]:
			if String(r.body.get(hand, "ok")) == "ok":
				S.click = float(S.click) * (1.0 + 0.03 * limbs)
	# Choroba
	var ill := illness()
	if not ill.is_empty() and String(ill.effect) == "click":
		S.click = float(S.click) * (1.0 - float(ill.power) * float(ill.severity))
		S.autoPower = maxf(1.0, float(S.click) * 0.4)
	# Pech
	var s := float(v.pech.s)
	if s > 0.0:
		S.qty = float(S.qty) * (1.0 - s)
		S.crit = float(S.crit) * (1.0 - s)


func special_job() -> String:
	var lvl := mu("v_classes")
	if lvl <= 0 or not Rng.chance(minf(0.6, 0.12 * lvl)):
		return ""
	var list: Array = _rule(["specialJobs"], [])
	var ok := []
	for j in list:
		if Data.jobs.has(j):
			ok.append(j)
	return String(Rng.pick(ok)) if not ok.is_empty() else ""


func item_rate() -> float:
	return 1.0 + 0.2 * mu("v_items")


func on_arrive(kind: String) -> void:
	var r = Game.run
	var v = _v()
	if v == null:
		return
	var n := int(r.station)
	v.punching.clear()
	# Zwolnienie Z: jedno między przystankami
	v.slowCharge = true
	# Prompt 9 i 15: demon komentuje w tle (śmiech, a w scenie 6 krótkie komentarze)
	Demon.on_arrive(kind)
	if kind == "demon":
		_demon_ask()
	# Prompt 8: liczba podróżnika rozstrzyga się na następnym przystanku
	_tv_roll()
	# listy autorki (17 grudnia): wygląd świata losowany przy każdej wizycie
	v.look = world_look(kind)
	# Dzień (cykl): pociąg jedzie z drugiego przystanku do przedostatniego i z powrotem,
	# więc nowy dzień zaczyna się za każdym razem na drugim przystanku.
	if n >= Data.route_first() and (n + Data.stop_off() - Data.route_first()) % Data.day_len() == 0:
		v.cycle = int(v.cycle) + 1
		_ev("cycle", {"n": int(v.cycle), "text": _say(["cycle", "start"], "„Nowy dzień.”")})
		Bus.sfx.emit("bell")
		_cycle_illness()
		_cycle_aging()
	elif not v.illness.is_empty():
		v.illness.severity = minf(1.0, float(v.illness.severity) + 0.08 * maxf(0.2, 1.0 - 0.15 * mu("v_immunity")))
	# Prompt 20: punkt za każdy przejechany przystanek
	v.passed = int(v.get("passed", 0)) + 1
	# Prompt 19: maszyny odkrywa się po kolei, od pasażerów
	machine_discover()
	needle_lose(float(_rule(["needleLoss"], 0.06)))
	madman_tick(kind == "safe", kind == "demon")
	if kind == "safe":
		_commute(n)
		sci_talk_board()
		bar_talk_board()
	if n == 2:
		_lady_arrive()
	if kind == "safe":
		maybe_flower()
		maybe_suitcase()
	chest_theft()
	# na czarnym przystanku wyglądy i tak się zmieniają, więc podobieństwo do sojusznika nie rzuca się w oczy
	if kind == "black":
		_ally_arrive()
	if n == 3:
		find_note("kartka2")
	# odpowiedź autorki: skrawek o maszynie przy ok. 75% ulepszeń (już nie na 22. przystanku)
	if kind != "demon" and end_note_due():
		_sci_board()
	_ft_arrive()
	_tr_first()
	# przy stole demona nikt nie wsiada ani nie wysiada: gdy ten przystanek wypada u demona, wsiada na następnym
	if n == _open_from(BEAR_STATION):
		_bear_arrive()
	# Prompt 16: dziennik leży w widocznym miejscu od 6. przystanku, po pierwszej grze z demonem
	if not journal_unlocked() and n >= int(_rule(["journal", "station"], 6)) and int(Demon.st().meet) > 0:
		_spawn_journal()
	if journal_unlocked():
		_journal_add(String(Data.station_at(n).world))
	# Sojusznik lekarz albo biochemik uczy rozpoznać chorobę
	if not v.illness.is_empty() and not known_cure(String(v.illness.id)) and (Game.has_job("lekarz") or Game.has_job("biochemik")) and Rng.chance(0.5):
		var th: Array = Data.story.get("illness", {}).get(String(v.illness.id), {}).get("theory", [])
		learn_cure(String(v.illness.id), String(Rng.pick(th)) if not th.is_empty() else "")
	if kind == "safe" and long_stop_at(n):
		var ws := _say(["workerStop", "start"], "Dłuższy postój. Pokój jest otwarty.")
		_ev("worker_stop", {"on": true, "text": ws})
		_log(ws, "good")
	if kind == "safe" and bool(_plan(n).get("trader", false)):
		_gen_offers()


## Pierwsza połowa dnia: ludzie jadą do pracy. Druga: wracają do domu.
func day_half(n: int) -> String:
	return "work" if Data.route_dir(n) > 0 else "home"


func _commute(n: int) -> void:
	var half := day_half(n)
	var fb := "Ludzie wsiadają z teczkami i śniadaniem w papierze. Jadą do pracy." if half == "work" else "Ludzie wsiadają zmęczeni. Wracają do domu, który może jeszcze stoi."
	_log(_say(["commute", half], fb), "info")


## Nikt nie wie, jak ludzie się tu starzeją: po nowym dniu ktoś bywa starszy albo młodszy.
func _cycle_aging() -> void:
	var r = Game.run
	var changed := []
	for p in r.passengers:
		if not Rng.chance(0.3):
			continue
		var a := clampi(int(p.age) + Rng.irange(-7, 11), 16, 96)
		if a == int(p.age):
			continue
		p.age = a
		var bracket := 0 if a <= 29 else (1 if a <= 58 else 2)
		if typeof(p.get("look")) == TYPE_DICTIONARY and int(p.look.get("age", bracket)) != bracket:
			p.look = p.look.duplicate()
			p.look.age = bracket
		changed.append(p)
	if changed.is_empty():
		return
	var who: Dictionary = Rng.pick(changed)
	_log(_say(["aging"], "{name} wygląda dziś na inny wiek niż wczoraj. Nikt nie komentuje.").replace("{name}", String(who.name)), "info")


func _cycle_illness() -> void:
	var v: Dictionary = Game.run.v2
	if not v.illness.is_empty():
		v.illness.left = int(v.illness.left) - 1
		if int(v.illness.left) <= 0:
			_cure()
		return
	if int(v.cycle) < int(_rule(["illnessFromCycle"], 2)):
		return
	# Prompt 6: losowy test co kilka cykli, nie w każdym
	if int(v.get("illNext", 0)) > int(v.cycle):
		return
	var every: Array = _rule(["illnessEvery"], [2, 3])
	v.illNext = int(v.cycle) + Rng.irange(int(every[0]), int(every[1]))
	if Rng.chance(float(_rule(["illnessChance"], 0.4)) * maxf(0.1, 1.0 - 0.12 * mu("v_immunity"))):
		_start_illness()


func on_stop(fare: float) -> void:
	compact_seats()
	_stow_thanks()
	_hunter_find()
	_tv_stop()
	_scratch_infect()
	_band_stop()
	if fare > 0.0:
		maybe_banknote("stop", 1.5)


func on_depart() -> void:
	var v = _v()
	if v == null:
		return
	for p in Game.run.passengers:
		p.erase("board")
	_ft_depart()
	_l0_depart()
	cold_tick()
	sudden_death()
	v.trade = {"station": -1, "offers": []}
	v.paxDepart = Game.run.passengers.size()
	# kartki zostawione na peronie zostają na peronie
	for i in range(v.pickups.size() - 1, -1, -1):
		if String(v.pickups[i].where) == "stop":
			v.pickups.remove_at(i)
	# koniec postoju tylko po prawdziwym dłuższym postoju (nie po czarnym przystanku ani po stole demona)
	var dn := int(Game.run.station)
	if long_stop_at(dn) and Game.kind_of(Data.station_at(dn)) == "safe":
		_ev("worker_stop", {"on": false, "text": _say(["workerStop", "end"], "Koniec postoju. Pokój zamknięty.")})
	# dron nie startuje sam przy odjeździe: tylko na postoju, wysłany przez gracza (drone_ready)


## Autorka (17 grudnia): więcej nagłych śmierci w wagonie, takich jak przy pierwszym teście (bez rany: zdrajca
## zabrał czas bez maszynki). Po pierwszym teście, co najmniej minGap przystanków odstępu, szansa chance po odjeździe.
## Autorka (18 grudnia): gdy konduktor zna chłodnię i jest miejsce, gracz może schować ciało (`cold_hide`).
func sudden_death() -> Dictionary:
	var r = Game.run
	var v = _v()
	if r == null or v == null or life0() or not bool(Game.meta.v2.get("firstTestDone", false)):
		return {}
	var rule = _rule(["suddenDeath"], {})
	if typeof(rule) != TYPE_DICTIONARY or not bool(rule.get("on", false)):
		return {}
	var st := int(r.stats.stations)
	if st - int(v.get("sdLast", -999)) < int(rule.get("minGap", 8)) or not Rng.chance(float(rule.get("chance", 0.0))):
		return {}
	var cand := []
	for p in r.passengers:
		if pax_special(p) or is_traveler(p) or is_scientist(p) or not ally_of(p.id).is_empty() or p.has("impost") \
				or bool(p.get("traitor", false)) or bool(p.get("ftWoman", false)) or _is_punching(p.id):
			continue
		cand.append(p)
	if cand.is_empty():
		return {}
	var p: Dictionary = Rng.pick(cand)
	v.sdLast = st
	var nm := String(p.get("name", "Pasażer"))
	pax_note(p, _pax_say(["facts", "diedF" if _fem(p) else "died"], "Zmarł w wagonie."))
	people_gone(p)
	r.passengers.erase(p)
	_log(_pax_say(["died"], "{name} umiera w wagonie.").replace("{name}", nm), "bad")
	v.coldWait = {"pid": int(p.id), "name": nm} if cold_space() else null
	_ev("sudden_death", {"pid": int(p.id), "name": nm, "cold": cold_space()})
	return p


## Echa za przeżytą wizytę u demona: 5 za pierwszą w pętli (wystarczy na autokliker), potem 2.
func demon_echoes() -> int:
	var r = Game.run
	return 5 if r == null or int(r.demonVisits) <= 1 else 2


func on_leave_demon() -> void:
	# Prompt 20 i 24: punkty tylko z listy autorki (przystanki, rekord, części fabularne, gapowicz)
	maybe_banknote("wagon", 4.0)


## Część fabularna: 1 punkt, mniejsza część pół punktu (Prompt 20). Liczone w tle.
func story_point(big: bool) -> void:
	var v = _v()
	if v == null:
		return
	v.storyPts = float(v.get("storyPts", 0.0)) + (1.0 if big else 0.5)


## Odpowiedź autorki: +5 punktów raz na całą grę za sytuację z małą historią (kłamca podszywający się
## pod sojusznika, niedźwiedź, rzut podróżnika, pierwszy zdrajca, zatrzymany gapowicz oddany w daninie).
## Liczą się po śmierci, bez mnożnika i bez komunikatu w trakcie gry (Prompt 24). meta.v2.tales: id → true.
func tale(id: String) -> void:
	var v = _v()
	if v == null or id == "":
		return
	_ensure_meta()
	if typeof(Game.meta.v2.get("tales")) != TYPE_DICTIONARY:
		Game.meta.v2.tales = {}
	if bool(Game.meta.v2.tales.get(id, false)):
		return
	Game.meta.v2.tales[id] = true
	v.talePts = int(v.get("talePts", 0)) + int(_rule(["points", "tale"], 5))
	_ev("tale", {"id": id})


## Pierwszy zdrajca (ten, który pojawia się sam w każdym życiu) wyrzucony albo złapany.
func tale_traitor(p: Dictionary) -> void:
	if bool(p.get("traitor", false)) and String(p.get("trWhy", "")) == "first":
		tale("traitor")


func tale_points() -> int:
	var v = _v()
	return int(v.get("talePts", 0)) if v != null else 0


## Punkty biegu: przystanki, +50% przy rekordzie, części fabularne, nagroda od gapowicza.
func run_points() -> Dictionary:
	var r = Game.run
	var v = _v()
	if r == null or v == null:
		return {"stations": 0, "record": 0.0, "story": 0.0, "bonus": 0, "total": 0.0}
	var st := float(v.get("passed", 0))
	var best0 := int(v.get("bestAtStart", 0))
	var rec := st * float(_rule(["points", "record"], 0.5)) if best0 > 0 and int(r.station) >= best0 else 0.0
	var story := float(v.get("storyPts", 0.0))
	var bonus := int(r.get("echoBonus", 0))
	return {"stations": int(st), "record": rec, "story": story, "bonus": bonus, "total": st + rec + story + bonus}


func night() -> bool:
	var v = _v()
	if v == null:
		return false
	return not bool(v.sky.sun.on)


func _tick_sky(dt: float) -> void:
	var sky: Dictionary = Game.run.v2.sky
	sky.next = float(sky.next) - dt
	if float(sky.next) > 0.0:
		return
	sky.next = float(Rng.irange(int(_rule(["sky", "min"], 12)), int(_rule(["sky", "max"], 40))))
	var which := "sun" if Rng.chance(0.5) else "moon"
	var b: Dictionary = sky[which]
	b.on = not bool(b.on)
	if b.on:
		b.x = 0.1 + Rng.next() * 0.8
		b.y = 0.06 + Rng.next() * 0.3
	_ev("sky", {"which": which, "on": b.on})


func _tick_pet(dt: float) -> void:
	var r = Game.run
	var v: Dictionary = r.v2
	var lvl := mu("v_pet_count")
	if lvl <= 0 or r.pet == null or not (r.phase == "travel" or r.phase == "stop"):
		return
	v.petT = float(v.petT) - dt
	if float(v.petT) > 0.0:
		return
	v.petT = maxf(15.0, float(_rule(["petFind", "base"], 60)) - float(_rule(["petFind", "step"], 8)) * lvl)
	var res := Game.roll_loot(Game.current_table(), maxf(1.0, float(Game.S.click)) * 2.0 * pet_fetch_mul())
	_gain_here(res, 0.5, 0.85, "pet")
	_log("%s przynosi znalezisko: %s ×%s." % [pet_name(), Data.item_name(res.id), Pal.fmt(res.n)], "good")


## Wołane z Game.tick po Ext.tick. dt = czas symulacji (z turbo), real = czas rzeczywisty.
func tick(dt: float, real: float) -> void:
	var r = Game.run
	var v = _v()
	if v == null or r.over:
		return
	_tick_l0(dt)
	_tick_scare(dt)
	_tick_dark(dt)
	_tick_radio(dt)
	_tick_think(dt)
	_tick_body(dt)
	if float(v.get("ghost2T", 0.0)) > 0.0:
		v.ghost2T = maxf(0.0, float(v.ghost2T) - dt)
		if float(v.ghost2T) <= 0.0:
			think("t34")
	_tick_sci()
	_tick_lady(dt)
	_tick_pax(dt)
	Demon.tick(dt)
	_tick_sabotage(dt)
	_tick_room()
	_tick_pickups(dt)
	_tick_new_room(dt)
	_tick_allies(dt)
	_tick_end_attacks(dt, real)
	_jsync -= real
	if _jsync <= 0.0:
		_jsync = 2.0
		journal_counts_sync()
		ally_open_check()
	_tick_chat(dt)
	_tick_talk(dt)
	_tick_doc()
	_tick_talk_reply(dt)
	_tick_screens(dt)
	_tick_auto_window(real)
	_tick_stamina(dt, real)
	_tick_sleep(dt, real)
	_tick_slow(dt)
	_tick_pstate(dt, real)
	if String(v.faint.state) == "none":
		_tick_punch(dt)
		_tick_auto(dt)
	_tick_machines(dt)
	_tick_drone(dt)
	_tick_sky(dt)
	_tick_pet(dt)
	# Prompt 11 i 12: zwierzę z 2. przystanku, imię po biletach, umiejętności
	_tick_pet_find()
	_tick_pet_name()
	_tick_pet_skills(dt)
	_tick_pet_warn()
	_tick_pet_skills_live(dt)
	if float(v.pech.t) > 0.0:
		v.pech.t = float(v.pech.t) - dt
		if float(v.pech.t) <= 0.0:
			v.pech.t = 0.0
			v.pech.s = 0.0
			_ev("pech", {"on": false})


# =====================================================================
# Widok
# =====================================================================

## Listy autorki (SWIATY.md, v2_rules.worlds): po jednej pozycji z każdej listy, przy każdej wizycie.
## Osobny generator: wygląd świata nie zmienia losowania w grze.
func world_look(kind: String) -> Dictionary:
	var wr = _rule(["worlds"], {})
	if typeof(wr) != TYPE_DICTIONARY or wr.is_empty():
		return {}
	var g := RandomNumberGenerator.new()
	g.seed = hash([int(Game.meta.loops), int(Game.run.stats.get("stations", 0)), int(Game.run.station)])
	var pk := func(key: String) -> String:
		var arr: Array = wr.get(key, [])
		return "" if arr.is_empty() else String(arr[g.randi() % arr.size()])
	var look := {"colors": pk.call("colors"), "sky": pk.call("sky"), "sunShape": pk.call("sunShape"), "moonShape": pk.call("moonShape"),
		"land": pk.call("land"), "build": pk.call("build"), "air": pk.call("air"), "black": kind == "black", "doors": []}
	var dr: Dictionary = wr.get("doors", {})
	var cnt: Array = dr.get("count", [2, 3])
	var mats: Array = dr.get("material", ["metal"])
	for i in g.randi_range(int(cnt[0]), int(cnt[1])):
		look.doors.append({"mat": String(mats[g.randi() % mats.size()]), "orn": g.randf() < float(dr.get("ornament", 0.5)), "tone": g.randi_range(0, 4)})
	return look


func view_v2() -> Dictionary:
	var v = _v()
	if v == null:
		return {"location": "wagon", "wagon": 0, "wagons": 1, "punching": [], "sky": {"sun": {"x": 0.3, "y": 0.2, "on": false}, "moon": {"x": 0.7, "y": 0.3, "on": false}}, "faint": 0.0, "illness": "", "ill": 0.0, "dogName": pet_name(), "petName": pet_name(), "petKind": pet_kind(), "mech": false, "drone": 0.0}
	var pun := []
	# po rozebraniu maszynki kasuje się gołą ręką: bez kasownika i diody nad głową ("led": "")
	var bare := device_apart()
	for e in v.punching:
		pun.append({"pid": e.pid, "frac": clampf(float(e.t) / maxf(0.01, float(e.dur)), 0.0, 1.0), "led": "" if bare else ticket_led(ticket_kind(Ext._passenger(e.pid)))})
	var f: Dictionary = v.faint
	var fv := 0.0
	match String(f.state):
		"warning":
			fv = clampf(0.35 + 0.65 * float(f.t) / maxf(0.1, float(f.time)) - 0.5 * float(f.done) / maxf(1.0, float(f.need)), 0.15, 0.95)
		"fainted":
			fv = 1.0
	var sky: Dictionary = v.sky
	var dr := 0.0
	if float(v.drone.anim) > 0.0:
		dr = 1.0 - float(v.drone.anim) / maxf(0.1, float(_rule(["drone", "scan"], 5.0)))
	return {
		"location": String(v.location), "wagon": int(v.wagon), "wagons": wagons(), "punching": pun,
		"sky": {"sun": {"x": float(sky.sun.x), "y": float(sky.sun.y), "on": bool(sky.sun.on)}, "moon": {"x": float(sky.moon.x), "y": float(sky.moon.y), "on": bool(sky.moon.on)}},
		"faint": fv, "faintState": String(f.state),
		"illness": String(v.illness.get("id", "")), "ill": clampf(float(v.illness.get("severity", 0.0)), 0.0, 1.0),
		"dogName": pet_name(), "petName": pet_name(), "petKind": pet_kind() if Game.run.pet != null else "none", "drone": dr,
		"petFind": pet_find_state(), "petNameOpen": pet_needs_name(), "petSkills": pet_skills_open(),
		"wagonInfo": wagon_info(), "stamina": float(v.stamina), "resting": bool(v.resting),
		"auto": {"on": auto_on(), "rate": auto_rate(), "unlocked": auto_unlocked()},
		"turbo": {"on": turbo(), "unlocked": turbo_unlocked(), "mul": turbo_mul()},
		"slow": {"on": slow_active(), "ready": slow_ready(), "unlocked": slow_unlocked()},
		"cycle": int(v.cycle), "pech": float(v.pech.s), "pechRolls": int(v.pech.get("rolls", 0)), "journal": journal_unlocked(),
		"energy": int(v.get("energy", 0)),
		"scene": scene(),
		"ghost": l0_ghost_on() or ghost2_on(), "ghostClear": ghost2_on(), "radio": radio_view(),
		"roomOpen": room_open(), "workerStop": worker_stop(), "idle": float(v.idle), "pickups": pickups_here(),
		"look": v.get("look", {}),
	}


# =====================================================================
# Naukowiec na 22. przystanku i karteczka w kieszeni (pierwsza wiadomość, że wybuch jest możliwy)
# =====================================================================

const SCIENTIST_STATION := 22
const SCENE_GRAB := 3.0
const SCENE_DARK := 1.0


func _sci() -> Dictionary:
	var v = _v()
	if v == null:
		return {"stage": "none", "t": 0.0, "pid": 0}
	if not v.has("sci"):
		v.sci = {"stage": "none", "t": 0.0, "pid": 0}
	return v.sci


func _sci_text(key: String, fallback: String) -> String:
	return _say(["scientist", key], fallback)


func _sci_board() -> void:
	var s := _sci()
	if String(s.stage) != "none":
		return
	var r = Game.run
	var p: Dictionary = Game.make_passenger("uczony", false)
	p.name = String(Data.story.get("scientist", {}).get("name", "Naukowiec"))
	var look: Dictionary = p.look.duplicate()
	look.glasses = 1
	look.hat = -1
	look.beard = 0
	look.age = 2
	look.hair = 0
	p.look = look
	p.age = Rng.irange(60, 75)
	p.scientist = true
	p.ticket = true
	p.stow = null
	p.traitor = false
	p.need = null
	place(p)
	# wsiada do wagonu, w którym jest konduktor
	var w := wagon()
	if int(p.wagon) != w:
		var used := {}
		for q in r.passengers:
			if int(q.get("wagon", 0)) == w:
				used[int(q.seat)] = true
		var seat := 0
		while used.has(seat):
			seat += 1
		p.wagon = w
		p.seat = seat
	r.passengers.append(p)
	s.stage = "aboard"
	s.pid = p.id
	var text := _sci_text("board", "Na peronie, którego nie ma na mapie, wsiada starszy człowiek w okularach. Ma bilet.")
	_ev("scientist", {"stage": "aboard", "text": text, "pid": p.id})
	_log(text, "info")


func _sci_grab(_p: Dictionary) -> void:
	var s := _sci()
	s.stage = "grab"
	s.t = 0.0
	Game.run.v2.punching.clear()
	Game.run.v2.resting = false
	var text := _sci_text("line", "Tylko w tobie jest nadzieja.")
	_ev("scientist", {"stage": "grab", "text": text, "narration": _sci_text("grab", "")})
	Bus.sfx.emit("heartbeat")


func scene_active() -> bool:
	var s := _sci()
	return String(s.stage) == "grab" or String(s.stage) == "dark"


## Scena wymuszona fabułą: {} albo {kind, stage, t: 0..1, text}. Gra stoi, klikanie zablokowane.
func scene() -> Dictionary:
	var s := _sci()
	match String(s.stage):
		"grab":
			return {"kind": "scientist", "stage": "grab", "t": clampf(float(s.t) / SCENE_GRAB, 0.0, 1.0), "text": _sci_text("line", "Tylko w tobie jest nadzieja.")}
		"dark":
			return {"kind": "scientist", "stage": "dark", "t": clampf(float(s.t) / SCENE_DARK, 0.0, 1.0), "text": ""}
	return {}


## Czas sceny płynie w czasie rzeczywistym (Game.tick woła to zamiast symulacji, gdy scena trwa).
func tick_scene(real: float) -> void:
	var s := _sci()
	match String(s.stage):
		"grab":
			s.t = float(s.t) + real
			if float(s.t) >= SCENE_GRAB:
				s.stage = "dark"
				s.t = 0.0
				_ev("scientist", {"stage": "dark", "text": _sci_text("dark", "Gasną światła.")})
				Bus.sfx.emit("black")
		"dark":
			s.t = float(s.t) + real
			if float(s.t) >= SCENE_DARK:
				_sci_vanish()


func _sci_vanish() -> void:
	var r = Game.run
	var s := _sci()
	for i in range(r.passengers.size() - 1, -1, -1):
		if bool(r.passengers[i].get("scientist", false)):
			r.passengers.remove_at(i)
	s.stage = "pocket_wait"
	s.t = 0.0
	var text := _sci_text("gone", "Światła wracają po sekundzie. Naukowca nie ma.")
	_ev("scientist", {"stage": "gone", "text": text})
	_log(text, "bad")


## Po zniknięciu naukowca: gdy wszystkie bilety są skasowane, gracz chowa kasownik i znajduje karteczkę.
func _tick_sci() -> void:
	var s := _sci()
	if String(s.stage) != "pocket_wait" or not can_act() or not punching().is_empty():
		return
	for p in Game.run.passengers:
		if p.get("ticket", false):
			return
	s.stage = "done"
	_ensure_meta()
	var first := not explosion_known()
	Game.meta.v2.found["scientist"] = true
	# kartka: „Potrzebujesz kogoś, kto umie budować” — od teraz są sojusznicy (jeśli jeszcze ich nie było)
	ally_open_check()
	var n := _note_def("scientist")
	# Prompt 22: sama kartka, bez tytułu i bez okienka z narracją
	_ev("note", {"id": "scientist", "title": "", "front": n.front, "back": n.back, "first": first, "pocket": ""})
	Bus.sfx.emit("good")
	if first:
		_ev("self_say", {"text": _end_say("scrapSelf", "")})


## Bilety nie przybywają, dopóki gracz nie znajdzie karteczki (żeby dało się skasować wszystkie).
func tickets_paused() -> bool:
	var st := String(_sci().stage)
	return st == "grab" or st == "dark" or st == "pocket_wait"


func _note_def(id: String) -> Dictionary:
	var src = Data.story.get(id, {}).get("note", {}) if typeof(Data.story.get(id)) == TYPE_DICTIONARY else {}
	return {
		"id": id,
		"title": String(src.get("title", "Karteczka")),
		"front": String(src.get("front", "Ujemna energia trzyma tunel otwarty. Odwróć jej znak, a tunel się zamknie. Potrzebujesz metalu, sprężyn, części, złota i rzeczy, których nie da się wytłumaczyć. Potrzebujesz kogoś, kto umie budować, i kogoś, kto umie liczyć.")),
		"back": String(src.get("back", "Szukaj więcej notek.")),
	}


func explosion_known() -> bool:
	_ensure_meta()
	return bool(Game.meta.v2.found.get("scientist", false))


## Karteczki z instrukcjami (naukowiec i kolejne notki), trwałe: [{id, title, front, back}].
## Kartki poprzedniego konduktora (kartka1, kartka2) zwraca notes().
func found_notes() -> Array:
	_ensure_meta()
	var out := []
	for id in Game.meta.v2.found.keys():
		if String(id).begins_with("kartka") or String(id).begins_with("kn"):
			continue
		out.append(_note_def(String(id)))
	return out


## Flagi fabularne dla bramek fragmentów (gate.needFlag).
func flag(name: String) -> bool:
	match name:
		"explosion":
			return explosion_known()
	# Prompt 15: kartki odblokowane scenami z demonem (scene2, scene5…)
	if name.begins_with("scene"):
		return Demon.seen("s" + name.substr(5))
	return false


## Ładunku nie buduje się w Warsztacie: składają go naukowcy-sojusznicy z oddanych części (odpowiedź autorki).
func part_visible(id: String) -> bool:
	if id == "klucz":
		return false
	# Prompt 31: część, którą odblokowuje węzeł drzewka jeszcze niewidoczny (jego etap jeszcze nie był, np. więzienie), też jest niewidoczna
	var def := Data.find_by_id(Data.train_parts, id)
	if def.has("needsMeta") and not Prog.stage_ok(Prog.node(String(def.needsMeta))):
		return false
	return true


# =====================================================================
# Zakończenie (odpowiedź autorki): przy ok. 75% ulepszeń skrawek o maszynie. Gracz daje go naukowcowi,
# który jest jego sojusznikiem; naukowcy w drodze do pracy mówią, co teraz zebrać, i tak w kółko, aż
# wszystko jest. Części trzeba wytworzyć, znaleźć albo wyhandlować; maszyny pomocnicze opisują naukowcy.
# Pod koniec coraz więcej ataków. Postęp jest w meta (zostaje po śmierci), sojuszników wybiera się od nowa.
# =====================================================================

func end_rule(key: String, def = null):
	return _rule(["ending", key], def)


func _end_say(key: String, fb: String) -> String:
	return _say(["endMachine", key], fb)


## Część kupionych poziomów drzewka (0..1), bez ukrytych węzłów.
func tree_frac() -> float:
	var total := 0
	for u in Data.meta_upgrades:
		if bool(u.get("hidden", false)) or Prog.late(u) or not Prog.sci_ok(u):
			continue
		total += int(u.get("max", 1))
	return float(Demon.tree_levels()) / float(maxi(1, total))


func end_note_due() -> bool:
	return not explosion_known() and String(_sci().stage) == "none" and life_ok("ending") and tree_frac() >= float(end_rule("notePct", 0.75))


func _endg() -> Dictionary:
	_ensure_meta()
	var m: Dictionary = Game.meta.v2
	if typeof(m.get("endg")) != TYPE_DICTIONARY:
		m.endg = {"given": false, "step": 0, "said": -1, "done": false, "learned": {}}
	if typeof(m.endg.get("learned")) != TYPE_DICTIONARY:
		m.endg.learned = {}
	# przegląd końca gry (20 grudnia): części oddane naukowcom do bieżącego kroku zostają po śmierci konduktora
	if typeof(m.endg.get("got")) != TYPE_DICTIONARY:
		m.endg.got = {}
	return m.endg


## Czego jeszcze brakuje do kroku (to, co już oddane naukowcom, się nie liczy).
func end_left(s: Dictionary) -> Dictionary:
	var got: Dictionary = _endg().got
	var out := {}
	for k in s.get("need", {}).keys():
		var n := int(s.need[k]) - int(got.get(k, 0))
		if n > 0:
			out[k] = n
	return out


## Co konduktor może oddać teraz: część albo całość tego, czego brakuje.
func end_give_now(s: Dictionary) -> Dictionary:
	var out := {}
	var left := end_left(s)
	for k in left.keys():
		var n := mini(int(left[k]), int(floor(_have_n(String(k)))))
		if n > 0:
			out[k] = n
	return out


## Koniec gry trwa od znalezienia skrawka.
func end_active() -> bool:
	return explosion_known()


func end_steps() -> Array:
	return end_rule("steps", [])


## Krok, nad którym pracują naukowcy: {} przed oddaniem skrawka i po złożeniu Ładunku.
func end_step() -> Dictionary:
	var e := _endg()
	var st := end_steps()
	if not bool(e.given) or bool(e.done) or int(e.step) >= st.size():
		return {}
	return st[int(e.step)]


func end_learned(id: String) -> bool:
	return bool(_endg().learned.get(id, false))


## Ładunek złożony: przy stole demona można go pokazać.
func charge_ready() -> bool:
	return bool(_endg().done)


## Autorka (25 grudnia, karteczka naukowca: „Odpalić tylko na Bone Station.”): Ładunek pokazuje się demonowi tylko
## przy stole na tym przystanku (v2_rules.ending.fireStop, numer na rozkładzie), w obu kierunkach jazdy.
func fire_stop_here() -> bool:
	var r = Game.run
	return r != null and Data.stop_no(int(r.station)) == int(end_rule("fireStop", 5))


func is_scientist(p: Dictionary) -> bool:
	return not p.is_empty() and (end_rule("scientists", []) as Array).has(String(p.get("job", "")))


func _end_items_text(need: Dictionary) -> String:
	var parts := []
	for k in need.keys():
		parts.append("%s ×%d" % [item_name(String(k)), int(need[k])])
	return ", ".join(parts)


func end_can_give() -> bool:
	var s := end_step()
	if s.is_empty() or int(_endg().said) < int(_endg().step):
		return false
	if s.has("build"):
		return machine_built(String(s.build))
	return not end_give_now(s).is_empty()


## Pomysł autorki (kolejka, pkt 13): umiejętność „bez maszynki” (węzeł drzewka widoczny dopiero po skrawku
## o wybuchu, nie liczy się do 75%). Konduktor kasuje bez maszynki, więc może ją rozebrać z inżynierem
## i naukowcem; losuje się, które części jeszcze działają (każda z szansą, co najmniej jedna), i trafiają
## do ekwipunku na kroki Ładunku. Raz na życie: po przebudzeniu konduktor znów ma maszynkę.
func bare_hands() -> bool:
	return Game.run != null and Game.mu(String(end_rule("apartSkill", "k_bare"))) >= 1


func device_apart() -> bool:
	var v = _v()
	return v != null and bool(v.get("deviceApart", false))


func device_can_apart() -> bool:
	if not bare_hands() or device_apart() or not explosion_known() or not ally_job("inzynier"):
		return false
	for a in allies():
		if is_scientist(_passenger(int(a.pid))):
			return true
	return false


## Rozbiera maszynkę: [{id, n}] części, które działają ([] gdy nie można).
func device_take_apart() -> Array:
	if not device_can_apart():
		return []
	var parts: Array = end_rule("apartParts", [])
	var ch := float(end_rule("apartChance", 0.5))
	var got := []
	for id in parts:
		if Rng.chance(ch):
			got.append(String(id))
	if got.is_empty() and not parts.is_empty():
		got.append(String(Rng.pick(parts)))
	var out := []
	for id in got:
		_give(id, 1)
		out.append({"id": id, "n": 1})
	_v().deviceApart = true
	_ev("device_apart", {"parts": got})
	return out


## Do dziennika: {title, rows: [{name, n, have}]} albo {} (nic do zbierania albo krok jeszcze niepowiedziany).
func end_journal() -> Dictionary:
	var s := end_step()
	if s.is_empty() or int(_endg().said) < int(_endg().step):
		return {}
	var rows := []
	if s.has("build"):
		var b := String(s.build)
		rows.append({"name": machine_name(b), "n": 1, "have": 1 if machine_built(b) else 0})
	for k in s.get("need", {}).keys():
		rows.append({"name": item_name(String(k)), "n": int(s.need[k]), "have": int(floor(_have_n(String(k))))})
	return {"title": _end_say("need", "Do zebrania"), "rows": rows}


func _end_learn(s: Dictionary) -> void:
	var e := _endg()
	for id in s.get("learn", []):
		e.learned[String(id)] = true
		if not machine_def(String(id)).is_empty():
			if typeof(Game.meta.v2.get("mKnown")) != TYPE_DICTIONARY:
				Game.meta.v2.mKnown = {}
			Game.meta.v2.mKnown[String(id)] = true


func _end_step_text(s: Dictionary, key: String) -> String:
	var t = Data.story.get("endMachine", {}).get("steps", {}).get(String(s.get("id", "")), {})
	return String(t.get(key, "")) if typeof(t) == TYPE_DICTIONARY else ""


## Naukowiec-sojusznik po haśle: co mówi o maszynie (raz na krok mówi, co teraz zebrać). "" gdy nic.
func _end_talk_text(p: Dictionary) -> String:
	if not end_active() or not is_scientist(p) or charge_ready():
		return ""
	var e := _endg()
	var s := end_step()
	if s.is_empty():
		return ""
	if int(e.said) < int(e.step) and end_step_wait() <= 0:
		_end_learn(s)
		e.said = int(e.step)
		_ev("end_step", {"step": String(s.id)})
		return _end_step_text(s, "say")
	if end_can_give():
		return ""
	if s.has("build"):
		return _end_step_text(s, "say")
	return _end_say("still", "Wciąż potrzebuję: {items}.").replace("{items}", _end_items_text(end_left(s)))


## Przyciski przy naukowcu-sojuszniku (po haśle w tym przejeździe): pokaż skrawek albo oddaj zebrane.
func _end_options(p: Dictionary) -> Array:
	if not end_active() or not is_scientist(p) or charge_ready():
		return []
	var e := _endg()
	if not bool(e.given):
		return [{"id": "end_scrap", "label": _end_say("scrapBtn", "Pokaż skrawek"), "ok": true}]
	if not end_can_give():
		return []
	var s := end_step()
	var label := _end_say("built", "Gotowe") if s.has("build") else _end_say("give", "Daj: {items}").replace("{items}", _end_items_text(end_give_now(s)))
	return [{"id": "end_give", "label": label, "ok": true}]


func _end_choose(p: Dictionary, opt: String) -> Dictionary:
	var e := _endg()
	match opt:
		"end_scrap":
			if bool(e.given) or not is_scientist(p):
				return {"text": "", "close": true}
			e.given = true
			# odpowiedź autorki: teraz duch starszego konduktora pojawia się drugi raz, wyraźniejszy
			if String(Game.meta.v2.get("ghost2", "")) == "":
				Game.meta.v2.ghost2 = "due"
			_ev("end_scrap", {"pid": int(p.id)})
			return {"text": _end_say("scrapSay", ""), "close": false}
		"end_give":
			if not end_can_give():
				return {"text": "", "close": true}
			var s := end_step()
			if not s.has("build"):
				var now := end_give_now(s)
				Ext._pay(now)
				for k in now.keys():
					e.got[k] = int(e.got.get(k, 0)) + int(now[k])
				if not end_left(s).is_empty():
					_ev("end_give", {"step": String(s.id), "done": false, "part": true})
					Bus.sfx.emit("build")
					return {"text": _end_say("still", "Wciąż potrzebuję: {items}.").replace("{items}", _end_items_text(end_left(s))), "close": false}
			e.got = {}
			e.step = int(e.step) + 1
			e.stepAtS = int(Game.meta.get("stats", {}).get("stations", 0))
			var text := _end_step_text(s, "theory")
			if int(e.step) >= end_steps().size():
				e.done = true
				text = _end_say("done", "Ładunek jest gotowy.")
			_ev("end_give", {"step": String(s.id), "done": bool(e.done)})
			Bus.sfx.emit("build")
			return {"text": text, "close": false}
	return {"text": "", "close": true}


## Naukowiec-sojusznik w drodze do pracy podchodzi sam, gdy ma coś do powiedzenia o maszynie (raz na przejazd).
func _end_wants(p: Dictionary) -> bool:
	if not end_active() or charge_ready() or not is_scientist(p) or not bool(p.get("toWork", true)):
		return false
	if int(p.get("endRide", -999)) == int(p.get("boardS", -1)):
		return false
	var e := _endg()
	return not bool(e.given) or (int(e.said) < int(e.step) and end_step_wait() <= 0) or end_can_give()


## Odpowiedź autorki: 11. część podzielona bardziej (między krokami jest miejsce na rozmowę z demonem).
## Ile przystanków zostało, zanim naukowiec powie, co zbierać w następnym kroku (ending.stepGap od oddania części).
func end_step_wait() -> int:
	var e := _endg()
	if not e.has("stepAtS"):
		return 0
	var done := int(Game.meta.get("stats", {}).get("stations", 0)) - int(e.stepAtS)
	return maxi(0, int(end_rule("stepGap", 25)) - done)


## Pod koniec coraz więcej ataków: mnożnik częstości (zdrajcy, kłamcy, bóle głowy, zadrapania).
func end_attack_mul() -> float:
	if not end_active():
		return 1.0
	return 1.0 + float(end_rule("attackGrow", 0.15)) * float(int(_endg().step) + 1)


## Nagły ból głowy albo zadrapanie: gracz już na tyle silny, że może to przejść.
func _tick_end_attacks(dt: float, real: float) -> void:
	var r = Game.run
	if not end_active() or not (r.phase == "travel" or r.phase == "stop") or scene_active():
		return
	var v: Dictionary = r.v2
	if String(v.faint.state) != "none":
		return
	if not v.has("endAtkT"):
		v.endAtkT = _rand_range(end_rule("attackEvery", [50, 110])) / end_attack_mul()
	v.endAtkT = float(v.endAtkT) - real
	if float(v.endAtkT) > 0.0:
		return
	v.endAtkT = _rand_range(end_rule("attackEvery", [50, 110])) / end_attack_mul()
	end_attack("headache" if Rng.chance(0.5) else "scratch")


func end_attack(kind: String) -> void:
	var v: Dictionary = Game.run.v2
	var ps := _ps()
	if kind == "headache":
		var H: Dictionary = end_rule("headache", {})
		ps.blurDur = _rand_range(H.get("time", [5.0, 8.0]))
		ps.blur = float(ps.blurDur)
		ps.blurBig = true
		v.stamina = maxf(0.0, float(v.stamina) - float(H.get("stamina", 10.0)))
		info_unlock("headache")
	else:
		var S: Dictionary = end_rule("scratch", {})
		ps.scratch = float(S.get("time", 1.6))
		if Rng.chance(float(_rule(["wounds", "endKeep"], 0.35))):
			scratch_add()
		v.stamina = maxf(0.0, float(v.stamina) - float(S.get("stamina", 6.0)))
		info_unlock("scratch")
	_ev("pstate", {"kind": kind, "on": true})



# =====================================================================
# Pokój konduktora i dłuższy postój (Prompt 4; pasażerowie wysiadają do pracy, pracowników pociągu poza konduktorem nie ma)
# =====================================================================

## Co 10 przejechanych przystanków (licznik 11, 21, 31…). Gdy ten licznik wypada na czarnym przystanku albo
## przy stole demona, dłuższy postój jest na najbliższym zwykłym przystanku (`run.v2.longAt`), żeby był w każdym życiu.
const WORKER_FIRST := 11
const WORKER_EVERY := 10
const WORKER_MULT := 3.0


func is_worker_station(n: int) -> bool:
	return n >= WORKER_FIRST and (n - WORKER_FIRST) % WORKER_EVERY == 0


## Przyjazd (Game.arrive, przed enter_stop): na którym przystanku jest dłuższy postój.
func long_stop_arrive(kind: String) -> void:
	var v = _v()
	if v == null:
		return
	var n := int(Game.run.station)
	if kind == "safe":
		if is_worker_station(n) or bool(v.get("longOwed", false)):
			v.longAt = n
			v.longOwed = false
	elif is_worker_station(n):
		v.longOwed = true


## Dłuższy postój na przystanku n (licznik): co 10 przystanków albo przeniesiony z czarnego przystanku i od demona.
func long_stop_at(n: int) -> bool:
	var v = _v()
	return is_worker_station(n) or (v != null and int(v.get("longAt", -1)) == n)


func worker_stop() -> bool:
	var r = Game.run
	return r != null and r.phase == "stop" and long_stop_at(int(r.station))


## Autorka (24 grudnia): chwila ciszy na dłuższym postoju. W pokoju „Popatrz przez okno”: gra stoi kilka
## sekund (`v2_rules.quiet.sec`), nic nie trzeba robić. Raz na postój. Animacja przyjdzie z grafiką (`GRAFIKA.md`, 32a).
func quiet_ok() -> bool:
	return worker_stop() and can_act() and int(Game.run.v2.get("quietAt", -1)) != int(Game.run.station)


func quiet_use() -> float:
	if not quiet_ok():
		return 0.0
	Game.run.v2.quietAt = int(Game.run.station)
	_ev("quiet", {})
	return float(_rule(["quiet", "sec"], 15.0))


## Pokój jest otwarty na dłuższym postoju i na samym starcie gry (do pierwszego przyjazdu).
func room_open() -> bool:
	var r = Game.run
	if r == null:
		return false
	return worker_stop() or bool(r.get("turn", false)) or bool(r.get("wake", false))


func _tick_room() -> void:
	var v: Dictionary = Game.run.v2
	if String(v.location) == "pokoj" and not room_open() and String(v.faint.state) == "none" and not scene_active():
		v.location = "wagon"
	if String(v.location) != "pokoj" and bool(v.get("monitorOn", false)):
		monitor_open(false)
		v.resting = false
		_ev("location", {"location": "wagon", "wagon": int(v.wagon), "text": "Pociąg rusza dalej. Zamykasz pokój i wracasz do wagonu."})
		_log("Pociąg rusza dalej. Zamykasz pokój i wracasz do wagonu.", "info")
		Bus.sfx.emit("door")


# ---------------------------------------------------------------- kartki do znalezienia

func _cnotes() -> Array:
	var c = Data.story.get("conductorNotes")
	return c if typeof(c) == TYPE_ARRAY else []


func _cnote(id: String, where: String) -> Dictionary:
	for d in _cnotes():
		if String(d.id) == id:
			var f = d.get("found", {})
			var found := ""
			if typeof(f) == TYPE_DICTIONARY:
				found = String(f.get(where, f.get("wagon", "")))
			elif typeof(f) == TYPE_STRING:
				found = f
			if found == "":
				found = String(Data.story.get("journal", {}).get("found", {}).get(where, "Znajdujesz kartkę."))
			return {"id": id, "title": String(d.get("title", "Kartka")), "text": String(d.get("text", "")), "found": found}
	return {}


## Następna nieznaleziona kartka (z bramką needFlag), albo "".
func _next_cnote() -> String:
	_ensure_meta()
	for d in _cnotes():
		if bool(Game.meta.v2.found.get(String(d.id), false)):
			continue
		var nf := String(d.get("needFlag", ""))
		if nf != "" and not flag(nf):
			continue
		# kartka dopiero od którejś gry (np. od drugiej: needLoops 1)
		if int(Game.meta.get("loops", 0)) < int(d.get("needLoops", 0)):
			continue
		# kartki o wybuchu i tunelu rozłożone na kroki Ładunku (needStep = ile kroków oddanych),
		# żeby nie wpadały naraz i nie wyprzedzały myśli konduktora przy kolejnych krokach
		if d.has("needStep") and not (bool(_endg().done) or int(_endg().step) >= int(d.needStep)):
			continue
		var blocked := false
		for tp in d.get("needTopics", []):
			if not Game.known(String(tp)):
				blocked = true
		if blocked:
			continue
		return String(d.id)
	return ""


func notes_left() -> bool:
	return _next_cnote() != ""


## Przegląd początku gry (19 grudnia): po dzienniku cztery kartki wpadały w 2–3 minuty, więc między
## znalezionymi kartkami jest odstęp (v2_rules.notesGap, sekundy jazdy w tym życiu).
func note_gap_ok() -> bool:
	var v = _v()
	if v == null or not v.has("noteAt"):
		return true
	return float(Game.run.time) - float(v.noteAt) >= float(_rule(["notesGap"], 150.0))


## Kartki do znalezienia w bieżącym miejscu (do rysowania): [{id, where, u, v, kind, tut}]; banknot ma też bn (wygląd).
func pickups_here() -> Array:
	var v = _v()
	if v == null or not v.has("pickups"):
		return []
	var loc := location()
	var out := []
	for p in v.pickups:
		var w := String(p.where)
		if (loc == "pokoj" and w == "room") or (loc == "nowe" and w == "nowe") or (loc == "wagon" and (w == "wagon" or w == "stop") and int(p.get("wagon", 0)) == wagon()):
			var e := {"id": p.id, "where": w, "u": float(p.get("u", 0.5)), "v": float(p.get("v", 0.5)), "kind": String(p.get("kind", "note")), "tut": bool(p.get("tut", false))}
			if e.kind == "banknote":
				e.bn = (p.bn as Dictionary).duplicate(true) if typeof(p.get("bn")) == TYPE_DICTIONARY else {}
			elif e.kind == "thing" or e.kind == "photo":
				e.item = String(p.get("item", ""))
				e.curio = String(p.get("curio", ""))
				e.spot = int(p.get("spot", 0))
			out.append(e)
	return out


# ---------- nowe pomieszczenie (autorka, 30 grudnia; liczby: v2_rules.newRoom) ----------

func new_room_open() -> bool:
	return Game.run != null and not life0() and life_ok("newRoom")


func new_room_visits() -> int:
	return int(Game.meta.get("v2", {}).get("newRoom", 0)) if Game.meta != null else 0


## Za drugim wejściem na środku stoi bilard (zostaje też po śmierci).
func new_room_pool() -> bool:
	return new_room_visits() >= int(_rule(["newRoom", "poolAt"], 2))


func _tick_new_room(dt: float) -> void:
	var v: Dictionary = Game.run.v2
	if not new_room_open() or not new_room_pool() or not (Game.run.phase == "travel" or Game.run.phase == "stop"):
		return
	if not v.has("newT"):
		v.newT = _rand_range(_rule(["newRoom", "every"], [180, 360]))
	v.newT = float(v.newT) - dt
	if float(v.newT) <= 0.0:
		v.erase("newT")
		new_room_spawn()


## Coś nagle się pojawia, najwyżej newRoom.max rzeczy naraz: czasem część ciała, poza tym raz coś całkiem losowego
## (także to, czego konduktor ma dużo; autorka, 31 grudnia), raz coś, czego ma mało. Dwie takie same losowe nie leżą naraz.
func new_room_spawn() -> String:
	var v: Dictionary = Game.run.v2
	var lying := {}
	var spots := [0, 1, 2, 3, 4]
	var n := 0
	for p in v.pickups:
		if String(p.where) == "nowe":
			n += 1
			lying[String(p.get("item", ""))] = int(lying.get(String(p.get("item", "")), 0)) + 1
			spots.erase(int(p.spot))
	if n >= int(_rule(["newRoom", "max"], 3)) or spots.is_empty():
		return ""
	var item := ""
	var keys := ["things", "random"]
	if Rng.chance(float(_rule(["newRoom", "bodyChance"], 0.2))):
		keys = ["body", "things", "random"]
	elif Rng.chance(float(_rule(["newRoom", "randomChance"], 0.5))):
		keys = ["random"]
	for key in keys:
		if key == "random":
			var any: Array = _rule(["newRoom", "random"], []).filter(func(k): return not lying.has(String(k)))
			if not any.is_empty():
				item = String(Rng.pick(any))
			break
		var lim: Dictionary = _rule(["newRoom", key], {})
		var ids := lim.keys().filter(func(k): return _have_n(k) + float(lying.get(k, 0)) < float(lim[k]) and (k != "film" or _have_n("aparat") >= 1.0))
		if not ids.is_empty():
			item = String(Rng.pick(ids))
			break
	if item != "":
		v.pickups.append({"id": Game.next_uid(), "where": "nowe", "kind": "thing", "item": item, "spot": int(Rng.pick(spots))})
		_ev("new_room", {"item": item})
	return item


## Więzienie ze zdrajcami (autorka, 1 stycznia: „żeby pójść tam i może porozmawiać”): za nowym pomieszczeniem,
## gdy jest zbudowane w Warsztacie albo ktoś w nim siedzi.
func cell_open() -> bool:
	return new_room_open() and (Ext.prison_cap() > 0 or not (Game.run.x.get("prison", []) as Array).is_empty())


## Zapiski (pomysł autorki): gracz kładzie na bilardzie kartkę z tym, czego potrzebuje. Nic tego nie podpowiada.
## run.v2.wish = {text, item, at}; item pusty, gdy na kartce nie ma niczego, co może się tu pojawić.
func wish() -> Dictionary:
	var v = _v()
	var w = v.get("wish", {}) if v != null else {}
	return w if typeof(w) == TYPE_DICTIONARY else {}


func wish_ok() -> bool:
	return can_act() and location() == "nowe" and new_room_pool() and (not wish().is_empty() or _have_n("kartki") >= 1.0)


func wish_write(text: String) -> bool:
	text = text.strip_edges()
	if not wish_ok() or text == "":
		return false
	if wish().is_empty():
		_take_n("kartki", 1)
	_v().wish = {"text": text, "item": wish_item(text), "at": int(Game.run.stats.stations)}
	_ev("wish", {"item": String(wish().item)})
	return true


static func _plain(t: String) -> String:
	t = t.to_lower()
	for q in [["ą", "a"], ["ć", "c"], ["ę", "e"], ["ł", "l"], ["ń", "n"], ["ó", "o"], ["ś", "s"], ["ź", "z"], ["ż", "z"]]:
		t = t.replace(q[0], q[1])
	return t


## Pierwsza rzecz z kartki, która może się tu pojawić (te same listy, co przy nagłych rzeczach: bez części Ładunku).
## Słowa bez polskich znaków i w każdym przypadku („igły”, „bandaża”, „reke”).
func wish_item(text: String) -> String:
	var nr: Dictionary = _rule(["newRoom"], {})
	var ids := {}
	for k in (nr.get("things", {}) as Dictionary).keys() + (nr.get("body", {}) as Dictionary).keys() + (nr.get("random", []) as Array):
		if String(k) != "film" or _have_n("aparat") >= 1.0:
			ids[String(k)] = true
	for word in _plain(text).replace(",", " ").replace(".", " ").replace("\n", " ").split(" ", false):
		var best := ""
		var score := 0
		for id in ids.keys():
			var parts := _plain(item_name(id)).split(" ", false)
			for part in parts:
				if part.length() < 3:
					continue
				var stem := part.left(maxi(3, part.length() - (1 if part.length() <= 4 else 2)))
				# dłuższy wspólny początek wygrywa, przy remisie krótsza nazwa („Owoce” przed „Suszone owoce”)
				var s := stem.length() * 10 - parts.size()
				if word.begins_with(stem) and s > score:
					score = s
					best = id
		if best != "":
			return best
	return ""


## Następne przyjście: w miejscu kartki leży to, co było na niej zapisane.
func _wish_come() -> void:
	var w := wish()
	if w.is_empty() or String(w.get("item", "")) == "" or int(Game.run.stats.stations) <= int(w.at):
		return
	var spot := _new_room_spot(4)
	if spot < 0:
		return
	_v().pickups.append({"id": Game.next_uid(), "where": "nowe", "kind": "thing", "item": String(w.item), "spot": spot})
	_v().erase("wish")
	Game.meta.v2.wishes = int(Game.meta.v2.get("wishes", 0)) + 1
	_ev("wish_come", {"item": String(w.item)})


## Wolne miejsce w nowym pomieszczeniu: najpierw to podane (4 = na bilardzie), potem losowe; -1 = brak.
func _new_room_spot(first: int) -> int:
	var spots := [0, 1, 2, 3, 4]
	for p in _v().pickups:
		if String(p.where) == "nowe":
			spots.erase(int(p.spot))
	if spots.has(first):
		return first
	return int(Rng.pick(spots)) if not spots.is_empty() else -1


## Dwa zdjęcia pokoju (autorka, 1 stycznia): ta sama chwila, sekunda różnicy. Pierwsze leży tu po kilku spełnionych
## kartkach albo wejściach, drugie dopiero później. Zostają w Kolekcji (ciekawostki z miejscem „nowe”).
func _room_photo_come() -> void:
	var ph: Dictionary = _rule(["newRoom", "photos"], {})
	var got := curios_found()
	var id := ""
	if not got.has("c_p1"):
		if int(Game.meta.v2.get("wishes", 0)) >= int(ph.get("wishes", 2)) or new_room_visits() >= int(ph.get("visits", 12)):
			id = "c_p1"
	elif not got.has("c_p2") and int(Game.meta.stats.stations) >= int(Game.meta.v2.get("photoAt", 0)) + int(ph.get("gap", 8)):
		id = "c_p2"
	if id == "" or _curio_def(id).is_empty() or _v().pickups.any(func(p): return String(p.get("curio", "")) == id):
		return
	var spot := _new_room_spot(1)
	if spot >= 0:
		_v().pickups.append({"id": Game.next_uid(), "where": "nowe", "kind": "photo", "curio": id, "spot": spot})


func _tick_pickups(dt: float) -> void:
	var r = Game.run
	var v: Dictionary = r.v2
	for i in range(v.pickups.size() - 1, -1, -1):
		var p: Dictionary = v.pickups[i]
		if p.has("ttl"):
			p.ttl = float(p.ttl) - dt
			if float(p.ttl) <= 0.0:
				v.pickups.remove_at(i)
	if not (r.phase == "travel" or r.phase == "stop"):
		return
	v.pickT = float(v.pickT) - dt
	if float(v.pickT) > 0.0:
		return
	v.pickT = 70.0 + Rng.next() * 70.0
	var notes_n := 0
	for q in v.pickups:
		if String(q.get("kind", "note")) == "note":
			notes_n += 1
	# Prompt 16: kartki to wyrwane strony dziennika, leżą dopiero, gdy gracz ma dziennik
	if notes_n >= 2 or not notes_left() or not journal_unlocked() or not note_gap_ok():
		return
	var opts := ["wagon"]
	if r.phase == "stop":
		opts.append("stop")
	if room_open():
		opts.append("room")
	var where: String = Rng.pick(opts)
	spawn_pickup(where)


## Kładzie kartkę do znalezienia: wagon (podłoga bieżącego wagonu), stop (przy drzwiach, znika po odjeździe), room (na stole).
func spawn_pickup(where: String) -> int:
	var v = _v()
	if v == null:
		return 0
	var id := Game.next_uid()
	var p := {"id": id, "where": where, "u": 0.15 + Rng.next() * 0.7, "v": 0.2 + Rng.next() * 0.6, "wagon": wagon()}
	if where == "wagon":
		p.ttl = 60.0
	if where == "stop":
		p.u = 0.06 if Rng.chance(0.5) else 0.94
	v.pickups.append(p)
	_ev("pickup", {"id": id, "where": where})
	return id


## Klik w kartkę w wagonie, na przystanku albo w pokoju.
func collect_pickup(id) -> bool:
	var v = _v()
	if v == null or not can_act():
		return false
	for i in v.pickups.size():
		var p: Dictionary = v.pickups[i]
		if int(p.id) != int(id):
			continue
		if String(p.get("kind", "note")) != "journal" and collect_blocked():
			blocked_note()
			return false
		# nowe pomieszczenie: gdy w ekwipunku nie ma miejsca, rzecz zostaje na podłodze
		if String(p.get("kind", "")) == "thing" and not Data.items.has(String(p.item)) and not Ext.has_slot_for(String(p.item)):
			return false
		v.pickups.remove_at(i)
		# Prompt 22: kartka 1 pod łóżkiem (mini samouczek)
		if String(p.get("note", "")) != "":
			v.tutorial = false
			find_note(String(p.note))
			return true
		if String(p.get("kind", "note")) == "journal":
			return _collect_journal()
		if String(p.get("kind", "note")) == "flower":
			return _collect_flower(float(p.u), float(p.v))
		if String(p.get("kind", "note")) == "banknote":
			return _collect_banknote(p)
		if String(p.get("kind", "note")) == "photo":
			Game.meta.v2.photoAt = int(Game.meta.stats.stations)
			_curio_get(_curio_def(String(p.curio)))
			return true
		if String(p.get("kind", "note")) == "thing":
			_give(String(p.item), 1)
			_ev("new_room_take", {"item": String(p.item)})
			Bus.sfx.emit("card")
			return true
		return _collect_note(String(p.where))
	return false


## Kartka złapana przez otwarte okno (Ext.click_flyer dla kind == "note").
func collect_window_note() -> bool:
	return _collect_note("window")


func _collect_note(where: String) -> bool:
	_ensure_meta()
	var nid := _next_cnote()
	if nid == "":
		_log("To tylko stary, skasowany bilet. Ktoś go tu zgubił dawno temu.", "info")
		return false
	Game.meta.v2.found[nid] = true
	_v().noteAt = float(Game.run.time)
	var d := _cnote(nid, where)
	# Prompt 22: sama kartka, bez opisu, tytułu i podpisu
	_ev("note", {"id": nid, "title": "", "front": d.text, "back": "", "found": "", "pocket": "", "again": false, "where": where})
	Bus.sfx.emit("card")
	# Tematy o świecie (nauka, tunel) znasz, gdy masz wszystkie ich kartki
	var tp := ""
	for c in _cnotes():
		if String(c.id) == nid:
			tp = String(c.get("topic", ""))
	if tp != "":
		var all_found := true
		for c in _cnotes():
			if String(c.get("topic", "")) == tp and not bool(Game.meta.v2.found.get(String(c.id), false)):
				all_found = false
		if all_found:
			Demon.learn(tp)
	Demon.on_notebook()
	return true


## Czy za otwartym oknem może przelecieć kartka (Ext przy losowaniu ptaków i liści).
func window_note_chance() -> float:
	return 0.12 if notes_left() and journal_unlocked() and note_gap_ok() else 0.0



# =====================================================================
# Prompt 5: bilety jako energia życiowa, rozmowy (wykrzyknik), pomoc pasażerom, okno autoklikera
# =====================================================================

## Tekst z fabuły (lista albo napis) z zapasowym.
func say_line(path: Array, fallback: String) -> String:
	return _say(path, fallback)


## Energia życiowa: każdy pasażer daje 1 sekundę swojego życia (bilet tam i z powrotem).
func energy() -> int:
	var v = _v()
	return int(v.get("energy", 0)) if v != null else 0


## Ile sekund mieści pasek energii (autorka: 100 s, potem demon je zabiera).
func energy_full() -> int:
	return int(_rule(["energyFull"], 100))


func add_energy(n: int) -> void:
	var v = _v()
	if v == null:
		return
	v.energy = int(v.get("energy", 0)) + n
	# Prompt 9: demon leczy się sekundami, które zbiera gracz
	Demon.on_energy(n)
	# autorka: pasek do 100 s; przy 100 s demon zabiera te sekundy i pasek liczy od 0
	var full := energy_full()
	while full > 0 and int(v.energy) >= full:
		v.energy = int(v.energy) - full
		_ev("energy_full", {})


## Echa z zebranej energii przy śmierci: 1 Echo za każde 25 sekund.
func energy_echoes() -> int:
	return int(energy() / 25)


# ---------------------------------------------------------------- rozmowy

func _tick_chat(dt: float) -> void:
	var r = Game.run
	var v: Dictionary = r.v2
	if float(v.get("glare", 0.0)) > 0.0:
		v.glare = maxf(0.0, float(v.glare) - dt)
	for p in r.passengers:
		if bool(p.get("chat", false)):
			p.chatT = float(p.get("chatT", 50.0)) - dt
			if float(p.chatT) <= 0.0:
				p.chat = false
				if bool(p.get("allyLeave", false)):
					_ally_resign(p)
					continue
				if bool(p.get("impFirst", false)):
					_impost_betray(p)
					return
				_tr_neglect_chat(p)
	if not (r.phase == "travel" or r.phase == "stop") or life0():
		return
	v.chatT = float(v.get("chatT", 20.0)) - dt
	if float(v.chatT) > 0.0:
		return
	var every: Array = pax_rule("chatEvery", [45, 90])
	v.chatT = float(every[0]) + Rng.next() * (float(every[1]) - float(every[0]))
	var free := []
	var open_n := 0
	for p in r.passengers:
		if bool(p.get("chat", false)):
			if not bool(p.get("bear", false)) and not bool(p.get("lady", false)):
				open_n += 1
		elif p.need == null and not p.get("ticket", false) and p.get("stow") == null and int(p.get("drunk", 0)) == 0 and int(p.get("fight", 0)) == 0 and not bool(p.get("scientist", false)) and not bool(p.get("tvKeep", false)) and pax_visible(p):
			free.append(p)
	if open_n >= int(pax_rule("chatOpen", 1)) or free.is_empty():
		return
	var q: Dictionary = Rng.pick(free)
	q.chat = true
	q.chatT = 50.0


## Prompt 28: czasami pasażerowie sami zaczynają rozmowę. Słychać ją tylko w tle (pasek na dole), gra się nie zatrzymuje.
func _tick_talk(dt: float) -> void:
	var r = Game.run
	var v: Dictionary = r.v2
	if r.phase != "travel" or location() != "wagon" or scene_active() or life0():
		return
	v.talkT = float(v.get("talkT", 40.0)) - dt
	if float(v.talkT) > 0.0:
		return
	var every: Array = pax_rule("talkEvery", [60, 120])
	v.talkT = (float(every[0]) + Rng.next() * (float(every[1]) - float(every[0]))) * (3.0 if String(Game.omen().get("id", "")) == "cisza" else 1.0)
	var pool := []
	for p in r.passengers:
		if int(p.get("wagon", 0)) == int(v.wagon) and pax_visible(p) and not pax_special(p) and not bool(p.get("scientist", false)) and p.get("stow") == null:
			pool.append(p)
	if pool.is_empty():
		return
	# odpowiedź autorki: rozmowy w tle krótkie; gracz słyszy jedno zdanie, a „Słuchaj dalej” odsłania następne.
	# 15%: na końcu odzywa się druga osoba. Rozmowy autorki (story_v2 „talks”) mają pierwszeństwo przed zdaniami z „chat”.
	var q: Dictionary = Rng.pick(pool)
	pool.erase(q)
	var parts := []
	var talk := _authored_talk(q, pool)
	var who := {"A": int(q.id)}
	if not talk.is_empty():
		parts = talk.parts
		for k in ["B", "C"]:
			if talk.has(k):
				who[k] = int(talk[k])
	else:
		for t in sentences(chat_line(q)):
			parts.append(["A", t])
		if not pool.is_empty() and Rng.chance(float(pax_rule("talkPair", 0.15))):
			var q2: Dictionary = Rng.pick(pool)
			who.B = int(q2.id)
			parts.append(["B", first_sentence(chat_line(q2))])
		# lista autorki: czasami pasażerowie rozmawiają w niezrozumiałym języku (inne światy, inne języki);
		# rozmowy autorki zostają zawsze zrozumiałe
		if absi(hash([int(q.id), int(r.stats.get("stations", 0))])) % 1000 < int(float(_rule(["worlds", "foreign"], 0.0)) * 1000.0):
			for pt in parts:
				pt[1] = foreign_text(String(pt[1]))
	if parts.is_empty():
		return
	v.talk = {"who": who, "parts": parts, "i": 0}
	_talk_emit(false)


## Zdanie w obcym języku: te same długości słów i znaki, inne sylaby (zawsze tak samo dla tego samego zdania).
func foreign_text(t: String) -> String:
	const SYL := ["ka", "ru", "vo", "el", "sha", "tik", "or", "um", "za", "ne", "li", "hro", "as", "ve", "dra", "ou"]
	var g := RandomNumberGenerator.new()
	g.seed = hash(t)
	var out := ""
	var word := ""
	for ch in t + " ":
		if ch.to_lower() != ch.to_upper():
			word += ch
			continue
		if word != "":
			var w := ""
			while w.length() < word.length():
				w += String(SYL[g.randi() % SYL.size()])
			w = w.substr(0, word.length())
			out += (w.substr(0, 1).to_upper() + w.substr(1)) if word.substr(0, 1) != word.substr(0, 1).to_lower() else w
			word = ""
		out += ch
	return out.substr(0, out.length() - 1)


## Rozmowa autorki dla tej osoby (pasuje płeć mówiących), z drugą osobą z `pool`, jeśli rozmowa jej potrzebuje.
## Odpowiedź autorki: jej zdania łączone losowo w więcej wersji: warianty w zdaniu, klocki „mix” według tematu
## (początek A, odpowiedź B, koniec A2) i słowa w klamrach; ostatnie rozmowy się nie powtarzają: gdy wszystkie
## pasujące już były, wynik jest pusty i pasażer mówi zwykłe zdanie z „chat”.
func _authored_talk(q: Dictionary, pool: Array) -> Dictionary:
	var T: Dictionary = Data.story.get("talks", {})
	var fit := []
	for t in T.get("list", []):
		var parts: Array = t.get("parts", [])
		if parts.is_empty() or (t.has("A") and String(t.A) != String(q.get("look", {}).get("gender", "m"))):
			continue
		var e := {"parts": parts}
		var left := pool.duplicate()
		var ok := true
		for k in ["B", "C"]:
			if not parts.any(func(pt): return String(pt[0]) == k):
				continue
			var can := left.filter(func(o): return (not t.has(k) or String(t[k]) == String(o.get("look", {}).get("gender", "m"))) \
				and (String(t.get("hat", "")) != k or int(o.get("look", {}).get("hat", -1)) == 1))
			if can.is_empty():
				ok = false
				break
			var o: Dictionary = Rng.pick(can)
			left.erase(o)
			e[k] = int(o.id)
		if ok:
			fit.append(e)
	var mix = T.get("mix", {})
	if typeof(mix) == TYPE_DICTIONARY:
		for topic in mix.keys():
			var m = mix[topic]
			if typeof(m) != TYPE_DICTIONARY or typeof(m.get("A")) != TYPE_ARRAY or (m.A as Array).is_empty():
				continue
			var parts := [["A", m.A]]
			var e := {}
			if typeof(m.get("B")) == TYPE_ARRAY and not (m.B as Array).is_empty() and not pool.is_empty():
				parts.append(["B", m.B])
				e.B = int(Rng.pick(pool).id)
			if typeof(m.get("A2")) == TYPE_ARRAY and not (m.A2 as Array).is_empty():
				parts.append(["A", m.A2])
			e.parts = parts
			fit.append(e)
	if fit.is_empty():
		return {}
	var v = _v()
	var seen: Array = v.get("talkSeen", []) if v != null else []
	var keep := int(pax_rule("talkMemory", 20))
	for attempt in 6:
		var pick: Dictionary = Rng.pick(fit)
		var out := []
		var key := PackedStringArray()
		for pt in pick.parts:
			var sp: Dictionary = q if String(pt[0]) == "A" else _passenger(int(pick.get(String(pt[0]), -1)))
			var line := mix_text(pt[1], _mix_ctx(sp, T.get("words", {})))
			out.append([String(pt[0]), line])
			key.append(line)
		var k := "|".join(key)
		if seen.has(k):
			continue
		seen.append(k)
		while seen.size() > keep:
			seen.pop_front()
		if v != null:
			v.talkSeen = seen
		var res := {"parts": out}
		for w in ["B", "C"]:
			if pick.has(w):
				res[w] = int(pick[w])
		return res
	return {}


## Słowa do wstawienia w klamrach: {zawod} i {frakcja} mówiącego, {przystanek}, własne listy autorki („words”).
func _mix_ctx(p: Dictionary, words) -> Dictionary:
	var ctx := {"words": words if typeof(words) == TYPE_DICTIONARY else {}}
	if not p.is_empty():
		ctx.zawod = job_name(String(p.get("job", "")))
		ctx.frakcja = faction_name(String(p.get("look", {}).get("fac", "")))
	return ctx


## Tekst autorki: lista wariantów (gra bierze jeden) albo jedno zdanie; {słowo} zamienia się na losowe słowo.
func mix_text(x, ctx: Dictionary = {}) -> String:
	var t := ""
	if typeof(x) == TYPE_ARRAY:
		t = String(Rng.pick(x)) if not (x as Array).is_empty() else ""
	elif x != null:
		t = String(x)
	var words: Dictionary = ctx.get("words", {})
	for i in 12:
		var a := t.find("{")
		if a < 0:
			break
		var b := t.find("}", a)
		if b < 0:
			break
		var key := t.substr(a + 1, b - a - 1)
		var val := ""
		if ctx.has(key) and key != "words":
			val = String(ctx[key])
		elif typeof(words.get(key)) == TYPE_ARRAY and not (words[key] as Array).is_empty():
			val = String(Rng.pick(words[key]))
		elif key == "przystanek":
			val = _mix_stop_name()
		t = t.substr(0, a) + val + t.substr(b + 1)
	return t


## Losowy przystanek z nazwą (bez urwanych z rozkładu i bez tych, które czekają na nazwę od autorki).
func _mix_stop_name() -> String:
	var names := []
	for st in Data.v2.get("route", {}).get("stops", []):
		var nm := String(st.get("name", ""))
		if not bool(st.get("torn", false)) and nm != "" and not (nm.begins_with("P") and nm.substr(1).is_valid_int()):
			names.append(nm)
	return String(Rng.pick(names)) if not names.is_empty() else ""


## Kartka z treścią (monitor, wydruk): rzecz z listy albo złożona z klocków „mix” (nagłówek, 1–3 zdania, czasem zdjęcie).
## Ostatnie się nie powtarzają (`seen_key` w run.v2).
func _mix_sheet(list: Array, mix, words, seen_key: String) -> Dictionary:
	var has_mix := typeof(mix) == TYPE_DICTIONARY and (not (mix.get("head", []) as Array).is_empty() or not (mix.get("lines", []) as Array).is_empty())
	if list.is_empty() and not has_mix:
		return {}
	var ctx := _mix_ctx({}, words)
	var v = _v()
	var seen: Array = v.get(seen_key, []) if v != null else []
	var out := {}
	for attempt in 6:
		out = {}
		if has_mix and (list.is_empty() or Rng.chance(0.5)):
			for k in mix.keys():
				if k == "lines" or k == "photo":
					continue
				out[k] = mix_text(mix[k], ctx)
			var pool: Array = (mix.get("lines", []) as Array).duplicate()
			var lines := []
			for i in mini(pool.size(), Rng.irange(1, 3)):
				var l = Rng.pick(pool)
				pool.erase(l)
				lines.append(mix_text(l, ctx))
			if not lines.is_empty():
				out.lines = lines
			if not (mix.get("photo", []) as Array).is_empty() and Rng.chance(0.5):
				out.photo = mix_text(mix.photo, ctx)
		else:
			var it: Dictionary = Rng.pick(list)
			for k in it.keys():
				if k == "lines" and typeof(it.lines) == TYPE_ARRAY:
					out.lines = (it.lines as Array).map(func(l): return mix_text(l, ctx))
				elif typeof(it[k]) == TYPE_STRING or typeof(it[k]) == TYPE_ARRAY:
					out[k] = mix_text(it[k], ctx)
				else:
					out[k] = it[k]
		var key := "%s|%s" % [str(out.get("head", "")), str(out.get("lines", []))]
		if seen.has(key) and attempt < 5:
			continue
		seen.append(key)
		while seen.size() > 20:
			seen.pop_front()
		if v != null:
			v[seen_key] = seen
		return out
	return out


## Bieżąca rozmowa w tle: {who, text, more} albo pusty słownik.
func talk_now() -> Dictionary:
	var v = _v()
	if v == null or typeof(v.get("talk")) != TYPE_DICTIONARY:
		return {}
	var tk: Dictionary = v.talk
	var pt: Array = tk.parts[int(tk.i)]
	var q := _passenger(int(tk.who.get(String(pt[0]), -1)))
	return {"pid": int(q.get("id", -1)), "who": speaker(q), "text": String(pt[1]), "more": int(tk.i) < tk.parts.size() - 1}


func _talk_emit(cont: bool) -> void:
	var now := talk_now()
	var q := _passenger(int(now.get("pid", -1)))
	if q.is_empty():
		talk_leave()
		return
	heard(q)
	_ev("pax_talk", {"pid": int(q.id), "who": String(now.who), "text": String(now.text), "more": bool(now.more), "reply": cont})


## „Słuchaj dalej”: następne zdanie tej samej rozmowy.
func talk_more() -> bool:
	var v = _v()
	if v == null or typeof(v.get("talk")) != TYPE_DICTIONARY or not bool(talk_now().get("more", false)) or location() != "wagon":
		return false
	v.talk.i = int(v.talk.i) + 1
	_talk_emit(true)
	return true


## Ile pasek czeka na „Słuchaj dalej”: 3 s (odpowiedź autorki) plus chwila na przeczytanie zdania.
func talk_wait(text: String) -> float:
	return float(pax_rule("talkLeave", 3.0)) + float(pax_rule("talkReadPerChar", 0.04)) * text.length()


## Gracz odchodzi (nie kliknął „Słuchaj dalej”): rozmowa się kończy.
func talk_leave() -> void:
	var v = _v()
	if v != null:
		v.erase("talk")


func _tick_talk_reply(_dt: float) -> void:
	var v = _v()
	if v != null and v.has("talk") and location() != "wagon":
		talk_leave()


# ---------------------------------------------------------------- ekraniki przy stolikach i monitor w pokoju
# Odpowiedź autorki: przy każdym stoliku jest mały ekran, który pasażerowie przesuwają między sobą;
# użycie kosztuje sekundę życia (dla Unmei to czas). W pokoju konduktora zawsze jest jeden monitor tylko dla niego;
# po zbudowaniu maszyny do przekładania książek drukuje z niego słowa na papier na handel z pasażerami.

func screen_rule(key: String, def = null):
	return _rule(["screens", key], def)


## Kto teraz patrzy w ekranik przy stoliku: {pid, t} albo pusty słownik.
func screen_now() -> Dictionary:
	var v = _v()
	if v == null or typeof(v.get("screen")) != TYPE_DICTIONARY:
		return {}
	return v.screen


func _tick_screens(dt: float) -> void:
	var r = Game.run
	var v: Dictionary = r.v2
	if typeof(v.get("screen")) == TYPE_DICTIONARY:
		v.screen.t = float(v.screen.t) - dt
		if float(v.screen.t) <= 0.0:
			v.erase("screen")
		return
	if r.phase != "travel" or location() != "wagon":
		return
	v.screenT = float(v.get("screenT", 20.0)) - dt
	if float(v.screenT) > 0.0:
		return
	var every: Array = screen_rule("every", [18, 40])
	v.screenT = float(every[0]) + Rng.next() * (float(every[1]) - float(every[0]))
	var pool := []
	for p in r.passengers:
		if int(p.get("wagon", 0)) == int(v.wagon) and pax_visible(p) and not pax_special(p) and p.get("stow") == null:
			pool.append(p)
	if pool.is_empty():
		return
	var q: Dictionary = Rng.pick(pool)
	v.screen = {"pid": int(q.id), "t": float(screen_rule("time", 6.0))}
	v.screenSec = int(v.get("screenSec", 0)) + 1
	# sekunda życia pasażera idzie do Unmei (leczy go, gdy jego życie jest już widoczne)
	Demon.on_energy(int(screen_rule("cost", 1)))
	_ev("screen", {"pid": int(q.id)})


## Monitor w pokoju: co teraz pokazuje ({head, lines, photo} z story_v2 „monitor”) albo pusty słownik.
func monitor_now() -> Dictionary:
	var v = _v()
	if v == null or typeof(v.get("monitor")) != TYPE_DICTIONARY:
		return {}
	return v.monitor


## Ekran włączony, gdy konduktor stoi przy monitorze (szum, dopóki niczego nie czyta).
func monitor_open(on: bool) -> void:
	var v = _v()
	if v == null:
		return
	v.monitorOn = on
	if not on:
		v.erase("monitor")


func monitor_list() -> Array:
	return Data.story.get("monitor", {}).get("list", [])


## Czy monitor ma co pokazać (rzeczy z listy albo klocki „mix” od autorki).
func monitor_has() -> bool:
	var mix = Data.story.get("monitor", {}).get("mix", {})
	return not monitor_list().is_empty() or (typeof(mix) == TYPE_DICTIONARY and (not (mix.get("head", []) as Array).is_empty() or not (mix.get("lines", []) as Array).is_empty()))


func monitor_can_read() -> bool:
	return location() == "pokoj" and monitor_has() and energy() >= int(screen_rule("cost", 1))


## Konduktor patrzy w monitor: sekunda życia za jedną krótką rzecz (nagłówek, trzy zdania, dziwne zdjęcie).
func monitor_read() -> bool:
	if not monitor_can_read():
		return false
	var v = _v()
	add_energy(-int(screen_rule("cost", 1)))
	var M: Dictionary = Data.story.get("monitor", {})
	v.monitor = _mix_sheet(monitor_list(), M.get("mix", {}), M.get("words", {}), "monitorSeen")
	_ev("monitor", {})
	return true


func monitor_can_print() -> bool:
	if location() != "pokoj" or not machine_built("drukarka"):
		return false
	for e in machine_recipes("drukarka"):
		if String(e.def.id) == "wydruk":
			return bool(e.ok)
	return false


## Po zbudowaniu maszyny do przekładania książek: wydruk z monitora (słowa na papier) do sprzedaży pasażerom.
## Okładkę zapisuje machine_start (tak samo, gdy wydruk rusza z okienka maszyny).
func monitor_print() -> bool:
	if not monitor_can_print():
		return false
	return machine_start("drukarka", "wydruk")


## Okładka nowego wydruku do run.v2.printed (ostatnie 30; pusty słownik, gdy autorka nic nie wpisała).
func _print_add() -> void:
	var v = _v()
	if v == null:
		return
	var done: Array = v.get("printed", [])
	done.append(print_pick())
	while done.size() > 30:
		done.pop_front()
	v.printed = done


## Autorka (18 grudnia): wydruk to książka, gazeta i inne rzeczy, które wybiera pasażer; widać tylko okładkę
## (1 strona: rodzaj i tytuł). Z monitora w pokoju drukuje się okładka z tym nagłówkiem, bez tego losowo z `story_v2.prints`.
func print_pick() -> Dictionary:
	var v = _v()
	if v != null and typeof(v.get("monitor")) == TYPE_DICTIONARY and not (v.monitor as Dictionary).is_empty():
		var mc := print_cover(v.monitor)
		if not mc.is_empty():
			return mc
	return print_cover_pick()


## Okładka z `story_v2.prints` ({kind, head}); pusty słownik, dopóki listy autorki są puste.
func print_cover_pick() -> Dictionary:
	var P: Dictionary = Data.story.get("prints", {})
	return print_cover(_mix_sheet(P.get("list", []), P.get("mix", {}), P.get("words", {}), "printSeen"))


## Sama okładka: rodzaj i tytuł. Pusty słownik, gdy na okładce nie ma ani jednego, ani drugiego (bez pustych stron).
static func print_cover(sheet) -> Dictionary:
	if typeof(sheet) != TYPE_DICTIONARY:
		return {}
	var c := {"kind": _cover_text(sheet.get("kind")), "head": _cover_text(sheet.get("head"))}
	return c if c.kind != "" or c.head != "" else {}


static func _cover_text(x) -> String:
	# liczby z JSON to float: tytuł 1984 ma być „1984”, nie „1984.0”
	if typeof(x) == TYPE_FLOAT and x == floorf(x) and absf(x) < 9.0e15:
		return str(int(x))
	return str(x).strip_edges() if typeof(x) in [TYPE_STRING, TYPE_STRING_NAME, TYPE_INT, TYPE_FLOAT] else ""


## Okładka ostatniego wydruku (do „Wydruku” w ekwipunku) albo pusty słownik.
func print_last() -> Dictionary:
	var v = _v()
	if v == null or typeof(v.get("printed")) != TYPE_ARRAY or (v.printed as Array).is_empty():
		return {}
	return print_cover(v.printed[-1])


## Zdania wypowiedzi po kolei (do „Słuchaj dalej”).
static func sentences(text: String) -> Array:
	var out := []
	var rest := text.strip_edges()
	while rest != "":
		var one := first_sentence(rest)
		out.append(one)
		rest = rest.substr(one.length()).strip_edges()
	return out


## Pierwsze zdanie wypowiedzi (rozmowy w tle są krótkie).
static func first_sentence(text: String) -> String:
	for i in text.length():
		var ch := text[i]
		if (ch == "." or ch == "!" or ch == "?" or ch == "…") and (i == text.length() - 1 or text[i + 1] == " "):
			return text.substr(0, i + 1)
	return text


## Odpowiedź autorki: ile razy gracz słyszał, co mówi ta osoba (portret: czarne tło najwyżej raz, potem rozmazane).
func heard(p: Dictionary) -> void:
	p.heard = int(p.get("heard", 0)) + 1


func portrait_bg(p: Dictionary) -> String:
	if p.has("impost"):
		var real := _passenger(int(p.impost))
		if not real.is_empty():
			return portrait_bg(real)
		return String(ally_of(int(p.impost)).get("bg", "black"))
	return "blur" if int(p.get("heard", 0)) >= 2 else "black"


## Prompt 28: w rozmowie widać opis mówiącego (np. „pani z dziwną czapką”), nie jego numer.
## Zdanie z rozmów pasażerów pasujące do płci mówiącego („wstałam” mówi kobieta, „zostawiłem” mężczyzna).
func chat_line(p: Dictionary) -> String:
	var lines: Array = Data.story.get("chat", {}).get("lines", [])
	var f := String(p.get("look", {}).get("gender", "m")) == "f"
	var re := RegEx.new()
	re.compile("łem\\b|łbym\\b" if f else "łam\\b|łabym\\b")
	var ok := []
	for l in lines:
		if re.search(String(l)) == null:
			ok.append(String(l))
	return String(Rng.pick(ok)) if not ok.is_empty() else ""


func speaker(p: Dictionary) -> String:
	if p.is_empty():
		return ""
	# postacie z fabuły (pani z maścią, mężczyzna w polarze, podróżnik) mają już swój opis
	if bool(p.get("bear", false)) or bool(p.get("lady", false)) or bool(p.get("ftWoman", false)) or bool(p.get("scientist", false)) or bool(p.get("tvKeep", false)):
		return String(p.get("name", ""))
	var w: Dictionary = Data.story.get("pax", {}).get("who", {})
	var lk: Dictionary = p.get("look", {})
	var f := String(lk.get("gender", "m")) == "f"
	var ages: Array = w.get("f" if f else "m", ["pasażerka", "pasażerka", "pasażerka"] if f else ["pasażer", "pasażer", "pasażer"])
	var who := String(ages[clampi(int(lk.get("age", 1)), 0, ages.size() - 1)])
	var era := int(lk.get("era", 0))
	var what := ""
	if era == 0:
		if int(lk.get("glasses", 0)) == 1:
			what = String(w.get("glasses", ""))
		elif int(lk.get("beard", 0)) == 1:
			what = String(w.get("beard", ""))
		elif int(lk.get("hat", -1)) >= 0:
			what = String(w.get("hat", ""))
	if what == "":
		var eras: Array = w.get("era", [])
		if era >= 0 and era < eras.size():
			what = String(eras[era])
	# odpowiedź autorki: opis mówiącego wielką literą („Pani z dziwną czapką”)
	var out := (who + " " + what).strip_edges()
	return out.left(1).to_upper() + out.substr(1)


func _passenger(pid) -> Dictionary:
	var r = Game.run
	if r == null:
		return {}
	for p in r.passengers:
		if int(p.id) == int(pid):
			return p
	return {}


func _need_text(path: Array, fallback: String, p: Dictionary) -> String:
	var t := _say(path, fallback)
	if p.need == null:
		return t
	return t.replace("{item}", Data.item_name(String(p.need.item))).replace("{n}", str(int(p.need.n)))


## Wykrzyknik nad głową: rozmowa na dole ekranu. {pid, name, look, kind, text, options: [{id, label, ok}]}
func speak(pid) -> Dictionary:
	var p := _passenger(pid)
	if p.is_empty():
		return {}
	# rozmowa liczy się raz na przejazd jako „słyszał, co mówi”
	if int(p.get("heardLeg", -1)) != int(Game.run.stats.stations):
		p.heardLeg = int(Game.run.stats.stations)
		heard(p)
	var out := {"pid": p.id, "name": speaker(p), "look": p.look, "kind": "chat", "text": "", "options": [], "info": "", "useful": false, "bg": portrait_bg(p)}
	# Skąd ktoś jest (frakcja), gracz wie dopiero z rozmowy; z dziennikiem trafia to do „Frakcji”
	p.spoke = true
	# rezygnacja sojusznika idzie przed innymi rozmowami (ciekawostka, podróżnik…), bo „!” na nią nie czeka długo
	if bool(p.get("allyLeave", false)) and _ally_speak(p, out):
		return out
	if bool(p.get("l0q", false)) and life0():
		_l0_speak(p, out)
		return out
	if bool(p.get("ftWoman", false)):
		_ft_speak(p, out)
		return out
	if bool(p.get("bear", false)):
		_bear_speak(p, out)
		_note_btn(p, out)
		return out
	if bool(p.get("sciTalk", false)) and not bool(p.get("sciDone", false)):
		_sci_talk_speak(p, out)
		return out
	if bool(p.get("docTalk", false)) and not bool(p.get("docDone", false)):
		_doc_speak(p, out)
		return out
	if bool(p.get("barTalk", false)) and not bool(p.get("barDone", false)):
		_bar_talk_speak(p, out)
		return out
	if bool(p.get("madman", false)):
		_madman_speak(p, out)
		return out
	if not bool(p.get("curioDone", false)):
		_curio_roll(p)
		if p.has("curio") and not _curio_def(String(p.curio)).get("lines", []).is_empty():
			_curio_speak(p, out)
			return out
	# Prompt 8: podróżnik przynosi rzeczy zza przystanków (zamówienie, kredyt, zapłata)
	if bool(p.get("tvKeep", false)) or (is_traveler(p) and p.need == null):
		out.info = pax_info(p)
		out.useful = useful(p)
		_note_btn(p, out)
		_tv_speak(p, out)
		return out
	# Prompt 7: informacje o pasażerze pojawiają się dopiero po kliknięciu wykrzyknika (i trafiają do dziennika)
	out.info = pax_info(p)
	_band_learn(p)
	out.useful = useful(p)
	_note_btn(p, out)
	if _ally_speak(p, out):
		return out
	if pet_react(p):
		out.small = _ally_say("growl", "{pet} warczy.").replace("{pet}", pet_name())
	if p.need != null and String(p.need.get("kind", "")) != "":
		out.kind = "trade"
		out.text = String(p.get("needLine", ""))
		_trade_options(p, out)
	elif p.need != null:
		out.kind = "need"
		var line := String(p.get("needLine", ""))
		out.text = line if line != "" else _need_text(["need", "ask"], "Konduktorze, potrzebuję {item} ×{n}. Pomoże pan?", p)
		var c := {String(p.need.item): float(p.need.n)}
		out.options.append({"id": "give", "label": "Daj: %s ×%d" % [Data.item_name(String(p.need.item)), int(p.need.n)], "ok": Game.has(c)})
		out.options.append({"id": "refuse", "label": "Nie teraz", "ok": true})
	else:
		out.text = _say(["chat", "ask"], "Konduktorze, chwileczkę… Ma pan minutę?")
		out.options.append({"id": "talk", "label": "Porozmawiaj", "ok": Ext.can_talk(p.id) or bool(p.get("chat", false))})
		_ft_who_opt(p, out)
		out.options.append({"id": "close", "label": "Innym razem", "ok": true})
	if photo_ok(p):
		out.options.insert(out.options.size() - 1, {"id": "photo", "label": _pax_say(["photo", "btn"], "Zrób zdjęcie"), "ok": true})
	# konduktor mówi hasło temu, kto wygląda jak sojusznik (raz na przejazd)
	if String(ally_face(p).get("a", "")) != "" and int(p.get("allyLeg", -1)) != int(Game.run.stats.stations):
		out.options.insert(maxi(0, out.options.size() - 1), {"id": "ally_ask", "label": _ally_say("ask", "Hasło"), "ok": true})
	elif not ally_of(p.get("id", -1)).is_empty():
		# sojusznik bez hasła (sprzed pomysłu z hasłami): naukowiec mówi o maszynie od razu, raz na przejazd
		if String(ally_face(p).get("a", "")) == "" and int(p.get("allyLeg", -1)) != int(Game.run.stats.stations):
			var et := _end_talk_text(p)
			if et != "":
				p.allyLeg = int(Game.run.stats.stations)
				p.endRide = int(p.get("boardS", -1))
				out.text = et
		for o in _end_options(p):
			out.options.insert(maxi(0, out.options.size() - 1), o)
		if radio_tell_ok(p):
			out.options.insert(maxi(0, out.options.size() - 1), {"id": "radio_tell", "label": String(_rsay("tell", "Opowiedz o głosach z radia")), "ok": true})
	return out


## Krótka linijka pod imieniem w rozmowie: fach i skąd ktoś jest.
func pax_info(p: Dictionary) -> String:
	var d := _desc_of(p)
	var parts := PackedStringArray([job_name(String(d.get("job", "pomocnik")), true)])
	var pl := _place_info(String(d.get("home", "")))
	if not pl.is_empty():
		parts.append("z: " + String(pl.name))
		var fac := faction_name(String(pl.get("faction", "")))
		if fac != "":
			parts.append(fac)
	if bool(p.get("marks", {}).get("liar", false)):
		parts.append("w notesie: kłamca")
	if bool(p.get("marks", {}).get("traitor", false)):
		parts.append("w notesie: zdrajca")
	return " · ".join(parts)


## Prompt 29: same opisy w dzienniku z czasem nie wystarczają; do zdjęć potrzebny jest aparat.
func has_camera() -> bool:
	return Game.run != null and float(Game.run.items.get("aparat", 0)) >= 1.0


func camera_due() -> bool:
	return journal_unlocked() and not has_camera()


## Zdjęcie do dziennika: aparat, klisza i otwarta karta „Pasażerowie”. Drugie zdjęcie tej samej osoby
## ma sens tylko wtedy, gdy wygląda inaczej niż na zdjęciu we wpisie.
func photo_ok(p: Dictionary) -> bool:
	var r = Game.run
	if p.is_empty() or bool(p.get("scientist", false)) or bool(p.get("bear", false)) or r.flags.get("noPhotos", false) or not has_camera() or not journal_pax_open():
		return false
	if float(r.items.get("film", 0)) < 1.0:
		return false
	var ph: Dictionary = pax_entry(p).get("photo", {})
	return ph.is_empty() or Sprites.look_hash(ph) != Sprites.look_hash(p.get("look", {}))


## Wybór w rozmowie: give | refuse | talk | close. Zwraca {text, close}.
func dialog_choose(pid, opt: String) -> Dictionary:
	var p := _passenger(pid)
	if p.is_empty():
		return {"text": "", "close": true}
	if bool(p.get("bear", false)) and opt.begins_with("bear_"):
		return _bear_choose(p, opt)
	if bool(p.get("ftWoman", false)) and opt.begins_with("ft_"):
		return _ft_choose(p, opt)
	if opt == "ft_who":
		return _ft_who(p)
	if bool(p.get("sciTalk", false)) and opt.begins_with("sci_"):
		return _sci_talk_choose(p, opt)
	if bool(p.get("docTalk", false)) and opt.begins_with("doc_"):
		return _doc_choose(p, opt)
	if p.has("curio") and opt.begins_with("curio_"):
		return _curio_choose(p, opt)
	if bool(p.get("barTalk", false)) and opt.begins_with("bar_"):
		return _bar_talk_choose(p, opt)
	if opt == "radio_tell":
		return _radio_tell(p)
	if opt.begins_with("l0_"):
		return _l0_choose(p, opt)
	if opt.begins_with("tv_"):
		return _tv_choose(p, opt)
	# autorka: pierwszy, który wygląda jak sojusznik, to kłamca i zabija konduktora
	if bool(p.get("impFirst", false)) and (opt == "talk" or opt == "close"):
		_impost_betray(p)
		return {"text": "", "close": true}
	if opt.begins_with("ally_"):
		return _ally_choose(p, opt)
	if opt.begins_with("end_"):
		return _end_choose(p, opt)
	match opt:
		"sell_meat", "sell_sandwich", "buy", "sell_food", "sell_paper", "ebook_give":
			if p.need == null:
				return {"text": "", "close": true}
			return _trade_do(p, opt)
		"photo":
			if Game.photo(p.id):
				return {"text": _pax_say(["photo", "done"], "Błysk."), "close": false}
			return {"text": "Nie możesz teraz zrobić zdjęcia.", "close": false}
		"give":
			if p.need == null:
				return {"text": "", "close": true}
			var thanks := _need_text(["need", "thanks"], "Dziękuję. Nie zapomnę.", p)
			if Game.give_need(p.id):
				return {"text": thanks, "close": true}
			return {"text": "Nie masz tyle.", "close": false}
		"refuse":
			if p.need == null:
				return {"text": "", "close": true}
			var trade: bool = String(p.need.get("kind", "")) != ""
			var refuse := "" if trade else _need_text(["need", "refuse"], "Rozumiem. Każdy ma swoje.", p)
			p.need = null
			return {"text": refuse, "close": true}
		"talk":
			p.chat = false
			var res: Dictionary = Ext.talk(p.id) if Ext.can_talk(p.id) else {}
			var text := String(res.get("text", ""))
			if text == "":
				text = chat_line(p)
				if text == "":
					text = "Mówi o pogodzie, której nie widać za oknem."
			return {"text": text, "close": false}
	return {"text": "", "close": true}


## Prośby pasażerów do zakładki „Pomoc”.
func helps() -> Array:
	var r = Game.run
	var out := []
	if r == null:
		return out
	for p in r.passengers:
		if p.need == null or String(p.need.get("kind", "")) != "":
			continue
		var item := String(p.need.item)
		var have := float(r.items.get(item, 0)) if Data.items.has(item) else Ext.inv_count(item)
		out.append({"pid": p.id, "name": String(p.name), "look": p.look, "wagon": int(p.get("wagon", 0)), "item": item,
			"itemName": Data.item_name(item), "n": int(p.need.n), "have": int(floor(have)), "line": String(p.get("needLine", "")), "t": float(p.need.get("t", 0.0))})
	return out


# ---------------------------------------------------------------- autokliker otwiera okno (późniejsze ulepszenie)

func _tick_auto_window(real: float) -> void:
	var r = Game.run
	var v: Dictionary = r.v2
	if mu("v_auto_window") <= 0 or not auto_on() or r.phase != "travel" or not r.has("x"):
		return
	v.winT = float(v.get("winT", 1.0)) - real
	if float(v.winT) > 0.0:
		return
	v.winT = 1.0
	var w: Dictionary = r.x.window
	if not bool(w.open) and not bool(w.threatOn):
		Ext.toggle_window()
	elif bool(w.open) and bool(w.threatOn):
		Ext.toggle_window()



# =====================================================================
# Prompt 6: starsza pani z maścią na 2. przystanku i leczniczy kwiat na peronach
# =====================================================================

const LADY_DELAY := 4.0


func flower_known() -> bool:
	_ensure_meta()
	return bool(Game.meta.v2.get("flower", false))


func scratched() -> bool:
	return scratches() > 0


## Autorka (30 grudnia): „ilość zadrapań może coś spowodować”. Zadrapania się liczą (run.v2.scratches; stary zapis: samo `scratch`).
## Skąd: kasownik, zwierzęta wpadające przez okno, zadrapania pod koniec gry (część z nich). Maść goi jedno.
func scratches() -> int:
	var v = _v()
	return int(v.get("scratches", 1 if bool(v.get("scratch", false)) else 0)) if v != null else 0


func scratch_add(n: int = 1) -> void:
	var v = _v()
	if v == null:
		return
	v.scratches = maxi(0, scratches() + n)
	v.scratch = int(v.scratches) > 0


## Nieopatrzone zadrapania (v2_rules.wounds.infectAt) na następnym postoju dają gorączkę, tę samą chorobę co zawsze.
func _scratch_infect() -> void:
	var v: Dictionary = Game.run.v2
	if scratches() < int(_rule(["wounds", "infectAt"], 3)) or not v.illness.is_empty() or int(v.cycle) < int(_rule(["illnessFromCycle"], 2)):
		return
	_start_illness("goraczka")


## Autorka (30 grudnia): rany inne niż zadrapania, np. konduktor „pociął się czymś”. Tu: szkłem, gdy robi coś ręcznie ze szkła
## (Ext.combine). Krwawi słabiej niż po nożu i samo zasycha, ale nieopatrzone liczy się potem jak zadrapanie.
func cut_roll() -> void:
	if not life0() and not bool(_ps().bleed) and Rng.chance(float(_rule(["wounds", "cutGlass"], 0.12))):
		cut_start()


func cut_start() -> void:
	bleed_start()
	_ps().cut = float(_rule(["wounds", "cutTime"], 45.0))


## Założony bandaż: 0 nie ma, 1 czysty, 2 brudny (trzeba go zmienić; autorka, 30 grudnia).
func band_state() -> int:
	var v = _v()
	if v == null or typeof(v.get("band")) != TYPE_DICTIONARY:
		return 0
	return 2 if not bool(v.band.get("changed", false)) and _band_age() >= int(_rule(["wounds", "bandStops"], 3)) else 1


func _band_age() -> int:
	return int(Game.run.stats.stations) - int(_v().band.get("s", 0))


## Na postoju: zmieniony bandaż po kilku przystankach nie jest już potrzebny, a brudny za długo na ranie daje gorączkę.
func _band_stop() -> void:
	var v = _v()
	if band_state() == 0:
		return
	var n := int(_rule(["wounds", "bandStops"], 3))
	if bool(v.band.get("changed", false)):
		if _band_age() >= n:
			v.erase("band")
	elif _band_age() >= n + int(_rule(["wounds", "bandLate"], 2)) and v.illness.is_empty() and int(v.cycle) >= int(_rule(["illnessFromCycle"], 2)):
		v.erase("band")
		_start_illness("goraczka")


## Bandaż i odkażacz razem opatrują: goją zadrapania i zatrzymują krwawienie; na krwawiącej ranie bandaż zostaje i trzeba
## go potem raz zmienić (sam bandaż). Maść z czarnego kwiatu jest lepsza: zatrzymuje krwawienie od razu i nic się nie zmienia.
## Krwotok po ręce albo nodze zabranej przez demona dalej zatrzymuje maść (na krótko) albo zielony lek (na stałe).
func dress_ok() -> bool:
	if Game.run == null or _have_n("bandaz") < 1.0:
		return false
	return band_state() == 2 or (_have_n("odkazacz") >= 1.0 and (scratched() or bool(_ps().bleed)))


func dress() -> bool:
	if not dress_ok():
		return false
	var v: Dictionary = Game.run.v2
	var ps := _ps()
	_take_n("bandaz", 1)
	if _have_n("odkazacz") >= 1.0 and (scratched() or bool(ps.bleed)):
		_take_n("odkazacz", 1)
		scratch_add(-scratches())
		if bool(ps.bleed):
			_bleed_stop()
			v.band = {"s": int(Game.run.stats.stations), "changed": false}
		elif band_state() == 2:
			v.band = {"s": int(Game.run.stats.stations), "changed": true}
	else:
		v.band = {"s": int(Game.run.stats.stations), "changed": true}
	_ev("med", {"id": "bandaz", "ok": true, "text": ""})
	Bus.sfx.emit("good")
	return true


func _bleed_stop() -> void:
	var ps := _ps()
	ps.bleed = false
	ps.masc = 0.0
	ps.erase("cut")
	_ev("pstate", {"kind": "bleed", "on": false})


## Przyjazd na 2. przystanek: za chwilę konduktor się drapie (raz na pętlę).
func _lady_arrive() -> void:
	var v: Dictionary = Game.run.v2
	if String(v.lady.get("stage", "none")) != "none":
		return
	v.lady = {"stage": "wait", "t": LADY_DELAY, "pid": 0}


## Autorka (18 grudnia): nikt nie podchodzi do konduktora, bo się boją. Starsza pani siedzi w wagonie
## i smaruje ręce maścią (using), potem idzie do toalety, a torebka zostaje na siedzeniu (toilet).
## Gracz może wtedy ukraść maść z torebki. Bez kradzieży pani wraca i wszystko się powtarza.
func _tick_lady(dt: float) -> void:
	var v: Dictionary = Game.run.v2
	var l: Dictionary = v.lady
	var st := String(l.get("stage", "none"))
	if st == "offer":
		# stary zapis: pani już nie podchodzi, tylko smaruje ręce
		var lp := _lady_pax()
		if not lp.is_empty():
			lp.chat = false
		l.stage = "using"
		l.t = float(_rule(["flower", "useT"], 6.0))
		st = "using"
	if st == "toilet":
		# stary zapis: zamiast toalety pani drzemie z torebką na kolanach
		var tp := _lady_pax()
		if not tp.is_empty():
			tp.ladyAway = false
		l.stage = "nap"
		st = "nap"
	if not (st in ["wait", "using", "nap", "stolen", "search"]):
		return
	# 2. przystanek to Bezimienna (czarny): czekamy, aż wróci światło i pociąg ruszy albo stanie
	if not can_act() or not (Game.run.phase == "travel" or Game.run.phase == "stop"):
		return
	l.t = float(l.t) - dt
	if float(l.t) > 0.0:
		return
	match st:
		"wait":
			_lady_scratch()
		"using":
			l.stage = "nap"
			l.t = float(_rule(["flower", "napT"], 20.0))
			_ev("lady", {"stage": "nap", "pid": int(l.get("pid", 0))})
		"nap":
			l.stage = "using"
			l.t = float(_rule(["flower", "useT"], 6.0))
			_ev("lady", {"stage": "using", "pid": int(l.get("pid", 0))})
		"stolen":
			# autorka, 18 grudnia: pani budzi się, szuka w torebce i rozgląda się; sąsiedzi odwracają wzrok
			# (boją się konduktora), więc nikt jej nic nie mówi
			l.stage = "search"
			l.t = float(_rule(["flower", "searchT"], 5.0))
			_ev("lady", {"stage": "wake", "pid": int(l.get("pid", 0))})
		"search":
			for p in Game.run.passengers:
				if int(p.id) == int(l.pid):
					p.lady = false
			l.stage = "done"


func _lady_pax() -> Dictionary:
	var pid := int(Game.run.v2.lady.get("pid", 0))
	for p in Game.run.passengers:
		if int(p.id) == pid:
			return p
	return {}


## Stan pani dla widoku (autorka, 18 grudnia: krótsze smarowanie, subtelna podpowiedź, bez toalety):
## "use" smaruje ręce (sucha skóra się poprawia, nad nią mały kwiat), "nap" drzemie z otwartą torebką na kolanach
## (maść do kradzieży), "napped" drzemie dalej po kradzieży.
func lady_view(p: Dictionary) -> String:
	if not bool(p.get("lady", false)):
		return ""
	match String(Game.run.v2.lady.get("stage", "")):
		"nap":
			return "nap"
		"stolen":
			return "napped"
		"search":
			return "search"
	return "use"


## Postęp smarowania 0..1 (do animacji suchej skóry i kwiatu nad panią).
func lady_k() -> float:
	var l: Dictionary = Game.run.v2.get("lady", {})
	if String(l.get("stage", "")) != "using":
		return 0.0
	var u := float(_rule(["flower", "useT"], 6.0))
	return clampf(1.0 - float(l.get("t", 0.0)) / maxf(0.1, u), 0.0, 1.0)


## Konduktor drapie się o kasownik. W jego wagonie siada starsza pani z maścią (bez rozmowy).
func _lady_scratch() -> void:
	var r = Game.run
	var v: Dictionary = r.v2
	scratch_add()
	var text := _say(["flower", "scratch"], "Kasownik rani ci dłoń.")
	_ev("scratch", {"text": text})
	_log(text, "bad")
	Bus.sfx.emit("bad")
	var p: Dictionary = Game.make_passenger("", false)
	# starsza pani nie może być podróżnikiem: jego oferta zabrałaby ją z wagonu
	if is_traveler(p):
		p.job = "pomocnik"
	p.name = String(_say(["flower", "ladyName"], "Starsza pani"))
	var look: Dictionary = p.look.duplicate()
	look.gender = "f"
	look.age = 2
	look.beard = 0
	look.hair = 0
	p.look = look
	p.age = Rng.irange(68, 84)
	p.lady = true
	p.ticket = false
	p.stow = null
	p.traitor = false
	p.need = null
	p.chat = false
	place(p)
	var w := wagon()
	if int(p.wagon) != w:
		var used := {}
		for q in r.passengers:
			if int(q.get("wagon", 0)) == w:
				used[int(q.seat)] = true
		var seat := 0
		while used.has(seat):
			seat += 1
		p.wagon = w
		p.seat = seat
	r.passengers.append(p)
	v.lady = {"stage": "using", "t": float(_rule(["flower", "useT"], 6.0)), "pid": p.id}
	_ev("lady", {"stage": "using", "pid": p.id})


## Klik w torebkę na kolanach drzemiącej pani: maść trafia do apteczki, a gracz wie już o kwiecie (trwale).
## Pani drzemie do końca drzemki, potem budzi się i zostaje zwykłą pasażerką.
func lady_steal() -> bool:
	var v = _v()
	if v == null or String(v.lady.get("stage", "none")) != "nap":
		return false
	v.lady.stage = "stolen"
	v.meds["masc_kwiat"] = int(v.meds.get("masc_kwiat", 0)) + int(_rule(["flower", "ointment"], 3))
	_ensure_meta()
	var first := not flower_known()
	Game.meta.v2.flower = true
	_ev("lady", {"stage": "stolen", "first": first, "pid": int(v.lady.pid)})
	_ev("med", {"id": "masc_kwiat", "ok": true, "text": "Maść z kwiatem trafia do apteczki w toalecie. Rozglądaj się za tym kwiatem na peronach."})
	_lady_whisper()
	return true


## Autorka (19 grudnia): po kradzieży dwoje sąsiadów pani szepcze w tle (boją się konduktora, więc jej nie budzą).
func _lady_whisper() -> void:
	var v = _v()
	var lady := _passenger(int(v.lady.get("pid", -1)))
	if lady.is_empty():
		return
	var near := []
	for p in Game.run.passengers:
		if int(p.id) != int(lady.id) and int(p.get("wagon", 0)) == int(lady.get("wagon", 0)) and pax_visible(p) and not pax_special(p) and int(p.get("seat", 99)) < seats_per_wagon():
			near.append(p)
	if near.size() < 2:
		return
	var ls := int(lady.get("seat", 0))
	near.sort_custom(func(a, b): return absi(int(a.seat) - ls) < absi(int(b.seat) - ls))
	var a: Dictionary = near[0]
	var b: Dictionary = near[1]
	var f := String(b.get("look", {}).get("gender", "m")) == "f"
	v.talk = {"who": {"A": int(a.id), "B": int(b.id)}, "parts": [["A", "Widziałaś?" if f else "Widziałeś?"], ["B", "Cicho. Nie patrz na niego."]], "i": 0}
	_talk_emit(false)


## Na bezpiecznym peronie czasem rośnie leczniczy kwiat (tylko gdy gracz już o nim wie).
func maybe_flower() -> void:
	var v = _v()
	if v == null or not flower_known():
		return
	# Prompt 10: kwiat jest w planie przystanku, żeby dron mógł go zobaczyć wcześniej
	if not bool(_plan(int(Game.run.station)).get("flower", false)):
		return
	spawn_flower()


func spawn_flower() -> int:
	var v = _v()
	if v == null:
		return 0
	var id := Game.next_uid()
	var p := {"id": id, "where": "stop", "kind": "flower", "u": 0.06 if Rng.chance(0.5) else 0.94, "v": 0.25 + Rng.next() * 0.5, "wagon": wagon()}
	v.pickups.append(p)
	_ev("pickup", {"id": id, "where": "stop", "kind": "flower"})
	_log(_say(["flower", "seen"], "Przy drzwiach, w szparze peronu, rośnie żółto-fioletowy kwiat. Taki jak na maści."), "good")
	return id


func _collect_flower(u: float = 0.5, fv: float = 0.5) -> bool:
	var lv: Array = _rule(["flower", "leaves"], [2, 3])
	var n := float(Rng.irange(int(lv[0]), int(lv[1])))
	if not Ext._inv_add("lisc", n):
		return false
	Bus.gain.emit({"item": "lisc", "n": n, "x": null, "y": null, "kind": "item", "source": "flower", "u": u, "v": fv})
	_log(_say(["flower", "picked"], "Kwiat.") + " Liście ×%d." % int(n), "good")
	Bus.sfx.emit("good")
	return true


# =====================================================================
# Pasażerowie (Prompt 7): numery, style, dziennik, notes, kłamcy, zdrajcy,
# gapowicze i demon, handel z pasażerami, mężczyzna w niedźwiedzim polarze
# =====================================================================

# ---------------------------------------------------------------- pierwszy demon w nowym zapisie (test)

## Pierwsze spotkanie z demonem w pierwszej grze zapisu: gracz nic nie wie o pasażerach (nie ma dziennika),
## wybiera na ślepo, a jeden z wybranych zawsze okazuje się lekarzem z okutą walizką. Demon tylko się śmieje.
## Po następnym przystanku kobieta pyta o lekarza i prowadzi konduktora do umierającego pasażera.
func first_test() -> bool:
	_ensure_meta()
	var r = Game.run
	return r != null and not bool(Game.meta.v2.get("firstTestDone", false)) and int(Game.meta.loops) == 0 and int(r.demonVisits) == 1


## W pierwszej grze kilka osób wozi walizki (jedna z nich może okazać się lekarzem).
func first_test_setup() -> void:
	_ensure_meta()
	if bool(Game.meta.v2.get("firstTestDone", false)) or int(Game.meta.loops) != 0:
		return
	var pool: Array = Rng.shuffle(Game.run.passengers.duplicate())
	# Prompt 30: walizka lekarza to czarna walizka na sprzęt z zieloną opaską; kto ją wiezie, ma fach z tej grupy
	var green: Array = lug_rule("bands", {}).get("green", ["lekarz"])
	for i in mini(int(lug_rule("firstTestCases", 6)), pool.size()):
		var q: Dictionary = pool[i]
		if job_band(String(q.get("job", ""))) != 0:
			q.job = String(Rng.pick(green))
		q.look.suitcase = 1
		give_luggage(q)


func _ft_say(key: String, fallback: String) -> String:
	return _say(["firstTest", key], fallback)


func first_test_given(given: Array) -> void:
	var v = _v()
	_ensure_meta()
	Game.meta.v2.firstTestDone = true
	if given.is_empty():
		return
	var doc: Dictionary = given[0]
	for g in given:
		if int(g.get("look", {}).get("suitcase", 0)) == 1:
			doc = g
			break
	doc.job = "lekarz"
	doc.look.suitcase = 1
	give_luggage(doc)
	var f := _fem(doc)
	v.ft = {"stage": "given", "arr": 0, "doc": {"name": String(doc.name), "look": (doc.look as Dictionary).duplicate(), "f": f}, "woman": 0, "dying": 0}
	_ev("first_test", {"stage": "given"})
	think("t21")


func _ft() -> Dictionary:
	var v = _v()
	if v == null or typeof(v.get("ft")) != TYPE_DICTIONARY:
		return {}
	return v.ft


func _ft_arrive() -> void:
	var ft := _ft()
	if not ft.is_empty() and String(ft.stage) == "given":
		ft.arr = int(ft.arr) + 1
	# od 2. życia ktoś, kto wsiadał ze zmarłym na jednym peronie, może wsiąść do wagonu konduktora (pytanie o zmarłego)
	_ft_wit_board()


## Po następnym przystanku, w jeździe: kobieta szuka lekarza.
func _ft_depart() -> void:
	var ft := _ft()
	# życie 0: kobieta pyta w dłuższym przejeździe 5 → 4 (_tick_l0)
	if life0() or ft.is_empty() or String(ft.stage) != "given" or int(ft.arr) < 1:
		return
	_ft_ask()


func _ft_ask() -> void:
	var ft := _ft()
	if ft.is_empty() or String(ft.stage) != "given":
		return
	var r = Game.run
	var cand := []
	var any := []
	for p in r.passengers:
		if pax_special(p) or bool(p.get("traitor", false)) or int(p.get("wagon", 0)) != wagon() or not pax_visible(p):
			continue
		any.append(p)
		if _fem(p):
			cand.append(p)
	if any.size() < 2:
		return
	var w: Dictionary = Rng.pick(cand) if not cand.is_empty() else any[0]
	w.look.gender = "f"
	w.name = Game.make_name("f", int(w.get("no", 0)))
	w.story = true
	w.ftWoman = true
	w.need = null
	w.stow = null
	w.gapa = false
	w.chat = true
	w.chatT = 99999.0
	# autorka (pkt 9): ta pasażerka już nie wraca, więc nie zostaje w puli ludzi (nigdy nie wsiądzie jako zwykła pasażerka)
	people_gone(w)
	any.erase(w)
	# zmarły to zawsze mężczyzna (notatki autorki: „pasażer”, „go”, „jego historię”; myśl t44 „nie na niego”)
	var men := []
	for q in any:
		if not _fem(q):
			men.append(q)
	var dy: Dictionary = Rng.pick(men) if not men.is_empty() else Rng.pick(any)
	if _fem(dy):
		dy.look.gender = "m"
		dy.name = Game.make_name("m", int(dy.get("no", 0)))
	dy.story = true
	dy.need = null
	dy.chat = false
	ft.woman = int(w.id)
	ft.dying = int(dy.id)
	ft.stage = "ask"
	_log(_ft_say("askLog", "Ktoś w wagonie woła: „Czy ktoś widział lekarza?”"), "info")
	_ev("first_test", {"stage": "ask", "pid": int(w.id)})


func _ft_speak(p: Dictionary, out: Dictionary) -> void:
	var ft := _ft()
	out.kind = "story"
	var step := int(p.get("ftStep", 0))
	var dy := _passenger(int(ft.get("dying", 0)))
	var doc: Dictionary = ft.get("doc", {})
	match step:
		0:
			out.text = _ft_say("askF" if bool(doc.get("f", false)) else "ask", "Czy ktoś widział lekarza z walizką?")
			out.options.append({"id": "ft_remember", "label": _ft_say("remember", "Przypominam sobie…"), "ok": true})
		1:
			out.name = String(doc.get("name", "Wspomnienie"))
			out.look = doc.get("look", p.look)
			out.text = _ft_say("memory", "Pamiętasz tę walizkę.")
			out.options.append({"id": "ft_lead", "label": _ft_say("lead", "Prowadź"), "ok": true})
		2:
			if not dy.is_empty():
				out.look = dy.look
				out.name = String(dy.name)
			out.text = _ft_say("leadText", "Na podłodze leży {name}.").replace("{name}", String(dy.get("name", "ktoś")))
			out.options.append({"id": "ft_kneel", "label": _ft_say("kneelF" if _fem(dy) else "kneel", "Uklęknij"), "ok": true})
		_:
			# po śmierci pasażera bez rozmowy (pusty wynik: okno się nie otwiera; autorka: bez opisów, kto co robi)
			out.clear()


func _ft_choose(p: Dictionary, opt: String) -> Dictionary:
	var ft := _ft()
	match opt:
		"ft_remember":
			p.ftStep = 1
		"ft_lead":
			p.ftStep = 2
		"ft_kneel":
			p.ftStep = 3
			p.chat = false
			var r = Game.run
			var dy := _passenger(int(ft.get("dying", 0)))
			var nm := String(dy.get("name", "Pasażer"))
			if not dy.is_empty():
				pax_note(dy, _ft_say("factF" if _fem(dy) else "fact", "Zmarł w wagonie."))
				_ft_witnesses(dy, p)
				people_gone(dy)
				r.passengers.erase(dy)
			ft.stage = "done"
			# odpowiedź autorki: nie lista kolorów, tylko wpis o tym, co się stało (zielona opaska = lekarz)
			var doc: Dictionary = ft.get("doc", {})
			info_unlock("bandGreen", band_vars("lekarz", bool(doc.get("f", false))))
			info_unlock("bandAsk")
			_log(_ft_say("dieLog", "{name} umiera w wagonie.").replace("{name}", nm), "bad")
			_ev("first_test", {"stage": "done"})
			# autorka, 18 grudnia: później można znaleźć zdjęcie dziewczyny, która wygląda dokładnie jak ona (ciekawostka c_ft)
			var fw := _passenger(int(ft.get("woman", 0)))
			if not fw.is_empty():
				_ensure_meta()
				Game.meta.v2.ftLook = (fw.look as Dictionary).duplicate(true)
			# autorka: pierwsza nieufność do kobiety (myśl z doświadczenia zza baru); w samouczku krok „ft44” w _tick_l0
			think("t44")
			Bus.sfx.emit("heartbeat")
			return {"text": _ft_say("die", "{name} przestaje oddychać.").replace("{name}", nm), "close": false}
	return {"text": "", "close": false}


# ---------------------------------------------------------------- pierwszy test: pytanie innych o zmarłego

## Autorka (17 grudnia, pkt 5): pasażer już na peronie szeptał wsiadającym, że coś jest nie tak z tą kobietą;
## mało kto uwierzył. Konduktor najwyżej dowiaduje się tego od pasażerów, gdy pyta innych o zmarłego.
## Przy śmierci gra zapamiętuje zmarłego (meta.v2.ftDead) i tych, którzy wsiadali z nim na tym samym przystanku
## (meta.v2.ftWit, klucz: id). Kobieta też wsiadała na tym peronie (tam ją rozpoznał).
func _ft_witnesses(dy: Dictionary, w: Dictionary) -> void:
	_ensure_meta()
	var bs := int(dy.get("boardS", -999))
	var wit := {}
	for q in Game.run.passengers:
		if int(q.id) == int(dy.id) or int(q.id) == int(w.get("id", -1)) or bool(q.get("ftWoman", false)):
			continue
		if q.has("boardS") and int(q.boardS) == bs:
			wit[str(int(q.id))] = true
	Game.meta.v2.ftDead = {"name": String(dy.get("name", ""))}
	Game.meta.v2.ftWit = wit
	if dy.has("boardS"):
		w.boardS = bs


func ft_rule(key: String, def = null):
	return _rule(["firstTest", key], def)


## Tekst autorki ze story_v2.firstTest jako lista zdań bez pustych (napis albo lista napisów).
func _ft_lines(key: String) -> Array:
	var x = Data.story.get("firstTest", {}).get(key, [])
	var out := []
	for s in (x if typeof(x) == TYPE_ARRAY else [x]):
		if typeof(s) == TYPE_STRING and String(s).strip_edges() != "":
			out.append(String(s))
	return out


## Zdanie z listy w rodzaju mówiącego (jak chat_line); gdy żadne nie pasuje, dowolne.
func _ft_line(key: String, p: Dictionary) -> String:
	var lines := _ft_lines(key)
	if lines.is_empty():
		return ""
	var re := RegEx.new()
	re.compile("łem\\b|łbym\\b" if _fem(p) else "łam\\b|łabym\\b")
	var ok := lines.filter(func(l): return re.search(String(l)) == null)
	return String(Rng.pick(ok if not ok.is_empty() else lines))


## Pytać o zmarłego można od życia firstTest.askLife (w 1. życiu tylko pierwsza nieufność, myśl t44),
## po pierwszym teście i tylko wtedy, gdy autorka wpisała teksty (whoAsk, whisper, whisperNo).
func ft_ask_open() -> bool:
	if Game.meta == null or Game.run == null or life0() or life_no() < int(ft_rule("askLife", 2)):
		return false
	_ensure_meta()
	var dead = Game.meta.v2.get("ftDead")
	if typeof(dead) != TYPE_DICTIONARY or (dead as Dictionary).is_empty():
		return false
	for k in ["whoAsk", "whisper", "whisperNo"]:
		if _ft_lines(k).is_empty():
			return false
	return int(Game.meta.v2.get("ftClue", 0)) < _ft_lines("whisper").size()


func _ft_asked() -> Dictionary:
	_ensure_meta()
	var m: Dictionary = Game.meta.v2
	if typeof(m.get("ftAsked")) != TYPE_DICTIONARY:
		m.ftAsked = {}
	return m.ftAsked


## Wsiadał ze zmarłym na tym samym peronie (i nie wrócił potem z ciemności bez pamięci).
func ft_witness(p: Dictionary) -> bool:
	if Game.meta == null or p.is_empty():
		return false
	var w = Game.meta.v2.get("ftWit")
	return typeof(w) == TYPE_DICTIONARY and (w as Dictionary).has(str(int(p.get("id", -1))))


## Świadkowie, których konduktor jeszcze nie pytał i którzy są w puli (oddani, wyrzuceni i zmarli już nic nie powiedzą).
func _ft_wits_left() -> Array:
	var out := []
	var w = Game.meta.v2.get("ftWit") if Game.meta != null else null
	if not people_on() or typeof(w) != TYPE_DICTIONARY:
		return out
	var P := _people()
	var asked := _ft_asked()
	for key in (w as Dictionary).keys():
		if P.p.has(key) and not asked.has(key):
			out.append(String(key))
	return out


## Przycisk whoAsk w zwykłej rozmowie z „!”: każdego najwyżej raz na grę, najwyżej firstTest.askMax pytań na życie
## (świadek, który wsiadł do wagonu konduktora po to, żeby dało się go zapytać, ma go zawsze) i tylko dopóty,
## dopóki żyje ktoś, kto coś wie. Nie u podszywającego się (jego rozmowa kończy się zdradą).
func ft_ask_ok(p: Dictionary) -> bool:
	if p.is_empty() or not ft_ask_open() or pax_special(p) or p.has("impost") or bool(p.get("ftWoman", false)):
		return false
	if _ft_asked().has(str(int(p.id))) or _ft_wits_left().is_empty():
		return false
	return bool(p.get("ftWitOn", false)) or int(_v().get("ftAsk", 0)) < int(ft_rule("askMax", 2))


func _ft_who_opt(p: Dictionary, out: Dictionary) -> void:
	if ft_ask_ok(p):
		out.options.append({"id": "ft_who", "label": String(_ft_lines("whoAsk")[0]), "ok": true})


## Odpowiedź: świadek mówi zdanie z whisper, inni z whisperNo; po pierwszym szepcie raz myśl whisperThink.
func _ft_who(p: Dictionary) -> Dictionary:
	if not ft_ask_ok(p):
		return {"text": "", "close": true}
	var v = _v()
	_ft_asked()[str(int(p.id))] = true
	v.ftAsk = int(v.get("ftAsk", 0)) + 1
	p.chat = false
	p.erase("ftWitOn")
	var wit := ft_witness(p)
	var m: Dictionary = Game.meta.v2
	# autorka (30 grudnia): konduktor pyta jak detektyw. Każdy świadek mówi następną wskazówkę (w kolejności autorki), bez powtórek.
	var text := _ft_line("whisperNo", p)
	if wit:
		var i := int(m.get("ftClue", 0))
		text = String(_ft_lines("whisper")[mini(i, _ft_lines("whisper").size() - 1)])
		m.ftClue = i + 1
	if wit and not bool(m.get("ftThink", false)):
		m.ftThink = true
		var th := _ft_lines("whisperThink")
		if not th.is_empty():
			if typeof(v.get("thinkQ")) != TYPE_ARRAY:
				v.thinkQ = []
			v.thinkQ.append(String(th[0]))
	_ev("first_test", {"stage": "whisper", "pid": int(p.id), "wit": wit})
	return {"text": text, "close": false}


## Świadkowie prawie nigdy nie trafiają się z „!” w wagonie konduktora, więc od życia firstTest.askLife raz na życie
## jeden z nich (z puli, teraz poza pociągiem) może wsiąść na bezpiecznym przystanku do wagonu konduktora z „!”
## (szansa firstTest.witChance). Tylko gdy nikt inny nie czeka z „!” (pax.chatOpen) i jest wolne miejsce na widoku.
func _ft_wit_board() -> void:
	var r = Game.run
	var v = _v()
	if v == null or String(r.get("phase", "")) != "stop" or bool(v.get("ftWitDone", false)) or sleeping() or not ft_ask_open():
		return
	if r.passengers.size() >= int(Game.S.capacity):
		return
	var w := wagon()
	var used := {}
	var open_n := 0
	for q in r.passengers:
		if int(q.get("wagon", 0)) == w:
			used[int(q.get("seat", -1))] = true
		if bool(q.get("chat", false)) and not bool(q.get("bear", false)) and not bool(q.get("lady", false)):
			open_n += 1
	var seat := 0
	while used.has(seat):
		seat += 1
	if open_n >= int(pax_rule("chatOpen", 1)) or seat >= seats_per_wagon():
		return
	var P := _people()
	var here := _present_ids()
	var cand := []
	for key in _ft_wits_left():
		var rec: Dictionary = P.p[key]
		if not here.has(key) and not rec.has("darkBack") and not bool(rec.get("traitor", false)):
			cand.append(rec)
	if cand.is_empty() or not Rng.chance(float(ft_rule("witChance", 0.12))):
		return
	var p := _people_back(Rng.pick(cand))
	p.boardS = int(r.stats.get("stations", 0))
	p.gapa = false
	# rozmowa z „!” ma być zwykłą rozmową (z pytaniem o zmarłego), nie ciekawostką
	p.curioDone = true
	if p.has("stopH") and pax_dest(p) == _here_stop():
		p.toWork = not bool(p.get("toWork", true))
	p.wagon = w
	p.seat = seat
	p.chat = true
	p.chatT = float(ft_rule("witChat", 50.0))
	p.ftWitOn = true
	r.passengers.append(p)
	board_tickets([p.id])
	v.ftWitDone = true
	_ev("first_test", {"stage": "witness", "pid": int(p.id)})


## Kto wrócił z ciemności, nie pamięta (autorka), więc nie pamięta też peronu, na którym wsiadał ze zmarłym.
func _ft_wit_forget(p: Dictionary) -> void:
	if Game.meta == null or typeof(Game.meta.get("v2")) != TYPE_DICTIONARY:
		return
	var w = Game.meta.v2.get("ftWit")
	if typeof(w) == TYPE_DICTIONARY:
		(w as Dictionary).erase(str(int(p.get("id", -1))))


# ---------------------------------------------------------------- podróżnik (Prompt 8)

## Podróżnik to rodzaj pasażera (plecak, karimata, lina). Idzie w nieznane za przystankiem, szybko załatwia,
## czego ktoś szuka, i wraca. Konduktor może u niego zamówić rzecz: płaci towarem, który zdobył albo zbudował
## (podróżnik musi się zgodzić), albo na kredyt (podróżnik wraca po zapłatę po kilku przystankach).
## Kto nie odda obiecanego: 50% podróżnik mówi liczbę i na następnym przystanku dwie kości muszą dać tyle albo więcej,
## 50% podróżnik bierze coś innego, co konduktor zdobył (konduktor wybiera co). Ceny rosną razem z grą.

func tv_rule(key: String, def = null):
	return _rule(["traveler", key], def)


func _tv_say(key: String, fallback: String) -> String:
	return _say(["traveler", key], fallback)


func _tv() -> Dictionary:
	var v = _v()
	if not v.has("tv") or typeof(v.tv) != TYPE_DICTIONARY:
		v.tv = {"orders": [], "oid": 0}
	return v.tv


func is_traveler(p: Dictionary) -> bool:
	return String(p.get("job", "")) == "podroznik"


## Podróżnicy pojawiają się dopiero od `traveler.firstStation` w pętli.
func traveler_ok() -> bool:
	return Game.run != null and life_ok("traveler") and int(Game.run.get("station", 0)) >= int(tv_rule("firstStation", 15))


func _stops_word(n: int) -> String:
	if n == 1:
		return "1 przystanek"
	var m10 := n % 10
	var m100 := n % 100
	if m10 >= 2 and m10 <= 4 and (m100 < 12 or m100 > 14):
		return "%d przystanki" % n
	return "%d przystanków" % n


## Ceny rosną razem z grą (przejechane przystanki i podróże), nie są stałe.
func tv_growth() -> float:
	var r = Game.run
	if r == null:
		return 1.0
	return 1.0 + float(tv_rule("growthStation", 0.03)) * int(r.stats.get("stations", 0)) + float(tv_rule("growthJourney", 0.5)) * maxi(0, int(r.journey) - 1)


func tv_price(base: float) -> int:
	return maxi(1, int(ceil(base * float(tv_rule("priceMul", 2.5)) * tv_growth())))


## Wartość towaru, którym można płacić (zbudowany albo znaleziony). Protezy i części dopiero po odblokowaniu.
func tv_value(item: String) -> float:
	var vals: Dictionary = tv_rule("values", {})
	if not vals.has(item):
		return 0.0
	var lock: Dictionary = tv_rule("locked", {})
	if lock.has(item) and mu(String(lock[item])) <= 0:
		return 0.0
	return float(vals[item])


func tv_have(item: String) -> float:
	var v = _v()
	if _rule(["meds", item]) != null:
		return float(v.meds.get(item, 0))
	return _have_n(item)


func _tv_take(item: String, n: float) -> void:
	var v = _v()
	if _rule(["meds", item]) != null:
		v.meds[item] = maxi(0, int(v.meds.get(item, 0)) - int(n))
	elif Data.items.has(item):
		Game.add(item, -n)
	else:
		Ext._inv_take(item, n)


## Czym można pokryć wartość `value`: [{item, name, have, value, n}] (n sztuk jednego towaru), najtańsze najpierw.
func tv_goods(value: float, refused: Dictionary = {}) -> Array:
	var out := []
	for k in tv_rule("values", {}).keys():
		var item := String(k)
		var iv := tv_value(item)
		if iv <= 0.0 or refused.has(item):
			continue
		var n := maxi(1, int(ceil(value / iv - 0.0001)))
		var have := tv_have(item)
		if have >= float(n):
			out.append({"item": item, "name": item_name(item), "have": int(floor(have)), "value": iv, "n": n})
	out.sort_custom(func(a, b): return float(a.n) * float(a.value) < float(b.n) * float(b.value))
	return out


## Co podróżnik może przynieść (2–3 rzeczy, losowane raz na rozmowę): [{item, n, base}].
func _tv_stock(p: Dictionary) -> Array:
	if typeof(p.get("tvStock")) == TYPE_ARRAY and not (p.tvStock as Array).is_empty():
		return p.tvStock
	var pool: Array = (tv_rule("stock", []) as Array).duplicate()
	pool.append_array(suitcase_traveler_pool())
	var nn: Array = tv_rule("stockN", [2, 3])
	var want := Rng.irange(int(nn[0]), int(nn[1]))
	var out := []
	while out.size() < want and not pool.is_empty():
		var idx := int(Rng.weighted(range(pool.size()), func(i): return float(pool[i].get("w", 1.0))))
		var d: Dictionary = pool[idx]
		pool.remove_at(idx)
		var n := Rng.irange(int(d.n[0]), int(d.n[1]))
		out.append({"item": String(d.item), "n": n, "base": float(d.price) * n})
	p.tvStock = out
	return out


## Na kredyt podróżnik chce towaru, który widzi u konduktora (albo płyt z pieca), z narzutem.
func tv_promise(price: float) -> Dictionary:
	var best := "plyty"
	var best_v := -1.0
	for k in tv_rule("promise", ["plyty"]):
		var item := String(k)
		var iv := tv_value(item)
		if iv <= 0.0:
			continue
		var have_v := tv_have(item) * iv
		if have_v > best_v:
			best_v = have_v
			best = item
	var val := price * float(tv_rule("loanMul", 1.3))
	return {"item": best, "n": maxi(1, int(ceil(val / maxf(0.1, tv_value(best)) - 0.0001)))}


func _promise_text(o: Dictionary) -> String:
	var pr: Dictionary = o.get("promise", {})
	if pr.is_empty():
		return ""
	return "%s ×%d" % [item_name(String(pr.item)), int(pr.n)]


func tv_orders() -> Array:
	return _tv().orders


func _tv_order_of(p: Dictionary) -> Dictionary:
	var oid := int(p.get("tvOid", -1))
	if oid < 0:
		return {}
	for o in _tv().orders:
		if int(o.oid) == oid:
			return o
	return {}


func _tv_new_order(p: Dictionary, e: Dictionary, promise: Dictionary) -> Dictionary:
	var tv := _tv()
	tv.oid = int(tv.oid) + 1
	var trip: Array = tv_rule("trip", [1, 2])
	var o := {"oid": int(tv.oid), "item": String(e.item), "n": int(e.n), "base": float(e.base), "name": String(p.name),
		"look": (p.look as Dictionary).duplicate(true), "f": _fem(p), "home": String(p.get("home", "")), "no": int(p.get("no", 0)), "age": int(p.get("age", 30)), "stage": "leaving", "trip": Rng.irange(int(trip[0]), int(trip[1])),
		"back": -1, "due": -1, "waitS": -1, "paid": promise.is_empty(), "promise": promise}
	tv.orders.append(o)
	p.tvOid = int(o.oid)
	p.tvKeep = true
	p.tvStep = ""
	p.chat = false
	p.tvStock = []
	_ev("traveler", {"stage": "order", "oid": int(o.oid)})
	return o


## Podróżnik w wagonie (z wykrzyknikiem albo w trakcie interesu).
func _tv_aboard() -> bool:
	for p in Game.run.passengers:
		if is_traveler(p) and (bool(p.get("chat", false)) or bool(p.get("tvKeep", false))):
			return true
	return false


func _tv_speak(p: Dictionary, out: Dictionary) -> void:
	out.kind = "traveler"
	var o := _tv_order_of(p)
	var st := String(o.get("stage", ""))
	if st == "due":
		var pr: Dictionary = o.promise
		out.text = _tv_say("due", "„Przyszedłem po swoje: {promise}.”").replace("{promise}", _promise_text(o))
		out.options.append({"id": "tv_repay", "label": "Oddaj: %s" % _promise_text(o), "ok": tv_have(String(pr.item)) >= float(pr.n)})
		out.options.append({"id": "tv_cant", "label": "Nie mam", "ok": true})
		return
	if st == "take":
		var val := float(o.get("takeV", 1.0))
		out.text = _tv_say("take", "„Wezmę coś innego, wartego {value}. Ty wybierasz.”").replace("{value}", str(int(val)))
		for g in tv_goods(val).slice(0, 5):
			out.options.append({"id": "tv_take_" + String(g.item), "label": "Oddaj: %s ×%d" % [String(g.name), int(g.n)], "ok": true})
		return
	if st == "leaving":
		out.text = _tv_say("agree", "„Wysiadam na najbliższym przystanku. Wrócę za {k}.”").replace("{k}", _stops_word(int(o.trip)))
		out.options.append({"id": "close", "label": "Zamknij", "ok": true})
		return
	var stock := _tv_stock(p)
	var pick := int(p.get("tvPick", -1))
	if String(p.get("tvStep", "")) == "pay" and pick >= 0 and pick < stock.size():
		var e: Dictionary = stock[pick]
		var price := tv_price(float(e.base))
		out.text = _tv_say("order", "„{item} ×{n}? Kosztuje tyle, co towar wart {value}. Czym płacisz?”").replace("{item}", item_name(String(e.item))).replace("{n}", str(int(e.n))).replace("{value}", str(price))
		var goods := tv_goods(float(price), p.get("tvNo", {}))
		if goods.is_empty():
			out.text += "\n" + _tv_say("noGoods", "Nie masz niczego, co mogłoby to pokryć. Zostaje kredyt.")
		for g in goods.slice(0, 4):
			out.options.append({"id": "tv_pay_" + String(g.item), "label": "Daj: %s ×%d" % [String(g.name), int(g.n)], "ok": true})
		var pr2 := tv_promise(float(price))
		out.options.append({"id": "tv_credit", "label": "Na kredyt (potem %s ×%d)" % [item_name(String(pr2.item)), int(pr2.n)], "ok": true})
		out.options.append({"id": "tv_back", "label": "Wróć", "ok": true})
		return
	out.text = _tv_say("greetF" if _fem(p) else "greet", "„Przynoszę to, czego ludzie szukają. Czego szukasz ty?”")
	for i in stock.size():
		var e2: Dictionary = stock[i]
		out.options.append({"id": "tv_order_%d" % i, "label": "%s ×%d (%d)" % [item_name(String(e2.item)), int(e2.n), tv_price(float(e2.base))], "ok": true})
	out.options.append({"id": "close", "label": "Innym razem", "ok": true})


func _tv_choose(p: Dictionary, opt: String) -> Dictionary:
	var o := _tv_order_of(p)
	if opt == "tv_repay":
		if o.is_empty():
			return {"text": "", "close": true}
		var pr: Dictionary = o.promise
		if tv_have(String(pr.item)) < float(pr.n):
			return {"text": "Nie masz tyle.", "close": false}
		_tv_take(String(pr.item), float(pr.n))
		o.stage = "done"
		Bus.sfx.emit("coin")
		return {"text": _tv_say("repay", "Bierze swoje. „Uczciwie.”"), "close": true}
	if opt == "tv_cant":
		if o.is_empty():
			return {"text": "", "close": true}
		return _tv_penalty(o, false)
	if opt.begins_with("tv_take_"):
		if o.is_empty():
			return {"text": "", "close": true}
		var item := opt.trim_prefix("tv_take_")
		for g in tv_goods(float(o.get("takeV", 1.0))):
			if String(g.item) == item:
				_tv_take(item, float(g.n))
				o.stage = "done"
				return {"text": _tv_say("taken", "Bierze: {item} ×{n}.").replace("{item}", String(g.name)).replace("{n}", str(int(g.n))), "close": true}
		return {"text": "Nie masz tyle.", "close": false}
	var stock := _tv_stock(p)
	if opt.begins_with("tv_order_"):
		p.tvPick = int(opt.trim_prefix("tv_order_"))
		p.tvStep = "pay"
		return {"text": "", "close": false}
	if opt == "tv_back":
		p.tvStep = ""
		return {"text": "", "close": false}
	var pick := int(p.get("tvPick", -1))
	if pick < 0 or pick >= stock.size():
		return {"text": "", "close": true}
	var e: Dictionary = stock[pick]
	var price := tv_price(float(e.base))
	if opt == "tv_credit":
		var pr2 := tv_promise(float(price))
		var oc := _tv_new_order(p, e, pr2)
		return {"text": _tv_say("credit", "„Wrócę z tym za {k}. Potem przyjdę po zapłatę: {promise}.”").replace("{k}", _stops_word(int(oc.trip))).replace("{promise}", _promise_text(oc)), "close": true}
	if opt.begins_with("tv_pay_"):
		var item2 := opt.trim_prefix("tv_pay_")
		var g2 := {}
		for g in tv_goods(float(price), p.get("tvNo", {})):
			if String(g.item) == item2:
				g2 = g
		if g2.is_empty():
			return {"text": "Nie masz tyle.", "close": false}
		# podróżnik nie zawsze się zgadza: odrzucony towar pamięta do końca rozmowy
		if not Rng.chance(float(tv_rule("agree", 0.6))):
			if typeof(p.get("tvNo")) != TYPE_DICTIONARY:
				p.tvNo = {}
			p.tvNo[item2] = true
			return {"text": _tv_say("refuse", "„Tego nie wezmę.”"), "close": false}
		_tv_take(item2, float(g2.n))
		var op := _tv_new_order(p, e, {})
		Bus.sfx.emit("coin")
		return {"text": _tv_say("agree", "„Wysiadam na najbliższym przystanku. Wrócę za {k}.”").replace("{k}", _stops_word(int(op.trip))), "close": true}
	return {"text": "", "close": true}


## Kara za nieoddany dług: 50% liczba na dwie kości, 50% podróżnik bierze coś innego (wybiera konduktor).
## auto = gracz nie porozmawiał: podróżnik sam bierze najtańszą rzecz, która pokrywa dług.
func _tv_penalty(o: Dictionary, auto: bool) -> Dictionary:
	var val := float(tv_price(float(o.base))) * float(tv_rule("loanMul", 1.3))
	o.takeV = ceilf(val)
	var goods := tv_goods(float(o.takeV))
	if Rng.chance(0.5) or goods.is_empty():
		return {"text": _tv_curse(o), "close": true}
	if auto:
		var g: Dictionary = goods[0]
		_tv_take(String(g.item), float(g.n))
		o.stage = "done"
		var t := _tv_say("autoTaken", "{name} sam bierze: {item} ×{n}.").replace("{name}", String(o.name)).replace("{item}", String(g.name)).replace("{n}", str(int(g.n)))
		_log(t, "bad")
		return {"text": t, "close": true}
	o.stage = "take"
	return {"text": "", "close": false}


## Waga liczby, którą mówi podróżnik: na początku każda tak samo prawdopodobna,
## drzewko obniża szanse wysokich liczb.
func tv_curse_weights() -> Dictionary:
	var C: Dictionary = tv_rule("curse", {})
	var lo := int(C.get("min", 2))
	var hi := int(C.get("max", 12))
	var lv := float(mu("v_traveler"))
	var step := float(C.get("step", 0.35))
	var out := {}
	for n in range(lo, hi + 1):
		out[n] = 1.0 / (1.0 + step * lv * float(n - lo))
	return out


func tv_curse_number() -> int:
	var w := tv_curse_weights()
	return int(Rng.weighted(w.keys(), func(n): return float(w[n])))


func _tv_curse(o: Dictionary) -> String:
	var v = _v()
	var n := tv_curse_number()
	v.curse = {"n": n, "name": String(o.get("name", ""))}
	o.stage = "done"
	_log(_tv_say("curseLog", "Podróżnik powiedział: {n}.").replace("{n}", str(n)), "bad")
	_ev("traveler", {"stage": "curse", "n": n})
	Bus.sfx.emit("bad")
	return _tv_say("curse", "„{n}”, mówi tylko.").replace("{n}", str(n))


func curse_n() -> int:
	var v = _v()
	if v == null or typeof(v.get("curse")) != TYPE_DICTIONARY or (v.curse as Dictionary).is_empty():
		return 0
	return int(v.curse.n)


## Następny przystanek: dwie kości. Mniej niż liczba podróżnika oznacza śmierć (chwilę później, żeby było widać rzut).
func _tv_roll() -> void:
	var v = _v()
	var n := curse_n()
	if n <= 0:
		return
	var a := Rng.irange(1, 6)
	var b := Rng.irange(1, 6)
	var ok := a + b >= n
	v.curse = {}
	v.curseRoll = {"a": a, "b": b, "n": n, "ok": ok}
	var text := _tv_say("curseRoll", "Kości: {a} i {b}, razem {sum}. Podróżnik powiedział {n}.").replace("{a}", str(a)).replace("{b}", str(b)).replace("{sum}", str(a + b)).replace("{n}", str(n))
	text += " " + (_tv_say("curseOk", "Przeżyłeś.") if ok else _tv_say("curseBad", "To za mało."))
	_ev("curse", {"a": a, "b": b, "n": n, "ok": ok, "text": text})
	Bus.sfx.emit("dice")
	if not ok:
		v.curseDie = float(_rule(["traveler", "curse", "delay"], 2.5))
	else:
		tale("dice")


## Wołane z Game.tick także u demona (zwykły czas wtedy stoi).
func tick_curse(real: float) -> void:
	var v = _v()
	if v == null or float(v.get("curseDie", 0.0)) <= 0.0:
		return
	v.curseDie = float(v.curseDie) - real
	if float(v.curseDie) <= 0.0:
		v.curseDie = 0.0
		Game.die("traveler")


## Podróżnik przychodzi po zapłatę: wsiada na przystanku z wykrzyknikiem.
func _tv_board_due(o: Dictionary) -> bool:
	var r = Game.run
	if r.passengers.size() >= int(Game.S.capacity):
		return false
	var p := Game.make_passenger("podroznik", false)
	p.name = String(o.name)
	p.look = (o.look as Dictionary).duplicate(true)
	if String(o.get("home", "")) != "":
		p.home = String(o.home)
	p.no = int(o.get("no", p.no))
	p.age = int(o.get("age", p.age))
	p.tvOid = int(o.oid)
	p.tvKeep = true
	p.gapa = false
	p.liar = false
	p.chat = true
	p.chatT = 99999.0
	place(p)
	r.passengers.append(p)
	o.stage = "due"
	o.waitS = int(r.stats.get("stations", 0))
	_log(_tv_say("dueLog", "{name}: „Przyszedłem po swoje.”").replace("{name}", String(p.name)), "bad")
	_ev("traveler", {"stage": "due", "oid": int(o.oid), "pid": int(p.id)})
	return true


## Gracz nie porozmawiał z podróżnikiem do następnego przystanku: rozliczenie bez pytania.
func _tv_auto(o: Dictionary) -> void:
	var st := String(o.stage)
	if st == "due":
		var pr: Dictionary = o.promise
		if tv_have(String(pr.item)) >= float(pr.n):
			_tv_take(String(pr.item), float(pr.n))
			o.stage = "done"
			_log(_tv_say("autoTaken", "{name} sam bierze: {item} ×{n}.").replace("{name}", String(o.name)).replace("{item}", item_name(String(pr.item))).replace("{n}", str(int(pr.n))), "info")
			return
		var res := _tv_penalty(o, true)
		if String(o.stage) != "done":
			o.stage = "done"
		if String(res.get("text", "")) != "" and curse_n() > 0:
			_ev("traveler", {"stage": "curse", "n": curse_n(), "text": String(res.text)})
	elif st == "take":
		var goods := tv_goods(float(o.get("takeV", 1.0)))
		if goods.is_empty():
			var t := _tv_curse(o)
			_ev("traveler", {"stage": "curse", "n": curse_n(), "text": t})
			return
		var g: Dictionary = goods[0]
		_tv_take(String(g.item), float(g.n))
		o.stage = "done"
		_log(_tv_say("autoTaken", "{name} sam bierze: {item} ×{n}.").replace("{name}", String(o.name)).replace("{item}", String(g.name)).replace("{n}", str(int(g.n))), "bad")


## Na bezpiecznym przystanku: podróżnicy wysiadają na wyprawę, wracają z towarem albo po zapłatę,
## czasem wsiada nowy, a ci w wagonie załatwiają pasażerom to, czego szukali.
func _tv_stop() -> void:
	var r = Game.run
	var tv := _tv()
	var now := int(r.stats.get("stations", 0))
	for i in range(r.passengers.size() - 1, -1, -1):
		var p: Dictionary = r.passengers[i]
		if not bool(p.get("tvKeep", false)):
			continue
		var o := _tv_order_of(p)
		var st := String(o.get("stage", "done"))
		if st == "leaving":
			o.stage = "away"
			o.back = now + int(o.trip)
			r.passengers.remove_at(i)
			_log(_tv_say("leave", "{name} wysiada.").replace("{name}", String(p.name)), "info")
		elif st == "due" or st == "take":
			if now > int(o.get("waitS", now)):
				_tv_auto(o)
				r.passengers.remove_at(i)
		else:
			r.passengers.remove_at(i)
	for o in tv.orders:
		var st2 := String(o.stage)
		if st2 == "away" and now >= int(o.back):
			if not _give(String(o.item), float(o.n)):
				continue
			var line := _tv_say("back", "{name} wraca z wyprawy. Oddaje ci: {item} ×{n}.").replace("{name}", String(o.name)).replace("{item}", item_name(String(o.item))).replace("{n}", str(int(o.n)))
			if bool(o.paid):
				o.stage = "done"
			else:
				var loan: Array = tv_rule("loan", [3, 5])
				var k := Rng.irange(int(loan[0]), int(loan[1]))
				o.due = now + k
				o.stage = "owed"
				line += " " + _tv_say("backCredit", "„Po swoje przyjdę za {k}: {promise}.”").replace("{k}", _stops_word(k)).replace("{promise}", _promise_text(o))
			_log(line, "good")
			_ev("traveler", {"stage": "back", "oid": int(o.oid)})
			Bus.sfx.emit("coin")
		elif st2 == "owed" and now >= int(o.due):
			_tv_board_due(o)
	# rozliczone zamówienia znikają
	for j in range(tv.orders.size() - 1, -1, -1):
		if String(tv.orders[j].stage) == "done":
			tv.orders.remove_at(j)
	# nowy podróżnik (na razie losowo)
	if life_ok("traveler") and int(r.station) >= int(tv_rule("firstStation", 15)) and not _tv_aboard() and Rng.chance(float(tv_rule("appear", 0.22))):
		tv_board()
	_tv_barter()


## Wsiada podróżnik z wykrzyknikiem nad głową. Zwraca jego id albo -1.
func tv_board() -> int:
	var r = Game.run
	if Game.add_passengers(1, "podroznik") <= 0:
		return -1
	var q: Dictionary = r.passengers[r.passengers.size() - 1]
	q.chat = true
	q.chatT = float(tv_rule("chatT", 150))
	q.gapa = false
	_log(_tv_say("board", "Podróżnik z wypchanym plecakiem."), "info")
	_ev("traveler", {"stage": "board", "pid": int(q.id)})
	return int(q.id)


## Podróżnik w wagonie przynosi komuś to, czego szukał, za obietnicę (prośba znika).
func _tv_barter() -> void:
	var r = Game.run
	for q in r.passengers:
		if not is_traveler(q) or bool(q.get("tvKeep", false)) or bool(q.get("traitor", false)):
			continue
		if not Rng.chance(float(tv_rule("barter", 0.35))):
			continue
		var want := []
		for x in r.passengers:
			if x.need != null and String(x.need.get("kind", "")) == "" and not bool(x.need.get("lie", false)) and int(x.id) != int(q.id):
				want.append(x)
		if want.is_empty():
			return
		var w: Dictionary = Rng.pick(want)
		var item := Data.item_name(String(w.need.item))
		w.need = null
		_log(_tv_say("barter", "{tv} → {name}: {item}.").replace("{tv}", String(q.name)).replace("{name}", String(w.name)).replace("{item}", item), "info")
		_ev("traveler", {"stage": "barter", "pid": int(w.id)})
		return


## Autorka, 25 grudnia: mężczyzna w niedźwiedzim polarze PRZED pierwszym przystankiem z demonem. W 1. życiu pociąg
## jedzie 4 → 3 → 2 → 3 → 4 → 5 (Bone Station), więc wsiada na 3. przystanku licznika (Glass Gardens, zwykły).
const BEAR_STATION := 3
const MARKS := ["liar", "traitor", "useful"]


func pax_rule(key: String, def = null):
	return _rule(["pax", key], def)


func _pax_say(path: Array, fallback: String) -> String:
	return _say(["pax"] + path, fallback)


func _fem(p: Dictionary) -> bool:
	return String(p.get("look", {}).get("gender", "m")) == "f"


func job_name(job: String, cap := false) -> String:
	if job == "pomocnik":
		return "Pomocnik" if cap else "bez fachu"
	return String(Data.jobs.get(job, {}).get("name", job))


## Cechy pasażera, których nie widać od razu: kłamstwo w prośbach zależy od fachu i strony, z której ktoś pochodzi.
func decorate_pax(p: Dictionary) -> void:
	if not p.has("marks") or typeof(p.marks) != TYPE_DICTIONARY:
		p.marks = {}
	if not p.has("liar"):
		p.liar = Rng.chance(liar_chance(p))
	if not p.has("empathy"):
		p.empathy = Rng.chance(float(ally_rule("empathy", 0.34)))
	# Prompt 12 i odpowiedź autorki: zwykły stres (o życie, z podróży, inne myśli); zwierzę nie odróżnia go od strachu kłamcy
	if not p.has("stressN"):
		p.stressN = Rng.chance(float(_rule(["pet", "stressNormal"], 0.35)))
	# Dojazd (Prompt 32): każdy ma swój przystanek domu i pracy i zawsze na nich wsiada i wysiada. Gapowicz wiadomy od wejścia.
	if not p.has("boardS"):
		p.boardS = int(Game.run.stats.get("stations", 0)) if Game.run != null else 0
	if not p.has("stopH"):
		_set_commute(p, _here_stop(), true)
	if not p.has("gapa"):
		p.gapa = Rng.chance(float(pax_rule("stowBoard", 0.08)))
	# Podróżnik wygląda jak podróżnik: plecak, karimata, lina
	if is_traveler(p) and typeof(p.get("look")) == TYPE_DICTIONARY:
		p.look.gear = 1
	if typeof(p.get("look")) == TYPE_DICTIONARY and not p.look.has("bag"):
		give_luggage(p)


func liar_chance(p: Dictionary) -> float:
	var L: Dictionary = pax_rule("liars", {})
	var c := float(L.get("base", 0.06))
	c += float(L.get("jobs", {}).get(String(p.get("job", "")), 0.0))
	c += float(L.get("factions", {}).get(pax_faction(p), 0.0))
	# odpowiedź autorki: pod koniec gry coraz więcej ataków (także kłamców)
	return clampf(c * end_attack_mul(), 0.0, 0.85)


func pax_faction(p: Dictionary) -> String:
	return Ext.faction_of(String(p.get("home", "")))


## Frakcję pasażera zna się tylko z rozmowy z nim.
func faction_known(p: Dictionary) -> bool:
	return bool(p.get("spoke", false))


func faction_name(fid: String) -> String:
	if fid == "":
		return ""
	return String(Data.find_by_id(Data.x.get("factions", []), fid).get("name", fid))


func _place_info(id: String) -> Dictionary:
	var idx: Dictionary = Data.x.get("place_index", {})
	return idx[id] if idx.has(id) else {}


func style_text(look: Dictionary) -> String:
	var st: Array = Data.story.get("pax", {}).get("styles", [])
	if st.is_empty():
		return ""
	return String(st[clampi(int(look.get("era", 0)), 0, st.size() - 1)])


## Odpowiedź autorki: charakterystyczne szczegóły, żeby odróżniać osoby (to, co widać na postaci:
## włosy, okulary, broda, nakrycie głowy, bagaż). Słowa w story_v2.pax.details.
func look_details(look: Dictionary) -> String:
	var D: Dictionary = Data.story.get("pax", {}).get("details", {})
	if D.is_empty() or look.is_empty():
		return ""
	var out := PackedStringArray()
	var hair: Array = D.get("hair", [])
	var hi := int(look.get("hair", -1))
	if hi >= 0 and hi < hair.size():
		out.append(String(hair[hi]))
	if int(look.get("glasses", 0)) > 0:
		out.append(String(D.get("glasses", "")))
	if int(look.get("beard", 0)) > 0:
		out.append(String(D.get("beard", "")))
	var marks: Array = D.get("marks", [])
	var mk := int(look.get("marks", 0))
	for i in mini(marks.size(), Sprites.MARKS.size()):
		if (mk >> i) & 1 == 1:
			out.append(String(marks[i]))
	var hats: Array = D.get("hat", [])
	var ht := int(look.get("hat", -1))
	if ht >= 0 and ht < hats.size():
		out.append(String(hats[ht]))
	var bags: Array = D.get("bag", [])
	var bg := int(look.get("bag", 0))
	if bg > 0 and bg < bags.size():
		out.append(String(bags[bg]))
	var words := PackedStringArray()
	for w in out:
		if w != "":
			words.append(w)
	if words.is_empty():
		return ""
	return "%s %s." % [String(D.get("head", "")), ", ".join(words)]


## 0 młody, 1 w średnim wieku, 2 stary (do filtrów przy daninie)
func age_group(p: Dictionary) -> int:
	return clampi(int(p.get("look", {}).get("age", 1)), 0, 2)


func useful(p: Dictionary) -> bool:
	if bool(p.get("marks", {}).get("useful", false)):
		return true
	var u: Array = pax_rule("useful", [])
	return u.has(String(p.get("job", "")))


func pax_visible(p: Dictionary) -> bool:
	return int(p.get("seat", -1)) < seats_per_wagon() and int(p.get("wagon", 0)) < wagons()


## Na przystanku ludzie z tłoku zajmują zwolnione miejsca.
func compact_seats() -> void:
	var r = Game.run
	var vis := seats_per_wagon()
	var n := wagons()
	# wagon, którego już nie ma (mniejsza pojemność), oddaje ludzi do pozostałych
	for p in r.passengers:
		if int(p.get("wagon", 0)) >= n:
			p.wagon = -1
	for p in r.passengers:
		if int(p.get("wagon", 0)) < 0:
			place(p)
	for w in n:
		var used := {}
		var hidden := []
		for p in r.passengers:
			if int(p.get("wagon", 0)) != w:
				continue
			if int(p.seat) < vis:
				used[int(p.seat)] = true
			else:
				hidden.append(p)
		var s := 0
		for p in hidden:
			while used.has(s):
				s += 1
			if s >= vis:
				break
			p.seat = s
			used[s] = true


# ---------------------------------------------------------------- dziennik: pasażerowie

func pax_describe(p: Dictionary) -> String:
	if bool(p.get("bear", false)):
		return _pax_say(["bear", "journalYes" if bool(Game.meta.v2.get("watch", false)) else "journal"], "Mężczyzna w niedźwiedzim polarze.")
	var f := _fem(p)
	var ages: Array = Data.story.get("pax", {}).get("ageF" if f else "age", [])
	var a := age_group(p)
	var parts := PackedStringArray()
	# imię (numer) stoi w nagłówku wpisu, więc opis zaczyna się od wieku
	var ag := String(ages[a]) if ages.size() > a else ""
	parts.append(("%s, ok. %d l." % [ag.left(1).to_upper() + ag.substr(1), int(p.get("age", 30))]) if ag != "" else "Ok. %d l." % int(p.get("age", 30)))
	var st := style_text(p.get("look", {}))
	if st != "":
		parts.append("Nosi " + st + ".")
	var det := look_details(p.get("look", {}))
	if det != "":
		parts.append(det)
	parts.append("Fach: %s." % job_name(String(p.get("job", "pomocnik"))))
	if String(p.get("job", "")) == "lowca":
		parts.append(_pax_say(["trade", "hunter"], "Łowca: mięso z peronów."))
	var pl := _place_info(String(p.get("home", "")))
	if not pl.is_empty():
		var fac := faction_name(String(pl.get("faction", "")))
		parts.append("Pochodzi stąd: %s, %s%s." % [String(pl.name), String(pl.get("where", "")), (" (frakcja %s)" % fac) if fac != "" else ""])
	return " ".join(parts)


## Odpowiedź autorki: to, co mówią pasażerowie, trafia do dziennika tylko przyciskiem „Dodaj do notatnika”
## (gdy dziennik jest odblokowany). Późniejsze zdarzenia dopisują się tylko do istniejących wpisów.
func _note_btn(p: Dictionary, out: Dictionary) -> void:
	if bool(p.get("scientist", false)) or not journal_pax_open():
		return
	out.noteBtn = true
	# podszywający się wygląda jak sojusznik, więc i przycisk jest jak u sojusznika
	out.noted = pax_noted(p) or p.has("impost")


func pax_noted(p: Dictionary) -> bool:
	var v = _v()
	return v != null and typeof(v.get("paxLog")) == TYPE_DICTIONARY and v.paxLog.has(str(int(p.get("id", -1))))


func pax_entry(p: Dictionary) -> Dictionary:
	var v = _v()
	if v == null or typeof(v.get("paxLog")) != TYPE_DICTIONARY:
		return {}
	return v.paxLog.get(str(int(p.get("id", -1))), {})


## Odpowiedź autorki: zdjęcie zapisuje, jak pasażer wygląda i skąd jest, i wkleja się do jego wpisu
## (wpis powstaje, jeśli go nie było). Pasażer zostaje w pociągu.
func pax_photo(p: Dictionary) -> void:
	if not pax_noted(p):
		pax_note_add(p.get("id", -1))
	else:
		pax_note(p)
	var e := pax_entry(p)
	if e.is_empty():
		return
	e.photo = (p.get("look", {}) as Dictionary).duplicate(true)
	e.photoBg = portrait_bg(p)
	var v = _v()
	v.markSeq = int(v.get("markSeq", 0)) + 1
	_ev("photo", {"pid": int(p.id)})


func pax_note_add(pid) -> bool:
	var p := _passenger(pid)
	if p.is_empty() or not journal_pax_open():
		return false
	var fact := _tv_say("factF" if _fem(p) else "fact", "Podróżnik.") if is_traveler(p) else ""
	pax_note(p, fact, true)
	_fac_note(p)
	Bus.sfx.emit("card")
	return pax_noted(p)


## Wpis do dziennika: tworzy go tylko przycisk (create = true); zdarzenia dopisują fakty do istniejących wpisów.
func pax_note(p: Dictionary, fact: String = "", create: bool = false) -> void:
	if p.is_empty() or bool(p.get("scientist", false)) or not journal_pax_open():
		return
	var v = _v()
	if v == null:
		return
	if not v.has("paxLog") or typeof(v.paxLog) != TYPE_DICTIONARY:
		v.paxLog = {}
	var key := str(int(p.id))
	var fresh: bool = not v.paxLog.has(key)
	if fresh and not create:
		return
	var e: Dictionary = v.paxLog.get(key, {"facts": []})
	e.pid = int(p.id)
	e.name = String(p.name)
	e.look = (p.get("look", {}) as Dictionary).duplicate()
	e.job = String(p.get("job", ""))
	e.text = pax_describe(p)
	e.heard = int(p.get("heard", 0))
	v.paxSeq = int(v.get("paxSeq", 0)) + 1
	e.seq = int(v.paxSeq)
	var facts: Array = e.get("facts", [])
	if fact != "" and not facts.has(fact):
		facts.append(fact)
	e.facts = facts
	v.paxLog[key] = e
	if fresh:
		_ev("paxlog", {"pid": int(p.id)})
	Demon.on_notebook()


## Wpisy do zakładki Dziennik → Pasażerowie, najnowsze na górze.
func pax_log() -> Array:
	var v = _v()
	var out := []
	if v == null or not v.has("paxLog"):
		return out
	for k in v.paxLog.keys():
		var e: Dictionary = (v.paxLog[k] as Dictionary).duplicate()
		var p := _passenger(int(e.get("pid", 0)))
		e.present = not p.is_empty()
		e.marks = (p.get("marks", {}) as Dictionary).duplicate() if not p.is_empty() else {}
		e.useful = useful(p) if not p.is_empty() else false
		e.canThrow = not p.is_empty() and can_throw(p) and String(Game.run.phase) != "demon"
		e.bg = portrait_bg(p) if not p.is_empty() else ("blur" if int(e.get("heard", 0)) >= 2 else "black")
		e.canPhoto = not p.is_empty() and photo_ok(p)
		out.append(e)
	out.sort_custom(func(a, b): return int(a.get("seq", 0)) > int(b.get("seq", 0)))
	return out


func pax_log_sig() -> String:
	var v = _v()
	if v == null or not v.has("paxLog"):
		return "0"
	var s := "%d|%d|%d" % [v.paxLog.size(), int(v.get("paxSeq", 0)), int(v.get("markSeq", 0))]
	return s + "|" + str(Game.run.passengers.size()) + "|" + str(int(Game.run.items.get("film", 0)))


# ---------------------------------------------------------------- notes: oznaczenia i wyrzucanie

func pax_mark(pid, mark: String) -> bool:
	var p := _passenger(pid)
	if p.is_empty() or not MARKS.has(mark):
		return false
	Demon.on_notebook()
	if not p.has("marks") or typeof(p.marks) != TYPE_DICTIONARY:
		p.marks = {}
	p.marks[mark] = not bool(p.marks.get(mark, false))
	var v = _v()
	v.markSeq = int(v.get("markSeq", 0)) + 1
	_ev("mark", {"pid": int(p.id), "mark": mark, "on": bool(p.marks[mark])})
	return bool(p.marks[mark])


func can_throw(p: Dictionary) -> bool:
	if p.is_empty() or bool(p.get("scientist", false)) or bool(p.get("bear", false)) or bool(p.get("lady", false)):
		return false
	var m: Dictionary = p.get("marks", {})
	return bool(m.get("liar", false)) or bool(m.get("traitor", false))


## Wyrzucenie z pociągu osoby zaznaczonej w notesie jako kłamca albo zdrajca.
func throw_off(pid) -> Dictionary:
	var r = Game.run
	var p := _passenger(pid)
	if p.is_empty() or not can_throw(p) or r.over or String(r.phase) == "demon":
		return {}
	var guilty: bool = bool(p.get("traitor", false)) or bool(p.get("liar", false))
	tale_traitor(p)
	pax_note(p, _pax_say(["facts", "thrown"], "Wyrzucono z pociągu."))
	people_gone(p)
	r.passengers.erase(p)
	# odpowiedź autorki: gracz wie, że kogoś wyrzucił, więc nie ma o tym tekstu
	var text := ""
	_ev("throw", {"pid": int(p.id), "guilty": guilty, "text": text})
	Bus.sfx.emit("thunk")
	return {"guilty": guilty, "text": text}


# ---------------------------------------------------------------- sojusznicy (odpowiedź autorki)
# Karta „Sojusznicy” w dzienniku. Każdy sojusznik ma własne hasło: zdanie, które mówi, i odpowiedź konduktora;
# hasła się nie powtarzają. Sojusznik podchodzi i mówi swoje zdanie, gracz wybiera odpowiedź. Gdy konduktor
# podchodzi i mówi hasło, sojusznik odpowiada; kto wygląda jak sojusznik i nie odpowie, podszywa się
# (kłamca albo zdrajca): Zostaw albo Wywal. Bez tekstów, kto kim jest; gracz domyśla się sam.

func ally_rule(key: String, def = null):
	return _rule(["allies", key], def)


func _ally_say(key: String, fb: String) -> String:
	var a = Data.story.get("allies", {})
	return String(a.get(key, fb)) if typeof(a) == TYPE_DICTIONARY else fb


func allies() -> Array:
	var v = _v()
	if v == null:
		return []
	if typeof(v.get("allies")) != TYPE_ARRAY:
		v.allies = []
	return v.allies


func ally_of(pid) -> Dictionary:
	for a in allies():
		if int(a.pid) == int(pid):
			return a
	return {}


## Odpowiedź autorki: kto uczy robić rzeczy, musi być sojusznikiem (sojusznik dalej jest pasażerem).
## Sojusznicy pomagają, nie pracują dla konduktora. Liczy się każdy sojusznik z tego życia z tym fachem:
## konduktor nauczył się od niego i ma już własne narzędzia, więc wiedza zostaje, gdy sojusznik wysiądzie.
## Odpowiedź autorki: czego konduktor nauczył się od sojusznika z fachem, zostaje też po śmierci
## (meta.v2.learned: fach → true). Uczy się, gdy osoba z tym fachem zostaje sojusznikiem.
func ally_job(job: String) -> bool:
	if Game.run == null or job == "":
		return false
	if bool(learned_jobs().get(job, false)):
		return true
	for a in allies():
		if String(a.get("job", "")) == job:
			learned_jobs()[job] = true
			return true
	return false


func learned_jobs() -> Dictionary:
	_ensure_meta()
	var m: Dictionary = Game.meta.v2
	if typeof(m.get("learned")) != TYPE_DICTIONARY:
		m.learned = {}
	return m.learned


## Sojusznik, którym ktoś jest albo pod którego się podszywa (ten sam wygląd).
func ally_face(p: Dictionary) -> Dictionary:
	if p.is_empty():
		return {}
	var a := ally_of(p.get("id", -1))
	if not a.is_empty():
		return a
	if p.has("impost"):
		return ally_of(int(p.impost))
	return {}


func can_ally(p: Dictionary) -> bool:
	if p.is_empty() or not ally_open() or not journal_pax_open() or not pax_noted(p) or bool(p.get("allyNo", false)):
		return false
	for k in ["scientist", "bear", "lady", "ftWoman", "barTalk", "madman"]:
		if bool(p.get(k, false)):
			return false
	# autorka: nie każdy naraz może być sojusznikiem (limit); niepotrzebnego można wywalić z dziennika
	if allies().size() >= int(ally_rule("max", 6)) and ally_of(p.get("id", -1)).is_empty():
		return false
	return ally_face(p).is_empty() and not is_traveler(p)


## Odpowiedź autorki: sojusznicy są dopiero wtedy, gdy w fabule przyda się pomoc w budowaniu, np. ręki
## (demon zabrał część ciała albo pociągu, trzeba ją zbudować, a konduktor jeszcze nie umie), albo gdy naukowiec pisze, że potrzeba
## kogoś, kto umie budować (skrawek przy ~75% drzewka). Raz otwarte zostają na całą grę (meta.v2.allyOpen).
## Odpowiedź autorki: fabuła rozłożona na życia. Numer życia: pierwsze = 1.
func life_no() -> int:
	return int(Game.meta.get("loops", 0)) + 1 if Game.meta != null else 1


## Tempo (autorka, 17 grudnia: 1. życie ok. 30 min, cała gra krótsza bez ujmowania zbierania): głód demona rośnie
## o hungerStep na podróż, a podróż trwa journeyCycles wizyt u demona; v2_rules.pace.byLife nadpisuje dla danego życia.
## Od 3. życia głód demona rośnie z numerem życia (konduktor jest silniejszy, życia nie mogą się wydłużać).
func hunger_life_mul() -> float:
	return 1.0 + float(pace("lifeGrow", 0.0)) * clampi(life_no() - 2, 0, int(pace("growCap", 8)))


func pace(key: String, def = null):
	var bl = _rule(["pace", "byLife", str(life_no())])
	if typeof(bl) == TYPE_DICTIONARY and bl.has(key):
		return bl[key]
	return _rule(["pace", key], def)


## Odpowiedź autorki: cena punktu (1.0 = 100%). Od śmierci kończącej życie points.cheaperFrom
## każda śmierć robi punkt tańszym o points.cheaper (3%): 97%, 94,1%, 91,3%…
func point_cost() -> float:
	var k := life_no() - int(_rule(["points", "cheaperFrom"], 3)) + 1
	if k <= 0:
		return 1.0
	return pow(1.0 - float(_rule(["points", "cheaper"], 0.03)), float(k))


## Czy rzecz z tabeli (v2_rules.lives) może się już pojawić w tym życiu.
func life_ok(key: String) -> bool:
	return life_no() >= int(_rule(["lives", key], 1))


## Odpowiedź autorki: od połowy 9. części (po drugim przesłuchaniu zdrajcy) demon jest nieobecny:
## nie mówi, nie komentuje, nie śmieje się i nie patrzy na gracza.
func demon_absent() -> bool:
	if Game.meta == null or typeof(Game.meta.get("story")) != TYPE_DICTIONARY:
		return false
	return bool((Game.meta.story.get("seen", {}) as Dictionary).get("zd2", false))


func ally_open() -> bool:
	_ensure_meta()
	var m: Dictionary = Game.meta.v2
	if bool(m.get("allyOpen", false)):
		return true
	# stare zapisy: kto miał już sojusznika albo hasła, ma sojuszników otwartych
	if bool(m.get("allyPw", false)) or not (m.get("learned", {}) as Dictionary).is_empty() or (Game.run != null and not allies().is_empty()):
		m.allyOpen = true
		return true
	return false


## Powód „brakuje fachu”: przed sojusznikami bez słowa „sojusznik” (P31: nic przed swoim etapem).
func job_why(jobs: String) -> String:
	if ally_open():
		return "Potrzebny sojusznik: " + jobs
	return "Nie umiesz tego zrobić."


## Co teraz wymaga pomocy w budowaniu: deficit | end | part | recipe | "" (nic).
func ally_need_now() -> String:
	if Game.run == null:
		return ""
	if explosion_known():
		return "end"
	if not Ext.deficits().is_empty():
		return "deficit"
	for def in Data.x.get("recipes", []):
		if not def.has("needs") or ally_job(String(def.needs.job)):
			continue
		if bool(def.get("przepis", false)) and not recipe_known(String(def.id)):
			continue
		if bool(def.get("endLearn", false)) and not end_learned(String(def.id)):
			continue
		var up: Dictionary = def.get("needsUp", {})
		var up_ok := true
		for k in up.keys():
			if Game.mu(String(k)) < int(up[k]):
				up_ok = false
		if not up_ok or (def.has("machine") and not machine_built(String(def.machine))):
			continue
		if Ext._have(def.get("tools", {})) and Ext._have(def.in):
			return "recipe"
	return ""


## Otwiera sojuszników (raz na całą grę), gdy w fabule trzeba coś zbudować, czego konduktor nie umie
## (autorka: „np. ręki”): demon zabrał część ciała albo pociągu, albo skrawek naukowca (koniec gry).
## Same materiały na część z fachem („recipe”) nie wystarczą (autorka, 17 grudnia: nie od tak).
func ally_open_check() -> bool:
	if Game.run == null or ally_open():
		return false
	var why := ally_need_now()
	if why != "deficit" and why != "end":
		return false
	Game.meta.v2.allyOpen = true
	_v().allyOpenS = int(Game.run.stats.get("stations", 0))
	_ev("ally_open", {"why": why})
	return true


## Odpowiedź autorki: hasła są dopiero od chwili, gdy ktoś wyglądający dokładnie jak sojusznik okazał się zdrajcą.
## Wtedy konduktor wymyśla hasła i pamięta o nich w kolejnych grach.
func ally_pw_open() -> bool:
	_ensure_meta()
	return bool(Game.meta.v2.get("allyPw", false))


## Sojusznik sprzed pomysłu z hasłami, który jedzie pociągiem i może teraz dostać hasło.
func ally_needs_pw(p: Dictionary) -> bool:
	if p.is_empty() or not ally_pw_open():
		return false
	var a := ally_of(p.get("id", -1))
	return not a.is_empty() and String(a.a) == ""


func _pw_norm(s) -> String:
	var n := String(s).strip_edges().to_lower()
	while n.length() > 0 and ".!?…,".contains(n.right(1)):
		n = n.left(n.length() - 1)
	return n.strip_edges()


func _pw_used(s: String) -> bool:
	var n := _pw_norm(s)
	if n == "":
		return false
	for a in allies():
		if _pw_norm(a.a) == n or _pw_norm(a.b) == n:
			return true
	return false


## Hasła z listy, których nikt jeszcze nie ma.
func ally_pairs_free() -> Array:
	var out := []
	for pr in Data.story.get("allies", {}).get("pairs", []):
		if not _pw_used(String(pr.a)) and not _pw_used(String(pr.b)):
			out.append(pr)
	return out


## Nowy sojusznik (przed pomysłem z hasłami bez hasła) albo hasło dla sojusznika, który go jeszcze nie ma.
## Zwraca "" albo powód: no | empty | same | used.
func ally_add(pid, a: String = "", b: String = "") -> String:
	var p := _passenger(pid)
	var old := ally_of(pid) if ally_needs_pw(p) else {}
	if not can_ally(p) and old.is_empty():
		return "no"
	if old.is_empty() and not ally_try(pid):
		return "refuse"
	if not ally_pw_open():
		_ally_new(p, "", "")
		return ""
	a = a.strip_edges()
	b = b.strip_edges()
	if a == "" or b == "":
		return "empty"
	if _pw_norm(a) == _pw_norm(b):
		return "same"
	if _pw_used(a) or _pw_used(b):
		return "used"
	if not old.is_empty():
		old.a = a
		old.b = b
		_ev("ally", {"pid": int(p.id), "pw": true, "text": ""})
		Bus.sfx.emit("card")
		return ""
	_ally_new(p, a, b)
	return ""


## Autorka: nie każdy może być sojusznikiem; nie każdy ma tyle empatii i chce wierzyć, że konduktor to też człowiek
## zmuszony do strasznych rzeczy. Kto odmówi, odmawia na całą grę (zapisane w puli ludzi). false = odmawia.
func ally_try(pid) -> bool:
	var p := _passenger(pid)
	if p.is_empty():
		return false
	if not p.has("empathy"):
		p.empathy = Rng.chance(float(ally_rule("empathy", 0.34)))
	if bool(p.empathy):
		return true
	p.allyNo = true
	pax_note(p, _pax_say(["facts", "allyNoF" if _fem(p) else "allyNo"], "Odmówił."))
	people_keep(p)
	_ev("ally_no", {"pid": int(p.id)})
	return false


## Wpis sojusznika: wygląd, opis z dziennika (fach, skąd jest, wiek) i hasło.
func _ally_new(p: Dictionary, a: String, b: String) -> void:
	var v = _v()
	if allies().is_empty():
		v.allyFirstS = int(Game.run.stats.stations)
	allies().append({"pid": int(p.id), "a": a, "b": b, "look": (p.look as Dictionary).duplicate(true), "name": speaker(p), "bg": portrait_bg(p),
		"job": String(p.get("job", "")), "home": String(p.get("home", "")), "age": int(p.get("age", 30))})
	if String(p.get("job", "")) != "":
		learned_jobs()[String(p.job)] = true
	_ally_regular(p)
	# autorka (24 grudnia): moment zaufania. Zdanie autorki (allies.yes / yesF) mówi ten pasażer; puste = bez słowa.
	# Myśli konduktora czekają, aż zdanie zniknie z paska (jak przy rozmowie w tle).
	var say := _ally_yes(p)
	if say != "":
		v.talk = {"who": {"A": int(p.id)}, "parts": [["A", say]], "i": 0}
	_ev("ally", {"pid": int(p.id), "text": "", "say": say, "who": speaker(p)})
	Bus.sfx.emit("card")


## Odpowiedź autorki (9 grudnia): „sojusznicy to ci, którzy się powtarzają”. Sojusznik zostaje stałym pasażerem w puli
## ludzi (reg), więc wsiada też w kolejnych życiach.
func _ally_regular(p: Dictionary) -> void:
	if not people_on() or not people_ok(p):
		return
	var P := _people()
	var key := str(int(p.id))
	if P.gone.has(key):
		return
	if not P.p.has(key):
		people_keep(p)
	if not P.p.has(key):
		return
	if not bool(P.p[key].get("reg", false)):
		P.p[key].reg = true
		P.regs = int(P.regs) + 1
	p.reg = true


## Zdanie pasażera, który zgadza się pomóc (lista dla jego płci); "" = bez słowa.
func _ally_yes(p: Dictionary) -> String:
	var A = Data.story.get("allies", {})
	if typeof(A) != TYPE_DICTIONARY:
		return ""
	var l = A.get("yesF" if _fem(p) else "yes", [])
	if typeof(l) != TYPE_ARRAY or (l as Array).is_empty():
		return ""
	return String(Rng.pick(l)).strip_edges()


## Kto wygląda jak sojusznik, ma też jego opis z dziennika (fach, skąd jest); reszta z własnego wpisu.
func _desc_of(p: Dictionary) -> Dictionary:
	if p.has("impost"):
		var real := _passenger(int(p.impost))
		if not real.is_empty():
			return real
		var a := ally_of(int(p.impost))
		if a.has("job"):
			return a
	return p


func ally_err_text(err: String) -> String:
	match err:
		"empty":
			return _ally_say("errEmpty", "")
		"same":
			return _ally_say("errSame", "")
		"used":
			return _ally_say("errUsed", "")
	return ""


## Do karty w dzienniku: [{pid, name, look, bg, a, b, present}].
func ally_list() -> Array:
	var out := []
	for a in allies():
		var p := _passenger(int(a.pid))
		var e := pax_entry({"id": int(a.pid)})
		out.append({"pid": int(a.pid), "name": String(a.get("name", "")), "look": a.get("look", {}), "bg": String(a.get("bg", "")),
			"photo": e.get("photo", {}), "photoBg": String(e.get("photoBg", "")),
			"a": String(a.a), "b": String(a.b), "present": not p.is_empty(), "needPw": String(a.a) == "" and ally_pw_open()})
	return out


## Autorka (17 grudnia): sojuszników jest najwyżej `allies.max` naraz; niepotrzebnego można wywalić z dziennika
## i wziąć kogoś innego. Czego konduktor się od niego nauczył, zostaje (meta.v2.learned); osoba dalej jedzie jako pasażer.
func ally_drop(pid) -> bool:
	var was := false
	for a in allies().duplicate():
		if int(a.pid) == int(pid):
			allies().erase(a)
			was = true
	if not was:
		return false
	var p := _passenger(int(pid))
	if not p.is_empty():
		for k in ["allyCall", "allyLeg"]:
			p.erase(k)
	_ev("ally_drop", {"pid": int(pid)})
	return true


## Autorka (30 grudnia): konduktor oskarża niewinnego. Pasażerowie w wagonie krzywo na niego patrzą, potem odwracają wzrok
## (boją się go i nic nie mogą zrobić). Sojusznik, który to widzi, może chcieć zrezygnować; każdy ma inny charakter.
func accuse_wrong(p: Dictionary) -> void:
	var v: Dictionary = Game.run.v2
	v.glare = float(ally_rule("glareTime", 25.0))
	v.glareW = int(p.get("wagon", 0))
	_ev("accuse_wrong", {"pid": int(p.id)})
	if _ally_say("leave", "") == "":
		return
	for a in allies():
		var q := _passenger(int(a.pid))
		if q.is_empty() or int(q.id) == int(p.id) or int(q.get("wagon", 0)) != int(v.glareW) or not pax_visible(q) or bool(q.get("chat", false)) or q.get("need") != null:
			continue
		# naukowiec potrzebny do zakończenia nie odchodzi, żeby nie zablokować końca gry
		if _ally_temper(a) == 0 or (end_active() and is_scientist(q)):
			continue
		q.allyLeave = true
		q.chat = true
		q.chatT = float(ally_rule("leaveChat", 90.0))
		return


## Jak wagon patrzy na konduktora po pomyłce: "look" (krzywo), "avert" (odwraca wzrok) albo "".
func glare_now() -> String:
	var v = _v()
	var t := float(v.get("glare", 0.0)) if v != null else 0.0
	if t <= 0.0 or int(v.get("glareW", 0)) != wagon():
		return ""
	return "look" if t > float(ally_rule("glareTime", 25.0)) - float(ally_rule("glareLook", 7.0)) else "avert"


## Charakter sojusznika (losowany raz, gracz go nie widzi): 0 nie zrezygnuje, 1 da się przekonać, 2 nie da się przekonać.
func _ally_temper(a: Dictionary) -> int:
	if not a.has("temper"):
		var w: Array = ally_rule("temper", [0.4, 0.35, 0.25])
		a.temper = int(Rng.weighted([0, 1, 2], func(i): return float(w[int(i)])))
	return int(a.temper)


## Zdanie sojusznika w jego rodzaju (klucz + „F” dla kobiety; gdy puste, wspólne).
func _ally_say_g(key: String, p: Dictionary) -> String:
	var f := _ally_say(key + "F", "") if _fem(p) else ""
	return f if f != "" else _ally_say(key, "")


func _ally_resign(p: Dictionary) -> void:
	p.erase("allyLeave")
	p.chat = false
	p.allyNo = true
	ally_drop(int(p.id))


## Sojusznik czasem sam podchodzi (wykrzyknik) i mówi swoje zdanie.
func _tick_allies(dt: float) -> void:
	var r = Game.run
	var v: Dictionary = r.v2
	# autorka: kłamca w twarzy sojusznika zabił; w następnym życiu, chwilę po starcie, konduktor wymyśla hasła
	if bool(Game.meta.get("v2", {}).get("pwNext", false)) and not bool(r.get("over", false)) and not v.has("pwSayT"):
		Game.meta.v2.erase("pwNext")
		v.pwF = bool(Game.meta.v2.get("pwNextF", false))
		Game.meta.v2.erase("pwNextF")
		v.pwSayT = float(ally_rule("pwSayAfter", 3.5))
	if v.has("pwSayT"):
		v.pwSayT = float(v.pwSayT) - dt
		if float(v.pwSayT) <= 0.0:
			v.erase("pwSayT")
			_ally_pw_idea()
	_ally_pw_late()
	if allies().is_empty() or r.phase != "travel":
		return
	# odpowiedź autorki: naukowiec w drodze do pracy przychodzi i mówi, co teraz zebrać
	if end_active() and not charge_ready():
		if not v.has("endCallT"):
			v.endCallT = _rand_range(end_rule("callAfter", [15, 35]))
		v.endCallT = float(v.endCallT) - dt
		if float(v.endCallT) <= 0.0:
			v.endCallT = _rand_range(end_rule("callAfter", [15, 35]))
			for a in allies():
				var sp := _passenger(int(a.pid))
				if not sp.is_empty() and sp.get("need") == null and not bool(sp.get("chat", false)) and pax_visible(sp) and _end_wants(sp):
					sp.allyCall = true
					sp.chat = true
					sp.chatT = 50.0
					sp.endRide = int(sp.get("boardS", -1))
					return
	if not v.has("allyT"):
		v.allyT = _rand_range(ally_rule("callEvery", [150, 300]))
	v.allyT = float(v.allyT) - dt
	if float(v.allyT) > 0.0:
		return
	v.allyT = _rand_range(ally_rule("callEvery", [150, 300]))
	var opts := []
	for a in allies():
		var p := _passenger(int(a.pid))
		if not p.is_empty() and p.get("need") == null and not bool(p.get("chat", false)) and pax_visible(p):
			opts.append(p)
	if opts.is_empty():
		return
	var q: Dictionary = Rng.pick(opts)
	q.allyCall = true
	q.chat = true
	q.chatT = 50.0


## Na przystanku kłamca albo zdrajca czasem upodabnia się do sojusznika. Autorka: kłamca zabija raz na całą grę
## (niżej, przed hasłami), potem tylko kłamie, także zanim są hasła („na początku ma być mega trudno”).
func _ally_arrive() -> void:
	if not ally_pw_open() and not bool((Game.meta.v2.get("tales", {}) as Dictionary).get("liar", false)):
		_ally_first_impost()
		return
	if allies().is_empty() or not Rng.chance(float(ally_rule("impostChance", 0.15))):
		return
	var n := 0
	var cands := []
	for p in Game.run.passengers:
		if p.has("impost"):
			n += 1
		elif (bool(p.get("traitor", false)) or bool(p.get("liar", false))) and ally_face(p).is_empty() and not bool(p.get("scientist", false)) and not bool(p.get("bear", false)) and not is_traveler(p):
			cands.append(p)
	if n >= int(ally_rule("maxImpost", 2)) or cands.is_empty():
		return
	_impost(Rng.pick(cands), Rng.pick(allies()))


## Wygląda dokładnie jak sojusznik (wygląd ze zdjęcia, opis z dziennika) i podchodzi do konduktora, jakby nim był.
func _impost(imp: Dictionary, a: Dictionary) -> void:
	imp.impost = int(a.pid)
	imp.look = (a.look as Dictionary).duplicate(true)
	imp.changedAt = int(Game.run.station)
	imp.chat = true
	imp.chatT = 50.0


## Odpowiedź autorki: raz, zanim są hasła, kłamca wygląda dokładnie jak sojusznik z dziennika i zabija konduktora.
func _ally_first_impost() -> void:
	var v = _v()
	_ensure_meta()
	# raz na całą grę: po kłamcy, zanim są hasła (odpowiedź autorki: hasła po podróżniku), nie wraca
	if allies().is_empty() or bool(v.get("impDone", false)) or bool(Game.meta.v2.get("pwWait", false)) or bool(Game.meta.v2.get("pwNext", false)) or bool((Game.meta.v2.get("tales", {}) as Dictionary).get("liar", false)):
		return
	if v.has("impFirst"):
		var old := _passenger(int(v.impFirst))
		if not old.is_empty() and bool(old.get("impFirst", false)):
			return
		# wysiadł, zanim cokolwiek zrobił: następnym razem ktoś inny
		v.erase("impFirst")
	if int(Game.run.stats.stations) < int(v.get("allyFirstS", 0)) + int(ally_rule("firstAfter", 1)):
		return
	var liars := []
	var fresh := []
	for p in Game.run.passengers:
		if not ally_face(p).is_empty() or pax_special(p) or is_traveler(p) or p.get("stow") != null or bool(p.get("traitor", false)):
			continue
		if bool(p.get("liar", false)):
			liars.append(p)
		elif _tr_ok(p) and p.need == null:
			fresh.append(p)
	var imp: Dictionary = {}
	if not liars.is_empty():
		imp = Rng.pick(liars)
	elif not fresh.is_empty():
		imp = Rng.pick(fresh)
		imp.liar = true
	if imp.is_empty():
		return
	var a: Dictionary = Rng.pick(allies())
	_impost(imp, a)
	imp.impFirst = true
	v.impFirst = int(imp.id)
	v.pwF = String(a.get("look", {}).get("gender", "m")) == "f"


## Autorka: pierwszy podszywający się to kłamca i po prostu zabija konduktora; hasła konduktor wymyśla w następnym życiu.
func _impost_betray(p: Dictionary) -> void:
	if not bool(p.get("impFirst", false)):
		return
	p.erase("impFirst")
	p.chat = false
	_ensure_meta()
	var v = _v()
	v.impDone = true
	Game.meta.v2.pwNext = true
	Game.meta.v2.pwNextF = bool(v.get("pwF", false))
	tale("liar")
	Game.die("impost")


func _ally_pw_idea() -> void:
	_ensure_meta()
	if bool(Game.meta.v2.get("allyPw", false)) or bool(Game.meta.v2.get("pwWait", false)):
		return
	# Odpowiedź autorki: hasła po podróżniku. Myśl zostaje w życiu po kłamcy, same hasła od życia lives.passwords.
	var say := _ally_say("pwIdeaF" if bool(_v().get("pwF", false)) else "pwIdea", "")
	if not life_ok("passwords"):
		Game.meta.v2.pwWait = true
		_ev("ally_pw_wait", {"say": say})
		return
	Game.meta.v2.allyPw = true
	info_unlock("allyPw")
	_ev("ally_pw", {"say": say})


## Hasła odłożone na później (odpowiedź autorki: po podróżniku) otwierają się na początku życia, w którym już mogą.
func _ally_pw_late() -> void:
	_ensure_meta()
	if not bool(Game.meta.v2.get("pwWait", false)) or not life_ok("passwords"):
		return
	Game.meta.v2.erase("pwWait")
	Game.meta.v2.allyPw = true
	info_unlock("allyPw")
	_ev("ally_pw", {"say": ""})


## Odpowiedź autorki: zwierzę z czujnością (pies ma ją od urodzenia) daje szansę, że podszywający się zdradzi się.
## Szansa według poziomu czujności (najwyżej ok. 60%, nic na tacy); tylko żywe zwierzę przy konduktorze, nie maszyna.
func pet_sniff() -> float:
	var w := pet_skill("watch") if pet_here() else 0
	# część 10: smutny konduktor nie słyszy zwierzaka
	if w <= 0 or bar_sad():
		return 0.0
	var c: Array = ally_rule("petSniff", [0.2, 0.4, 0.6, 0.8])
	return float(c[clampi(w - 1, 0, c.size() - 1)])


func _ally_speak(p: Dictionary, out: Dictionary) -> bool:
	var af := ally_face(p)
	if af.is_empty():
		return false
	if bool(p.get("allyLeave", false)):
		out.text = _ally_say_g("leave", p)
		out.options = [{"id": "ally_persuade", "label": _ally_say("persuade", "Przekonaj"), "ok": true}, {"id": "ally_bye", "label": _ally_say("bye", "Pożegnaj się"), "ok": true}]
		return true
	# gracz podchodzi do kogoś, kto wygląda jak sojusznik: raz na przejazd zwierzę może zawarczeć (tylko na podszywającego się)
	var leg := int(Game.run.stats.stations)
	if p.has("impost") and not bool(p.get("impFirst", false)) and not bool(p.get("allyFake", false)) and int(p.get("sniffLeg", -1)) != leg:
		p.sniffLeg = leg
		if Rng.chance(pet_sniff()):
			p.allyFake = true
			p.petGrowl = true
	if bool(p.get("allyFake", false)):
		out.text = _ally_say("growl", "{pet} warczy.").replace("{pet}", pet_name()) if bool(p.get("petGrowl", false)) else _ally_say("noAnswer", "…")
		out.options = [{"id": "ally_keep", "label": _ally_say("keep", "Zostaw"), "ok": true}, {"id": "ally_out", "label": _ally_say("out", "Wywal"), "ok": true}]
		return true
	if bool(p.get("allyCall", false)) and bool(p.get("chat", false)) and int(af.pid) == int(p.id):
		# sojusznik bez hasła po prostu podchodzi i rozmawia
		if String(af.a) == "":
			p.allyCall = false
			return false
		out.text = String(af.a)
		var bs := []
		for a in allies():
			if String(a.b) != "":
				bs.append(String(a.b))
		for i in range(bs.size() - 1, 0, -1):
			var j := int(Rng.next() * float(i + 1)) % (i + 1)
			var tmp = bs[i]
			bs[i] = bs[j]
			bs[j] = tmp
		p.allyOpts = bs
		for i in bs.size():
			out.options.append({"id": "ally_b%d" % i, "label": String(bs[i]), "ok": true})
		return true
	return false


func _ally_choose(p: Dictionary, opt: String) -> Dictionary:
	var af := ally_face(p)
	if opt.begins_with("ally_b"):
		var bs: Array = p.get("allyOpts", [])
		var i := int(opt.substr(6))
		p.allyCall = false
		p.chat = false
		p.erase("allyOpts")
		if af.is_empty() or int(af.pid) != int(p.id) or i >= bs.size() or _pw_norm(bs[i]) != _pw_norm(af.b):
			return {"text": "", "close": true}
		# hasło się zgadza: rozmawiają (naukowiec przy końcu gry mówi o maszynie)
		p.allyLeg = int(Game.run.stats.stations)
		var et := _end_talk_text(p)
		if et != "" or not _end_options(p).is_empty():
			p.endRide = int(p.get("boardS", -1))
			return {"text": et if et != "" else chat_line(p), "close": false}
		var res: Dictionary = Ext.talk(p.id) if Ext.can_talk(p.id) else {}
		var text := String(res.get("text", ""))
		if text == "":
			text = chat_line(p)
		return {"text": text, "close": true}
	match opt:
		"ally_persuade":
			if af.is_empty() or not bool(p.get("allyLeave", false)):
				return {"text": "", "close": true}
			if _ally_temper(af) == 2:
				_ally_resign(p)
				return {"text": _ally_say_g("leaveNo", p), "close": true}
			p.erase("allyLeave")
			p.chat = false
			return {"text": _ally_say_g("stay", p), "close": true}
		"ally_bye":
			_ally_resign(p)
			return {"text": "", "close": true}
		"ally_ask":
			if af.is_empty():
				return {"text": "", "close": true}
			if int(af.pid) == int(p.id):
				p.allyLeg = int(Game.run.stats.stations)
				var et := _end_talk_text(p)
				if et != "":
					p.endRide = int(p.get("boardS", -1))
				return {"text": String(af.b) + ("\n" + et if et != "" else ""), "close": false}
			p.allyFake = true
			return {"text": _ally_say("noAnswer", "…"), "close": false}
		"ally_keep":
			p.allyFake = false
			p.erase("petGrowl")
			p.allyLeg = int(Game.run.stats.stations)
			return {"text": "", "close": true}
		"ally_out":
			var r = Game.run
			p.allyFake = false
			p.erase("petGrowl")
			people_gone(p)
			r.passengers.erase(p)
			_ev("throw", {"pid": int(p.id), "guilty": true, "text": ""})
			Bus.sfx.emit("thunk")
			return {"text": "", "close": true}
	return {"text": "", "close": true}


# ---------------------------------------------------------------- kłamcy w prośbach

func need_lie(p: Dictionary) -> bool:
	return p.get("need") != null and bool(p.need.get("lie", false))


## Oddane rzeczy przepadają. Autorka (30 grudnia): gra nie mówi, kto jest kłamcą („ta gra ma być niebezpieczna”), więc bez wpisu
## w dzienniku, bez znaku w notesie i bez wzoru kłamców. Kłamca niczym się nie odwdzięcza; notes prowadzi gracz sam.
func liar_caught(p: Dictionary) -> void:
	p.need = null


# ---------------------------------------------------------------- zdrajcy (maks. 6)

func traitor_count() -> int:
	var n := 0
	for p in Game.run.passengers:
		if bool(p.get("traitor", false)):
			n += 1
	return n


func traitor_room() -> bool:
	return traitor_count() < int(pax_rule("maxTraitors", 6))


## Mnożnik szans na nowego zdrajcę. Autorka (25 grudnia): szacunku nie ma. Dawny szacunek był prawie zawsze pełny
## (rósł z każdym biletem), a wtedy zdrajców było o połowę mniej, więc stały mnożnik zostawia grę taką jak dotąd.
func traitor_mul() -> float:
	return float(_rule(["pax", "traitorMul"], 0.5))


## Prompt 8: pierwszy zdrajca pojawia się sam, kolejni (losowo i z zaniedbań) do 6 naraz.
## Ataki: kradzież sekund z biletów, sabotaż kasownika albo okna, zabicie zwierzaka.
func tr_rule(key: String, def = null):
	return _rule(["traitors", key], def)


func _tr_say(key: String, fallback: String) -> String:
	return _say(["traitors", key], fallback)


func _tr_ok(p: Dictionary) -> bool:
	return not p.is_empty() and not pax_special(p) and not bool(p.get("traitor", false)) and p.get("stow") == null and int(p.get("tvOid", -1)) < 0


## Pasażer zostaje zdrajcą (jeśli jest miejsce: maks. 6). why: first | chat | kids | black
func make_traitor(p: Dictionary, why: String) -> bool:
	if not life_ok("traitors") or not _tr_ok(p) or not traitor_room():
		return false
	# Prompt 8: pierwszy zdrajca pojawia się sam, kolejni (losowo i z zaniedbań) dopiero po nim
	if why != "first" and not bool(_v().get("trFirst", false)):
		return false
	# przegląd początku gry: kolejni nie zaraz po pierwszym (v2_rules.traitors.afterFirst przystanków)
	if why != "first" and _v().has("trFirstS") and int(Game.run.stats.get("stations", 0)) - int(_v().trFirstS) < int(tr_rule("afterFirst", 6)):
		return false
	p.traitor = true
	p.trWhy = why
	_ev("traitor", {"pid": int(p.id), "why": why})
	return true


## Pierwszy zdrajca pojawia się sam (raz w pętli, od kilku przystanków) i trzeba go złapać.
func _tr_first() -> void:
	var v = _v()
	var r = Game.run
	if bool(v.get("trFirst", false)) or not life_ok("traitors"):
		return
	# Odpowiedź autorki: w pierwszej grze ze zdrajcami na 8. przystanku, w kolejnych nie ten sam (inny przystanek i inny sposób)
	if not v.has("trFirstAt"):
		var fa := int(tr_rule("firstAt", 8))
		var spread: Array = tr_rule("firstSpread", [0, 3])
		v.trFirstAt = fa if life_no() == int(_rule(["lives", "traitors"], 1)) else fa + Rng.irange(int(spread[0]), int(spread[1]))
	if int(r.station) < int(v.trFirstAt):
		return
	v.trFirst = true
	if traitor_count() > 0:
		return
	var pool := []
	for p in r.passengers:
		if _tr_ok(p) and pax_visible(p) and int(p.get("wagon", 0)) == wagon():
			pool.append(p)
	if pool.is_empty():
		return
	var t: Dictionary = Rng.pick(pool)
	if make_traitor(t, "first"):
		v.trFirstS = int(r.stats.get("stations", 0))
		# bez zapowiedzi; sposób przeszkadzania inny niż w poprzedniej grze
		var kinds := ["steal", "punch", "window"]
		var last := String(Game.meta.v2.get("trFirstLast", ""))
		if kinds.has(last) and kinds.size() > 1:
			kinds.erase(last)
		t.trKind = String(Rng.pick(kinds))
		Game.meta.v2.trFirstLast = t.trKind


## Zignorowana rozmowa: czasem ten, kto czekał, przechodzi na drugą stronę.
func _tr_neglect_chat(p: Dictionary) -> void:
	if not Rng.chance(float(tr_rule("neglectChat", 0.25)) * traitor_mul()):
		return
	make_traitor(p, "chat")


## Nikt nie uspokoił dzieci: ktoś z dorosłych w wagonie to zapamięta.
func on_kids_ignored() -> void:
	if not Rng.chance(float(tr_rule("neglectKids", 0.4)) * traitor_mul()):
		return
	var pool := []
	for p in Game.run.passengers:
		if _tr_ok(p) and pax_visible(p) and int(p.get("wagon", 0)) == wagon() and int(p.get("look", {}).get("age", 1)) >= 1:
			pool.append(p)
	if pool.is_empty():
		return
	var p: Dictionary = Rng.pick(pool)
	make_traitor(p, "kids")


## Atak ukrytego zdrajcy. Zwraca rodzaj: steal | punch | window | knife | ally | pet ("" gdy nic się nie stało).
## Autorka (11 grudnia): zwierzę nie umiera i zawsze jest z graczem, więc w danych attack.pet = 0 (gałąź „pet” tylko w kodzie).
func traitor_attack(t: Dictionary, loud := false) -> String:
	var v = _v()
	var r = Game.run
	if t.is_empty() or r == null:
		return ""
	var A: Dictionary = tr_rule("attack", {})
	var kinds := ["steal", "sabotage"]
	var weights := [float(A.get("steal", 0.5)), float(A.get("sabotage", 0.35))]
	if r.pet != null and float(A.get("pet", 0.15)) > 0.0 and int(v.get("trAttacks", 0)) >= int(tr_rule("petAfter", 2)):
		kinds.append("pet")
		weights.append(float(A.get("pet", 0.15)))
	# odpowiedź autorki: zdrajca może zaatakować nożem (krwawienie i strach)
	if int(v.get("trAttacks", 0)) >= int(tr_rule("knifeAfter", 1)) and not bool(_ps().bleed):
		kinds.append("knife")
		weights.append(float(A.get("knife", 0.12)))
	var kind := String(kinds[int(Rng.weighted(range(kinds.size()), func(i): return float(weights[i])))])
	# pierwszy zdrajca przeszkadza dyskretnie, zawsze w swój jeden sposób i bez śladów w pasku
	var quiet := not loud and String(t.get("trWhy", "")) == "first" and t.has("trKind")
	if quiet:
		kind = "steal" if String(t.trKind) == "steal" else "sabotage"
	# część 10 (autorka, 9 grudnia): smutny konduktor nie słyszy zwierzaka, a zdrajca zabija losowego sojusznika
	# (raz na grę; pierwszeństwo także przed cichym pierwszym zdrajcą, który i tak nie zostawia śladu w pasku)
	var victim := _bar_victim(t)
	if not victim.is_empty():
		kind = "ally"
	var vig := maxf(0.25, 1.0 - 0.15 * mu("v_traitors"))
	var steal: Array = tr_rule("steal", [2, 5])
	var n := mini(energy(), maxi(1, int(round(Rng.irange(int(steal[0]), int(steal[1])) * vig))))
	if kind == "steal" and n <= 0:
		kind = "sabotage"
	var out := ""
	match kind:
		"knife":
			var kt := _say(["pstate", "knife"], "Ktoś rani cię nożem.")
			bleed_start(kt)
			fear_start()
			_log(kt, "bad")
			out = "knife"
		"steal":
			add_energy(-n)
			if not quiet:
				_log(_tr_say("steal", "Brakuje {n} s życia z biletów.").replace("{n}", str(n)), "bad")
			out = "steal"
		"sabotage":
			var dur := float(tr_rule("sabotage", 45.0)) * vig
			var on_punch := Rng.chance(0.5) if not quiet else String(t.trKind) == "punch"
			if on_punch:
				v.sabPunch = dur
				if quiet:
					v.sabQuiet = true
				else:
					_log(_tr_say("sabPunch", "Ktoś wsypał piasek do kasownika."), "bad")
				out = "punch"
			else:
				var w: Dictionary = r.x.window
				w.jamT = dur
				if bool(w.get("open", false)):
					w.open = false
				if quiet:
					w.jamQuiet = true
				else:
					_log(_tr_say("sabWindow", "Ktoś wbił klin w zawias okna."), "bad")
				out = "window"
		"pet":
			var pn := pet_name()
			remember_pet()
			r.petLost = String(r.pet.kind)
			r.pet = null
			v.petKilled = pn
			_log(_tr_say("pet", "{pet} nie przybiega, kiedy wołasz.").replace("{pet}", pn), "bad")
			Bus.sfx.emit("bad")
			out = "pet"
		"ally":
			# jak nagła śmierć w wagonie: wpis w dzienniku, osoba nie wraca, ciało można schować w chłodni
			var nm := String(victim.get("name", "Pasażer"))
			pax_note(victim, _pax_say(["facts", "diedF" if _fem(victim) else "died"], "Zmarł w wagonie."))
			people_gone(victim)
			r.passengers.erase(victim)
			for a in allies().duplicate():
				if int(a.pid) == int(victim.id):
					allies().erase(a)
			_log(_pax_say(["died"], "{name} umiera w wagonie.").replace("{name}", nm), "bad")
			v.coldWait = {"pid": int(victim.id), "name": nm} if cold_space() else null
			_ev("sudden_death", {"pid": int(victim.id), "name": nm, "cold": cold_space(), "ally": true})
			_ensure_meta()
			Game.meta.v2.barKill = true
			out = "ally"
	v.trAttacks = int(v.get("trAttacks", 0)) + 1
	t.trActs = int(t.get("trActs", 0)) + 1
	_ev("traitor_attack", {"pid": int(t.id), "kind": out})
	# autorka (30 grudnia): bez śladu z imieniem, nie wiadomo, kto to zrobił
	return out


func punch_sabotaged() -> bool:
	var v = _v()
	return v != null and float(v.get("sabPunch", 0.0)) > 0.0


func window_jammed() -> bool:
	var r = Game.run
	return r != null and typeof(r.get("x")) == TYPE_DICTIONARY and float(r.x.window.get("jamT", 0.0)) > 0.0


func _tick_sabotage(dt: float) -> void:
	var v: Dictionary = Game.run.v2
	if float(v.get("sabPunch", 0.0)) > 0.0:
		v.sabPunch = float(v.sabPunch) - dt
		if float(v.sabPunch) <= 0.0:
			v.sabPunch = 0.0
			if not bool(v.get("sabQuiet", false)):
				_log(_tr_say("punchFree", "Kasownik znowu chodzi gładko."), "good")
			v.sabQuiet = false
	if typeof(Game.run.get("x")) == TYPE_DICTIONARY:
		var w: Dictionary = Game.run.x.window
		if float(w.get("jamT", 0.0)) > 0.0:
			w.jamT = float(w.jamT) - dt
			if float(w.jamT) <= 0.0:
				w.jamT = 0.0
				if not bool(w.get("jamQuiet", false)):
					_log(_tr_say("windowFree", "Okno znowu się otwiera."), "good")
				w.jamQuiet = false


# ---------------------------------------------------------------- gapowicze i demon

## Przygarnięcie gapowicza: brakującą sekundę życia trzeba spłacić demonowi mięsem (1 s = 10 kawałków).
## Demon zgadza się w połowie przypadków; inaczej zabiera czas na zbieranie.
func stow_deal(p: Dictionary) -> String:
	var S: Dictionary = pax_rule("stow", {})
	var meat := int(S.get("meatPerSec", 10))
	var have := float(Game.run.items.get("mieso", 0))
	var deal := _pax_say(["stow", "deal"], "Demon bierze {meat} kawałków mięsa.").replace("{meat}", str(meat))
	var text := ""
	if have < float(meat):
		text = _pax_say(["stow", "noMeat"], "Nie masz mięsa. Demon zabiera ci czas.").replace("{meat}", str(meat))
		block_collect()
	elif Rng.chance(float(S.get("accept", 0.5))):
		Game.add("mieso", -meat)
		text = deal
	else:
		text = _pax_say(["stow", "dealNo"], "Demon nie chce mięsa. Zabiera ci czas.")
		block_collect()
	p.stowTaken = true
	return text


func block_collect() -> void:
	var v = _v()
	v.noCollect = float(pax_rule("stow", {}).get("noCollect", 60.0))
	_ev("nocollect", {"on": true, "t": float(v.noCollect)})


func collect_blocked() -> bool:
	var v = _v()
	return v != null and float(v.get("noCollect", 0.0)) > 0.0


func collect_left() -> float:
	var v = _v()
	return maxf(0.0, float(v.get("noCollect", 0.0))) if v != null else 0.0


## Kliknięcie w coś do zebrania, gdy demon zabrał czas: krótka informacja, nie częściej niż co kilka sekund.
func blocked_note() -> void:
	var v = _v()
	var now := Time.get_ticks_msec()
	if now - int(v.get("blockMsg", 0)) < 4000:
		return
	v.blockMsg = now
	_log(_pax_say(["stow", "blocked"], "Demon zabrał ci czas. Teraz możesz tylko kasować bilety."), "bad")


func _tick_pax(dt: float) -> void:
	var v: Dictionary = Game.run.v2
	if typeof(v.get("led")) == TYPE_DICTIONARY and float(v.led.get("t", 0.0)) > 0.0:
		v.led.t = float(v.led.t) - dt
	if float(v.get("noCollect", 0.0)) > 0.0:
		v.noCollect = float(v.noCollect) - dt
		if float(v.noCollect) <= 0.0:
			v.noCollect = 0.0
			_log(_pax_say(["stow", "freed"], "Czas znów jest twój."), "good")
			_ev("nocollect", {"on": false})


## Na przystanku przygarnięci (uczciwi) gapowicze czasem się odwdzięczają: rzadki przedmiot albo (8%) Echa po przegranej.
## Prompt 24: gracz nie dowiaduje się o punktach, więc tekst nie mówi o Echach.
func _stow_thanks() -> void:
	var r = Game.run
	var S: Dictionary = pax_rule("stow", {})
	for p in r.passengers:
		if not bool(p.get("stowTaken", false)) or bool(p.get("stowPaid", false)) or bool(p.get("traitor", false)):
			continue
		p.stowPaid = true
		var roll := Rng.next()
		if roll < float(S.get("echo", 0.08)):
			var n := int(S.get("echoN", 10))
			r.echoBonus = int(r.get("echoBonus", 0)) + n
			_log(_pax_say(["stow", "thanksEcho"], "{name} będzie o tobie pamiętać.").replace("{name}", String(p.name)).replace("{n}", str(n)), "good")
			_ev("stow_thanks", {"pid": int(p.id), "echo": n})
		elif roll < float(S.get("echo", 0.08)) + float(S.get("rare", 0.25)):
			var rare := []
			for k in Data.items.keys():
				if bool(Data.items[k].get("rare", false)):
					rare.append(k)
			if rare.is_empty():
				continue
			var item := String(Rng.pick(rare))
			Game.add(item, 1.0)
			_log(_pax_say(["stow", "thanksItem"], "{name} daje ci: {item}.").replace("{name}", String(p.name)).replace("{item}", Data.item_name(item)), "good")
			_ev("stow_thanks", {"pid": int(p.id), "item": item})


# ---------------------------------------------------------------- handel z pasażerami (od rozmowy z mężczyzną w polarze)

func trade_unlocked() -> bool:
	_ensure_meta()
	return bool(Game.meta.v2.get("paxTrade", false))


## Prośba handlowa zamiast zwykłej: głodny pasażer albo ktoś, kto coś sprzedaje. Zwraca true, gdy powstała.
func trade_need(p: Dictionary) -> bool:
	if not trade_unlocked():
		return false
	var T: Dictionary = pax_rule("trade", {})
	var roll := Rng.next()
	var lines: Dictionary = Data.story.get("pax", {}).get("trade", {})
	if roll < float(T.get("food", 0.35)):
		var fn: Array = T.get("foodN", [10, 30])
		p.need = {"kind": "food", "item": "mieso", "n": Rng.irange(int(fn[0]), int(fn[1])), "t": 45.0}
		p.needLine = String(Rng.pick(lines.get("foodF" if _fem(p) else "food", ["Zjadłbym coś."])))
		return true
	# Prompt 18 i odpowiedź autorki: kto wysiada w połowie książki, może już nie znaleźć dalszego ciągu,
	# więc prosi konduktora o wydruk za uczciwą cenę
	if Rng.chance(float(T.get("ebook", 0.03))) and not _ebook_open():
		var pay := maxi(1, int(round(float(T.get("ebookPrice", 60)))))
		p.need = {"kind": "ebook", "item": "druk", "n": 1, "price": pay, "t": float(T.get("ebookT", 900))}
		p.needLine = String(_pax_say(["trade", "ebook"], "Wydrukuje mi pan resztę książki? Zapłacę uczciwie."))
		_ensure_meta()
		Game.meta.v2.ebookSeen = true
		machine_discover()
		return true
	if roll < float(T.get("food", 0.35)) + float(T.get("sell", 0.25)):
		var offers: Array = (T.get("offers", []) as Array).duplicate()
		# koniec gry: to, co naukowcy kazali wyhandlować, pasażerowie sprzedają częściej
		# (ołów w s5 i s6: osłona idzie do s5, a rdzeń w s6 potrzebuje drugiej)
		var sid := String(end_step().get("id", ""))
		for eo in end_rule("offers", []):
			var steps: Array = eo.get("steps", [eo.get("step", "")])
			if (end_learned(String(eo.item)) or not bool(eo.get("learn", true))) and sid != "" and steps.has(sid):
				offers.append(eo)
				offers.append(eo)
				offers.append(eo)
		if offers.is_empty():
			return false
		var o: Dictionary = Rng.pick(offers)
		var n := Rng.irange(int(o.n[0]), int(o.n[1]))
		var price := maxi(1, int(round(float(o.price) * n)))
		p.need = {"kind": "sell", "item": String(o.item), "n": n, "price": price, "t": 45.0}
		p.needLine = String(Rng.pick(lines.get("sell", ["Mam coś na sprzedaż."])))
		return true
	# Prompt 18: papier służy głównie do handlu z pasażerami
	if roll < float(T.get("food", 0.35)) + float(T.get("sell", 0.25)) + float(T.get("paper", 0.2)):
		var wants: Array = (T.get("paperWants", []) as Array).filter(func(w): return not w.has("machine") or machine_built(String(w.machine)))
		if wants.is_empty():
			return false
		var w: Dictionary = Rng.pick(wants)
		var pn := Rng.irange(int(w.n[0]), int(w.n[1]))
		var pay := maxi(1, int(round(float(w.price) * pn)))
		p.need = {"kind": "paper", "item": String(w.item), "n": pn, "price": pay, "t": 45.0}
		p.needLine = String(_pax_say(["trade", "paper"], "Kupię papier."))
		# autorka (18 grudnia): wydruk to książka, gazeta albo inna rzecz, którą wybiera pasażer; widać tylko okładkę
		if String(w.item) == "wydruk":
			var cv := print_cover_pick()
			if not cv.is_empty():
				p.need.cover = cv
		return true
	return false


const FOODS := ["danie", "ryz", "makaron", "warzywa", "owoce"]
const BLAST_PARTS := ["rdzen", "kondensator", "zasilacz", "rezonator", "soczewki", "cewki", "stabilizator", "przewody_wn", "oslona", "detonator"]


func _ebook_open() -> bool:
	for q in Game.run.passengers:
		if q.need != null and String(q.need.get("kind", "")) == "ebook":
			return true
	return false


## Jedzenie, które gracz ma, inne niż mięso (najwięcej sztuk).
func _food_have() -> String:
	# ciepłe danie (z solą i pieprzem) idzie pierwsze
	if float(Game.run.items.get("danie", 0)) >= 1.0:
		return "danie"
	var best := ""
	for f in FOODS:
		if float(Game.run.items.get(f, 0)) >= 1.0 and (best == "" or float(Game.run.items.get(f, 0)) > float(Game.run.items.get(best, 0))):
			best = f
	return best


func _food_item_price(item: String = "") -> int:
	var mul := 2.0 if item == "danie" else 1.0
	return maxi(1, int(round(float(pax_rule("trade", {}).get("foodItemPrice", 4)) * mul * pet_trade_mul())))


func food_price(p: Dictionary, sandwich: bool) -> int:
	var T: Dictionary = pax_rule("trade", {})
	if sandwich:
		return maxi(1, int(round(float(T.get("sandwichPrice", 9)))))
	return maxi(1, int(round(float(p.need.n) * float(T.get("foodPrice", 0.25)) * pet_trade_mul())))


func _trade_options(p: Dictionary, out: Dictionary) -> void:
	var kind := String(p.need.get("kind", ""))
	if kind == "food":
		var n := int(p.need.n)
		out.options.append({"id": "sell_meat", "label": "Mięso ×%d (+%s)" % [n, Pal.fmt(food_price(p, false))], "ok": float(Game.run.items.get("mieso", 0)) >= float(n)})
		if Ext.inv_count("kanapka") >= 1.0:
			out.options.append({"id": "sell_sandwich", "label": "Kanapka (+%s)" % Pal.fmt(food_price(p, true)), "ok": true})
		var fh := _food_have()
		if fh != "":
			out.options.append({"id": "sell_food", "label": "%s (+%s)" % [Data.item_name(fh), Pal.fmt(_food_item_price(fh))], "ok": true})
	elif kind == "paper":
		var it := String(p.need.item)
		var have: float = float(Game.run.items.get(it, 0)) if Data.items.has(it) else Ext.inv_count(it)
		out.options.append({"id": "sell_paper", "label": "%s ×%d (+%s)" % [Data.item_name(it), int(p.need.n), Pal.fmt(int(p.need.price))], "ok": have >= float(p.need.n)})
		# okładka wydruku, który wybrał pasażer (jedna strona w rozmowie)
		var cv := print_cover(p.need.get("cover"))
		if not cv.is_empty():
			out.cover = cv
	elif kind == "ebook":
		out.options.append({"id": "ebook_give", "label": "Daj: %s" % Data.item_name("druk"), "ok": float(Game.run.items.get("druk", 0)) >= 1.0})
	elif kind == "sell":
		out.options.append({"id": "buy", "label": "Kup: %s ×%d za %s" % [Data.item_name(String(p.need.item)), int(p.need.n), Pal.fmt(int(p.need.price))], "ok": float(Game.run.items.get("pieniadze", 0)) >= float(p.need.price)})
	out.options.append({"id": "refuse", "label": "Nie teraz", "ok": true})


func _trade_do(p: Dictionary, opt: String) -> Dictionary:
	var lines := ["pax", "trade"]
	match opt:
		"sell_meat":
			var n := int(p.need.n)
			if float(Game.run.items.get("mieso", 0)) < float(n):
				return {"text": "Nie masz tyle mięsa.", "close": false}
			var money := food_price(p, false)
			Game.add("mieso", -n)
			Game.add("pieniadze", money)
			p.need = null
			Bus.sfx.emit("coin")
			return {"text": _say(lines + ["ateMeat"], "Płaci: +{money}.").replace("{money}", Pal.fmt(money)), "close": true}
		"sell_sandwich":
			if Ext.inv_count("kanapka") < 1.0:
				return {"text": "Nie masz kanapki.", "close": false}
			var money2 := food_price(p, true)
			Ext._inv_take("kanapka", 1.0)
			Game.add("pieniadze", money2)
			p.need = null
			Bus.sfx.emit("coin")
			return {"text": _say(lines + ["ateSandwich"], "Płaci więcej: +{money}.").replace("{money}", Pal.fmt(money2)), "close": true}
		"sell_food":
			var fh := _food_have()
			if fh == "":
				return {"text": "Nie masz jedzenia.", "close": false}
			var money3 := _food_item_price(fh)
			Game.add(fh, -1)
			Game.add("pieniadze", money3)
			p.need = null
			Bus.sfx.emit("coin")
			return {"text": "+%s." % Pal.fmt(money3), "close": true}
		"sell_paper":
			var it := String(p.need.item)
			var n4 := float(p.need.n)
			var have: float = float(Game.run.items.get(it, 0)) if Data.items.has(it) else Ext.inv_count(it)
			if have < n4:
				return {"text": "Nie masz tyle.", "close": false}
			var money4 := int(p.need.price)
			Ext._pay({it: n4})
			Game.add("pieniadze", money4)
			p.need = null
			Bus.sfx.emit("coin")
			return {"text": "+%s." % Pal.fmt(money4), "close": true}
		"ebook_give":
			if float(Game.run.items.get("druk", 0)) < 1.0:
				return {"text": "Nie masz przełożonej książki.", "close": false}
			Game.add("druk", -1)
			var pay := float(p.need.get("price", 60))
			Game.add("pieniadze", pay)
			p.need = null
			Bus.sfx.emit("coin")
			return {"text": "+%s." % Pal.fmt(pay), "close": true}
		"buy":
			var price := float(p.need.price)
			if float(Game.run.items.get("pieniadze", 0)) < price:
				return {"text": "Nie stać cię.", "close": false}
			var item := String(p.need.item)
			var n2 := int(p.need.n)
			Game.add("pieniadze", -price)
			_give(item, float(n2))
			p.need = null
			Bus.sfx.emit("coin")
			return {"text": _say(lines + ["bought"], "Kupujesz.").replace("{item}", Data.item_name(item)).replace("{n}", str(n2)).replace("{money}", Pal.fmt(price)), "close": true}
	return {"text": "", "close": true}


## Łowca na postoju: czasem przynosi kanapkę z rozbitej piekarni innego świata.
func _hunter_find() -> void:
	if not trade_unlocked() or mu("v_hunter") <= 0:
		return
	if not Rng.chance(float(pax_rule("trade", {}).get("sandwichFind", 0.3))):
		return
	if Ext._inv_add("kanapka", 1.0):
		_log(_pax_say(["trade", "sandwichFound"], "Łowca przynosi kanapkę."), "good")


# ---------------------------------------------------------------- mężczyzna w niedźwiedzim polarze (przed pierwszym demonem)

func bear_look() -> Dictionary:
	return {"gender": "m", "age": 1, "skin": 2, "hair": 1, "hairStyle": 0, "top": 2, "topStyle": 0, "pants": 1, "hat": -1, "glasses": 0, "beard": 1, "era": 9}


func _bear_arrive() -> void:
	var r = Game.run
	var v = _v()
	_ensure_meta()
	if bool(Game.meta.v2.get("watch", false)) or int(v.get("bearPid", 0)) != 0 or not life_ok("bear"):
		return
	var p := Game.make_passenger("pomocnik", false)
	p.name = _pax_say(["bear", "name"], "Mężczyzna w niedźwiedzim polarze")
	p.look = bear_look()
	p.bear = true
	p.bearStep = 0
	p.chat = true
	p.chatT = 99999.0
	p.liar = false
	p.traitor = false
	p.ticket = false
	p.stow = null
	place(p)
	r.passengers.append(p)
	v.bearPid = int(p.id)
	var text := _pax_say(["bear", "board"], "Wsiada mężczyzna w niedźwiedzim polarze. Coś przy nim błyszczy.")
	_log(text, "info")
	_ev("bear", {"pid": int(p.id), "text": text})


func _bear_speak(p: Dictionary, out: Dictionary) -> void:
	var step := int(p.get("bearStep", 0))
	out.kind = "bear"
	match step:
		0:
			out.text = _pax_say(["bear", "seen"], "Przy polarze coś błyszczy. To zegarek.")
			out.options.append({"id": "bear_ask", "label": "Zapytaj o zegarek", "ok": true})
			out.options.append({"id": "close", "label": "Innym razem", "ok": true})
		1:
			out.text = "„%s”" % _pax_say(["bear", "free"], "Nic nie jest za darmo.")
			out.options.append({"id": "bear_what", "label": _pax_say(["bear", "what"], "Czego chce pan w zamian?"), "ok": true})
		2:
			out.text = _pax_say(["bear", "think"], "Chce darmowych przejazdów.")
			out.options.append({"id": "bear_ok", "label": "Okej", "ok": true})
			out.options.append({"id": "bear_no", "label": "Nie", "ok": true})
		_:
			out.text = ""
			out.options.append({"id": "close", "label": "Zamknij", "ok": true})


func _bear_choose(p: Dictionary, opt: String) -> Dictionary:
	match opt:
		"bear_ask":
			p.bearStep = 1
			return {"text": "Ty: „%s”\nOn: „%s”" % [_pax_say(["bear", "ask"], "Mogę się przyjrzeć?"), _pax_say(["bear", "free"], "Nic nie jest za darmo.")], "close": false}
		"bear_what":
			p.bearStep = 2
			return {"text": "", "close": false}
		"bear_ok", "bear_no":
			var yes := opt == "bear_ok"
			p.bearStep = 3
			p.chat = false
			_ensure_meta()
			var m: Dictionary = Game.meta.v2
			var first: bool = not bool(m.get("paxTrade", false))
			m.paxTrade = true
			if yes:
				m.watch = true
				p.freeRide = true
				tale("bear")
			var text := _pax_say(["bear", "yes" if yes else "no"], "")
			if first:
				text += "\n" + _pax_say(["bear", "trade"], "Od tej rozmowy pasażerowie chętniej z tobą handlują.")
			pax_note(p, _pax_say(["facts", "watch"], "Zegarek tyka.") if yes else "")
			_ev("bear_done", {"pid": int(p.id), "yes": yes, "trade": true})
			return {"text": text, "close": false}
	return {"text": "", "close": true}


# ---------------------------------------------------------------- dioda kasownika

# ---------------------------------------------------------------- dojazdy i dioda (bez losowania)

## Kasownik zna wszystkich pasażerów: każdy wsiada i wysiada na tym samym przystanku, jedzie do pracy
## i z powrotem (jeden cykl). Gapowicza widać od razu, bo energia życiowa jest jak DNA.
func pax_special(p: Dictionary) -> bool:
	return bool(p.get("scientist", false)) or bool(p.get("bear", false)) or bool(p.get("lady", false)) or bool(p.get("freeRide", false)) or bool(p.get("story", false)) or bool(p.get("tvKeep", false)) \
			or (bool(p.get("sciTalk", false)) and not bool(p.get("sciDone", false))) or (bool(p.get("barTalk", false)) and not bool(p.get("barDone", false))) \
			or (bool(p.get("docTalk", false)) and not bool(p.get("docDone", false))) or bool(p.get("madman", false))


## Ile przystanków już jedzie (licznik przyjazdów w tej pętli, więc zawracanie na starcie nic nie psuje).
func pax_rode(p: Dictionary) -> int:
	return int(Game.run.stats.get("stations", 0)) - int(p.get("boardS", Game.run.stats.get("stations", 0)))


## Wraca z pracy do domu (dioda żółta).
func commute_home(p: Dictionary) -> bool:
	if p.has("toWork"):
		return not bool(p.toWork)
	return pax_rode(p) >= int(pax_rule("homeFrom", 2))


## Numer przystanku na rozkładzie, na którym stoi albo do którego jedzie pociąg.
func _here_stop() -> int:
	var r = Game.run
	if r == null:
		return Data.route_first()
	return Data.stop_no(int(r.station) if String(r.get("phase", "")) != "travel" else Game.next_station_n())


## Autorka (25 grudnia): „z przystanku z demonem z kolei żaden pasażer nie może wysiąść”. no: numer na rozkładzie.
func demon_stop(no: int) -> bool:
	return String(Data.stop_info(no).get("kind", "")) == "demon"


## Pierwszy przystanek po bieżącym (w kierunku jazdy), na którym da się wysiąść: następny, a gdy to przystanek
## demona, pierwszy zwykły po nim (naukowiec i kobieta z baru po rozmowie).
func next_off_stop() -> int:
	return Data.stop_no(_open_from(Game.next_station_n()))


## Licznik pierwszego przystanku od licznika c (razem z nim), który nie jest przystankiem demona.
func _open_from(c: int) -> int:
	var k := c
	while k < c + Data.day_len() and demon_stop(Data.stop_no(k)):
		k += 1
	return k


## Przystanki demona minięte tuż przed _here_stop() (zwykle żaden albo jeden).
func _demon_passed() -> Array:
	var out := []
	var r = Game.run
	if r == null:
		return out
	var n: int = int(r.station) if String(r.get("phase", "")) != "travel" else Game.next_station_n()
	var k := 1
	while k <= Data.day_len() and demon_stop(Data.stop_no(n - k)):
		out.append(Data.stop_no(n - k))
		k += 1
	return out


## Stałe przystanki pasażera: wsiada na `from` (dom, jeśli jedzie do pracy), wysiada na drugim.
func _set_commute(p: Dictionary, from: int, to_work: bool) -> void:
	var stops: Array = Data.commute_stops()
	if stops.is_empty():
		return
	if not stops.has(from):
		from = int(Rng.pick(stops))
	var other := stops.duplicate()
	other.erase(from)
	var to: int = int(Rng.pick(other)) if not other.is_empty() else from
	p.toWork = to_work
	p.stopH = from if to_work else to
	p.stopW = to if to_work else from


## Przystanek, na którym pasażer wysiądzie.
func pax_dest(p: Dictionary) -> int:
	return int(p.get("stopW", 0)) if bool(p.get("toWork", true)) else int(p.get("stopH", 0))


## none: nie oddał sekundy życia (gapowicz) · home: wraca do domu · paid: jedzie do pracy
func ticket_kind(p: Dictionary) -> String:
	if p.is_empty() or pax_special(p):
		return "paid"
	if bool(p.get("gapa", false)):
		return "none"
	return "home" if commute_home(p) else "paid"


# ---------------------------------------------------------------- pula ludzi
## Odpowiedź autorki: „Zawsze ci sami ludzie, jakby świat się nie zmienia; gracz umiera i wraca do życia z nowymi
## rzeczami”. Pula ok. 1000 postaci (v2_rules.people), ok. 100 powtarza się często. Kto zginie, zostanie wyrzucony
## albo zniknie, nie wraca. Wpisy z dziennika i sojusznicy zostają po śmierci (world_carry / world_store).
const PEOPLE_KEYS := ["id", "no", "name", "job", "age", "world", "quirk", "look", "home", "marks", "liar", "liarKnown",
	"stressN", "stopH", "stopW", "toWork", "traitor", "trKind", "trWhy", "spoke", "empathy", "allyNo", "reg"]
const WORLD_KEYS := ["paxLog", "paxSeq", "markSeq", "allies"]


func people_on() -> bool:
	return Game.meta != null and int(_rule(["people", "size"], 0)) > 0


func _people() -> Dictionary:
	_ensure_meta()
	var m: Dictionary = Game.meta.v2
	if typeof(m.get("people")) != TYPE_DICTIONARY:
		m.people = {}
	var P: Dictionary = m.people
	for k in ["p", "gone"]:
		if typeof(P.get(k)) != TYPE_DICTIONARY:
			P[k] = {}
	if not P.has("no"):
		P.no = 0
	if not P.has("regs"):
		P.regs = 0
	return P


## Numer pasażera na całą grę (ta sama osoba ma zawsze ten sam numer).
func people_no() -> int:
	var P := _people()
	P.no = int(P.no) + 1
	return int(P.no)


## Do puli trafiają zwykli pasażerowie (też podróżnicy); nie mężczyzna w polarze, naukowiec, starsza pani itp.
func people_ok(p: Dictionary) -> bool:
	if p.is_empty() or bool(p.get("noPool", false)) or pax_special(p):
		return false
	for k in ["scientist", "bear", "lady", "tvKeep", "ftWoman"]:
		if bool(p.get(k, false)):
			return false
	return true


func _people_rec(p: Dictionary, old: Dictionary = {}) -> Dictionary:
	var rec := {}
	for k in PEOPLE_KEYS:
		if p.has(k):
			var x = p[k]
			rec[k] = x.duplicate(true) if typeof(x) == TYPE_DICTIONARY or typeof(x) == TYPE_ARRAY else x
	if old.has("reg"):
		rec.reg = old.reg
	return rec


## Nowa osoba trafia do puli od razu (część z nich to stali pasażerowie, „reg”).
func people_keep(p: Dictionary) -> void:
	if not people_on() or not people_ok(p):
		return
	var P := _people()
	var key := str(int(p.id))
	if P.gone.has(key):
		return
	if not P.p.has(key):
		var reg := int(P.regs) < int(_rule(["people", "regular"], 100)) and Rng.chance(float(_rule(["people", "regMark"], 0.25)))
		if reg:
			P.regs = int(P.regs) + 1
		p.reg = reg
	P.p[key] = _people_rec(p, P.p.get(key, {}))


## Osoba znika na zawsze (danina, wyrzucenie, ciemność na czarnym przystanku, więzienie, śmierć w wagonie).
func people_gone(p: Dictionary) -> void:
	# obłąkaniec nie jest w puli, ale oddany albo zabity też już nie wraca
	if bool(p.get("madman", false)) and Game.meta != null:
		_ensure_meta()
		Game.meta.v2.madmanGone = true
	# kobieta z baru oddana albo zabita przed rozmową też już nie wraca
	if bool(p.get("barTalk", false)) and not bool(p.get("barDone", false)) and Game.meta != null:
		_ensure_meta()
		Game.meta.v2.barTalk = "gone"
	if not people_on() or p.is_empty():
		return
	var P := _people()
	var key := str(int(p.get("id", -1)))
	if P.p.has(key) and bool(P.p[key].get("reg", false)):
		P.regs = maxi(0, int(P.regs) - 1)
	P.p.erase(key)
	P.gone[key] = true


func _present_ids() -> Dictionary:
	var out := {}
	var r = Game.run
	if r == null:
		return out
	for p in r.passengers:
		out[str(int(p.id))] = true
	for p in r.get("offTrain", []):
		out[str(int(p.id))] = true
	if typeof(r.get("x")) == TYPE_DICTIONARY:
		for c in r.x.get("prison", []):
			out[str(int(c.get("id", -1)))] = true
	return out


## Ktoś z puli, kogo teraz nie ma w pociągu ani na przystankach; {} = nowa osoba (pula jeszcze niepełna).
func people_draw(job: String = "") -> Dictionary:
	if not people_on() or Game.run == null:
		return {}
	var P := _people()
	var here := _present_ids()
	var tr_full := traitor_count() >= int(pax_rule("maxTraitors", 6))
	var regs := []
	var rest := []
	var dues := []
	var now := int(Game.meta.get("stats", {}).get("stations", 0))
	for key in P.p.keys():
		if here.has(key):
			continue
		var rec: Dictionary = P.p[key]
		# zniknięty w ciemności wraca dopiero po swoim czasie, a potem przy pierwszej okazji
		if rec.has("darkBack") and int(rec.darkBack) > now:
			continue
		if job != "" and String(rec.get("job", "")) != job:
			continue
		if job == "" and String(rec.get("job", "")) == "podroznik" and not traveler_ok():
			continue
		if bool(rec.get("traitor", false)) and (tr_full or not life_ok("traitors")):
			continue
		if rec.has("darkBack"):
			dues.append(rec)
		elif bool(rec.get("reg", false)):
			regs.append(rec)
		else:
			rest.append(rec)
	if not dues.is_empty():
		return _people_back(Rng.pick(dues))
	var full := people_full()
	if job != "" and not full and Rng.chance(float(_rule(["people", "sameJobNew"], 0.35))):
		return {}
	if not regs.is_empty() and (rest.is_empty() or Rng.chance(float(_rule(["people", "regularChance"], 0.5)))):
		return _people_back(Rng.pick(regs))
	if not full:
		return {}
	if not rest.is_empty():
		return _people_back(Rng.pick(rest))
	return {}


func people_full() -> bool:
	return _people().p.size() >= int(_rule(["people", "size"], 1000))


func _people_back(rec: Dictionary) -> Dictionary:
	var dark := rec.has("darkBack")
	rec.erase("darkBack")
	var p: Dictionary = rec.duplicate(true)
	if dark:
		_dark_forget(p)
	p.seat = -1
	p.need = null
	p.changedAt = int(Game.run.station)
	p.poolBack = true
	Ext.decorate_passenger(p, true)
	decorate_pax(p)
	return p


## Zapis wszystkich obecnych do puli (jak wyglądają, zdrajcy, co o nich wiadomo).
func people_sync() -> void:
	if not people_on() or Game.run == null:
		return
	var P := _people()
	var all: Array = Game.run.passengers.duplicate()
	all.append_array(Game.run.get("offTrain", []))
	for p in all:
		var key := str(int(p.get("id", -1)))
		if P.p.has(key) and people_ok(p):
			P.p[key] = _people_rec(p, P.p[key])


## Na początku życia: dziennik „Pasażerowie” i sojusznicy z poprzedniego życia (świat się nie zmienia).
func world_carry() -> void:
	if not people_on():
		return
	var w = Game.meta.v2.get("world", {})
	var v = _v()
	if typeof(w) != TYPE_DICTIONARY or v == null:
		return
	for k in WORLD_KEYS:
		if w.has(k):
			var x = w[k]
			v[k] = x.duplicate(true) if typeof(x) == TYPE_DICTIONARY or typeof(x) == TYPE_ARRAY else x


## Przy śmierci: zapamiętaj ludzi, dziennik i sojuszników na następne życie.
func world_store() -> void:
	if not people_on() or Game.run == null:
		return
	people_sync()
	var v = _v()
	var w := {}
	for k in WORLD_KEYS:
		if v.has(k):
			var x = v[k]
			w[k] = x.duplicate(true) if typeof(x) == TYPE_DICTIONARY or typeof(x) == TYPE_ARRAY else x
	Game.meta.v2.world = w


## Prompt 32: na przystanku wysiadają ci, dla których to przystanek pracy albo domu. Czekają tam (praca albo noc)
## do następnego przejazdu pociągu i wsiadają z powrotem (commute_board). Zdrajcy nie wysiadają: nie mają domu.
func commute_leave() -> int:
	var r = Game.run
	if not r.has("offTrain"):
		r.offTrain = []
	var here := _here_stop()
	# autorka (25 grudnia): na przystanku demona nikt nie wysiada
	if demon_stop(here):
		return 0
	# kto miał wysiąść na przystanku demona (stary zapis), wysiada na pierwszym zwykłym po nim i odtąd to jego przystanek
	var passed := _demon_passed()
	var now := int(r.stats.get("stations", 0))
	var n := 0
	for i in range(r.passengers.size() - 1, -1, -1):
		var p: Dictionary = r.passengers[i]
		if pax_special(p) or bool(p.get("traitor", false)) or _is_punching(p.id):
			continue
		if not p.has("stopH"):
			if pax_rode(p) < int(pax_rule("ride", 5)):
				continue
		elif pax_dest(p) != here:
			if not passed.has(pax_dest(p)):
				continue
			if bool(p.get("toWork", true)):
				p.stopW = here
			else:
				p.stopH = here
		r.passengers.remove_at(i)
		n += 1
		if not p.has("stopH"):
			continue
		# wraca do domu: czasem przestaje jeździć (zmiana pracy, przeprowadzka)
		if not bool(p.toWork) and Rng.chance(float(_rule(["route", "retire"], 0.08))):
			continue
		p.toWork = not bool(p.toWork)
		p.offAt = now
		r.offTrain.append(p)
	var cap := int(Data.v2.get("route", {}).get("offMax", 160))
	while r.offTrain.size() > cap:
		r.offTrain.remove_at(0)
	return n


## Wsiadają ci, którzy czekają na tym przystanku od poprzedniego przejazdu pociągu.
func commute_board() -> int:
	var r = Game.run
	if not r.has("offTrain"):
		return 0
	var here := _here_stop()
	var now := int(r.stats.get("stations", 0))
	var n := 0
	for i in range(r.offTrain.size() - 1, -1, -1):
		if r.passengers.size() >= int(Game.S.capacity):
			break
		var p: Dictionary = r.offTrain[i]
		var at := int(p.stopH) if bool(p.toWork) else int(p.stopW)
		if at != here or now <= int(p.get("offAt", now)):
			continue
		r.offTrain.remove_at(i)
		p.boardS = now
		p.gapa = Rng.chance(float(pax_rule("stowBoard", 0.08)))
		p.need = null
		place(p)
		r.passengers.append(p)
		n += 1
	return n


## Pasażerowie na starcie wsiedli wcześniej, na różnych przystankach, i jadą do pracy albo do domu.
func stagger_start() -> void:
	var ride := int(pax_rule("ride", 5))
	var now := int(Game.run.stats.get("stations", 0))
	var here := _here_stop()
	for p in Game.run.passengers:
		p.boardS = now - Rng.irange(0, ride - 1)
		var stops: Array = Data.commute_stops()
		stops.erase(here)
		if stops.size() < 2:
			continue
		# kto wraca z puli, ma swój dom i pracę (świat się nie zmienia)
		if not bool(p.get("poolBack", false)) or not p.has("stopH"):
			_set_commute(p, int(Rng.pick(stops)), Rng.chance(0.5))
		# wysiada gdzieś dalej, nie tam, gdzie właśnie stoi pociąg
		if pax_dest(p) == here:
			p.toWork = not bool(p.toWork)


## red: nie dał sekundy życia · green: dał · yellow: wraca do domu
## Autorka (17–18 grudnia): maszynka pokazuje TYLKO bilet: zielona = jedzie do pracy, żółta = wraca do domu, czerwona = gapowicz.
func ticket_led(kind: String) -> String:
	return {"none": "red", "home": "yellow"}.get(kind, "green")


func show_led(kind: String) -> void:
	var v = _v()
	if v == null:
		return
	v.led = {"led": ticket_led(kind), "t": 2.5}
	_ev("led", {"led": ticket_led(kind)})


func led_state() -> String:
	var v = _v()
	if v == null or typeof(v.get("led")) != TYPE_DICTIONARY:
		return ""
	return String(v.led.led) if float(v.led.get("t", 0.0)) > 0.0 else ""


## Czerwona dioda: pasażer nie dał sekundy życia i staje się gapowiczem (decyzja jak przy gapowiczu).
func stow_from_ticket(p: Dictionary) -> bool:
	var stories: Array = Ext.stow_pool()
	if stories.is_empty() or p.get("stow") != null:
		return false
	p.stow = Rng.pick(stories).id
	_log(_pax_say(["ledRed"], "Dioda kasownika świeci na czerwono: {name} nie oddaje sekundy życia.").replace("{name}", String(p.name)), "bad")
	_ev("stow", {"pid": int(p.id)})
	return true


## Oddani demonowi: wpis w dzienniku zostaje, z dopiskiem.
func on_tribute_given(given: Array) -> void:
	var v = _v()
	if v == null:
		return
	# odpowiedź autorki: gapowicz zatrzymany w pociągu i oddany demonowi zamiast kogoś ważnego (+5 raz na grę)
	for p in given:
		if bool(p.get("stowTaken", false)):
			tale("stow")
	if not v.has("paxLog"):
		return
	for p in given:
		if v.paxLog.has(str(int(p.id))):
			pax_note(p, _pax_say(["facts", "tributeF" if _fem(p) else "tribute"], "Oddany demonowi."))


# =====================================================================
# Walizki na przystankach (odpowiedź autorki): zostawili je pasażerowie, którzy zapomnieli bagażu,
# umarli albo zniknęli. Rzeczy odblokowują się z fabułą (najdalszy przystanek) i z kolejnymi podejściami.
# =====================================================================

func suit_rule(key: String, def = null):
	return _rule(["suitcase", key], def)


# ---------------------------------------------------------------- bagaż pasażerów (Prompt 30)

## Kolory opasek na czarnych walizkach ze sprzętem, w kolejności z `luggage.bands`.
const BANDS := ["green", "blue", "yellow", "red", "brown", "white", "pink", "orange"]


func lug_rule(key: String, def = null):
	return _rule(["luggage", key], def)


## Numer koloru opaski dla fachu (-1: fach bez czarnej walizki).
func job_band(job: String) -> int:
	var b: Dictionary = lug_rule("bands", {})
	for i in BANDS.size():
		if (b.get(BANDS[i], []) as Array).has(job):
			return i
	return -1


## Bagaż w wyglądzie: look.bag 1 walizka, 2 duży plecak, 3 czarna walizka na sprzęt z opaską look.band;
## look.bagV to odmiana kształtu, look.bagC odcień, żeby walizki różniły się wyglądem.
func give_luggage(p: Dictionary) -> void:
	var L = p.get("look")
	if typeof(L) != TYPE_DICTIONARY:
		return
	var band := job_band(String(p.get("job", "")))
	L.bagC = Rng.irange(0, 4)
	if band >= 0:
		L.bag = 3
		L.band = band
		L.bagV = Rng.irange(0, 2)
		return
	L.erase("band")
	if Rng.chance(float(lug_rule("pack", 0.2))):
		L.bag = 2
		L.bagV = Rng.irange(0, 2)
	else:
		L.bag = 1
		L.bagV = Rng.irange(0, 5)


## Czy gracz zna znaczenie choć jednego koloru opaski (wpisy w „Informacjach” po sytuacjach).
func bands_known() -> bool:
	for c in BANDS:
		if info_known(band_info_id(String(c))):
			return true
	return false


func band_info_id(color: String) -> String:
	return "band" + color.capitalize()


## Słowa do wpisu: kto ({who}), {verb} i fach w narzędniku ({job}).
func band_vars(job: String, f: bool) -> Dictionary:
	var forms: Array = Data.story.get("bandJob", {}).get(job, [job_name(job), job_name(job)])
	return {"who": "Kobieta" if f else "Facet", "verb": "okazała" if f else "okazał", "job": String(forms[1 if f else 0])}


## Odpowiedź autorki: kolor opaski gracz poznaje, gdy dowie się, jaki fach ma ktoś z czarną walizką
## (w pierwszej grze zielony najpierw z historii z umierającym pasażerem). Bez listy wszystkich kolorów.
func _band_learn(p: Dictionary) -> void:
	var L: Dictionary = p.get("look", {})
	if int(L.get("bag", 0)) != 3:
		return
	# w pierwszej grze zielony kolor gracz poznaje dopiero z historii z umierającym
	if not info_known(band_info_id("green")) and not bool(Game.meta.v2.get("firstTestDone", false)) and int(Game.meta.loops) == 0:
		return
	var b := job_band(String(p.get("job", "")))
	if b < 0 or b != int(L.get("band", -1)):
		return
	info_unlock(band_info_id(String(BANDS[b])), band_vars(String(p.job), _fem(p)))


## Poziom walizek: 0 na start, +1 za każdy próg najdalszego przystanku albo za każde podejście po śmierci.
func suitcase_tier() -> int:
	var at: Array = suit_rule("tierAt", [10, 20])
	var best := maxi(int(Game.meta.get("bestStation", 0)), int(Game.run.station) if Game.run != null else 0)
	var by_st := 0
	for t in at:
		if best >= int(t):
			by_st += 1
	var pool: Array = suit_rule("pool", [[]])
	return clampi(maxi(by_st, int(Game.meta.get("loops", 0))), 0, pool.size() - 1)


## Ilu pasażerów ubyło od ostatniego odjazdu (umarli, zniknęli, wyrzuceni, oddani).
func pax_lost_check() -> void:
	var v = _v()
	if v == null:
		return
	if int(v.get("paxDepart", -1)) >= 0:
		v.paxLost = int(v.get("paxLost", 0)) + maxi(0, int(v.paxDepart) - Game.run.passengers.size())
	v.paxDepart = -1


func maybe_suitcase() -> void:
	var v = _v()
	var r = Game.run
	if v == null:
		return
	var ch := minf(float(suit_rule("max", 0.85)), float(suit_rule("chance", 0.3)) + float(suit_rule("perLost", 0.15)) * int(v.get("paxLost", 0)))
	if not Rng.chance(ch):
		return
	v.paxLost = 0
	var ttl := float(suit_rule("ttl", 20.0))
	r.loot.append({"id": Game.next_uid(), "item": "ubrania", "qty": 1.0, "bag": true, "suit": true, "u": 0.15 + Rng.next() * 0.7, "v": 0.6 + Rng.next() * 0.3, "ttl": ttl, "maxTtl": ttl})


func _suit_give(e: Dictionary) -> String:
	var id := String(e.id)
	var nn: Array = e.get("n", [1, 1])
	var n := Rng.irange(int(nn[0]), int(nn[1]))
	if bool(e.get("med", false)):
		var v = _v()
		v.meds[id] = int(v.meds.get(id, 0)) + n
		_mark_med(id)
		return "%s ×%d" % [med_name(id), n]
	if Data.items.has(id):
		Game.add(id, float(n))
	elif not Ext._inv_add(id, float(n)):
		return ""
	return "%s ×%d" % [Data.item_name(id), n]


func _open_suitcase() -> void:
	var pool: Array = suit_rule("pool", [[]])
	var all := []
	for t in suitcase_tier() + 1:
		all.append_array(pool[t].filter(func(e): return tree_ok(e)))
	var rr: Array = suit_rule("rolls", [2, 3])
	var got := []
	# Prompt 29: aparat gracz dostaje od pasażera: leży w pierwszej walizce otwartej po dzienniku
	if camera_due():
		Game.add("aparat", 1.0)
		got.append(Data.item_name("aparat"))
	for i in Rng.irange(int(rr[0]), int(rr[1])):
		if all.is_empty():
			break
		var idx := int(Rng.weighted(range(all.size()), func(k): return float(all[k].get("w", 1.0))))
		var txt := _suit_give(all[idx])
		all.remove_at(idx)
		if txt != "":
			got.append(txt)
	_ev("suitcase", {"items": got})
	_log("Walizka: %s." % ", ".join(got), "good")
	Bus.sfx.emit("good")


## Podróżnik przynosi później też rzeczy z walizek (od poziomu `travelerTier`).
func suitcase_traveler_pool() -> Array:
	var out := []
	var tier := suitcase_tier()
	var from := int(suit_rule("travelerTier", 1))
	if tier < from:
		return out
	var pool: Array = suit_rule("pool", [[]])
	for t in range(from, tier + 1):
		for e in pool[t]:
			if bool(e.get("med", false)) or not Data.items.has(String(e.id)):
				continue
			out.append({"item": String(e.id), "n": e.get("n", [1, 1]), "price": 5, "w": 0.5})
	return out


# =====================================================================
# Skrytka za obrazem (przetrwa śmierć) i duża skrzynia w pokoju (odpowiedź autorki)
# =====================================================================

func store_rule(key: String, def = null):
	return _rule(["storage", key], def)


func _store_have(id: String) -> float:
	return float(Game.run.items.get(id, 0)) if Data.items.has(id) else Ext.inv_count(id)


func _store_take_from_player(id: String, n: float) -> void:
	if Data.items.has(id):
		Game.add(id, -n)
	else:
		Ext._inv_take(id, n)


func _store_give_player(id: String, n: float) -> float:
	if Data.items.has(id):
		Game.add(id, n)
		return n
	var given := 0.0
	for i in int(n):
		if not Ext._inv_add(id, 1):
			break
		given += 1.0
	return given


## Rzeczy gracza, które można odłożyć (półka bez pieniędzy i mięsa, plus ekwipunek).
func storable() -> Array:
	var out := []
	if Game.run == null:
		return out
	for k in Game.run.items.keys():
		if k in ["pieniadze", "mieso"] or float(Game.run.items[k]) < 1.0:
			continue
		out.append({"id": String(k), "n": int(floor(float(Game.run.items[k])))})
	var x = Game.run.get("x")
	if typeof(x) == TYPE_DICTIONARY:
		for k in x.get("inv", {}).keys():
			if float(x.inv[k]) >= 1.0:
				out.append({"id": String(k), "n": int(x.inv[k])})
	return out


func stash() -> Dictionary:
	_ensure_meta()
	return Game.meta.v2.stash


## Do skrytki za obrazem: najwyżej `stashSlots` rodzajów, po `stashMax` sztuk.
func stash_put(id: String, n: int) -> int:
	if location() != "pokoj" or not stash_open():
		return 0
	var s := stash()
	if not s.has(id) and s.size() >= int(store_rule("stashSlots", 3)):
		return 0
	var room := int(store_rule("stashMax", 10)) - int(s.get(id, 0))
	var k := mini(mini(n, room), int(floor(_store_have(id))))
	if k <= 0:
		return 0
	_store_take_from_player(id, k)
	s[id] = int(s.get(id, 0)) + k
	Bus.sfx.emit("card")
	return k


func stash_take(id: String) -> int:
	var s := stash()
	if location() != "pokoj" or not s.has(id) or not stash_open():
		return 0
	var k := int(_store_give_player(id, float(s[id])))
	s[id] = int(s[id]) - k
	if int(s[id]) <= 0:
		s.erase(id)
	return k


func chest() -> Dictionary:
	var v = _v()
	return v.chest if v != null else {}


func chest_put(id: String, n: int) -> int:
	if location() != "pokoj":
		return 0
	var k := mini(n, int(floor(_store_have(id))))
	if k <= 0:
		return 0
	_store_take_from_player(id, k)
	var c := chest()
	var e: Dictionary = c.get(id, {"n": 0, "since": int(Game.run.station)})
	e.n = int(e.n) + k
	e.since = int(Game.run.station)
	c[id] = e
	Bus.sfx.emit("card")
	return k


func chest_take(id: String) -> int:
	var c := chest()
	if location() != "pokoj" or not c.has(id):
		return 0
	var k := int(_store_give_player(id, float(c[id].n)))
	c[id].n = int(c[id].n) - k
	if int(c[id].n) <= 0:
		c.erase(id)
	return k


## Kłódka na skrzynię: od przystanku `lockStation`, kupiona w drzewku.
func chest_locked() -> bool:
	return mu("x_lock") > 0


## Rzeczy leżące w skrzyni za długo może podebrać zdrajca albo pasażer na gapę.
func chest_theft() -> void:
	var c := chest()
	if c.is_empty() or chest_locked():
		return
	var r = Game.run
	var thief := false
	for p in r.passengers:
		if bool(p.get("traitor", false)) or bool(p.get("gapa", false)) or p.get("stow") != null:
			thief = true
			break
	if not thief:
		return
	var after := int(store_rule("chestAfter", 3))
	for id in c.keys():
		var e: Dictionary = c[id]
		if int(r.station) - int(e.since) < after or not Rng.chance(float(store_rule("chestTheft", 0.35))):
			continue
		var tk: Array = store_rule("chestTake", [0.2, 0.5])
		var k := maxi(1, int(round(float(e.n) * (float(tk[0]) + Rng.next() * (float(tk[1]) - float(tk[0]))))))
		e.n = int(e.n) - k
		if int(e.n) <= 0:
			c.erase(id)
		_ev("chest_theft", {"item": id, "n": k})
		return


# =====================================================================
# Życie 0 (odpowiedź autorki): samouczek z duchem przed pierwszym życiem
# =====================================================================
# Nowa gra: wspomnienie z baru, pokój na 5. przystanku (pociąg stoi), duch starszego konduktora (widzi go tylko gracz,
# niewyraźny), napisy, jak się co klika, pytania do pięciu pasażerów, danina na ślepo (demon milczy), dłuższy przejazd
# 5 → 4 z kobietą szukającą lekarza, ucieczka na 4. przystanku i ekran „Nie uciekniesz.” w kolorze ducha. Bez ekranu
# punktów; numer życia się nie zmienia (meta.loops zostaje 0), 1. życie zaczyna się jak dotąd na 4. przystanku.
# Punkt za samouczek (meta.v2.tutPt) dochodzi dopiero przy pierwszej prawdziwej śmierci.

const L0_ASK_N := 5
const L0_ORDER := ["room", "ghost", "punch", "pick0", "pick", "win0", "win", "win2", "mercy", "serve", "think2", "look", "talk0", "ask", "demon0", "demon", "ride", "ride2", "ride3", "woman", "ft44", "think3", "out", "over"]


## Życie 0: czy samouczek doszedł już do danego kroku (poza życiem 0 zawsze tak).
## Okno pokazuje się dopiero przy napisie o oknie (Prompt 31: nic przed swoim etapem).
func l0_reached(step: String) -> bool:
	if not life0():
		return true
	return L0_ORDER.find(String(_l0().get("step", "room"))) >= L0_ORDER.find(step)


func l0_rule(key: String, def = null):
	return _rule(["life0", key], def)


func _l0_say(path: Array, fallback: String) -> String:
	return _say(["life0"] + path, fallback)


## Czy nowa gra zaczyna się od życia 0 (zapis go jeszcze nie przeszedł).
func life0_due() -> bool:
	if Game.meta == null or not bool(l0_rule("on", false)):
		return false
	_ensure_meta()
	return not bool(Game.meta.v2.get("life0Done", false)) and int(Game.meta.get("loops", 0)) == 0


## Trwa życie 0.
func life0() -> bool:
	var l := _l0()
	return not l.is_empty() and String(l.get("step", "")) != "over"


func _l0() -> Dictionary:
	var v = _v()
	return v.l0 if v != null and typeof(v.get("l0")) == TYPE_DICTIONARY else {}


## Start życia 0 (Game.start_run, gdy life0_due): pociąg stoi na 5. przystanku, konduktor budzi się w pokoju.
func life0_start() -> void:
	var v = _v()
	if v == null:
		return
	v.l0 = {"step": "room", "t": 0.0, "said": {}, "asked": 0, "hint": "", "ghost": false, "trig": {}}
	v.location = "pokoj"


## Pociąg nie odjeżdża sam z 5. przystanku: demon przychodzi, gdy samouczek dojdzie do daniny.
func l0_holds() -> bool:
	return life0()


## Dłuższy przejazd 5 → 4: pociąg dojeżdża dopiero po rozmowie z kobietą i myśli o ucieczce.
func l0_ride_hold() -> bool:
	var l := _l0()
	if l.is_empty() or String(l.step) == "over":
		return false
	return not (String(l.step) == "out" and float(l.t) >= float(l0_rule("endWait", 5.0)))


## Demon milczy (życie 0) albo jest nieobecny (od połowy 9. części).
func demon_quiet() -> bool:
	return demon_absent() or life0()


func _l0_step(step: String) -> void:
	var l := _l0()
	l.step = step
	l.t = 0.0


func _l0_ghost(key: String, fallback: String) -> void:
	var l := _l0()
	if l.said.has(key):
		return
	l.said[key] = true
	_ev("ghost_say", {"text": _l0_say(["ghost", key], fallback)})


func _l0_think(key: String, fallback: String) -> void:
	var l := _l0()
	if l.said.has(key):
		return
	l.said[key] = true
	_ev("self_say", {"text": _l0_say([key], fallback)})


## Myśl ze `story_v2.thoughts` jako krok samouczka (zwykłe myśli w życiu 0 same nie przychodzą, _think_hit):
## od razu słowami konduktora, raz na całą grę (meta.v2.thought[id] = -1, jak po zwykłej myśli).
func _l0_thought(id: String) -> void:
	_ensure_meta()
	var m: Dictionary = Game.meta.v2
	if typeof(m.get("thought")) != TYPE_DICTIONARY:
		m.thought = {}
	if int(m.thought.get(id, 0)) < 0:
		return
	for t in Data.story.get("thoughts", []):
		if String(t.get("id", "")) == id and String(t.get("text", "")) != "":
			m.thought[id] = -1
			_ev("self_say", {"text": String(t.text)})
			return


func _l0_hint(key: String) -> void:
	var l := _l0()
	l.hint = key
	_ev("l0_hint", {"key": key})


## Coś, co samouczek czeka, aż gracz zrobi: punch | pick | window | talk.
func l0_on(what: String) -> void:
	var l := _l0()
	if l.is_empty() or String(l.step) == "over":
		return
	l.trig[what] = true


func _l0_trig(what: String) -> bool:
	var l := _l0()
	return bool(l.trig.get(what, false))


## Bilety do skasowania w wagonie konduktora (na stole demona nikt nie wsiada, więc dostają je ci, którzy siedzą).
func _l0_tickets() -> void:
	var ids := []
	for p in Rng.shuffle(Game.run.passengers.duplicate()):
		if ids.size() >= int(l0_rule("tickets", 3)):
			break
		if int(p.get("wagon", 0)) == wagon() and pax_visible(p) and not pax_special(p):
			ids.append(p.id)
	board_tickets(ids)


func _l0_loot() -> void:
	var r = Game.run
	for i in int(l0_rule("loot", 2)):
		Game.spawn_loot("car")
		var l: Dictionary = r.loot[r.loot.size() - 1]
		l.ttl = 9999.0
		l.maxTtl = 9999.0


## Pięciu pasażerów z wykrzyknikiem; pytania idą po kolei, niezależnie od tego, kogo gracz zagada pierwszego.
func _l0_marks() -> void:
	var here := []
	var other := []
	for p in Rng.shuffle(Game.run.passengers.duplicate()):
		if not pax_visible(p) or pax_special(p) or bool(p.get("ticket", false)):
			continue
		if int(p.get("wagon", 0)) == wagon():
			here.append(p)
		else:
			other.append(p)
	var pick := []
	# jeśli pociąg ma więcej wagonów, dwie osoby czekają w sąsiednich (napis „Q i E”)
	for p in other.slice(0, 2):
		pick.append(p)
	for p in here:
		if pick.size() >= L0_ASK_N:
			break
		pick.append(p)
	for p in pick:
		p.chat = true
		p.chatT = 99999.0
		p.l0q = true
		p.need = null


func _tick_l0(dt: float) -> void:
	var l := _l0()
	if l.is_empty() or String(l.step) == "over":
		return
	l.t = float(l.t) + dt
	var t := float(l.t)
	var gap := float(l0_rule("gap", 3.5))
	match String(l.step):
		"room":
			if t >= 1.0:
				_l0_think("think1", "Co tu się dzieje? Muszę zobaczyć, co się dzieje.")
			if l.said.has("think1") and location() == "wagon":
				l.ghost = true
				_l0_ghost("hello", "Tylko ty mnie widzisz.")
				_l0_step("ghost")
		"ghost":
			if t >= gap:
				_l0_tickets()
				_l0_hint("punch")
				l.trig.erase("punch")
				_l0_step("punch")
		"punch":
			if _l0_trig("punch"):
				_l0_hint("")
				_l0_ghost("punch", "Ignorujesz mnie.")
				_l0_step("pick0")
		"pick0":
			if t >= gap:
				_l0_loot()
				_l0_hint("pick")
				l.trig.erase("pick")
				_l0_step("pick")
		"pick":
			if _l0_trig("pick"):
				_l0_hint("")
				_l0_ghost("pick", "Szukaj dobrze, rozglądaj się.")
				_l0_step("win0")
		"win0":
			if t >= gap:
				_l0_hint("window")
				l.trig.erase("window")
				_l0_step("win")
		"win":
			if _l0_trig("window"):
				_l0_hint("")
				# sekundę przed słowami ducha przez szybę przebija się czarna plama z potworną twarzą
				_ev("scare", {"big": true, "dur": float(l0_rule("scareDur", 1.1))})
				_l0_step("win2")
		"win2":
			if t >= 1.0:
				_l0_ghost("window", "Za oknem coś jest.")
				_l0_step("mercy")
		"mercy":
			if t >= gap + 1.5:
				_l0_ghost("mercy", "")
				_l0_step("serve")
		"serve":
			if t >= float(l0_rule("longWait", 11.0)):
				_l0_ghost("serve", "Zapamiętuj, ucz się… I służ.")
				_l0_step("think2")
		"think2":
			if t >= gap + 1.0:
				_l0_think("think2", "Dlaczego obudziłem się w pociągu i pracuję jako konduktor?")
				_l0_step("look")
		"look":
			if t >= gap + 1.0:
				_l0_ghost("look", "Patrz, jak się gapią, może coś wiedzą.")
				_l0_marks()
				_l0_step("talk0")
		"talk0":
			if t >= gap:
				_l0_ghost("talk", "Rozmawiaj, dużo rozmawiaj.")
				_l0_hint("talk")
				_l0_step("ask")
		"ask":
			if int(l.asked) >= L0_ASK_N:
				_l0_hint("")
				l.ghost = false
				_l0_step("demon0")
			elif t >= gap * 2.0 and wagons() > 1 and String(l.hint) == "talk" and _l0_marks_away():
				_l0_hint("wagon")
		"demon0":
			if t >= gap:
				_l0_step("demon")
				Game.enter_demon()
				var d = Game.run.demon
				if typeof(d) == TYPE_DICTIONARY:
					d.line = _l0_say(["demonAsk"], "Czy muszę to robić?")
					d.lineWho = "player"
				_ev("l0_demon", {})
		"ride":
			# pierwszy test jest zawsze w samouczku: myśli po daninie (t1, potem t21), dopiero potem kobieta pyta o lekarza
			if t >= 1.0:
				if not _ft().is_empty():
					_l0_thought("t1")
				_l0_step("ride2")
		"ride2":
			if t >= gap:
				if not _ft().is_empty():
					_l0_thought("t21")
				_l0_step("ride3")
		"ride3":
			if t >= float(l0_rule("rideWait", 5.0)):
				var ft := _ft()
				if ft.is_empty() or String(ft.stage) == "done":
					_l0_step("think3")
				else:
					_ft_ask()
					if String(ft.stage) == "ask":
						_l0_step("woman")
		"woman":
			if String(_ft().get("stage", "")) == "done":
				_l0_step("ft44")
		"ft44":
			# pierwsza nieufność do kobiety (myśl t44, wybór autorki 17 grudnia), potem myśl o ucieczce; pociąg czeka (l0_ride_hold)
			if t >= gap:
				_l0_thought("t44")
				_l0_step("think3")
		"think3":
			if t >= gap:
				_l0_think("think3", "Muszę stąd uciec, nie chcę nikomu służyć.")
				_l0_step("out")


## Czy ktoś z wykrzyknikiem czeka w innym wagonie niż konduktor.
func _l0_marks_away() -> bool:
	var here_left := 0
	var away := 0
	for p in Game.run.passengers:
		if bool(p.get("l0q", false)):
			if int(p.get("wagon", 0)) == wagon():
				here_left += 1
			else:
				away += 1
	return away > 0 and here_left == 0


## Rozmowa z kimś z wykrzyknikiem w życiu 0: gracz pyta, pasażer odpowiada.
func _l0_speak(p: Dictionary, out: Dictionary) -> void:
	var l := _l0()
	var qs: Array = Data.story.get("life0", {}).get("ask", [])
	var i := clampi(int(l.get("asked", 0)), 0, maxi(0, qs.size() - 1))
	out.kind = "story"
	out.text = ""
	if qs.is_empty():
		out.options.append({"id": "close", "label": "Zamknij", "ok": true})
		return
	out.options.append({"id": "l0_ask", "label": String(qs[i].get("q", "")), "ok": true})


func _l0_choose(p: Dictionary, opt: String) -> Dictionary:
	var l := _l0()
	if opt != "l0_ask" or not bool(p.get("l0q", false)):
		return {"text": "", "close": true}
	var qs: Array = Data.story.get("life0", {}).get("ask", [])
	var i := clampi(int(l.get("asked", 0)), 0, maxi(0, qs.size() - 1))
	p.l0q = false
	p.chat = false
	l.asked = int(l.asked) + 1
	_ev("l0_ask", {"pid": int(p.id), "n": int(l.asked)})
	# odpowiedź zostaje, aż gracz zamknie rozmowę (długie zdania); bez „Porozmawiaj”, którego w życiu 0 nie ma
	return {"text": String(qs[i].get("a", "")) if not qs.is_empty() else "", "close": true, "stay": true}


## Po daninie: odjazd z 5. przystanku, dłuższy przejazd.
func _l0_depart() -> void:
	var l := _l0()
	if l.is_empty() or String(l.step) != "demon":
		return
	_l0_step("ride")
	# kobieta zapyta o lekarza w tej jeździe, nie po następnym przystanku
	var ft := _ft()
	if not ft.is_empty():
		ft.arr = 1


## 4. przystanek: konduktor wybiega z pociągu. Ekran w kolorze ducha, bez punktów; potem 1. życie.
func life0_escape() -> void:
	var r = Game.run
	var l := _l0()
	if l.is_empty():
		return
	l.step = "over"
	l.ghost = false
	l.hint = ""
	_ensure_meta()
	Game.meta.v2.life0Done = true
	Game.meta.v2.tutPt = int(l0_rule("point", 1))
	world_store()
	r.over = true
	r.demon = null
	Game.death = null
	Save.save()
	_ev("l0_end", {"text": _l0_say(["end"], "Nie uciekniesz.")})


## Punkt za samouczek, doliczany przy pierwszej prawdziwej śmierci (Game.die).
func tut_point() -> int:
	_ensure_meta()
	var n := int(Game.meta.v2.get("tutPt", 0))
	Game.meta.v2.tutPt = 0
	return n


## Napis na dole ekranu w życiu 0: jak się co klika (klawisze z ustawień).
func l0_hint_text() -> String:
	var l := _l0()
	var key := String(l.get("hint", ""))
	if key == "":
		return ""
	var t := _l0_say(["hints", key], "")
	for a in ["szukaj", "okno", "wagon_lewo", "wagon_prawo"]:
		t = t.replace("{%s}" % a, Settings.key_text(a))
	return t


func l0_ghost_on() -> bool:
	var l := _l0()
	return not l.is_empty() and bool(l.get("ghost", false)) and String(l.step) != "over"


# =====================================================================
# Odpowiedź autorki: osiągnięcia za głaskanie i rzadkie mini jumpscare'y

## Zwierzę pogłaskane (Game.click_pet, gdy już nie cieszy się poprzednim). Licznik na całą grę (meta.v2.pets);
## 20 i 50 pogłaskań to osiągnięcia kolekcjonerskie (meta.v2.achv), bez punktów i bez komunikatu w trakcie gry.
func pet_petted() -> void:
	_ensure_meta()
	think("t8")
	var m = Game.meta.v2
	m.pets = int(m.get("pets", 0)) + 1
	achv_check()


## Autorka (18 grudnia): zamiast zadań osiągnięcia jak na Steamie, np. 100 skasowanych biletów.
## Licznik na całą grę (meta.v2.stats, zostaje po śmierci); po każdej zmianie sprawdza osiągnięcia.
func stat_add(key: String, n: int = 1) -> void:
	_ensure_meta()
	var m: Dictionary = Game.meta.v2
	if typeof(m.get("stats")) != TYPE_DICTIONARY:
		m.stats = {}
	m.stats[key] = int(m.stats.get(key, 0)) + n
	achv_check()


## Licznik do osiągnięć: głaskanie w meta.v2.pets (jak w starych zapisach), reszta w meta.v2.stats.
func stat_value(key: String) -> int:
	_ensure_meta()
	var m: Dictionary = Game.meta.v2
	if key == "pets":
		return int(m.get("pets", 0))
	# zdjęcia i przejechane przystanki gra liczy na całą grę od początku (meta.stats)
	if key == "photos" or key == "stations":
		return int(Game.meta.stats.get(key, 0))
	var st = m.get("stats", {})
	return int(st.get(key, 0)) if typeof(st) == TYPE_DICTIONARY else 0


## Osiągnięcia z v2_rules: warunek {"stat": licznik, "n": ile} albo dawny {"pets": ile}. Zdobyte trafiają do meta.v2.achv,
## bez punktów i bez komunikatu w trakcie gry (widać je tylko w Kolekcji).
func achv_check() -> void:
	_ensure_meta()
	var m: Dictionary = Game.meta.v2
	if typeof(m.get("achv")) != TYPE_DICTIONARY:
		m.achv = {}
	var defs = Data.v2.get("achievements", {})
	if typeof(defs) != TYPE_DICTIONARY:
		return
	for id in defs.keys():
		var d = defs[id]
		if typeof(d) != TYPE_DICTIONARY or m.achv.has(id):
			continue
		var stat := String(d.get("stat", "pets" if d.has("pets") else ""))
		var need := int(d.get("n", d.get("pets", 0)))
		if stat != "" and need > 0 and stat_value(stat) >= need:
			m.achv[id] = true
			_ev("achievement", {"id": String(id), "hidden": true})


## Ile osiągnięć jest w grze. Autorka (30 grudnia): Kolekcja nie zdradza, jakie są; niezdobyte to puste pola.
func achievements_total() -> int:
	var defs = Data.v2.get("achievements", {})
	return defs.keys().filter(func(k): return String(k) != "_").size() if typeof(defs) == TYPE_DICTIONARY else 0


## Zdobyte osiągnięcia do Kolekcji w menu: [{id, name}], w kolejności z v2_rules.
func achievements() -> Array:
	var out := []
	var m = Game.meta.get("v2", {}) if Game.meta != null else {}
	var got = m.get("achv", {}) if typeof(m) == TYPE_DICTIONARY else {}
	var defs = Data.v2.get("achievements", {})
	if typeof(got) != TYPE_DICTIONARY or typeof(defs) != TYPE_DICTIONARY:
		return out
	for id in defs.keys():
		if String(id) != "_" and got.has(id):
			out.append({"id": String(id), "name": _say(["achievements", String(id)], String(id))})
	return out


## Mini jumpscare (czarna plama z twarzą przez szybę): średnio raz na scares.every sekund gry, nigdy w pierwszych
## scares.after sekundach życia ani w życiu 0. Rozmowy i stół demona sprawdza ekran (main.scare_ok).
func _tick_scare(dt: float) -> void:
	var r = Game.run
	if life0() or float(r.time) < float(_rule(["scares", "after"], 600.0)) or String(r.phase) == "demon":
		return
	var every := float(_rule(["scares", "every"], 3600.0))
	if every <= 0.0 or not Rng.chance(dt / every):
		return
	_ev("scare", {"big": false, "dur": float(_rule(["scares", "dur"], 0.5)), "mini": true})


# =====================================================================
# Odpowiedź autorki: ciemność w pociągu
# Czasem w czasie jazdy gaśnie światło i znika garstka pasażerów, czasem sojusznik. Część wraca po jakimś
# czasie i nie pamięta (sojusznik przestaje nim być i nie zna hasła; trzeba szukać kolejnych), reszta znika
# na zawsze. Częstotliwość w v2_rules.dark (wybrał Claude). Bez tekstów: gracz widzi ciemność i puste miejsca.
# =====================================================================

func dark_rule(key: String, def = null):
	return _rule(["dark", key], def)


## Ciemność w widoku (0..1): szybko gaśnie, wolniej wraca światło.
func dark_amt() -> float:
	var v = _v()
	if v == null:
		return 0.0
	var t := float(v.get("darkT", 0.0))
	if t <= 0.0:
		return 0.0
	var el := float(dark_rule("dur", 2.6)) - t
	# radio złapało czysty dźwięk: w wagonie konduktora światło tylko mruga
	var k := 0.25 if bool(v.get("darkSafe", false)) else 1.0
	return clampf(minf(el / 0.35, t / 0.7), 0.0, 1.0) * k


func dark_on() -> bool:
	var v = _v()
	return v != null and float(v.get("darkT", 0.0)) > 0.0


func _tick_dark(dt: float) -> void:
	var r = Game.run
	var v = _v()
	if float(v.get("darkT", 0.0)) > 0.0:
		v.darkT = maxf(0.0, float(v.darkT) - dt)
		# w najciemniejszej chwili ludzie znikają
		if not bool(v.get("darkDone", true)) and float(v.darkT) <= float(dark_rule("dur", 2.6)) * 0.55:
			v.darkDone = true
			_dark_take()
		if float(v.darkT) <= 0.0:
			_radio_drop()
		return
	if life0() or not life_ok("dark") or String(r.phase) != "travel" or r.eventId != null:
		return
	if float(r.time) < float(dark_rule("after", 900.0)):
		return
	var every := float(dark_rule("every", 3000.0))
	if every <= 0.0:
		return
	# odliczanie, nie rzut monetą: nigdy dwie ciemności tuż po sobie
	var ds := _dark_store()
	if not ds.has("darkWait"):
		var gap: Array = dark_rule("gap", [0.6, 1.4])
		ds.darkWait = every * lerpf(float(gap[0]), float(gap[gap.size() - 1]), Rng.next())
	ds.darkWait = float(ds.darkWait) - dt
	if float(ds.darkWait) > 0.0:
		return
	ds.erase("darkWait")
	dark_start()


## Odliczanie do ciemności liczy jazdę przez całą grę, nie od nowa w każdym życiu
## (przegląd 20 grudnia: w krótszych życiach jazdy nie starczało i ciemność była pierwszy raz w 18. życiu).
func _dark_store() -> Dictionary:
	_ensure_meta()
	return Game.meta.v2


## Gaśnie światło (też do testów i wycieczki).
func dark_start() -> void:
	var v = _v()
	if v == null or float(v.get("darkT", 0.0)) > 0.0:
		return
	v.darkT = float(dark_rule("dur", 2.6))
	v.darkDone = false
	v.darkSafe = false
	_radio_at_dark()
	_ev("dark", {"dur": float(v.darkT), "safe": bool(v.darkSafe)})


## Kto może zniknąć: zwykli pasażerowie (nie naukowiec, nie mężczyzna w polarze itp.), nie ten przy kasowaniu.
func _dark_ok(p: Dictionary) -> bool:
	if pax_special(p) or _is_punching(p.id) or p.has("impost") or bool(p.get("l0q", false)) or bool(p.get("ftWoman", false)):
		return false
	return true


func _dark_take() -> Array:
	var r = Game.run
	var w := wagon()
	var here := []
	var rest := []
	var al := []
	var safe := bool(_v().get("darkSafe", false))
	for p in r.passengers:
		if not _dark_ok(p):
			continue
		# radio ochroniło wagon konduktora: tam nikt nie znika
		if safe and int(p.get("wagon", 0)) == w:
			continue
		if not ally_of(p.id).is_empty():
			al.append(p)
		elif int(p.get("wagon", 0)) == w:
			here.append(p)
		else:
			rest.append(p)
	var tk: Array = dark_rule("take", [2, 4])
	var n := Rng.irange(int(tk[0]), int(tk[tk.size() - 1]))
	var out := []
	# czasem sojusznik
	var took_ally := false
	if not al.is_empty() and Rng.chance(float(dark_rule("ally", 0.2))):
		out.append(Rng.pick(al))
		took_ally = true
	# co najmniej jedno puste miejsce w wagonie konduktora, żeby gracz to zauważył
	if not here.is_empty() and out.size() < n:
		var q = Rng.pick(here)
		here.erase(q)
		out.append(q)
	var pool := here + rest
	while out.size() < n and not pool.is_empty():
		var q2 = Rng.pick(pool)
		pool.erase(q2)
		out.append(q2)
	var ids := []
	for p in out:
		_dark_vanish(p)
		ids.append(int(p.id))
	_ev("dark_take", {"ids": ids, "ally": took_ally})
	return ids


## Znika: z szansą wraca po jakimś czasie (i nie pamięta), inaczej na zawsze.
func _dark_vanish(p: Dictionary) -> void:
	var r = Game.run
	r.passengers.erase(p)
	if people_on() and people_ok(p) and Rng.chance(float(dark_rule("back", 0.5))):
		people_keep(p)
		var P := _people()
		var key := str(int(p.id))
		if P.p.has(key):
			var ba: Array = dark_rule("backAfter", [40, 120])
			P.p[key].darkBack = int(Game.meta.get("stats", {}).get("stations", 0)) + Rng.irange(int(ba[0]), int(ba[ba.size() - 1]))
			return
	people_gone(p)


## Odpowiedź autorki: ludzie, którzy znikają i pojawiają się ponownie, nie pamiętają. Kto był sojusznikiem,
## już nim nie jest (nie zna hasła); kto odmówił, nie pamięta odmowy. Dziennik konduktora zostaje.
func _dark_forget(p: Dictionary) -> void:
	p.erase("darkBack")
	p.erase("allyNo")
	p.erase("allyCall")
	p.erase("allyLeg")
	_ft_wit_forget(p)
	var v = _v()
	if v == null:
		return
	var was := false
	for a in allies().duplicate():
		if int(a.pid) == int(p.id):
			allies().erase(a)
			was = true
	_ev("dark_back", {"pid": int(p.id), "ally": was})



# =====================================================================
# Odpowiedź autorki: drugie (i ostatnie) pojawienie się ducha starszego konduktora
# Gdy sojusznik naukowiec zobaczy skrawek o maszynie, duch pojawia się wyraźniejszy (widać mundur) i mówi
# zdanie autorki. Interfejs woła ghost2_try(), gdy rozmowa jest zamknięta, a konduktor jest w wagonie.
# =====================================================================

func ghost2_on() -> bool:
	var v = _v()
	return v != null and float(v.get("ghost2T", 0.0)) > 0.0


func ghost2_try() -> bool:
	var r = Game.run
	if r == null or r.over or Game.meta == null or String(Game.meta.get("v2", {}).get("ghost2", "")) != "due":
		return false
	if location() != "wagon" or String(r.phase) == "demon" or life0():
		return false
	Game.meta.v2.ghost2 = "done"
	_v().ghost2T = float(_rule(["ghost2", "dur"], 9.0))
	_ev("ghost_say", {"text": _end_say("ghost", "")})
	return true


# ---------------------------------------------------------------- naukowiec przed sojusznikami (8e)

## Odpowiedź autorki (8e, wariant A, rozmowa z 11 grudnia): gdy pierwszy raz trzeba coś zbudować, czego konduktor
## nie umie (sojusznicy otwarci), na najbliższym zwykłym przystanku wsiada naukowiec: zawsze mężczyzna, inżynier
## z niebieską opaską. Konduktor sam go zagaduje; po rozmowie naukowiec zgadza się pomóc (przycisk „Sojusznik”
## na jego wpisie w dzienniku) i wysiada na następnym przystanku. Raz na całą grę (meta.v2.sciTalk: aboard | done).
func _st(key: String, def = ""):
	return Data.story.get("sciTalk", {}).get(key, def)


## Autorka (18 grudnia): przy pierwszej utracie części ciała konduktor woła o lekarza. Lekarz pomaga i zostaje sojusznikiem
## tylko według zwykłych zasad sojuszników; gdy się nie da albo lekarza nie ma, myśl „Lekarz w wagonie by się przydał.”
func _dt(key: String, def = ""):
	return Data.story.get("docTalk", {}).get(key, def)


func doc_on_limb() -> void:
	var r = Game.run
	if r == null or life0():
		return
	_ensure_meta()
	if bool(Game.meta.v2.get("docDone", false)):
		return
	r.v2.docDue = true


func _tick_doc() -> void:
	var r = Game.run
	var v: Dictionary = r.v2
	if not bool(v.get("docDue", false)) or r.phase != "travel" or location() != "wagon" or scene_active() or life0():
		return
	v.docDue = false
	_ensure_meta()
	Game.meta.v2.docDone = true
	_ev("self_say", {"text": String(_dt("ask", ""))})
	var docs: Array = []
	for q in r.passengers:
		if String(q.get("job", "")) == "lekarz" and not pax_special(q) and not bool(q.get("traitor", false)) \
				and not bool(q.get("impost", false)) and not bool(q.get("gapa", false)) and q.get("stow") == null:
			docs.append(q)
	if docs.is_empty() or Ext.bleeding_key() == "":
		think("t47")
		return
	var p: Dictionary = Rng.pick(docs)
	p.docTalk = true
	p.docStep = 0
	p.chat = true
	p.chatT = 99999.0
	p.need = null
	_seat_here(p)
	_ev("doc_talk", {"stage": "aboard", "pid": int(p.id)})


## Przenosi pasażera na wolne miejsce w wagonie konduktora.
func _seat_here(p: Dictionary) -> void:
	var w := wagon()
	if int(p.get("wagon", -1)) == w:
		return
	var used := {}
	for q in Game.run.passengers:
		if int(q.get("wagon", 0)) == w and q != p:
			used[int(q.seat)] = true
	var seat := 0
	while used.has(seat):
		seat += 1
	p.wagon = w
	p.seat = seat


func _doc_speak(p: Dictionary, out: Dictionary) -> void:
	var lines: Array = _dt("lines", [])
	var step := clampi(int(p.get("docStep", 0)), 0, lines.size() - 1)
	out.kind = "docTalk"
	out.text = "„%s”" % String(lines[step].get("him", ""))
	if step + 1 < lines.size():
		out.options.append({"id": "doc_next", "label": String(lines[step + 1].get("me", "")), "ok": true, "me": true})
	else:
		out.options.append({"id": "doc_end", "label": "Zamknij", "ok": true})


func _doc_choose(p: Dictionary, opt: String) -> Dictionary:
	var lines: Array = _dt("lines", [])
	if opt == "doc_next":
		p.docStep = int(p.get("docStep", 0)) + 1
		return {"text": "", "close": false}
	# koniec rozmowy: krwotok zatrzymany na stałe, wpis w dzienniku, sojusznik tylko według zasad
	p.docDone = true
	p.chat = false
	p.spoke = true
	var key := Ext.bleeding_key()
	if key != "":
		Ext.close_bleeding(key)
	pax_note(p, String(_dt("factF" if _fem(p) else "fact", "")), true)
	var added := false
	if can_ally(p) and not ally_pw_open():
		added = ally_add(int(p.id)) == ""
	if not added:
		think("t47")
	people_keep(p)
	_ev("doc_talk", {"stage": "done", "pid": int(p.id), "ally": added})
	return {"text": "", "close": true}


## Autorka (18 grudnia): ciekawostki o tym, co było kiedyś (teksty autorki: story_v2.curios.list, schemat w SCHEMATY.md).
## Znajduje się je w miejscach (skrytka, rzeczy zgubione, dron, toaleta, chłodnia, szafka, lustro, pokój) albo w krótkiej
## rozmowie z pasażerem, w której trzeba wybrać właściwe zdania. Zostają na całą grę (meta.v2.curios), widać je w Kolekcji.
func curios_found() -> Dictionary:
	_ensure_meta()
	if typeof(Game.meta.v2.get("curios")) != TYPE_DICTIONARY:
		Game.meta.v2.curios = {}
	return Game.meta.v2.curios


func _curio_list() -> Array:
	var l = Data.story.get("curios", {}).get("list", [])
	return l if typeof(l) == TYPE_ARRAY else []


func _curio_def(id: String) -> Dictionary:
	for c in _curio_list():
		if String(c.get("id", "")) == id:
			return c
	return {}


func _curio_pool(where: String) -> Array:
	var got := curios_found()
	# puste „where” = każde miejsce poza rozmową (autorka, 18 grudnia: „Gdzie” bez przypisania)
	return _curio_list().filter(func(c): return (String(c.get("where", "")) == where or (String(c.get("where", "")) == "" and where != "talk")) and not got.has(String(c.get("id", ""))) \
		and (String(c.get("face", "")) != "ft" or typeof(Game.meta.v2.get("ftLook")) == TYPE_DICTIONARY))


## Twarz na przodzie zdjęcia (np. "ft": kobieta z pierwszego testu), pusty słownik, gdy zdjęcie nie ma twarzy.
func curio_face(c: Dictionary) -> Dictionary:
	if String(c.get("face", "")) == "ft" and Game.meta != null and typeof(Game.meta.v2.get("ftLook")) == TYPE_DICTIONARY:
		return Game.meta.v2.ftLook
	return {}


func curio_try(where: String) -> Dictionary:
	if Game.run == null or life0():
		return {}
	var pool := _curio_pool(where)
	if pool.is_empty() or not Rng.chance(float(_rule(["curios", "chance"], 0.15))):
		return {}
	var c: Dictionary = Rng.pick(pool)
	_curio_get(c)
	return c


func _curio_get(c: Dictionary) -> void:
	curios_found()[String(c.id)] = true
	# autorka (18 grudnia): zdjęcie z podpisem z tyłu albo notatka (SCHEMATY.md, pkt 10)
	var photo := String(c.get("form", "")) == "zdjecie"
	_ev("curio", {"id": String(c.id), "title": String(c.get("title", "")), "form": String(c.get("form", "notatka")),
		"text": String(c.get("back", "")) if photo else String(c.get("text", "")), "date": String(c.get("date", "")), "face": curio_face(c), "art": String(c.get("art", ""))})


## Znalezione ciekawostki do Kolekcji: [{id, title, text}], w kolejności z listy autorki.
func curios() -> Array:
	var got := curios_found() if Game.meta != null else {}
	var out := []
	for c in _curio_list():
		if got.has(String(c.get("id", ""))):
			var photo := String(c.get("form", "")) == "zdjecie"
			out.append({"id": String(c.id), "title": String(c.get("title", "")), "form": String(c.get("form", "notatka")),
				"text": String(c.get("back", "")) if photo else String(c.get("text", "")), "date": String(c.get("date", "")), "face": curio_face(c), "art": String(c.get("art", ""))})
	return out


## Krótka rozmowa o ciekawostce: losowana raz na pasażera, gdy ma zwykłą rozmowę.
func _curio_roll(p: Dictionary) -> void:
	if p.has("curioRoll"):
		return
	p.curioRoll = true
	if life0() or pax_special(p) or p.get("need") != null or bool(p.get("traitor", false)) or p.has("impost") or bool(p.get("gapa", false)):
		return
	var pool := _curio_pool("talk")
	if pool.is_empty() or not Rng.chance(float(_rule(["curios", "talkChance"], 0.1))):
		return
	p.curio = String(Rng.pick(pool).id)
	p.curioStep = 0


func _curio_speak(p: Dictionary, out: Dictionary) -> void:
	var lines: Array = _curio_def(String(p.curio)).get("lines", [])
	var ln: Dictionary = lines[clampi(int(p.get("curioStep", 0)), 0, lines.size() - 1)]
	out.kind = "curio"
	out.text = "„%s”" % String(ln.get("him", ""))
	var opts := [{"id": "curio_ok", "label": String(ln.get("ok", "")), "ok": true, "me": true}]
	for b in ln.get("bad", []):
		opts.append({"id": "curio_bad", "label": String(b), "ok": true, "me": true})
	out.options = Rng.shuffle(opts)


func _curio_choose(p: Dictionary, opt: String) -> Dictionary:
	var c := _curio_def(String(p.get("curio", "")))
	var lines: Array = c.get("lines", [])
	if opt == "curio_ok":
		p.curioStep = int(p.get("curioStep", 0)) + 1
		if int(p.curioStep) < lines.size():
			return {"text": "", "close": false}
		_curio_get(c)
	# złe zdanie kończy rozmowę; ciekawostka zostaje do znalezienia u kogoś innego
	p.curioDone = true
	p.chat = false
	return {"text": "", "close": true}


func sci_talk_board() -> void:
	var r = Game.run
	if r == null or life0() or not ally_open() or float(r.time) < float(_rule(["sciTalk", "after"], 240.0)):
		return
	# przegląd początku gry: nie w tej samej chwili, w której demon zabrał coś i otworzył sojuszników
	if _v().has("allyOpenS") and int(r.stats.get("stations", 0)) - int(_v().allyOpenS) < int(_rule(["sciTalk", "afterOpen"], 3)):
		return
	_ensure_meta()
	var m: Dictionary = Game.meta.v2
	if String(m.get("sciTalk", "")) == "done":
		return
	for q in r.passengers:
		if bool(q.get("sciTalk", false)) and not bool(q.get("sciDone", false)):
			return
	var p: Dictionary = {}
	for i in 30:
		p = Game.make_passenger("inzynier", false)
		if String(p.get("look", {}).get("gender", "m")) == "m":
			break
	var look: Dictionary = p.look.duplicate()
	look.gender = "m"
	p.look = look
	give_luggage(p)
	p.erase("noPool")
	p.reg = true
	p.sciTalk = true
	p.empathy = true
	p.ticket = true
	p.stow = null
	p.traitor = false
	p.need = null
	for k in ["liar", "impost", "gapa"]:
		p.erase(k)
	p.chat = true
	p.chatT = 99999.0
	# czego konduktor szuka: zależnie od tego, co teraz trzeba zbudować
	var what := "other"
	for d in Ext.deficits():
		what = "train" if String(d.get("target", "")) == "train" else "body"
		break
	p.sciWhat = what
	place(p)
	var w := wagon()
	if int(p.wagon) != w:
		var used := {}
		for q in r.passengers:
			if int(q.get("wagon", 0)) == w:
				used[int(q.seat)] = true
		var seat := 0
		while used.has(seat):
			seat += 1
		p.wagon = w
		p.seat = seat
	r.passengers.append(p)
	people_keep(p)
	m.sciTalk = "aboard"
	_ev("sci_talk", {"stage": "aboard", "pid": int(p.id)})


func _sci_line(i: int, key: String):
	var lines: Array = _st("lines", [])
	if i < 0 or i >= lines.size():
		return ""
	return lines[i].get(key, "")


func _sci_talk_speak(p: Dictionary, out: Dictionary) -> void:
	var lines: Array = _st("lines", [])
	var step := int(p.get("sciStep", 0))
	var page := int(p.get("sciPage", 0))
	out.kind = "sciTalk"
	out.text = ""
	var him = _sci_line(step - 1, "him")
	var pages: Array = him if typeof(him) == TYPE_ARRAY else ([him] if String(him) != "" else [])
	if not pages.is_empty():
		out.text = "„%s”" % String(pages[clampi(page, 0, pages.size() - 1)])
	if page < pages.size() - 1:
		out.options.append({"id": "sci_more", "label": String(_st("more", "Dalej")), "ok": true})
		return
	if step < lines.size():
		var me := String(_sci_line(step, "me"))
		var what: Dictionary = _st("what", {})
		me = me.replace("{co}", String(what.get(String(p.get("sciWhat", "other")), what.get("other", ""))))
		out.options.append({"id": "sci_next", "label": me, "ok": true, "me": true})


func _sci_talk_choose(p: Dictionary, opt: String) -> Dictionary:
	var lines: Array = _st("lines", [])
	if opt == "sci_more":
		p.sciPage = int(p.get("sciPage", 0)) + 1
		return {"text": "", "close": false}
	if opt != "sci_next":
		return {"text": "", "close": true}
	var step := int(p.get("sciStep", 0)) + 1
	p.sciStep = step
	p.sciPage = 0
	if step < lines.size():
		return {"text": "", "close": false}
	# „Do widzenia.”: naukowiec zgadza się pomóc, zostaje w dzienniku i wysiada na następnym przystanku
	# (autorka, 25 grudnia: gdy następny to przystanek demona, na pierwszym zwykłym po nim)
	p.sciDone = true
	p.chat = false
	p.empathy = true
	p.spoke = true
	_ensure_meta()
	Game.meta.v2.sciTalk = "done"
	var next_stop := next_off_stop()
	p.toWork = true
	p.stopW = next_stop
	p.stopH = int(p.get("stopH", next_stop)) if int(p.get("stopH", next_stop)) != next_stop else int(Rng.pick(Data.commute_stops()))
	pax_note(p, String(_st("fact", "")), true)
	people_keep(p)
	_ev("sci_talk", {"stage": "done", "pid": int(p.id)})
	var after := String(_st("after", ""))
	if after != "":
		_ev("self_say", {"text": after})
	return {"text": "", "close": true}


# ---------------------------------------------------------------- radio (zapobieganie znikaniu w ciemności)

## Autorka (11 grudnia) wybrała radio: „połącz z tematem tunelu i fabułą gry, z dziwnymi głosami w tle; gracz mówi
## o tym naukowcom i wtedy zaczyna się myślenie; wymyśl sobie, poprawi się później”. Wymyślił Claude:
## po pierwszej ciemności na podłodze zostaje stare radio. Kilkanaście sekund jazdy przed każdą ciemnością radio
## szumi; gracz kręci gałką, a gdy złapie czysty dźwięk, światło w jego wagonie czasem nie gaśnie (tam nikt nie
## znika). Nie zawsze działa: szansa `radio.protect` według poziomu, a pasmo czystego dźwięku jest na każdym
## przystanku i w każdym dniu inne (ukryta „częstotliwość świata”, autorka: niczego nie wyjaśniać w grze).
## W szumie czasem słychać głosy; kto je usłyszał, może opowiedzieć o nich sojusznikowi-naukowcowi: naukowiec
## zaczyna myśleć i wzmacnia antenę (poziom radia +1, raz na naukowca, do `radio.max`). Radio zostaje po śmierci.
func radio_rule(key: String, def = null):
	return _rule(["radio", key], def)


func _rsay(key: String, def = ""):
	return Data.story.get("radio", {}).get(key, def)


func radio_lvl() -> int:
	if Game.meta == null or typeof(Game.meta.get("v2")) != TYPE_DICTIONARY:
		return 0
	var rd = Game.meta.v2.get("radio")
	return int(rd.get("lvl", 0)) if typeof(rd) == TYPE_DICTIONARY else 0


func radio_has() -> bool:
	return radio_lvl() > 0


## Po ciemności (dopóki gracz nie ma radia) na podłodze w wagonie konduktora zostaje stare radio.
func _radio_drop() -> void:
	var v = _v()
	var r = Game.run
	if v == null or r == null or radio_has():
		return
	for l in r.loot:
		if bool(l.get("radio", false)):
			return
	var ttl := float(radio_rule("ttl", 900.0))
	r.loot.append({"id": Game.next_uid(), "item": "osobliwosci", "qty": 1.0, "radio": true, "u": 0.2 + Rng.next() * 0.6, "v": 0.65 + Rng.next() * 0.25, "ttl": ttl, "maxTtl": ttl})
	_ev("radio", {"stage": "drop"})


## Gracz podnosi radio (Game.collect_loot).
func radio_take() -> void:
	_ensure_meta()
	if not radio_has():
		Game.meta.v2.radio = {"lvl": 1, "voices": 0, "told": {}}
	var t := String(_rsay("found", ""))
	if t != "":
		_log(t, "info")
	_ev("radio", {"stage": "found"})


## Ukryta „częstotliwość świata”: szerokość czystego pasma inna na każdym przystanku i w każdym dniu.
func radio_band() -> float:
	var r = Game.run
	var v = _v()
	var w: Array = radio_rule("world", [0.55, 1.25])
	var x := 0.5
	if r != null and v != null:
		x = float(_mix(int(r.station) + 7, int(v.get("cycle", 0)) + 3)) / 1000.0
	return float(radio_rule("band", 0.09)) * lerpf(float(w[0]), float(w[w.size() - 1]), x)


func radio_on() -> bool:
	var v = _v()
	return v != null and bool(v.get("radioOn", false))


func radio_tuned() -> bool:
	var v = _v()
	if not radio_on():
		return false
	return absf(float(v.get("radioPos", 0.5)) - float(v.get("radioT", 0.5))) <= radio_band()


## Siła sygnału 0..1 (do miernika): im bliżej czystego dźwięku, tym więcej.
func radio_signal() -> float:
	var v = _v()
	if not radio_on():
		return 0.0
	return 1.0 - clampf(absf(float(v.get("radioPos", 0.5)) - float(v.get("radioT", 0.5))) / 0.5, 0.0, 1.0)


func radio_tune(pos: float) -> void:
	var v = _v()
	if v == null or not radio_on():
		return
	v.radioPos = clampf(pos, 0.0, 1.0)


func radio_view() -> Dictionary:
	var v = _v()
	if v == null or not radio_has():
		return {}
	return {"on": radio_on(), "pos": float(v.get("radioPos", 0.5)), "sig": radio_signal(), "tuned": radio_tuned(),
		"voice": String(v.get("radioVoice", "")), "lvl": radio_lvl()}


func _tick_radio(dt: float) -> void:
	var v = _v()
	var r = Game.run
	if v == null or r == null or not radio_has():
		return
	if float(v.get("radioVoiceT", 0.0)) > 0.0:
		v.radioVoiceT = float(v.radioVoiceT) - dt
		if float(v.radioVoiceT) <= 0.0:
			v.radioVoice = ""
	if radio_on():
		v.radioAt = float(v.get("radioAt", 0.0)) + dt
		if not bool(v.get("radioVoiceDone", false)) and float(v.radioAt) >= float(radio_rule("voiceAt", 6.0)):
			v.radioVoiceDone = true
			if Rng.chance(float(radio_rule("voice", 0.4))):
				var vs: Array = _rsay("voices", [])
				if not vs.is_empty():
					v.radioVoice = String(Rng.pick(vs))
					v.radioVoiceT = float(radio_rule("voiceDur", 5.0))
					var rd: Dictionary = Game.meta.v2.radio
					rd.voices = int(rd.get("voices", 0)) + 1
					info_unlock("radioVoices")
					_ev("radio", {"stage": "voice", "text": String(v.radioVoice)})
		return
	# szum zaczyna się, gdy do ciemności zostało kilkanaście sekund jazdy
	if float(v.get("darkT", 0.0)) > 0.0 or not _dark_store().has("darkWait"):
		return
	if float(_dark_store().darkWait) > float(radio_rule("warn", 25.0)):
		return
	v.radioOn = true
	v.radioT = 0.08 + Rng.next() * 0.84
	v.radioPos = fposmod(float(v.radioT) + 0.3 + Rng.next() * 0.4, 1.0)
	v.radioAt = 0.0
	v.radioVoiceDone = false
	_ev("radio", {"stage": "hiss"})


## Ciemność przyszła: czy radio ochroniło wagon konduktora.
func _radio_at_dark() -> void:
	var v = _v()
	if v == null or not radio_on():
		return
	var tuned := radio_tuned()
	if tuned:
		var pr: Array = radio_rule("protect", [0.45, 0.6, 0.75])
		v.darkSafe = Rng.chance(float(pr[clampi(radio_lvl() - 1, 0, pr.size() - 1)]))
	v.radioOn = false
	info_unlock("radio")
	if bool(v.darkSafe):
		info_unlock("radioTune")
	_ev("radio", {"stage": "safe" if bool(v.darkSafe) else ("fail" if tuned else "miss")})


## Sojusznik-naukowiec może usłyszeć o głosach z radia (raz każdy), dopóki radio da się jeszcze wzmocnić.
func radio_tell_ok(p: Dictionary) -> bool:
	if p.is_empty() or not radio_has() or ally_of(p.get("id", -1)).is_empty() or not is_scientist(p):
		return false
	var rd: Dictionary = Game.meta.v2.radio
	if int(rd.get("voices", 0)) <= 0 or radio_lvl() >= int(radio_rule("max", 3)):
		return false
	return not (rd.get("told", {}) as Dictionary).has(str(int(p.id)))


func _radio_tell(p: Dictionary) -> Dictionary:
	if not radio_tell_ok(p):
		return {"text": "", "close": true}
	var rd: Dictionary = Game.meta.v2.radio
	if typeof(rd.get("told")) != TYPE_DICTIONARY:
		rd.told = {}
	rd.told[str(int(p.id))] = true
	rd.lvl = mini(int(radio_rule("max", 3)), radio_lvl() + 1)
	info_unlock("radioTold")
	var lines: Array = _rsay("told", [])
	var text := String(Rng.pick(lines)) if not lines.is_empty() else ""
	var better := String(_rsay("better", ""))
	if better != "":
		_log(better, "info")
	_ev("radio", {"stage": "told", "pid": int(p.id), "lvl": radio_lvl()})
	return {"text": text, "close": false}


# ---------------------------------------------------------------- myśli konduktora (autorka, 17 grudnia)

## Myśli pod nosem (`story_v2.thoughts`), każda raz na całą grę, w swojej chwili: `ev` rodzaj zdarzenia,
## `when` pola zdarzenia, `prefix` początek pola, `n` która to taka chwila. Myśl czeka, aż skończy się rozmowa
## w tle, i nie wchodzi tuż po innej. W życiu 0 same nie przychodzą: pierwszy test jest zawsze w samouczku, więc
## jego myśli (t1, t21 po daninie, t44 po śmierci pasażera) pokazuje _tick_l0 jako swoje kroki (_l0_thought), każdą raz.
func think(id: String) -> void:
	for t in Data.story.get("thoughts", []):
		if String(t.get("id", "")) == id:
			_think_hit(t)
			return


func _think_hit(t: Dictionary) -> bool:
	if Game.meta == null or Game.run == null or life0():
		return false
	_ensure_meta()
	var m: Dictionary = Game.meta.v2
	if typeof(m.get("thought")) != TYPE_DICTIONARY:
		m.thought = {}
	var id := String(t.get("id", ""))
	var c := int(m.thought.get(id, 0))
	if c < 0 or life_no() < int(t.get("life", 0)):
		return false
	c += 1
	if c < int(t.get("n", 1)):
		m.thought[id] = c
		return false
	m.thought[id] = -1
	var v = _v()
	if typeof(v.get("thinkQ")) != TYPE_ARRAY:
		v.thinkQ = []
	# „aloud”: konduktor mówi to na głos (część 11, do demona), więc w cudzysłowie jak mowa, nie myśl
	v.thinkQ.append(("„%s”" % String(t.get("text", ""))) if bool(t.get("aloud", false)) else String(t.get("text", "")))
	return true


func _think_same(a, b) -> bool:
	if typeof(b) == TYPE_FLOAT or typeof(b) == TYPE_INT:
		return (typeof(a) == TYPE_FLOAT or typeof(a) == TYPE_INT) and float(a) == float(b)
	return str(a) == str(b)


func _think_on(kind: String, info: Dictionary) -> void:
	if kind == "self_say" or Game.run == null:
		return
	for t in Data.story.get("thoughts", []):
		if String(t.get("ev", "")) != kind:
			continue
		var ok := true
		var w: Dictionary = t.get("when", {})
		for k in w.keys():
			if not _think_same(info.get(k), w[k]):
				ok = false
		var px: Dictionary = t.get("prefix", {})
		for k in px.keys():
			if not str(info.get(k, "")).begins_with(str(px[k])):
				ok = false
		if ok and _think_hit(t):
			return


## Myśli czekają, aż ktoś skończy mówić na pasku (zdanie nowego sojusznika), żeby go nie zasłonić.
func think_hold(sec: float) -> void:
	var v = _v()
	if v != null:
		v.thinkT = maxf(float(v.get("thinkT", 0.0)), sec)


func _tick_think(dt: float) -> void:
	var v = _v()
	var r = Game.run
	if v == null or r == null:
		return
	if typeof(v.get("atSeen")) != TYPE_DICTIONARY:
		v.atSeen = {}
	for t in Data.story.get("thoughts", []):
		if t.has("at") and not v.atSeen.has(String(t.id)) and float(r.time) >= float(t.at) and life_no() >= int(t.get("life", 0)) and not life0():
			v.atSeen[String(t.id)] = true
			_think_hit(t)
	v.thinkT = maxf(0.0, float(v.get("thinkT", 0.0)) - dt)
	if typeof(v.get("thinkQ")) != TYPE_ARRAY or v.thinkQ.is_empty() or float(v.thinkT) > 0.0 or not talk_now().is_empty() or ghost2_on():
		return
	_ev("self_say", {"text": String(v.thinkQ.pop_front())})
	v.thinkT = 6.0


# ---------------------------------------------------------------- część 10 i 11 (autorka, 17 grudnia)

func _bt(key: String, def = null):
	return Data.story.get("barTalk", {}).get(key, def)


## Część 10 (autorka, 9 grudnia: „kobieta z baru w pociągu go nie pamięta, smutny nie słyszy zwierzaka, zdrajca zabija
## losowego sojusznika”). Smutek zostaje na całą grę, także po śmierci (autorka, 1 stycznia: „bo to jest jego historia”).
func bar_sad() -> bool:
	var v = _v()
	return v != null and (bool(Game.meta.get("v2", {}).get("barSad", false)) or bool(v.get("barSad", false)))


## Kogo zabije zdrajca w smutku konduktora: losowy sojusznik, który jedzie pociągiem; raz na grę (meta.v2.barKill).
## {} = nie teraz (bez smutku, już było albo żaden sojusznik nie jedzie).
func _bar_victim(t: Dictionary) -> Dictionary:
	if not bar_sad():
		return {}
	_ensure_meta()
	if bool(Game.meta.v2.get("barKill", false)):
		return {}
	var pool := []
	for a in allies():
		var p := _passenger(int(a.pid))
		if not p.is_empty() and int(p.id) != int(t.get("id", -1)) and not _is_punching(p.id):
			pool.append(p)
	if pool.is_empty():
		return {}
	var out: Dictionary = Rng.pick(pool)
	return out


## Część 10: kobieta z baru wsiada do pociągu (inna rzeczywistość, nie pamięta konduktora). Raz na grę.
func bar_talk_board() -> void:
	var r = Game.run
	if r == null or life0() or not life_ok("barWoman") or float(r.time) < float(_rule(["barTalk", "after"], 300.0)):
		return
	_ensure_meta()
	var m: Dictionary = Game.meta.v2
	# done: rozmowa była; gone: oddana albo zabita przed rozmową (już nie wraca). Gdy konduktor zginął przed rozmową,
	# wsiada znowu (jak naukowiec przy sciTalk), inaczej część 10 przepadłaby na całą grę.
	if String(m.get("barTalk", "")) in ["done", "gone"]:
		return
	for q in r.passengers:
		if bool(q.get("barTalk", false)) and not bool(q.get("barDone", false)):
			return
	var p: Dictionary = {}
	for i in 30:
		p = Game.make_passenger("", false)
		if String(p.get("look", {}).get("gender", "m")) == "f":
			break
	var look: Dictionary = p.look.duplicate()
	look.gender = "f"
	# jak kobieta we wspomnieniu z baru (bar_memory.gd): nie starsza, ciemne włosy, jasna skóra
	look.age = 1
	look.hair = 1
	look.skin = 1
	p.look = look
	give_luggage(p)
	p.erase("noPool")
	p.reg = true
	p.barTalk = true
	p.ticket = true
	p.stow = null
	p.traitor = false
	p.need = null
	for k in ["liar", "impost", "gapa"]:
		p.erase(k)
	p.chat = true
	p.chatT = 99999.0
	place(p)
	r.passengers.append(p)
	people_keep(p)
	m.barTalk = "aboard"
	_ev("bar_talk", {"stage": "aboard", "pid": int(p.id)})


func _bar_talk_speak(p: Dictionary, out: Dictionary) -> void:
	var lines: Array = _bt("lines", [])
	var step := int(p.get("barStep", 0))
	out.kind = "barTalk"
	out.text = ""
	if step > 0 and step <= lines.size():
		var her := String(lines[step - 1].get("her", ""))
		if her != "":
			out.text = "„%s”" % her
		out.think = String(lines[step - 1].get("think", ""))
	if step < lines.size():
		out.options.append({"id": "bar_next", "label": String(lines[step].get("me", "")), "ok": true, "me": true})


func _bar_talk_choose(p: Dictionary, opt: String) -> Dictionary:
	if opt != "bar_next":
		return {"text": "", "close": true}
	var lines: Array = _bt("lines", [])
	p.barStep = int(p.get("barStep", 0)) + 1
	if int(p.barStep) < lines.size():
		return {"text": "", "close": false}
	p.barDone = true
	p.chat = false
	p.spoke = true
	_ensure_meta()
	Game.meta.v2.barTalk = "done"
	# autorka (9 grudnia): po tej rozmowie konduktor jest smutny i nie słyszy zwierzaka (bar_sad)
	_ensure_meta()
	Game.meta.v2.barSad = true
	# wysiada na następnym przystanku (autorka, 25 grudnia: gdy to przystanek demona, na pierwszym zwykłym po nim)
	p.toWork = true
	p.stopW = next_off_stop()
	people_keep(p)
	_ev("bar_talk", {"stage": "done", "pid": int(p.id)})
	return {"text": "", "close": true}


# ---------------------------------------------------------------- obłąkaniec (autorka zatwierdziła pomysł 19 grudnia)

const MADMAN_KEYS := ["id", "no", "name", "job", "age", "world", "look", "home", "quirk", "marks"]


## Wysiada po swoich przystankach (każdy przystanek), wsiada czasem na bezpiecznym.
## Autorka (25 grudnia): z przystanku z demonem nikt nie wysiada, więc wtedy wysiada na następnym.
func madman_tick(safe: bool, demon: bool = false) -> void:
	var r = Game.run
	if r == null:
		return
	var now := int(r.stats.get("stations", 0))
	for i in range(r.passengers.size() - 1, -1, -1):
		var q: Dictionary = r.passengers[i]
		if not demon and bool(q.get("madman", false)) and now >= int(q.get("madOff", now)) and not _is_punching(q.id):
			r.passengers.remove_at(i)
			_ev("madman", {"stage": "off", "pid": int(q.id)})
			return
	if safe:
		madman_board(false)


## Obłąkaniec: zawsze ten sam człowiek (meta.v2.madman). O maszyniście mówi tylko on. Od życia lives.madman,
## po kartce „nie ma kierowcy” (kn_kier). Nie jest zdrajcą, kłamcą ani sojusznikiem. Oddany lub zabity już nie wraca.
func madman_board(force: bool) -> Dictionary:
	var r = Game.run
	if r == null or life0() or not life_ok("madman") or (Data.story.get("madman", []) as Array).is_empty():
		return {}
	_ensure_meta()
	var m: Dictionary = Game.meta.v2
	if bool(m.get("madmanGone", false)) or not bool(m.found.get("kn_kier", false)):
		return {}
	if r.passengers.size() >= int(Game.S.capacity):
		return {}
	for q in r.passengers:
		if bool(q.get("madman", false)):
			return {}
	if not force and not Rng.chance(float(_rule(["madman", "chance"], 0.2))):
		return {}
	var p: Dictionary = {}
	var keep = m.get("madman")
	if typeof(keep) == TYPE_DICTIONARY and not (keep as Dictionary).is_empty():
		p = Game.make_passenger("", false)
		give_luggage(p)
		for k in keep:
			var x = keep[k]
			p[k] = x.duplicate(true) if typeof(x) == TYPE_DICTIONARY or typeof(x) == TYPE_ARRAY else x
		p.id = int(p.id)
		p.no = int(p.get("no", 0))
	else:
		# jego kwestie są w rodzaju męskim
		for i in 30:
			p = Game.make_passenger("", false)
			if String(p.get("look", {}).get("gender", "m")) == "m":
				break
		p.look = (p.look as Dictionary).duplicate()
		p.look.gender = "m"
		give_luggage(p)
		var rec := {}
		for k in MADMAN_KEYS:
			if p.has(k):
				var x = p[k]
				rec[k] = x.duplicate(true) if typeof(x) == TYPE_DICTIONARY or typeof(x) == TYPE_ARRAY else x
		m.madman = rec
	p.noPool = true
	p.madman = true
	p.ticket = true
	p.stow = null
	p.traitor = false
	p.liar = false
	p.empathy = false
	p.need = null
	for k in ["impost", "gapa", "curio"]:
		p.erase(k)
	p.curioDone = true
	p.chat = true
	p.chatT = 99999.0
	var ride: Array = _rule(["madman", "ride"], [2, 4])
	p.madOff = int(r.stats.get("stations", 0)) + Rng.irange(int(ride[0]), int(ride[1]))
	place(p)
	r.passengers.append(p)
	_ev("madman", {"stage": "aboard", "pid": int(p.id)})
	return p


## Jedna kwestia na przejazd: najpierw kolejne (madmanSaid), po wszystkich losowa. Bez opcji i opisów.
func _madman_speak(p: Dictionary, out: Dictionary) -> void:
	var lines: Array = Data.story.get("madman", [])
	out.kind = "madman"
	if not p.has("madLine"):
		_ensure_meta()
		var m: Dictionary = Game.meta.v2
		var said := int(m.get("madmanSaid", 0))
		if said < lines.size():
			p.madLine = String(lines[said])
			m.madmanSaid = said + 1
		else:
			p.madLine = String(Rng.pick(lines))
	p.chat = false
	out.text = "„%s”" % String(p.madLine)


## Część 11: w połowie kroków zakończenia, przy stole demona, konduktor mówi na głos; demon nie reaguje.
func _demon_ask() -> void:
	if Game.meta == null or not life_ok("demonAsk"):
		return
	var e := _endg()
	if not bool(e.get("given", false)) or int(e.get("step", 0)) * 2 < end_steps().size():
		return
	think("t42")
	think("t43")



# ---------------------------------------------------------------- odklejenie: wspomnienie w środku rozmowy (autorka, 25 grudnia)

## Wspomnienia konduktora (SCHEMATY 12): animacje bez słów. „what” jest tylko do rysowania, gracz go nie widzi;
## „when”: chwila, w której może przyjść („demon”: przy stole demona; pusta: każda). Puste: odklejenia nie ma.
func memory_scenes() -> Array:
	var a = Data.story.get("memoryScenes", [])
	return a if typeof(a) == TYPE_ARRAY else []


func memory_seen() -> Array:
	_ensure_meta()
	var m: Dictionary = Game.meta.v2
	if typeof(m.get("memSeen")) != TYPE_ARRAY:
		m.memSeen = []
	return m.memSeen


## Wspomnienie zapisuje się po id (dopisanie nowych przed starymi niczego nie przesuwa).
func _memory_key(i: int) -> String:
	return String(memory_scenes()[i].get("id", "m%d" % i))


## Następne nieobejrzane wspomnienie na tę chwilę: po kolei przez całą grę, każde raz (−1, gdy nie ma).
func memory_next(when: String) -> int:
	var seen := memory_seen()
	var all := memory_scenes()
	for i in all.size():
		if seen.has(_memory_key(i)):
			continue
		var s = all[i]
		var w := String(s.get("when", "")) if typeof(s) == TYPE_DICTIONARY else ""
		if w == "" or w == when:
			return i
	return -1


## Przy stole demona konduktor czasem odpływa. Gracz wybiera „Skup się” albo „Przypomnij sobie”.
## Raz na życie (`v2_rules.drift`), od 1. życia, tylko gdy czeka wspomnienie na tę chwilę; nie przy Ładunku
## i nie wtedy, gdy demona nie ma przy stole.
func drift_roll(d: Dictionary) -> bool:
	d.drift = false
	var r = Game.run
	if r == null or life0() or bool(r.get("ended", false)) or bool(d.get("canFinal", false)) or demon_absent():
		return false
	if int(r.v2.get("driftN", 0)) >= int(_rule(["drift", "perLife"], 1)):
		return false
	# pierwszy test zostaje taki, jaki jest; musi też być kogo zabrać (ludzie znikną w czasie wspomnienia)
	if first_test() or _drift_pool().size() <= int(_rule(["drift", "keep"], 5)):
		return false
	if memory_next("demon") < 0 or not Rng.chance(float(_rule(["drift", "chance"], 0.25))):
		return false
	r.v2.driftN = int(r.v2.get("driftN", 0)) + 1
	d.drift = true
	_ev("drift", {"stage": "start"})
	return true


## „Skup się”: rozmowa toczy się dalej, wspomnienie czeka na następny raz.
func drift_focus(d: Dictionary) -> void:
	if not bool(d.get("drift", false)):
		return
	d.drift = false
	_ev("drift", {"stage": "focus"})


## „Przypomnij sobie”: numer wspomnienia (−1, gdy nie ma). Gra pokazuje je bez słów (`scenes/ui/memory_fx.gd`).
func drift_remember(d: Dictionary) -> int:
	if not bool(d.get("drift", false)):
		return -1
	d.drift = false
	var i := memory_next("demon")
	if i < 0:
		return -1
	memory_seen().append(_memory_key(i))
	d.thought = String(memory_scenes()[i].get("thought", ""))
	_ev("memory_scene", {"idx": i, "when": "demon", "sec": float(_rule(["drift", "sec"], 6.0))})
	return i


## Kogo może zabrać demon, gdy konduktor odpłynął: zwykli pasażerowie, nigdy osoby z fabuły ani sojusznicy.
func _drift_pool() -> Array:
	return Game.run.passengers.filter(func(p): return not pax_special(p) and ally_of(p.id).is_empty())


## Autorka (25 grudnia): kliknięcie wspomnienia zabiera czas w grze, więc jest już po wszystkim. Konduktor grał
## z demonem, ale tego nie pamięta: rzut jak zwykle, tylu losowych ludzi znika (bez żadnej wiadomości).
func drift_lost(d: Dictionary) -> int:
	var r = Game.run
	var pool := _drift_pool()
	var n := mini(int(d.get("need", 0)), pool.size() - int(_rule(["drift", "keep"], 5)))
	var given := []
	for i in maxi(0, n):
		var p: Dictionary = pool.pop_at(Rng.irange(0, pool.size() - 1))
		r.passengers.erase(p)
		people_gone(p)
		given.append(p)
	Demon.on_tribute(given)
	r.stats.tributePaid += given.size()
	Game.meta.stats.tribute += given.size()
	return given.size()
