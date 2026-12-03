extends Control
## Demo sceny wagonu ze sztucznym widokiem.
## Klawisze: 1–5 świat, P faza, G galeria, R nowi pasażerowie.
## Tryb zrzutów: -- --shot=<folder>  (zapisuje PNG faz, światów i galerii, potem wychodzi)
## Pomiar: -- --bench  (wypisuje średni koszt klatki sceny), -- --bench-life (to samo z rozbudową)
## Rozbudowa: -- --shot=<folder> --only=life (okna, zagrożenia, ptaki, bilety, incydenty, dzieci, karty), -- --pick=life

const StageScene = preload("res://scenes/train/stage_view.tscn")
const WORLDS := ["mosiadz", "czern1", "szklo", "czern2", "kosci"]
const PHASES := ["travel", "stop", "black", "demon", "tunnel"]

var stage
var gallery: Control
var view := {}
var rng := RandomNumberGenerator.new()
var next_id := 1
var phase_i := 0
var world_i := 0
var t := 0.0
var shot_dir := ""
var info: Label


func _ready() -> void:
	rng.seed = 2026
	set_anchors_preset(Control.PRESET_FULL_RECT)
	stage = StageScene.instantiate()
	add_child(stage)
	info = Label.new()
	info.position = Vector2(8, 4)
	info.add_theme_color_override("font_color", Color("#f0b04a"))
	add_child(info)
	gallery = _build_gallery()
	gallery.visible = false
	add_child(gallery)
	_reset_view()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot_dir = a.substr(7)
		if a == "--bench":
			_bench()
			return
		if a == "--bench-life":
			_life_view()
			_bench()
			return
		if a == "--pick":
			_pick_test()
			return
		if a == "--pick=life":
			_pick_life()
			return
		if a == "--pick=v2":
			_pick_v2()
			return
		if a == "--bench-v2":
			_v2_view("wagon")
			_bench()
			return
	if shot_dir != "":
		if "--only=actions" in OS.get_cmdline_user_args():
			_actions()
		elif "--only=life" in OS.get_cmdline_user_args():
			_life_shots()
		elif "--only=v2" in OS.get_cmdline_user_args():
			_v2_shots()
		elif "--only=tomato" in OS.get_cmdline_user_args():
			_tomato_shots()
		elif "--only=p5" in OS.get_cmdline_user_args():
			_p5_shots()
		else:
			_shots()


func _look() -> Dictionary:
	var r := rng
	var gender := "f" if r.randf() < 0.5 else "m"
	return {
		"gender": gender, "age": [0, 1, 1, 2][r.randi_range(0, 3)], "skin": r.randi_range(0, 4), "hair": r.randi_range(0, 6),
		"hairStyle": r.randi_range(0, 5), "top": r.randi_range(0, 7), "topStyle": r.randi_range(0, 3), "pants": r.randi_range(0, 5),
		"hat": r.randi_range(0, 3) if r.randf() < 0.35 else -1, "glasses": 1 if r.randf() < 0.25 else 0,
		"beard": 1 if gender == "m" and r.randf() < 0.35 else 0,
	}


func _pax(seat: int) -> Dictionary:
	var p := {"id": next_id, "look": _look(), "seat": seat, "need": false, "changedAt": 0}
	next_id += 1
	return p


func _reset_view() -> void:
	var ps: Array = []
	for s in 16:
		ps.append(_pax(s))
	for s in range(16, 22):
		ps.append(_pax(s))
	ps[5].need = true
	ps[10].need = true
	view = {
		"phase": "travel", "stationKind": "safe", "worldId": WORLDS[world_i], "travelT": 0.5, "dayT": 0.3,
		"blackout": 0.0, "demon": 0.0, "tension": 0.0, "passengers": ps,
		"vermin": [
			{"id": 900, "kind": "szczur", "u": 0.3, "v": 0.6, "vx": 0.09, "hp": 2.0, "maxHp": 3.0, "hitT": 0.0},
			{"id": 901, "kind": "gacek", "u": 0.7, "v": 0.3, "vx": -0.14, "hp": 2.0, "maxHp": 2.0, "hitT": 0.0},
			{"id": 902, "kind": "dzik", "u": 0.5, "v": 0.9, "vx": 0.05, "hp": 20.0, "maxHp": 30.0, "hitT": 0.0},
		],
		"loot": [{"id": 950, "item": "zloto", "u": 0.15, "v": 0.5, "ttl": 7.0, "maxTtl": 8.0}, {"id": 951, "item": "film", "u": 0.85, "v": 0.7, "ttl": 2.0, "maxTtl": 8.0}],
		"pet": {"kind": "cat", "mood": "hunt"}, "dim": false, "reduced": false,
	}
	stage.override_view = view


func _process(dt: float) -> void:
	t += dt
	view.dayT = fmod(t / 18.0, 1.0)
	if view.phase == "travel":
		view.travelT = 0.2 + fmod(t / 30.0, 0.6)
	for m in view.vermin:
		m.u += m.vx * dt
		if m.u < 0.0:
			m.u = 0.0
			m.vx = absf(m.vx)
		if m.u > 1.0:
			m.u = 1.0
			m.vx = -absf(m.vx)
		m.hitT = maxf(0.0, m.hitT - dt)
	for l in view.loot:
		l.ttl -= dt
		if l.ttl <= 0.0:
			l.ttl = l.maxTtl
	if view.has("x"):
		for f in view.x.flyers:
			f.u = fmod(float(f.u) + float(f.get("vx", 0.0)) * dt + 1.0, 1.0)
			f.w = clampf(float(f.w) + float(f.get("vy", 0.0)) * dt, 0.05, 0.95)
		for k in view.x.kids:
			if bool(k.sat):
				continue
			k.u = float(k.u) + float(k.vx) * dt
			if k.u < 0.02 or k.u > 0.98:
				k.vx = -float(k.vx)
				k.u = clampf(k.u, 0.02, 0.98)
	info.text = "%s · %s · klatka sceny %.2f ms · %d FPS" % [view.phase, view.worldId, stage.frame_ms, Engine.get_frames_per_second()]


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed:
		match e.keycode:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				world_i = e.keycode - KEY_1
				view.worldId = WORLDS[world_i]
			KEY_P:
				phase_i = (phase_i + 1) % PHASES.size()
				_set_phase(PHASES[phase_i])
			KEY_G:
				gallery.visible = not gallery.visible
			KEY_R:
				_reset_view()


func _set_phase(ph: String) -> void:
	view.phase = ph
	view.demon = 1.0 if ph == "demon" else 0.0
	view.tension = 0.6 if ph == "demon" else (0.6 if ph == "black" else 0.0)
	view.blackout = 1.0 if ph == "black" else 0.0
	view.pet.mood = "alert" if ph == "demon" else "idle"
	var ps: Array = view.passengers
	match ph:
		"stop":
			ps.remove_at(2)
			ps.remove_at(6)
			for s in [2, 7, 22]:
				ps.append(_pax(s))
		"black":
			for i in 3:
				ps.remove_at(rng.randi_range(0, ps.size() - 1))
			ps[0].look = ps[0].look.duplicate()
			ps[0].look.hat = 1 if int(ps[0].look.hat) < 0 else -1
			ps[0].changedAt = 7
		"demon":
			ps.remove_at(1)
			ps.remove_at(4)


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = stage.vp.get_texture().get_image()
	img.resize(960, 540, Image.INTERPOLATE_NEAREST)
	img.save_png(shot_dir.path_join(name + ".png"))
	print("zapisano ", name)


func _snap_crop(name: String, r: Rect2i, k: int) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = stage.vp.get_texture().get_image().get_region(r)
	img.resize(r.size.x * k, r.size.y * k, Image.INTERPOLATE_NEAREST)
	img.save_png(shot_dir.path_join(name + ".png"))
	print("zapisano ", name)


func _actions() -> void:
	DirAccess.make_dir_recursive_absolute(shot_dir)
	view.worldId = "szklo"
	view.vermin = []
	await _wait(5.0)
	for i in 4:
		await _snap_crop("act%d_left" % i, Rect2i(40, 140, 200, 120), 4)
		await _snap_crop("act%d_right" % i, Rect2i(236, 140, 200, 120), 4)
		await _wait(3.2)
	get_tree().quit()


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _shots() -> void:
	DirAccess.make_dir_recursive_absolute(shot_dir)
	await _wait(1.0)
	for i in WORLDS.size():
		world_i = i
		view.worldId = WORLDS[i]
		view.dayT = 0.3 if i % 2 == 0 else 0.8
		await _wait(2.6)
		await _snap("travel_" + WORLDS[i])
	world_i = 0
	view.worldId = "mosiadz"
	_set_phase("stop")
	await _wait(1.0)
	await _snap("stop_walk")
	await _wait(3.5)
	await _snap("stop_settled")
	view.worldId = "czern1"
	_set_phase("black")
	await _wait(1.0)
	view.blackout = 0.6
	await _snap("black_dim")
	view.blackout = 1.0
	await _wait(0.4)
	await _snap("black_full")
	view.blackout = 0.0
	_set_phase("travel")
	view.blackout = 0.0
	await _wait(1.5)
	await _snap("after_black")
	# zdjęcie
	var gone: Dictionary = view.passengers.pop_at(3)
	stage.override_workers[int(gone.id)] = true
	await _wait(0.25)
	await _snap("photo")
	view.worldId = "kosci"
	_set_phase("demon")
	await _wait(0.5)
	await _snap("demon_taken")
	await _wait(1.5)
	await _snap("demon")
	_set_phase("tunnel")
	view.demon = 0.0
	await _wait(1.2)
	await _snap("tunnel")
	_set_phase("travel")
	view.worldId = "szklo"
	await _wait(8.0)
	await _snap("travel_actions_a")
	await _wait(5.0)
	await _snap("travel_actions_b")
	gallery.visible = true
	await _wait(0.3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shot_dir.path_join("gallery.png"))
	print("zapisano gallery")
	get_tree().quit()


func _pick_test() -> void:
	view.vermin = [{"id": 900, "kind": "szczur", "u": 0.5, "v": 0.5, "vx": 0.0, "hp": 3.0, "maxHp": 3.0, "hitT": 0.0}]
	await _wait(0.5)
	var tr = stage.train
	var need_e = null
	for id in tr.crowd.map:
		if tr.crowd.map[id].need:
			need_e = tr.crowd.map[id]
			break
	var checks := {
		"loot": tr.pick(Vector2(tr.map_u(0.15), tr.map_v(0.5) - 8)),
		"vermin": tr.pick(Vector2(tr.map_u(0.5), tr.map_v(0.5) - 4)),
		"pet": tr.pick(Vector2(tr.pet_x, 244)),
		"car": tr.pick(Vector2(240, 80)),
		"need": tr.pick(need_e.pos + Vector2(9, -32)) if need_e != null else {},
		"hover": tr.hover(need_e.pos + Vector2(0, -10)) if need_e != null else -2,
		"floor": stage.floor_to_logical(0.5, 0.5),
	}
	print("PICK ", checks)
	get_tree().quit()


func _bench() -> void:
	await _wait(1.0)
	var total := 0.0
	var n := 0
	var worst := 0.0
	for i in 600:
		await get_tree().process_frame
		total += stage.frame_ms
		worst = maxf(worst, stage.frame_ms)
		n += 1
		if i == 200:
			_set_phase("stop")
		if i == 400:
			_set_phase("black")
	print("BENCH klatka sceny: średnio %.3f ms, maks %.3f ms, FPS %d" % [total / n, worst, Engine.get_frames_per_second()])
	get_tree().quit()


# ---------- galeria ----------


func _build_gallery() -> Control:
	var root := ColorRect.new()
	root.color = Color("#14241f")
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var grid := VBoxContainer.new()
	grid.position = Vector2(12, 12)
	root.add_child(grid)
	var row1 := HBoxContainer.new()
	grid.add_child(row1)
	var looks: Array = []
	for i in 9:
		looks.append(_look())
	for L in looks:
		row1.add_child(_tr(Sprites.portrait(L, 80)))
	row1.add_child(_tr(Sprites.portrait(looks[0], 80, true)))
	row1.add_child(_tr(Sprites.portrait(looks[1], 80, true)))
	var row2 := HBoxContainer.new()
	grid.add_child(row2)
	for id in ["kartki", "gwozdzie", "sprezyny", "plyty", "kable", "ubrania", "pieniadze", "zloto", "film", "mieso", "osobliwosci", "proteza", "organ", "czesci", "drugi_bilet", "echa"]:
		row2.add_child(_tr(Sprites.item_icon(id, 40)))
	var row3 := HBoxContainer.new()
	grid.add_child(row3)
	for k in ["cat", "dog", "rabbit"]:
		row3.add_child(_tr(Sprites.pet(k, 72, 0)))
		for pose in ["walk1", "sit", "sleep"]:
			var tx: Texture2D = Sprites.pet_tex(k, pose)
			var r := _tr(tx)
			r.custom_minimum_size = Vector2(78, 60)
			row3.add_child(r)
	var row4 := HBoxContainer.new()
	grid.add_child(row4)
	for m in ["calm", "grin", "angry"]:
		row4.add_child(_tr(Sprites.demon(132, m)))
	var dm := _tr(Sprites.demon_full("grin"))
	dm.custom_minimum_size = Vector2(76, 178) * 0.75
	row4.add_child(dm)
	row4.add_child(_tr(Sprites.body({}, 130)))
	row4.add_child(_tr(Sprites.body({"prawa_reka": "lost", "lewa_noga": "proteza", "watroba": "lost", "pluco": "proteza"}, 130)))
	var row5 := HBoxContainer.new()
	grid.add_child(row5)
	var sheet := _tr(Sprites.tex(_pose_sheet(looks.slice(0, 3))))
	sheet.custom_minimum_size = sheet.texture.get_size() * 2.0
	row5.add_child(sheet)
	return root


func _tr(tx: Texture2D) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tx
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = tx.get_size() if tx.get_width() > 50 else Vector2(40, 40)
	return r


## Arkusz póz: kolejne kombinacje części dla kilku wyglądów.
func _pose_sheet(looks: Array) -> Image:
	var combos := [
		["FL:still", "FT", "FA:rest", "H:front:o:n", false],
		["FL:kickA", "FT", "FA:wave", "H:l:o:o", false],
		["FL:lift", "FT", "FA:read", "H:front:d:n", false],
		["FL:still", "FT", "FA:stretch", "H:front:c:n", false],
		["FL:still", "FT", "FA:face", "H:r:c:y", false],
		["FL:still", "FT", "FA:hat", "H:back:o:n", false],
		["SL:still", "ST", "SA:rest", "H:P:o:n", false],
		["SL:still", "ST", "SA:wave", "H:P:o:o", true],
		["SL:kickA", "ST", "SA:read", "H:P:d:n", false],
		["SL:lift", "ST", "SA:watch", "H:r:o:n", false],
		["SL:stand", "ST", "SA:pole", "H:P:w:n", false],
		["SL:walkA", "ST", "SA:swing", "H:P:o:n", false],
		["SL:walkC", "ST", "SA:swingB", "H:P:o:n", true],
		["SL:still", "ST", "SA:stretch", "H:back:o:n", false],
	]
	var cw := 34
	var ch := 64
	var out := Image.create(cw * combos.size(), ch * looks.size(), false, Image.FORMAT_RGBA8)
	out.fill(Color("#27443c"))
	for li in looks.size():
		for ci in combos.size():
			var c: Array = combos[ci]
			var flip: bool = c[4]
			var anchor := Vector2i(ci * cw + 17, li * ch + 40)
			var order: Array = [c[0], c[1], c[2], c[3]] if c[0].begins_with("FL") else [c[0], c[1], c[3], c[2]]
			for key in order:
				var p: Dictionary = Sprites.fig_part(looks[li], key)
				var im: Image = p.tex.get_image()
				var off: Vector2 = p.off
				var body_flip: bool = flip and not (key.begins_with("H:") and not key.begins_with("H:P"))
				if body_flip:
					im.flip_x()
					off = Vector2(-off.x - im.get_width(), off.y)
				out.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), anchor + Vector2i(off))
	return out


# ---------- rozbudowa: życie w wagonie ----------


func _life_view() -> void:
	view.worldId = "mosiadz"
	view.vermin = []
	view.loot = []
	var ps: Array = view.passengers
	ps[0].ticket = true
	ps[5].ticket = true
	ps[7].stow = true
	ps[9].drunk = true
	ps[12].fight = true
	ps[14].fight = true
	ps[2].traitorHint = true
	ps[17].ticket = true
	view["x"] = {
		"window": {"open": false, "threat": 0.0, "threatWorld": "mosiadz", "attack": 0.0},
		"flyers": [
			{"id": 701, "kind": "bird", "u": 0.3, "w": 0.35, "vx": 0.08, "vy": 0.0},
			{"id": 702, "kind": "leaf", "u": 0.55, "w": 0.45, "vx": -0.05, "vy": 0.05},
			{"id": 703, "kind": "leaf", "u": 0.72, "w": 0.3, "vx": 0.04, "vy": 0.04},
			{"id": 704, "kind": "bird", "u": 0.85, "w": 0.25, "vx": -0.1, "vy": 0.0},
		],
		"kids": [
			{"id": 801, "u": 0.32, "vx": 0.22, "sat": false},
			{"id": 802, "u": 0.66, "vx": -0.26, "sat": false},
		],
		"respect": 42.0, "pt": 120,
	}


func _life_shots() -> void:
	DirAccess.make_dir_recursive_absolute(shot_dir)
	_life_view()
	stage.train.life.last_click = 1
	await _wait(1.2)
	await _snap("life_overview")
	await _snap_crop("life_crop_left", Rect2i(40, 140, 200, 120), 4)
	await _snap_crop("life_crop_right", Rect2i(236, 140, 200, 120), 4)
	# zagrożenie w połowie i tuż przy szybie, dla każdego świata
	view.x.window.threat = 0.5
	await _wait(0.4)
	await _snap_crop("threat05_mosiadz", Rect2i(120, 20, 140, 140), 4)
	for w in WORLDS:
		view.worldId = w
		view.x.window.threatWorld = w
		view.x.window.threat = 1.0
		await _wait(0.9)
		await _snap_crop("threat1_" + w, Rect2i(120, 20, 140, 140), 4)
	view.worldId = "szklo"
	view.x.window.threat = 0.0
	# otwarte okno: opuszczona szyba, zasłony, wiatr
	stage.train.life.last_click = 2
	view.x.window.open = true
	await _wait(1.6)
	await _snap("window_open")
	await _snap_crop("window_open_crop", Rect2i(220, 20, 140, 140), 4)
	# atak przy otwartym oknie
	view.x.window.threatWorld = "kosci"
	view.x.window.threat = 1.0
	view.x.window.attack = 1.0
	await _wait(0.12)
	await _snap("attack_open")
	view.x.window.attack = 0.0
	view.x.window.threat = 0.0
	await _wait(0.4)
	# łupnięcie w zamkniętą szybę
	view.x.window.open = false
	await _wait(0.8)
	view.x.window.threatWorld = "czern1"
	view.x.window.threat = 1.0
	view.x.window.attack = 1.0
	await _wait(0.15)
	await _snap("attack_closed")
	view.x.window.attack = 0.0
	view.x.window.threat = 0.0
	# dziecko siada
	view.x.kids[0].sat = true
	await _wait(0.3)
	await _snap("kid_sit")
	# galeria kart i ikon
	gallery.visible = false
	var cards := _cards_gallery()
	add_child(cards)
	await _wait(0.3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shot_dir.path_join("cards.png"))
	print("zapisano cards")
	get_tree().quit()


func _cards_gallery() -> Control:
	var root := ColorRect.new()
	root.color = Color("#14241f")
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var v := VBoxContainer.new()
	v.position = Vector2(12, 12)
	root.add_child(v)
	var row := HBoxContainer.new()
	v.add_child(row)
	var names := ["Hiacynta Tarnowska", "Brat Lumen", "Gustaw Nowicki", "Panna Odwrotna", "Ziro Nieskończone", "Łucja Marcinik", "Świętopełk Żółć"]
	var facs := ["woda", "ogien", "ziemia", "powietrze", "blyskawica", "lod", "lawa"]
	for i in 7:
		var c := {"cid": i + 1, "name": names[i], "look": _look(), "age": [7, 23, 41, 66, 88, 119, 35][i], "faction": facs[i], "poison": 1 if i == 3 else 0}
		row.add_child(_tr(Sprites.card(c, 144)))
	var row2 := HBoxContainer.new()
	v.add_child(row2)
	for id in ["notes", "ksiazka", "lisc", "herbata", "szklo", "fiolka", "plyn", "fiolka_stazy", "sznur", "butelka", "pt", "szacunek"]:
		row2.add_child(_tr(Sprites.item_icon(id, 48)))
	var row3 := HBoxContainer.new()
	v.add_child(row3)
	for f in facs:
		row3.add_child(_tr(Sprites.faction_icon(f, 36)))
	row3.add_child(_tr(Sprites.card({"name": "X", "look": _look(), "age": 50, "faction": "woda"}, 48)))
	for k in 4:
		row3.add_child(_tr(Sprites.kid_tex(800 + k, k % 2, k > 1)))
	return root


func _pick_life() -> void:
	_life_view()
	await _wait(0.6)
	var tr = stage.train
	var life = tr.life
	var res := {}
	var k0: Dictionary = view.x.kids[0]
	res["kid"] = tr.pick(Vector2(life.kid_x(k0), life.kid_feet(k0) - 8))
	var f0: Dictionary = view.x.flyers[0]
	res["flyer"] = tr.pick(life.flyer_pos(f0))
	for flag in ["ticket", "stow", "drunk", "fight"]:
		var e = null
		for id in tr.crowd.map:
			var pe = tr.crowd.map[id]
			if pe.get(flag):
				e = pe
				break
		if e == null:
			res[flag] = "brak"
			continue
		var at: Vector2 = e.pos + Vector2(0, -10)
		if flag == "ticket":
			at = e.pos + Vector2(-8, -32)
		elif flag == "stow":
			at = e.pos + Vector2(0, -44)
		res[flag] = tr.pick(at)
	res["window_travel"] = tr.pick(Vector2(186, 34 + 114 - 6))
	res["window_upper_is_car"] = tr.pick(Vector2(186, 70))
	view.phase = "stop"
	await _wait(0.1)
	res["window_stop"] = tr.pick(Vector2(186, 34 + 114 - 6))
	print("PICK_LIFE ", res)
	get_tree().quit()


# ---------- wersja 0.2: miejsca, niebo, efekty ----------


func _v2_view(location: String) -> void:
	view["v2"] = {
		"location": location, "wagon": 1, "wagons": 3, "punching": [],
		"sky": {"sun": {"x": 0.28, "y": 0.25, "on": true}, "moon": {"x": 0.78, "y": 0.2, "on": false}},
		"faint": 0.0, "illness": "", "ill": 0.0, "petKind": "cat", "mech": false, "drone": 0.0,
	}


## Losowy pomidor: kolejne stacje, zrzut pierwszych dwóch z pomidorem i jednej bez.
func _tomato_shots() -> void:
	DirAccess.make_dir_recursive_absolute(shot_dir)
	_v2_view("wagon")
	view.vermin = []
	var have := 0
	var miss := 0
	for k in range(1, 30):
		view.station = k
		await _wait(0.2)
		var tv = stage.train
		var on: bool = tv.tomato_pos.x >= 0.0
		print("stacja %d pomidor=%s %s" % [k, str(on), str(tv.tomato_pos)])
		if on and have < 2:
			have += 1
			await _snap("tomato_%d" % k)
			var p: Vector2 = tv.tomato_pos
			await _snap_crop("tomato_%d_zoom" % k, Rect2i(int(p.x) - 30, int(p.y) - 24, 60, 32), 6)
		elif not on and miss < 1:
			miss += 1
			await _snap("tomato_none_%d" % k)
	get_tree().quit()


func _v2_shots() -> void:
	DirAccess.make_dir_recursive_absolute(shot_dir)
	_v2_view("wagon")
	view.vermin = []
	await _wait(1.0)
	# paleta: każdy świat ze słońcem (w kościach rozbitym) i nocą z księżycem
	for i in WORLDS.size():
		view.worldId = WORLDS[i]
		view.v2.sky.sun.on = true
		view.v2.sky.moon.on = false
		await _wait(1.4)
		await _snap("v2_day_" + WORLDS[i])
	view.worldId = "szklo"
	view.v2.sky.sun.on = false
	view.v2.sky.moon.on = true
	await _wait(1.2)
	await _snap("v2_night_szklo")
	view.v2.sky.moon.on = false
	view.v2.sky.sun = {"x": 0.45, "y": 0.2, "on": true, "broken": true}
	await _wait(1.2)
	await _snap_crop("v2_sun_broken", Rect2i(150, 30, 180, 80), 4)
	# paski kasowania, mechaniczny pies, dron
	var ids: Array = []
	for p in view.passengers:
		if int(p.seat) in [0, 5, 9]:
			ids.append(int(p.id))
	view.v2.punching = [{"pid": ids[0], "frac": 0.2}, {"pid": ids[1], "frac": 0.6}, {"pid": ids[2], "frac": 0.95}]
	view.v2.mech = true
	view.v2.drone = 0.45
	await _wait(1.0)
	await _snap("v2_wagon_fx")
	await _snap_crop("v2_punch_crop", Rect2i(40, 120, 220, 110), 4)
	view.v2.punching = []
	view.v2.drone = 0.0
	# demon w ciemnym fiolecie
	view.worldId = "kosci"
	_set_phase("demon")
	await _wait(1.2)
	await _snap("v2_demon")
	_set_phase("travel")
	view.demon = 0.0
	view.v2.mech = false
	# miejsca
	view.worldId = "mosiadz"
	view.v2.sky.sun = {"x": 0.5, "y": 0.3, "on": true}
	view.v2.location = "pokoj"
	await _wait(1.2)
	await _snap("v2_room")
	view.v2.location = "toaleta"
	await _wait(0.8)
	await _snap("v2_toilet")
	for ill in ["oparzenia", "bezsennosc", "goraczka", "mdlosci"]:
		view.v2.illness = ill
		view.v2.ill = 1.0
		await _wait(1.6)
		await _snap_crop("v2_mirror_" + ill, Rect2i(196, 30, 90, 110), 4)
	await _snap("v2_toilet_ill")
	view.v2.illness = ""
	view.v2.ill = 0.0
	view.v2.location = "wagon"
	await _wait(1.2)
	view.v2.faint = 0.55
	await _wait(0.3)
	await _snap("v2_faint_half")
	view.v2.faint = 0.95
	await _wait(0.3)
	await _snap("v2_faint_full")
	view.v2.faint = 0.0
	view.v2.illness = "goraczka"
	view.v2.ill = 0.8
	await _wait(1.5)
	await _snap("v2_ill_fever")
	view.v2.illness = ""
	view.v2.ill = 0.0
	# galeria 0.2
	var gal := _v2_gallery()
	add_child(gal)
	await _wait(0.3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shot_dir.path_join("v2_gallery.png"))
	print("zapisano v2_gallery")
	get_tree().quit()


func _v2_gallery() -> Control:
	var root := ColorRect.new()
	root.color = Color("#211d2b")
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var v := VBoxContainer.new()
	v.position = Vector2(12, 12)
	root.add_child(v)
	var r1 := HBoxContainer.new()
	v.add_child(r1)
	r1.add_child(_tr(Sprites.cursor_texture()))
	for w in WORLDS:
		for n in [1, 5, 20]:
			if n == 1 or w == "kosci" or w == "szklo":
				r1.add_child(_tr(Sprites.banknote("%s_%d" % [w, n], 128)))
	var r2 := HBoxContainer.new()
	v.add_child(r2)
	for k in ["", "burn", "pale", "fever", "sick"]:
		var t := _tr(Sprites.reflection(k))
		t.custom_minimum_size = Vector2(88, 112)
		r2.add_child(t)
	for f in 2:
		var m := _tr(Sprites.mechdog_tex(f, f == 1))
		m.custom_minimum_size = Vector2(78, 60)
		r2.add_child(m)
		var d := _tr(Sprites.drone_tex(f))
		d.custom_minimum_size = Vector2(64, 32)
		r2.add_child(d)
	for pose in ["walk0", "sit", "sleep"]:
		var c := _tr(Sprites.pet_tex("dog", pose))
		c.custom_minimum_size = Vector2(78, 60)
		r2.add_child(c)
	var r3 := HBoxContainer.new()
	v.add_child(r3)
	var looks: Array = []
	for i in 8:
		looks.append(_look())
	for L in looks:
		r3.add_child(_tr(Sprites.portrait(L, 80)))
	var r4 := HBoxContainer.new()
	v.add_child(r4)
	for id in ["kartki", "gwozdzie", "kable", "ubrania", "pieniadze", "zloto", "film", "mieso", "osobliwosci", "proteza", "organ", "fiolka", "lisc", "butelka", "pt", "szacunek"]:
		r4.add_child(_tr(Sprites.item_icon(id, 40)))
	var r5 := HBoxContainer.new()
	v.add_child(r5)
	var facs := ["woda", "ogien", "ziemia", "powietrze", "blyskawica", "lod", "lawa"]
	for i in 7:
		r5.add_child(_tr(Sprites.card({"name": "Karta %d" % i, "look": _look(), "age": 20 + i * 9, "faction": facs[i]}, 96)))
	for m in ["calm", "grin", "angry"]:
		r5.add_child(_tr(Sprites.demon(110, m)))
	return root


func _pick_v2() -> void:
	_v2_view("pokoj")
	await _wait(0.4)
	var tr = stage.train
	var Art = preload("res://scenes/train/world_art.gd")
	var res := {}
	res["bed"] = tr.pick(Art.ROOM_BED.get_center())
	res["journal"] = tr.pick(Art.ROOM_JOURNAL.get_center())
	res["coco"] = tr.pick(Art.ROOM_PET.get_center())
	res["room_door_r"] = tr.pick(Art.DOOR_R.get_center())
	res["room_door_l"] = tr.pick(Art.DOOR_L.get_center())
	view.v2.location = "toaleta"
	await _wait(0.2)
	res["mirror"] = tr.pick(Art.TOILET_MIRROR.get_center())
	res["cabinet"] = tr.pick(Art.TOILET_CABINET.get_center())
	res["wc_door_l"] = tr.pick(Art.DOOR_L.get_center())
	res["wc_door_r"] = tr.pick(Art.DOOR_R.get_center())
	view.v2.location = "wagon"
	view.v2.wagon = 0
	await _wait(0.2)
	res["w0_door_l"] = tr.pick(Vector2(23, 60))
	res["w0_door_r"] = tr.pick(Art.DOOR_R.get_center())
	view.v2.wagon = 2
	await _wait(0.2)
	res["w2_door_r"] = tr.pick(Art.DOOR_R.get_center())
	res["w2_door_l"] = tr.pick(Vector2(23, 60))
	print("PICK_V2 ", res)
	get_tree().quit()


# ---------------------------------------------------------------- Prompt 5: „!”, okno na klik, hover, energia z biletu

func _snap_full(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(shot_dir.path_join(name + ".png"))
	print("zapisano ", name)


func _p5_shots() -> void:
	DirAccess.make_dir_recursive_absolute(shot_dir)
	_life_view()
	_v2_view("wagon")
	var ps: Array = view.passengers
	ps[3].exclaim = true
	ps[7].exclaim = true     # razem z „?” gapowicza
	ps[11].exclaim = true
	await _wait(1.0)
	var tv = stage.train
	var errs := []
	# trafienia: „!” przed biletem i postacią, cała szyba okna
	for pid in [ps[3].id, ps[11].id]:
		var e = tv.crowd.entry(int(pid))
		if e == null:
			errs.append("brak pasażera %d" % int(pid))
			continue
		var c: Vector2 = tv.crowd.exclaim_pos(e) + Vector2(4, 6)
		var h: Dictionary = tv.pick(c)
		if String(h.type) != "exclaim" or int(h.id) != int(pid):
			errs.append("„!” nie trafia: %s" % str(h))
	var hw: Dictionary = tv.pick(Vector2(186, 70))
	if String(hw.type) != "window":
		errs.append("szyba nie daje trafienia window: %s" % str(hw))
	print("P5_PICK ", "OK" if errs.is_empty() else str(errs))
	await _snap("p5_exclaim")
	var e3 = tv.crowd.entry(int(ps[3].id))
	if e3 != null:
		var q: Vector2 = tv.crowd.exclaim_pos(e3)
		await _snap_crop("p5_exclaim_zoom", Rect2i(int(q.x) - 30, int(q.y) - 8, 70, 60), 6)
	# hover: okno, „!”, znalezisko
	view.loot = [{"id": 960, "item": "sprezyny", "u": 0.42, "v": 0.55, "ttl": 7.0, "maxTtl": 8.0}]
	tv.hover_hit = {"type": "window", "id": 1}
	await _wait(0.3)
	await _snap("p5_hover_window")
	tv.hover_hit = {"type": "exclaim", "id": int(ps[11].id)}
	await _wait(0.2)
	await _snap("p5_hover_exclaim")
	tv.hover_hit = {"type": "loot", "id": 960}
	await _wait(0.2)
	await _snap("p5_hover_loot")
	tv.hover_hit = {}
	# okno otwarte po kliknięciu (drugie okno)
	tv.life.last_click = 1
	view.x.window.open = true
	await _wait(1.4)
	await _snap("p5_window_open")
	await _snap_crop("p5_window_open_zoom", Rect2i(150, 28, 130, 130), 4)
	view.x.window.open = false
	# energia życiowa z biletu: „+1 s” i iskra do kasownika
	await _wait(0.8)
	var e5 = tv.crowd.entry(int(ps[5].id))
	var from := Vector2(200, 180)
	if e5 != null:
		from = e5.pos + Vector2(-8, -30)
	stage._mouse_l = Vector2(360, 70)
	stage._on_gain({"source": "energy", "item": "energia", "n": 1, "x": from.x, "y": from.y})
	await _wait(0.18)
	await _snap_full("p5_energy_full")
	await _snap("p5_energy_scene")
	await _wait(0.3)
	await _snap("p5_energy_arrive")
	get_tree().quit()
