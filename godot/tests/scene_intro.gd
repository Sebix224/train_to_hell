extends Control
## Podgląd intra (scenes/train/intro_view.tscn). Bez argumentów gra całość i wychodzi po `finished`.
## Tryb zrzutów: -- --shot=<folder>  (kilka chwil intra jako PNG, potem wychodzi)

const IntroScene = preload("res://scenes/train/intro_view.tscn")
const MOMENTS := [2.0, 6.0, 10.5, 13.4, 15.2, 17.45, 18.6, 21.0, 24.0]

var intro


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	intro = IntroScene.instantiate()
	add_child(intro)
	var shot := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.substr(7)
	if shot == "":
		intro.finished.connect(func(): print("INTRO koniec po %.1f s" % intro.t); get_tree().quit())
		return
	DirAccess.make_dir_recursive_absolute(shot)
	intro.set_process(false)
	for m in MOMENTS:
		intro.seek(m)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img: Image = intro.vp.get_texture().get_image()
		img.resize(960, 540, Image.INTERPOLATE_NEAREST)
		img.save_png(shot.path_join("intro_%05.2f.png" % m))
		print("zapisano intro ", m)
	get_tree().quit()
