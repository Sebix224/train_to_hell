extends "res://scenes/games/mg_shell.gd"
## Pojedynek kości (port gameDice).

var d_demon := []
var d_me := []
var sum_demon: Label
var sum_me: Label


func _start() -> void:
	var board := VBoxContainer.new()
	board.add_theme_constant_override("separation", 14)
	board.custom_minimum_size = Vector2(380, 0)
	board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	table.add_child(board)
	var dem := _side("Demon", true)
	board.add_child(dem.row)
	d_demon = dem.dice
	sum_demon = dem.sum
	var me := _side("Ty", false)
	board.add_child(me.row)
	d_me = me.dice
	sum_me = me.sum

	say("Dwie kości dla ciebie, dwie dla mnie. Uczciwiej nie będzie.")
	set_status("Rzucacie jednocześnie.")
	_odds_fresh()
	set_actions([{"label": "Rzuć kośćmi", "fn": _throw_round}])


func _side(label: String, is_demon: bool) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var name_l := Label.new()
	name_l.text = label.to_upper()
	name_l.add_theme_font_override("font", ST.spaced("maszyna", 2))
	name_l.add_theme_font_size_override("font_size", 13)
	name_l.add_theme_color_override("font_color", Pal.KARTON)
	name_l.custom_minimum_size = Vector2(70, 0)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(name_l)
	var dice := HBoxContainer.new()
	dice.add_theme_constant_override("separation", 12)
	var a := W.DieW.new(is_demon)
	var b := W.DieW.new(is_demon)
	dice.add_child(a)
	dice.add_child(b)
	row.add_child(dice)
	var sum := ST.label("–", "dane", 42, Pal.LAMPA, HORIZONTAL_ALIGNMENT_RIGHT)
	sum.custom_minimum_size = Vector2(70, 0)
	sum.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sum.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(sum)
	return {"row": row, "dice": [a, b], "sum": sum}


func _odds_fresh() -> void:
	var o := M.dice_round_odds(perks.edge)
	var duel: float = o.win / maxf(0.0001, o.win + o.lose)
	set_odds("Ten rzut: wygrana %s, remis %s. Cały pojedynek bez przerzutów: %s." % [M.pct1(o.win), M.pct1(o.tie), M.pct1(duel)])


func _show_my_sum() -> void:
	sum_me.text = str(model.me_sum()) + ("*" if model.bonus else "")
	sum_me.tooltip_text = "Zawiera +1 z przewagi" if model.bonus else ""


func _throw_round() -> void:
	sfx("dice")
	set_status("Kości w powietrzu.")
	set_odds("")
	model.throw_all()
	sum_demon.text = "–"
	sum_me.text = "–"
	d_demon[0].roll(model.demon[0], 620)
	await d_demon[1].roll(model.demon[1], 700)
	if not alive():
		return
	sum_demon.text = str(model.demon_sum())
	sfx("thunk")
	d_me[0].roll(model.me[0], 620)
	await d_me[1].roll(model.me[1], 700)
	if not alive():
		return
	_show_my_sum()
	sfx("thunk")
	_decide()


func _reroll() -> void:
	sfx("dice")
	say("Przerzucasz. Myślisz, że kość pamięta poprzedni rzut?")
	set_odds("")
	model.reroll()
	sum_me.text = "–"
	d_me[0].roll(model.me[0], 620)
	await d_me[1].roll(model.me[1], 700)
	if not alive():
		return
	_show_my_sum()
	sfx("thunk")
	_decide()


func _describe() -> String:
	var o: String = model.outcome()
	var bonus := " (z przewagą +1)" if model.bonus else ""
	var score := str(model.me_sum()) + bonus + " kontra " + str(model.demon_sum())
	if o == "tie":
		return "Remis: " + score + "."
	return ("Prowadzisz: " if o == "win" else "Przegrywasz: ") + score + "."


func _decide() -> void:
	set_status(_describe())
	if model.rerolls > 0:
		var o: String = model.outcome()
		var ro := M.dice_reroll_odds(model.demon_sum(), perks.edge)
		set_odds("Po przerzucie: wygrana %s, remis %s." % [M.pct1(ro.win), M.pct1(ro.tie)])
		set_actions([
			{"label": "Dogrywka" if o == "tie" else "Zostaw wynik", "fn": _settle},
			{"label": "Przerzuć swoje (%d)" % model.rerolls, "fn": _reroll, "ghost": true},
		])
	else:
		_settle()


func _settle() -> void:
	set_odds("")
	var o: String = model.outcome()
	if o == "tie":
		say("Remis. Los nie umie się zdecydować, więc zapytamy go jeszcze raz.")
		set_status(_describe() + " Dogrywka.")
		_odds_fresh()
		set_actions([{"label": "Rzuć jeszcze raz", "fn": _throw_round}])
		return
	var score := str(model.me_sum()) + " kontra " + str(model.demon_sum()) + "."
	if o == "win":
		say("Kości mówią, że dziś nie jesteś mój. Kości czasem kłamią.")
	else:
		say("Wyższa suma. Prosta arytmetyka, a boli jak nóż.")
	end(o == "win", "Wynik: " + score)
