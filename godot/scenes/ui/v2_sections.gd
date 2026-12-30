extends RefCounted
## Treści wersji 0.2 (UI-GRA): dziennik, kartki, apteczka, lustro, handel, piec, laboratorium, dron.
## Każda funkcja zwraca gotowy węzeł z biletami. Używają ich zakładki (panels.gd) i nakładki V2Hud.open().
## refresh: wywoływane po akcji gracza (przebudowa panelu albo nakładki).

const K = preload("res://scenes/ui/theme_kit.gd")
const TornNote = preload("res://scenes/ui/torn_note.gd")
const V = preload("res://scenes/ui/v2_kit.gd")

const KIND := {"safe": "bezpieczny przystanek", "black": "czarny przystanek", "demon": "tu czeka demon"}
const MACHINE := {
	"piec": ["Piec", ""],
	"lab": ["Laboratorium", ""],
}


static func _do(f: Callable, refresh: Callable) -> Callable:
	return func():
		f.call()
		if refresh.is_valid():
			refresh.call()


static func _box(alt: bool = false) -> Array:
	var t := K.ticket(alt, Pal.CZERN)
	var col := K.vbox(4)
	t.add_child(col)
	return [t, col]


static func _note(text: String) -> Control:
	var t := K.ticket(true, Pal.CZERN)
	t.add_child(K.ink(text))
	return t


static func _wrap(children: Array) -> VBoxContainer:
	var v := K.vbox(8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for c in children:
		v.add_child(c)
	return v


# ---------------------------------------------------------------- dziennik

static func journal_sig() -> String:
	return "%s|%s" % [str(V.cb("journal_unlocked")), str(V.ca("journal"))]


static func journal() -> Control:
	var out: Array = []
	if not V.cb("journal_unlocked"):
		return _wrap(out)
	var list := V.ca("journal")
	for e in list:
		var frags := int(e.get("frags", 0))
		# Prompt 16: w dzienniku tylko to, co gracz już wie
		if frags <= 0:
			continue
		var b := _box()
		var col: VBoxContainer = b[1]
		var total := maxi(1, int(e.get("total", 5)))
		var nm := str(e.get("name", "")) if frags > 0 else "???"
		col.add_child(K.spread(K.head(nm), K.data_lbl("%d/%d" % [frags, total], 17)))
		col.add_child(K.meter(float(frags) / float(total), Pal.INK))
		var txt := str(e.get("text", ""))
		if txt == "":
			txt = "Nic jeszcze nie wiesz o tym miejscu." if frags == 0 else ""
		if int(e.get("locked", 0)) > 0 and frags >= total:
			txt += ("
" if txt != "" else "") + "Brak miejsca. Doszyj stronę."
		if txt != "":
			var l := K.lbl(txt, 13, Pal.INK, "maszyna", true)
			l.add_theme_constant_override("line_spacing", 3)
			col.add_child(l)
		out.append(b[0])
	# autorka (25 grudnia): nigdzie nie widać, ile jest banknotów (dawniej tu: „Banknoty: … rodzajów, razem …”)
	return _wrap(out)


# ---------------------------------------------------------------- zwierzak gracza

## Imię zwierzaka gracza (Cond.pet_name, run.pet.name); pusty napis, gdy go nie ma.
static func pet_name() -> String:
	var n := str(V.c("pet_name", [], ""))
	if n == "" and Game.run != null and typeof(Game.run.get("pet")) == TYPE_DICTIONARY:
		n = str(Game.run.pet.get("name", ""))
	if n == "":
		n = str(V.v2view().get("petName", ""))
	return n


static func pet_name_or(fallback: String) -> String:
	var n := pet_name()
	return n if n != "" else fallback


# ---------------------------------------------------------------- kartki

## Znalezione kartki poprzedniego konduktora (kartka1 w pokoju, kartka2 na 3. przystanku).
## Kartki nie leżą w kieszeni na starcie: pokazujemy tylko te, które gracz już znalazł.
static func notes_list() -> Array:
	# Cond.notes() zwraca już tylko znalezione kartki (pole `found` to tekst znalezienia, nie flaga)
	var out := []
	for nt in V.ca("notes"):
		if typeof(nt) == TYPE_DICTIONARY:
			out.append(nt)
	return out


## Karteczki spoza kartek poprzednich konduktorów (np. od naukowca), bez powtórek po id.
static func _other_found(skip: Dictionary) -> Array:
	var out := []
	for fn in V.ca("found_notes"):
		if typeof(fn) != TYPE_DICTIONARY:
			continue
		var id := str(fn.get("id", ""))
		if id != "" and skip.has(id):
			continue
		out.append({"title": str(fn.get("title", "Karteczka")), "front": str(fn.get("front", "")), "back": str(fn.get("back", ""))})
	return out


## Wszystkie kartki do sekcji: kartki poprzednich konduktorów i karteczki znalezione później (bez powtórek).
static func _all_found() -> Array:
	var out := []
	var ids := {}
	for nt in notes_list():
		ids[str(nt.get("id", ""))] = true
		out.append({"title": str(nt.get("title", "")), "front": str(nt.get("text", nt.get("front", ""))), "back": str(nt.get("back", ""))})
	out.append_array(_other_found(ids))
	return out


## Prompt 26: każda kartka to urwana kartka z notesu, nie wszystkie takie same.
static func _note_ticket(nt: Dictionary, i: int) -> Control:
	var key := "%s|%s|%d" % [str(nt.get("title", "")), str(nt.get("front", "")).left(24), i]
	return TornNote.make(key, str(nt.get("title", "")), str(nt.get("front", "")), str(nt.get("back", "")))


static func notes() -> Control:
	var out: Array = []
	# Kartki poprzednich konduktorów (Cond.notes): w pokoju, w wagonie, na przystankach i za oknem
	var kartki := []
	var ids := {}
	for nt in notes_list():
		ids[str(nt.get("id", ""))] = true
		kartki.append({"title": str(nt.get("title", "")), "front": str(nt.get("text", nt.get("front", ""))), "back": str(nt.get("back", ""))})
	var others := _other_found(ids)
	if kartki.is_empty() and others.is_empty():
		out.append(_note("Nie masz jeszcze żadnej kartki."))
	if not kartki.is_empty():
		var head := K.spread(K.lbl("Kartki poprzednich konduktorów", 15, Pal.KARTON_3, "maszyna_b"), K.lbl("Znalezione: %d" % kartki.size(), 13, Pal.KARTON_2, "dane"))
		out.append(head)
	var i := 0
	for nt in kartki:
		out.append(_note_ticket(nt, i))
		i += 1
	if not kartki.is_empty():
		var foot := K.lbl("Różne pisma, różni konduktorzy.", 12, Pal.KARTON_2, "maszyna", true)
		foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		out.append(foot)
	if not others.is_empty():
		out.append(K.lbl("Inne karteczki", 15, Pal.KARTON_3, "maszyna_b"))
		for nt in others:
			out.append(_note_ticket(nt, i))
			i += 1
	# Wspomnień konduktora nie ma w dzienniku jako tekstu (autorka, 24 grudnia: mają być animacje, gracz nie ma czytać).
	return _wrap(out)


# ---------------------------------------------------------------- apteczka

static func cabinet_sig() -> String:
	var il := V.cd("illness")
	return "%s|%d|%s|%d" % [str(il.get("id", "")), int(round(float(il.get("severity", 0)) * 20.0)), str(V.ca("meds")), int(V.cf("stamina", [], 100.0) / 10.0)]


static func _illness_story(id: String) -> Dictionary:
	var ill = V.story().get("illness")
	if typeof(ill) == TYPE_DICTIONARY and typeof(ill.get(id)) == TYPE_DICTIONARY:
		return ill[id]
	return {}


static func illness_ticket(il: Dictionary) -> Control:
	var b := _box(true)
	var col: VBoxContainer = b[1]
	if il.is_empty():
		col.add_child(K.head("Zdrowie"))
		col.add_child(K.ink("Nic ci nie dolega."))
		return b[0]
	var id := str(il.get("id", ""))
	var known: bool = bool(il.get("known", false))
	var st := _illness_story(id)
	var name := str(il.get("name", st.get("name", id))) if known else "Coś ci dolega"
	var sev := clampf(float(il.get("severity", 0.5)), 0.0, 1.0)
	col.add_child(K.spread(K.head(name), K.stamp("Choroba")))
	var m = K.meter(sev, Pal.KREW)
	m.tooltip_text = "Nasilenie: %s" % V.pct(sev)
	m.mouse_filter = Control.MOUSE_FILTER_STOP
	col.add_child(m)
	var sym: Array = il.get("symptoms", st.get("symptom", []))
	for s in sym:
		col.add_child(K.ink("· " + str(s)))
	if il.has("cyclesLeft"):
		var cl := maxi(1, int(il.cyclesLeft))
		col.add_child(K.ink("Bez leku samo przejdzie, ale za %d %s." % [cl, "cykl" if cl == 1 else ("cykle" if cl < 5 else "cykli")], 12, false, true))
	if known:
		var cures := []
		for k in ["cure", "alt"]:
			var mid := str(il.get(k, ""))
			if mid != "":
				cures.append(str(V.c("med_name", [mid], V.item_name(mid))))
		if not cures.is_empty():
			col.add_child(K.ink("Pomaga: " + ", ".join(cures) + ".", 12, true))
		var th: Array = st.get("theory", [])
		if not th.is_empty():
			col.add_child(K.lbl("„%s”" % str(th[0]), 12, Pal.INK_2, "maszyna", true))
	else:
		col.add_child(K.ink("Nie wiesz, co to jest. Pasażerowie mają teorie.", 12, true))
	return b[0]


static func cabinet(refresh: Callable) -> Control:
	var out: Array = []
	out.append(illness_ticket(V.cd("illness")))
	var meds := V.ca("meds")
	var b := _box()
	var col: VBoxContainer = b[1]
	col.add_child(K.head("Apteczka"))
	var shown := 0
	var unknown := 0
	for md in meds:
		var mid := str(md.get("id", ""))
		var known: bool = bool(md.get("known", false))
		var have := int(md.get("have", 0))
		if not known and have < 1:
			unknown += 1
			continue
		shown += 1
		var row := K.hbox(8)
		var ic := K.icon(mid, 22)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if have < 1:
			ic.modulate = Color(1, 1, 1, 0.4)
		row.add_child(ic)
		var mc := K.vbox(0)
		mc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mc.add_child(K.head(str(md.get("name", mid)), 13))
		var sub := "Masz: %d" % have
		var cures := str(md.get("cures", ""))
		var faint_med := bool(md.get("faint", false))
		if faint_med:
			sub += " · na omdlenia, sięgasz po nie sam"
		elif known and cures != "":
			var cs := _illness_story(cures)
			var cn := str(V.rules().get("illnesses", {}).get(cures, {}).get("name", cs.get("name", "")))
			if cn != "":
				sub += " · na: " + cn.to_lower()
		elif not known:
			sub += " · nie wiesz, na co to"
		if mid == "masc_kwiat" and V.cb("scratched"):
			sub += " · posmaruj zadrapanie na dłoni"
		elif known and have < 1 and mid != "masc_kwiat" and V.cb("ally_open", [], true):
			sub += " · zrobisz w laboratorium"
		mc.add_child(K.ink(sub, 11, false, false))
		row.add_child(mc)
		var bt := K.btn("Zażyj", "lamp", _do(func(): V.c("use_med", [mid], false), refresh), "Zużywa 1 sztukę.")
		bt.disabled = have < 1 or faint_med
		bt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bt)
		col.add_child(row)
	# autorka (30 grudnia): bandaż i odkażacz razem opatrują zadrapania i krwawienie; ilość zadrapań ma znaczenie
	var bn := int(Ext.inv_count("bandaz"))
	var od := int(Ext.inv_count("odkazacz"))
	var scr := int(V.cf("scratches"))
	var band := int(V.cf("band_state"))
	if scr > 0 or bn > 0 or od > 0 or band > 0:
		shown += 1
		var dr := K.hbox(8)
		for q in [["bandaz", bn], ["odkazacz", od]]:
			var di := K.icon(String(q[0]), 22)
			di.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if int(q[1]) < 1:
				di.modulate = Color(1, 1, 1, 0.4)
			dr.add_child(di)
		var dc := K.vbox(0)
		dc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dc.add_child(K.head("Bandaż i odkażacz", 13))
		dc.add_child(K.ink("Masz: %d i %d%s%s" % [bn, od, (" · zadrapania: %d" % scr) if scr > 0 else "", " · bandaż do zmiany" if band == 2 else ""], 11, false, false))
		dr.add_child(dc)
		var chg: bool = band == 2 and (od < 1 or not (scr > 0 or bool(V.cd("pstate").get("bleed", false))))
		var db := K.btn("Zmień" if chg else "Opatrz", "lamp", _do(func(): V.c("dress", [], false), refresh), "Zużywa 1 bandaż." if chg else "Zużywa po 1 sztuce.")
		db.name = "DressBtn"
		db.disabled = not V.cb("dress_ok")
		db.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dr.add_child(db)
		col.add_child(dr)
	if shown == 0:
		col.add_child(K.ink("Pusto. Leki są u handlarza albo w laboratorium." if V.cb("ally_open", [], true) else "Pusto. Leki są u handlarza."))
	if unknown > 0:
		col.add_child(K.ink("Nieznane przepisy: %d. Pasażerowie wiedzą więcej, niż mówią." % unknown, 11, false, true))
	out.append(b[0])
	return _wrap(out)


# ---------------------------------------------------------------- lustro

static func mirror() -> Control:
	var il := V.cd("illness")
	var st := _illness_story(str(il.get("id", "")))
	var stamina := V.cf("stamina", [], 100.0)
	var frame := K.panel(Pal.SCIANA_2, 18, 18, 6, Pal.TUSZ_2)
	var inner := K.panel(Color(Pal.KARTON_3, 0.08), 18, 16, 1, Color(Pal.KARTON_3, 0.25))
	frame.add_child(inner)
	var col := K.vbox(8)
	inner.add_child(col)
	var look := ""
	if il.is_empty():
		look = ""
	else:
		look = str(il.get("mirror", st.get("mirror", "")))
		if look == "":
			look = "Coś jest nie tak z twarzą w lustrze. Długo nie możesz oderwać wzroku."
	var l := K.lbl(TornNote.TextFmt.lines(look), 15, Pal.KARTON_3, "maszyna", true)
	l.add_theme_constant_override("line_spacing", 4)
	col.add_child(l)
	if not il.is_empty():
		var sym: Array = il.get("symptoms", st.get("symptom", []))
		for s in sym:
			col.add_child(K.lbl("· " + str(s), 13, Pal.KARTON_2, "maszyna", true))
		if bool(il.get("known", false)):
			col.add_child(K.lbl("To %s." % str(il.get("name", "")).to_lower(), 13, Pal.KARTON, "maszyna_b", true))
	var tired := "Wyglądasz na wypoczętego."
	if stamina < 25.0:
		tired = "Ledwo stoisz. Łóżko w pokoju albo omdlenie, coś wybierze za ciebie."
	elif stamina < 60.0:
		tired = "Cienie pod oczami. Przydałby się odpoczynek."
	col.add_child(K.lbl(tired, 12, Pal.KARTON_2, "maszyna", true))
	return frame


# ---------------------------------------------------------------- handel

static func trade_sig() -> String:
	return "%s|%s|%d" % [str(V.cb("trade_open")), str(V.ca("trade_offers")), int(V.count("pieniadze"))]


static func trade(refresh: Callable) -> Control:
	var out: Array = []
	var open := V.cb("trade_open", [], not V.ca("trade_offers").is_empty())
	var offers := V.ca("trade_offers")
	var st := int(Game.run.station) if Game.run != null else 0
	if not open:
		out.append(_note("Handlarz wsiada tylko na niektórych postojach. Teraz go nie ma."))
		return _wrap(out)
	var b := _box(true)
	var col: VBoxContainer = b[1]
	col.add_child(K.spread(K.head("Handlarz"), _money()))
	col.add_child(K.lbl("„%s”" % V.line(["trader", "greet"], st, "Wszystko ma swoją cenę. Nawet to, czego nie ma."), 12, Pal.INK, "maszyna", true))
	out.append(b[0])
	var money := V.count("pieniadze")
	for o in offers:
		var oid = o.get("oid")
		var item := str(o.get("item", ""))
		var t := K.ticket(false, Pal.CZERN)
		var row := K.hbox(10)
		t.add_child(row)
		var ic := K.icon(item, 28)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(ic)
		var mid := K.vbox(1)
		mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mid.add_child(K.head("%s ×%d" % [str(o.get("name", V.item_name(item))), int(o.get("n", 1))], 13))
		var q = o.get("quality")
		var price := float(o.get("price", 0))
		var pl := K.hbox(4)
		pl.add_child(K.icon("pieniadze", 14))
		pl.add_child(K.data_lbl(Pal.fmt(price), 16, Pal.INK if money >= price else Pal.ZLE))
		if q != null:
			pl.add_child(K.ink("  jakość: %s" % str(q), 11, false, false))
		mid.add_child(pl)
		row.add_child(mid)
		var sold: bool = bool(o.get("sold", false))
		var bt := K.btn("Sprzedane" if sold else "Kup", "lamp" if not sold else "", _do(func(): V.c("trade_buy", [oid], false), refresh))
		bt.disabled = sold or money < price
		bt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bt)
		out.append(t)
	var sell := V.ca("trade_sellable")
	if not sell.is_empty():
		var sb := _box()
		var sc: VBoxContainer = sb[1]
		sc.add_child(K.head("Sprzedaj"))
		for e in sell:
			var item2 := str(e.get("item", ""))
			var have := float(e.get("have", 0))
			var price2 := float(e.get("price", 0))
			var r2 := K.hbox(6)
			r2.add_child(K.icon(item2, 18))
			var nl := K.ink("%s (masz %s) · %s za sztukę" % [str(e.get("name", V.item_name(item2))), Pal.fmt(floorf(have)), Pal.fmt(price2)], 12, false, true)
			nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			r2.add_child(nl)
			for n in [1, 10]:
				var cnt: int = n
				var sbt := K.btn("×%d" % cnt, "ghost", _do(func(): V.c("trade_sell", [item2, cnt], false), refresh), "Sprzedaj %d za %s" % [cnt, Pal.fmt(floorf(price2 * cnt))])
				sbt.disabled = have < float(cnt)
				sbt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				r2.add_child(sbt)
			sc.add_child(r2)
		out.append(sb[0])
	if offers.is_empty():
		out.append(_note("Handlarz rozkłada ręce. Dziś nic nie ma."))
	return _wrap(out)


static func _money() -> Control:
	var h := K.hbox(3)
	h.add_child(K.icon("pieniadze", 16))
	h.add_child(K.data_lbl(Pal.fmt(floorf(V.count("pieniadze"))), 19))
	h.tooltip_text = "Pieniądze"
	h.mouse_filter = Control.MOUSE_FILTER_STOP
	return h


# ---------------------------------------------------------------- piec i laboratorium

## Sygnatura bez postępu (postęp odświeża machine_update, bez przebudowy).
static func machine_sig(machine: String) -> String:
	var qs := ""
	for e in V.ca("machine_queue", [machine]):
		qs += "%s," % str(e.get("rid", ""))
	var rs := ""
	for r in V.ca("machine_recipes", [machine]):
		rs += "%s%s%s," % [str(r.get("def", {}).get("id", "")), str(r.get("ok", false)), str(r.get("why", ""))]
	return "%s|%s|%s|%s" % [machine, qs, rs, str(V.cd("lab_ok"))]


## Paski postępu kolejki w już zbudowanym węźle.
static func machine_update(node: Node, machine: String) -> void:
	if node == null or not is_instance_valid(node):
		return
	var i := 0
	for e in V.ca("machine_queue", [machine]):
		var fr := _frac(e)
		var m = node.find_child("Prog_%d" % i, true, false)
		if m != null and absf(float(m.frac) - fr) > 0.001:
			m.frac = fr
			m.queue_redraw()
		var l = node.find_child("Left_%d" % i, true, false)
		if l is Label:
			var dur := float(e.get("dur", 0))
			var t := V.sec(dur * (1.0 - fr)) if dur > 0.0 else V.pct(fr)
			if l.text != t:
				l.text = t
		i += 1


static func _frac(e: Dictionary) -> float:
	if e.has("frac"):
		return clampf(float(e.frac), 0.0, 1.0)
	var dur := maxf(0.001, float(e.get("dur", 1.0)))
	return clampf(float(e.get("t", 0.0)) / dur, 0.0, 1.0)


static func machine(machine_id: String, refresh: Callable) -> Control:
	var out: Array = []
	var info: Array = MACHINE.get(machine_id, [str(V.c("machine_name", [machine_id], machine_id)), ""])
	var lab_ok := V.cd("lab_ok") if machine_id == "lab" else {"ok": true}
	var b := _box(true)
	var col: VBoxContainer = b[1]
	col.add_child(K.head(info[0]))
	if str(info[1]) != "":
		col.add_child(K.ink(info[1]))
	# zdanie, czego brakuje, tylko od etapu sojuszników (P31: przed nim bez słowa „sojusznik”)
	if machine_id == "lab" and not lab_ok.is_empty() and not bool(lab_ok.get("ok", true)) and V.cb("ally_open", [], true):
		col.add_child(K.lbl(str(lab_ok.get("why", "Laboratorium nie działa.")), 12, Pal.KREW, "maszyna_b", true))
	var queue := V.ca("machine_queue", [machine_id])
	if queue.is_empty():
		col.add_child(K.ink("Nic się teraz nie robi.", 12, false, false))
	var qi := 0
	for e in queue:
		var fr := _frac(e)
		var dur := float(e.get("dur", 0))
		var left := dur * (1.0 - fr)
		var qn := str(e.get("name", e.get("rid", "")))
		var ll := K.data_lbl(V.sec(left) if dur > 0.0 else V.pct(fr), 16)
		ll.name = "Left_%d" % qi
		col.add_child(K.spread(K.ink(("Teraz: " if qi == 0 else "Czeka: ") + qn, 12, qi == 0, false), ll))
		var m = K.meter(fr, Pal.INK)
		m.name = "Prog_%d" % qi
		col.add_child(m)
		qi += 1
	out.append(b[0])
	var recipes := V.ca("machine_recipes", [machine_id])
	if recipes.is_empty():
		out.append(_note("Brak przepisów." if machine_id == "piec" else "Nie znasz jeszcze żadnego przepisu na lek."))
	for rc in recipes:
		out.append(_recipe(machine_id, rc, refresh))
	return _wrap(out)


static func _recipe(machine_id: String, rc: Dictionary, refresh: Callable) -> Control:
	var def: Dictionary = rc.get("def", {})
	var rid := str(def.get("id", ""))
	var ok: bool = bool(rc.get("ok", false))
	var why := str(rc.get("why", ""))
	var t := K.ticket(false, Pal.CZERN)
	var col := K.vbox(3)
	t.add_child(col)
	var top := K.hbox(8)
	var o: Dictionary = def.get("out", {})
	for k in o.keys():
		var ic := K.icon(str(k), 20)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(ic)
		break
	var nm := K.head(str(def.get("name", rid)), 13)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(nm)
	var tm := float(rc.get("time", def.get("time", 0)))
	if tm > 0.0:
		top.add_child(K.data_lbl(V.sec(tm), 16))
	var bt := K.btn("Start", "lamp" if ok else "", _do(func(): V.c("machine_start", [machine_id, rid], false), refresh), why)
	bt.disabled = not ok
	bt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(bt)
	col.add_child(top)
	var io := K.hbox(6)
	io.add_child(V.amounts(def.get("in", def.get("cost", {})), true))
	io.add_child(K.ink("→", 14, true, false))
	io.add_child(V.amounts(o, false))
	col.add_child(io)
	if not ok and why != "":
		col.add_child(K.lbl(why, 11, Pal.KREW, "maszyna", true))
	return t


# ---------------------------------------------------------------- dron

static func drone_sig() -> String:
	var sc := V.cd("drone_scan")
	return "%s|%s|%s|%s|%d" % [str(V.cb("drone_unlocked")), str(V.cb("drone_ready")), str(sc.get("stations", [])), str(sc.get("busy", false)), int(float(sc.get("cd", 0.0)))]


static func drone(refresh: Callable = Callable()) -> Control:
	var out: Array = []
	if not V.cb("drone_unlocked", [], false):
		out.append(_note("Dron leci przodem i mówi, co czeka na przystankach."))
		return _wrap(out)
	var scan := V.cd("drone_scan")
	var b := _box(true)
	var col: VBoxContainer = b[1]
	var acc := float(scan.get("acc", V.cf("drone_acc")))
	var rng := int(scan.get("range", 0))
	var top := K.hbox(8)
	var hd := K.head("Dron zwiadowczy")
	hd.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(hd)
	if rng > 0:
		top.add_child(K.data_lbl("zasięg %d · %s" % [rng, V.pct(acc)], 16))
	col.add_child(top)
	var busy: bool = bool(scan.get("busy", false))
	var cdv := float(scan.get("cd", 0.0))
	var ready := V.cb("drone_ready")
	var status := "Dron czeka w luku. Możesz go wysłać."
	if busy:
		status = "Dron leci przodem. Raport za chwilę."
	elif cdv > 0.0:
		status = "Dron się ładuje: %s." % V.sec(cdv)
	elif not ready:
		# autorka (18 grudnia): dron tylko na postoju; w czasie jazdy przycisk nieaktywny, bez „Możesz go wysłać.”
		status = "Dron czeka w luku."
	col.add_child(K.ink(status, 12, true))
	col.add_child(K.ink("Dalsze przystanki to przewidywania. Najbliższy dron widzi dokładnie."))
	var lb := K.btn("Wyślij drona", "lamp", _do(func(): V.c("drone_launch", [], false), refresh), "Zwiad następnych przystanków.")
	lb.disabled = not ready
	var lr := K.hbox(8)
	lr.add_child(K.grow())
	lr.add_child(lb)
	col.add_child(lr)
	out.append(b[0])
	var sts: Array = scan.get("stations", [])
	if sts.is_empty() and not busy:
		out.append(_note("Nie ma jeszcze raportu. Wyślij drona."))
	var at := int(scan.get("at", -1))
	# numery przystanków z rozkładu (trasa 2–17), nie licznik przejechanych przystanków
	if at >= 0 and Game.run != null and at != int(Game.run.station) and not sts.is_empty():
		out.append(_note("Raport z okolic przystanku %d. Mógł się zdezaktualizować." % Data.stop_no(at)))
	for s in sts:
		var t := K.ticket(false, Pal.CZERN)
		var c2 := K.vbox(3)
		t.add_child(c2)
		var kind := str(s.get("kind", ""))
		var head := "Przystanek %d · %s" % [Data.stop_no(int(s.get("n", 0))), str(s.get("name", "?"))]
		c2.add_child(K.spread(K.head(head, 13), K.tag(KIND.get(kind, kind), "warn" if kind != "safe" else "")))
		var guess := str(s.get("guess", ""))
		if guess != "":
			c2.add_child(K.ink(guess))
		var find := str(s.get("find", ""))
		if find != "":
			c2.add_child(K.ink(find, 12, true))
		var sure := clampf(float(s.get("sure", 0)), 0.0, 1.0)
		var row := K.hbox(6)
		var cap := K.ink("pewność", 11, false, false)
		cap.custom_minimum_size.x = 60
		row.add_child(cap)
		var m = K.meter(sure, Pal.INK)
		m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(m)
		row.add_child(K.data_lbl(V.pct(sure), 15))
		c2.add_child(row)
		out.append(t)
	return _wrap(out)
