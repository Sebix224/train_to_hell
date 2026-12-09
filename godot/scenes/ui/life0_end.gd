extends Control
## Życie 0 (odpowiedź autorki): konduktor wybiega na 4. przystanku. Czarny ekran i tylko „Nie uciekniesz.” w kolorze ducha.
## Bez ekranu punktów. Kliknięcie (po chwili) zaczyna 1. życie.

const K = preload("res://scenes/ui/theme_kit.gd")

signal finished

var text := "Nie uciekniesz."
var t := 0.0
var _bg: ColorRect
var _lbl: Label
var _done := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 50
	_bg = ColorRect.new()
	_bg.color = Color(0, 0, 0, 0)
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	_lbl = K.title(text, 44, Pal.DUCH)
	_lbl.name = "Life0End"
	_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_lbl.modulate = Color(1, 1, 1, 0)
	cc.add_child(_lbl)


func _process(delta: float) -> void:
	t += delta
	_bg.color = Color(0, 0, 0, clampf(t / 0.6, 0.0, 1.0))
	_lbl.modulate = Color(1, 1, 1, clampf((t - 0.9) / 1.2, 0.0, 1.0))


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		finish()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		finish()


func finish() -> void:
	if _done or t < 2.2:
		return
	_done = true
	finished.emit()
