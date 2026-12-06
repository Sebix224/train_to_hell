extends Control
## Prompt 28: osobna grafika kasowania biletów. Widać głównie ręce: pasażer trzyma bilet,
## konduktor zaciska kasownik. Na kasowniku dioda (Prompt 7: czerwona, zielona, żółta).

const PX := 3.0
const W := 76
const H := 44
const LED := {"red": Color("#d8454f"), "green": Color("#5ccf7c"), "yellow": Color("#e7cf55")}  # KEEP_COLOR: dioda

var frac := 0.0
var led := ""
var holed := false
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
	# bilet
	_r(20, 15, 32, 15, Pal.KARTON)
	_r(20, 15, 32, 1, Pal.KARTON_3)
	_r(23, 18, 14, 1, Pal.TUSZ_2)
	_r(23, 21, 19, 1, Pal.TUSZ_2)
	_r(23, 24, 10, 1, Pal.TUSZ_2)
	if holed:
		_r(46, 21, 2, 2, Pal.CZERN)
	# ręka pasażera (z lewej): rękaw, dłoń, kciuk na bilecie, palce pod spodem
	_r(0, 27, 11, 12, sleeve_pax)
	_r(0, 27, 11, 1, sleeve_pax.lightened(0.2))
	_r(9, 25, 10, 10, skin_pax)
	_r(16, 19, 7, 4, skin_pax)
	_r(16, 19, 7, 1, skin_pax.lightened(0.15))
	_r(15, 29, 9, 3, skin_pax.darkened(0.12))
	# kasownik: dolna szczęka pod biletem, górna opada, korpus z diodą
	var gap := roundf((1.0 - frac) * 6.0)
	_r(42, 30, 15, 4, Pal.TUSZ_2)
	_r(42, 9 - gap + 2, 15, 4, Pal.TUSZ_2)
	_r(42, 9 - gap + 5, 15, 1, Pal.POPIEL)
	_r(45, 13 - gap + 2, 4, 2 if gap > 0.0 else 1, Pal.SREBRO)
	_r(55, 8, 7, 27, Pal.SCIANA_3)
	_r(55, 8, 7, 1, Pal.POPIEL)
	var lc: Color = LED.get(led, Pal.SCIANA_2)
	_r(57, 11, 3, 3, lc)
	if led != "":
		draw_rect(Rect2(Vector2(56, 10) * PX, Vector2(5, 5) * PX), Color(lc, 0.35), false, 2.0)
	# ręka konduktora (z prawej): mundur z lamówką, dłoń zaciska kasownik
	_r(66, 27, 10, 12, Pal.GRANAT)
	_r(66, 27, 1, 12, Pal.LAMPA)
	var squeeze := roundf(frac * 2.0)
	_r(59 - squeeze, 22, 9, 11, skin_me)
	_r(59 - squeeze, 22, 9, 1, skin_me.lightened(0.15))
	_r(57 - squeeze, 25, 3, 7, skin_me.darkened(0.1))
