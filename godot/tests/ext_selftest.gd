extends Node
## Test logiki rozbudowy. Uruchom: Godot --headless --path . res://tests/ext_selftest.tscn

var fails := 0


func ok(cond: bool, what: String) -> void:
	if cond:
		print("  OK   ", what)
	else:
		fails += 1
		print("  FAIL ", what)


func arrive_n(n: int) -> void:
	for i in n:
		Game.run.phase = "travel"
		Game.run.t = Game.run.legDur
		Game.run.eventId = null
		Game.tick(0.01)
		if Game.run.over:
			return
		if Game.run.phase == "demon":
			Game.run.demon = null
		Game.run.phase = "travel"


func fresh() -> void:
	Game.meta = Game.new_meta()
	Game.meta.loops = 1
	Game.start_run({"pet": "cat"})
	# Testy liczą przystanki od razu w przód (bez zawrotu z 3. na 2. przystanek ze startu gry)
	Game.run.turn = false
	Game.run.phase = "travel"


func _ready() -> void:
	Save.enabled = false
	Rng.set_seed(7)

	print("Ubytek ciała i staza")
	fresh()
	var r = Game.run
	r.body.prawa_reka = "lost"
	Ext.on_body_taken("prawa_reka")
	ok(Ext.deficits().size() == 1, "ubytek utworzony z terminem")
	ok(not Ext.stabilize("body:prawa_reka"), "bez fiolki nie da się ustabilizować")
	r.x.inv.fiolka_stazy = 1.0
	ok(Ext.stabilize("body:prawa_reka"), "fiolka zatrzymuje ubytek")
	arrive_n(3)
	ok(Ext.deficits().size() == 1, "staza trwa po 3 stacjach")
	arrive_n(4)
	ok(Ext.deficits().is_empty() and r.body.prawa_reka == "lost", "po stazie bez budowy zostaje utrata")

	print("Budowa naukowa")
	fresh()
	r = Game.run
	r.body.lewa_noga = "lost"
	Ext.on_body_taken("lewa_noga")
	# odpowiedź autorki: Albumu nie ma; kto uczy budować, jest sojusznikiem
	for job in ["lekarz", "inzynier"]:
		var p := Game.make_passenger(job)
		r.passengers.append(p)
		Cond.allies().append({"pid": int(p.id), "a": "", "b": "", "look": (p.look as Dictionary).duplicate(true), "name": "", "bg": "black", "job": job, "home": "", "age": 30})
	for k in ["sprezyny", "kable", "plyty"]:
		r.items[k] = 100.0
	r.x.inv.ksiazka = 1.0
	var b := Ext.builds_for("body:lewa_noga")
	ok(not b.is_empty() and b[0].ok, "budowa dostępna z sojusznikami lekarzem i inżynierem")
	ok(Ext.start_build("body:lewa_noga", "b_leg"), "budowa rusza")
	arrive_n(1)
	ok(r.body.lewa_noga == "ok" and Ext.deficits().is_empty(), "bioniczna kończyna gotowa na następnej stacji")

	print("Serce")
	fresh()
	r = Game.run
	r.x.heart = "deficit"
	Ext._add_deficit("heart", "serce", "heart", "Serce")
	arrive_n(1)
	ok(r.over and Game.death != null and Game.death.reason == "life", "brak serca po terminie zabija")

	print("Część pociągu")
	fresh()
	r = Game.run
	r.train.chlodnia = {"level": 2, "broken": false}
	ok(Ext.give_train(), "demon zabiera część pociągu")
	ok(r.train.chlodnia.broken, "część uszkodzona od razu")
	arrive_n(1)
	ok(int(r.train.chlodnia.level) == 0, "po terminie przepada")

	print("Karty i danina")
	fresh()
	r = Game.run
	Ext.to_cards(r.passengers.slice(0, 6))
	ok(Ext.deck().size() == 6, "oddani stają się kartami")
	r.phase = "demon"
	r.demonVisits = 3
	r.demon = {"stage": "tribute", "need": 8, "hunger": 1.0, "meat": {"accepted": false, "per": 4}, "traitors": [], "line": ""}
	r.x.pt = 400
	# Prompt 13: gra w karty pojawia się w fazie 3 (ok. 15 kupionych poziomów)
	Demon.test_phase = 2
	ok(not Ext.cards_available(), "w fazie 2 nie ma jeszcze gry w karty")
	Demon.test_phase = 3
	ok(Ext.cards_available(), "gra kartami dostępna")
	Game.demon_act("cards")
	ok(r.demon.stage == "cards" and Ext.hand().size() == 5, "ręka 5 kart")
	var res := Ext.play_card(Ext.hand()[0].cid)
	ok(res.has("dmg") and res.needAfter <= res.needBefore, "zagranie zmniejsza albo utrzymuje daninę (%d → %d)" % [res.needBefore, res.needAfter])
	ok(res.small.size() == 2 and res.first in ["red", "blue"], "dwie kości wieku i kolejność")
	Game.demon_act("done")
	ok(r.demon == null or r.demon.stage in ["tribute", "story", "scene", "reward"], "powrót z gry kartami (%s)" % (str(r.demon.stage) if r.demon != null else "-"))
	Demon.test_phase = 0

	print("Zdrajcy za pół")
	fresh()
	r = Game.run
	for i in 4:
		r.passengers[i].traitor = true
	r.x.bound = [{"id": 1, "name": "A"}, {"id": 2, "name": "B"}]
	r.phase = "demon"
	r.demon = {"stage": "tribute", "need": 4, "hunger": 1.0, "meat": {"accepted": false, "per": 4}, "traitors": [], "line": ""}
	var before: int = r.passengers.size()
	var ids := []
	for i in 4:
		ids.append(r.passengers[i].id)
	Game.demon_act("pay", {"ids": ids, "meat": 0, "bound": 2})
	# Prompt 7: demon nie dobiera brakującego pasażera sam; brak (1) idzie do rozliczenia
	ok(before - r.passengers.size() == 4 and int(r.demon.get("short", 0)) == 1, "2 związanych (1) + 4 ukrytych zdrajców (2), brakującego demon nie dobiera: zabrano %d osób, brak %d" % [before - r.passengers.size(), int(r.demon.get("short", 0))])
	ok(Ext.bound_count() == 0, "związani zużyci")

	print("Zapis i wczytanie")
	fresh()
	r = Game.run
	r.x.inv.notes = 3.0
	Ext.on_body_taken("watroba")
	Save.enabled = true
	Save.save()
	Game.run = null
	ok(Save.load_game(), "wczytanie")
	Game.resume()
	ok(Ext.inv_count("notes") == 3.0 and Ext.deficits().size() == 1, "stan rozbudowy przetrwał zapis")
	Save.wipe()
	Save.enabled = false

	print("WYNIK: %s (%d błędów)" % ["OK" if fails == 0 else "BŁĘDY", fails])
	get_tree().quit()
