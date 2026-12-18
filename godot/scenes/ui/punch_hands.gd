extends Control
## Prompt 28: osobna grafika kasowania biletów. Widać głównie ręce. Odpowiedź autorki: nie ma
## papierowych biletów; konduktor przykłada maszynkę do nadgarstka pasażera, tam gdzie sprawdza się
## puls. Na maszynce dioda (Prompt 7: czerwona, zielona, żółta).

const PX := 3.0
const W := 76
const H := 48
const LED := {"red": Color("#d8454f"), "green": Color("#5ccf7c"), "yellow": Color("#e7cf55")}  # KEEP_COLOR: dioda

var frac := 0.0
var led := ""
var holed := false
## pomysł autorki: po rozebraniu maszynki konduktor kasuje samą dłonią (palce na pulsie)
var no_device := false
var skin_pax := Color("#a38e85")
var skin_me := Color("#cbb8b0")
var sleeve_pax := Pal.POPIEL


func _init() -> void:
	custom_minimum_size = Vector2(W, H) * PX
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_state(f: float, l: String, hole: bool, pax_look: Dictionary) -> void:
	var sp: Color = Sprites.SKIN[clampi(int(pax_look.get("skin", 2)), 0, Sprites.SKIN.size() - 1)] if not pax_look.is_empty() else skin_pax
	var sl: Color = Sprites.TOP[clampi(int(pax_look.get("top", 2)), 0, Sprites.TOP.size() - 1)] if not pax_look.is_empty() else sleeve_pax
	if absf(f - frac) < 0.01 and l == led and hole == holed and sp == skin_pax and sl == sleeve_pax:
		return
	frac = clampf(f, 0.0, 1.0)
	led = l
	holed = hole
	skin_pax = sp
	sleeve_pax = sl
	queue_redraw()


func _r(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(Vector2(x, y) * PX, Vector2(w, h) * PX), c)


func _draw() -> void:
	_r(0, 0, W, H, Color(Pal.CZERN, 0.9))
	draw_rect(Rect2(Vector2.ZERO, Vector2(W, H) * PX), Pal.SCIANA_3, false, 2.0)
	# ręka pasażera (z lewej), wnętrzem dłoni do góry: rękaw, przedramię, nadgarstek, dłoń
	_r(0, 30, 14, 14, sleeve_pax)
	_r(0, 30, 14, 1, sleeve_pax.lightened(0.2))
	_r(13, 30, 1, 14, sleeve_pax.darkened(0.25))
	_r(14, 32, 34, 9, skin_pax)
	_r(14, 32, 34, 1, skin_pax.lightened(0.15))
	_r(14, 40, 34, 1, skin_pax.darkened(0.15))
	_r(48, 33, 4, 7, skin_pax)
	_r(48, 39, 4, 1, skin_pax.darkened(0.15))
	_r(52, 31, 10, 11, skin_pax)
	_r(52, 31, 10, 1, skin_pax.lightened(0.15))
	_r(54, 35, 6, 3, skin_pax.darkened(0.08))
	_r(53, 29, 6, 2, skin_pax)
	_r(57, 28, 3, 2, skin_pax)
	_r(53, 29, 4, 1, skin_pax.lightened(0.15))
	for k in 4:
		var fl := 8.0 - absf(1.5 - float(k)) * 1.5
		_r(62, 32 + k * 2.5, fl, 2, skin_pax)
		_r(62, 34 + k * 2.5, fl, 0.5, skin_pax.darkened(0.2))
	# żyły po wewnętrznej stronie nadgarstka
	var vein := skin_pax.darkened(0.2).lerp(Pal.GRANAT, 0.25)
	_r(30, 35, 18, 1, vein)
	_r(34, 37, 14, 1, vein)
	# maszynka: opada na nadgarstek, w miejsce, gdzie sprawdza się puls
	var drop := roundf(frac * 12.0)
	var y0 := 6.0 + drop
	if no_device:
		# bez maszynki: dwa palce konduktora na pulsie, bez diody
		_r(50, 0, 16, y0 + 8, Pal.GRANAT)
		_r(50, y0 + 7, 16, 1, Pal.LAMPA)
		_r(38, y0 + 8, 16, 6, skin_me)
		_r(38, y0 + 8, 16, 1, skin_me.lightened(0.15))
		_r(36, y0 + 11, 4, 3, skin_me.darkened(0.1))
		_r(40, y0 + 14, 3, 7, skin_me)
		_r(44, y0 + 14, 3, 8, skin_me)
		_r(40, y0 + 20, 3, 1, skin_me.darkened(0.2))
		_r(44, y0 + 21, 3, 1, skin_me.darkened(0.2))
		return
	_r(36, y0, 15, 11, Pal.TUSZ_2)
	_r(36, y0 + 10, 15, 1, Pal.SCIANA_3)
	_r(38, y0 + 3, 6, 5, Pal.CZERN)
	_r(40, y0 + 11, 5, 3, Pal.SREBRO)
	_r(40, y0 + 13, 5, 1, Pal.POPIEL)
	var lc: Color = LED.get(led, Pal.SCIANA_2)
	_r(46, y0 + 4, 3, 3, lc)
	if led != "":
		draw_rect(Rect2(Vector2(45, y0 + 3) * PX, Vector2(5, 5) * PX), Color(lc, 0.35), false, 2.0)
	if holed:
		# odczytany puls na ekraniku
		_r(38, y0 + 5, 2, 1, Pal.POPIEL)
		_r(40, y0 + 3, 1, 3, Pal.POPIEL)
		_r(41, y0 + 6, 1, 1, Pal.POPIEL)
		_r(42, y0 + 5, 2, 1, Pal.POPIEL)
	# ręka konduktora (z prawej, z góry): mundur z lamówką, dłoń trzyma maszynkę od góry
	_r(50, 0, 16, y0 - 2, Pal.GRANAT)
	_r(50, y0 - 3, 16, 1, Pal.LAMPA)
	_r(39, y0 - 4, 16, 5, skin_me)
	_r(39, y0 - 4, 16, 1, skin_me.lightened(0.15))
	_r(36, y0 - 3, 4, 7, skin_me.darkened(0.1))
	_r(36, y0 + 1, 3, 1, skin_me.darkened(0.25))
