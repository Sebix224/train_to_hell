extends Control
## Odpowiedź autorki: stany gracza widać na ekranie, bez napisów.
## Stres i strach: czarne plamy rosną, aż gracz straci przytomność (chyba że wstrzyknie biały lek).
## Krwawienie: czerwone brzegi ekranu pulsują jak serce (słabiej po maści). Presja: drżenie robi main.gd.

const SPOTS := 14
var _seed := []
var _t := 0.0
var _st := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 7171
	for i in SPOTS:
		_seed.append({"p": Vector2(rng.randf(), rng.randf()), "r": rng.randf_range(0.6, 1.4), "ph": rng.randf() * TAU, "d": Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()})


func set_state(st: Dictionary) -> void:
	_st = st
	visible = float(st.get("fear", 0.0)) > 0.0 or bool(st.get("bleed", false))
	if visible:
		queue_redraw()


func _process(delta: float) -> void:
	if visible:
		_t += delta
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if bool(_st.get("bleed", false)):
		var beat := pow(maxf(0.0, sin(_t * 5.2)), 6.0)
		var a := (0.28 + 0.3 * beat) * (0.55 if bool(_st.get("masc", false)) else 1.0)
		var c := Color(Pal.CZERWIEN_DETAL, a)
		var band := minf(w, h) * 0.1
		for i in 6:
			var k := float(i) / 6.0
			var cc := Color(c, a * (1.0 - k))
			var o := band * k
			draw_rect(Rect2(0, o, w, band / 6.0), cc)
			draw_rect(Rect2(0, h - o - band / 6.0, w, band / 6.0), cc)
			draw_rect(Rect2(o, 0, band / 6.0, h), cc)
			draw_rect(Rect2(w - o - band / 6.0, 0, band / 6.0, h), cc)
	var f := float(_st.get("fear", 0.0))
	if f > 0.0:
		var base := minf(w, h) * (0.03 + 0.22 * f)
		for s in _seed:
			var p: Vector2 = s.p * Vector2(w, h) + s.d * sin(_t * 0.4 + float(s.ph)) * 12.0
			var r: float = base * float(s.r) * (0.9 + 0.1 * sin(_t * 1.3 + float(s.ph)))
			draw_circle(p, r * 1.25, Color(0, 0, 0, 0.35 * f))
			draw_circle(p, r, Color(0, 0, 0, minf(1.0, 0.55 + 0.45 * f)))
		draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, 0.25 * f))
