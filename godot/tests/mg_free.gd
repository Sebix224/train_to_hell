extends Control
## Sprawdza, że usunięcie gry w trakcie animacji nie sypie błędami (np. gdy UI zamyka stół demona).


func _ready() -> void:
	for id in ["dice", "highlow", "oczko", "koperty", "bilety"]:
		var g := Minigames.create(id, {"stake": {"kind": "life", "label": "Życie"}})
		add_child(g)
		await get_tree().create_timer(0.15).timeout
		var all := []
		_buttons(g, all)
		if not all.is_empty():
			all[0].pressed.emit()
		await get_tree().create_timer(0.1).timeout
		g.queue_free()
		await get_tree().create_timer(1.2).timeout
		print("usunięto w trakcie: ", id)
	get_tree().quit()


func _buttons(n: Node, out: Array) -> void:
	for ch in n.get_children():
		if ch is Button and not ch.disabled:
			out.append(ch)
		_buttons(ch, out)
