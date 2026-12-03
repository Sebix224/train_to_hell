extends Control
## Podgląd tła lobby (scenes/train/room_view.tscn): pokój konduktora, za oknem zmieniają się światy.
## Tryb zrzutów: -- --shot=<folder>  (każdy świat za oknem jako PNG, potem wychodzi)
## -- --shot=<folder> --pets: śpiący zwierzak gracza (kot, pies, królik) w lobby i w pokoju w grze (z „Zzz” i oddechem)
## -- --shot=<folder> --p4: pokój 3×3 (Prompt 4): zwierzak na łóżku z główką w dole i w górze (lewo/prawo),
##    kartki do znalezienia w pokoju, na podłodze wagonu i lecąca za otwartym oknem

const RoomScene = preload("res://scenes/train/room_view.tscn")
const Art = preload("res://scenes/train/world_art.gd")

var room


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	room = RoomScene.instantiate()
	add_child(room)
	var shot := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.substr(7)
	if shot == "":
		return
	DirAccess.make_dir_recursive_absolute(shot)
	if "--petsheet" in OS.get_cmdline_user_args():
		# wszystkie pozy trzech gatunków (×5) na ciemnym tle
		room.visible = false
		var bg := ColorRect.new()
		bg.color = Color("#1a1622")
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
		var grid := GridContainer.new()
		grid.columns = 5
		grid.position = Vector2(40, 40)
		add_child(grid)
		for kind in ["cat", "dog", "rabbit"]:
			for pose in ["walk0", "walk1", "sit", "sleep", "rest_l", "rest_r"]:
				var tr := TextureRect.new()
				tr.texture = Sprites.pet_tex(kind, pose.trim_suffix("_flip"), pose.ends_with("_flip"))
				tr.custom_minimum_size = Vector2(26, 20) * 5
				tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				grid.add_child(tr)
		await get_tree().create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot.path_join("pet_sheet.png"))
		print("zapisano pet_sheet")
		get_tree().quit()
		return
	if "--p4" in OS.get_cmdline_user_args():
		await _p4(shot)
		get_tree().quit()
		return
	if "--pets" in OS.get_cmdline_user_args():
		for kind in ["cat", "dog", "rabbit"]:
			room.set_pet(kind)
			room.train.still = true
			await get_tree().create_timer(0.4).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(shot.path_join("lobby_pet_%s.png" % kind))
			room.train.still = false
			await get_tree().create_timer(0.9).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(shot.path_join("game_room_pet_%s.png" % kind))
			print("zapisano pet ", kind)
		get_tree().quit()
		return
	for i in room.WORLDS.size():
		room.set_world(i)
		await get_tree().create_timer(1.3).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot.path_join("room_%d_%s.png" % [i, room.WORLDS[i]]))
		print("zapisano room ", room.WORLDS[i])
	get_tree().quit()


func _save(shot: String, name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shot.path_join(name + ".png"))
	print("zapisano ", name)


## Ustawia czas sceny tak, żeby zwierzak miał daną pozę (sleep | rest_l | rest_r), i robi zrzut.
func _pose_shot(shot: String, name: String, pose: String) -> void:
	var t: float = float({"sleep": 1.0, "rest_l": 4.8, "rest_r": 5.6}[pose])
	for i in 3:
		room.train.time = t
		await get_tree().process_frame
	room.train.time = t
	await _save(shot, name)


func _p4(shot: String) -> void:
	room.set_world(0)
	for kind in ["cat", "dog", "rabbit"]:
		room.set_pet(kind)
		# lobby: zwierzak zawsze może się rozglądać
		room.train.still = true
		await get_tree().create_timer(0.3).timeout
		await _pose_shot(shot, "p4_lobby_%s_sleep" % kind, "sleep")
		await _pose_shot(shot, "p4_lobby_%s_up_l" % kind, "rest_l")
		await _pose_shot(shot, "p4_lobby_%s_up_r" % kind, "rest_r")
	# pokój w grze: gracz bezczynny, na stole i łóżku leżą kartki
	room.set_pet("cat")
	room.train.still = false
	room.view.v2.idle = 12.0
	room.view.v2.pickups = [{"id": 1, "where": "room"}, {"id": 2, "where": "room"}]
	await get_tree().create_timer(0.4).timeout
	await _pose_shot(shot, "p4_game_room_notes", "rest_l")
	room.view.v2.idle = 0.0
	await _pose_shot(shot, "p4_game_room_busy", "rest_l")
	var tr = room.train
	print("PICK stół=", tr.pick(Vector2(286, 157)), " łóżko-kartka=", tr.pick(Vector2(92, 178)),
		" zwierzak=", tr.pick(Art.ROOM_PET.get_center()), " łóżko=", tr.pick(Vector2(70, 196)), " dziennik=", tr.pick(Art.ROOM_JOURNAL.get_center()))
	# wagon: kartki na podłodze i kartka lecąca przez otwarte okno
	room.view.v2.location = "wagon"
	room.view.v2.pickups = [{"id": 3, "where": "wagon", "u": 0.3, "v": 0.6}, {"id": 4, "where": "stop", "u": 0.7, "v": 0.35}]
	room.view["x"] = {"window": {"open": true, "threat": 0.0, "threatWorld": "", "attack": 0.0},
		"flyers": [{"id": 5, "kind": "note", "u": 0.45, "w": 0.4, "vx": 0.1, "vy": 0.05, "ttl": 6.0},
			{"id": 6, "kind": "leaf", "u": 0.6, "w": 0.5, "vx": -0.1, "vy": 0.05, "ttl": 6.0}],
		"kids": [], "respect": 30.0, "pt": 0}
	await get_tree().create_timer(0.6).timeout
	await _save(shot, "p4_wagon_notes")
	var tv = room.train
	print("PICK wagon-kartka=", tv.pick(tv.floor_to_logical(0.3, 0.6) + Vector2(0, -4)))
