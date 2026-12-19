extends Node
## Proceduralne tekstury pixel-art (port sprites.js) oraz części postaci do animacji w scenie.
## Wszystko powstaje z prostokątów na małych Image i trafia do cache jako ImageTexture.
## Metody R/P/E/G/shade są używane też przez scenę (world_art.gd).

# ---------- paleta osób ----------

const SKIN := [Color("#e8dcd7"), Color("#cbb8b0"), Color("#a38e85"), Color("#78655e"), Color("#4f403c")]
const HAIR := [Color("#141218"), Color("#362b31"), Color("#5c4e56"), Color("#d4cedb"), Color("#5e3a80"), Color("#8c8e99"), Color("#e7e4ed")]
const TOP := [Color("#5a3a7a"), Color("#2b3a6e"), Color("#5f6372"), Color("#8f78b8"), Color("#3d2a55"), Color("#cfcbd6"), Color("#323138"), Color("#7a5a9e")]
const PANTS := [Color("#2b2e3a"), Color("#45414a"), Color("#44454a"), Color("#67656a"), Color("#1c1c20"), Color("#4a3856")]

## Odpowiedź autorki (pkt 17): ubrania w kolorach i wzorach mody frakcji (story_v2.factionFashion).
## look.fac = frakcja domu pasażera (Ext.decorate_passenger). Bez look.fac zostaje dawna szara paleta.
const FASHION := {
	"woda": {"top": ["#2f5f8a", "#3d7aa6", "#6f8796", "#24486b"], "pants": ["#2b4a66", "#5d6b78"], "knee": ["#8fb3cc", "#a9b4be"], "acc": ["#c9a24a"], "motif": "shell"},
	"ogien": {"top": ["#a8302b", "#c23b2e", "#8a2621"], "pants": ["#7a231f", "#e8e3e0"], "acc": ["#f0ece6", "#e8c040"], "motif": "tri", "short": true},
	"ziemia": {"top": ["#3f6b3a", "#2f5530", "#5a4632", "#1e1e1c"], "pants": ["#3b2e22", "#1c1c1a", "#2f4a2c"], "acc": ["#d0533a", "#3d7ad0", "#e0b030", "#9a4ad0", "#6fae5a"], "motif": "stripes"},
	"powietrze": {"top": ["#eceef2", "#dfe6ee", "#f4f4f6"], "pants": ["#d6dde6", "#e9ecf0"], "acc": ["#6fa0d8", "#5a7fc0", "#8a7ad8", "#4fb0b8"], "motif": "dots"},
	"blyskawica": {"top": ["#e8e8ee", "#2f4f9a", "#d8c040"], "pants": ["#2a3f7a", "#e4e4ea"], "acc": ["#f2d64a", "#4a6fd0", "#ffffff"], "motif": "zigzag"},
	"lod": {"top": ["#141418", "#1e1e24", "#ecedf2"], "pants": ["#121216", "#e6e7ec"], "acc": ["#e8f4ff", "#ffd6f2", "#d0f0ff"], "motif": "diamond"},
	"lawa": {"top": ["#1e1a18", "#4a2f22", "#8a2a1e"], "pants": ["#2a201b", "#3d2a1f"], "acc": ["#e8c040", "#e07a28", "#c0302a"], "motif": "ribbon"},
}
const FASHION_IDS := ["woda", "ogien", "ziemia", "powietrze", "blyskawica", "lod", "lawa"]
const HATS := [
	[Color("#726a7a"), Color("#4e4954")],
	[Color("#131318"), Color("#b3262e")],  # KEEP_COLOR czerwony pasek: drobny detal
	[Color("#7f4fa0"), Color("#5b3674")],
	[Color("#d2cbd9"), Color("#693c87")],
]
## Znaki szczególne (odpowiedź autorki: dużo, żeby odróżniać osoby). Bity look.marks w tej kolejności;
## słowa w story_v2.pax.details.marks (ta sama kolejność).
const MARKS := ["scarCheek", "scarBrow", "earrings", "noseRing", "browPierce", "lipRing", "tattooTear", "tattooStar", "freckles", "mole", "moustache"]
const METAL := Color("#dcd8e6")
const TATTOO := Color("#3b2f57")
const INK := Color("#19171a")
const WHITE_EYE := Color("#eae3f2")
const SHOE := Color("#161517")
const LIP_F := Color("#8358a0")
const BLUSH := Color("#c095dc")
const MOUTH_IN := Color("#2c1a37")
const LAMPA := Color("#bc95f0")

## Płótno części postaci: wspólny układ współrzędnych, punkt zaczepienia w biodrze.
const FW := 41
const FH := 84
const FO := Vector2i(20, 58)

var _tex := {}
var _parts := {}

# ---------- prymitywy ----------


func new_img(w: int, h: int) -> Image:
	return Image.create(maxi(1, w), maxi(1, h), false, Image.FORMAT_RGBA8)


func tex(img: Image) -> ImageTexture:
	return ImageTexture.create_from_image(img)


func R(img: Image, c: Color, x, y, w, h) -> void:
	var iw := int(w)
	var ih := int(h)
	if iw <= 0 or ih <= 0:
		return
	var r := Rect2i(int(x), int(y), iw, ih).intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	if r.size.x <= 0 or r.size.y <= 0:
		return
	if c.a >= 0.999:
		img.fill_rect(r, c)
	else:
		for yy in range(r.position.y, r.end.y):
			for xx in range(r.position.x, r.end.x):
				img.set_pixel(xx, yy, img.get_pixel(xx, yy).blend(c))


func clear(img: Image, x, y, w, h) -> void:
	var r := Rect2i(int(x), int(y), int(w), int(h)).intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	if r.size.x > 0 and r.size.y > 0:
		img.fill_rect(r, Color(0, 0, 0, 0))


## Wielokąt bez wygładzania: pts = [x0, y0, x1, y1, ...]
func P(img: Image, c: Color, pts: Array) -> void:
	var min_y := 1e9
	var max_y := -1e9
	for i in range(1, pts.size(), 2):
		min_y = minf(min_y, pts[i])
		max_y = maxf(max_y, pts[i])
	var n := pts.size()
	for y in range(int(floor(min_y)), int(ceil(max_y)) + 1):
		var yc := y + 0.5
		var xs: Array = []
		for i in range(0, n, 2):
			var x0: float = pts[i]
			var y0: float = pts[i + 1]
			var x1: float = pts[(i + 2) % n]
			var y1: float = pts[(i + 3) % n]
			if (y0 <= yc and y1 > yc) or (y1 <= yc and y0 > yc):
				xs.append(x0 + (yc - y0) / (y1 - y0) * (x1 - x0))
		xs.sort()
		var k := 0
		while k + 1 < xs.size():
			var a := roundi(xs[k])
			var b := roundi(xs[k + 1])
			if b > a:
				R(img, c, a, y, b - a, 1)
			k += 2


func E(img: Image, c: Color, cx, cy, rx, ry) -> void:
	var irx := float(rx)
	var iry := int(ry)
	for y in range(-iry, iry + 1):
		var w := irx * sqrt(maxf(0.0, 1.0 - float(y * y) / (float(ry) * float(ry) + 0.25)))
		var a := roundi(float(cx) - w)
		R(img, c, a, roundi(float(cy) + y), maxi(1, roundi(float(cx) + w) - a), 1)


func G(img: Image, rows: Array, pal: Dictionary, ox := 0, oy := 0) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if pal.has(ch):
				var px := ox + x
				var py := oy + y
				if px >= 0 and py >= 0 and px < w and py < h:
					img.set_pixel(px, py, pal[ch])


## amt < 0 przyciemnia, amt > 0 rozjaśnia (jak shade w JS)
func shade(c: Color, amt: float) -> Color:
	var t := 0.0 if amt < 0.0 else 1.0
	var p := absf(amt)
	return Color(
		roundf((c.r + (t - c.r) * p) * 255.0) / 255.0,
		roundf((c.g + (t - c.g) * p) * 255.0) / 255.0,
		roundf((c.b + (t - c.b) * p) * 255.0) / 255.0,
		c.a)


func rgba(r: int, g: int, b: int, a: float) -> Color:
	return Color(r / 255.0, g / 255.0, b / 255.0, a)


func tinted(src: Image, color: Color) -> Image:
	var out := new_img(src.get_width(), src.get_height())
	for y in src.get_height():
		for x in src.get_width():
			var a := src.get_pixel(x, y).a
			if a > 0.0:
				out.set_pixel(x, y, Color(color.r, color.g, color.b, a))
	return out


func flipped(src: Image) -> Image:
	var out := src.duplicate()
	out.flip_x()
	return out


## Skaluje mały obraz do size×size bez wygładzania, wyśrodkowany.
func blit(base: Image, size: int) -> Image:
	var out := new_img(size, size)
	var k := minf(float(size) / base.get_width(), float(size) / base.get_height())
	var w := maxi(1, roundi(base.get_width() * k))
	var h := maxi(1, roundi(base.get_height() * k))
	var sc := base.duplicate()
	sc.resize(w, h, Image.INTERPOLATE_NEAREST)
	out.blit_rect(sc, Rect2i(0, 0, w, h), Vector2i((size - w) >> 1, (size - h) >> 1))
	return out


func _cached(key: String, maker: Callable) -> Texture2D:
	if _tex.has(key):
		return _tex[key]
	if _tex.size() > 1500:
		_tex.clear()
	var t := tex(maker.call())
	_tex[key] = t
	return t


# ---------- wygląd ----------


func _li(L: Dictionary, k: String, d := 0) -> int:
	return int(L.get(k, d))


func look_hash(L: Dictionary) -> int:
	return (_li(L, "skin") + _li(L, "hair") * 5 + _li(L, "hairStyle") * 35 + _li(L, "top") * 210
		+ _li(L, "topStyle") * 1680 + _li(L, "pants") * 6720 + (_li(L, "hat", -1) + 1) * 40320
		+ _li(L, "glasses") * 201600 + _li(L, "beard") * 403200 + _li(L, "age", 1) * 806400
		+ (1 if str(L.get("gender", "m")) == "f" else 0) * 2419200 + _li(L, "era") * 4838400
		+ _li(L, "suitcase") * 48384000 + _li(L, "gear") * 96768000
		+ _li(L, "bag") * 193536000 + _li(L, "bagV") * 774144000 + _li(L, "bagC") * 4644864000
		+ _li(L, "band") * 23224320000 + (FASHION_IDS.find(str(L.get("fac", ""))) + 1) * 300000000000
		+ _li(L, "marks") * 2400000000000)


func has_mark(L: Dictionary, id: String) -> bool:
	var i := MARKS.find(id)
	return i >= 0 and (_li(L, "marks") >> i) & 1 == 1


## Kolczyk na twarzy: ciemny metal na jasnej skórze, jasny na ciemnej (kolczyki w uszach zawsze jasne).
func _ring_c(L: Dictionary) -> Color:
	return Color("#6f6a7c") if _li(L, "skin") < 2 else METAL


func _dot_c(L: Dictionary, skin: Color) -> Color:
	return shade(skin, -0.32 if _li(L, "skin") < 3 else -0.5)


## Blizna: jaśniejsza na ciemnej skórze, różowofioletowa na jasnej.
func _scar_c(L: Dictionary, skin: Color) -> Color:
	return shade(skin, 0.3) if _li(L, "skin") >= 2 else Color("#a77a95")


## Znaki szczególne na małej głowie postaci. view: F przód, P profil, B tył; sh przesunięcie twarzy (patrzy w lewo).
func _head_marks(img: Image, L: Dictionary, g: Dictionary, view: String, sh: int = 0) -> void:
	if _li(L, "marks") == 0:
		return
	var cx: int = g.cx
	var ey: int = g.ey
	var skin: Color = g.skin
	var dot := _dot_c(L, skin)
	var ring := _ring_c(L)
	if view == "B":
		if has_mark(L, "earrings"):
			R(img, METAL, cx - 6, ey + 3, 1, 1)
			R(img, METAL, cx + 6, ey + 3, 1, 1)
		return
	var sc := _scar_c(L, skin)
	if view == "P":
		if has_mark(L, "freckles"):
			R(img, dot, cx + 2, ey + 2, 1, 1)
			R(img, dot, cx + 4, ey + 3, 1, 1)
		if has_mark(L, "scarCheek"):
			R(img, sc, cx + 1, ey + 3, 1, 1)
			R(img, sc, cx + 2, ey + 4, 1, 1)
		if has_mark(L, "scarBrow"):
			R(img, sc, cx + 3, ey - 2, 1, 2)
		if has_mark(L, "tattooTear"):
			R(img, TATTOO, cx + 3, ey + 2, 1, 1)
		if has_mark(L, "tattooStar"):
			R(img, TATTOO, cx + 2, ey + 3, 1, 1)
		if has_mark(L, "mole"):
			R(img, shade(skin, -0.6), cx + 3, ey + 5, 1, 1)
		if has_mark(L, "moustache"):
			R(img, g.hc, cx + 3, ey + 3, 3, 1)
		if has_mark(L, "noseRing"):
			R(img, ring, cx + 6, ey + 3, 1, 1)
		if has_mark(L, "lipRing"):
			R(img, ring, cx + 5, ey + 5, 1, 1)
		if has_mark(L, "browPierce"):
			R(img, ring, cx + 5, ey - 2, 1, 1)
		if has_mark(L, "earrings"):
			R(img, METAL, cx, ey + 3, 1, 1)
		return
	var lx := cx - 4 + sh
	var rx := cx + 2 + sh
	if has_mark(L, "freckles"):
		R(img, dot, cx - 2 + sh, ey + 2, 1, 1)
		R(img, dot, cx + 2 + sh, ey + 2, 1, 1)
	if has_mark(L, "scarCheek"):
		R(img, sc, cx - 3 + sh, ey + 2, 1, 1)
		R(img, sc, cx - 4 + sh, ey + 3, 1, 1)
	if has_mark(L, "scarBrow"):
		R(img, sc, lx + 1, ey - 2, 1, 2)
	if has_mark(L, "tattooTear"):
		R(img, TATTOO, rx + 1, ey + 3, 1, 1)
	if has_mark(L, "tattooStar"):
		R(img, TATTOO, cx + 4 + sh, ey + 4, 1, 1)
	if has_mark(L, "mole"):
		R(img, shade(skin, -0.6), cx - 3 + sh, ey + 4, 1, 1)
	if has_mark(L, "moustache"):
		R(img, g.hc, cx - 2 + sh, ey + 3, 5, 1)
	if has_mark(L, "noseRing"):
		R(img, ring, cx + 1 + sh, ey + 3, 1, 1)
	if has_mark(L, "lipRing"):
		R(img, ring, cx + 1 + sh, ey + 5, 1, 1)
	if has_mark(L, "browPierce"):
		R(img, ring, rx + 2, ey - 1, 1, 1)
	if has_mark(L, "earrings"):
		R(img, METAL, cx - 6, ey + 3, 1, 1)
		R(img, METAL, cx + 6, ey + 3, 1, 1)


## Znaki szczególne na portrecie (twarz 18×19 px, ey = wiersz oczu). Kolczyki w uszach osobno, na wierzchu.
func _bust_marks(g0: Image, L: Dictionary, cx: int, ey: int, skin: Color, hc: Color, f: bool) -> void:
	if _li(L, "marks") == 0:
		return
	var dot := _dot_c(L, skin)
	var ring := _ring_c(L)
	var sc := _scar_c(L, skin)
	var scD := shade(skin, -0.3)
	if has_mark(L, "freckles"):
		for q in [Vector2i(-6, 5), Vector2i(-4, 4), Vector2i(-2, 5), Vector2i(1, 5), Vector2i(3, 4), Vector2i(6, 5), Vector2i(-7, 6), Vector2i(5, 6)]:
			R(g0, dot, cx + q.x, ey + q.y, 1, 1)
	if has_mark(L, "scarCheek"):
		for i in 4:
			R(g0, sc, cx - 3 - i, ey + 5 + i, 1, 1)
		for q in [Vector2i(-5, 5), Vector2i(-3, 7), Vector2i(-6, 6), Vector2i(-4, 8)]:
			R(g0, scD, cx + q.x, ey + q.y, 1, 1)
	if has_mark(L, "scarBrow"):
		R(g0, sc, cx - 6, ey - 5, 1, 5)
	if has_mark(L, "tattooTear"):
		R(g0, TATTOO, cx + 5, ey + 5, 1, 2)
	if has_mark(L, "tattooStar"):
		R(g0, TATTOO, cx + 6, ey + 7, 1, 3)
		R(g0, TATTOO, cx + 5, ey + 8, 3, 1)
	if has_mark(L, "mole"):
		R(g0, shade(skin, -0.6), cx - 7, ey + 9, 2, 2)
	if has_mark(L, "moustache"):
		R(g0, hc, cx - 4, ey + 7, 9, 2)
		R(g0, shade(hc, -0.3), cx - 4, ey + 8, 1, 1)
		R(g0, shade(hc, -0.3), cx + 4, ey + 8, 1, 1)
	if has_mark(L, "noseRing"):
		R(g0, ring, cx + 1, ey + 7, 2, 1)
		R(g0, ring, cx + 2, ey + 6, 1, 1)
	if has_mark(L, "lipRing"):
		R(g0, ring, cx + 1, ey + (11 if f else 10), 2, 1)
	if has_mark(L, "browPierce"):
		R(g0, ring, cx + 6, ey - 5, 1, 1)
		R(g0, ring, cx + 6, ey - 1, 1, 1)


func _bust_earrings(g0: Image, L: Dictionary, cx: int, ey: int) -> void:
	if not has_mark(L, "earrings"):
		return
	for x in [cx - 10, cx + 9]:
		R(g0, METAL, x, ey + 4, 1, 2)
		R(g0, METAL, x - 1, ey + 6, 1, 1)
		R(g0, METAL, x + 1, ey + 6, 1, 1)
		R(g0, METAL, x, ey + 7, 1, 1)


func _fashion(L: Dictionary) -> Dictionary:
	return FASHION.get(str(L.get("fac", "")), {})


func _fc(list: Array, i: int) -> Color:
	return Color(String(list[absi(i) % list.size()]))


func _li_top(g: Dictionary) -> int:
	return int(g.get("topI", 0))


func _top_color(L: Dictionary) -> Color:
	var fs := _fashion(L)
	return TOP[clampi(_li(L, "top"), 0, 7)] if fs.is_empty() else _fc(fs.top, _li(L, "top"))


func _hair_color(L: Dictionary) -> Color:
	if _li(L, "age", 1) == 2 and _li(L, "hair") < 5:
		return Color("#b5b3b7")
	return HAIR[clampi(_li(L, "hair"), 0, 6)]


## Geometria i kolory postaci w układzie płótna części (biodro = FO).
func _geo(L: Dictionary) -> Dictionary:
	var g := {}
	var age := _li(L, "age", 1)
	g["f"] = str(L.get("gender", "m")) == "f"
	g["young"] = age == 0
	g["old"] = age == 2
	var skin: Color = SKIN[clampi(_li(L, "skin"), 0, 4)]
	g["skin"] = skin
	g["skinD"] = shade(skin, -0.22)
	g["skinL"] = shade(skin, 0.2)
	var fs := _fashion(L)
	g["fs"] = fs
	g["topI"] = _li(L, "top")
	var top: Color = _top_color(L)
	g["top"] = top
	g["topD"] = shade(top, -0.3)
	g["topL"] = shade(top, 0.24)
	var pants: Color = PANTS[clampi(_li(L, "pants"), 0, 5)] if fs.is_empty() else _fc(fs.pants, _li(L, "pants"))
	g["pants"] = pants
	g["pantsD"] = shade(pants, -0.28)
	g["pantsL"] = shade(pants, 0.15)
	g["skirt"] = g.f and _li(L, "pants") % 2 == 1
	g["hc"] = _hair_color(L)
	g["hd"] = shade(g.hc, -0.3)
	g["cx"] = FO.x
	g["tb"] = FO.y
	var tH := 13 if g.young else 15
	g["tH"] = tH
	g["tt"] = FO.y - tH
	g["half"] = 5 if g.f else 6
	var hb: int = g.tt + (0 if g.old else -1)
	g["hb"] = hb
	g["ht"] = hb - 11
	g["ey"] = hb - 11 + 5
	return g


# ---------- osoba: części ----------

## Zwraca {tex, off}. Część rysuje się w punkcie zaczepienia + off.
## key: FT | ST | FL:<still|kickA|kickB|lift|stand> | SL:<still|kickA|lift|stand|walkA|walkC>
##      FA:<poza> | SA:<poza> | H:<front|l|r|back|P>:<o|c|d|w>:<n|o|y>
func fig_part(look: Dictionary, key: String, mask := false) -> Dictionary:
	var ck := str(look_hash(look)) + "|" + key + ("|m" if mask else "")
	if _parts.has(ck):
		return _parts[ck]
	if _parts.size() > 8000:
		_parts.clear()
	var img := new_img(FW, FH)
	var g := _geo(look)
	var bits := key.split(":")
	match bits[0]:
		"FT":
			_front_torso(img, look, g)
		"ST":
			_side_torso(img, look, g)
		"FL":
			_front_legs(img, g, bits[1])
			_fashion_knees(img, g)
		"SL":
			_side_legs(img, g, bits[1])
			_fashion_knees(img, g)
		"FA":
			_front_arms(img, g, bits[1])
		"SA":
			_side_arms(img, g, bits[1])
		"H":
			if bits[1] == "P":
				_head_profile(img, look, g, bits[2], bits[3])
			elif bits[1] == "back":
				_head_back(img, look, g)
			elif bits[1] == "r":
				_head_front(img, look, g, "l", bits[2], bits[3])
				img.flip_x()
			else:
				_head_front(img, look, g, bits[1], bits[2], bits[3])
	var used := img.get_used_rect()
	var out := {}
	if used.size.x <= 0:
		out = {"tex": tex(new_img(1, 1)), "off": Vector2.ZERO, "size": Vector2.ONE}
	else:
		var cropped := img.get_region(used)
		if mask:
			cropped = tinted(cropped, Color.WHITE)
		out = {"tex": tex(cropped), "off": Vector2(used.position - FO), "size": Vector2(used.size)}
	_parts[ck] = out
	return out


func _front_torso(img: Image, L: Dictionary, g: Dictionary) -> void:
	var cx: int = g.cx
	var tt: int = g.tt
	var tb: int = g.tb
	var tH: int = g.tH
	var half: int = g.half
	R(img, g.skinD, cx - 2, g.hb - 1, 5, 3)
	R(img, g.top, cx - half, tt, half * 2 + 1, tH)
	R(img, g.top, cx - half - 1, tt + 1, half * 2 + 3, 3)
	if not (g.fs as Dictionary).is_empty():
		_fashion_torso(img, g, false)
		R(img, g.topD, cx + half, tt + 1, 1, tH - 1)
		_era_torso(img, L, g, false)
		return
	match _li(L, "topStyle"):
		1:
			R(img, Color("#e2dfe6"), cx - 2, tt, 5, 8)
			R(img, Color("#693c87"), cx, tt + 1, 1, 8)
			R(img, g.topD, cx - 3, tt, 1, 9)
			R(img, g.topD, cx + 3, tt, 1, 9)
		2:
			var y := tt + 1
			while y < tb:
				R(img, g.topL, cx - half, y, half * 2 + 1, 1)
				y += 3
		3:
			var scarf: Color = TOP[(_li(L, "top") + 3) % 8]
			R(img, scarf, cx - half, tt, half * 2 + 1, 3)
			R(img, scarf, cx + 2, tt + 3, 2, 6)
			R(img, LAMPA, cx - 2, tt + 5, 1, 1)
			R(img, LAMPA, cx - 2, tt + 9, 1, 1)
			R(img, g.topD, cx, tt + 3, 1, tH - 3)
		_:
			R(img, g.skinD, cx - 1, tt, 3, 1)
			R(img, g.topD, cx - half, tb - 1, half * 2 + 1, 1)
	R(img, g.topD, cx + half, tt + 1, 1, tH - 1)
	_era_torso(img, L, g, false)


func _side_torso(img: Image, L: Dictionary, g: Dictionary) -> void:
	var cx: int = g.cx
	var tt: int = g.tt
	var tb: int = g.tb
	var tH: int = g.tH
	var w := 7 if g.f else 8
	R(img, g.skinD, cx - 1, g.hb - 1, 3, 3)
	R(img, g.top, cx - 3, tt, w, tH)
	R(img, g.top, cx - 4, tt + 1, w + 1, 3)
	R(img, g.topD, cx - 4, tt + 1, 1, tH - 1)
	if not (g.fs as Dictionary).is_empty():
		_fashion_torso(img, g, true)
		_era_torso(img, L, g, true)
		return
	match _li(L, "topStyle"):
		1:
			R(img, Color("#e2dfe6"), cx + w - 5, tt, 2, 6)
			R(img, Color("#693c87"), cx + w - 4, tt + 1, 1, 7)
			R(img, g.topD, cx + w - 6, tt, 1, 8)
		2:
			var y := tt + 1
			while y < tb:
				R(img, g.topL, cx - 3, y, w, 1)
				y += 3
		3:
			var scarf: Color = TOP[(_li(L, "top") + 3) % 8]
			R(img, scarf, cx - 3, tt, w, 3)
			R(img, scarf, cx + w - 5, tt + 3, 2, 6)
			R(img, LAMPA, cx + w - 4, tt + 5, 1, 1)
			R(img, LAMPA, cx + w - 4, tt + 9, 1, 1)
		_:
			R(img, g.skinD, cx + 1, tt, 2, 1)
			R(img, g.topD, cx - 3, tb - 1, w, 1)
	if g.f:
		R(img, g.topL, cx + w - 4, tt + 4, 1, 3)
	_era_torso(img, L, g, true)


## Wzory z opisów mody frakcji (odpowiedź autorki, pkt 17), w małej skali postaci.
func _fashion_torso(img: Image, g: Dictionary, side: bool) -> void:
	var fs: Dictionary = g.fs
	var acc: Array = fs.get("acc", [])
	var cx: int = g.cx
	var tt: int = g.tt
	var tb: int = g.tb
	var tH: int = g.tH
	var w: int = (7 if g.f else 8) if side else int(g.half) * 2 + 1
	var x0: int = cx - 3 if side else cx - int(g.half)
	match String(fs.get("motif", "")):
		"shell":
			# woda: gradient jak na muszli, falbany i długie warstwy, złoty akcent
			R(img, g.topL, x0, tt, w, 2)
			R(img, shade(g.top, 0.12), x0, tt + 2, w, 2)
			var x := x0
			while x < x0 + w:
				R(img, g.topL, x, tb - 3, 1, 1)
				R(img, g.topL, x + 1, tb - 1, 1, 1)
				x += 2
			R(img, g.topD, x0 - 1, tb, w + 2, 2)
			R(img, g.topL, x0, tb + 1, w, 1)
			R(img, _fc(acc, 0), cx if not side else cx + 2, tt + 1, 1, 2)
		"tri":
			# ogień: trójkąty jako wzorki, płaszcz od bioder w dół zakończony trójkątem
			var k := 0
			var y := tt + 3
			while y < tb - 2:
				var xt := x0 + 1 + (k % 2) * 2
				while xt < x0 + w - 2:
					var c := _fc(acc, k)
					R(img, c, xt + 1, y, 1, 1)
					R(img, c, xt, y + 1, 3, 1)
					xt += 4
				y += 4
				k += 1
			var hw := w
			var yy := tb
			while hw > 1:
				R(img, g.top, x0 + (w - hw) / 2, yy, hw, 1)
				hw -= 2
				yy += 1
			R(img, _fc(acc, 0), cx if not side else x0 + w / 2, yy - 1, 1, 1)
		"stripes":
			# ziemia: paski i kreski w wielu mocnych kolorach, warstwy widoczne na dole
			var i := 0
			var y2 := tt + 2
			var seq := [Color("#1e1e1c"), Color("#5a4632"), _fc(acc, int(g.tH) + _li_top(g)), Color("#1e1e1c"), Color("#5a4632"), _fc(acc, int(g.tH) + _li_top(g) + 1)]
			while y2 < tb - 2:
				R(img, seq[i % seq.size()], x0, y2, w, 1)
				y2 += 2
				i += 1
			R(img, Color("#1e1e1c"), cx if not side else cx + 1, tt + 2, 1, tH - 4)
			R(img, Color("#5a4632"), x0 - 1, tb - 2, w + 2, 2)
			R(img, Color("#1e1e1c"), x0 - 1, tb, w + 2, 1)
		"dots":
			# powietrze: kropki i zawijasy w kolorach z domieszką niebieskiego
			var j := 0
			var y3 := tt + 2
			while y3 < tb - 1:
				var x3 := x0 + 1 + (j % 2) * 2
				while x3 < x0 + w - 1:
					R(img, _fc(acc, j + x3), x3, y3, 1, 1)
					x3 += 4
				y3 += 3
				j += 1
			var sc := _fc(acc, 1)
			R(img, sc, cx - 2 if not side else cx, tt + 5, 2, 1)
			R(img, sc, cx if not side else cx + 2, tt + 6, 1, 2)
			R(img, sc, cx - 1 if not side else cx + 1, tt + 8, 1, 1)
		"zigzag":
			# błyskawica: ostre kąty, wszystko naraz i subtelnie, koronka na brzegu
			var c1 := _fc(acc, int(g.tH))
			for q in w:
				R(img, c1, x0 + q, tt + 5 + (q % 3 if (q / 3) % 2 == 0 else 2 - q % 3), 1, 1)
			var x4 := x0
			while x4 < x0 + w:
				R(img, Color("#ffffff"), x4, tb - 1, 1, 1)
				x4 += 2
		"diamond":
			# lód: czerń i biel, diamentowy akcent, który odbija światło (czasem tęcza)
			var dx := (cx - 4) if not side else (cx + 1)
			var dy := tt + 1
			var d0 := _fc(acc, 0)
			R(img, d0, dx + 1, dy, 1, 1)
			R(img, d0, dx, dy + 1, 3, 1)
			R(img, d0, dx + 1, dy + 2, 1, 1)
			R(img, _fc(acc, 1 + int(g.tH) % 2), dx + 1, dy + 1, 1, 1)
			R(img, d0, cx + 2 if not side else cx + 3, tt + 7, 1, 1)
		"ribbon":
			# lawa: tasiemka w pasie, gradient żółto-czerwony jak popękana ziemia
			var yr := tb - 3
			for q in w:
				var t := float(q) / maxf(1.0, float(w - 1))
				var c2 := _fc(acc, 0).lerp(_fc(acc, 1), t * 2.0) if t < 0.5 else _fc(acc, 1).lerp(_fc(acc, 2), (t - 0.5) * 2.0)
				R(img, c2, x0 + q, yr, 1, 1)
			R(img, Color("#1e1a18"), x0 + w / 3, yr, 1, 1)
			R(img, Color("#1e1a18"), x0 + (2 * w) / 3, yr, 1, 1)
			R(img, _fc(acc, 1), cx if not side else cx + 2, tt + 1, 1, 3)


## Woda: spodnie do kostek, ale do kolan z tkaniny w innym kolorze; ogień: krótkie ubrania (odpowiedź autorki, pkt 17).
func _fashion_knees(img: Image, g: Dictionary) -> void:
	var fs: Dictionary = g.fs
	if fs.is_empty():
		return
	var y0: int = int(g.tb) - 1
	if fs.has("knee"):
		var kc: Color = _fc(fs.knee, 0)
		_swap_rows(img, y0, y0 + 10, {g.pants: kc, g.pantsD: shade(kc, -0.28), g.pantsL: shade(kc, 0.15)})
	if bool(fs.get("short", false)):
		_swap_rows(img, y0 + 11, y0 + 20, {g.pants: g.skin, g.pantsD: g.skinD, g.pantsL: g.skinL})


func _swap_rows(img: Image, ya: int, yb: int, swap: Dictionary) -> void:
	for y in range(maxi(0, ya), mini(img.get_height(), yb)):
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			for from in swap.keys():
				if c.is_equal_approx(from):
					img.set_pixel(x, y, swap[from])
					break


func _front_legs(img: Image, g: Dictionary, pose: String) -> void:
	var cx: int = g.cx
	var skirt: bool = g.skirt
	var legc: Color = g.skin if skirt else g.pants
	var legd: Color = g.skinD if skirt else g.pantsD
	if pose == "stand":
		var B: int = g.tb + 22
		R(img, SHOE, cx - 6, B - 3, 5, 3)
		R(img, SHOE, cx + 1, B - 3, 5, 3)
		R(img, legc, cx - 5, B - 22, 4, 19)
		R(img, legc, cx + 2, B - 22, 4, 19)
		if skirt:
			R(img, g.pantsL, cx - 6, B - 22, 13, 12)
		else:
			R(img, g.pantsD, cx - 1, B - 18, 3, 15)
		return
	var B2: int = g.tb + 16
	var lup := 0
	var rup := 0
	if pose == "kickA":
		lup = 2
	elif pose == "kickB":
		rup = 2
	elif pose == "lift":
		lup = 4
		rup = 4
	R(img, SHOE, cx - 6, B2 - 3 - lup, 5, 3)
	R(img, SHOE, cx + 1, B2 - 3 - rup, 5, 3)
	R(img, legc, cx - 5, B2 - 11, 4, 8 - lup)
	R(img, legc, cx + 2, B2 - 11, 4, 8 - rup)
	R(img, legd, cx - 2, B2 - 11, 1, 8 - lup)
	R(img, legd, cx + 5, B2 - 11, 1, 8 - rup)
	R(img, g.pantsL, cx - 6, B2 - 16, 13, 8 if skirt else 5)
	R(img, g.pantsD, cx - 6, (B2 - 9) if skirt else (B2 - 12), 13, 1)


func _side_legs(img: Image, g: Dictionary, pose: String) -> void:
	var cx: int = g.cx
	var tb: int = g.tb
	var skirt: bool = g.skirt
	var legc: Color = g.skin if skirt else g.pants
	var legd: Color = g.skinD if skirt else g.pantsD
	match pose:
		"stand":
			if skirt:
				R(img, g.skin, cx - 1, tb + 10, 3, 9)
				R(img, g.pantsL, cx - 3, tb, 7, 12)
			else:
				R(img, g.pants, cx - 2, tb, 5, 19)
				R(img, g.pantsD, cx + 1, tb + 2, 1, 17)
			R(img, SHOE, cx - 2, tb + 19, 7, 3)
		"walkA", "walkC":
			var fc: Color = legc if pose == "walkA" else legd
			var bc: Color = legd if pose == "walkA" else legc
			R(img, bc, cx - 2, tb, 3, 8)
			R(img, bc, cx - 4, tb + 7, 3, 7)
			R(img, bc, cx - 5, tb + 13, 3, 6)
			R(img, SHOE, cx - 7, tb + 19, 6, 3)
			R(img, fc, cx, tb, 3, 8)
			R(img, fc, cx + 2, tb + 7, 3, 7)
			R(img, fc, cx + 3, tb + 13, 3, 6)
			R(img, SHOE, cx + 3, tb + 19, 6, 3)
			if skirt:
				R(img, g.pantsL, cx - 3, tb, 8, 11)
		_:
			# siedzi twarzą w prawo: udo poziomo, goleń w dół
			if pose == "kickA":
				R(img, legc, cx + 5, tb + 3, 3, 5)
				R(img, legc, cx + 7, tb + 7, 3, 5)
				R(img, legd, cx + 9, tb + 7, 1, 5)
				R(img, SHOE, cx + 8, tb + 11, 6, 3)
			elif pose == "lift":
				R(img, legc, cx + 5, tb + 3, 3, 6)
				R(img, legd, cx + 7, tb + 3, 1, 6)
				R(img, SHOE, cx + 5, tb + 8, 6, 3)
			else:
				R(img, legc, cx + 5, tb + 3, 3, 10)
				R(img, legd, cx + 7, tb + 3, 1, 10)
				R(img, SHOE, cx + 5, tb + 13, 6, 3)
			if skirt:
				R(img, g.pantsL, cx - 4, tb - 1, 13, 6)
				R(img, g.pantsD, cx - 4, tb + 4, 13, 1)
			else:
				R(img, g.pantsL, cx - 4, tb, 12, 4)
				R(img, g.pantsD, cx - 4, tb + 3, 12, 1)


func _front_arms(img: Image, g: Dictionary, pose: String) -> void:
	var cx: int = g.cx
	var tt: int = g.tt
	var tb: int = g.tb
	var tH: int = g.tH
	var half: int = g.half
	var ht: int = g.ht
	var ey: int = g.ey
	var d: Color = g.topD
	var s: Color = g.skin
	var lx := cx - half - 3
	var rx := cx + half + 2
	# lewa ręka (po lewej stronie obrazka)
	match pose:
		"read":
			R(img, d, lx, tt + 1, 2, 7)
			R(img, d, lx + 1, tb - 7, 4, 2)
			R(img, s, lx + 5, tb - 7, 2, 2)
		"watch":
			R(img, d, lx, tt + 1, 2, 6)
			R(img, d, lx + 1, tt + 6, half + 3, 2)
			R(img, s, cx + 1, tt + 6, 2, 2)
			R(img, LAMPA, cx - 1, tt + 6, 1, 2)
		"stretch":
			R(img, d, lx, ht - 8, 2, tt - ht + 9)
			R(img, s, lx, ht - 10, 2, 2)
		"grip":
			R(img, d, lx, tt + 1, 2, tH)
			R(img, s, lx - 1, tb + 1, 3, 2)
		"cross":
			R(img, d, lx, tt + 1, 2, 6)
			R(img, d, cx - half, tt + 7, half * 2 + 1, 2)
			R(img, s, cx + half, tt + 7, 1, 2)
		_:
			R(img, d, lx, tt + 1, 2, tH - 1)
			R(img, s, lx, tb, 3, 2)
	# prawa ręka
	match pose:
		"wave", "pole":
			var up := 10 if pose == "pole" else 6
			R(img, d, rx, tt + 1, 2, 4)
			R(img, d, rx + 1, tt - up + 2, 2, up + 1)
			R(img, s, rx + 1, tt - up, 2, 2)
		"face":
			R(img, d, rx, tt + 1, 2, 6)
			R(img, d, cx + 3, tt + 4, rx - cx - 2, 2)
			R(img, d, cx + 2, ey + 4, 2, tt - ey)
			R(img, s, cx + 1, ey + 3, 2, 2)
		"glasses":
			R(img, d, rx, tt + 1, 2, 5)
			R(img, d, cx + 4, ey + 3, 2, tt - ey)
			R(img, s, cx + 3, ey, 2, 2)
		"hat":
			R(img, d, rx, tt - 3, 2, 5)
			R(img, d, cx + 4, ht + 1, 2, tt - ht - 3)
			R(img, s, cx + 3, ht - 2, 2, 2)
		"read":
			R(img, d, rx, tt + 1, 2, 7)
			R(img, d, rx - 3, tb - 7, 4, 2)
			R(img, s, rx - 5, tb - 7, 2, 2)
		"stretch":
			R(img, d, rx, ht - 8, 2, tt - ht + 9)
			R(img, s, rx, ht - 10, 2, 2)
		"grip":
			R(img, d, rx, tt + 1, 2, tH)
			R(img, s, rx, tb + 1, 3, 2)
		"cross":
			R(img, d, rx, tt + 1, 2, 6)
			R(img, s, cx - half - 1, tt + 7, 1, 2)
		_:
			R(img, d, rx, tt + 1, 2, tH - 1)
			R(img, s, rx - 1, tb, 3, 2)


func _side_arms(img: Image, g: Dictionary, pose: String) -> void:
	var cx: int = g.cx
	var tt: int = g.tt
	var tb: int = g.tb
	var tH: int = g.tH
	var ht: int = g.ht
	var ey: int = g.ey
	var d: Color = g.topD
	var s: Color = g.skin
	match pose:
		"wave", "pole":
			var up := 6 if pose == "pole" else 3
			R(img, d, cx - 1, tt + 1, 2, 6)
			R(img, d, cx + 1, tt + 3, 2, 3)
			R(img, d, cx + 3, tt - up + 1, 2, up + 2)
			R(img, s, cx + 4, tt - up - 1, 2, 2)
		"face":
			R(img, d, cx - 1, tt + 1, 2, 6)
			R(img, d, cx + 1, tt + 3, 2, 4)
			R(img, d, cx + 2, ey + 5, 2, tt - ey - 2)
			R(img, s, cx + 3, ey + 3, 2, 2)
		"glasses":
			R(img, d, cx - 1, tt + 1, 2, 5)
			R(img, d, cx + 1, ey + 3, 2, tt - ey)
			R(img, s, cx + 2, ey, 2, 2)
		"hat":
			R(img, d, cx, tt - 3, 2, 5)
			R(img, d, cx + 2, ht + 1, 2, tt - ht - 3)
			R(img, s, cx + 3, ht - 2, 2, 2)
		"read":
			R(img, d, cx - 1, tt + 1, 2, 7)
			R(img, d, cx + 1, tt + 7, 6, 2)
			R(img, s, cx + 7, tt + 6, 2, 2)
		"watch":
			R(img, d, cx - 1, tt + 1, 2, 6)
			R(img, d, cx + 1, tt + 6, 5, 2)
			R(img, s, cx + 6, tt + 6, 2, 2)
			R(img, LAMPA, cx + 4, tt + 6, 1, 1)
		"stretch":
			R(img, d, cx - 1, ht - 9, 2, tt - ht + 10)
			R(img, s, cx - 1, ht - 11, 2, 2)
		"grip":
			R(img, d, cx - 1, tt + 1, 2, tH - 1)
			R(img, s, cx - 1, tb, 2, 2)
		"cross":
			R(img, d, cx - 1, tt + 1, 2, 5)
			R(img, d, cx, tt + 6, 5, 2)
			R(img, s, cx + 5, tt + 6, 1, 2)
		"swing":
			R(img, d, cx - 1, tt + 1, 2, 5)
			R(img, d, cx + 1, tt + 5, 2, 6)
			R(img, s, cx + 2, tb - 1, 2, 2)
		"swingB":
			R(img, d, cx - 1, tt + 1, 2, 5)
			R(img, d, cx - 3, tt + 5, 2, 6)
			R(img, s, cx - 4, tb - 1, 2, 2)
		_:
			R(img, d, cx - 1, tt + 1, 2, tH - 5)
			R(img, d, cx, tb - 4, 5, 2)
			R(img, s, cx + 5, tb - 4, 2, 2)


## Twarz en face albo 3/4 w lewo (dir = front | l).
func _head_front(img: Image, L: Dictionary, g: Dictionary, dir: String, eyes: String, mouth: String) -> void:
	var cx: int = g.cx
	var ht: int = g.ht
	var ey: int = g.ey
	var skin: Color = g.skin
	var skinD: Color = g.skinD
	var sh := -1 if dir == "l" else 0
	R(img, skin, cx - 5, ht, 11, 11)
	if dir == "l":
		R(img, skinD, cx + 3, ht + 1, 3, 9)
	else:
		R(img, skinD, cx + 5, ht + 1, 1, 9)
	clear(img, cx - 5, ht, 1, 1)
	clear(img, cx + 5, ht, 1, 1)
	clear(img, cx - 5, ht + 10, 1, 1)
	clear(img, cx + 5, ht + 10, 1, 1)
	var lx := cx - 4 + sh
	var rx := cx + 2 + sh
	match eyes:
		"c":
			R(img, skinD, lx, ey + 1, 3, 1)
			R(img, skinD, rx, ey + 1, 3, 1)
		"d":
			R(img, WHITE_EYE, lx, ey + 1, 2, 1)
			R(img, WHITE_EYE, rx, ey + 1, 2, 1)
			R(img, INK, lx + 1, ey + 1, 1, 1)
			R(img, INK, rx + 1, ey + 1, 1, 1)
		"w":
			R(img, WHITE_EYE, lx, ey - 1, 2, 3)
			R(img, WHITE_EYE, rx, ey - 1, 2, 3)
			R(img, INK, lx + 1, ey, 1, 1)
			R(img, INK, rx + 1, ey, 1, 1)
		_:
			R(img, WHITE_EYE, lx, ey, 1, 2)
			R(img, WHITE_EYE, rx, ey, 1, 2)
			R(img, INK, lx + 1, ey, 1, 2)
			R(img, INK, rx + 1, ey, 1, 2)
	R(img, skinD, cx + sh, ey + 2, 1, 2)
	var lip: Color = LIP_F if g.f else shade(skin, -0.45)
	match mouth:
		"o":
			R(img, MOUTH_IN, cx - 1 + sh, ey + 4, 2, 2)
		"y":
			R(img, MOUTH_IN, cx - 1 + sh, ey + 3, 3, 3)
		_:
			R(img, lip, cx - 1 + sh, ey + 4, 3, 1)
	if g.old:
		R(img, skinD, cx - 3, ht + 3, 7, 1)
		R(img, skinD, cx - 4 + sh, ey + 3, 1, 2)
		R(img, skinD, cx + 4 + sh, ey + 3, 1, 2)
		if eyes != "c":
			R(img, skinD, lx, ey - 1, 2, 1)
			R(img, skinD, rx + 1, ey - 1, 2, 1)
	if g.young:
		R(img, BLUSH, cx - 4 + sh, ey + 2, 1, 1)
		R(img, BLUSH, cx + 4 + sh, ey + 2, 1, 1)
	var hc: Color = g.hc
	var hd: Color = g.hd
	if _li(L, "beard"):
		R(img, hc, cx - 5, ht + 7, 11, 4)
		R(img, hc, cx - 4, ht + 11, 9, 2)
		R(img, hc, cx - 2 + sh, ht + 13, 5, 1)
		if mouth == "n":
			R(img, shade(skin, -0.45), cx - 1 + sh, ey + 4, 3, 1)
		else:
			R(img, MOUTH_IN, cx - 1 + sh, ey + 4, 3, 2)
	var hat := _li(L, "hat", -1)
	var style := _li(L, "hairStyle")
	if hat >= 0 and (style == 3 or style == 4):
		style = 0
	match style:
		1:
			R(img, hc, cx - 5, ht - 1, 11, 1)
			R(img, hc, cx - 6, ht, 13, 2)
			R(img, hc, cx - 6, ht + 2, 8, 2)
			R(img, hc, cx - 6, ht + 4, 2, 2)
			R(img, hc, cx + 5, ht + 2, 2, 3)
			R(img, hd, cx + 2, ht - 1, 1, 3)
		2:
			R(img, hc, cx - 5, ht - 1, 11, 1)
			R(img, hc, cx - 6, ht, 13, 3)
			R(img, hc, cx - 7, ht + 1, 3, 15)
			R(img, hc, cx + 5, ht + 1, 3, 15)
			R(img, hd, cx - 7, ht + 12, 1, 4)
			R(img, hd, cx + 7, ht + 12, 1, 4)
		3:
			R(img, hc, cx - 5, ht - 1, 11, 1)
			R(img, hc, cx - 6, ht, 13, 3)
			R(img, hc, cx - 6, ht + 3, 2, 2)
			R(img, hc, cx + 5, ht + 3, 2, 2)
			R(img, hc, cx - 2, ht - 5, 5, 4)
			R(img, hd, cx - 2, ht - 2, 5, 1)
		4:
			R(img, hd, cx - 5, ht, 11, 2)
			R(img, hc, cx - 1, ht - 5, 3, 7)
			R(img, hc, cx - 2, ht - 3, 5, 3)
		5:
			R(img, hc, cx - 6, ht + 3, 2, 3)
			R(img, hc, cx + 5, ht + 3, 2, 3)
			R(img, g.skinL, cx - 2, ht + 1, 3, 1)
		_:
			R(img, hc, cx - 5, ht - 1, 11, 1)
			R(img, hc, cx - 6, ht, 13, 3)
			R(img, hc, cx - 6, ht + 3, 2, 2)
			R(img, hc, cx + 5, ht + 3, 2, 2)
	_hat_front(img, hat, cx, ht)
	_era_head(img, L, g, "F")
	if _li(L, "glasses"):
		var gc := Color("#e0dae8") if _li(L, "skin") >= 3 else Color("#161517")
		for gx in [cx - 5 + sh, cx + 1 + sh]:
			R(img, gc, gx, ey - 1, 4, 1)
			R(img, gc, gx, ey + 2, 4, 1)
			R(img, gc, gx, ey - 1, 1, 4)
			R(img, gc, gx + 3, ey - 1, 1, 4)
		R(img, gc, cx - 1 + sh, ey, 2, 1)
	_head_marks(img, L, g, "F", sh)


func _hat_front(img: Image, hat: int, cx: int, ht: int) -> void:
	if hat < 0 or hat >= HATS.size():
		return
	var c: Color = HATS[hat][0]
	var d: Color = HATS[hat][1]
	match hat:
		0:
			R(img, c, cx - 6, ht - 3, 13, 5)
			R(img, d, cx - 6, ht + 1, 13, 1)
			R(img, d, cx - 9, ht + 1, 6, 2)
		1:
			R(img, c, cx - 5, ht - 7, 11, 9)
			R(img, d, cx - 5, ht - 1, 11, 2)
			R(img, c, cx - 8, ht + 1, 17, 2)
			R(img, Color("#34343c"), cx - 4, ht - 7, 1, 5)
		2:
			R(img, c, cx - 7, ht - 3, 14, 4)
			R(img, c, cx - 5, ht - 4, 9, 1)
			R(img, d, cx - 7, ht + 1, 14, 1)
			R(img, d, cx - 2, ht - 6, 1, 2)
		_:
			R(img, c, cx - 6, ht - 2, 13, 5)
			R(img, c, cx - 7, ht + 3, 2, 9)
			R(img, c, cx + 6, ht + 3, 2, 9)
			R(img, c, cx - 5, ht + 11, 11, 2)
			var x := cx - 5
			while x <= cx + 5:
				R(img, d, x, ht - 1, 1, 1)
				x += 3


## Tył głowy (patrzy w okno za plecami).
func _head_back(img: Image, L: Dictionary, g: Dictionary) -> void:
	var cx: int = g.cx
	var ht: int = g.ht
	var ey: int = g.ey
	var hc: Color = g.hc
	var hd: Color = g.hd
	R(img, g.skin, cx - 5, ht, 11, 11)
	clear(img, cx - 5, ht, 1, 1)
	clear(img, cx + 5, ht, 1, 1)
	clear(img, cx - 5, ht + 10, 1, 1)
	clear(img, cx + 5, ht + 10, 1, 1)
	R(img, g.skinD, cx - 6, ey, 1, 3)
	R(img, g.skinD, cx + 6, ey, 1, 3)
	var hat := _li(L, "hat", -1)
	var style := _li(L, "hairStyle")
	if hat >= 0 and (style == 3 or style == 4):
		style = 0
	match style:
		2:
			R(img, hc, cx - 6, ht - 1, 13, 4)
			R(img, hc, cx - 7, ht + 1, 15, 15)
			R(img, hd, cx, ht + 2, 1, 13)
		3:
			R(img, hc, cx - 5, ht - 1, 11, 9)
			R(img, hc, cx - 2, ht - 5, 5, 4)
			R(img, hd, cx - 2, ht - 2, 5, 1)
			R(img, hd, cx - 4, ht + 7, 9, 1)
		4:
			R(img, hd, cx - 5, ht, 11, 7)
			R(img, hc, cx - 1, ht - 5, 3, 13)
		5:
			R(img, hc, cx - 6, ht + 3, 13, 4)
			R(img, g.skinL, cx - 2, ht + 1, 4, 1)
		_:
			R(img, hc, cx - 5, ht - 1, 11, 1)
			R(img, hc, cx - 6, ht, 13, 8)
			R(img, hd, cx - 4, ht + 7, 9, 1)
	if _li(L, "beard"):
		R(img, hc, cx - 6, ht + 8, 2, 3)
		R(img, hc, cx + 5, ht + 8, 2, 3)
	if hat >= 0 and hat < HATS.size():
		var c: Color = HATS[hat][0]
		var d: Color = HATS[hat][1]
		match hat:
			0:
				R(img, c, cx - 6, ht - 3, 13, 5)
				R(img, d, cx - 6, ht + 1, 13, 1)
			1:
				R(img, c, cx - 5, ht - 7, 11, 9)
				R(img, d, cx - 5, ht - 1, 11, 2)
				R(img, c, cx - 8, ht + 1, 17, 2)
			2:
				R(img, c, cx - 7, ht - 3, 14, 4)
				R(img, c, cx - 5, ht - 4, 9, 1)
				R(img, d, cx - 7, ht + 1, 14, 1)
				R(img, d, cx - 2, ht - 6, 1, 2)
			_:
				R(img, c, cx - 6, ht - 2, 13, 13)
				R(img, d, cx - 1, ht + 10, 3, 3)
	_era_head(img, L, g, "B")
	if _li(L, "glasses"):
		var gc := Color("#e0dae8") if _li(L, "skin") >= 3 else Color("#161517")
		R(img, gc, cx - 6, ey - 1, 1, 1)
		R(img, gc, cx + 6, ey - 1, 1, 1)
	_head_marks(img, L, g, "B")


## Profil twarzą w prawo.
func _head_profile(img: Image, L: Dictionary, g: Dictionary, eyes: String, mouth: String) -> void:
	var cx: int = g.cx
	var ht: int = g.ht
	var ey: int = g.ey
	var skin: Color = g.skin
	var skinD: Color = g.skinD
	R(img, skin, cx - 4, ht, 10, 11)
	clear(img, cx - 4, ht, 1, 1)
	clear(img, cx + 5, ht, 1, 1)
	clear(img, cx - 4, ht + 10, 1, 1)
	clear(img, cx + 5, ht + 10, 1, 1)
	R(img, skinD, cx - 4, ht + 1, 1, 9)
	R(img, skin, cx + 6, ey + 1, 1, 2)
	R(img, skinD, cx + 6, ey + 2, 1, 1)
	R(img, skinD, cx - 1, ey, 2, 3)
	R(img, shade(skin, -0.38), cx, ey + 1, 1, 1)
	match eyes:
		"c":
			R(img, skinD, cx + 2, ey + 1, 3, 1)
		"d":
			R(img, WHITE_EYE, cx + 3, ey + 1, 2, 1)
			R(img, INK, cx + 4, ey + 1, 1, 1)
		"w":
			R(img, WHITE_EYE, cx + 2, ey - 1, 3, 3)
			R(img, INK, cx + 4, ey, 1, 1)
		_:
			R(img, WHITE_EYE, cx + 3, ey, 1, 2)
			R(img, INK, cx + 4, ey, 1, 2)
	var lip: Color = LIP_F if g.f else shade(skin, -0.45)
	match mouth:
		"o":
			R(img, MOUTH_IN, cx + 4, ey + 4, 2, 2)
		"y":
			R(img, MOUTH_IN, cx + 3, ey + 3, 3, 3)
		_:
			R(img, lip, cx + 4, ey + 4, 2, 1)
	if g.old:
		R(img, skinD, cx + 1, ht + 3, 4, 1)
		R(img, skinD, cx + 3, ey + 3, 1, 2)
		if eyes != "c":
			R(img, skinD, cx + 3, ey - 1, 2, 1)
	if g.young:
		R(img, BLUSH, cx + 3, ey + 2, 1, 1)
	var hc: Color = g.hc
	var hd: Color = g.hd
	if _li(L, "beard"):
		R(img, hc, cx - 1, ht + 7, 7, 4)
		R(img, hc, cx, ht + 11, 5, 2)
		R(img, hc, cx + 2, ht + 13, 3, 1)
		if mouth == "n":
			R(img, shade(skin, -0.45), cx + 4, ey + 4, 2, 1)
		else:
			R(img, MOUTH_IN, cx + 4, ey + 4, 2, 2)
	var hat := _li(L, "hat", -1)
	var style := _li(L, "hairStyle")
	if hat >= 0 and (style == 3 or style == 4):
		style = 0
	match style:
		1:
			R(img, hc, cx - 4, ht - 1, 9, 1)
			R(img, hc, cx - 5, ht, 10, 3)
			R(img, hc, cx - 5, ht + 3, 4, 4)
			R(img, hc, cx + 3, ht + 2, 3, 1)
			R(img, hd, cx, ht - 1, 1, 2)
		2:
			R(img, hc, cx - 4, ht - 1, 9, 1)
			R(img, hc, cx - 5, ht, 10, 3)
			R(img, hc, cx - 6, ht + 1, 5, 15)
			R(img, hd, cx - 6, ht + 12, 1, 4)
		3:
			R(img, hc, cx - 4, ht - 1, 9, 1)
			R(img, hc, cx - 5, ht, 10, 3)
			R(img, hc, cx - 5, ht + 3, 3, 2)
			R(img, hc, cx - 8, ht - 1, 4, 4)
			R(img, hd, cx - 8, ht + 2, 4, 1)
		4:
			R(img, hd, cx - 4, ht, 9, 2)
			R(img, hc, cx - 4, ht - 4, 8, 4)
			R(img, shade(hc, 0.2), cx - 3, ht - 4, 6, 1)
		5:
			R(img, hc, cx - 5, ht + 3, 3, 4)
			R(img, g.skinL, cx, ht + 1, 3, 1)
		_:
			R(img, hc, cx - 4, ht - 1, 9, 1)
			R(img, hc, cx - 5, ht, 10, 3)
			R(img, hc, cx - 5, ht + 3, 4, 3)
	if hat >= 0 and hat < HATS.size():
		var c: Color = HATS[hat][0]
		var d: Color = HATS[hat][1]
		match hat:
			0:
				R(img, c, cx - 5, ht - 3, 10, 5)
				R(img, d, cx - 5, ht + 1, 10, 1)
				R(img, d, cx + 4, ht + 1, 5, 2)
			1:
				R(img, c, cx - 4, ht - 7, 9, 9)
				R(img, d, cx - 4, ht - 1, 9, 2)
				R(img, c, cx - 6, ht + 1, 13, 2)
				R(img, Color("#34343c"), cx - 3, ht - 7, 1, 5)
			2:
				R(img, c, cx - 6, ht - 3, 12, 4)
				R(img, c, cx - 4, ht - 4, 8, 1)
				R(img, d, cx - 6, ht + 1, 11, 1)
				R(img, d, cx, ht - 6, 1, 2)
			_:
				R(img, c, cx - 5, ht - 2, 10, 5)
				R(img, c, cx - 6, ht + 3, 3, 9)
				R(img, c, cx + 1, ht + 10, 4, 2)
				var x := cx - 4
				while x <= cx + 4:
					R(img, d, x, ht - 1, 1, 1)
					x += 3
	_era_head(img, L, g, "P")
	if _li(L, "glasses"):
		var gc := Color("#e0dae8") if _li(L, "skin") >= 3 else Color("#161517")
		R(img, gc, cx + 2, ey - 1, 4, 1)
		R(img, gc, cx + 2, ey + 2, 4, 1)
		R(img, gc, cx + 2, ey - 1, 1, 4)
		R(img, gc, cx + 5, ey - 1, 1, 4)
		R(img, gc, cx - 1, ey, 3, 1)
	_head_marks(img, L, g, "P")


## Rekwizyty (niezależne od wyglądu): paper, paperS, book, bookS, food, z
func prop(id: String) -> Texture2D:
	return _cached("prop_" + id, func():
		var img: Image
		match id:
			"paper":
				img = new_img(15, 11)
				R(img, Color("#e4e0e8"), 0, 0, 15, 11)
				R(img, Color("#c4bfc9"), 7, 0, 1, 11)
				for y in [2, 4, 6, 8]:
					R(img, Color("#88858c"), 1, y, 5, 1)
					R(img, Color("#88858c"), 9, y, 5, 1)
				R(img, Color("#2c2a2d"), 1, 1, 5, 1)
				R(img, Color("#693c87"), 9, 1, 3, 1)
			"paperS":
				img = new_img(4, 12)
				P(img, Color("#e4e0e8"), [0, 1, 4, 0, 4, 11, 0, 12])
				R(img, Color("#88858c"), 1, 3, 2, 1)
				R(img, Color("#88858c"), 1, 6, 2, 1)
			"book":
				img = new_img(7, 5)
				R(img, Color("#693c87"), 0, 0, 7, 5)
				R(img, Color("#eae6ef"), 1, 1, 5, 3)
				R(img, Color("#422656"), 3, 0, 1, 5)
			"screen":  # odpowiedź autorki: pasażerowie oglądają filmy różnych frakcji
				img = new_img(7, 5)
				R(img, Color("#1a181d"), 0, 0, 7, 5)
				R(img, Color("#9fb4dc"), 1, 1, 5, 3)
				R(img, Color("#dfe7f7"), 2, 1, 2, 1)
			"screenS":
				img = new_img(2, 6)
				R(img, Color("#1a181d"), 0, 0, 2, 6)
				R(img, Color("#9fb4dc"), 1, 1, 1, 4)
			"bookS":
				img = new_img(3, 6)
				R(img, Color("#693c87"), 0, 0, 3, 6)
				R(img, Color("#eae6ef"), 1, 0, 2, 6)
			"food":
				img = new_img(4, 4)
				R(img, Color("#9961bf"), 0, 1, 4, 3)
				R(img, Color("#b584d5"), 1, 1, 1, 1)
				R(img, Color("#45404a"), 2, 0, 1, 1)
			"bread":
				img = new_img(5, 3)
				R(img, Color("#946fc4"), 0, 0, 5, 3)
				R(img, Color("#be9de8"), 1, 0, 3, 1)
			"bottle":
				img = new_img(3, 7)
				R(img, Color("#4a4d5a"), 0, 2, 3, 5)
				R(img, Color("#4a4d5a"), 1, 0, 1, 2)
				R(img, Color("#664f7a"), 1, 0, 1, 1)
				R(img, Color("#b2b7c8"), 0, 3, 1, 2)
			"masc":  # maść starszej pani: żółto-fioletowy kwiat na wieczku
				img = new_img(5, 3)
				R(img, Color("#c9c4d0"), 0, 1, 5, 2)
				R(img, Color("#8d8796"), 0, 0, 5, 1)
				R(img, Color("#9a63c9"), 1, 0, 1, 1)
				R(img, Color("#e8c547"), 2, 0, 1, 1)
				R(img, Color("#9a63c9"), 3, 0, 1, 1)
			"bottleLap":
				img = new_img(7, 3)
				R(img, Color("#4a4d5a"), 0, 0, 5, 3)
				R(img, Color("#4a4d5a"), 5, 1, 2, 1)
				R(img, Color("#664f7a"), 6, 1, 1, 1)
				R(img, Color("#b2b7c8"), 1, 0, 2, 1)
			_:
				img = new_img(3, 3)
				R(img, Color("#eae6ef"), 0, 0, 3, 1)
				R(img, Color("#eae6ef"), 1, 1, 1, 1)
				R(img, Color("#eae6ef"), 0, 2, 3, 1)
		return img)


# ---------- portret (40×40) ----------


func _paint_bust(g0: Image, L: Dictionary) -> void:
	var cx := 20
	var f := str(L.get("gender", "m")) == "f"
	var old := _li(L, "age", 1) == 2
	var young := _li(L, "age", 1) == 0
	var skin: Color = SKIN[clampi(_li(L, "skin"), 0, 4)]
	var skinD := shade(skin, -0.2)
	var skinL := shade(skin, 0.2)
	var top: Color = _top_color(L)
	var topD := shade(top, -0.3)
	var topL := shade(top, 0.24)
	var hc := _hair_color(L)
	var hd := shade(hc, -0.3)
	var ink := INK

	R(g0, Color("#303135"), 0, 0, 40, 40)
	E(g0, Color("#45474c"), 20, 19, 18, 18)

	var sh := 12 if f else 15
	R(g0, top, cx - sh, 34, sh * 2, 6)
	R(g0, top, cx - sh + 2, 32, sh * 2 - 4, 2)
	R(g0, topD, cx + sh - 3, 32, 3, 8)

	var ht := 11 if old else (9 if young else 10)
	R(g0, skinD, cx - 4, ht + 17, 8, 7)

	match _li(L, "topStyle"):
		1:
			P(g0, Color("#e2dfe6"), [cx - 5, 31, cx + 5, 31, cx + 1, 40, cx - 1, 40])
			R(g0, Color("#693c87"), cx - 1, 33, 2, 7)
			P(g0, topD, [cx - 9, 31, cx - 5, 31, cx - 1, 40, cx - 6, 40])
			P(g0, topD, [cx + 9, 31, cx + 5, 31, cx + 1, 40, cx + 6, 40])
		2:
			var y := 33
			while y < 40:
				R(g0, topL, cx - sh, y, sh * 2, 1)
				y += 3
		3:
			var scarf: Color = TOP[(_li(L, "top") + 3) % 8]
			R(g0, scarf, cx - 9, 30, 18, 5)
			R(g0, shade(scarf, -0.25), cx - 9, 34, 18, 1)
			R(g0, scarf, cx + 3, 35, 4, 5)
			R(g0, LAMPA, cx - 4, 37, 2, 2)
		_:
			R(g0, skinD, cx - 3, 31, 6, 2)
			R(g0, topD, cx - 6, 32, 12, 1)
	_era_bust(g0, L, "torso", ht, sh)

	R(g0, skin, cx - 9, ht, 18, 19)
	R(g0, skinD, cx + 7, ht + 1, 2, 17)
	R(g0, Color("#45474c"), cx - 9, ht + 18, 2, 1)
	R(g0, Color("#45474c"), cx + 7, ht + 18, 2, 1)
	R(g0, skin, cx - 7, ht + 19, 14, 2)
	R(g0, skinD, cx + 5, ht + 19, 2, 2)

	var ey := ht + 8
	R(g0, WHITE_EYE, cx - 7, ey, 4, 3)
	R(g0, WHITE_EYE, cx + 3, ey, 4, 3)
	R(g0, ink, cx - 5, ey, 2, 3)
	R(g0, ink, cx + 5, ey, 2, 3)
	if young:
		R(g0, WHITE_EYE, cx - 5, ey, 1, 1)
		R(g0, WHITE_EYE, cx + 5, ey, 1, 1)

	var brow := Color("#b5b3b7") if old else hd
	R(g0, brow, cx - 8, ey - 3, 6, 1 if f else 2)
	R(g0, brow, cx + 2, ey - 3, 6, 1 if f else 2)

	R(g0, skinD, cx - 1, ey + 3, 2, 4)
	R(g0, shade(skin, -0.34), cx - 2, ey + 6, 4, 1)

	var lip := LIP_F if f else shade(skin, -0.48)
	R(g0, lip, cx - 3, ey + 9, 7, 2 if f else 1)

	if old:
		R(g0, skinD, cx - 6, ht + 3, 12, 1)
		R(g0, skinD, cx - 5, ht + 5, 10, 1)
		R(g0, skinD, cx - 7, ey + 5, 1, 5)
		R(g0, skinD, cx + 6, ey + 5, 1, 5)
		R(g0, skinD, cx - 8, ey + 3, 3, 1)
		R(g0, skinD, cx + 4, ey + 3, 3, 1)
	if young:
		R(g0, BLUSH, cx - 8, ey + 4, 3, 2)
		R(g0, BLUSH, cx + 5, ey + 4, 3, 2)
		if _li(L, "skin") < 2:
			R(g0, Color("#957cb5"), cx - 6, ey + 4, 1, 1)
			R(g0, Color("#957cb5"), cx + 6, ey + 5, 1, 1)

	if _li(L, "beard"):
		R(g0, hc, cx - 9, ht + 12, 18, 8)
		R(g0, hc, cx - 7, ht + 20, 14, 3)
		R(g0, hc, cx - 4, ht + 23, 8, 2)
		R(g0, hd, cx - 9, ht + 12, 1, 7)
		R(g0, lip, cx - 3, ey + 9, 7, 1)
		R(g0, skin, cx - 4, ey + 7, 9, 1)
	_bust_marks(g0, L, cx, ey, skin, hc, f)

	var hat := _li(L, "hat", -1)
	var style := _li(L, "hairStyle")
	if hat >= 0 and (style == 3 or style == 4):
		style = 0
	match style:
		1:
			R(g0, hc, cx - 10, ht - 2, 20, 5)
			R(g0, hc, cx - 10, ht + 3, 14, 3)
			R(g0, hc, cx - 10, ht + 6, 3, 4)
			R(g0, hc, cx + 7, ht + 3, 3, 7)
			R(g0, hd, cx + 4, ht - 2, 1, 6)
		2:
			R(g0, hc, cx - 11, ht - 2, 22, 6)
			R(g0, hc, cx - 12, ht + 2, 5, 24)
			R(g0, hc, cx + 7, ht + 2, 5, 24)
			R(g0, hd, cx - 12, ht + 18, 2, 8)
			R(g0, hd, cx + 10, ht + 18, 2, 8)
		3:
			R(g0, hc, cx - 10, ht - 2, 20, 6)
			R(g0, hc, cx - 10, ht + 4, 2, 6)
			R(g0, hc, cx + 8, ht + 4, 2, 6)
			E(g0, hc, cx, maxi(4, ht - 5), 5, 4)
			R(g0, hd, cx - 4, ht - 2, 8, 1)
		4:
			R(g0, hd, cx - 9, ht, 18, 3)
			R(g0, hc, cx - 2, maxi(1, ht - 9), 5, 13)
			R(g0, shade(hc, 0.2), cx - 1, maxi(1, ht - 9), 1, 11)
		5:
			R(g0, hc, cx - 10, ht + 6, 3, 6)
			R(g0, hc, cx + 7, ht + 6, 3, 6)
			R(g0, skinL, cx - 4, ht + 2, 6, 2)
		_:
			R(g0, hc, cx - 10, ht - 2, 20, 6)
			R(g0, hc, cx - 10, ht + 4, 3, 5)
			R(g0, hc, cx + 7, ht + 4, 3, 5)

	if hat >= 0 and hat < HATS.size():
		var c: Color = HATS[hat][0]
		var d: Color = HATS[hat][1]
		match hat:
			0:
				R(g0, c, cx - 11, ht - 4, 22, 8)
				R(g0, shade(c, 0.14), cx - 9, ht - 4, 16, 2)
				R(g0, d, cx - 11, ht + 3, 22, 1)
				R(g0, d, cx - 15, ht + 3, 13, 3)
			1:
				var y0 := maxi(0, ht - 10)
				R(g0, c, cx - 8, y0, 16, ht + 2 - y0)
				R(g0, d, cx - 8, ht - 1, 16, 3)
				R(g0, c, cx - 13, ht + 2, 26, 2)
				R(g0, Color("#34343c"), cx - 6, y0, 2, ht - y0 - 2)
			2:
				E(g0, c, cx - 2, ht - 1, 13, 5)
				R(g0, d, cx - 12, ht + 3, 22, 2)
				R(g0, d, cx - 3, maxi(0, ht - 8), 2, 3)
				R(g0, shade(c, 0.2), cx - 9, ht - 3, 8, 1)
			_:
				R(g0, c, cx - 11, ht - 3, 22, 8)
				R(g0, c, cx - 11, ht + 5, 3, 17)
				R(g0, c, cx + 8, ht + 5, 3, 17)
				R(g0, c, cx - 9, ht + 21, 18, 3)
				var x := cx - 9
				while x <= cx + 9:
					R(g0, d, x, ht - 1, 2, 2)
					x += 4
				R(g0, d, cx - 2, ht + 24, 5, 3)
	_era_bust(g0, L, "head", ht, sh)

	if _li(L, "glasses"):
		var gc := Color("#e0dae8") if _li(L, "skin") >= 3 else Color("#161517")
		for lx in [cx - 9, cx + 2]:
			R(g0, gc, lx, ey - 2, 7, 1)
			R(g0, gc, lx, ey + 4, 7, 1)
			R(g0, gc, lx, ey - 2, 1, 7)
			R(g0, gc, lx + 6, ey - 2, 1, 7)
		R(g0, gc, cx - 2, ey, 4, 1)
	_bust_earrings(g0, L, cx, ey)

	var edge := Color("#191a1c")
	R(g0, edge, 0, 0, 40, 1)
	R(g0, edge, 0, 39, 40, 1)
	R(g0, edge, 0, 0, 1, 40)
	R(g0, edge, 39, 0, 1, 40)


func _fade(img: Image) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var l := (c.r * 0.3 + c.g * 0.59 + c.b * 0.11) * 255.0
			img.set_pixel(x, y, Color(minf(255.0, l * 0.72 + 86.0) / 255.0, minf(255.0, l * 0.66 + 72.0) / 255.0, minf(255.0, l * 0.5 + 50.0) / 255.0, c.a))
	R(img, rgba(234, 229, 240, 0.5), 7, 0, 1, 40)
	R(img, rgba(234, 229, 240, 0.35), 0, 28, 40, 1)


## Plecak podróżnika (paski i koc nad ramieniem) i okuta walizka w rogu portretu.
func _bust_props(g0: Image, L: Dictionary) -> void:
	if _li(L, "gear") == 1:
		var strap := Color("#211f23")
		var roll := Color("#cfc8d8")
		var body := Color("#6d6577")
		# karimata i plecak za plecami: tylko tam, gdzie nie ma postaci
		for x in range(1, 39):
			for y in range(19, 30):
				var bg := g0.get_pixel(x, y)
				if bg.a > 0.1 and not (bg.is_equal_approx(Color("#303135")) or bg.is_equal_approx(Color("#45474c"))):
					continue
				if y < 24:
					g0.set_pixel(x, y, strap if y == 19 or y == 23 or x == 1 or x == 38 or x % 9 == 0 else roll)
				else:
					g0.set_pixel(x, y, strap if x == 1 or x == 38 else body)
		# szelki na ramionach
		for y in range(29, 40):
			for dx in 2:
				g0.set_pixel(11 + dx, y, strap)
				g0.set_pixel(27 + dx, y, strap)
	# Prompt 30: bagaż w rogu portretu (walizka, plecak albo czarna walizka z opaską zawodu)
	var bag := _li(L, "bag", 1 if _li(L, "suitcase") == 1 else 0)
	if bag == 0:
		return
	var dark := Color("#211f23")
	var metal := Color("#c9c6d6")
	var body: Color = [Color("#3d3446"), Color("#4b4a53"), Color("#5a4a6e"), Color("#2c2a31"), Color("#6c6677")][_li(L, "bagC") % 5]
	var band := Color(0, 0, 0, 0)
	if bag == 3:
		body = Color("#18171c")
		dark = Color("#050506")
		band = [Color("#3f9a58"), Color("#3e70d6"), Color("#dcb53a"), Color("#c83d3d"), Color("#8e5a2c")][clampi(_li(L, "band"), 0, 4)]
	var y0 := 30 if bag != 2 else 27
	var x1 := 12 if bag != 2 else 10
	for x in range(1, x1 + 1):
		for y in range(y0, 40):
			g0.set_pixel(x, y, dark if x == 1 or x == x1 or y == y0 or y == 39 else body)
	if bag == 3:
		for x in range(2, x1):
			g0.set_pixel(x, 34, band)
			g0.set_pixel(x, 35, band)
		# dziwny kształt: wyższy jeden bok
		for x in range(1, 6):
			for y in range(26, 30):
				g0.set_pixel(x, y, dark if x == 1 or x == 5 or y == 26 else body)
	elif bag == 2:
		for x in range(2, x1):
			g0.set_pixel(x, 31, dark)
		for x in range(4, 8):
			for y in range(33, 37):
				g0.set_pixel(x, y, body.lightened(0.15))
	else:
		for x in range(5, 9):
			g0.set_pixel(x, 28, dark)
			g0.set_pixel(x, 29, dark if x == 5 or x == 8 else Color(0, 0, 0, 0))
		for c in [Vector2i(2, 31), Vector2i(10, 31), Vector2i(2, 37), Vector2i(10, 37)]:
			for dx in 2:
				for dy in 2:
					g0.set_pixel(c.x + dx, c.y + dy, metal)


## bg (odpowiedź autorki): "" zwykłe tło, "black" czarne (gracz słyszał tę osobę najwyżej raz),
## "blur" rozmazane (widział ją i słyszał więcej niż raz).
func portrait(look: Dictionary, size: int = 64, faded: bool = false, bg: String = "") -> Texture2D:
	return _cached("por%d|%d|%s|%s" % [look_hash(look), size, faded, bg], func():
		var base := new_img(40, 40)
		_paint_bust(base, look)
		_bust_props(base, look)
		if bg != "":
			_portrait_bg(base, bg, look_hash(look))
		if faded:
			_fade(base)
		return blit(base, size))


## Odpowiedź autorki: wpis w dzienniku bez zdjęcia ma postać z pytajnikiem; zdjęcie wkleja się później.
const QMARK := [".###.", "#...#", "....#", "...#.", "..#..", "..#..", ".....", "..#.."]

func unknown_portrait(size: int = 64, faded: bool = false) -> Texture2D:
	return _cached("porq%d|%s" % [size, faded], func():
		var img := new_img(40, 40)
		img.fill(Color("#26232f"))
		var sil := Color("#45414f")
		for y in 40:
			for x in 40:
				var head := Vector2(x - 19.5, y - 15.0).length() <= 7.5
				var body := y >= 25 and Vector2((x - 19.5) / 15.0, (y - 40.0) / 14.0).length() <= 1.0
				if head or body:
					img.set_pixel(x, y, sil)
		var q := Color("#d0c9d8")
		for gy in QMARK.size():
			var row: String = QMARK[gy]
			for gx in row.length():
				if row[gx] == "#":
					R(img, q, 15 + gx * 2, 11 + gy * 2, 2, 2)
		if faded:
			_fade(img)
		return blit(img, size))


func _portrait_bg(img: Image, bg: String, seed_n: int) -> void:
	var a := Color("#303135")
	var b := Color("#45474c")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	# rozmazane tło: miękkie plamy wnętrza wagonu (światło lamp, zasłony, okno)
	var blobs := []
	for i in 5:
		blobs.append([Vector2(rng.randf() * 40.0, rng.randf() * 40.0), rng.randf_range(8.0, 16.0),
			[Color("#5a4a74"), Color("#3b3550"), Color("#7a6a94"), Color("#2a2838"), Color("#8c86a0")][i]])
	for y in 40:
		for x in 40:
			var c := img.get_pixel(x, y)
			if not (c.is_equal_approx(a) or c.is_equal_approx(b)):
				continue
			if bg == "black":
				img.set_pixel(x, y, Color("#050506"))
				continue
			var col := Color("#26232f")
			for bl in blobs:
				var d: float = Vector2(x, y).distance_to(bl[0]) / float(bl[1])
				if d < 1.0:
					col = col.lerp(bl[2], (1.0 - d) * (1.0 - d) * 0.85)
			img.set_pixel(x, y, col)


# ---------- przedmioty (16×16) ----------

var ICON_PAL := {
	"k": Color("#211f23"), "w": Color("#eae6ef"), "p": Color("#d0c9d8"), "q": Color("#9f97a8"), "g": Color("#b9b4bf"), "G": Color("#797a7f"), "H": Color("#424347"),
	"y": Color("#c6a3f4"), "Y": Color("#946fc4"), "o": Color("#664f7a"), "r": Color("#9961bf"), "R": Color("#693c87"), "D": Color("#422656"), "f": Color("#e5d9ef"),
	"F": Color("#a77ec2"), "s": Color("#b1b6c7"), "S": Color("#6f7485"), "b": Color("#4a64a0"), "B": Color("#2c406e"), "v": Color("#9a78c0"), "V": Color("#5a4080"),
	"n": Color("#4a4d5a"), "N": Color("#8d92a0"), "W": Color("#ffffff"), "E": Color("#dee6ff"), "e": Color("#98a3c8"),
	"Z": Color("#d9b45a"),   # złoty środek kwiatu (Prompt 6: kwiat żółto-fioletowy)
	"L": Color("#5fae6a"),   # zielony lek w strzykawce (odpowiedź autorki: biały i zielony lek)
}

const ICONS := {
	"kartki": ["................", "...qqqqqqqqqq...", "...qwwwwwwwwq.k.", "..kkkkkkkkkkqqk.", "..kppppppppkqqk.", "..kpkkkkpppkqqk.",
		"..kppppppppkqqk.", "..kpkkkkkkpkqqk.", "..kppppppppkqqk.", "..kpkkkppppkqqk.", "..kppppppppkqk..", "..kpkkkkkppkk...",
		"..kppppppppk....", "..kkkkkkkkkk....", "................", "................"],
	"gwozdzie": ["................", ".ggggg..........", ".HGGGH....ggggg.", "...gG.....HGGGH.", "...gG......gG...", "...gG......gG...",
		"...gG..ggg.gG...", "...gG..GGG.gG...", "...gG...gG.gG...", "...gG...gG.gG...", "...gG...gG.gG...", "...gH...gG.gH...",
		"....k...gH..k...", ".........k......", "................", "................"],
	"sprezyny": ["................", "...ggggggggg....", "...HHG....gGH...", "....GGgggggGG...", "...gggggggHH....", "...HHG....gGH...",
		"....GGgggggGG...", "...gggggggHH....", "...HHG....gGH...", "....GGgggggGG...", "...gggggggHH....", "...HHG....gGH...",
		"....GGggggggg...", "................", "................", "................"],
	"plyty": ["................", ".HHHHHHHHHHHHHH.", ".HggggggggggggH.", ".HgkggggggggkgH.", ".HggggggggggggH.", ".HgGGGGGGGGGGgH.",
		".HggggggggggggH.", ".HgGGGGGGGGGGgH.", ".HggggggggggggH.", ".HgGGGGGGGGGGgH.", ".HggggggggggggH.", ".HgkggggggggkgH.",
		".HggggggggggggH.", ".HHHHHHHHHHHHHH.", "................", "................"],
	"kable": ["................", ".....RRRRRR.....", "...RRrrrrrrRR...", "..RrRR....RRrR..", "..Rr..bbbb..rR..", "..RrRbBBBBbRrR..",
		"...RRrbbbbrRR...", ".....RRRRrrRR...", "..........RrR...", "...........RrR..", "............Rr..", "...........yyyy.",
		"...........Y.Y..", "...........Y.Y..", "................", "................"],
	"ubrania": ["................", "....bb....bb....", "..bbbBbBBbBbbb..", ".bbbbbBBBBbbbbb.", ".bbbbbbbbbbbbbb.", ".BBbbbbbbbbbbBB.",
		"...bbbbbbbbbb...", "...bbbBbbBbbb...", "...bbbbbbbbbb...", "...bbbBbbBbbb...", "...bbbbbbbbbb...", "...bbbBbbBbbb...",
		"...bbbbbbbbbb...", "...BBBBBBBBBB...", "................", "................"],
	"pieniadze": ["................", "................", ".NNNNNNNNNNNNNN.", ".NnnnnnnnnnnnnN.", ".NnNNNNnnNNNNnN.", ".NnNNnnyynnNNnN.",
		".NnNnnyYYynnNnN.", ".NnNnnyYYynnNnN.", ".NnNNnnyynnNNnN.", ".NnNNNNnnNNNNnN.", ".NnnnnnnnnnnnnN.", ".NNNNNNNNNNNNNN.",
		"................", "................", "................", "................"],
	"zloto": ["................", "................", "................", ".....yyyyyy.....", "....yWyyyyyY....", "...yyyyyyyyYY...",
		"..YYYYYYYYYYoo..", "..YyyyyyyyyYoo..", "..YyyyyyyyyYoo..", "..YYYYYYYYYYoo..", "...ooooooooooo..", "................",
		"................", "................", "................", "................"],
	"aparat": ["................", "................", "....kkkk........", "...kGGGGk.......", ".kkkkkkkkkkkkkk.", ".kHHHHHkkHHHHHk.", ".kHHHHkSSkHHyHk.",
		".kHHHkSssSkHHHk.", ".kHHHkSssSkHHHk.", ".kHHHHkSSkHHHHk.", ".kHHHHHkkHHHHHk.", ".kkkkkkkkkkkkkk.", "................",
		"................", "................", "................"],
	"film": ["................", ".kkkkkkkkkkkkkk.", ".kWkWkWkWkWkWkk.", ".kkkkkkkkkkkkkk.", ".kHHHkHHHHkHHHk.", ".kHsHkHeeHkHsHk.",
		".kHHHkHeeHkHHHk.", ".kHsHkHHHHkHsHk.", ".kHHHkHHHHkHHHk.", ".kkkkkkkkkkkkkk.", ".kWkWkWkWkWkWkk.", ".kkkkkkkkkkkkkk.",
		"................", "................", "................", "................"],
	"mieso": ["................", "....RRRRRRR.....", "..RRrrrrfrrRR...", ".RrrffrrrrrrrR..", ".RrrfrrrrWWrrR..", ".RrrrrrrWqqWrR..",
		".RrrrfrrrWWrrR..", ".RrrffrrrrrrrR..", "..RrrrrrrrrrR...", "...RRrrrrrRR....", ".....RRRRRR.....", "................",
		"................", "................", "................", "................"],
	"osobliwosci": [".......Vv.......", "......VvvV......", ".....VvvvvV.....", "....VvvWWvvV....", "...VvWWkkWWvV...", "..VvWWkEEkWWvV..",
		"..VvWWkEEkWWvV..", "...VvWWkkWWvV...", "....VvvWWvvV....", ".....VvvvvV.....", "......VvvV......", ".......Vv.......",
		"...v........v...", "................", ".....v...v......", "................"],
	"proteza": ["................", "..........HHHH..", ".........HggggH.", "........HgkkkgH.", ".......HgkggkgH.", "......HgggkkgH..",
		".....HgggHHHH...", "....YYYgHH......", "...YyyYH........", "..HgYYH.........", ".HgggH..........", ".HgkgH..........",
		"..HgH...........", ".g.g.g..........", ".g.g.g..........", "................"],
	"organ": ["................", "....HHHHHHHH....", "....GGGGGGGG....", "...S........S...", "..SssssssssssS..", "..SsssFFFFsssS..",
		"..SssFffffFFsS..", "..SssFfffffFsS..", "..SsssFffffFsS..", "..SssssFfffFsS..", "..SsssssFFFssS..", "..SsssssFsssS...",
		"...SSSSSSSSSS...", "................", "................", "................"],
	"czesci": ["................", "......gGgG......", "...g..gggg..g...", "..gggggggggggg..", "...gggGGGGggg...", "...ggGkkkkGgg...",
		".gggGk....kGggg.", ".gggGk....kGggg.", ".gggGk....kGggg.", "...ggGkkkkGgg...", "...gggGGGGggg...", "..gggggggggggg..",
		"...g..gggg..g...", "......gGgG......", "................", "................"],
	"echa": ["................", ".....eeeeee.....", "...ee......ee...", "..e...EEEE...e..", ".e..EE....EE..e.", ".e.E...WW...E.e.",
		"e..E..WWWW..E..e", "e..E..WWWW..E..e", ".e.E...WW...E.e.", ".e..EE....EE..e.", "..e...EEEE...e..", "...ee......ee...",
		".....eeeeee.....", "................", "................", "................"],
	"nieznane": ["................", ".....kkkkkk.....", "....kyyyyyyk....", "...kyykkkkyyk...", "...kykk..kkyk...", ".........kyyk...",
		"........kyyk....", ".......kyyk.....", ".......kyk......", ".......kyk......", ".......kkk......", "................",
		".......kyk......", ".......kkk......", "................", "................"],
}


## Prompt 18: nowe przedmioty bez własnego rysunku biorą najbliższą istniejącą ikonę.
const ICON_ALIAS := {
	"nic": "sznur", "tkanina": "ubrania", "klej": "fiolka", "miazga": "kartki", "tusz": "fiolka", "alkohol": "butelka",
	"stal": "plyty", "smar": "fiolka", "sadza": "osobliwosci", "olej": "butelka", "woda": "butelka", "woda_morska": "butelka", "sloik": "fiolka",
	"okladka": "ksiazka", "prasa": "plyty", "sol": "kanapka", "pieprz": "kanapka", "ryz": "kanapka", "kawa": "kanapka", "makaron": "kanapka",
	"warzywa": "lisc", "owoce": "lisc", "zupa": "herbata", "suszone": "lisc", "bandaz": "oklad", "igla": "gwozdzie", "odkazacz": "fiolka", "druk": "ksiazka",
	"wyciag": "krople", "tabl_glowa": "tabl_usp", "tabl_cykl": "tabl_gor", "masc_czarna": "masc_kwiat",
	"czytnik": "czesci", "modul": "kable", "glowica": "czesci", "podajnik": "sprezyny", "noz": "plyty", "zasilacz": "kable", "obudowa": "plyty",
	"rdzen": "osobliwosci", "kondensator": "czesci", "rezonator": "osobliwosci", "soczewki": "szklo", "cewki": "kable", "stabilizator": "czesci",
	"przewody_wn": "kable", "oslona": "plyty", "detonator": "czesci",
	"rama": "plyty", "silowniki": "sprezyny", "przewody": "kable", "bateria": "czesci", "sruby": "gwozdzie", "zlacze": "czesci",
	"kola": "czesci", "lozyska": "czesci", "tloki": "czesci", "uszczelki": "czesci", "chlodziwo": "butelka",
}


func icon_base(id: String) -> Image:
	var img := new_img(16, 16)
	var k: String = ICON_ALIAS.get(id, id)
	G(img, ICONS_X[k] if ICONS_X.has(k) else ICONS.get(k, ICONS["nieznane"]), ICON_PAL)
	return img


func icon_tex16(id: String) -> Texture2D:
	return _cached("ic16_" + id, func(): return icon_base(id))


func item_icon(id: String, size: int = 32) -> Texture2D:
	return _cached("ic%s|%d" % [id, size], func(): return blit(icon_base(id), size))


# ---------- pupile (26×20) ----------

var CAT_PAL := {"C": Color("#7d808c"), "D": Color("#5a5d69"), "W": Color("#d5d0dc"), "y": Color("#bc95f0"), "Y": Color("#19171a"), "p": Color("#cdc0d9"), "k": Color("#191a20")}
var DOG_PAL := {"B": Color("#5d525c"), "D": Color("#3a3139"), "L": Color("#d8d1da"), "k": Color("#0b0a0d"), "Y": Color("#ece4ff"), "t": Color("#c2677f"), "n": Color("#0b0a0d")}
var RAB_PAL := {"W": Color("#d5d0dd"), "D": Color("#a7a5aa"), "p": Color("#cdc0d9"), "k": Color("#212022"), "Y": Color("#854caa")}

const CAT0 := [".....k.....k..............", "....kCk...kCk.............", "....kCCkkkCCk.............", "....kCCCCCCCk.............",
	"...kCCCCCCCCCk............", "...kCyYCCCyYCk............", "...kCCCCpCCCCk............", "...kCCCkkkCCCk............",
	"....kCCCCCCCk.............", ".....kkCCCkk..............", ".....kCCCCCkkkk...........", "....kCCCCCCCCCCkk.........",
	"....kCWCCCCCCCCCCk........", "....kCWCCCCDDCCCCCk.......", "....kCWCCCCDDCCCCCk...kk..", "....kCWCCCCDCCCCCCk..kCCk.",
	"....kCCCCCCDCCCCCCk.kCCk..", "....kCkkCCkDCCkkCCkkCCk...", "....kWk.kWk.kWk.kCCCCk....", ".....k...k...k...kkkk....."]
const DOG0 := ["..........................", ".....kkkkkkkk.............", "....kBBBBBBBBk............", "...kBBBBBBBBBBk...........",
	"..kDDBBBBBBBBDDk..........", "..kDDBYBBBBYBDDk..........", "..kDDBBBBBBBBDDk..........", "..kDDBLLLLLLBDDk..........",
	"...kkLLLnnLLLkk...........", ".....kLLttLLk.............", ".....kkLttLkk.............", "....kBBkkkkBBkkkk.........",
	"...kBBBBBBBBBBBBBkk.......", "...kBLLBBBBBDBBBBBBk......", "...kBLLBBBBBDBBBBBBk...kk.", "...kBLLBBBBBDBBBBBBk..kBk.",
	"...kBBBBBBBBDBBBBBBk.kBk..", "...kBkkBBkBBDBkkBBBkkBk...", "...kBk.kBk.kBk.kBBBBBk....", "...kkk.kkk.kkk..kkkkk....."]
const RAB0 := [".....kk....kk.............", "....kWWk..kWWk............", "....kWpk..kWpk............", "....kWpk..kWpk............",
	"....kWpk..kWpk............", "....kWpk..kWpk............", "....kWWkkkkWWk............", "...kWWWWWWWWWWk...........",
	"..kWWWWWWWWWWWWk..........", "..kWYWWWWWWYWWWk..........", "..kWWWWWppWWWWWk..........", "..kWWWWDkkDWWWWk..........",
	"...kWWWWWWWWWWk...........", "....kkWWWWWWkkkkk.........", "...kWWWWWWWWWWWWWkk.......", "...kWWWWWWWWDWWWWWWk.kkk..",
	"...kWWWWWWWWDWWWWWWkkWWWk.", "...kWWWWWWWWDWWWWWWkWWWWk.", "...kWkkWWkWWDWkkWWWkkWWk..", "...kkk.kkk.kkk.kkkkk.kk..."]


## Śpiące, zwinięte pupile (26×20, wyrównane do dołu). Oczy zamknięte, ogon owinięty z przodu.
const DOG_SLEEP := [
	"...kkkk...................",
	"..kDDBBk.......kkkkkk.....",
	".kDDBBBBk....kkBBBBBBkk...",
	".kDBBBBBBk.kkBBBBBBBBBBk..",
	"kDDBkkBBBBkBBBBBDBBBBBBBk.",
	"kDBBBBBBBBBBBBBBDBBBBBBBk.",
	"kLLBBBBBBBBBBBBBDBBBBBBBBk",
	"knLLLLBBBBBBBBBBDBBBBBkkBk",
	".kLLLLLkLLLBBBBBBBBBBkBBBk",
	"..kkkkkkkkkkkkkkkkkkkkkkk.",
]
const CAT_SLEEP := [
	"...k...k..................",
	"..kCk.kCk.................",
	"..kCCkCCk....kkkkkk.......",
	".kCCCCCCCk.kkCCCCCCkk.....",
	".kCkkCCkkCkCCCDCCCCCCk....",
	".kCCCpCCCCCCCCDCCCCCCCk...",
	"..kCCCCCCCCCCCDCCCCCCCCk..",
	"..kWWCCCCCCCCCDCCCCCCCCk..",
	"..kWkkkkkkkkkkkkkCCCCCCk..",
	"...kDDDDDDDDDDDDDkCCCCk...",
	"....kkkkkkkkkkkkkkkkkk....",
]
const RAB_SLEEP := [
	"......kkkkkkk.............",
	".....kWDDDDDWk............",
	"....kWkkkkkkkWkkk.........",
	"...kWWWWWWWWWWkWWkkkkk....",
	"..kWWWWWWWWWWWWkWWWWWWk...",
	".kWkkWWWWWWWWWWWWDWWWWWk..",
	".kWWWWWWWWWWWWWWWDWWWWWWk.",
	".kYWWWWWWWWWWWWWWDWWWWWWk.",
	"..kWWWkkWWWWWWWWDWWWWWkWk.",
	"...kkkkkkkkkkkkkkkkkkkkkk.",
]


## Leżący pupil z podniesioną głową, patrzy w lewo (rest_l). Ciało jak w śnie, głowa wyżej, oczy otwarte.
## rest_r powstaje z zamiany źrenicy (patrzy w prawo, w stronę ogona), bez odbijania ciała.
const DOG_REST := [
	"..kkkk....................",
	".kDDBBk...................",
	"kDDBBBBk..................",
	"kDBBBBBBk.................",
	"kDBkYBBBBk................",
	"kLLBBBBBBk.....kkkkkk.....",
	"knLLLBBBBBk..kkBBBBBBkk...",
	".kLLLLBBBBkkkBBBBBBBBBBk..",
	"..kkkkBBBBBBBBBBDBBBBBBBk.",
	"....kBBBBBBBBBBBDBBBBBBBk.",
	"....kBBBBBBBBBBBDBBBBBBBBk",
	"....kBBBBBBBBBBBDBBBBBkkBk",
	"....kLLkLLLBBBBBBBBBBkBBBk",
	"....kkkkkkkkkkkkkkkkkkkkk.",
]
const CAT_REST := [
	"..k...k...................",
	".kCk.kCk..................",
	".kCCkCCk..................",
	"kCCCCCCCk.................",
	"kCYyCCYyCk................",
	"kCCCpCCCCk................",
	".kCCCCCCk....kkkkkk.......",
	"..kCCCCCkk.kkCCCCCCkk.....",
	"..kCCCCCCCkCCCDCCCCCCk....",
	"..kCCCCCCCCCCCDCCCCCCCk...",
	"..kWWCCCCCCCCCDCCCCCCCCk..",
	"..kWkkkkkkkkkkkkkCCCCCCk..",
	"...kDDDDDDDDDDDDDkCCCCk...",
	"....kkkkkkkkkkkkkkkkkk....",
]
const RAB_REST := [
	"...kk..kk.................",
	"..kWpk.kWpk...............",
	"..kWpk.kWpk...............",
	"..kWpk.kWpk...............",
	"..kWWkkkWWk...............",
	".kWWWWWWWWWk..............",
	"kWWkYWWWWWWWk.............",
	"kWWWWWppWWWWk....kkkkk....",
	".kWWWWWWWWWWkkkkkWWWWWk...",
	"..kWWWWWWWWWWWWWWDWWWWWk..",
	".kWWWWWWWWWWWWWWWDWWWWWWk.",
	".kWWWWWWWWWWWWWWWDWWWWWWk.",
	"..kWWWkkWWWWWWWWDWWWWWkWk.",
	"...kkkkkkkkkkkkkkkkkkkkkk.",
]


func _pet_rest_rows(kind: String, right: bool) -> Array:
	var rows: Array = ({"cat": CAT_REST, "dog": DOG_REST, "rabbit": RAB_REST}[kind] as Array).duplicate()
	if right:
		for i in rows.size():
			var r: String = rows[i]
			match kind:
				"dog", "rabbit":
					r = r.replace("kY", "Yk")
				"cat":
					r = r.replace("Yy", "yY")
			rows[i] = r
	return rows


func _pet_rows(kind: String, frame: int) -> Array:
	var rows: Array
	match kind:
		"dog":
			rows = DOG0.duplicate()
			if frame == 1:
				rows[9] = ".....kLLLLLLk............."
				rows[10] = ".....kkLLLLkk............."
				rows[13] = "...kBLLBBBBBDBBBBBBk..kk.."
				rows[14] = "...kBLLBBBBBDBBBBBBk.kBBk."
				rows[15] = "...kBLLBBBBBDBBBBBBkkBBk.."
				rows[16] = "...kBBBBBBBBDBBBBBBkBBk..."
				rows[17] = "...kBkkBBkBBDBkkBBBBk....."
				rows[18] = "...kBk.kBk.kBk.kkkkk......"
		"rabbit":
			rows = RAB0.duplicate()
			if frame == 1:
				rows[0] = "...........kk............."
				rows[1] = ".kkkk.....kWWk............"
				rows[2] = "kWppWkk...kWpk............"
				rows[3] = ".kkWpWWk..kWpk............"
				rows[4] = "....kkWk..kWpk............"
				rows[5] = "....kWWk..kWpk............"
		_:
			rows = CAT0.duplicate()
			if frame == 1:
				rows[12] = "....kCWCCCCCCCCCCk....kk.."
				rows[13] = "....kCWCCCCDDCCCCCk..kCCk."
				rows[14] = "....kCWCCCCDDCCCCCk..kCk.."
				rows[15] = "....kCWCCCCDCCCCCCk.kCCk.."
				rows[16] = "....kCCCCCCDCCCCCCkkkCk..."
				rows[17] = "....kCkkCCkDCCkkCCCCCk...."
				rows[18] = "....kWk.kWk.kWk.kkkkk....."
				rows[5] = "...kCkkCCCkkCk............"
	return rows


func _pet_pal(kind: String) -> Dictionary:
	match kind:
		"dog":
			return DOG_PAL
		"rabbit":
			return RAB_PAL
	return CAT_PAL


## Obraz pupila. pose: walk0 | walk1 | sit | sleep | rest_l | rest_r. Grafika bazowa patrzy w lewo.
## rest_l / rest_r: leży z podniesioną głową i rozgląda się (pokój, gdy gracz nic nie klika).
func pet_image(kind: String, pose: String) -> Image:
	var k := kind if kind in ["cat", "dog", "rabbit"] else "cat"
	var img := new_img(26, 20)
	if pose == "rest_l" or pose == "rest_r":
		var rr := _pet_rest_rows(k, pose == "rest_r")
		var pad: Array = []
		for i in 20 - rr.size():
			pad.append("")
		pad.append_array(rr)
		G(img, pad, _pet_pal(k))
		return img
	var rows := _pet_rows(k, 1 if pose == "walk1" else 0)
	if pose == "sleep":
		# zwinięty w kłębek, oczy zamknięte (wiersze wyrównane do dołu obrazka)
		var sl: Array = {"cat": CAT_SLEEP, "dog": DOG_SLEEP, "rabbit": RAB_SLEEP}[k]
		var out: Array = []
		for i in 20 - sl.size():
			out.append("")
		out.append_array(sl)
		G(img, out, _pet_pal(k))
		return img
	if pose == "sit":
		var out2: Array = [""]
		for i in 18:
			out2.append(rows[i])
		G(img, out2, _pet_pal(k))
		return img
	G(img, rows, _pet_pal(k))
	return img


## Złożona kartka poprzedniego konduktora do znalezienia (10×8). frame 0: leży płasko, 1: uniesiony róg,
## 2: na krawędzi (lot za oknem). Biel i szarość z liliowym brzegiem, żeby dało się ją wypatrzyć.
func note_paper(frame: int = 0) -> Texture2D:
	return _cached("notepaper%d" % frame, func():
		var img := new_img(10, 8)
		var ink := Color("#121016")
		var paper := Color("#e6e1ee")
		var shade_c := Color("#b6afc4")
		var edge := Color("#b79cf0")
		match frame:
			1:
				P(img, ink, [0, 7, 0, 3, 9, 1, 9, 6])
				P(img, paper, [1, 6, 1, 3, 8, 2, 8, 5])
				R(img, shade_c, 4, 3, 1, 3)
				R(img, edge, 1, 6, 7, 1)
				R(img, Color("#8b8499"), 2, 4, 2, 1)
				R(img, Color("#8b8499"), 5, 3, 2, 1)
			2:
				R(img, ink, 3, 0, 4, 8)
				R(img, paper, 4, 1, 2, 6)
				R(img, edge, 4, 6, 2, 1)
			_:
				R(img, ink, 0, 1, 10, 7)
				R(img, paper, 1, 2, 8, 5)
				R(img, shade_c, 5, 2, 1, 5)
				R(img, Color("#8b8499"), 2, 3, 2, 1)
				R(img, Color("#8b8499"), 2, 5, 3, 1)
				R(img, Color("#8b8499"), 6, 4, 2, 1)
				R(img, edge, 1, 6, 8, 1)
				# zagięty róg
				R(img, Color("#f6f3fa"), 8, 2, 1, 1)
		return img)


## Leczniczy kwiat z peronu (Prompt 6): 11×14, fioletowe płatki, złoty środek, łodyga z dwoma liśćmi.
## frame 1 = lekko pochylony na wietrze.
func flower(frame: int = 0) -> Texture2D:
	return _cached("flower%d" % frame, func():
		var img := new_img(11, 14)
		var ink := Color("#121016")
		var stem := Color("#8d92a0")
		var leaf := Color("#b3bfd6")
		var leaf_d := Color("#7c8396")
		var pet := Color("#8a5fd0")
		var pet_l := Color("#b58cf0")
		var gold := Color("#d9b45a")
		var dx := 1 if frame == 1 else 0
		# łodyga i liście
		R(img, stem, 5, 6, 1, 8)
		R(img, leaf_d, 2, 9, 3, 1)
		R(img, leaf, 3, 8, 2, 1)
		R(img, leaf_d, 6, 11, 3, 1)
		R(img, leaf, 6, 10, 2, 1)
		# kwiat
		var cx := 5 + dx
		R(img, ink, cx - 3, 1, 7, 5)
		R(img, ink, cx - 2, 0, 5, 7)
		R(img, pet, cx - 2, 1, 5, 5)
		R(img, pet, cx - 3, 2, 7, 3)
		R(img, pet_l, cx - 2, 1, 1, 1)
		R(img, pet_l, cx + 2, 1, 1, 1)
		R(img, pet_l, cx - 3, 4, 1, 1)
		R(img, pet_l, cx + 3, 4, 1, 1)
		R(img, gold, cx - 1, 2, 3, 3)
		R(img, Color("#a8862f"), cx, 3, 1, 1)
		return img)


func pet_tex(kind: String, pose: String, flip := false) -> Texture2D:
	return _cached("pt%s|%s|%s" % [kind, pose, flip], func():
		var im := pet_image(kind, pose)
		return flipped(im) if flip else im)


func pet(kind: String, size: int = 96, frame: int = 0) -> Texture2D:
	return _cached("pet%s|%d|%d" % [kind, size, frame], func(): return blit(pet_image(kind, "walk1" if frame % 2 == 1 else "walk0"), size))


# ---------- zwierzęta w wagonie ----------

var VERMIN_PAL := {
	"k": Color("#0d0d0e"), "G": Color("#67636b"), "D": Color("#3d3b3f"), "p": Color("#cdc0d9"), "y": Color("#bc95f0"), "V": Color("#4a3a5a"), "r": Color("#9e56cd"), "R": Color("#78449b"), "o": Color("#a17ed0"),
	"B": Color("#2b3144"), "S": Color("#464e6a"), "A": Color("#ac85e0"), "W": Color("#e2dfe6"), "b": Color("#45404a"), "d": Color("#29262c"), "g": Color("#67616e"),
}

const VERMIN := {
	"szczur": [
		["............kk....", "......kkkkkkGGk...", "....kkGGGGGGGGGk..", "kk.kGGGGGGGGGGyGk.", ".kkGGGGGGGGGGGGGpk", "..kGGGDGGGGDGGGkk.", "..kkDkkkkkkkDkk...", "...k.k.....k.k...."],
		["............kk....", "......kkkkkkGGk...", "....kkGGGGGGGGGk..", ".k.kGGGGGGGGGGyGk.", "kkkGGGGGGGGGGGGGpk", "..kGGGDGGGGDGGGkk.", "..kkDkkkkkkkDkk...", "....k.k...k.k....."],
	],
	"gacek": [
		["kk............kk", "kDkk...kk...kkDk", "kDDDkkkVVkkkDDDk", ".kDDDDVVVVDDDDk.", "..kkkDVrrVDkkk..", ".....kVVVVk.....", "......kkkk......", "................"],
		["................", "......kkkk......", "......kVVk......", "...kkkVVVVkkk...", ".kkDDDVrrVDDDkk.", "kDDDDkVVVVkDDDDk", "kDkk..kkkk..kkDk", "kk............kk"],
	],
	"wij": [
		[".kk.kk.kk.kk.kk.kk.kk.", "kRRkooRkRRkooRkRRkoork", "kRRkooRkRRkooRkRRkoork", ".k..k..k..k..k..k..kk.", "k..k..k..k..k..k..k..."],
		[".kk.kk.kk.kk.kk.kk.kk.", "kooRkRRkooRkRRkooRkrrk", "kooRkRRkooRkRRkooRkrrk", ".k..k..k..k..k..k..kk.", "..k..k..k..k..k..k..k."],
	],
	"kruk": [
		["........kkkk......", ".......kBBBBk.....", "......kBBWBBkAA...", "......kBBBBBkAAA..", ".....kBBSBBkk.....", "....kBBSSBBk......", "..kkBBSSBBBk......", "kkBBBBBBBBk.......",
			"..kkkBBBBk........", ".....kkkk.........", "......k.k.........", "......k.k.........", ".....kk.kk........"],
		["..................", "........kkkk......", ".......kBBBBk.....", "......kBBWBBkAA...", "......kBBBBBkAAA..", ".....kBBSBBkk.....", "...kkBBSSBBk......", "kkkBBBSSBBBk......",
			"..kkBBBBBBk.......", ".....kkkk.........", ".......k.k........", ".......k.k........", "......kk.kk......."],
	],
	"dzik": [
		[".........ggg.gg.ggg.gg............", ".......gdddddddddddddddgg.........", ".....gddbbbbbbbbbbbbbbbddg..dd....",
			"....ddbbbbbbbbbbbbbbbbbbbdddbbd...", "...dbbbbbbbbbbbbbbbbbbbbbbbbbbbd..", "..dbbbbbbbbbbbbbbbbbbbbbbbbrbbbd..",
			".dbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbd.", ".dbbbbbbbbbbbbbbbbbbbbbbbbbbbgggd.", "ddbbbbbbbbbbbbbbbbbbbbbbbbbbgggkgd",
			"d.dbbbbbbbbbbbbbbbbbbbbbbbbWbggggd", "..ddbbbbbbbbbbbbbbbbbbbbbbdWWdddd.", "..dddbbbbbbbbbbbbbbbbbbdd.d.WW....",
			"...ddddbbbbbbbbbbbbbdddddd........", "...dddkkddddddddddkkkddd..........", "...kbbk.kbbk...kbbk.kbbk..........",
			"...kbk...kbk...kbk...kbk..........", "...kk....kk....kk....kk..........."],
		[".........ggg.gg.ggg.gg............", ".......gdddddddddddddddgg.........", ".....gddbbbbbbbbbbbbbbbddg..dd....",
			"....ddbbbbbbbbbbbbbbbbbbbdddbbd...", "...dbbbbbbbbbbbbbbbbbbbbbbbbbbbd..", "..dbbbbbbbbbbbbbbbbbbbbbbbbrbbbd..",
			".dbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbd.", ".dbbbbbbbbbbbbbbbbbbbbbbbbbbbgggd.", "ddbbbbbbbbbbbbbbbbbbbbbbbbbbgggkgd",
			"d.dbbbbbbbbbbbbbbbbbbbbbbbbWbggggd", "..ddbbbbbbbbbbbbbbbbbbbbbbdWWdddd.", "..dddbbbbbbbbbbbbbbbbbbdd.d.WW....",
			"...ddddbbbbbbbbbbbbbdddddd........", "...dddkkddddddddddkkkddd..........", ".....kbbk.kbbk.kbbk.kbbk..........",
			".....kbk...kbk.kbk...kbk..........", ".....kk....kk...kk....kk.........."],
	],
}


func vermin_tex(kind: String, frame: int, flip: bool, white: bool) -> Texture2D:
	var k := kind if VERMIN.has(kind) else "szczur"
	var f := frame % 2
	return _cached("vm%s|%d|%s|%s" % [k, f, flip, white], func():
		var rows: Array = VERMIN[k][f]
		var img := new_img(String(rows[0]).length(), rows.size())
		G(img, rows, VERMIN_PAL)
		if flip:
			img.flip_x()
		if white:
			img = tinted(img, Color("#faf5ff"))
		return img)


# ---------- demon ----------

const PIPS := {
	1: [[1, 1]], 2: [[0, 0], [2, 2]], 3: [[0, 0], [1, 1], [2, 2]], 4: [[0, 0], [2, 0], [0, 2], [2, 2]],
	5: [[0, 0], [2, 0], [1, 1], [0, 2], [2, 2]], 6: [[0, 0], [2, 0], [0, 1], [2, 1], [0, 2], [2, 2]],
}
## Prompt 9: demon losu to czarna postać jak cień, bez rogów, z czarnymi oczami, w ciemnofioletowym
## garniturze; czasem w stroju do golfa albo w hawajskiej koszuli, krótkich spodenkach i klapkach.
var DM := {
	"shadow": Color("#141118"), "face": Color("#1c1822"), "rim": Color("#3a2c4d"), "eye": Color("#000000"), "glint": Color("#7f5cc4"),
	"coat": Color("#3b1f55"), "coatD": Color("#26133a"), "coatL": Color("#4f2b70"), "shirt": Color("#cdc6d8"), "ink": Color("#050407"),
	"lilia": Color("#c3aef0"), "argyle": Color("#8a8496"), "argyleD": Color("#5f5a6a"), "polo": Color("#dcd7e4"), "capG": Color("#6e6879"),
	"hawaii": Color("#5d2f8c"), "flower": Color("#efe9f7"), "flower2": Color("#b99ae8"), "shorts": Color("#7c7887"), "flip": Color("#c3aef0"),
	"club": Color("#c4cad8"),
}
const EYES := {"calm": 0, "grin": 1, "angry": 2, "away": 3}
const DEMON_W := 76
const DEMON_H := 178


func _die(img: Image, x, y, s: int, n: int, face: Color, pip: Color) -> void:
	R(img, face, x, y, s, s)
	R(img, shade(face, 0.16), x, y, s, 1)
	var unit := maxi(1, int(floor((s - 2) / 5.0)))
	var inner := s - unit * 3
	var step := int(floor((inner - 2) / 2.0)) + unit
	var ox := int(x) + int(floor((s - (unit + step * 2)) / 2.0))
	var oy := int(y) + int(floor((s - (unit + step * 2)) / 2.0))
	for p in PIPS[n]:
		R(img, pip, ox + p[0] * step, oy + p[1] * step, unit, unit)


## Smużki cienia nad głową (półprzezroczyste, bez obrzydliwości).
func _wisps(img: Image, cx: int, top: int) -> void:
	var w := Color(0.08, 0.06, 0.1, 0.55)
	R(img, w, cx - 9, top - 3, 2, 3)
	R(img, w, cx - 1, top - 5, 2, 4)
	R(img, w, cx + 7, top - 3, 2, 3)
	R(img, Color(0.08, 0.06, 0.1, 0.3), cx - 4, top - 8, 1, 3)
	R(img, Color(0.08, 0.06, 0.1, 0.3), cx + 4, top - 7, 1, 2)


## Twarz-cień: czarne oczy z drobnym fioletowym błyskiem; mina zmienia kształt oczu i ust (bez zębów).
func _shadow_face(img: Image, cx: int, ey: int, k: int, mood: String) -> void:
	var c := DM
	var dx := 6 * k
	for side in [-1, 1]:
		var ex: int = cx + side * dx
		if mood == "grin":
			P(img, c.eye, [ex - 4 * k, ey + 1 * k, ex - 2 * k, ey - 2 * k, ex + 2 * k, ey - 2 * k, ex + 4 * k, ey + 1 * k, ex + 2 * k, ey - 1 * k, ex - 2 * k, ey - 1 * k])
		elif mood == "angry":
			var inner: int = -side
			P(img, c.eye, [ex - 4 * k, ey - 2 * k + (2 * k if inner < 0 else 0), ex + 4 * k, ey - 2 * k + (2 * k if inner > 0 else 0), ex + 3 * k, ey + 2 * k, ex - 3 * k, ey + 2 * k])
		elif mood == "away":
			# odpowiedź autorki: od połowy 9. części demon jest nieobecny: oczy przymknięte, w dół i w bok, bez błysku
			R(img, c.eye, ex - 4 * k, ey + 2 * k, 6 * k, maxi(1, k / 2 + 1))
			continue
		else:
			P(img, c.eye, [ex - 4 * k, ey, ex - 1 * k, ey - 2 * k, ex + 3 * k, ey - 1 * k, ex + 4 * k, ey + 1 * k, ex, ey + 2 * k, ex - 3 * k, ey + 2 * k])
		R(img, c.glint, ex + (1 * k if side < 0 else -2 * k), ey - 1 * k, maxi(1, k / 2 + 1), maxi(1, k / 2 + 1))
	var my := ey + 9 * k
	if mood == "away":
		R(img, c.eye, cx - 2 * k, my + 1 * k, 4 * k, maxi(1, k / 2))
	elif mood == "grin":
		P(img, c.eye, [cx - 9 * k, my - 1 * k, cx + 9 * k, my - 1 * k, cx + 6 * k, my + 3 * k, cx, my + 4 * k, cx - 6 * k, my + 3 * k])
	elif mood == "angry":
		R(img, c.eye, cx - 5 * k, my + 1 * k, 10 * k, maxi(1, k))
	else:
		R(img, c.eye, cx - 3 * k, my + 1 * k, 6 * k, maxi(1, k / 2 + 1))


func _demon_bust(img: Image, mood: String, outfit: String = "suit") -> void:
	var c := DM
	# tułów: garnitur, kamizelka w romby (golf) albo koszula w kwiaty (hawajski)
	var body: Color = c.coat
	if outfit == "golf":
		body = c.argyle
	elif outfit == "hawaii":
		body = c.hawaii
	P(img, c.rim, [3, 96, 9, 77, 27, 67, 69, 67, 87, 77, 93, 96])
	P(img, body, [4, 96, 10, 78, 28, 68, 68, 68, 86, 78, 92, 96])
	if outfit == "golf":
		for yy in range(74, 96, 8):
			for xx in range(12, 88, 10):
				var off := 5 if ((yy - 74) / 8) % 2 == 1 else 0
				P(img, c.argyleD, [xx + off, yy, xx + off + 4, yy + 4, xx + off, yy + 8, xx + off - 4, yy + 4])
		P(img, c.polo, [36, 68, 60, 68, 54, 78, 48, 74, 42, 78])
		P(img, c.shadow, [44, 68, 52, 68, 48, 74])
	elif outfit == "hawaii":
		for f in [[18, 84], [32, 92], [64, 82], [78, 90], [56, 94], [12, 94], [86, 80]]:
			R(img, c.flower, f[0] - 1, f[1] - 3, 3, 7)
			R(img, c.flower, f[0] - 3, f[1] - 1, 7, 3)
			R(img, c.flower2, f[0], f[1], 1, 1)
		P(img, c.lilia, [34, 68, 46, 68, 44, 80])
		P(img, c.lilia, [62, 68, 50, 68, 52, 80])
		P(img, c.shadow, [44, 68, 52, 68, 48, 84])
	else:
		P(img, c.coatD, [48, 68, 68, 68, 86, 78, 92, 96, 48, 96])
		P(img, c.shirt, [40, 68, 56, 68, 48, 90])
		P(img, c.ink, [46, 70, 50, 70, 51, 86, 48, 90, 45, 86])
		P(img, c.coatL, [28, 68, 40, 68, 48, 90, 40, 86, 31, 74])
		P(img, c.coatL, [68, 68, 56, 68, 48, 90, 56, 86, 65, 74])
		R(img, c.lilia, 70, 80, 7, 2)
		R(img, c.coatL, 47, 92, 2, 2)
	# szyja i głowa-cień z jasnym obrysem, żeby odcinała się od sukna
	R(img, c.shadow, 42, 54, 12, 16)
	E(img, c.rim, 48, 35, 19, 23)
	E(img, c.face, 48, 35, 18, 22)
	E(img, c.shadow, 48, 41, 17, 15)
	_wisps(img, 48, 13)
	if outfit == "golf":
		P(img, c.capG, [29, 20, 67, 20, 69, 15, 62, 10, 36, 10, 29, 15])
		P(img, shade(c.capG, -0.25), [27, 21, 72, 21, 74, 24, 25, 24])
		R(img, shade(c.capG, 0.2), 36, 12, 24, 1)
	_shadow_face(img, 48, 34, 1, mood)


func _demon_full(img: Image, mood: String, outfit: String = "suit") -> void:
	var c := DM
	var cx := 38
	var top: Color = c.coat
	if outfit == "golf":
		top = c.argyle
	elif outfit == "hawaii":
		top = c.hawaii
	# nogi i buty / szorty i klapki
	if outfit == "hawaii":
		R(img, c.shorts, 22, 100, 32, 26)
		R(img, shade(c.shorts, -0.2), 37, 108, 2, 18)
		R(img, c.shadow, 24, 126, 11, 44)
		R(img, c.shadow, 41, 126, 11, 44)
		R(img, c.flip, 21, 170, 16, 3)
		R(img, c.flip, 39, 170, 16, 3)
		R(img, c.flip, 28, 166, 2, 4)
		R(img, c.flip, 46, 166, 2, 4)
	else:
		var legs: Color = c.argyleD if outfit == "golf" else c.coatD
		R(img, legs, 22, 100, 14, 66)
		R(img, legs, 40, 100, 14, 66)
		if outfit == "golf":
			for yy in range(104, 166, 8):
				R(img, shade(legs, 0.18), 22, yy, 14, 1)
				R(img, shade(legs, 0.18), 40, yy, 14, 1)
		R(img, c.ink, 20, 166, 17, 6)
		R(img, c.ink, 39, 166, 17, 6)
	# tułów
	P(img, c.rim, [19, 35, 57, 35, 61, 43, 63, 101, 13, 101, 15, 43])
	P(img, top, [20, 36, 56, 36, 60, 44, 62, 100, 14, 100, 16, 44])
	if outfit == "golf":
		for yy in range(44, 100, 8):
			for xx in range(20, 58, 8):
				var off := 4 if ((yy - 44) / 8) % 2 == 1 else 0
				P(img, c.argyleD, [xx + off, yy, xx + off + 3, yy + 4, xx + off, yy + 8, xx + off - 3, yy + 4])
		P(img, c.polo, [30, 36, 46, 36, 42, 44, 38, 41, 34, 44])
	elif outfit == "hawaii":
		for f in [[22, 50], [34, 62], [50, 48], [44, 80], [26, 90], [54, 92], [20, 72], [56, 70]]:
			R(img, c.flower, f[0] - 1, f[1] - 2, 3, 5)
			R(img, c.flower, f[0] - 2, f[1] - 1, 5, 3)
			R(img, c.flower2, f[0], f[1], 1, 1)
		P(img, c.lilia, [30, 36, 37, 36, 36, 46])
		P(img, c.lilia, [46, 36, 39, 36, 40, 46])
	else:
		P(img, c.coatD, [cx, 36, 56, 36, 60, 44, 62, 100, cx, 100])
		P(img, c.shirt, [33, 36, 43, 36, cx, 52])
		P(img, c.ink, [37, 38, 39, 38, 40, 50, cx, 53, 36, 50])
		P(img, c.coatL, [24, 37, 33, 36, cx, 52, 33, 50, 26, 42])
		P(img, c.coatL, [52, 37, 43, 36, cx, 52, 43, 50, 50, 42])
		R(img, c.lilia, 47, 48, 5, 2)
		for yy in [60, 72]:
			R(img, c.coatL, cx - 1, yy, 2, 2)
	# ręce: rękawy (krótkie przy golfie i hawajskim) i dłonie-cienie
	var sleeve: Color = top
	var arm_end := 96 if outfit == "suit" else 58
	P(img, sleeve, [12, 40, 18, 40, 18, arm_end, 11, arm_end])
	P(img, sleeve, [58, 40, 64, 40, 65, arm_end, 58, arm_end])
	if arm_end < 96:
		R(img, c.shadow, 12, arm_end, 6, 96 - arm_end)
		R(img, c.shadow, 59, arm_end, 6, 96 - arm_end)
	R(img, c.shadow, 11, 96, 7, 8)
	R(img, c.shadow, 58, 96, 7, 8)
	if outfit == "golf":
		# kij golfowy w prawej dłoni
		for yy in range(100, 168):
			R(img, c.club, 63 + int((yy - 100) / 22.0), yy, 1, 1)
		R(img, c.club, 64, 166, 6, 3)
	# głowa-cień
	R(img, c.shadow, 34, 28, 8, 9)
	E(img, c.rim, cx, 18, 12, 14)
	E(img, c.face, cx, 18, 11, 13)
	E(img, c.shadow, cx, 22, 10, 9)
	_wisps(img, cx, 5)
	if outfit == "golf":
		P(img, c.capG, [26, 10, 50, 10, 51, 6, 46, 3, 30, 3, 26, 6])
		R(img, shade(c.capG, -0.25), 25, 10, 29, 2)
	_shadow_face(img, cx, 17, 1, mood)


func demon_full(mood: String, outfit: String = "suit") -> Texture2D:
	var m := mood if EYES.has(mood) else "calm"
	var o := outfit if outfit in ["suit", "golf", "hawaii"] else "suit"
	return _cached("dmF%s|%s" % [m, o], func():
		var img := new_img(DEMON_W, DEMON_H)
		_demon_full(img, m, o)
		return img)


func demon(size: int = 264, mood: String = "calm", outfit: String = "suit") -> Texture2D:
	var m := mood if EYES.has(mood) else "calm"
	var o := outfit if outfit in ["suit", "golf", "hawaii"] else "suit"
	return _cached("dmB%s|%s|%d" % [m, o, size], func():
		var img := new_img(96, 96)
		_demon_bust(img, m, o)
		return blit(img, size))


# ---------- ludzik z tablicy anatomicznej (64×64) ----------

var BODY_C := {
	"line": Color("#211f23"), "ok": Color("#bdb3c9"), "okD": Color("#958ba0"), "lost": Color("#834da7"), "steel": Color("#96979c"), "steelD": Color("#5f6165"), "brass": Color("#9774c4"),
}


func _limb(img: Image, state: String, x: int, y: int, w: int, h: int, joints: Array) -> void:
	var c := BODY_C
	if state == "lost":
		for yy in range(y, y + h, 3):
			R(img, c.lost, x, yy, 1, 2)
			R(img, c.lost, x + w - 1, yy, 1, 2)
		for xx in range(x, x + w, 3):
			R(img, c.lost, xx, y + h - 1, 2, 1)
		R(img, c.lost, x, y, w, 1)
		return
	R(img, c.line, x - 1, y - 1, w + 2, h + 2)
	if state == "proteza":
		R(img, c.steel, x, y, w, h)
		R(img, c.steelD, x + w - 2, y, 2, h)
		for j in joints:
			R(img, c.brass, x, j, w, 2)
			R(img, c.line, x + (w >> 1), j, 1, 2)
		for yy in range(y + 2, y + h - 1, 5):
			R(img, c.line, x + 1, yy, 1, 1)
	else:
		R(img, c.ok, x, y, w, h)
		R(img, c.okD, x + w - 2, y, 2, h)


func _organ(img: Image, state: String, x: int, y: int, w: int, h: int, color: Color) -> void:
	var c := BODY_C
	if state == "lost":
		R(img, Color("#111012"), x, y, w, h)
		for i in mini(w, h):
			R(img, c.lost, x + i, y + i, 1, 1)
			R(img, c.lost, x + w - 1 - i, y + i, 1, 1)
		return
	if state == "proteza":
		R(img, Color("#b1b6c7"), x, y, w, h)
		R(img, Color("#6f7485"), x, y, w, 1)
		R(img, c.steelD, x, y + h - 1, w, 1)
		R(img, color, x + 2, y + 2, w - 4, h - 4)
		return
	R(img, color, x, y, w, h)
	R(img, shade(color, 0.28), x + 1, y + 1, w - 3, 1)
	R(img, shade(color, -0.25), x, y + h - 1, w, 1)


func body(body_state: Dictionary, size: int = 260) -> Texture2D:
	var keys := ["prawa_reka", "lewa_reka", "prawa_noga", "lewa_noga", "pluco", "watroba", "zoladek"]
	var sig := ""
	for k in keys:
		sig += str(body_state.get(k, "ok")).substr(0, 1)
	return _cached("body%s|%d" % [sig, size], func():
		var st := func(k): return str(body_state.get(k, "ok"))
		var img := new_img(64, 64)
		var col := BODY_C
		E(img, col.line, 32, 8, 7, 7)
		E(img, col.ok, 32, 8, 6, 6)
		R(img, col.okD, 35, 4, 2, 9)
		R(img, col.line, 29, 7, 2, 2)
		R(img, col.line, 34, 7, 2, 2)
		R(img, col.line, 30, 11, 5, 1)
		R(img, col.line, 29, 14, 7, 4)
		R(img, col.okD, 30, 14, 5, 3)
		_limb(img, st.call("prawa_reka"), 14, 18, 7, 25, [28, 37])
		_limb(img, st.call("lewa_reka"), 44, 18, 7, 25, [28, 37])
		_limb(img, st.call("prawa_noga"), 24, 41, 7, 21, [50, 58])
		_limb(img, st.call("lewa_noga"), 34, 41, 7, 21, [50, 58])
		R(img, col.line, 22, 17, 21, 25)
		R(img, col.ok, 23, 18, 19, 23)
		R(img, col.okD, 40, 18, 2, 23)
		_organ(img, st.call("pluco"), 25, 20, 7, 9, Color("#cdc0d9"))
		_organ(img, st.call("watroba"), 33, 25, 8, 6, Color("#694383"))
		_organ(img, st.call("zoladek"), 26, 32, 9, 7, Color("#ae81cb"))
		return blit(img, size))


# =====================================================================
# Rozbudowa (EXPANSION.md): ikony ekwipunku, karty, żywioły, dzieci
# =====================================================================

const ArtScript = preload("res://scenes/train/world_art.gd")

const ICONS_X := {
	"kanapka": ["................", "................", "................", "....kkkkkkkk....", "...kffffffffk...", "..kfppppppppfk..", "..kkkkkkkkkkkk..", "..kyFyFyFyFyFk..", "..kGGGGGGGGGGk..", "..kRRRRRRRRRRk..", "..kkkkkkkkkkkk..", "..kfppppppppfk..", "...kffffffffk...", "....kkkkkkkk....", "................", "................"],
	"strz_bialy": ["................", "................", "................", "................", "....kkkkkkkk..k.", "....kWWWWWsk..k.", "....kWWWWWsk..k.", "GGGkkWWWWWskkkkk", "....kWWWWWsk..k.", "....kWWWWWsk..k.", "....kkkkkkkk..k.", "................", "................", "................", "................", "................"],
	"strz_zielony": ["................", "................", "................", "................", "....kkkkkkkk..k.", "....kLLLLLsk..k.", "....kLLLLLsk..k.", "GGGkkLLLLLskkkkk", "....kLLLLLsk..k.", "....kLLLLLsk..k.", "....kkkkkkkk..k.", "................", "................", "................", "................", "................"],
	"strz_presja": ["................", "................", "................", "................", "....kkkkkkkk..k.", "....kZZZZZsk..k.", "....kZZZZZsk..k.", "GGGkkZZZZZskkkkk", "....kZZZZZsk..k.", "....kZZZZZsk..k.", "....kkkkkkkk..k.", "................", "................", "................", "................", "................"],
	"masc": ["................", "................", "....kkkkkkkk....", "...kGGGGGGGGk...", "...kggggggggk...", "...kkkkkkkkkk...", "...kwwwwwwwwk...", "...kwVVVVVVwk...", "...kwVyyyyVwk...", "...kwVVVVVVwk...", "...kwwwwwwwwk...", "...kwwwwwwwwk...", "....kkkkkkkk....", "................", "................", "................"],
	"masc_kwiat": ["................", "................", "....kkkkkkkk....", "...kGGGGGGGGk...", "...kggggggggk...", "...kkkkkkkkkk...", "...kwwwwwwwwk...", "...kwwryrwwwk...", "...kwryZyrwwk...", "...kwwryrwwwk...", "...kwwwNwwwwk...", "...kwwwwwwwwk...", "....kkkkkkkk....", "................", "................", "................"],
	"krople": ["................", "......kkkk......", "......kHHk......", ".......kk.......", "......kkkk......", ".....kssssk.....", "....kssssssk....", "....kwwwwwwk....", "....kwryrwwk....", "....kryZyrwk....", "....kwryrwwk....", "....kssssssk....", "....kssssssk....", ".....kkkkkk.....", "................", "................"],
	"tabl_usp": ["................", "..kkkkkkkkkkkk..", "..kggggggggggk..", "..kgyYgyYgyYgk..", "..kgYYgYYgYYgk..", "..kggggggggggk..", "..kgyYgyYgyYgk..", "..kgYYgYYgYYgk..", "..kggggggggggk..", "..kgyYgyYgggWk..", "..kgYYgYYggWWk..", "..kggggggggWgk..", "..kkkkkkkkkkkk..", "................", "................", "................"],
	"tabl_gor": ["................", ".....kkkkkk.....", ".....kHHHHk.....", "....kkkkkkkk....", "....kWWWWWWk....", "....kWbbbbWk....", "....kWbWWbWk....", "....kWbbbbWk....", "....kWWWWWWk....", "....kWWWWWWk....", "....kkkkkkkk....", "................", "..kWWk..kEEk....", "..kWWk..kEEk....", "...kk....kk.....", "................"],
	"oklad": ["................", "......E.........", ".....EeE....E...", "......E....EeE..", "............E...", "..kkkkkkkkkkkk..", "..kssssssssssk..", "..kSSSSSSSSSSk..", "..kssssssssssk..", "..kwwwwwwwwwwk..", "..kssssssssssk..", "..kSSSSSSSSSSk..", "..kkkkkkkkkkkk..", "................", "................", "................"],
	"tabl_mdl": ["................", "................", "....kkkkkkkk....", "...kNNNNNNNNk...", "..kNnnnnnnnnNk..", "..kkkkkkkkkkkk..", "..kGggggggggGk..", "..kGgVVVVVggGk..", "..kGgVggggVgGk..", "..kGgVgVVgVgGk..", "..kGgVggVVggGk..", "..kGggggggggGk..", "...kkkkkkkkkk...", "................", "................", "................"],
	"notes": ["................", "...kkkkkkkkkk...", "..Rkpppppppppk..", "...kpkkkkkkppk..", "..Rkpppppppppk..", "...kpkkkkkpppk..",
		"..Rkpppppppppk..", "...kpkkkkkkkpk..", "..Rkpppppppppk..", "...kpkkkkpppk...", "..Rkpppppppppk..", "...kpppppppppk..",
		"...kkkkkkkkkkk..", "................", "................", "................"],
	"ksiazka": ["................", "..kkkkkkkkkkk...", "..kRRRRRRRRRwk..", "..kRDRRRRRRRwk..", "..kRDRyyyyRRwk..", "..kRDRRRRRRRwk..",
		"..kRDRyyyRRRwk..", "..kRDRRRRRRRwk..", "..kRDRRRRRRRwk..", "..kRDRRRyRRRwk..", "..kRDRRRRRRRwk..", "..kRRRRRRRRRwk..",
		"..kkkkkkkkkkkk..", "................", "................", "................"],
	"lisc": ["................", "..........NN....", "........NNnN....", "......NNnnN.....", ".....NnnnNN.....", "....NnnNnN......",
		"...NnnNnN.......", "...NnNnN..oo....", "...NNnN..oNNo...", "....oo..oNnnNo..", "...o...oNnnnNo..", "..o....oNnnNo...",
		".o......oNNo....", ".........oo.....", "................", "................"],
	"herbata": ["................", "......w..w......", ".....w..w.......", "......w..w......", "................", "..kkkkkkkkkk....",
		"..kwwwwwwwwkkk..", "..kwooooooowk.k.", "..kwoYYYYYowk.k.", "..kwooooooowkkk.", "...kwwwwwwwk....", "....kkkkkkk.....",
		"..kkkkkkkkkkkk..", "...kqqqqqqqqk...", "................", "................"],
	"szklo": ["................", "......W.........", ".....WE.........", "....WEE.....W...", "...WEeE....WE...", "...WEeEE..WEE...",
		"....EeeE.WEeE...", ".....EEE.EEeE...", "..W.......EE....", "..WE....W.......", "..WEE..WEE......", "...EeE.EeEE.....",
		"...EEE..EEE.....", "................", "................", "................"],
	"fiolka": ["................", "......oooo......", "......oYYo......", "......kkkk......", "......kWEk......", "......kWEk......",
		".....kWEEEk.....", "....kWEEEEEk....", "....kWEEEEEk....", "....kWEEEEEk....", "....kWEEEEEk....", ".....kEEEEk.....",
		"......kkkk......", "................", "................", "................"],
	"plyn": ["................", ".......k........", "......kSk.......", ".....kSsSk......", ".....kssSk......", "....kSsssSk.....",
		"....kssWssSk....", "...kSssWsssSk...", "...kSsssssSSk...", "...kSSsssSSSk...", "....kSSSSSSk....", ".....kkkkkk.....",
		"................", "................", "................", "................"],
	"fiolka_stazy": ["................", "......oooo...W..", "......oYYo..WWW.", "......kkkk...W..", "......kWEk......", "......kWsk......",
		".....kWsssk.....", "....kWssSssk....", "....kWsSsssk....", "....kWssssSk....", "....kWsSsssk....", ".....kSsssk.....",
		"......kkkk......", "................", "................", "................"],
	"sznur": ["................", ".....qqqqqq.....", "...qqYYYYYYqq...", "..qYYqqqqqqYYq..", "..qYq.qqqq.qYq..", "..qYq.qYYq.qYq..",
		"..qYq.qYYq.qYq..", "..qYq.qqqq.qYq..", "..qYYqqqqqqYYq..", "...qqYYYYYYqqq..", ".....qqqqqq..qq.", "..............q.",
		"................", "................", "................", "................"],
	"butelka": ["................", "......kk........", "......kok.......", "......knk.......", "......knk.......", ".....kNnnk......",
		"....kNnnnnk.....", "....kNWnnnk.....", "....kNWnnnk.....", "....kNnnnnk.....", "....kNnnnnk.....", "....kNnnnnk.....",
		"....kkkkkkk.....", "................", "................", "................"],
	"pt": ["................", ".......y........", "......yYy.......", "......yYy.......", "..yyyyyYyyyyy...", "...yYYYYYYYy....",
		"....yYYYYYy.....", ".....yYYYy......", "....yYyyyYy.....", "....yYy.yYy.....", "...yy.....yy....", "................",
		"................", "................", "................", "................"],
	"szacunek": ["................", "...N........N...", "..NnN......NnN..", ".NnN........NnN.", ".Nn..........nN.", "Nn....yyyy....nN",
		"Nn...yYYYYy...nN", "Nn...yYWWYy...nN", ".Nn..yYYYYy..nN.", ".NnN..yyyy..NnN.", "..NnN......NnN..", "...NNN....NNN...",
		"................", "................", "................", "................"],
}

## Znaki żywiołów 7×7: c = kolor frakcji, w = rozjaśnienie.
const FACTION_GLYPH := {
	"woda": ["...c...", "..ccc..", ".ccccc.", ".cwccc.", "ccwcccc", ".ccccc.", "..ccc.."],
	"ogien": ["...c...", "..cc...", "..ccc.c", ".ccwcc.", "ccwwccc", "ccwwwcc", ".ccccc."],
	"ziemia": [".......", "...c...", "..cwc..", ".cwccc.", ".ccccc.", "ccccccc", "ccccccc"],
	"powietrze": [".ccccc.", "c.....c", "..ccc.c", ".c...c.", ".c.cc..", "..c....", "...ccc."],
	"blyskawica": ["...ccc.", "..ccc..", ".ccc...", "cccccc.", "...ccc.", "..cc...", ".c....."],
	"lod": ["...c...", ".c.c.c.", "..ccc..", "ccccccc", "..ccc..", ".c.c.c.", "...c..."],
	"lawa": ["..c.c..", "...c...", "..www..", ".cwwwc.", ".ccwcc.", "cccwccc", "ccccccc"],
}

const DIGITS := {
	"0": "111101101101111", "1": "010110010010111", "2": "111001111100111", "3": "111001111001111", "4": "101101111001001",
	"5": "111100111001111", "6": "111100111101111", "7": "111001010010010", "8": "111101111101111", "9": "111101111001111",
	"-": "000000111000000", ".": "000000000000010",
}


## Barwy żywiołów w gamie 0.2 (granat, fiolet, popiel, srebro); żywioły odróżnia przede wszystkim znak.
const FACTION_TONE := {
	"woda": "#3a5596", "ogien": "#8d44b8", "ziemia": "#6e6672", "powietrze": "#a7adbd",
	"blyskawica": "#b89ef7", "lod": "#d6deec", "lawa": "#5c2366",
}


func faction_color(id: String) -> Color:
	if FACTION_TONE.has(id):
		return Color(FACTION_TONE[id])
	return Color("#857f8c")


## Napis pikselowy 3×5 (wielkie litery, polskie znaki, cyfry).
func _txt(img: Image, s: String, x: int, y: int, color: Color) -> void:
	var cx := x
	for ch0 in s.to_upper():
		var ch: String = ch0
		if ArtScript.DIACRITIC.has(ch):
			var dia: Array = ArtScript.DIACRITIC[ch]
			ch = dia[0]
			R(img, color, cx + dia[1], y + dia[2], 1, 1)
		var bits := ""
		if ArtScript.FONT.has(ch):
			bits = ArtScript.FONT[ch]
		elif DIGITS.has(ch):
			bits = DIGITS[ch]
		for i in bits.length():
			if bits[i] == "1":
				R(img, color, cx + (i % 3), y + int(i / 3), 1, 1)
		cx += 4


func _txt_w(s: String) -> int:
	return maxi(0, s.length() * 4 - 1)


func _glyph(img: Image, id: String, x: int, y: int, c: Color) -> void:
	var rows: Array = FACTION_GLYPH.get(id, FACTION_GLYPH["ziemia"])
	var gc := c if c.get_luminance() > 0.33 else shade(c, 0.4)
	G(img, rows, {"c": gc, "w": shade(gc, 0.45)}, x, y)


func faction_icon(id: String, size: int = 16) -> Texture2D:
	return _cached("fac%s|%d" % [id, size], func():
		var img := new_img(9, 9)
		var c := faction_color(id)
		E(img, Color("#211f23"), 4, 4, 4, 4)
		_glyph(img, id, 1, 1, c)
		return blit(img, size))


func _card_lines(name: String) -> Array:
	var parts := name.strip_edges().split(" ", false)
	var out := []
	if parts.size() <= 1:
		out = [name]
	else:
		out = [parts[0], " ".join(parts.slice(1))]
	for i in out.size():
		if String(out[i]).length() > 11:
			out[i] = String(out[i]).substr(0, 10) + "."
	return out


## Karta z oddanej postaci: 48×72, skalowana do size × 1,5·size.
func card(c: Dictionary, size: int = 96) -> Texture2D:
	var look: Dictionary = c.get("look", {})
	var fac := String(c.get("faction", ""))
	var age := int(c.get("age", 0))
	var nm := String(c.get("name", ""))
	var poison := float(c.get("poison", 0)) > 0.0
	var key := "card%d|%s|%d|%s|%s|%d" % [look_hash(look), fac, age, nm, poison, size]
	return _cached(key, func():
		var img := new_img(48, 72)
		var fc := faction_color(fac)
		var ink := Color("#211f23")
		R(img, ink, 0, 0, 48, 72)
		R(img, fc, 1, 1, 46, 70)
		R(img, shade(fc, -0.35), 1, 70, 46, 1)
		R(img, shade(fc, 0.3), 1, 1, 46, 1)
		R(img, Color("#e0dae6"), 3, 3, 42, 66)
		R(img, fc.lerp(Color("#e0dae6"), 0.75), 3, 3, 42, 8)
		E(img, ink, 8, 7, 4, 4)
		_glyph(img, fac, 5, 4, fc)
		var a := str(age)
		_txt(img, a, 44 - _txt_w(a), 4, ink)
		R(img, ink, 3, 12, 42, 42)
		var bust := new_img(40, 40)
		_paint_bust(bust, look)
		if poison:
			for yy in 40:
				for xx in 40:
					var px := bust.get_pixel(xx, yy)
					if px.a > 0.0:
						bust.set_pixel(xx, yy, px.lerp(Color("#7f87a0"), 0.3))
		img.blend_rect(bust, Rect2i(0, 0, 40, 40), Vector2i(4, 13))
		if poison:
			R(img, ink, 37, 14, 7, 8)
			R(img, Color("#b9c2e0"), 38, 15, 5, 3)
			R(img, Color("#b9c2e0"), 39, 18, 3, 2)
			R(img, ink, 39, 16, 1, 1)
			R(img, ink, 41, 16, 1, 1)
		R(img, fc.lerp(Color("#e0dae6"), 0.6), 3, 55, 42, 1)
		var lines := _card_lines(nm)
		var yy0 := 57 if lines.size() == 2 else 60
		for i in lines.size():
			var ln := String(lines[i])
			_txt(img, ln, 24 - (_txt_w(ln) >> 1), yy0 + i * 6, ink)
		var out: Image = img
		if size != 48:
			out = img.duplicate() as Image
			out.resize(size, int(round(size * 1.5)), Image.INTERPOLATE_NEAREST)
		return out)


## Dziecko biegające przejściem: 11×16, dwie klatki biegu.
func kid_tex(seed: int, frame: int, flip: bool) -> Texture2D:
	return _cached("kid%d|%d|%s" % [seed, frame, flip], func():
		var img := new_img(11, 16)
		var sk: Color = SKIN[absi(seed * 3) % 5]
		var hc: Color = HAIR[absi(seed * 5 + 1) % 7]
		var top: Color = TOP[absi(seed * 7 + 2) % 8]
		var pants: Color = PANTS[absi(seed * 11 + 3) % 6]
		var ink := INK
		E(img, ink, 5, 3, 3, 3)
		E(img, sk, 5, 3, 2, 2)
		R(img, hc, 3, 0, 5, 2)
		R(img, hc, 3, 1, 1, 2)
		R(img, ink, 7, 3, 1, 1)
		R(img, top, 3, 6, 5, 5)
		R(img, shade(top, -0.3), 3, 10, 5, 1)
		if frame == 0:
			R(img, sk, 2, 7, 1, 3)
			R(img, sk, 8, 6, 2, 1)
			R(img, pants, 3, 11, 2, 3)
			R(img, pants, 6, 11, 2, 2)
			R(img, pants, 7, 13, 2, 1)
			R(img, SHOE, 2, 14, 3, 1)
			R(img, SHOE, 8, 14, 2, 1)
		else:
			R(img, sk, 8, 7, 1, 3)
			R(img, sk, 1, 6, 2, 1)
			R(img, pants, 4, 11, 3, 3)
			R(img, SHOE, 4, 14, 4, 1)
		if flip:
			img.flip_x()
		return img)


# =====================================================================
# Wersja 0.2: konduktor w lustrze, mechaniczny pies, dron, kursor, banknoty
# =====================================================================

## Kasownik-kursor: czubek z otworem dziurkacza (piksele po skalowaniu ×2).
const CURSOR_HOTSPOT := Vector2(7, 7)
const BN_PAL := {
	"mosiadz": ["#c9c0d8", "#2f2546", "#7a62a8", "#ebe6f3"],
	"czern1": ["#8c8a96", "#100e16", "#47455a", "#b8b6c2"],
	"szklo": ["#cbd2e6", "#212c58", "#6474a8", "#eff2f9"],
	"czern2": ["#aaa6b0", "#26242a", "#6c4a90", "#d6d2dc"],
	"kosci": ["#b7a5d0", "#261534", "#6a3a90", "#e0d6ee"],
	# światy pasażerów
	"zwykly": ["#d3d0d6", "#2b2a30", "#7f7b88", "#efedf1"],
	"sol": ["#e9e6f0", "#3a3550", "#a69fc2", "#fbfaff"],
	"przyplyw": ["#b9c1d6", "#1c2546", "#4f6390", "#e4e8f2"],
	"noc": ["#34304a", "#d8d2ee", "#8e7fc4", "#4c4766"],
	"archiwum": ["#c6c3cc", "#33303a", "#6b6577", "#e2e0e6"],
	"popiol": ["#9c98a0", "#1e1c22", "#4c4852", "#c4c0c8"],
	"ul": ["#b8acd0", "#2a1f40", "#6a4f9a", "#ddd4ec"],
	"cisza": ["#dcdbe4", "#5c5a6a", "#b0adc0", "#f4f3f8"],
}


## Rodzaj objawów z id choroby (v2_rules): burn | pale | fever | sick, "" = zdrowy.
func ill_kind(id: String) -> String:
	var s := id.to_lower()
	if s == "":
		return ""
	if "oparz" in s or "burn" in s:
		return "burn"
	if "gorac" in s or "gorąc" in s or "dresz" in s or "fever" in s:
		return "fever"
	if "mdl" in s or "zawrot" in s or "naus" in s:
		return "sick"
	return "pale"


func _thick(img: Image, c: Color, a: Vector2, b: Vector2, th: int) -> void:
	var n := int(maxf(absf(b.x - a.x), absf(b.y - a.y))) + 1
	for i in n + 1:
		var p := a.lerp(b, float(i) / float(n))
		R(img, c, roundi(p.x - th / 2.0), roundi(p.y - th / 2.0), th, th)


## Odbicie konduktora w lustrze toalety (44×56). kind: "" zdrowy albo objawy choroby.
func reflection(kind: String) -> Texture2D:
	return _cached("refl" + kind, func():
		var img := new_img(44, 56)
		_paint_reflection(img, kind)
		return img)


func _paint_reflection(img: Image, kind: String) -> void:
	var skin := Color("#cbb8b0")
	var skin_d := Color("#a8958d")
	var skin_l := Color("#ddd0ca")
	var lips := Color("#8a6a72")
	if kind == "pale":
		skin = Color("#e2e0ea")
		skin_d = Color("#c2bfcc")
		skin_l = Color("#f0eef5")
		lips = Color("#ada1b0")
	elif kind == "sick":
		skin = Color("#a6a39f")
		skin_d = Color("#878480")
		skin_l = Color("#b8b5b1")
		lips = Color("#7c7576")
	var ink := Color("#0b0a0d")
	var navy := Color("#1f2440")
	# mundur
	P(img, ink, [1, 56, 5, 43, 14, 39, 30, 39, 39, 43, 43, 56])
	P(img, navy, [2, 56, 6, 44, 14, 40, 30, 40, 38, 44, 42, 56])
	P(img, Color("#161a30"), [26, 40, 30, 40, 38, 44, 42, 56, 30, 56])
	P(img, Color("#2c3258"), [14, 40, 22, 52, 30, 40, 27, 40, 22, 47, 17, 40])
	P(img, Color("#d8d3e0"), [17, 40, 21, 40, 22, 46])
	P(img, Color("#d8d3e0"), [23, 40, 27, 40, 22, 46])
	R(img, Color("#3a2460"), 21, 44, 2, 9)
	R(img, Color("#5a3a8a"), 21, 44, 2, 1)
	R(img, Color("#c9c6d6"), 6, 43, 7, 1)
	R(img, Color("#c9c6d6"), 31, 43, 7, 1)
	R(img, Color("#c9c6d6"), 15, 50, 2, 2)
	R(img, Color("#c9c6d6"), 15, 54, 2, 2)
	# szyja i głowa
	R(img, skin_d, 18, 33, 8, 8)
	R(img, skin, 18, 33, 5, 7)
	E(img, ink, 22, 24, 10, 12)
	E(img, skin, 22, 24, 9, 11)
	P(img, skin_d, [26, 14, 31, 22, 30, 30, 25, 35, 22, 35, 27, 28])
	R(img, skin_l, 16, 18, 4, 1)
	R(img, skin_l, 15, 19, 2, 2)
	R(img, ink, 11, 22, 2, 7)
	R(img, skin_d, 12, 23, 1, 5)
	R(img, ink, 31, 22, 2, 7)
	R(img, skin_d, 31, 23, 1, 5)
	# włosy przy skroniach
	R(img, Color("#2a2228"), 13, 16, 3, 9)
	R(img, Color("#2a2228"), 28, 16, 3, 9)
	# czapka konduktora
	P(img, ink, [9, 9, 35, 9, 34, 18, 10, 18])
	P(img, Color("#1d2138"), [10, 10, 34, 10, 33, 17, 11, 17])
	R(img, Color("#2b3050"), 10, 10, 24, 1)
	R(img, Color("#5a3a8a"), 11, 15, 22, 2)
	R(img, ink, 10, 17, 24, 3)
	R(img, Color("#3a3a4a"), 12, 17, 20, 1)
	R(img, Color("#c9c6d6"), 20, 11, 4, 3)
	R(img, ink, 21, 12, 1, 1)
	R(img, ink, 23, 12, 1, 1)
	# brwi, oczy, nos, usta
	R(img, Color("#2a2228"), 15, 21, 5, 1)
	R(img, Color("#2a2228"), 24, 21, 5, 1)
	var iris := Color("#2a2238")
	var lx := 17
	var rx := 26
	if kind == "pale":
		lx = 16
		rx = 27
	if kind == "sick":
		R(img, skin_d, 15, 23, 5, 1)
		R(img, skin_d, 24, 23, 5, 1)
		R(img, iris, lx, 24, 1, 1)
		R(img, iris, rx, 24, 1, 1)
	else:
		R(img, Color("#e6e2ee"), 16, 23, 3, 2)
		R(img, Color("#e6e2ee"), 25, 23, 3, 2)
		if kind == "fever":
			iris = Color("#5a4a70")
		R(img, iris, lx, 23, 1, 2)
		R(img, iris, rx, 23, 1, 2)
	R(img, skin_d, 23, 24, 1, 4)
	R(img, skin_d, 21, 28, 3, 1)
	R(img, lips, 19, 31, 7, 1)
	R(img, skin_d, 20, 32, 5, 1)
	for p in [[16, 31], [18, 33], [27, 31], [25, 33], [21, 34], [29, 29], [15, 29]]:
		R(img, skin_d, p[0], p[1], 1, 1)
	match kind:
		"pale":
			R(img, Color("#5a4a70"), 15, 25, 5, 1)
			R(img, Color("#5a4a70"), 24, 25, 5, 1)
			R(img, Color("#7a6a90"), 16, 26, 3, 1)
			R(img, Color("#7a6a90"), 25, 26, 3, 1)
		"fever":
			E(img, Color("#c27f98"), 16, 28, 2, 1)
			E(img, Color("#c27f98"), 28, 28, 2, 1)
			for p in [[16, 18], [27, 19], [13, 21], [31, 22], [19, 19]]:
				R(img, Color("#eef2ff"), p[0], p[1], 1, 2)
				R(img, Color("#ffffff"), p[0], p[1], 1, 1)
			for yy in [44, 48, 52]:
				R(img, Color("#b8a6e6"), 0, yy, 2, 1)
				R(img, Color("#b8a6e6"), 42, yy + 1, 2, 1)
		"burn":
			P(img, Color("#a8475e"), [13, 25, 18, 26, 18, 30, 15, 31, 13, 29])
			R(img, Color("#e8c8d0"), 14, 27, 1, 1)
			R(img, Color("#e8c8d0"), 16, 29, 1, 1)
			R(img, Color("#a8475e"), 25, 18, 4, 2)
			R(img, Color("#c6788a"), 26, 18, 2, 1)
			R(img, Color("#a8475e"), 19, 35, 3, 3)
			R(img, Color("#e8c8d0"), 20, 36, 1, 1)
		"sick":
			for c in [[6, 16], [37, 18]]:
				var cx: int = c[0]
				var cy: int = c[1]
				for p in [[0, -2], [1, -2], [2, -1], [2, 0], [1, 1], [0, 1], [-1, 0], [-1, -1], [0, -1], [1, 0]]:
					R(img, Color("#b8a6e6"), cx + p[0], cy + p[1], 1, 1)


## Mechaniczny pies (26×20, patrzy w lewo jak pupile; flip = w prawo).
func mechdog_tex(frame: int, flip: bool) -> Texture2D:
	return _cached("mech%d|%s" % [frame % 2, flip], func():
		var img := new_img(26, 20)
		var k := Color("#0b0a0d")
		var st := Color("#6e6b78")
		var st_d := Color("#4a4756")
		var st_l := Color("#a29eae")
		# ogon-antenka
		R(img, k, 22, 4, 3, 7)
		R(img, st_d, 23, 5, 1, 5)
		R(img, Color("#c3aef0"), 23, 4, 1, 1)
		# tułów z płytami
		R(img, k, 7, 7, 17, 9)
		R(img, st, 8, 8, 15, 7)
		R(img, st_l, 8, 8, 15, 1)
		R(img, st_d, 8, 14, 15, 1)
		R(img, st_d, 13, 8, 1, 7)
		R(img, st_d, 18, 8, 1, 7)
		R(img, Color("#9b7fe0"), 15, 11, 2, 2)
		# głowa
		R(img, k, 1, 3, 10, 9)
		R(img, st, 2, 4, 8, 7)
		R(img, st_l, 2, 4, 8, 1)
		R(img, k, 0, 7, 3, 4)
		R(img, st_d, 1, 8, 2, 2)
		R(img, Color("#e4dcff"), 4, 6, 2, 1)
		R(img, Color("#9b7fe0"), 4, 7, 2, 1)
		R(img, k, 6, 0, 1, 4)
		R(img, Color("#c3aef0"), 6, 0, 1, 1)
		R(img, st_d, 3, 10, 6, 1)
		# nogi na zawiasach
		var xs := [9, 12, 18, 21] if frame % 2 == 0 else [10, 11, 19, 20]
		for i in 4:
			var lx: int = xs[i]
			var lift := 1 if frame % 2 == 1 and i % 2 == 0 else 0
			R(img, k, lx - 1, 15, 3, 5 - lift)
			R(img, st_d, lx, 15, 1, 4 - lift)
			R(img, st_l, lx, 17, 1, 1)
		if flip:
			img.flip_x()
		return img)


## Dron zwiadowczy (16×8), dwie klatki wirników.
func drone_tex(frame: int) -> Texture2D:
	return _cached("drone%d" % (frame % 2), func():
		var img := new_img(16, 8)
		var k := Color("#0b0a0d")
		R(img, k, 4, 2, 8, 5)
		R(img, Color("#2a2533"), 5, 3, 6, 3)
		R(img, Color("#4a4458"), 5, 3, 6, 1)
		R(img, Color("#c3aef0"), 7, 4, 2, 1)
		R(img, k, 1, 2, 14, 1)
		R(img, k, 7, 6, 2, 2)
		R(img, Color("#9b7fe0"), 7, 7, 2, 1)
		if frame % 2 == 0:
			R(img, Color("#c9c6d6"), 0, 1, 5, 1)
			R(img, Color("#c9c6d6"), 11, 1, 5, 1)
		else:
			R(img, Color("#8a8698"), 1, 1, 3, 1)
			R(img, Color("#8a8698"), 12, 1, 3, 1)
			R(img, Color("#c9c6d6"), 2, 0, 1, 1)
			R(img, Color("#c9c6d6"), 13, 0, 1, 1)
		return img)


## Kursor: stylizowany kasownik biletów z fioletową iskrą kasowanej energii życiowej (40×40).
func cursor_texture() -> Texture2D:
	return _cached("cursor", func():
		var img := new_img(20, 20)
		var k := Color("#0a090d")
		var piv := Vector2(9, 9)
		# rączki
		_thick(img, k, piv, Vector2(18, 13), 4)
		_thick(img, k, piv, Vector2(13, 18), 4)
		_thick(img, Color("#4a3a6a"), piv, Vector2(17.5, 12.8), 2)
		_thick(img, Color("#4a3a6a"), piv, Vector2(12.8, 17.5), 2)
		_thick(img, Color("#8f78c8"), Vector2(12, 10), Vector2(17, 12), 1)
		_thick(img, Color("#8f78c8"), Vector2(10, 12), Vector2(12, 17), 1)
		# szczęka i matryca dziurkacza
		_thick(img, k, piv, Vector2(4, 4), 5)
		_thick(img, Color("#c9c6d6"), piv, Vector2(4, 4), 3)
		_thick(img, Color("#f2f0f6"), Vector2(8, 7), Vector2(4, 3), 1)
		R(img, k, 1, 1, 6, 6)
		R(img, Color("#c9c6d6"), 2, 2, 4, 4)
		R(img, Color("#f2f0f6"), 2, 2, 4, 1)
		R(img, k, 3, 3, 1, 1)
		# oś
		E(img, k, 9, 9, 2, 2)
		R(img, Color("#c9c6d6"), 8, 8, 2, 2)
		R(img, k, 9, 9, 1, 1)
		# iskra energii życiowej wciągana do kasownika
		for p in [[0, 0, "#e4dcff"], [7, 0, "#9b7fe0"], [8, 1, "#c3aef0"], [0, 7, "#9b7fe0"], [1, 8, "#c3aef0"], [9, 2, "#9b7fe0"]]:
			R(img, Color(p[2]), p[0], p[1], 1, 1)
		var out := img.duplicate() as Image
		out.resize(40, 40, Image.INTERPOLATE_NEAREST)
		return out)


## Banknot ze świata: id `<world>_<nominał>` (np. `szklo_5`, `sol_20`, `far4821_5`). Obraz size × size/2.
## Światów jest nieskończenie wiele: świat spoza BN_PAL dostaje paletę, układ i motyw z hash(world),
## zawsze w gamie szarości, bieli, czerni i fioletu. Ten sam id daje zawsze ten sam obraz.
func banknote(id: String, size: int = 96) -> Texture2D:
	return _cached("bn%s|%d" % [id, size], func():
		var cut := id.rfind("_")
		var world := id.substr(0, cut) if cut > 0 else id
		if world == "":
			world = "mosiadz"
		var nominal := int(id.substr(cut + 1)) if cut > 0 else 1
		if nominal <= 0:
			nominal = 1
		var img := new_img(64, 32)
		_paint_banknote(img, world, nominal, absi(hash(id)))
		var out := img.duplicate() as Image
		out.resize(size, maxi(1, size / 2), Image.INTERPOLATE_NEAREST)
		return out)


## Układ banknotu: rozeta, medalion, blok tekstu, strona dużego nominału, gilosz, ramka, kształt medalionu.
const BN_LAYOUT := {
	"mosiadz": [0, 0, 0, 0], "czern1": [0, 0, 0, 0], "szklo": [0, 0, 0, 0], "czern2": [0, 0, 0, 0], "kosci": [0, 0, 0, 0],
	"zwykly": [0, 0, 1, 0], "sol": [1, 3, 2, 3], "przyplyw": [2, 1, 1, 0], "noc": [1, 2, 2, 2],
	"archiwum": [0, 3, 1, 1], "popiol": [2, 1, 0, 3], "ul": [1, 3, 2, 1], "cisza": [2, 2, 1, 2],
}


## Paleta [papier, tusz, akcent, jasny] dla świata spoza BN_PAL: barwa w paśmie granat–fiolet, mała nasyconość.
func _bn_pal(world: String) -> Array:
	if BN_PAL.has(world):
		return BN_PAL[world]
	var r := RandomNumberGenerator.new()
	r.seed = absi(hash(world)) + 7
	var hue := 0.62 + r.randf() * 0.2
	var sat := r.randf_range(0.04, 0.3)
	var dark := r.randf() < 0.28
	var paper := Color.from_hsv(hue, sat * 0.7, r.randf_range(0.25, 0.34) if dark else r.randf_range(0.7, 0.9))
	var ink := Color.from_hsv(hue, sat * 0.5, r.randf_range(0.84, 0.94) if dark else r.randf_range(0.08, 0.2))
	var acc := Color.from_hsv(fmod(hue + r.randf_range(-0.03, 0.03), 1.0), minf(0.5, sat + 0.18), r.randf_range(0.5, 0.66))
	var light := Color.from_hsv(hue, sat * 0.4, 0.42 if dark else 0.95)
	return [paper.to_html(false), ink.to_html(false), acc.to_html(false), light.to_html(false)]


func _bn_layout(world: String, _h: int) -> Array:
	if BN_LAYOUT.has(world):
		return BN_LAYOUT[world]
	var r := RandomNumberGenerator.new()
	r.seed = absi(hash(world)) + 31
	return [r.randi() % 3, r.randi() % 4, r.randi() % 3, r.randi() % 4]


func _paint_banknote(img: Image, world: String, nominal: int, h: int) -> void:
	var pal: Array = _bn_pal(world)
	var paper := Color(pal[0])
	var ink := Color(pal[1])
	var acc := Color(pal[2])
	var light := Color(pal[3])
	if nominal >= 20:
		paper = paper.lerp(acc, 0.28)
	elif nominal >= 5:
		paper = paper.lerp(acc, 0.12)
	var lay: Array = _bn_layout(world, h)
	var layout: int = lay[0]
	var guil: int = lay[1]
	var border: int = lay[2]
	var medal: int = lay[3]
	# układ: 0 = rozeta z lewej, 1 = lustrzany, 2 = medalion z lewej
	var ros_x := 13
	var med_x := 32
	if layout == 1:
		ros_x = 51
	elif layout == 2:
		ros_x = 50
		med_x = 18
	R(img, ink, 0, 0, 64, 32)
	R(img, paper, 1, 1, 62, 30)
	# ramka
	R(img, acc, 3, 3, 58, 1)
	R(img, acc, 3, 28, 58, 1)
	R(img, acc, 3, 3, 1, 26)
	R(img, acc, 60, 3, 1, 26)
	if border == 1:
		R(img, shade(acc, -0.2), 5, 5, 54, 1)
		R(img, shade(acc, -0.2), 5, 26, 54, 1)
		R(img, shade(acc, -0.2), 5, 5, 1, 22)
		R(img, shade(acc, -0.2), 58, 5, 1, 22)
	elif border == 2:
		for c in [[3, 3], [60, 3], [3, 28], [60, 28]]:
			P(img, ink, [c[0] - 2, c[1], c[0], c[1] - 2, c[0] + 2, c[1], c[0], c[1] + 2])
			R(img, light, c[0], c[1], 1, 1)
	# gilosz
	for x in range(5, 59):
		var g := shade(acc, 0.25)
		match guil:
			0:
				R(img, g, x, 5 + roundi(sin(x * 0.7) * 1.0), 1, 1)
				R(img, g, x, 26 + roundi(sin(x * 0.7 + 1.5) * 1.0), 1, 1)
			1:
				var z := absi((x % 4) - 2) - 1
				R(img, g, x, 5 + z, 1, 1)
				R(img, g, x, 26 - z, 1, 1)
			2:
				if x % 2 == 0:
					R(img, g, x, 5 + roundi(sin(x * 0.45)), 1, 1)
					R(img, g, x, 26 + roundi(cos(x * 0.45)), 1, 1)
				if x % 3 == 0:
					R(img, shade(acc, -0.15), x, 6 + roundi(cos(x * 0.45)), 1, 1)
			3:
				if x % 4 == 1:
					P(img, g, [x - 1, 5, x, 4, x + 1, 5, x, 6])
					P(img, g, [x - 1, 26, x, 25, x + 1, 26, x, 27])
	# rozeta
	for rr in [6, 4, 2]:
		for i in 24:
			var a := float(i) / 24.0 * TAU
			R(img, acc if rr != 4 else shade(acc, 0.3), ros_x + roundi(cos(a) * rr), 16 + roundi(sin(a) * rr), 1, 1)
	# medalion: 0 elipsa, 1 romb, 2 ośmiokąt, 3 tarcza
	match medal:
		1:
			P(img, ink, [med_x - 11, 16, med_x, 4, med_x + 11, 16, med_x, 28])
			P(img, light, [med_x - 9, 16, med_x, 6, med_x + 9, 16, med_x, 26])
		2:
			P(img, ink, [med_x - 6, 5, med_x + 6, 5, med_x + 10, 10, med_x + 10, 22, med_x + 6, 27, med_x - 6, 27, med_x - 10, 22, med_x - 10, 10])
			P(img, light, [med_x - 5, 6, med_x + 5, 6, med_x + 9, 11, med_x + 9, 21, med_x + 5, 26, med_x - 5, 26, med_x - 9, 21, med_x - 9, 11])
		3:
			P(img, ink, [med_x - 10, 5, med_x + 10, 5, med_x + 10, 17, med_x, 28, med_x - 10, 17])
			P(img, light, [med_x - 9, 6, med_x + 9, 6, med_x + 9, 17, med_x, 26, med_x - 9, 17])
		_:
			E(img, ink, med_x, 16, 10, 11)
			E(img, light, med_x, 16, 9, 10)
	# motyw świata (rysowany wokół (32, 16) i przenoszony na medalion)
	var mot := new_img(64, 32)
	_bn_motif(mot, world, nominal, ink, acc, light)
	img.blend_rect(mot, Rect2i(21, 4, 23, 25), Vector2i(med_x - 11, 4))
	# nominały, napisy i numer seryjny: każdy układ ma swoje, nienakładające się miejsca
	var n := str(nominal)
	var sw := _txt_w(n)
	var big := new_img(sw, 5)
	_txt(big, n, 0, 0, ink)
	big.resize(big.get_width() * 2, 10, Image.INTERPOLATE_NEAREST)
	var bw := big.get_width()
	var big_pos := Vector2i(5, 6)
	var small_pos := [Vector2i(58 - sw, 6), Vector2i(6, 22)]
	var tx := 46
	var stripe := 42
	var rows := [12, 15]
	if layout == 1:
		big_pos = Vector2i(58 - bw, 6)
		small_pos = [Vector2i(6, 6), Vector2i(58 - sw, 22)]
		tx = 7
		stripe = 19
	elif layout == 2:
		big_pos = Vector2i(58 - bw, 6)
		small_pos = [Vector2i(58 - sw, 22)]
		tx = 34
		stripe = 30
		rows = [17]
	img.blend_rect(big, Rect2i(Vector2i.ZERO, big.get_size()), big_pos)
	for sp in small_pos:
		_txt(img, n, sp.x, sp.y, acc)
	for yy in rows:
		R(img, shade(ink, 0.35), tx, yy, 9, 1)
	var serial := "%03d" % (h % 1000)
	_txt(img, serial, tx, 21, shade(ink, 0.2))
	if nominal >= 20:
		# srebrny pasek zabezpieczający
		R(img, Color("#c9c6d6"), stripe, 1, 3, 30)
		for yy in range(2, 30, 4):
			R(img, Color("#f2f0f6"), stripe + 1, yy, 1, 1)


func _bn_motif(img: Image, world: String, nominal: int, ink: Color, acc: Color, light: Color = Color("#e6e0ef")) -> void:
	match world:
		"mosiadz":
			E(img, ink, 32, 16, 5, 5)
			for a in 8:
				var t := float(a) / 8.0 * TAU
				R(img, ink, 31 + roundi(cos(t) * 6), 15 + roundi(sin(t) * 6), 2, 2)
			E(img, acc, 32, 16, 2, 2)
		"czern1":
			R(img, ink, 31, 12, 2, 13)
			for b in [[29, 14, -1], [34, 13, 1], [28, 18, -1], [35, 18, 1]]:
				for i in 3:
					R(img, ink, b[0] + b[2] * i, b[1] - i, 1, 1)
			E(img, ink, 32, 9, 3, 2)
			R(img, Color("#e4dcff"), 32, 9, 1, 1)
		"szklo":
			for i in range(-6, 7):
				var yy := roundi(sqrt(maxf(0.0, 1.0 - float(i * i) / 40.0)) * 8)
				R(img, ink, 32 + i, 22 - yy, 1, 1)
			R(img, ink, 25, 22, 15, 1)
			for i in [-4, 0, 4]:
				R(img, acc, 32 + i, 16, 1, 6)
		"czern2":
			R(img, ink, 27, 9, 10, 7)
			P(img, ink, [26, 16, 38, 16, 32, 23])
			R(img, acc, 29, 11, 2, 2)
			R(img, acc, 33, 11, 2, 2)
		"zwykly":
			# zwyczajny dom, prawie jak twój: dach, okno, drzwi
			P(img, ink, [25, 16, 39, 16, 32, 9])
			R(img, ink, 27, 16, 11, 7)
			R(img, light, 28, 17, 9, 5)
			R(img, acc, 29, 18, 2, 2)
			R(img, ink, 34, 18, 2, 5)
			R(img, ink, 35, 10, 2, 4)
		"sol":
			# kryształ soli (sześcian) i łza jako miara wartości
			P(img, acc, [32, 8, 38, 11, 32, 14, 26, 11])
			P(img, ink, [26, 11, 32, 14, 32, 22, 26, 19])
			P(img, shade(ink, 0.35), [32, 14, 38, 11, 38, 19, 32, 22])
			R(img, light, 31, 11, 2, 1)
			R(img, acc, 39, 19, 1, 1)
			R(img, acc, 38, 20, 3, 2)
			R(img, acc, 39, 22, 1, 1)
		"przyplyw":
			# dzielnice do połowy pod wodą
			R(img, ink, 27, 9, 3, 9)
			R(img, ink, 31, 11, 3, 7)
			R(img, ink, 35, 8, 3, 10)
			R(img, light, 28, 11, 1, 1)
			R(img, light, 36, 10, 1, 1)
			for x in range(23, 42):
				R(img, acc, x, 18 + roundi(sin(x * 0.9)), 1, 1)
				R(img, ink, x, 21 + roundi(sin(x * 0.9 + 1.6)), 1, 1)
				if x % 2 == 0:
					R(img, acc, x, 24 + roundi(sin(x * 0.9 + 0.6)), 1, 1)
		"noc":
			# sierp księżyca i jedno małe słońce z opowieści
			E(img, ink, 31, 15, 6, 6)
			E(img, light, 34, 13, 5, 5)
			for s in [[37, 21], [26, 9], [39, 9], [25, 21]]:
				R(img, ink, s[0], s[1], 1, 1)
			E(img, acc, 37, 20, 1, 1)
		"archiwum":
			# szuflada kartoteki z fiszkami
			R(img, ink, 25, 9, 15, 14)
			R(img, light, 26, 10, 13, 12)
			for yy in [12, 14, 16]:
				R(img, acc, 28, yy, 9, 1)
			R(img, ink, 26, 18, 13, 1)
			R(img, ink, 31, 20, 3, 1)
			R(img, acc, 38, 7, 2, 4)
		"popiol":
			# złamana kolumna po wojnie, której nikt nie wygrał
			R(img, ink, 27, 10, 11, 2)
			R(img, ink, 29, 12, 6, 11)
			R(img, ink, 27, 23, 11, 1)
			for p in [[31, 13], [32, 15], [31, 17], [32, 19]]:
				R(img, light, p[0], p[1], 1, 1)
			R(img, ink, 36, 7, 3, 2)
			for p in [[26, 8], [39, 13], [25, 18], [40, 20]]:
				R(img, acc, p[0], p[1], 1, 1)
		"ul":
			# miasto piętrzące się bez końca: plaster komórek aż poza medalion
			for row in 7:
				var y := 23 - row * 3
				var cnt := 4 - int(row / 2)
				var x0 := 32 - cnt * 2 + (1 if row % 2 else 0)
				for c in cnt:
					R(img, ink, x0 + c * 4, y, 3, 2)
					R(img, acc, x0 + c * 4 + 1, y, 1, 1)
		"cisza":
			# zamknięte usta i palec: mówienie jest opodatkowane
			E(img, ink, 32, 18, 6, 2)
			R(img, light, 27, 18, 11, 1)
			R(img, acc, 31, 9, 2, 12)
			R(img, acc, 30, 9, 4, 2)
		"kosci":
			R(img, ink, 27, 11, 11, 11)
			R(img, Color("#e6e0ef"), 28, 12, 9, 9)
			var pips: int = {1: 1, 5: 5}.get(nominal, 6)
			for p in PIPS[pips]:
				R(img, ink, 29 + p[0] * 3, 13 + p[1] * 3, 2, 2)
		_:
			_bn_glyph(img, world, ink, acc, light)


## Znak dalekiego świata: symetryczny glif z hash(world), za każdym razem ten sam.
func _bn_glyph(img: Image, world: String, ink: Color, acc: Color, light: Color) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = absi(hash(world)) + 101
	var rows := 11
	var grid := []
	for y in rows:
		var row := []
		for x in 5:
			var p := 0.5 if x > 0 else 0.35
			row.append(r.randf() < p)
		grid.append(row)
	# żeby glif nie był pusty ani pełny
	grid[5][2] = true
	grid[0][4] = false
	for y in rows:
		for x in 5:
			if grid[y][x]:
				var col := acc if (x + y) % 5 == 0 else ink
				R(img, col, 32 - x, 11 + y, 1, 1)
				R(img, col, 32 + x, 11 + y, 1, 1)
	if r.randf() < 0.5:
		for i in 16:
			var a := float(i) / 16.0 * TAU
			R(img, shade(acc, 0.2), 32 + roundi(cos(a) * 8), 16 + roundi(sin(a) * 8), 1, 1)
	R(img, light, 32, 16, 1, 1)


# =====================================================================
# Miniatura przystanku (Kolekcja w lobby): ten sam świat i peron, co w grze
# =====================================================================

const THUMB_SUN := {"mosiadz": [0.78, 0.2], "szklo": [0.72, 0.18], "czern2": [0.75, 0.22], "kosci": [0.7, 0.24], "czern1": [0.8, 0.2]}


func station_thumb(world: String, w: int = 192, h: int = 108) -> Texture2D:
	return _cached("st%s|%d|%d" % [world, w, h], func(): return _station_image(world, w, h))


func _station_image(world: String, w: int, h: int) -> Image:
	var key := world if ArtScript.WORLD_DEF.has(world) else "mosiadz"
	var def: Dictionary = ArtScript.WORLD_DEF[key]
	var art = ArtScript.new()
	var sh: int = ArtScript.SH
	var l := {"far": new_img(480, sh), "mid": new_img(480, sh), "near": new_img(480, sh), "lights": new_img(480, sh)}
	var r := RandomNumberGenerator.new()
	r.seed = key.length() * 977 + key.unicode_at(0)
	art.call("_paint_" + key, l, r)
	var plat := new_img(480, sh)
	art._paint_platform(plat, key)
	var full := new_img(480, sh)
	var top := Color(def.day[0])
	var bottom := Color(def.day[1])
	for y in sh:
		var t := roundf(float(y) / sh * 9.0) / 9.0
		R(full, top.lerp(bottom, t), 0, y, 480, 1)
	# kadr wokół tablicy z nazwą przystanku (jak z okna stojącego pociągu)
	var cw := mini(480, int(round(sh * float(w) / float(h))))
	var cx0 := clampi(ArtScript.CENTERS[1] - cw / 2, 0, 480 - cw)
	# słońce albo księżyc (Kości: rozbite słońce z odłamkami)
	var pos: Array = THUMB_SUN.get(key, [0.75, 0.2])
	var sx := cx0 + int(cw * float(pos[0]))
	var sy := int(sh * float(pos[1]))
	if String(def.sun) != "":
		var c := Color(def.sun)
		E(full, Color(c.r, c.g, c.b, 0.15), sx, sy, 12, 12)
		E(full, c, sx, sy, 9, 9)
		if bool(def.get("broken", false)):
			var dark := Color(def.day[0])
			P(full, dark, [sx + 1, sy - 11, sx + 11, sy - 11, sx + 11, sy, sx + 4, sy - 1])
			P(full, dark, [sx - 11, sy + 3, sx - 2, sy + 5, sx - 4, sy + 11, sx - 11, sy + 11])
			for p in [[0, 0], [1, 1], [2, 2], [-1, 1], [-2, 2], [1, -1], [2, -2], [-1, -1], [-2, -2], [0, 2], [0, 3]]:
				R(full, dark, sx + p[0], sy + p[1], 1, 1)
			for f in [[14, -9, 4, 3], [10, -15, 3, 2], [-15, 7, 3, 3], [-9, 14, 2, 2]]:
				R(full, c, sx + f[0], sy + f[1], f[2], f[3])
	elif String(def.moon) != "":
		E(full, Color(def.moon), sx, sy, 6, 6)
	for k in ["far", "mid", "near"]:
		full.blend_rect(l[k], Rect2i(0, 0, 480, sh), Vector2i.ZERO)
	full.blend_rect(plat, Rect2i(0, 0, 480, sh), Vector2i.ZERO)
	# charakterystyczne drobiazgi z tła (oczy w Bezimiennej, popiół w Odwrotnej, iskry w Kościach...)
	var fx := RandomNumberGenerator.new()
	fx.seed = 4242 + key.unicode_at(0)
	match String(def.fx):
		"eyes":
			for i in 6:
				var ex := cx0 + 10 + fx.randi() % maxi(1, cw - 20)
				var ey := 50 + fx.randi() % 40
				R(full, Color("#ebe8ef"), ex, ey, 1, 1)
				R(full, Color("#ebe8ef"), ex + 4, ey, 1, 1)
		"ash":
			for i in 40:
				R(full, Color("#252426"), cx0 + fx.randi() % cw, fx.randi() % (sh - 20), 1 + fx.randi() % 2, 1)
		"embers":
			for i in 30:
				R(full, Color("#c293ff") if i % 3 else Color("#d1adff"), cx0 + fx.randi() % cw, fx.randi() % (sh - 20), 1, 1 + fx.randi() % 2)
		"glint":
			for i in 5:
				var gx := cx0 + 6 + fx.randi() % maxi(1, cw - 12)
				var gy := 8 + fx.randi() % 60
				R(full, Color.WHITE, gx, gy - 2, 1, 5)
				R(full, Color.WHITE, gx - 2, gy, 5, 1)
		"steam":
			for i in 7:
				var px := cx0 + fx.randi() % cw
				var py := 20 + fx.randi() % 50
				var rr := 2 + fx.randi() % 4
				R(full, Color(0.91, 0.89, 0.94, 0.35), px - rr, py - (rr >> 1), rr * 2, rr)
				R(full, Color(0.91, 0.89, 0.94, 0.35), px - (rr >> 1), py - rr, rr, rr * 2)
	var crop := full.get_region(Rect2i(cx0, 0, cw, sh))
	crop.resize(w, h, Image.INTERPOLATE_NEAREST)
	# rama okna wagonu
	var frame := Color("#17141f")
	var line := Color("#6b46b0")
	R(crop, frame, 0, 0, w, 3)
	R(crop, frame, 0, h - 3, w, 3)
	R(crop, frame, 0, 0, 3, h)
	R(crop, frame, w - 3, 0, 3, h)
	R(crop, line, 3, 3, w - 6, 1)
	R(crop, line, 3, h - 4, w - 6, 1)
	R(crop, line, 3, 3, 1, h - 6)
	R(crop, line, w - 4, 3, 1, h - 6)
	return crop


# ---------- style epok (Prompt 7): gotyk, barok, punk, lata 50./70./90., przyszłość, obcy, niedźwiedzi polar ----------

const ERA_INK := Color("#141217")
const ERA_WHITE := Color("#e7e4ed")
const ERA_WHITE_D := Color("#b9b4bf")
const ERA_VIOLET := Color("#5e2f80")
const ERA_SILVER := Color("#cfcbd6")
const ERA_SILVER_D := Color("#8c8e99")
const FUR := Color("#5b5459")
const FUR_D := Color("#3e383d")
const FUR_L := Color("#7d757b")
const WATCH := Color("#f4efff")


## Dodatki na głowie w wagonie. view: F (przód / 3/4), B (tył), P (profil w prawo).
func _era_head(img: Image, L: Dictionary, g: Dictionary, view: String) -> void:
	var era := _li(L, "era")
	if era <= 0:
		return
	var cx: int = g.cx
	var ht: int = g.ht
	var hc: Color = g.hc
	var back := view == "B"
	var prof := view == "P"
	var alt := _li(L, "skin") % 2 == 0
	match era:
		1:
			if alt:
				R(img, ERA_INK, cx - 9, ht, 19, 2)
				R(img, ERA_INK, cx - 5, ht - 6, 11, 6)
				R(img, ERA_VIOLET, cx - 5, ht - 2, 11, 1)
			else:
				R(img, ERA_INK, cx - 6, ht - 1, 13, 2)
				var x := cx - 5
				while x <= cx + 5:
					R(img, LAMPA, x, ht - 1, 1, 1)
					x += 3
		2:
			R(img, ERA_WHITE, cx - 6, ht - 4, 13, 4)
			R(img, ERA_WHITE_D, cx - 6, ht - 1, 13, 1)
			R(img, ERA_WHITE, cx - 8, ht + 1, 3, 8)
			if not prof:
				R(img, ERA_WHITE, cx + 6, ht + 1, 3, 8)
			var y := ht + 2
			while y < ht + 9:
				R(img, ERA_WHITE_D, cx - 8, y, 2, 1)
				if not prof:
					R(img, ERA_WHITE_D, cx + 7, y, 2, 1)
				y += 2
			if back:
				R(img, ERA_WHITE, cx - 3, ht, 7, 10)
				R(img, ERA_VIOLET, cx - 2, ht + 9, 5, 2)
		3:
			var hs := [3, 5, 7, 5, 3]
			for i in 5:
				var h: int = hs[i]
				R(img, hc, cx - 4 + i * 2, ht - h, 1, h)
			if not back and not prof:
				R(img, LAMPA, cx + 5, ht + 7, 1, 1)
		4:
			if String(L.get("gender", "m")) == "f":
				R(img, Color("#c095dc"), cx + 2, ht - 2, 5, 2)
				R(img, Color("#8f6fc0"), cx + 4, ht - 2, 1, 2)
			else:
				R(img, hc, cx - 5, ht - 4, 9, 4)
				R(img, shade(hc, 0.25), cx - 4, ht - 4, 6, 1)
		5:
			R(img, hc, cx - 8, ht - 6, 17, 7)
			R(img, hc, cx - 9, ht - 3, 19, 4)
			if back:
				R(img, hc, cx - 9, ht, 19, 10)
			else:
				R(img, hc, cx - 9, ht + 1, 4, 7)
				if not prof:
					R(img, hc, cx + 6, ht + 1, 4, 7)
			R(img, Color("#8f78b8"), cx - 8, ht - 1, 17, 1)
		6:
			var cc: Color = TOP[(_li(L, "top") + 2) % 8]
			R(img, cc, cx - 6, ht - 3, 13, 4)
			R(img, shade(cc, -0.3), cx - 6, ht, 13, 1)
			if back:
				R(img, shade(cc, -0.3), cx - 4, ht + 1, 9, 2)
			elif prof:
				R(img, shade(cc, -0.3), cx - 10, ht, 5, 2)
			else:
				R(img, g.hc, cx - 1, ht - 1, 3, 1)
		7:
			R(img, ERA_SILVER, cx - 6, ht - 3, 13, 4)
			R(img, ERA_SILVER_D, cx - 6, ht, 13, 1)
			R(img, ERA_INK, cx, ht - 9, 1, 6)
			R(img, LAMPA, cx - 1, ht - 11, 3, 2)
			if alt:
				R(img, ERA_INK, cx + 3, ht - 6, 1, 3)
				R(img, LAMPA, cx + 3, ht - 7, 2, 1)
		8:
			R(img, LAMPA, cx - 5, ht - 8, 11, 1)
			R(img, LAMPA, cx - 5, ht - 6, 11, 1)
			R(img, LAMPA, cx - 6, ht - 7, 1, 1)
			R(img, LAMPA, cx + 6, ht - 7, 1, 1)
			if not back and not prof:
				R(img, LAMPA, cx, ht + 2, 1, 1)
		9:
			R(img, FUR, cx - 7, ht - 3, 15, 5)
			R(img, FUR, cx - 6, ht - 6, 3, 3)
			R(img, FUR, cx + 4, ht - 6, 3, 3)
			R(img, FUR_D, cx - 5, ht - 5, 1, 1)
			R(img, FUR_D, cx + 5, ht - 5, 1, 1)
			if back:
				R(img, FUR, cx - 7, ht, 15, 12)
			else:
				R(img, FUR, cx - 7, ht + 2, 2, 10)
				if not prof:
					R(img, FUR, cx + 6, ht + 2, 2, 10)
			var x2 := cx - 6
			while x2 <= cx + 6:
				R(img, FUR_L, x2, ht - 2, 1, 1)
				x2 += 3


## Wzór na tułowiu w wagonie (side = profil).
func _era_torso(img: Image, L: Dictionary, g: Dictionary, side: bool) -> void:
	var era := _li(L, "era")
	if era <= 0:
		return
	var cx: int = g.cx
	var tt: int = g.tt
	var tb: int = g.tb
	var tH: int = g.tH
	var w: int = (7 if g.f else 8) if side else int(g.half) * 2 + 1
	var x0: int = cx - 3 if side else cx - int(g.half)
	match era:
		1:
			var y := tt + 3
			while y < tb - 1:
				R(img, LAMPA, cx - 1 if not side else cx + 1, y, 1, 1)
				R(img, LAMPA, cx + 1 if not side else cx + 2, y + 1, 1, 1)
				y += 2
			R(img, ERA_VIOLET, cx - 3 if not side else cx, tt - 1, 7 if not side else 4, 2)
		2:
			R(img, ERA_WHITE, x0 - 1, tt - 1, w + 2, 2)
			var x := x0
			while x < x0 + w:
				R(img, ERA_WHITE_D, x, tt, 1, 1)
				x += 2
			var y2 := tt + 3
			while y2 < tb - 1:
				R(img, ERA_WHITE, cx if not side else x0 + w - 2, y2, 1, 1)
				y2 += 3
		3:
			var x3 := x0
			while x3 < x0 + w:
				R(img, Color("#e2dfe6"), x3, tt + 1, 1, 1)
				x3 += 2
			for i in tH - 4:
				R(img, ERA_SILVER_D, (cx - 2 if not side else cx) + i / 4, tt + 3 + i, 1, 1)
		4:
			var y4 := tt + 2
			while y4 < tb - 1:
				var x4 := x0 + 1 + (((y4 - tt) / 3) % 2)
				while x4 < x0 + w - 1:
					R(img, ERA_WHITE, x4, y4, 1, 1)
					x4 += 3
				y4 += 3
			if not side:
				R(img, ERA_WHITE, cx - 3, tt, 2, 2)
				R(img, ERA_WHITE, cx + 2, tt, 2, 2)
		5:
			var band: Color = TOP[(_li(L, "top") + 3) % 8]
			if side:
				R(img, ERA_WHITE, cx + 1, tt, 3, 2)
				R(img, band, cx, tt + 3, 2, tH - 3)
			else:
				R(img, ERA_WHITE, cx - 4, tt, 3, 2)
				R(img, ERA_WHITE, cx - 5, tt + 2, 2, 1)
				R(img, ERA_WHITE, cx + 2, tt, 3, 2)
				R(img, ERA_WHITE, cx + 4, tt + 2, 2, 1)
				R(img, band, cx - 1, tt + 3, 3, tH - 3)
		6:
			var y6 := tt + 1
			while y6 < tb:
				R(img, g.topD, x0, y6, w, 1)
				y6 += 3
			var x6 := x0 + 1
			while x6 < x0 + w:
				R(img, g.topD, x6, tt, 1, tH)
				x6 += 3
		7:
			R(img, g.topL, x0 - 2, tt, 3, 3)
			if not side:
				R(img, g.topL, x0 + w - 1, tt, 3, 3)
			for i in tH - 2:
				R(img, LAMPA, x0 + 1 + (i * maxi(1, w - 3)) / maxi(1, tH - 2), tt + 1 + i, 1, 1)
		8:
			var other: Color = TOP[(_li(L, "top") + 4) % 8]
			if side:
				R(img, other, x0, tt + 1, 3, tH - 1)
			else:
				R(img, other, cx + 1, tt + 1, int(g.half), tH - 1)
			R(img, LAMPA, cx - 3, tt + 5, 1, 1)
			R(img, LAMPA, cx - 2, tt + 6, 1, 1)
		9:
			R(img, FUR, x0 - 1, tt, w + 2, tH)
			R(img, FUR_D, x0 - 1, tt, 1, tH)
			var y9 := tt + 1
			while y9 < tb:
				var x9 := x0 + ((y9 - tt) % 2)
				while x9 < x0 + w:
					R(img, FUR_L, x9, y9, 1, 1)
					x9 += 3
				y9 += 2
			if not side:
				R(img, ERA_SILVER, cx - 3, tt + 4, 4, 1)
				R(img, WATCH, cx - 4, tt + 5, 2, 2)
			else:
				R(img, WATCH, cx + 2, tt + 5, 2, 2)


## Portret (popiersie 40×40): part = torso | head.
func _era_bust(g0: Image, L: Dictionary, part: String, ht: int, sh: int) -> void:
	var era := _li(L, "era")
	if era <= 0:
		return
	var cx := 20
	var hc := _hair_color(L)
	var top: Color = TOP[clampi(_li(L, "top"), 0, 7)]
	var topD := shade(top, -0.3)
	var topL := shade(top, 0.24)
	var alt := _li(L, "skin") % 2 == 0
	if part == "torso":
		match era:
			1:
				R(g0, ERA_VIOLET, cx - 5, 29, 10, 3)
				var y := 33
				while y < 40:
					R(g0, LAMPA, cx - 2, y, 1, 1)
					R(g0, LAMPA, cx + 1, y + 1, 1, 1)
					y += 2
			2:
				R(g0, ERA_WHITE, cx - 10, 29, 20, 4)
				var x := cx - 10
				while x < cx + 10:
					R(g0, ERA_WHITE_D, x, 30, 1, 2)
					x += 2
				R(g0, ERA_WHITE, cx, 35, 1, 1)
				R(g0, ERA_WHITE, cx, 38, 1, 1)
			3:
				var x3 := cx - sh + 1
				while x3 < cx + sh - 1:
					R(g0, Color("#e2dfe6"), x3, 33, 1, 1)
					x3 += 3
				for i in 6:
					R(g0, ERA_SILVER_D, cx - 3 + i, 34 + i, 1, 1)
			4:
				var y4 := 33
				while y4 < 40:
					var x4 := cx - sh + 1 + (((y4 - 33) / 3) % 2) * 2
					while x4 < cx + sh - 1:
						R(g0, ERA_WHITE, x4, y4, 1, 1)
						x4 += 4
					y4 += 3
				R(g0, ERA_WHITE, cx - 5, 31, 3, 2)
				R(g0, ERA_WHITE, cx + 2, 31, 3, 2)
			5:
				P(g0, ERA_WHITE, [cx - 2, 31, cx - 9, 31, cx - 6, 37])
				P(g0, ERA_WHITE, [cx + 2, 31, cx + 9, 31, cx + 6, 37])
				R(g0, TOP[(_li(L, "top") + 3) % 8], cx - 1, 33, 3, 7)
			6:
				var y6 := 33
				while y6 < 40:
					R(g0, topD, cx - sh, y6, sh * 2, 1)
					y6 += 3
				var x6 := cx - sh + 1
				while x6 < cx + sh:
					R(g0, topD, x6, 32, 1, 8)
					x6 += 4
			7:
				R(g0, topL, cx - sh - 1, 31, 6, 4)
				R(g0, topL, cx + sh - 5, 31, 6, 4)
				for i in 8:
					R(g0, LAMPA, cx - 7 + i * 2, 32 + i, 1, 1)
			8:
				R(g0, TOP[(_li(L, "top") + 4) % 8], cx + 1, 33, sh - 1, 7)
				R(g0, LAMPA, cx - 6, 36, 1, 1)
				R(g0, LAMPA, cx - 5, 37, 1, 1)
			9:
				R(g0, FUR, cx - sh - 2, 30, sh * 2 + 4, 10)
				var y9 := 31
				while y9 < 40:
					var x9 := cx - sh - 1 + ((y9 - 31) % 2)
					while x9 < cx + sh + 2:
						R(g0, FUR_L, x9, y9, 1, 1)
						x9 += 3
					y9 += 2
				R(g0, ERA_SILVER, cx - 9, 34, 5, 1)
				R(g0, WATCH, cx - 10, 35, 3, 3)
				R(g0, Color.WHITE, cx - 10, 35, 1, 1)
		return
	match era:
		1:
			if alt:
				R(g0, ERA_INK, cx - 14, ht - 1, 28, 3)
				R(g0, ERA_INK, cx - 8, maxi(0, ht - 9), 16, ht - 1 - maxi(0, ht - 9))
				R(g0, ERA_VIOLET, cx - 8, ht - 3, 16, 2)
			else:
				R(g0, ERA_INK, cx - 10, ht - 2, 20, 2)
				var x := cx - 9
				while x <= cx + 9:
					R(g0, LAMPA, x, ht - 2, 1, 1)
					x += 3
		2:
			R(g0, ERA_WHITE, cx - 11, maxi(0, ht - 6), 22, 7)
			R(g0, ERA_WHITE, cx - 13, ht + 1, 5, 16)
			R(g0, ERA_WHITE, cx + 8, ht + 1, 5, 16)
			var y := ht + 2
			while y < ht + 17:
				R(g0, ERA_WHITE_D, cx - 12, y, 3, 1)
				R(g0, ERA_WHITE_D, cx + 9, y, 3, 1)
				y += 3
		3:
			var hs := [5, 8, 10, 8, 5]
			for i in 5:
				var h: int = hs[i]
				var top_y := maxi(0, ht - h)
				R(g0, hc, cx - 7 + i * 3, top_y, 2, ht - top_y + 1)
			R(g0, LAMPA, cx + 9, ht + 12, 1, 2)
		4:
			if String(L.get("gender", "m")) == "f":
				R(g0, Color("#c095dc"), cx + 3, maxi(0, ht - 4), 8, 4)
				R(g0, Color("#8f6fc0"), cx + 6, maxi(0, ht - 3), 2, 2)
			else:
				R(g0, hc, cx - 9, maxi(0, ht - 6), 16, 6)
				R(g0, shade(hc, 0.25), cx - 7, maxi(0, ht - 6), 10, 1)
		5:
			R(g0, hc, cx - 14, maxi(0, ht - 8), 28, ht + 1 - maxi(0, ht - 8))
			R(g0, hc, cx - 15, ht, 6, 14)
			R(g0, hc, cx + 9, ht, 6, 14)
			R(g0, Color("#8f78b8"), cx - 13, ht - 1, 26, 2)
		6:
			var cc: Color = TOP[(_li(L, "top") + 2) % 8]
			R(g0, cc, cx - 10, maxi(0, ht - 4), 20, 6)
			R(g0, shade(cc, -0.3), cx - 10, ht + 1, 20, 1)
			R(g0, hc, cx - 2, ht, 4, 1)
		7:
			R(g0, ERA_SILVER, cx - 10, maxi(0, ht - 4), 20, 6)
			R(g0, ERA_SILVER_D, cx - 10, ht + 1, 20, 1)
			R(g0, ERA_INK, cx, maxi(0, ht - 13), 1, 9)
			R(g0, LAMPA, cx - 2, maxi(0, ht - 15), 4, 3)
			if alt:
				R(g0, ERA_INK, cx + 6, maxi(0, ht - 9), 1, 5)
				R(g0, LAMPA, cx + 6, maxi(0, ht - 10), 3, 2)
		8:
			var hy := maxi(1, ht - 7)
			R(g0, LAMPA, cx - 8, hy - 1, 16, 1)
			R(g0, LAMPA, cx - 8, hy + 2, 16, 1)
			R(g0, LAMPA, cx - 9, hy, 1, 2)
			R(g0, LAMPA, cx + 8, hy, 1, 2)
			R(g0, LAMPA, cx - 1, ht + 3, 2, 2)
		9:
			R(g0, FUR, cx - 12, maxi(0, ht - 5), 24, 8)
			R(g0, FUR, cx - 12, ht + 3, 4, 22)
			R(g0, FUR, cx + 8, ht + 3, 4, 22)
			R(g0, FUR, cx - 11, maxi(0, ht - 9), 5, 5)
			R(g0, FUR, cx + 6, maxi(0, ht - 9), 5, 5)
			R(g0, FUR_D, cx - 10, maxi(0, ht - 8), 3, 3)
			R(g0, FUR_D, cx + 7, maxi(0, ht - 8), 3, 3)
			var x9 := cx - 11
			while x9 <= cx + 11:
				R(g0, FUR_L, x9, ht + 1, 1, 1)
				x9 += 3


## Gwiazdka przydatnego pasażera na liście daniny.
func star_tex() -> Texture2D:
	return _cached("star", func():
		var img := new_img(9, 9)
		var c := Color("#efe6ff")
		var d := Color("#9a78c0")
		R(img, c, 4, 0, 1, 3)
		R(img, c, 0, 3, 9, 1)
		R(img, c, 1, 4, 7, 1)
		R(img, c, 2, 5, 5, 1)
		R(img, c, 2, 6, 2, 1)
		R(img, c, 5, 6, 2, 1)
		R(img, c, 1, 7, 2, 1)
		R(img, c, 6, 7, 2, 1)
		R(img, d, 4, 4, 1, 1)
		return img)
