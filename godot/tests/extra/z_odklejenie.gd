extends RefCounted
## Odklejenie (autorka, 25 grudnia): przy stole demona „Skup się” albo „Przypomnij sobie”; wspomnienia bez słów.


func run(t) -> void:
	var keep = Data.story.get("memoryScenes", [])
	var rule: Dictionary = Data.v2.drift
	var keep_chance = rule.get("chance")
	rule.chance = 1.0
	# bez wspomnień odklejenia nie ma
	Data.story.memoryScenes = []
	_start()
	Game.enter_demon()
	t.ok(not bool(Game.run.demon.get("drift", false)), "Odklejenie: bez opisanych wspomnień nie ma odklejenia")
	# wspomnienia zastępcze: jedno na sen (nie przy stole), dwa na każdą chwilę
	Data.story.memoryScenes = [{"what": "Test sen.", "when": "sen"}, {"what": "Test A.", "when": "", "thought": "Myśl."}, {"what": "Test B.", "when": "demon"}]
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	Game.start_run({"pet": "dog"})
	t.ok(Cond.life0() and not Cond.drift_roll({}), "Odklejenie: w życiu 0 (samouczek) go nie ma")
	_start()
	Game.enter_demon()
	var d: Dictionary = Game.run.demon
	t.ok(bool(d.get("drift", false)), "Odklejenie: przy powitaniu demona, gdy czeka wspomnienie")
	Game.demon_act("focus")
	t.ok(not bool(d.get("drift", false)) and String(d.stage) == "greet" and Cond.memory_seen().is_empty(),
		"Odklejenie: „Skup się” wraca do rozmowy, wspomnienie czeka")
	Game.run.phase = "travel"
	Game.enter_demon()
	t.ok(not bool(Game.run.demon.get("drift", false)), "Odklejenie: raz na życie")
	Game.run.v2.driftN = 0
	Game.enter_demon()
	d = Game.run.demon
	var got := []
	var cb := func(kind, info):
		if kind == "memory_scene":
			got.append(int(info.get("idx", -1)))
	Bus.v2_event.connect(cb)
	var before: int = Game.run.passengers.size()
	var special: Array = Game.run.passengers.filter(func(p): return Cond.pax_special(p)).map(func(p): return int(p.id))
	Game.demon_act("remember")
	Bus.v2_event.disconnect(cb)
	var lost: int = before - Game.run.passengers.size()
	t.ok(String(d.stage) == "gone" and String(d.thought) == "Myśl." and lost >= 2 and lost == mini(int(d.need), lost),
		"Odklejenie: po wspomnieniu jest już po wszystkim, ludzi ubyło (%d z %d)" % [lost, before])
	var ids: Array = Game.run.passengers.map(func(p): return int(p.id))
	t.ok(special.all(func(i): return ids.has(i)), "Odklejenie: osoby z fabuły zostają")
	t.ok(Game.run.phase == "demon", "Odklejenie: konduktor jeszcze siedzi przy pustym stole")
	Game.demon_act("continue")
	t.ok(Game.run.demon == null and Game.run.phase != "demon" and not Game.run.over, "Odklejenie: wraca do wagonu, pociąg rusza")
	t.ok(got == [1] and Cond.memory_seen().size() == 1 and not bool(d.get("drift", false)),
		"Odklejenie: „Przypomnij sobie” pokazuje pierwsze nieobejrzane wspomnienie na tę chwilę (sen pominięty)")
	t.ok(Cond.memory_next("demon") == 2 and Cond.memory_next("sen") == 0, "Odklejenie: po kolei przez całą grę, każde raz")
	# mało ludzi: odklejenia nie ma (nie może zabić)
	Game.run.v2.driftN = 0
	var all_p: Array = Game.run.passengers
	Game.run.passengers = all_p.slice(0, 4)
	Game.enter_demon()
	t.ok(not bool(Game.run.demon.get("drift", false)), "Odklejenie: gdy w wagonie zostało kilka osób, go nie ma")
	Game.run.passengers = all_p
	# w grze czeka jedno wspomnienie przy stole: szachy
	t.ok(keep.size() == 1 and String(keep[0].id) == "szachy" and String(keep[0].thought).begins_with("Ciekawe, czy będę"), "Odklejenie: w grze jest wspomnienie o szachach")
	# „Usiądź” (i boty) w trakcie odklejenia: rozmowa idzie dalej
	Game.run.v2.driftN = 0
	Game.enter_demon()
	Game.demon_act("continue")
	t.ok(not bool(Game.run.demon.get("drift", false)) and String(Game.run.demon.stage) != "greet", "Odklejenie: „Usiądź” kończy odklejenie i rozmowa idzie dalej")
	Data.story.memoryScenes = keep
	rule.chance = keep_chance


func _start() -> void:
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	Game.meta.loops = 1
	Game.start_run({"pet": "dog"})
	Game.run.turn = false
	Game.run.phase = "travel"
