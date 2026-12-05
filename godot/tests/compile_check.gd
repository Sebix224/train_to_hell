extends Node
## Kompilacja wszystkich skryptów gry (autoload, sceny, testy). Testy logiki nie ładują skryptów interfejsu,
## więc błąd w nich (np. typ zmiennej) wyszedłby dopiero w grze. Bez okna:
## Godot --headless --path . res://tests/compile_check.tscn   →   WYNIK: OK

var errors := 0
var checked := 0


func _ready() -> void:
	for dir in ["res://autoload", "res://scenes", "res://tests"]:
		_scan(dir)
	print("WYNIK: %s (%d skryptów, %d błędów)" % ["OK" if errors == 0 else "BŁĘDY", checked, errors])
	get_tree().quit(1 if errors > 0 else 0)


func _scan(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for sub in d.get_directories():
		_scan(dir.path_join(sub))
	for f in d.get_files():
		if f.get_extension() != "gd":
			continue
		var path := dir.path_join(f)
		checked += 1
		var s = load(path)
		if s == null or not (s is GDScript) or not s.can_instantiate():
			errors += 1
			print("BŁĄD KOMPILACJI: ", path)
