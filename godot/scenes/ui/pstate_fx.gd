extends Control
## Odpowiedź autorki: stany gracza widać na ekranie, bez napisów.
## Stres i strach: czarne plamy rosną, aż gracz straci przytomność (chyba że wstrzyknie biały lek).
## Krwawienie: czerwone brzegi ekranu pulsują jak serce (słabiej po maści). Presja: drżenie robi main.gd.
## Zmęczenie: co jakiś czas obraz na chwilę się rozmywa (bez wyjaśnienia).

const SPOTS := 14
const BLUR_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float px = 0.0;
void fragment() {
	vec2 st = SCREEN_PIXEL_SIZE * px;
	vec3 acc = vec3(0.0);
	float ws = 0.0;
	for (int x = -2; x <= 2; x++) {
		for (int y = -2; y <= 2; y++) {
			float w = 1.0 / (1.0 + float(x * x + y * y));
			acc += texture(screen_tex, SCREEN_UV + vec2(float(x), float(y)) * st).rgb * w;
			ws += w;
		}
	}
	COLOR = vec4(acc / ws, 1.0);
}
"""
var _seed := []
var _t := 0.0
var _st := {}
var _blur: ColorRect


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 7171
	for i in SPOTS:
		_seed.append({"p": Vector2(rng.randf(), rng.randf()), "r": rng.randf_range(0.6, 1.4), "ph": rng.randf() * TAU, "d": Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()})


func set_state(st: Dictionary) -> void:
	_st = st
	var bl := float(st.get("blur", 0.0))
	visible = float(st.get("fear", 0.0)) > 0.0 or bool(st.get("bleed", false)) or bl > 0.01 or float(st.get("scratch", 0.0)) > 0.0 \
		or float(st.get("lids", 0.0)) > 0.0 or float(st.get("dark", 0.0)) > 0.0 or float(st.get("needle", 0.0)) > 0.0 or int(st.get("band", 0)) > 0
	if bl > 0.01 and _blur == null:
		_blur = ColorRect.new()
		_blur.name = "Blur"
		_blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var sh := Shader.new()
		sh.code = BLUR_SHADER
		var m := ShaderMaterial.new()
		m.shader = sh
		_blur.material = m
		add_child(_blur)
		move_child(_blur, 0)
	if _blur != null:
		_blur.visible = bl > 0.01
		if _blur.visible:
			(_blur.material as ShaderMaterial).set_shader_parameter("px", bl * float(st.get("blurPx", 6.0)))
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
	# założony bandaż (autorka, 30 grudnia), bez słów: mały obrazek przy lewym brzegu; brudny ma plamy i trzeba go zmienić
	var bnd := int(_st.get("band", 0))
	if bnd > 0:
		var bx := Rect2(roundf(w * 0.012), roundf(h * 0.36), 48.0, 48.0)
		draw_texture_rect(Sprites.item_icon("bandaz", 32), bx, false, Color.WHITE if bnd == 1 else Color(0.62, 0.55, 0.58))
		if bnd == 2:
			for q in [Rect2(12, 21, 9, 6), Rect2(24, 27, 12, 6), Rect2(18, 30, 6, 6)]:
				draw_rect(Rect2(bx.position + q.position, q.size), Color(Pal.CZERWIEN_DETAL, 0.85))
	# zadrapanie pod koniec gry: krótki czerwony błysk na brzegach i trzy cienkie rysy
	var sc := float(_st.get("scratch", 0.0))
	if sc > 0.0:
		var ca := Color(Pal.CZERWIEN_DETAL, 0.45 * sc)
		var bd := minf(w, h) * 0.05
		draw_rect(Rect2(0, 0, w, bd), ca)
		draw_rect(Rect2(0, h - bd, w, bd), ca)
		draw_rect(Rect2(0, 0, bd, h), ca)
		draw_rect(Rect2(w - bd, 0, bd, h), ca)
		var x0 := w * 0.62
		var y0 := h * 0.30
		for i in 3:
			var off := Vector2(i * 18.0, i * 6.0)
			draw_line(Vector2(x0, y0) + off, Vector2(x0 + 90.0, y0 + 140.0) + off, Color(Pal.CZERWIEN_DETAL, 0.8 * sc), 3.0)
	var f := float(_st.get("fear", 0.0))
	if f > 0.0:
		var base := minf(w, h) * (0.03 + 0.22 * f)
		for s in _seed:
			var p: Vector2 = s.p * Vector2(w, h) + s.d * sin(_t * 0.4 + float(s.ph)) * 12.0
			var r: float = base * float(s.r) * (0.9 + 0.1 * sin(_t * 1.3 + float(s.ph)))
			draw_circle(p, r * 1.25, Color(0, 0, 0, 0.35 * f))
			draw_circle(p, r, Color(0, 0, 0, minf(1.0, 0.55 + 0.45 * f)))
		draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, 0.25 * f))
	# senność: powieki opadają (czarne pasy z góry i z dołu), chwilowe zaśnięcie i sen to ciemność
	var lk := float(_st.get("lids", 0.0))
	if lk > 0.0:
		var lh := h * 0.5 * lk
		draw_rect(Rect2(0, 0, w, lh), Color(0, 0, 0, 0.97))
		draw_rect(Rect2(0, h - lh, w, lh), Color(0, 0, 0, 0.97))
		for i in 4:
			var a := 0.5 * (1.0 - float(i) / 4.0)
			draw_rect(Rect2(0, lh + i * 4.0, w, 4.0), Color(0, 0, 0, a))
			draw_rect(Rect2(0, h - lh - (i + 1) * 4.0, w, 4.0), Color(0, 0, 0, a))
	var dk := float(_st.get("dark", 0.0))
	if dk > 0.0:
		draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, dk))
	# serum na sen (autorka, 19 grudnia): sekundowy zastrzyk w przedramię, potem ciemność snu
	var nd := float(_st.get("needle", 0.0))
	if nd > 0.0:
		draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, 0.45))
		var cy := h * 0.62
		# przedramię od dołu z lewej (rękaw munduru), dłoń w środku ekranu
		var a0 := Vector2(-40, h + 30)
		var a1 := Vector2(w * 0.24, cy + 70)
		var a2 := Vector2(w * 0.5, cy + 10)
		draw_line(a0, a1, Pal.SCIANA_3, 92.0)
		draw_line(a1, a2, Color("#8d8796"), 64.0)
		draw_line(a1 + Vector2(0, -22), a2 + Vector2(0, -22), Color("#a29cab"), 12.0)
		draw_circle(a2, 40.0, Color("#8d8796"))
		draw_rect(Rect2(a1.x - 12, a1.y - 50, 24, 100), Pal.TUSZ_2)
		var come := clampf(nd / 0.3, 0.0, 1.0)
		var push := clampf((nd - 0.3) / 0.55, 0.0, 1.0)
		var tip := a1.lerp(a2, 0.55) + Vector2(0, -24)
		draw_set_transform(tip, -0.45, Vector2.ONE)
		var off := (1.0 - come) * 90.0
		draw_line(Vector2(off - 4, 0), Vector2(off + 34, 0), Pal.KARTON_2, 2.0)
		var bx := off + 34.0
		draw_rect(Rect2(bx, -13, 130, 26), Color(Pal.KARTON_3, 0.35))
		var stop := bx + 8.0 + 112.0 * (1.0 - push)
		draw_rect(Rect2(bx, -11, stop - bx, 22), Pal.LAMPA)
		draw_rect(Rect2(bx, -13, 130, 26), Pal.KARTON, false, 2.0)
		draw_rect(Rect2(stop, -11, 8, 22), Pal.TUSZ_2)
		draw_rect(Rect2(stop + 8, -3, 140, 6), Pal.KARTON_2)
		draw_rect(Rect2(stop + 148, -16, 8, 32), Pal.KARTON)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if nd > 0.85:
			draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, (nd - 0.85) / 0.15))
