extends RefCounted
## Okładka wydruku (autorka, 18 grudnia): książka, gazeta albo inna rzecz, którą wybiera pasażer; widać tylko okładkę,
## jedną stronę: rodzaj i tytuł z `story_v2.prints` (Cond.print_cover). Bez tekstu autorki nic się nie rysuje.

const K = preload("res://scenes/ui/theme_kit.gd")


## Jedna strona papieru: rodzaj u góry, tytuł na środku (dłuższy tytuł mniejszym pismem, żeby strona się nie rozciągała).
## Pusta okładka → null (bez pustych stron).
static func page(cover, w: float = 80.0) -> Control:
	if typeof(cover) != TYPE_DICTIONARY:
		return null
	var kind := str(cover.get("kind", "")).strip_edges()
	var head := str(cover.get("head", "")).strip_edges()
	if kind == "" and head == "":
		return null
	var p := K.panel(Pal.KARTON, 6, 8, 1, Pal.TUSZ_2)
	p.name = "PrintCover"
	p.custom_minimum_size = Vector2(w, roundf(w * 1.4))
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	p.clip_contents = true
	var col := K.vbox(6)
	p.add_child(col)
	if kind != "":
		var k := K.lbl(kind, 10, Pal.TUSZ_2, "maszyna")
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		k.clip_text = true
		k.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		col.add_child(k)
	if head != "":
		var n := head.length()
		var h := K.lbl(head, 13 if n <= 18 else (11 if n <= 40 else 9), Pal.TUSZ, "maszyna_b", true)
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.size_flags_vertical = Control.SIZE_EXPAND_FILL
		h.max_lines_visible = 4 if n <= 40 else 6
		h.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		col.add_child(h)
	return p
