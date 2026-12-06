extends "res://scenes/games/mg_shell.gd"
## Sześć kopert (port gameKoperty).

var envs := []


func _start() -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	table.add_child(grid)
	for i in 6:
		var e = W.EnvelopeW.new(i)
		e.disabled = true
		if i == model.safe:
			e.safe_mark = true
		e.pressed.connect(func(): _my_open(i))
		grid.add_child(e)
		envs.append(e)
	say("W jednej kopercie jest twoje imię. Otwieracie je na zmianę.")
	_my_turn()


func _lock_all() -> void:
	for e in envs:
		e.disabled = true


func _paint_open(i: int, result: String, who: String) -> void:
	envs[i].open_as(result == "fatal", who)
	sfx("card")


func _my_turn() -> void:
	var free: Array = model.unopened()
	for i in free:
		envs[i].disabled = false
	set_status("Twój ruch. Zostało kopert: %d." % free.size())
	var n := free.size()
	if model.safe >= 0 and free.has(model.safe) and n > 1:
		set_odds("Oznaczona jest bezpieczna. Każda z pozostałych to śmierć z szansą 1 do %d (%s)." % [n - 1, M.pct1(1.0 / (n - 1))])
	else:
		set_odds("Każda zamknięta koperta to śmierć z szansą 1 do %d (%s)." % [n, M.pct1(1.0 / maxf(1, n))])
	if model.passes > 0:
		set_actions([{"label": "Przekaż ruch demonowi (%d)" % model.passes, "fn": _pass, "ghost": true}])
	else:
		set_actions([])
	if n > 0:
		var target = envs[model.safe] if (model.safe >= 0 and free.has(model.safe)) else envs[free[0]]
		if model.passes <= 0:
			target.call_deferred("grab_focus")


func _my_open(i: int) -> void:
	_lock_all()
	set_actions([])
	set_odds("")
	var res: String = model.open(i, "me")
	await wait(120)
	if not alive():
		return
	if res == "fatal":
		_paint_open(i, "fatal", "ty")
		say("Twoje imię w twojej ręce. Demon się śmieje.")
		end(false, "Otwarto kopertę z twoim imieniem.")
		return
	_paint_open(i, "empty", "ty")
	if res == "dodged":
		say("Koperta była twoja. Już nie jest. Demon przestaje się śmiać.")
		set_status("Imię zniknęło z koperty. Przewędrowało do innej.")
		sfx("good")
	else:
		say(pick_line(["Pusta. Kolej demona.", "Pusta. Demon sięga po następną.", "Papier i powietrze."]))
	await wait(620)
	if not alive():
		return
	_demon_turn(1)


func _pass() -> void:
	_lock_all()
	set_odds("")
	model.passes -= 1
	say("Oddajesz ruch. Demon otwiera kopertę za ciebie, a potem za siebie.")
	_demon_turn(2)


func _demon_turn(count: int) -> void:
	_lock_all()
	set_actions([])
	for n in count:
		set_status("Demon wybiera kopertę.")
		var i: int = model.demon_pick()
		envs[i].set_chosen(true)
		await wait(560)
		if not alive():
			return
		envs[i].set_chosen(false)
		var res: String = model.open(i, "demon")
		if res == "fatal":
			_paint_open(i, "fatal", "demon")
			say("Twoje imię w ręce demona. Według zasad przegrał. Demon prycha.")
			end(true, "Demon otworzył kopertę z twoim imieniem.")
			return
		_paint_open(i, "empty", "demon")
		await wait(460)
		if not alive():
			return
	_my_turn()
