extends Node
## Proceduralne tekstury pixel-art (port sprites.js) oraz części postaci do animacji w scenie.
## Wszystko powstaje z prostokątów na małych Image i trafia do cache jako ImageTexture.
## Metody R/P/E/G/shade są używane też przez scenę (world_art.gd).

# ---------- paleta osób ----------

const SKIN := [Color("#f0c8a4"), Color("#dba67c"), Color("#b67c52"), Color("#875737"), Color("#583524")]
const HAIR := [Color("#17120f"), Color("#4a2d1a"), Color("#8b5a2c"), Color("#d0a84e"), Color("#b5432a"), Color("#8f9597"), Color("#e6e2d8")]
const TOP := [Color("#8a2f2c"), Color("#2e4f86"), Color("#3f7a52"), Color("#c0923a"), Color("#6d4a86"), Color("#d3ccb8"), Color("#38383f"), Color("#c0663a")]
const PANTS := [Color("#2b2f3a"), Color("#4a3a2a"), Color("#3b4a3a"), Color("#6a6458"), Color("#1c1c20"), Color("#5a2f34")]
const HATS := [
	[Color("#7a6742"), Color("#54462b")],
	[Color("#131318"), Color("#8e2320")],
	[Color("#a8324a"), Color("#7a2035")],
	[Color("#d9cba8"), Color("#8e2320")],
]
const INK := Color("#1a1510")
const WHITE_EYE := Color("#f2ede0")
const SHOE := Color("#17130f")
const LIP_F := Color("#a8433f")
const BLUSH := Color("#e88f80")
const MOUTH_IN := Color("#3a1210")
const LAMPA := Color("#f0b04a")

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
		+ (1 if str(L.get("gender", "m")) == "f" else 0) * 2419200)


func _hair_color(L: Dictionary) -> Color:
	if _li(L, "age", 1) == 2 and _li(L, "hair") < 5:
		return Color("#b4b7b3")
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
	var top: Color = TOP[clampi(_li(L, "top"), 0, 7)]
	g["top"] = top
	g["topD"] = shade(top, -0.3)
	g["topL"] = shade(top, 0.24)
	var pants: Color = PANTS[clampi(_li(L, "pants"), 0, 5)]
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
		"SL":
			_side_legs(img, g, bits[1])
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
	match _li(L, "topStyle"):
		1:
			R(img, Color("#e6dfcc"), cx - 2, tt, 5, 8)
			R(img, Color("#8e2320"), cx, tt + 1, 1, 8)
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
	match _li(L, "topStyle"):
		1:
			R(img, Color("#e6dfcc"), cx + w - 5, tt, 2, 6)
			R(img, Color("#8e2320"), cx + w - 4, tt + 1, 1, 7)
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
	if _li(L, "glasses"):
		var gc := Color("#e8e4da") if _li(L, "skin") >= 3 else Color("#17130f")
		for gx in [cx - 5 + sh, cx + 1 + sh]:
			R(img, gc, gx, ey - 1, 4, 1)
			R(img, gc, gx, ey + 2, 4, 1)
			R(img, gc, gx, ey - 1, 1, 4)
			R(img, gc, gx + 3, ey - 1, 1, 4)
		R(img, gc, cx - 1 + sh, ey, 2, 1)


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
	if _li(L, "glasses"):
		var gc := Color("#e8e4da") if _li(L, "skin") >= 3 else Color("#17130f")
		R(img, gc, cx - 6, ey - 1, 1, 1)
		R(img, gc, cx + 6, ey - 1, 1, 1)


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
	if _li(L, "glasses"):
		var gc := Color("#e8e4da") if _li(L, "skin") >= 3 else Color("#17130f")
		R(img, gc, cx + 2, ey - 1, 4, 1)
		R(img, gc, cx + 2, ey + 2, 4, 1)
		R(img, gc, cx + 2, ey - 1, 1, 4)
		R(img, gc, cx + 5, ey - 1, 1, 4)
		R(img, gc, cx - 1, ey, 3, 1)


## Rekwizyty (niezależne od wyglądu): paper, paperS, book, bookS, food, z
func prop(id: String) -> Texture2D:
	return _cached("prop_" + id, func():
		var img: Image
		match id:
			"paper":
				img = new_img(15, 11)
				R(img, Color("#e8e1cc"), 0, 0, 15, 11)
				R(img, Color("#c9c0a6"), 7, 0, 1, 11)
				for y in [2, 4, 6, 8]:
					R(img, Color("#8c8472"), 1, y, 5, 1)
					R(img, Color("#8c8472"), 9, y, 5, 1)
				R(img, Color("#2d2924"), 1, 1, 5, 1)
				R(img, Color("#8e2320"), 9, 1, 3, 1)
			"paperS":
				img = new_img(4, 12)
				P(img, Color("#e8e1cc"), [0, 1, 4, 0, 4, 11, 0, 12])
				R(img, Color("#8c8472"), 1, 3, 2, 1)
				R(img, Color("#8c8472"), 1, 6, 2, 1)
			"book":
				img = new_img(7, 5)
				R(img, Color("#8e2320"), 0, 0, 7, 5)
				R(img, Color("#efe6cf"), 1, 1, 5, 3)
				R(img, Color("#5a1418"), 3, 0, 1, 5)
			"bookS":
				img = new_img(3, 6)
				R(img, Color("#8e2320"), 0, 0, 3, 6)
				R(img, Color("#efe6cf"), 1, 0, 2, 6)
			"food":
				img = new_img(4, 4)
				R(img, Color("#c9493f"), 0, 1, 4, 3)
				R(img, Color("#e07a6a"), 1, 1, 1, 1)
				R(img, Color("#4a3628"), 2, 0, 1, 1)
			"bread":
				img = new_img(5, 3)
				R(img, Color("#c48a2a"), 0, 0, 5, 3)
				R(img, Color("#e8b860"), 1, 0, 3, 1)
			"bottle":
				img = new_img(3, 7)
				R(img, Color("#2f5a3e"), 0, 2, 3, 5)
				R(img, Color("#2f5a3e"), 1, 0, 1, 2)
				R(img, Color("#7a4a14"), 1, 0, 1, 1)
				R(img, Color("#8fc89a"), 0, 3, 1, 2)
			"bottleLap":
				img = new_img(7, 3)
				R(img, Color("#2f5a3e"), 0, 0, 5, 3)
				R(img, Color("#2f5a3e"), 5, 1, 2, 1)
				R(img, Color("#7a4a14"), 6, 1, 1, 1)
				R(img, Color("#8fc89a"), 1, 0, 2, 1)
			_:
				img = new_img(3, 3)
				R(img, Color("#efe6cf"), 0, 0, 3, 1)
				R(img, Color("#efe6cf"), 1, 1, 1, 1)
				R(img, Color("#efe6cf"), 0, 2, 3, 1)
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
	var top: Color = TOP[clampi(_li(L, "top"), 0, 7)]
	var topD := shade(top, -0.3)
	var topL := shade(top, 0.24)
	var hc := _hair_color(L)
	var hd := shade(hc, -0.3)
	var ink := INK

	R(g0, Color("#27352f"), 0, 0, 40, 40)
	E(g0, Color("#3a4c43"), 20, 19, 18, 18)

	var sh := 12 if f else 15
	R(g0, top, cx - sh, 34, sh * 2, 6)
	R(g0, top, cx - sh + 2, 32, sh * 2 - 4, 2)
	R(g0, topD, cx + sh - 3, 32, 3, 8)

	var ht := 11 if old else (9 if young else 10)
	R(g0, skinD, cx - 4, ht + 17, 8, 7)

	match _li(L, "topStyle"):
		1:
			P(g0, Color("#e6dfcc"), [cx - 5, 31, cx + 5, 31, cx + 1, 40, cx - 1, 40])
			R(g0, Color("#8e2320"), cx - 1, 33, 2, 7)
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

	R(g0, skin, cx - 9, ht, 18, 19)
	R(g0, skinD, cx + 7, ht + 1, 2, 17)
	R(g0, Color("#3a4c43"), cx - 9, ht + 18, 2, 1)
	R(g0, Color("#3a4c43"), cx + 7, ht + 18, 2, 1)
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

	var brow := Color("#b4b7b3") if old else hd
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
			R(g0, Color("#b5764e"), cx - 6, ey + 4, 1, 1)
			R(g0, Color("#b5764e"), cx + 6, ey + 5, 1, 1)

	if _li(L, "beard"):
		R(g0, hc, cx - 9, ht + 12, 18, 8)
		R(g0, hc, cx - 7, ht + 20, 14, 3)
		R(g0, hc, cx - 4, ht + 23, 8, 2)
		R(g0, hd, cx - 9, ht + 12, 1, 7)
		R(g0, lip, cx - 3, ey + 9, 7, 1)
		R(g0, skin, cx - 4, ey + 7, 9, 1)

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

	if _li(L, "glasses"):
		var gc := Color("#e8e4da") if _li(L, "skin") >= 3 else Color("#17130f")
		for lx in [cx - 9, cx + 2]:
			R(g0, gc, lx, ey - 2, 7, 1)
			R(g0, gc, lx, ey + 4, 7, 1)
			R(g0, gc, lx, ey - 2, 1, 7)
			R(g0, gc, lx + 6, ey - 2, 1, 7)
		R(g0, gc, cx - 2, ey, 4, 1)

	var edge := Color("#141c19")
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
	R(img, rgba(240, 230, 200, 0.5), 7, 0, 1, 40)
	R(img, rgba(240, 230, 200, 0.35), 0, 28, 40, 1)


func portrait(look: Dictionary, size: int = 64, faded: bool = false) -> Texture2D:
	return _cached("por%d|%d|%s" % [look_hash(look), size, faded], func():
		var base := new_img(40, 40)
		_paint_bust(base, look)
		if faded:
			_fade(base)
		return blit(base, size))


# ---------- przedmioty (16×16) ----------

var ICON_PAL := {
	"k": Color("#231d15"), "w": Color("#efe6cf"), "p": Color("#d8c8a4"), "q": Color("#a8926a"), "g": Color("#b4bcbf"), "G": Color("#6e7a7f"), "H": Color("#3a4347"),
	"y": Color("#f4c261"), "Y": Color("#c48a2a"), "o": Color("#7a4a14"), "r": Color("#c9493f"), "R": Color("#8e2320"), "D": Color("#5a1418"), "f": Color("#efb3ab"),
	"F": Color("#cc6f69"), "s": Color("#8cc7b5"), "S": Color("#4a8574"), "b": Color("#4a70a0"), "B": Color("#2c4a6e"), "v": Color("#9a78c0"), "V": Color("#5a4080"),
	"n": Color("#2f5a3e"), "N": Color("#6fa070"), "W": Color("#ffffff"), "E": Color("#a8ecff"), "e": Color("#4aa6c8"),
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
	"drugi_bilet": ["................", "................", ".pppppppppppppp.", ".pqqqqqqqqqqqqp.", ".pqRRRRqkkkkkqp.", ".pqRyyRqqqqqqqp.",
		".pqRyyRqkkkkqq..", ".pqRRRRqqqqqq...", ".pqqqqqqkkkqq...", ".pqkkkkqqqqqqqp.", ".pqqqqqqkkkkkqp.", ".pqqqqqqqqqqqqp.",
		".pppppppppppppp.", "................", "................", "................"],
	"echa": ["................", ".....eeeeee.....", "...ee......ee...", "..e...EEEE...e..", ".e..EE....EE..e.", ".e.E...WW...E.e.",
		"e..E..WWWW..E..e", "e..E..WWWW..E..e", ".e.E...WW...E.e.", ".e..EE....EE..e.", "..e...EEEE...e..", "...ee......ee...",
		".....eeeeee.....", "................", "................", "................"],
	"nieznane": ["................", ".....kkkkkk.....", "....kyyyyyyk....", "...kyykkkkyyk...", "...kykk..kkyk...", ".........kyyk...",
		"........kyyk....", ".......kyyk.....", ".......kyk......", ".......kyk......", ".......kkk......", "................",
		".......kyk......", ".......kkk......", "................", "................"],
}


func icon_base(id: String) -> Image:
	var img := new_img(16, 16)
	G(img, ICONS_X[id] if ICONS_X.has(id) else ICONS.get(id, ICONS["nieznane"]), ICON_PAL)
	return img


func icon_tex16(id: String) -> Texture2D:
	return _cached("ic16_" + id, func(): return icon_base(id))


func item_icon(id: String, size: int = 32) -> Texture2D:
	return _cached("ic%s|%d" % [id, size], func(): return blit(icon_base(id), size))


# ---------- pupile (26×20) ----------

var CAT_PAL := {"C": Color("#7d818c"), "D": Color("#5a5e69"), "W": Color("#dcd9d0"), "y": Color("#f0b04a"), "Y": Color("#1a1510"), "p": Color("#d98a8a"), "k": Color("#191a20")}
var DOG_PAL := {"B": Color("#a4733f"), "D": Color("#6e4823"), "L": Color("#d2aa74"), "k": Color("#1c140c"), "Y": Color("#1a1510"), "t": Color("#d9606a"), "n": Color("#15110c")}
var RAB_PAL := {"W": Color("#ddd7ca"), "D": Color("#aaa397"), "p": Color("#d98a9a"), "k": Color("#221d1a"), "Y": Color("#b3302a")}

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


## Obraz pupila. pose: walk0 | walk1 | sit | sleep. Grafika bazowa patrzy w lewo.
func pet_image(kind: String, pose: String) -> Image:
	var k := kind if kind in ["cat", "dog", "rabbit"] else "cat"
	var img := new_img(26, 20)
	var rows := _pet_rows(k, 1 if pose == "walk1" else 0)
	var body_ch: String = {"cat": "C", "dog": "B", "rabbit": "W"}[k]
	if pose == "sleep":
		# leży niżej, bez nóg, z zamkniętymi oczami
		var out: Array = ["", "", ""]
		for i in 17:
			out.append(String(rows[i]).replace("Y", body_ch).replace("y", body_ch))
		G(img, out, _pet_pal(k))
		var eye_xs: Array = {"cat": [6, 10], "dog": [6, 11], "rabbit": [4, 11]}[k]
		var eye_y: int = {"cat": 8, "dog": 8, "rabbit": 12}[k]
		for ex in eye_xs:
			R(img, Color("#1a1510"), ex, eye_y, 2, 1)
		return img
	if pose == "sit":
		var out2: Array = [""]
		for i in 18:
			out2.append(rows[i])
		G(img, out2, _pet_pal(k))
		return img
	G(img, rows, _pet_pal(k))
	return img


func pet_tex(kind: String, pose: String, flip := false) -> Texture2D:
	return _cached("pt%s|%s|%s" % [kind, pose, flip], func():
		var im := pet_image(kind, pose)
		return flipped(im) if flip else im)


func pet(kind: String, size: int = 96, frame: int = 0) -> Texture2D:
	return _cached("pet%s|%d|%d" % [kind, size, frame], func(): return blit(pet_image(kind, "walk1" if frame % 2 == 1 else "walk0"), size))


# ---------- zwierzęta w wagonie ----------

var VERMIN_PAL := {
	"k": Color("#0e0c0a"), "G": Color("#6b5f50"), "D": Color("#3f3730"), "p": Color("#d98a8a"), "y": Color("#f0b04a"), "V": Color("#4a3a5a"), "r": Color("#d83a2a"), "R": Color("#a33a24"), "o": Color("#d0713a"),
	"B": Color("#2b3244"), "S": Color("#46506a"), "A": Color("#e0a23a"), "W": Color("#e6dfcc"), "b": Color("#4a3628"), "d": Color("#2c2018"), "g": Color("#6e5840"),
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
			img = tinted(img, Color("#fff4dc"))
		return img)


# ---------- demon ----------

const PIPS := {
	1: [[1, 1]], 2: [[0, 0], [2, 2]], 3: [[0, 0], [1, 1], [2, 2]], 4: [[0, 0], [2, 0], [0, 2], [2, 2]],
	5: [[0, 0], [2, 0], [1, 1], [0, 2], [2, 2]], 6: [[0, 0], [2, 0], [0, 1], [2, 1], [0, 2], [2, 2]],
}
var DM := {
	"coat": Color("#4a1115"), "coatD": Color("#2c090c"), "coatL": Color("#6e1c20"), "brass": Color("#c49433"), "bone": Color("#d9ccb0"), "boneD": Color("#a4957a"), "crack": Color("#5a4c3a"),
	"iron": Color("#16141a"), "ironL": Color("#747882"), "cap": Color("#3b0d11"), "ink": Color("#0b0d0c"),
}
const EYES := {"calm": [5, 2, "#f0b04a"], "grin": [6, 6, "#fff0c0"], "angry": [1, 1, "#ff4030"]}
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


func _rail_horn(img: Image, pts: Array) -> void:
	for i in pts.size() - 1:
		var a: Array = pts[i]
		var b: Array = pts[i + 1]
		P(img, DM.iron, [a[0] - a[2], a[1], a[0] + a[2], a[1] + 1, b[0] + b[2], b[1] + 1, b[0] - b[2], b[1]])
	for i in pts.size() - 1:
		var a: Array = pts[i]
		var b: Array = pts[i + 1]
		var steps := maxi(absi(b[0] - a[0]), absi(b[1] - a[1]))
		for t in steps + 1:
			var x: float = a[0] + (b[0] - a[0]) * float(t) / steps
			var y: float = a[1] + (b[1] - a[1]) * float(t) / steps
			R(img, DM.ironL, roundi(x), roundi(y) - 1, 1, 1)
		var mx := roundi((a[0] + b[0]) / 2.0)
		var my := roundi((a[1] + b[1]) / 2.0)
		R(img, DM.ironL, mx - a[2] - 2, my, a[2] * 2 + 4, 1)


func _demon_bust(img: Image, mood: String) -> void:
	var c := DM
	var eye: Array = EYES.get(mood, EYES["calm"])
	var ec := Color(eye[2])
	P(img, c.coat, [0, 96, 8, 80, 28, 72, 68, 72, 88, 80, 96, 96])
	P(img, c.coatD, [48, 72, 68, 72, 88, 80, 96, 96, 48, 96])
	R(img, c.brass, 8, 78, 20, 2)
	R(img, c.brass, 68, 78, 20, 2)
	for x in range(9, 28, 3):
		R(img, c.brass, x, 80, 1, 5)
	for x in range(69, 88, 3):
		R(img, c.brass, x, 80, 1, 5)
	P(img, c.coatL, [26, 68, 38, 80, 48, 88, 58, 80, 70, 68, 72, 76, 58, 92, 48, 96, 38, 92, 24, 76])
	R(img, c.brass, 47, 86, 3, 3)
	R(img, c.brass, 47, 93, 3, 3)
	_die(img, 28, 74, 7, 3, c.brass, c.ink)
	_die(img, 61, 74, 7, 4, c.brass, c.ink)
	P(img, c.bone, [30, 28, 66, 28, 71, 44, 64, 66, 55, 82, 41, 82, 32, 66, 25, 44])
	P(img, c.boneD, [48, 28, 66, 28, 71, 44, 64, 66, 55, 82, 48, 82])
	R(img, c.crack, 37, 30, 1, 6)
	R(img, c.crack, 38, 35, 1, 4)
	R(img, c.crack, 39, 38, 2, 1)
	R(img, c.crack, 60, 54, 1, 6)
	R(img, c.crack, 58, 59, 3, 1)
	R(img, c.crack, 34, 58, 1, 8)
	P(img, c.crack, [29, 52, 35, 56, 35, 62, 32, 60])
	P(img, c.crack, [67, 52, 61, 56, 61, 62, 64, 60])
	R(img, c.ink, 30, 37, 16, 16)
	R(img, c.ink, 50, 37, 16, 16)
	_die(img, 32, 39, 12, eye[0], Color("#1b171c"), ec)
	_die(img, 52, 39, 12, eye[1], Color("#1b171c"), ec)
	var tooth := Color("#efe8d6")
	if mood == "grin":
		P(img, c.ink, [29, 58, 67, 58, 62, 72, 50, 78, 46, 78, 34, 72])
		for x in range(31, 65, 4):
			P(img, tooth, [x, 58, x + 3, 58, x + 1.5, 64])
		for x in range(37, 59, 4):
			P(img, tooth, [x, 76, x + 3, 76, x + 1.5, 70])
	elif mood == "angry":
		P(img, c.ink, [34, 60, 62, 60, 58, 78, 38, 78])
		P(img, Color("#8e2320"), [39, 72, 57, 72, 55, 78, 41, 78])
		for x in range(35, 60, 5):
			P(img, tooth, [x, 60, x + 4, 60, x + 2, 67])
	else:
		R(img, c.ink, 35, 66, 26, 1)
		for x in range(37, 60, 4):
			R(img, c.ink, x, 64, 1, 5)
	P(img, c.cap, [24, 8, 72, 8, 74, 24, 22, 24])
	P(img, shade(c.cap, 0.14), [24, 8, 72, 8, 72, 11, 24, 11])
	R(img, c.ink, 24, 24, 48, 4)
	R(img, c.brass, 24, 26, 48, 1)
	P(img, c.ink, [26, 28, 70, 28, 76, 34, 20, 34])
	P(img, c.ironL, [30, 30, 40, 30, 38, 31, 30, 31])
	_die(img, 43, 12, 10, 1, c.brass, Color("#8e2320"))
	_rail_horn(img, [[30, 20, 3], [20, 18, 3], [11, 10, 2], [7, 0, 1]])
	_rail_horn(img, [[66, 20, 3], [76, 18, 3], [85, 10, 2], [89, 0, 1]])
	P(img, c.bone, [70, 96, 74, 84, 80, 80, 86, 84, 84, 96])
	P(img, c.boneD, [78, 86, 84, 84, 84, 96, 78, 96])
	for fx in [72, 77, 82]:
		R(img, c.bone, fx, 68, 2, 14)
		R(img, c.crack, fx, 74, 2, 1)
	_die(img, 73, 60, 12, 1 if mood == "angry" else 6, tooth, Color("#8e2320"))
	for fx in [71, 84]:
		R(img, c.bone, fx, 64, 2, 12)


func _demon_full(img: Image, mood: String) -> void:
	var c := DM
	var eye: Array = EYES.get(mood, EYES["calm"])
	var ec := Color(eye[2])
	var cx := 38
	var hem: Array = []
	var x := 66
	while x >= 8:
		hem.append(x)
		hem.append(170 + ((x * 7) % 8))
		x -= 6
	var pts: Array = [24, 56, 52, 56, 66, 66, 72, 168]
	pts.append_array(hem)
	pts.append_array([4, 168, 10, 66])
	P(img, c.coat, pts)
	P(img, c.coatD, [cx, 56, 52, 56, 66, 66, 72, 168, 66, 172, cx, 172])
	R(img, c.coatD, cx - 1, 76, 2, 96)
	R(img, c.brass, cx - 5, 76, 2, 2)
	R(img, c.brass, cx + 3, 76, 2, 2)
	for y in range(88, 150, 14):
		R(img, c.brass, cx - 5, y, 2, 2)
		R(img, c.brass, cx + 3, y, 2, 2)
	R(img, c.ink, 12, 112, 52, 3)
	R(img, c.brass, cx - 3, 111, 6, 5)
	for y in range(116, 136, 3):
		R(img, c.brass, 52, y, 1, 2)
	R(img, Color("#9aa3a6"), 49, 136, 7, 5)
	P(img, c.coatL, [10, 64, 18, 62, 16, 118, 8, 120])
	P(img, c.coatL, [58, 62, 66, 64, 68, 120, 60, 118])
	R(img, c.bone, 8, 120, 8, 5)
	R(img, c.bone, 60, 120, 8, 5)
	for i in 4:
		R(img, c.bone, 7 + i * 3, 125, 2, 13 + (i % 2) * 3)
		R(img, c.bone, 60 + i * 3, 125, 2, 13 + ((i + 1) % 2) * 3)
	var tooth := Color("#efe8d6")
	_die(img, 58, 138, 10, 6, tooth, Color("#8e2320"))
	R(img, c.brass, 8, 60, 14, 2)
	R(img, c.brass, 54, 60, 14, 2)
	for xx in range(9, 22, 3):
		R(img, c.brass, xx, 62, 1, 4)
	for xx in range(55, 68, 3):
		R(img, c.brass, xx, 62, 1, 4)
	P(img, c.coatL, [26, 50, 34, 58, 38, 64, 42, 58, 50, 50, 52, 58, 42, 68, 38, 70, 34, 68, 24, 58])
	P(img, c.bone, [26, 22, 50, 22, 53, 32, 48, 46, 42, 56, 34, 56, 28, 46, 23, 32])
	P(img, c.boneD, [cx, 22, 50, 22, 53, 32, 48, 46, 42, 56, cx, 56])
	R(img, c.crack, 30, 24, 1, 6)
	_die(img, 26, 29, 10, eye[0], Color("#110e12"), ec)
	_die(img, 40, 29, 10, eye[1], Color("#110e12"), ec)
	if mood == "grin":
		P(img, c.ink, [27, 42, 49, 42, 46, 50, 40, 53, 36, 53, 30, 50])
		for xx in range(29, 48, 3):
			R(img, tooth, xx, 42, 2, 3)
	elif mood == "angry":
		P(img, c.ink, [30, 43, 46, 43, 44, 53, 32, 53])
		R(img, Color("#8e2320"), 33, 49, 10, 4)
		for xx in range(31, 45, 3):
			R(img, tooth, xx, 43, 2, 3)
	else:
		R(img, c.ink, 30, 47, 16, 1)
		for xx in range(31, 46, 3):
			R(img, c.ink, xx, 45, 1, 4)
	P(img, c.cap, [23, 6, 53, 6, 55, 18, 21, 18])
	R(img, c.ink, 22, 18, 32, 3)
	R(img, c.brass, 22, 19, 32, 1)
	P(img, c.ink, [24, 21, 52, 21, 56, 25, 20, 25])
	_die(img, 34, 8, 8, 1, c.brass, Color("#8e2320"))
	_rail_horn(img, [[26, 14, 2], [18, 12, 2], [11, 7, 2], [8, 0, 1]])
	_rail_horn(img, [[50, 14, 2], [58, 12, 2], [65, 7, 2], [68, 0, 1]])


func demon_full(mood: String) -> Texture2D:
	var m := mood if EYES.has(mood) else "calm"
	return _cached("dmF" + m, func():
		var img := new_img(DEMON_W, DEMON_H)
		_demon_full(img, m)
		return img)


func demon(size: int = 264, mood: String = "calm") -> Texture2D:
	var m := mood if EYES.has(mood) else "calm"
	return _cached("dmB%s|%d" % [m, size], func():
		var img := new_img(96, 96)
		_demon_bust(img, m)
		return blit(img, size))


# ---------- ludzik z tablicy anatomicznej (64×64) ----------

var BODY_C := {
	"line": Color("#231d15"), "ok": Color("#c9a27a"), "okD": Color("#a07a55"), "lost": Color("#b0352c"), "steel": Color("#8b979c"), "steelD": Color("#566065"), "brass": Color("#c49433"),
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
		R(img, Color("#120d0b"), x, y, w, h)
		for i in mini(w, h):
			R(img, c.lost, x + i, y + i, 1, 1)
			R(img, c.lost, x + w - 1 - i, y + i, 1, 1)
		return
	if state == "proteza":
		R(img, Color("#8cc7b5"), x, y, w, h)
		R(img, Color("#4a8574"), x, y, w, 1)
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
		_organ(img, st.call("pluco"), 25, 20, 7, 9, Color("#d98a8a"))
		_organ(img, st.call("watroba"), 33, 25, 8, 6, Color("#8a3a2c"))
		_organ(img, st.call("zoladek"), 26, 32, 9, 7, Color("#d67f6a"))
		return blit(img, size))


# =====================================================================
# Rozbudowa (EXPANSION.md): ikony ekwipunku, karty, żywioły, dzieci
# =====================================================================

const ArtScript = preload("res://scenes/train/world_art.gd")

const ICONS_X := {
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


func faction_color(id: String) -> Color:
	if Data.x.has("factions"):
		for f in Data.x.factions:
			if f.id == id:
				return Color(f.color)
	return Color("#8a8478")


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
		E(img, Color("#231d15"), 4, 4, 4, 4)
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
		var ink := Color("#231d15")
		R(img, ink, 0, 0, 48, 72)
		R(img, fc, 1, 1, 46, 70)
		R(img, shade(fc, -0.35), 1, 70, 46, 1)
		R(img, shade(fc, 0.3), 1, 1, 46, 1)
		R(img, Color("#e6d9bb"), 3, 3, 42, 66)
		R(img, fc.lerp(Color("#e6d9bb"), 0.75), 3, 3, 42, 8)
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
						bust.set_pixel(xx, yy, px.lerp(Color("#5fa04a"), 0.3))
		img.blend_rect(bust, Rect2i(0, 0, 40, 40), Vector2i(4, 13))
		if poison:
			R(img, ink, 37, 14, 7, 8)
			R(img, Color("#8fe07a"), 38, 15, 5, 3)
			R(img, Color("#8fe07a"), 39, 18, 3, 2)
			R(img, ink, 39, 16, 1, 1)
			R(img, ink, 41, 16, 1, 1)
		R(img, fc.lerp(Color("#e6d9bb"), 0.6), 3, 55, 42, 1)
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
