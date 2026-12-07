extends RefCounted
## Życie w wagonie (rozbudowa, EXPANSION.md §8–9): okna z zagrożeniem za szybą, ptaki i liście,
## dzieci biegające przejściem, ikony biletów i gapowiczów. Rysuje się w warstwach train_view.

const Art = preload("res://scenes/train/world_art.gd")

const SY := 34
const SH := 114
const WIN_W := 84
const X0 := 48.0
const X1 := 424.0
const AIR_Y1 := 222.0
const HANDLE_H := 20            # strefa klikania przy parapecie okna
const KID_FEET := [236, 241, 246]
const THREAT_NAMES := ["mosiadz", "czern1", "szklo", "czern2", "kosci"]

var S: Node
var time := 0.0
var reduced := false
var phase := "travel"
var world := "mosiadz"
var x: Dictionary = {}
var open_amt := [0.0, 0.0, 0.0, 0.0]
var open_now := [false, false, false, false]
var last_click := 1
var threat := 0.0
var threat_world := ""
var threat_win := 1
var attack := 0.0
var attack_prev := 0.0
var attack_open := false
var attack_win := 1
var shake_req := 0.0
var flash_req := false
var crack_t := 0.0

var wind_x := PackedFloat32Array()
var wind_y := PackedFloat32Array()
var wind_l := PackedFloat32Array()
var wind_head := 0
const WN := 60

var kid_sat := {}               # id -> czas od posadzenia
var icons := {}
var _threat_tex := {}
var _bird_tex := {}
var _leaf_tex := {}


func _init() -> void:
	S = Engine.get_main_loop().root.get_node("Sprites")
	wind_x.resize(WN)
	wind_y.resize(WN)
	wind_l.resize(WN)
	_build_icons()


# ---------- stan z widoku ----------


func update(dt: float, view: Dictionary, cur_world: String) -> void:
	time += dt
	reduced = bool(view.get("reduced", false))
	phase = String(view.get("phase", "travel"))
	world = cur_world
	var vx = view.get("x")
	x = vx if typeof(vx) == TYPE_DICTIONARY else {}
	var w: Dictionary = _win_dict()
	open_now = _open_list(w)
	for i in 4:
		var target := 1.0 if open_now[i] else 0.0
		open_amt[i] = move_toward(open_amt[i], target, dt * (6.0 if reduced else 2.4))
	threat = clampf(float(w.get("threat", 0.0)), 0.0, 1.0)
	var tw := String(w.get("threatWorld", ""))
	threat_world = tw if tw in THREAT_NAMES else cur_world
	threat_win = _threat_window(w)
	attack = clampf(float(w.get("attack", 0.0)), 0.0, 1.0)
	if attack > 0.01 and attack_prev <= 0.01:
		attack_win = threat_win
		attack_open = open_now[attack_win] or open_amt[attack_win] > 0.3
		shake_req = 4.0 if attack_open else 2.0
		flash_req = attack_open
		crack_t = 0.0 if attack_open else 2.2
	attack_prev = attack
	if crack_t > 0.0:
		crack_t -= dt
	_step_wind(dt)
	var present := {}
	for k in kids():
		var id := int(k.get("id", 0))
		present[id] = true
		if bool(k.get("sat", false)):
			kid_sat[id] = float(kid_sat.get(id, 0.0)) + dt
	for id in kid_sat.keys():
		if not present.has(id):
			kid_sat.erase(id)


func _win_dict() -> Dictionary:
	var w = x.get("window")
	return w if typeof(w) == TYPE_DICTIONARY else {}


## open może być bool (jedno okno, numer w idx albo ostatnio kliknięte), numerem okna albo tablicą 4 wartości.
func _open_list(w: Dictionary) -> Array:
	var out := [false, false, false, false]
	var o = w.get("open", false)
	match typeof(o):
		TYPE_ARRAY:
			for i in mini(4, o.size()):
				out[i] = bool(o[i])
		TYPE_INT, TYPE_FLOAT:
			var k := int(o)
			if k >= 0 and k < 4:
				out[k] = true
		TYPE_BOOL:
			if o:
				var k2 := int(w.get("idx", w.get("index", w.get("which", last_click))))
				out[clampi(k2, 0, 3)] = true
	return out


func _threat_window(w: Dictionary) -> int:
	for key in ["threatWin", "threatIdx", "win"]:
		if w.has(key) and int(w[key]) >= 0 and int(w[key]) < 4:
			return int(w[key])
	for i in 4:
		if open_now[i]:
			return i
	return last_click


func any_open() -> bool:
	for i in 4:
		if open_amt[i] > 0.05:
			return true
	return false


func kids() -> Array:
	var k = x.get("kids", [])
	return k if typeof(k) == TYPE_ARRAY else []


func flyers() -> Array:
	var f = x.get("flyers", [])
	return f if typeof(f) == TYPE_ARRAY else []


# ---------- geometria ----------


func win_x0(i: int) -> int:
	return Art.CENTERS[i] - WIN_W / 2


func sash_y(i: int) -> float:
	return SY + 4.0 + open_amt[i] * 52.0


func flyer_pos(f: Dictionary) -> Vector2:
	return Vector2(X0 + (X1 - X0) * float(f.get("u", 0.5)), SY + (AIR_Y1 - SY) * float(f.get("w", 0.5)))


func kid_feet(k: Dictionary) -> float:
	var id := int(k.get("id", 0))
	var y: float = KID_FEET[absi(id * 7) % 3]
	var t := float(kid_sat.get(id, 0.0))
	return y - minf(t, 0.7) * 22.0


func kid_x(k: Dictionary) -> float:
	return X0 + (X1 - X0) * float(k.get("u", 0.5))


func kid_visible(k: Dictionary) -> bool:
	return float(kid_sat.get(int(k.get("id", 0)), 0.0)) < 0.7


# ---------- trafienia ----------


func pick_kid(p: Vector2) -> int:
	var best := -1
	var bd := 1e9
	for k in kids():
		if bool(k.get("sat", false)) or not kid_visible(k):
			continue
		var cx := kid_x(k)
		var cy := kid_feet(k) - 8.0
		var dx := absf(p.x - cx)
		var dy := absf(p.y - cy)
		if dx <= 8.0 and dy <= 10.0 and dx + dy < bd:
			bd = dx + dy
			best = int(k.get("id", 0))
	return best


func pick_flyer(p: Vector2) -> int:
	var best := -1
	var bd := 1e9
	for f in flyers():
		var q := flyer_pos(f)
		var d := p.distance_to(q)
		if d <= 10.0 and d < bd:
			bd = d
			best = int(f.get("id", 0))
	return best


## Okno otwiera się kliknięciem okna: cała szyba (i parapet z uchwytem), tylko w drodze.
func pick_window(p: Vector2) -> int:
	if phase != "travel":
		return -1
	for i in 4:
		var x0 := win_x0(i)
		if p.x >= x0 + 5 and p.x <= x0 + WIN_W - 5 and p.y >= SY + 3 and p.y <= SY + SH + 5:
			return i
	return -1


func window_rect(i: int) -> Rect2:
	return Rect2(win_x0(i), SY, WIN_W, SH)


# ---------- wiatr ----------


func _step_wind(dt: float) -> void:
	for i in WN:
		if wind_l[i] > 0.0:
			wind_l[i] -= dt
			wind_x[i] -= (90.0 + float(i % 5) * 14.0) * dt
			wind_y[i] += sin(time * 6.0 + i) * 6.0 * dt
	if reduced or phase != "travel":
		return
	for w in 4:
		if open_amt[w] < 0.3:
			continue
		var n := int(dt * 22.0 * open_amt[w] + (1.0 if fmod(time * 7.0 + w, 1.0) < dt * 7.0 else 0.0))
		for k in n:
			var j := wind_head
			wind_head = (wind_head + 1) % WN
			var x0 := win_x0(w)
			wind_x[j] = x0 + WIN_W - 10 - randf() * 30.0
			wind_y[j] = SY + 6.0 + randf() * (sash_y(w) - SY - 6.0)
			wind_l[j] = 0.35 + randf() * 0.4


# ---------- rysowanie: za szybą ----------


func draw_out2(ci: CanvasItem) -> void:
	if phase == "tunnel":
		return
	var t := threat
	var splat := attack > 0.01 and not attack_open
	if t < 0.02 and not splat:
		return
	var i := threat_win if not splat else attack_win
	var xc: float = Art.CENTERS[i]
	var x0 := win_x0(i)
	var k := 1.0 if splat else t
	# przyciemnienie świata za tym oknem, żeby nadchodzące było czytelne
	ci.draw_rect(Rect2(x0, SY, WIN_W, SH), Color(0.02, 0.02, 0.03, 0.18 + 0.4 * k))
	var frame := 0 if reduced else int(time * (3.0 + 6.0 * k)) % 2
	var tex: Texture2D = _threat(threat_world, frame)
	var sc := lerpf(0.35, 2.3, k * k) if not splat else 2.4
	var size := Vector2(tex.get_width(), tex.get_height()) * sc
	var c := Vector2(lerpf(xc + 26.0, xc, k), lerpf(SY + 34.0, SY + 62.0, k))
	if not reduced:
		c += Vector2(sin(time * 2.3) * 3.0 * (1.0 - k), sin(time * 3.1) * 2.0 * (1.0 - k))
	var a := clampf(0.35 + k * 0.8, 0.0, 1.0)
	ci.draw_texture_rect(tex, Rect2((c - size / 2.0).round(), size.round()), false, Color(1, 1, 1, a))


# ---------- rysowanie: wnętrze (okna) ----------


func draw_in(ci: CanvasItem) -> void:
	var gold := Color("#9774c4")
	var gold_d := Color("#69567a")
	for i in 4:
		var x0 := win_x0(i)
		var amt: float = open_amt[i]
		# uchwyt przy parapecie: wskazówka, gdzie kliknąć
		var ry := SY + SH - 6
		ci.draw_rect(Rect2(x0 + 30, ry, 24, 2), gold)
		ci.draw_rect(Rect2(x0 + 30, ry + 2, 24, 1), gold_d)
		ci.draw_rect(Rect2(x0 + 29, ry - 1, 2, 4), gold_d)
		ci.draw_rect(Rect2(x0 + 53, ry - 1, 2, 4), gold_d)
		if amt > 0.01:
			var sy := sash_y(i)
			# otwarta szpara nad opuszczoną szybą: chłodne powietrze i smugi wiatru
			var gap_h := sy - (SY + 4.0)
			if gap_h > 2.0:
				# bez szyby świat jest jaśniejszy i ostrzejszy; u góry ciemny rowek po odsuniętym skrzydle
				ci.draw_rect(Rect2(x0 + 9, SY + 4, WIN_W - 18, gap_h), Color(0.86, 0.8, 1.0, 0.13 * amt))
				ci.draw_rect(Rect2(x0 + 9, SY + 4, WIN_W - 18, 2), Color(0.05, 0.04, 0.07, 0.7 * amt))
				ci.draw_rect(Rect2(x0 + 9, sy - 3, WIN_W - 18, 1), Color(0.95, 0.93, 1.0, 0.35 * amt))
				if not reduced:
					for s in 4:
						var k := fmod(time * 1.6 + s * 0.29 + i * 0.21, 1.0)
						var ly := SY + 9.0 + (gap_h - 10.0) * (0.12 + 0.25 * s)
						var lx := x0 + WIN_W - 12 - k * (WIN_W - 28)
						var a := 0.6 * amt * (1.0 - k)
						ci.draw_rect(Rect2(roundf(lx), roundf(ly), 10, 1), Color(0.95, 0.94, 1.0, a))
						ci.draw_rect(Rect2(roundf(lx) + 10, roundf(ly), 4, 1), Color(0.95, 0.94, 1.0, a * 0.4))
			# dolna, opuszczona szyba: delikatne zaszklenie i odblask
			ci.draw_rect(Rect2(x0 + 9, sy, WIN_W - 18, SY + SH - sy), Color(0.86, 0.94, 0.92, 0.08 * amt))
			ci.draw_rect(Rect2(x0 + 14, sy + 4, 1, minf(30.0, SY + SH - sy - 6)), Color(1, 1, 1, 0.22 * amt))
			# rama skrzydła okna
			ci.draw_rect(Rect2(x0, sy - 1, WIN_W, 3), Color("#141518"))
			ci.draw_rect(Rect2(x0, sy - 1, WIN_W, 1), Color("#4e515a"))
			ci.draw_rect(Rect2(x0 + 36, sy - 3, 12, 2), gold)
			_draw_curtains(ci, x0, amt, i)
		if threat > 0.55 and i == threat_win and phase == "travel":
			var pulse := 0.5 + 0.5 * sin(time * (10.0 + threat * 8.0))
			var c := Color(0.66, 0.4, 1.0, (0.25 + 0.55 * pulse) * (threat - 0.55) / 0.45)
			ci.draw_rect(Rect2(x0 - 3, SY - 3, WIN_W + 6, 2), c)
			ci.draw_rect(Rect2(x0 - 3, SY + SH + 1, WIN_W + 6, 2), c)
			ci.draw_rect(Rect2(x0 - 3, SY - 3, 2, SH + 6), c)
			ci.draw_rect(Rect2(x0 + WIN_W + 1, SY - 3, 2, SH + 6), c)
	if crack_t > 0.0:
		_draw_cracks(ci, attack_win, clampf(crack_t / 2.2, 0.0, 1.0))


func _draw_curtains(ci: CanvasItem, x0: int, amt: float, i: int) -> void:
	var cloth := Color("#442a56")
	var fold := Color("#2d1c38")
	for side in 2:
		var edge := float(x0 + 9) if side == 0 else float(x0 + WIN_W - 9)
		var dir := 1.0 if side == 0 else -1.0
		var y := float(SY)
		while y < SY + 70:
			var k := (y - SY) / 70.0
			var flap := 0.0
			if not reduced:
				flap = (2.0 + 3.0 * sin(time * 9.0 + y * 0.22 + i * 1.3 + side * 2.0)) * amt * sin(k * PI)
			else:
				flap = 2.0 * amt * sin(k * PI)
			var wdt := maxf(0.0, flap)
			if wdt >= 1.0:
				var x := edge if dir > 0.0 else edge - wdt
				ci.draw_rect(Rect2(roundf(x), y, roundf(wdt), 2), cloth)
				ci.draw_rect(Rect2(roundf(edge + dir * wdt * 0.5), y, 1, 2), fold)
			y += 2.0


func _draw_cracks(ci: CanvasItem, i: int, a: float) -> void:
	var c := Vector2(Art.CENTERS[i] + 6, SY + 58)
	var col := Color(0.95, 0.98, 0.97, 0.85 * a)
	var rays := [Vector2(-1, -0.6), Vector2(0.8, -1), Vector2(1, 0.4), Vector2(-0.5, 1), Vector2(-1, 0.2), Vector2(0.2, 1)]
	for r in rays:
		var p := c
		var d: Vector2 = r.normalized()
		var n := 0
		while n < 7:
			var q := p + d * 4.0 + Vector2(float((n * 37 + i) % 3) - 1.0, float((n * 53) % 3) - 1.0)
			ci.draw_line(p.round(), q.round(), col, 1.0)
			p = q
			n += 1
	ci.draw_rect(Rect2(c - Vector2(2, 2), Vector2(4, 4)), col)


# ---------- rysowanie: powietrze w wagonie ----------


func draw_air(ci: CanvasItem) -> void:
	var wc := Color(0.92, 0.96, 0.94, 0.55)
	for i in WN:
		if wind_l[i] <= 0.0:
			continue
		var c := wc
		c.a = minf(0.55, wind_l[i] * 1.2)
		ci.draw_rect(Rect2(int(wind_x[i]), int(wind_y[i]), 3 if i % 3 else 5, 1), c)
	for f in flyers():
		var p := flyer_pos(f).round()
		var kind := String(f.get("kind", "bird"))
		var vx := float(f.get("vx", -1.0))
		if kind == "note":
			# kartka poprzedniego konduktora wpada przez okno i trzepocze jak liść
			var nf: int = 0 if reduced else int([0, 1, 2, 1][int(time * 5.0 + float(f.get("id", 0))) % 4])
			var glow := 0.4 if reduced else 0.3 + 0.2 * sin(time * 3.0 + float(f.get("id", 0)))
			ci.draw_rect(Rect2(p.x - 7, p.y - 6, 14, 12), Color(0.72, 0.6, 0.94, glow * 0.3))
			ci.draw_texture(S.note_paper(nf), p - Vector2(5, 4))
		elif kind == "leaf":
			var fr := 0 if reduced else int(time * 6.0 + float(f.get("id", 0))) % 3
			var lt: Texture2D = _leaf(world, fr)
			ci.draw_texture(lt, p - Vector2(3, 3))
		else:
			var fr2 := 0 if reduced else int(time * 10.0 + float(f.get("id", 0))) % 2
			var bt: Texture2D = _bird(world, fr2, vx > 0.0)
			ci.draw_texture(bt, p - Vector2(6, 4))
			if not reduced and fr2 == 0:
				ci.draw_rect(Rect2(p.x - 1, p.y + 5, 2, 1), Color(0, 0, 0, 0.25))


func draw_kid(ci: CanvasItem, k: Dictionary, shadow: Texture2D) -> void:
	if not kid_visible(k):
		return
	var id := int(k.get("id", 0))
	var x := kid_x(k)
	var feet := kid_feet(k)
	var sat_t := float(kid_sat.get(id, 0.0))
	var a := clampf(1.0 - sat_t / 0.7, 0.0, 1.0)
	var running := sat_t <= 0.0 and not reduced
	var fr := int(time * 11.0 + id) % 2 if running else 0
	var hop := absf(sin(time * 14.0 + id)) * 1.5 if running else 0.0
	var flip := float(k.get("vx", 1.0)) < 0.0
	var tex: Texture2D = S.kid_tex(id, fr, flip)
	ci.draw_texture(shadow, Vector2(roundi(x) - 9, roundi(feet) - 2), Color(1, 1, 1, a))
	ci.draw_texture(tex, Vector2(roundi(x - tex.get_width() / 2.0), roundi(feet - tex.get_height() - hop)), Color(1, 1, 1, a))


# ---------- rysowanie: na wierzchu (atak przez otwarte okno) ----------


func draw_top(ci: CanvasItem) -> void:
	if attack <= 0.01 or not attack_open:
		return
	var i := attack_win
	var x0 := float(win_x0(i))
	var top := float(SY + 2)
	var reach := 40.0 + attack * 120.0
	var dark := Color(0.02, 0.02, 0.03, 0.88)
	var bone := Color("#d3ced9")
	for k in 4:
		var bx := x0 + 14.0 + k * 18.0
		var wob := 0.0 if reduced else sin(time * 7.0 + k * 1.7) * 6.0
		var tipx := bx + wob + (k - 1.5) * 10.0 * attack
		var tipy := top + reach * (0.7 + 0.1 * k)
		var pts := PackedVector2Array([Vector2(bx - 5, top), Vector2(bx + 5, top), Vector2(tipx + 2, tipy), Vector2(tipx - 2, tipy)])
		ci.draw_colored_polygon(pts, dark)
		for f in 3:
			var cx := tipx - 3.0 + f * 3.0
			ci.draw_rect(Rect2(roundf(cx), roundf(tipy), 1, 4 + (f % 2) * 2), bone)
	var a := clampf(attack * 0.35, 0.0, 0.35)
	ci.draw_rect(Rect2(x0 - 30, SY, WIN_W + 60, 200), Color(0.0, 0.0, 0.0, a))


# ---------- tekstury ----------


func _img(w: int, h: int) -> Image:
	return S.new_img(w, h)


func _build_icons() -> void:
	# do skasowania 11×8: bez papierowego biletu (odpowiedź autorki), znak pulsu jak na ekraniku maszynki
	var t := _img(11, 8)
	S.R(t, Color("#211f23"), 0, 0, 11, 8)
	S.R(t, Color("#2e2a35"), 1, 1, 9, 6)
	S.R(t, Color("#d0c9d8"), 1, 4, 3, 1)
	S.R(t, Color("#d0c9d8"), 4, 2, 1, 3)
	S.R(t, Color("#d0c9d8"), 5, 4, 1, 2)
	S.R(t, Color("#d0c9d8"), 6, 3, 1, 2)
	S.R(t, Color("#d0c9d8"), 7, 4, 3, 1)
	icons["ticket"] = S.tex(t)
	# gapowicz: dymek z „?” 13×15
	var q := _img(13, 15)
	S.R(q, Color("#211f23"), 1, 0, 11, 12)
	S.R(q, Color("#211f23"), 0, 1, 13, 10)
	S.R(q, Color("#e7e1ef"), 1, 1, 11, 10)
	S.R(q, Color("#211f23"), 5, 12, 3, 1)
	S.R(q, Color("#211f23"), 6, 13, 1, 2)
	S.R(q, Color("#e7e1ef"), 6, 11, 1, 1)
	var qc := Color("#2e4686")
	S.R(q, qc, 5, 2, 3, 1)
	S.R(q, qc, 4, 3, 1, 1)
	S.R(q, qc, 8, 3, 1, 2)
	S.R(q, qc, 7, 5, 1, 1)
	S.R(q, qc, 6, 6, 1, 1)
	S.R(q, qc, 6, 8, 1, 2)
	icons["stow"] = S.tex(q)
	# trop zwierzęcia: pomarańczowy wykrzyknik 3×7
	var h := _img(3, 7)
	S.R(h, Color("#bc95f0"), 1, 0, 1, 4)
	S.R(h, Color("#bc95f0"), 1, 5, 1, 2)
	S.R(h, Color("#664f7a"), 0, 0, 1, 4)
	icons["hint"] = S.tex(h)
	# gniewny dymek kłótni 11×9
	var g := _img(11, 9)
	S.R(g, Color("#211f23"), 0, 1, 11, 6)
	S.R(g, Color("#211f23"), 1, 0, 9, 8)
	S.R(g, Color("#eee7f3"), 1, 1, 9, 6)
	var rc := Color("#9054b8")
	S.R(g, rc, 2, 2, 1, 3)
	S.R(g, rc, 4, 3, 3, 1)
	S.R(g, rc, 5, 2, 1, 3)
	S.R(g, rc, 8, 2, 1, 3)
	S.R(g, rc, 8, 5, 1, 1)
	S.R(g, Color("#211f23"), 2, 8, 2, 1)
	icons["angry"] = S.tex(g)
	# „!”: prośba albo chęć rozmowy — dymek 9×13, biały z liliowym znakiem (inny niż „?” gapowicza)
	var e := _img(9, 13)
	S.R(e, Color("#211f23"), 1, 0, 7, 11)
	S.R(e, Color("#211f23"), 0, 1, 9, 9)
	S.R(e, Color("#f2f0f6"), 1, 1, 7, 9)
	S.R(e, Color("#d6d2dc"), 1, 9, 7, 1)
	S.R(e, Color("#211f23"), 2, 11, 2, 1)
	S.R(e, Color("#211f23"), 2, 12, 1, 1)
	S.R(e, Color("#f2f0f6"), 2, 10, 1, 1)
	var ec := Color("#6b46b0")
	S.R(e, ec, 4, 2, 1, 5)
	S.R(e, ec, 3, 2, 3, 1)
	S.R(e, Color("#9b7fe0"), 3, 3, 1, 2)
	S.R(e, ec, 4, 8, 1, 1)
	icons["exclaim"] = S.tex(e)


func _threat(id: String, frame: int) -> Texture2D:
	var key := id + str(frame)
	if _threat_tex.has(key):
		return _threat_tex[key]
	var img := _img(48, 48)
	match id:
		"mosiadz":
			_paint_vulture(img, frame)
		"czern1":
			_paint_hands(img, frame)
		"szklo":
			_paint_shards(img, frame)
		"czern2":
			_paint_inverted(img, frame)
		_:
			_paint_crows(img, frame)
	var t: Texture2D = S.tex(img)
	_threat_tex[key] = t
	return t


## Mosiężny sęp: mechaniczny ptak z zębatymi skrzydłami i czerwonym okiem.
func _paint_vulture(img: Image, f: int) -> void:
	var brass := Color("#8d6db8")
	var dark := Color("#352c3e")
	var hi := Color("#e5d8f4")
	var wy := 6 if f == 0 else 38
	S.P(img, dark, [18, 22, 30, 22, 6, wy, 2, wy + 2])
	S.P(img, brass, [19, 22, 29, 22, 7, wy + 1, 4, wy + 2])
	S.P(img, dark, [18, 22, 30, 22, 44, wy + 2, 40, wy])
	S.P(img, brass, [19, 22, 29, 22, 43, wy + 2, 41, wy + 1])
	for k in 4:
		var tx := 8 + k * 4
		S.R(img, dark, tx, wy + (1 if f == 0 else -1) + int((22 - wy) * (tx - 4) / 20.0 * 0.0), 2, 2)
	S.E(img, dark, 24, 24, 9, 7)
	S.E(img, brass, 24, 24, 8, 6)
	S.R(img, hi, 19, 21, 7, 1)
	S.E(img, dark, 33, 17, 5, 5)
	S.E(img, brass, 33, 17, 4, 4)
	S.P(img, hi, [36, 17, 43, 19, 36, 21])
	S.R(img, Color("#ba65f2"), 33, 15, 2, 2)
	S.R(img, Color("#f6edff"), 33, 15, 1, 1)
	S.P(img, dark, [16, 26, 6, 34, 8, 36, 18, 29])
	for k in 3:
		S.R(img, dark, 21 + k * 3, 30, 1, 5)


## Ręce z ciemności: kłąb czerni z wieloma oczami i wyciągniętymi palcami.
func _paint_hands(img: Image, f: int) -> void:
	var black := Color("#040404")
	var rim := Color("#40434a")
	var eye := Color("#eae6ef")
	S.E(img, rim, 24, 26, 15, 13)
	S.E(img, black, 24, 26, 14, 12)
	for side in [-1, 1]:
		var bx: int = 24 + side * 12
		var reach := 8 + f * 3
		S.R(img, black, mini(bx, bx + side * reach), 18, reach, 4)
		for k in 4:
			var fx: int = bx + side * reach + side * (k % 2)
			S.R(img, black, fx, 14 + k * 3, side * 4 if side > 0 else 4, 1)
			S.R(img, black, fx + side * 3 if side > 0 else fx - 4, 13 + k * 3, 2, 1)
	var pairs := [[18, 20], [27, 18], [21, 28], [30, 27], [14, 30], [24, 34]]
	for i in pairs.size():
		if (i + f) % 4 == 3:
			continue
		var p: Array = pairs[i]
		S.R(img, eye, p[0], p[1], 1, 1)
		S.R(img, eye, p[0] + 3, p[1], 1, 1)


## Szklany rój: odłamki zbiegające się w kształt twarzy.
func _paint_shards(img: Image, f: int) -> void:
	var light := Color("#ede7f6")
	var mid := Color("#c7ccdc")
	var dark := Color("#363841")
	var r := RandomNumberGenerator.new()
	r.seed = 91 + f
	for i in 16:
		var a := float(i) / 16.0 * TAU + f * 0.2
		var d := 10.0 + r.randf() * 12.0
		var cx := 24.0 + cos(a) * d
		var cy := 24.0 + sin(a) * d * 0.9
		var s := 2.0 + r.randf() * 3.0
		S.P(img, dark, [cx - s - 1, cy + s + 1, cx + 1, cy - s * 1.6 - 1, cx + s + 1, cy + s])
		S.P(img, mid if i % 3 else light, [cx - s, cy + s, cx, cy - s * 1.6, cx + s, cy + s - 1])
	S.R(img, Color("#ba65f2"), 19, 21, 2, 2)
	S.R(img, Color("#ba65f2"), 27, 21, 2, 2)


## Odwrócony: blada postać wisząca głową w dół, z długimi rękami.
func _paint_inverted(img: Image, f: int) -> void:
	var pale := Color("#cec8d5")
	var shadow := Color("#545255")
	var red := Color("#794b98")
	S.R(img, shadow, 20, 0, 3, 12)
	S.R(img, shadow, 26, 0, 3, 12)
	S.R(img, pale, 21, 0, 2, 12)
	S.R(img, pale, 27, 0, 2, 12)
	S.R(img, shadow, 18, 11, 13, 16)
	S.R(img, pale, 19, 11, 11, 15)
	var sw := 0 if f == 0 else 2
	S.R(img, shadow, 15 - sw, 13, 3, 24)
	S.R(img, shadow, 31 + sw, 13, 3, 24)
	S.R(img, pale, 16 - sw, 13, 1, 24)
	S.R(img, pale, 32 + sw, 13, 1, 24)
	for k in 3:
		S.R(img, pale, 14 - sw + k, 37, 1, 3)
		S.R(img, pale, 31 + sw + k, 37, 1, 3)
	S.E(img, shadow, 24, 32, 6, 6)
	S.E(img, pale, 24, 32, 5, 5)
	S.R(img, red, 21, 34, 2, 1)
	S.R(img, red, 26, 34, 2, 1)
	S.R(img, shadow, 22, 29, 5, 1)


## Kościane wrony: trzy białe ptaki z czerwonymi oczami.
func _paint_crows(img: Image, f: int) -> void:
	var bone := Color("#d3ced9")
	var dark := Color("#2d1c38")
	for b in [[12, 14], [32, 12], [22, 30]]:
		var cx: int = b[0]
		var cy: int = b[1]
		var wy := -6 if (f + cx) % 2 == 0 else 5
		S.P(img, dark, [cx - 1, cy, cx - 9, cy + wy, cx - 7, cy + wy + 2, cx + 1, cy + 2])
		S.P(img, dark, [cx + 1, cy, cx + 9, cy + wy, cx + 7, cy + wy + 2, cx - 1, cy + 2])
		S.P(img, bone, [cx, cy, cx - 8, cy + wy, cx - 7, cy + wy + 1, cx, cy + 1])
		S.P(img, bone, [cx, cy, cx + 8, cy + wy, cx + 7, cy + wy + 1, cx, cy + 1])
		S.E(img, dark, cx, cy + 1, 3, 3)
		S.E(img, bone, cx, cy + 1, 2, 2)
		S.R(img, Color("#ba65f2"), cx, cy, 1, 1)


func _bird(wid: String, frame: int, flip: bool) -> Texture2D:
	var key := wid + str(frame) + str(flip)
	if _bird_tex.has(key):
		return _bird_tex[key]
	var body := Color("#5f516b")
	var belly := Color("#bdb3c9")
	match wid:
		"szklo":
			body = Color("#676d80")
			belly = Color("#e7e9f0")
		"kosci":
			body = Color("#9e98a4")
			belly = Color("#e1dce6")
		"czern1", "czern2":
			body = Color("#29272a")
			belly = Color("#67656a")
	var img := _img(12, 9)
	var dark: Color = S.shade(body, -0.4)
	S.E(img, body, 6, 5, 4, 2)
	S.R(img, belly, 4, 6, 4, 1)
	S.R(img, body, 9, 3, 2, 2)
	S.R(img, Color("#bc95f0"), 11, 4, 1, 1)
	S.R(img, Color("#0c0c0d"), 10, 3, 1, 1)
	S.R(img, dark, 1, 4, 2, 1)
	if frame == 0:
		S.P(img, dark, [4, 4, 8, 4, 5, 0, 3, 0])
	else:
		S.P(img, dark, [4, 5, 8, 5, 6, 8, 4, 8])
	if flip:
		img.flip_x()
	_outline(img, Color(0.04, 0.03, 0.02, 0.85))
	var t: Texture2D = S.tex(img)
	_bird_tex[key] = t
	return t


func _leaf(wid: String, frame: int) -> Texture2D:
	var key := wid + str(frame)
	if _leaf_tex.has(key):
		return _leaf_tex[key]
	var col := Color("#7c839a")
	match wid:
		"mosiadz":
			col = Color("#9c7ac9")
		"szklo":
			col = Color("#969cae")
		"czern1":
			col = Color("#535458")
		"czern2":
			col = Color("#85828a")
		"kosci":
			col = Color("#9967ba")
	var img := _img(7, 7)
	var d: Color = S.shade(col, -0.35)
	match frame:
		0:
			S.P(img, col, [0, 6, 2, 1, 6, 0, 5, 4])
			S.R(img, d, 1, 5, 1, 1)
			S.R(img, d, 2, 4, 1, 1)
			S.R(img, d, 3, 3, 1, 1)
		1:
			S.R(img, col, 1, 2, 5, 3)
			S.R(img, d, 1, 3, 5, 1)
		_:
			S.P(img, col, [0, 0, 4, 1, 6, 6, 2, 5])
			S.R(img, d, 2, 2, 1, 1)
			S.R(img, d, 3, 3, 1, 1)
	_outline(img, Color(0.04, 0.03, 0.02, 0.7))
	var t: Texture2D = S.tex(img)
	_leaf_tex[key] = t
	return t


## Ciemny obrys 1 px wokół nieprzezroczystych pikseli (czytelność na każdym tle).
func _outline(img: Image, c: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var src := img.duplicate() as Image
	for y in h:
		for x in w:
			if src.get_pixel(x, y).a > 0.0:
				continue
			var near := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and src.get_pixel(q.x, q.y).a > 0.5:
					near = true
					break
			if near:
				img.set_pixel(x, y, c)
