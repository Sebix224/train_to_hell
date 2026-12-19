extends Control
## Odpowiedź autorki: ostatnia animacja gry. Gracz otwiera oczy: trawa, nikogo, skaczą zwierzęta (17 grudnia:
## zwierzęta niebieskie, nie fioletowe; 19 grudnia: ZIELONA łąka, NIEBIESKIE niebo). Zwierzak konduktora jest z nim: leży obok, a gdy trzeba uciekać,
## konduktor go łapie i wskakuje z nim do pociągu (autorka: przez portal ucieka tylko demon, wybuch wyrzuca gracza).
## Czuje, że ta rzeczywistość jest inna i lepsza niż pociąg, siada i się śmieje. Słyszy pociąg, szybko wstaje
## i przerażony patrzy, jak wjeżdża na przystanek. Zwierzęta nagle patrzą na niego. Ucieka (ok. 4 s),
## wściekłe zwierzęta (to demony) gonią go, wskakuje do pociągu. Koniec: „Ciąg dalszy nastąpi”.
## Rysunek proceduralny w siatce 480×270 (jak wagon), skalowany na cały ekran.

signal finished

const W := 480.0
const H := 270.0
const GROUND := 196.0
## [czas w sekundach] kolejnych chwil
const T_OPEN := 3.2      # powieki się otwierają
const T_SIT := 5.0       # siada
const T_LAUGH := 5.6     # śmieje się
const T_TRAIN := 9.4     # dźwięk pociągu, wstaje
const T_ARRIVE := 12.6   # pociąg stoi na przystanku
const T_LOOK := 13.2     # zwierzęta patrzą na gracza
const T_RUN := 14.0      # ucieka (ok. 4 s)
const T_JUMP := 18.0     # wskakuje do pociągu
const T_FADE := 19.6
const T_TEXT := 21.0
const T_BTN := 22.6

const SKY_TOP := Color("#2c5788")
const SKY_LOW := Color("#a9cbe6")
const GRASS := Color("#4f9a3e")
const GRASS_D := Color("#346f2a")
const GRASS_L := Color("#7cc35e")
const BEAST := Color("#3f6fc4")
const BEAST_D := Color("#28498c")
const COAT := Color("#2a3150")
const COAT_L := Color("#3d4670")
const SKIN := Color("#d8b8a0")
const TRAIN := Color("#1e1a26")
const TRAIN_L := Color("#4b3f66")

var t := 0.0
var text_next := "Ciąg dalszy nastąpi"
var text_end := "Koniec"
var _whistled := false
var _btn: Button = null
var _beasts := []
var _done := false
var pet := ""   # gatunek zwierzaka konduktora (cat, dog, rabbit) albo "" bez zwierzaka


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	# zwierzęta skaczą po łące za plecami gracza (po lewej), żeby potem gonić go do pociągu
	for i in 9:
		_beasts.append({"x": 12.0 + i * 13.0 + rng.randf() * 8.0, "ph": rng.randf() * TAU, "sp": 2.2 + rng.randf() * 1.6, "s": 0.8 + rng.randf() * 0.5, "dir": 1.0 if rng.randf() < 0.5 else -1.0})


func _ready() -> void:
	if Game.run != null and Game.run.get("pet") != null:
		pet = str(Game.run.pet.get("kind", ""))
	var E: Dictionary = Data.story.get("ending", {})
	text_next = str(E.get("next", text_next))
	text_end = str(E.get("end", text_end))


func _process(dt: float) -> void:
	t += dt
	if t >= T_TRAIN and not _whistled:
		_whistled = true
		Audio.sfx("whistle")
	if t >= T_BTN and _btn == null:
		_btn = Button.new()
		_btn.text = text_end
		_btn.focus_mode = Control.FOCUS_NONE
		_btn.pressed.connect(_finish)
		add_child(_btn)
		_btn.position = Vector2(size.x * 0.5 - 60, size.y * 0.66)
		_btn.custom_minimum_size = Vector2(120, 40)
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	# kliknięcie przewija do napisu końcowego
	if e is InputEventMouseButton and e.pressed and t > 0.5 and t < T_FADE:
		accept_event()
		t = T_FADE


func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()


## Skala i przesunięcie siatki 480×270 na cały ekran.
func _k() -> float:
	return minf(size.x / W, size.y / H)


func _o() -> Vector2:
	return (size - Vector2(W, H) * _k()) * 0.5


func _r(x: float, y: float, w: float, h: float, c: Color) -> void:
	var k := _k()
	draw_rect(Rect2(_o() + Vector2(x, y) * k, Vector2(w, h) * k), c)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	_draw_sky()
	_draw_stop()
	_draw_train()
	_draw_grass()
	_draw_beasts()
	_draw_pet()
	_draw_player()
	_draw_lids()
	_draw_fade()


func _draw_sky() -> void:
	for i in 18:
		var k := float(i) / 17.0
		_r(0, i * GROUND / 18.0, W, GROUND / 18.0 + 1, SKY_TOP.lerp(SKY_LOW, k))
	# jedno blade słońce
	_r(380, 40, 14, 14, Color("#f4f1e2"))
	_r(378, 42, 18, 10, Color(0.96, 0.95, 0.9, 0.4))


func _draw_grass() -> void:
	_r(0, GROUND, W, H - GROUND, GRASS)
	_r(0, GROUND, W, 2, GRASS_L)
	for i in 70:
		var x := fmod(i * 37.0, W)
		var sway := sin(t * 1.4 + i) * 1.0
		_r(x + sway, GROUND - 3 - (i % 3), 1, 4 + (i % 3), GRASS_L if i % 2 == 0 else GRASS_D)
	for i in 40:
		_r(fmod(i * 53.0, W), GROUND + 10 + fmod(i * 17.0, H - GROUND - 12), 3, 1, GRASS_D)


## Przystanek po prawej: słupek z tablicą i peron.
func _draw_stop() -> void:
	_r(330, GROUND - 6, 150, 6, Color("#4b4652"))
	_r(330, GROUND - 6, 150, 1, Color("#79738a"))
	_r(352, GROUND - 46, 2, 40, Color("#2a2731"))
	_r(344, GROUND - 52, 18, 8, Color("#2a2731"))
	_r(345, GROUND - 51, 16, 6, Color("#cfc6e6"))


## Pociąg wjeżdża z prawej i staje przy peronie; drzwi otwarte, gdy gracz biegnie.
func _train_x() -> float:
	if t < T_TRAIN:
		return W + 40
	var k := clampf((t - T_TRAIN) / (T_ARRIVE - T_TRAIN), 0.0, 1.0)
	return lerpf(W + 40, 300, 1.0 - pow(1.0 - k, 3.0))


func _draw_train() -> void:
	var x := _train_x()
	if x >= W:
		return
	var y := GROUND - 62
	_r(x, y, 260, 54, TRAIN)
	_r(x, y, 260, 2, TRAIN_L)
	_r(x, y + 40, 260, 2, TRAIN_L)
	for i in 6:
		_r(x + 30 + i * 36, y + 10, 22, 16, Color("#d9cdf0") if i != 1 else Color("#0b0a0e"))
	# drzwi (druga para okien to drzwi): otwarte od chwili, gdy stoi
	var door_x := x + 64
	if t >= T_ARRIVE and t < T_JUMP + 0.6:
		_r(door_x, y + 8, 26, 46, Color("#0b0a0e"))
	else:
		_r(door_x, y + 8, 26, 46, Color("#2b2537"))
		_r(door_x + 12, y + 8, 1, 46, TRAIN_L)
	# koła
	for i in 5:
		_r(x + 20 + i * 52, y + 52, 12, 8, Color("#0e0c12"))


func _beast_look() -> bool:
	return t >= T_LOOK


func _player_x() -> float:
	if t < T_RUN:
		return 150.0
	var door := _train_x() + 77
	var k := clampf((t - T_RUN) / (T_JUMP - T_RUN), 0.0, 1.0)
	return lerpf(150.0, door, k)


func _draw_beasts() -> void:
	var px := _player_x()
	for b in _beasts:
		var x: float = b.x
		var hop: float = absf(sin(t * float(b.sp) + float(b.ph))) * 14.0 * float(b.s)
		var face: float = b.dir
		if _beast_look():
			# patrzą na gracza, a potem gonią go wściekle
			face = 1.0 if px > x else -1.0
			if t < T_RUN:
				hop = 0.0
			else:
				var chase := clampf((t - T_RUN) / (T_JUMP - T_RUN + 1.0), 0.0, 1.0)
				x = maxf(float(b.x), lerpf(float(b.x), px - 18.0 - fmod(float(b.ph) * 13.0, 48.0), chase))
				hop = absf(sin(t * 9.0 + float(b.ph))) * 10.0
		else:
			x += sin(t * 0.6 + float(b.ph)) * 10.0
		var s: float = b.s
		var y := GROUND - 2 - hop
		var bw := 14.0 * s
		var bh := 10.0 * s
		_r(x - bw * 0.5, y - bh, bw, bh, BEAST)
		_r(x - bw * 0.5, y - 2, bw, 2, BEAST_D)
		# uszy
		_r(x - bw * 0.3, y - bh - 4 * s, 2 * s, 4 * s, BEAST)
		_r(x + bw * 0.15, y - bh - 4 * s, 2 * s, 4 * s, BEAST)
		# oko: spokojne ciemne, potem czerwone (wściekłe demony)
		var ex := x + face * bw * 0.25
		var eye := Color("#1a1022")
		if _beast_look():
			eye = Color("#e04848") if t >= T_RUN else Color("#f2eef8")
		_r(ex - 1, y - bh * 0.7, 2, 2, eye)


## Gracz: leży (otwiera oczy), siada i się śmieje, wstaje, patrzy przerażony, biegnie i wskakuje.
func _draw_player() -> void:
	if t >= T_JUMP + 0.4:
		return
	var x := _player_x()
	var y := GROUND - 2
	if t < T_SIT:
		# leży na trawie
		_r(x - 16, y - 6, 26, 6, COAT)
		_r(x + 10, y - 7, 7, 7, SKIN)
		_r(x + 10, y - 8, 7, 2, COAT_L)
		return
	if t < T_TRAIN:
		# siedzi i się śmieje (trzęsie się)
		var shake := sin(t * 22.0) * 0.8 if t >= T_LAUGH else 0.0
		_r(x - 8, y - 6, 18, 6, COAT)
		_r(x - 5, y - 18 + shake, 10, 13, COAT)
		_r(x - 4, y - 26 + shake, 8, 8, SKIN)
		_r(x - 4, y - 28 + shake, 8, 3, COAT_L)
		if t >= T_LAUGH:
			_r(x - 1, y - 21 + shake, 3, 1, Color("#3a2430"))
		return
	var run := t >= T_RUN
	var bob := absf(sin(t * 14.0)) * 2.0 if run else 0.0
	var tremble := sin(t * 40.0) * 0.6 if not run else 0.0
	var leg := sin(t * 14.0) * 4.0 if run else 0.0
	var jump := 0.0
	if t > T_JUMP - 0.4:
		jump = clampf((t - (T_JUMP - 0.4)) / 0.8, 0.0, 1.0) * 14.0
	var top := y - 30 - bob - jump
	_r(x - 3 + leg, top + 20, 3, 10, COAT)
	_r(x + 1 - leg, top + 20, 3, 10, COAT)
	_r(x - 5 + tremble, top + 8, 10, 13, COAT)
	_r(x - 4 + tremble, top, 8, 8, SKIN)
	_r(x - 4 + tremble, top - 2, 8, 3, COAT_L)
	# przerażone oczy w stronę pociągu
	_r(x + 1 + tremble, top + 3, 2, 2, Color("#f2eef8"))


## Zwierzak konduktora: leży obok, wstaje z nim, a przy ucieczce konduktor trzyma go na rękach.
func _draw_pet() -> void:
	if pet == "" or t >= T_JUMP + 0.4:
		return
	var held := t >= T_RUN
	var x := _player_x() + (0.0 if held else 16.0)
	var y := GROUND - 2
	if held:
		var bob := absf(sin(t * 14.0)) * 2.0
		var jump := clampf((t - (T_JUMP - 0.4)) / 0.8, 0.0, 1.0) * 14.0 if t > T_JUMP - 0.4 else 0.0
		y = GROUND - 2 - 16 - bob - jump
	var up := t >= T_TRAIN and not held
	var fur := Color("#8a7f78") if pet == "dog" else (Color("#3a3540") if pet == "cat" else Color("#d8d2cc"))
	var dark := fur.darkened(0.35)
	var bh := 6.0 if not up else 7.0
	_r(x - 6, y - bh, 12, bh, fur)
	_r(x + 4, y - bh - 4, 5, 5, fur)
	_r(x + 7, y - bh - 3, 1, 1, Color("#141018"))
	match pet:
		"cat":
			_r(x + 4, y - bh - 6, 1, 2, fur)
			_r(x + 8, y - bh - 6, 1, 2, fur)
			_r(x - 8, y - bh - 4, 2, 6, dark)
		"rabbit":
			_r(x + 5, y - bh - 10, 1, 6, fur)
			_r(x + 7, y - bh - 10, 1, 6, fur)
			_r(x - 7, y - bh + 1, 2, 2, Color("#f2eef8"))
		_:
			_r(x + 3, y - bh - 3, 2, 4, dark)
			_r(x - 8, y - bh, 3, 2, dark)
	if not held:
		_r(x - 5, y - 1, 2, 1, dark)
		_r(x + 3, y - 1, 2, 1, dark)


func _draw_lids() -> void:
	if t >= T_OPEN:
		return
	var k := smoothstep(0.4, T_OPEN, t)
	var half := size.y * 0.5 * (1.0 - k)
	draw_rect(Rect2(0, 0, size.x, half), Color(0.02, 0.015, 0.03))
	draw_rect(Rect2(0, size.y - half, size.x, half), Color(0.02, 0.015, 0.03))


func _draw_fade() -> void:
	if t < T_FADE:
		return
	var a := clampf((t - T_FADE) / 1.2, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, a))
	if t < T_TEXT:
		return
	var ta := clampf((t - T_TEXT) / 1.2, 0.0, 1.0)
	var font := get_theme_default_font()
	var fs := int(clampf(size.y * 0.05, 22, 54))
	var tw := font.get_string_size(text_next, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2((size.x - tw) * 0.5, size.y * 0.5), text_next, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.92, 0.89, 0.97, ta))
