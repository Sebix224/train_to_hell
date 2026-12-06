extends "res://scenes/games/mg_shell.gd"
## Trzy bilety (port gameBilety).

var tickets := []


func _start() -> void:
	var row := center_row(10)
	table.add_child(row)
	for i in 3:
		var t = W.TicketW.new(i, str(rng.irange(1000, 9999)))
		t.pressed.connect(func(): _choose(i))
		row.add_child(t)
		tickets.append(t)
	if model.peeked >= 0:
		_paint(model.peeked)
		say("Jeden bilet jest pusty i już o tym wiesz. Demon czeka, co zrobisz.")
		# Odsłonięty bilet nadal można wybrać: to jedna z dróg do rachunku.
		set_odds("Wybierz odsłonięty pusty i zamień: wygrana 100%. Inny wybór: 50% bez względu na zamianę.")
	else:
		say("Trzy bilety, jeden ważny. Wybierz.")
		set_odds("Zostając przy pierwszym wyborze: 33,3%. Zamieniając: 66,7%.")
	set_status("Wybierz bilet.")
	tickets[0].call_deferred("grab_focus")


func _lock_all() -> void:
	for t in tickets:
		t.disabled = true
		t.mouse_default_cursor_shape = Control.CURSOR_ARROW


func _paint(i: int) -> void:
	tickets[i].open_as(i == model.winning)
	sfx("card")


func _choose(i: int) -> void:
	_lock_all()
	model.pick(i)
	tickets[i].set_picked(true)
	sfx("thunk")
	set_status("Demon odsłania bilet.")
	set_odds("")
	await wait(640)
	if not alive():
		return
	_paint(model.shown)
	say("Demon odkrywa pusty bilet. Możesz zostać przy swoim albo się zamienić.")
	set_status("Zostajesz przy swoim czy bierzesz drugi zakryty?")
	if model.peeked >= 0:
		if model.picked == model.peeked:
			set_odds("Zostając: 0%. Zamieniając: 100%.")
		else:
			set_odds("Zostając: 50%. Zamieniając: 50%.")
	else:
		set_odds("Zostając: 33,3%. Zamieniając: 66,7%.")
	set_actions([
		{"label": "Zamieniam", "fn": func(): _settle(true)},
		{"label": "Zostaję przy swoim", "fn": func(): _settle(false)},
	])


func _settle(swap: bool) -> void:
	set_odds("")
	var r: Dictionary = model.finish(swap)
	if swap:
		tickets[model.picked].set_picked(false)
		tickets[model.final_pick].set_picked(true)
		say("Zamieniasz bilet. Demon się śmieje.")
	else:
		say("Zostajesz przy swoim. Demon się śmieje.")
	set_status("Demon odwraca wszystkie.")
	await wait(620)
	if not alive():
		return
	for i in 3:
		if not tickets[i].opened:
			_paint(i)
	await wait(360)
	if not alive():
		return
	if r.flipped:
		say("Bilet był pusty. Teraz nie jest. Demon przestaje się śmiać.")
		tickets[model.final_pick].open_as(true)
		end(true, "Pusty bilet przepisał się w ostatniej chwili.")
		return
	if r.win:
		say("Bilet jest ważny. Demon prycha.")
	else:
		say("Pusty. Zamiana tym razem nie pomogła. Demon się śmieje." if swap else "Pusty. Demon się śmieje.")
	end(r.win, "Bilet po zamianie." if swap else "Twój pierwszy wybór.")
