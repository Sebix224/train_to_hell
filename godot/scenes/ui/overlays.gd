extends RefCounted
## Nakładki: nowa pętla, pokój po przebudzeniu, wydarzenia, tunel, śmierć, zakończenie, bocznica, potwierdzenia.
## Ekran tytułowy zastąpiło lobby (scenes/ui/lobby.gd).

const K = preload("res://scenes/ui/theme_kit.gd")
const V = preload("res://scenes/ui/v2_kit.gd")
const WakeScript = preload("res://scenes/ui/lobby_wake.gd")

var ui
var intro_i := 0
var pick_pet := ""
var pick_name := ""
var _name_edit: LineEdit
var pick_challenge := ""
var ending_page := 0


func _init(main) -> void:
	ui = main


# ---------------------------------------------------------------- arkusze

## Zwraca [panel, vbox]. Jasny karton albo ciemny arkusz.
func _sheet(dark: bool = false, width: float = 640.0) -> Array:
	var p: PanelContainer
	if dark:
		p = K.panel(Pal.CZERN, 26, 22, 1, Pal.KARTON_2)
	else:
		p = K.panel(Pal.PAPIER, 26, 22, 1, Pal.SCIANA_3)
	var vw: float = ui.get_viewport_rect().size.x
	p.custom_minimum_size = Vector2(minf(width, vw - 32.0), 0)
	var v := K.vbox(10)
	p.add_child(v)
	K.close_x(p)
	return [p, v]


func _h2(text: String, dark: bool) -> Label:
	var l := K.title(text, 34, Pal.KARTON if dark else Pal.INK)
	return l


func _p(text: String, dark: bool, size: int = 15) -> Label:
	var l := K.lbl(text, size, Pal.KARTON if dark else Pal.INK, "maszyna", true)
	l.add_theme_constant_override("line_spacing", 4)
	return l


func _btns(v: VBoxContainer) -> HBoxContainer:
	var h := K.hbox(8)
	h.alignment = BoxContainer.ALIGNMENT_END
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 6)
	v.add_child(spacer)
	v.add_child(h)
	return h


func _choice(text: String, sub: String, dark: bool, cb: Callable, enabled: bool = true) -> Button:
	var b := K.btn(text + ("\n" + sub if sub != "" else ""), "choice_dark" if dark else "choice", cb)
	b.disabled = not enabled
	return b


# ---------------------------------------------------------------- tytuł

## Stare wejście do ekranu tytułowego: teraz lobby.
func show_title() -> void:
	ui.show_lobby()


# ---------------------------------------------------------------- pokój po przebudzeniu

## Odpowiedź autorki: skrytka za obrazem (przetrwa śmierć) i duża skrzynia w pokoju.
func show_storage(kind: String) -> void:
	var stash := kind == "stash"
	var s := _sheet(true, 640)
	var v: VBoxContainer = s[1]
	v.add_child(_h2("Za obrazem" if stash else "Skrzynia", true))
	# autorka: od 7. życia za obrazem leży stare zdjęcie konduktora ze strzelbą
	if stash and Cond.stash_look():
		var ph = load("res://scenes/ui/old_photo.gd").new()
		ph.name = "OldPhoto"
		v.add_child(ph)
	var inside: Dictionary = Cond.stash() if stash else Cond.chest()
	var have := K.vbox(4)
	for id in inside.keys():
		var n: int = int(inside[id]) if stash else int(inside[id].n)
		var row := K.hbox(8)
		row.add_child(K.icon(String(id), 18))
		var l := K.lbl("%s ×%d" % [Cond.item_name(String(id)), n], 14, Pal.KARTON, "maszyna")
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var iid := String(id)
		row.add_child(K.btn("Weź", "lamp_dark", func():
			if stash:
				Cond.stash_take(iid)
			else:
				Cond.chest_take(iid)
			show_storage(kind)))
		have.add_child(row)
	if inside.is_empty():
		have.add_child(K.lbl("Pusto.", 13, Pal.KARTON_3, "maszyna"))
	v.add_child(have)
	v.add_child(K.sep_line())
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 220)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var mine := K.vbox(4)
	mine.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(mine)
	for e in Cond.storable():
		var row := K.hbox(8)
		row.add_child(K.icon(String(e.id), 18))
		var l := K.lbl("%s ×%d" % [Cond.item_name(String(e.id)), int(e.n)], 14, Pal.KARTON_3, "maszyna")
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var eid := String(e.id)
		var en := int(e.n)
		row.add_child(K.btn("Odłóż", "lamp_dark", func():
			if stash:
				Cond.stash_put(eid, en)
			else:
				Cond.chest_put(eid, en)
			show_storage(kind)))
		mine.add_child(row)
	v.add_child(sc)
	_btns(v).add_child(K.btn("Zamknij", "lamp_dark", func(): ui.hide_overlay()))
	ui.show_overlay(s[0])


## Autorka (18 grudnia): chłodnia w toalecie; ciała psują się po dniu.
func show_cold() -> void:
	var s := _sheet(true, 520)
	var v: VBoxContainer = s[1]
	v.add_child(_h2("Chłodnia", true))
	var b: Array = Cond.bodies()
	for e in b:
		v.add_child(K.lbl(String(e.get("name", "")), 14, Pal.KARTON, "maszyna"))
	if b.is_empty():
		v.add_child(K.lbl("Pusto.", 13, Pal.KARTON_3, "maszyna"))
	_btns(v).add_child(K.btn("Zamknij", "lamp_dark", func(): ui.hide_overlay()))
	ui.show_overlay(s[0])


# ---------------------------------------------------------------- intro i nowa pętla

func show_intro() -> void:
	var pages: Array = Data.story.intro.pages
	var s := _sheet(true)
	s[1].add_child(_p(pages[intro_i], true))
	var last := intro_i >= pages.size() - 1
	_btns(s[1]).add_child(K.btn("Rozejrzyj się" if last else "Dalej", "lamp_dark", func(): _intro_next()))
	ui.show_overlay(s[0])


func _intro_next() -> void:
	var pages: Array = Data.story.intro.pages
	if intro_i < pages.size() - 1:
		intro_i += 1
		show_intro()
	else:
		Game.meta["seenIntro"] = true
		show_loop_sheet()


func show_loop_sheet() -> void:
	var m: Dictionary = Game.meta
	var loops := int(m.get("loops", 0))
	var s := _sheet(false, 680)
	var v: VBoxContainer = s[1]
	v.add_child(_h2("Kolejna pętla" if loops > 0 else "Pierwsza podróż", false))
	var wake := "Budzisz się w swoim pokoju. Za oknem znowu inny świat."
	if loops > 0 and Data.story.has("loopWake") and not Data.story.loopWake.is_empty():
		wake = str(Rng.pick(Data.story.loopWake))
	v.add_child(_p(wake, false))
	var flags: Dictionary = {}
	if pick_challenge != "":
		flags = Data.find_by_id(Data.challenges, pick_challenge).get("flags", {})
	# Prompt 11: zwierzę gracz znajduje na 2. przystanku, więc w arkuszu pętli się go nie wybiera
	if flags.get("noPet", false):
		v.add_child(K.ink("To wyzwanie każe zwierzakowi zostać w pokoju. W tej pętli radzisz sobie sam.", 13))
	if loops >= 1:
		v.add_child(K.title("Wyzwanie (opcjonalne)", 21, Pal.INK))
		var col := GridContainer.new()
		col.columns = 2
		col.add_theme_constant_override("h_separation", 8)
		col.add_theme_constant_override("v_separation", 8)
		for c in Data.challenges:
			var cid: String = c.id
			var done: bool = m.challengesDone.get(cid, false)
			var sub := "%s Cel: stacja %d. Nagroda: %s, %d pkt." % [c.desc, int(c.goal), c.perkText, int(c.echoes)]
			var b2 := _choice(c.name + ("  [ukończone]" if done else ""), sub, false, func():
				pick_challenge = "" if pick_challenge == cid else cid
				show_loop_sheet())
			if pick_challenge == cid:
				b2.theme_type_variation = "ChoiceOn"
			b2.add_theme_font_size_override("font_size", 12)
			col.add_child(b2)
		v.add_child(col)
	_btns(v).add_child(K.btn("Rusz", "lamp_big", func():
		var ch := pick_challenge
		pick_challenge = ""
		pick_pet = ""
		pick_name = ""
		ui.start_run("", ch, "")))
	ui.show_overlay(_scroll_wrap(s[0]))


## Długie arkusze dostają przewijanie, gdy nie mieszczą się w oknie.
func _scroll_wrap(node: Control) -> Control:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var vh: float = ui.get_viewport_rect().size.y
	sc.custom_minimum_size = Vector2(node.custom_minimum_size.x + 12, minf(vh - 40.0, 680.0))
	var inner := CenterContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner.add_child(node)
	sc.add_child(inner)
	return sc


# ---------------------------------------------------------------- wydarzenia

func show_event(ev: Dictionary) -> void:
	var s := _sheet(false)
	var v: VBoxContainer = s[1]
	v.add_child(_h2(ev.title, false))
	v.add_child(_p(ev.text, false))
	var col := K.vbox(8)
	for i in ev.choices.size():
		var c: Dictionary = ev.choices[i]
		var idx: int = i
		var sub := []
		if c.has("cost") and c.cost != null:
			sub.append("Koszt: " + Game.reward_text(c.cost).replace("+", ""))
		if c.has("needsJob") and c.needsJob != null:
			sub.append("Wymaga: " + Data.jobs[c.needsJob].name)
		col.add_child(_choice(c.label, "\n".join(sub), false, func(): _event_choice(idx), Game.can_choose(c)))
	v.add_child(col)
	ui.show_overlay(s[0])


func _event_choice(i: int) -> void:
	var out = Game.event_choice(i)
	if out != null:
		if String(out.get("text", "")) == "":
			ui.hide_overlay()
		else:
			show_outcome(out.text)


func show_outcome(text: String) -> void:
	var s := _sheet(false)
	s[1].add_child(_p(text, false))
	_btns(s[1]).add_child(K.btn("Dalej", "lamp", func(): ui.hide_overlay()))
	ui.show_overlay(s[0])


# ---------------------------------------------------------------- tunel

func show_tunnel() -> void:
	var r = Game.run
	if r == null or r.get("tunnel") == null:
		return
	var s := _sheet(true)
	var v: VBoxContainer = s[1]
	v.add_child(_h2("Tunel", true))
	v.add_child(_p(str(r.tunnel.line), true))
	v.add_child(_p("Podróż %d dobiegła końca. Pociąg nie. Weź jedną rzecz, zanim światy znów się zejdą." % int(r.journey), true))
	var col := K.vbox(8)
	for id in r.tunnel.choices:
		var b: Dictionary = Data.find_by_id(Data.boons, id)
		var bid: String = id
		col.add_child(_choice(b.name, b.desc, true, func():
			ui.hide_overlay()
			Game.choose_boon(bid)))
	v.add_child(col)
	ui.show_overlay(s[0])


# ---------------------------------------------------------------- śmierć

func show_death() -> void:
	var d = Game.death
	if d == null:
		return
	# Prompt 20: prostokąt z drzewkiem ulepszeń, fioletowo-czarne tło i złote napisy
	var gold := V.gold()
	var p := K.panel(Pal.SUKNO_2, 26, 22, 1, Color(gold, 0.6))
	var vw: float = ui.get_viewport_rect().size.x
	p.custom_minimum_size = Vector2(minf(760.0, vw - 32.0), 0)
	var v := K.vbox(10)
	p.add_child(v)
	var top := K.hbox(8)
	var tl := K.title("Punkty zdobyte", 26, gold)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tl)
	top.add_child(K.lbl("+" + Pal.fmt(d.gain), 30, gold, "dane"))
	v.add_child(top)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var vh: float = ui.get_viewport_rect().size.y
	sc.custom_minimum_size = Vector2(0, clampf(vh - 220.0, 220.0, 520.0))
	var list := K.vbox(6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if ui.panels.has_method("tree_view"):
		var tree = ui.panels.tree_view(Pal.SUKNO_2, func(): show_death())
		if tree is Control:
			tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			list.add_child(tree)
	else:
		for row in ui.panels.memory_rows(Pal.CZERN, func(): show_death()):
			list.add_child(row)
	var mm := MarginContainer.new()
	mm.add_theme_constant_override("margin_right", 10)
	mm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mm.add_child(list)
	sc.add_child(mm)
	v.add_child(sc)
	# „wróć do lobby” w lewym dolnym rogu, „graj dalej” w prawym
	var row := K.hbox(8)
	var lobby_b := K.btn("Wróć do lobby", "dark", func(): ui.show_lobby())
	lobby_b.name = "DeathLobby"
	lobby_b.add_theme_color_override("font_color", gold)
	row.add_child(lobby_b)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	var play_b := K.btn("Graj dalej", "lamp_big", func(): ui.start_intro_or_loop())
	play_b.name = "DeathPlay"
	row.add_child(play_b)
	v.add_child(row)
	ui.show_overlay(p)


# ---------------------------------------------------------------- zakończenie

func show_ending() -> void:
	var E: Dictionary = Data.story.ending
	var all: Array = []
	for p in E.pages:
		all.append(p)
	for i in E.teaser.size():
		all.append({"title": "", "text": E.teaser[i]})
	ending_page = clampi(ending_page, 0, all.size() - 1)
	var page: Dictionary = all[ending_page]
	var s := _sheet(true)
	if str(page.get("title", "")) != "":
		s[1].add_child(_h2(page.title, true))
	var pl := _p(page.text, true)
	if bool(page.get("me", false)):
		pl.add_theme_color_override("font_color", Pal.GRACZ)
	s[1].add_child(pl)
	var last := ending_page >= all.size() - 1
	_btns(s[1]).add_child(K.btn("Dalej", "lamp_dark", func():
		if last:
			show_meadow()
		else:
			ending_page += 1
			show_ending()))
	ui.show_overlay(s[0])


## Odpowiedź autorki: ostatnia animacja (łąka, fioletowe zwierzęta, pociąg) i „Ciąg dalszy nastąpi”; potem menu.
func show_meadow() -> void:
	var m = load("res://scenes/ui/ending_meadow.gd").new()
	m.custom_minimum_size = ui.get_viewport_rect().size
	m.finished.connect(func():
		ui.hide_overlay()
		ui.hide_demon()
		Game.demon_act("continue")
		ui.exit_to_lobby())
	ui.show_overlay(m)


# ---------------------------------------------------------------- bocznica i potwierdzenia

func show_offline(time: String, gains: Dictionary) -> void:
	var s := _sheet(false)
	var v: VBoxContainer = s[1]
	v.add_child(_h2("Bocznica", false))
	v.add_child(_p("Nie było cię %s." % time, false))
	var t := K.ticket(true, Pal.KARTON)
	var col := K.vbox(2)
	t.add_child(col)
	for k in gains.keys():
		col.add_child(K.spread(K.ink(Data.items[k].name, 12, false, false), K.data_lbl("+" + Pal.fmt(gains[k]))))
	v.add_child(t)
	_btns(v).add_child(K.btn("Wróć do wagonu", "lamp", func(): ui.hide_overlay()))
	ui.show_overlay(s[0])


func show_confirm(title: String, text: String, no_label: String, no_cb: Callable, yes_label: String, yes_cb: Callable) -> void:
	var s := _sheet(false)
	s[1].add_child(_h2(title, false))
	s[1].add_child(_p(text, false))
	var b := _btns(s[1])
	b.add_child(K.btn(no_label, "ghost", no_cb))
	b.add_child(K.btn(yes_label, "", yes_cb))
	ui.show_overlay(s[0])


# ---------------------------------------------------------------- rozbudowa: gapowicz, zdrajcy, notatki

func show_stow(pid: int) -> void:
	var st: Dictionary = Ext.stow_story(pid)
	if st.is_empty():
		return
	var s := _sheet(false, 620)
	var v: VBoxContainer = s[1]
	v.add_child(_h2("Gapowicz", false))
	var row := K.hbox(12)
	if typeof(st.get("look")) == TYPE_DICTIONARY:
		row.add_child(K.portrait(st.look, 64))
	var col := K.vbox(2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(K.head(str(st.get("name", "")), 16))
	col.add_child(K.ink("Nie ma biletu. Mówi, dlaczego."))
	row.add_child(col)
	v.add_child(row)
	v.add_child(_p("„%s”" % str(st.get("story", "")), false, 16))
	var hunch := str(st.get("hunch", ""))
	if hunch != "":
		if hunch.findn("barmańsk") < 0:
			hunch = "Barmańskie oko: " + hunch
		v.add_child(K.lbl(hunch, 13, Pal.KREW_2, "maszyna", true))
	v.add_child(K.lbl("Kłamca zdradza się niespójnością ze światem pociągu: stacją, której nie ma na trasie, rzeczą niemożliwą w tym wagonie.", 12, Pal.INK_2, "maszyna", true))
	var b := _btns(v)
	b.add_child(K.btn("Wyrzuć", "ghost", func(): _judge(pid, false), "Demon nic za to nie chce. Trafnie: +szacunek i łup. Niesłusznie: −6 szacunku."))
	b.add_child(K.btn("Przepuść", "lamp", func(): _judge(pid, true), "Demon żąda brakującej sekundy: 10 kawałków mięsa (zgadza się w połowie przypadków), inaczej zabiera ci czas na zbieranie. Uczciwy: +szacunek i czasem się odwdzięczy. Kłamca zostaje jako zdrajca."))
	ui.show_overlay(s[0])


func _judge(pid: int, let_pass: bool) -> void:
	var res: Dictionary = Ext.judge(pid, let_pass)
	ui.refresh_panel(true)
	if res.is_empty():
		ui.hide_overlay()
		return
	var honest: bool = res.get("honest", true)
	var title := "Przepuszczasz"
	if honest:
		title = "To była prawda"
	elif not let_pass:
		title = "To było kłamstwo"
	var s := _sheet(false, 620)
	var v: VBoxContainer = s[1]
	v.add_child(_h2(title, false))
	v.add_child(_p(str(res.get("text", "")), false))
	if str(res.get("truth", "")) != "":
		v.add_child(K.lbl("Prawda: " + str(res.truth), 13, Pal.INK_2, "maszyna", true))
	_btns(v).add_child(K.btn("Dalej", "lamp", func(): ui.hide_overlay()))
	ui.show_overlay(s[0])


func show_caught() -> void:
	var list: Array = Ext.caught()
	if list.is_empty():
		ui.hide_overlay()
		return
	var c: Dictionary = list[0]
	var cid = c.get("id")
	var s := _sheet(true, 640)
	var v: VBoxContainer = s[1]
	v.add_child(_h2("Złapany zdrajca", true))
	var row := K.hbox(12)
	if typeof(c.get("look")) == TYPE_DICTIONARY and not c.look.is_empty():
		row.add_child(K.portrait(c.look, 64))
	var col := K.vbox(2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(K.lbl(str(c.get("name", "")), 16, Pal.KARTON_3, "maszyna_b"))
	col.add_child(K.lbl("Z wagonu.", 12, Pal.KARTON_2))
	row.add_child(col)
	v.add_child(row)
	v.add_child(_p("Zdrajca nie jest pasażerem. Pasażer nie zna swojego losu, a ten już kiedyś spotkał demona.", true))
	var r = Game.run
	var cap := int(Ext.prison_cap())
	var used: int = r.x.get("prison", []).size() if r != null else 0
	var cost_ok: bool = Ext.bind_cost_ok()
	var ch := K.vbox(8)
	ch.add_child(_choice("Zwiąż i zatrzymaj dla demona", "Przy daninie liczy się za pół pasażera. Koszt: 1 sznur albo 3 kable." + ("" if cost_ok else " Nie masz ani sznura, ani kabli."), true, func(): _decide(cid, "bind"), cost_ok))
	if cap > 0:
		ch.add_child(_choice("Zamknij w więzieniu", "Wolne miejsca: %d z %d. Przesłuchania odsłonią, kim są zdrajcy. Koszt: 1 sznur albo 3 kable." % [maxi(0, cap - used), cap], true, func(): _decide(cid, "prison"), used < cap and cost_ok))
	else:
		ch.add_child(_choice("Zamknij w więzieniu", "Najpierw odblokuj Więzienie w Pamięci i zbuduj je w Warsztacie.", true, func(): pass, false))
	ch.add_child(_choice("Puść wolno", "Zniknie na najbliższym przystanku. Nic nie zyskasz.", true, func(): _decide(cid, "free")))
	v.add_child(ch)
	ui.show_overlay(s[0])


func _decide(cid, what: String) -> void:
	if Ext.decide(cid, what):
		Audio.sfx("good" if what != "free" else "door")
	if Ext.caught().is_empty():
		ui.hide_overlay()
	else:
		show_caught()
	ui.refresh_panel(true)


func show_note(title: String, text: String, dark: bool = true) -> void:
	var s := _sheet(dark, 620)
	s[1].add_child(_h2(title, dark))
	s[1].add_child(_p(text, dark))
	_btns(s[1]).add_child(K.btn("Dalej", "lamp_dark" if dark else "lamp", func(): ui.hide_overlay()))
	ui.show_overlay(s[0])
