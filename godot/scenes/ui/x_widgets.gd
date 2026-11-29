extends RefCounted
## Pomocnicze kontrolki rozbudowy: karty, koszty z półki i ekwipunku, żywioły, miejsca.

const K = preload("res://scenes/ui/theme_kit.gd")


static func xdata() -> Dictionary:
	return Data.x if typeof(Data.get("x")) == TYPE_DICTIONARY else {}


static func content() -> Dictionary:
	return xdata().get("c", {})


static func is_inv_item(id: String) -> bool:
	return xdata().get("items", {}).has(id)


static func xname(id: String) -> String:
	if id == "echoes":
		return "Echa"
	if Data.items.has(id):
		return Data.items[id].name
	var xi: Dictionary = xdata().get("items", {})
	if xi.has(id):
		return xi[id].name
	return id


static func xdesc(id: String) -> String:
	if Data.items.has(id):
		return Data.items[id].desc
	var xi: Dictionary = xdata().get("items", {})
	if xi.has(id):
		return xi[id].get("desc", "")
	return ""


## Ile mamy: przedmiot ekwipunku przez Ext, surowiec z półki z Game.run.items.
static func xcount(id: String) -> float:
	if is_inv_item(id):
		return float(Ext.inv_count(id))
	if Game.run == null:
		return 0.0
	return float(Game.run.items.get(id, 0))


static func xhas(cost: Dictionary) -> bool:
	for k in cost.keys():
		if xcount(k) < float(cost[k]):
			return false
	return true


## Lista kosztów; brakujące na czerwono. Działa dla półki i ekwipunku.
static func xcosts(cost: Dictionary, light: bool = false) -> HFlowContainer:
	var f := K.flow(9, 3)
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for k in cost.keys():
		var h := K.hbox(2)
		h.tooltip_text = "%s (masz %s)" % [xname(k), Pal.fmt(floorf(xcount(k)))]
		h.mouse_filter = Control.MOUSE_FILTER_STOP
		h.add_child(K.icon(k, 16))
		var ok := xcount(k) >= float(cost[k])
		var col := (Pal.KARTON_3 if light else Pal.TUSZ) if ok else (Pal.ZLE if light else Pal.KREW)
		h.add_child(K.data_lbl(Pal.fmt(cost[k]), 17, col))
		f.add_child(h)
	return f


static func cost_sig(cost: Dictionary) -> String:
	var s := ""
	for k in cost.keys():
		s += "1" if xcount(k) >= float(cost[k]) else "0"
	return s


# ---------------------------------------------------------------- żywioły i miejsca

static func faction(id: String) -> Dictionary:
	for f in xdata().get("factions", []):
		if f.id == id:
			return f
	return {"id": id, "name": id.capitalize(), "color": "#8a7440"}


static func faction_color(id: String) -> Color:
	return Color(str(faction(id).get("color", "#8a7440")))


static func ability(fid: String) -> Dictionary:
	return xdata().get("abilities", {}).get(fid, {"name": "", "desc": ""})


static func place(id) -> Dictionary:
	if typeof(id) == TYPE_DICTIONARY:
		return id
	var idx: Dictionary = xdata().get("place_index", {})
	return idx.get(str(id), {})


static func place_name(id) -> String:
	var p := place(id)
	return str(p.get("name", ""))


static func stations_left(due) -> int:
	if Game.run == null or due == null:
		return 0
	return maxi(0, int(due) - int(Game.run.station))


# ---------------------------------------------------------------- karta

## Karta z talii jako przycisk. cb może być pusty (podgląd).
static func card_widget(card: Dictionary, cb: Callable = Callable(), w: float = 118.0, dim: bool = false) -> Button:
	var fid := str(card.get("faction", ""))
	var col := faction_color(fid)
	var ab := ability(fid)
	var b := Button.new()
	b.custom_minimum_size = Vector2(w, w * 1.5)
	b.focus_mode = Control.FOCUS_NONE
	b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if cb.is_valid() else Control.CURSOR_ARROW
	var normal := K.flat(Pal.KARTON_3, 3, col, 0, 0)
	normal.set_corner_radius_all(6)
	var hover := K.flat(Pal.KARTON, 3, Pal.LAMPA, 0, 0)
	hover.set_corner_radius_all(6)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover if cb.is_valid() else normal)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("hover_pressed", hover)
	b.add_theme_stylebox_override("disabled", normal)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var p := place(card.get("home", ""))
	var tip := "%s · %d l.\n%s: %s. %s" % [str(card.get("name", "")), int(card.get("age", 0)), faction(fid).name, ab.get("name", ""), ab.get("desc", "")]
	if not p.is_empty():
		tip += "\nZ: %s (%s)" % [p.get("name", ""), p.get("where", "")]
	if int(card.get("poison", 0)) > 0:
		tip += "\nZatruta: następne zagranie zada połowę obrażeń."
	b.tooltip_text = tip
	if cb.is_valid():
		b.pressed.connect(cb)
	if Sprites.has_method("card"):
		return _card_tex_widget(b, card, w, dim, ab)
	var v := K.vbox(2)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 5
	v.offset_right = -5
	v.offset_top = 5
	v.offset_bottom = -5
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var band := K.panel(col, 4, 1)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fl := K.lbl(faction(fid).name.to_upper(), 10, Pal.TUSZ if col.get_luminance() > 0.5 else Pal.KARTON_3, "maszyna_b")
	fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	band.add_child(fl)
	v.add_child(band)
	var img_tex: Texture2D = null
	if Sprites.has_method("card"):
		img_tex = Sprites.card(card)
	if img_tex == null:
		img_tex = Sprites.portrait(card.get("look", {}), 64)
	var img := K.tex(img_tex, w * 0.56)
	img.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(img)
	var nm := K.lbl(str(card.get("name", "")), 11, Pal.TUSZ, "maszyna_b")
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(nm)
	var age := K.lbl("%d lat" % int(card.get("age", 0)), 16, Pal.KREW, "dane")
	age.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(age)
	var al := K.lbl(str(ab.get("name", "")), 10, Pal.TUSZ_2)
	al.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	al.clip_text = true
	v.add_child(al)
	b.add_child(v)
	if int(card.get("poison", 0)) > 0:
		var st := K.stamp("Trucizna")
		st.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		st.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(st)
	if dim:
		b.modulate = Color(1, 1, 1, 0.45)
	return b


## Wariant z gotową kartą pixel-art (48×72) ze Sprites.card, skalowaną całkowicie.
static func _card_tex_widget(b: Button, card: Dictionary, w: float, dim: bool, ab: Dictionary) -> Button:
	var h := w * 1.5
	var clear := StyleBoxEmpty.new()
	var hov := K.flat(Color(0, 0, 0, 0), 2, Pal.LAMPA, 0, 0)
	hov.draw_center = false
	var clickable: bool = b.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND
	for st in ["normal", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, clear)
	for st in ["hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, hov if clickable else clear)
	var v := K.vbox(2)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 4
	v.offset_right = -4
	v.offset_top = 4
	v.offset_bottom = -2
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tr := TextureRect.new()
	tr.texture = Sprites.card(card, int(w))
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(w, h)
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(tr)
	var al := K.lbl(str(ab.get("name", "")), 10, Pal.LAMPA)
	al.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	al.custom_minimum_size.x = w
	al.clip_text = true
	v.add_child(al)
	b.custom_minimum_size = Vector2(w + 8, h + 24)
	b.add_child(v)
	if dim:
		b.modulate = Color(1, 1, 1, 0.45)
	return b
