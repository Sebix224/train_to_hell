extends Control
## Karta odcinka w rogu sceny: dokąd jedziemy i ile zostało.

var label_text := ""
var name_text := ""
var kind_text := ""
var variant := "safe"   # safe | black | demon
var frac := 0.0


func _init() -> void:
	custom_minimum_size = Vector2(220, 66)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_data(label: String, nm: String, kind: String, v: String, f: float) -> void:
	if label != label_text or nm != name_text or kind != kind_text or v != variant or absf(f - frac) > 0.002:
		label_text = label
		name_text = nm
		kind_text = kind
		variant = v
		frac = f
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var bg := Pal.KARTON
	var fg := Pal.TUSZ
	var bar_bg := Pal.KARTON_2
	var bar_fg := Pal.TUSZ
	if variant == "black":
		bg = Pal.CZERN
		fg = Pal.LAMPA
		bar_bg = Pal.SCIANA_3
		bar_fg = Pal.LAMPA
	elif variant == "demon":
		bg = Pal.KREW
		fg = Pal.KARTON_3
		bar_bg = Pal.SUKNO
		bar_fg = Pal.LAMPA
	var pts := PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(12, h), Vector2(0, h - 12)])
	draw_colored_polygon(pts, bg)
	if variant == "black":
		var outline := pts.duplicate()
		outline.append(pts[0])
		draw_polyline(outline, Pal.LAMPA, 1.0)
	var mono := Pal.font("maszyna")
	draw_string(mono, Vector2(10, 15), label_text, HORIZONTAL_ALIGNMENT_LEFT, w - 20, 12, fg)
	draw_string(Pal.font("gotyk"), Vector2(10, 35), name_text, HORIZONTAL_ALIGNMENT_LEFT, w - 20, 20, fg)
	draw_string(mono, Vector2(10, 50), kind_text, HORIZONTAL_ALIGNMENT_LEFT, w - 20, 12, fg)
	draw_rect(Rect2(10, h - 10, w - 20, 4), bar_bg)
	draw_rect(Rect2(10, h - 10, (w - 20) * clampf(frac, 0.0, 1.0), 4), bar_fg)
