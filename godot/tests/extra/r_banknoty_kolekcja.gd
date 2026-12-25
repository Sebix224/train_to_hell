extends RefCounted
## Pakiet A2: wygląd banknotów (Sprites.banknote_tex z cech z list autorki, SCHEMATY.md pkt 9) i Kolekcja w menu
## (autorka, 25 grudnia: sekcja dopiero od pierwszego banknotu, bez liczby, bez podpisów; własny banknot).

const CollectionScript = preload("res://scenes/ui/menu_collection.gd")


func _base(over: Dictionary) -> Dictionary:
	var b := {"cur": "Clovers", "real": false, "shape": "prostokąt", "center": "thing:koniczyna",
		"color": "zielony", "frame": "kreski", "pattern": "kropki", "nom": 20, "state": "nowy"}
	for k in over.keys():
		b[k] = over[k]
	return b


## Tekstura w×(w/2) z nieprzezroczystymi pikselami.
func _ok_tex(t: Texture2D, w: int) -> bool:
	if t == null or t.get_width() != w or t.get_height() != w / 2:
		return false
	var img := t.get_image()
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				return true
	return false


func run(t) -> void:
	var keep_meta: Dictionary = Game.meta
	var keep_run = Game.run
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	_tex_all(t)
	_tex_unknown(t)
	_old_ids(t)
	_collection(t)
	Game.meta = keep_meta
	Game.run = keep_run


## Każda pozycja każdej listy autorki daje obrazek (duży i mały, na podłogę wagonu).
func _tex_all(t) -> void:
	var d: Dictionary = Data.story.get("banknotes", {})
	var bad := []
	var n := 0
	for key in ["shapes", "frames", "patterns", "states"]:
		var field: String = {"shapes": "shape", "frames": "frame", "patterns": "pattern", "states": "state"}[key]
		for v in d.get(key, []):
			for w in [160, 16]:
				n += 1
				if not _ok_tex(Sprites.banknote_tex(_base({field: str(v)}), w), w):
					bad.append("%s=%s (%d)" % [field, v, w])
	for c in Sprites.BN_COLORS.keys():
		for col in [str(c), "gradient:%s|ciemny" % c, "gradient:%s|złoty" % c]:
			n += 1
			if not _ok_tex(Sprites.banknote_tex(_base({"center": "face:%d" % n, "color": col}), 160), 160):
				bad.append("twarz " + col)
	for e in d.get("currencies", []):
		n += 1
		if not _ok_tex(Sprites.banknote_tex(_base({"cur": str(e.name), "center": "thing:" + str(e.get("thing", ""))}), 80), 80):
			bad.append(str(e.name))
	for m in d.get("myths", []):
		for shape in d.get("shapes", []):
			n += 1
			if not _ok_tex(Sprites.banknote_tex(_base({"center": "myth:" + str(m), "shape": str(shape)}), 80), 80):
				bad.append("%s %s" % [m, shape])
	for e in d.get("real", []):
		for nom in e.get("noms", []):
			n += 1
			var b := _base({"cur": str(e.name), "real": true, "center": "real", "color": "", "nom": int(nom)})
			if not _ok_tex(Sprites.banknote_tex(b, 160), 160) or not _ok_tex(Sprites.banknote_tex(b, 16), 16):
				bad.append("%s %d" % [e.name, nom])
	for nom in [1, 2, 3, 5, 7, 10, 13, 20, 50, 99, 100, 500, 1000]:
		n += 1
		for shape in d.get("shapes", []):
			if not _ok_tex(Sprites.banknote_tex(_base({"shape": str(shape), "nom": nom}), 80), 80):
				bad.append("%s %d" % [shape, nom])
	t.ok(bad.is_empty() and n > 100, "banknoty: obrazek dla każdej pozycji list autorki (%d obrazków) %s" % [n, str(bad)])
	# własny banknot: bez waluty i bez nominału
	var own := {"shape": "gwiazda", "frame": "falbanki", "pattern": "pętle", "center": "face:7", "color": "gradient:różowy|morski"}
	t.ok(_ok_tex(Sprites.banknote_tex(own, 160), 160), "banknoty: obrazek własnego banknotu (bez waluty i nominału)")
	# ten sam banknot: ta sama tekstura (pamięć podręczna); inny stan: inny obrazek
	var b1 := _base({"state": "nowy"})
	t.ok(Sprites.banknote_tex(b1, 160) == Sprites.banknote_tex(b1.duplicate(true), 160), "banknoty: ten sam banknot, ta sama tekstura")
	var i1 := Sprites.banknote_tex(b1, 80).get_image()
	var diff := 0
	for st in ["zgięty", "naderwany róg", "sklejony taśmą", "pogniecione"]:
		if Sprites.banknote_tex(_base({"state": st}), 80).get_image().get_data() != i1.get_data():
			diff += 1
	t.ok(diff == 4, "banknoty: każdy stan zmienia obrazek (%d z 4)" % diff)


## Nieznana wartość cechy (autorka dopisze nową pozycję do listy) nie wywala gry: obrazek zastępczy.
func _tex_unknown(t) -> void:
	var odd := {"cur": "Nowa", "real": false, "shape": "serduszko", "center": "thing:Nowe", "color": "turkusowy",
		"frame": "zygzak", "pattern": "fale", "nom": 7, "state": "mokry"}
	t.ok(_ok_tex(Sprites.banknote_tex(odd, 160), 160) and _ok_tex(Sprites.banknote_tex(odd, 16), 16), "banknoty: nieznane wartości cech rysują się zastępczo")
	var empty_ok := _ok_tex(Sprites.banknote_tex({}, 160), 160) and _ok_tex(Sprites.banknote_tex({"color": "gradient:"}, 96), 96)
	t.ok(empty_ok, "banknoty: pusty banknot i pusty gradient bez błędu")
	var unk_real := _base({"cur": "Pound", "real": true, "center": "real", "nom": 5})
	t.ok(_ok_tex(Sprites.banknote_tex(unk_real, 160), 160), "banknoty: prawdziwa waluta spoza listy (bez znaku) bez błędu")


## Sprites.banknote(id): banknot z kolekcji po id, a stary id ze świata (np. „mosiadz_5”) daje zawsze ten sam obrazek.
func _old_ids(t) -> void:
	var a := Sprites.banknote("mosiadz_5", 128)
	var b := Sprites.banknote("mosiadz_5", 128)
	t.ok(_ok_tex(a, 128) and a.get_image().get_data() == b.get_image().get_data(), "banknoty: stary id rysuje się zawsze tak samo")
	t.ok(Sprites.banknote("far4821_20", 96) != null and Sprites.banknote("", 96) != null, "banknoty: dawne dalekie światy i pusty id bez błędu")
	var nb := Cond.banknote_new()
	var tex_id := Sprites.banknote(str(nb.get("id", "")), 160)
	t.ok(tex_id == Sprites.banknote_tex(Cond.banknote_get(str(nb.id)), 160), "banknoty: Sprites.banknote(id) to obrazek banknotu z kolekcji")
	Game.meta.v2.bnotes = []


## Kolekcja w menu: bez banknotów nie ma sekcji; z banknotami same obrazki, bez liczby; własny banknot od 10 banknotów.
func _collection(t) -> void:
	Game.meta.v2.bnotes = []
	Game.meta.v2.erase("bnOwn")
	Game.meta.v2.stats = {}
	Game.meta.v2.achv = {}
	var c = CollectionScript.new()
	c.rebuild()
	t.ok(c.find_child("BnTitle", true, false) == null and c.find_child("BnGrid", true, false) == null and _texts(c).find("Banknoty") < 0 and _texts(c).find("banknot") < 0,
		"Kolekcja: bez banknotów nie ma sekcji banknotów ani zdania o nich")
	Cond.banknote_new(_base({}))
	c.rebuild()
	var grid = c.find_child("BnGrid", true, false)
	t.ok(c.find_child("BnTitle", true, false) != null and grid != null and grid.get_child_count() == 1 and c.find_child("OwnBtn", true, false) == null,
		"Kolekcja: od pierwszego banknotu sekcja z obrazkiem, bez „Własny banknot”")
	Cond.banknote_new(_base({"cur": "Spuds", "center": "face:3", "shape": "owal", "color": "gradient:brązowy|ciemny", "frame": "fale", "pattern": "paski", "nom": 5, "state": "zgięty"}))
	c.rebuild()
	grid = c.find_child("BnGrid", true, false)
	# bez pierwszego wiersza („Zapis N”)
	var t2 := _texts(c).substr(_texts(c.get_child(0)).length())
	t.ok(grid != null and grid.get_child_count() == 2 and _texts(grid) == "" and t2.find("2") < 0 and t2.find("Znane") < 0,
		"Kolekcja: same obrazki banknotów, bez liczby i bez podpisów (%s)" % t2.replace("\n", " | "))
	t.ok(c.find_child("OwnBtn", true, false) == null, "Kolekcja: przy 2 banknotach nie ma jeszcze „Własny banknot”")
	for i in 8:
		Cond.banknote_new(_base({"cur": "Lu", "center": "thing:lód", "nom": 100 + i}))
	c.rebuild()
	t.ok(c.find_child("OwnBtn", true, false) != null, "Kolekcja: przy 10 banknotach przycisk „Własny banknot”")
	c.toggle_own()
	var panel = c.find_child("OwnPanel", true, false)
	t.ok(panel != null and _texts(panel).find("Kształt") >= 0 and _texts(panel).find("Kolor") >= 0 and c.find_child("OwnPreview", true, false) != null,
		"Kolekcja: składanie własnego banknotu z podglądem")
	c.own_step("shape", 1)
	c.own_step("center", 1)
	var want: Dictionary = c.own_sel.duplicate()
	c.own_save()
	grid = c.find_child("BnGrid", true, false)
	t.ok(Cond.own_banknote() == want and grid != null and grid.get_child_count() == 11 and String(grid.get_child(0).name) == "BnOwn",
		"Kolekcja: zapisany własny banknot jest pierwszy %s" % str(want))
	t.ok(String(want.get("shape", "")) == "owal" and String(want.get("center", "")) == "face:3", "Kolekcja: ▶ przełącza części (owal, twarz)")
	c.free()
	Game.meta.v2.bnotes = []
	Game.meta.v2.erase("bnOwn")


func _texts(n: Node) -> String:
	var out := ""
	if n is Label or n is Button:
		out += String(n.text) + "\n"
	for ch in n.get_children():
		out += _texts(ch)
	return out
