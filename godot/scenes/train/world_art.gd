extends RefCounted
## Statyczna grafika sceny (port scene.js): wnętrze wagonu, światy za oknami, perony, poświaty.
## Liczone raz, potem tylko rysowane jako tekstury.

const W := 480
const H := 270
const SY := 34
const SH := 114
const CENTERS := [88, 186, 284, 382]
const WIN_W := 84
## Rodzaj zatoki pod każdym oknem: przedział z ławkami twarzami do siebie albo ławka wzdłuż ściany.
const BAYS := ["comp", "front", "comp", "comp"]
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

const FONT := {
	"A": "010101111101101", "B": "110101110101110", "C": "011100100100011", "D": "110101101101110", "E": "111100110100111", "F": "111100110100100",
	"G": "011100101101011", "H": "101101111101101", "I": "111010010010111", "J": "001001001101010", "K": "101101110101101", "L": "100100100100111",
	"M": "101111111101101", "N": "110101101101101", "O": "010101101101010", "P": "110101110100100", "Q": "010101101111011", "R": "110101110101101",
	"S": "011100010001110", "T": "111010010010010", "U": "101101101101111", "V": "101101101101010", "W": "101101111111101", "X": "101101010101101",
	"Y": "101101010010010", "Z": "111001010100111", "Ł": "100110100100111",
}
const DIACRITIC := {"Ę": ["E", 2, 5], "Ą": ["A", 2, 5], "Ż": ["Z", 1, -1], "Ź": ["Z", 2, -1], "Ś": ["S", 2, -1], "Ó": ["O", 2, -1], "Ć": ["C", 2, -1], "Ń": ["N", 2, -1]}

const SIGNS := {
	"mosiadz": {"name": "ZAUŁEK MOSIĘŻNY", "floor": "#5a4630", "edge": "#c49433", "roof": "#7a5520", "col": "#553a1c", "sign": "#c49433", "ink": "#231d15", "roofed": true},
	"czern1": {"name": "BEZIMIENNA", "floor": "#0f1113", "edge": "#2a2f33", "roof": "", "col": "#050607", "sign": "#30363a", "ink": "#909a9e", "roofed": false},
	"szklo": {"name": "SZKLANE OGRODY", "floor": "#9fc6c2", "edge": "#e6f6f1", "roof": "#6fae9c", "col": "#a4dcd6", "sign": "#e6f6f1", "ink": "#23413f", "roofed": true},
	"czern2": {"name": "ODWROTNA", "floor": "#a6a297", "edge": "#55524c", "roof": "", "col": "#17161a", "sign": "#17161a", "ink": "#d5d1c6", "roofed": false, "flip": true},
	"kosci": {"name": "STACJA KOŚCI", "floor": "#3b1214", "edge": "#d9ccb0", "roof": "#a4957a", "col": "#cfc2a6", "sign": "#d9ccb0", "ink": "#3b1214", "roofed": true},
}

const WORLD_DEF := {
	"mosiadz": {"day": ["#c98a3a", "#f4d48f"], "night": ["#120c12", "#3b2517"], "tint": "#3a2c55", "sun": "#fff0c0", "moon": "#e8d8a8", "minB": 0.0, "maxB": 1.0, "fx": "steam", "accent": "#b8862f"},
	"czern1": {"day": ["#14171a", "#2a2f33"], "night": ["#040506", "#0d1012"], "tint": "#05070a", "sun": "", "moon": "#3a4044", "minB": 0.0, "maxB": 0.8, "fx": "eyes", "accent": "#4a5358"},
	"szklo": {"day": ["#86c8d0", "#e6f6f1"], "night": ["#091c2a", "#1c4656"], "tint": "#16375e", "sun": "#ffffff", "moon": "#c8f0f4", "minB": 0.0, "maxB": 1.0, "fx": "glint", "accent": "#6fae9c"},
	"czern2": {"day": ["#8a877f", "#c6c3b8"], "night": ["#1a1917", "#2d2c29"], "tint": "#191015", "sun": "#0b0d0c", "moon": "#a03a30", "minB": 0.0, "maxB": 0.85, "fx": "ash", "accent": "#8e2320"},
	"kosci": {"day": ["#5c2220", "#c46a4a"], "night": ["#160709", "#3b1214"], "tint": "#22060c", "sun": "#ffb070", "moon": "#d9ccb0", "minB": 0.0, "maxB": 0.92, "fx": "embers", "accent": "#d9ccb0"},
}

var S: Node
var interior: Texture2D
var door_panel: Image
var door_tex: Texture2D
var glow: Texture2D
var vignette: Texture2D
var spill: Texture2D
var need_bubble: Texture2D
var shadow_s: Texture2D
var shadow_l: Texture2D
var slit_glow: Texture2D
var worlds := {}


func _init() -> void:
	S = Engine.get_main_loop().root.get_node("Sprites")


func C(h: String) -> Color:
	return Color(h)


# ---------- napisy 3×5 ----------


func text(img: Image, s: String, x: int, y: int, color: Color) -> void:
	var cx := x
	for ch0 in s:
		var ch := ch0
		if DIACRITIC.has(ch):
			var dia: Array = DIACRITIC[ch]
			ch = dia[0]
			S.R(img, color, cx + dia[1], y + dia[2], 1, 1)
		if FONT.has(ch):
			var bits: String = FONT[ch]
			for i in 15:
				if bits[i] == "1":
					S.R(img, color, cx + (i % 3), y + int(i / 3), 1, 1)
		cx += 4


func text_w(s: String) -> int:
	return s.length() * 4 - 1


# ---------- pomocnicze ----------


func _wrap_rect(img: Image, c: Color, x, y, w, h) -> void:
	S.R(img, c, x, y, w, h)
	if x + w > 480:
		S.R(img, c, x - 480, y, w, h)
	if x < 0:
		S.R(img, c, x + 480, y, w, h)


func _ell_clear(img: Image, cx: int, cy: int, rx: int, ry: int) -> void:
	for y in range(-ry, ry + 1):
		var w := rx * sqrt(maxf(0.0, 1.0 - float(y * y) / (ry * ry + 0.25)))
		var a := roundi(cx - w)
		S.clear(img, a, cy + y, maxi(1, roundi(cx + w) - a), 1)


func _gear(img: Image, c: Color, x: int, y: int, r: int) -> void:
	S.E(img, c, x, y, r, r)
	for a in 12:
		var t := float(a) / 12.0 * TAU
		var tx := roundi(x + cos(t) * (r + 2))
		var ty := roundi(y + sin(t) * (r + 2))
		S.R(img, c, tx - 2, ty - 2, 5, 5)
	var hole := roundi(r * 0.55)
	_ell_clear(img, x, y, hole, hole)
	for a in 6:
		var t := float(a) / 6.0 * PI
		var dx := cos(t) * r * 0.55
		var dy := sin(t) * r * 0.55
		S.P(img, c, [x - dx - 1, y - dy - 1, x - dx + 1, y - dy + 1, x + dx + 1, y + dy + 1, x + dx - 1, y + dy - 1])
	S.E(img, c, x, y, 3, 3)


# ---------- światy ----------


func world(id: String) -> Dictionary:
	var key := id if WORLD_DEF.has(id) else "mosiadz"
	if worlds.has(key):
		return worlds[key]
	var def: Dictionary = WORLD_DEF[key]
	var l := {"far": S.new_img(480, SH), "mid": S.new_img(480, SH), "near": S.new_img(480, SH), "lights": S.new_img(480, SH)}
	var r := RandomNumberGenerator.new()
	r.seed = key.length() * 977 + key.unicode_at(0)
	call("_paint_" + key, l, r)
	var plat: Image = S.new_img(480, SH)
	_paint_platform(plat, key)
	var stars: Image = S.new_img(480, SH)
	var rs := RandomNumberGenerator.new()
	rs.seed = key.unicode_at(1) * 131
	for i in 90:
		var col := Color("#ffffff") if rs.randf() < 0.2 else Color("#a8b4c4")
		S.R(stars, col, int(rs.randf() * 480), int(rs.randf() * (SH - 40)), 1, 1)
	var w := {
		"id": key, "def": def,
		"far": S.tex(l.far), "mid": S.tex(l.mid), "near": S.tex(l.near), "lights": S.tex(l.lights),
		"stars": S.tex(stars), "platform": S.tex(plat),
		"skyD": S.tex(_sky(C(def.day[0]), C(def.day[1]))), "skyN": S.tex(_sky(C(def.night[0]), C(def.night[1]))),
		"sun": _disc(def.sun, 11), "moon": _disc(def.moon, 7),
		"tint": C(def.tint), "accent": C(def.accent),
	}
	worlds[key] = w
	return w


func _sky(a: Color, b: Color) -> Image:
	var img: Image = S.new_img(1, SH)
	var bands := 9.0
	for y in SH:
		var t := roundf(float(y) / SH * bands) / bands
		img.set_pixel(0, y, a.lerp(b, t))
	return img


func _disc(hex: String, r: int) -> Texture2D:
	if hex == "":
		return null
	var img: Image = S.new_img(r * 2 + 2, r * 2 + 2)
	S.E(img, C(hex), r + 1, r + 1, r, r)
	return S.tex(img)


func _paint_mosiadz(l: Dictionary, r: RandomNumberGenerator) -> void:
	var g: Image = l.far
	var base := SH - 14
	_gear(g, C("#94682f"), 318, 40, 26)
	_gear(g, C("#94682f"), 110, 46, 16)
	var x := 0
	while x < 470:
		var w := 18 + int(r.randf() * 36)
		var h := 30 + int(r.randf() * 44)
		_wrap_rect(g, C("#b18040"), x, base - h, w, h + 14)
		if r.randf() < 0.65:
			var sx := x + 4 + int(r.randf() * (w - 8))
			_wrap_rect(g, C("#b18040"), sx, base - h - 24, 5, 26)
			_wrap_rect(g, C("#94682f"), sx - 1, base - h - 26, 7, 3)
		x += w + int(r.randf() * 6)
	var m: Image = l.mid
	x = 0
	while x < 470:
		var w := 34 + int(r.randf() * 46)
		var h := 22 + int(r.randf() * 32)
		var col := C("#6e4722") if r.randf() < 0.5 else C("#7c5228")
		_wrap_rect(m, col, x, base - h + 12, w, h + 2)
		S.P(m, C("#4a2f16"), [x - 2, base - h + 12, x + w / 2.0, base - h + 1, x + w + 2, base - h + 12])
		var wy := base - h + 16
		while wy < base:
			var wx := x + 4
			while wx < x + w - 5:
				_wrap_rect(m, C("#3e2712"), wx, wy, 4, 5)
				if r.randf() < 0.65:
					_wrap_rect(l.lights, C("#ffc860"), wx, wy, 4, 5)
				wx += 8
			wy += 8
		x += w + int(r.randf() * 10)
	S.R(m, C("#c49433"), 0, base + 4, 480, 3)
	S.R(m, C("#7a5520"), 0, base + 7, 480, 1)
	for fx in range(12, 480, 40):
		S.R(m, C("#7a5520"), fx, base + 2, 4, 7)
	var n: Image = l.near
	S.R(n, C("#2e1e12"), 0, SH - 12, 480, 12)
	for bx in range(0, 480, 12):
		S.R(n, C("#3d2919"), bx, SH - 12 + (0 if (bx / 12) % 2 else 5), 10, 3)
	for px0 in range(60, 480, 160):
		S.R(n, C("#1a120b"), px0, 0, 4, SH - 12)
		S.R(n, C("#1a120b"), px0 - 12, 10, 28, 3)
		S.R(n, C("#c49433"), px0 - 11, 8, 2, 2)
		S.R(n, C("#c49433"), px0 + 13, 8, 2, 2)


func _paint_czern1(l: Dictionary, r: RandomNumberGenerator) -> void:
	var g: Image = l.far
	var x := 0
	while x < 480:
		S.R(g, C("#2c3236") if r.randf() < 0.5 else C("#22272a"), x, 8 + int(r.randf() * 30), 1, SH)
		x += 2 + int(r.randf() * 10)
	var m: Image = l.mid
	for xx in 480:
		var h := 16 + roundi(sin(xx * 0.0262) * 7 + sin(xx * 0.0654) * 4)
		S.R(m, C("#07080a"), xx, SH - h - 6, 1, h + 6)
	for t in 26:
		var tx := int(r.randf() * 470)
		var h := 34 + int(r.randf() * 46)
		S.R(m, C("#868e92"), tx, SH - 22 - h, 1, h + 8)
		for b in 5:
			var by := SH - 22 - h + int(r.randf() * h * 0.7)
			var bl := 2 + int(r.randf() * 9)
			var dir := -1 if r.randf() < 0.5 else 1
			for i in range(1, bl + 1):
				S.R(m, C("#6a7276"), tx + dir * i, by - int(i / 2), 1, 1)
	var n: Image = l.near
	for xx in range(20, 480, 68):
		S.R(n, C("#000000"), xx, SH - 34, 3, 34)
		S.R(n, C("#000000"), xx - 34, SH - 28, 40, 1)
		S.R(n, C("#000000"), xx + 3, SH - 24, 34, 1)


func _paint_szklo(l: Dictionary, r: RandomNumberGenerator) -> void:
	var g: Image = l.far
	var x := 0
	while x < 470:
		var w := 16 + int(r.randf() * 26)
		var h := 42 + int(r.randf() * 56)
		var top := SH - 18 - h
		var c: Color = S.rgba(92, 168, 184, 0.72) if r.randf() < 0.5 else S.rgba(128, 196, 204, 0.72)
		S.P(g, c, [x, SH - 16, x, top + 12, x + w / 2.0, top, x + w, top + 12, x + w, SH - 16])
		S.P(g, S.rgba(226, 250, 247, 0.45), [x, top + 12, x + w / 2.0, top, x + w / 2.0, SH - 16, x, SH - 16])
		var y := top + 16
		while y < SH - 18:
			S.R(g, S.rgba(240, 255, 252, 0.55), x + 1, y, w - 2, 1)
			var wx := x + 3
			while wx < x + w - 2:
				if r.randf() < 0.45:
					S.R(l.lights, C("#b8fff2"), wx, y + 3, 2, 3)
				wx += 5
			y += 9
		x += w + int(r.randf() * 5)
	var m: Image = l.mid
	for cx in range(44, 480, 92):
		var rx := 34 + int(r.randf() * 8)
		var ry := 26 + int(r.randf() * 8)
		S.E(m, S.rgba(180, 232, 226, 0.5), cx, SH - 16, rx, ry)
		var i := -rx
		while i <= rx:
			var yy := roundi(sqrt(1.0 - float(i * i) / (rx * rx + 1)) * ry)
			S.R(m, C("#3f7a80"), cx + i, SH - 16 - yy, 1, yy)
			i += 9
		var j := 6
		while j < ry:
			var wd := roundi(sqrt(1.0 - float(j * j) / (ry * ry + 1)) * rx)
			S.R(m, C("#3f7a80"), cx - wd, SH - 16 - j, wd * 2, 1)
			j += 7
	var n: Image = l.near
	S.R(n, C("#b6d8d4"), 0, SH - 10, 480, 10)
	S.R(n, C("#7fb0ae"), 0, SH - 10, 480, 2)
	for xx in range(0, 480, 48):
		S.R(n, S.rgba(210, 244, 240, 0.34), xx, SH - 42, 46, 32)
		S.R(n, C("#4a8a8e"), xx + 46, SH - 44, 2, 34)
		S.P(n, S.rgba(255, 255, 255, 0.55), [xx + 8, SH - 42, xx + 18, SH - 42, xx + 6, SH - 10, xx, SH - 10, xx, SH - 22])
	S.R(n, C("#4a8a8e"), 0, SH - 44, 480, 2)


func _paint_czern2(l: Dictionary, r: RandomNumberGenerator) -> void:
	var g: Image = l.far
	for x in 480:
		var h := 26 + roundi(sin(x * 0.0131 * 2) * 10 + sin(x * 0.0524) * 6)
		S.R(g, C("#55524c"), x, 0, 1, h)
	var m: Image = l.mid
	for x in 480:
		var h := 14 + roundi(sin(x * 0.0393) * 4)
		S.R(m, C("#17161a"), x, 0, 1, h)
	var hx := 10
	while hx < 450:
		var w := 24 + int(r.randf() * 24)
		var h := 22 + int(r.randf() * 22)
		S.R(m, C("#17161a"), hx, 12, w, h)
		S.P(m, C("#17161a"), [hx - 3, 12 + h, hx + w + 3, 12 + h, hx + w / 2.0, 12 + h + 13])
		var wy := 17
		while wy < 10 + h:
			var wx := hx + 4
			while wx < hx + w - 6:
				S.R(m, C("#3a3730"), wx, wy, 4, 5)
				if r.randf() < 0.55:
					S.R(l.lights, C("#e04a38"), wx, wy, 4, 5)
				wx += 9
			wy += 9
		hx += w + 10 + int(r.randf() * 26)
	var n: Image = l.near
	S.R(n, C("#d5d1c6"), 0, SH - 8, 480, 8)
	for x in range(0, 480, 7):
		S.R(n, C("#a6a297"), x, SH - 8, 1, 2 + (x % 3))
	for x in range(30, 480, 120):
		S.R(n, C("#0b0b0d"), x, 0, 3, 72)
		S.R(n, C("#0b0b0d"), x - 8, 70, 19, 3)
		S.R(n, C("#f0b04a"), x - 1, 73, 5, 3)


func _paint_kosci(l: Dictionary, r: RandomNumberGenerator) -> void:
	var g: Image = l.far
	for x in range(16, 480, 44):
		for t in 40:
			var a := float(t) / 40.0 * PI
			S.R(g, C("#8f7f68"), roundi(x + cos(a) * 20), roundi(SH - 14 - sin(a) * 74), 3, 3)
	S.R(g, C("#8f7f68"), 0, SH - 16, 480, 3)
	var m: Image = l.mid
	var x := 6
	var spots := [[0, 0], [2, 2], [2, 0], [0, 2], [1, 1], [0, 1], [2, 1]]
	while x < 450:
		var s := 22 + int(r.randf() * 14)
		var stack := 1 + int(r.randf() * 3)
		for i in stack:
			var y := SH - 14 - s * (i + 1)
			var dx := int(r.randf() * 6) - 3
			S.R(m, C("#d4c7ab"), x + dx, y, s, s)
			S.R(m, C("#a4957a"), x + dx + s - 3, y, 3, s)
			S.R(m, C("#a4957a"), x + dx, y + s - 2, s, 2)
			var n0 := 1 + int(r.randf() * 6)
			var step := int((s - 8) / 2)
			for k in n0:
				S.R(m, C("#8e2320"), x + dx + 3 + spots[k][0] * step, y + 3 + spots[k][1] * step, 3, 3)
				if r.randf() < 0.5:
					S.R(l.lights, C("#ff7a3a"), x + dx + 3 + spots[k][0] * step, y + 3 + spots[k][1] * step, 3, 3)
		x += s + 12 + int(r.randf() * 24)
	var n: Image = l.near
	S.R(n, C("#2a0d10"), 0, SH - 12, 480, 12)
	for fx in range(10, 480, 58):
		S.R(n, C("#cfc2a6"), fx, SH - 46, 5, 36)
		S.E(n, C("#cfc2a6"), fx + 2, SH - 49, 4, 4)
		S.E(n, C("#cfc2a6"), fx + 2, SH - 9, 4, 3)


func _paint_platform(img: Image, id: String) -> void:
	var s: Dictionary = SIGNS[id]
	var ground := SH - 16
	var floor_c := C(s.floor)
	S.R(img, floor_c, 0, ground, 480, 16)
	S.R(img, C(s.edge), 0, ground, 480, 2)
	S.R(img, S.shade(floor_c, -0.25), 0, SH - 5, 480, 5)
	if s.roofed:
		var roof := C(s.roof)
		S.R(img, roof, 0, 0, 480, 8)
		S.R(img, S.shade(roof, -0.3), 0, 8, 480, 2)
		for x in range(0, 480, 16):
			S.R(img, S.shade(roof, 0.14), x, 0, 8, 2)
	var col := C(s.col)
	for xc in CENTERS:
		var col_x: int = xc - 36
		if s.roofed:
			S.R(img, col, col_x, 10, 6, ground - 10)
			S.R(img, S.shade(col, -0.3), col_x + 4, 10, 2, ground - 10)
			S.R(img, col, col_x - 3, 10, 12, 3)
			S.R(img, col, col_x - 2, ground - 3, 10, 3)
		else:
			S.R(img, col, col_x + 2, 18, 3, ground - 18)
		var name: String = s.name
		var tw := text_w(name)
		var sx: int = xc - (tw >> 1) - 3
		var sy := 22
		var sw := tw + 6
		if s.roofed:
			S.R(img, col, sx + 4, 10, 1, 12)
			S.R(img, col, sx + sw - 5, 10, 1, 12)
		S.R(img, S.shade(C(s.sign), -0.35), sx, sy, sw, 11)
		S.R(img, C(s.sign), sx + 1, sy + 1, sw - 2, 9)
		if s.get("flip", false):
			var tmp: Image = S.new_img(sw, 11)
			text(tmp, name, 3, 3, C(s.ink))
			tmp.flip_y()
			img.blend_rect(tmp, Rect2i(0, 0, sw, 11), Vector2i(sx, sy))
		else:
			text(img, name, sx + 3, sy + 3, C(s.ink))
	match id:
		"mosiadz":
			for x in [120, 316]:
				S.R(img, C("#3e2712"), x, ground - 12, 34, 3)
				S.R(img, C("#3e2712"), x + 2, ground - 9, 3, 9)
				S.R(img, C("#3e2712"), x + 29, ground - 9, 3, 9)
		"szklo":
			for x in [132, 330]:
				S.E(img, S.rgba(226, 250, 247, 0.6), x, ground - 8, 8, 8)
				S.R(img, C("#3f7a80"), x - 1, ground - 3, 2, 3)
				S.R(img, C("#3f7a52"), x - 3, ground - 10, 6, 3)
		"czern1":
			S.R(img, C("#6a7276"), 204, ground - 22, 1, 22)
			S.R(img, C("#6a7276"), 200, ground - 16, 9, 1)
		"kosci":
			for x in [122, 318]:
				S.R(img, C("#d4c7ab"), x, ground - 14, 14, 14)
				S.R(img, C("#8e2320"), x + 3, ground - 11, 3, 3)
				S.R(img, C("#8e2320"), x + 8, ground - 6, 3, 3)


# ---------- wnętrze wagonu ----------


func build() -> void:
	var g: Image = S.new_img(W, H)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	S.R(g, C("#1c322d"), 0, 0, W, H)
	for x in range(0, W, 14):
		S.R(g, C("#182b27"), x, 16, 1, 150)
	S.R(g, C("#14241f"), 0, 151, W, 16)
	S.R(g, C("#7a5a24"), 0, 151, W, 1)
	for x in range(4, W, 7):
		S.R(g, C("#2f4f45"), x, 153, 1, 1)
	S.R(g, C("#0e1916"), 0, 0, W, 6)
	S.R(g, C("#121f1b"), 0, 6, W, 5)
	S.R(g, C("#172720"), 0, 11, W, 4)
	S.R(g, C("#2b4a41"), 0, 15, W, 1)
	for xc in CENTERS:
		S.R(g, C("#0a1310"), xc - 49, 0, 2, 15)

	for xc in CENTERS:
		var x0: int = xc - WIN_W / 2
		S.R(g, C("#0d1815"), x0 - 3, SY - 3, WIN_W + 6, SH + 6)
		S.R(g, C("#3a5a4f"), x0 - 2, SY - 2, WIN_W + 4, 1)
		S.R(g, C("#3a5a4f"), x0 - 2, SY - 2, 1, SH + 3)
		S.clear(g, x0, SY, WIN_W, SH)
		var corner := C("#0d1815")
		S.R(g, corner, x0, SY, 2, 1)
		S.R(g, corner, x0, SY, 1, 2)
		S.R(g, corner, x0 + WIN_W - 2, SY, 2, 1)
		S.R(g, corner, x0 + WIN_W - 1, SY, 1, 2)
		S.R(g, corner, x0, SY + SH - 1, 2, 1)
		S.R(g, corner, x0, SY + SH - 2, 1, 2)
		S.R(g, corner, x0 + WIN_W - 2, SY + SH - 1, 2, 1)
		S.R(g, corner, x0 + WIN_W - 1, SY + SH - 2, 1, 2)
		S.R(g, C("#2b4a41"), x0 - 4, SY + SH + 2, WIN_W + 8, 3)
		S.R(g, C("#172720"), x0 - 4, SY + SH + 5, WIN_W + 8, 1)
		S.P(g, S.rgba(240, 250, 240, 0.07), [x0 + 14, SY, x0 + 26, SY, x0 + 4, SY + SH, x0, SY + SH, x0, SY + 34])
		S.P(g, S.rgba(240, 250, 240, 0.05), [x0 + 54, SY, x0 + 60, SY, x0 + 34, SY + SH, x0 + 28, SY + SH])
		for side in [0, 1]:
			var cx0: int = (x0 + WIN_W - 9) if side else x0
			S.R(g, C("#5a1a1c"), cx0, SY, 9, 74)
			for i in range(2, 9, 3):
				S.R(g, C("#3b1214"), cx0 + i, SY, 1, 74)
			var tie_x: int = (cx0 + 4) if side else cx0
			S.R(g, C("#5a1a1c"), tie_x, SY + 74, 5, SH - 74)
			S.R(g, C("#3b1214"), tie_x + 2, SY + 76, 1, SH - 76)
			S.R(g, C("#c49433"), tie_x, SY + 72, 6, 3)

	S.R(g, C("#6b5226"), 42, 30, 388, 1)
	S.R(g, C("#3f3016"), 42, 31, 388, 1)
	for xc in CENTERS:
		S.R(g, C("#6b5226"), xc - 46, 16, 1, 15)
		S.R(g, C("#6b5226"), xc + 46, 16, 1, 15)
		var bx: int = xc - 40
		while bx < xc + 28:
			var bw := 12 + int(rng.randf() * 16)
			var bh := 6 + int(rng.randf() * 7)
			if rng.randf() < 0.74:
				var col := C(["#6b4a2c", "#8a7a5a", "#3b1214", "#3f5a52", "#54402f"][int(rng.randf() * 5)])
				S.R(g, col, bx, 30 - bh, bw, bh)
				S.R(g, S.shade(col, -0.3), bx, 29, bw, 1)
				S.R(g, C("#c49433"), bx + 2, 30 - bh, 2, 2)
				S.R(g, C("#c49433"), bx + bw - 4, 30 - bh, 2, 2)
				S.R(g, S.shade(col, 0.2), bx + (bw >> 1) - 2, 29 - bh, 5, 1)
			bx += bw + 2 + int(rng.randf() * 8)

	var y := 210
	while y < 262:
		var x := -7 if ((y - 210) / 6) % 2 else 0
		while x < W:
			S.R(g, C("#464234") if (int(x / 14.0) % 2 == 0) else C("#3b382c"), x, y, 14, 6)
			x += 14
		y += 6
	S.R(g, C("#1c1a14"), 0, 210, W, 2)
	S.R(g, C("#262419"), 0, 258, W, 4)
	for i in 40:
		S.R(g, C("#55503f"), int(rng.randf() * W), 214 + int(rng.randf() * 42), 2 + int(rng.randf() * 4), 1)
	S.R(g, C("#0a0b0a"), 0, 262, W, 8)
	S.R(g, C("#5a4a2a"), 0, 262, W, 1)

	for bi in 4:
		var xc: int = CENTERS[bi]
		if BAYS[bi] == "front":
			_bench_front(g, xc)
		else:
			_compartment(g, xc, bi)

	# lewy koniec wagonu
	S.R(g, C("#0f1c18"), 0, 0, 8, 262)
	S.R(g, C("#0a1310"), 38, 16, 4, 196)
	S.R(g, C("#0a1310"), 4, 34, 36, 3)
	S.R(g, C("#0d1815"), 6, 37, 2, 175)
	S.R(g, C("#0d1815"), 38, 37, 2, 175)
	S.R(g, C("#050606"), 8, 38, 30, 174)

	# drzwi do kabiny maszynisty: zawsze zamknięte
	S.R(g, C("#0a1310"), 430, 0, 50, 262)
	S.R(g, C("#14241f"), 432, 16, 48, 196)
	S.R(g, C("#050606"), 437, 34, 38, 178)
	S.R(g, C("#121d1a"), 439, 36, 34, 176)
	S.R(g, C("#182722"), 441, 38, 30, 172)
	for yy in range(40, 208, 10):
		S.R(g, C("#2f4f45"), 442, yy, 1, 1)
		S.R(g, C("#2f4f45"), 469, yy, 1, 1)
	S.E(g, C("#3a2f1a"), 456, 72, 9, 9)
	S.E(g, C("#060708"), 456, 72, 7, 7)
	S.R(g, C("#20262a"), 452, 68, 3, 1)
	S.R(g, C("#c49433"), 444, 124, 8, 3)
	S.R(g, C("#7a5a24"), 444, 127, 3, 3)
	S.R(g, C("#c2ae84"), 444, 42, 26, 11)
	S.R(g, C("#d8c8a4"), 445, 43, 24, 9)
	text(g, "KABINA", 446, 45, C("#231d15"))
	S.R(g, C("#0e1816"), 441, 96, 30, 2)
	S.R(g, C("#0e1816"), 441, 160, 30, 2)
	interior = S.tex(g)

	# skrzydło lewych drzwi
	var d: Image = S.new_img(30, 174)
	S.R(d, C("#20392f"), 0, 0, 30, 174)
	S.R(d, C("#2b4a41"), 0, 0, 30, 1)
	S.R(d, C("#0d1815"), 4, 18, 22, 44)
	S.R(d, C("#0b1820"), 5, 19, 20, 42)
	S.P(d, S.rgba(240, 250, 240, 0.12), [8, 19, 13, 19, 5, 50, 5, 34])
	S.R(d, C("#c49433"), 24, 88, 3, 12)
	S.R(d, C("#182b27"), 4, 72, 22, 1)
	S.R(d, C("#182b27"), 4, 130, 22, 1)
	for yy in range(6, 170, 12):
		S.R(d, C("#3a5a4f"), 1, yy, 1, 1)
		S.R(d, C("#3a5a4f"), 28, yy, 1, 1)
	door_panel = d
	door_tex = S.tex(d)

	_build_light_sprites()


## Ławka wzdłuż ściany, osoby patrzą en face (jak w wersji webowej).
func _bench_front(g: Image, xc: int) -> void:
	var x0 := xc - 45
	var w0 := 90
	S.R(g, C("#2a1f18"), x0 - 1, 165, w0 + 2, 34)
	S.R(g, C("#3f2f24"), x0, 166, w0, 32)
	S.R(g, C("#584333"), x0, 166, w0, 2)
	for i in 5:
		S.R(g, C("#2a1f18"), xc - 44 + i * 22, 168, 1, 30)
	for i in 4:
		S.R(g, C("#2a1f18"), xc - 33 + i * 22, 182, 1, 1)
	S.R(g, C("#5a4534"), x0, 197, w0, 6)
	S.R(g, C("#6b523e"), x0, 197, w0, 1)
	S.R(g, C("#241a14"), x0, 203, w0, 2)
	S.R(g, C("#0d0c0a"), x0 + 2, 205, w0 - 4, 7)
	S.R(g, C("#6b5226"), xc - 41, 204, 2, 10)
	S.R(g, C("#6b5226"), xc + 39, 204, 2, 10)


## Przedział: dwie ławki z wysokim oparciem twarzami do siebie i stolik pod oknem.
func _compartment(g: Image, xc: int, bi: int) -> void:
	for side in [-1, 1]:
		var back_x: int = xc - 46 if side < 0 else xc + 40
		# oparcie widziane z boku, z górną krawędzią uciekającą w głąb
		S.R(g, C("#2a1f18"), back_x - 1, 157, 8, 56)
		S.R(g, C("#3f2f24"), back_x, 158, 6, 54)
		S.R(g, C("#584333"), back_x + (5 if side < 0 else 0), 159, 1, 52)
		S.R(g, C("#4d3a2c"), back_x + 1, 161, 4, 18)
		S.R(g, C("#2a1f18"), back_x + 1, 179, 4, 1)
		S.P(g, C("#4a3828"), [back_x, 158, back_x + 6, 158, back_x + 10, 154, back_x + 4, 154])
		S.R(g, C("#6b5226"), back_x + 4, 154, 6, 1)
		# siedzisko
		var sx: int = xc - 40 if side < 0 else xc + 20
		S.P(g, C("#4d3a2c"), [sx, 196, sx + 20, 196, sx + 24, 192, sx + 4, 192])
		S.R(g, C("#5a4534"), sx, 196, 20, 6)
		S.R(g, C("#6b523e"), sx, 196, 20, 1)
		S.R(g, C("#241a14"), sx, 202, 20, 2)
		S.R(g, C("#0d0c0a"), sx + 1, 204, 18, 8)
		var leg_x: int = sx + 16 if side < 0 else sx + 2
		S.R(g, C("#6b5226"), leg_x, 204, 2, 9)
	# stolik
	S.P(g, C("#7a6030"), [xc - 9, 184, xc + 9, 184, xc + 12, 181, xc - 6, 181])
	S.R(g, C("#6b5226"), xc - 9, 184, 18, 2)
	S.R(g, C("#3f3016"), xc - 9, 186, 18, 1)
	S.R(g, C("#2a1f18"), xc - 1, 187, 2, 24)
	S.R(g, C("#2a1f18"), xc - 4, 210, 8, 2)
	# drobiazgi na stoliku
	match bi:
		0:
			S.R(g, C("#d9ccb0"), xc - 4, 178, 4, 3)
			S.R(g, C("#a4957a"), xc - 4, 180, 4, 1)
			S.R(g, C("#d9ccb0"), xc, 179, 1, 1)
		2:
			S.R(g, C("#2f5a3e"), xc + 2, 174, 3, 7)
			S.R(g, C("#2f5a3e"), xc + 3, 172, 1, 2)
			S.R(g, C("#8cc7b5"), xc + 2, 175, 1, 3)
		_:
			S.R(g, C("#e6dfcc"), xc - 3, 176, 2, 5)
			S.R(g, C("#c49433"), xc - 4, 180, 4, 1)


func _build_light_sprites() -> void:
	var gl: Image = S.new_img(150, 210)
	for y in 210:
		for x in 150:
			var dx := (x - 75) / 75.0
			var dy := y / 210.0
			var spread := 0.34 + dy * 0.66
			var nx := dx / spread
			var f := maxf(0.0, 1.0 - sqrt(nx * nx * 0.92 + dy * dy * 0.75))
			var lv: float = f * 5.0 + BAYER[(x & 3) + (y & 3) * 4] / 16.0
			var a := floorf(lv) / 5.0
			if a > 0.0:
				gl.set_pixel(x, y, Color(1.0, 176 / 255.0, 80 / 255.0, a * 96 / 255.0))
	glow = S.tex(gl)

	var vg: Image = S.new_img(W, H)
	for y in H:
		for x in W:
			var dx := (x - W / 2.0) / (W / 2.0)
			var dy := (y - H / 2.0) / (H / 2.0)
			var f := minf(1.0, maxf(0.0, sqrt(dx * dx * 0.9 + dy * dy * 1.05) - 0.45) * 1.75)
			var lv: float = f * 6.0 + BAYER[(x & 3) + (y & 3) * 4] / 16.0
			var a := floorf(lv) / 6.0 * 235 / 255.0
			if a > 0.0:
				vg.set_pixel(x, y, Color(0, 0, 0, a))
	vignette = S.tex(vg)

	var sp: Image = S.new_img(W, 56)
	for xc in CENTERS:
		S.P(sp, C("#ffe9b0"), [xc - 34, 0, xc + 34, 0, xc + 22, 52, xc - 46, 52])
	spill = S.tex(sp)

	var nb: Image = S.new_img(13, 15)
	S.R(nb, C("#231d15"), 1, 0, 11, 12)
	S.R(nb, C("#231d15"), 0, 1, 13, 10)
	S.R(nb, C("#efe6cf"), 1, 1, 11, 10)
	S.R(nb, C("#231d15"), 5, 12, 3, 1)
	S.R(nb, C("#231d15"), 6, 13, 1, 2)
	S.R(nb, C("#efe6cf"), 6, 11, 1, 1)
	S.R(nb, C("#b0352c"), 6, 2, 2, 5)
	S.R(nb, C("#b0352c"), 6, 8, 2, 2)
	need_bubble = S.tex(nb)

	shadow_s = _shadow(9, 2)
	shadow_l = _shadow(17, 3)

	var sl: Image = S.new_img(26, 90)
	for y in 90:
		for x in 26:
			var dx := absf(x - 13) / 13.0
			var dy := absf(y - 45) / 45.0
			var f := maxf(0.0, 1.0 - dx * 1.1) * maxf(0.0, 1.0 - dy * dy)
			var lv: float = f * 4.0 + BAYER[(x & 3) + (y & 3) * 4] / 16.0
			var a := floorf(lv) / 4.0 * 120 / 255.0
			if a > 0.0:
				sl.set_pixel(x, y, Color(1.0, 190 / 255.0, 90 / 255.0, a))
	slit_glow = S.tex(sl)


func _shadow(rx: int, ry: int) -> Texture2D:
	var s: Image = S.new_img(rx * 2 + 1, ry * 2 + 1)
	S.E(s, S.rgba(6, 6, 4, 0.5), rx, ry, rx, ry)
	return S.tex(s)
