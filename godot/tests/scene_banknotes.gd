extends Control
## Arkusze banknotów do oceny przez autorkę (GRAFIKA.md: grafikę zatwierdza po kolei) i miniatury przystanków.
## banknotes_sheet.png: 24 banknoty wylosowane z zasadą bez powtórek (Cond.banknote_new na czystej kolekcji), z cechami;
## banknotes_parts.png: każda pozycja list autorki osobno (kształty, rzeczy na środek i twarz, prawdziwe waluty, stany,
## ramki, wzory w tle), podpisana jej słowem. Banknoty w skali 4 (arkusz) i 3 (części), podpisy pikselowym pismem gry.
## Tryb zrzutów: -- --shot=<folder>  (zapisuje banknotes_sheet.png, banknotes_parts.png, stations.png i wychodzi)

const STATIONS := ["mosiadz", "czern1", "szklo", "czern2", "kosci"]
const BG := Color("#2b2930")
const INK := Color("#d8d4de")
const DIM := Color("#8f8a98")


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var shot := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.substr(7)
	var keep_meta: Dictionary = Game.meta
	var keep_save: bool = Save.enabled
	Save.enabled = false
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	Rng.set_seed(25)
	var sheet := _sheet()
	var parts := _parts_image(_parts())
	Game.meta = keep_meta
	Save.enabled = keep_save
	if shot == "":
		_show([sheet, parts])
		return
	DirAccess.make_dir_recursive_absolute(shot)
	sheet.save_png(shot.path_join("banknotes_sheet.png"))
	print("zapisano ", shot.path_join("banknotes_sheet.png"), " ", sheet.get_size())
	parts.save_png(shot.path_join("banknotes_parts.png"))
	print("zapisano ", shot.path_join("banknotes_parts.png"), " ", parts.get_size())
	_bg()
	_grid_stations()
	await _save(shot.path_join("stations.png"))
	get_tree().quit()


## Napis pikselowym pismem gry (3×5, wielkie litery, polskie znaki) w skali 2.
func _label(text: String, c: Color) -> Image:
	var img := Sprites.new_img(maxi(1, Sprites._txt_w(text)), 8)
	Sprites._txt(img, text, 0, 1, c)
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	return img


func _put(dst: Image, src: Image, x: int, y: int) -> void:
	dst.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i(x, y))


func _note(b: Dictionary, k: int) -> Image:
	var img := Sprites.banknote_tex(b, Sprites.BN_BW).get_image()
	img.resize(img.get_width() * k, img.get_height() * k, Image.INTERPOLATE_NEAREST)
	return img


func _center_word(b: Dictionary) -> String:
	var c := str(b.get("center", ""))
	if c == "face":
		return "twarz"
	if c == "sign":
		return "znak i liczba"
	if c.begins_with("thing:"):
		return str(Cond.banknote_word(c.substr(6)).get("thing", c.substr(6)))
	return c


func _color_word(b: Dictionary) -> String:
	var c := str(b.get("color", ""))
	if c.begins_with("gradient:"):
		var p := c.substr(9).split("|")
		return "gradient %s - %s" % [p[0], p[1] if p.size() > 1 else ""]
	return c


## 24 banknoty z zasadą bez powtórek (jak w grze), 6 w rzędzie, pod każdym jego cechy.
func _sheet() -> Image:
	var list := []
	for i in 24:
		list.append(Cond.banknote_new())
	var k := 4
	var cw := Sprites.BN_BW * k + 32
	var ch := Sprites.BN_BH * k + 4 * 18 + 24
	var cols := 6
	var img := Image.create(cols * cw + 32, int(ceil(list.size() / float(cols))) * ch + 32, false, Image.FORMAT_RGBA8)
	img.fill(BG)
	for i in list.size():
		var b: Dictionary = list[i]
		var x := 16 + (i % cols) * cw
		var y := 16 + (i / cols) * ch
		_put(img, _note(b, k), x, y)
		var ly := y + Sprites.BN_BH * k + 6
		var lines := ["%s %d" % [str(b.cur), int(b.nom)], "%s - %s" % [str(b.shape), _center_word(b)], _color_word(b),
			"%s - %s - %s" % [str(b.frame), str(b.pattern), str(b.state)]]
		for j in lines.size():
			_put(img, _label(String(lines[j]), INK if j == 0 else DIM), x, ly + j * 18)
	return img


func _base(over: Dictionary) -> Dictionary:
	var b := {"cur": "", "minor": "", "words": [], "real": false, "shape": "prostokąt", "center": "face", "color": "kość słoniowa",
		"frame": "brak", "pattern": "brak", "nom": 0, "state": "nowy"}
	for key in over.keys():
		b[key] = over[key]
	return b


## Każda pozycja list autorki osobno, podpisana jej słowem.
func _parts() -> Array:
	var d: Dictionary = Data.story.get("banknotes", {})
	var sections := []
	var shapes := []
	for s in d.get("shapes", []):
		shapes.append([str(s), _base({"shape": str(s), "cur": "Crowns", "words": ["Crown"], "center": "thing:Crown", "color": "fioletowy", "frame": "kreski", "pattern": "kropki", "nom": 50})])
	sections.append(["kształt", shapes])
	var things := []
	for e in d.get("invented", []):
		if str(e.get("thing", "")) != "":
			things.append([str(e.thing), _base({"center": "thing:" + str(e.word)})])
	things.append(["twarz", _base({"center": "face"})])
	sections.append(["na środku", things])
	var reals := []
	for e in d.get("real", []):
		reals.append([str(e.name), _base({"cur": str(e.name), "real": true, "center": "sign", "color": str(e.get("color", "")), "frame": "kreski", "pattern": "paski", "nom": 100})])
	sections.append(["prawdziwe waluty", reals])
	var states := []
	for s in d.get("states", []):
		states.append([str(s), _base({"state": str(s), "cur": "Clovers", "words": ["Clover"], "center": "face", "color": "zielony", "frame": "fale", "nom": 10})])
	sections.append(["stan", states])
	var frames := []
	for s in d.get("frames", []):
		frames.append([str(s), _base({"frame": str(s), "color": "różowy", "center": "face"})])
	sections.append(["ramka", frames])
	var pats := []
	for s in d.get("patterns", []):
		pats.append([str(s), _base({"pattern": str(s), "color": "morski", "center": "face"})])
	sections.append(["wzór w tle", pats])
	return sections


func _parts_image(sections: Array) -> Image:
	var k := 3
	var cw := Sprites.BN_BW * k + 24
	var ch := Sprites.BN_BH * k + 36
	var cols := 6
	var h := 16
	for s in sections:
		h += 28 + int(ceil((s[1] as Array).size() / float(cols))) * ch
	var img := Image.create(cols * cw + 32, h + 16, false, Image.FORMAT_RGBA8)
	img.fill(BG)
	var y := 16
	for s in sections:
		_put(img, _label(String(s[0]), INK), 16, y)
		y += 28
		var items: Array = s[1]
		for i in items.size():
			var x := 16 + (i % cols) * cw
			var yy := y + (i / cols) * ch
			_put(img, _note(items[i][1], k), x, yy)
			_put(img, _label(String(items[i][0]), DIM), x, yy + Sprites.BN_BH * k + 6)
		y += int(ceil(items.size() / float(cols))) * ch
	return img


func _show(imgs: Array) -> void:
	_bg()
	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(sc)
	var v := VBoxContainer.new()
	sc.add_child(v)
	for im in imgs:
		var img: Image = im
		var r := TextureRect.new()
		r.texture = ImageTexture.create_from_image(img)
		r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		v.add_child(r)


func _bg() -> void:
	var c := ColorRect.new()
	c.color = Pal.SCIANA_2
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(c)


func _tex(t: Texture2D, pos: Vector2, label: String) -> void:
	var r := TextureRect.new()
	r.texture = t
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.position = pos
	add_child(r)
	var l := Label.new()
	l.text = label
	l.position = pos + Vector2(0, t.get_height() + 2)
	l.add_theme_color_override("font_color", Pal.KARTON_2)
	l.add_theme_font_size_override("font_size", 12)
	add_child(l)


func _grid_stations() -> void:
	var x := 16
	var y := 16
	for w in STATIONS:
		_tex(Sprites.station_thumb(w, 384, 216), Vector2(x, y), w)
		x += 400
		if x + 384 > 1260:
			x = 16
			y += 250


func _save(path: String) -> void:
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("zapisano ", path)
