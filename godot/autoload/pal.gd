extends Node
## Paleta, fonty i formatowanie liczb. Wspólne dla sceny, UI i minigier.

const SCIANA := Color("#1c322d")
const SCIANA_2 := Color("#14241f")
const SCIANA_3 := Color("#27443c")
const KARTON := Color("#d8c8a4")
const KARTON_2 := Color("#c2ae84")
const KARTON_3 := Color("#e6d9bb")
const TUSZ := Color("#231d15")
const TUSZ_2 := Color("#5b4d38")
const LAMPA := Color("#f0b04a")
const KREW := Color("#8e2320")
const KREW_2 := Color("#c23a30")
const SUKNO := Color("#3b1214")
const SUKNO_2 := Color("#2a0c0e")
const SNIEDZ := Color("#6fae9c")
const CZERN := Color("#0b0d0c")
const ZLE := Color("#e0735f")

## Pliki fontów, jeśli ktoś je doda do res://fonts. Bez nich używane są fonty systemowe.
const FONT_FILES := {
	"gotyk": "res://fonts/GrenzeGotisch.ttf",
	"maszyna": "res://fonts/CourierPrime-Regular.ttf",
	"maszyna_b": "res://fonts/CourierPrime-Bold.ttf",
	"dane": "res://fonts/Jersey10-Regular.ttf",
}
const FONT_SYSTEM := {
	"gotyk": ["Grenze Gotisch", "Old English Text MT", "Georgia"],
	"maszyna": ["Courier Prime", "Courier New"],
	"maszyna_b": ["Courier Prime", "Courier New"],
	"dane": ["Jersey 10", "Consolas", "Courier New"],
}
const FONT_WEIGHT := {"gotyk": 800, "maszyna": 400, "maszyna_b": 700, "dane": 400}

var _fonts := {}


## role: gotyk | maszyna | maszyna_b | dane
func font(role: String) -> Font:
	if _fonts.has(role):
		return _fonts[role]
	var f: Font
	var path: String = FONT_FILES.get(role, "")
	if path != "" and ResourceLoader.exists(path):
		# Zaimportowany font trafia też do buildów (sam plik .ttf nie)
		var base: Font = load(path)
		if role == "gotyk":
			# Grenze Gotisch to font zmienny: grubość 800 jak w wersji webowej
			var fv := FontVariation.new()
			fv.base_font = base
			fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): FONT_WEIGHT[role]}
			f = fv
		else:
			f = base
	elif path != "" and FileAccess.file_exists(path):
		var ff := FontFile.new()
		ff.load_dynamic_font(path)
		f = ff
	else:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(FONT_SYSTEM.get(role, ["Courier New"]))
		sf.font_weight = FONT_WEIGHT.get(role, 400)
		sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		f = sf
	_fonts[role] = f
	return f


## 1234 -> "1,2 tys." (jak TTH.fmt)
func fmt(n) -> String:
	var v := float(n)
	if is_inf(v):
		return "∞"
	var a := absf(v)
	if a < 1000.0:
		var s := str(floorf(v * 10.0) / 10.0)
		if s.ends_with(".0"):
			s = s.substr(0, s.length() - 2)
		return s.replace(".", ",")
	var steps := [[1e12, " bln"], [1e9, " mld"], [1e6, " mln"], [1e3, " tys."]]
	for st in steps:
		if a >= st[0]:
			var s2 := str(floorf(v / st[0] * 10.0) / 10.0)
			if s2.ends_with(".0"):
				s2 = s2.substr(0, s2.length() - 2)
			return s2.replace(".", ",") + st[1]
	return str(int(v))
