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
	Data.story.memoryScenes = [{"what": "Test sen.", "when": "sen"}, {"what": "Test A.", "when": ""}, {"what": "Test B.", "when": "demon"}]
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
	Game.demon_act("remember")
	Bus.v2_event.disconnect(cb)
	t.ok(got == [1] and Cond.memory_seen().size() == 1 and not bool(d.get("drift", false)) and String(d.stage) == "greet",
		"Odklejenie: „Przypomnij sobie” pokazuje pierwsze nieobejrzane wspomnienie na tę chwilę (sen pominięty)")
	t.ok(Cond.memory_next("demon") == 2 and Cond.memory_next("sen") == 0, "Odklejenie: po kolei przez całą grę, każde raz")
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
