extends RefCounted
## „Czujny wagon” po usunięciu znaku nad zdrajcą: rezygnacja z ataku nie oznacza zdrajcy po cichu
## (takiemu zdrajcy nie pojawiłby się potem ślad), więc ulepszenie nie daje mniej śladów niż bez niego.


func run(t) -> void:
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	Game.meta.v2.firstTestDone = true
	Game.meta.loops = 3
	Game.meta.upgrades["v_traitors"] = 10
	Game.start_run({"pet": "dog"})
	Game.run.turn = false
	Game.run.phase = "travel"
	Game.run.pet = null
	var p: Dictionary = Game.run.passengers[0]
	p.traitor = true
	p.traitorHint = false
	# poziom 10: szansa 100%, że zdrajca zrezygnuje z ataku (do traitor_attack i śladu w ogóle nie dochodzi)
	var acts := int(p.get("trActs", 0))
	for i in 20:
		Ext._traitor_act()
	t.ok(not bool(p.get("traitorHint", false)) and int(p.get("trActs", 0)) == acts,
		"Czujny wagon: zdrajca rezygnuje z ataku, ale nie jest oznaczany po cichu (ślad zostaje możliwy)")
	Game.meta.upgrades.erase("v_traitors")
