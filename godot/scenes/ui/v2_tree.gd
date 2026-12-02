extends RefCounted
## Drzewko ulepszeń (Echa). Gałęzie z Prog.branches(), węzły z Prog.nodes().
## Złote napisy są tylko tutaj (V2.md §1). Używają go zakładka Pamięć i ekran śmierci.

const K = preload("res://scenes/ui/theme_kit.gd")
const V = preload("res://scenes/ui/v2_kit.gd")

## Wybrana gałąź (zostaje między przebudowami).
static var branch := ""


## Sygnatura stanu drzewka dla row_list (bez wybranej gałęzi: przełączanie odświeża w miejscu).
static func sig() -> String:
	var m: Dictionary = Game.meta
	var st: Dictionary = m.get("stats", {})
	return "%d|%s|%s|%d|%d|%d" % [int(m.get("echoes", 0)), str(m.get("upgrades", {})), str(m.get("auto", {})), int(st.get("demonVisits", 0)), int(m.get("loops", 0)), int(m.get("bestStation", 0))]


static func build(notch: Color, after: Callable) -> Control:
	var root := K.vbox(8)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.name = "V2Tree"
	_fill(root, notch, after)
	return root


static func _branches() -> Array:
	var out: Array = []
	if Prog.has_method("branches"):
		for b in Prog.branches():
			out.append(b)
	if out.is_empty():
		out.append({"id": "pamiec", "name": "Pamięć"})
	return out


static func _nodes_of(bid: String, first_branch: String, known: Dictionary) -> Array:
	var out: Array = []
	for d in Prog.nodes():
		var b := str(d.get("branch", ""))
		if b == "" or not known.has(b):
			b = "pamiec" if known.has("pamiec") else first_branch
		if b == bid:
			out.append(d)
	return out


## Kolejność: korzenie, a pod każdym jego dzieci z tej samej gałęzi (DFS). Zwraca [[def, depth]].
static func _ordered(list: Array) -> Array:
	var ids := {}
	for d in list:
		ids[str(d.id)] = true
	var children := {}
	var roots: Array = []
	for d in list:
		var parent := ""
		for r in d.get("requires", []):
			if ids.has(str(r)):
				parent = str(r)
				break
		if parent == "":
			roots.append(d)
		else:
			if not children.has(parent):
				children[parent] = []
			children[parent].append(d)
	var out: Array = []
	var seen := {}
	for d in roots:
		_walk(d, 0, children, out, seen)
	for d in list:
		if not seen.has(str(d.id)):
			out.append([d, 0])
	return out


static func _walk(d: Dictionary, depth: int, children: Dictionary, out: Array, seen: Dictionary) -> void:
	if seen.has(str(d.id)):
		return
	seen[str(d.id)] = true
	out.append([d, depth])
	for ch in children.get(str(d.id), []):
		_walk(ch, depth + 1, children, out, seen)


static func _fill(root: VBoxContainer, notch: Color, after: Callable) -> void:
	for ch in root.get_children():
		root.remove_child(ch)
		ch.queue_free()
	var gold := V.gold()
	var m: Dictionary = Game.meta
	var echoes := int(m.get("echoes", 0))
	var brs := _branches()
	var known := {}
	for b in brs:
		known[str(b.id)] = true
	var first := str(brs[0].id)
	if not known.has(branch):
		branch = _suggest(brs, first, known)

	# nagłówek
	var head := K.panel(Pal.CZERN, 12, 8, 1, Color(gold, 0.55))
	var hv := K.vbox(2)
	head.add_child(hv)
	var hr := K.hbox(8)
	var tl := K.title("Drzewko ulepszeń", 22, gold)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hr.add_child(tl)
	var el := K.lbl("%s Ech" % Pal.fmt(echoes), 24, gold, "dane")
	el.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hr.add_child(el)
	hv.add_child(hr)
	hv.add_child(K.lbl("Echa zostają po śmierci. +5 za pierwszą przeżytą wizytę u demona w pętli, +2 za każdą następną.", 11, Pal.KARTON_2, "maszyna", true))
	root.add_child(head)

	# gałęzie
	var tabs := K.flow(4, 4)
	for b in brs:
		var bid := str(b.id)
		var nodes := _nodes_of(bid, first, known)
		var have := 0
		var can := 0
		for d in nodes:
			if Prog.level(str(d.id)) > 0:
				have += 1
			if Prog.can_buy(str(d.id)).get("ok", false):
				can += 1
		var on := bid == branch
		var txt := "%s %d/%d" % [str(b.get("name", bid)), have, nodes.size()]
		if can > 0:
			txt += " •"
		var bt := K.btn(txt, "tab_on" if on else "tab", func():
			branch = bid
			_fill(root, notch, after))
		bt.add_theme_font_size_override("font_size", 12)
		bt.add_theme_color_override("font_color", gold if on else Pal.KARTON_2)
		bt.add_theme_color_override("font_hover_color", gold)
		bt.add_theme_color_override("font_pressed_color", gold)
		if can > 0:
			bt.tooltip_text = "Możesz tu coś kupić (%d)." % can
		tabs.add_child(bt)
	root.add_child(tabs)

	# węzły
	var list := _ordered(_nodes_of(branch, first, known))
	if list.is_empty():
		var e := K.panel(Pal.CZERN, 12, 8)
		e.add_child(K.lbl("Ta gałąź jest jeszcze pusta.", 12, Pal.KARTON_2, "maszyna", true))
		root.add_child(e)
		return
	var col := K.vbox(4)
	for pair in list:
		col.add_child(_node_row(pair[0], int(pair[1]), notch, after, root))
	root.add_child(col)


## Gałąź z czymś do kupienia, inaczej pierwsza.
static func _suggest(brs: Array, first: String, known: Dictionary) -> String:
	for b in brs:
		for d in _nodes_of(str(b.id), first, known):
			if Prog.can_buy(str(d.id)).get("ok", false):
				return str(b.id)
	return first


static func _node_row(d: Dictionary, depth: int, notch: Color, after: Callable, root: VBoxContainer) -> Control:
	var gold := V.gold()
	var id := str(d.id)
	var lvl := Prog.level(id)
	var mx := int(d.get("max", 1))
	var at_max := lvl >= mx
	var cb: Dictionary = Prog.can_buy(id)
	var why := str(cb.get("why", ""))
	var locked := not Prog.unlocked(id)
	var is_gold: bool = bool(d.get("gold", false))

	var row := K.hbox(0)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if depth > 0:
		var link := Control.new()
		link.custom_minimum_size = Vector2(18 * depth, 0)
		link.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lc := Color(gold, 0.45)
		link.draw.connect(func():
			var x := link.size.x - 9.0
			link.draw_line(Vector2(x, -4), Vector2(x, link.size.y * 0.5), lc, 2.0)
			link.draw_line(Vector2(x, link.size.y * 0.5), Vector2(link.size.x, link.size.y * 0.5), lc, 2.0))
		row.add_child(link)

	var bg := Pal.CZERN if not locked else Color(Pal.CZERN, 0.6)
	var border := Color(gold, 0.9) if is_gold else (Color(gold, 0.4) if lvl > 0 else Color(Pal.KARTON_2, 0.25))
	var card := K.panel(bg, 10, 6, 2 if is_gold else 1, border)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(card)
	var h := K.hbox(10)
	card.add_child(h)
	var mid := K.vbox(2)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_col := gold if not locked else Color(gold, 0.5)
	var top := K.hbox(6)
	var nl := K.lbl(str(d.get("name", id)), 14, name_col, "maszyna_b", true)
	top.add_child(nl)
	var lv_txt := ("%d/%d" % [lvl, mx]) if mx > 1 else ("kupione" if lvl > 0 else "")
	if lv_txt != "":
		var lv := K.lbl(lv_txt, 17, name_col, "dane")
		lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(lv)
	mid.add_child(top)
	mid.add_child(K.lbl(str(d.get("desc", "")), 12, Pal.KARTON_2 if not locked else Color(Pal.KARTON_2, 0.6), "maszyna", true))
	if mx > 1:
		var m = K.meter(float(lvl) / float(mx), gold)
		m.back = Pal.SCIANA_3
		m.custom_minimum_size = Vector2(0, 4)
		mid.add_child(m)
	if locked or (not at_max and why != "" and why != "Za mało Ech"):
		mid.add_child(K.lbl(("Zamknięte: " if locked else "") + why, 11, Pal.KARTON_3 if not locked else Pal.KARTON_2, "maszyna", true))
	h.add_child(mid)

	var b: Button = null
	if d.has("auto") and lvl > 0 and at_max:
		var key := str(d.auto)
		var on: bool = Game.meta.get("auto", {}).get(key, true) != false
		b = K.btn("Włączone" if on else "Wyłączone", "ghost_light", func():
			Game.toggle_auto(key)
			_after(root, notch, after))
	elif not at_max:
		var cost := Prog.cost(id)
		b = K.btn("%s Ech" % Pal.fmt(cost), "dark", func():
			if Prog.buy(id):
				_after(root, notch, after))
		b.add_theme_color_override("font_color", gold)
		b.add_theme_color_override("font_hover_color", gold.lightened(0.2))
		b.add_theme_color_override("font_pressed_color", gold)
		b.add_theme_color_override("font_disabled_color", Color(gold, 0.35))
		b.disabled = not cb.get("ok", false)
		b.tooltip_text = "Kup za %s Ech" % Pal.fmt(cost) if cb.get("ok", false) else why
	else:
		var mk := K.lbl("Maks.", 12, Color(gold, 0.7), "maszyna_b")
		mk.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(mk)
	if b != null:
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.custom_minimum_size = Vector2(74, 0)
		h.add_child(b)
	return row


## Po zakupie: przebuduj drzewko w miejscu, potem odśwież to, co je osadza.
static func _after(root: VBoxContainer, notch: Color, after: Callable) -> void:
	if is_instance_valid(root):
		_fill(root, notch, after)
	if after.is_valid():
		after.call()
