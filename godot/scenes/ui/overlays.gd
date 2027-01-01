extends RefCounted
## Nakładki: nowa pętla, pokój po przebudzeniu, wydarzenia, tunel, śmierć, zakończenie, bocznica, potwierdzenia.
## Ekran tytułowy zastąpiło lobby (scenes/ui/lobby.gd).

const K = preload("res://scenes/ui/theme_kit.gd")
const V = preload("res://scenes/ui/v2_kit.gd")
const WakeScript = preload("res://scenes/ui/lobby_wake.gd")
const TornNote = preload("res://scenes/ui/torn_note.gd")
const CurioArt := preload("res://scenes/ui/curio_art.gd")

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


## Autorka (18 grudnia): bez kartki pętli (tekstu przebudzenia i wyzwań). „Graj dalej” od razu budzi konduktora.
func show_loop_sheet() -> void:
	pick_challenge = ""
	pick_pet = ""
	pick_name = ""
	ui.start_run("", "", "")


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


## Odpowiedź autorki: ostatnia animacja (łąka, niebieskie zwierzęta, pociąg) kończy się czarnym ekranem; potem napisy końcowe.
func show_meadow() -> void:
	var m = load("res://scenes/ui/ending_meadow.gd").new()
	m.custom_minimum_size = ui.get_viewport_rect().size
	m.finished.connect(show_credits, CONNECT_DEFERRED)
	ui.show_overlay(m)


## Autorka (24 grudnia): po ostatniej animacji czarny ekran z napisami końcowymi, potem mini zwiastun drugiej gry
## (gdy go zrobi), „Ciąg dalszy nastąpi” z przyciskiem „Koniec”; dopiero potem menu.
func show_credits() -> void:
	var c = load("res://scenes/ui/end_credits.gd").new()
	c.custom_minimum_size = ui.get_viewport_rect().size
	c.blocked = func(): return ui.get("pause") != null and ui.pause.visible
	c.finished.connect(_ending_done)
	ui.show_overlay(c)


func _ending_done() -> void:
	ui.hide_overlay()
	ui.hide_demon()
	if bool(Game.meta.get("part1Done", false)):
		# koniec gry: po wybuchu nie ma już jazdy (ciąg dalszy w następnej grze); zapis zostaje ukończony
		Game.run = null
	elif Game.run != null:
		Game.demon_act("continue")
	ui.exit_to_lobby()


# ---------------------------------------------------------------- bocznica i potwierdzenia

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
	var b := _btns(v)
	b.add_child(K.btn("Wyrzuć", "ghost", func(): _judge(pid, false), "Demon nic za to nie chce."))
	b.add_child(K.btn("Przepuść", "lamp", func(): _judge(pid, true), "Demon żąda brakującej sekundy: 10 kawałków mięsa (zgadza się w połowie przypadków), inaczej zabiera ci czas na zbieranie."))
	ui.show_overlay(s[0])


func _judge(pid: int, let_pass: bool) -> void:
	var res: Dictionary = Ext.judge(pid, let_pass)
	ui.refresh_panel(true)
	if res.is_empty():
		ui.hide_overlay()
		return
	# autorka (30 grudnia): gapowicze nie kłamią, więc bez „To była prawda” i „To było kłamstwo”
	if str(res.get("text", "")) == "":
		ui.hide_overlay()
		return
	var s := _sheet(false, 620)
	var v: VBoxContainer = s[1]
	v.add_child(_h2("Przepuszczasz", false))
	v.add_child(_p(str(res.get("text", "")), false))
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
	var r = Game.run
	var cap := int(Ext.prison_cap())
	var used: int = r.x.get("prison", []).size() if r != null else 0
	var cost_ok: bool = Ext.bind_cost_ok()
	var ch := K.vbox(8)
	ch.add_child(_choice("Zwiąż i zatrzymaj dla demona", "Przy daninie liczy się za pół pasażera. Koszt: 1 sznur albo 3 kable." + ("" if cost_ok else " Nie masz ani sznura, ani kabli."), true, func(): _decide(cid, "bind"), cost_ok))
	if cap > 0:
		ch.add_child(_choice("Zamknij w więzieniu", "Wolne miejsca: %d z %d. Koszt: 1 sznur albo 3 kable." % [maxi(0, cap - used), cap], true, func(): _decide(cid, "prison"), used < cap and cost_ok))
	elif V.cb("part_visible", ["wiezienie"], true):
		# Prompt 31: bez odsyłania do Więzienia, którego jeszcze nie widać w drzewku (jego etap jeszcze nie był)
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


## Autorka (18 grudnia): ciekawostka bez tytułu. Notatka to urwana kartka; zdjęcie to stare zdjęcie
## (rysunek później), a po „Odwróć” podpis z tyłu i data w rogu (albo pusty tył).
## Zapiski w nowym pomieszczeniu (pomysł autorki): pusta kartka na bilardzie, gracz pisze, co chce. Bez podpowiedzi.
func show_wish() -> void:
	var s := _sheet(false, 420)
	var e: LineEdit = WakeScript.make_line_edit()
	e.name = "WishText"
	e.max_length = 40
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.text = str(Cond.wish().get("text", ""))
	var done := func() -> void:
		Cond.wish_write(e.text)
		ui.hide_overlay()
	e.text_submitted.connect(func(_t): done.call())
	s[1].add_child(e)
	var h := _btns(s[1])
	h.add_child(K.btn("Zamknij", "", func(): ui.hide_overlay()))
	h.add_child(K.btn("Zostaw", "lamp", done))
	ui.show_overlay(s[0])
	e.call_deferred("grab_focus")


func show_curio(info: Dictionary) -> void:
	var s := _sheet(true, 560)
	var id := str(info.get("id", ""))
	var h: HBoxContainer
	if str(info.get("form", "")) != "zdjecie":
		var n: Control = TornNote.make("curio_" + id, str(info.get("title", "")), str(info.get("text", "")))
		n.custom_minimum_size = Vector2(480, 0)
		s[1].add_child(n)
		h = _btns(s[1])
	else:
		if str(info.get("title", "")) != "":
			s[1].add_child(_h2(str(info.title), true))
		var front := _photo_side(false, "", "", info.get("face", {}) if typeof(info.get("face")) == TYPE_DICTIONARY else {}, str(info.get("art", "")))
		var back := _photo_side(true, str(info.get("text", "")), str(info.get("date", "")))
		back.visible = false
		s[1].add_child(front)
		s[1].add_child(back)
		h = _btns(s[1])
		h.add_child(K.btn("Odwróć", "ghost_light", _flip.bind(front, back)))
	h.add_child(K.btn("Dalej", "lamp_dark", func(): ui.hide_overlay()))
	ui.show_overlay(s[0])


func _flip(a: Control, b: Control) -> void:
	a.visible = not a.visible
	b.visible = not b.visible


## Strona starego zdjęcia: przód (pusty, sepia; rysunek później) albo tył z podpisem i datą w rogu.
func _photo_side(back: bool, text: String, date: String, face: Dictionary = {}, art: String = "") -> Control:
	var frame := K.panel(Color("#ece6d8"), 12, 12)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var front := not back
	var inner := K.panel(Color("#d9ccb0") if front else Color("#e4dccb"), 18, 14)
	inner.custom_minimum_size = Vector2(400, 270)
	frame.add_child(inner)
	if front and not face.is_empty():
		# autorka, 18 grudnia: dziewczyna, która wygląda dokładnie jak kobieta z pierwszego testu (stare zdjęcie, sepia)
		var tr := TextureRect.new()
		tr.texture = Sprites.portrait(face, 128)
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.custom_minimum_size = Vector2(200, 230)
		tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tr.material = _sepia_mat()
		inner.add_child(tr)
	elif front and art != "":
		var pic := TextureRect.new()
		pic.name = "CurioArt"
		pic.texture = CurioArt.tex(art)
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.custom_minimum_size = Vector2(CurioArt.W * 3, CurioArt.H * 3)
		pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		inner.add_child(pic)
	if not front:
		var v := K.vbox(8)
		inner.add_child(v)
		var t: Dictionary = TornNote.TOOLS[0]
		if text != "":
			var l: Label = TornNote.ink(text, int(t.px), String(t.font), t.c, float(t.bleed))
			l.size_flags_vertical = Control.SIZE_EXPAND_FILL
			v.add_child(l)
		else:
			var sp := Control.new()
			sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
			v.add_child(sp)
		if date != "":
			var d: Label = TornNote.ink(date, int(t.px) - 4, String(t.font), t.c, float(t.bleed))
			d.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			v.add_child(d)
	return frame


func show_note(title: String, text: String, dark: bool = true) -> void:
	var s := _sheet(dark, 620)
	s[1].add_child(_h2(title, dark))
	s[1].add_child(_p(text, dark))
	_btns(s[1]).add_child(K.btn("Dalej", "lamp_dark" if dark else "lamp", func(): ui.hide_overlay()))
	ui.show_overlay(s[0])


var _sepia: ShaderMaterial


func _sepia_mat() -> ShaderMaterial:
	if _sepia == null:
		var sh := Shader.new()
		sh.code = "shader_type canvas_item;\nvoid fragment() {\n\tvec4 c = texture(TEXTURE, UV);\n\tfloat g = dot(c.rgb, vec3(0.3, 0.59, 0.11));\n\tCOLOR = vec4(vec3(g * 1.05, g * 0.88, g * 0.66) * 0.9 + vec3(0.06, 0.04, 0.02), c.a);\n}\n"
		_sepia = ShaderMaterial.new()
		_sepia.shader = sh
	return _sepia
