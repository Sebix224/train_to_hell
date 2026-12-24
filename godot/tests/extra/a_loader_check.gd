extends RefCounted
## Sprawdza, że testy z tests/extra się wczytują (wzór dla kolejnych plików).


func run(t) -> void:
	t.ok(t.has_method("ok"), "tests/extra: wczytany wzór testu")
