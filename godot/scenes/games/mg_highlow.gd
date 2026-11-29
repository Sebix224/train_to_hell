extends "res://scenes/games/mg_shell.gd"
## Wyżej, niżej (port gameHighLow).

var streak_w
var row: HBoxContainer
var note: Label
var next_card


func _start() -> void:
	streak_w = W.StreakW.new(model.need)
	streak_w.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	table.add_child(streak_w)
	row = center_row(16)
	row.custom_minimum_size = Vector2(0, W.CARD_H + 12)
	table.add_child(row)
	note = ST.label("", "maszyna", 14, Pal.SNIEDZ, HORIZONTAL_ALIGNMENT_CENTER, true)
	note.custom_minimum_size = Vector2(0, 20)
	table.add_child(note)
	streak_w.set_value(0)
	_start_pick()


func _clear_row() -> void:
	for ch in row.get_children():
		row.remove_child(ch)
		ch.queue_free()


func _short(c: Dictionary) -> String:
	return M.rank_short(c) + M.SUITS[int(c.s)].sym


func _start_pick() -> void:
	say("Wybierz kartę, od której zaczniemy. Tyle wolności ci daję.")
	set_status("Wybierz kartę startową.")
	var first = null
	var parts := []
	for i in model.offer.size():
		var c: Dictionary = model.offer[i]
		var b = W.CardW.new(c, false, true, true)
		b.tooltip_text = "Zacznij od karty: " + M.card_name(c)
		b.pressed.connect(func():
			model.choose(i)
			sfx("card")
			_lay_turn()
		)
		row.add_child(b)
		if first == null:
			first = b
		var o := M.highlow_odds(c, model.deck)
		parts.append("%s %s" % [_short(c), M.pct(maxf(o.up, o.down))])
	if first:
		first.call_deferred("grab_focus")
	set_odds("Szansa pierwszego trafienia: " + ", ".join(parts) + ".")


func _lay_turn() -> void:
	_clear_row()
	note.text = ""
	var cur = W.CardW.new(model.current, false, false, false)
	cur.current = true
	row.add_child(cur)
	row.add_child(ST.label("→", "dane", 32, Pal.LAMPA, HORIZONTAL_ALIGNMENT_CENTER))
	next_card = W.CardW.new(null, true, true, false)
	row.add_child(next_card)
	_ask_guess()


func _ask_guess() -> void:
	set_status("Następna karta będzie wyższa czy niższa od: " + M.card_name(model.current) + "?")
	var list := [
		{"label": "Wyżej", "fn": func(): _guess("up")},
		{"label": "Niżej", "fn": func(): _guess("down")},
	]
	if model.peek_left > 0:
		list.append({"label": "Podejrzyj następną", "fn": _peek, "ghost": true})
	set_actions(list)
	# szanse liczone z kart, których gracz jeszcze nie widział
	var unseen: Array = model.deck
	if model.peek_info != null:
		var f := []
		for c in unseen:
			if M.is_figure(c) == model.peek_info.figure and M.SUITS[int(c.s)].red == model.peek_info.red:
				f.append(c)
		unseen = f
	var o := M.highlow_odds(model.current, unseen)
	set_odds("Wyżej: %s, niżej: %s, równa: %s." % [M.pct1(o.up), M.pct1(o.down), M.pct1(o.tie)])


func _peek() -> void:
	var info: Dictionary = model.use_peek()
	var text := ("Figura" if info.figure else "Nie figura") + ", kolor " + ("czerwony" if info.red else "czarny") + "."
	note.text = "Podgląd: " + text
	say("Podglądasz. Nie gniewam się. Lubię, gdy się starasz.")
	_ask_guess()


func _guess(dir: String) -> void:
	set_odds("")
	var r: Dictionary = model.guess(dir)
	sfx("card")
	next_card.set_card(r.next)
	next_card.reveal()
	note.text = ""
	await wait(560)
	if not alive():
		return
	streak_w.set_value(model.streak)
	if r.done:
		var line := "Wypadła karta: " + M.card_name(r.next) + "."
		if r.win:
			say("Trzy razy z rzędu. Talia cię lubi. Talia jest głupia.")
			end(true, line)
		else:
			say("Równa wartość. To u mnie znaczy: moje." if r.tie else "Błąd. Wystarczy jeden.")
			end(false, line)
		return
	sfx("thunk")
	if r.res == "saved":
		say("Zła odpowiedź, a ja nie mogę jej zaliczyć. Ktoś tu majstruje przy moim losie.")
	else:
		say("Jeszcze jedna i pójdziesz wolno. Na razie." if model.streak == model.need - 1 else "Trafione. Zdarza się.")
	await wait(320)
	if not alive():
		return
	_lay_turn()
