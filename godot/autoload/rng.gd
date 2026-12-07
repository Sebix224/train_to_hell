extends Node
## Cała losowość gry. Symulacja balansu ustawia ziarno przez set_seed().

var r := RandomNumberGenerator.new()


func _init() -> void:
	r.randomize()


func set_seed(s: int) -> void:
	r.seed = s


func next() -> float:
	return r.randf()


## Liczba całkowita z przedziału [a, b] włącznie (odpowiednik rng.int z JS).
func irange(a, b) -> int:
	return r.randi_range(int(a), int(b))


func chance(p: float) -> bool:
	return r.randf() < p


func pick(arr: Array):
	if arr.is_empty():
		return null
	return arr[r.randi_range(0, arr.size() - 1)]


## Zwraca przetasowaną kopię.
func shuffle(arr: Array) -> Array:
	var out := arr.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t = out[i]
		out[i] = out[j]
		out[j] = t
	return out


## fn(el) -> waga
func weighted(arr: Array, fn: Callable):
	var total := 0.0
	for el in arr:
		total += maxf(0.0, float(fn.call(el)))
	var x := r.randf() * total
	for el in arr:
		var w := maxf(0.0, float(fn.call(el)))
		if w <= 0.0:
			continue
		x -= w
		if x <= 0.0:
			return el
	return arr[arr.size() - 1]
