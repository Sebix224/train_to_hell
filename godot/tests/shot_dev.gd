extends Node
## Szybki zrzut wagonu w trakcie pracy nad grafiką (nie test).
## Godot --path . res://tests/shot_dev.tscn -- --shot=<plik.png> [--size=1600x900] [--station=N] [--stop] [--wagon=N] [--pstate] [--loc=pokoj]

var out := "user://shot.png"
var main


func _ready() -> void:
	var size := Vector2i(1600, 900)
	var station := 3
	var stop := false
	var wagon := 0
	var pax := -1
	var wait := 2.5
	var travel := false
	var pstate := false
	var loc := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			out = a.substr(7)
		elif a.begins_with("--size="):
			var p := a.substr(7).split("x")
			size = Vector2i(int(p[0]), int(p[1]))
		elif a.begins_with("--station="):
			station = int(a.substr(10))
		elif a == "--stop":
			stop = true
		elif a.begins_with("--wagon="):
			wagon = int(a.substr(8))
		elif a.begins_with("--pax="):
			pax = int(a.substr(6))
		elif a == "--travel":
			travel = true
		elif a == "--pstate":
			pstate = true
		elif a.begins_with("--loc="):
			loc = a.substr(6)
		elif a.begins_with("--wait="):
			wait = float(a.substr(7))
	Save.enabled = false
	Settings.persist = false
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(size)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _wait(0.3)
	Game.meta = Game.new_meta()
	Game.meta.seenIntro = true
	Game.run = null
	main.hide_overlay()
	main.start_run("dog", "")
	var r = Game.run
	if pax >= 0:
		while r.passengers.size() > pax:
			r.passengers.pop_back()
		if r.passengers.size() < pax:
			Game.add_passengers(pax - r.passengers.size())
	r.station = station
	if stop:
		Game.enter_stop()
		r.phase = "stop"
		r.stopLeft = 999.0
	if travel:
		Game.depart()
	Cond.set_wagon(wagon)
	if loc != "":
		Cond.go(loc)
	if pstate:
		# stany gracza: krwawienie, strach (czarne plamy), presja (drżenie), słowa gracza
		Cond.bleed_start("Ktoś rani cię nożem. Krwawisz.")
		Cond.fear_start()
		Cond.press_start()
		main.show_speech({"kind": "player", "text": "Boli mnie głowa."})
	await _wait(wait)
	var img := get_viewport().get_texture().get_image()
	img.save_png(out)
	print("SHOT ", out, " wagony=", Cond.wagons(), " pasażerowie=", r.passengers.size())
	get_tree().quit()


func _wait(sec: float) -> void:
	var t := 0.0
	while t < sec:
		await get_tree().process_frame
		t += get_process_delta_time()
