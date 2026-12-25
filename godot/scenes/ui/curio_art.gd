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
	return img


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
