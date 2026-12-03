extends Control
## Podgląd banknotów z różnych światów (przystanki, światy pasażerów, dalekie `far…`) i miniatur przystanków.
## Tryb zrzutów: -- --shot=<folder>  (zapisuje banknotes.png, banknotes_big.png, stations.png i wychodzi)

const STATIONS := ["mosiadz", "czern1", "szklo", "czern2", "kosci"]
const PASSENGER := ["zwykly", "sol", "przyplyw", "noc", "archiwum", "popiol", "ul", "cisza"]
const FAR := ["far4821", "far77", "far1309", "far90210", "far5", "far31337"]


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var shot := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.substr(7)
	_bg()
	_grid_notes(144)
	if shot == "":
		return
	DirAccess.make_dir_recursive_absolute(shot)
	await _save(shot.path_join("banknotes.png"))
	_clear()
	_bg()
	_grid_big()
	await _save(shot.path_join("banknotes_big.png"))
	_clear()
	_bg()
	_grid_stations()
	await _save(shot.path_join("stations.png"))
	get_tree().quit()


func _bg() -> void:
	var c := ColorRect.new()
	c.color = Pal.SCIANA_2
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(c)


func _clear() -> void:
	for ch in get_children():
		ch.queue_free()
	await get_tree().process_frame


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


func _grid_notes(size: int) -> void:
	var ids := []
	for w in STATIONS:
		ids.append("%s_%d" % [w, [1, 5, 20][ids.size() % 3]])
	for w in PASSENGER:
		ids.append("%s_%d" % [w, [5, 1, 20][ids.size() % 3]])
	for w in FAR:
		ids.append("%s_%d" % [w, [20, 5, 1][ids.size() % 3]])
	var x := 16
	var y := 16
	for id in ids:
		_tex(Sprites.banknote(id, size), Vector2(x, y), id)
		x += size + 12
		if x + size > 1260:
			x = 16
			y += size / 2 + 34


func _grid_big() -> void:
	var ids := ["sol_20", "ul_5", "noc_1", "przyplyw_20", "far4821_5", "far1309_20"]
	var x := 16
	var y := 16
	for id in ids:
		_tex(Sprites.banknote(id, 384), Vector2(x, y), id)
		x += 400
		if x + 384 > 1260:
			x = 16
			y += 230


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
