extends "res://scenes/games/mg_shell.gd"
## Oczko (port gameOczko).

var demon_hand: Dictionary
var me_hand: Dictionary
var my_cards := []
var hole


func _start() -> void:
	demon_hand = _hand_row("Demon")
	me_hand = _hand_row("Ty")
	table.add_child(demon_hand.wrap)
	table.add_child(me_hand.wrap)
	_deal()


func _hand_row(label: String) -> Dictionary:
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 4)
	wrap.custom_minimum_size = Vector2(460, 0)
	wrap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var head := HBoxContainer.new()
	var name_l := Label.new()
	name_l.text = label.to_upper()
	name_l.add_theme_font_override("font", ST.spaced("maszyna", 2))
	name_l.add_theme_font_size_override("font_size", 13)
	name_l.add_theme_color_override("font_color", Pal.KARTON)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	head.add_child(name_l)
	var total := ST.label("–", "dane", 30, Pal.LAMPA, HORIZONTAL_ALIGNMENT_RIGHT)
	head.add_child(total)
	wrap.add_child(head)
	var hand := HBoxContainer.new()
	hand.alignment = BoxContainer.ALIGNMENT_CENTER
	hand.add_theme_constant_override("separation", 6)
	hand.custom_minimum_size = Vector2(0, W.CARD_H + 6)
	wrap.add_child(hand)
	return {"wrap": wrap, "total": total, "hand": hand}


func _paint_totals(hole_open: bool) -> void:
	me_hand.total.text = str(M.hand_total(model.me))
	demon_hand.total.text = str(M.hand_total(model.demon)) if hole_open else str(M.card_value(model.demon[0])) + " + ?"


func _add_mine(c: Dictionary) -> void:
	var card = W.CardW.new(c)
	my_cards.append(card)
	me_hand.hand.add_child(card)


func _deal() -> void:
	say("Oczko. Ludzie wymyślili je, żeby liczyć do dwudziestu jeden i przegrywać.")
	set_status("Rozdanie.")
	_add_mine(model.me[0])
	sfx("card")
	await wait(190)
	if not alive():
		return
	demon_hand.hand.add_child(W.CardW.new(model.demon[0]))
	sfx("card")
	await wait(190)
	if not alive():
		return
	_add_mine(model.me[1])
	sfx("card")
	await wait(190)
	if not alive():
		return
	hole = W.CardW.new(model.demon[1], not perks.peek)
	if perks.peek:
		hole.peeked = true
	demon_hand.hand.add_child(hole)
	sfx("card")
	await wait(220)
	if not alive():
		return
	_paint_totals(perks.peek)
	if M.hand_total(model.me) == 21:
		set_status("Dwadzieścia jeden od razu.")
		await wait(420)
		if not alive():
			return
		_demon_turn()
		return
	_turn()


func _unseen() -> Array:
	var out: Array = model.deck.duplicate()
	if not perks.peek:
		out.append(model.demon[1])
	return out


func _turn() -> void:
	set_status("Masz %d. Dobierasz czy pasujesz?" % M.hand_total(model.me))
	var list := [{"label": "Pas", "fn": _stand}]
	if model.can_hit():
		list.push_front({"label": "Dobierz", "fn": _hit})
	if model.can_discard():
		list.append({"label": "Odrzuć ostatnią (%d)" % model.rerolls, "fn": _discard, "ghost": true})
	set_actions(list)
	set_odds("Szansa przebicia przy dobraniu: %s." % M.pct1(M.oczko_bust_odds(model.me, _unseen())))


func _remove_last() -> void:
	var c = my_cards.pop_back()
	if c:
		c.vanish()


func _discard() -> void:
	set_odds("")
	var c: Dictionary = model.discard()
	say("Wyrzucasz kartę, jakby to była decyzja. Niech ci będzie.")
	set_status("Odrzucono: " + M.card_name(c) + ".")
	_remove_last()
	_paint_totals(perks.peek)
	await wait(280)
	if not alive():
		return
	_turn()


func _hit() -> void:
	set_odds("")
	var r: Dictionary = model.hit()
	_add_mine(r.card)
	sfx("card")
	# Przy cofnięciu karty suma z modelu już jej nie zawiera, więc pokazujemy ją dopiero po animacji.
	if not r.get("undone", false):
		_paint_totals(perks.peek)
	await wait(320)
	if not alive():
		return
	if r.get("undone", false):
		say("Karta cofnęła się sama. Nie podoba mi się to.")
		set_status("Przebicie cofnięte: " + M.card_name(r.card) + " wraca do talii losu.")
		_remove_last()
		_paint_totals(perks.peek)
		await wait(280)
		if not alive():
			return
		_turn()
		return
	if r.get("bust", false):
		if model.can_discard():
			set_status("Przebicie: %d. Możesz jeszcze wyrzucić ostatnią kartę." % M.hand_total(model.me))
			set_actions([
				{"label": "Odrzuć ostatnią (%d)" % model.rerolls, "fn": _discard},
				{"label": "Przyjmij przebicie", "fn": _lost_bust, "ghost": true},
			])
			return
		_lost_bust()
		return
	if M.hand_total(model.me) == 21:
		set_status("Dwadzieścia jeden.")
		await wait(360)
		if not alive():
			return
		_demon_turn()
		return
	say(pick_line(["Jeszcze jedna?", "Odwaga czy rachunek? U was to wygląda tak samo.", "Karty ciężkie, prawda?"]))
	_turn()


func _lost_bust() -> void:
	say("Za dużo. Zawsze chcecie za dużo.")
	end(false, "Przebicie: %d." % M.hand_total(model.me))


func _stand() -> void:
	say("Pas. Moja kolej.")
	_demon_turn()


func _demon_turn() -> void:
	set_odds("")
	set_actions([])
	hole.reveal()
	hole.peeked = false
	sfx("card")
	_paint_totals(true)
	set_status("Demon odkrywa kartę.")
	await wait(520)
	if not alive():
		return
	while true:
		var c = model.demon_draw()
		if c == null:
			break
		demon_hand.hand.add_child(W.CardW.new(c))
		sfx("card")
		_paint_totals(true)
		set_status("Demon dobiera.")
		await wait(520)
		if not alive():
			return
	var a := M.hand_total(model.me)
	var b := M.hand_total(model.demon)
	var win: bool = model.win()
	if b > 21:
		say("Przebiłem. To się zdarza nawet mnie. Rzadziej niż myślisz.")
	elif a == b:
		say("Remis należy do mnie. Takie są zasady, a zasady są moje.")
	else:
		say("Masz więcej. Zapamiętam to." if win else "Mam więcej. Zawsze miałem więcej.")
	end(win, "Ty %d, demon %d%s." % [a, b, " (przebicie)" if b > 21 else ""])
