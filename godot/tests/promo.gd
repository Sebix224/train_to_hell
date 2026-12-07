extends "res://tests/ui_tour.gd"
## Materiały promocyjne (itch.io): zrzuty 1920×1080, sceny piksel w piksel ×4, okładka 630×500, baner 960×320.
## Uruchom z oknem: Godot --path . res://tests/promo.tscn -- --out=<folder>

var out := ""
var travel_img: Image


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	if out == "":
		out = ProjectSettings.globalize_path("res://../itch")
	DirAccess.make_dir_recursive_absolute(out)
	folder = out
	Save.enabled = false
	Rng.set_seed(20261129)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	main = load("res://scenes/main.tscn").instantiate()
	main._tour_mode = true   # bez intro i pobudki: od razu lobby
	add_child(main)
	await _wait(0.8)
	if main.lobby.has_method("skip_wake"):
		main.lobby.skip_wake()
	await _wait(1.0)
	await _promo()
	print("PROMO_DONE ", out)
	get_tree().quit()


func save_full(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("PROMO ", name)


## Sama scena wagonu, piksel w piksel ×4 (1920×1080).
func scene_image() -> Image:
	await RenderingServer.frame_post_draw
	var img: Image = main.stage.vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


func save_scene(name: String) -> Image:
	var img := await scene_image()
	var big := img.duplicate()
	big.resize(img.get_width() * 4, img.get_height() * 4, Image.INTERPOLATE_NEAREST)
	big.save_png("%s/%s.png" % [out, name])
	print("PROMO ", name)
	return img


func _setup() -> void:
	Game.meta = Game.new_meta()
	Game.meta.seenIntro = true
	Game.meta.loops = 2
	Game.meta.tutorial = Data.tutorial_quests.size()
	Game.run = null
	main.hide_overlay()
	main.start_run("cat", "", "Sadza")
	await _wait(0.5)
	if main.hud != null and main.hud.has_method("close"):
		main.hud.close()
	Cond.go("wagon")
	var r = Game.run
	r.turn = false
	# kartki poprzedniego konduktora już znalezione: nakładka nie zasłoni ujęć
	r.v2["notesRun"] = {"kartka1": true, "kartka2": true}
	Ext.ensure()
	r.train["siedzenia"] = {"level": 4, "broken": false}
	r.train["lampy"] = {"level": 2, "broken": false}
	Game.calc()
	Game.add_passengers(12)
	for k in ["gwozdzie", "kartki", "sprezyny", "kable", "plyty", "pieniadze", "ubrania"]:
		r.items[k] = 480.0 + Rng.irange(0, 300)
	r.items.film = 4.0
	r.items.mieso = 64.0
	r.items.osobliwosci = 7.0
	r.items.zloto = 3.0
	Ext._unlock_inv()
	r.x.inv = {"notes": 7.0, "ksiazka": 1.0, "lisc": 14.0, "herbata": 2.0, "fiolka_stazy": 1.0, "sznur": 2.0}
	r.x.respect = 58.0
	r.x.pt = 720
	for job in ["inzynier", "biolog", "lekarz"]:
		var p: Dictionary = Game.make_passenger(job)
		Cond.place(p)
		r.passengers.append(p)
		Cond.allies().append({"pid": int(p.id), "a": "", "b": "", "look": (p.look as Dictionary).duplicate(true), "name": "", "bg": "black", "job": job, "home": "", "age": 30})
	var places: Array = Data.x.c.get("places", [])
	for i in mini(20, places.size()):
		Game.meta.x.places[places[(i * 11) % places.size()].id] = true
	var donors: Array = []
	for i in 9:
		donors.append(Game.make_passenger())
	Ext.to_cards(donors)
	Game.calc()


func _life() -> void:
	var r = Game.run
	for p in r.passengers:
		p.ticket = false
		p.stow = null
	for i in [1, 6, 11]:
		if i < r.passengers.size():
			r.passengers[i].ticket = true
	var st: Array = Data.x.c.get("stowaways", [])
	if r.passengers.size() > 4 and not st.is_empty():
		r.passengers[4].stow = st[3].id
	r.x.incidents.clear()
	r.x.kids.clear()
	for i in 3:
		Ext._spawn_incident()
	r.x.window.open = true
	for i in 3:
		Ext._spawn_flyer("bird" if i != 1 else "leaf")


func _promo() -> void:
	await save_full("ekran_tytulowy")
	await _setup()
	var r = Game.run

	# Jazda: życie w wagonie, otwarte okno, bilety, dzieci, ptaki
	r.phase = "travel"
	r.station = 2
	r.t = 6.0
	r.legDur = 400.0
	r.time = 4.0
	_life()
	main.set_tab("wagon")
	await _wait(1.6)
	await save_full("zrzut_wagon")
	travel_img = await save_scene("scena_jazda")

	# Zagrożenie za oknem
	r.x.window.threatOn = true
	r.x.window.threat = 0.75
	r.x.window.threatWorld = Data.station_at(int(r.station) + 1).world
	await _wait(0.8)
	await save_scene("scena_zagrozenie")
	r.x.window.threatOn = false
	r.x.window.threat = 0.0
	r.x.window.open = false

	# Postój na peronie
	r.legDur = 30.0
	_arrive_at(2)
	await _wait(1.4)
	await save_scene("scena_postoj")

	# Czarny przystanek
	_arrive_at(3)
	await _wait(1.8)
	await save_scene("scena_czarny_przystanek")

	# Ekwipunek z talią
	_arrive_at(1)
	await _wait(0.4)
	r.phase = "travel"
	r.legDur = 400.0
	main.set_tab("inv")
	await _wait(0.6)
	main._scroll.scroll_vertical = 520
	await _wait(0.3)
	await save_full("zrzut_talia")
	main.set_tab("wagon")

	# Demon w wagonie, potem stół i gra kartami
	r.legDur = 30.0
	_arrive_at(4)
	await _wait(1.2)
	await save_scene("scena_demon")
	await _wait(1.6)
	await press("Usiądź")
	if Game.run.demon.stage == "betrayal":
		await press("Dalej")
	await press("Niech rzuca")
	await _wait(0.9)
	if Game.run.demon.mode == "game":
		Game.run.demon.mode = "tribute"
		Game.run.demon.meat = {"accepted": true, "per": 4}
	await press("Dalej")
	await _wait(0.4)
	await save_full("zrzut_danina")
	await press("Zagraj kartami")
	await _wait(0.3)
	var cb := _find_card(main.demon)
	if cb != null:
		cb.emit_signal("pressed")
		await _wait(1.5)
	await save_full("zrzut_karty")

	await _compose_cover()
	await _compose_banner()


## Okładka 630×500: wycinek sceny ×2 i tytuł.
func _compose_cover() -> void:
	var crop := travel_img.get_region(Rect2i(84, 12, 315, 250))
	crop.resize(630, 500, Image.INTERPOLATE_NEAREST)
	await _compose(crop, Vector2i(630, 500), "okladka_630x500", 92, 0.70, true)


## Baner 960×320: pas wagonu ×2 i tytuł.
func _compose_banner() -> void:
	var crop := travel_img.get_region(Rect2i(0, 48, 480, 160))
	crop.resize(960, 320, Image.INTERPOLATE_NEAREST)
	await _compose(crop, Vector2i(960, 320), "baner_960x320", 96, 0.32, false)


func _compose(bg: Image, size: Vector2i, name: String, title_px: int, title_y: float, tagline: bool) -> void:
	var vp := SubViewport.new()
	vp.size = size
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(bg)
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.size = Vector2(size)
	vp.add_child(tr)
	var shade := ColorRect.new()
	shade.color = Color(0.043, 0.051, 0.047, 0.45)
	shade.size = Vector2(size)
	vp.add_child(shade)
	var title := Label.new()
	title.text = "Train to Hell"
	title.add_theme_font_override("font", Pal.font("gotyk"))
	title.add_theme_font_size_override("font_size", title_px)
	title.add_theme_color_override("font_color", Pal.LAMPA)
	title.add_theme_color_override("font_shadow_color", Pal.KREW)
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", int(title_px * 0.06))
	title.add_theme_color_override("font_outline_color", Pal.CZERN)
	title.add_theme_constant_override("outline_size", int(title_px * 0.08))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size = Vector2(size.x, title_px * 1.3)
	title.position = Vector2(0, size.y * title_y - title_px * 0.65)
	vp.add_child(title)
	if tagline:
		var tl := Label.new()
		tl.text = "Pociąg nie ma ostatniej stacji.\nDemon losu liczy pasażerów."
		tl.add_theme_font_override("font", Pal.font("maszyna_b"))
		tl.add_theme_font_size_override("font_size", 20)
		tl.add_theme_color_override("font_color", Pal.KARTON_3)
		tl.add_theme_color_override("font_outline_color", Pal.CZERN)
		tl.add_theme_constant_override("outline_size", 6)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.size = Vector2(size.x, 60)
		tl.position = Vector2(0, size.y * title_y + title_px * 0.6)
		vp.add_child(tl)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("PROMO ", name)
	vp.queue_free()
