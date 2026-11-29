extends Control
## Test sceny na żywej logice (Game + Ext): przewija grę i rysuje widok, wypisuje liczniki elementów rozbudowy.

const StageScene = preload("res://scenes/train/stage_view.tscn")
var stage


func _ready() -> void:
	Save.enabled = false
	Rng.set_seed(7)
	stage = StageScene.instantiate()
	add_child(stage)
	Game.meta = Game.new_meta()
	Game.start_run({"pet": "dog"})
	var seen := {"ticket": 0, "stow": 0, "drunk": 0, "fight": 0, "kids": 0, "flyers": 0, "threat": 0.0, "pick": {}}
	for i in 1800:
		Game.tick(0.1)
		if Game.run.phase != "travel" and Game.run.phase != "stop" and Game.run.phase != "black":
			Game.run.phase = "travel"
			Game.run.demon = null
		if i == 100:
			Ext.toggle_window(2)
		await get_tree().process_frame
		var v: Dictionary = Game.view()
		for p in v.passengers:
			for f in ["ticket", "stow", "drunk", "fight"]:
				if p.get(f, false):
					seen[f] += 1
		seen.kids = maxi(seen.kids, v.x.kids.size())
		seen.flyers = maxi(seen.flyers, v.x.flyers.size())
		seen.threat = maxf(seen.threat, float(v.x.window.threat))
		var h: Dictionary = stage.train.pick(Vector2(240, 200))
		seen.pick[String(h.type)] = true
	print("LIVE ", seen, " klatka ", stage.frame_ms, " ms")
	get_tree().quit()
