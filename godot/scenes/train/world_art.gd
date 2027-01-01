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
	"0": "111101101101111", "1": "010110010010111", "2": "111001111100111", "3": "111001011001111", "4": "101101111001001",
	"5": "111100111001111", "6": "111100111101111", "7": "111001010010010", "8": "111101111101111", "9": "111101111001111",
}
const DIACRITIC := {"Ę": ["E", 2, 5], "Ą": ["A", 2, 5], "Ż": ["Z", 1, -1], "Ź": ["Z", 2, -1], "Ś": ["S", 2, -1], "Ó": ["O", 2, -1], "Ć": ["C", 2, -1], "Ń": ["N", 2, -1]}

const SIGNS := {
	"mosiadz": {"name": "BRASS ALLEY", "floor": "#544e5a", "edge": "#9774c4", "roof": "#68547a", "col": "#4a3d55", "sign": "#9774c4", "ink": "#211f23", "roofed": true},
	"czern1": {"name": "NAMELESS", "floor": "#0f1013", "edge": "#2a2d33", "roof": "", "col": "#070707", "sign": "#36373a", "ink": "#98959e", "roofed": false},
	"szklo": {"name": "GLASS GARDENS", "floor": "#b7bbc6", "edge": "#ede7f6", "roof": "#969cae", "col": "#c7ccdc", "sign": "#ede7f6", "ink": "#363841", "roofed": true},
	"czern2": {"name": "REVERSE", "floor": "#a09ca6", "edge": "#545255", "roof": "", "col": "#17161a", "sign": "#17161a", "ink": "#cec8d5", "roofed": false, "flip": true},
	"kosci": {"name": "BONE STATION", "floor": "#2d1c38", "edge": "#d3ced9", "roof": "#9e98a4", "col": "#c9c4cf", "sign": "#d3ced9", "ink": "#2d1c38", "roofed": true},
}

const WORLD_DEF := {
	"mosiadz": {"day": ["#6f6390", "#d6cce6"], "night": ["#0e0b14", "#2c2440"], "tint": "#2a2048", "sun": "#f4efff", "moon": "#dcd4ec", "minB": 0.0, "maxB": 1.0, "fx": "steam", "accent": "#8d78b8", "broken": false},
	"czern1": {"day": ["#121218", "#26252e"], "night": ["#050508", "#0e0e12"], "tint": "#05050a", "sun": "", "moon": "#5a5868", "minB": 0.0, "maxB": 0.8, "fx": "eyes", "accent": "#55535e", "broken": false},
	"szklo": {"day": ["#435185", "#c6cce2"], "night": ["#070d22", "#28325a"], "tint": "#14204e", "sun": "#ffffff", "moon": "#e3e7f4", "minB": 0.0, "maxB": 0.88, "fx": "glint", "accent": "#9aa4c0", "broken": false},
	"czern2": {"day": ["#77737e", "#b7b3be"], "night": ["#151418", "#2a282e"], "tint": "#161319", "sun": "#0c0c0d", "moon": "#8a62b0", "minB": 0.0, "maxB": 0.85, "fx": "ash", "accent": "#6c4a90", "broken": false},
	"kosci": {"day": ["#341f4a", "#8a5cb0"], "night": ["#0f0816", "#2a1838"], "tint": "#180c22", "sun": "#d8c4ff", "moon": "#d3ced9", "minB": 0.0, "maxB": 0.92, "fx": "embers", "accent": "#cfc8da", "broken": true},
}

## Odpowiedź autorki: światy mają różne, abstrakcyjne kolory i style (wyjątek od palety gry).
## Krajobraz, peron i niebo malowane są w palecie gry; jasność każdego piksela przechodzi na rampę kolorów
## świata (shader warstw za oknem), od najciemniejszego do najjaśniejszego.
const RAMPS := {
	"mosiadz": ["#120a03", "#4d2c0a", "#a8691c", "#e8b54a", "#fff2c9"],
	"czern1": ["#000000", "#140203", "#3d0a0d", "#8a1f22", "#e6b4a4"],
	"szklo": ["#020f1c", "#073f63", "#1a8fb8", "#7fe3f0", "#f2feff"],
	"czern2": ["#12021a", "#4f0d55", "#b02f86", "#d6e64a", "#fbffe0"],
	"kosci": ["#050811", "#1b2a4a", "#4f6f9e", "#d9cfb8", "#fffaf0"],
	# zestawy autorki (17 grudnia): świat nie jest jednolity, kolory mieszają się według jasności
	"pomarancz_fiolet": ["#0d0614", "#3d1a5e", "#8a4fb0", "#e0782a", "#ffe3c2"],
	"czerwien_niebieski": ["#05070f", "#1a2a6b", "#9a1f2e", "#5b8fd6", "#f2e4e8"],
	"zolty_zielony_bialy": ["#06100a", "#1f4a26", "#5f9a3a", "#e6cf3a", "#fbfbf4"],
	"bordo_blekit": ["#0c0306", "#4a0f1e", "#7a2236", "#8fc4e6", "#eef8ff"],
	"czern_bez_roz": ["#000000", "#1a1517", "#c2788f", "#d8c3a0", "#fff3f5"],
}
const RAMP_SHADER := """
shader_type canvas_item;
uniform sampler2D ramp : filter_linear, repeat_disable;
uniform float amount = 1.0;
void fragment() {
	vec4 c = COLOR;
	float l = clamp(dot(c.rgb, vec3(0.3, 0.59, 0.11)), 0.0, 1.0);
	vec3 m = texture(ramp, vec2(l, 0.5)).rgb;
	COLOR = vec4(mix(c.rgb, m, amount), c.a);
}
"""

var S: Node
var _ramps := {}
var interior: Texture2D
var table_fore: Texture2D      # same stoliki (przezroczyste tło), rysowane na osobie za stolikiem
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
		var col := Color("#ffffff") if rs.randf() < 0.2 else Color("#a8b0c4")
		S.R(stars, col, int(rs.randf() * 480), int(rs.randf() * (SH - 40)), 1, 1)
	var w := {
		"id": key, "def": def,
		"far": S.tex(l.far), "mid": S.tex(l.mid), "near": S.tex(l.near), "lights": S.tex(l.lights),
		"stars": S.tex(stars), "platform": S.tex(plat),
		"skyD": S.tex(_sky(C(def.day[0]), C(def.day[1]))), "skyN": S.tex(_sky(C(def.night[0]), C(def.night[1]))),
		"sun": _disc(def.sun, 11), "moon": _disc(def.moon, 7),
		"tint": ramp_color(key, C(def.tint)), "accent": ramp_color(key, C(def.accent)),
	}
	worlds[key] = w
	return w


static func ramp_color(key: String, c: Color) -> Color:
	var r: Array = RAMPS.get(key, [])
	if r.size() < 2:
		return c
	var t := clampf(c.r * 0.3 + c.g * 0.59 + c.b * 0.11, 0.0, 1.0) * float(r.size() - 1)
	var i := mini(int(t), r.size() - 2)
	var out := Color(r[i]).lerp(Color(r[i + 1]), t - float(i))
	out.a = c.a
	return out


## Rampa świata jako tekstura dla shadera.
func ramp_tex(key: String) -> Texture2D:
	if _ramps.has(key):
		return _ramps[key]
	var g := Gradient.new()
	var r: Array = RAMPS.get(key, ["#000000", "#ffffff"])
	var offs := PackedFloat32Array()
	var cols := PackedColorArray()
	for i in r.size():
		offs.append(float(i) / float(r.size() - 1))
		cols.append(Color(r[i]))
	g.offsets = offs
	g.colors = cols
	var t := GradientTexture1D.new()
	t.gradient = g
	t.width = 256
	_ramps[key] = t
	return t


## Przemapowanie gotowego obrazu na rampę świata (obrazy rysowane raz, np. tło 5. przystanku).
static func remap_image(img: Image, key: String) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.0:
				img.set_pixel(x, y, ramp_color(key, c))


func _sky(a: Color, b: Color) -> Image:
	var img: Image = S.new_img(1, SH)
	var bands := 9.0
	for y in SH:
		var t := roundf(float(y) / SH * bands) / bands
		img.set_pixel(0, y, a.lerp(b, t))
	return img


## Słońce i księżyc w różnych kształtach (lista autorki „Niebo”): koło, sierp, pierścień, romb, podwójne.
var _orbs := {}
func orb(shape: String, hex: String, r: int) -> Texture2D:
	var k := "%s|%s|%d" % [shape, hex, r]
	if _orbs.has(k):
		return _orbs[k]
	var n := r * 2 + 2
	var img: Image = S.new_img(n * (2 if shape == "podwojne" else 1), n)
	var c := C(hex)
	for y in n:
		for x in n:
			var d := Vector2(x - r - 0.5, y - r - 0.5)
			var on := false
			match shape:
				"sierp":
					on = d.length() <= r and (d - Vector2(r * 0.55, -r * 0.2)).length() > r * 0.85
				"pierscien":
					on = d.length() <= r and d.length() >= r * 0.55
				"romb":
					on = absf(d.x) + absf(d.y) <= r
				"podwojne":
					on = d.length() <= r * 0.8
				_:
					on = d.length() <= r
			if on:
				img.set_pixel(x, y, c)
				if shape == "podwojne":
					var d2 := Vector2(x - r - 0.5, y - r - 0.5) * 1.6
					if d2.length() <= r:
						img.set_pixel(x + n, y, c)
	_orbs[k] = S.tex(img)
	return _orbs[k]


func _disc(hex: String, r: int) -> Texture2D:
	if hex == "":
		return null
	var img: Image = S.new_img(r * 2 + 2, r * 2 + 2)
	S.E(img, C(hex), r + 1, r + 1, r, r)
	return S.tex(img)


func _paint_mosiadz(l: Dictionary, r: RandomNumberGenerator) -> void:
	var g: Image = l.far
	var base := SH - 14
	_gear(g, C("#755c94"), 318, 40, 26)
	_gear(g, C("#755c94"), 110, 46, 16)
	var x := 0
	while x < 470:
		var w := 18 + int(r.randf() * 36)
		var h := 30 + int(r.randf() * 44)
		_wrap_rect(g, C("#8e73b1"), x, base - h, w, h + 14)
		if r.randf() < 0.65:
			var sx := x + 4 + int(r.randf() * (w - 8))
			_wrap_rect(g, C("#8e73b1"), sx, base - h - 24, 5, 26)
			_wrap_rect(g, C("#755c94"), sx - 1, base - h - 26, 7, 3)
		x += w + int(r.randf() * 6)
	var m: Image = l.mid
	x = 0
	while x < 470:
		var w := 34 + int(r.randf() * 46)
		var h := 22 + int(r.randf() * 32)
		var col := C("#5f4e6e") if r.randf() < 0.5 else C("#6c597c")
		_wrap_rect(m, col, x, base - h + 12, w, h + 2)
		S.P(m, C("#40344a"), [x - 2, base - h + 12, x + w / 2.0, base - h + 1, x + w + 2, base - h + 12])
		var wy := base - h + 16
		while wy < base:
			var wx := x + 4
			while wx < x + w - 5:
				_wrap_rect(m, C("#352c3e"), wx, wy, 4, 5)
				if r.randf() < 0.65:
					_wrap_rect(l.lights, C("#cda8ff"), wx, wy, 4, 5)
				wx += 8
			wy += 8
		x += w + int(r.randf() * 10)
	S.R(m, C("#9774c4"), 0, base + 4, 480, 3)
	S.R(m, C("#68547a"), 0, base + 7, 480, 1)
	for fx in range(12, 480, 40):
		S.R(m, C("#68547a"), fx, base + 2, 4, 7)
	var n: Image = l.near
	S.R(n, C("#29222e"), 0, SH - 12, 480, 12)
	for bx in range(0, 480, 12):
		S.R(n, C("#362e3d"), bx, SH - 12 + (0 if (bx / 12) % 2 else 5), 10, 3)
	for px0 in range(60, 480, 160):
		S.R(n, C("#17141a"), px0, 0, 4, SH - 12)
		S.R(n, C("#17141a"), px0 - 12, 10, 28, 3)
		S.R(n, C("#9774c4"), px0 - 11, 8, 2, 2)
		S.R(n, C("#9774c4"), px0 + 13, 8, 2, 2)


func _paint_czern1(l: Dictionary, r: RandomNumberGenerator) -> void:
	var g: Image = l.far
	var x := 0
	while x < 480:
		S.R(g, C("#323336") if r.randf() < 0.5 else C("#27282a"), x, 8 + int(r.randf() * 30), 1, SH)
		x += 2 + int(r.randf() * 10)
	var m: Image = l.mid
	for xx in 480:
		var h := 16 + roundi(sin(xx * 0.0262) * 7 + sin(xx * 0.0654) * 4)
		S.R(m, C("#07080a"), xx, SH - h - 6, 1, h + 6)
	for t in 26:
		var tx := int(r.randf() * 470)
		var h := 34 + int(r.randf() * 46)
		S.R(m, C("#8d8992"), tx, SH - 22 - h, 1, h + 8)
		for b in 5:
			var by := SH - 22 - h + int(r.randf() * h * 0.7)
			var bl := 2 + int(r.randf() * 9)
			var dir := -1 if r.randf() < 0.5 else 1
			for i in range(1, bl + 1):
				S.R(m, C("#717376"), tx + dir * i, by - int(i / 2), 1, 1)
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
		var c: Color = S.rgba(149, 157, 184, 0.72) if r.randf() < 0.5 else S.rgba(175, 182, 204, 0.72)
		S.P(g, c, [x, SH - 16, x, top + 12, x + w / 2.0, top, x + w, top + 12, x + w, SH - 16])
		S.P(g, S.rgba(241, 235, 250, 0.45), [x, top + 12, x + w / 2.0, top, x + w / 2.0, SH - 16, x, SH - 16])
		var y := top + 16
		while y < SH - 18:
			S.R(g, S.rgba(246, 240, 255, 0.55), x + 1, y, w - 2, 1)
			var wx := x + 3
			while wx < x + w - 2:
				if r.randf() < 0.45:
					S.R(l.lights, C("#e4eaff"), wx, y + 3, 2, 3)
				wx += 5
			y += 9
		x += w + int(r.randf() * 5)
	var m: Image = l.mid
	for cx in range(44, 480, 92):
		var rx := 34 + int(r.randf() * 8)
		var ry := 26 + int(r.randf() * 8)
		S.E(m, S.rgba(212, 217, 232, 0.5), cx, SH - 16, rx, ry)
		var i := -rx
		while i <= rx:
			var yy := roundi(sqrt(1.0 - float(i * i) / (rx * rx + 1)) * ry)
			S.R(m, C("#676d80"), cx + i, SH - 16 - yy, 1, yy)
			i += 9
		var j := 6
		while j < ry:
			var wd := roundi(sqrt(1.0 - float(j * j) / (ry * ry + 1)) * rx)
			S.R(m, C("#676d80"), cx - wd, SH - 16 - j, wd * 2, 1)
			j += 7
	var n: Image = l.near
	S.R(n, C("#cbced8"), 0, SH - 10, 480, 10)
	S.R(n, C("#9da2b0"), 0, SH - 10, 480, 2)
	for xx in range(0, 480, 48):
		S.R(n, S.rgba(231, 234, 244, 0.34), xx, SH - 42, 46, 32)
		S.R(n, C("#747a8e"), xx + 46, SH - 44, 2, 34)
		S.P(n, S.rgba(255, 255, 255, 0.55), [xx + 8, SH - 42, xx + 18, SH - 42, xx + 6, SH - 10, xx, SH - 10, xx, SH - 22])
	S.R(n, C("#747a8e"), 0, SH - 44, 480, 2)


func _paint_czern2(l: Dictionary, r: RandomNumberGenerator) -> void:
	var g: Image = l.far
	for x in 480:
		var h := 26 + roundi(sin(x * 0.0131 * 2) * 10 + sin(x * 0.0524) * 6)
		S.R(g, C("#545255"), x, 0, 1, h)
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
				S.R(m, C("#39373a"), wx, wy, 4, 5)
				if r.randf() < 0.55:
					S.R(l.lights, C("#a762d5"), wx, wy, 4, 5)
				wx += 9
			wy += 9
		hx += w + 10 + int(r.randf() * 26)
	var n: Image = l.near
	S.R(n, C("#cec8d5"), 0, SH - 8, 480, 8)
	for x in range(0, 480, 7):
		S.R(n, C("#a09ca6"), x, SH - 8, 1, 2 + (x % 3))
	for x in range(30, 480, 120):
		S.R(n, C("#0b0b0d"), x, 0, 3, 72)
		S.R(n, C("#0b0b0d"), x - 8, 70, 19, 3)
		S.R(n, C("#bc95f0"), x - 1, 73, 5, 3)


func _paint_kosci(l: Dictionary, r: RandomNumberGenerator) -> void:
	var g: Image = l.far
	for x in range(16, 480, 44):
		for t in 40:
			var a := float(t) / 40.0 * PI
			S.R(g, C("#89848f"), roundi(x + cos(a) * 20), roundi(SH - 14 - sin(a) * 74), 3, 3)
	S.R(g, C("#89848f"), 0, SH - 16, 480, 3)
	var m: Image = l.mid
	var x := 6
	var spots := [[0, 0], [2, 2], [2, 0], [0, 2], [1, 1], [0, 1], [2, 1]]
	while x < 450:
		var s := 22 + int(r.randf() * 14)
		var stack := 1 + int(r.randf() * 3)
		for i in stack:
			var y := SH - 14 - s * (i + 1)
			var dx := int(r.randf() * 6) - 3
			S.R(m, C("#cec9d4"), x + dx, y, s, s)
			S.R(m, C("#9e98a4"), x + dx + s - 3, y, 3, s)
			S.R(m, C("#9e98a4"), x + dx, y + s - 2, s, 2)
			var n0 := 1 + int(r.randf() * 6)
			var step := int((s - 8) / 2)
			for k in n0:
				S.R(m, C("#693c87"), x + dx + 3 + spots[k][0] * step, y + 3 + spots[k][1] * step, 3, 3)
				if r.randf() < 0.5:
					S.R(l.lights, C("#bc6cf2"), x + dx + 3 + spots[k][0] * step, y + 3 + spots[k][1] * step, 3, 3)
		x += s + 12 + int(r.randf() * 24)
	var n: Image = l.near
	S.R(n, C("#201428"), 0, SH - 12, 480, 12)
	for fx in range(10, 480, 58):
		S.R(n, C("#c9c4cf"), fx, SH - 46, 5, 36)
		S.E(n, C("#c9c4cf"), fx + 2, SH - 49, 4, 4)
		S.E(n, C("#c9c4cf"), fx + 2, SH - 9, 4, 3)


## Prompt 32: przystanek ma stałą nazwę, świat wokół jest losowy, więc tablica bierze nazwę przystanku.
var _plats := {}


func platform(id: String, stop_name: String) -> Texture2D:
	var key := id if SIGNS.has(id) else "mosiadz"
	if stop_name == "":
		return world(key).platform
	var k := key + "|" + stop_name
	if not _plats.has(k):
		var img: Image = S.new_img(480, SH)
		_paint_platform(img, key, stop_name.to_upper())
		_plats[k] = S.tex(img)
	return _plats[k]


func _paint_platform(img: Image, id: String, name_override: String = "") -> void:
	var s: Dictionary = SIGNS[id].duplicate()
	if name_override != "":
		s.name = name_override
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
				S.R(img, C("#352c3e"), x, ground - 12, 34, 3)
				S.R(img, C("#352c3e"), x + 2, ground - 9, 3, 9)
				S.R(img, C("#352c3e"), x + 29, ground - 9, 3, 9)
		"szklo":
			for x in [132, 330]:
				S.E(img, S.rgba(241, 235, 250, 0.6), x, ground - 8, 8, 8)
				S.R(img, C("#676d80"), x - 1, ground - 3, 2, 3)
				S.R(img, C("#64697a"), x - 3, ground - 10, 6, 3)
		"czern1":
			S.R(img, C("#717376"), 204, ground - 22, 1, 22)
			S.R(img, C("#717376"), 200, ground - 16, 9, 1)
		"kosci":
			for x in [122, 318]:
				S.R(img, C("#cec9d4"), x, ground - 14, 14, 14)
				S.R(img, C("#693c87"), x + 3, ground - 11, 3, 3)
				S.R(img, C("#693c87"), x + 8, ground - 6, 3, 3)


# ---------- wnętrze wagonu ----------

## Barwy wnętrz 0.2: fiolet, popiel, srebro i czerń. Żadnych zieleni ani czerwieni w tłach.
const IN := {
	"wall": "#241f2e", "wall_d": "#1a1622", "wall_l": "#2f2839", "line": "#1c1825",
	"ceil": "#110f16", "ceil_l": "#1c1924",
	"trim": "#7e7690", "trim_l": "#bdb5cf", "trim_d": "#463f54",
	"wood": "#2c2431", "wood_l": "#3f3447", "wood_d": "#19141d",
	"velvet": "#3a2357", "velvet_l": "#5a3b84", "velvet_d": "#24143a",
	"floor": "#25222b", "floor_2": "#201d26", "runner": "#2a1a3f", "runner_l": "#6a54a0", "runner_d": "#1b1029",
	"glass": "#0c0a11", "paper": "#d8d3e0", "silver": "#c9c6d6", "ink": "#121016",
}

## Strefy kliknięć w nowych miejscach (piksele logiczne).
const DOOR_L := Rect2(6, 36, 34, 178)
const DOOR_R := Rect2(435, 32, 42, 182)
## Gdzie w nowym pomieszczeniu pojawiają się rzeczy: podłoga po bokach i blat bilardu.
## Blat bilardu (klik kładzie kartkę) i miejsce kartki. CELLS: drzwi cel w więzieniu, judasz w środku drzwi.
const NEW_TABLE := Rect2(134, 168, 212, 50)
const NEW_PAPER := Vector2(206, 190)
const CELL_X := [64, 128, 192, 256, 320, 384]
const CELL_W := 46
const CELL_HATCH := Rect2(6, 24, 34, 34)
const CELL_TOP := 64
const NEW_SPOTS := [Vector2(74, 244), Vector2(112, 254), Vector2(372, 252), Vector2(418, 242), Vector2(206, 190)]
## Pokój konduktora: zwykły przedział 3 × 3 m (łóżko, rozkładany stół, rozkładane krzesło, kosz).
const ROOM_WIN := Rect2i(170, SY, 140, SH)
const ROOM_BED := Rect2(46, 158, 136, 54)
const ROOM_JOURNAL := Rect2(240, 150, 32, 18)
## Zwierzak gracza śpi NA ŁÓŻKU, w nogach (trafienie „coco” zostaje pod tą nazwą dla zgodności).
const ROOM_PET := Rect2(130, 158, 40, 28)
const PET_BED_POS := Vector2(150, 184)
## Rozkładany stół pod oknem: tu leżą kartki do znalezienia w pokoju.
const ROOM_TABLE := Rect2(236, 148, 66, 22)
const ROOM_NOTE_POS := Vector2(286, 161)
## Odpowiedź autorki: obraz nad łóżkiem (za nim skrytka, która przetrwa śmierć) i duża skrzynia na podłodze.
const ROOM_PAINTING := Rect2(86, 104, 40, 30)
## Odpowiedź autorki: monitor tylko dla konduktora, na ścianie nad krzesłem.
const ROOM_MONITOR := Rect2(326, 92, 40, 30)
const MONITOR_GLASS := Rect2i(330, 96, 32, 21)
const ROOM_CHEST := Rect2(186, 194, 42, 24)
## Prompt 22: kartka 1 pod łóżkiem (widoczna spod ramy).
const ROOM_UNDER_BED := Vector2(104, 222)
const TOILET_WIN := Rect2i(108, 46, 48, 50)
const TOILET_MIRROR := Rect2(202, 40, 76, 94)
const MIRROR_GLASS := Rect2i(210, 52, 60, 76)
const TOILET_CABINET := Rect2(292, 52, 50, 64)
## Autorka (18 grudnia): chłodnia od 2. życia, przy prawych drzwiach toalety (szafa przerobiona z lodówką sklepową).
const TOILET_COLD := Rect2(386, 66, 44, 144)

var room: Texture2D
var toilet: Texture2D
var nowe: Texture2D
var bilard: Texture2D
var nowe_drzwi: Texture2D
var cela: Texture2D
var cela_drzwi: Texture2D
var cela_kraty: Texture2D
var mirror_glare: Texture2D
var vignette_w: Texture2D
var gangway_glow: Texture2D
var _plaques := {}
var _suns := {}


func K(id: String) -> Color:
	return Color(IN[id])


## Pas światłocienia: schodkowe przejście alfy (pixel-art), liczony raz przy budowie.
func _band(img: Image, x: int, y: int, w: int, h: int, col: Color, a0: float, a1: float, vertical := true, steps := 8) -> void:
	if w <= 0 or h <= 0:
		return
	var ov := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var n := h if vertical else w
	for i in n:
		var t := float(i) / maxf(1.0, n - 1.0)
		var a := roundf(lerpf(a0, a1, t) * steps) / steps
		if a <= 0.0:
			continue
		var c := Color(col.r, col.g, col.b, a)
		if vertical:
			ov.fill_rect(Rect2i(0, i, w, 1), c)
		else:
			ov.fill_rect(Rect2i(i, 0, 1, h), c)
	img.blend_rect(ov, Rect2i(0, 0, w, h), Vector2i(x, y))


## Płycina z fazą: jasna krawędź u góry i z lewej, cień u dołu i z prawej.
func _panel(img: Image, x: int, y: int, w: int, h: int, base: Color, hi: Color, lo: Color) -> void:
	S.R(img, lo, x, y, w, h)
	S.R(img, hi, x, y, w - 1, h - 1)
	S.R(img, base, x + 1, y + 1, w - 2, h - 2)
	S.R(img, lo, x + 3, y + 3, w - 6, 1)
	S.R(img, lo, x + 3, y + 3, 1, h - 6)
	S.R(img, hi, x + 3, y + h - 4, w - 6, 1)
	S.R(img, hi, x + w - 4, y + 3, 1, h - 6)


func _rivets(img: Image, x0: int, x1: int, y: int, step: int, c: Color) -> void:
	for x in range(x0, x1, step):
		S.R(img, c, x, y, 1, 1)


func build() -> void:
	var g: Image = S.new_img(W, H)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	_wall(g, 0, W)
	_ceiling(g)
	_wainscot(g, 0, W)
	for xc in CENTERS:
		_window(g, xc - WIN_W / 2, SY, WIN_W, SH, true)
	for i in 3:
		_sconce(g, CENTERS[i] + 49, 84)
	_racks(g, rng)
	_floor(g, rng, true)
	for bi in 4:
		var xc: int = CENTERS[bi]
		if BAYS[bi] == "front":
			_bench_front(g, xc)
		else:
			_compartment(g, xc, bi)
	_left_end(g, true)
	_gangway_door(g)
	interior = S.tex(g)
	var tf: Image = S.new_img(W, H)
	for bi in 4:
		if BAYS[bi] != "front":
			_table(tf, CENTERS[bi], bi)
	table_fore = S.tex(tf)

	# skrzydło lewych drzwi (wsiadanie na postojach)
	var d: Image = S.new_img(30, 174)
	S.R(d, K("wood"), 0, 0, 30, 174)
	S.R(d, K("wood_l"), 0, 0, 30, 1)
	S.R(d, K("wood_l"), 0, 0, 1, 174)
	S.R(d, K("wood_d"), 29, 0, 1, 174)
	S.R(d, K("trim_d"), 4, 16, 22, 48)
	S.R(d, K("glass"), 5, 17, 20, 46)
	S.E(d, K("glass"), 15, 18, 10, 5)
	S.P(d, S.rgba(236, 232, 248, 0.12), [8, 19, 13, 19, 5, 50, 5, 34])
	_panel(d, 4, 74, 22, 40, K("wood"), K("wood_l"), K("wood_d"))
	_panel(d, 4, 120, 22, 46, K("wood"), K("wood_l"), K("wood_d"))
	S.R(d, K("silver"), 24, 88, 3, 12)
	S.R(d, K("trim_d"), 25, 99, 2, 1)
	for yy in range(6, 170, 12):
		S.R(d, K("trim_d"), 1, yy, 1, 1)
		S.R(d, K("trim_d"), 28, yy, 1, 1)
	door_panel = d
	door_tex = S.tex(d)

	_build_light_sprites()
	_build_room()
	_build_toilet()
	_build_new()


func _wall(g: Image, x0: int, x1: int) -> void:
	S.R(g, K("wall"), x0, 0, x1 - x0, 212)
	for x in range(x0, x1, 14):
		S.R(g, K("line"), x, 16, 1, 136)
		S.R(g, K("wall_l"), x + 1, 16, 1, 136)
	# światłocień: mrok pod sufitem i nad boazerią
	_band(g, x0, 16, x1 - x0, 30, Color.BLACK, 0.55, 0.0)
	_band(g, x0, 118, x1 - x0, 34, Color.BLACK, 0.0, 0.4)


func _ceiling(g: Image) -> void:
	S.R(g, K("ceil"), 0, 0, W, 16)
	S.R(g, K("ceil_l"), 0, 5, W, 1)
	S.R(g, K("ceil_l"), 0, 10, W, 1)
	S.R(g, K("trim_d"), 0, 13, W, 1)
	S.R(g, K("trim"), 0, 14, W, 1)
	S.R(g, K("wall_d"), 0, 15, W, 1)
	for x in range(1, W, 6):
		S.R(g, K("trim_d"), x, 16, 3, 2)
		S.R(g, K("ceil"), x + 1, 17, 1, 1)
	for xc in CENTERS:
		S.R(g, Color("#08070b"), xc - 49, 0, 2, 15)
		S.R(g, K("trim_d"), xc - 50, 12, 4, 2)


func _wainscot(g: Image, x0: int, x1: int) -> void:
	S.R(g, K("wood"), x0, 151, x1 - x0, 61)
	S.R(g, K("trim_d"), x0, 149, x1 - x0, 1)
	S.R(g, K("trim"), x0, 150, x1 - x0, 1)
	S.R(g, K("wood_l"), x0, 151, x1 - x0, 2)
	S.R(g, K("wood_d"), x0, 153, x1 - x0, 1)
	var x := x0 + 3
	while x + 26 <= x1:
		_panel(g, x, 158, 26, 46, K("wood"), K("wood_l"), K("wood_d"))
		x += 30
	_band(g, x0, 154, x1 - x0, 58, Color.BLACK, 0.0, 0.35)


## Okno z ramą, parapetem, lambrekinem i zasłonami z aksamitu.
func _window(g: Image, x0: int, y0: int, w: int, h: int, curtains: bool) -> void:
	var dark := Color("#08070b")
	S.R(g, dark, x0 - 5, y0 - 5, w + 10, h + 10)
	S.R(g, K("trim_d"), x0 - 4, y0 - 4, w + 8, h + 8)
	S.R(g, K("trim"), x0 - 4, y0 - 4, w + 8, 1)
	S.R(g, K("trim"), x0 - 4, y0 - 4, 1, h + 8)
	S.R(g, K("trim_l"), x0 - 3, y0 - 3, w + 6, 1)
	S.R(g, dark, x0 - 1, y0 - 1, w + 2, h + 2)
	S.clear(g, x0, y0, w, h)
	var corner := dark
	for c in [[x0, y0, 2, 1], [x0, y0, 1, 2], [x0 + w - 2, y0, 2, 1], [x0 + w - 1, y0, 1, 2],
			[x0, y0 + h - 1, 2, 1], [x0, y0 + h - 2, 1, 2], [x0 + w - 2, y0 + h - 1, 2, 1], [x0 + w - 1, y0 + h - 2, 1, 2]]:
		S.R(g, corner, c[0], c[1], c[2], c[3])
	# zwornik nad oknem
	S.R(g, K("trim_d"), x0 + w / 2 - 4, y0 - 8, 8, 4)
	S.R(g, K("trim_l"), x0 + w / 2 - 3, y0 - 8, 6, 1)
	S.R(g, K("trim"), x0 + w / 2 - 1, y0 - 6, 2, 1)
	# parapet z cieniem
	S.R(g, K("trim_d"), x0 - 6, y0 + h + 2, w + 12, 4)
	S.R(g, K("trim_l"), x0 - 6, y0 + h + 2, w + 12, 1)
	S.R(g, K("trim"), x0 - 6, y0 + h + 3, w + 12, 1)
	_band(g, x0 - 6, y0 + h + 6, w + 12, 5, Color.BLACK, 0.5, 0.0)
	# odblaski szyby
	S.P(g, S.rgba(236, 232, 248, 0.07), [x0 + 14, y0, x0 + 26, y0, x0 + 4, y0 + h, x0, y0 + h, x0, y0 + 34])
	S.P(g, S.rgba(236, 232, 248, 0.05), [x0 + w * 0.64, y0, x0 + w * 0.71, y0, x0 + w * 0.4, y0 + h, x0 + w * 0.33, y0 + h])
	if not curtains:
		return
	# lambrekin z frędzlami
	S.R(g, K("velvet_d"), x0 - 2, y0 - 1, w + 4, 6)
	S.R(g, K("velvet"), x0 - 2, y0 - 1, w + 4, 4)
	S.R(g, K("velvet_l"), x0 - 2, y0 - 1, w + 4, 1)
	var sx := x0 - 2
	while sx < x0 + w + 2:
		S.R(g, K("velvet"), sx + 1, y0 + 3, 5, 2)
		S.R(g, K("velvet_d"), sx + 2, y0 + 5, 3, 1)
		S.R(g, K("silver"), sx + 3, y0 + 6, 1, 1)
		sx += 7
	for side in [0, 1]:
		var cx0: int = (x0 + w - 9) if side else x0
		_curtain(g, cx0, y0 + 4, 9, 70)
		var tie_x: int = (cx0 + 4) if side else cx0
		S.R(g, K("velvet"), tie_x, y0 + 74, 5, h - 74)
		S.R(g, K("velvet_d"), tie_x + (4 if side else 0), y0 + 74, 1, h - 74)
		S.R(g, K("velvet_l"), tie_x + (0 if side else 4), y0 + 76, 1, h - 78)
		S.R(g, K("velvet_d"), tie_x + 2, y0 + 78, 1, h - 80)
		# sznur z chwostem
		S.R(g, K("silver"), tie_x - 1, y0 + 72, 7, 2)
		S.R(g, K("trim"), tie_x + (5 if side else -1), y0 + 74, 1, 5)
		S.R(g, K("trim_l"), tie_x + (5 if side else -1), y0 + 79, 1, 1)


func _curtain(g: Image, x: int, y: int, w: int, h: int) -> void:
	S.R(g, K("velvet"), x, y, w, h)
	for i in range(0, w, 3):
		S.R(g, K("velvet_l"), x + i, y, 1, h)
		S.R(g, K("velvet_d"), x + i + 2, y, 1, h)
	_band(g, x, y + h - 22, w, 22, K("velvet"), 0.0, 1.0, true, 4)
	S.R(g, K("velvet_d"), x, y + h - 2, w, 2)


func _sconce(g: Image, x: int, y: int) -> void:
	# kinkiet z kryształem między oknami
	S.R(g, K("trim_d"), x - 1, y, 3, 10)
	S.R(g, K("trim"), x - 2, y + 9, 5, 2)
	S.R(g, K("trim_l"), x - 2, y + 9, 5, 1)
	S.P(g, Color("#9f86e0"), [x - 1, y - 5, x + 2, y - 5, x + 1.5, y, x - 0.5, y])
	S.R(g, Color("#e4dcff"), x, y - 4, 1, 2)


func _racks(g: Image, rng: RandomNumberGenerator) -> void:
	S.R(g, K("trim"), 42, 30, 388, 1)
	S.R(g, K("trim_d"), 42, 31, 388, 1)
	S.R(g, K("trim_l"), 42, 29, 388, 1)
	for xc in CENTERS:
		S.R(g, K("trim"), xc - 46, 16, 1, 15)
		S.R(g, K("trim"), xc + 46, 16, 1, 15)
		S.R(g, K("trim_d"), xc - 47, 22, 3, 1)
		S.R(g, K("trim_d"), xc + 45, 22, 3, 1)
		var bx: int = xc - 40
		while bx < xc + 28:
			var bw := 12 + int(rng.randf() * 16)
			var bh := 6 + int(rng.randf() * 7)
			if rng.randf() < 0.74:
				var col := Color(["#4a3a5c", "#6f6879", "#2b1b3d", "#3d4259", "#544b5e", "#2f2a38"][int(rng.randf() * 6)])
				S.R(g, col, bx, 29 - bh, bw, bh)
				S.R(g, S.shade(col, 0.18), bx, 29 - bh, bw, 1)
				S.R(g, S.shade(col, -0.35), bx, 28, bw, 1)
				S.R(g, S.shade(col, -0.2), bx + bw - 1, 29 - bh, 1, bh)
				S.R(g, K("silver"), bx + 2, 29 - bh, 2, 2)
				S.R(g, K("silver"), bx + bw - 4, 29 - bh, 2, 2)
				S.R(g, S.shade(col, 0.3), bx + (bw >> 1) - 2, 28 - bh, 5, 1)
				if rng.randf() < 0.3:
					S.R(g, Color("#d8d3e0"), bx + 4, 31 - bh, 3, 2)
			bx += bw + 2 + int(rng.randf() * 8)


func _floor(g: Image, rng: RandomNumberGenerator, runner: bool) -> void:
	var y := 210
	while y < 262:
		var off := 9 if ((y - 210) / 6) % 2 else 0
		S.R(g, K("floor") if ((y - 210) / 6) % 2 == 0 else K("floor_2"), 0, y, W, 6)
		var x := -off
		while x < W:
			S.R(g, K("wood_d"), x, y, 1, 6)
			x += 26
		S.R(g, Color("#2c2833"), 0, y, W, 1)
		y += 6
	for i in 50:
		S.R(g, Color("#2f2b36"), int(rng.randf() * W), 214 + int(rng.randf() * 44), 2 + int(rng.randf() * 5), 1)
	if runner:
		S.R(g, K("runner"), 0, 221, W, 28)
		S.R(g, K("runner_d"), 0, 221, W, 1)
		S.R(g, K("runner_l"), 0, 223, W, 1)
		S.R(g, K("runner_l"), 0, 246, W, 1)
		S.R(g, K("runner_d"), 0, 248, W, 1)
		for x in range(6, W, 18):
			# romb i kropki: wzór chodnika
			S.P(g, K("runner_d"), [x, 234.5, x + 6, 228, x + 12, 234.5, x + 6, 241])
			S.P(g, Color("#3a2756"), [x + 2, 234.5, x + 6, 230, x + 10, 234.5, x + 6, 239])
			S.R(g, K("runner_l"), x + 6, 234, 1, 1)
			S.R(g, Color("#3a2756"), x + 15, 226, 1, 1)
			S.R(g, Color("#3a2756"), x + 15, 243, 1, 1)
	_band(g, 0, 210, W, 12, Color.BLACK, 0.6, 0.0)
	S.R(g, Color("#141118"), 0, 210, W, 1)
	S.R(g, Color("#1d1a22"), 0, 258, W, 4)
	S.R(g, Color("#08070a"), 0, 262, W, 8)
	S.R(g, K("trim_d"), 0, 262, W, 1)


func _left_end(g: Image, boarding: bool) -> void:
	S.R(g, K("wall_d"), 0, 0, 8, 262)
	S.R(g, Color("#0d0b11"), 38, 16, 4, 196)
	S.R(g, K("trim_d"), 3, 33, 38, 4)
	S.R(g, K("trim"), 3, 33, 38, 1)
	S.R(g, K("trim_d"), 5, 37, 3, 175)
	S.R(g, K("trim_d"), 38, 37, 3, 175)
	S.R(g, K("trim"), 5, 37, 1, 175)
	S.R(g, Color("#050407"), 8, 38, 30, 174)
	S.R(g, K("trim"), 6, 210, 34, 2)
	S.R(g, K("trim_l"), 6, 210, 34, 1)
	if not boarding:
		# drzwi przejścia narysowane na stałe (pokój, toaleta)
		var d: Image = S.new_img(30, 174)
		_door_leaf(d, 30, 174)
		g.blit_rect(d, Rect2i(0, 0, 30, 174), Vector2i(8, 38))


## Skrzydło drzwi przejścia: łukowe okienko, płyciny, klamka.
func _door_leaf(d: Image, w: int, h: int) -> void:
	S.R(d, K("wood"), 0, 0, w, h)
	S.R(d, K("wood_l"), 0, 0, w, 1)
	S.R(d, K("wood_l"), 0, 0, 1, h)
	S.R(d, K("wood_d"), w - 1, 0, 1, h)
	var cx := w / 2
	S.R(d, K("trim_d"), 4, 12, w - 8, 46)
	S.E(d, K("trim_d"), cx, 12, (w - 8) / 2, 6)
	S.R(d, Color("#161226"), 5, 13, w - 10, 44)
	S.E(d, Color("#161226"), cx, 13, (w - 10) / 2, 5)
	S.R(d, K("trim_d"), cx - 1, 8, 2, 50)
	S.P(d, S.rgba(236, 232, 248, 0.14), [6, 20, 10, 16, 8, 40, 6, 44])
	_panel(d, 4, 66, w - 8, 44, K("wood"), K("wood_l"), K("wood_d"))
	_panel(d, 4, 116, w - 8, h - 124, K("wood"), K("wood_l"), K("wood_d"))
	S.R(d, K("silver"), w - 7, 88, 4, 2)
	S.R(d, K("trim"), w - 6, 90, 2, 6)
	S.R(d, K("trim_l"), w - 7, 88, 4, 1)


func _gangway_door(g: Image) -> void:
	S.R(g, K("wall_d"), 430, 0, 50, 262)
	S.R(g, K("wall"), 432, 16, 48, 196)
	_band(g, 432, 16, 48, 196, Color.BLACK, 0.2, 0.45)
	S.R(g, K("trim_d"), 434, 30, 44, 184)
	S.R(g, K("trim"), 434, 30, 44, 1)
	S.R(g, K("trim"), 434, 30, 1, 184)
	S.R(g, K("trim_l"), 435, 31, 42, 1)
	var d: Image = S.new_img(38, 178)
	_door_leaf(d, 38, 178)
	g.blit_rect(d, Rect2i(0, 0, 38, 178), Vector2i(437, 34))
	S.R(g, K("trim"), 434, 211, 44, 2)
	S.R(g, K("trim_l"), 434, 211, 44, 1)


## Ławka wzdłuż ściany, osoby patrzą en face (jak w wersji webowej).
func _bench_front(g: Image, xc: int) -> void:
	# ławka na sześć osób (odpowiedź autorki: w wagonie tyle miejsc siedzących, ile się zmieści)
	var x0 := xc - 48
	var w0 := 96
	S.R(g, K("wood_d"), x0 - 1, 165, w0 + 2, 34)
	S.R(g, K("velvet_d"), x0, 166, w0, 32)
	S.R(g, K("velvet"), x0 + 1, 167, w0 - 2, 29)
	S.R(g, K("wood_l"), x0, 165, w0, 2)
	for i in 7:
		S.R(g, K("velvet_d"), xc - 48 + i * 16, 168, 1, 28)
		S.R(g, K("velvet_l"), xc - 47 + i * 16, 168, 1, 28)
	for i in 6:
		S.R(g, K("silver"), xc - 40 + i * 16, 175, 1, 1)
		S.R(g, K("silver"), xc - 40 + i * 16, 186, 1, 1)
	S.R(g, K("velvet"), x0, 197, w0, 6)
	S.R(g, K("velvet_l"), x0, 197, w0, 1)
	S.R(g, K("wood"), x0, 203, w0, 2)
	S.R(g, K("wood_l"), x0, 203, w0, 1)
	S.R(g, Color("#0b090d"), x0 + 2, 205, w0 - 4, 7)
	S.R(g, K("trim"), xc - 44, 204, 2, 10)
	S.R(g, K("trim"), xc + 42, 204, 2, 10)


const SCREEN_DX := -9


## Mały ekran na nóżce (6×5 px); lit = świeci.
func _table_screen(g: Image, x: int, y: int, lit: bool) -> void:
	S.R(g, Color("#0b0a0e"), x - 1, y - 1, 8, 7)
	S.R(g, Color("#2b2832"), x, y, 6, 5)
	S.R(g, Color("#d9d2ec") if lit else Color("#15131c"), x + 1, y + 1, 4, 3)
	S.R(g, Color("#3c3846"), x + 2, y + 5, 2, 1)


## Przedział: dwie ławki z wysokim oparciem twarzami do siebie i stolik pod oknem.
func _compartment(g: Image, xc: int, bi: int) -> void:
	for side in [-1, 1]:
		var back_x: int = xc - 46 if side < 0 else xc + 40
		# oparcie widziane z boku: drewniana rama, aksamit od strony siedzącego
		S.R(g, K("wood_d"), back_x - 1, 157, 8, 56)
		S.R(g, K("wood"), back_x, 158, 6, 54)
		S.R(g, K("velvet"), back_x + (3 if side < 0 else 0), 160, 3, 34)
		S.R(g, K("velvet_l"), back_x + (5 if side < 0 else 0), 160, 1, 34)
		S.R(g, K("wood_l"), back_x + (5 if side < 0 else 0), 196, 1, 15)
		S.R(g, K("wood_d"), back_x + 1, 179, 2, 1)
		S.P(g, K("wood_l"), [back_x, 158, back_x + 6, 158, back_x + 10, 154, back_x + 4, 154])
		S.R(g, K("trim"), back_x + 4, 154, 6, 1)
		S.R(g, K("silver"), back_x + 6, 153, 2, 1)
		# siedzisko obite aksamitem
		var sx: int = xc - 40 if side < 0 else xc + 20
		S.P(g, K("velvet"), [sx, 196, sx + 20, 196, sx + 26, 189, sx + 6, 189])
		S.R(g, K("velvet_l"), sx + 5, 190, 18, 1)
		S.R(g, K("velvet_d"), sx + 3, 193, 19, 1)
		S.R(g, K("velvet"), sx, 196, 20, 6)
		S.R(g, K("velvet_l"), sx, 196, 20, 1)
		S.R(g, K("silver"), sx + 6, 198, 1, 1)
		S.R(g, K("silver"), sx + 13, 198, 1, 1)
		S.R(g, K("wood"), sx, 202, 20, 2)
		S.R(g, K("wood_l"), sx, 202, 20, 1)
		S.R(g, Color("#0b090d"), sx + 1, 204, 18, 8)
		var leg_x: int = sx + 16 if side < 0 else sx + 2
		S.R(g, K("trim"), leg_x, 204, 2, 9)
		S.R(g, K("trim_d"), leg_x + 1, 204, 1, 9)
	# Autorka (18 grudnia): trzecie miejsce za stolikiem, oparcie pod oknem
	S.R(g, K("wood_d"), xc - 11, 157, 24, 30)
	S.R(g, K("velvet"), xc - 10, 159, 22, 27)
	S.R(g, K("velvet_l"), xc - 10, 159, 22, 1)
	S.R(g, K("velvet_d"), xc - 10, 172, 22, 1)
	S.R(g, K("trim"), xc - 11, 156, 24, 1)
	_table(g, xc, bi)


## Stolik z ekranem i drobiazgami (też osobno na table_fore, przed osobą za stolikiem).
func _table(g: Image, xc: int, bi: int) -> void:
	S.P(g, K("wood_l"), [xc - 9, 184, xc + 9, 184, xc + 12, 181, xc - 6, 181])
	S.R(g, K("wood"), xc - 9, 184, 18, 2)
	S.R(g, K("trim"), xc - 9, 186, 18, 1)
	S.R(g, K("wood_d"), xc - 1, 187, 2, 24)
	S.R(g, K("trim_d"), xc - 4, 210, 8, 2)
	# odpowiedź autorki: mały ekran przy każdym stoliku (zgaszony; świeci, gdy ktoś za niego płaci)
	_table_screen(g, xc + SCREEN_DX, 176, false)
	# drobiazgi na stoliku
	match bi:
		0:
			S.R(g, K("paper"), xc - 4, 178, 4, 3)
			S.R(g, Color("#9e98a8"), xc - 4, 180, 4, 1)
			S.R(g, K("paper"), xc, 179, 1, 1)
		2:
			S.R(g, Color("#3d3554"), xc + 2, 174, 3, 7)
			S.R(g, Color("#3d3554"), xc + 3, 172, 1, 2)
			S.R(g, Color("#a69ad0"), xc + 2, 175, 1, 3)
		_:
			S.R(g, Color("#e2dceb"), xc - 3, 176, 2, 5)
			S.R(g, K("silver"), xc - 4, 180, 4, 1)
			S.R(g, Color("#f2ecff"), xc - 3, 175, 1, 1)


## Tabliczka z napisem 3×5 (numer wagonu, cel drzwi). Liczona raz na tekst.
func plaque(s: String) -> Texture2D:
	if _plaques.has(s):
		return _plaques[s]
	var tw := maxi(3, S._txt_w(s))
	var img: Image = S.new_img(tw + 6, 9)
	S.R(img, K("trim_d"), 0, 0, tw + 6, 9)
	S.R(img, K("silver"), 1, 1, tw + 4, 7)
	S.R(img, K("trim_l"), 1, 1, tw + 4, 1)
	S.R(img, K("trim"), 1, 7, tw + 4, 1)
	S._txt(img, s, 3, 2, K("ink"))
	var t: Texture2D = S.tex(img)
	_plaques[s] = t
	return t


## Duża cyfra/napis szablonowy ×2 (numer wagonu nad drzwiami).
func stencil(s: String) -> Texture2D:
	var key := "#" + s
	if _plaques.has(key):
		return _plaques[key]
	var tw := maxi(3, S._txt_w(s))
	var small: Image = S.new_img(tw, 5)
	S._txt(small, s, 0, 0, K("trim_l"))
	small.resize(tw * 2, 10, Image.INTERPOLATE_NEAREST)
	var img: Image = S.new_img(tw * 2 + 2, 12)
	var sh: Image = small.duplicate()
	for yy in sh.get_height():
		for xx in sh.get_width():
			if sh.get_pixel(xx, yy).a > 0.0:
				sh.set_pixel(xx, yy, Color(0, 0, 0, 0.7))
	img.blend_rect(sh, Rect2i(0, 0, tw * 2, 10), Vector2i(1, 1))
	img.blend_rect(small, Rect2i(0, 0, tw * 2, 10), Vector2i(0, 0))
	var t: Texture2D = S.tex(img)
	_plaques[key] = t
	return t


## Słońce: całe albo rozbite (rdzeń z pęknięciami i unoszące się odłamki).
func sun_parts(hex: String, broken: bool) -> Dictionary:
	var key := "%s|%s" % [hex, broken]
	if _suns.has(key):
		return _suns[key]
	var c := Color(hex)
	var r := 11
	var core: Image = S.new_img(r * 2 + 6, r * 2 + 6)
	var cx := r + 3
	var rim: Color = S.shade(c, -0.32) if c.get_luminance() > 0.3 else S.shade(c, 0.3)
	# poświata, obwódka i tarcza
	S.E(core, Color(c.r, c.g, c.b, 0.12), cx, cx, r + 3, r + 3)
	S.E(core, Color(c.r, c.g, c.b, 0.2), cx, cx, r + 1, r + 1)
	S.E(core, rim, cx, cx, r, r)
	S.E(core, c, cx, cx, r - 1, r - 1)
	S.E(core, S.shade(c, 0.35) if c.get_luminance() < 0.5 else S.shade(c, -0.07), cx - 2, cx - 2, r - 5, r - 5)
	var shards: Array = []
	if broken:
		# wyrwane kawałki i ciemne pęknięcia
		var dark := Color("#2a2040")
		_poly_clear(core, [cx + 2, cx - r - 4, cx + r + 4, cx - r - 4, cx + r + 4, cx + 1, cx + 6, cx - 1])
		_poly_clear(core, [cx - r - 4, cx + 4, cx - 2, cx + 7, cx - 5, cx + r + 4, cx - r - 4, cx + r + 4])
		for p in [[0, 0], [1, 1], [2, 1], [3, 2], [4, 3], [5, 3], [-1, 1], [-2, 2], [-2, 3], [-3, 4], [1, -1], [2, -2], [2, -3], [3, -4],
				[-1, -1], [-2, -1], [-3, -2], [-4, -2], [-5, -3], [-6, -3], [0, 2], [0, 3], [1, 4], [1, 5], [0, 6]]:
			S.R(core, dark, cx + p[0], cx + p[1], 1, 1)
		# krawędzie przełomów
		for p in [[6, -1], [7, 0], [8, 1], [9, 1], [-3, 6], [-4, 7], [-5, 8], [-2, 5]]:
			S.R(core, rim, cx + p[0], cx + p[1], 1, 1)
		for spec in [[8, 6, 1], [6, 7, -1], [7, 4, 1], [4, 4, -1]]:
			var sw: int = spec[0]
			var sh2: int = spec[1]
			var im: Image = S.new_img(sw + 2, sh2 + 2)
			var pts := [0, 0, sw + 1, 1 if spec[2] > 0 else 0, sw, sh2 + 1, 0, sh2]
			S.P(im, rim, pts)
			S.P(im, c, [1, 1, sw, 2 if spec[2] > 0 else 1, sw - 1, sh2, 1, sh2 - 1])
			shards.append(S.tex(im))
	var out := {"core": S.tex(core), "off": Vector2(-cx, -cx), "shards": shards,
		"spots": [Vector2(10, -16), Vector2(-17, 5), Vector2(13, 6), Vector2(-9, -17)]}
	_suns[key] = out
	return out


func _poly_clear(img: Image, pts: Array) -> void:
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
				S.clear(img, a, y, b - a, 1)
			k += 2


# ---------- pokój konduktora ----------


func _build_room() -> void:
	var g: Image = S.new_img(W, H)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	# zwykła, malowana ściana z jednym paskiem (bez tapety, bez ozdób)
	S.R(g, Color("#27222f"), 0, 0, W, 212)
	S.R(g, Color("#2d2836"), 0, 96, W, 2)
	S.R(g, Color("#221e2a"), 0, 98, W, 1)
	for i in 70:
		S.R(g, Color("#2b2633"), int(rng.randf() * W), 20 + int(rng.randf() * 126), 1 + int(rng.randf() * 3), 1)
	_band(g, 0, 16, W, 40, Color.BLACK, 0.62, 0.0)
	_band(g, 0, 108, W, 44, Color.BLACK, 0.0, 0.5)
	_ceiling(g)
	_wainscot(g, 0, W)
	_window(g, ROOM_WIN.position.x, SY, ROOM_WIN.size.x, SH, true)
	_floor(g, rng, false)
	# ciasno: lewa ściana przedziału blisko, mocny cień po bokach
	S.P(g, Color("#1a1620"), [0, 0, 40, 16, 40, 212, 0, 262])
	S.P(g, Color("#14111a"), [0, 0, 12, 4, 12, 247, 0, 262])
	S.R(g, Color("#0d0b11"), 40, 16, 2, 196)
	_band(g, 40, 16, 110, 196, Color.BLACK, 0.5, 0.0, false)
	_band(g, 330, 16, 100, 196, Color.BLACK, 0.0, 0.5, false)
	_coat_rack(g, 402, 42)
	_bunk(g)
	_fold_table(g)
	_fold_chair(g, 312)
	_wall_monitor(g)
	_bin(g, 356, 194)
	_gangway_door(g)
	room = S.tex(g)


func _coat_rack(g: Image, x: int, y: int) -> void:
	S.R(g, K("trim"), x + 8, y, 4, 2)
	S.R(g, K("trim_d"), x + 10, y + 2, 1, 6)
	# czapka konduktora
	S.R(g, Color("#1d2138"), x + 2, y + 2, 16, 6)
	S.R(g, Color("#2b3050"), x + 2, y + 2, 16, 1)
	S.R(g, Color("#5a3a8a"), x + 2, y + 6, 16, 1)
	S.R(g, Color("#0b0b12"), x, y + 8, 12, 2)
	S.R(g, K("silver"), x + 9, y + 4, 2, 2)
	# roboczy płaszcz
	S.P(g, Color("#22274a"), [x + 3, y + 12, x + 17, y + 12, x + 22, y + 92, x - 2, y + 92])
	S.P(g, Color("#181c36"), [x + 12, y + 12, x + 17, y + 12, x + 22, y + 92, x + 13, y + 92])
	S.P(g, Color("#2e3460"), [x + 3, y + 12, x + 9, y + 12, x + 6, y + 30])
	for by in [26, 40, 54, 68]:
		S.R(g, K("silver"), x + 9, y + by, 2, 2)
	S.R(g, Color("#2e3460"), x - 2, y + 91, 24, 1)


## Zwykłe łóżko kolejowe: rama z rurek, cienki materac, szary wełniany koc.
func _bunk(g: Image) -> void:
	var tube := Color("#6f6a7c")
	var tube_l := Color("#9a95a6")
	var tube_d := Color("#3c3846")
	# wezgłowie przy ścianie: dwie rurki i poprzeczki
	S.R(g, tube_d, 46, 150, 5, 62)
	S.R(g, tube, 47, 150, 3, 62)
	S.R(g, tube_l, 47, 150, 1, 62)
	for yy in [156, 166]:
		S.R(g, tube_d, 46, yy, 18, 3)
		S.R(g, tube, 47, yy, 16, 2)
	# rama i nogi
	S.R(g, tube_d, 46, 194, 134, 5)
	S.R(g, tube, 46, 195, 134, 3)
	S.R(g, tube_l, 46, 195, 134, 1)
	for lx in [48, 174]:
		S.R(g, tube_d, lx, 198, 4, 14)
		S.R(g, tube, lx + 1, 198, 2, 14)
	S.R(g, Color("#09080b"), 52, 199, 122, 12)
	# cienki materac
	S.R(g, Color("#8e889a"), 50, 184, 128, 11)
	S.R(g, Color("#a6a0b1"), 50, 184, 128, 1)
	for xx in range(54, 176, 8):
		S.R(g, Color("#7d7789"), xx, 189, 1, 3)
	# poduszka
	S.R(g, Color("#cfcad8"), 52, 175, 26, 10)
	S.R(g, Color("#e4e0ea"), 53, 175, 24, 2)
	S.R(g, Color("#aaa4b6"), 52, 184, 26, 1)
	S.R(g, Color("#bab4c5"), 60, 178, 10, 2)
	# szary wełniany koc z dwoma paskami, zwisa z boku
	S.P(g, Color("#57525f"), [78, 182, 178, 181, 180, 200, 76, 200])
	S.R(g, Color("#6a6573"), 79, 182, 99, 1)
	for sx in [96, 150]:
		S.R(g, Color("#433e4c"), sx, 182, 3, 18)
		S.R(g, Color("#4c3a6c"), sx + 1, 182, 1, 18)
	S.R(g, Color("#4b4654"), 76, 199, 104, 5)
	S.R(g, Color("#3a3642"), 76, 203, 104, 1)


## Monitor na ramieniu przykręconym do ściany: ciemna obudowa, zgaszony ekran (świeci, gdy konduktor patrzy).
func _wall_monitor(g: Image) -> void:
	var r := ROOM_MONITOR
	var x0 := int(r.position.x)
	var y0 := int(r.position.y)
	var w := int(r.size.x)
	var h := int(r.size.y)
	# ramię i płytka na ścianie
	S.R(g, Color("#3c3846"), x0 + w / 2 - 4, y0 + h, 8, 3)
	S.R(g, Color("#2a2731"), x0 + w / 2 - 1, y0 + h + 3, 2, 6)
	S.R(g, Color("#4a4552"), x0 + w / 2 - 5, y0 + h + 9, 10, 2)
	# obudowa
	S.R(g, Color("#0b0a0e"), x0 - 1, y0 - 1, w + 2, h + 2)
	S.R(g, Color("#2b2832"), x0, y0, w, h)
	S.R(g, Color("#4a4552"), x0, y0, w, 1)
	S.R(g, Color("#1c1a21"), x0, y0 + h - 1, w, 1)
	# zgaszony ekran
	var gl := MONITOR_GLASS
	S.R(g, Color("#0e0d14"), gl.position.x, gl.position.y, gl.size.x, gl.size.y)
	S.R(g, Color("#1b1924"), gl.position.x, gl.position.y, gl.size.x, 1)
	S.P(g, S.rgba(236, 232, 248, 0.05), [gl.position.x + 3, gl.position.y, gl.position.x + 9, gl.position.y, gl.position.x + 3, gl.position.y + gl.size.y, gl.position.x, gl.position.y + gl.size.y])
	# dioda (fioletowa) i przycisk
	S.R(g, Color("#6f5aa8"), x0 + w - 4, y0 + h - 3, 1, 1)
	S.R(g, Color("#4a4552"), x0 + 3, y0 + h - 3, 3, 1)


## Rozkładany stół przykręcony do ściany pod oknem: blat na zawiasie i ukośna podpórka.
func _fold_table(g: Image) -> void:
	var x0 := int(ROOM_TABLE.position.x)
	var top := 166
	# zawias i listwa na ścianie
	S.R(g, Color("#3c3846"), x0, top + 3, 66, 2)
	S.R(g, Color("#6f6a7c"), x0 + 4, top + 3, 4, 1)
	S.R(g, Color("#6f6a7c"), x0 + 56, top + 3, 4, 1)
	# blat (laminat, zwykły)
	S.R(g, Color("#0d0b11"), x0 - 1, top - 1, 68, 5)
	S.R(g, Color("#4a4552"), x0, top, 66, 3)
	S.R(g, Color("#6b6575"), x0, top, 66, 1)
	# ukośne podpórki z płaskownika
	for sx in [x0 + 8, x0 + 54]:
		S.P(g, Color("#3c3846"), [sx, top + 3, sx + 2, top + 3, sx + 6, top + 30, sx + 4, top + 30])
	S.R(g, Color("#3c3846"), x0 + 10, top + 29, 50, 1)
	# dziennik i blaszany kubek
	S.R(g, Color("#0e0a16"), x0 + 6, top - 10, 26, 10)
	S.R(g, Color("#2d2540"), x0 + 7, top - 9, 24, 6)
	S.R(g, Color("#3a3052"), x0 + 7, top - 9, 24, 1)
	S.R(g, K("paper"), x0 + 8, top - 3, 23, 2)
	S.R(g, Color("#8f78c8"), x0 + 12, top - 7, 10, 1)
	S.R(g, Color("#141118"), x0 + 38, top - 9, 9, 9)
	S.R(g, Color("#8c8798"), x0 + 39, top - 8, 7, 8)
	S.R(g, Color("#b3aebe"), x0 + 39, top - 8, 7, 1)
	S.R(g, Color("#6c6778"), x0 + 46, top - 6, 2, 4)


## Rozkładane krzesło: metalowa rama na krzyż, deska siedziska, wąskie oparcie.
func _fold_chair(g: Image, x: int) -> void:
	var m := Color("#7d788a")
	var md := Color("#3c3846")
	# oparcie
	S.R(g, md, x + 1, 158, 3, 30)
	S.R(g, md, x + 21, 158, 3, 30)
	S.R(g, m, x + 2, 158, 1, 30)
	S.R(g, m, x + 22, 158, 1, 30)
	S.R(g, Color("#433c4e"), x + 1, 160, 23, 7)
	S.R(g, Color("#57506a"), x + 1, 160, 23, 1)
	# siedzisko
	S.R(g, Color("#0d0b11"), x - 1, 186, 27, 4)
	S.R(g, Color("#4a4258"), x, 186, 25, 3)
	S.R(g, Color("#625a74"), x, 186, 25, 1)
	# nogi na krzyż
	for i in 22:
		var t := float(i) / 21.0
		S.R(g, md, x + 2 + roundi(t * 20.0), 190 + i, 2, 1)
		S.R(g, md, x + 22 - roundi(t * 20.0), 190 + i, 2, 1)
	S.R(g, m, x + 11, 200, 3, 2)


func _bin(g: Image, x: int, y: int) -> void:
	S.P(g, Color("#3a3342"), [x, y, x + 16, y, x + 14, y + 18, x + 2, y + 18])
	for yy in range(y + 2, y + 18, 3):
		S.R(g, Color("#4c4456"), x + 1, yy, 14, 1)
	for xx in range(x + 3, x + 14, 3):
		S.R(g, Color("#2a2431"), xx, y + 1, 1, 16)
	S.R(g, Color("#57505f"), x - 1, y, 18, 2)
	# zmięte kartki
	S.E(g, K("paper"), x + 5, y - 1, 3, 2)
	S.E(g, Color("#c4bdd0"), x + 11, y - 2, 3, 3)
	S.R(g, Color("#9e97ad"), x + 10, y - 2, 2, 1)


# ---------- nowe pomieszczenie ----------


## Pusty przedział bez okna; bilard to osobna warstwa (stoi od drugiego wejścia).
func _build_new() -> void:
	var g: Image = S.new_img(W, H)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3012
	_wall(g, 0, W)
	_wainscot(g, 42, W)
	_ceiling(g)
	_floor(g, rng, false)
	_left_end(g, false)
	nowe = S.tex(g)
	# drzwi do więzienia (widać je dopiero, gdy jest dokąd iść)
	var gd: Image = S.new_img(W, H)
	_gangway_door(gd)
	nowe_drzwi = S.tex(gd)
	_build_cell(g.duplicate())
	var b: Image = S.new_img(W, H)
	var dark := Color("#08070b")
	# cień i nogi
	S.E(b, Color(0, 0, 0, 0.4), 240, 250, 108, 6)
	for lx in [150, 318]:
		S.R(b, dark, lx - 1, 210, 14, 42)
		S.R(b, K("wood"), lx, 210, 12, 41)
		S.R(b, K("wood_l"), lx, 210, 2, 41)
		S.R(b, K("wood_d"), lx + 9, 210, 3, 41)
		S.R(b, K("trim_d"), lx - 1, 248, 14, 3)
	# rama i blat widziany lekko z góry
	S.P(b, dark, [156, 170, 324, 170, 348, 204, 132, 204])
	S.P(b, K("wood_l"), [157, 171, 323, 171, 346, 203, 134, 203])
	S.P(b, Color("#3a2460"), [164, 175, 316, 175, 334, 199, 146, 199])
	S.P(b, Color("#4d2f80"), [166, 177, 314, 177, 331, 199, 149, 199])
	S.R(b, Color("#5c4386"), 166, 177, 148, 1)
	# czoło stołu
	S.R(b, dark, 132, 203, 216, 14)
	S.R(b, K("wood"), 133, 204, 214, 12)
	S.R(b, K("wood_l"), 133, 204, 214, 1)
	S.R(b, K("wood_d"), 133, 213, 214, 3)
	S.R(b, K("trim"), 133, 209, 214, 1)
	# łuzy
	for q in [[165, 175, 4, 2], [240, 174, 4, 2], [315, 175, 4, 2], [148, 200, 6, 3], [240, 201, 5, 2], [332, 200, 6, 3]]:
		S.E(b, dark, q[0], q[1], q[2], q[3])
	# kule: trójkąt i biała
	var cols := ["#c9c6d6", "#9b7fe0", "#2a2540", "#6a54a0", "#e4dcff", "#7a58b8"]
	var k := 0
	for row in 3:
		for i in row + 1:
			var bx := 276 + row * 7
			var by := 187 + i * 5 - roundi(row * 2.5)
			S.E(b, Color(0, 0, 0, 0.35), bx, by + 2, 3, 1)
			S.E(b, Color(cols[k]), bx, by, 2, 2)
			S.R(b, Color(1, 1, 1, 0.7), bx - 1, by - 1, 1, 1)
			k += 1
	S.E(b, Color(0, 0, 0, 0.35), 184, 189, 3, 1)
	S.E(b, Color("#f4f0fb"), 184, 187, 2, 2)
	# kij oparty o ramę
	S.P(b, K("wood_l"), [222, 196, 262, 180, 263, 181, 223, 198])
	S.R(b, Color("#e4dcff"), 261, 180, 2, 1)
	bilard = S.tex(b)


## Więzienie ze zdrajcami (autorka, 1 stycznia): ta sama ściana, ciemniej, a w niej żelazne drzwi z okienkiem w kratach.
func _build_cell(g: Image) -> void:
	_band(g, 42, 16, W - 42, 196, Color.BLACK, 0.5, 0.25)
	cela = S.tex(g)
	var h := 212 - CELL_TOP
	var d: Image = S.new_img(CELL_W, h)
	var iron := Color("#3a3746")
	S.R(d, Color("#0b0a0f"), 0, 0, CELL_W, h)
	S.R(d, iron, 2, 2, CELL_W - 4, h - 2)
	S.R(d, Color("#5a5668"), 2, 2, CELL_W - 4, 1)
	S.R(d, Color("#5a5668"), 2, 2, 1, h - 2)
	S.R(d, Color("#23212c"), CELL_W - 4, 3, 2, h - 3)
	for y in [10, 70, 108, h - 8]:
		S.R(d, Color("#2b2935"), 3, y, CELL_W - 7, 3)
		for x in [5, 21, CELL_W - 9]:
			S.R(d, Color("#6d6980"), x, y + 1, 1, 1)
	S.R(d, Color("#8b879c"), CELL_W - 12, 84, 5, 2)
	S.R(d, Color("#15131b"), CELL_W - 10, 88, 2, 4)
	S.R(d, Color("#050407"), int(CELL_HATCH.position.x) - 1, int(CELL_HATCH.position.y) - 1, 36, 36)
	cela_drzwi = S.tex(d)
	var k: Image = S.new_img(34, 34)
	for x in [4, 12, 20, 28]:
		S.R(k, Color("#14121a"), x, 0, 2, 34)
		S.R(k, Color("#77738a"), x, 0, 1, 34)
	S.R(k, Color("#14121a"), 0, 16, 34, 2)
	cela_kraty = S.tex(k)


# ---------- toaleta ----------


func _build_toilet() -> void:
	var g: Image = S.new_img(W, H)
	S.R(g, Color("#29233a"), 0, 0, W, 212)
	# kafle w dolnej części ścian
	S.R(g, Color("#57536a"), 0, 98, W, 114)
	for yy in range(98, 210, 10):
		var off := 5 if ((yy - 98) / 10) % 2 else 0
		for xx in range(-off, W, 10):
			S.R(g, Color("#8c879a"), xx + 1, yy + 1, 9, 9)
			S.R(g, Color("#a39fb0"), xx + 1, yy + 1, 9, 1)
			S.R(g, Color("#78738a"), xx + 9, yy + 2, 1, 8)
	S.R(g, K("trim_d"), 0, 95, W, 3)
	S.R(g, K("trim"), 0, 95, W, 1)
	_band(g, 0, 16, W, 36, Color.BLACK, 0.6, 0.0)
	_band(g, 0, 150, W, 62, Color.BLACK, 0.0, 0.45)
	_band(g, 0, 16, 150, 196, Color.BLACK, 0.55, 0.0, false)
	_band(g, 330, 16, 150, 196, Color.BLACK, 0.0, 0.55, false)
	_ceiling(g)
	# małe okno z matową szybą
	var wx := TOILET_WIN.position.x
	var wy := TOILET_WIN.position.y
	_window(g, wx, wy, TOILET_WIN.size.x, TOILET_WIN.size.y, false)
	for yy in range(wy, wy + TOILET_WIN.size.y):
		var a := 0.3 + (0.08 if yy % 3 == 0 else 0.0)
		S.R(g, Color(0.84, 0.82, 0.92, a), wx, yy, TOILET_WIN.size.x, 1)
	S.R(g, K("trim_d"), wx + TOILET_WIN.size.x / 2 - 1, wy, 2, TOILET_WIN.size.y)
	# lustro w ozdobnej ramie
	S.R(g, Color("#08070b"), 202, 44, 76, 90)
	S.R(g, K("trim_d"), 203, 45, 74, 88)
	S.P(g, Color("#08070b"), [202, 49, 240, 33, 278, 49])
	S.P(g, K("trim_d"), [204, 49, 240, 35, 276, 49])
	S.P(g, K("trim"), [212, 48, 240, 38, 268, 48])
	S.E(g, K("trim_l"), 240, 35, 2, 2)
	S.R(g, K("trim"), 204, 49, 72, 1)
	S.R(g, K("trim"), 204, 49, 1, 83)
	S.R(g, K("trim_l"), 205, 50, 70, 1)
	var mgx := MIRROR_GLASS.position.x
	var mgy := MIRROR_GLASS.position.y
	S.R(g, Color("#0e0c14"), mgx - 1, mgy - 1, MIRROR_GLASS.size.x + 2, MIRROR_GLASS.size.y + 2)
	S.R(g, Color("#1a1726"), mgx, mgy, MIRROR_GLASS.size.x, MIRROR_GLASS.size.y)
	_band(g, mgx, mgy, MIRROR_GLASS.size.x, MIRROR_GLASS.size.y, Color("#2b2640"), 0.6, 0.0)
	for c in [[214, 56], [266, 56], [214, 124], [266, 124]]:
		S.R(g, K("trim_l"), c[0], c[1], 1, 1)
	# umywalka na postumencie
	S.P(g, Color("#d6d2de"), [210, 136, 270, 136, 263, 147, 217, 147])
	S.R(g, Color("#eeeaf4"), 210, 136, 60, 2)
	S.R(g, Color("#8f8b9c"), 218, 138, 44, 2)
	S.P(g, Color("#c4c0cc"), [230, 147, 250, 147, 254, 206, 226, 206])
	S.R(g, Color("#a29eab"), 246, 147, 6, 59)
	S.R(g, Color("#dedae6"), 231, 147, 2, 59)
	S.R(g, K("silver"), 238, 128, 4, 8)
	S.R(g, K("silver"), 235, 128, 10, 2)
	S.R(g, K("trim"), 240, 134, 2, 3)
	S.R(g, Color("#b9a6e6"), 262, 132, 7, 3)
	S.R(g, Color("#d8cdf6"), 262, 132, 7, 1)
	# apteczka (fioletowy krzyż, nie czerwony)
	var ax := int(TOILET_CABINET.position.x)
	var ay := int(TOILET_CABINET.position.y)
	S.R(g, Color("#08070b"), ax, ay, 50, 64)
	S.R(g, Color("#cfcbd8"), ax + 1, ay + 1, 48, 62)
	S.R(g, Color("#bcb7c6"), ax + 4, ay + 4, 42, 56)
	S.R(g, Color("#e4e0ea"), ax + 4, ay + 4, 42, 1)
	S.R(g, Color("#9c97a8"), ax + 45, ay + 4, 1, 56)
	S.R(g, Color("#4d2f80"), ax + 21, ay + 16, 8, 28)
	S.R(g, Color("#4d2f80"), ax + 11, ay + 26, 28, 8)
	S.R(g, Color("#7a58b8"), ax + 22, ay + 17, 6, 1)
	S.R(g, Color("#7a58b8"), ax + 12, ay + 27, 9, 1)
	S.R(g, K("trim"), ax + 41, ay + 30, 2, 6)
	S.R(g, K("trim"), ax - 2, ay + 66, 54, 2)
	S.R(g, K("trim_l"), ax - 2, ay + 66, 54, 1)
	var bottles := [["#9b7fe0", 4, 9], ["#c9c6d6", 3, 7], ["#3a2460", 5, 10], ["#e4dcff", 3, 6], ["#6a54a0", 4, 8]]
	var bx := ax + 2
	for b in bottles:
		S.R(g, Color(b[0]), bx, ay + 66 - int(b[2]), int(b[1]), int(b[2]))
		S.R(g, Color("#08070b"), bx + int(b[1]) / 2, ay + 64 - int(b[2]), 1, 2)
		S.R(g, S.rgba(255, 255, 255, 0.35), bx, ay + 66 - int(b[2]), 1, int(b[2]) - 1)
		bx += int(b[1]) + 4
	# sedes ze spłuczką
	S.R(g, Color("#c9c5d2"), 116, 126, 40, 18)
	S.R(g, Color("#e2deea"), 114, 124, 44, 3)
	S.R(g, Color("#a39fae"), 116, 142, 40, 2)
	S.R(g, K("silver"), 152, 130, 4, 2)
	S.R(g, K("silver"), 134, 144, 4, 36)
	S.P(g, Color("#d6d2de"), [112, 184, 160, 184, 156, 197, 147, 206, 125, 206, 116, 197])
	S.R(g, Color("#a9a5b4"), 140, 186, 16, 18)
	S.R(g, Color("#3a2a52"), 109, 179, 54, 5)
	S.R(g, Color("#57417a"), 109, 179, 54, 1)
	S.R(g, Color("#bdb9c6"), 128, 206, 16, 6)
	S.R(g, Color("#09080b"), 124, 211, 26, 2)
	# papier i ręcznik
	S.R(g, K("trim"), 172, 160, 10, 1)
	S.E(g, K("paper"), 177, 166, 4, 5)
	S.R(g, Color("#9e97ad"), 177, 166, 1, 1)
	S.R(g, K("silver"), 352, 118, 34, 2)
	S.R(g, Color("#4b3470"), 356, 120, 24, 44)
	S.R(g, Color("#5c4386"), 356, 120, 24, 2)
	S.R(g, Color("#6a54a0"), 356, 150, 24, 2)
	S.R(g, Color("#36244f"), 376, 120, 4, 44)
	for xx in range(356, 380, 2):
		S.R(g, K("silver"), xx, 164, 1, 2)
	# podłoga: szachownica
	for yy in range(210, 262, 8):
		for xx in range(0, W, 8):
			var dark := ((xx / 8) + (yy - 210) / 8) % 2 == 0
			S.R(g, Color("#1a1721") if dark else Color("#7e7a8a"), xx, yy, 8, 8)
	_band(g, 0, 210, W, 16, Color.BLACK, 0.65, 0.1)
	S.R(g, Color("#08070a"), 0, 262, W, 8)
	S.R(g, K("trim_d"), 0, 262, W, 1)
	_left_end(g, false)
	_gangway_door(g)
	toilet = S.tex(g)

	var mg: Image = S.new_img(MIRROR_GLASS.size.x, MIRROR_GLASS.size.y)
	S.P(mg, S.rgba(240, 236, 255, 0.16), [8, 0, 18, 0, 0, 30, 0, 14])
	S.P(mg, S.rgba(240, 236, 255, 0.09), [44, 0, 50, 0, 18, 76, 12, 76])
	S.R(mg, S.rgba(240, 236, 255, 0.05), 0, 0, MIRROR_GLASS.size.x, 2)
	mirror_glare = S.tex(mg)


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
				gl.set_pixel(x, y, Color(0.84, 0.8, 1.0, a * 84 / 255.0))
	glow = S.tex(gl)

	var vg: Image = S.new_img(W, H)
	var vw: Image = S.new_img(W, H)
	for y in H:
		for x in W:
			var dx := (x - W / 2.0) / (W / 2.0)
			var dy := (y - H / 2.0) / (H / 2.0)
			var f := minf(1.0, maxf(0.0, sqrt(dx * dx * 0.9 + dy * dy * 1.05) - 0.45) * 1.75)
			var lv: float = f * 6.0 + BAYER[(x & 3) + (y & 3) * 4] / 16.0
			var a := floorf(lv) / 6.0 * 235 / 255.0
			if a > 0.0:
				vg.set_pixel(x, y, Color(0, 0, 0, a))
				vw.set_pixel(x, y, Color(1, 1, 1, a))
	vignette = S.tex(vg)
	vignette_w = S.tex(vw)

	var sp: Image = S.new_img(W, 56)
	for xc in CENTERS:
		S.P(sp, C("#f3e9ff"), [xc - 34, 0, xc + 34, 0, xc + 22, 52, xc - 46, 52])
	spill = S.tex(sp)

	var nb: Image = S.new_img(13, 15)
	S.R(nb, C("#211f23"), 1, 0, 11, 12)
	S.R(nb, C("#211f23"), 0, 1, 13, 10)
	S.R(nb, C("#eae6ef"), 1, 1, 11, 10)
	S.R(nb, C("#211f23"), 5, 12, 3, 1)
	S.R(nb, C("#211f23"), 6, 13, 1, 2)
	S.R(nb, C("#eae6ef"), 6, 11, 1, 1)
	S.R(nb, C("#834da7"), 6, 2, 2, 5)
	S.R(nb, C("#834da7"), 6, 8, 2, 2)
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
				sl.set_pixel(x, y, Color(0.6, 0.44, 1.0, a))
	slit_glow = S.tex(sl)


func _shadow(rx: int, ry: int) -> Texture2D:
	var s: Image = S.new_img(rx * 2 + 1, ry * 2 + 1)
	S.E(s, S.rgba(6, 6, 6, 0.5), rx, ry, rx, ry)
	return S.tex(s)
