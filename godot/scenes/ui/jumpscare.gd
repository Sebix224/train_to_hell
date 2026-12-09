extends Control
## Odpowiedź autorki: krótki jumpscare. Przez szybę przebija się czarna plama i na chwilę pokazuje potworną twarz
## (coś jak czarny duch, ale plama). W życiu 0 sekundę przed słowami ducha „Za oknem coś jest.”, potem rzadko w grze.

var big := true
var dur := 1.1
var t := 0.0
var _seed := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 100
	_seed = randf() * 100.0


func _process(delta: float) -> void:
	t += delta
	if t >= dur:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var sz := size
	var k := clampf(t / maxf(0.05, dur), 0.0, 1.0)
	# plama rośnie bardzo szybko, potem trzyma się chwilę i znika
	var grow := clampf(t / 0.14, 0.0, 1.0)
	var fade := 1.0 if k < 0.72 else clampf((1.0 - k) / 0.28, 0.0, 1.0)
	var c := Vector2(sz.x * 0.5, sz.y * 0.36)
	var rmax := minf(sz.x, sz.y) * (0.62 if big else 0.42)
	var r := rmax * (0.25 + 0.75 * grow)
	# rysy na szybie (przez pierwszą chwilę)
	if grow < 1.0 or k < 0.35:
		var ca := (1.0 - k / 0.35) if k < 0.35 else 0.0
		for i in 14:
			var a := float(i) / 14.0 * TAU + sin(_seed + i) * 0.3
			var l := rmax * (0.9 + 0.5 * absf(sin(_seed * 1.7 + i * 2.3)))
			var p0 := c + Vector2(cos(a), sin(a)) * r * 0.6
			var mid := c + Vector2(cos(a + 0.12), sin(a + 0.12)) * l * 0.7
			var p1 := c + Vector2(cos(a - 0.05), sin(a - 0.05)) * l
			draw_line(p0, mid, Color(0.85, 0.85, 0.9, 0.55 * ca), 2.0)
			draw_line(mid, p1, Color(0.85, 0.85, 0.9, 0.35 * ca), 1.0)
	# czarna plama z nierównym brzegiem i zaciekami
	var pts := PackedVector2Array()
	var n := 40
	for i in n:
		var a := float(i) / float(n) * TAU
		var wob := 0.72 + 0.22 * sin(a * 5.0 + _seed) + 0.12 * sin(a * 11.0 + _seed * 2.0) + 0.06 * sin(t * 30.0 + i)
		pts.append(c + Vector2(cos(a) * 1.15, sin(a)) * r * wob)
	draw_colored_polygon(pts, Color(0.01, 0.01, 0.02, 0.97 * fade))
	for i in 7:
		var x := c.x + (float(i) - 3.0) * r * 0.22 + sin(_seed + i) * 12.0
		var y0 := c.y + r * (0.55 + 0.1 * sin(i + _seed))
		var len := r * (0.25 + 0.35 * absf(sin(_seed * 3.0 + i))) * grow
		draw_rect(Rect2(x - 4.0, y0, 8.0 + 4.0 * absf(sin(i)), len), Color(0.01, 0.01, 0.02, 0.9 * fade))
		draw_circle(Vector2(x, y0 + len), 6.0, Color(0.01, 0.01, 0.02, 0.9 * fade))
	if grow < 0.6:
		return
	# potworna twarz: puste, jasne oczy i szeroka, poszarpana paszcza
	var fa := fade * clampf((grow - 0.6) / 0.4, 0.0, 1.0)
	var eye := r * 0.16
	var jit := Vector2(sin(t * 47.0), cos(t * 39.0)) * 2.0
	for sx in [-1.0, 1.0]:
		var e := c + Vector2(sx * r * 0.34, -r * 0.18) + jit
		var ep := PackedVector2Array()
		for i in 16:
			var a := float(i) / 16.0 * TAU
			ep.append(e + Vector2(cos(a) * eye * 1.3, sin(a) * eye * (0.55 + 0.25 * sx * cos(a))))
		draw_colored_polygon(ep, Color(0.93, 0.95, 0.97, fa))
		draw_circle(e + Vector2(sx * eye * 0.2, eye * 0.08), eye * 0.22, Color(0.02, 0.02, 0.03, fa))
	var m := c + Vector2(0, r * 0.28) + jit
	var mw := r * 0.62
	var mh := r * 0.24
	var mouth := PackedVector2Array()
	for i in 21:
		var u := float(i) / 20.0
		mouth.append(m + Vector2((u - 0.5) * mw * 2.0, -mh * 0.35 * sin(u * PI)))
	for i in range(20, -1, -1):
		var u := float(i) / 20.0
		mouth.append(m + Vector2((u - 0.5) * mw * 1.8, mh * sin(u * PI)))
	draw_colored_polygon(mouth, Color(0.16, 0.12, 0.2, fa))
	# zęby
	for i in 12:
		var u := (float(i) + 0.5) / 12.0
		var x := m.x + (u - 0.5) * mw * 1.8
		var top := m.y - mh * 0.3 * sin(u * PI)
		var bot := m.y + mh * 0.95 * sin(u * PI)
		var w := mw * 0.07
		draw_colored_polygon(PackedVector2Array([Vector2(x - w, top), Vector2(x + w, top), Vector2(x, top + mh * 0.55)]), Color(0.9, 0.9, 0.88, fa))
		draw_colored_polygon(PackedVector2Array([Vector2(x - w, bot), Vector2(x + w, bot), Vector2(x, bot - mh * 0.5)]), Color(0.82, 0.82, 0.8, fa))
