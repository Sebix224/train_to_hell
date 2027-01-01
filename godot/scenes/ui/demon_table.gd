extends Control
## Stół demona: wszystkie etapy spotkania (port renderDemon z ui.js).

const K = preload("res://scenes/ui/theme_kit.gd")
const DieScript = preload("res://scenes/ui/die.gd")
const XD = preload("res://scenes/ui/x_dice.gd")
const X = preload("res://scenes/ui/x_widgets.gd")
const V = preload("res://scenes/ui/v2_kit.gd")
const StopScript = preload("res://scenes/ui/demon_stop.gd")
## Etapy z dużą planszą (wybór ludzi, karty, gry): plansza na środku, przystanek przyciemniony za nią.
const WIDE := ["tribute", "card_pick", "cards", "shortage", "game", "final_game"]

var ui
var tribute_sel := {}
var tribute_meat := 0
var _tribute_key := ""
var _last_stage := ""
var _drift_tw: Tween = null
var _drift_on := false
## Odklejenie (autorka, 25 grudnia): wspomnienie → myśl konduktora → demon wstaje i znika → powrót do wagonu.
## 0: trwa wspomnienie albo myśl, 1: demon znika, 2: krzesło jest puste i można wracać.
var mem_on := false
var _gone := 0
var _gone_tw: Tween = null
var tribute_bound := 0
## Prompt 7: filtry listy daniny (wiek, frakcja, fach, oznaczenia z notesu, przydatni)
var tribute_filter := {"age": -1, "faction": "", "job": "", "liar": false, "traitor": false, "useful": 0}
var _card_res: Dictionary = {}
var _card_fresh := false
var _card_say := ""
## Pasek życia demona przy 35%: najpierw spada, a po chwili sam się napełnia ({before, low, t0}).
var _hp_anim := {}
const HP_ANIM_S := 4.0
var _busy_until := 0
## Bez dziennika (pierwsze spotkanie) gracz nic nie wie o pasażerach: na kartach są pytajniki.
var _blind := false

var _margin: MarginContainer
var _stop: Control
var _card: PanelContainer
var _wide := true
var _sc: ScrollContainer
var _meta: Label
var _hp_box: VBoxContainer
var _body: VBoxContainer
var _actions: HBoxContainer
## Prompt 9: kto mówi, pojawia się w dolnej części ekranu (imię i tekst), nigdy na całym ekranie.
var _bar: PanelContainer
var _bar_who: Label
var _bar_text: Label
var _bar_save: Button
var _saved_key := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Prompt 13: rozmowy i sceny dzieją się na tle piątego przystanku (bez fioletowego pola)
	_stop = StopScript.new()
	add_child(_stop)

	var sc := ScrollContainer.new()
	sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	_sc = sc
	_margin = MarginContainer.new()
	_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_margin.add_theme_constant_override("margin_top", 16)
	_margin.add_theme_constant_override("margin_bottom", 20)
	sc.add_child(_margin)
	# plansza z treścią: półprzezroczysta, żeby przystanek było widać
	_card = K.panel(Color(0.02, 0.01, 0.04, 0.78), 18, 14, 1, Pal.FIOLET_2)
	_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_margin.add_child(_card)
	var wrap := K.vbox(14)
	_card.add_child(wrap)

	var head := K.hbox(16)
	var hv := K.vbox(4)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_meta = K.lbl("", 12, Pal.LAMPA)
	hv.add_child(_meta)
	_hp_box = K.vbox(3)
	hv.add_child(_hp_box)
	head.add_child(hv)
	wrap.add_child(head)
	_body = K.vbox(12)
	wrap.add_child(_body)
	_actions = K.hbox(8)
	_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	wrap.add_child(_actions)
	_build_bar()
	resized.connect(_fit)
	_fit()


func _build_bar() -> void:
	_bar = K.panel(Color(0.03, 0.02, 0.05, 0.92), 18, 10, 1, Pal.FIOLET_2)
	_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_bar.offset_top = -112
	_bar.offset_bottom = -10
	_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	var v := K.vbox(4)
	_bar.add_child(v)
	var top := K.hbox(10)
	_bar_who = K.lbl("", 14, Pal.LAMPA, "maszyna_b")
	_bar_who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_bar_who)
	_bar_save = K.btn("Zapisz w notatniku", "ghost_light", Callable())
	_bar_save.visible = false
	top.add_child(_bar_save)
	v.add_child(top)
	_bar_text = K.lbl("", 18, Pal.KARTON_3, "maszyna", true)
	v.add_child(_bar_text)
	_bar.visible = false
	add_child(_bar)


func _fit() -> void:
	var side := maxf(16.0, (size.x - 840.0) * 0.5)
	if _wide:
		_margin.add_theme_constant_override("margin_left", int(side))
		_margin.add_theme_constant_override("margin_right", int(side))
	else:
		# rozmowa i rzut: plansza z prawej, demon przy stole i portal zostają odsłonięte
		_margin.add_theme_constant_override("margin_left", int(size.x * 0.63))
		_margin.add_theme_constant_override("margin_right", int(maxf(16.0, size.x * 0.025)))
	if _bar != null:
		_bar.offset_left = side
		_bar.offset_right = -side


## Dolny pasek: who = imię mówiącego ("" = narracja, kursywą i szarzej). save = rodzaj wpisu do notatnika.
func _show_bar(who: String, text: String, save: String = "") -> void:
	_bar.visible = text != ""
	# treść stołu kończy się nad paskiem, żeby nic nie chowało się pod nim
	_sc.offset_bottom = -(absf(_bar.offset_top) + 8.0) if text != "" else 0.0
	_bar_who.text = who
	_bar_who.visible = who != ""
	# odpowiedź autorki: słowa gracza mają kolor używany tylko dla gracza
	var player := who != "" and who == Demon.player_name()
	_bar_who.add_theme_color_override("font_color", Pal.GRACZ if player else Pal.LAMPA)
	_bar_text.text = text if who == "" else "„%s”" % text
	_bar_text.add_theme_color_override("font_color", Pal.GRACZ if player else (Pal.KARTON_3 if who != "" else Pal.KARTON_2))
	var key := "%s|%s" % [save, text]
	_bar_save.visible = save != "" and Cond.journal_unlocked() and _saved_key != key
	for c in _bar_save.pressed.get_connections():
		_bar_save.pressed.disconnect(c.callable)
	if _bar_save.visible:
		_bar_save.pressed.connect(func():
			if Demon.save_note(text, save):
				_saved_key = key
				_bar_save.visible = false
				Audio.sfx("card"))


## Minigry opisują przebieg gry w dolnym pasku (narracja, bez imienia).
func set_say(text: String) -> void:
	_show_bar("", text)


## Życie demona: widoczne dopiero, gdy pojawiła się gra w karty.
func _render_hp() -> void:
	for c in _hp_box.get_children():
		_hp_box.remove_child(c)
		c.queue_free()
	if not Demon.hp_visible():
		return
	var hp := Demon.hp()
	var mx := Demon.hp_max()
	var lab: Label = K.lbl("", 13, Pal.KARTON_2, "dane")
	_hp_box.add_child(lab)
	var m := K.meter(0.0, Pal.FIOLET)
	var put := func(x: float) -> void:
		lab.text = "%s: %d / %d" % [Demon.hp_text("label", "Życie demona"), int(round(x)), int(mx)]
		m.frac = clampf(x / maxf(1.0, mx), 0.0, 1.0)
		m.queue_redraw()
	put.call(hp)
	m.custom_minimum_size = Vector2(220, 8)
	m.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_hp_box.add_child(m)
	if _hp_anim.is_empty():
		return
	var el := (Time.get_ticks_msec() - int(_hp_anim.t0)) / 1000.0
	if el >= HP_ANIM_S or Game.reduced_motion or not m.is_inside_tree():
		_hp_anim = {}
		return
	var a := _hp_anim
	put.call(_hp_at(el, a, hp))
	m.create_tween().tween_method(func(x: float) -> void: put.call(_hp_at(x, a, hp)), el, HP_ANIM_S, HP_ANIM_S - el)


## Po kościach pasek spada do tego, co zostało po karcie, stoi chwilę i napełnia się, bo demon zjada ludzi.
func _hp_at(s: float, a: Dictionary, to: float) -> float:
	if s < 0.9:
		return float(a.before)
	if s < 1.3:
		return lerpf(float(a.before), float(a.low), (s - 0.9) / 0.4)
	if s < 2.2:
		return float(a.low)
	return lerpf(float(a.low), to, smoothstep(2.2, HP_ANIM_S, s))


func clear() -> void:
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	for c in _actions.get_children():
		_actions.remove_child(c)
		c.queue_free()


func on_changed(d: Dictionary) -> void:
	var r = Game.run
	if d.get("stage") == "tribute":
		var key := "%d|%d" % [int(r.station), int(r.demonVisits)]
		if key != _tribute_key:
			_tribute_key = key
			tribute_sel = {}
			tribute_meat = 0
			tribute_bound = 0
	if d.get("stage") == "cards" and _last_stage != "cards":
		_card_res = {}
		_card_say = ""
	if visible and r != null and not r.over and r.get("demon") != null:
		render()


## Prompt 7: demon nigdy nie wybiera za gracza. Lista: najpierw zaznaczeni w notesie, przydatni (z gwiazdką) na końcu.
func _sorted_passengers() -> Array:
	var list: Array = Game.run.passengers.duplicate()
	list.sort_custom(func(a, b): return _pax_order(a) < _pax_order(b))
	return list


func _pax_order(p: Dictionary) -> int:
	var m: Dictionary = p.get("marks", {})
	var k := int(p.get("no", 0))
	if bool(m.get("traitor", false)) or bool(m.get("liar", false)):
		k -= 100000
	if Cond.useful(p):
		k += 100000
	return k


func _filtered(list: Array) -> Array:
	var f := tribute_filter
	var out := []
	for p in list:
		var m: Dictionary = p.get("marks", {})
		if int(f.age) >= 0 and Cond.age_group(p) != int(f.age):
			continue
		if String(f.faction) != "" and Cond.pax_faction(p) != String(f.faction):
			continue
		if String(f.job) != "" and String(p.job) != String(f.job):
			continue
		if bool(f.liar) and not bool(m.get("liar", false)):
			continue
		if bool(f.traitor) and not bool(m.get("traitor", false)):
			continue
		if int(f.useful) == 1 and not Cond.useful(p):
			continue
		if int(f.useful) == 2 and Cond.useful(p):
			continue
		out.append(p)
	return out


## Przycisk filtra, który po kliknięciu przechodzi do następnej wartości.
func _cycle_btn(label: String, values: Array, names: Array, key: String) -> Button:
	var cur = tribute_filter[key]
	var i := maxi(0, values.find(cur))
	var b := K.btn("%s: %s" % [label, String(names[i])], "lamp_dark" if i > 0 else "ghost_light", func():
		tribute_filter[key] = values[(i + 1) % values.size()]
		render())
	b.tooltip_text = "Kliknij, żeby zmienić"
	return b


func _toggle_btn(label: String, key: String, tip: String) -> Button:
	var on: bool = bool(tribute_filter[key])
	var b := K.btn(label, "lamp_dark" if on else "ghost_light", func():
		tribute_filter[key] = not bool(tribute_filter[key])
		render(), tip)
	return b


func _filters(list: Array) -> Control:
	var fl := K.flow(6, 6)
	fl.add_child(_cycle_btn("Wiek", [-1, 0, 1, 2], ["wszyscy", "młodzi", "w średnim wieku", "starzy"], "age"))
	var facs := [""]
	var fnames := ["wszystkie"]
	var jobs := [""]
	var jnames := ["wszystkie"]
	# Frakcje liczą się dopiero w kartach (faza 3) i tylko te, które gracz poznał w rozmowach
	var show_fac := Demon.game_phase() >= 3
	for p in list:
		var fid := Cond.pax_faction(p) if show_fac and Cond.faction_known(p) else ""
		if fid != "" and not facs.has(fid):
			facs.append(fid)
			fnames.append(Cond.faction_name(fid))
		if not jobs.has(String(p.job)):
			jobs.append(String(p.job))
			jnames.append(Cond.job_name(String(p.job), true))
	if not facs.has(tribute_filter.faction):
		tribute_filter.faction = ""
	if not jobs.has(tribute_filter.job):
		tribute_filter.job = ""
	if facs.size() > 1:
		fl.add_child(_cycle_btn("Frakcja", facs, fnames, "faction"))
	fl.add_child(_cycle_btn("Fach", jobs, jnames, "job"))
	fl.add_child(_toggle_btn("Kłamcy", "liar", "Tylko zaznaczeni w notesie jako kłamcy"))
	fl.add_child(_toggle_btn("Zdrajcy", "traitor", "Tylko zaznaczeni w notesie jako zdrajcy"))
	fl.add_child(_cycle_btn("Przydatni", [0, 1, 2], ["wszyscy", "tylko oni", "bez nich"], "useful"))
	return fl


func _box(children: Array) -> PanelContainer:
	var p := K.panel(Color(0, 0, 0, 0.3), 14, 10)
	var v := K.vbox(6)
	p.add_child(v)
	for c in children:
		v.add_child(c)
	return p


func _text(t: String, size: int = 15, color: Color = Pal.KARTON_3, center: bool = false) -> Label:
	var l := K.lbl(t, size, color, "maszyna", true)
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _inline(t: String, size: int = 15) -> Label:
	var l := K.lbl(t, size, Pal.KARTON_3)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


func _total(t: String) -> Label:
	var l := K.lbl(t, 42, Pal.LAMPA, "dane")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _act(label: String, kind: String, cb: Callable) -> void:
	_actions.add_child(K.btn(label, kind, cb))


func _da(action: String, p: Dictionary = {}) -> Callable:
	return func(): Game.demon_act(action, p)


## Druga linijka karty osoby przy daninie: fach, wiek, frakcja.
func _pax_sub(p: Dictionary) -> String:
	var fac := Cond.faction_name(Cond.pax_faction(p)) if Demon.game_phase() >= 3 and Cond.faction_known(p) else ""
	return "%d l.%s" % [int(p.age), (" · " + fac) if fac != "" else ""]


## Na karcie mieści się tylko numer; pełne „Pasażerka nr 12” jest w podpowiedzi.
func _pax_short(p: Dictionary) -> String:
	return "nr %d" % int(p.no) if int(p.get("no", 0)) > 0 else String(p.name)


func _person(look: Dictionary, nm: String, job: String, on: bool, cb: Callable, p: Dictionary = {}) -> Button:
	var b := K.btn("", "person_on" if on else "person", cb)
	b.custom_minimum_size = Vector2(96, 104)
	var v := K.vbox(1)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 4
	v.offset_right = -4
	v.offset_top = 4
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var img := K.tex(Sprites.portrait(look, 64), 56)
	img.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(img)
	var n := K.lbl(nm, 10, Pal.INK)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.clip_text = true
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(n)
	var j := K.lbl(job, 10, Pal.INK, "maszyna_b")
	j.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	j.clip_text = true
	v.add_child(j)
	b.add_child(v)
	b.tooltip_text = "%s · %s" % [nm, job]
	if not p.is_empty():
		b.custom_minimum_size = Vector2(96, 120)
		var sub := K.lbl("?" if _blind else _pax_sub(p), 9, Pal.INK_2)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.clip_text = true
		sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(sub)
		b.tooltip_text = String(p.name) if _blind else "%s · %s · %s" % [String(p.name), job, _pax_sub(p)]
		# gwiazdka: przydatny (np. inżynier), żeby gracz wiedział, kogo oddaje; oznaczenia z notesu
		if not _blind and Cond.useful(p):
			var star := K.tex(Sprites.star_tex(), 14)
			star.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
			star.offset_left = 3
			star.offset_top = 3
			star.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(star)
			b.tooltip_text += " · przydatny"
		var m: Dictionary = {} if _blind else p.get("marks", {})
		var mk := PackedStringArray()
		if bool(m.get("liar", false)):
			mk.append("kłamca")
		if bool(m.get("traitor", false)):
			mk.append("zdrajca")
		if not mk.is_empty():
			var ml := K.lbl(", ".join(mk), 9, Pal.KREW, "maszyna_b")
			ml.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			ml.offset_top = -13
			ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			ml.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(ml)
			b.tooltip_text += " · w notesie: " + ", ".join(mk)
	if on:
		var x := K.lbl("✕", 16, Pal.KREW, "maszyna_b")
		x.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		x.offset_left = -18
		x.offset_top = 0
		b.add_child(x)
	return b


func render() -> void:
	var r = Game.run
	if r == null or r.over or r.get("demon") == null:
		return
	var d: Dictionary = r.demon
	clear()
	var mood := "calm"
	var say := str(d.get("line", ""))
	var who := ""
	var save := ""
	var stage: String = d.stage

	match stage:
		"greet":
			# Scena 8: po scenie 7 demon wspomina coś ze swojej przeszłości (jedno naraz)
			if str(d.get("memory", "")) != "":
				if say != "":
					_body.add_child(_text(say, 15, Pal.KARTON_2, true))
				say = str(d.memory)
				who = Demon.speaker()
				save = "memory"
			if bool(d.get("drift", false)):
				# autorka (25 grudnia): odklejenie; wspomnienie jest animacją bez słów (memory_fx.gd)
				_act("Skup się", "lamp_big", _da("focus"))
				_act("Przypomnij sobie", "ghost_big", _da("remember"))
			else:
				_act("Usiądź", "lamp_big", _da("continue"))
				if d.get("canFinal", false):
					_act("Pokaż Ładunek", "ghost_big", _da("final"))
		"roll":
			if say == "":
				say = Game.say("roll")
			_act("Niech rzuca", "lamp_big", _da("roll"))
		"rolled":
			var dice := K.hbox(18)
			dice.alignment = BoxContainer.ALIGNMENT_CENTER
			var i := 0
			for v in d.dice:
				var die = DieScript.new()
				die.purple = true
				dice.add_child(die)
				die.roll(int(v), i * 0.08 if _last_stage != "rolled" else 0.0)
				if _last_stage == "rolled":
					die.anim = 1.0
				i += 1
			var pad := Control.new()
			pad.custom_minimum_size = Vector2(0, 8)
			_body.add_child(pad)
			_body.add_child(dice)
			_body.add_child(_total(str(int(d.need))))
			if float(d.get("hunger", 1.0)) > 1.0:
				_body.add_child(_text("Oczka: %d. Głód demona: ×%s" % [int(d.sum), str(snappedf(float(d.hunger), 0.1)).replace(".", ",")], 14, Pal.KARTON_2, true))
			_body.add_child(_text("Dziś zagrasz." if d.mode == "game" else "Tylu pasażerów chce demon.", 15, Pal.KARTON_3, true))
			_luck_notes(d)
			if int(d.need) >= 9:
				mood = "grin"
			_act("Dalej", "lamp_big", _da("continue"))
		"tribute":
			_render_tribute(r, d)
		"card_pick":
			_render_card_pick(d)
		"cards":
			mood = "grin"
			say = _render_cards(r, d)
			if not _card_res.is_empty() and int(_card_res.get("dmg", 0)) > 0 and int(_card_res.get("needAfter", 0)) < int(_card_res.get("needBefore", 0)):
				mood = "angry"
		"shortage":
			mood = "grin"
			_fed_notes(d)
			_body.add_child(_total("−%d" % int(d.short)))
			_body.add_child(_text("Brakuje ludzi. Demon przyjmie to, co masz.", 15, Pal.KARTON_3, true))
			if float(r.items.get("osobliwosci", 0)) >= 1.0:
				_act("Oddaj Osobliwość, spłaca 1 (masz %s)" % Pal.fmt(floorf(float(r.items.osobliwosci))), "ghost_big", _da("osobliwosc"))
			if Cond.cold_can_give():
				_act("Oddaj ciało z chłodni, spłaca 1 (masz %d)" % Cond.bodies().size(), "ghost_big", _da("cold"))
			if not Game.body_left().is_empty():
				_act("Oddaj część siebie, spłaca 3", "ghost_big", _da("body"))
			if Ext.can_give_train():
				_act("Oddaj część pociągu, spłaca 2", "ghost_big", _da("train"))
		"game_offer":
			mood = "grin"
			var g := _game_def(d.gameId)
			var perks: Dictionary = Game.game_perks()
			var pt := []
			if int(perks.get("rerolls", 0)) > 0:
				pt.append("Przerzuty: %d" % int(perks.rerolls))
			if perks.get("peek", false):
				pt.append("Podgląd")
			if float(perks.get("edge", 0)) > 0.0:
				pt.append("Przewaga: %d%%" % int(round(float(perks.edge) * 100.0)))
			var stake_row := K.hbox(8)
			stake_row.add_child(_inline("Stawka:"))
			var tg := K.tag(str(d.stake.label), "warn")
			stake_row.add_child(tg)
			_body.add_child(_box([K.title(str(g.get("name", "")), 21), _text(str(g.get("desc", ""))), stake_row, _text("Wygrana znosi daninę. " + " · ".join(pt), 12, Pal.KARTON_2)]))
			_act("Zagraj", "lamp_big", _da("continue"))
		"game", "final_game":
			mood = "grin"
			var g2 := _game_def(d.gameId)
			if d.get("final") != null:
				var f: Dictionary = d.final
				say = "Ostatnia gra. Runda %d. Wygrane %d, przegrane %d." % [int(f.wins) + int(f.losses) + 1, int(f.wins), int(f.losses)]
			else:
				say = str(g2.get("name", ""))
			_mount_game(d)
		"game_win":
			mood = "angry"
			_body.add_child(_text("Danina zniesiona.", 15, Pal.KARTON_3, true))
			_act("Dalej", "lamp_big", _da("continue"))
		"game_lost":
			mood = "grin"
			var row := K.hbox(8)
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_child(_inline("Tracisz:"))
			row.add_child(K.tag(str(d.stake.label), "warn"))
			_body.add_child(row)
			_act("Dalej", "lamp_big", _da("continue"))
		"rescue":
			mood = "grin"
			var res: Dictionary = d.rescue
			var it: String = res.item
			var line := K.hbox(10)
			var ic := K.icon(it, 32)
			ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(ic)
			line.add_child(_text("Tracisz: %s. Masz: %s (%s). Możesz odratować." % [res.stake.label, Data.items[it].name, Pal.fmt(floorf(float(r.items.get(it, 0))))]))
			_body.add_child(_box([line]))
			_act("Odratuj", "lamp_big", _da("use"))
			_act("Zostaw", "ghost_big", _da("decline"))
		"laugh":
			# życie 0: demon milczy (bez śmiechu)
			mood = "calm" if Cond.life0() else "grin"
			say = str(Data.story.get("firstTest", {}).get("laugh", ""))
			_act("Dalej" if Demon.scene_due("after") != "" else "Wracaj do wagonu", "lamp_big", _da("continue"))
		"scene":
			# Prompt 15: sceny bez wyborów; kto mówi, ten jest w dolnym pasku
			var pg: Array = Demon.pages(str(d.get("scene", "")))
			var i := clampi(int(d.get("scenePage", 0)), 0, maxi(0, pg.size() - 1))
			var page: Dictionary = pg[i] if not pg.is_empty() else {}
			var w := str(page.get("who", ""))
			say = str(page.get("text", ""))
			who = Demon.speaker() if w == "demon" else (Demon.player_name() if w == "player" else "")
			mood = "grin" if w == "demon" else "calm"
			if i == 0 and str(d.get("sceneAfter", "")) == "leave":
				_fed_notes(d)
			var dots := K.lbl("%d / %d" % [i + 1, maxi(1, pg.size())], 12, Pal.KARTON_2, "dane")
			dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_body.add_child(dots)
			if i < pg.size() - 1:
				_act("Dalej", "lamp_big", _da("next"))
			else:
				_act("Dalej" if str(d.get("sceneAfter", "")) == "roll" else "Wracaj do wagonu", "lamp_big", _da("continue"))
		"gone":
			mood = "away"
			say = str(d.get("thought", "")) if _gone < 2 else ""
			who = Demon.player_name()
			if _gone >= 2:
				_act("Wracaj do wagonu", "lamp_big", _da("continue"))
			elif not mem_on and _gone_tw == null:
				_gone_go()
		"farewell":
			mood = "grin"
			_fed_notes(d)
			# Śmiech demona można czasem zapisać w notatniku (trzy zapisy to temat „Śmiech”)
			if str(d.get("laughText", "")) != "":
				if say != "":
					_body.add_child(_text(say, 15, Pal.KARTON_2, true))
				say = str(d.laughText)
				who = Demon.speaker()
				save = "laugh"
			_act("Wracaj do wagonu", "lamp_big", _da("continue"))
		"final_offer":
			mood = "angry"
			_body.add_child(_box([_text("Stawką jest życie. Dwie wygrane: Ładunek wraca. Dwie przegrane kończą pętlę.")]))
			_act("Graj o Ładunek", "lamp_big", _da("accept"))
			_act("Jeszcze nie", "ghost_big", _da("decline"))
		"final_between":
			var f2: Dictionary = d.final
			say = say if say != "" else "Kolejna runda."
			_body.add_child(_total("%d : %d" % [int(f2.wins), int(f2.losses)]))
			_act("Następna runda", "lamp_big", _da("continue"))
		"victory":
			say = ""
			mood = "angry"
			_act("Odpal Ładunek", "lamp_big", func():
				ui.ov.ending_page = 0
				ui.ov.show_ending())
		_:
			pass

	# odpowiedź autorki: od połowy 9. części demon nie patrzy na grę ani na gracza, jest nieobecny
	if Cond.demon_absent():
		mood = "away"
	_stop.set_state(str(d.get("portal", "ziemia")), mood, str(d.get("outfit", "suit")))
	var wide := WIDE.has(stage)
	if wide != _wide:
		_wide = wide
		_fit()
	_meta.text = "Przystanek %d · %s" % [Data.stop_no(int(r.station)), Demon.speaker()]
	_render_hp()
	# życie 0: przy stole mówi tylko konduktor („Czy muszę to robić?”, „Dlaczego mnie wybrałeś?”)
	if who == "" and say != "" and str(d.get("lineWho", "")) == "player" and say == str(d.get("line", "")):
		who = Demon.player_name()
	_show_bar(who, say, save)
	_drift_fx(stage == "greet" and bool(d.get("drift", false)))
	if stage != "gone":
		_gone_reset()
	_last_stage = stage


func _gone_reset() -> void:
	if _gone_tw != null:
		_gone_tw.kill()
		_gone_tw = null
	_gone = 0
	_stop.gone = 0.0


## Myśl konduktora wisi chwilę, demon wstaje i znika; dopiero wtedy można wrócić do wagonu.
func _gone_go() -> void:
	_gone_tw = create_tween()
	_gone_tw.tween_interval(3.0)
	_gone_tw.tween_callback(func(): _gone = 1)
	_gone_tw.tween_method(func(k: float): _stop.gone = k, 0.0, 1.0, 0.05 if Game.reduced_motion else 1.8)
	_gone_tw.tween_interval(0.6)
	_gone_tw.tween_callback(func():
		_gone = 2
		if visible and Game.run != null and not Game.run.over and Game.run.get("demon") != null:
			render())


## Koniec wspomnienia (main.memory_fx).
func memory_done() -> void:
	mem_on = false
	if visible and Game.run != null and not Game.run.over and Game.run.get("demon") != null:
		render()


## Odklejenie: przystanek przygasa i słowa demona bledną falami, dopóki gracz nie wybierze (zaślepka do grafiki).
func _drift_fx(on: bool) -> void:
	if on == _drift_on:
		return
	_drift_on = on
	if _drift_tw != null:
		_drift_tw.kill()
		_drift_tw = null
	_drift_set(0.0)
	if not on:
		return
	if Game.reduced_motion:
		_drift_set(0.6)
		return
	_drift_tw = create_tween().set_loops()
	_drift_tw.tween_method(_drift_set, 0.0, 1.0, 1.4).set_trans(Tween.TRANS_SINE)
	_drift_tw.tween_method(_drift_set, 1.0, 0.0, 1.4).set_trans(Tween.TRANS_SINE)


func _drift_set(k: float) -> void:
	_stop.modulate = Color.WHITE.lerp(Color(0.62, 0.6, 0.7), k)
	_bar_text.modulate.a = 1.0 - 0.6 * k


## Prompt 14: gracz wybiera, który z oddanych pasażerów stanie się kartą, widząc, skąd jest i kim był.
func _render_card_pick(d: Dictionary) -> void:
	var tx: Dictionary = Data.story.get("demon", {}).get("cardPick", {})
	_body.add_child(_text(str(tx.get("title", "Kto stanie się kartą?")), 17, Pal.KARTON_3, true))
	_body.add_child(_text(str(tx.get("hint", "")), 13, Pal.KARTON_2, true))
	var list := K.vbox(6)
	for p in d.get("cardPick", []):
		list.add_child(_pick_row(p))
	_body.add_child(list)


func _pick_row(p: Dictionary) -> Button:
	var pid := int(p.get("id", -1))
	var b := K.btn("", "person", _da("pick", {"pid": pid}))
	b.custom_minimum_size = Vector2(0, 84)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.name = "Pick%d" % pid
	var h := K.hbox(12)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 8
	h.offset_right = -8
	h.offset_top = 6
	h.offset_bottom = -6
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var img := K.tex(Sprites.portrait(p.get("look", {}), 64), 64)
	img.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(img)
	var v := K.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(K.lbl("%s · %s · %d l." % [String(p.get("name", "")), Cond.job_name(String(p.get("job", "")), true), int(p.get("age", 0))], 14, Pal.INK, "maszyna_b"))
	var pl: Dictionary = Cond._place_info(String(p.get("home", "")))
	if not pl.is_empty():
		var where := K.lbl("%s, %s" % [String(pl.get("name", "")), String(pl.get("where", ""))], 12, Pal.INK_2, "maszyna", true)
		where.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(where)
	h.add_child(v)
	b.add_child(h)
	b.tooltip_text = String(p.get("name", ""))
	return b


## Po daninie: kto został kartą i kogo demon zjadł (życie widać dopiero w fazie 3).
func _fed_notes(d: Dictionary) -> void:
	var tx: Dictionary = Data.story.get("demon", {}).get("cardPick", {})
	if str(d.get("carded", "")) != "":
		_body.add_child(_text(str(tx.get("carded", "Karta: {name}.")).replace("{name}", str(d.carded)), 14, Pal.KARTON_2, true))
	var ea: Dictionary = d.get("eaten", {})
	if ea.is_empty():
		return
	var key := "eatHp" if int(ea.get("heal", 0)) > 0 else "eat"
	var t := Demon.hp_text(key, "Zjedzony: {name}.")
	_body.add_child(_text(t.replace("{name}", str(ea.get("name", ""))).replace("{n}", str(int(ea.get("heal", 0)))), 14, Pal.LAMPA, true))


func _game_def(id) -> Dictionary:
	for g in Minigames.list:
		if g.id == id:
			return g
	return {}


func _mount_game(d: Dictionary) -> void:
	var ctx := {
		"perks": Game.game_perks(),
		"stake": d.stake,
		"say": set_say,
		"sfx": func(n): Audio.sfx(n),
	}
	var node = Minigames.create(str(d.gameId), ctx)
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_child(node)
	node.finished.connect(func(win): Game.demon_act.call_deferred("result", {"win": win}), CONNECT_ONE_SHOT)


func _render_tribute(r: Dictionary, d: Dictionary) -> void:
	var accepted: bool = d.get("meat") != null and d.meat.get("accepted", false)
	var per := int(d.meat.per) if d.get("meat") != null else 1
	var max_meat := 0
	if accepted:
		max_meat = mini(int(d.need), int(floorf(float(r.items.get("mieso", 0)) / float(maxi(1, per)))))
	tribute_meat = clampi(tribute_meat, 0, max_meat)
	tribute_bound = clampi(tribute_bound, 0, Ext.bound_count())
	var need_p := maxi(0, int(d.need) - tribute_meat - int(floor(tribute_bound * 0.5)))
	while tribute_sel.size() > need_p:
		tribute_sel.erase(tribute_sel.keys()[tribute_sel.size() - 1])

	_body.add_child(_total(str(int(d.need))))
	if accepted:
		var row := K.hbox(10)
		var cheap := Prog.level("v_meat") if Prog.has_method("level") else 0
		row.add_child(_text("Dziś przyjmie mięso. Cena: %d kawałków za pasażera%s. Masz %s." % [per, (" (drzewko: −%d)" % (cheap * 10)) if cheap > 0 else "", Pal.fmt(floorf(float(r.items.get("mieso", 0))))]))
		var step := K.hbox(8)
		var minus := K.btn("−", "lamp_dark", func():
			tribute_meat = maxi(0, tribute_meat - 1)
			render())
		minus.custom_minimum_size = Vector2(34, 34)
		minus.tooltip_text = "Mniej mięsa"
		var val := K.lbl(str(tribute_meat), 26, Pal.KARTON_3, "dane")
		val.custom_minimum_size = Vector2(30, 0)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var plus := K.btn("+", "lamp_dark", func():
			tribute_meat = mini(max_meat, tribute_meat + 1)
			render())
		plus.custom_minimum_size = Vector2(34, 34)
		plus.tooltip_text = "Więcej mięsa"
		plus.disabled = tribute_meat >= max_meat
		step.add_child(minus)
		step.add_child(val)
		step.add_child(plus)
		row.add_child(step)
		_body.add_child(_box([row]))
	else:
		_body.add_child(_box([_text("Dziś demon nie chce mięsa.")]))
	if Game.known("ukochana") and not r.get("usedHalve", false):
		var hr := K.hbox(10)
		hr.add_child(_text("Raz na podróż, po imieniu, danina spada o połowę."))
		var hb := K.btn("Wypowiedz", "lamp_dark", _da("halve"))
		hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hr.add_child(hb)
		_body.add_child(_box([hr]))
	_tribute_x(r, d)
	var sel_row := K.hbox(10)
	var short := maxi(0, need_p - Game.run.passengers.size())
	# test w nowym zapisie: demon czeka, aż gracz wybierze wszystkich (nie ma rozliczenia braków)
	if bool(d.get("test", false)):
		short = 0
	sel_row.add_child(_text("Wybrani: %d z %d. Demon nie wybiera za ciebie.%s" % [tribute_sel.size(), need_p, (" Brakujących %d odbierze ci w inny sposób." % short) if short > 0 else ""], 14))
	_body.add_child(sel_row)
	_blind = not Cond.journal_unlocked()
	var all: Array = Game.run.passengers.duplicate() if _blind else _sorted_passengers()
	var test := bool(d.get("test", false))
	if _blind:
		_body.add_child(_text(str(Data.story.get("firstTest", {}).get("cards", "Wybierz, kogo oddajesz.")), 14))
	else:
		_body.add_child(_filters(all))
	var shown := all if _blind else _filtered(all)
	if shown.size() < all.size():
		_body.add_child(_text("Pokazano %d z %d osób." % [shown.size(), all.size()], 12))
	var grid := K.flow(6, 6)
	for p in shown:
		var pid := int(p.id)
		var on: bool = tribute_sel.has(pid)
		grid.add_child(_person(p.look, _pax_short(p), "?" if _blind else Cond.job_name(String(p.job), true), on, func(): _toggle(pid), p))
	_body.add_child(grid)
	# odpowiedź autorki: „Zastosuj”, gdy wybranych jest tyle, ile dały kości;
	# mniej można oddać tylko wtedy, gdy w pociągu nie ma już nikogo do wybrania
	var pay := K.btn("Zastosuj", "lamp_big", func():
		var ids := []
		for k in tribute_sel.keys():
			ids.append(int(k))
		Game.demon_act("pay", {"ids": ids, "meat": tribute_meat, "bound": tribute_bound}))
	if not _tribute_full(need_p, all):
		pay.disabled = true
		pay.tooltip_text = str(Data.story.get("firstTest", {}).get("wait", "Wybierz: {n}.")).replace("{n}", str(need_p))
	_actions.add_child(pay)


## Wybór daniny jest pełny: wybranych jest tyle, ile dały kości, albo wybrano wszystkich, którzy są.
func _tribute_full(need_p: int, all: Array) -> bool:
	return tribute_sel.size() >= mini(need_p, all.size())


func _toggle(pid: int) -> void:
	var d: Dictionary = Game.run.demon
	if tribute_sel.has(pid):
		tribute_sel.erase(pid)
	elif tribute_sel.size() < int(d.need) - tribute_meat - int(floor(tribute_bound * 0.5)):
		tribute_sel[pid] = true
	render()


# ================================================================ ROZBUDOWA: karty i związani zdrajcy

func _tribute_x(r: Dictionary, d: Dictionary) -> void:
	if Ext.cards_available():
		var cr := K.hbox(10)
		var ptv := int(r.get("x", {}).get("pt", 0))
		cr.add_child(_text("Talia: %d. Karta zmniejsza daninę (k6 × %d). Zagrania: %d." % [Ext.deck().size(), ptv, Ext.cards_left()], 14))
		var cb := K.btn("Zagraj kartami", "lamp_dark", _da("cards"))
		cb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cr.add_child(cb)
		_body.add_child(_box([cr]))
	var bc: int = Ext.bound_count()
	if bc > 0:
		var row := K.hbox(10)
		row.add_child(_text("Związani zdrajcy: %d. Każdy liczy się za pół pasażera (dwóch = jeden)." % bc, 14))
		var step := K.hbox(8)
		var minus := K.btn("−", "lamp_dark", func():
			tribute_bound = maxi(0, tribute_bound - 1)
			render())
		minus.custom_minimum_size = Vector2(34, 34)
		var val := K.lbl(str(tribute_bound), 26, Pal.KARTON_3, "dane")
		val.custom_minimum_size = Vector2(30, 0)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var plus := K.btn("+", "lamp_dark", func():
			tribute_bound = mini(bc, tribute_bound + 1)
			render())
		plus.custom_minimum_size = Vector2(34, 34)
		plus.disabled = tribute_bound >= bc
		step.add_child(minus)
		step.add_child(val)
		step.add_child(plus)
		row.add_child(step)
		_body.add_child(_box([row]))


func _cline(key: String, fallback: String) -> String:
	var l: Array = X.content().get("cards", {}).get(key, [])
	if l.is_empty():
		return fallback
	return str(l[randi() % l.size()])


func _play_card(cid) -> void:
	if Time.get_ticks_msec() < _busy_until:
		return
	var res: Dictionary = Ext.play_card(cid)
	if res.is_empty():
		return
	_card_res = res
	_card_fresh = true
	_hp_anim = {"before": float(res.get("hpBefore", 0.0)), "low": float(res.get("hpLow", 0.0)), "t0": Time.get_ticks_msec()} if bool(res.get("reform", false)) else {}
	_busy_until = Time.get_ticks_msec() + (150 if Game.reduced_motion else 1000)
	var fid := str(res.get("fate", {}).get("id", ""))
	if bool(res.get("reform", false)):
		_card_say = Demon.hp_text("reform", "Danina z tej wizyty przepada.")
	elif res.get("died", false):
		_card_say = _cline("death", "Ta karta już nie wróci do talii.")
	elif fid in ["szczescie", "wielki_los"]:
		_card_say = _cline("luck", "Dobry rzut.")
	else:
		_card_say = _cline("hit", "Karta trafia.")
	render()


## Etap gry kartami. Zwraca kwestię demona.
## Kolejność: licznik daniny, ręka (żeby była widoczna bez przewijania), kości i wynik ostatniego zagrania.
func _render_cards(r: Dictionary, d: Dictionary) -> String:
	var res := _card_res
	var need_now := int(d.need)
	var total := _total(str(need_now))
	_body.add_child(total)
	var ptv := int(r.get("x", {}).get("pt", 0))
	_body.add_child(_text("Danina do oddania · punkty trasy: %d · zostało zagrań: %d · talia: %d" % [ptv, Ext.cards_left(), Ext.deck().size()], 13, Pal.KARTON_2, true))
	# odpowiedź autorki: koło żywiołów; demon staje po stronie jednego żywiołu na tę wizytę
	var de := str(d.get("elem", ""))
	if de != "":
		_body.add_child(_text("Żywioł demona: %s" % Ext.elem_name(de), 14, Pal.LILIA, true))
	var hand: Array = Ext.hand()
	var tree_fx := _card_tree_fx(hand.size())
	if tree_fx != "":
		var tf := K.lbl(tree_fx, 12, Pal.KARTON_2, "maszyna", true)
		tf.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_body.add_child(tf)
	var can: bool = Ext.cards_left() > 0 and need_now > 0
	if hand.is_empty():
		_body.add_child(_text("W ręce nie ma już kart.", 14, Pal.KARTON_2, true))
	else:
		var fl := HFlowContainer.new()
		fl.alignment = FlowContainer.ALIGNMENT_CENTER
		fl.add_theme_constant_override("h_separation", 10)
		fl.add_theme_constant_override("v_separation", 10)
		fl.mouse_filter = Control.MOUSE_FILTER_PASS
		for c in hand:
			var cid = c.get("cid")
			var cb: Callable = (func(): _play_card(cid)) if can else Callable()
			fl.add_child(X.card_widget(c, cb, 96.0, not can))
		var hl := K.lbl("Ręka" if can else "Ręka", 12, Pal.LAMPA)
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_body.add_child(hl)
		_body.add_child(fl)
	if not res.is_empty():
		var dice := K.hbox(22)
		dice.alignment = BoxContainer.ALIGNMENT_CENTER
		var d6 = XD.make_die("d6", int(res.get("d6", 1)), "k6: %d" % int(res.get("d6", 1)))
		var fate: Dictionary = res.get("fate", {})
		var d9 = XD.make_die("d9", int(res.get("d9", 1)), str(fate.get("name", "")))
		dice.add_child(d6)
		dice.add_child(d9)
		var track = XD.make_track(res.get("small", []), str(res.get("first", "red")))
		var tv := K.vbox(2)
		var tl := K.lbl("Czerwona odejmuje, niebieska dodaje. Dalsza działa pierwsza.", 11, Pal.KARTON_2)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tv.add_child(track)
		tv.add_child(tl)
		dice.add_child(tv)
		_body.add_child(dice)
		var head := K.lbl("−%s głodu" % Pal.fmt(int(res.get("dmg", 0))), 30, Pal.LAMPA, "dane")
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var lines := K.vbox(3)
		for l in res.get("lines", []):
			lines.add_child(_text(str(l), 14))
		if bool(res.get("reform", false)):
			var en: Array = res.get("reformEaten", [])
			if not en.is_empty():
				lines.add_child(_text(Demon.hp_text("reformEat", "Z talii znika: {names}.").replace("{names}", ", ".join(PackedStringArray(en))), 14, Pal.LAMPA))
		var box := _box([head, lines])
		_body.add_child(box)
		if _card_fresh:
			_card_fresh = false
			if not Game.reduced_motion:
				d6.roll(0.0, 0.7)
				d9.roll(0.08, 0.75)
				track.roll(0.05, 0.9)
				box.modulate.a = 0.0
				total.text = str(int(res.get("needBefore", need_now)))
				var tw := box.create_tween()
				tw.tween_interval(0.85)
				tw.tween_property(box, "modulate:a", 1.0, 0.2)
				var tw2 := total.create_tween()
				tw2.tween_interval(0.95)
				tw2.tween_callback(func(): total.text = str(need_now))
				tw2.tween_property(total, "modulate", Color(1.4, 1.4, 1.0), 0.12)
				tw2.tween_property(total, "modulate", Color.WHITE, 0.3)
	_act("Wróć do daniny" if need_now > 0 else "Danina spłacona, dalej", "lamp_big", _da("done"))
	if _card_say != "":
		return _card_say
	return _cline("invite", "Wybierz kartę.")


# ================================================================ WERSJA 0.2: efekty drzewka przy stole

## Kości po rzucie: szczęśliwa ręka, podróżnik (Cond.adjust_dice zapisuje notatki w d.luck), pech.
func _luck_notes(d: Dictionary) -> void:
	var lines: Array = []
	var lk = d.get("luck")
	if typeof(lk) == TYPE_ARRAY:
		for l in lk:
			lines.append(str(l))
	if lines.is_empty():
		return
	var v := K.vbox(2)
	for l in lines:
		var t := K.lbl(str(l), 13, Pal.KARTON_2, "maszyna", true)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
	_body.add_child(v)


## Ręka i mnożniki kart z drzewka.
func _card_tree_fx(hand_n: int) -> String:
	var lu := V.cd("luck")
	var parts: Array = []
	var extra := int(lu.get("hand", Prog.level("v_cards_hand") if Prog.has_method("level") else 0))
	parts.append("Ręka: %d %s" % [hand_n, "karta" if hand_n == 1 else ("karty" if hand_n > 1 and hand_n < 5 else "kart")] + ((" (+%d z drzewka)" % extra) if extra > 0 else ""))
	var dmg := float(lu.get("cardsDmg", 0.0))
	if dmg > 0.0:
		parts.append("obrażenia kart +%s" % V.pct(dmg))
	var d9 := float(lu.get("d9", 0.0))
	if d9 > 0.0:
		parts.append("przerzut złej ściany k9: %s" % V.pct(d9))
	if extra <= 0 and dmg <= 0.0 and d9 <= 0.0:
		return ""
	return " · ".join(parts)
