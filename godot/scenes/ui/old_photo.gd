extends Control
## Autorka (17 grudnia): stare zdjęcie ze skrytki za obrazem. Konduktor (mundur i czapka jak u konduktora),
## mężczyzna z włosami do ramion, siedzi ze strzelbą i czyta gazetę. Bez podpisu, bez opisu.
## Rysunek w siatce 64×48, skalowany; sepia jak stara fotografia.

const GW := 64.0
const GH := 48.0
const PAPER := Color("#d9ccb0")
const DARK := Color("#3b3026")
const MID := Color("#6e5d48")
const LIGHT := Color("#a8967a")


func _init() -> void:
	custom_minimum_size = Vector2(192, 144)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _r(x: float, y: float, w: float, h: float, c: Color) -> void:
	var k := minf(size.x / GW, size.y / GH)
	var o := (size - Vector2(GW, GH) * k) * 0.5
	draw_rect(Rect2(o + Vector2(x, y) * k, Vector2(w, h) * k), c)


func _draw() -> void:
	# biała ramka i tło zdjęcia
	_r(0, 0, GW, GH, Color("#ece6d8"))
	_r(3, 3, GW - 6, GH - 6, PAPER)
	_r(3, 33, GW - 6, GH - 36, LIGHT)
	# krzesło
	_r(14, 20, 3, 20, DARK)
	_r(14, 30, 20, 3, DARK)
	_r(31, 30, 3, 10, DARK)
	# nogi i buty
	_r(22, 33, 4, 8, DARK)
	_r(28, 33, 4, 8, DARK)
	_r(21, 40, 6, 2, Color("#1f1a15"))
	_r(28, 40, 6, 2, Color("#1f1a15"))
	# mundur konduktora z guzikami
	_r(18, 18, 14, 14, DARK)
	_r(24, 20, 1, 1, LIGHT)
	_r(24, 24, 1, 1, LIGHT)
	_r(24, 28, 1, 1, LIGHT)
	# głowa, włosy do ramion, czapka konduktora
	_r(21, 9, 7, 8, Color("#b9a587"))
	_r(19, 10, 2, 9, Color("#2a221b"))
	_r(28, 10, 2, 9, Color("#2a221b"))
	_r(20, 6, 10, 3, DARK)
	_r(19, 8, 12, 1, Color("#1f1a15"))
	# gazeta w rękach, przed twarzą do połowy
	_r(26, 14, 14, 11, Color("#e8e0cc"))
	for i in 4:
		_r(28, 16 + i * 2, 10, 1, MID)
	_r(25, 22, 2, 3, Color("#b9a587"))
	# strzelba oparta o kolano
	_r(36, 12, 2, 26, Color("#2a221b"))
	_r(35, 34, 4, 6, MID)
	# winieta starego zdjęcia
	_r(3, 3, GW - 6, 1, Color(0.2, 0.15, 0.1, 0.25))
	_r(3, GH - 4, GW - 6, 1, Color(0.2, 0.15, 0.1, 0.25))
