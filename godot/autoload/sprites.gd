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
	"okladka": "ksiazka", "prasa": "plyty", "sol": "kanapka", "pieprz": "kanapka", "ryz": "kanapka", "kawa": "kanapka", "makaron": "kanapka", "maka": "kanapka",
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
	"reka": ["................", ".....H.H........", "....HsHsH.H.....", "....HsHsHsH.....", "....HsssssH.H...", "....HssssSHsH...",
		"....HsssssssH...", ".....HssssSH....", ".....HsssSH.....", ".....HsssSH.....", ".....HsssSH.....", ".....HsssSH.....",
		".....HsssSH.....", ".....HHHHHH.....", "................", "................"],
	"noga": ["................", "....HHHHHH......", "....HsssSH......", "....HsssSH......", "....HsssSH......", "....HsssSH......",
		"....HsssSH......", "....HsssSH......", "....HsssSH......", "....HssssH......", "....HsssssHHH...", "....HsssssssSH..",
		"....HSSSSSSSSH..", "....HHHHHHHHHH..", "................", "................"],
	"butelka": ["................", "......kk........", "......kok.......", "......knk.......", "......knk.......", ".....kNnnk......",
		"....kNnnnnk.....", "....kNWnnnk.....", "....kNWnnnk.....", "....kNnnnnk.....", "....kNnnnnk.....", "....kNnnnnk.....",
		"....kkkkkkk.....", "................", "................", "................"],
	"pt": ["................", ".......y........", "......yYy.......", "......yYy.......", "..yyyyyYyyyyy...", "...yYYYYYYYy....",
		"....yYYYYYy.....", ".....yYYYy......", "....yYyyyYy.....", "....yYy.yYy.....", "...yy.....yy....", "................",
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


# ---------------------------------------------------------------- banknoty kolekcjonerskie
## Autorka (SCHEMATY.md pkt 9; 25 grudnia): banknot ma tylko wygląd z jej list (kształt; na środku rzecz z nazwy waluty
## albo twarz, a prawdziwe waluty znak waluty i liczbę; kolor pasujący do słowa albo gradient; ramka; wzór w tle;
## nominał; stan), bez historii i bez opisów. Banknot to słownik z Cond (banknote_list, banknote_get, pickup.bn,
## own_banknote): {cur, words, real, shape, center ("thing:<słowo>" | "face" | "sign"), color ("<kolor>" |
## "gradient:<kolor>|<kolor>" | "gradient:<kolor>|ciemny"), frame, pattern, nom, state}. Własny banknot nie ma waluty
## ani nominału. Nieznana wartość (autorka dopisze pozycję do listy) rysuje się zastępczo: prostokąt, szary, bez wzoru,
## bez ramki, bez stanu, romb na środku. Kolory banknotów to wyjątek od palety gry (lista autorki).

## Rozmiar bazowy dużego banknotu (piksele gry, proporcje 2:1). Większe obrazki to powiększenie bez wygładzania
## (najładniej przy wielokrotności: 160, 240, 320); mniejsze od BN_SMALL rysują się prościej (podłoga wagonu).
const BN_BW := 80
const BN_BH := 40
const BN_SMALL := 60
## Kolory z nazw: [tło, wzór w tle, linie (ramka, obwódka medalionu)]. Nieznana nazwa: szary.
const BN_COLORS := {
	"złoty": ["#d9b553", "#c09a3c", "#6b4c12"],
	"zielony": ["#7cb366", "#62994f", "#24481e"],
	"niebieski": ["#6f95d8", "#587cc2", "#1b3366"],
	"czerwono-biały": ["#efe8e6", "#d8574f", "#b02d27"],
	"fioletowy": ["#9c7dcc", "#8264b5", "#35205a"],
	"biało-niebieski": ["#e8eef8", "#a7c0e8", "#3c66b0"],
	"morski": ["#4ea7a1", "#3a8c87", "#0f3f3c"],
	"czerwony": ["#d24c42", "#b5392f", "#4d110c"],
	"bordowy": ["#8f2f3e", "#a3404f", "#f0c9cf"],
	"brązowo-zielony": ["#a58055", "#74954f", "#3a2914"],
	"czarno-biały": ["#ececec", "#3a3a3a", "#141414"],
	"kość słoniowa": ["#f0e6cc", "#ddd0ad", "#5c4f36"],
	"rudy": ["#d67d33", "#ba6326", "#4a2208"],
	"miedziany": ["#be6f40", "#a3592e", "#3f1b08"],
	"różowy": ["#eb9dbc", "#d881a5", "#6a1f40"],
	"brązowy": ["#a67a52", "#8d6340", "#2e1c0c"],
	"ciemny": ["#3d3944", "#4d4856", "#d6d0de"],
	"szary": ["#a5a4ac", "#908f98", "#2e2d33"],
}
## Rzeczy na środek (pole thing waluty autorki), 13×13 (kość 12×12): k linia, m tło banknotu, d wzór, l jasny.
const BN_THINGS := {
	"płatek śniegu": [
		"......k......", ".....kkk.....", ".k....k....k.", "kk....k....kk", "..kk..k..kk..", "....kkkkk....", "kkkkkklkkkkkk",
		"....kkkkk....", "..kk..k..kk..", "kk....k....kk", ".k....k....k.", ".....kkk.....", "......k......"],
	"koniczyna": [
		".....kkk.....", "....kmmmk....", "....kmlmk....", "....kmmmk....", ".kkk.kmk.kkk.", "kmmmk.k.kmmmk", "kmlmmkkkmmlmk",
		"kmmmk.k.kmmmk", ".kkk..k..kkk.", "......k......", ".......k.....", ".......k.....", "........k...."],
	"ryba": [
		".............", ".............", "...kkkkk.....", ".kkmmmmmk...k", "kmmmmdmmmk.kk", "kmkmmdmmmmkmk", "kmmmmdmmmmkmk",
		"kmmmmdmmmk.kk", ".kkmmmmmk...k", "...kkkkk.....", ".............", ".............", "............."],
	"runa": [
		"....kk.......", "....kk.....kk", "....kk...kk..", "....kk.kk....", "....kkkk...kk", "....kk...kk..", "....kk.kk....",
		"....kkkk.....", "....kk.......", "....kk.......", "....kk.......", "....kk.......", "....kk......."],
	"serce": [
		".............", "..kkk...kkk..", ".kmmmk.kmmmk.", "kmlmmmkmmmmmk", "kmlmmmmmmmmmk", "kmmmmmmmmmmmk", ".kmmmmmmmmmk.",
		"..kmmmmmmmk..", "...kmmmmmk...", "....kmmmk....", ".....kmk.....", "......k......", "............."],
	"liść dębu": [
		".....kkk.....", "....kmmmk....", "..kk.kmk.kk..", ".kmmkmkmkmmk.", ".kmmmmkmmmmk.", "..kkmmkmmkk..", ".kmmmmkmmmmk.",
		"kmmmmmkmmmmmk", ".kkmmmkmmmkk.", "...kmmkmmk...", "....kkkkk....", "......k......", "......k......"],
	"korona": [
		".............", ".k....k....k.", "klk..klk..klk", ".k....k....k.", ".kk..kmk..kk.", ".kmk.kmk.kmk.", ".kmmkmmmkmmk.",
		".kmmmmmmmmmk.", ".kmmmmmmmmmk.", ".kkkkkkkkkkk.", ".kmlmmlmmlmk.", ".kkkkkkkkkkk.", "............."],
	"kość do gry": [
		".kkkkkkkkkk.", "kmmmmmmmmmmk", "kmkkmmmmkkmk", "kmkkmmmmkkmk", "kmmmmmmmmmmk", "kmmmmkkmmmmk", "kmmmmkkmmmmk",
		"kmmmmmmmmmmk", "kmkkmmmmkkmk", "kmkkmmmmkkmk", "kmmmmmmmmmmk", ".kkkkkkkkkk."],
	"lis": [
		"k...........k", "kk.........kk", "kmk.......kmk", "kmmk.....kmmk", "kmmmkkkkkmmmk", "kmmmmmmmmmmmk", "kmkkmmmmmkkmk",
		".kmmmmmmmmmk.", ".kllmmmmmllk.", "..kllmmmllk..", "...klllllk...", "....klllk....", ".....kkk....."],
	"orzech": [
		"......k......", ".....kkk.....", "...kkmkmkk...", "..kmmmkmmmk..", ".kmmdmkmdmmk.", ".kmdmmkmmdmk.", "kmmmdmkmdmmmk",
		"kmdmmmkmmmdmk", "kmmdmmkmmdmmk", ".kmmdmkmdmmk.", ".kmmmmkmmmmk.", "..kkmmkmmkk..", "....kkkkk...."],
	"ziemniak": [
		".............", ".............", "...kkkk......", "..kmmmmkkk...", ".kmmkmmmmmkk.", "kmlmmmmmmmmmk", "kmmmmmmkmmmmk",
		"kmmmmmmmmmmk.", ".kmkmmmmmkmk.", "..kmmmmmmmmk.", "...kkkmmmkk..", "......kkk....", "............."],
}
## Postacie mityczne na środek banknotu, 21×21: k linia, m kolor banknotu, d wzór, l jasny.
const BN_MYTHS := {
	"minotaur": [
		"k...................k", "kk.................kk", "kmk...............kmk", "kmmk....kkkkk....kmmk", ".kmmkkkkmmmmmkkkkmmk.",
		"..kmmmmmmmmmmmmmmmk..", "...kkkmmmmmmmmmkkk...", ".kkkmmmmmmmmmmmmmkkk.", "kmmdkmmmmmmmmmmmkdmmk", ".kkkkmkkmmmmmkkmkkkk.",
		"....kmklkmmmklkmk....", "....kmkkmmmmmkkmk....", ".....kmmmmmmmmmk.....", ".....kmmmmmmmmmk.....", "......kmmmmmmmk......",
		"......kdddddddk......", ".....kddkdddkddk.....", ".....kdddddddddk.....", "......kdkkkkkdk......", ".......kdddddk.......",
		"........kkkkk........"],
	"smok": [
		"..k...............k..", "..kk.............kk..", "..kmk.....k.....kmk..", "...kmk...kmk...kmk...", "k..kmmkkkmmmkkkmmk..k",
		"kk..kmmmmmmmmmmmk..kk", "kmk.kmddmmmmmddmk.kmk", "kmmkmmmddmmmddmmmkmmk", ".kmmmkkkmmmmmkkkmmmk.", "..kmmkllkmmmkllkmmk..",
		"...kmmkkkmmmkkkmmk...", "...kdmmmmmmmmmmmdk...", "....kdmmmmmmmmmdk....", "....kdmmmmmmmmmdk....", ".....kmmkmmmkmmk.....",
		".....kmmmmmmmmmk.....", ".....kkmmmmmmmkk.....", "......klklklklk......", "......kkkkkkkkk......", ".......kdddddk.......",
		"........kkkkk........"],
	"feniks": [
		"..........k..........", "k........kmk........k", "kk......kmmmk......kk", "kmk.....kmkmk.....kmk", "kmmk....kmmmk....kmmk",
		"kmdmk....kmk....kmdmk", "kmmdmkkkkmmmkkkkmdmmk", ".kmmdmmmmmmmmmmmdmmk.", ".kdmmdmmdddddmmdmmdk.", "..kmdmmmmdmdmmmmdmk..",
		"..kkmmdmmmdmmmdmmkk..", "...kkmmmmdmdmmmmkk...", "....kkkmmmdmmmkkk....", ".......kmdmdmk.......", ".......kmmdmmk.......",
		"......kmkmmmkmk......", ".....kdmkkmkkmdk.....", "....kdmk.kmk.kmdk....", "....kdk.kdmdk.kdk....", ".....k..kmkmk..k.....",
		".........k.k........."],
	"meduza": [
		"..kk..kk..k..kk..kk..", ".kmmkkmmkkmkkmmkkmmk.", ".kk.kmk.kmkmk.kmk.kk.", "kk...kmkkmmmkkmk...kk", "mmkkkkmmmmmmmmmkkkkmm",
		".k.kmmmmmmmmmmmmmk.k.", "kkkmkkkkkkkkkkkkkmkkk", "kmmmklllllllllllkmmmk", ".kkkmlllllllllllmkkk.", "kk.kmlkkklllkkklmk.kk",
		"mmkkmlklklllklklmkkmm", ".k.kmlkkklllkkklmk.k.", "..kkmlllllllllllmkk..", ".kmkmlllllklllllmkmk.", ".kk.klllllllllllk.kk.",
		"kmk.klllkkkkklllk.kmk", ".k...klllllllllk...k.", "......klllllllk......", ".......kklllkk.......", ".....kkkklllkkkk.....",
		"...kklllllllllllkk..."],
	"cyklop": [
		".......kkkkkkk.......", ".....kkmmmmmmmkk.....", "....kmmmmmmmmmmmk....", "...kmmmmmmmmmmmmmk...", "...kmmmmmmmmmmmmmk...",
		"..kmmmdddddddddmmmk..", "..kmmmkkkkkkkkkmmmk..", "..kmmkklllllllkkmmk..", ".kkmkklllkkklllkkmkk.", "kmkmkkllkkkkkllkkmkmk",
		"kmkmmkkllkkkllkkmmkmk", "kmkmmmkkkkkkkkkmmmkmk", ".kkmmmmmmmmmmmmmmmkk.", "..kmmmmmmkmkmmmmmmk..", "..kmmmmmkmmmkmmmmmk..",
		"...kmmmmmkkkmmmmmk...", "...kmmkkkkkkkkkmmk...", "....kmmklklklkmmk....", ".....kmmkkkkkmmk.....", "......kkmmmmmkk......",
		"........kkkkk........"],
	"kraken": [
		"......kkkkkkkkk......", "....kkmmmmmmmmmkk....", "...kmmlmmmmmmmlmmk...", "..kmmlmmmmmmmmmlmmk..", "..kmmmmmmmmmmmmmmmk..",
		"..kmmmmmmmmmmmmmmmk..", "..kmmkkkmmmmmkkkmmk..", "..kmkllkmmmmmkllkmk..", "..kmkklkmmmmmklkkmk..", "..kmmkkkmmmmmkkkmmk..",
		"...kmmmmmmmmmmmmmk...", "...kmmmmmmmmmmmmmk...", ".kkkmmmmmmmmmmmmmkkk.", "kmmkmmkmmkmkmmkmmkmmk", "kdkkmdkmdkmkdmkdmkkdk",
		"kk.kmkkmk.k.kmkkmk.kk", "..kmdk.kdk.kdk.kdmk..", "k.kmk.kmk...kmk.kmk.k", "kkmdk.kdk...kdk.kdmkk", ".kkk.kmk.....kmk.kkk.",
		".....kk.......kk....."],
	"wilkołak": [
		"..k...............k..", "..kk.............kk..", "..kmk...........kmk..", "..kmmk..kkkkk..kmmk..", "..kmdmkkmmmmmkkmdmk..",
		"..kmmmmmmmmmmmmmmmk..", ".kmmmmmmmmmmmmmmmmmk.", ".kkmmmmmddmddmmmmmkk.", "..kmkkmmmdmdmmmkkmk..", ".kmmklkmmmmmmmklkmmk.",
		"kkmmmkkmmmmmmmkkmmmkk", ".kkmmmmmmmmmmmmmmmkk.", ".kmmmmmlllllllmmmmmk.", "kkkmmmlllllllllmmmkkk", "..kkmmlllkkklllmmkk..",
		"...kkmllkkkkkllmkk...", "....kmllllkllllmk....", "....kkmlkkkkklmkk....", ".....kkklklklkkk.....", ".......kkkkkkk.......",
		"........kkkkk........"],
	"sfinks": [
		"......kkkkkkkkk......", "....kkmmmmmmmmmkk....", "...kmmdddddddddmmk...", "..kmddmmmmmmmmmddmk..", "..kdmkkkkkkkkkkkmdk..",
		".kmdklllllllllllkdmk.", ".kdmklllllllllllkmdk.", ".kmdklkkklllkkklkdmk.", "kmdmklklklllklklkmdmk", "kdmdklkkklllkkklkdmdk",
		"kmdmklllllllllllkmdmk", "kdmdklllllklllllkdmdk", "kmdmklllllllllllkmdmk", "kdmddkllkkkkkllkddmdk", "kmdmmklllllllllkmmdmk",
		"kdmddmkklllllkkmddmdk", "kmdmmkllkkkkkllkmmdmk", "kdmdkdllllllllldkdmdk", "kmdklldddddddddllkdmk", "kkklllllllllllllllkkk",
		"..kkkkkkkkkkkkkkkkk.."],
	"faun": [
		"...kk...........kk...", "..kmmk.........kmmk..", "..kmdmk.......kmdmk..", "...kmdmk.....kmdmk...", "....kkdmkkkkkmdkk....",
		".....kkdmmdmmdkk.....", ".k..kdmdmdmdmdmdk..k.", ".kkkkmmdmmmmmdmmkkkk.", ".kllklmmmmmmmmmlkllk.", "..klklkkklllkkklklk..",
		"...kklklklllklklkk...", "....klkkklllkkklk....", "....klllllllllllk....", "....klllllklllllk....", "....klllllllllllk....",
		"....kddlkkkkklddk....", ".....kddlllllddk.....", ".....kdddddddddk.....", "......kdddddddk......", ".......kdddddk.......",
		".........kkk........."],
	"jednorożec": [
		"k....................", ".kk..................", "..kk....k............", "...kkk.kmk...........", "....klkkmkkk.........",
		".....kkmmmddk........", ".....kmmmmmddk.......", "....kmkkmmmmddk......", "...kmmlkmmmmmddk.....", "..kmmmmmmmmmmmddk....",
		".kmmmmmmmmmmmmddk....", "kmkmmmmmkmmmmmmddk...", "kmmmmmkk.kmmmmmddk...", ".kkkkk....kmmmmmddk..", "..........kmmmmmddk..",
		".........kmmmmmmmddk.", ".........kmmmmmmmddk.", "........kmmmmmmmmmddk", "........kmmmmmmmmmddk", ".......kmmmmmmmmmmmdk",
		".......kkkkkkkkkkkkkk"],
	"gryf": [
		".......k.............", "......kmk.k..........", ".....kkmmkmk.........", "....kmmmmmmmk........", "...kmmkkmmmmk........",
		"..kmmmklmmmmmk.......", ".kddmmmmmmmmmk.......", "kdddkmmmmmmmmk.......", "kdkk.kmmmdmmmk....kk.", ".k....kmmmdmmk..kkmk.",
		"......kmdmmmmk.kmdmk.", "......kmmdmmmkkmdmmk.", ".....kmmmmdmmkmdmmdk.", ".....kmdmmmmkmdmmdk..", ".....kmmdmmmkdmmdmk..",
		"....kmmmmdmmkmmdmk...", "....kmmmmmmmkmdmk....", "....kmmkmmmmmkkk.....", "....kmk.kmmmmk.......", "....kkk.kmmmk........",
		"........kkkk........."],
	"syrena": [
		"....kkk..............", "...kdddk.............", "..kdllldk............", "..kdklkdk............", "..kdllldk............",
		"..kddlkddk...........", "..kdklkkdk...........", ".kdklllkdk...........", ".kdkllllkdk..........", "..kklddlkk...........",
		"...klllk.............", "...kmmmk.......kk.kk.", "...kdddk......kmdkdmk", "..kdmdmdk.....kdmmmdk", "..kmdmdmk......kdmdk.",
		"..kdmdmdkk......kmk..", "...kmdmdmkk....kkmk..", "...kkdmdmdkkkkkmdk...", ".....kdmdmdmdmdmk....", "......kkmdmdmdkk.....",
		"........kkkkkk......."],
	"pegaz": [
		"......k..............", ".....kmk.............", ".....kmmkk...........", "....kmmmmdk..........", "...kmkkmmddk.........",
		"..kmmlkmmmddk........", ".kmmmmmmmmmdk....kkk.", "kmkmmmmmmmmddk.kkmmk.", "kmmmmkkmmmmmdkkmmdmk.", ".kkkk..kmmmmdkmmdmk..",
		".......kmmmmmkmdmmdk.", "........kmmmkmmdmdmk.", "........kmmmkmdmmdk..", ".......kmmmmkmdmdmk..", ".......kmmmmkdmmdk...",
		"......kmmmmmkdmdmk...", "......kmmmmmmkdmk....", ".....kmmmmmmmmkk.....", ".....kmmmmmmmmk......", "....kmmmmmmmmmmk.....",
		"....kkkkkkkkkkkk....."],
}
## Szerokie kształty: twarz albo postać mityczna bywa z boku, a z drugiej strony duży nominał.
const BN_WIDE := ["prostokąt", "bilet ze ściętym rogiem", "skrawek", "prostokąt na skos"]
## Nasze prawdziwe banknoty (autorka, 25 grudnia: prawdziwe, nie losowe): uproszczony rysunek w kolorach prawdziwych.
## [tło, wzór, linie, środek („twarz”: brama i gwiazdy euro albo twarz), wygląd osoby na banknocie].
const BN_REAL := {
	"Złoty|10": ["#cfa78a", "#b98a69", "#4f2c18", "król", {"beard": 1, "hairStyle": 3, "hair": 0}],
	"Złoty|20": ["#cfa9c0", "#b98aa8", "#512a49", "król", {"beard": 1, "hairStyle": 2, "hair": 1}],
	"Złoty|50": ["#a3bcd8", "#7f9dc2", "#1f3a63", "król", {"beard": 1, "hairStyle": 1, "hair": 0}],
	"Złoty|100": ["#b0c8a6", "#8aa982", "#27452a", "król", {"hairStyle": 3, "hair": 0}],
	"Złoty|200": ["#dfc884", "#c2a660", "#5a4312", "król", {"beard": 1, "hairStyle": 0, "hair": 0}],
	"Złoty|500": ["#c3b39a", "#8fa0b5", "#3a3345", "król", {"hairStyle": 5, "hair": 1}],
	"Euro|5": ["#c4c8c4", "#9da3a1", "#33403d", "brama", {}],
	"Euro|10": ["#dd9a90", "#c77268", "#6a1c1a", "brama", {}],
	"Euro|20": ["#93b0dc", "#6a8bc4", "#16315f", "brama", {}],
	"Euro|50": ["#e8b277", "#d18f49", "#6e3a08", "brama", {}],
	"Euro|100": ["#9bc890", "#74a869", "#1f4a1c", "brama", {}],
	"Euro|200": ["#e0cd6c", "#c4ab3f", "#5f4b08", "brama", {}],
	"Euro|500": ["#bda0d1", "#9a78b5", "#41205c", "brama", {}],
	"Dollar|1": ["#cdd3bd", "#a9b497", "#2c3b2a", "twarz", {"gender": "m", "hairStyle": 3, "hair": 6}],
	"Dollar|2": ["#cbd3c0", "#a4b49b", "#2a3a2c", "twarz", {"gender": "m", "hairStyle": 2, "hair": 5}],
	"Dollar|5": ["#cfcbd0", "#b3a4bd", "#33303d", "twarz", {"gender": "m", "beard": 1, "hairStyle": 1, "hair": 0}],
	"Dollar|10": ["#dccbb0", "#cfa77c", "#3d3326", "twarz", {"gender": "m", "hairStyle": 4, "hair": 6}],
	"Dollar|20": ["#ccd6b9", "#9fba8f", "#28402a", "twarz", {"gender": "m", "hairStyle": 0, "hair": 6}],
	"Dollar|50": ["#c9cfd3", "#a6a5bf", "#2c3444", "twarz", {"gender": "m", "beard": 1, "hairStyle": 0, "hair": 1}],
	"Dollar|100": ["#c5d3cb", "#8fb5b8", "#24403f", "twarz", {"gender": "m", "hairStyle": 5, "hair": 6}],
	"Yen|1000": ["#b3c4dc", "#8ba2c8", "#22365c", "twarz", {"gender": "m", "beard": 0, "hairStyle": 0, "hair": 0, "glasses": 1}],
	"Yen|2000": ["#b4cbb0", "#8bad8d", "#2a4a36", "brama", {}],
	"Yen|5000": ["#c5add0", "#a184b3", "#46285a", "twarz", {"gender": "f", "hairStyle": 1, "hair": 0}],
	"Yen|10000": ["#d3bd9b", "#b39670", "#4a3418", "twarz", {"gender": "m", "beard": 0, "hairStyle": 1, "hair": 5}],
}
## Rzecz, której nie ma na rysunku (autorka dopisze nową walutę): romb.
const BN_THING_NONE := [
	"......k......", ".....kmk.....", "....kmmmk....", "...kmmlmmk...", "..kmmlmmmmk..", ".kmmmmmmmmmk.", "kmmmmmmmmmmmk",
	".kmmmmmmmmmk.", "..kmmmmmmmk..", "...kmmmmmk...", "....kmmmk....", ".....kmk.....", "......k......"]
## Znaki prawdziwych walut: duże (obok cyfr ×2) i małe (obok cyfr 3×5). Znak spoza listy: literami (np. „zł”).
const BN_SIGN_BIG := {
	"zł": [".........kk..", ".........kk..", ".........kk..", ".........kk..", "kkkkkk...kk.k", "....kk...kkk.", "...kk...kkk..",
		"..kk...k.kk..", ".kk......kk..", "kkkkkk...kk.."],
	"$": ["...k...", ".kkkkk.", "kk.k.kk", "kk.k...", ".kkkk..", "...kkk.", "...k.kk", "kk.k.kk", ".kkkkk.", "...k..."],
	"€": ["..kkkkk", ".kk....", "kk.....", "kkkkkk.", "kk.....", "kkkkkk.", "kk.....", ".kk....", "..kkkkk", "......."],
	"¥": ["kk....kk", ".kk..kk.", "..kkkk..", "...kk...", "kkkkkkkk", "...kk...", "kkkkkkkk", "...kk...", "...kk...", "...kk..."],
}
const BN_SIGN_SMALL := {
	"zł": ["....k..", "....k.k", "kkk.kk.", ".k.kk..", "kkk.k.."],
	"$": [".k.", "kkk", "k..", "kkk", "..k", "kkk", ".k."],
	"€": [".kkk", "k...", "kkk.", "k...", ".kkk"],
	"¥": ["k...k", ".k.k.", "kkkkk", "..k..", "kkkkk", "..k.."],
}
const BN_BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
## Napis w rogu najdalej tyle pikseli (w poziomie i w pionie razem) od rogu kształtu.
const BN_CORNER_MAX := 26
## Prostokąt kształtu rysowanego teraz banknotu (szukanie miejsca na napisy zaczyna się od jego rogów).
var _bn_bb := Rect2i()


## Obrazek banknotu w×(w/2) z jego cech. Ten sam banknot (te same cechy) daje zawsze ten sam obraz; pamięć podręczna
## po cechach (więc też po id) i rozmiarze.
func banknote_tex(b: Dictionary, w: int = 96) -> Texture2D:
	var ww := maxi(8, w)
	return _cached("bnt|%s|%d" % [_bn_key(b), ww], func(): return _bn_image(b, ww))


## Zgodność: banknot z kolekcji po id („bn7”). Nieznany id (np. stary „mosiadz_5”) rysuje banknot z cech wylosowanych
## z ziarna id, zawsze ten sam.
func banknote(id: String, size: int = 96) -> Texture2D:
	var b: Dictionary = Cond.banknote_get(id) if Cond.has_method("banknote_get") else {}
	if b.is_empty():
		b = _bn_seeded(id)
	return banknote_tex(b, size)


func _bn_seeded(id: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(hash(id)) + 17
	var b = Cond.call("_bn_roll", rng) if Cond.has_method("_bn_roll") else {}
	return b if typeof(b) == TYPE_DICTIONARY else {}


func _bn_key(b: Dictionary) -> String:
	return "%s|%s|%s|%s|%s|%s|%s|%d|%s" % [str(b.get("cur", "")), str(bool(b.get("real", false))),
		str(b.get("shape", "")), str(b.get("center", "")), str(b.get("color", "")), str(b.get("frame", "")), str(b.get("pattern", "")),
		int(b.get("nom", 0)), str(b.get("state", ""))]


func _bn_image(b: Dictionary, w: int) -> Image:
	var h := maxi(4, w / 2)
	if w < BN_SMALL:
		return _bn_small(b, w, h)
	var img := _bn_paint_real(b) if bool(b.get("real", false)) else _bn_paint(b)
	if w != BN_BW or h != BN_BH:
		img.resize(w, h, Image.INTERPOLATE_NEAREST)
	return img


## Prostokąt, w który wpisany jest kształt (kwadrat, koło, gwiazda itd. mają swoje proporcje).
func _bn_rect(shape: String, W: int, H: int) -> Rect2:
	var k := 0.0
	match shape:
		"kwadrat", "koło":
			k = 1.0
		"trójkąt", "sześciokąt":
			k = 1.155
		"kropla":
			k = 0.74
		"gwiazda":
			k = 1.051
		"tarcza":
			k = 0.84
		"prostokąt pionowy":
			k = 0.66
	if k <= 0.0:
		return Rect2(0, 0, W, H)
	var w := minf(float(W), roundf(H * k))
	return Rect2(roundf((W - w) / 2.0), 0, w, H)


## Obrys kształtu (wielokąt; łuki z wielu punktów). Nieznany kształt: prostokąt.
func _bn_poly(shape: String, r: Rect2) -> PackedVector2Array:
	var x0 := r.position.x
	var y0 := r.position.y
	var x1 := r.end.x
	var y1 := r.end.y
	var w := r.size.x
	var h := r.size.y
	var c := r.get_center()
	var pts := PackedVector2Array()
	match shape:
		"trójkąt":
			pts.append_array(PackedVector2Array([Vector2(c.x, y0), Vector2(x1, y1), Vector2(x0, y1)]))
		"koło", "owal":
			for i in 48:
				var a := TAU * i / 48.0
				pts.append(c + Vector2(cos(a) * w / 2.0, sin(a) * h / 2.0))
		"liść":
			# soczewka; ogonek z lewej dorysowuje _bn_shape_mask
			var lx := x0 + roundf(w * 0.1)
			for i in 25:
				var t := float(i) / 24.0
				pts.append(Vector2(lx + t * (x1 - lx), c.y - sin(PI * t) * h / 2.0))
			for i in range(23, 0, -1):
				var t := float(i) / 24.0
				pts.append(Vector2(lx + t * (x1 - lx), c.y + sin(PI * t) * h / 2.0))
		"sześciokąt":
			pts.append_array(PackedVector2Array([Vector2(x0, c.y), Vector2(x0 + w / 4.0, y0), Vector2(x1 - w / 4.0, y0), Vector2(x1, c.y), Vector2(x1 - w / 4.0, y1), Vector2(x0 + w / 4.0, y1)]))
		"kropla":
			var rx := w / 2.0 / 0.77
			for i in 40:
				var t := TAU * i / 40.0
				pts.append(Vector2(c.x + rx * sin(t) * sin(t / 2.0), y0 + h * (1.0 - cos(t)) / 2.0))
		"gwiazda":
			var R := h / (1.0 + cos(PI / 5.0))
			var cc := Vector2(c.x, y0 + R)
			for i in 10:
				var a := -PI / 2.0 + i * PI / 5.0
				pts.append(cc + Vector2(cos(a), sin(a)) * (R if i % 2 == 0 else R * 0.46))
		"tarcza":
			var sh := y0 + h * 0.42
			pts.append_array(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, sh)]))
			for i in range(1, 11):
				pts.append(_bn_bez(Vector2(x1, sh), Vector2(x1, y0 + h * 0.86), Vector2(c.x, y1), i / 10.0))
			for i in range(1, 10):
				pts.append(_bn_bez(Vector2(c.x, y1), Vector2(x0, y0 + h * 0.86), Vector2(x0, sh), i / 10.0))
			pts.append(Vector2(x0, sh))
		"prostokąt na skos":
			var sk := roundf(h * 0.28)
			pts.append_array(PackedVector2Array([Vector2(x0, y0 + sk), Vector2(x1 - 3.0, y0), Vector2(x1, y1 - sk), Vector2(x0 + 3.0, y1)]))
		"skrawek":
			# oderwany kawałek: brzegi postrzępione, zawsze tak samo
			var up := [0.1, 0.0, 0.12, 0.04, 0.16, 0.06, 0.0, 0.1, 0.03]
			var dn := [0.05, 0.14, 0.02, 0.1, 0.0, 0.12, 0.05, 0.15, 0.03]
			for i in up.size():
				pts.append(Vector2(x0 + w * i / 8.0, y0 + h * float(up[i])))
			pts.append(Vector2(x1 - w * 0.05, y0 + h * 0.4))
			pts.append(Vector2(x1 - w * 0.01, y0 + h * 0.65))
			for i in range(dn.size() - 1, -1, -1):
				pts.append(Vector2(x0 + w * i / 8.0, y1 - h * float(dn[i])))
			pts.append(Vector2(x0 + w * 0.05, y0 + h * 0.6))
			pts.append(Vector2(x0 + w * 0.01, y0 + h * 0.35))
		"bilet ze ściętym rogiem":
			var cut := roundf(h * 0.3)
			pts.append_array(PackedVector2Array([Vector2(x0 + cut, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1), Vector2(x0, y0 + cut)]))
		_:
			pts.append_array(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]))
	return pts


func _bn_bez(a: Vector2, b: Vector2, c: Vector2, t: float) -> Vector2:
	return a.lerp(b, t).lerp(b.lerp(c, t), t)


## Wielokąt przesunięty do środka o d (narożniki ze ściętym ostrzem, żeby gwiazda się nie rozjechała).
func _bn_inset(poly: PackedVector2Array, d: float) -> PackedVector2Array:
	var n := poly.size()
	var out := PackedVector2Array()
	if n < 3:
		return out
	var sgn := _bn_orient(poly)
	for i in n:
		var p0 := poly[(i - 1 + n) % n]
		var p1 := poly[i]
		var p2 := poly[(i + 1) % n]
		var e1 := (p1 - p0).normalized()
		var e2 := (p2 - p1).normalized()
		var n1 := Vector2(-e1.y, e1.x) * sgn
		var n2 := Vector2(-e2.y, e2.x) * sgn
		out.append(p1 + (n1 + n2) * (d / maxf(1.0 + n1.dot(n2), 0.25)))
	return out


## 1 albo -1: z tym znakiem Vector2(-kierunek.y, kierunek.x) wskazuje do środka wielokąta.
func _bn_orient(poly: PackedVector2Array) -> float:
	var area := 0.0
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		area += a.x * b.y - b.x * a.y
	return 1.0 if area > 0.0 else -1.0


## Maska wielokąta (1 = środek piksela w kształcie).
func _bn_mask(poly: PackedVector2Array, W: int, H: int) -> PackedByteArray:
	var m := PackedByteArray()
	m.resize(W * H)
	m.fill(0)
	var n := poly.size()
	if n < 3:
		return m
	for y in H:
		var yc := y + 0.5
		var xs: Array = []
		for i in n:
			var a := poly[i]
			var b := poly[(i + 1) % n]
			if (a.y <= yc and b.y > yc) or (b.y <= yc and a.y > yc):
				xs.append(a.x + (yc - a.y) / (b.y - a.y) * (b.x - a.x))
		xs.sort()
		var k := 0
		while k + 1 < xs.size():
			var xa := clampi(roundi(xs[k]), 0, W)
			var xb := clampi(roundi(xs[k + 1]), 0, W)
			for x in range(xa, xb):
				m[y * W + x] = 1
			k += 2
	return m


## Maska całego kształtu (z ogonkiem liścia).
func _bn_shape_mask(shape: String, poly: PackedVector2Array, r: Rect2, W: int, H: int) -> PackedByteArray:
	var m := _bn_mask(poly, W, H)
	if shape == "liść":
		var cy := int(r.get_center().y)
		var th := 2 if H >= 16 else 1
		for x in range(int(r.position.x), int(r.position.x + roundf(r.size.x * 0.1)) + 1):
			for y in range(cy - th + 1, cy + 1):
				if x >= 0 and x < W and y >= 0 and y < H:
					m[y * W + x] = 1
	return m


func _bn_bbox(m: PackedByteArray, W: int, H: int) -> Rect2i:
	var x0 := W
	var y0 := H
	var x1 := -1
	var y1 := -1
	for y in H:
		for x in W:
			if m[y * W + x]:
				x0 = mini(x0, x)
				y0 = mini(y0, y)
				x1 = maxi(x1, x)
				y1 = maxi(y1, y)
	if x1 < 0:
		return Rect2i(0, 0, W, H)
	return Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)


func _bn_centroid(m: PackedByteArray, W: int, H: int) -> Vector2i:
	var sx := 0
	var sy := 0
	var n := 0
	for y in H:
		for x in W:
			if m[y * W + x]:
				sx += x
				sy += y
				n += 1
	if n == 0:
		return Vector2i(W / 2, H / 2)
	return Vector2i(roundi(float(sx) / n), roundi(float(sy) / n))


## Paleta z nazwy koloru: [tło, wzór, linie] (Color).
func _bn_pal_of(name: String) -> Array:
	var e: Array = BN_COLORS.get(name, BN_COLORS["szary"])
	return [Color(e[0]), Color(e[1]), Color(e[2])]


## Kolor banknotu: {a: paleta, b: paleta drugiego koloru gradientu albo []}. „ciemny” w gradiencie: ciemniejszy pierwszy.
func _bn_colors(color: String) -> Dictionary:
	if not color.begins_with("gradient:"):
		return {"a": _bn_pal_of(color), "b": []}
	var parts := color.substr(9).split("|")
	var a := _bn_pal_of(parts[0] if parts.size() > 0 else "")
	var b := []
	if parts.size() > 1 and parts[1] == "ciemny":
		var bg := shade(a[0], -0.5)
		b = [bg, shade(a[1], -0.5), _bn_ink(bg, 0.5)]
	else:
		b = _bn_pal_of(parts[1] if parts.size() > 1 else "")
	return {"a": a, "b": b}


## Kolor z palety (k: 0 tło, 1 wzór, 2 linie) w pikselu; gradient po skosie, w kilku stopniach z ditheringiem.
func _bn_mix(cols: Dictionary, k: int, x: int, y: int, bb: Rect2i) -> Color:
	var a: Array = cols.a
	var b: Array = cols.b
	if b.is_empty():
		return a[k]
	var span := float(bb.size.x) + bb.size.y * 0.5
	var t := clampf((float(x - bb.position.x) + (y - bb.position.y) * 0.5) / maxf(1.0, span - 1.0), 0.0, 1.0)
	var steps := 5
	var v := t * steps
	var i := int(v)
	if (v - i) * 16.0 > float(BN_BAYER[posmod(y, 4) * 4 + posmod(x, 4)]) + 0.5:
		i += 1
	return (a[k] as Color).lerp(b[k], float(mini(i, steps)) / steps)


## Tło w masce: jeden kolor odcinkami, gradient piksel po pikselu (jak _bn_mix).
func _bn_fill(img: Image, m: PackedByteArray, cols: Dictionary, bb: Rect2i) -> void:
	var W := img.get_width()
	var H := img.get_height()
	if (cols.b as Array).is_empty():
		var c: Color = cols.a[0]
		for y in H:
			var x := 0
			while x < W:
				if not m[y * W + x]:
					x += 1
					continue
				var x2 := x
				while x2 < W and m[y * W + x2]:
					x2 += 1
				img.fill_rect(Rect2i(x, y, x2 - x, 1), c)
				x = x2
		return
	for y in H:
		for x in W:
			if m[y * W + x]:
				img.set_pixel(x, y, _bn_mix(cols, 0, x, y, bb))


## Linia albo napis na tle bg: ciemny na jasnym, jasny na ciemnym.
func _bn_ink(bg: Color, k: float = 0.6) -> Color:
	return shade(bg, -k) if bg.get_luminance() > 0.38 else shade(bg, k)


## Jasne tło medalionu.
func _bn_hi(bg: Color) -> Color:
	return shade(bg, 0.6) if bg.get_luminance() < 0.7 else shade(bg, 0.5)


func _bn_set(img: Image, m: PackedByteArray, x: int, y: int, c: Color) -> void:
	var W := img.get_width()
	if x >= 0 and y >= 0 and x < W and y < img.get_height() and m[y * W + x]:
		img.set_pixel(x, y, c)


func _bn_paint(b: Dictionary) -> Image:
	var W := BN_BW
	var H := BN_BH
	var img := new_img(W, H)
	var shape := str(b.get("shape", ""))
	var r := _bn_rect(shape, W, H)
	var poly := _bn_poly(shape, r)
	var m0 := _bn_shape_mask(shape, poly, r, W, H)
	var mc := _bn_mask(_bn_inset(poly, 4.0), W, H)
	if mc.count(1) == 0:
		mc = m0
	var bb := _bn_bbox(m0, W, H)
	_bn_bb = bb
	var cols := _bn_colors(str(b.get("color", "")))
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(hash(_bn_key(b)))
	_bn_fill(img, m0, cols, bb)
	_bn_pattern(img, m0, cols, str(b.get("pattern", "")), bb)
	_bn_frame(img, m0, poly, cols, str(b.get("frame", "")), bb)
	var cen := _bn_centroid(mc, W, H)
	var satc := _bn_sat(mc, W, H)
	var sat0 := _bn_sat(m0, W, H)
	var nom := int(b.get("nom", 0))
	var ns := str(nom) if nom > 0 else ""
	var nw := _txt_w(ns) if ns != "" else 0
	var taken := []
	var noms := []
	var center := str(b.get("center", ""))
	var side := posmod(hash(_bn_key(b)), 3) - 1 if BN_WIDE.has(shape) else 0
	var big := nw > 0 and side != 0 and ns.length() * 8 - 2 <= 30
	var lay := {"c": Vector2i(W / 2 + side * 18, H / 2), "r": 14, "noms": []} if center.begins_with("myth:") or side != 0 else _bn_layout(m0, mc, satc, sat0, cen, nw)
	_bn_medal(img, m0, center, lay.c, int(lay.r), cols, bb, taken)
	noms = lay.noms
	if big:
		# z drugiej strony duży nominał
		var bw := ns.length() * 8 - 2
		var bp := Vector2i(W / 2 - side * 19 - bw / 2, H / 2 - 7)
		var bbox := Rect2i(bp - Vector2i(2, 2), Vector2i(bw + 4, 14))
		_bn_txt2(img, ns, bp.x, bp.y, _bn_clean(img, mc, bbox, cols, bb))
		taken.append(bbox)
	elif nw > 0 and noms.is_empty():
		noms = _bn_nom_spots(satc, sat0, W, H, nw, cen, taken)
	# nominał cyframi w rogach, nazwa waluty małym napisem, jeśli się mieści
	for p in noms:
		var box := Rect2i(p.x - 1, p.y - 1, nw + 2, 7)
		_txt(img, ns, p.x, p.y, _bn_clean(img, m0, box, cols, bb))
		taken.append(box)
	var name := str(b.get("cur", "")).to_upper()
	if name != "":
		var tw := _txt_w(name)
		for c in [Vector2i(0, 1), Vector2i(0, -1)]:
			var p := _bn_place(satc, W, H, tw, 5, cen, c, taken)
			if p.x >= 0:
				var box := Rect2i(p.x - 1, p.y - 1, tw + 2, 7)
				_txt(img, name, p.x, p.y, _bn_clean(img, m0, box, cols, bb))
				taken.append(box)
				break
	_bn_outline(img, m0, cols, bb)
	_bn_state(img, m0, str(b.get("state", "")), rng, bb)
	return img


## Wzór w tle (kropki, paski, kratka, pętle; brak i nieznany: bez wzoru).
func _bn_pattern(img: Image, m0: PackedByteArray, cols: Dictionary, pattern: String, bb: Rect2i) -> void:
	var W := img.get_width()
	var H := img.get_height()
	if pattern == "pętle":
		# rzędy pętli (linia, która co chwilę zawija się w pętelkę)
		var a := 1.4
		var rad := 3.4
		var y0 := bb.position.y + 3
		var row := 0
		while y0 < bb.end.y + 3:
			var t := -3.0 - (PI if row % 2 == 1 else 0.0)
			var last := Vector2i(-99, -99)
			while a * t < bb.size.x + 8.0:
				var q := Vector2i(bb.position.x - 2 + roundi(a * t - rad * sin(t)), y0 + roundi(-rad * cos(t)))
				if q != last:
					_bn_set(img, m0, q.x, q.y, _bn_mix(cols, 1, q.x, q.y, bb))
					last = q
				t += 0.12
			y0 += 9
			row += 1
		return
	if not (pattern == "kropki" or pattern == "paski" or pattern == "kratka"):
		return
	# tylko piksele wzoru (kropki co 4 px na skos, paski po skosie, kratka co 5 px)
	for y in range(bb.position.y, bb.end.y):
		var ly := y - bb.position.y
		var start := 0
		var step := 1
		match pattern:
			"kropki":
				if ly % 2 == 0:
					continue
				start = 1 if ly % 4 == 1 else 3
				step = 4
			"paski":
				start = posmod(-ly, 6) - 6
				step = 6
			"kratka":
				if ly % 5 != 2:
					start = 2
					step = 5
		var lx := start
		while lx < bb.size.x:
			for k in (2 if pattern == "paski" else 1):
				var x := bb.position.x + lx + k
				if lx + k >= 0 and x < W and m0[y * W + x]:
					img.set_pixel(x, y, _bn_mix(cols, 1, x, y, bb))
			lx += step


## Ramka wzdłuż brzegu (falbanki, kropki, kreski, fale, mieszana; brak i nieznana: bez ramki).
func _bn_frame(img: Image, m0: PackedByteArray, poly: PackedVector2Array, cols: Dictionary, frame: String, bb: Rect2i) -> void:
	match frame:
		"falbanki":
			_bn_trace(img, m0, _bn_inset(poly, 1.0), cols, bb, "frill")
		"kropki":
			_bn_trace(img, m0, _bn_inset(poly, 2.5), cols, bb, "dot")
		"kreski":
			_bn_trace(img, m0, _bn_inset(poly, 2.5), cols, bb, "dash")
		"fale":
			_bn_trace(img, m0, _bn_inset(poly, 3.0), cols, bb, "wave")
		"mieszana":
			_bn_trace(img, m0, _bn_inset(poly, 2.0), cols, bb, "dash")
			_bn_trace(img, m0, _bn_inset(poly, 4.0), cols, bb, "dot")


## Idzie wzdłuż wielokąta (s: droga w pikselach) i rysuje ramkę danego rodzaju kolorem linii.
func _bn_trace(img: Image, m0: PackedByteArray, poly: PackedVector2Array, cols: Dictionary, bb: Rect2i, style: String) -> void:
	var n := poly.size()
	if n < 3:
		return
	var sgn := _bn_orient(poly)
	var s := 0.0
	var next_dot := 1.5
	for i in n:
		var a := poly[i]
		var seg := poly[(i + 1) % n] - a
		var L := seg.length()
		if L < 0.001:
			continue
		var dir := seg / L
		var nrm := Vector2(-dir.y, dir.x) * sgn
		var t := 0.0
		while t < L:
			var p := a + dir * t
			var ss := s + t
			match style:
				"dash":
					if fmod(ss, 5.0) < 3.0:
						_bn_tpx(img, m0, p, cols, bb, 2)
				"dot":
					if ss >= next_dot:
						_bn_tpx(img, m0, p, cols, bb, 2)
						next_dot += 3.5
				"wave":
					_bn_tpx(img, m0, p + nrm * (sin(ss * TAU / 9.0) * 1.4), cols, bb, 2)
				"frill":
					# półkola jedno przy drugim, zaokrąglone do środka, ostrza przy brzegu
					var u := fmod(ss, 6.0) / 3.0 - 1.0
					var hgt := 0.6 + 2.6 * sqrt(maxf(0.0, 1.0 - u * u))
					var k := 0.0
					while k < hgt - 0.5:
						_bn_tpx(img, m0, p + nrm * k, cols, bb, 1)
						k += 1.0
					_bn_tpx(img, m0, p + nrm * hgt, cols, bb, 2)
			t += 0.4
		s += L


func _bn_tpx(img: Image, m0: PackedByteArray, p: Vector2, cols: Dictionary, bb: Rect2i, k: int) -> void:
	var x := floori(p.x)
	var y := floori(p.y)
	_bn_set(img, m0, x, y, _bn_mix(cols, k, x, y, bb))


## Obwódka kształtu: ciemniejsze tło na brzegu.
func _bn_outline(img: Image, m0: PackedByteArray, cols: Dictionary, bb: Rect2i) -> void:
	var W := img.get_width()
	var H := img.get_height()
	for y in H:
		for x in W:
			var i := y * W + x
			if not m0[i]:
				continue
			if x == 0 or y == 0 or x == W - 1 or y == H - 1 or not m0[i - 1] or not m0[i + 1] or not m0[i - W] or not m0[i + W]:
				img.set_pixel(x, y, shade(_bn_mix(cols, 0, x, y, bb), -0.6))


func _bn_circle_in(m: PackedByteArray, W: int, H: int, c: Vector2i, r: int) -> bool:
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dy * dy > (r + 0.5) * (r + 0.5):
				continue
			var x := c.x + dx
			var y := c.y + dy
			if x < 0 or y < 0 or x >= W or y >= H or not m[y * W + x]:
				return false
	return true


func _bn_medal_box(c: Vector2i, r: int) -> Rect2i:
	return Rect2i(c.x - r, c.y - r, 2 * r + 1, 2 * r + 1)


## Medalion (środek c, promień r) i miejsca nominału (noms): największy medalion, przy którym nominał mieści się w rogach.
## W małych kształtach (gwiazda, trójkąt, kropla) medalion przesuwa się w górę albo w dół, a nominał idzie pod albo nad.
func _bn_layout(m0: PackedByteArray, mc: PackedByteArray, satc: PackedInt32Array, sat0: PackedInt32Array, cen: Vector2i, nw: int) -> Dictionary:
	var W := BN_BW
	var H := BN_BH
	var rs := []
	for rr in [15, 14, 13, 12, 11, 10, 9, 8, 7]:
		if _bn_circle_in(mc, W, H, cen, rr):
			rs.append(rr)
	if rs.is_empty():
		for rr in [10, 9, 8, 7]:
			if _bn_circle_in(m0, W, H, cen, rr):
				rs.append(rr)
	if rs.is_empty():
		rs = [7]
	if nw <= 0:
		return {"c": cen, "r": rs[0], "noms": []}
	for rr in rs:
		var noms := _bn_nom_pair(satc, W, H, nw, cen, [_bn_medal_box(cen, rr)])
		if not noms.is_empty():
			return {"c": cen, "r": rr, "noms": noms}
	# medalion przesunięty: najpierw nominał w obszarze treści (z marginesem, potem bez), na końcu na całym banknocie
	var spots := []
	for dy in [0, -1, 1, -2, 2, -3, 3, -4, 4, -5, 5, -6, 6]:
		var c2: Vector2i = cen + Vector2i(0, dy)
		for rr in [8, 7]:
			if _bn_circle_in(m0, W, H, c2, rr):
				spots.append([c2, rr])
				break
	for pass_i in 3:
		var sat := sat0 if pass_i == 2 else satc
		for sp in spots:
			var tk := [_bn_medal_box(sp[0], sp[1])]
			for c in [Vector2i(0, 1), Vector2i(0, -1)]:
				var p := _bn_place(sat, W, H, nw, 5, sp[0], c, tk, 1 if pass_i == 0 else 0, 2)
				if p.x >= 0:
					return {"c": sp[0], "r": sp[1], "noms": [p]}
	return {"c": cen, "r": rs[0], "noms": _bn_nom_spots(satc, sat0, W, H, nw, cen, [_bn_medal_box(cen, rs[0])])}


## Nominał w parze rogów po skosie (lewy górny i prawy dolny albo prawy górny i lewy dolny); tyle, ile się zmieści.
func _bn_nom_pair(sat: PackedInt32Array, W: int, H: int, bw: int, cen: Vector2i, taken: Array) -> Array:
	var best := []
	for pr in [[Vector2i(-1, -1), Vector2i(1, 1)], [Vector2i(1, -1), Vector2i(-1, 1)]]:
		var got := []
		var tk := taken.duplicate()
		for c in pr:
			var p := _bn_place(sat, W, H, bw, 5, cen, c, tk)
			if p.x >= 0:
				got.append(p)
				tk.append(Rect2i(p.x - 1, p.y - 1, bw + 2, 7))
		if got.size() > best.size():
			best = got
		if best.size() == 2:
			break
	return best


## Miejsca na nominał: para rogów w obszarze treści; gdy się nie mieści, jedno miejsce na całym banknocie (też na ramce).
func _bn_nom_spots(satc: PackedInt32Array, sat0: PackedInt32Array, W: int, H: int, bw: int, cen: Vector2i, taken: Array) -> Array:
	var best := _bn_nom_pair(satc, W, H, bw, cen, taken)
	if not best.is_empty():
		return best
	for c in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		var p := _bn_place(sat0, W, H, bw, 5, cen, c, taken, 0, 2)
		if p.x >= 0:
			return [p]
	return []


## Medalion na środku: rzecz z nazwy waluty albo twarz.
func _bn_medal(img: Image, m0: PackedByteArray, center: String, cen: Vector2i, r: int, cols: Dictionary, bb: Rect2i, taken: Array) -> void:
	var bg := _bn_mix(cols, 0, cen.x, cen.y, bb)
	var hi := _bn_hi(bg)
	var line := _bn_mix(cols, 2, cen.x, cen.y, bb)
	if line.get_luminance() > 0.5 and hi.get_luminance() > 0.5:
		line = _bn_ink(hi, 0.6)
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var d2 := float(dx * dx + dy * dy)
			if d2 > (r + 0.5) * (r + 0.5):
				continue
			_bn_set(img, m0, cen.x + dx, cen.y + dy, line if d2 > (r - 0.5) * (r - 0.5) else hi)
	taken.append(_bn_medal_box(cen, r))
	var pal := {"k": shade(hi, -0.75), "m": bg, "d": _bn_mix(cols, 1, cen.x, cen.y, bb), "l": shade(hi, 0.5)}
	if center.begins_with("face"):
		_bn_face(img, m0, _bn_face_look(center), cen, r, shade(line, -0.3) if line.get_luminance() < 0.3 else shade(bg, -0.75), hi)
		return
	if center.begins_with("myth:"):
		_bn_glyph(img, m0, BN_MYTHS.get(center.substr(5), BN_THING_NONE), cen, pal)
		return
	var thing := center.substr(6) if center.begins_with("thing:") else ""
	if thing == "yin i yang":
		_bn_yinyang(img, m0, cen, 11 if r >= 14 else 6, pal.k, pal.l)
	else:
		_bn_glyph(img, m0, BN_THINGS.get(thing, BN_THING_NONE), cen, pal)


## Osoba na banknocie z ziarna („face:<ziarno>”): ta sama twarz co u pasażera (Sprites._paint_bust), każda inna.
func _bn_face_look(center: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(hash(center)) + 5
	var f := rng.randf() < 0.5
	var look := {"gender": "f" if f else "m", "age": [1, 1, 2, 2, 0][rng.randi_range(0, 4)], "skin": rng.randi_range(0, 4), "hair": rng.randi_range(0, 6),
		"hairStyle": rng.randi_range(0, 5), "top": rng.randi_range(0, 7), "topStyle": rng.randi_range(0, 3), "pants": 0,
		"hat": rng.randi_range(0, 3) if rng.randf() < 0.35 else -1, "glasses": 1 if rng.randf() < 0.25 else 0,
		"beard": 1 if not f and rng.randf() < 0.4 else 0, "era": rng.randi_range(0, 8)}
	look.fac = FASHION_IDS[rng.randi_range(0, FASHION_IDS.size() - 1)] if rng.randf() < 0.5 else ""
	return look


## Popiersie jak sztych: kolory osoby zamienione na odcienie banknotu (od ciemnej linii do jasnego tła), przycięte do
## medalionu; w małym medalionie zmniejszone, żeby było widać całą twarz. crown: król w koronie.
func _bn_face(img: Image, m0: PackedByteArray, look: Dictionary, cen: Vector2i, r: int, dark: Color, hi: Color, crown := false, real := false) -> void:
	var base := new_img(40, 40)
	_paint_bust(base, look)
	# tło popiersia (dwa szare kolory _paint_bust) nie należy do osoby: w medalionie zostaje jasne
	for y in 40:
		for x in 40:
			var bc := base.get_pixel(x, y)
			if bc.is_equal_approx(Color("#303135")) or bc.is_equal_approx(Color("#45474c")):
				base.set_pixel(x, y, Color(0, 0, 0, 0))
	var lo := 1.0
	var up := 0.0
	for y in 40:
		for x in 40:
			var c := base.get_pixel(x, y)
			if c.a > 0.5:
				lo = minf(lo, c.get_luminance())
				up = maxf(up, c.get_luminance())
	var light := shade(hi, 0.35)
	var k := maxf(1.0, 14.0 / r)
	var cy := 18.0 if crown else 19.0
	for dy in range(-r + 1, r):
		for dx in range(-r + 1, r):
			if dx * dx + dy * dy > (r - 0.5) * (r - 0.5):
				continue
			# średnia z kawałka popiersia, który wypada na ten piksel
			var sum := 0.0
			var n := 0
			var all := 0
			for y in range(floori(cy + (dy - 0.5) * k + 0.5), maxi(floori(cy + (dy - 0.5) * k + 0.5) + 1, floori(cy + (dy + 0.5) * k + 0.5))):
				for x in range(floori(20 + (dx - 0.5) * k + 0.5), maxi(floori(20 + (dx - 0.5) * k + 0.5) + 1, floori(20 + (dx + 0.5) * k + 0.5))):
					all += 1
					if x >= 0 and y >= 0 and x < 40 and y < 40:
						var c := base.get_pixel(x, y)
						if c.a > 0.5:
							sum += c.get_luminance()
							n += 1
			if n * 2 > all:
				var t := roundf(pow(clampf((sum / n - lo) / maxf(0.05, up - lo), 0.0, 1.0), 1.0 if not real else 1.5) * 5.0) / 5.0
				_bn_set(img, m0, cen.x + dx, cen.y + dy, dark.lerp(light, t))
	if crown:
		var rows := ["k...k...k...k", "kk.klk.klk.kk", "klkllklkllklk", "klllllllllllk", "kkkkkkkkkkkkk"]
		for y in rows.size():
			for x in 13:
				if rows[y][x] != ".":
					_bn_set(img, m0, cen.x + x - 6, cen.y - 13 + y, dark if rows[y][x] == "k" else light)


func _bn_glyph(img: Image, m0: PackedByteArray, rows: Array, cen: Vector2i, pal: Dictionary) -> void:
	var gw := String(rows[0]).length() if not rows.is_empty() else 0
	var ox := cen.x - gw / 2
	var oy := cen.y - rows.size() / 2
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if pal.has(row[x]):
				_bn_set(img, m0, ox + x, oy + y, pal[row[x]])


func _bn_yinyang(img: Image, m0: PackedByteArray, cen: Vector2i, R: int, dark: Color, light: Color) -> void:
	var h := R / 2.0
	for dy in range(-R, R + 1):
		for dx in range(-R, R + 1):
			var d2 := float(dx * dx + dy * dy)
			if d2 > (R + 0.5) * (R + 0.5):
				continue
			var c := dark
			if d2 <= (R - 0.5) * (R - 0.5):
				var dk := dx < 0 or (dx == 0 and dy > 0)
				var dt := dx * dx + (dy + h) * (dy + h)
				var db := dx * dx + (dy - h) * (dy - h)
				if dt <= h * h:
					dk = false
				if db <= h * h:
					dk = true
				if dt <= 1.5:
					dk = true
				if db <= 1.5:
					dk = false
				c = dark if dk else light
			_bn_set(img, m0, cen.x + dx, cen.y + dy, c)


## Znak prawdziwej waluty z listy autorki („zł”, „$”, „€”, „¥”); "" gdy nie ma.
func _bn_real_sign(cur: String) -> String:
	var d = Data.story.get("banknotes", {})
	for e in (d.get("real", []) if typeof(d) == TYPE_DICTIONARY else []):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("name", "")) == cur:
			return str(e.get("sign", ""))
	return ""


## Rozmiar znaku (big: obok cyfr ×2).
func _bn_sign_size(sign: String, big: bool) -> Vector2i:
	if sign == "":
		return Vector2i.ZERO
	var tbl: Dictionary = BN_SIGN_BIG if big else BN_SIGN_SMALL
	if tbl.has(sign):
		var rows: Array = tbl[sign]
		return Vector2i(String(rows[0]).length(), rows.size())
	return Vector2i(sign.length() * 8 - 2, 10) if big else Vector2i(_txt_w(sign), 5)


## Napis cyframi i literami 3×5 powiększonymi 2×.
func _bn_txt2(img: Image, s: String, x: int, y: int, c: Color) -> void:
	var cx := x
	for ch0 in s.to_upper():
		var ch: String = ch0
		var bits := ""
		if ArtScript.FONT.has(ch):
			bits = ArtScript.FONT[ch]
		elif DIGITS.has(ch):
			bits = DIGITS[ch]
		for i in bits.length():
			if bits[i] == "1":
				R(img, c, cx + (i % 3) * 2, y + int(i / 3) * 2, 2, 2)
		cx += 8


func _bn_draw_sign(img: Image, sign: String, p: Vector2i, big: bool, c: Color) -> void:
	var tbl: Dictionary = BN_SIGN_BIG if big else BN_SIGN_SMALL
	if tbl.has(sign):
		G(img, tbl[sign], {"k": c}, p.x, p.y)
	elif big:
		_bn_txt2(img, sign, p.x, p.y, c)
	else:
		_txt(img, sign, p.x, p.y, c)


## Nasz prawdziwy banknot (BN_REAL): cały prostokąt, kolory jak naprawdę, giloszowe fale, znak wodny z lewej,
## osoba (król w koronie na złotych, twarz na dolarach i jenach) albo brama z gwiazdami (euro), nominał w rogach, nazwa.
func _bn_paint_real(b: Dictionary) -> Image:
	var W := BN_BW
	var H := BN_BH
	var img := new_img(W, H)
	var name := str(b.get("cur", ""))
	var nom := int(b.get("nom", 0))
	var e: Array = BN_REAL.get("%s|%d" % [name, nom], ["#c4c8c4", "#9da3a1", "#33403d", "twarz", {"gender": "m"}])
	var bg := Color(e[0])
	var pat := Color(e[1])
	var ink := Color(e[2])
	img.fill(bg)
	var m := PackedByteArray()
	m.resize(W * H)
	m.fill(1)
	# gilosz: cienkie fale jedna pod drugą
	for x in W:
		for k in 6:
			var y := 4 + k * 6 + roundi(sin(x * 0.16 + k * 0.9) * 2.4 + sin(x * 0.05 + k) * 2.0)
			_bn_set(img, m, x, y, pat)
	var dollar := name == "Dollar"
	# znak wodny: jaśniejsze pole z lewej (na dolarze jasny margines dookoła)
	if dollar:
		for y in H:
			for x in W:
				if x < 3 or y < 3 or x >= W - 3 or y >= H - 3:
					img.set_pixel(x, y, shade(bg, 0.45))
		for x in range(3, W - 3):
			img.set_pixel(x, 3, ink)
			img.set_pixel(x, H - 4, ink)
		for y in range(3, H - 3):
			img.set_pixel(3, y, ink)
			img.set_pixel(W - 4, y, ink)
	else:
		R(img, shade(bg, 0.4), 2, 15, 15, 22)
		# pasek zabezpieczający
		for y in range(0, H, 2):
			R(img, shade(ink, 0.35), 19, y, 1, 1)
	var cen := Vector2i(W / 2, H / 2) if dollar else Vector2i(58, H / 2)
	var rr := 14
	var hi := _bn_hi(bg)
	var pal := {"k": ink, "m": pat, "d": shade(pat, -0.2), "l": hi}
	if str(e[3]) == "brama":
		_bn_gate(img, m, cen, nom, pal, bg, name == "Yen")
	else:
		for dy in range(-rr - 1, rr + 2):
			for dx in range(-rr, rr + 1):
				if dx * dx + dy * dy <= (rr + 0.4) * (rr + 0.4):
					_bn_set(img, m, cen.x + dx, cen.y + dy, ink if dx * dx + dy * dy > (rr - 0.7) * (rr - 0.7) else hi)
		var look := {"gender": "m", "age": 1, "skin": 1, "hair": 1, "hairStyle": 0, "top": 3, "topStyle": 2, "pants": 0, "hat": -1, "glasses": 0, "beard": 0}
		look.merge(e[4], true)
		_bn_face(img, m, look, cen, rr, ink, hi, str(e[3]) == "król", true)
	var ns := str(nom)
	var sign := _bn_real_sign(name)
	if dollar:
		# nominał we wszystkich rogach, znak obok
		for c in [Vector2i(6, 6), Vector2i(W - 6 - _txt_w(ns), 6), Vector2i(6, H - 11), Vector2i(W - 6 - _txt_w(ns), H - 11)]:
			_bn_box(img, Rect2i(c - Vector2i(1, 1), Vector2i(_txt_w(ns) + 2, 7)), bg)
			_txt(img, ns, c.x, c.y, ink)
		_bn_draw_sign(img, sign, Vector2i(11, 15), true, ink)
		# pieczęć z prawej, nazwa na dole
		for dy in range(-5, 6):
			for dx in range(-5, 6):
				var d2 := dx * dx + dy * dy
				if d2 <= 27:
					img.set_pixel(65 + dx, 20 + dy, ink if d2 > 16 or (d2 < 7 and d2 > 1) else shade(bg, 0.3))
		var dw := _txt_w("DOLLAR")
		_bn_box(img, Rect2i((W - dw) / 2 - 1, H - 11, dw + 2, 7), shade(bg, 0.45))
		_txt(img, "DOLLAR", (W - dw) / 2, H - 10, ink)
	else:
		var big := ns.length() <= 3
		var nw := ns.length() * 8 - 2 if big else _txt_w(ns)
		_bn_box(img, Rect2i(2, 2, nw + 3, 12 if big else 8), bg)
		if big:
			_bn_txt2(img, ns, 3, 3, ink)
		else:
			_txt(img, ns, 4, 4, ink)
		_bn_draw_sign(img, sign, Vector2i(23, 18), true, ink)
		_bn_box(img, Rect2i(W - 4 - _txt_w(ns), H - 8, _txt_w(ns) + 4, 8), bg)
		_txt(img, ns, W - 2 - _txt_w(ns), H - 7, ink)
		var tw := _txt_w(name)
		_bn_box(img, Rect2i(22, H - 9, tw + 2, 7), bg)
		_txt(img, name, 23, H - 8, ink)
	for x in W:
		img.set_pixel(x, 0, shade(bg, -0.45))
		img.set_pixel(x, H - 1, shade(bg, -0.45))
	for y in H:
		img.set_pixel(0, y, shade(bg, -0.45))
		img.set_pixel(W - 1, y, shade(bg, -0.45))
	return img


func _bn_box(img: Image, r: Rect2i, c: Color) -> void:
	img.fill_rect(r.intersection(Rect2i(0, 0, img.get_width(), img.get_height())), c)


## Brama z prawdziwego euro (co nominał inna) i krąg gwiazd; na 2000 jenów brama z szerokim dachem.
func _bn_gate(img: Image, m: PackedByteArray, cen: Vector2i, nom: int, pal: Dictionary, bg: Color, japan: bool) -> void:
	var k: Color = pal.k
	var fill: Color = pal.l
	if japan:
		for i in 3:
			R(img, k, cen.x - 16 + i * 2, cen.y - 12 + i * 2, 32 - i * 4, 1)
			R(img, pal.m, cen.x - 14 + i * 2, cen.y - 11 + i * 2, 28 - i * 4, 1)
		R(img, k, cen.x - 13, cen.y - 4, 26, 2)
		for x in [-11, -4, 3, 10]:
			R(img, k, cen.x + x, cen.y - 2, 2, 16)
		R(img, k, cen.x - 14, cen.y + 14, 28, 1)
		return
	for i in 12:
		var a := TAU * i / 12.0
		var p := cen + Vector2i(roundi(cos(a) * 17.0), roundi(sin(a) * 16.0))
		R(img, fill, p.x - 1, p.y, 3, 1)
		R(img, fill, p.x, p.y - 1, 1, 3)
	var idx := [5, 10, 20, 50, 100, 200, 500].find(nom)
	R(img, k, cen.x - 12, cen.y - 12, 25, 26)
	R(img, fill, cen.x - 11, cen.y - 11, 23, 25)
	R(img, k, cen.x - 11, cen.y - 8, 23, 1)
	# otwór bramy: prosty, półokrągły, ostry, z kolumnami, z łukami w głąb, nowoczesne szyby
	for y in range(-6, 14):
		for x in range(-8, 9):
			var inside := false
			match idx:
				0:
					inside = absi(x) <= 5 and y >= -3
				1:
					inside = absi(x) <= 6 and (y >= 0 or x * x + y * y <= 40)
				2:
					inside = absi(x) <= 6 and y >= -6 + absi(x) * absi(x) / 6
				3:
					inside = absi(x) <= 7 and (y >= 0 or x * x + y * y <= 50) and absi(x) != 4
				4:
					inside = absi(x) <= 7 and (y >= 0 or x * x + y * y <= 50) and x % 4 != 0
				5:
					inside = (absi(x) + y) % 5 != 0 and absi(x) <= 7
				_:
					inside = x % 4 != 0 and posmod(y, 5) != 0
			if inside:
				img.set_pixel(cen.x + x, cen.y + y, shade(k, 0.25))


## Czyści tło pod napisem (bez wzoru, tylko w masce m) i zwraca kolor napisu dla tego tła.
func _bn_clean(img: Image, m: PackedByteArray, box: Rect2i, cols: Dictionary, bb: Rect2i) -> Color:
	var W := img.get_width()
	var H := img.get_height()
	var sum := Color(0, 0, 0, 0)
	var n := 0
	for y in range(maxi(0, box.position.y), mini(H, box.end.y)):
		for x in range(maxi(0, box.position.x), mini(W, box.end.x)):
			var c := _bn_mix(cols, 0, x, y, bb)
			sum += c
			n += 1
			if m[y * W + x]:
				img.set_pixel(x, y, c)
	var avg := sum / float(maxi(1, n))
	return _bn_ink(Color(avg.r, avg.g, avg.b, 1.0), 0.62)


## Tablica sum (szybkie sprawdzanie, czy prostokąt mieści się w masce).
func _bn_sat(m: PackedByteArray, W: int, H: int) -> PackedInt32Array:
	var s := PackedInt32Array()
	s.resize((W + 1) * (H + 1))
	s.fill(0)
	for y in H:
		var row := 0
		for x in W:
			row += m[y * W + x]
			s[(y + 1) * (W + 1) + x + 1] = s[y * (W + 1) + x + 1] + row
	return s


func _bn_ok(sat: PackedInt32Array, W: int, H: int, r: Rect2i, taken: Array) -> bool:
	if r.position.x < 0 or r.position.y < 0 or r.end.x > W or r.end.y > H:
		return false
	var x0 := r.position.x
	var y0 := r.position.y
	var x1 := r.end.x
	var y1 := r.end.y
	var w1 := W + 1
	if sat[y1 * w1 + x1] - sat[y0 * w1 + x1] - sat[y1 * w1 + x0] + sat[y0 * w1 + x0] != r.size.x * r.size.y:
		return false
	for t in taken:
		if r.intersects(t):
			return false
	return true


## Najbliższe rogowi (corner: -1/0/1 w poziomie i w pionie; 0 = środek) miejsce na napis bw×bh z marginesem; szuka od
## rogów kształtu (_bn_bb), w rogu najdalej BN_CORNER_MAX pikseli od rogu.
func _bn_place(sat: PackedInt32Array, W: int, H: int, bw: int, bh: int, cen: Vector2i, corner: Vector2i, taken: Array, margin: int = 1, spread: int = 12) -> Vector2i:
	var area := _bn_bb if _bn_bb.has_area() else Rect2i(0, 0, W, H)
	var x0 := area.position.x
	var y0 := area.position.y
	var xr := area.end.x - bw
	var yb := area.end.y - bh
	var best := Vector2i(-1, -1)
	var bestd := BN_CORNER_MAX + 1 if corner.x != 0 else 1 << 20
	var w1 := W + 1
	var bw2 := bw + 2 * margin
	var bh2 := bh + 2 * margin
	var full := bw2 * bh2
	for dy in range(0, yb - y0 + 1):
		if dy >= bestd:
			break
		var y := y0 + dy if corner.y < 0 else yb - dy
		if (y + bh * 0.5 - cen.y) * corner.y < 0.0:
			break
		var ry := y - margin
		if ry < 0 or ry + bh2 > H:
			continue
		if corner.x == 0:
			for k in 2 * spread + 1:
				var dx := ((k + 1) / 2) * (1 if k % 2 == 1 else -1)
				var x := cen.x - bw / 2 + dx
				if _bn_ok(sat, W, H, Rect2i(x - margin, ry, bw2, bh2), taken):
					return Vector2i(x, y)
			continue
		for dx in range(0, xr - x0 + 1):
			if dx + dy >= bestd:
				break
			var x := x0 + dx if corner.x < 0 else xr - dx
			if (x + bw * 0.5 - cen.x) * corner.x < 0.0:
				break
			var rx := x - margin
			if rx < 0 or rx + bw2 > W:
				continue
			if sat[(ry + bh2) * w1 + rx + bw2] - sat[ry * w1 + rx + bw2] - sat[(ry + bh2) * w1 + rx] + sat[ry * w1 + rx] != full:
				continue
			if _bn_ok(sat, W, H, Rect2i(rx, ry, bw2, bh2), taken):
				best = Vector2i(x, y)
				bestd = dx + dy
				break
	return best


## Stan: nowy (bez zmian), zgięty, naderwany róg, sklejony taśmą, pogniecione; nieznany: bez zmian.
func _bn_state(img: Image, m0: PackedByteArray, state: String, rng: RandomNumberGenerator, bb: Rect2i) -> void:
	var W := img.get_width()
	var H := img.get_height()
	match state:
		"zgięty":
			var fx := bb.position.x + bb.size.x / 2
			for y in H:
				for x in range(bb.position.x, fx):
					if m0[y * W + x]:
						img.set_pixel(x, y, shade(img.get_pixel(x, y), -0.08))
				if m0[y * W + fx]:
					img.set_pixel(fx, y, shade(img.get_pixel(fx, y), -0.3))
				if fx + 1 < W and m0[y * W + fx + 1]:
					img.set_pixel(fx + 1, y, shade(img.get_pixel(fx + 1, y), 0.25))
		"naderwany róg":
			var top := -1000000
			for y in H:
				for x in W:
					if m0[y * W + x]:
						top = maxi(top, x - y)
			var depth := 11 + rng.randi_range(0, 3)
			# poszarpany brzeg: błądzenie losowe wzdłuż linii rozdarcia
			var jag := [0]
			for i in W + H:
				jag.append(clampi(int(jag[i]) + rng.randi_range(-1, 1), -3, 3))
			var torn := PackedByteArray()
			torn.resize(W * H)
			torn.fill(0)
			for y in H:
				for x in W:
					if m0[y * W + x] and (x - y) - (top - depth) + int(jag[x + y]) > 0:
						torn[y * W + x] = 1
						img.set_pixel(x, y, Color(0, 0, 0, 0))
			var fiber := Color("#f3efe6")
			for y in H:
				for x in W:
					var i := y * W + x
					if not m0[i] or torn[i]:
						continue
					if (x > 0 and torn[i - 1]) or (x < W - 1 and torn[i + 1]) or (y > 0 and torn[i - W]) or (y < H - 1 and torn[i + W]):
						img.set_pixel(x, y, fiber)
		"sklejony taśmą":
			var cx := bb.position.x + bb.size.x * rng.randf_range(0.3, 0.7)
			var slope := rng.randf_range(-0.35, 0.35)
			var cy := bb.position.y + bb.size.y / 2.0
			var tape := Color(0.93, 0.93, 0.96, 0.42)
			var edge := Color(0.97, 0.97, 1.0, 0.6)
			for y in range(maxi(0, bb.position.y - 1), mini(H, bb.end.y + 1)):
				var c := cx + (y - cy) * slope
				# rozdarcie pod taśmą
				var tx := roundi(c + (1 if posmod(y, 4) < 2 else -1) * 0.6)
				if tx >= 0 and tx < W and m0[y * W + tx]:
					img.set_pixel(tx, y, shade(img.get_pixel(tx, y), -0.35))
				for x in range(floori(c - 4.0), ceili(c + 4.0) + 1):
					if x < 0 or x >= W:
						continue
					var d := absf(x + 0.5 - c)
					if d > 3.6:
						continue
					var inside: bool = m0[y * W + x] == 1
					var near: bool = (y > 0 and m0[(y - 1) * W + x] == 1) or (y < H - 1 and m0[(y + 1) * W + x] == 1)
					if not inside and not near:
						continue
					var col := edge if d > 2.8 else tape
					if inside:
						img.set_pixel(x, y, img.get_pixel(x, y).blend(col))
					else:
						img.set_pixel(x, y, Color(col.r, col.g, col.b, 0.55))
		"pogniecione":
			# załamania: kawałki papieru trochę jaśniejsze albo ciemniejsze, ciemne linie między nimi
			var xs := PackedFloat32Array()
			var ys := PackedFloat32Array()
			var offs := PackedFloat32Array()
			for i in 7:
				xs.append(rng.randf_range(bb.position.x, bb.end.x))
				ys.append(rng.randf_range(bb.position.y, bb.end.y))
				offs.append(rng.randf_range(-0.1, 0.1))
			for y in H:
				for x in W:
					if not m0[y * W + x]:
						continue
					var d1 := 1e9
					var d2 := 1e9
					var i1 := 0
					for i in 7:
						var dx := x + 0.5 - xs[i]
						var dy := y + 0.5 - ys[i]
						var d := dx * dx + dy * dy
						if d < d1:
							d2 = d1
							d1 = d
							i1 = i
						elif d < d2:
							d2 = d
					var c := img.get_pixel(x, y)
					var o := offs[i1]
					c = c.lerp(Color(1, 1, 1, c.a), o) if o > 0.0 else c.lerp(Color(0, 0, 0, c.a), -o)
					if sqrt(d2) - sqrt(d1) < 0.9:
						c = c.lerp(Color(0, 0, 0, c.a), 0.2)
					img.set_pixel(x, y, c)


## Mały banknot (np. na podłodze wagonu, 16×8): kształt, kolor, jasny środek, obwódka.
func _bn_small(b: Dictionary, w: int, h: int) -> Image:
	var img := new_img(w, h)
	var shape := str(b.get("shape", ""))
	var r := _bn_rect(shape, w, h)
	var poly := _bn_poly(shape, r)
	var m := _bn_shape_mask(shape, poly, r, w, h)
	var bb := _bn_bbox(m, w, h)
	var cols := _bn_colors(str(b.get("color", "")))
	var re = BN_REAL.get("%s|%d" % [str(b.get("cur", "")), int(b.get("nom", 0))]) if bool(b.get("real", false)) else null
	if re != null:
		cols = {"a": [Color(re[0]), Color(re[1]), Color(re[2])], "b": []}
	_bn_fill(img, m, cols, bb)
	var cen := _bn_centroid(m, w, h)
	var bg := _bn_mix(cols, 0, cen.x, cen.y, bb)
	var hi := _bn_hi(bg)
	var rr := maxi(1, h / 6)
	for dy in range(-rr, rr + 1):
		for dx in range(-rr, rr + 1):
			if dx * dx + dy * dy <= (rr + 0.5) * (rr + 0.5):
				_bn_set(img, m, cen.x + dx, cen.y + dy, hi)
	_bn_set(img, m, cen.x, cen.y, shade(hi, -0.7))
	_bn_outline(img, m, cols, bb)
	return img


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
