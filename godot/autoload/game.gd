# GAME_API_READY
extends Node
## Rdzeń logiki: stan (meta, run, death) i systemy. Port 1:1 z src/js/core/systems.js i state.js.
## Nazwy jak w JS w snake_case. Stan w słownikach z kluczami camelCase jak w JS.
## Typy: dzielenie zawsze przez float(), id porównuj przez == albo słownik, nie Array.has (patrz GODOT.md).

const BASE_TOPICS := ["dziecinstwo", "ukochana", "przeszlosc", "powstanie", "demon"]
const CRIT_MULT := 5.0
const MAX_VERMIN := 5

var meta: Dictionary = {}
var run = null
var death = null
var S: Dictionary = {}
var reduced_motion := false


func _ready() -> void:
	meta = new_meta()


# =====================================================================
# Stan i ludzie
# =====================================================================

func new_meta() -> Dictionary:
	return {
		"version": 1, "echoes": 0, "totalEchoes": 0, "loops": 0, "bestStation": 0, "bestJourney": 0,
		"upgrades": {}, "story": {"seen": {}}, "knowledge": {}, "challengesDone": {}, "challengePerks": {},
		"keptWorkers": [], "daily": {"last": "", "streak": 0}, "pending": {}, "part1Done": false, "auto": {},
		"settings": {"muted": false, "volume": 0.8, "fullscreen": false, "reduced": false},
		"stats": {"clicks": 0, "kills": 0, "photos": 0, "tribute": 0, "gamesWon": 0, "gamesLost": 0, "demonVisits": 0, "stations": 0},
		"tutorial": 0, "uid": 1, "seenIntro": false, "seenBar": false, "savedAt": 0.0,
	}


func make_look() -> Dictionary:
	var gender: String = "f" if Rng.chance(0.5) else "m"
	var look := {"gender": gender}
	look.age = Rng.weighted([0, 1, 2], func(a): return [3, 5, 3][a])
	look.skin = Rng.irange(0, 4)
	look.hair = Rng.irange(0, 6)
	look.hairStyle = Rng.irange(0, 5)
	look.top = Rng.irange(0, 7)
	look.topStyle = Rng.irange(0, 3)
	look.pants = Rng.irange(0, 5)
	look.hat = Rng.irange(0, 3) if Rng.chance(0.3) else -1
	look.glasses = 1 if Rng.chance(0.2) else 0
	look.beard = 1 if gender == "m" and Rng.chance(0.3) else 0
	_style_look(look)
	return look


## Prompt 7: w wieloświecie każdy ubiera się w innej epoce. look.era: 0 zwykły, 1 gotyk, 2 barok, 3 punk,
## 4 lata 50., 5 lata 70., 6 lata 90., 7 dziwna przyszłość (czapka z anteną), 8 coś zupełnie obcego.
func _style_look(look: Dictionary) -> void:
	var era: int = Rng.weighted([0, 1, 2, 3, 4, 5, 6, 7, 8], func(e): return [1.2, 2, 1.6, 2, 2, 2, 2, 2, 1.4][e])
	look.era = era
	var f := String(look.gender) == "f"
	match era:
		1:
			look.top = Rng.pick([6, 4])
			look.pants = 4
			look.hair = Rng.pick([0, 4, 6])
			look.hairStyle = Rng.pick([2, 0])
			look.hat = -1
		2:
			look.top = Rng.pick([3, 7, 5])
			look.hair = 6
			look.hairStyle = 0
			look.hat = -1
			look.beard = 0
		3:
			look.top = Rng.pick([6, 4, 2])
			look.hair = Rng.pick([4, 3, 0])
			look.hairStyle = 4
			look.hat = -1
		4:
			look.top = Rng.pick([1, 0, 5])
			look.topStyle = 0
			look.hairStyle = 3 if f else 1
			look.hat = -1
		5:
			look.top = Rng.pick([7, 3, 0])
			look.topStyle = 2
			look.hairStyle = 5
			look.hat = -1
		6:
			look.top = Rng.pick([2, 1, 0])
			look.topStyle = 0
			look.hat = -1
		7:
			look.top = Rng.pick([5, 2])
			look.topStyle = 0
			look.hairStyle = 5
			look.hat = -1
			look.glasses = 1 if Rng.chance(0.4) else 0
		8:
			look.top = Rng.irange(0, 7)
			look.hat = -1


## Zmienia wygląd. strong = zmiana, którą gracz ma szansę wypatrzyć na zdjęciu.
func mutate_look(look: Dictionary, strong: bool) -> Dictionary:
	var out := look.duplicate()
	var fields: Array = ["hat", "top", "hairStyle", "glasses", "hair", "age"] if strong else ["hat", "top", "topStyle", "age", "glasses"]
	var count: int = Rng.irange(1, 2) if strong else 1
	for f in Rng.shuffle(fields).slice(0, count):
		match f:
			"hat":
				out.hat = Rng.irange(0, 3) if int(out.hat) == -1 else -1
			"top":
				out.top = (int(out.top) + Rng.irange(1, 7)) % 8
			"topStyle":
				out.topStyle = (int(out.topStyle) + Rng.irange(1, 3)) % 4
			"hairStyle":
				out.hairStyle = (int(out.hairStyle) + Rng.irange(1, 5)) % 6
			"hair":
				out.hair = (int(out.hair) + Rng.irange(1, 6)) % 7
			"glasses":
				out.glasses = 0 if int(out.glasses) else 1
			"age":
				out.age = 1 if int(out.age) == 2 else int(out.age) + 1
	return out


## Prompt 7: pasażerowie nie mają imion ani nazwisk, tylko numer nadany w tej pętli.
func make_name(gender: String, no: int = 0) -> String:
	return ("Pasażerka nr %d" if gender == "f" else "Pasażer nr %d") % no


func next_pax_no() -> int:
	if run == null:
		return 0
	var n := int(run.get("paxNo", 0)) + 1
	run.paxNo = n
	return n


func next_uid() -> int:
	var id := int(meta.uid)
	meta.uid = id + 1
	return id


func make_passenger(forced_job: String = "") -> Dictionary:
	var look := make_look()
	var job: String = forced_job
	if job == "":
		job = Cond.special_job()
	if job == "":
		job = Rng.weighted(Data.jobs.keys(), func(j): return Data.jobs[j].weight)
	# Podróżnicy nie od razu: przed `traveler.firstStation` nikt nie wsiada z tym fachem
	if forced_job == "" and job == "podroznik" and not Cond.traveler_ok():
		var rest := []
		for j in Data.jobs.keys():
			if j != "podroznik":
				rest.append(j)
		job = Rng.weighted(rest, func(j): return Data.jobs[j].weight)
	var a := int(look.age)
	var age_num: int = Rng.irange(17, 29) if a == 0 else (Rng.irange(30, 58) if a == 1 else Rng.irange(59, 88))
	var no := next_pax_no()
	var p := {
		"id": next_uid(),
		"no": no,
		"name": make_name(look.gender, no),
		"job": job,
		"age": age_num,
		"world": Rng.pick(Data.people.worlds).id,
		"quirk": Rng.pick(Data.people.quirks),
		"look": look,
		"seat": -1,
		"need": null,
		"changedAt": 0,
	}
	Ext.decorate_passenger(p)
	Cond.decorate_pax(p)
	return p


func new_run(opts: Dictionary) -> Dictionary:
	var cid = opts.get("challengeId")
	var ch: Dictionary = {}
	if cid != null and cid != "":
		ch = Data.find_by_id(Data.challenges, cid)
	var flags: Dictionary = ch.get("flags", {})

	var items := {}
	for k in Data.items.keys():
		items[k] = 0.0
	items.kartki = 15.0 + 25 * mu("m_items")
	items.gwozdzie = 15.0 + 25 * mu("m_items")
	items.sprezyny = 6.0 * mu("m_items")
	items.film = 2.0 + mu("m_film")
	items.mieso = 80.0 + 60 * mu("m_meat")  # mięso liczone w małych kawałkach (Prompt 7: 1 s życia = 10 kawałków)
	items.pieniadze = 30.0
	if mu("m_ticket") > 0:
		items.drugi_bilet = 1.0
	for k in meta.pending.keys():
		items[k] = float(items.get(k, 0)) + float(meta.pending[k])
	meta.pending = {}

	# Prompt 11: zwierzę gracz znajduje na 2. przystanku (petFind: wait → done). Tylko testy i symulacja
	# mogą podać gatunek od razu.
	var pet = null
	var pet_find := "none" if flags.get("noPet", false) else "wait"
	if pet_find == "wait" and Data.pet_species.has(String(opts.get("pet", ""))):
		pet = make_pet(String(opts.pet), String(opts.get("petName", "")))
		pet_find = "done"

	var body := {}
	for k in Data.body_parts.keys():
		body[k] = "ok"
	for k in flags.get("startLost", []):
		body[k] = "lost"

	# Odpowiedź autorki: po śmierci gracz budzi się od razu na 2. przystanku (2 → 3, 4, 5 = demon), bez zawracania
	var again := meta != null and int(meta.get("loops", 0)) > 0
	var R: Dictionary = Data.v2.get("route", {})
	var r := {
		# Prompt 32 (autorka): pierwsza gra zaczyna się na 4. przystanku, jedzie na 3., zawraca na 2., potem 3, 4, 5…
		# station to licznik przejechanych przystanków (0 = start na 4.); numer na rozkładzie daje Data.stop_no.
		"station": int(R.get("startAgain", 2)) if again else int(R.get("startFirst", 0)), "turn": not again, "wake": again,
		"worldSeed": Rng.irange(1, 999999), "offTrain": [], "journey": 1, "cycles": 0, "journeyCycles": Rng.irange(2, 6),
		"omenId": Rng.pick(Data.omens).id,
		"phase": "stop", "t": 0.0, "legDur": 16.0, "time": 0.0,
		"stopLeft": 14.0, "stopDur": 14.0, "blackT": 0.0, "blackDur": 5.5, "blackDone": false,
		"items": items, "passengers": [], "workers": [], "pet": pet, "petFind": pet_find, "body": body,
		"gear": {}, "train": {},
		"mods": {"clickMul": 1.0, "meatMul": 1.0, "capacity": 0, "crit": 0.0, "diceMod": 0, "auto": 0.0},
		"boons": [], "vermin": [], "loot": [], "buffs": [], "quests": [],
		"favor": 0, "demonVisits": 0, "demon": null, "tunnel": null, "eventId": null, "eventSeen": {},
		"usedHalve": false, "challengeId": ch.get("id", null), "flags": flags, "over": false, "echoBonus": 0,
		"timers": {"vermin": 3.0, "loot": 8.0, "need": 22.0, "event": float(Rng.irange(40, 70)), "trap": 0.0, "auto": 0.0},
		"autoAcc": 0.0, "lootPlan": 0, "lootGap": 0.0,
		"stats": {"clicks": 0, "kills": 0, "stations": 0, "lootTaken": 0, "photos": 0, "needs": 0, "petLevels": 0, "builds": 0, "gamesWon": 0, "gamesLost": 0, "meatTributes": 0, "exposed": 0, "gearBought": 0, "demonVisits": 0, "tributePaid": 0},
	}

	# Kto pamięta portret, zaczyna z nim w albumie
	var kept: Array = meta.keptWorkers
	for w in kept.slice(0, mu("m_keep")):
		var nw: Dictionary = w.duplicate(true)
		nw.traitor = false
		nw.hinted = false
		nw.changedAt = 0
		nw.look = w.photoLook.duplicate()
		r.workers.append(nw)
	return r


# =====================================================================
# Pomocnicze
# =====================================================================

func mu(id: String) -> int:
	return int(meta.upgrades.get(id, 0))


func gear_lvl(id: String) -> int:
	return int(run.gear.get(id, 0))


func part_l(id: String) -> int:
	var p = run.train.get(id)
	if p == null or p.broken:
		return 0
	return int(p.level)


func known(t: String) -> bool:
	return bool(meta.knowledge.get(t, false))


func omen() -> Dictionary:
	if run != null:
		for o in Data.omens:
			if o.id == run.omenId:
				return o
	return {"mods": {}, "name": "", "desc": ""}


func om(key: String, def := 0.0) -> float:
	return float(omen().get("mods", {}).get(key, def))


func buff(id: String) -> float:
	var s := 0.0
	for b in run.buffs:
		if b.id == id:
			s += float(b.mag)
	return s


func body_v(part: String, ok: float, proteza: float, lost: float) -> float:
	var s: String = run.body[part]
	if s == "ok":
		return ok
	if s == "proteza":
		# Lepsze protezy (drzewko: Ciało) zbliżają protezę do zdrowej części
		return proteza + (ok - proteza) * minf(0.9, 0.15 * mu("v_limbs"))
	return lost


func worker_levels(job: String) -> int:
	var s := 0
	for w in run.workers:
		if w.job == job:
			s += int(w.level)
	return s


func has_job(job: String) -> bool:
	for w in run.workers:
		if w.job == job:
			return true
	return false


func _log(text: String, kind: String = "info") -> void:
	Bus.log_msg.emit(text, kind)


func auto_on(key: String) -> bool:
	for u in Data.meta_upgrades:
		if u.get("auto", "") == key:
			return mu(u.id) > 0 and meta.auto.get(key, true) != false
	return false


func add(id: String, n: float) -> void:
	run.items[id] = maxf(0.0, float(run.items.get(id, 0)) + n)


func has(cost: Dictionary) -> bool:
	for k in cost.keys():
		if float(run.items.get(k, 0)) < float(cost[k]):
			return false
	return true


func spend(cost: Dictionary) -> void:
	for k in cost.keys():
		add(k, -float(cost[k]))


func scaled(def: Dictionary, level: int, discount: float = 1.0) -> Dictionary:
	var out := {}
	for k in def.base.keys():
		out[k] = int(ceil(float(def.base[k]) * pow(float(def.growth), level) * discount))
	return out


func reward_text(rw: Dictionary) -> String:
	var parts := []
	for k in rw.keys():
		var name: String = "Punkty" if k == "echoes" else Data.items[k].name
		parts.append(name + " +" + Pal.fmt(rw[k]))
	return ", ".join(parts)


func give_reward(rw: Dictionary, mul: float = 1.0) -> void:
	for k in rw.keys():
		if k == "echoes":
			meta.echoes += int(rw[k])
		else:
			var scale := mul if k != "film" and k != "zloto" and k != "osobliwosci" else 1.0
			add(k, float(rw[k]) * scale)


func _find(arr: Array, id) -> int:
	for i in arr.size():
		if arr[i].id == id:
			return i
	return -1


# =====================================================================
# Statystyki pochodne
# =====================================================================

func loyal_factor(w: Dictionary) -> float:
	return 0.5 + float(w.loyalty) / 200.0


func calc() -> Dictionary:
	var r = run
	var m: Dictionary = r.mods
	var cp: Dictionary = meta.challengePerks
	var pet: Dictionary = r.pet if r.pet != null else {"collect": 0, "hunt": 0, "watch": 0}
	var pc := float(pet.collect)
	var ph := float(pet.hunt)
	var pw := float(pet.watch)

	var click: float = (1 + gear_lvl("rekawice")) * (1.0 + 0.15 * mu("m_click") + float(cp.get("click", 0))) * float(m.clickMul) * body_v("prawa_reka", 1, 0.8, 0.5) * body_v("lewa_reka", 1, 0.9, 0.75)
	var crit: float = clampf((0.05 + 0.015 * gear_lvl("lom") + 0.01 * mu("m_crit") + float(cp.get("crit", 0)) + om("crit") + float(m.crit) + buff("crit")) * body_v("lewa_reka", 1, 0.85, 0.5), 0.0, 0.6)
	var qty: float = (1.0 + 0.12 * gear_lvl("worek")) * (1.0 + 0.03 * pc) * om("loot", 1.0) * (1.0 + buff("loot")) * body_v("watroba", 1, 0.92, 0.8) * (1.0 + float(cp.get("loot", 0)))
	var auto: float = pc * 0.2 + float(m.auto)
	for w in r.workers:
		var j: Dictionary = Data.jobs[w.job]
		if j.has("auto"):
			auto += float(j.auto) * pow(1.6, int(w.level) - 1) * loyal_factor(w)
	var vigil_pts: float = pw * 5 + worker_levels("straznik") * 10 + part_l("lampy") * 6 + float(cp.get("vigil", 0))
	S = {
		"click": click,
		"crit": crit,
		"critMult": CRIT_MULT,
		"qty": qty,
		"rare": 1.0 + 0.15 * gear_lvl("latarka"),
		"auto": auto,
		"autoPower": maxf(1.0, click * 0.4),
		"dmg": 1.0 + gear_lvl("wnyki") + sqrt(click) * 0.5,
		"petDps": ph * 0.6,
		"meatMul": (1.0 + 0.04 * ph) * (1.0 + 0.15 * worker_levels("rzeznik")) * float(m.meatMul) * (1.0 + buff("meat")) * (1.0 + float(cp.get("meat", 0))),
		"vigilPts": vigil_pts,
		"vigil": minf(0.85, 1.0 - exp(-vigil_pts / 40.0)),
		"capacity": int(Cond.pax_rule("wagonCap", 44)) + 3 * part_l("siedzenia") + int(m.capacity),
		"albumCap": 3 + gear_lvl("album"),
		"stopDur": (10.0 + 2 * part_l("hamulce")) * body_v("prawa_noga", 1, 0.92, 0.75) * body_v("lewa_noga", 1, 0.92, 0.75),
		"legMul": om("leg", 1.0) * (1.0 - 0.05 * part_l("sprzegi")) * body_v("pluco", 1, 1.05, 1.12),
		"spoil": 0.12 * om("spoil", 1.0) * pow(0.7, part_l("chlodnia")) * (1.0 - minf(0.8, 0.2 * worker_levels("kucharz"))) * body_v("zoladek", 1, 1.3, 2),
		"fareMul": om("fare", 1.0) * (1.0 + 0.25 * worker_levels("konduktor")) * (1.0 + 0.4 * part_l("automat")),
		"verminMul": om("vermin", 1.0) * (1.0 + buff("vermin")),
		"echoMul": 1.0 + 0.1 * worker_levels("uczony") + float(cp.get("echo", 0)),
		"buildDiscount": maxf(0.5, 1.0 - 0.05 * worker_levels("inzynier")),
		"medDiscount": maxf(0.4, 1.0 - 0.15 * worker_levels("lekarz")),
	}
	Ext.calc_hook(S)
	return S


# =====================================================================
# Ludzie w wagonie
# =====================================================================

func free_seat() -> int:
	var used := {}
	for p in run.passengers:
		used[int(p.seat)] = true
	var i := 0
	while used.has(i):
		i += 1
	return i


func add_passengers(n: int, forced_job: String = "") -> int:
	var added := 0
	for i in n:
		if run.passengers.size() >= int(S.capacity):
			break
		var p := make_passenger(forced_job)
		Cond.place(p)
		run.passengers.append(p)
		added += 1
	return added


func remove_random_passengers(n: int) -> int:
	var removed := 0
	for i in n:
		var pool := []
		for j in run.passengers.size():
			if not bool(run.passengers[j].get("scientist", false)) and not bool(run.passengers[j].get("tvKeep", false)):
				pool.append(j)
		if pool.is_empty():
			break
		run.passengers.remove_at(Rng.pick(pool))
		removed += 1
	return removed


# =====================================================================
# Łupy
# =====================================================================

func roll_entry(table_id: String) -> Dictionary:
	var t: Array = Data.loot_tables[table_id]
	return Rng.weighted(t, func(e): return float(e.w) * (float(S.rare) if Data.items[e.id].get("rare", false) else 1.0))


func roll_loot(table_id: String, power: float) -> Dictionary:
	var e := roll_entry(table_id)
	var black := om("blackLoot", 1.0) if table_id == "czern" else 1.0
	var base := float(Rng.irange(e.min, e.max))
	var n: float = base if Data.items[e.id].get("flat", false) else base * power * float(S.qty) * black
	add(e.id, n)
	return {"id": e.id, "n": n}


func current_table() -> String:
	if run.phase == "stop":
		var t = Data.station_at(int(run.station)).get("table")
		return t if t != null else "car"
	if run.phase == "black":
		return "czern"
	return "car"


func spawn_loot(table: String, forced: String = "") -> void:
	var e := roll_entry(table)
	# Prompt 10: na przystanku leży to, co zaplanowano (i co mógł zobaczyć dron)
	if forced != "":
		for te in Data.loot_tables.get(table, []):
			if String(te.id) == forced:
				e = te
				break
	var black := om("blackLoot", 1.0) if table == "czern" else 1.0
	var base := float(Rng.irange(e.min, e.max))
	# Klika się tylko to, co się pojawia, więc znaleziska są większe niż dawny klik w wagon
	var qty: float = base if Data.items[e.id].get("flat", false) else base * 6.5 * pow(float(S.click), 0.8) * float(S.qty) * black
	run.loot.append({"id": next_uid(), "item": e.id, "qty": qty, "u": Rng.next(), "v": Rng.next(), "ttl": 8.0, "maxTtl": 8.0})


func collect_loot(l: Dictionary, x, y) -> void:
	# Prompt 12: walizka zostawiona na przystanku (wskazał ją królik) kryje kilka rzeczy
	if bool(l.get("bag", false)):
		run.stats.lootTaken += 1
		Cond.open_bag(x, y, bool(l.get("suit", false)))
		return
	add(l.item, float(l.qty))
	run.stats.lootTaken += 1
	Bus.gain.emit({"item": l.item, "n": l.qty, "x": x, "y": y, "kind": "item", "u": l.u, "v": l.v, "source": "loot"})


# =====================================================================
# Kliknięcia
# =====================================================================

func clickable() -> bool:
	return run != null and not run.over and run.eventId == null and (run.phase == "travel" or run.phase == "stop" or run.phase == "black") and Cond.can_act()


## Klikanie pustego wagonu nic nie daje (Prompt 5): klika się tylko to, co się pojawia
## (znaleziska, zwierzęta, bilety, dzieci, ptaki, kartki, wykrzykniki).
func click_car(_x, _y) -> void:
	return


func click_loot(id, x, y) -> void:
	if not clickable():
		return
	var i := _find(run.loot, id)
	if i < 0:
		return
	if Cond.collect_blocked():
		Cond.blocked_note()
		return
	var l: Dictionary = run.loot[i]
	run.loot.remove_at(i)
	Cond.on_click()
	collect_loot(l, x, y)


func hurt_vermin(v: Dictionary, dmg: float, x, y, by_player: bool) -> void:
	v.hp = float(v.hp) - dmg
	v.hitT = 0.25
	if float(v.hp) > 0.0:
		return
	kill_vermin(v, x, y, by_player)


func kill_vermin(v: Dictionary, x, y, by_player: bool) -> void:
	var i := _find(run.vermin, v.id)
	if i >= 0:
		run.vermin.remove_at(i)
	var def: Dictionary = Data.vermin[v.kind]
	var n := float(Rng.irange(def.meat[0], def.meat[1])) * float(S.meatMul) * Cond.pet_meat_mul(v, by_player)
	add("mieso", n)
	run.stats.kills += 1
	meta.stats.kills += 1
	Bus.gain.emit({"item": "mieso", "n": n, "x": x, "y": y, "kind": "meat", "u": v.u, "v": v.v, "source": "kill", "byPlayer": by_player})


func click_vermin(id, x, y) -> void:
	if not clickable():
		return
	var i := _find(run.vermin, id)
	if i < 0:
		return
	if Cond.collect_blocked():
		Cond.blocked_note()
		return
	if not Cond.on_click():
		return
	hurt_vermin(run.vermin[i], float(S.dmg), x, y, true)
	Bus.hit.emit({"x": x, "y": y})


func click_pet() -> void:
	if run == null or run.pet == null or run.over:
		return
	var p: Dictionary = run.pet
	p.bond = float(p.bond) + 1.0 + (float(p.collect) + float(p.hunt) + float(p.watch)) * 0.06
	p.moodT = 1.2
	Bus.petted.emit()


# =====================================================================
# Pasażerowie: prośby, zdjęcia, pracownicy
# =====================================================================

func click_need(id) -> void:
	give_need(id)


func give_need(id) -> bool:
	var i := _find(run.passengers, id)
	if i < 0:
		return false
	var p: Dictionary = run.passengers[i]
	if p.need == null:
		return false
	var c := {p.need.item: p.need.n}
	if not has(c):
		_log("%s prosi o: %s ×%s. Nie masz tyle." % [p.name, Data.items[p.need.item].name, str(int(p.need.n))], "bad")
		Bus.sfx.emit("bad")
		return false
	spend(c)
	if Cond.need_lie(p):
		Cond.liar_caught(p)
		Bus.sfx.emit("bad")
		return true
	p.need = null
	run.stats.needs += 1
	var roll := Rng.next()
	var rw: Dictionary
	if roll < 0.03:
		rw = {"osobliwosci": 1}
	elif roll < 0.28:
		rw = {"film": 1}
	elif roll < 0.55:
		rw = {"sprezyny": 10, "plyty": 5}
	elif roll < 0.8:
		rw = {"kable": 8, "kartki": 20}
	else:
		rw = {"mieso": 80}
	give_reward(rw, 1.0 + float(run.station) / 15.0)
	_log("%s odwdzięcza się: %s." % [p.name, reward_text(rw)], "good")
	Bus.sfx.emit("good")
	return true


func _new_worker(p: Dictionary) -> Dictionary:
	return {
		"id": p.id, "name": Cond.worker_label(p), "job": p.job, "age": p.age, "world": p.world, "quirk": p.quirk,
		"level": 1, "loyalty": mini(100, 55 + 6 * mu("m_loyal")),
		"photoLook": p.look.duplicate(), "look": p.look.duplicate(),
		"traitor": false, "hinted": false, "changedAt": 0,
	}


func photo(pid) -> bool:
	var r = run
	var pi := _find(r.passengers, pid)
	if pi >= 0 and bool(r.passengers[pi].get("scientist", false)):
		_log("Obiektyw zachodzi mgłą. Tego człowieka nie da się sfotografować.", "info")
		return false
	if r.flags.get("noPhotos", false):
		_log("To wyzwanie zabrania robienia zdjęć.", "bad")
		return false
	# Prompt 29: bez aparatu nie ma zdjęć
	if not Cond.has_camera():
		return false
	if r.workers.size() >= int(S.albumCap):
		_log("Album jest pełny. Dorób strony w Warsztacie.", "bad")
		return false
	var free := Rng.chance(minf(0.8, worker_levels("fotograf") * 0.2))
	if not free and float(r.items.film) < 1.0:
		_log("Nie masz kliszy.", "bad")
		Bus.sfx.emit("bad")
		return false
	var i := _find(r.passengers, pid)
	if i < 0:
		return false
	var p: Dictionary = r.passengers[i]
	r.passengers.remove_at(i)
	if not free:
		add("film", -1)
	r.workers.append(_new_worker(p))
	r.stats.photos += 1
	meta.stats.photos += 1
	calc()
	_log("Błysk. %s jest teraz mały i mieszka w Albumie." % p.name, "good")
	Bus.sfx.emit("photo")
	return true


func expose(wid) -> void:
	var r = run
	var i := _find(r.workers, wid)
	if i < 0:
		return
	var w: Dictionary = r.workers[i]
	if w.traitor:
		Ext.caught_add(w, "worker")
		r.workers.remove_at(i)
		r.stats.exposed += 1
		add("osobliwosci", 1)
		add("film", 1)
		for o in r.workers:
			o.loyalty = mini(100, int(o.loyalty) + 6)
		calc()
		_log("To nie był %s. Ze zdjęcia wypada Osobliwość i czysta klisza." % w.name, "good")
		Bus.sfx.emit("good")
		Bus.exposed.emit({"ok": true, "name": w.name})
	else:
		w.loyalty = maxi(0, int(w.loyalty) - 25)
		_log("%s patrzy na ciebie ze zdjęcia. Lojalność spada." % w.name, "bad")
		Bus.sfx.emit("bad")
		Bus.exposed.emit({"ok": false, "name": w.name})


func level_cost(w: Dictionary) -> Dictionary:
	return {"osobliwosci": int(w.level), "pieniadze": 25 * int(w.level)}


func level_worker(wid) -> void:
	var i := _find(run.workers, wid)
	if i < 0:
		return
	var w: Dictionary = run.workers[i]
	var c := level_cost(w)
	if not has(c):
		return
	spend(c)
	w.level = int(w.level) + 1
	w.loyalty = mini(100, int(w.loyalty) + 15)
	calc()
	_log("%s awansuje na poziom %d." % [w.name, w.level], "good")
	Bus.sfx.emit("levelup")


func gift_worker(wid, item: String) -> void:
	var i := _find(run.workers, wid)
	if i < 0:
		return
	var w: Dictionary = run.workers[i]
	var c := {"zloto": 1} if item == "zloto" else {"ubrania": 3}
	if not has(c):
		return
	spend(c)
	w.loyalty = mini(100, int(w.loyalty) + (30 if item == "zloto" else 12))
	calc()
	Bus.sfx.emit("coin")


# =====================================================================
# Warsztat
# =====================================================================

func gear_cost(def: Dictionary) -> Dictionary:
	return scaled(def, gear_lvl(def.id))


func buy_gear(id: String) -> bool:
	var def := Data.find_by_id(Data.gear, id)
	if def.is_empty() or gear_lvl(id) >= int(def.max):
		return false
	var c := gear_cost(def)
	if not has(c):
		return false
	spend(c)
	run.gear[id] = gear_lvl(id) + 1
	run.stats.gearBought += 1
	calc()
	Bus.sfx.emit("build")
	return true


func part_cost(def: Dictionary) -> Dictionary:
	var lvl := 0
	if run.train.has(def.id):
		lvl = int(run.train[def.id].level)
	return scaled(def, lvl, 1.0 if def.get("final", false) else float(S.buildDiscount))


func part_block(def: Dictionary) -> String:
	if def.get("final", false) and not Cond.part_visible(String(def.id)):
		return "Nie wiesz jeszcze, że to w ogóle możliwe"
	if def.has("needsMeta") and mu(def.needsMeta) < 1:
		return "Odblokuj w Pamięci: " + Data.find_by_id(Data.meta_upgrades, def.needsMeta).get("name", "")
	if not has_job("inzynier"):
		return "Potrzebny inżynier w Albumie"
	if def.get("final", false):
		for t in BASE_TOPICS:
			if not known(t):
				return "Musisz lepiej poznać demona"
		var ok := false
		for w in run.workers:
			if w.job == "inzynier" and int(w.level) >= 2:
				ok = true
		if not ok:
			return "Inżynier musi mieć poziom 2"
		if not has_job("uczony") and not has_job("biochemik"):
			return "Potrzebna nauka: uczony albo biochemik w Albumie"
	return ""


func buy_part(id: String) -> bool:
	var def := Data.find_by_id(Data.train_parts, id)
	if def.is_empty() or part_block(def) != "":
		return false
	var cur: Dictionary = run.train.get(id, {"level": 0, "broken": false})
	if int(cur.level) >= int(def.max):
		return false
	var c := part_cost(def)
	if not has(c):
		return false
	spend(c)
	run.train[id] = {"level": int(cur.level) + 1, "broken": cur.broken}
	run.stats.builds += 1
	Cond.journal_made(id)
	calc()
	Bus.sfx.emit("build")
	_log("Zbudowano: %s (poziom %d)." % [def.name, run.train[id].level], "good")
	if def.get("final", false):
		_log("Klucz pasuje do drzwi kabiny. Demon już o tym wie.", "good")
	return true


func repair_part(id: String) -> bool:
	var p = run.train.get(id)
	if p == null or not p.broken or float(run.items.czesci) < 1.0:
		return false
	add("czesci", -1)
	p.broken = false
	calc()
	Bus.sfx.emit("build")
	return true


func craft_cost(def: Dictionary) -> Dictionary:
	var out := {}
	for k in def.cost.keys():
		out[k] = int(ceil(float(def.cost[k]) * (float(S.medDiscount) if def.get("medical", false) else 1.0)))
	return out


func craft(id: String) -> bool:
	var def := Data.find_by_id(Data.crafts, id)
	if def.is_empty():
		return false
	var c := craft_cost(def)
	if not has(c):
		return false
	spend(c)
	add(id, 1)
	Cond.journal_made(id)
	Bus.sfx.emit("build")
	return true


func fit_body(part: String) -> bool:
	var def: Dictionary = Data.body_parts[part]
	var item: String = "proteza" if def.kind == "limb" else "organ"
	if run.body[part] != "lost" or float(run.items[item]) < 1.0:
		return false
	add(item, -1)
	run.body[part] = "proteza"
	calc()
	Bus.sfx.emit("build")
	return true


func heal_body(part: String) -> bool:
	if run.body[part] != "proteza" or not has_job("lekarz") or float(run.items.osobliwosci) < 1.0:
		return false
	add("osobliwosci", -1)
	run.body[part] = "ok"
	calc()
	Bus.sfx.emit("good")
	return true


# =====================================================================
# Zwierzę
# =====================================================================

## Nowy zwierzak (Prompt 11 i 12): wspólne podstawy (zbieranie, polowanie, czujność), gałęzie umiejętności w `sk`.
func make_pet(kind: String, pet_name: String = "") -> Dictionary:
	var start := mu("m_pet")
	var pet := {"kind": kind, "name": pet_name, "bond": 0.0, "collect": start, "hunt": start, "watch": start, "moodT": 0.0, "bought": 0,
		"sk": {"watch": 0, "hunt": 0, "collect": 0}}
	var bonus: String = Data.pet_species[kind].bonus
	pet[bonus] = int(pet[bonus]) + 1
	return pet


func pet_cost(branch: String) -> int:
	return int(floor(12.0 * pow(1.38, int(run.pet[branch]))))


func pet_buy(branch: String) -> bool:
	if run.pet == null:
		return false
	var c := pet_cost(branch)
	if float(run.pet.bond) < c:
		return false
	run.pet.bond = float(run.pet.bond) - c
	run.pet[branch] = int(run.pet[branch]) + 1
	run.pet.bought = int(run.pet.bought) + 1
	run.stats.petLevels += 1
	calc()
	Bus.sfx.emit("levelup")
	return true


func pet_feed(n: int) -> bool:
	if run.pet == null:
		return false
	var amount := mini(n, int(floor(float(run.items.mieso))))
	if amount < 1:
		return false
	add("mieso", -amount)
	run.pet.bond = float(run.pet.bond) + amount * 0.6
	run.pet.moodT = 2.0
	Bus.petted.emit()
	return true


# =====================================================================
# Produkcja i automatyzacja
# =====================================================================

func production_rates() -> Dictionary:
	var out := {}
	for w in run.workers:
		var j: Dictionary = Data.jobs[w.job]
		if not j.has("prod"):
			continue
		var m := pow(1.6, int(w.level) - 1) * loyal_factor(w)
		for k in j.prod.keys():
			out[k] = float(out.get(k, 0.0)) + float(j.prod[k]) * m
	return out


func production(dt: float) -> void:
	var rate := production_rates()
	for k in rate.keys():
		add(k, rate[k] * dt)
	run.autoAcc = float(run.autoAcc) + float(S.auto) * dt
	while run.autoAcc >= 1.0:
		run.autoAcc -= 1.0
		roll_loot(current_table(), float(S.autoPower))
	if run.pet != null:
		run.pet.bond = float(run.pet.bond) + 0.25 * dt


func automation(dt: float) -> void:
	var r = run
	r.timers.auto = float(r.timers.auto) - dt
	if r.timers.auto > 0.0:
		return
	r.timers.auto = 1.0
	if auto_on("pet") and r.pet != null:
		var branches := ["collect", "hunt", "watch"]
		branches.sort_custom(func(a, b): return pet_cost(a) < pet_cost(b))
		pet_buy(branches[0])
	if auto_on("gear"):
		var options := []
		for g in Data.gear:
			if g.id != "album" and gear_lvl(g.id) < int(g.max) and has(gear_cost(g)):
				options.append(g)
		if not options.is_empty():
			options.sort_custom(func(a, b): return _sum(gear_cost(a)) < _sum(gear_cost(b)))
			buy_gear(options[0].id)
	if auto_on("photo") and not r.flags.get("noPhotos", false) and Cond.has_camera() and float(r.items.film) >= 1.0 and r.workers.size() < int(S.albumCap):
		for p in r.passengers:
			if p.job != "pomocnik":
				photo(p.id)
				break


func _sum(c: Dictionary) -> float:
	var s := 0.0
	for v in c.values():
		s += float(v)
	return s


# =====================================================================
# Zwierzęta na podłodze, znaleziska, prośby
# =====================================================================

func spawn_vermin() -> void:
	var r = run
	if r.vermin.size() >= MAX_VERMIN:
		return
	var kinds: Array = Data.vermin.keys()
	var kind: String = Rng.weighted(kinds, func(k): return float(Data.vermin[k].weight) * (float(r.journey) if k == "dzik" else 1.0))
	var def: Dictionary = Data.vermin[kind]
	var hp := float(def.hp) * (1.0 + 0.25 * (int(r.journey) - 1)) * (1.0 + float(r.station) / 60.0)
	var from_left := Rng.chance(0.5)
	r.vermin.append({"id": next_uid(), "kind": kind, "u": 0.0 if from_left else 1.0, "v": Rng.next(), "vx": float(def.speed) * (1.0 if from_left else -1.0), "hp": hp, "maxHp": hp, "hitT": 0.0, "age": 0.0})


func update_vermin(dt: float) -> void:
	var r = run
	# zwierzak, maszyna za niego i łowcy; kot od 2. poziomu polowania mocniej na większą zwierzynę
	if float(S.petDps) > 0.0 and not r.vermin.is_empty():
		hurt_vermin(r.vermin[0], float(S.petDps) * dt * Cond.pet_dps_mul(r.vermin[0]), null, null, false)
	for i in range(r.vermin.size() - 1, -1, -1):
		var v: Dictionary = r.vermin[i]
		v.u = float(v.u) + float(v.vx) * dt
		v.age = float(v.age) + dt
		if v.hitT > 0:
			v.hitT = float(v.hitT) - dt
		if v.u < 0.0:
			v.u = 0.0
			v.vx = absf(float(v.vx))
		if v.u > 1.0:
			v.u = 1.0
			v.vx = -absf(float(v.vx))
		if v.age > 16.0:
			r.vermin.remove_at(i)
			add("kartki", -Rng.irange(1, 3))
			Bus.escaped.emit({"u": v.u, "v": v.v})
	if part_l("pulapki") > 0:
		r.timers.trap = float(r.timers.trap) - dt * part_l("pulapki")
		if r.timers.trap <= 0.0 and not r.vermin.is_empty():
			r.timers.trap = 20.0
			kill_vermin(r.vermin[r.vermin.size() - 1], null, null, false)


func update_loot(dt: float) -> void:
	var r = run
	for i in range(r.loot.size() - 1, -1, -1):
		var l: Dictionary = r.loot[i]
		l.ttl = float(l.ttl) - dt
		if auto_on("loot") and l.ttl < float(l.maxTtl) - 0.6:
			r.loot.remove_at(i)
			collect_loot(l, null, null)
		elif l.ttl <= 0.0:
			r.loot.remove_at(i)


func update_needs(dt: float) -> void:
	var r = run
	r.timers.need = float(r.timers.need) - dt
	if r.timers.need <= 0.0:
		r.timers.need = float(Rng.irange(18, 36))
		var free := []
		for p in r.passengers:
			if p.need == null and int(p.seat) < 14 and not bool(p.get("bear", false)) and not bool(p.get("lady", false)) and not bool(p.get("scientist", false)) and not bool(p.get("tvKeep", false)):
				free.append(p)
		if not free.is_empty():
			var p: Dictionary = Rng.pick(free)
			if not Cond.trade_need(p):
				var roll := Rng.next()
				if roll < 0.5:
					p.need = {"item": "pieniadze", "n": Rng.irange(10, 24), "t": 40.0}
				elif roll < 0.8:
					p.need = {"item": "ubrania", "n": Rng.irange(2, 4), "t": 40.0}
				elif roll < 0.88:
					# Prompt 18: bandaże i inne potrzebne rzeczy
					p.need = {"item": "bandaz", "n": 1, "t": 40.0}
				else:
					p.need = {"item": "zloto", "n": 1, "t": 40.0}
				p.needLine = Rng.pick(Data.people.needLines)
				# Prompt 7: część ludzi kłamie, że czegoś potrzebuje (zależy od fachu i strony, z której są)
				if bool(p.get("liar", false)):
					p.need.lie = true
			_log("%s: %s" % [p.name, p.needLine], "info")
	for p in r.passengers:
		if p.need != null:
			p.need.t = float(p.need.t) - dt
			if p.need.t <= 0.0:
				# zignorowana prawdziwa prośba kosztuje trochę szacunku
				if String(p.need.get("kind", "")) == "" and not bool(p.need.get("lie", false)):
					Ext._respect(float(Cond.pax_rule("ignoreNeed", -1.0)))
				p.need = null


# =====================================================================
# Zadania
# =====================================================================

func refill_quests() -> void:
	var r = run
	if int(meta.tutorial) < Data.tutorial_quests.size():
		if r.quests.is_empty():
			var t: Dictionary = Data.tutorial_quests[int(meta.tutorial)]
			r.quests.append({"tutorial": true, "stat": t.stat, "target": int(t.n), "base": int(r.stats.get(t.stat, 0)), "text": t.text, "reward": t.reward})
		return
	var guard := 0
	while r.quests.size() < 3 and guard < 100:
		guard += 1
		var q: Dictionary = Rng.weighted(Data.quest_pool, func(x): return x.weight)
		var dup := false
		for a in r.quests:
			if a.stat == q.stat:
				dup = true
		if dup:
			continue
		var n := Rng.irange(q.n[0], q.n[1])
		r.quests.append({"stat": q.stat, "target": n, "base": int(r.stats.get(q.stat, 0)), "text": String(q.text).replace("{n}", str(n)), "reward": Rng.pick(Data.quest_rewards)})


func quest_progress(q: Dictionary) -> int:
	return mini(int(q.target), int(run.stats.get(q.stat, 0)) - int(q.base))


func claim_quest(i: int) -> void:
	var r = run
	if i < 0 or i >= r.quests.size():
		return
	var q: Dictionary = r.quests[i]
	if quest_progress(q) < int(q.target):
		return
	var mul := 1.0 if q.get("tutorial", false) else 1.0 + float(r.station) / 12.0 + (int(r.journey) - 1) * 0.5
	give_reward(q.reward, mul)
	if q.get("tutorial", false):
		meta.tutorial = int(meta.tutorial) + 1
	r.quests.remove_at(i)
	refill_quests()
	_log("Zadanie wykonane: %s." % reward_text(q.reward), "good")
	Bus.sfx.emit("coin")


# =====================================================================
# Wydarzenia losowe
# =====================================================================

func built_parts() -> Array:
	var out := []
	for k in run.train.keys():
		var p: Dictionary = run.train[k]
		if int(p.level) > 0 and not p.broken and k != "klucz":
			out.append(k)
	return out


func apply_fx(fx) -> void:
	var r = run
	if fx == null:
		return
	for f in fx:
		match String(f.t):
			"item":
				add(f.id, float(f.n))
			"passengers":
				if f.n > 0:
					add_passengers(int(f.n))
				else:
					remove_random_passengers(-int(f.n))
			"loyalty":
				for w in r.workers:
					w.loyalty = clampi(int(w.loyalty) + int(f.n), 0, 100)
			"favor":
				r.favor = clampi(int(r.favor) + int(f.n), -5, 5)
			"bond":
				if r.pet != null:
					r.pet.bond = float(r.pet.bond) + float(f.n)
			"echoes":
				meta.echoes += int(f.n)
				meta.totalEchoes += int(f.n)
			"limb":
				var parts := []
				for k in r.body.keys():
					if r.body[k] != "lost":
						parts.append(k)
				if not parts.is_empty():
					var p: String = Rng.pick(parts)
					r.body[p] = "lost"
					_log("Tracisz: %s." % Data.body_parts[p].name, "bad")
			"trainBreak":
				var bp := built_parts()
				if not bp.is_empty():
					var p2: String = Rng.pick(bp)
					r.train[p2].broken = true
					_log("Uszkodzone: %s." % Data.find_by_id(Data.train_parts, p2).name, "bad")
			"buff":
				r.buffs.append({"id": f.id, "t": float(f.dur), "mag": float(f.mag)})
			"worker":
				var np := make_passenger(String(f.job))
				if r.workers.size() < int(S.albumCap):
					np.seat = -1
					r.passengers.append(np)
					photo_free(np.id)
				else:
					Cond.place(np)
					r.passengers.append(np)
			"loseWorker":
				if not r.workers.is_empty():
					r.workers.remove_at(Rng.irange(0, r.workers.size() - 1))
			"spawnVermin":
				for i in int(f.n):
					spawn_vermin()
	calc()


func photo_free(pid) -> void:
	var i := _find(run.passengers, pid)
	if i < 0:
		return
	var p: Dictionary = run.passengers[i]
	run.passengers.remove_at(i)
	run.workers.append(_new_worker(p))


func maybe_event(dt: float) -> void:
	# Odpowiedź autorki (pkt 13): stare zdarzenia z wersji przeglądarkowej to nie jej teksty; wyłączone w v2_rules
	if not bool(Data.v2.get("randomEvents", false)):
		return
	var r = run
	r.timers.event = float(r.timers.event) - dt
	if r.timers.event > 0.0:
		return
	r.timers.event = float(Rng.irange(50, 100))
	var eligible := []
	for e in Data.events:
		if (e.phase == "any" or e.phase == r.phase) and int(r.station) >= int(e.get("minStation", 0)) and not (e.get("once", false) and r.eventSeen.get(e.id, false)):
			eligible.append(e)
	if eligible.is_empty():
		return
	var ev: Dictionary = Rng.weighted(eligible, func(e): return float(e.get("weight", 1)))
	r.eventId = ev.id
	r.eventSeen[ev.id] = true
	Bus.event_started.emit(ev)
	Bus.sfx.emit("door")


func can_choose(choice: Dictionary) -> bool:
	if choice.has("cost") and choice.cost != null and not has(choice.cost):
		return false
	if choice.has("needsJob") and choice.needsJob != null and not has_job(choice.needsJob):
		return false
	return true


func current_event() -> Dictionary:
	if run == null or run.eventId == null:
		return {}
	for e in Data.events:
		if e.id == run.eventId:
			return e
	return {}


func event_choice(index: int):
	var ev := current_event()
	if ev.is_empty():
		return null
	if index < 0 or index >= ev.choices.size():
		return null
	var ch: Dictionary = ev.choices[index]
	if not can_choose(ch):
		return null
	if ch.has("cost") and ch.cost != null:
		spend(ch.cost)
	var out: Dictionary = Rng.weighted(ch.outcomes, func(o): return float(o.get("w", 1)))
	apply_fx(out.get("fx", []))
	run.eventId = null
	return out


# =====================================================================
# Przebieg podróży
# =====================================================================

func kind_of(st: Dictionary) -> String:
	if run.flags.get("allBlack", false) and st.kind == "safe":
		return "black"
	return st.kind


func leg_duration() -> float:
	return Ext.leg_duration(Rng.irange(22, 34) * float(S.legMul))


func depart() -> void:
	var r = run
	r.phase = "travel"
	r.t = 0.0
	r.legDur = leg_duration()
	# Odpowiedź autorki: to, co leży do kliknięcia, nie przepada przy odjeździe (znika samo, gdy minie czas)
	r.lootPlan = 0
	Ext.on_depart()
	Cond.on_depart()
	Bus.departed.emit({"station": r.station})
	Bus.sfx.emit("whistle")
	Save.save()


func depart_now() -> void:
	if run != null and run.phase == "stop" and run.eventId == null and not Cond.pet_holds() and not Cond.train_closed():
		depart()


## Licznik następnego przystanku (numer na rozkładzie: Data.stop_no).
func next_station_n() -> int:
	if run == null:
		return 2
	return int(run.station) + 1


func arrive() -> void:
	var r = run
	r.station = next_station_n()
	r.turn = false
	r.erase("wake")
	r.stats.stations += 1
	meta.stats.stations += 1
	meta.bestStation = maxi(int(meta.bestStation), int(r.station))
	Cond.pax_lost_check()
	var st := Data.station_at(int(r.station))
	var kind := kind_of(st)
	# Odpowiedź autorki: zaczęta zwierzyna nie przepada, gdy pojawia się przystanek (dobita, mięso trafia do gracza);
	# rzeczy do kliknięcia zostają, aż same znikną (poza stołem demona)
	for v in r.vermin.duplicate():
		if float(v.hp) < float(v.get("maxHp", v.hp)):
			kill_vermin(v, null, null, true)
	r.vermin.clear()
	if kind == "demon":
		r.loot.clear()
	if kind == "safe":
		enter_stop()
	elif kind == "black":
		enter_black()
	else:
		enter_demon()
	Ext.on_arrive(kind)
	Cond.on_arrive(kind)
	Bus.arrived.emit({"station": r.station, "st": st, "kind": kind})
	check_challenge()


func enter_stop() -> void:
	var r = run
	r.phase = "stop"
	# Co 10 przystanków dłuższy postój dla pracowników (wtedy otwiera się pokój konduktora)
	var stop_dur := float(S.stopDur) * (Cond.WORKER_MULT if Cond.is_worker_station(int(r.station)) else 1.0)
	r.stopDur = stop_dur
	r.stopLeft = stop_dur
	# Wysiadają ci, którzy wrócili na swój przystanek; na ich miejsce wsiadają tutejsi, jadący do pracy.
	var off := Cond.commute_leave()
	var on_n: int = maxi(0, Rng.irange(1, 4) + int(floor(part_l("ogrzewanie") * 0.34)) + int(floor(worker_levels("konduktor") * 0.5)) + int(round(om("board"))))
	var n0: int = r.passengers.size()
	# Prompt 32: ci sami ludzie wracają na swoje przystanki (z pracy, do pracy); nowi uzupełniają ubytek
	var back := Cond.commute_board()
	var on := back + add_passengers(maxi(0, on_n - Rng.irange(0, 2) + maxi(0, off - back)))
	var boarders := []
	for bi in range(n0, r.passengers.size()):
		boarders.append(r.passengers[bi].id)
	# Prompt 10: na peronie widać, jak wysiadający idą do miasta, a wsiadający przychodzą od miasta
	r.flow = {"off": off, "on": on, "st": int(r.station)}
	var fare: float = r.passengers.size() * float(Cond.pax_rule("fare", 0.4)) * float(S.fareMul)
	add("pieniadze", fare)
	Ext.on_stop(fare)
	Cond.on_stop(fare)
	Cond.on_pet_stop("safe")

	var unpaid := 0
	for w in r.workers:
		var c := {"pieniadze": 2 * int(w.level)}
		if has(c):
			spend(c)
			if int(w.loyalty) < 85:
				w.loyalty = int(w.loyalty) + 2
		else:
			w.loyalty = maxi(0, int(w.loyalty) - 10)
			unpaid += 1
	if unpaid > 0:
		_log("Nie stać cię na utrzymanie %d pracowników. Lojalność spada." % unpaid, "bad")

	if has_job("mechanik") and float(r.items.czesci) >= 1.0:
		var broken := []
		for k in r.train.keys():
			if r.train[k].broken:
				broken.append(k)
		if not broken.is_empty():
			repair_part(broken[0])
			_log("Mechanik naprawił: %s." % Data.find_by_id(Data.train_parts, broken[0]).name, "good")
	r.lootPlan = 6 + gear_lvl("siatka") + Ext.stop_loot_bonus()
	r.lootGap = 0.2
	# Prompt 28: przed odjazdem pociąg jest zamknięty, aż konduktor skasuje bilety tych, którzy wsiedli
	Cond.board_tickets(boarders)
	_log("Wysiada %d, wsiada %d. Bilety: +%s." % [off, on, Pal.fmt(fare)], "info")


func enter_black() -> void:
	var r = run
	r.phase = "black"
	r.blackT = 0.0
	r.blackDone = false
	r.blackDur = 5.5
	r.lootPlan = 3
	r.lootGap = 1.6


func apply_black() -> void:
	var r = run
	var base: int = Cond.planned_vanish(int(r.station))
	var calm := buff("calm")
	var vanish_n: int = maxi(0, int(round((base + om("vanish") + (int(r.journey) - 1) * 0.8 - part_l("lampy") * 0.4) * (1.0 - minf(0.9, calm)))))
	var appear_n: int = Rng.weighted([0, 1, 2, 3, 4, 5], func(n): return [2, 4, 5, 4, 2, 1][n])
	var home_off := Cond.commute_leave()
	var gone := home_off + remove_random_passengers(vanish_n)
	var back := Cond.commute_board()
	var came := back + add_passengers(appear_n + maxi(0, home_off - back))
	Ext.on_black(came)
	Cond.on_pet_stop("black")

	var changed := 0
	for p in r.passengers:
		if Rng.chance(0.28):
			p.look = mutate_look(p.look, false)
			p.changedAt = r.station
			changed += 1

	var traitors := 0
	for w in r.workers:
		if w.traitor:
			continue
		var mult := float(Data.jobs[w.job].get("betray", 1.0))
		var p := 0.25 * maxf(0.15, 1.0 - float(w.loyalty) / 100.0) * mult * (1.0 - float(S.vigil))
		if Rng.chance(p):
			w.traitor = true
			w.look = mutate_look(w.look, true)
			w.changedAt = r.station
			w.hinted = Rng.chance(float(S.vigil))
			traitors += 1
			if w.hinted:
				_log("%s jeży się na portret: %s." % [Cond.pet_name(), w.name], "bad")

	var rot: float = float(r.items.mieso) * float(S.spoil)
	add("mieso", -rot)
	Bus.black_summary.emit({"gone": gone, "came": came, "changed": changed, "traitors": traitors, "rot": rot})
	_log("Czarny przystanek. Zniknęło %d, pojawiło się %d, %d wygląda inaczej." % [gone, came, changed], "bad")


# =====================================================================
# Demon
# =====================================================================

func meat_price() -> int:
	var r = run
	var p := maxi(2, 4 + 2 * (int(r.journey) - 1) + int(floor(float(r.station) / 15.0)) - (1 if known("powstanie") else 0) - int(floor(worker_levels("kucharz") / 2.0)))
	return maxi(1, p - mu("v_meat")) * 10  # w małych kawałkach mięsa


func meat_chance() -> float:
	var r = run
	if r.flags.get("noMeat", false):
		return 0.0
	return clampf(0.55 + int(r.favor) * 0.05 + (0.15 if known("przeszlosc") else 0.0) + om("meatAccept") + Cond.demon_mood(int(r.station)), 0.1, 0.95)


func game_chance() -> float:
	var r = run
	return clampf(0.28 + 0.07 * (int(r.journey) - 1) + om("gameChance") - int(r.favor) * 0.02, 0.15, 0.7)


func _alive(kind: String) -> Array:
	var out := []
	for k in run.body.keys():
		if Data.body_parts[k].kind == kind and run.body[k] != "lost":
			out.append(k)
	return out


## Prompt 13 (faza 2): w grze kośćmi z demonem oddaje się pasażerów albo kończyny.
## n = tylu pasażerów, ile wypadło na fioletowych kościach. Pusty słownik: nie ma o co grać.
func pick_stake(n: int = 0) -> Dictionary:
	var r = run
	var opts := []
	if not _alive("limb").is_empty():
		opts.append({"kind": "limb", "w": 50})
	if r.passengers.size() > 0 and n > 0:
		opts.append({"kind": "pax", "w": 50})
	if opts.is_empty():
		return {}
	var o: Dictionary = Rng.weighted(opts, func(x): return x.w)
	if o.kind == "pax":
		return {"kind": "pax", "n": n, "label": "Pasażerowie ×%d" % n}
	var bid: String = Rng.pick(_alive("limb"))
	return {"kind": "limb", "id": bid, "label": Data.body_parts[bid].name}


## Prompt 9: demon mówi tylko kwestie autorki ze scen. Tu jest wyłącznie narracja (śmiech, gesty),
## po scenie 1 w wersji z emocjami (Demon.line).
func say(list_name: String) -> String:
	return Demon.line(list_name)


func _all_known() -> bool:
	for t in BASE_TOPICS:
		if not known(t):
			return false
	return true


func enter_demon() -> void:
	var r = run
	r.phase = "demon"
	r.demonVisits = int(r.demonVisits) + 1
	r.stats.demonVisits += 1
	meta.stats.demonVisits += 1
	var hurt := false
	for s in r.body.values():
		if s == "lost":
			hurt = true
	# odpowiedź autorki: Ładunek składają naukowcy-sojusznicy z części zebranych przez gracza
	var can_final: bool = Cond.charge_ready() and _all_known() and not bool(r.get("ended", false))
	r.demon = {"stage": "greet", "line": say("greetHurt" if hurt else "greet"), "dice": null, "need": 0, "mode": null, "meat": null, "stake": null, "gameId": null, "short": 0, "rescue": null, "traitors": [], "final": null, "canFinal": can_final, "scene": "", "sceneAfter": "", "sceneDone": "", "eaten": {}, "carded": "", "cardPick": [], "paxHeal": 0}
	Demon.on_meet(r.demon)


func game_perks() -> Dictionary:
	var r = run
	return {
		"rerolls": (1 if known("dziecinstwo") else 0) + (1 if has_job("hazardzista") else 0),
		"peek": known("przeszlosc"),
		"edge": clampf((0.1 if known("demon") else 0.0) + worker_levels("hazardzista") * 0.03 + maxi(0, int(r.favor) - 1) * 0.02, 0.0, 0.4),
		"showOdds": known("nauka"),
	}


func roll_dice() -> void:
	var r = run
	var d: Dictionary = r.demon
	var count := int(r.flags.get("dice", 2))
	d.dice = []
	for i in count:
		d.dice.append(Rng.irange(1, 6))
	d.luck = Cond.adjust_dice(d.dice)
	# Pech (np. po zabiciu ptaka, choć było mięso): najniższa kość daniny idzie w górę
	if Cond.use_pech_roll() and not d.dice.is_empty():
		var lo := 0
		for i in d.dice.size():
			if int(d.dice[i]) < int(d.dice[lo]):
				lo = i
		var was := int(d.dice[lo])
		d.dice[lo] = mini(6, was + Rng.irange(1, 2))
		d.luck.append("Pech: %d → %d" % [was, int(d.dice[lo])])
	var sum := 0
	for v in d.dice:
		sum += int(v)
	d.sum = sum
	# Faza liczona w numerze przystanku (5: kości, od 10: minigry, od 20: karty)
	var ph := Demon.game_phase()
	d.phase = ph
	if ph == 1:
		# Faza 1: nic nie jest ulepszone, demon też. Tylu pasażerów, ile wypadło oczek.
		d.hunger = 1.0
		d.need = maxi(2, sum + int(r.mods.diceMod)) + d.traitors.size() * 2
	else:
		d.hunger = 1.0 + 0.7 * (int(r.journey) - 1)
		d.need = maxi(2, int(round((sum + int(r.mods.diceMod) - mu("m_lead")) * float(d.hunger))) + d.traitors.size() * 2)

	var first_loop := int(meta.loops) == 0
	if ph < 2:
		d.mode = "tribute"
	elif first_loop and int(r.demonVisits) == 1:
		d.mode = "tribute"
	elif first_loop and int(r.demonVisits) == 2:
		d.mode = "game"
	else:
		d.mode = "game" if Rng.chance(game_chance()) else "tribute"

	# Pierwsze spotkanie w nowym zapisie to test: ludzie zamiast mięsa, wybierani na ślepo
	if Cond.first_test():
		d.mode = "tribute"
		d.test = true
		d.need = clampi(int(d.need), 2, 3)
	if d.mode == "tribute":
		var accepted: bool = true if first_loop and int(r.demonVisits) == 1 else Rng.chance(meat_chance())
		if bool(d.get("test", false)):
			accepted = false
		d.meat = {"accepted": accepted and not r.flags.get("noMeat", false), "per": meat_price()}
	else:
		# Od 10. przystanku minigra o pasażerów (tylu, ile oczek) albo kończynę; kolejne gry dochodzą z przystankami
		d.stake = pick_stake(int(d.need))
		d.gameId = String(Rng.pick(Demon.games_open()))
		if d.stake.is_empty():
			d.mode = "tribute"
			d.stake = null
			d.meat = {"accepted": Rng.chance(meat_chance()) and not r.flags.get("noMeat", false), "per": meat_price()}
	d.line = say("rollLow" if sum <= 5 else ("rollMid" if sum <= 9 else "rollHigh"))
	# Prompt 13: demon zjada jedną losową postać z tych, które dostał (po daninie, w fill_tribute)
	d.eaten = {}
	d.carded = ""
	d.stage = "rolled"
	Bus.sfx.emit("dice")


func fill_tribute(ids: Array, meat_count: int, bound: int = 0) -> void:
	var r = run
	var d: Dictionary = r.demon
	var need_f := float(d.need)
	var meat_used := 0
	if d.meat != null and d.meat.accepted and meat_count > 0:
		var max_meat := int(floor(float(r.items.mieso) / float(d.meat.per)))
		meat_used = clampi(meat_count, 0, mini(int(d.need), max_meat))
		add("mieso", -meat_used * float(d.meat.per))
		need_f -= meat_used
		if meat_used > 0:
			r.stats.meatTributes += 1
	# Rozbudowa: związani zdrajcy liczą się za pół pasażera
	var bound_used := clampi(bound, 0, Ext.bound_count())
	bound_used = mini(bound_used, int(ceil(maxf(0.0, need_f) * 2.0)))
	if bound_used > 0:
		Ext.consume_bound(bound_used)
		need_f -= 0.5 * bound_used
	var chosen := {}
	for id in ids:
		chosen[int(id)] = true
	var given := []
	var keep := []
	for p in r.passengers:
		if need_f > 0.0 and chosen.has(int(p.id)):
			given.append(p)
			need_f -= Ext.traitor_value(p)
		else:
			keep.append(p)
	r.passengers = keep
	# Prompt 7: demon nie dobiera ludzi sam. Brakujących nie losuje; brak rozlicza się w „shortage”.
	# Prompt 14: kartą staje się tylko ten, kogo wybierze gracz (faza 3); resztą demon się bawi i je.
	var picks := []
	if Demon.game_phase() >= 3 and not bool(d.get("test", false)):
		for gp in given:
			picks.append(gp.duplicate(true))
	Cond.on_tribute_given(given)
	d.paxHeal = Demon.on_tribute(given)
	var need := maxi(0, int(ceil(need_f - 0.001)))
	r.stats.tributePaid += int(d.need) - need
	meta.stats.tribute += int(d.need) - need
	d.short = need
	d.line = say("shortPaid" if need > 0 else ("meatYes" if meat_used == int(d.need) else "paid"))
	# Test w nowym zapisie: jeden z oddanych był lekarzem. Demon tylko się śmieje i odchodzi.
	if bool(d.get("test", false)) and not given.is_empty():
		Cond.first_test_given(given)
		d.short = 0
		d.line = ""
		d.stage = "laugh"
		Bus.sfx.emit("laugh")
		return
	if not picks.is_empty():
		d.cardPick = picks
		d.stage = "card_pick"
		return
	d.eaten = Demon.eat_given(given)
	if need > 0:
		resolve_shortage()
	else:
		after_deal()


## Prompt 14: gracz wybiera, który z oddanych pasażerów stanie się kartą. Demon zjada jednego z pozostałych.
func pick_card(pid) -> void:
	var r = run
	var d: Dictionary = r.demon
	var picks: Array = d.get("cardPick", [])
	var chosen := {}
	var rest := []
	for p in picks:
		if chosen.is_empty() and int(p.id) == int(pid):
			chosen = p
		else:
			rest.append(p)
	if chosen.is_empty():
		return
	Ext.to_cards([chosen])
	d.cardPick = []
	d.carded = String(chosen.name)
	d.eaten = Demon.eat_given(rest)
	if int(d.short) > 0:
		resolve_shortage()
	else:
		after_deal()


## Automat daniny płaci tylko mięsem. Ludzi zawsze wybiera gracz (Prompt 7): jeśli mięsa nie starczy,
## stół z wyborem otwiera się normalnie. Zwraca true, gdy danina została zapłacona.
func auto_pay() -> bool:
	var r = run
	var d: Dictionary = r.demon
	if d.meat == null or not d.meat.accepted:
		return false
	var meat := int(floor(float(r.items.mieso) / float(d.meat.per)))
	if meat < int(d.need):
		return false
	fill_tribute([], int(d.need))
	return true


func body_left() -> Array:
	var out := []
	for k in run.body.keys():
		if run.body[k] != "lost":
			out.append(k)
	return out


func resolve_shortage() -> void:
	var r = run
	var d: Dictionary = r.demon
	if int(d.short) <= 0:
		after_deal()
		return
	if r.workers.is_empty() and float(r.items.osobliwosci) < 1.0 and body_left().is_empty() and not Ext.can_give_train():
		die("tribute")
		return
	d.stage = "shortage"


func apply_stake_loss() -> void:
	var r = run
	var d: Dictionary = r.demon
	var s: Dictionary = d.stake
	Cond.add_pech("stake")
	# Prompt 13 (faza 2): przegrana o pasażerów = danina z ludzi, wybiera ich gracz (Prompt 7)
	if s.kind == "pax":
		d.need = int(s.get("n", d.need))
		d.meat = {"accepted": false, "per": meat_price()}
		d.mode = "tribute"
		d.stage = "tribute"
		return
	if s.kind == "life":
		if float(r.items.drugi_bilet) >= 1.0:
			d.rescue = {"item": "drugi_bilet", "stake": s}
			d.stage = "rescue"
		else:
			die("life")
		return
	if s.kind == "train":
		r.train[s.id].broken = true
		if float(r.items.czesci) >= 1.0:
			d.rescue = {"item": "czesci", "stake": s}
			d.stage = "rescue"
		else:
			d.stage = "game_lost"
	else:
		r.body[s.id] = "lost"
		var item: String = "proteza" if s.kind == "limb" else "organ"
		if float(r.items[item]) >= 1.0:
			d.rescue = {"item": item, "stake": s}
			d.stage = "rescue"
		else:
			d.stage = "game_lost"
	calc()


## Po transakcji (danina albo gra): scena z Promptu 15, jeśli wypada, inaczej demon się śmieje i odchodzi.
## Prompt 9: demon niczego nie daje i nie opowiada już fragmentów przeszłości.
func after_deal() -> void:
	if run == null or run.demon == null:
		return
	var d: Dictionary = run.demon
	var sc := Demon.scene_due("after")
	if sc != "":
		start_scene(sc, "leave")
		return
	d.line = say("farewell")
	# Czasem śmiech demona da się zapisać w notatniku (Prompt 9)
	d.laughText = Demon.laugh_text() if Cond.journal_unlocked() and Rng.chance(float(Data.v2.get("demon", {}).get("saveLaugh", 0.5))) else ""
	d.stage = "farewell"


## Stary punkt wejścia (testy, rozbudowa): to samo co after_deal.
func to_story() -> void:
	after_deal()


func start_scene(id: String, after: String) -> void:
	var d: Dictionary = run.demon
	d.scene = id
	d.sceneAfter = after
	d.scenePage = 0
	d.line = ""
	d.stage = "scene"


## Przejście do rzutu kośćmi; scena 7 dzieje się właśnie przy rzucie.
func to_roll() -> void:
	var d: Dictionary = run.demon
	var sc := Demon.scene_due("roll")
	if sc != "":
		start_scene(sc, "roll")
		return
	d.line = say("roll")
	d.stage = "roll"


func leave_demon() -> void:
	var r = run
	if r.demon != null:
		Demon.on_leave(r.demon)
	Ext.on_leave_demon()
	Cond.on_leave_demon()
	r.demon = null
	r.cycles = int(r.cycles) + 1
	if int(r.cycles) >= int(r.journeyCycles):
		enter_tunnel()
	else:
		depart()


func enter_tunnel() -> void:
	var r = run
	r.phase = "tunnel"
	var count := 3 + mu("m_boon")
	var choices := []
	for b in Rng.shuffle(Data.boons).slice(0, count):
		choices.append(b.id)
	r.tunnel = {"choices": choices, "line": Rng.pick(Data.story.tunnel)}
	meta.bestJourney = maxi(int(meta.bestJourney), int(r.journey))
	Bus.tunnel.emit(r.tunnel)


func choose_boon(id: String) -> void:
	var r = run
	if r.phase != "tunnel" or r.tunnel == null:
		return
	var b := Data.find_by_id(Data.boons, id)
	if b.is_empty() or not (id in r.tunnel.choices):
		return
	r.boons.append(id)
	if b.has("mods"):
		for k in b.mods.keys():
			if k == "clickMul" or k == "meatMul":
				r.mods[k] = float(r.mods[k]) * float(b.mods[k])
			else:
				r.mods[k] = r.mods[k] + b.mods[k]
	calc()
	apply_fx(b.get("fx", []))
	r.journey = int(r.journey) + 1
	r.cycles = 0
	r.journeyCycles = Rng.irange(2, 6)
	var others := []
	for o in Data.omens:
		if o.id != r.omenId:
			others.append(o)
	r.omenId = Rng.pick(others).id
	r.usedHalve = false
	r.tunnel = null
	calc()
	_log("Podróż %d. Omen: %s." % [r.journey, omen().name], "info")
	depart()


func die(reason: String) -> void:
	var r = run
	if r == null or r.over:
		return
	r.over = true
	# Prompt 20 i 24: punkty biegu, liczone w tle i widoczne dopiero po przegranej
	var pts := Cond.run_points()
	var gain := maxi(1, int(round(float(pts.total) * float(S.echoMul))))
	var energy := Cond.energy()
	var energy_echoes := 0
	meta.echoes += gain
	meta.totalEchoes += gain
	meta.loops = int(meta.loops) + 1
	var kept := []
	for w in r.workers:
		if not w.traitor:
			kept.append(w)
	kept.sort_custom(func(a, b): return int(a.level) > int(b.level))
	var keep_out := []
	for w in kept.slice(0, mu("m_keep")):
		var c: Dictionary = w.duplicate(true)
		c.loyalty = maxi(60, int(w.loyalty))
		keep_out.append(c)
	meta.keptWorkers = keep_out
	death = {
		"reason": reason, "gain": gain, "station": r.station, "journey": r.journey, "energy": energy, "energyEchoes": energy_echoes, "points": pts,
		"kills": r.stats.kills, "photos": r.stats.photos, "tribute": r.stats.tributePaid,
		"line": Rng.pick(Data.story.death[reason if Data.story.death.has(reason) else "tribute"]),
	}
	r.demon = null
	Save.save()
	Bus.death.emit(death)


func check_challenge() -> void:
	var r = run
	if r.challengeId == null or meta.challengesDone.get(r.challengeId, false):
		return
	var c := Data.find_by_id(Data.challenges, r.challengeId)
	if c.is_empty() or int(r.station) < int(c.goal):
		return
	meta.challengesDone[c.id] = true
	meta.echoes += int(c.echoes)
	meta.totalEchoes += int(c.echoes)
	for k in c.perk.keys():
		meta.challengePerks[k] = float(meta.challengePerks.get(k, 0)) + float(c.perk[k])
	calc()
	_log("Wyzwanie ukończone: %s. %s." % [c.name, c.perkText], "good")
	Bus.challenge_done.emit(c)
	Bus.sfx.emit("levelup")


func next_final_game() -> void:
	var d: Dictionary = run.demon
	var used: Array = d.final.used
	var left := []
	for g in Minigames.list:
		if not (g.id in used):
			left.append(g)
	d.gameId = Rng.pick(left if not left.is_empty() else Minigames.list).id
	used.append(d.gameId)
	d.stage = "final_game"


func betray(ids: Array) -> Dictionary:
	var r = run
	var stolen := {}
	for id in ids:
		var i := _find(r.workers, id)
		if i < 0:
			continue
		r.workers.remove_at(i)
		for k in ["pieniadze", "kartki", "gwozdzie", "sprezyny", "plyty", "kable", "mieso"]:
			var n: float = float(r.items[k]) * Rng.next() * 0.3
			add(k, -n)
			stolen[k] = float(stolen.get(k, 0.0)) + n
	r.favor = clampi(int(r.favor) - ids.size(), -5, 5)
	calc()
	return stolen


func demon_act(action: String, p: Dictionary = {}) -> void:
	var r = run
	if r == null or r.demon == null:
		return
	var d: Dictionary = r.demon
	match String(d.stage) + ":" + action:
		"greet:continue":
			var tr := []
			for w in r.workers:
				if w.traitor:
					tr.append(w.id)
			d.traitors = tr
			if not tr.is_empty():
				d.loot = betray(tr)
				d.line = say("traitor")
				d.stage = "betrayal"
			else:
				to_roll()
		"greet:final":
			# odpowiedź autorki: zbudowany sprzęt → wybuch, portal, gracz przechodzi przez portal = koniec gry
			# (bez ostatnich gier z demonem; demon nie ginie)
			meta.part1Done = true
			r.ended = true
			d.line = ""
			d.stage = "victory"
			Save.save()
			Bus.ending.emit()
		"final_offer:accept":
			d.final = {"wins": 0, "losses": 0, "used": []}
			d.stake = {"kind": "life", "label": "Życie"}
			next_final_game()
		"final_offer:decline":
			to_roll()
		"betrayal:continue":
			to_roll()
		"roll:roll":
			roll_dice()
		"rolled:continue":
			if d.mode == "tribute":
				var meat_ok: bool = d.meat != null and d.meat.accepted and float(r.items.mieso) >= float(d.meat.per)
				if r.passengers.is_empty() and not meat_ok:
					d.short = d.need
					d.line = say("shortPaid")
					resolve_shortage()
				elif auto_on("tribute") and auto_pay():
					pass
				else:
					d.line = say("meatYes" if d.meat != null and d.meat.accepted else "meatNo")
					d.stage = "tribute"
			else:
				d.line = say("gameInvite")
				d.stage = "game_offer"
		"tribute:halve":
			if known("ukochana") and not r.usedHalve:
				r.usedHalve = true
				d.need = int(ceil(float(d.need) / 2.0))
				d.halved = true
		"tribute:pay":
			fill_tribute(p.get("ids", []), int(p.get("meat", 0)), int(p.get("bound", 0)))
		"card_pick:pick":
			pick_card(p.get("pid", -1))
		"tribute:cards":
			if Ext.cards_available():
				Ext.start_cards()
				d.stage = "cards"
		"cards:done":
			Ext.end_cards()
			# Odpowiedź autorki: po pierwszej grze w karty gracz zaczyna zapisywać frakcje
			if typeof(meta.get("v2")) == TYPE_DICTIONARY:
				meta.v2.facOpen = true
			if int(d.need) <= 0:
				d.line = say("paid")
				after_deal()
			else:
				d.stage = "tribute"
		"shortage:train":
			if Ext.give_train():
				d.short = maxi(0, int(d.short) - 2)
				calc()
				Bus.sfx.emit("thunk")
				resolve_shortage()
		"shortage:worker":
			var i := _find(r.workers, p.get("id"))
			if i >= 0:
				r.workers.remove_at(i)
				d.short = int(d.short) - 1
				calc()
				resolve_shortage()
		"shortage:osobliwosc":
			if float(r.items.osobliwosci) >= 1.0:
				add("osobliwosci", -1)
				d.short = int(d.short) - 1
				resolve_shortage()
		"shortage:body":
			if Ext.try_take_heart():
				d.short = maxi(0, int(d.short) - 3)
				calc()
				Bus.sfx.emit("thunk")
				resolve_shortage()
			else:
				var left := body_left()
				if not left.is_empty():
					var part: String = Rng.pick(left)
					r.body[part] = "lost"
					Ext.on_body_taken(part)
					d.short = maxi(0, int(d.short) - 3)
					_log("Demon bierze: %s." % Data.body_parts[part].name, "bad")
					calc()
					Bus.sfx.emit("thunk")
					resolve_shortage()
		"game_offer:continue":
			d.stage = "game"
		"game:result":
			if p.get("win", false):
				r.stats.gamesWon += 1
				meta.stats.gamesWon += 1
				d.line = say("win")
				d.stage = "game_win"
			else:
				r.stats.gamesLost += 1
				meta.stats.gamesLost += 1
				d.line = say("lose")
				apply_stake_loss()
		"game_win:continue", "game_lost:continue":
			after_deal()
		"rescue:use":
			var res: Dictionary = d.rescue
			add(res.item, -1)
			if res.stake.kind == "train":
				r.train[res.stake.id].broken = false
			elif res.stake.kind != "life":
				r.body[res.stake.id] = "ok"
			d.line = say("rescue")
			calc()
			if d.final != null:
				d.final.losses = maxi(0, int(d.final.losses) - 1)
				d.stage = "final_between"
			else:
				d.stage = "game_lost"
			Bus.sfx.emit("good")
		"rescue:decline":
			if d.rescue.stake.kind == "life":
				die("life")
			else:
				d.stage = "game_lost"
		"scene:next":
			var pg: Array = Demon.pages(String(d.scene))
			d.scenePage = mini(int(d.get("scenePage", 0)) + 1, maxi(0, pg.size() - 1))
		"scene:continue":
			var sid := String(d.scene)
			Demon.finish(sid)
			d.scene = ""
			if String(d.sceneAfter) == "roll":
				d.line = say("roll")
				d.stage = "roll"
			else:
				leave_demon()
				return
		"laugh:continue":
			# Pierwsze spotkanie (test): śmiech, a po nim scena 1
			var sc := Demon.scene_due("after")
			if sc != "":
				start_scene(sc, "leave")
			else:
				leave_demon()
				return
		"farewell:continue":
			leave_demon()
			return
		"final_game:result":
			if p.get("win", false):
				d.final.wins = int(d.final.wins) + 1
			else:
				d.final.losses = int(d.final.losses) + 1
			if int(d.final.wins) >= 2:
				meta.part1Done = true
				d.stage = "victory"
				Save.save()
				Bus.ending.emit()
			elif int(d.final.losses) >= 2:
				if float(r.items.drugi_bilet) >= 1.0:
					d.rescue = {"item": "drugi_bilet", "stake": d.stake}
					d.stage = "rescue"
				else:
					die("life")
			else:
				d.line = say("win") if p.get("win", false) else say("lose")
				d.stage = "final_between"
		"final_between:continue":
			next_final_game()
		"victory:continue":
			leave_demon()
			return
		_:
			pass
	Bus.demon_changed.emit(d)


# =====================================================================
# Nagrody dzienne i offline
# =====================================================================

func _date_str(dd: Dictionary) -> String:
	return "%04d-%02d-%02d" % [dd.year, dd.month, dd.day]


func _today() -> String:
	return _date_str(Time.get_date_dict_from_system())


func _yesterday() -> String:
	var now := Time.get_datetime_dict_from_system()
	var unix := Time.get_unix_time_from_datetime_dict(now) - 86400
	return _date_str(Time.get_date_dict_from_unix_time(unix))


func daily_status() -> Dictionary:
	var today := _today()
	var can: bool = meta.daily.last != today
	var continues: bool = meta.daily.last == _yesterday()
	var streak: int = (int(meta.daily.streak) if continues else 0) if can else int(meta.daily.streak) - 1
	return {"can": can, "day": ((streak % 7) + 7) % 7, "streak": streak}


func claim_daily():
	var st := daily_status()
	if not st.can:
		return null
	var rw: Dictionary = Data.daily_rewards[st.day]
	for k in rw.keys():
		if k == "echoes":
			meta.echoes += int(rw[k])
			meta.totalEchoes += int(rw[k])
		elif run != null and not run.over:
			add(k, float(rw[k]))
		else:
			meta.pending[k] = float(meta.pending.get(k, 0)) + float(rw[k])
	meta.daily.last = _today()
	meta.daily.streak = int(st.streak) + 1
	Save.save()
	return rw


func now_sec() -> float:
	return Time.get_unix_time_from_system()


## Nic nie zbiera się samo podczas nieobecności gracza (Prompt 5): nagród offline nie ma.
func compute_offline():
	return null
	@warning_ignore("unreachable_code")
	if run == null or run.over or float(meta.savedAt) <= 0.0:
		return null
	var elapsed := now_sec() - float(meta.savedAt)
	if elapsed < 120.0:
		return null
	calc()
	var cap := (8.0 + 2.0 * mu("m_offline")) * 3600.0
	var sec := minf(elapsed, cap)
	var mult := 0.5 * (1.0 + 0.05 * mu("m_offline"))
	var gains := {}
	var rates := production_rates()
	for k in rates.keys():
		gains[k] = rates[k] * sec * mult
	var rolls: float = float(S.auto) * sec * mult
	var table: Array = Data.loot_tables.car
	var total_w := 0.0
	for e in table:
		total_w += float(e.w)
	for e in table:
		var scale: float = 1.0 if Data.items[e.id].get("flat", false) else float(S.autoPower) * float(S.qty)
		gains[e.id] = float(gains.get(e.id, 0.0)) + rolls * (float(e.w) / total_w) * ((float(e.min) + float(e.max)) / 2.0) * scale
	for k in gains.keys():
		if gains[k] < 0.5:
			gains.erase(k)
	if gains.is_empty():
		return {"sec": sec, "gains": null}
	return {"sec": sec, "gains": gains}


func apply_offline(res) -> void:
	if res != null and res.gains != null:
		for k in res.gains.keys():
			add(k, float(res.gains[k]))


# =====================================================================
# Pamięć (meta)
# =====================================================================

func meta_cost(def: Dictionary) -> int:
	return int(ceil(float(def.base) * pow(float(def.growth), mu(def.id))))


func buy_meta(id: String) -> bool:
	var def := Data.find_by_id(Data.meta_upgrades, id)
	if def.is_empty() or mu(id) >= int(def.max):
		return false
	var c := meta_cost(def)
	if int(meta.echoes) < c:
		return false
	meta.echoes = int(meta.echoes) - c
	meta.upgrades[id] = mu(id) + 1
	if run != null and not run.over:
		calc()
	Save.save()
	Bus.sfx.emit("levelup")
	return true


func toggle_auto(key: String) -> void:
	meta.auto[key] = meta.auto.get(key, true) == false


# =====================================================================
# Główna pętla
# =====================================================================

func start_run(opts: Dictionary = {}) -> void:
	run = new_run(opts)
	death = null
	Ext.ensure()
	Cond.remember_pet()
	calc()
	add_passengers(int(Cond.pax_rule("start", 40)) + 2 * mu("m_pass"))
	Cond.stagger_start()
	Cond.first_test_setup()
	var pool: Array = run.passengers
	var has_ing := false
	var has_zlom := false
	for p in pool:
		if p.job == "inzynier":
			has_ing = true
		if p.job == "zlomiarz":
			has_zlom = true
	# bez osób z walizką do pierwszego testu; bagaż (Prompt 30) idzie za nowym zawodem
	var free := pool.filter(func(q): return int(q.get("look", {}).get("suitcase", 0)) != 1)
	if not has_ing and free.size() > 0:
		free[0].job = "inzynier"
		Cond.give_luggage(free[0])
	if not has_zlom and free.size() > 1:
		free[1].job = "zlomiarz"
		Cond.give_luggage(free[1])
	refill_quests()
	calc()
	_log("Omen tej podróży: %s." % omen().name, "info")
	Save.save()


func resume() -> void:
	Ext.ensure()
	calc()
	refill_quests()


func tick(dt: float) -> void:
	var r = run
	if r == null or r.over:
		return
	var real := dt
	if Cond.scene_active():
		Cond.tick_scene(real)
		return
	dt *= Cond.time_scale()
	calc()
	Cond.tick_curse(real)
	if r.eventId != null:
		return
	if r.phase == "demon" or r.phase == "tunnel":
		return

	r.time = float(r.time) + dt
	for i in range(r.buffs.size() - 1, -1, -1):
		r.buffs[i].t = float(r.buffs[i].t) - dt
		if r.buffs[i].t <= 0.0:
			r.buffs.remove_at(i)
	if r.pet != null and float(r.pet.moodT) > 0.0:
		r.pet.moodT = float(r.pet.moodT) - dt
	production(dt)
	Ext.tick(dt)
	Cond.tick(dt, real)
	automation(dt)
	update_loot(dt)
	refill_quests()

	if int(r.lootPlan) > 0:
		r.lootGap = float(r.lootGap) - dt
		if r.lootGap <= 0.0:
			r.lootPlan = int(r.lootPlan) - 1
			r.lootGap = 1.1 if r.phase == "stop" else 1.3
			spawn_loot(current_table(), Cond.next_planned_item(int(r.station)) if r.phase == "stop" or r.phase == "black" else "")

	match String(r.phase):
		"travel":
			r.t = float(r.t) + dt
			r.timers.vermin = float(r.timers.vermin) - dt * float(S.verminMul)
			if r.timers.vermin <= 0.0:
				r.timers.vermin = 2.5 + Rng.next() * 3.0
				spawn_vermin()
			r.timers.loot = float(r.timers.loot) - dt
			if r.timers.loot <= 0.0:
				r.timers.loot = float(Rng.irange(2, 4)) / Cond.item_rate()
				spawn_loot("car")
			update_vermin(dt)
			update_needs(dt)
			maybe_event(dt)
			if r.eventId == null and r.t >= float(r.legDur):
				arrive()
		"stop":
			r.stopLeft = maxf(0.0, float(r.stopLeft) - dt)
			update_needs(dt)
			maybe_event(dt * 0.4)
			# Prompt 11: na 2. przystanku pociąg czeka, aż gracz wybierze zwierzę
			# Prompt 28: i aż skasuje bilety tych, którzy wsiedli (pociąg zamknięty)
			if r.eventId == null and r.stopLeft <= 0.0 and not Cond.pet_holds() and not Cond.train_closed():
				depart()
		"black":
			r.blackT = float(r.blackT) + dt
			if not r.blackDone and r.blackT >= 1.4:
				r.blackDone = true
				apply_black()
			if Cond.pet_holds():
				r.blackT = minf(float(r.blackT), float(r.blackDur) - 0.8)
			if r.blackT >= float(r.blackDur):
				depart()


func view():
	var r = run
	if r == null:
		return null
	var st := Data.station_at(next_station_n() if r.phase == "travel" else maxi(1, int(r.station)))
	var kind := kind_of(st)
	var blackout := 0.0
	if r.phase == "black":
		var t := float(r.blackT)
		var end := float(r.blackDur) - t
		blackout = clampf(minf(t / 0.7, end / 0.7), 0.0, 1.0)
	var travel_t := clampf(float(r.t) / float(r.legDur), 0.0, 1.0) if r.phase == "travel" else 0.0
	var mood := "idle"
	if r.pet != null:
		if float(r.pet.moodT) > 0.0:
			mood = "happy"
		elif not r.vermin.is_empty() and int(r.pet.hunt) > 0:
			mood = "hunt"
		else:
			for w in r.workers:
				if w.traitor and w.hinted:
					mood = "alert"
	var ps := []
	var here_wagon := Cond.wagon()
	var in_wagon := Cond.location() == "wagon"
	for p in r.passengers:
		if not in_wagon or int(p.get("wagon", 0)) != here_wagon:
			continue
		var e := {"id": p.id, "look": p.look, "seat": p.seat, "need": p.need != null, "changedAt": p.changedAt, "scientist": bool(p.get("scientist", false)), "exclaim": p.need != null or bool(p.get("chat", false)),
			"shiny": bool(p.get("bear", false)) and int(p.get("bearStep", 0)) < 3}
		Ext.decorate_view_passenger(e, p)
		Cond.decorate_view_pax(e, p)
		ps.append(e)
	var tension := 0.0
	if r.phase == "travel" and kind == "demon":
		tension = travel_t
	elif r.phase == "black":
		tension = 0.6
	return {
		"phase": r.phase,
		"stationKind": kind,
		"worldId": st.world,
		"stopName": String(st.get("name", "")),
		"stopNo": int(st.get("no", 0)),
		"travelT": travel_t,
		"dayT": fmod(float(r.time) / 18.0, 1.0),
		"blackout": blackout,
		"demon": 1.0 if r.phase == "demon" else 0.0,
		"tension": tension,
		"passengers": ps,
		"vermin": r.vermin,
		"loot": r.loot,
		"pet": {"kind": r.pet.kind, "mood": mood} if r.pet != null else null,
		"dim": r.train.has("lampy") and r.train.lampy.broken,
		"reduced": reduced_motion,
		"x": Ext.view_x(),
		"v2": Cond.view_v2(),
		"flow": r.get("flow", {}) if r.phase == "stop" else {},
	}


func odds() -> Array:
	var r = run
	return [
		{"name": "Trafienie krytyczne", "value": S.crit, "fmt": "pct"},
		{"name": "Demon przyjmie mięso", "value": meat_chance(), "fmt": "pct"},
		{"name": "Demon zażąda gry", "value": game_chance(), "fmt": "pct"},
		{"name": "Czujność", "value": S.vigil, "fmt": "pct"},
		{"name": "Cena mięsa za pasażera", "value": meat_price(), "fmt": "num"},
		{"name": "Psucie mięsa na czarnej stacji", "value": S.spoil, "fmt": "pct"},
		{"name": "Znikający na czarnej stacji (średnio)", "value": maxf(0.0, 2.9 + om("vanish") + (int(r.journey) - 1) * 0.8 - part_l("lampy") * 0.4), "fmt": "num1"},
		{"name": "Przychylność demona", "value": r.favor, "fmt": "num"},
	]
