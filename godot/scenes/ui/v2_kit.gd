extends RefCounted
## Wspólne pomocniki UI wersji 0.2 (UI-GRA): bezpieczny dostęp do Cond (z podmianą w testach),
## złoto drzewka, nazwy przedmiotów, arkusze nakładek.

const K = preload("res://scenes/ui/theme_kit.gd")
const GOLD_FALLBACK := Color("#d6b25e")

## Testy podstawiają tu udawanego konduktora (tests/ui_v2_fake_cond.gd).
static var mock = null
static var _gold = null


static func cond():
	if mock != null:
		return mock
	return Cond


## Wywołanie metody Cond z wartością domyślną, gdy jej nie ma (zaślepka, starsza wersja).
static func c(method: String, args: Array = [], def = null):
	var o = cond()
	if o == null or not o.has_method(method):
		return def
	var v = o.callv(method, args)
	if def != null and v == null:
		return def
	return v


static func cd(method: String, args: Array = []) -> Dictionary:
	var v = c(method, args, {})
	return v if typeof(v) == TYPE_DICTIONARY else {}


static func ca(method: String, args: Array = []) -> Array:
	var v = c(method, args, [])
	return v if typeof(v) == TYPE_ARRAY else []


static func cb(method: String, args: Array = [], def: bool = false) -> bool:
	return bool(c(method, args, def))


static func cf(method: String, args: Array = [], def: float = 0.0) -> float:
	return float(c(method, args, def))


## view.v2 albo widok z Cond (gdy Game.view() go nie dokleja).
static func v2view() -> Dictionary:
	var v := cd("view_v2")
	return v


static func run_ok() -> bool:
	return Game.run != null and not Game.run.get("over", false)


## Złoty kolor napisów drzewka. Pal.ZLOTO, jeśli GRAFIKA go doda, inaczej stała lokalna.
static func gold() -> Color:
	if _gold == null:
		var m: Dictionary = Pal.get_script().get_script_constant_map()
		_gold = m.get("ZLOTO", GOLD_FALLBACK)
	return _gold


static func story() -> Dictionary:
	return Data.story if typeof(Data.story) == TYPE_DICTIONARY else {}


static func rules() -> Dictionary:
	var r = Data.get("v2")
	return r if typeof(r) == TYPE_DICTIONARY else {}


## Linia z listy w story_v2 (np. ["trader", "greet"]). Wybór stały dla danego ziarna, żeby tekst nie migał.
static func line(path: Array, seed_v: int = 0, fallback: String = "") -> String:
	var cur = story()
	for k in path:
		if typeof(cur) != TYPE_DICTIONARY:
			return fallback
		cur = cur.get(k)
	if typeof(cur) == TYPE_ARRAY and not cur.is_empty():
		return str(cur[absi(seed_v) % cur.size()])
	if typeof(cur) == TYPE_STRING:
		return cur
	return fallback


static func item_name(id: String) -> String:
	var o = cond()
	if o != null and o.has_method("item_name"):
		return str(o.item_name(id))
	var r := rules()
	for key in ["items", "meds"]:
		var d = r.get(key)
		if typeof(d) == TYPE_DICTIONARY and d.has(id) and typeof(d[id]) == TYPE_DICTIONARY and d[id].has("name"):
			return str(d[id].name)
	return Data.item_name(id)


static func count(id: String) -> float:
	if Game.run == null:
		return 0.0
	var n := float(Game.run.items.get(id, 0))
	var x = Game.run.get("x")
	if typeof(x) == TYPE_DICTIONARY and typeof(x.get("inv")) == TYPE_DICTIONARY:
		n += float(x.inv.get(id, 0))
	return n


static func sec(v: float) -> String:
	return ("%.1f s" % maxf(0.0, v)).replace(".", ",")


static func pct(v: float) -> String:
	return "%d%%" % int(round(v * 100.0))


## Ikona i liczba (koszty i produkty maszyn). Brakujące na czerwono (Pal.KREW).
static func amounts(cost: Dictionary, check: bool, light: bool = false) -> HFlowContainer:
	var f := K.flow(9, 3)
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for k in cost.keys():
		var h := K.hbox(2)
		h.tooltip_text = item_name(str(k))
		h.mouse_filter = Control.MOUSE_FILTER_STOP
		h.add_child(K.icon(str(k), 16))
		var ok := not check or count(str(k)) >= float(cost[k])
		var col := (Pal.KARTON_3 if light else Pal.INK) if ok else Pal.ZLE
		h.add_child(K.data_lbl(Pal.fmt(cost[k]), 17, col))
		f.add_child(h)
	return f


## Arkusz nakładki (ciemny, jak ekrany main/overlays). Zwraca {root, body, buttons}.
static func sheet(title_text: String, width: float, vw: float) -> Dictionary:
	var p := K.panel(Pal.CZERN, 24, 20, 1, Pal.KARTON_2)
	p.custom_minimum_size = Vector2(minf(width, vw - 32.0), 0)
	var v := K.vbox(10)
	p.add_child(v)
	var t := K.title(title_text, 30, Pal.KARTON)
	t.visible = title_text != ""
	v.add_child(t)
	var body := K.vbox(8)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(0, 4)
	v.add_child(pad)
	var h := K.hbox(8)
	h.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(h)
	K.close_x(p)
	return {"root": p, "body": body, "buttons": h, "title": t}


## Przewijana część arkusza, gdy treść może być długa.
static func scroll(child: Control, max_h: float) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var mm := MarginContainer.new()
	mm.add_theme_constant_override("margin_right", 10)
	mm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mm.add_child(child)
	sc.add_child(mm)
	sc.custom_minimum_size = Vector2(0, max_h)
	return sc


## Mały ciemny „chip” HUD-u: półprzezroczysty panel z cienką ramką.
static func chip(px: float = 8, py: float = 4) -> PanelContainer:
	var p := K.panel(Color(Pal.CZERN, 0.82), px, py, 1, Color(Pal.KARTON_2, 0.35))
	return p


## Przycisk HUD-u (mały, ciemny).
static func hbtn(text: String, cb: Callable, tip: String = "") -> Button:
	var b := K.btn(text, "dark", cb, tip)
	b.add_theme_font_size_override("font_size", 11)
	return b
