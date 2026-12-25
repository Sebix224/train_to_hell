extends Control
## Prompt 13: piąty przystanek (Stacja Kości) jako tło stołu demona, zamiast fioletowego pola.
## Przystanek jest większy: na peronie siedzi demon (wygląd z Promptu 9), przed nim stół i puste krzesło,
## które czeka na gracza. Po lewej w tle fioletowo-czarny portal jak pęknięcie czasoprzestrzeni;
## krajobraz za portalem zmienia się przy każdej wizycie, losowo według frakcji. Za przystankiem jest
## inny krajobraz (kości i rozbite słońce). Rysowane w 480×270 i skalowane bez wygładzania.

const ArtScript = preload("res://scenes/train/world_art.gd")

const W := 480
const H := 270
const HORIZON := 132   # tylna krawędź peronu
const FRONT := 232     # przednia krawędź peronu
const DEMON_X := 192   # lewy górny róg popiersia demona (96×96)
const DEMON_Y := 62
const PORTAL_X := 18
const PORTAL_Y := 22
const PORTAL_W := 100
const PORTAL_H := 128
const SUN := Vector2(176, 42)

const BONE := Color("#cfc8da")
const BONE_D := Color("#9e98a4")
const FLOOR := Color("#2d1c38")
const INK := Color("#0b0810")

var portal := "ziemia"
var mood := "calm"
var outfit := "suit"
var _art
var _bg: Texture2D
var _back: Texture2D
var _front: Texture2D
var _portals := {}
var _hands := {}
var _sun: Dictionary = {}
var _t := 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	_art = ArtScript.new()
	_sign = _stop_sign()
	_bg = Sprites.tex(_build_bg())
	_back = Sprites.tex(_build_back())
	_front = Sprites.tex(_build_front())
	_sun = _art.sun_parts("#d8c4ff", true)


## Prompt 32: demon siedzi na dwóch przystankach (Stacja Kości i Zapomniane Akty); tablica pokazuje bieżący.
var _sign := "STACJA KOŚCI"


func _stop_sign() -> String:
	var r = Game.run
	if r == null:
		return "STACJA KOŚCI"
	var st: Dictionary = Data.station_at(int(r.station))
	return String(st.get("name", "Stacja Kości")).to_upper() if String(st.get("kind", "")) == "demon" else "STACJA KOŚCI"


func set_state(p: String, m: String, o: String) -> void:
	var sign := _stop_sign()
	if sign != _sign:
		_sign = sign
		_bg = Sprites.tex(_build_bg())
	var changed := p != portal or m != mood or o != outfit
	portal = p if p != "" else "ziemia"
	mood = m
	outfit = o
	if changed:
		queue_redraw()


## Po wspomnieniu demon wstaje i znika (zaślepka do animacji): 0 siedzi, 1 nie ma go przy stole.
var gone := 0.0


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	queue_redraw()


## Skala „cover”: obraz wypełnia cały ekran, nadmiar przycina się równo z obu stron.
func _view() -> Array:
	var s := maxf(size.x / W, size.y / H)
	var off := (size - Vector2(W, H) * s) * 0.5
	return [off, s]


func _draw() -> void:
	if _bg == null:
		return
	var v := _view()
	draw_set_transform(v[0], 0.0, Vector2(v[1], v[1]))
	draw_texture(_bg, Vector2.ZERO)
	# rozbite słońce Stacji Kości z odłamkami, które powoli krążą
	if not _sun.is_empty():
		draw_texture(_sun.core, SUN + _sun.off)
		var spots: Array = _sun.spots
		for i in _sun.shards.size():
			var sh: Texture2D = _sun.shards[i]
			var wob := Vector2(sin(_t * 0.6 + i * 1.7), cos(_t * 0.5 + i)) * 1.0
			draw_texture(sh, (SUN + spots[i % spots.size()] + wob).floor())
	# portal: lekkie pulsowanie poświaty
	var pulse := 0.5 + 0.5 * sin(_t * 1.6)
	var glow := Color(0.42, 0.27, 0.69, 0.10 + 0.10 * pulse)
	draw_rect(Rect2(PORTAL_X + 6, PORTAL_Y + 4, PORTAL_W - 12, PORTAL_H - 4), glow)
	draw_texture(_portal_tex(portal), Vector2(PORTAL_X, PORTAL_Y))
	# drobiny wciągane w szczelinę
	var pc := Vector2(PORTAL_X + PORTAL_W * 0.5, PORTAL_Y + PORTAL_H * 0.5)
	for i in 10:
		var a := _t * (0.5 + 0.07 * i) + i * 0.63
		var rr := 44.0 - fmod(_t * 7.0 + i * 9.0, 40.0)
		var p := pc + Vector2(cos(a) * rr * 0.55, sin(a) * rr)
		draw_rect(Rect2(p.floor(), Vector2.ONE), Color(0.82, 0.68, 1.0, clampf(rr / 40.0, 0.0, 1.0) * 0.8))
	# iskry Stacji Kości unoszą się nad peronem
	for i in 26:
		var x := fmod(i * 53.0 + sin(_t * 0.7 + i) * 6.0, float(W))
		var y := float(FRONT) - fmod(_t * (6.0 + (i % 5)) + i * 37.0, float(FRONT - 10))
		draw_rect(Rect2(Vector2(x, y).floor(), Vector2(1, 1 + (i % 2))), Color("#c293ff") if i % 3 else Color("#d1adff"))
	# demon siedzi przy stole: oparcie jego krzesła, popiersie, dłonie na blacie, potem stół i krzesło gracza
	draw_texture(_back, Vector2.ZERO)
	var seen := Color(1, 1, 1, clampf(1.0 - (gone - 0.45) / 0.55, 0.0, 1.0))
	if seen.a > 0.0:
		draw_texture(Sprites.demon(96, mood, outfit), Vector2(DEMON_X, DEMON_Y - roundf(minf(gone / 0.45, 1.0) * 18.0)), seen)
	draw_texture(_front, Vector2.ZERO)
	if gone <= 0.0:
		draw_texture(_hands_tex(outfit), Vector2.ZERO)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---------------------------------------------------------------- tło: niebo, krajobraz, dach, peron

func _build_bg() -> Image:
	var S = Sprites
	var img: Image = S.new_img(W, H)
	var def: Dictionary = ArtScript.WORLD_DEF.kosci
	var top := Color(def.day[0])
	var bottom := Color(def.day[1])
	for y in HORIZON + 4:
		var t := roundf(float(y) / float(HORIZON) * 9.0) / 9.0
		S.R(img, top.lerp(bottom, clampf(t, 0.0, 1.0)), 0, y, W, 1)
	# krajobraz za przystankiem: łuki z kości, stosy kości do gry, ogrodzenie z piszczeli
	var sh: int = ArtScript.SH
	var l := {"far": S.new_img(W, sh), "mid": S.new_img(W, sh), "near": S.new_img(W, sh), "lights": S.new_img(W, sh)}
	var r := RandomNumberGenerator.new()
	r.seed = 5555
	_art._paint_kosci(l, r)
	var y0 := HORIZON + 6 - sh
	for k in ["far", "mid", "lights", "near"]:
		img.blend_rect(l[k], Rect2i(0, 0, W, sh), Vector2i(0, y0))
	# mgła: krajobraz cofa się w głąb, demon i stół zostają na pierwszym planie
	S.R(img, Color(bottom.r, bottom.g, bottom.b, 0.5), 0, maxi(0, y0), W, HORIZON - maxi(0, y0))
	# peron: duży, przez całą szerokość, w perspektywie
	S.R(img, FLOOR, 0, HORIZON, W, FRONT - HORIZON)
	for y in range(HORIZON, FRONT):
		var t := float(y - HORIZON) / float(FRONT - HORIZON)
		if int(t * 6.0) % 2 == 1:
			S.R(img, S.shade(FLOOR, 0.04), 0, y, W, 1)
	S.R(img, BONE, 0, HORIZON, W, 1)
	S.R(img, S.shade(FLOOR, -0.35), 0, HORIZON + 1, W, 2)
	# płyty: linie zbiegające się w głębi i poprzeczne fugi coraz rzadsze ku przodowi
	var seam := S.shade(FLOOR, 0.12)
	for i in range(-14, 15):
		var xb := 240.0 + i * 22.0
		var xf := 240.0 + i * 46.0
		for y in range(HORIZON + 3, FRONT):
			var t := float(y - HORIZON) / float(FRONT - HORIZON)
			S.R(img, seam, roundi(lerpf(xb, xf, t)), y, 1, 1)
	var yy := float(HORIZON + 6)
	var step := 4.0
	while yy < FRONT:
		S.R(img, seam, 0, int(yy), W, 1)
		step *= 1.32
		yy += step
	# przednia krawędź z kości i ciemne czoło peronu (pod spodem tory)
	S.R(img, BONE, 0, FRONT, W, 3)
	S.R(img, BONE_D, 0, FRONT + 3, W, 1)
	S.R(img, Color("#160e1d"), 0, FRONT + 4, W, H - FRONT - 4)
	for x in range(6, W, 12):
		S.R(img, Color("#693c87"), x, FRONT + 1, 2, 1)
	for x in range(0, W, 24):
		S.R(img, Color("#21152a"), x, FRONT + 8, 12, 4)
	# Zapomniane Akty: stosy teczek z aktami na peronie zamiast kostek
	var akty := _sign.find("AKTY") >= 0
	for spec in ([] if not akty else [[118, 152, 16], [344, 148, 18], [424, 174, 24]]):
		var ax: int = spec[0]
		var ay: int = spec[1]
		var aw: int = spec[2]
		S.R(img, Color(0, 0, 0, 0.35), ax - 1, ay + 11, aw + 4, 3)
		for k in 4:
			var col := Color("#d3ced9") if k % 2 == 0 else Color("#a9a2b3")
			S.R(img, col, ax + (k % 2), ay + k * 3, aw - 1, 3)
			S.R(img, Color("#4d3b5c"), ax + (k % 2), ay + k * 3 + 2, aw - 1, 1)
	# kostki z kości stoją na peronie jak na zwykłej Stacji Kości
	for spec in ([] if akty else [[124, 150, 12], [348, 146, 14], [430, 176, 18]]):
		var bx: int = spec[0]
		var by: int = spec[1]
		var bs: int = spec[2]
		S.R(img, Color(0, 0, 0, 0.35), bx - 1, by + bs - 1, bs + 4, 3)
		S.R(img, BONE, bx, by, bs, bs)
		S.R(img, BONE_D, bx + bs - 2, by, 2, bs)
		S.R(img, BONE_D, bx, by + bs - 2, bs, 2)
		S.R(img, Color("#693c87"), bx + 2, by + 2, 2, 2)
		S.R(img, Color("#693c87"), bx + bs - 5, by + bs - 5, 2, 2)
		if bs >= 14:
			S.R(img, Color("#693c87"), bx + bs / 2 - 1, by + bs / 2 - 1, 2, 2)
	# dach i kolumny z kości
	var roof := Color(def.get("roofC", "#9e98a4"))
	S.R(img, roof, 0, 0, W, 9)
	S.R(img, S.shade(roof, -0.3), 0, 9, W, 2)
	for x in range(0, W, 16):
		S.R(img, S.shade(roof, 0.14), x, 0, 8, 2)
	for cx in [140, 340]:
		S.R(img, Color("#c9c4cf"), cx, 11, 7, HORIZON - 11)
		S.R(img, S.shade(Color("#c9c4cf"), -0.3), cx + 5, 11, 2, HORIZON - 11)
		S.R(img, Color("#c9c4cf"), cx - 3, 11, 13, 3)
		S.R(img, Color("#c9c4cf"), cx - 2, HORIZON - 3, 11, 4)
		S.E(img, Color("#c9c4cf"), cx + 3, 16, 5, 3)
	# tablica z nazwą przystanku nad stołem
	var name := _sign
	var tw: int = _art.text_w(name)
	var sx: int = 240 - (tw >> 1) - 4
	var sw: int = tw + 8
	S.R(img, Color("#c9c4cf"), sx + 5, 11, 1, 6)
	S.R(img, Color("#c9c4cf"), sx + sw - 6, 11, 1, 6)
	S.R(img, S.shade(BONE, -0.35), sx, 17, sw, 12)
	S.R(img, Color("#d3ced9"), sx + 1, 18, sw - 2, 10)
	_art.text(img, name, sx + 4, 21, Color("#2d1c38"))
	# cień portalu na peronie
	S.E(img, Color(0, 0, 0, 0.4), PORTAL_X + PORTAL_W / 2, HORIZON + 8, 30, 4)
	# odpowiedź autorki: świat w swoich, abstrakcyjnych kolorach (jak za oknem pociągu)
	ArtScript.remap_image(img, "kosci")
	return img


# ---------------------------------------------------------------- krzesło demona (za nim)

func _build_back() -> Image:
	var S = Sprites
	var img: Image = S.new_img(W, H)
	var wood := Color("#221a2a")
	var wood_l := Color("#3a2f45")
	var velvet := Color("#3a2357")
	var cx := DEMON_X + 48
	# wysokie oparcie z kościanymi gałkami
	S.R(img, wood, cx - 40, 56, 80, 96)
	S.R(img, wood_l, cx - 40, 56, 80, 2)
	S.R(img, wood_l, cx - 40, 56, 2, 96)
	S.R(img, velvet, cx - 32, 64, 64, 84)
	S.R(img, S.shade(velvet, 0.12), cx - 32, 64, 64, 2)
	for k in [-1, 1]:
		S.E(img, BONE, cx + k * 38, 54, 5, 5)
		S.R(img, BONE_D, cx + k * 38 - 1, 56, 3, 3)
	for yy in range(72, 148, 12):
		S.R(img, S.shade(velvet, -0.18), cx - 28, yy, 56, 1)
	# cień pod stołem i krzesłem demona
	S.E(img, Color(0, 0, 0, 0.45), cx, 196, 78, 8)
	return img


# ---------------------------------------------------------------- stół i puste krzesło gracza (przed demonem)

func _build_front() -> Image:
	var S = Sprites
	var img: Image = S.new_img(W, H)
	var cx := DEMON_X + 48
	# stół: blat w perspektywie, kościana krawędź, fioletowy obrus, nogi
	var top := Color("#2a1f33")
	S.P(img, top, [cx - 64, 146, cx + 64, 146, cx + 74, 156, cx - 74, 156])
	S.R(img, S.shade(top, 0.15), cx - 62, 146, 124, 1)
	S.R(img, BONE, cx - 74, 156, 148, 2)
	S.R(img, Color("#1a1222"), cx - 74, 158, 148, 24)
	S.R(img, Color("#3a2357"), cx - 30, 156, 60, 34)
	S.R(img, S.shade(Color("#3a2357"), 0.15), cx - 30, 156, 60, 2)
	for x in range(cx - 28, cx + 30, 6):
		S.R(img, BONE_D, x, 190, 2, 2)
	for k in [-1, 1]:
		S.R(img, Color("#120c18"), cx + k * 66 - 3, 182, 6, 20)
		S.R(img, BONE_D, cx + k * 66 - 4, 200, 8, 2)
	# dwie fioletowe kości demona na blacie
	for spec in [[cx - 14, 147, 3], [cx + 6, 148, 5]]:
		_small_die(img, spec[0], spec[1], spec[2])
	# puste krzesło gracza: widziane od tyłu, odsunięte od stołu, czeka
	var ch := Color("#2c2431")
	var ch_l := Color("#4a3e55")
	var ch_d := Color("#17121c")
	var by := 170
	S.E(img, Color(0, 0, 0, 0.45), cx, 230, 30, 4)
	# tylne nogi (dalej) i siedzisko
	S.R(img, ch_d, cx - 18, 206, 4, 20)
	S.R(img, ch_d, cx + 14, 206, 4, 20)
	S.R(img, ch, cx - 24, 200, 48, 7)
	S.R(img, ch_l, cx - 24, 200, 48, 1)
	S.R(img, ch_d, cx - 24, 206, 48, 1)
	# oparcie: rama i szczeble
	S.R(img, ch, cx - 22, by, 5, 31)
	S.R(img, ch, cx + 17, by, 5, 31)
	S.R(img, ch_l, cx - 22, by, 1, 31)
	S.R(img, ch_l, cx + 17, by, 1, 31)
	S.R(img, ch, cx - 22, by, 44, 6)
	S.R(img, ch_l, cx - 22, by, 44, 1)
	S.R(img, ch_d, cx - 17, by + 6, 34, 1)
	for k in [-9, -1, 7]:
		S.R(img, ch, cx + k, by + 7, 3, 23)
		S.R(img, ch_d, cx + k + 2, by + 7, 1, 23)
	S.R(img, ch, cx - 22, by + 18, 44, 3)
	# przednie nogi (bliżej)
	S.R(img, ch, cx - 23, 207, 5, 24)
	S.R(img, ch, cx + 18, 207, 5, 24)
	S.R(img, ch_l, cx - 23, 207, 1, 24)
	S.R(img, ch_l, cx + 18, 207, 1, 24)
	return img


func _small_die(img: Image, x: int, y: int, n: int) -> void:
	var S = Sprites
	S.R(img, Color("#3d2466"), x, y + 1, 8, 7)
	S.R(img, Color("#6b46b0"), x, y, 8, 7)
	S.R(img, Color("#8d6ad0"), x, y, 8, 1)
	var pip := Color("#efe9f7")
	var pts := {3: [[1, 1], [3, 3], [5, 5]], 5: [[1, 1], [5, 1], [3, 3], [1, 5], [5, 5]]}
	for p in pts.get(n, [[3, 3]]):
		S.R(img, pip, x + p[0], y + p[1] - 1, 2, 1)


## Dłonie demona na blacie; w garniturze widać mankiety, w golfie i koszuli hawajskiej gołe przedramiona.
func _hands_tex(o: String) -> Texture2D:
	if _hands.has(o):
		return _hands[o]
	var S = Sprites
	var img: Image = S.new_img(W, H)
	var dm: Dictionary = S.DM
	var cx := DEMON_X + 48
	for k in [-1, 1]:
		var hx: int = cx + k * 26
		var sleeve: Color = dm.coat if o == "suit" else dm.shadow
		S.R(img, dm.rim, hx - 6, 141, 12, 6)
		S.R(img, sleeve, hx - 5, 141, 10, 5)
		if o == "suit":
			S.R(img, dm.shirt, hx - 5 + (6 if k < 0 else 0), 145, 4, 1)
		S.E(img, dm.rim, hx - k * 4, 149, 7, 3)
		S.E(img, dm.shadow, hx - k * 4, 149, 6, 2)
		for f in 3:
			S.R(img, dm.face, hx - k * 4 - 4 + f * 3, 151, 2, 1)
	var t := S.tex(img)
	_hands[o] = t
	return t


# ---------------------------------------------------------------- portal

## Pęknięcie w powietrzu: czarne brzegi z fioletową poświatą, w środku krajobraz frakcji.
func _portal_tex(fid: String) -> Texture2D:
	if _portals.has(fid):
		return _portals[fid]
	var S = Sprites
	var img: Image = S.new_img(PORTAL_W, PORTAL_H)
	var r := RandomNumberGenerator.new()
	r.seed = 9091
	var cx := PORTAL_W * 0.5
	var left := []
	var right := []
	var n := 16
	for i in n + 1:
		var t := float(i) / float(n)
		var y := 4.0 + t * (PORTAL_H - 8)
		var half := sin(t * PI) * 30.0 + 1.0
		var jag := r.randf_range(-6.0, 6.0) if i > 0 and i < n else 0.0
		var bend := sin(t * PI * 2.0) * 5.0
		left.append(Vector2(cx + bend - half + jag, y))
		right.append(Vector2(cx + bend + half + r.randf_range(-6.0, 6.0) * (1.0 if i > 0 and i < n else 0.0), y))
	var outer := _rift(left, right, cx, 5.0)
	var rim := _rift(left, right, cx, 2.0)
	var edge := _rift(left, right, cx, 0.0)
	var inner := _rift(left, right, cx, -3.0)
	S.P(img, Color(0.42, 0.27, 0.69, 0.35), outer)
	S.P(img, Color("#9774c4"), rim)
	S.P(img, INK, edge)
	# krajobraz przycięty do wnętrza szczeliny
	var land := _landscape(fid)
	var mask: Image = S.new_img(PORTAL_W, PORTAL_H)
	S.P(mask, Color.WHITE, inner)
	for y in PORTAL_H:
		for x in PORTAL_W:
			if mask.get_pixel(x, y).a > 0.5:
				img.set_pixel(x, y, land.get_pixel(x, y))
	# rysy biegnące od szczytu i dołu szczeliny
	for spec in [[cx, 4.0, -1.0], [cx + 2.0, PORTAL_H - 4.0, 1.0]]:
		var px: float = spec[0]
		var py: float = spec[1]
		for i in 9:
			px += r.randf_range(-2.0, 2.0)
			py += spec[2] * 1.0
			if py >= 0 and py < PORTAL_H:
				S.R(img, INK, int(px), int(py), 1, 1)
	var tex := S.tex(img)
	_portals[fid] = tex
	return tex


func _rift(left: Array, right: Array, cx: float, grow: float) -> Array:
	var pts := []
	for p in left:
		pts.append(p.x - grow)
		pts.append(p.y - (grow if p == left[0] else 0.0))
	for i in range(right.size() - 1, -1, -1):
		var p: Vector2 = right[i]
		pts.append(p.x + grow)
		pts.append(p.y + (grow if i == right.size() - 1 else 0.0))
	return pts


## Krajobraz za portalem według frakcji (góry, lód, morze, chmury, burza, ogień, jaskinia z lawą).
func _landscape(fid: String) -> Image:
	var S = Sprites
	var w := PORTAL_W
	var h := PORTAL_H
	var img: Image = S.new_img(w, h)
	var r := RandomNumberGenerator.new()
	r.seed = fid.hash()
	var skies := {
		"ziemia": ["#4a4258", "#a59cb4"], "lod": ["#9aa3ba", "#eef0f7"], "woda": ["#232c48", "#7484ac"],
		"powietrze": ["#8a90a6", "#e3e5ee"], "blyskawica": ["#151122", "#3d3460"], "ogien": ["#1e0b24", "#6a2a70"],
		"lawa": ["#3a2234", "#5a3252"],
	}
	var sk: Array = skies.get(fid, skies.ziemia)
	for y in h:
		var t := roundf(float(y) / h * 8.0) / 8.0
		S.R(img, Color(sk[0]).lerp(Color(sk[1]), t), 0, y, w, 1)
	var g := int(h * 0.68)
	match fid:
		"ziemia":
			# góry ze śnieżnymi szczytami i dolina
			for spec in [[18, 34, "#6e6672"], [56, 22, "#7b7380"], [86, 40, "#5f5866"]]:
				var px: int = spec[0]
				var py: int = spec[1]
				S.P(img, Color(spec[2]), [px - 34, g + 4, px, py, px + 34, g + 4])
				S.P(img, Color("#e6e1ee"), [px - 7, py + 10, px, py, px + 7, py + 10, px + 2, py + 8, px - 2, py + 11])
			S.R(img, Color("#3a3442"), 0, g, w, h - g)
			S.P(img, Color("#4b4552"), [0, g, w * 0.4, g, w * 0.55, h, 0, h])
		"lod":
			# lodowiec, kry i ostre sople
			S.R(img, Color("#c9d1e2"), 0, g, w, h - g)
			for i in 7:
				var px := 8 + i * 14 + r.randi_range(-3, 3)
				var ht := r.randi_range(18, 46)
				S.P(img, Color("#d6deec"), [px - 7, g + 2, px, g - ht, px + 7, g + 2])
				S.P(img, Color("#a7b2c8"), [px, g - ht, px + 7, g + 2, px + 2, g + 2])
			for i in 5:
				S.R(img, Color("#eef2fa"), r.randi_range(4, w - 20), r.randi_range(g + 6, h - 6), r.randi_range(8, 16), 2)
		"woda":
			# morze po horyzont i księżyc
			S.E(img, Color("#e3e7f4"), 66, 30, 7, 7)
			S.R(img, Color("#2d3f6e"), 0, g - 10, w, h - g + 10)
			for yy in range(g - 8, h, 5):
				for xx in range((yy * 7) % 11, w, 11):
					S.R(img, Color("#8aa0d0") if (yy / 5) % 2 == 0 else Color("#3a5596"), xx, yy, 5, 1)
			S.R(img, Color("#c8d0e6"), 58, g - 9, 16, 1)
		"powietrze":
			# chmury i skały wiszące w powietrzu
			for i in 6:
				var px := r.randi_range(6, w - 6)
				var py := r.randi_range(16, h - 24)
				S.E(img, Color("#f4f5fa"), px, py, r.randi_range(9, 16), r.randi_range(3, 5))
			for spec in [[30, 70], [70, 44], [54, 100]]:
				S.P(img, Color("#6e6879"), [spec[0] - 10, spec[1], spec[0] + 10, spec[1], spec[0] + 3, spec[1] + 11, spec[0] - 2, spec[1] + 13])
				S.R(img, Color("#9a94a6"), spec[0] - 10, spec[1], 20, 2)
		"blyskawica":
			# burzowe chmury i piorun
			for i in 8:
				S.E(img, Color("#2a2442"), r.randi_range(0, w), r.randi_range(4, 30), r.randi_range(12, 20), r.randi_range(5, 8))
			var bx := 52
			var by := 26
			for i in 9:
				var nx := bx + r.randi_range(-6, 6)
				var ny := by + 9
				for k in 9:
					var t := float(k) / 8.0
					S.R(img, Color("#efe6ff"), roundi(lerpf(bx, nx, t)), roundi(lerpf(by, ny, t)), 2, 1)
				S.R(img, Color(0.72, 0.62, 0.97, 0.45), mini(bx, nx) - 2, by, absi(nx - bx) + 6, 9)
				bx = nx
				by = ny
			S.R(img, Color("#1d1830"), 0, g + 6, w, h - g - 6)
		"ogien":
			# spalona równina i fioletowe płomienie
			S.R(img, Color("#120812"), 0, g, w, h - g)
			for i in 9:
				var px: int = 4 + i * 11 + r.randi_range(-2, 2)
				var ht := r.randi_range(10, 30)
				S.P(img, Color("#8d44b8"), [px - 6, g + 2, px - 1, g - ht, px + 2, g - ht * 0.6, px + 6, g + 2])
				S.P(img, Color("#d1adff"), [px - 2, g + 2, px, g - ht * 0.5, px + 2, g + 2])
		"lawa":
			# jaskinia: sople skalne na tle poświaty, ściany i rzeka fioletowej lawy
			for y in range(g - 30, g + 4):
				S.R(img, Color(0.69, 0.42, 0.88, 0.04 * float(y - g + 30) / 3.0), 0, y, w, 1)
			# sklepienie i sople tam, gdzie szczelina jest najszersza
			S.R(img, Color("#0c070c"), 0, 0, w, 34)
			for i in 9:
				var px: int = 22 + i * 7 + r.randi_range(-1, 1)
				S.P(img, Color("#0c070c"), [px - 3, 33, px + 3, 33, px, 33 + r.randi_range(8, 26)])
			S.P(img, Color("#0c070c"), [0, 0, 30, 30, 24, 60, 32, 86, 22, h, 0, h])
			S.P(img, Color("#0c070c"), [w, 0, w - 28, 30, w - 22, 58, w - 30, 84, w - 20, h, w, h])
			S.R(img, Color("#160c14"), 0, g, w, h - g)
			S.P(img, Color("#8d44b8"), [6, h, 30, g + 2, 70, g + 2, 94, h])
			S.P(img, Color("#b06ae0"), [16, h, 36, g + 6, 64, g + 6, 84, h])
			for k in 6:
				S.R(img, Color("#e3c6ff"), 30 + r.randi_range(-4, 30), g + 10 + k * 7, r.randi_range(6, 12), 1)
		_:
			S.R(img, Color("#3a3442"), 0, g, w, h - g)
	return img
