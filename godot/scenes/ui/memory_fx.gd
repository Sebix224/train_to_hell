extends Control
## Autorka (24–25 grudnia): wspomnienie konduktora to krótka animacja bez słów; gracz nic nie czyta.
## Każde wspomnienie narysujemy przy grafice (GRAFIKA.md, 32a). Do tego czasu to zaślepka: ekran blednie,
## przez mgłę przepływają jasne plamy i po chwili wraca stół. Kliknięcie albo Esc kończy wcześniej.

signal finished

var dur := 6.0
var idx := -1
var t := 0.0
var _done := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 95


func _process(delta: float) -> void:
	t += delta
	if t >= dur:
		_end()
		return
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if t > 0.8 and e is InputEventMouseButton and e.pressed:
		accept_event()
		_end()


func _unhandled_input(e: InputEvent) -> void:
	if t > 0.8 and e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_end()


func _end() -> void:
	if _done:
		return
	_done = true
	finished.emit()
	queue_free()


func _draw() -> void:
	var calm := Game.reduced_motion
	var fade := clampf(t / 0.9, 0.0, 1.0) * clampf((dur - t) / 0.9, 0.0, 1.0)
	var base := Pal.KARTON_2.lerp(Pal.BIEL, 0.55)
	base.a = 0.92 * fade
	draw_rect(Rect2(Vector2.ZERO, size), base)
	# jasne plamy płyną powoli przez mgłę (bez kształtów i bez słów)
	for i in 7:
		var k := float(i)
		var drift := 0.0 if calm else t * (10.0 + k * 3.0)
		var c := Vector2(fmod(size.x * (0.12 + k * 0.13) + drift, size.x), size.y * (0.3 + 0.08 * sin(k * 1.7 + (0.0 if calm else t * 0.4))))
		var col := Pal.BIEL
		var rad := 60.0 + 20.0 * sin(k * 2.3)
		# miękkie brzegi: kilka kół, coraz mniejszych
		for ring in 4:
			col.a = 0.06 * fade
			draw_circle(c, rad * (1.0 - 0.2 * float(ring)), col)
	# winieta: brzegi ciemniejsze, jak przy zamyśleniu
	var edge := Pal.CZERN
	for j in 6:
		edge.a = 0.06 * fade * float(6 - j)
		var m := float(j) * 14.0
		draw_rect(Rect2(Vector2(m, m), size - Vector2(m, m) * 2.0), edge, false, 14.0)
