extends Control
## Kość demona z animacją rzutu.

const PIPS := {1: [4], 2: [0, 8], 3: [0, 4, 8], 4: [0, 2, 6, 8], 5: [0, 2, 4, 6, 8], 6: [0, 2, 3, 5, 6, 8]}

var value := 1
var anim := 1.0:
	set(v):
		anim = v
		queue_redraw()

var _box: StyleBoxFlat
## Prompt 9: kości demona są fioletowe (białe oczka).
var purple := false:
	set(v):
		purple = v
		_box.bg_color = Pal.FIOLET if v else Pal.KARTON_3
		_box.border_color = Pal.FIOLET_2 if v else Pal.KARTON_2
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(84, 84)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box = StyleBoxFlat.new()
	_box.bg_color = Pal.KARTON_3
	_box.set_corner_radius_all(10)
	_box.shadow_color = Color(0, 0, 0, 0.5)
	_box.shadow_size = 8
	_box.shadow_offset = Vector2(0, 8)
	_box.border_width_bottom = 6
	_box.border_color = Pal.KARTON_2


func roll(v: int, delay: float = 0.0) -> void:
	value = clampi(v, 1, 6)
	if Game.reduced_motion:
		anim = 1.0
		return
	anim = 0.0
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_property(self, "anim", 1.0, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	var s := size
	var e := anim
	var off := Vector2(0, -90.0 * (1.0 - e))
	var rot := deg_to_rad(-260.0) * (1.0 - e)
	draw_set_transform(s * 0.5 + off, rot, Vector2.ONE)
	var rect := Rect2(-s * 0.5, s)
	_box.draw(get_canvas_item(), rect)
	var pad := s.x * 0.15
	var cell := (s.x - pad * 2.0) / 3.0
	var pr := s.x * 0.085
	for pi in PIPS[value]:
		var i: int = int(pi)
		var cx: float = -s.x * 0.5 + pad + cell * (i % 3) + cell * 0.5
		var cy: float = -s.y * 0.5 + pad + cell * (i / 3) + cell * 0.5 - 2.0
		draw_circle(Vector2(cx, cy), pr, Pal.KARTON_3 if purple else Pal.KREW)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
