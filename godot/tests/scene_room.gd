extends Control
## Podgląd tła lobby (scenes/train/room_view.tscn): pokój konduktora, za oknem zmieniają się światy.
## Tryb zrzutów: -- --shot=<folder>  (każdy świat za oknem jako PNG, potem wychodzi)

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
	for i in room.WORLDS.size():
		room.set_world(i)
		await get_tree().create_timer(1.3).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot.path_join("room_%d_%s.png" % [i, room.WORLDS[i]]))
		print("zapisano room ", room.WORLDS[i])
	get_tree().quit()
