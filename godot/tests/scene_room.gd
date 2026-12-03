extends Control
## Podgląd tła lobby (scenes/train/room_view.tscn): pokój konduktora, za oknem zmieniają się światy.
## Tryb zrzutów: -- --shot=<folder>  (każdy świat za oknem jako PNG, potem wychodzi)
## -- --shot=<folder> --pets: śpiący zwierzak gracza (kot, pies, królik) w lobby i w pokoju w grze (z „Zzz” i oddechem)

const RoomScene = preload("res://scenes/train/room_view.tscn")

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
			for pose in ["walk0", "walk1", "sit", "sleep", "sleep_flip"]:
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
