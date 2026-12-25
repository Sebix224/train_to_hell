extends Control
## Arkusze banknotów do oceny przez autorkę (GRAFIKA.md: grafikę zatwierdza po kolei) i miniatury przystanków.
## Cała kolekcja jednego zapisu (Cond.banknote_new, aż nic więcej nie ma), bez podpisów (autorka, 25 grudnia):
## banknotes_real.png: nasze prawdziwe; banknotes_worlds.png: z innych światów.
## Tryb zrzutów: -- --shot=<folder>  (zapisuje arkusze, stations.png i wychodzi)

const STATIONS := ["mosiadz", "czern1", "szklo", "czern2", "kosci"]
const BG := Color("#2b2930")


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
	var real := []
	var worlds := []
	while true:
		var b := Cond.banknote_new()
		if b.is_empty():
			break
		if bool(b.real):
			real.append(b)
		else:
			worlds.append(b)
	print("kolekcja: ", real.size(), " prawdziwych, ", worlds.size(), " z innych światów")
	var cn: Array = Data.story.banknotes.real.map(func(e): return str(e.name))
	real.sort_custom(func(x, y): return cn.find(x.cur) * 100000 + int(x.nom) < cn.find(y.cur) * 100000 + int(y.nom))
	var sheets := {"banknotes_real": _sheet(real, 6), "banknotes_worlds": _sheet(worlds, 8)}
	Game.meta = keep_meta
	Save.enabled = keep_save
	if shot == "":
		_show(sheets.values())
		return
	DirAccess.make_dir_recursive_absolute(shot)
	for k in sheets.keys():
		(sheets[k] as Image).save_png(shot.path_join(k + ".png"))
		print("zapisano ", shot.path_join(k + ".png"))
	_bg()
	_grid_stations()
	await _save(shot.path_join("stations.png"))
	get_tree().quit()


func _put(dst: Image, src: Image, x: int, y: int) -> void:
	dst.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i(x, y))


func _note(b: Dictionary, k: int) -> Image:
	var img := Sprites.banknote_tex(b, Sprites.BN_BW).get_image()
	img.resize(img.get_width() * k, img.get_height() * k, Image.INTERPOLATE_NEAREST)
	return img


## Banknoty obok siebie, bez podpisów.
func _sheet(list: Array, cols: int) -> Image:
	var k := 3
	var cw := Sprites.BN_BW * k + 16
	var ch := Sprites.BN_BH * k + 16
	var img := Image.create(cols * cw + 16, int(ceil(list.size() / float(cols))) * ch + 16, false, Image.FORMAT_RGBA8)
	img.fill(BG)
	for i in list.size():
		_put(img, _note(list[i], k), 16 + (i % cols) * cw, 16 + (i / cols) * ch)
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
