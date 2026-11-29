extends RefCounted
## Elementy stołu demona rysowane w _draw: karta, kość, koperta, bilet, licznik trafień, stawka.
## Animacje są wewnątrz rysowania, bo kontenery Godota zerują skalę i obrót dzieci.

const ST := preload("res://scenes/games/mg_style.gd")
const M := preload("res://scenes/games/mg_models.gd")
const W := preload("res://scenes/games/mg_widgets.gd")

const CARD_W := 64
const CARD_H := 90


static func _shadow_box(radius: int) -> StyleBoxFlat:
	return ST.sb(ST.SHADOW, Color(0, 0, 0, 0), 0, radius)


static func _outline(col: Color, w: int, radius: int) -> StyleBoxFlat:
	var s := ST.sb(Color(0, 0, 0, 0), col, w, radius)
	s.draw_center = false
	return s


# ================================================================ karta

class CardW extends Button:
	var card = null
	var down := false
	var interactive := false
	var current := false
	var peeked := false
	var deal_t := 1.0:
		set(v):
			deal_t = v
			_refresh()
	var gone_t := 0.0:
		set(v):
			gone_t = v
			_refresh()
	var lift := 0.0:
		set(v):
			lift = v
			queue_redraw()
	var _flip := -1.0:
		set(v):
			_flip = v
			queue_redraw()

	func _init(c = null, is_down: bool = false, deal: bool = true, clickable: bool = false) -> void:
		card = c
		down = is_down
		interactive = clickable
		theme_type_variation = "MgPlain"
		custom_minimum_size = Vector2(CARD_W, CARD_H)
		focus_mode = Control.FOCUS_ALL if clickable else Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_STOP if clickable else Control.MOUSE_FILTER_IGNORE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if clickable else Control.CURSOR_ARROW
		if deal and not ST.reduced():
			deal_t = 0.0
		if clickable:
			mouse_entered.connect(func(): _lift_to(-5.0))
			mouse_exited.connect(func(): _lift_to(0.0))
			focus_entered.connect(queue_redraw)
			focus_exited.connect(queue_redraw)
		if c != null:
			tooltip_text = "Zakryta karta" if is_down else M.card_name(c)

	func _ready() -> void:
		if deal_t < 1.0:
			create_tween().tween_property(self, "deal_t", 1.0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	func _refresh() -> void:
		self_modulate.a = deal_t * (1.0 - gone_t)
		queue_redraw()

	func _lift_to(v: float) -> void:
		if ST.reduced():
			lift = v
			return
		create_tween().tween_property(self, "lift", v, 0.12)

	func set_card(c) -> void:
		card = c
		if c != null and not down:
			tooltip_text = M.card_name(c)
		queue_redraw()

	func reveal() -> void:
		if not down:
			return
		if ST.reduced():
			down = false
			tooltip_text = M.card_name(card) if card != null else ""
			queue_redraw()
			return
		_flip = 0.0
		var tw := create_tween()
		tw.tween_property(self, "_flip", 1.0, 0.38).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func():
			down = false
			_flip = -1.0
			if card != null:
				tooltip_text = M.card_name(card)
		)

	func vanish() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ST.reduced():
			queue_free()
			return
		var tw := create_tween()
		tw.tween_property(self, "gone_t", 1.0, 0.22)
		tw.tween_callback(queue_free)

	func _draw() -> void:
		var sz := Vector2(CARD_W, CARD_H)
		var center := size * 0.5
		var rot := deg_to_rad(-9.0) * (1.0 - deal_t) + deg_to_rad(8.0) * gone_t
		var off := Vector2(0, -34.0 * (1.0 - deal_t) + 14.0 * gone_t + lift)
		var sx := 1.0
		var show_face := not down
		if _flip >= 0.0:
			sx = maxf(0.03, absf(cos(_flip * PI)))
			show_face = _flip >= 0.5
		draw_set_transform(center + off, rot, Vector2(sx, 1))
		var r := Rect2(-sz * 0.5, sz)
		draw_style_box(W._shadow_box(6), Rect2(r.position + Vector2(0, 2), r.size))
		if show_face:
			draw_texture_rect(ST.rounded("face", CARD_W, CARD_H), r, false)
			if card != null:
				_draw_face(sz, center + off, rot, sx)
				draw_set_transform(center + off, rot, Vector2(sx, 1))
			if current:
				draw_style_box(W._outline(Pal.LAMPA, 2, 7), r.grow(1))
			if peeked:
				draw_style_box(W._outline(Pal.SNIEDZ, 2, 7), r.grow(1))
		else:
			draw_texture_rect(ST.rounded("back", CARD_W, CARD_H), r, false)
		if interactive and has_focus():
			draw_style_box(W._outline(Pal.LAMPA, 3, 8), r.grow(4))
		draw_set_transform_matrix(Transform2D.IDENTITY)

	func _draw_face(sz: Vector2, origin: Vector2, rot: float, sx: float) -> void:
		var s := int(card.s)
		var col: Color = Pal.KREW if M.SUITS[s].red else Pal.TUSZ
		var fd := ST.font("dane")
		var cs := int(CARD_W * 0.3)
		var rk := M.rank_short(card)
		var corner := Vector2(-sz.x * 0.5 + sz.x * 0.17, -sz.y * 0.5 + sz.y * 0.12)
		for flip in [0.0, PI]:
			draw_set_transform(origin, rot + flip, Vector2(sx, 1))
			ST.draw_text_center(self, fd, cs, rk, corner, col)
			ST.draw_suit(self, s, corner + Vector2(0, sz.y * 0.14), cs * 0.55, col)
		draw_set_transform(origin, rot, Vector2(sx, 1))
		if M.is_figure(card):
			ST.draw_text_center(self, ST.font("gotyk"), int(CARD_W * 0.56), rk, Vector2(0, -sz.y * 0.07), col)
			ST.draw_suit(self, s, Vector2(0, sz.y * 0.2), CARD_W * 0.24, col)
		else:
			ST.draw_suit(self, s, Vector2(0, 0), CARD_W * 0.5, col)


# ================================================================ kość

class DieW extends Control:
	const PIPS := {1: [4], 2: [0, 8], 3: [0, 4, 8], 4: [0, 2, 6, 8], 5: [0, 2, 4, 6, 8], 6: [0, 2, 3, 5, 6, 8]}
	const KEYS := [[-5.0, -9.0, -22.0], [7.0, -3.0, 68.0], [-3.0, 5.0, 158.0], [-5.0, -9.0, 338.0]]
	var demon := false
	var value := 1
	var rolling := false
	var _t := 0.0

	func _init(is_demon: bool = false) -> void:
		demon = is_demon
		custom_minimum_size = Vector2(56, 56)
		mouse_filter = Control.MOUSE_FILTER_PASS
		tooltip_text = "Kość przed rzutem"

	func set_value(v: int) -> void:
		value = v
		tooltip_text = "Kość: %d" % v
		queue_redraw()

	## Miganie ścianek; wynik jest już ustalony przez model.
	func roll(final_v: int, ms: float) -> void:
		if ST.reduced():
			set_value(final_v)
			return
		rolling = true
		var start := Time.get_ticks_msec()
		while Time.get_ticks_msec() - start < ms:
			value = randi_range(1, 6)
			queue_redraw()
			await get_tree().create_timer(0.075).timeout
			if not is_inside_tree():
				return
		rolling = false
		set_value(final_v)

	func _process(dt: float) -> void:
		if rolling:
			_t += dt
			queue_redraw()

	func _draw() -> void:
		var off := Vector2.ZERO
		var rot := 0.0
		if rolling:
			var ph := fmod(_t, 0.34) / 0.34 * 3.0
			var i := int(ph)
			var f := ph - i
			var a: Array = KEYS[i]
			var b: Array = KEYS[i + 1]
			off = Vector2(lerpf(a[0], b[0], f), lerpf(a[1], b[1], f))
			rot = deg_to_rad(lerpf(a[2], b[2], f))
		var sz := Vector2(56, 56)
		draw_set_transform(size * 0.5 + off, rot, Vector2.ONE)
		var r := Rect2(-sz * 0.5, sz)
		draw_style_box(W._shadow_box(8), Rect2(r.position + Vector2(0, 3), r.size))
		draw_texture_rect(ST.rounded("die_demon" if demon else "die", 56, 56), r, false)
		if demon:
			draw_style_box(W._outline(Color(Pal.LAMPA, 0.25), 1, 8), r)
		var pad := sz.x * 0.13
		var gap := sz.x * 0.06
		var cell := (sz.x - 2.0 * pad - 2.0 * gap) / 3.0
		var col := ST.DEMON_PIP if demon else Pal.TUSZ
		for k in PIPS[value]:
			var kk: int = k
			var cx: float = r.position.x + pad + (kk % 3) * (cell + gap) + cell * 0.5
			var cy: float = r.position.y + pad + (kk / 3) * (cell + gap) + cell * 0.5
			draw_circle(Vector2(cx, cy), cell * 0.5, col, true, -1.0, true)
		draw_set_transform_matrix(Transform2D.IDENTITY)


# ================================================================ koperta

class EnvelopeW extends Button:
	var idx := 0
	var opened := false
	var fatal := false
	var who := ""
	var safe_mark := false
	var chosen := false
	var open_t := 0.0:
		set(v):
			open_t = v
			queue_redraw()
	var lift := 0.0:
		set(v):
			lift = v
			queue_redraw()
	var tilt := 0.0:
		set(v):
			tilt = v
			queue_redraw()

	func _init(i: int) -> void:
		idx = i
		theme_type_variation = "MgPlain"
		custom_minimum_size = Vector2(124, 88)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = "Koperta %d, zamknięta" % (i + 1)
		mouse_entered.connect(func():
			if not disabled and not chosen:
				_anim("lift", -3.0))
		mouse_exited.connect(func():
			if not chosen:
				_anim("lift", 0.0))
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _anim(prop: String, v: float, t: float = 0.14) -> void:
		if ST.reduced():
			set(prop, v)
			return
		create_tween().tween_property(self, prop, v, t)

	func set_chosen(b: bool) -> void:
		chosen = b
		_anim("lift", -5.0 if b else 0.0)
		_anim("tilt", -2.0 if b else 0.0)

	func open_as(is_fatal: bool, who_label: String) -> void:
		opened = true
		fatal = is_fatal
		who = who_label
		disabled = true
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		tooltip_text = "Koperta %d: %s, otworzył %s" % [idx + 1, "twoje imię" if is_fatal else "pusta", who_label]
		if ST.reduced():
			open_t = 1.0
		else:
			create_tween().tween_property(self, "open_t", 1.0, 0.3)

	func _draw() -> void:
		var sz := custom_minimum_size
		draw_set_transform(size * 0.5 + Vector2(0, lift), deg_to_rad(tilt), Vector2.ONE)
		var r := Rect2(-sz * 0.5, sz)
		draw_style_box(W._shadow_box(3), Rect2(r.position + Vector2(0, 2), r.size))
		if not opened or open_t < 1.0:
			draw_texture_rect(ST.rounded("env", int(sz.x), int(sz.y)), r, false)
		if opened:
			var bg := Pal.KREW if fatal else Color("#93815c")
			draw_style_box(ST.sb(Color(bg, open_t), Color(0, 0, 0, 0), 0, 3), r)
		draw_style_box(W._outline(Color(0.137, 0.114, 0.082, 0.7), 1, 3), r)
		# klapka: przy otwarciu składa się w górę i znika
		var fa := 1.0 - open_t
		if fa > 0.0:
			var apex_y := r.position.y + sz.y * 0.58 * (1.0 - 2.0 * open_t)
			var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), Vector2(0, apex_y)])
			var top := Color("#cfbd96")
			var bot := Color("#b8a57c")
			top.a = fa
			bot.a = fa
			draw_polygon(pts, PackedColorArray([top, top, bot]))
			var seal := Vector2(0, r.position.y + sz.y * 0.58)
			var rad := sz.x * 0.1
			draw_circle(seal + Vector2(0, 1), rad, Color(0.043, 0.051, 0.047, 0.5 * fa), true, -1.0, true)
			draw_circle(seal, rad, Color(Color("#55130f"), fa), true, -1.0, true)
			draw_circle(seal, rad * 0.86, Color(Pal.KREW, fa), true, -1.0, true)
			draw_circle(seal + Vector2(-rad * 0.28, -rad * 0.32), rad * 0.36, Color(Color("#bd4137"), fa), true, -1.0, true)
		if opened:
			var ta := open_t
			if fatal:
				ST.draw_text_center(self, ST.font("gotyk"), 19, "Twoje imię", Vector2(0, -2), Color(Pal.KARTON, ta))
			else:
				ST.draw_text_center(self, ST.font("maszyna_b"), 14, "pusta", Vector2(0, -2), Color(Pal.TUSZ, ta))
			var f := ST.font("maszyna")
			var w := f.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string(f, Vector2(r.end.x - 5 - w, r.end.y - 5), who, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(Pal.KARTON if fatal else Pal.TUSZ, ta))
		elif safe_mark:
			draw_set_transform(size * 0.5 + Vector2(0, lift) + r.position + Vector2(6, 4), deg_to_rad(tilt - 4.0), Vector2.ONE)
			var fb := ST.font("maszyna_b")
			var tw := fb.get_string_size("bezpieczna", HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_rect(Rect2(0, 0, tw + 8, 15), Pal.SNIEDZ)
			draw_string(fb, Vector2(4, 11), "bezpieczna", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Pal.TUSZ)
			draw_set_transform(size * 0.5 + Vector2(0, lift), deg_to_rad(tilt), Vector2.ONE)
		if chosen:
			draw_style_box(W._outline(Pal.LAMPA, 2, 4), r.grow(1))
		if has_focus() and not disabled:
			draw_style_box(W._outline(Pal.LAMPA, 3, 5), r.grow(4))
		draw_set_transform_matrix(Transform2D.IDENTITY)


# ================================================================ bilet

class TicketW extends Button:
	var idx := 0
	var number := ""
	var opened := false
	var valid := false
	var picked := false
	var stamp_t := 1.0:
		set(v):
			stamp_t = v
			queue_redraw()
	var lift := 0.0:
		set(v):
			lift = v
			queue_redraw()

	func _init(i: int, no: String) -> void:
		idx = i
		number = no
		theme_type_variation = "MgPlain"
		custom_minimum_size = Vector2(104, 146)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = "Bilet %d, zakryty" % (i + 1)
		mouse_entered.connect(func():
			if not disabled and not picked:
				_anim(-4.0))
		mouse_exited.connect(func():
			if not picked:
				_anim(0.0))
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _anim(v: float) -> void:
		if ST.reduced():
			lift = v
			return
		create_tween().tween_property(self, "lift", v, 0.14)

	func set_picked(b: bool) -> void:
		picked = b
		_anim(-7.0 if b else 0.0)

	func open_as(is_valid: bool) -> void:
		opened = true
		valid = is_valid
		tooltip_text = "Bilet %d: %s" % [idx + 1, "ważny" if is_valid else "pusty"]
		if ST.reduced():
			stamp_t = 1.0
		else:
			stamp_t = 0.0
			create_tween().tween_property(self, "stamp_t", 1.0, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _draw() -> void:
		var sz := custom_minimum_size
		var origin := size * 0.5 + Vector2(0, lift)
		draw_set_transform(origin, 0.0, Vector2.ONE)
		var r := Rect2(-sz * 0.5, sz)
		draw_style_box(W._shadow_box(3), Rect2(r.position + Vector2(0, 3), r.size))
		draw_texture_rect(ST.rounded("ticket", int(sz.x), int(sz.y)), r, false)
		# dziurka kasownika
		var hole := Vector2(0, r.position.y + sz.y * 0.05 + 5)
		draw_circle(hole, 5.5, Color(0.043, 0.051, 0.047, 0.5), true, -1.0, true)
		draw_circle(hole + Vector2(0, 0.6), 5.0, Pal.SUKNO, true, -1.0, true)
		ST.draw_text_center(self, ST.font("gotyk"), 22, "Bilet", Vector2(0, r.position.y + sz.y * 0.24), Pal.TUSZ)
		ST.draw_text_center(self, ST.font("dane"), 19, "Nr " + number, Vector2(0, r.position.y + sz.y * 0.42), Pal.TUSZ)
		# klasa i przerywana linia
		var ly := r.end.y - sz.y * 0.16
		draw_dashed_line(Vector2(r.position.x + 6, ly), Vector2(r.end.x - 6, ly), Color(0.137, 0.114, 0.082, 0.6), 1.0, 3.0)
		ST.draw_text_center(self, ST.font("maszyna"), 12, "Kl. %d" % (idx + 1), Vector2(0, ly + 10), Pal.TUSZ)
		if picked:
			draw_style_box(W._outline(Pal.LAMPA, 3, 4), r.grow(1))
		if has_focus() and not disabled:
			draw_style_box(W._outline(Pal.LAMPA, 3, 5), r.grow(5))
		if opened:
			var col := Pal.KREW if valid else Color("#5e5340")
			var text := "WAŻNY" if valid else "PUSTY"
			var sc := lerpf(1.25, 1.0, stamp_t)
			col.a = clampf(stamp_t * 1.4, 0.0, 1.0)
			draw_set_transform(origin + Vector2(0, r.position.y + sz.y * 0.62), deg_to_rad(-7.0), Vector2(sc, sc))
			var fb := ST.font("maszyna_b")
			var w := fb.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			var box := Rect2(-w * 0.5 - 6, -12, w + 12, 24)
			draw_style_box(W._outline(col, 2, 2), box)
			ST.draw_text_center(self, fb, 15, text, Vector2(0, 0), col)
		draw_set_transform_matrix(Transform2D.IDENTITY)


# ================================================================ licznik trafień

class StreakW extends Control:
	var need := 3
	var value := 0

	func _init(n: int) -> void:
		need = n
		custom_minimum_size = Vector2(n * 16 + (n - 1) * 10, 16)
		mouse_filter = Control.MOUSE_FILTER_PASS

	func set_value(v: int) -> void:
		value = v
		tooltip_text = "Trafienia: %d z %d" % [v, need]
		queue_redraw()

	func _draw() -> void:
		var x0 := (size.x - custom_minimum_size.x) * 0.5
		for i in need:
			var c := Vector2(x0 + 8 + i * 26, size.y * 0.5)
			if i < value:
				draw_circle(c, 8, Pal.LAMPA, true, -1.0, true)
			else:
				draw_circle(c, 7, Pal.LAMPA, false, 2.0, true)


# ================================================================ stawka (kartonik z perforacją)

class StakeW extends PanelContainer:
	func _init(stake: Dictionary) -> void:
		var s := ST.sb(Pal.KARTON, Color(0, 0, 0, 0), 0, 0)
		s.content_margin_left = 10
		s.content_margin_right = 18
		s.content_margin_top = 4
		s.content_margin_bottom = 5
		add_theme_stylebox_override("panel", s)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 0)
		add_child(vb)
		var cap := Label.new()
		cap.text = "STAWKA"
		cap.add_theme_font_override("font", ST.spaced("maszyna", 2))
		cap.add_theme_font_size_override("font_size", 11)
		cap.add_theme_color_override("font_color", Pal.TUSZ)
		vb.add_child(cap)
		var val := Label.new()
		var life: bool = str(stake.get("kind", "")) == "life"
		val.text = str(stake.get("label", "Nieznana")).to_upper() if life else str(stake.get("label", "Nieznana"))
		val.add_theme_font_override("font", ST.spaced("maszyna_b", 1) if life else Pal.font("maszyna_b"))
		val.add_theme_font_size_override("font_size", 16)
		val.add_theme_color_override("font_color", Pal.KREW)
		vb.add_child(val)

	func _draw() -> void:
		# perforacja po prawej: półkola w kolorze sukna
		var y := 5.5
		while y < size.y:
			draw_circle(Vector2(size.x, y), 3.0, Pal.SUKNO, true, -1.0, true)
			y += 11.0
