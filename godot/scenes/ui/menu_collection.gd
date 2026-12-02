extends VBoxContainer
## Ekran „Kolekcja”: banknoty ze światów (trwała kolekcja) i to, co wiadomo o przystankach.
## Pokazuje dane ostatnio używanego zapisu.

const K = preload("res://scenes/ui/theme_kit.gd")

const WORLD_NAMES := {"mosiadz": "Mosiądz", "czern1": "Czerń", "szklo": "Szkło", "czern2": "Druga czerń", "kosci": "Kości"}

## id -> {id, world, nominal, name, lore, have} z Cond.banknote_defs()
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
	var owned := _owned()
	var ids := all_banknotes(owned)
	_defs.clear()
	if Cond.has_method("banknote_defs"):
		var defs = Cond.banknote_defs()
		if typeof(defs) == TYPE_ARRAY and not defs.is_empty():
			ids = []
			for d in defs:
				var did := str(d.get("id", ""))
				ids.append(did)
				_defs[did] = d
				owned[did] = int(d.get("have", owned.get(did, 0)))
	if ids.is_empty():
		add_child(K.lbl("Pieniądze czasem przychodzą jako banknot ze świata, przez który jedzie pociąg. Jeszcze żadnego nie masz.", 13, Pal.KARTON_2, "maszyna", true))
	else:
		var have := 0
		for id in ids:
			if int(owned.get(id, 0)) > 0:
				have += 1
		add_child(K.lbl("Zebrane: %d z %d" % [have, ids.size()], 13, Pal.KARTON_2))
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for id in ids:
			grid.add_child(_note_cell(str(id), int(owned.get(id, 0))))
		add_child(grid)

	add_child(K.sep_line(Pal.KARTON_2))
	add_child(K.title("Przystanki", 24, Pal.KARTON))
	var j := _journal()
	if j.is_empty():
		add_child(K.lbl("Pasażerowie opowiadają o miejscach, przez które jedziesz. Każdy fragment trafia do dziennika, a tu widać całe przystanki.", 13, Pal.KARTON_2, "maszyna", true))
	for e in j:
		add_child(_station_row(e))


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


## Wszystkie znane id banknotów (z reguł v2) plus te, które gracz już ma.
static func all_banknotes(owned: Dictionary) -> Array:
	var out := []
	var rules = Data.get("v2")
	var bn = rules.get("banknotes") if typeof(rules) == TYPE_DICTIONARY else null
	if typeof(bn) == TYPE_DICTIONARY:
		for key in ["list", "notes", "ids", "all"]:
			if typeof(bn.get(key)) == TYPE_ARRAY:
				bn = bn[key]
				break
	if typeof(bn) == TYPE_ARRAY:
		for e in bn:
			var id := str(e.get("id", "")) if typeof(e) == TYPE_DICTIONARY else str(e)
			if id != "" and not out.has(id):
				out.append(id)
	elif typeof(bn) == TYPE_DICTIONARY:
		for k in bn.keys():
			var v = bn[k]
			var noms = null
			if typeof(v) == TYPE_ARRAY:
				noms = v
			elif typeof(v) == TYPE_DICTIONARY:
				for key in ["values", "nominals", "nominaly", "denoms"]:
					if typeof(v.get(key)) == TYPE_ARRAY:
						noms = v[key]
						break
			if noms != null:
				for n in noms:
					var nid := "%s_%s" % [k, _num(n)]
					if not out.has(nid):
						out.append(nid)
			elif not out.has(str(k)):
				out.append(str(k))
	for k in owned.keys():
		if not out.has(str(k)):
			out.append(str(k))
	return out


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
	var known := count > 0
	var p := K.panel(Pal.SCIANA_2 if known else Color(Pal.CZERN, 0.6), 6, 6, 1, Pal.KARTON_2 if known else Pal.SCIANA_3)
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
		if not known:
			tr.modulate = Color(0, 0, 0, 0.85)
		v.add_child(tr)
	else:
		var ph := ColorRect.new()
		ph.color = Pal.SCIANA_3 if known else Pal.CZERN
		ph.custom_minimum_size = Vector2(0, 52)
		ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(ph)
	var w := world_of(id)
	var info: Dictionary = {}
	var story_bn = Data.story.get("banknotes", {})
	if _defs.has(id):
		info = _defs[id]
		w = str(info.get("world", w))
	elif typeof(story_bn) == TYPE_DICTIONARY and typeof(story_bn.get(w)) == TYPE_DICTIONARY:
		info = story_bn[w]
	var nm := str(info.get("name", WORLD_NAMES.get(w, w.capitalize())))
	var nom := str(info.get("nominal", nominal_of(id)))
	var cap := ("%s %s" % [nm, nom]).strip_edges() if known else "???"
	var l := K.lbl(cap, 12, Pal.KARTON_3 if known else Pal.KARTON_2, "maszyna_b")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(l)
	if known and count > 1:
		var c := K.lbl("×%d" % count, 12, Pal.KARTON_2, "dane")
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(c)
	if known:
		p.tooltip_text = str(info.get("lore", nm))
	else:
		p.tooltip_text = "Jeszcze go nie masz. Przychodzi ze świata: %s." % WORLD_NAMES.get(w, "nieznanego")
	return p


func _station_row(e) -> Control:
	if typeof(e) != TYPE_DICTIONARY:
		return K.lbl(str(e), 13, Pal.KARTON_2)
	var frags := int(e.get("frags", 0))
	var total := maxi(1, int(e.get("total", 5)))
	var p := K.panel(Color(Pal.CZERN, 0.5), 10, 8, 1, Pal.SCIANA_3)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := K.vbox(4)
	p.add_child(v)
	var known := frags > 0
	var nm := str(e.get("name", WORLD_NAMES.get(str(e.get("world", "")), "")))
	v.add_child(K.spread(K.lbl(nm if known else "Nieznany przystanek", 16, Pal.KARTON_3 if known else Pal.KARTON_2, "maszyna_b"), K.lbl("%d/%d" % [frags, total], 14, Pal.LAMPA if frags >= total else Pal.KARTON_2, "dane")))
	v.add_child(K.meter(float(frags) / float(total), Pal.LAMPA))
	var txt := str(e.get("text", ""))
	if txt == "" and typeof(e.get("lines")) == TYPE_ARRAY:
		txt = " ".join(PackedStringArray(e.lines))
	if known and txt != "":
		v.add_child(K.lbl(txt, 13, Pal.KARTON, "maszyna", true))
	return p
