extends RefCounted
## Pakiet E (autorka, 25 grudnia: „Przepis sprawdź, czy jest poprawny, i sojusznik mu daje przepis.”).
## Tabletki z kofeiną jak w naszym świecie: z samej kawy i wody wychodzi napar; tabletka to suchy wyciąg z mocnego
## naparu i spoiwo ze skrobi (mąka ziemniaczana). Przepis z kartki kn_sen jest znany dopiero, gdy konduktor nauczył się laboratorium
## od sojusznika (lekarz, chemik albo biochemik, Cond.lab_ok); nauka zostaje po śmierci (meta.v2.learned).


func run(t) -> void:
	var keep_meta = Game.meta
	var keep_run = Game.run
	var keep_death = Game.death
	var keep_rng: int = Rng.r.state
	_recipe(t)
	_note_needs_ally(t)
	_other_lab_jobs(t)
	Game.meta = keep_meta
	Game.run = keep_run
	Game.death = keep_death
	Rng.r.state = keep_rng
	if Game.run != null:
		Game.calc()


## Życie o numerze loops + 1, bez samouczka, pociąg już po zawróceniu (jak t._fresh).
func _life(loops: int) -> void:
	Game.meta = Game.new_meta()
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	Game.meta.loops = loops
	Game.start_run({"pet": "dog"})
	Game.run.turn = false
	Game.run.phase = "travel"


## Ustawia dokładnie n sztuk rzeczy (zasób na półce albo ekwipunek).
func _put_n(id: String, n: float) -> void:
	if Data.items.has(id):
		Game.run.items[id] = n
		return
	var have: float = Ext.inv_count(id)
	if n > have:
		Ext._inv_add(id, n - have)
	elif n < have:
		Ext._inv_take(id, have - n)


func _rec() -> Dictionary:
	for def in Data.v2.machines.lab:
		if String(def.id) == "tabl_kof":
			return def
	return {}


func _lab_ids() -> Array:
	var out: Array = []
	for e in Cond.machine_recipes("lab"):
		out.append(String(e.def.id))
	return out


func _kof() -> Dictionary:
	for e in Cond.machine_recipes("lab"):
		if String(e.def.id) == "tabl_kof":
			return e
	return {}


## Laboratorium robi tabletki z dokładnie takich składników, jakie są w przepisie: składniki znikają, przybywają 2 tabletki.
func _make() -> bool:
	var rec := _rec()
	var inn: Dictionary = rec.get("in", {})
	var put := true
	for k in inn.keys():
		_put_n(String(k), float(inn[k]))
		put = put and Cond._have_n(String(k)) == float(inn[k])
	var v: Dictionary = Cond._v()
	var before := int(v.meds.get("tabl_kof", 0))
	var e := _kof()
	if not put or e.is_empty() or not bool(e.ok) or not Cond.machine_start("lab", "tabl_kof"):
		return false
	var used := true
	for k in inn.keys():
		used = used and Cond._have_n(String(k)) < 0.5
	Cond._tick_machines(float(rec.get("time", 25)) + 1.0)
	return used and int(v.meds.get("tabl_kof", 0)) == before + int(rec.out.tabl_kof) and Cond.machine_queue("lab").is_empty()


## Przepis jak w naszym świecie i składniki, które da się zdobyć (walizki na przystankach od początku gry).
func _recipe(t) -> void:
	var rec := _rec()
	var inn: Dictionary = rec.get("in", {})
	# autorka (18 grudnia): „prawdziwe, nie z ryżu: kofeina z kawy”
	var real: bool = inn.size() == 3 and int(inn.get("kawa", 0)) == 4 and int(inn.get("woda", 0)) == 1 and int(inn.get("maka", 0)) == 1
	t.ok(real and int((rec.get("out", {}) as Dictionary).get("tabl_kof", 0)) == 2 and bool(rec.get("przepis", false)),
		"Przepis: tabletki z kofeiną z 4 ziaren kawy, wody i mąki ziemniaczanej, bez ryżu, 2 sztuki %s" % str(inn))
	var no_ally: Array = []
	for mid in Data.v2.machines.keys():
		for def in Data.v2.machines[mid]:
			if (def as Dictionary).has("noAlly"):
				no_ally.append(String(def.id))
	t.ok(no_ally.is_empty(), "Przepis: nic w maszynach nie robi się bez sojusznika (bez noAlly) %s" % str(no_ally))
	var first: Array = (Cond.suit_rule("pool", [[]]) as Array)[0]
	var in_case := {}
	for e in first:
		in_case[String(e.get("id", ""))] = true
	t.ok(in_case.has("kawa") and in_case.has("woda") and in_case.has("maka"), "Przepis: kawa, woda i mąka ziemniaczana są w walizkach od początku gry")
	_life(1)
	var had: float = Cond._have_n("kawa")
	t.ok(Cond._suit_give({"id": "kawa", "n": [1, 1]}) != "" and Cond._have_n("kawa") == had + 1.0, "Przepis: kawa z walizki trafia do ekwipunku")


## Sama kartka kn_sen nie wystarcza: przepis daje sojusznik z laboratorium; potem konduktor robi tabletki sam,
## także w kolejnych życiach. Bez kartki przepisu nie ma nawet z sojusznikiem.
func _note_needs_ally(t) -> void:
	_life(1)
	Game.meta.v2.found["kn_sen"] = true
	t.ok(not Cond.ally_open() and not Cond.lab_open() and _lab_ids().is_empty() and not Cond.recipe_known("tabl_kof"),
		"Przepis: z kartką, przed etapem sojuszników nie ma laboratorium ani przepisu (%s)" % str(_lab_ids()))
	# etap sojuszników, sojusznik bez laboratorium: laboratorium już jest, przepisu z kartki jeszcze nie ma
	Game.meta.v2.allyOpen = true
	t._ally_with("kucharz")
	t.ok(Cond.lab_open() and not Cond.lab_ok().ok and not Cond.recipe_known("tabl_kof") and not _lab_ids().has("tabl_kof"),
		"Przepis: z kartką i sojusznikiem bez laboratorium przepisu nie ma (%s)" % str(_lab_ids()))
	# sojusznik lekarz uczy laboratorium: przepis z kartki po prostu pojawia się w laboratorium
	t._ally_with("lekarz")
	t.ok(Cond.lab_ok().ok and Cond.recipe_known("tabl_kof") and _lab_ids().has("tabl_kof") and bool(Cond.learned_jobs().get("lekarz", false)),
		"Przepis: kartka i sojusznik lekarz: przepis na tabletki jest w laboratorium (%s)" % str(_lab_ids()))
	# za mało kawy: laboratorium tabletek nie zrobi
	_put_n("kawa", 3.0)
	_put_n("woda", 1.0)
	_put_n("maka", 1.0)
	var e := _kof()
	t.ok(not e.is_empty() and not bool(e.ok) and String(e.why) == "Brakuje materiałów", "Przepis: bez 4 ziaren kawy tabletek nie ma (%s)" % str(e.get("why", "")))
	_put_n("kawa", 4.0)
	t.ok(_make(), "Przepis: z kawy, wody i mąki ziemniaczanej laboratorium robi 2 tabletki z kofeiną")
	# śmierć i nowe życie bez sojusznika: czego konduktor nauczył się od sojusznika, zostaje
	Game.die("tribute")
	Game.start_run({"pet": "dog"})
	Game.run.turn = false
	Game.run.phase = "travel"
	Cond.allies().clear()
	t.ok(int(Game.meta.loops) == 2 and Cond.allies().is_empty() and Cond.recipe_known("tabl_kof") and Cond.lab_open() and _lab_ids().has("tabl_kof"),
		"Przepis: po śmierci, w nowym życiu bez sojusznika, przepis dalej jest (%s)" % str(_lab_ids()))
	t.ok(_make(), "Przepis: w nowym życiu bez sojusznika konduktor robi tabletki sam")
	# bez kartki przepisu nie ma, nawet z sojusznikiem lekarzem
	Game.meta.v2.found.erase("kn_sen")
	t._ally_with("lekarz")
	t.ok(Cond.lab_ok().ok and not Cond.recipe_known("tabl_kof") and not _lab_ids().has("tabl_kof"),
		"Przepis: bez kartki nie ma przepisu nawet z sojusznikiem lekarzem (%s)" % str(_lab_ids()))


## Laboratorium uczy też sojusznik chemik albo biochemik (Cond.lab_ok), więc przepis z kartki daje każdy z nich.
func _other_lab_jobs(t) -> void:
	for job in ["chemik", "biochemik"]:
		_life(1)
		Game.meta.v2.found["kn_sen"] = true
		t._ally_with(job)
		t.ok(Cond.recipe_known("tabl_kof") and _lab_ids().has("tabl_kof"), "Przepis: kartka i sojusznik %s: przepis jest w laboratorium" % job)
