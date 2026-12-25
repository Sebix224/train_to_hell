extends RefCounted
## Pakiet G: obłąkaniec (kiedy nie wsiada; nie znika bez decyzji gracza) i kartka na 4.–5. życie.


func run(t) -> void:
	var keep_lines = Data.story.get("madman", [])
	var rule: Dictionary = Data.v2.madman
	var had_chance := rule.has("chance")
	var keep_chance = rule.get("chance")
	# zdania zastępcze i pewne wsiadanie, żeby test nie zależał od losowania ani od tego, czy autorka wpisała zdania
	Data.story.madman = ["Test jeden.", "Test dwa."]
	rule.chance = 1.0
	_no_board(t)
	_never_lost(t)
	Data.story.madman = keep_lines
	if had_chance:
		rule.chance = keep_chance
	else:
		rule.erase("chance")
	_note_45(t)


## Świeża gra w 2. życiu, po kartce „nie ma kierowcy”: obłąkaniec może wsiąść.
func _start() -> void:
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	Game.meta.loops = 1
	Game.start_run({"pet": "dog"})
	Game.run.turn = false
	Game.run.phase = "travel"
	Game.meta.v2.found["kn_kier"] = true


func _mad() -> Dictionary:
	for q in Game.run.passengers:
		if bool(q.get("madman", false)):
			return q
	return {}


func _gone() -> bool:
	return bool(Game.meta.v2.get("madmanGone", false))


func _no_board(t) -> void:
	_start()
	Cond.on_arrive("black")
	Cond.on_arrive("demon")
	t.ok(_mad().is_empty(), "Obłąkaniec: na niebezpiecznym przystanku (czarnym, u demona) nie wsiada")
	Cond.on_arrive("safe")
	t.ok(not _mad().is_empty(), "Obłąkaniec: na bezpiecznym przystanku wsiada (w teście zawsze)")
	_start()
	Game.add_passengers(int(Game.S.capacity))
	t.ok(Game.run.passengers.size() >= int(Game.S.capacity) and Cond.madman_board(true).is_empty() and _mad().is_empty(),
		"Obłąkaniec: przy pełnym wagonie nie wsiada")
	Game.run.passengers.pop_back()
	t.ok(not Cond.madman_board(true).is_empty(), "Obłąkaniec: gdy zwolni się miejsce, może wsiąść")


## Świeża gra, w której jedzie tylko obłąkaniec.
func _alone() -> Dictionary:
	_start()
	var p: Dictionary = Cond.madman_board(true)
	for q in Game.run.passengers.duplicate():
		if not bool(q.get("madman", false)):
			Game.run.passengers.erase(q)
	return p


## Znika tylko z decyzji gracza (danina); losowe zabieranie ludzi go pomija.
func _never_lost(t) -> void:
	# czarny przystanek, na którym znika tylu, ilu się da
	_start()
	t.ok(not Cond.madman_board(true).is_empty(), "Obłąkaniec: wsiada (przygotowanie testu)")
	var before := []
	for q in Game.run.passengers:
		if not bool(q.get("madman", false)) and not Cond.pax_special(q):
			before.append(int(q.id))
	Game.run.v2.plan[str(int(Game.run.station))] = {"kind": "black", "vanish": 99, "items": []}
	Game.apply_black()
	var left := 0
	for q in Game.run.passengers:
		if before.has(int(q.id)):
			left += 1
	t.ok(not before.is_empty() and left == 0, "Obłąkaniec: na czarnym przystanku w teście znikają wszyscy inni")
	t.ok(not _mad().is_empty() and not _gone(), "Obłąkaniec: losowe znikanie na czarnym przystanku go nie zabiera")
	# atak przez okno, gdy w pociągu jest tylko on
	_alone()
	for i in 25:
		Ext._attack()
	t.ok(not _mad().is_empty() and not _gone(), "Obłąkaniec: atak przez okno go nie zabiera")
	# zdarzenia, które zabierają pasażerów
	_alone()
	Game.add_passengers(6)
	Game.apply_fx([{"t": "passengers", "n": -99}])
	t.ok(not _mad().is_empty() and not _gone(), "Obłąkaniec: zdarzenie, które zabiera pasażerów, go nie zabiera")
	# zignorowana kłótnia z nim: wysiada ten drugi
	var mad := _alone()
	var other_left := not mad.is_empty()
	for i in 8:
		if not other_left or _mad().is_empty():
			other_left = false
			break
		Game.add_passengers(1)
		var other: Dictionary = Game.run.passengers[Game.run.passengers.size() - 1]
		if bool(other.get("madman", false)):
			other_left = false
			break
		Ext._ignored({"id": Game.next_uid(), "kind": "fight", "pids": [mad.id, other.id], "t": 0.0, "maxT": 20.0})
		if not Cond._passenger(other.id).is_empty():
			other_left = false
	t.ok(other_left and not _mad().is_empty() and not _gone(), "Obłąkaniec: po zignorowanej kłótni z nim wysiada ten drugi")


## Kartka na 4.–5. życie: wpis w conductorNotes z needLoops 3 (albo 4) zaraz po kn_sen; numer życia to meta.loops + 1.
func _note_45(t) -> void:
	var keep = Data.story.get("conductorNotes")
	var notes: Array = (keep as Array).duplicate() if typeof(keep) == TYPE_ARRAY else []
	var at := notes.size()
	for i in notes.size():
		if String(notes[i].get("id", "")) == "kn_sen":
			at = i + 1
	var nid := "kn_test_45"
	var note := {"id": nid, "needLoops": 3, "text": "Test."}
	notes.insert(at, note)
	Data.story.conductorNotes = notes
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	for d in notes:
		if String(d.get("id", "")) != nid:
			Game.meta.v2.found[String(d.get("id", ""))] = true
	Game.meta.loops = 2
	t.ok(Cond._next_cnote() != nid, "Kartka 4.–5. życia (needLoops 3): nie przychodzi w 3. życiu")
	Game.meta.loops = 3
	t.ok(Cond._next_cnote() == nid, "Kartka 4.–5. życia (needLoops 3): przychodzi w 4. życiu")
	note.needLoops = 4
	t.ok(Cond._next_cnote() != nid, "Kartka 4.–5. życia (needLoops 4): nie przychodzi w 4. życiu")
	Game.meta.loops = 4
	t.ok(Cond._next_cnote() == nid, "Kartka 4.–5. życia (needLoops 4): przychodzi w 5. życiu")
	Data.story.conductorNotes = keep
