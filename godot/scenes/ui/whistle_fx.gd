extends Control
## Autorka (19 grudnia): przy odjeździe jest gwizd (że wszyscy wsiedli). Kto gwiżdże, wyjaśni druga gra.
## Dźwięki są wyłączone (zrobimy je później), więc gwizd jest animacją: pikselowy gwizdek z falami nad wagonem.

const P := 5.0
const DUR := 1.6
const ART := [
	"......ooooo....",
	"ooooossobbbbbo.",
	"ohhhhhhbhhbbbbo",
	"obbbbbbbbbbbbbo",
	"oooooobbbbbbbbo",
	".....obbbbbbbbo",
	".....obbbbbbbbo",
	"......obbbbbbo.",
	".......oooooo..",
]
const COL := {"o": Color(0.08, 0.07, 0.1), "b": Color(0.76, 0.76, 0.82), "h": Color(0.96, 0.96, 1.0), "s": Color(0.22, 0.2, 0.28)}

var t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 90


func _process(delta: float) -> void:
	t += delta
	if t >= DUR:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var calm := Game.reduced_motion
	var a := 1.0 if t < DUR - 0.3 else clampf((DUR - t) / 0.3, 0.0, 1.0)
	var pop := 1.0 if calm else clampf(t / 0.12, 0.0, 1.0)
	var w := ART[0].length() * P
	var h := ART.size() * P
	var c := Vector2(size.x * 0.5, size.y * 0.24)
	# gwizdek drży, gdy gwiżdże
	if not calm:
		c += Vector2(sin(t * 70.0) * 1.5, cos(t * 55.0) * 1.0)
	var s := P * pop
	var o := c - Vector2(w, h) * 0.5 * pop
	for y in ART.size():
		var row: String = ART[y]
		for x in row.length():
			var ch := row[x]
			if COL.has(ch):
				var col: Color = COL[ch]
				col.a *= a
				draw_rect(Rect2(o + Vector2(x, y) * s, Vector2(s, s)), col)
	if pop < 1.0:
		return
	# fale dźwięku wychodzą z gwizdka po kolei, w kółko
	var src := c + Vector2(w * 0.5, -h * 0.15)
	for i in 3:
		var ph := fmod(t * 2.2 - i * 0.28, 1.0) if not calm else 0.6
		if ph < 0.0:
			continue
		var r := 14.0 + i * 12.0 + ph * 6.0
		var col := Color(0.96, 0.96, 1.0, a * (1.0 - ph * 0.7))
		draw_arc(src, r, -PI * 0.33, PI * 0.33, 7, col, P * 0.8, false)
