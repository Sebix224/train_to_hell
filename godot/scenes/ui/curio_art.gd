extends RefCounted
## Rysunki na starych zdjęciach (ciekawostki, pole „art” w story_v2.curios). Każdy powstaje raz i zostaje w pamięci.
## „dach” (autorka, 25 grudnia): kiedyś pociąg nie miał dachu, tylko ciemność; przy drzwiach kawałek sufitu,
## a dalej przez cały wagon ciemność, która wygląda jak czarna mgła.

const W := 124
const H := 80
const TONES := [Color("#0c0908"), Color("#1b1511"), Color("#2f251d"), Color("#493a2d"), Color("#6a563f"), Color("#8f7859"), Color("#b59d79"), Color("#d8c6a3")]
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

const HALF := 1.35   # pół szerokości wagonu
const TOP := 2.45    # wysokość sufitu
const EYE := 1.35
const DOOR := 4.7    # ściana z drzwiami
const ROOF := 2.75    # stąd do drzwi jest jeszcze sufit
const FOCAL := 70.0

static var _cache := {}


static func tex(id: String) -> Texture2D:
	if not _cache.has(id):
		_cache[id] = ImageTexture.create_from_image(image(id))
	return _cache[id]


static func image(id: String) -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(TONES[0])
	if id == "dach":
		_roof(img)
	elif id == "lodowka1" or id == "lodowka2":
		_fridge(img, id == "lodowka2")
	return img


## Autorka (1 stycznia): dwa zdjęcia tej samej chwili, sekunda różnicy, zrobione przez drzwi pokoju. Trzy osoby niosą
## lodówkę; na drugim twarze patrzą na nas, dwie osoby to demony, jedna jest martwa, a na podłodze leży nowa rzecz.
static func _fridge(img: Image, second: bool) -> void:
	var l := PackedFloat32Array()
	l.resize(W * H)
	for y in H:
		for x in W:
			var b := 0.3 if y < 40 else (0.24 if y < 57 else 0.2 + (y - 57) * 0.006)
			if y == 40 or y == 56:
				b = 0.42
			elif y > 41 and y < 55 and (x % 13 == 0 or y == 43 or y == 53):
				b = 0.17
			elif y > 57 and (y - 57) % 6 == 0:
				b -= 0.05
			b += 0.3 * clampf(1.0 - Vector2((x - 62) / 44.0, (y - 26) / 44.0).length(), 0.0, 1.0)
			l[y * W + x] = b
	# bilard w głębi i lampa
	_box(l, 84, 42, 24, 3, 0.4)
	_box(l, 84, 45, 24, 5, 0.12)
	_box(l, 86, 50, 3, 8, 0.1)
	_box(l, 103, 50, 3, 8, 0.1)
	_box(l, 61, 6, 2, 4, 0.1)
	_oval(l, 62, 11, 5, 2, 0.98)
	# cienie na podłodze
	for q in [[33, 70, 9], [91, 70, 9], [62, 69, 22]]:
		_oval(l, q[0], q[1], q[2], 2, 0.08)
	# osoba w środku stoi za lodówką
	_person(l, 62, 20, 0, second, 0.17)
	# lodówka niesiona bokiem
	_box(l, 38, 37, 48, 19, 0.1)
	_box(l, 39, 38, 46, 17, 0.84)
	_box(l, 39, 38, 46, 2, 0.97)
	_box(l, 39, 52, 46, 3, 0.62)
	_box(l, 68, 38, 1, 17, 0.35)
	_box(l, 65, 42, 1, 8, 0.25)
	_box(l, 71, 42, 1, 5, 0.25)
	_person(l, 33, 18, 1, second, 0.44)
	_person(l, 91, 17, -1, second, 0.36)
	# palce na lodówce
	for q in [[38, 1], [84, -1]]:
		for i in 4:
			_box(l, q[0] if q[1] > 0 else q[0] - (4 if second else 1), 42 + i * 3, 6 if second else 3, 1, 0.02 if second else 0.66)
	for i in 4:
		_box(l, 52 + i * 2, 37, 1, 4, 0.7 if second else 0.64)
		_box(l, 64 + i * 2, 37, 1, 4, 0.7 if second else 0.64)
	if second:
		# rzecz, której sekundę wcześniej nie było: słoik
		_oval(l, 53, 70, 5, 1, 0.07)
		_box(l, 50, 61, 7, 9, 0.66)
		_box(l, 51, 62, 1, 7, 0.95)
		_box(l, 50, 60, 7, 2, 0.15)
		_box(l, 53, 65, 3, 4, 0.3)
	# futryna: zdjęcie zrobione spoza pokoju
	_box(l, 0, 0, W, 4, 0.03)
	_box(l, 0, 0, 13, H, 0.03)
	_box(l, 13, 4, 2, H, 0.2)
	_box(l, W - 11, 0, 11, H, 0.03)
	_box(l, W - 13, 4, 2, H, 0.16)
	_box(l, 0, H - 3, W, 3, 0.05)
	for y in H:
		for x in W:
			var v := Vector2((x - W * 0.5) / (W * 0.5), (y - H * 0.5) / (H * 0.5))
			var q := l[y * W + x] * (1.0 - 0.2 * v.length_squared()) * (TONES.size() - 1) + (float(BAYER[(y % 4) * 4 + x % 4]) / 16.0 - 0.47) * 0.6
			img.set_pixel(x, y, TONES[clampi(roundi(q), 0, TONES.size() - 1)])


static func _box(l: PackedFloat32Array, x: int, y: int, w: int, h: int, c: float) -> void:
	for yy in range(maxi(0, y), mini(H, y + h)):
		for xx in range(maxi(0, x), mini(W, x + w)):
			l[yy * W + xx] = c


static func _oval(l: PackedFloat32Array, cx: int, cy: int, rx: int, ry: int, c: float) -> void:
	for yy in range(maxi(0, cy - ry), mini(H, cy + ry + 1)):
		for xx in range(maxi(0, cx - rx), mini(W, cx + rx + 1)):
			if pow((xx - cx) / (rx + 0.4), 2) + pow((yy - cy) / (ry + 0.4), 2) <= 1.0:
				l[yy * W + xx] = c


## dir: 1 = stoi po lewej i patrzy w prawo, -1 = po prawej, 0 = za lodówką. second: 0 martwy, ±1 demony.
static func _person(l: PackedFloat32Array, cx: int, top: int, dir: int, second: bool, cloth: float) -> void:
	var demon := second and dir != 0
	var body := 0.03 if demon else cloth
	var hy := top + 5
	# tułów, nogi, ręce do lodówki
	_box(l, cx - 6, top + 11, 13, 3, body)
	_box(l, cx - 7, top + 13, 15, 18, body)
	if dir != 0:
		_box(l, cx - 6, top + 30, 5, 70 - top - 30, 0.02 if demon else 0.1)
		_box(l, cx + 2, top + 30, 5, 70 - top - 30, 0.02 if demon else 0.13)
		_box(l, cx if dir > 0 else cx - 8, top + 20, 9, 4, body if demon else cloth - 0.1)
	_box(l, cx - 1, top + 9, 3, 3, 0.03 if demon else 0.55)
	if not second:
		# twarze zwrócone do lodówki: z boku albo w dół
		_oval(l, cx, hy, 4, 5, 0.68)
		_box(l, cx - 4, top - 1, 9, 4, 0.09)
		if dir == 0:
			_box(l, cx - 4, top + 2, 9, 2, 0.12)
			_box(l, cx - 2, hy + 2, 2, 1, 0.3)
			_box(l, cx + 1, hy + 2, 2, 1, 0.3)
		else:
			_box(l, cx - 4 if dir > 0 else cx + 2, top, 3, 7, 0.09)
			_box(l, cx + 4 * dir, hy, 1, 2, 0.68)
			_box(l, cx + 2 * dir, hy - 1, 1, 1, 0.08)
			_box(l, cx + 2 * dir, hy + 3, 2, 1, 0.35)
	elif demon:
		# dłuższa głowa, białe oczy i za szerokie usta, prosto w aparat
		_oval(l, cx, hy - 1, 5, 7, 0.02)
		_box(l, cx - 3, hy - 2, 2, 2, 1.0)
		_box(l, cx + 2, hy - 2, 2, 2, 1.0)
		_box(l, cx - 4, hy + 2, 9, 2, 0.75)
		for i in 4:
			_box(l, cx - 3 + i * 2, hy + 2, 1, 2, 0.02)
	else:
		# martwy: blady, głowa opadła na bok, puste oczodoły, otwarte usta
		_oval(l, cx + 2, hy + 1, 4, 5, 0.86)
		_box(l, cx - 2, top, 8, 3, 0.1)
		_box(l, cx - 1, hy, 3, 2, 0.02)
		_box(l, cx + 3, hy + 1, 3, 2, 0.02)
		_box(l, cx, hy + 2, 1, 3, 0.3)
		_box(l, cx + 1, hy + 4, 3, 2, 0.05)


static func _roof(img: Image) -> void:
	var n := FastNoiseLite.new()
	n.seed = 17
	n.frequency = 0.55
	n.fractal_octaves = 4
	for py in H:
		for px in W:
			var d := Vector3((px - W * 0.5 + 0.5) / FOCAL, (H * 0.5 - py) / FOCAL, 1.0)
			var hit := _hit(d, n)
			var t: float = hit.x
			var lum: float = hit.y
			# mgła na drodze wzroku: gęsta u góry, schodzi smugami w dół; pod resztką sufitu prawie jej nie ma
			var clear_ := 1.0
			var glow := 0.0
			var steps := 14
			var dt := t / steps
			for i in steps:
				var p := d * (dt * (i + 0.5))
				var y := p.y + EYE
				var wisp := n.get_noise_3d(p.x * 1.5, y * 2.1, p.z * 0.9)
				var dens := smoothstep(1.85, 2.5, y + wisp * 1.55 + 0.3 * clampf(1.0 - p.z / ROOF, 0.0, 1.0) - smoothstep(0.9, 0.2, absf(p.x)) * 0.3) * (1.0 - smoothstep(ROOF - 0.35, ROOF + 0.45, p.z + wisp * 0.9))
				var a := 1.0 - exp(-dens * 4.2 * dt)
				glow += clear_ * a * maxf(0.0, 0.03 + wisp * 0.5)
				clear_ *= 1.0 - a
			lum = lum * clear_ + glow
			var v := Vector2((px - W * 0.5) / (W * 0.5), (py - H * 0.5) / (H * 0.5))
			lum *= 1.0 - 0.22 * v.length_squared()
			var q := lum * (TONES.size() - 1) + (float(BAYER[(py % 4) * 4 + px % 4]) / 16.0 - 0.47) * 0.8
			img.set_pixel(px, py, TONES[clampi(roundi(q), 0, TONES.size() - 1)])


## Pierwsza rzecz na drodze wzroku: (odległość, jasność).
static func _hit(d: Vector3, n: FastNoiseLite) -> Vector2:
	var t := DOOR
	var kind := "door"
	if absf(d.x) > 0.0001 and HALF / absf(d.x) < t:
		t = HALF / absf(d.x)
		kind = "wall"
	if d.y < 0.0 and EYE / -d.y < t:
		t = EYE / -d.y
		kind = "floor"
	if d.y > 0.0 and (TOP - EYE) / d.y < t:
		var tt := (TOP - EYE) / d.y
		var edge := ROOF + n.get_noise_2d(d.x * tt * 4.0, 3.0) * 1.6
		if tt > edge:
			t = tt
			kind = "roof" if tt > edge + 0.14 else "edge"
		else:
			return Vector2(9.0, 0.0)
	# ławki po obu stronach przejścia: oparcie i siedzisko
	for k in 3:
		var z := 1.55 + k * 0.95
		if z > t:
			break
		var hx := absf(d.x * z)
		var hy := EYE + d.y * z
		if hx > 0.52 and hx < HALF and hy < 0.98:
			t = z
			kind = "back"
			break
		if d.x != 0.0:
			var ts := 0.52 / absf(d.x)
			var ys := EYE + d.y * ts
			if ts > z and ts < z + 0.5 and ts < t and ys < (0.98 if ts < z + 0.1 else 0.46):
				t = ts
				kind = "side"
				break
	var p := d * t
	var y := p.y + EYE
	var lamp := Vector3(0.0, 2.1, 4.0)
	var light := 0.8 + 1.0 / (1.0 + 0.6 * Vector3(p.x, y, p.z).distance_squared_to(lamp))
	var c := 0.5
	match kind:
		"door":
			c = 0.62 if y < 2.36 else 0.2
			var ax := absf(p.x)
			if ax < 0.56 and y < 2.02:
				c = 0.24
				if ax < 0.46 and y < 1.94:
					c = 0.5
					if ax < 0.28 and y > 1.15 and y < 1.7:
						c = 0.16
					elif p.x > 0.32 and p.x < 0.4 and y > 0.9 and y < 1.06:
						c = 0.95
		"wall":
			c = 0.5
			var m := fposmod(p.z - 1.55, 0.95)
			if y > 1.18 and y < 1.92 and m > 0.14 and m < 0.86:
				c = 0.13 if m > 0.2 and m < 0.8 and y > 1.25 and y < 1.85 else 0.75
			elif y < 1.08 and fposmod(p.z, 0.29) < 0.04:
				c = 0.3
			elif absf(y - 1.1) < 0.035:
				c = 0.8
			elif y > 2.36:
				c = 0.2
		"floor":
			c = 0.4 if fposmod(p.x + 0.1, 0.2) > 0.025 else 0.2
			if absf(p.x) < 0.34:
				c = 0.3 if absf(p.x) < 0.28 else 0.52
		"roof":
			c = 0.46 if fposmod(p.x + 0.17, 0.34) > 0.05 else 0.2
			if Vector2(p.x, p.z - 4.0).length() < 0.22:
				return Vector2(t, 1.0)
		"edge":
			c = 0.2
		"back":
			c = 0.44 if y < 0.91 else 0.8
			if absf(absf(p.x) - 0.93) < 0.025:
				c = 0.26
			light += 0.1
		"side":
			c = 0.3
	return Vector2(t, clampf(c * light * 1.15, 0.0, 1.0))
