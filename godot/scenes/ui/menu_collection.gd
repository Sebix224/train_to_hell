extends VBoxContainer
## Ekran „Kolekcja”: banknoty kolekcjonerskie (trwała kolekcja), osiągnięcia, ciekawostki i to, co wiadomo o przystankach.
## Pokazuje dane ostatnio używanego zapisu.
## Banknoty (autorka, 25 grudnia, SCHEMATY.md pkt 9): sekcja dopiero od pierwszego banknotu; same obrazki w kolejności
## znalezienia, bez liczby, bez podpisów i bez dymków (liczy się tylko wygląd). Własny banknot (od 2 banknotów, gdy
## Cond.own_banknote_ok()): składanie z części znalezionych banknotów, zapisany jest pierwszy i wyróżniony ramką.

const K = preload("res://scenes/ui/theme_kit.gd")

const WORLD_NAMES := {"mosiadz": "Mosiądz", "czern1": "Czerń", "szklo": "Szkło", "czern2": "Druga czerń", "kosci": "Kości"}
## Obrazek banknotu w Kolekcji: 2× rozmiar bazowy (Sprites.BN_BW), bez wygładzania.
const BN_PX := 160
## Składanie własnego banknotu: rzędy z części z listy autorki (kształt, ramka, kropki albo kreski, twarz albo rzecz ze
## środka, kolor).
const OWN_ROWS := [["shape", "Kształt"], ["frame", "Ramka"], ["pattern", "Wzór"], ["center", "Środek"], ["color", "Kolor"]]

## Składanie otwarte (przycisk „Własny banknot” otwiera i zamyka).
var own_open := false
## Wybrane części: część → wartość z Cond.own_banknote_parts().
var own_sel := {}
var _own_preview: TextureRect
## Obrazki banknotów rysowane w kolejnych klatkach (kolekcja bywa duża, ok. 100 banknotów): [[TextureRect, banknot]].
var _bn_queue: Array = []
## Tyle pierwszych obrazków od razu.
const BN_NOW := 9
var _bn_drawn := 0


func _init() -> void:
	add_theme_constant_override("separation", 10)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_process(false)


func _process(_dt: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not _bn_queue.is_empty() and Time.get_ticks_msec() - t0 < 8:
		var e: Array = _bn_queue.pop_front()
		if is_instance_valid(e[0]):
			(e[0] as TextureRect).texture = Sprites.banknote_tex(e[1], BN_PX)
	if _bn_queue.is_empty():
		set_process(false)


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_bn_queue.clear()
	_bn_drawn = 0
	add_child(K.lbl("Zapis %d" % int(Save.current), 12, Pal.KARTON_2))
	var list := banknote_list()
	if not list.is_empty():
		var title := K.title("Banknoty", 24, Pal.KARTON)
		title.name = "BnTitle"
		add_child(title)
		if Cond.own_banknote_ok():
			var row := K.hbox(8)
			row.name = "OwnRow"
			var ob := K.btn("Własny banknot", "ghost_light", func(): toggle_own())
			ob.name = "OwnBtn"
			row.add_child(ob)
			add_child(row)
			if own_open:
				add_child(_own_panel())
		else:
			own_open = false
		var grid := GridContainer.new()
		grid.name = "BnGrid"
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var own := Cond.own_banknote()
		if not own.is_empty():
			grid.add_child(_bn_cell(own, "BnOwn", true))
		for b in list:
			grid.add_child(_bn_cell(b, "Bn_" + str(b.get("id", "")), false))
		add_child(grid)
		set_process(not _bn_queue.is_empty())

	# autorka (30 grudnia): osiągnięcia nie zdradzają, jakie są. Zdobyte mają nazwę, reszta to puste pola (widać tylko, ile ich jest).
	var ach: Array = Cond.achievements() if Cond.has_method("achievements") else []
	var ach_n: int = Cond.achievements_total() if Cond.has_method("achievements_total") else ach.size()
	if ach_n > 0:
		add_child(K.sep_line(Pal.KARTON_2))
		add_child(K.title(str(Data.story.get("achievements", {}).get("title", "Osiągnięcia")), 24, Pal.KARTON))
		var ag := GridContainer.new()
		ag.name = "AchvGrid"
		ag.columns = 2
		ag.add_theme_constant_override("h_separation", 8)
		ag.add_theme_constant_override("v_separation", 8)
		ag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for a in ach:
			ag.add_child(_achv_cell(str(a.get("name", "")), "Achv_" + str(a.get("id", ""))))
		for k in maxi(0, ach_n - ach.size()):
			ag.add_child(_achv_cell("", "AchvEmpty_%d" % k))
		add_child(ag)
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


## Pole osiągnięcia: zdobyte z nazwą, niezdobyte puste i ciemniejsze (bez podpowiedzi).
func _achv_cell(text: String, node_name: String) -> Control:
	var p := K.panel(Color(Pal.KARTON_3, 0.10 if text != "" else 0.03), 10, 6, 1, Color(Pal.KARTON_3, 0.45 if text != "" else 0.18))
	p.name = node_name
	p.custom_minimum_size = Vector2(0, 34)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var l := K.lbl(text, 14, Pal.KARTON, "maszyna", true)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


## Banknoty z kolekcji, w kolejności znalezienia.
func banknote_list() -> Array:
	var l = Cond.banknote_list() if Cond.has_method("banknote_list") else []
	return l if typeof(l) == TYPE_ARRAY else []


func _journal() -> Array:
	var j = null
	if Cond.has_method("journal"):
		j = Cond.journal()
	return j if typeof(j) == TYPE_ARRAY else []


## Sam obrazek banknotu (autorka: bez podpisów i bez dymków); własny banknot w ramce.
func _bn_cell(b: Dictionary, nm: String, own: bool) -> Control:
	var p := PanelContainer.new()
	p.name = nm
	p.add_theme_stylebox_override("panel", K.flat(Color(0, 0, 0, 0), 2 if own else 0, Pal.LAMPA if own else Color(0, 0, 0, 0), 4, 4))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tr := K.tex(null, BN_PX)
	tr.custom_minimum_size = Vector2(BN_PX, BN_PX / 2)
	if own or _bn_queue.size() + _bn_drawn < BN_NOW:
		tr.texture = Sprites.banknote_tex(b, BN_PX)
		_bn_drawn += 1
	else:
		_bn_queue.append([tr, b])
	p.add_child(tr)
	return p


# ---------------------------------------------------------------- własny banknot


func toggle_own() -> void:
	own_open = not own_open
	if own_open:
		_own_init()
	rebuild()


## Na start: zapisany własny banknot albo pierwsza część z każdej listy.
func _own_init() -> void:
	var parts := Cond.own_banknote_parts()
	var saved := Cond.own_banknote()
	own_sel = {}
	for row in OWN_ROWS:
		var k: String = row[0]
		var vals: Array = parts.get(k, [])
		var v := str(saved.get(k, ""))
		own_sel[k] = v if vals.has(v) else (str(vals[0]) if not vals.is_empty() else "")


## ◀ ▶: następna albo poprzednia część z tej listy (w kółko).
func own_step(k: String, dir: int) -> void:
	var vals: Array = Cond.own_banknote_parts().get(k, [])
	if vals.is_empty():
		return
	var i := vals.find(str(own_sel.get(k, "")))
	own_sel[k] = str(vals[posmod(i + dir, vals.size())])
	if is_instance_valid(_own_preview):
		_own_preview.texture = Sprites.banknote_tex(own_sel, BN_PX)


## „Zapisz”: własny banknot do kolekcji. Kolekcja w menu pokazuje zapis z pamięci, a „Graj” wczytuje go jeszcze raz
## z pliku, więc zmiana od razu trafia do pliku tego zapisu (tylko gdy plik już jest).
func own_save() -> void:
	if not Cond.set_own_banknote(own_sel):
		return
	if FileAccess.file_exists(Save.path_for(int(Save.current))):
		Save.save_slot(int(Save.current))
	own_open = false
	rebuild()


func _own_panel() -> Control:
	if own_sel.is_empty():
		_own_init()
	var p := K.panel(Color(Pal.CZERN, 0.6), 12, 10, 1, Pal.KARTON_2)
	p.name = "OwnPanel"
	var h := K.hbox(18)
	p.add_child(h)
	# podgląd na żywo (bez waluty i bez nominału: autorka ich nie wymieniła)
	_own_preview = K.tex(Sprites.banknote_tex(own_sel, BN_PX), BN_PX)
	_own_preview.name = "OwnPreview"
	_own_preview.custom_minimum_size = Vector2(BN_PX, BN_PX / 2)
	_own_preview.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_own_preview)
	var rows := K.vbox(4)
	h.add_child(rows)
	for row in OWN_ROWS:
		var k: String = row[0]
		var r := K.hbox(6)
		var l := K.lbl(str(row[1]), 14, Pal.KARTON)
		l.custom_minimum_size = Vector2(74, 0)
		r.add_child(l)
		var prev := K.btn("◀", "ghost_light", func(): own_step(k, -1))
		prev.name = "Own_%s_prev" % k
		r.add_child(prev)
		var next := K.btn("▶", "ghost_light", func(): own_step(k, 1))
		next.name = "Own_%s_next" % k
		r.add_child(next)
		rows.add_child(r)
	var save := K.btn("Zapisz", "lamp", func(): own_save())
	save.name = "OwnSave"
	rows.add_child(save)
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
