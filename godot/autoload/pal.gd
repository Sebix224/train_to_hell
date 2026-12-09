extends Node
## Paleta, fonty i formatowanie liczb. Wspólne dla sceny, UI i minigier.

## Paleta 0.2: szarości, biel, czerń i fiolet. Bez żółtego, zielonego i czerwonego
## (wyjątek: ZLOTO tylko na napisy w drzewku ulepszeń). Nazwy stałych zostają dla zgodności.
const SCIANA := Color("#211d2b")      # ściany i tła paneli: ciemny fiolet z szarością
const SCIANA_2 := Color("#17141f")
const SCIANA_3 := Color("#2f2a3c")
const KARTON := Color("#d6d2dc")      # papier biletów i kart: chłodna biel z popiołem
const KARTON_2 := Color("#b4afbd")
const KARTON_3 := Color("#ebe8f0")
const TUSZ := Color("#16131c")        # atrament: czerń z fioletem
const TUSZ_2 := Color("#4a4458")
const LAMPA := Color("#9b7fe0")       # akcent (dawniej bursztyn): jasny fiolet
const KREW := Color("#4b2770")        # dawna czerwień: ciemny fiolet
const KREW_2 := Color("#7a48b5")
const SUKNO := Color("#24152f")       # sukno demona
const SUKNO_2 := Color("#170d20")
const SNIEDZ := Color("#b3bfd6")      # „dobrze”: srebro
const CZERN := Color("#0a090d")
const ZLE := Color("#c99af2")         # „źle”: liliowy

## Nowe barwy 0.2
const FIOLET := Color("#6b46b0")
const FIOLET_2 := Color("#3a2463")
const LILIA := Color("#c3aef0")
const SREBRO := Color("#c4cad8")
const POPIEL := Color("#7c7887")
const GRANAT := Color("#1d2547")
const BIEL := Color("#f2f0f6")
# Odpowiedź autorki: pola z tekstem ciemne (gra w nocy), napisy jasne
const PAPIER := Color("#2a2535")     # tło biletów i kart
const PAPIER_2 := Color("#231f2d")
const PAPIER_3 := Color("#363045")   # przyciski wyboru, komórki, portrety
const PAPIER_HOVER := Color("#433c55")
const INK := Color("#d6d2dc")        # napis na ciemnym bilecie
const INK_2 := Color("#a9a3b5")
## Złoto: wyłącznie napisy w drzewku ulepszeń
const ZLOTO := Color("#d9b45a")
const ZLOTO_2 := Color("#a8862f")
## Drobne czerwone detale (pasek, but, pomidor) — nigdy tła
const CZERWIEN_DETAL := Color("#b3262e")
## Odpowiedź autorki: kolory mówiących. Pasażer w tle, pasażer w rozmowie (liliowy jak na jej obrazku),
## informacje o rozmowach (inny kolor, pasujący do otoczenia, ale widoczny) i słowa gracza (tylko jego).
const MOWI_TLO := Color("#bdb8c8")
const MOWI_ROZMOWA := Color("#c8a8ff")
const INFO_ROZMOWA := Color("#9cc8f0")
const GRACZ := Color("#ffb36b")
## Życie 0 (odpowiedź autorki): duch starszego konduktora, jego słowa i ekran „Nie uciekniesz.”
const DUCH := Color("#d8efec")
## Prompt 22: jasny morski kolor mini samouczka (kółko wokół pierwszej kartki i napis na dole ekranu).
const MORSKI := Color("#8fe3d8")

## Pliki fontów, jeśli ktoś je doda do res://fonts. Bez nich używane są fonty systemowe.
const FONT_FILES := {
	"gotyk": "res://fonts/GrenzeGotisch.ttf",
	"maszyna": "res://fonts/CourierPrime-Regular.ttf",
	"maszyna_b": "res://fonts/CourierPrime-Bold.ttf",
	"dane": "res://fonts/Jersey10-Regular.ttf",
	# odręczne pisma na kartkach (odpowiedź autorki: atrament, ołówek, długopis)
	"pioro": "res://fonts/MarckScript-Regular.ttf",
	"dlugopis": "res://fonts/Kalam-Regular.ttf",
	"dlugopis_2": "res://fonts/Caveat.ttf",
	"olowek": "res://fonts/ReenieBeanie.ttf",
	"olowek_2": "res://fonts/PatrickHand-Regular.ttf",
}
const FONT_SYSTEM := {
	"gotyk": ["Grenze Gotisch", "Old English Text MT", "Georgia"],
	"maszyna": ["Courier Prime", "Courier New"],
	"maszyna_b": ["Courier Prime", "Courier New"],
	"dane": ["Jersey 10", "Consolas", "Courier New"],
	"pioro": ["Marck Script", "Segoe Script", "Courier New"],
	"dlugopis": ["Kalam", "Segoe Print", "Courier New"],
	"dlugopis_2": ["Caveat", "Segoe Print", "Courier New"],
	"olowek": ["Reenie Beanie", "Segoe Print", "Courier New"],
	"olowek_2": ["Patrick Hand", "Segoe Print", "Courier New"],
}
const FONT_WEIGHT := {"gotyk": 800, "maszyna": 400, "maszyna_b": 700, "dane": 400, "dlugopis_2": 500}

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
		if role == "gotyk" or role == "dlugopis_2":
			# Grenze Gotisch i Caveat to fonty zmienne: grubość z FONT_WEIGHT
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
