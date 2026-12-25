extends RefCounted
## Część 10: kobieta z baru nie przepada, gdy konduktor zginie przed rozmową z nią (wsiada znowu),
## a oddana albo zabita przed rozmową już nie wraca. Osoby z fabuły nie znikają przy losowym znikaniu ludzi.


func run(t) -> void:
	_start_life(true)
	Cond.bar_talk_board()
	t.ok(not _her().is_empty() and String(Game.meta.v2.get("barTalk", "")) == "aboard", "Część 10: kobieta z baru wsiada")
	Game.remove_random_passengers(200)
	t.ok(not _her().is_empty(), "Część 10: losowe znikanie ludzi (czarny przystanek, zdarzenia) jej nie zabiera")
	# konduktor ginie przed rozmową: nowe życie, ta sama gra
	_start_life(false)
	t.ok(_her().is_empty(), "Część 10: po śmierci konduktora nowe życie zaczyna się bez niej")
	Cond.bar_talk_board()
	t.ok(not _her().is_empty(), "Część 10: gdy konduktor zginął przed rozmową, wsiada znowu")
	var n: int = Game.run.passengers.size()
	Cond.bar_talk_board()
	t.ok(Game.run.passengers.size() == n, "Część 10: tylko jedna naraz")
	# oddana (danina) albo zabita przed rozmową: już nie wraca
	var w := _her()
	Cond.people_gone(w)
	Game.run.passengers.erase(w)
	t.ok(String(Game.meta.v2.get("barTalk", "")) == "gone", "Część 10: oddana albo zabita przed rozmową jest zapamiętana")
	Cond.bar_talk_board()
	_start_life(false)
	Cond.bar_talk_board()
	t.ok(_her().is_empty(), "Część 10: oddana albo zabita przed rozmową już nie wraca")


func _start_life(fresh: bool) -> void:
	if fresh:
		Game.meta = Game.new_meta()
		Game.meta.v2 = {}
		Cond._ensure_meta()
		Game.meta.v2.life0Done = true
		Game.meta.v2.firstTestDone = true
	Game.meta.loops = int(Data.v2.get("lives", {}).get("barWoman", 10)) - 1
	Game.start_run({"pet": "dog"})
	Game.run.turn = false
	Game.run.phase = "travel"
	Game.run.time = 9999.0


func _her() -> Dictionary:
	for p in Game.run.passengers:
		if bool(p.get("barTalk", false)) and not bool(p.get("barDone", false)):
			return p
	return {}
