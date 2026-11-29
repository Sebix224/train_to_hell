extends VBoxContainer
## Lista wierszy aktualizowana przyrostowo.
## spec = {key: String, sig: String, make: Callable -> Control, update: Callable(node) (opcjonalnie)}
## Wiersz jest budowany od nowa tylko wtedy, gdy zmieni się jego sygnatura.

var rows := {}


func _init() -> void:
	add_theme_constant_override("separation", 8)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func sync(specs: Array) -> void:
	var keep := {}
	var i := 0
	for spec in specs:
		var key: String = spec.key
		keep[key] = true
		var entry = rows.get(key)
		if entry == null or entry.sig != spec.sig:
			var node: Control = spec.make.call()
			if entry != null:
				remove_child(entry.node)
				entry.node.queue_free()
			add_child(node)
			entry = {"sig": spec.sig, "node": node}
			rows[key] = entry
		if spec.has("update"):
			spec.update.call(entry.node)
		if entry.node.get_index() != i:
			move_child(entry.node, i)
		i += 1
	for key in rows.keys():
		if not keep.has(key):
			var n: Control = rows[key].node
			remove_child(n)
			n.queue_free()
			rows.erase(key)


func clear_all() -> void:
	for key in rows.keys():
		var n: Control = rows[key].node
		remove_child(n)
		n.queue_free()
	rows.clear()
