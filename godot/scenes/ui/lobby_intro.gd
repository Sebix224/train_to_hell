extends Control
## Intro bez słów przy starcie aplikacji (scena GRAFIKI scenes/train/intro_view.tscn).
## Klik albo dowolny klawisz pomija. Bez sceny intro od razu kończy. Sygnał `finished`.

const INTRO_PATH := "res://scenes/train/intro_view.tscn"
const MAX_SEC := 25.0

signal finished

var _view: Node
var _t := 0.0
var _done := false
var _hint: Label


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 1)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)


static func available() -> bool:
	return ResourceLoader.exists(INTRO_PATH)


func _ready() -> void:
	if not available():
		finish.call_deferred()
		return
	_view = load(INTRO_PATH).instantiate()
	if _view is Control:
		_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
	for sig in ["finished", "done", "intro_finished", "ended"]:
		if _view.has_signal(sig):
			_view.connect(sig, finish)
			break
	_hint = Label.new()
	_hint.text = "Kliknij albo naciśnij klawisz, aby pominąć"
	_hint.add_theme_font_size_override("font_size", 12)
	_hint.add_theme_color_override("font_color", Color(Pal.KARTON_2, 0.55))
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.offset_right = -18
	_hint.offset_bottom = -12
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)


func _process(dt: float) -> void:
	_t += dt
	if _hint != null:
		_hint.modulate.a = clampf(1.0 - maxf(0.0, _t - 4.0) / 2.0, 0.0, 1.0)
	if _t > MAX_SEC:
		finish()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and _t > 0.25:
		finish()


func _unhandled_key_input(e: InputEvent) -> void:
	if e.pressed and not e.echo and _t > 0.25:
		get_viewport().set_input_as_handled()
		finish()


func finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()
