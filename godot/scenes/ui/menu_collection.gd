extends VBoxContainer
## Ekran „Kolekcja”: banknoty ze światów (trwała kolekcja) i to, co wiadomo o przystankach.
## Pokazuje dane ostatnio używanego zapisu.

const K = preload("res://scenes/ui/theme_kit.gd")

const WORLD_NAMES := {"mosiadz": "Mosiądz", "czern1": "Czerń", "szklo": "Szkło", "czern2": "Druga czerń", "kosci": "Kości"}

## id -> {id, world, nominal, name, lore, have, far} — tylko banknoty, które gracz ma
var _defs := {}


func _init() -> void:
	add_theme_constant_override("separation", 10)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	add_child(K.lbl("Zapis %d" % int(Save.current), 12, Pal.KARTON_2))
	add_child(K.title("Banknoty", 24, Pal.KARTON))
	var ids := known_banknotes()
	if ids.is_empty():
		add_child(K.lbl("Czasem w kieszeni pasażera albo przy kasowniku zostaje banknot z innego świata. Nie zapłacisz nim nigdzie w pociągu, ale można go zachować. Jeszcze żadnego nie masz.", 13, Pal.KARTON_2, "maszyna", true))
	else:
		add_child(K.lbl("Znane banknoty: %d. Światów jest więcej, niż ktokolwiek policzył." % ids.size(), 13, Pal.KARTON_2, "maszyna", true))
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for id in ids:
			grid.add_child(_note_cell(str(id), int(_defs[id].get("have", 1))))
		add_child(grid)

	# odpowiedź autorki: osiągnięcia kolekcjonerskie (głaskanie); widać tylko zdobyte, tylko tu w menu
	var ach: Array = Cond.achievements() if Cond.has_method("achievements") else []
	if not ach.is_empty():
		add_child(K.sep_line(Pal.KARTON_2))
		add_child(K.title(str(Data.story.get("achievements", {}).get("title", "Osiągnięcia")), 24, Pal.KARTON))
		for a in ach:
			var l := K.lbl("• " + str(a.get("name", "")), 14, Pal.KARTON, "maszyna", true)
			l.name = "Achv_" + str(a.get("id", ""))
			add_child(l)
	# autorka (18 grudnia): ciekawostki o tym, co było kiedyś; widać tylko znalezione
	var cur: Array = Cond.curios()
	if not cur.is_empty():
		add_child(K.sep_line(Pal.KARTON_2))
		add_child(K.title(str(Data.story.get("curios", {}).get("title", "Ciekawostki")), 24, Pal.KARTON))
		for c in cur:
			var nm := str(c.get("title", ""))
			if nm == "":
				nm = "Zdjęcie" if str(c.get("form", "")) == "zdjecie" else "Notatka"
			var l := K.lbl("• " + nm, 14, Pal.KARTON, "maszyna", true)
			l.name = "Curio_" + str(c.get("id", ""))
			l.tooltip_text = str(c.get("text", ""))
			l.mouse_filter = Control.MOUSE_FILTER_PASS
			add_child(l)
	add_child(K.sep_line(Pal.KARTON_2))
	add_child(K.title("Przystanki", 24, Pal.KARTON))
	var j := _journal()
	var known := []
	for e in j:
		if typeof(e) == TYPE_DICTIONARY and int(e.get("frags", 0)) > 0:
			known.append(e)
	if known.is_empty():
		add_child(K.lbl("Pasażerowie opowiadają o miejscach, przez które jedziesz. Każdy fragment trafia do dziennika, a tu widać przystanki, które już poznałeś.", 13, Pal.KARTON_2, "maszyna", true))
	for e in known:
		add_child(_station_row(e))
	if not known.is_empty() and known.size() < j.size():
		add_child(K.lbl("Kolejne przystanki poznasz w drodze.", 12, Pal.KARTON_2, "maszyna", true))


## Tylko banknoty, które gracz ma (Cond.banknote_defs() plus to, co jest w Cond.banknotes()).
## Kolejność: tak, jak podaje Cond; brakujące opisy składamy z id.
func known_banknotes() -> Array:
	_defs.clear()
	var ids := []
	var owned := _owned()
	if Cond.has_method("banknote_defs"):
		var defs = Cond.banknote_defs()
		if typeof(defs) == TYPE_ARRAY:
			for d in defs:
				if typeof(d) != TYPE_DICTIONARY:
					continue
				var did := str(d.get("id", ""))
				var have := int(d.get("have", owned.get(did, 0)))
				if did == "" or have <= 0 or _defs.has(did):
					continue
				var dd: Dictionary = d.duplicate()
				dd.have = have
				_defs[did] = dd
				ids.append(did)
	for k in owned.keys():
		var kid := str(k)
		if _defs.has(kid) or int(owned[k]) <= 0:
			continue
		var w := world_of(kid)
		_defs[kid] = {"id": kid, "world": w, "nominal": nominal_of(kid), "name": WORLD_NAMES.get(w, w.replace("-", " ").capitalize()), "lore": "", "have": int(owned[k]), "far": not WORLD_NAMES.has(w)}
		ids.append(kid)
	return ids


func _owned() -> Dictionary:
	var b = null
	if Cond.has_method("banknotes"):
		b = Cond.banknotes()
	if typeof(b) != TYPE_DICTIONARY:
		return {}
	return b


func _journal() -> Array:
	var j = null
	if Cond.has_method("journal"):
		j = Cond.journal()
	return j if typeof(j) == TYPE_ARRAY else []


static func _num(n) -> String:
	if typeof(n) == TYPE_FLOAT and n == floorf(n):
		return str(int(n))
	return str(n)


static func world_of(id: String) -> String:
	var i := id.rfind("_")
	return id.substr(0, i) if i > 0 else id


static func nominal_of(id: String) -> String:
	var i := id.rfind("_")
	return id.substr(i + 1) if i > 0 else ""


func _note_cell(id: String, count: int) -> Control:
	var info: Dictionary = _defs.get(id, {})
	var p := K.panel(Pal.SCIANA_2, 6, 6, 1, Pal.KARTON_2)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var v := K.vbox(4)
	p.add_child(v)
	var tex: Texture2D = null
	if Sprites.has_method("banknote"):
		tex = Sprites.banknote(id)
	if tex != null:
		var tr := K.tex(tex, 64)
		tr.custom_minimum_size = Vector2(0, 64)
		tr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(tr)
	else:
		var ph := ColorRect.new()
		ph.color = Pal.SCIANA_3
		ph.custom_minimum_size = Vector2(0, 52)
		ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(ph)
	var w := str(info.get("world", world_of(id)))
	var nm := str(info.get("name", WORLD_NAMES.get(w, w.capitalize())))
	var nom := _num(info.get("nominal", nominal_of(id)))
	var nm_nom := ("%s · %s" % [nm, nom]).strip_edges()
	var l := K.lbl(nm_nom, 12, Pal.KARTON_3, "maszyna_b")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(120, 0)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(l)
	var sub := []
	if bool(info.get("far", false)):
		sub.append("daleki świat")
	if count > 1:
		sub.append("×%d" % count)
	if not sub.is_empty():
		var c := K.lbl(" · ".join(PackedStringArray(sub)), 11, Pal.KARTON_2, "dane")
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(c)
	# autorka (SCHEMATY.md pkt 9): bez historii i bez opisów, liczy się tylko wygląd
	p.tooltip_text = nm_nom
	return p


func _station_row(e) -> Control:
	if typeof(e) != TYPE_DICTIONARY:
		return K.lbl(str(e), 13, Pal.KARTON_2)
	var frags := int(e.get("frags", 0))
	var total := maxi(1, int(e.get("total", 5)))
	var world := str(e.get("world", ""))
	var p := K.panel(Color(Pal.CZERN, 0.5), 10, 8, 1, Pal.SCIANA_3)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := K.hbox(12)
	p.add_child(row)
	# miniatura zgodna z tłem przystanku (GRAFIKA: Sprites.station_thumb)
	if Sprites.has_method("station_thumb"):
		var th = Sprites.station_thumb(world, 192, 108)
		if th is Texture2D:
			var tr := TextureRect.new()
			tr.texture = th
			tr.custom_minimum_size = Vector2(192, 108)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tr.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(tr)
	var v := K.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	var nm := str(e.get("name", WORLD_NAMES.get(world, "")))
	v.add_child(K.spread(K.lbl(nm, 16, Pal.KARTON_3, "maszyna_b"), K.lbl("%d/%d" % [frags, total], 14, Pal.LAMPA if frags >= total else Pal.KARTON_2, "dane")))
	v.add_child(K.meter(float(frags) / float(total), Pal.LAMPA))
	var txt := str(e.get("text", ""))
	if txt == "" and typeof(e.get("lines")) == TYPE_ARRAY:
		txt = " ".join(PackedStringArray(e.lines))
	if txt != "":
		v.add_child(K.lbl(txt, 13, Pal.KARTON, "maszyna", true))
	return p
