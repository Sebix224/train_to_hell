extends Node2D
## Scena 480×270 rysowana w SubViewport (port scene.js). Warstwy z własnym trybem mieszania
## zastępują globalCompositeOperation: MIX, ADD (lighter) i MUL (multiply).

## Dioda kasownika: czerwona nie dał sekundy życia, zielona dał, żółta wraca do domu (KEEP_COLOR: drobny detal).
const LED := {"red": Color("#d8454f"), "green": Color("#5ccf7c"), "yellow": Color("#e7cf55")}
const Art = preload("res://scenes/train/world_art.gd")
const Crowd = preload("res://scenes/train/crowd.gd")
const LifeFx = preload("res://scenes/train/life_fx.gd")

const W := 480
const H := 270
const SY := 34
const SH := 114
const FLOOR := {"x0": 48.0, "x1": 424.0, "y0": 222.0, "y1": 256.0}
const PET_Y := 252.0
const DEMON_POS := Vector2(402, 254)
const BEATS := [0.17, 0.46, 0.17, 0.27]
const VSIZE := {"szczur": [18, 8, 14], "gacek": [16, 8, 7], "wij": [22, 5, 16], "kruk": [18, 13, 9], "dzik": [34, 17, 7]}
const PALL := ["#ece6f3", "#b9b1c2", "#bc95f0", "#faf5ff", "#9961bf", "#693c87", "#c27bf2", "#2d1c38", "#c1c8e0", "#969cae", "#05060a", "#40434a"]
const PIDX := {"item": 0, "crit": 2, "meat": 4, "bad": 6, "good": 8, "void": 10, "energy": 2}
const PN := 200
const ON := 22

const VORTEX_SHADER := """
shader_type canvas_item;
uniform float T;
vec3 stop_c(int i) {
	if (i == 0) return vec3(6.0, 4.0, 14.0) / 255.0;
	if (i == 1) return vec3(34.0, 14.0, 66.0) / 255.0;
	if (i == 2) return vec3(26.0, 34.0, 92.0) / 255.0;
	if (i == 3) return vec3(104.0, 92.0, 170.0) / 255.0;
	if (i == 4) return vec3(172.0, 146.0, 238.0) / 255.0;
	return vec3(236.0, 230.0, 255.0) / 255.0;
}
void fragment() {
	vec2 px = floor(UV * vec2(240.0, 57.0));
	float dx = px.x - 120.0;
	float dy = (px.y - 28.5) * 2.1;
	float a = floor((atan(dy, dx) / 6.2831853 + 0.5) * 255.0);
	float r = min(255.0, floor(log(sqrt(dx * dx + dy * dy) + 1.0) * 46.0));
	float i1 = mod(a * 5.0 + r * 3.0 - T * 3.0, 256.0);
	float i2 = mod(r * 8.0 - T * 4.0, 256.0);
	float v = floor(sin(i1 / 256.0 * 6.2831853) * 63.0 + 0.5) + floor(sin(i2 / 256.0 * 6.2831853) * 63.0 + 0.5);
	float idx = floor((v + 128.0) / 8.0);
	if (r < 90.0) { idx = floor(idx * r / 90.0); }
	idx = mod(idx, 32.0);
	float t = idx / 31.0 * 5.0;
	int ai = int(floor(t));
	int bi = min(5, ai + 1);
	COLOR = vec4(mix(stop_c(ai), stop_c(bi), t - float(ai)), 1.0);
}
"""

var S: Node
var art
var crowd
var life
var v: Dictionary = {}
var ready_ok := false
var rnd := RandomNumberGenerator.new()

var layers := {}
var vortex: ColorRect
var vortex_mat: ShaderMaterial
var _ramp_mat: ShaderMaterial
var _ramp_world := ""

var time := 0.0
var cur_dt := 0.0
var scroll := 0.0
var speed := 0.0
var cur_world := ""
var target_world := ""
var fade := 0.0
var fade_dir := 0
var plat_shown := false
var plat_x := 480.0
## Prompt 10: ludzie na peronie (wysiadający idą w stronę miasta, wsiadający przychodzą od miasta)
var walkers: Array = []
# listy autorki (SWIATY.md): wygląd świata losowany przy każdej wizycie (Cond.world_look)
const WN := 48
var look: Dictionary = {}
var _look_key := ""
var wx := PackedFloat32Array()
var wy := PackedFloat32Array()
var flyers: Array = []
var storm_flash := 0.0
var door_open_t := {}
var flow_st := -1
const WALK_COATS := ["#3b3346", "#5a4a6e", "#6e6672", "#7a5a9a", "#a7adbd", "#2b2633", "#d6deec", "#4a3f5c"]
const WALK_SKIN := ["#e9cfc0", "#c99c84", "#8a5a44", "#5c3b2e"]
const WALK_HAIR := ["#1b1720", "#3a2a22", "#8c8794", "#e6e1ea", "#5a3b6e"]
var door_open := 0.0
var reduced := false
var shake_t := 0.0
var shake_mag := 0.0
var flash_t := 0.0
var flash_dur := 0.0
var flash_color := Color.WHITE
var beat_t := 0.0
var beat_idx := 0
var bump := 0
var black_lit := 0.0
var black_next := 1.0
var slit_dim := 0.0
var slit_next := 4.0
var sway := Vector2.ZERO
var lamp_a := [0.8, 0.8, 0.8, 0.8]
var lamp_t := [0.8, 0.8, 0.8, 0.8]
var bright := 1.0
var demon_amt := 0.0

var ox := PackedFloat32Array()
var oy := PackedFloat32Array()
var ot := PackedFloat32Array()

var p_x := PackedFloat32Array()
var p_y := PackedFloat32Array()
var p_vx := PackedFloat32Array()
var p_vy := PackedFloat32Array()
var p_l := PackedFloat32Array()
var p_c := PackedInt32Array()
var p_head := 0
var pcol: Array = []

# pupil
var pet_x := 24.0
var pet_goal := 24.0
var pet_state := "walk"
var pet_t := 0.0
var pet_idle := 0.0
var pet_flip := true
var pet_heart := 0.0

# 0.2: miejsca, niebo bez rytmu dnia, efekty konduktora
const ILL_TINT := {"burn": Color("#7a3a6e"), "pale": Color("#cfcbe0"), "fever": Color("#8e4a8e"), "sick": Color("#5e5a68")}
var still := false               # lobby: bez kołysania, migotania lamp i ruchu we wnętrzu
var v2: Dictionary = {}
var loc := "wagon"
var wagon_i := 0
var wagons_n := 1
var _last_place := ""
var sky_v2 := false
var sun_a := 0.0
var moon_a := 0.0
var sun_pos := Vector2(120, 60)
var moon_pos := Vector2(360, 66)
var sun_broken := false
var faint_a := 0.0
var ill_a := 0.0
var ill_kind := ""
var drone_t := 0.0
## Losowo leżący pomidor (jedyny czerwony przedmiot na podłodze): stały w obrębie stacji i wagonu.
var tomato_key := ""
var tomato_pos := Vector2(-1, -1)
var tomato_tex: Texture2D
## Podświetlenie pod kursorem: tylko rzeczy klikalne (stage_view ustawia trafienie z pick()).
var hover_hit: Dictionary = {}
## Energia życiowa z biletu: iskry od pasażera do kasownika (kursora). [{a, b, t, d}]
var sparks: Array = []
const SPARK_DUR := 0.5


func _ready() -> void:
	S = get_node("/root/Sprites")
	rnd.randomize()
	art = Art.new()
	art.build()
	crowd = Crowd.new()
	crowd.particles = spawn
	life = LifeFx.new()
	for c in PALL:
		pcol.append(Color(c))
	ox.resize(ON)
	oy.resize(ON)
	ot.resize(ON)
	for i in ON:
		ox[i] = rnd.randf() * W
		oy[i] = rnd.randf() * SH
		ot[i] = rnd.randf() * 6.0
	for arr in [p_x, p_y, p_vx, p_vy, p_l]:
		arr.resize(PN)
	p_c.resize(PN)
	_make_layer("out", CanvasItemMaterial.BLEND_MODE_MIX, _draw_out)
	_ramp_mat = ShaderMaterial.new()
	var rsh := Shader.new()
	rsh.code = art.RAMP_SHADER
	_ramp_mat.shader = rsh
	layers.out.material = _ramp_mat
	_make_layer("tint", CanvasItemMaterial.BLEND_MODE_MUL, _draw_tint)
	vortex = ColorRect.new()
	vortex.position = Vector2(0, SY)
	vortex.size = Vector2(W, SH)
	var sh := Shader.new()
	sh.code = VORTEX_SHADER
	vortex_mat = ShaderMaterial.new()
	vortex_mat.shader = sh
	vortex.material = vortex_mat
	vortex.visible = false
	vortex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vortex)
	_make_layer("out2", CanvasItemMaterial.BLEND_MODE_MIX, _draw_out2)
	layers.out2.material = _ramp_mat
	# czarny przystanek (lista autorki): fioletowe oczy na niebie, bez rampy kolorów świata
	_make_layer("eyes", CanvasItemMaterial.BLEND_MODE_MIX, _draw_sky_eyes)
	_make_layer("in", CanvasItemMaterial.BLEND_MODE_MIX, _draw_in)
	_make_layer("add1", CanvasItemMaterial.BLEND_MODE_ADD, _draw_add1)
	_make_layer("in2", CanvasItemMaterial.BLEND_MODE_MIX, _draw_in2)
	_make_layer("add2", CanvasItemMaterial.BLEND_MODE_ADD, _draw_add2)
	_make_layer("mul", CanvasItemMaterial.BLEND_MODE_MUL, _draw_mul)
	_make_layer("top", CanvasItemMaterial.BLEND_MODE_MIX, _draw_top)
	_make_layer("post", CanvasItemMaterial.BLEND_MODE_MIX, _draw_post)
	ready_ok = true


func _make_layer(id: String, mode: int, fn: Callable) -> void:
	var n := Node2D.new()
	var m := CanvasItemMaterial.new()
	m.blend_mode = mode
	n.material = m
	n.draw.connect(fn.bind(n))
	add_child(n)
	layers[id] = n


# ---------- API ----------


func frame(dt: float, view: Dictionary, workers: Dictionary) -> void:
	if not ready_ok or view.is_empty():
		return
	v = view
	var vv2 = v.get("v2")
	v2 = vv2 if typeof(vv2) == TYPE_DICTIONARY else {}
	var lk = v2.get("look")
	look = lk if typeof(lk) == TYPE_DICTIONARY else {}
	var key := str(look.hash())
	if key != _look_key:
		_look_key = key
		_look_reset()
	loc = String(v2.get("location", "wagon"))
	if not loc in ["wagon", "pokoj", "toaleta", "nowe", "cela"]:
		loc = "wagon"
	wagon_i = int(v2.get("wagon", 0))
	wagons_n = maxi(1, int(v2.get("wagons", 1)))
	var place := "%s%d" % [loc, wagon_i]
	if place != _last_place:
		if _last_place != "":
			# inny wagon albo miejsce: pasażerowie od razu na miejscach, bez wychodzenia drzwiami
			crowd.map.clear()
			crowd.first = true
		bn_fx.clear()
		_last_place = place
	dt = clampf(dt, 0.0, 0.1)
	cur_dt = dt
	time += dt
	_update(dt)
	life.update(dt, v, cur_world)
	if life.shake_req > 0.0:
		shake(life.shake_req)
		life.shake_req = 0.0
	if life.flash_req:
		flash(Color("#1c0b28"), 0.35)
		life.flash_req = false
	if loc == "wagon":
		crowd.sync(v.get("passengers", []), String(v.phase), workers)
	var vx: Array = []
	for m in v.get("vermin", []):
		vx.append(map_u(float(m.u)))
	if loc == "wagon":
		crowd.update(dt, {"phase": String(v.phase), "speed": speed, "beat_idx": beat_idx, "reduced": reduced, "demon": float(v.get("demon", 0.0)), "vermin_x": vx})
	if loc == "wagon" and not still:
		_update_pet(dt)
	if loc == "wagon":
		_update_tomato()
	_step_outside_fx(dt)
	_step_look(dt)
	_step_bn_fx(dt)
	for id in ["in", "add1", "in2", "add2", "mul", "top"]:
		layers[id].position = sway
	for id in layers:
		layers[id].queue_redraw()
	vortex.visible = String(v.phase) == "tunnel"
	if vortex.visible:
		vortex_mat.set_shader_parameter("T", floorf(time * (10.0 if reduced else 70.0)))


func map_u(u: float) -> float:
	return FLOOR.x0 + (FLOOR.x1 - FLOOR.x0) * u


func map_v(vv: float) -> float:
	return FLOOR.y0 + (FLOOR.y1 - FLOOR.y0) * vv


func floor_to_logical(u: float, vv: float) -> Vector2:
	return Vector2(map_u(u), map_v(vv))


func shake(mag: float) -> void:
	shake_mag = maxf(shake_mag * 0.5 if shake_t > 0.0 else 0.0, mag if mag > 0.0 else 3.0)
	shake_t = 0.3


func flash(color: Color, sec: float) -> void:
	flash_color = color
	flash_dur = maxf(0.03, sec)
	flash_t = flash_dur


func burst(p: Vector2, kind: String) -> void:
	if reduced:
		spawn(p.x, p.y, 3, kind, 30)
		return
	var n := 18 if kind == "crit" else (7 if kind == "item" else 11)
	spawn(p.x, p.y, n, kind, 105 if kind == "crit" else 62)


func spawn(x: float, y: float, n: int, kind: String, spd: float) -> void:
	var base: int = PIDX.get(kind, 0)
	for i in n:
		var j := p_head
		p_head = (p_head + 1) % PN
		var a := rnd.randf() * TAU
		var s := (spd if spd > 0.0 else 60.0) * (0.35 + rnd.randf())
		p_x[j] = x
		p_y[j] = y
		p_vx[j] = cos(a) * s
		p_vy[j] = sin(a) * s - 22.0
		p_l[j] = 0.3 + rnd.randf() * 0.45
		p_c[j] = base + (1 if rnd.randf() < 0.5 else 0)


## Trafienie w kolejności (EXPANSION.md §9): kid, flyer, drunk/fight, ticket, stow, need, vermin, loot, pet, window, car.
func pick(p: Vector2) -> Dictionary:
	if v.is_empty():
		return {"type": "car"}
	if loc == "pokoj":
		return _pick_room(p)
	if loc == "toaleta":
		return _pick_toilet(p)
	if loc == "nowe":
		var th := _pick_pickup(p, false)
		if not th.is_empty():
			return th
		# bez podpowiedzi: nic się nie podświetla (zapiski odkrywa się samemu)
		if Art.NEW_TABLE.has_point(p) and Cond.wish_ok():
			return {"type": "table"}
		return _pick_new_door(p)
	if loc == "cela":
		for i in _cells().size():
			if _cell_rect(i).has_point(p) and not _cells()[i].is_empty():
				return {"type": "cell", "id": _cells()[i].id}
		return _pick_new_door(p)
	var kid: int = life.pick_kid(p)
	if kid >= 0:
		return {"type": "kid", "id": kid}
	var fl: int = life.pick_flyer(p)
	if fl >= 0:
		return {"type": "flyer", "id": fl}
	var bag: int = crowd.pick_bag(p)
	if bag >= 0:
		return {"type": "lady_bag", "id": bag}
	var ex: int = crowd.pick_exclaim(p)
	if ex >= 0:
		return {"type": "exclaim", "id": ex}
	var inc: Dictionary = crowd.pick_incident(p)
	if not inc.is_empty():
		return inc
	var tk: int = crowd.pick_ticket(p)
	if tk >= 0:
		return {"type": "ticket", "id": tk}
	var sw: int = crowd.pick_stow(p)
	if sw >= 0:
		return {"type": "stow", "id": sw}
	var nid: int = crowd.pick_need(p)
	if nid >= 0:
		return {"type": "need", "id": nid}
	var best = null
	var best_d := 1e9
	for m in v.get("vermin", []):
		var b := _vermin_box(m)
		var hw := maxf(13.0, b.size.x / 2.0 + 5.0)
		var hh := maxf(11.0, b.size.y / 2.0 + 6.0)
		var cy := b.position.y - b.size.y / 2.0
		var dx := absf(p.x - b.position.x)
		var dy := absf(p.y - cy)
		if dx <= hw and dy <= hh and dx + dy < best_d:
			best_d = dx + dy
			best = m
	if best != null:
		return {"type": "vermin", "id": int(best.id)}
	var pk := _pick_pickup(p, false)
	if not pk.is_empty():
		return pk
	var loot: Array = v.get("loot", [])
	for i in range(loot.size() - 1, -1, -1):
		var x := map_u(float(loot[i].u))
		var y := map_v(float(loot[i].v)) - 8.0
		if absf(p.x - x) <= 13 and absf(p.y - y) <= 13:
			return {"type": "loot", "id": int(loot[i].id)}
	if v.get("pet") != null and absf(p.x - pet_x) <= 18 and p.y >= PET_Y - 24 and p.y <= PET_Y + 4:
		return {"type": "pet"}
	var wi: int = life.pick_window(p)
	if wi >= 0:
		return {"type": "window", "id": wi}
	var door := _pick_door(p, door_open < 0.3)
	if not door.is_empty():
		return door
	return {"type": "car"}


func hover(p: Vector2) -> int:
	return crowd.hover(p)


# ---------- aktualizacja ----------


func _update(dt: float) -> void:
	reduced = bool(v.get("reduced", false))
	var phase := String(v.phase)
	var stopped := phase in ["stop", "black", "demon"]
	var wid := String(v.get("worldId", "mosiadz"))
	if cur_world == "":
		cur_world = wid
		target_world = wid
		if stopped:
			plat_shown = true
			plat_x = 0.0
	if wid != target_world:
		target_world = wid
		fade_dir = 1
	if fade_dir == 1:
		fade += dt / 0.28
		if fade >= 1.0:
			fade = 1.0
			fade_dir = -1
			cur_world = target_world
			if not stopped:
				plat_shown = false
	elif fade_dir == -1:
		fade -= dt / 0.34
		if fade <= 0.0:
			fade = 0.0
			fade_dir = 0

	var travel_t := float(v.get("travelT", 0.0))
	var target := 1.0
	if stopped:
		target = 0.0
	elif phase == "tunnel":
		target = 2.2
	elif travel_t < 0.06:
		target = 0.3 + travel_t * 11.0
	elif travel_t > 0.93:
		target = 0.34 + (1.0 - travel_t) * 9.0
	speed += (target - speed) * minf(1.0, dt * 2.3)
	if speed < 0.003 and target == 0.0:
		speed = 0.0
	scroll += speed * dt * (45.0 if reduced else 150.0) * (1.35 if String(v.get("omen", "")) == "pospiech" else 1.0)

	if stopped:
		if not plat_shown:
			plat_shown = true
			plat_x = 0.0 if reduced else 480.0
		plat_x += (0.0 - plat_x) * minf(1.0, dt * 3.1)
		if absf(plat_x) < 0.6:
			plat_x = 0.0
	elif plat_shown:
		plat_x -= dt * 90.0 + speed * dt * 300.0
		if plat_x < -490.0:
			plat_shown = false

	_update_walkers(dt, phase)

	var want_open := 1.0 if phase in ["stop", "black"] else 0.0
	door_open += (want_open - door_open) * minf(1.0, dt * 3.5)

	bump = 0
	if speed > 0.25 and not reduced:
		beat_t += dt * (0.55 + speed * 0.45)
		if beat_t > BEATS[beat_idx & 3]:
			beat_t = 0.0
			beat_idx += 1
		if beat_t < 0.045:
			bump = 1
	if still:
		bump = 0
	sway = Vector2(0, bump)
	if not reduced and speed > 0.2:
		var sw := sin(time * 1.3) * speed
		sway.x = 1 if sw > 0.72 else (-1 if sw < -0.72 else 0)
	if shake_t > 0.0:
		shake_t -= dt
		if not reduced:
			var m := shake_mag * maxf(0.0, shake_t / 0.3)
			sway.x += roundi((rnd.randf() - 0.5) * 2.0 * m)
			sway.y += roundi((rnd.randf() - 0.5) * 2.0 * m)

	faint_a = clampf(float(v2.get("faint", 0.0)), 0.0, 1.0)
	ill_a = move_toward(ill_a, clampf(float(v2.get("ill", 0.0)), 0.0, 1.0), dt * 0.8)
	ill_kind = S.ill_kind(String(v2.get("illness", "")))
	drone_t = clampf(float(v2.get("drone", 0.0)), 0.0, 1.0)
	if ill_kind == "sick" and ill_a > 0.15 and not reduced and not still:
		# zawroty głowy: wolne bujanie obrazu
		sway.x += roundi(sin(time * 0.9) * ill_a * 2.2)
		sway.y += roundi(sin(time * 0.63 + 1.0) * ill_a * 1.4)
	if still:
		sway = Vector2.ZERO
		shake_t = 0.0
	var dim := bool(v.get("dim", false))
	for i in 4:
		if rnd.randf() < (0.08 if dim else 0.02):
			lamp_t[i] = (0.1 + rnd.randf() * 0.4) if dim else (0.55 + rnd.randf() * 0.3)
		elif rnd.randf() < 0.12:
			lamp_t[i] = 0.35 if dim else 0.9
		lamp_a[i] += (lamp_t[i] - lamp_a[i]) * minf(1.0, dt * (2.0 if reduced else 20.0))
		if still:
			lamp_a[i] = 0.82

	if phase == "black":
		black_next -= dt
		if black_next <= 0.0:
			black_next = 0.4 + rnd.randf() * 1.8
			black_lit = 0.0 if reduced else 0.07 + rnd.randf() * 0.09
	if black_lit > 0.0:
		black_lit -= dt
	slit_next -= dt
	if slit_next <= 0.0:
		slit_next = 3.0 + rnd.randf() * 9.0
		slit_dim = 0.5
	if slit_dim > 0.0:
		slit_dim -= dt
	demon_amt = float(v.get("demon", 0.0))

	var w: Dictionary = art.world(cur_world)
	var def: Dictionary = w.def
	var rk := cur_world
	if art.RAMPS.has(String(look.get("colors", ""))):
		rk = String(look.colors)
	if _ramp_mat != null and _ramp_world != rk:
		_ramp_world = rk
		_ramp_mat.set_shader_parameter("ramp", art.ramp_tex(rk))
	var b := _sky_update(dt, def)
	bright = float(def.minB) + (float(def.maxB) - float(def.minB)) * b
	if phase == "tunnel":
		bright = 0.5


func _update_pet(dt: float) -> void:
	var p = v.get("pet")
	if p == null:
		return
	var mood := String(p.get("mood", "idle"))
	if demon_amt > 0.3:
		mood = "alert"
	pet_t += dt
	var verm: Array = v.get("vermin", [])
	match mood:
		"hunt":
			pet_state = "run"
			pet_idle = 0.0
			if verm.size() > 0:
				pet_goal = clampf(map_u(float(verm[0].u)), 16.0, 420.0)
			var d := pet_goal - pet_x
			if absf(d) > 4.0:
				pet_x += signf(d) * minf(absf(d), 84.0 * dt)
				pet_flip = d > 0.0
		"alert":
			pet_state = "alert"
			pet_idle = 0.0
			pet_flip = true
		"happy":
			pet_state = "happy"
			pet_idle = 0.0
		_:
			pet_idle += dt
			if pet_state in ["run", "alert", "happy"]:
				pet_state = "walk"
				pet_goal = rnd.randf_range(16.0, 120.0)
			if pet_state == "walk":
				var d2 := pet_goal - pet_x
				if absf(d2) < 1.5:
					pet_state = "sit"
					pet_t = 0.0
				else:
					pet_x += signf(d2) * minf(absf(d2), 22.0 * dt)
					pet_flip = d2 > 0.0
			elif pet_state == "sit":
				if pet_idle > 16.0:
					pet_state = "sleep"
					pet_t = 0.0
				elif pet_t > rnd.randf_range(3.0, 7.0):
					pet_state = "walk"
					pet_goal = rnd.randf_range(16.0, 130.0)
			elif pet_state == "sleep":
				if pet_t > 14.0:
					pet_state = "walk"
					pet_idle = 0.0
					pet_goal = rnd.randf_range(16.0, 130.0)


func _step_outside_fx(dt: float) -> void:
	var kind := String(art.world(cur_world).def.fx)
	var drift := speed * 90.0 * dt
	for i in ON:
		ot[i] += dt
		match kind:
			"steam":
				oy[i] -= 16.0 * dt
				ox[i] -= drift * 0.3 + 5.0 * dt
				if oy[i] < -6.0:
					oy[i] = 60.0 + rnd.randf() * 30.0
					ox[i] = rnd.randf() * W
			"ash":
				oy[i] -= 9.0 * dt
				ox[i] -= drift * 0.5 + 3.0 * dt
				if oy[i] < 0.0:
					oy[i] = SH - 10.0
					ox[i] = rnd.randf() * W
			"embers":
				oy[i] -= 22.0 * dt
				ox[i] += sin(ot[i] * 3.0 + i) * 12.0 * dt - drift * 0.4
				if oy[i] < 0.0:
					oy[i] = SH - 8.0
					ox[i] = rnd.randf() * W
			_:
				ox[i] -= drift * 0.35
		if ox[i] < -8.0:
			ox[i] += W + 16.0
		if ox[i] > W + 8.0:
			ox[i] -= W + 16.0


# ---------- rysowanie warstw ----------


func _draw_world_layer(ci: CanvasItem, t: Texture2D, off: float, mod := Color.WHITE) -> void:
	var x := -floorf(fmod(off, 480.0))
	if x > 0.0:
		x -= 480.0
	ci.draw_texture(t, Vector2(x, SY), mod)
	ci.draw_texture(t, Vector2(x + 480.0, SY), mod)


func _draw_out(ci: CanvasItem) -> void:
	ci.draw_rect(Rect2(0, 0, W, H), Color("#060606"))
	if v.is_empty() or String(v.phase) == "tunnel":
		return
	var w: Dictionary = art.world(cur_world)
	var b := bright
	ci.draw_texture_rect(w.skyN, Rect2(0, SY, W, SH), false)
	if b > 0.01:
		ci.draw_texture_rect(w.skyD, Rect2(0, SY, W, SH), false, Color(1, 1, 1, b))
	if b < 0.6:
		ci.draw_texture(w.stars, Vector2(0, SY), Color(1, 1, 1, 1.0 - b / 0.6))
	if sky_v2:
		var ss := String(look.get("sunShape", ""))
		if String(w.def.sun) != "" and sun_a > 0.01:
			if ss != "" and not sun_broken:
				ci.draw_texture(art.orb(ss, String(w.def.sun), 11), (sun_pos - Vector2(12, 12)).round(), Color(1, 1, 1, sun_a))
			else:
				_draw_sun(ci, w, sun_pos, sun_a)
		var ms := String(look.get("moonShape", ""))
		if w.moon != null and moon_a > 0.01:
			var mt: Texture2D = art.orb(ms, String(w.def.moon), 7) if ms != "" else w.moon
			ci.draw_texture(mt, (moon_pos - Vector2(8, 8)).round(), Color(1, 1, 1, moon_a))
	else:
		var day_t := float(v.get("dayT", 0.0))
		var sun_p := (day_t - 0.25) * 2.0
		if String(w.def.sun) != "" and sun_p > -0.1 and sun_p < 1.1:
			_draw_sun(ci, w, Vector2(int(42 + 410 * sun_p), int(SY + 88 - sin(clampf(sun_p, 0.0, 1.0) * PI) * 66)), 1.0)
		var moon_p := (fmod(day_t + 0.5, 1.0) - 0.25) * 2.0
		if w.moon != null and moon_p > -0.1 and moon_p < 1.1:
			ci.draw_texture(w.moon, Vector2(int(30 + 410 * moon_p), int(SY + 70 - sin(clampf(moon_p, 0.0, 1.0) * PI) * 58)))
	_draw_clouds(ci)
	_draw_world_layer(ci, w.far, scroll * 0.12)
	_draw_flyers(ci)
	_draw_world_layer(ci, w.mid, scroll * 0.38)


func _draw_tint(ci: CanvasItem) -> void:
	if v.is_empty() or String(v.phase) == "tunnel":
		return
	var night := 1.0 - bright
	if night > 0.02:
		var w: Dictionary = art.world(cur_world)
		ci.draw_rect(Rect2(0, SY, W, SH), Color.WHITE.lerp(w.tint, night * 0.86))


func _draw_out2(ci: CanvasItem) -> void:
	if v.is_empty():
		return
	if String(v.phase) != "tunnel":
		var w: Dictionary = art.world(cur_world)
		var night := 1.0 - bright
		if night > 0.02:
			_draw_world_layer(ci, w.lights, scroll * 0.38, Color(1, 1, 1, night))
		_draw_outside_fx(ci, String(w.def.fx))
		_draw_weather(ci)
		_draw_world_layer(ci, w.near, scroll * 1.4)
		if plat_shown:
			ci.draw_texture(art.platform(cur_world, String(v.get("stopName", ""))), Vector2(roundf(plat_x), SY))
			_draw_doors(ci)
			_draw_walkers(ci)
		if loc == "wagon":
			life.draw_out2(ci)
			_draw_omen(ci)
		_draw_drone(ci)
	if fade > 0.0:
		ci.draw_rect(Rect2(0, SY, W, SH), Color(0.008, 0.012, 0.012, minf(1.0, fade)))


func _draw_outside_fx(ci: CanvasItem, kind: String) -> void:
	for i in ON:
		var x := int(ox[i])
		var y := int(SY + oy[i])
		match kind:
			"steam":
				var lift := 1.0 - oy[i] / 90.0
				var c := Color("#e9e4ef")
				c.a = clampf(0.5 - lift * 0.3, 0.0, 1.0)
				var r := 2 + int(lift * 5.0)
				ci.draw_rect(Rect2(x - r, y - (r >> 1), r * 2, r), c)
				ci.draw_rect(Rect2(x - (r >> 1), y - r, r, r * 2), c)
			"eyes":
				if sin(ot[i] * 0.8 + i * 1.7) > 0.84 and i % 2 == 0:
					var ey := SY + 64 + (i * 7) % 34
					ci.draw_rect(Rect2(x, ey, 1, 1), Color("#ebe8ef"))
					ci.draw_rect(Rect2(x + 4, ey, 1, 1), Color("#ebe8ef"))
			"glint":
				if sin(ot[i] * 2.2 + i * 2.1) > 0.8:
					var gy := SY + (i * 13) % 80
					ci.draw_rect(Rect2(x, gy - 2, 1, 5), Color.WHITE)
					ci.draw_rect(Rect2(x - 2, gy, 5, 1), Color.WHITE)
			"ash":
				ci.draw_rect(Rect2(x, y, 1 + (i % 2), 1), Color("#252426"))
			"embers":
				ci.draw_rect(Rect2(x, y, 1, 1 + (i % 2)), Color("#c293ff") if i % 3 else Color("#d1adff"))


## Omen podróży (autorka, 18 grudnia: widoczny delikatnie, bez nazwy). Rysowany na szybach czterech okien wagonu:
## mgła = szara mgiełka i dwa wolne pasma, zima = szron w rogach, pęknięcie = pęknięta szyba w jednym oknie.
func _draw_omen(ci: CanvasItem) -> void:
	var om := String(v.get("omen", ""))
	if om != "mgla" and om != "zima" and om != "peknienie":
		return
	var cw: Array = Art.CENTERS
	var ww: int = Art.WIN_W
	for i in cw.size():
		var x0: int = int(cw[i]) - ww / 2
		match om:
			"mgla":
				ci.draw_rect(Rect2(x0, SY, ww, SH), Color(0.7, 0.7, 0.76, 0.2))
				for b in 2:
					var yb := SY + 28 + b * 38 + (0.0 if reduced else sin(time * 0.25 + i * 1.7 + b) * 7.0)
					ci.draw_rect(Rect2(x0, roundf(yb), ww, 9), Color(0.78, 0.78, 0.84, 0.12))
					ci.draw_rect(Rect2(x0, roundf(yb) + 2, ww, 5), Color(0.8, 0.8, 0.86, 0.1))
			"zima":
				# rogi widocznej szyby (boki zasłaniają zasłony, górę falbana)
				for c in 4:
					var fx := x0 + 8 if c % 2 == 0 else x0 + ww - 9
					var fy := SY + 7 if c < 2 else SY + SH - 1
					var sx := 1 if c % 2 == 0 else -1
					var sy := 1 if c < 2 else -1
					for dy in 20:
						for dx in 20 - dy:
							var h := _omen_hash(i * 977 + c * 131 + dx * 17 + dy * 29)
							if h < 0.9 - float(dx + dy) / 21.0:
								ci.draw_rect(Rect2(fx + dx * sx, fy + dy * sy, 1, 1), Color(0.86, 0.92, 0.98, 0.45 + 0.35 * h))
	if om == "peknienie":
		var j := int(v.get("journey", 1))
		var wi := j % cw.size()
		var x0: int = int(cw[wi]) - ww / 2
		var o := Vector2(x0 + 22 + (j * 13) % 40, SY + 30 + (j * 7) % 40)
		for r in 6:
			var p := o
			var ang := float(r) * TAU / 6.0 + _omen_hash(j * 31 + r) * 0.8
			for seg in 4:
				var ln := 4.0 + _omen_hash(j * 53 + r * 7 + seg) * 7.0
				ang += (_omen_hash(j * 71 + r * 11 + seg) - 0.5) * 0.9
				var q := p + Vector2(cos(ang), sin(ang)) * ln
				var steps := int(ceil(ln))
				for k in steps + 1:
					var pt := p.lerp(q, float(k) / float(maxi(1, steps)))
					var px := clampf(roundf(pt.x), x0, x0 + ww - 1)
					var py := clampf(roundf(pt.y), SY, SY + SH - 1)
					ci.draw_rect(Rect2(px + 1, py + 1, 1, 1), Color(0, 0, 0, 0.22))
					ci.draw_rect(Rect2(px, py, 1, 1), Color(0.92, 0.94, 1.0, 0.62 - 0.1 * seg))
				p = q
		ci.draw_rect(Rect2(o.x - 1, o.y - 1, 3, 3), Color(0.95, 0.96, 1.0, 0.5))


func _omen_hash(n: int) -> float:
	var x := (n * 374761393 + 668265263) & 0x7fffffff
	x = ((x ^ (x >> 13)) * 1274126177) & 0x7fffffff
	return float(x % 10000) / 10000.0


func _draw_in(ci: CanvasItem) -> void:
	if v.is_empty():
		return
	if loc == "pokoj":
		_draw_room(ci)
		return
	if loc == "toaleta":
		_draw_toilet(ci)
		return
	if loc == "nowe":
		_draw_new(ci)
		return
	if loc == "cela":
		_draw_cell(ci)
		return
	ci.draw_texture(art.interior, Vector2.ZERO)
	var off := floori(fmod(scroll * 1.8, 18.0))
	var x := -off
	while x < W:
		ci.draw_rect(Rect2(x, 264, 7, 5), Color("#29272a"))
		x += 18
	ci.draw_rect(Rect2(0, 263, W, 1), Color("#5c5a5e"))
	var open := roundi(door_open * 28.0)
	if open > 0:
		ci.draw_rect(Rect2(8, 38, 30, 174), Color("#060606"))
		var acc: Color = art.world(cur_world).accent
		acc.a = 0.28 + 0.32 * bright
		ci.draw_rect(Rect2(10, 42, open, 170), acc)
	var dw := 30 - open
	if dw > 0:
		ci.draw_texture_rect_region(art.door_tex, Rect2(8, 38, dw, 174), Rect2(open, 0, dw, 174))
	_draw_plaques(ci)
	life.draw_in(ci)


func _draw_add1(ci: CanvasItem) -> void:
	if v.is_empty():
		return
	if loc == "wagon" and bright > 0.05 and String(v.phase) != "tunnel":
		ci.draw_texture(art.spill, Vector2(0, 208), Color(1, 1, 1, bright * 0.09))
	if loc == "pokoj" and bright > 0.05 and String(v.phase) != "tunnel":
		ci.draw_texture_rect(art.spill, Rect2(Art.ROOM_WIN.position.x - 40, 208, 220, 56), false, Color(1, 1, 1, bright * 0.08))
	if not _door_dest(1).is_empty() and not (slit_dim > 0.0 and not reduced and not still):
		var pulse := 0.55 + (0.0 if still else sin(time * 2.1) * 0.18) + float(v.get("tension", 0.0)) * 0.3
		ci.draw_texture(art.slit_glow, Vector2(443, 24), Color(1, 1, 1, minf(1.0, pulse)))


func _draw_in2(ci: CanvasItem) -> void:
	if v.is_empty():
		return
	if loc != "wagon":
		_draw_place_lamps(ci)
		return
	for i in 4:
		var xc: int = Art.CENTERS[i]
		var a: float = lamp_a[i]
		ci.draw_rect(Rect2(xc - 13, 8, 26, 2), Color("#29272b"))
		ci.draw_rect(Rect2(xc - 11, 10, 22, 4), Color("#eedeff") if a > 0.4 else Color("#5f526a"))
		ci.draw_rect(Rect2(xc - 9, 11, 18, 1), Color("#faf5ff") if a > 0.7 else Color("#8b74a8"))
	var ctx := _crowd_ctx()
	for e in crowd.seated():
		crowd.draw_pax(ci, e, ctx)
	# stoliki przed osobą siedzącą za stolikiem
	ci.draw_texture(art.table_fore, Vector2.ZERO)
	crowd.draw_bags(ci, reduced)
	_draw_table_screen(ci)
	crowd.draw_shimmer(ci)
	# aktorzy na podłodze posortowani po wysokości stóp
	var items: Array = []
	for l in v.get("loot", []):
		items.append([map_v(float(l.v)), 0, l])
	if v.get("pet") != null:
		items.append([PET_Y, 1, null])
	if tomato_pos.x >= 0.0:
		items.append([tomato_pos.y, 6, null])
	for pu in _pickups(false):
		items.append([map_v(float(pu.get("v", 0.5))), 7, pu])
	for m in v.get("vermin", []):
		items.append([map_v(float(m.v)), 2, m])
	for e in crowd.walkers():
		items.append([crowd.foot_y(e), 3, e])
	for k in life.kids():
		items.append([life.kid_feet(k), 4, k])
	items.sort_custom(func(a, b): return a[0] < b[0])
	for it in items:
		match it[1]:
			0:
				_draw_loot(ci, it[2])
			1:
				_draw_pet(ci)
			2:
				_draw_vermin(ci, it[2])
			3:
				crowd.draw_pax(ci, it[2], ctx)
			4:
				life.draw_kid(ci, it[2], art.shadow_s)
			6:
				_draw_tomato(ci)
			7:
				if String(it[2].get("kind", "note")) == "flower":
					_draw_flower_at(ci, _pickup_pos(it[2], false), float(it[2].get("id", 0)))
				elif String(it[2].get("kind", "note")) == "journal":
					_draw_journal_at(ci, _pickup_pos(it[2], false))
				elif String(it[2].get("kind", "note")) == "banknote":
					_draw_banknote_at(ci, _pickup_pos(it[2], false), float(it[2].get("id", 0)), it[2].get("bn", {}))
				else:
					_draw_note_at(ci, _pickup_pos(it[2], false), float(it[2].get("id", 0)))
	_draw_bn_fx(ci)
	crowd.draw_bubbles(ci, art.need_bubble, reduced)
	crowd.draw_flags(ci, life.icons, reduced)
	_draw_punch(ci)
	life.draw_air(ci)
	_draw_hover(ci)


## Pomidor leży mniej więcej na co trzeciej stacji, w losowym miejscu podłogi (ziarno: stacja i wagon).
func _update_tomato() -> void:
	var st := 0
	var r = Game.get("run")
	if v.has("station"):
		st = int(v.station)
	elif typeof(r) == TYPE_DICTIONARY:
		st = int(r.get("station", 0))
	var key := "%d:%d" % [st, wagon_i]
	if key == tomato_key:
		return
	tomato_key = key
	var g := RandomNumberGenerator.new()
	g.seed = hash(key + ":pomidor")
	if g.randf() < 0.35:
		tomato_pos = Vector2(roundf(g.randf_range(FLOOR.x0 + 14.0, FLOOR.x1 - 14.0)), roundf(g.randf_range(FLOOR.y0 + 8.0, FLOOR.y1 - 4.0)))
	else:
		tomato_pos = Vector2(-1, -1)


func _tomato_texture() -> Texture2D:
	if tomato_tex != null:
		return tomato_tex
	# 7×6 px: czerwony owoc z ciemniejszym cieniem, blikiem i ciemną szypułką (bez zieleni)
	var rows := [
		"..ss...",
		".rrsrr.",
		"rrhrrrr",
		"rhrrrrd",
		"rrrrrdd",
		".rrddd.",
	]
	var cols := {"r": Pal.CZERWIEN_DETAL, "d": Pal.CZERWIEN_DETAL.darkened(0.35), "h": Color("#e8a0a4"), "s": Color("#2b2333")}
	var img := Image.create(7, 6, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if cols.has(ch):
				img.set_pixel(x, y, cols[ch])
	tomato_tex = ImageTexture.create_from_image(img)
	return tomato_tex


func _draw_tomato(ci: CanvasItem) -> void:
	var p := tomato_pos
	ci.draw_texture(art.shadow_s, Vector2(p.x - 4, p.y - 1), Color(1, 1, 1, 0.6))
	ci.draw_texture(_tomato_texture(), Vector2(p.x - 3, p.y - 6))


func _crowd_ctx() -> Dictionary:
	return {"phase": String(v.phase), "speed": speed, "beat_idx": beat_idx, "reduced": reduced, "demon": demon_amt}


func _draw_add2(ci: CanvasItem) -> void:
	if v.is_empty():
		return
	_draw_sparks(ci)
	if loc != "wagon":
		_draw_place_glow(ci)
		return
	var base := 1.05 if String(v.phase) == "stop" else 0.92
	for i in 4:
		var a: float = minf(1.0, lamp_a[i] * base * (1.0 - demon_amt * 0.55))
		ci.draw_texture(art.glow, Vector2(Art.CENTERS[i] - 75, 12), Color(1, 1, 1, a))


func _draw_mul(ci: CanvasItem) -> void:
	if demon_amt < 0.01:
		return
	ci.draw_rect(Rect2(-4, -4, W + 8, H + 8), Color.WHITE.lerp(Color("#5e4290"), minf(1.0, demon_amt) * 0.82))


func _draw_top(ci: CanvasItem) -> void:
	if v.is_empty():
		return
	if demon_amt >= 0.01 and loc == "wagon":
		var tension := float(v.get("tension", 0.0))
		var mood := "angry" if tension > 0.8 else ("grin" if tension > 0.45 else "calm")
		var outfit := "suit"
		if Game.run != null and Game.run.get("demon") != null:
			outfit = str(Game.run.demon.get("outfit", "suit"))
		var spr: Texture2D = S.demon_full(mood, outfit)
		var slide := roundi((1.0 - demon_amt) * 24.0)
		var a := demon_amt if reduced else ceilf(demon_amt * 5.0) / 5.0
		ci.draw_texture(art.shadow_l, Vector2(DEMON_POS.x - 18, DEMON_POS.y - 3), Color(1, 1, 1, a))
		ci.draw_texture(spr, Vector2(DEMON_POS.x - (S.DEMON_W >> 1) + slide, DEMON_POS.y - S.DEMON_H), Color(1, 1, 1, a))
	if loc == "wagon" and bool(v.get("v2", {}).get("ghost", false)):
		if bool(v.get("v2", {}).get("ghostClear", false)):
			_draw_ghost_clear(ci)
		else:
			_draw_ghost(ci)
	life.draw_top(ci)
	var bo := float(v.get("blackout", 0.0))
	if bo >= 0.01:
		var lit := black_lit > 0.0
		var strength := bo * 0.34 if lit else bo * 0.9
		ci.draw_rect(Rect2(-4, -4, W + 8, H + 8), Color(0.024, 0.04, 0.055, strength))
		if bo > 0.55 and not lit and loc == "wagon":
			crowd.draw_silhouettes(ci, _crowd_ctx())


func _draw_post(ci: CanvasItem) -> void:
	if v.is_empty():
		return
	var vg := 0.3 + float(v.get("tension", 0.0)) * 0.65
	ci.draw_texture(art.vignette, Vector2.ZERO, Color(1, 1, 1, minf(1.0, vg)))
	var dt := cur_dt
	for i in PN:
		if p_l[i] <= 0.0:
			continue
		p_l[i] -= dt
		p_vy[i] += 150.0 * dt
		p_x[i] += p_vx[i] * dt
		p_y[i] += p_vy[i] * dt
		var s := 2 if p_l[i] > 0.2 else 1
		ci.draw_rect(Rect2(int(p_x[i]), int(p_y[i]), s, s), pcol[p_c[i]])
	_draw_condition(ci)
	if flash_t > 0.0:
		flash_t -= dt
		var c := flash_color
		c.a = maxf(0.0, flash_t / flash_dur) * (0.2 if reduced else 0.75)
		ci.draw_rect(Rect2(0, 0, W, H), c)


## Życie 0 (odpowiedź autorki): duch starszego konduktora. Niewyraźny, półprzezroczysty, bez widocznego munduru
## (wyraźniejszy dopiero przy późniejszym, jedynym pojawieniu się). Widzi go tylko gracz.
func _draw_ghost(ci: CanvasItem) -> void:
	var col := Pal.DUCH
	var bob := 0.0 if reduced else sin(time * 1.3) * 1.5
	var base := Vector2(92.0, 250.0 + bob)
	var flick := 1.0 if reduced else 0.85 + 0.15 * sin(time * 7.0) * sin(time * 2.3)
	# kilka przesuniętych kopii daje rozmycie
	var offs := [Vector2(0, 0), Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(-1, 2), Vector2(1, -1)]
	for i in offs.size():
		var o: Vector2 = offs[i] * (1.0 if reduced else 1.0 + 0.4 * sin(time * 1.9 + i))
		var a := (0.2 if i == 0 else 0.07) * flick
		var c := Color(col, a)
		var b := base + o
		# głowa, ramiona, długa, rozmyta sylwetka zwężająca się ku dołowi (bez nóg)
		ci.draw_circle(b + Vector2(0, -60), 7.0, c)
		var body := PackedVector2Array([b + Vector2(-5, -53), b + Vector2(5, -53), b + Vector2(13, -45), b + Vector2(11, -20), b + Vector2(7, 0), b + Vector2(-7, 0), b + Vector2(-11, -20), b + Vector2(-13, -45)])
		ci.draw_colored_polygon(body, c)
	# blada poświata wokół
	ci.draw_circle(base + Vector2(0, -32), 26.0, Color(col, 0.04 * flick))


## Odpowiedź autorki: drugie pojawienie się ducha jest wyraźniejsze. Ta sama sylwetka, mniej rozmyta,
## i widać mundur konduktora: czapka z daszkiem, kołnierz, dwa rzędy guzików.
func _draw_ghost_clear(ci: CanvasItem) -> void:
	var col := Pal.DUCH
	var bob := 0.0 if reduced else sin(time * 1.3) * 1.2
	var base := Vector2(92.0, 250.0 + bob)
	var flick := 1.0 if reduced else 0.92 + 0.08 * sin(time * 5.0)
	var offs := [Vector2(0, 0), Vector2(-1, 0), Vector2(1, 0)]
	for i in offs.size():
		var o: Vector2 = offs[i]
		var a := (0.42 if i == 0 else 0.1) * flick
		var c := Color(col, a)
		var b := base + o
		ci.draw_circle(b + Vector2(0, -60), 7.0, c)
		var body := PackedVector2Array([b + Vector2(-5, -53), b + Vector2(5, -53), b + Vector2(13, -45), b + Vector2(11, -20), b + Vector2(7, 0), b + Vector2(-7, 0), b + Vector2(-11, -20), b + Vector2(-13, -45)])
		ci.draw_colored_polygon(body, c)
	var line := Color(col.darkened(0.45), 0.7 * flick)
	var bright := Color(col.lightened(0.3), 0.85 * flick)
	# czapka konduktora z daszkiem
	ci.draw_rect(Rect2(base.x - 8, base.y - 70, 16, 4), Color(col.darkened(0.35), 0.75 * flick))
	ci.draw_rect(Rect2(base.x - 7, base.y - 66, 15, 1), line)
	ci.draw_rect(Rect2(base.x - 2, base.y - 69, 3, 2), bright)
	# kołnierz i poły płaszcza
	ci.draw_line(base + Vector2(-5, -53), base + Vector2(0, -46), line)
	ci.draw_line(base + Vector2(5, -53), base + Vector2(0, -46), line)
	ci.draw_line(base + Vector2(0, -46), base + Vector2(0, -6), line)
	# dwa rzędy guzików
	for k in 4:
		ci.draw_rect(Rect2(base.x - 4, base.y - 42 + k * 8, 1, 1), bright)
		ci.draw_rect(Rect2(base.x + 3, base.y - 42 + k * 8, 1, 1), bright)
	ci.draw_circle(base + Vector2(0, -32), 26.0, Color(col, 0.05 * flick))


# ---------- podświetlenie klikalnych i iskry energii ----------


## Prostokąt rzeczy pod kursorem (pusty, gdy to nic klikalnego albo drzwi i meble, które mają własną poświatę).
func hit_rect(hit: Dictionary) -> Rect2:
	var t := String(hit.get("type", ""))
	var id := int(hit.get("id", -1))
	match t:
		"window":
			if id >= 0 and id < 4:
				var r: Rect2 = life.window_rect(id)
				return r.grow(-3)
		"loot":
			for l in v.get("loot", []):
				if int(l.id) == id:
					return Rect2(map_u(float(l.u)) - 10, map_v(float(l.v)) - 19, 20, 20)
		"vermin":
			for m in v.get("vermin", []):
				if int(m.id) == id:
					var b := _vermin_box(m)
					return Rect2(b.position.x - b.size.x / 2.0 - 3, b.position.y - b.size.y - 3, b.size.x + 6, b.size.y + 6)
		"flyer":
			for f in life.flyers():
				if int(f.get("id", 0)) == id:
					return Rect2(life.flyer_pos(f) - Vector2(8, 8), Vector2(16, 16))
		"kid":
			for k in life.kids():
				if int(k.get("id", 0)) == id:
					return Rect2(life.kid_x(k) - 7, life.kid_feet(k) - 19, 14, 20)
		"cell":
			for i in _cells().size():
				if int(_cells()[i].get("id", -1)) == id:
					return _cell_rect(i)
		"exclaim":
			var e = crowd.entry(id)
			if e != null:
				return Rect2(crowd.exclaim_pos(e) - Vector2(2, 2), Vector2(13, 17))
		"ticket":
			var e2 = crowd.entry(id)
			if e2 != null:
				return Rect2(e2.pos.x - 17, e2.pos.y - 39, 17, 13)
		"stow":
			var e3 = crowd.entry(id)
			if e3 != null:
				return Rect2(e3.pos.x - 8, e3.pos.y - 53, 17, 19)
		"pickup":
			for pu in _pickups(loc == "pokoj"):
				if int(pu.get("id", -1)) == id:
					var q := _pickup_pos(pu, loc == "pokoj")
					if String(pu.get("kind", "")) == "banknote":
						return Rect2(q - Vector2(BN_W / 2.0 + 2.0, BN_H + 2.0), Vector2(BN_W + 4.0, BN_H + 4.0))
					return Rect2(q - Vector2(8, 8), Vector2(16, 14))
		"pet":
			if v.get("pet") != null:
				return Rect2(pet_x - 12, PET_Y - 22, 24, 24)
	return Rect2()


## Narożniki w liliowym świetle wokół klikalnej rzeczy pod kursorem; okno dostaje też delikatny blask szyby.
func _draw_hover(ci: CanvasItem) -> void:
	if hover_hit.is_empty() or still:
		return
	var r := hit_rect(hover_hit)
	if r.size.x <= 0.0:
		return
	var pulse := 1.0 if reduced else 0.65 + 0.35 * sin(time * 6.0)
	var c := Color(0.8, 0.7, 1.0, 0.9 * pulse)
	if String(hover_hit.get("type", "")) == "window":
		ci.draw_rect(r, Color(0.78, 0.7, 1.0, 0.07 * pulse))
	var p := r.position.round()
	var e := r.end.round()
	var n := 3.0 if r.size.x < 30.0 else 6.0
	for corner in [[p, Vector2(1, 1)], [Vector2(e.x - 1, p.y), Vector2(-1, 1)], [Vector2(p.x, e.y - 1), Vector2(1, -1)], [e - Vector2(1, 1), Vector2(-1, -1)]]:
		var o: Vector2 = corner[0]
		var d: Vector2 = corner[1]
		ci.draw_rect(Rect2(minf(o.x, o.x + d.x * (n - 1)), o.y, n, 1), c)
		ci.draw_rect(Rect2(o.x, minf(o.y, o.y + d.y * (n - 1)), 1, n), c)


## Energia życiowa: iskra odpływa od pasażera do kasownika (punkt b, zwykle kursor).
func energy_spark(a: Vector2, b: Vector2) -> void:
	if reduced or still:
		return
	if sparks.size() >= 24:
		sparks.pop_front()
	sparks.append({"a": a, "b": b, "t": 0.0, "d": SPARK_DUR * (0.85 + rnd.randf() * 0.3), "bend": rnd.randf_range(-18.0, 18.0)})


func _spark_at(s: Dictionary, k: float) -> Vector2:
	var a: Vector2 = s.a
	var b: Vector2 = s.b
	var mid := (a + b) * 0.5 + Vector2(float(s.bend), -22.0)
	var q := 1.0 - k
	return a * q * q + mid * 2.0 * q * k + b * k * k


func _draw_sparks(ci: CanvasItem) -> void:
	if sparks.is_empty():
		return
	var dt := cur_dt
	for i in range(sparks.size() - 1, -1, -1):
		var s: Dictionary = sparks[i]
		s.t = float(s.t) + dt
		var k := float(s.t) / float(s.d)
		if k >= 1.25:
			sparks.remove_at(i)
			continue
		if k < 1.0:
			var ke := 1.0 - pow(1.0 - k, 2.0)
			# głowa iskry z poświatą i długi, gasnący ogon
			var hq := _spark_at(s, ke).round()
			ci.draw_rect(Rect2(hq - Vector2(2, 2), Vector2(5, 5)), Color(0.62, 0.45, 0.95, 0.35))
			ci.draw_rect(Rect2(hq - Vector2(1, 1), Vector2(3, 3)), Color(0.85, 0.75, 1.0, 0.9))
			ci.draw_rect(Rect2(hq, Vector2.ONE), Color(1, 1, 1, 1))
			for j in range(1, 10):
				var kk := maxf(0.0, ke - j * 0.035)
				var q := _spark_at(s, kk).round()
				var a := (1.0 - j * 0.1) * (0.5 + 0.5 * (1.0 - k))
				ci.draw_rect(Rect2(q, Vector2(2 if j < 3 else 1, 2 if j < 3 else 1)), Color(0.78, 0.66, 1.0, a))
		else:
			# dotarła do kasownika: mały liliowy pierścień
			var rr := (k - 1.0) / 0.25
			var b: Vector2 = s.b
			var rad := 2.0 + rr * 5.0
			var col := Color(0.85, 0.78, 1.0, 0.7 * (1.0 - rr))
			for ang in 8:
				var aa := ang * TAU / 8.0
				ci.draw_rect(Rect2((b + Vector2(cos(aa), sin(aa)) * rad).round(), Vector2.ONE), col)


# ---------- aktorzy ----------


func _vermin_box(m: Dictionary) -> Rect2:
	var s: Array = VSIZE.get(String(m.kind), VSIZE["szczur"])
	var y := map_v(float(m.v))
	if String(m.kind) == "gacek":
		y -= 22.0 + sin(time * 5.0 + float(m.id) * 1.3) * 5.0
	return Rect2(map_u(float(m.u)), y, s[0], s[1])


func _draw_vermin(ci: CanvasItem, m: Dictionary) -> void:
	var kind := String(m.kind)
	var s: Array = VSIZE.get(kind, VSIZE["szczur"])
	var flip := float(m.vx) < 0.0
	var f := 0 if reduced else int(floor(time * s[2] + float(m.id))) % 2
	var white := float(m.get("hitT", 0.0)) > 0.0 and not reduced
	var spr: Texture2D = S.vermin_tex(kind, f, flip, white)
	var cx := map_u(float(m.u))
	var x := roundi(cx - s[0] / 2.0)
	var y := roundi(map_v(float(m.v)) - s[1])
	var sh: Texture2D = art.shadow_l if kind == "dzik" else art.shadow_s
	ci.draw_texture(sh, Vector2(roundi(cx - sh.get_width() / 2.0), roundi(map_v(float(m.v)) - 2)))
	if kind == "gacek":
		y -= roundi(22.0 + sin(time * 5.0 + float(m.id) * 1.3) * 5.0)
	if kind == "kruk" and f == 1:
		y -= 1
	ci.draw_texture(spr, Vector2(x, y))
	var hp := float(m.hp)
	var mhp := float(m.maxHp)
	if hp < mhp or float(m.get("hitT", 0.0)) > 0.0:
		var bw: int = maxi(12, s[0] - 2)
		var bx := roundi(cx - bw / 2.0)
		var by := y - 5
		ci.draw_rect(Rect2(bx - 1, by - 1, bw + 2, 4), Color("#0c0c0d"))
		ci.draw_rect(Rect2(bx, by, bw, 2), Color("#422656"))
		var fw := roundi(bw * maxf(0.0, hp / mhp))
		if fw > 0:
			ci.draw_rect(Rect2(bx, by, fw, 2), Color("#b079d5"))


func _draw_loot(ci: CanvasItem, l: Dictionary) -> void:
	var r := float(l.ttl) / maxf(0.001, float(l.get("maxTtl", 1.0)))
	var lid := float(l.id)
	if r < 0.3 and not reduced and int(floor(time * (10.0 + (0.3 - r) * 40.0))) % 2 == 0:
		return
	var x := roundi(map_u(float(l.u)) - 8.0)
	var bob := 0 if reduced else roundi(sin(time * 3.5 + lid) * 1.5)
	var y := roundi(map_v(float(l.v)) - 16.0 + bob)
	ci.draw_texture(art.shadow_s, Vector2(x - 1, roundi(map_v(float(l.v)) - 2)))
	if bool(l.get("radio", false)):
		_draw_radio(ci, x, y)
		return
	if bool(l.get("bag", false)):
		_draw_bag(ci, x, y)
		return
	ci.draw_texture(S.icon_tex16(String(l.item)), Vector2(x, y))
	if not reduced:
		var t := fmod(time * 5.0 + lid * 2.3, 6.0)
		if t < 1.0:
			var sx := x + 2 + int(fmod(lid * 5.0, 12.0))
			var sy := y + int(fmod(lid * 3.0, 9.0))
			ci.draw_rect(Rect2(sx, sy - 1, 1, 3), Color("#faf5ff"))
			ci.draw_rect(Rect2(sx - 1, sy, 3, 1), Color("#faf5ff"))


## Prompt 12: walizka zostawiona na przystanku (wskazał ją królik): brązowoszara skrzynka z rączką i liliowym znakiem.
func _draw_bag(ci: CanvasItem, x: int, y: int) -> void:
	var body := Color("#5b5168")
	var edge := Color("#2a2433")
	ci.draw_rect(Rect2(x, y + 5, 16, 11), edge)
	ci.draw_rect(Rect2(x + 1, y + 6, 14, 9), body)
	ci.draw_rect(Rect2(x + 1, y + 10, 14, 1), edge)
	ci.draw_rect(Rect2(x + 5, y + 2, 6, 1), edge)
	ci.draw_rect(Rect2(x + 5, y + 2, 1, 4), edge)
	ci.draw_rect(Rect2(x + 10, y + 2, 1, 4), edge)
	ci.draw_rect(Rect2(x + 7, y + 9, 2, 3), Color("#b9b4bf"))
	if not reduced and int(time * 2.5) % 2 == 0:
		ci.draw_rect(Rect2(x + 7, y - 4, 2, 4), Color("#c3aef0"))
		ci.draw_rect(Rect2(x + 7, y - 6, 2, 1), Color("#c3aef0"))


## Stare radio po ciemności: ciemna skrzynka z anteną, kratką głośnika i gałką; antena mruga liliowo.
func _draw_radio(ci: CanvasItem, x: int, y: int) -> void:
	var body := Color("#3d3548")
	var edge := Color("#16131c")
	ci.draw_rect(Rect2(x, y + 6, 16, 10), edge)
	ci.draw_rect(Rect2(x + 1, y + 7, 14, 8), body)
	for i in 3:
		ci.draw_rect(Rect2(x + 2, y + 8 + i * 2, 7, 1), Color("#5b5168"))
	ci.draw_rect(Rect2(x + 11, y + 9, 3, 3), Color("#b9b4bf"))
	ci.draw_rect(Rect2(x + 12, y + 1, 1, 6), Color("#7c7887"))
	if not reduced and int(time * 3.0) % 2 == 0:
		ci.draw_rect(Rect2(x + 11, y, 3, 2), Color("#c3aef0"))


## Gatunek zwierzaka gracza: view.pet.kind, potem view.v2.petKind, domyślnie pies.
func _pet_kind() -> String:
	var p = v.get("pet")
	var k := ""
	if typeof(p) == TYPE_DICTIONARY:
		k = String(p.get("kind", ""))
	if String(v2.get("petKind", "")) == "none":
		return ""
	if k == "":
		k = String(v2.get("petKind", ""))
	return k if k in ["cat", "dog", "rabbit"] else "dog"


func _draw_pet(ci: CanvasItem) -> void:
	var kind := _pet_kind()
	var pose := "walk0"
	var hop := 0.0
	match pet_state:
		"run":
			pose = "walk0" if reduced or int(time * 9.0) % 2 == 0 else "walk1"
			hop = 0.0 if reduced else absf(sin(time * 12.0)) * 2.0
		"happy":
			pose = "walk0" if reduced or int(time * 3.5) % 2 == 0 else "walk1"
			hop = 0.0 if reduced else absf(sin(time * 7.0)) * 3.0
		"alert":
			pose = "walk0"
		"sit":
			pose = "sit"
		"sleep":
			pose = "sleep"
		_:
			pose = "walk0" if reduced or int(time * 4.0) % 2 == 0 else "walk1"
	var spr: Texture2D = S.pet_tex(kind, pose, pet_flip)
	var x := roundi(pet_x - 13.0)
	var y := roundi(PET_Y - 20.0 - hop)
	ci.draw_texture(art.shadow_s, Vector2(roundi(pet_x) - 9, PET_Y - 2))
	ci.draw_texture(spr, Vector2(x, y))
	var face_x := roundi(pet_x) + (8 if pet_flip else -10)
	if pet_state == "alert" and (reduced or int(time * 5.0) % 2 == 0):
		ci.draw_rect(Rect2(face_x, y - 8, 2, 5), Color("#bc95f0"))
		ci.draw_rect(Rect2(face_x, y - 2, 2, 2), Color("#bc95f0"))
	if pet_state == "sleep" and not reduced:
		var k := fmod(time * 0.5, 1.0)
		ci.draw_texture(S.prop("z"), Vector2(face_x, y + 2 - roundi(k * 8.0)), Color(1, 1, 1, 1.0 - k))
	if pet_state == "happy":
		pet_heart += cur_dt
		if pet_heart > 0.55:
			pet_heart = 0.0
			spawn(pet_x, y - 2, 2, "meat", 22)


# =====================================================================
# 0.2: niebo, miejsca w pociągu, efekty konduktora
# =====================================================================


## Jasność świata z nieba: słońce i księżyc pojawiają się w losowych chwilach (view.v2.sky).
## Bez v2 zostaje dawny cykl dayT (testy, stare widoki).
func _sky_update(dt: float, def: Dictionary) -> float:
	var sky = v2.get("sky")
	sky_v2 = typeof(sky) == TYPE_DICTIONARY
	if not sky_v2:
		sun_broken = bool(def.get("broken", false))
		return 0.5 - 0.5 * cos(float(v.get("dayT", 0.0)) * TAU)
	var s: Dictionary = sky.get("sun", {}) if typeof(sky.get("sun")) == TYPE_DICTIONARY else {}
	var m: Dictionary = sky.get("moon", {}) if typeof(sky.get("moon")) == TYPE_DICTIONARY else {}
	var s_on := bool(s.get("on", false)) and String(def.sun) != ""
	var m_on := bool(m.get("on", false))
	var rate := 9.0 if still or reduced else 0.6
	var sp := Vector2(18.0 + clampf(float(s.get("x", 0.3)), 0.0, 1.0) * 444.0, SY + 12.0 + clampf(float(s.get("y", 0.3)), 0.0, 1.0) * 56.0)
	var mp := Vector2(18.0 + clampf(float(m.get("x", 0.7)), 0.0, 1.0) * 444.0, SY + 12.0 + clampf(float(m.get("y", 0.3)), 0.0, 1.0) * 56.0)
	if s_on:
		sun_pos = sp if sun_a < 0.05 else sun_pos.lerp(sp, minf(1.0, dt * 1.5))
	if m_on:
		moon_pos = mp if moon_a < 0.05 else moon_pos.lerp(mp, minf(1.0, dt * 1.5))
	sun_a = move_toward(sun_a, 1.0 if s_on else 0.0, dt * rate)
	moon_a = move_toward(moon_a, 1.0 if m_on else 0.0, dt * rate)
	sun_broken = bool(s.get("broken", def.get("broken", false)))
	return clampf(sun_a + moon_a * 0.18, 0.0, 1.0)


## Słońce całe albo rozbite: odłamki unoszą się obok rdzenia.
func _draw_sun(ci: CanvasItem, w: Dictionary, p: Vector2, a: float) -> void:
	var parts: Dictionary = art.sun_parts(String(w.def.sun), sun_broken)
	var mod := Color(1, 1, 1, a)
	ci.draw_texture(parts.core, (p + parts.off).round(), mod)
	var shards: Array = parts.shards
	for i in shards.size():
		var off: Vector2 = parts.spots[i]
		var bob := Vector2.ZERO
		if not reduced:
			bob = Vector2(sin(time * 0.55 + i * 1.9) * 2.0, cos(time * 0.42 + i * 1.3) * 2.5)
		ci.draw_texture(shards[i], (p + off + bob).round(), mod)


## Dron zwiadowczy za oknem (view.v2.drone 0..1 = postęp przelotu).
func _draw_drone(ci: CanvasItem) -> void:
	if drone_t <= 0.0 or drone_t >= 1.0:
		return
	var k := drone_t
	var x := 24.0 + k * 470.0
	var y := SY + 36.0 - sin(k * PI) * 22.0 + (0.0 if reduced else sin(time * 6.0) * 1.5)
	var tex: Texture2D = S.drone_tex(0 if reduced else int(time * 16.0) % 2)
	ci.draw_texture(tex, Vector2(x - 8, y - 4).round())
	for i in 3:
		var c := Color(0.78, 0.7, 0.98, 0.26 - i * 0.07)
		ci.draw_rect(Rect2(roundf(x - 3 - i * 3), roundf(y + 5 + i * 4), 6 + i * 6, 1), c)
	if reduced or int(time * 4.0) % 2 == 0:
		ci.draw_rect(Rect2(roundf(x), roundf(y + 2), 1, 1), Color("#f4efff"))


func _dest_label(d: Dictionary) -> String:
	match String(d.get("to", "")):
		"wagon":
			return "WAGON %d" % (int(d.get("wagon", 0)) + 1)
		"toaleta":
			return "TOALETA"
		"pokoj":
			return "POKÓJ"
		"cela":
			return "WIĘZIENIE"
	return ""


## Dokąd prowadzą drzwi (jak Cond.door, pasek miejsc i klawisze Q/E): pokój ◄ wagon 1 … wagon N ► toaleta.
func _door_dest(side: int) -> Dictionary:
	var t := "door_right" if side > 0 else "door_left"
	match loc:
		"pokoj":
			return {"type": t, "to": "wagon", "wagon": 0} if side > 0 else {}
		"toaleta":
			if side > 0:
				return {"type": t, "to": "nowe"} if Cond.new_room_open() else {}
			return {"type": t, "to": "wagon", "wagon": wagons_n - 1}
		"nowe":
			if side > 0:
				return {"type": t, "to": "cela"} if Cond.cell_open() else {}
			return {"type": t, "to": "toaleta"}
		"cela":
			return {} if side > 0 else {"type": t, "to": "nowe"}
	if side > 0:
		return {"type": t, "to": "wagon", "wagon": wagon_i + 1} if wagon_i + 1 < wagons_n else {"type": t, "to": "toaleta"}
	return {"type": t, "to": "wagon", "wagon": wagon_i - 1} if wagon_i > 0 else {"type": t, "to": "pokoj"}


func _pick_door(p: Vector2, left_ok: bool) -> Dictionary:
	if Art.DOOR_R.has_point(p):
		return _door_dest(1)
	if left_ok and Art.DOOR_L.has_point(p):
		return _door_dest(-1)
	return {}


func _pick_room(p: Vector2) -> Dictionary:
	var pk := _pick_pickup(p, true)
	if not pk.is_empty():
		return pk
	if Art.ROOM_JOURNAL.has_point(p):
		return {"type": "journal"}
	# odpowiedź autorki: skrytka za obrazem jest dopiero po pierwszej śmierci
	if Art.ROOM_PAINTING.has_point(p) and Cond.stash_open():
		return {"type": "stash"}
	if Art.ROOM_CHEST.has_point(p):
		return {"type": "chest"}
	if Art.ROOM_MONITOR.has_point(p):
		return {"type": "monitor"}
	if Art.ROOM_PET.has_point(p):
		return {"type": "coco"}   # id „coco” zostaje dla zgodności: zwierzak gracza
	if Art.ROOM_BED.has_point(p):
		return {"type": "bed"}
	var d := _pick_door(p, true)
	return d if not d.is_empty() else {"type": "car"}


func _pick_new_door(p: Vector2) -> Dictionary:
	var d := _pick_door(p, true)
	return d if not d.is_empty() else {"type": "car"}


func _pick_toilet(p: Vector2) -> Dictionary:
	if Art.TOILET_MIRROR.has_point(p):
		return {"type": "mirror"}
	if Art.TOILET_CABINET.has_point(p):
		return {"type": "cabinet"}
	if Art.TOILET_COLD.has_point(p) and Cond.cold_open():
		return {"type": "cold"}
	var d := _pick_door(p, true)
	return d if not d.is_empty() else {"type": "car"}


## Tabliczki: numer wagonu nad drzwiami wejściowymi i cel drzwi przejścia.
func _draw_plaques(ci: CanvasItem) -> void:
	if loc == "wagon":
		ci.draw_texture(art.plaque("WAGON %d" % (wagon_i + 1)), Vector2(6, 21))
	var d := _door_dest(1)
	# drzwi do nowego pomieszczenia nie mają tabliczki (nie ma nazwy)
	if not d.is_empty() and _dest_label(d) != "":
		var t: Texture2D = art.plaque(_dest_label(d))
		ci.draw_texture(t, Vector2(456 - t.get_width() / 2, 92))
	if loc != "wagon":
		var dl := _door_dest(-1)
		if not dl.is_empty():
			var tl: Texture2D = art.plaque(_dest_label(dl))
			ci.draw_texture(tl, Vector2(23 - tl.get_width() / 2, 22))


func _draw_room(ci: CanvasItem) -> void:
	ci.draw_texture(art.room, Vector2.ZERO)
	# konduktor odpoczywa w łóżku
	if bool(v2.get("resting", false)):
		var bx := 62.0
		for i in 3:
			var k2 := 0.0 if still or reduced else fmod(time * 0.5 + i * 0.33, 1.0)
			ci.draw_texture(S.prop("z"), Vector2(bx + i * 6, 166 - i * 7 - roundi(k2 * 6.0)), Color(1, 1, 1, 1.0 - k2 * 0.7))
	_draw_painting(ci)
	_draw_chest(ci)
	_draw_monitor(ci)
	# kartki do znalezienia na stole (i na łóżku, gdy jest ich więcej)
	for pu in _pickups(true):
		if bool(pu.get("tut", false)):
			_draw_tut_ring(ci, _pickup_pos(pu, true))
		_draw_note_at(ci, _pickup_pos(pu, true), float(pu.get("id", 0)))
	if _pet_kind() != "":
		_draw_bed_pet(ci)
	_draw_plaques(ci)


## Odpowiedź autorki: monitor konduktora świeci, gdy coś na nim czyta (szumi, gdy nie ma treści).
func _draw_monitor(ci: CanvasItem) -> void:
	var gl := Rect2(Art.MONITOR_GLASS)
	if not Cond.monitor_now().is_empty():
		ci.draw_rect(gl, Color("#cfc6e6"))
		for i in 4:
			ci.draw_rect(Rect2(gl.position.x + 3, gl.position.y + 4 + i * 4, gl.size.x - 8 - (i % 2) * 6, 1), Color("#4a3f68"))
	elif bool(v2.get("monitorOn", false)):
		for i in 18:
			var k := fmod(time * 13.0 + i * 7.3, 1.0)
			ci.draw_rect(Rect2(gl.position.x + floorf(k * (gl.size.x - 2)), gl.position.y + floorf(fmod(i * 5.7, gl.size.y - 1)), 2, 1), Color(0.75, 0.72, 0.85, 0.35))


## Ekranik przy stoliku świeci przy pasażerze, który za niego zapłacił (jego strona stolika).
func _draw_table_screen(ci: CanvasItem) -> void:
	var sc: Dictionary = Cond.screen_now()
	if sc.is_empty():
		return
	var e = crowd.map.get(int(sc.get("pid", -1)))
	if e == null or e.seat < 0:
		return
	var bay: int = crowd.seat_bay(e.seat).x
	if bay < 0 or bay >= Art.BAYS.size() or Art.BAYS[bay] != "comp":
		return
	var x: float = Art.CENTERS[bay] + Art.SCREEN_DX
	# przesunięty w stronę płacącego
	x += -2.0 if e.pos.x < Art.CENTERS[bay] else 2.0
	ci.draw_rect(Rect2(x - 1, 175, 8, 7), Color("#0b0a0e"))
	ci.draw_rect(Rect2(x, 176, 6, 5), Color("#2b2832"))
	ci.draw_rect(Rect2(x + 1, 177, 4, 3), Color("#d9d2ec"))
	ci.draw_rect(Rect2(x - 3, 173, 12, 10), Color(0.85, 0.82, 0.95, 0.08))


## Obraz nad łóżkiem: rama, mglisty pejzaż (fiolet, popiel). Za nim skrytka.
func _draw_painting(ci: CanvasItem) -> void:
	var r: Rect2 = Art.ROOM_PAINTING
	ci.draw_rect(Rect2(r.position + Vector2(1, 2), r.size), Color(0, 0, 0, 0.35))
	ci.draw_rect(r, Pal.TUSZ_2)
	ci.draw_rect(r.grow(-2), Pal.SCIANA_3)
	var c := r.grow(-3)
	ci.draw_rect(c, Pal.FIOLET_2)
	ci.draw_rect(Rect2(c.position.x, c.position.y + c.size.y * 0.55, c.size.x, c.size.y * 0.45), Pal.SCIANA)
	ci.draw_rect(Rect2(c.position.x + 6, c.position.y + 5, 6, 6), Pal.LILIA.darkened(0.2))
	for i in 4:
		var hx := c.position.x + 4 + i * 8
		ci.draw_rect(Rect2(hx, c.position.y + c.size.y * 0.55 - 3 - (i % 2) * 3, 7, 4 + (i % 2) * 3), Pal.POPIEL.darkened(0.35))
	ci.draw_rect(Rect2(r.position.x + r.size.x * 0.5 - 1, r.position.y - 4, 2, 4), Pal.TUSZ_2)
	# po pierwszej śmierci obraz jest lekko odsunięty, spod niego widać krawędź skrzynki
	if Cond.stash_open():
		ci.draw_rect(Rect2(r.end.x, r.position.y + 4, 3, r.size.y - 6), Pal.TUSZ_2)
		ci.draw_rect(Rect2(r.end.x, r.position.y + 5, 2, r.size.y - 8), Pal.POPIEL.darkened(0.25))


## Duża skrzynia na podłodze: deski, okucia, zamek (kłódka, gdy kupiona w drzewku).
func _draw_chest(ci: CanvasItem) -> void:
	var r: Rect2 = Art.ROOM_CHEST
	ci.draw_rect(Rect2(r.position.x - 1, r.end.y - 1, r.size.x + 2, 3), Color(0, 0, 0, 0.35))
	ci.draw_rect(r, Pal.TUSZ_2)
	ci.draw_rect(r.grow(-1), Pal.SCIANA_3.lightened(0.08))
	ci.draw_rect(Rect2(r.position.x + 1, r.position.y + 7, r.size.x - 2, 1), Pal.TUSZ_2)
	for i in 3:
		ci.draw_rect(Rect2(r.position.x + 1, r.position.y + 12 + i * 4, r.size.x - 2, 1), Pal.SCIANA)
	ci.draw_rect(Rect2(r.position.x + 4, r.position.y, 2, r.size.y), Pal.POPIEL.darkened(0.3))
	ci.draw_rect(Rect2(r.end.x - 6, r.position.y, 2, r.size.y), Pal.POPIEL.darkened(0.3))
	var lx := r.position.x + r.size.x * 0.5
	ci.draw_rect(Rect2(lx - 2, r.position.y + 6, 4, 4), Pal.SREBRO if Cond.chest_locked() else Pal.POPIEL)


## Zwierzak gracza śpi na łóżku. Gdy gracz długo nic nie klika (w lobby zawsze), co jakiś czas
## podnosi główkę, rozgląda się w lewo i w prawo i znów się kładzie.
func _draw_bed_pet(ci: CanvasItem) -> void:
	var kind := _pet_kind()
	var pose := pet_bed_pose()
	var tex: Texture2D = S.pet_tex(kind, pose, false)
	var breath := 0
	if pose == "sleep" and not still and not reduced:
		breath = 1 if fmod(time, 2.6) < 1.1 else 0
	var at: Vector2 = Art.PET_BED_POS
	ci.draw_texture_rect(tex, Rect2(at.x - 13, at.y - 20 - breath, 26, 20 + breath), false)
	if pose == "sleep" and not still and not reduced:
		var k := fmod(time * 0.45, 1.0)
		ci.draw_texture(S.prop("z"), Vector2(at.x - 12, at.y - 14 - roundi(k * 9.0)), Color(1, 1, 1, 1.0 - k))


## Poza zwierzaka na łóżku: sleep | rest_l | rest_r (rozglądanie się, gdy gracz jest bezczynny).
func pet_bed_pose() -> String:
	if reduced:
		return "sleep"
	var idle := float(v2.get("idle", 0.0)) if typeof(v2) == TYPE_DICTIONARY else 0.0
	if not still and idle < 6.0:
		return "sleep"
	var ph := fmod(time + 2.0, 9.0)
	if ph > 6.4 and ph < 7.2:
		return "rest_l"
	if ph >= 7.2 and ph < 8.0:
		return "rest_r"
	if ph >= 8.0 and ph < 8.6:
		return "rest_l"
	return "sleep"


# ---------- kartki do znalezienia (view.v2.pickups) ----------


## in_room = true: kartki z where „room”; inaczej „wagon” i „stop” (na podłodze wagonu).
func _pickups(in_room: bool) -> Array:
	var out: Array = []
	if typeof(v2) != TYPE_DICTIONARY:
		return out
	var list = v2.get("pickups", [])
	if typeof(list) != TYPE_ARRAY:
		return out
	for pu in list:
		if typeof(pu) != TYPE_DICTIONARY:
			continue
		var w := String(pu.get("where", "wagon"))
		if in_room and w == "room":
			out.append(pu)
		elif not in_room and (w == "wagon" or w == "stop" or w == "nowe"):
			out.append(pu)
	return out


## Środek kartki w pikselach logicznych (dół kartki leży na podłodze, stole albo łóżku).
func _pickup_pos(pu: Dictionary, in_room: bool) -> Vector2:
	if in_room:
		# Prompt 22: kartka 1 leży pod łóżkiem
		if bool(pu.get("tut", false)):
			return Art.ROOM_UNDER_BED
		var list := _pickups(true)
		var i := list.find(pu)
		if i <= 0:
			return Art.ROOM_NOTE_POS
		# kolejne kartki: na łóżku obok poduszki i przy nogach łóżka
		return [Vector2(92, 182), Vector2(118, 182), Vector2(70, 182)][(i - 1) % 3]
	if String(pu.get("where", "")) == "nowe":
		return Art.NEW_SPOTS[clampi(int(pu.get("spot", 0)), 0, Art.NEW_SPOTS.size() - 1)]
	return Vector2(map_u(float(pu.get("u", 0.5))), map_v(float(pu.get("v", 0.5))))


## Prompt 22: świecące kółko w jasnym morskim kolorze wokół pierwszej kartki.
func _draw_tut_ring(ci: CanvasItem, pos: Vector2) -> void:
	var pulse := 0.8 if reduced else 0.55 + 0.35 * (0.5 + 0.5 * sin(time * 3.0))
	var c := Vector2(roundf(pos.x), roundf(pos.y) - 4)
	ci.draw_circle(c, 13.0, Color(Pal.MORSKI, 0.12 * pulse))
	ci.draw_arc(c, 11.0, 0.0, TAU, 32, Color(Pal.MORSKI, pulse), 1.5)
	ci.draw_arc(c, 13.5, 0.0, TAU, 32, Color(Pal.MORSKI, 0.35 * pulse), 1.0)


func _draw_note_at(ci: CanvasItem, pos: Vector2, seed_v: float) -> void:
	var pulse := 0.5 if reduced else 0.35 + 0.25 * (0.5 + 0.5 * sin(time * 2.4 + seed_v))
	# delikatny liliowy blask pod kartką
	ci.draw_rect(Rect2(roundf(pos.x) - 8, roundf(pos.y) - 2, 16, 3), Color(0.72, 0.6, 0.94, pulse * 0.35))
	ci.draw_rect(Rect2(roundf(pos.x) - 6, roundf(pos.y) - 9, 12, 9), Color(0.72, 0.6, 0.94, pulse * 0.18))
	var fr := 0
	if not reduced and fmod(time * 0.7 + seed_v * 0.37, 4.0) < 0.5:
		fr = 1
	ci.draw_texture(S.note_paper(fr), Vector2(roundf(pos.x) - 5, roundf(pos.y) - 8))


## Prompt 16: dziennik leżący na podłodze wagonu (fioletowa okładka, jasne kartki, liliowy blask).
func _draw_journal_at(ci: CanvasItem, pos: Vector2) -> void:
	var pulse := 0.5 if reduced else 0.4 + 0.25 * (0.5 + 0.5 * sin(time * 2.0))
	var x := roundf(pos.x)
	var y := roundf(pos.y)
	ci.draw_rect(Rect2(x - 11, y - 1, 22, 3), Color(0.72, 0.6, 0.94, pulse * 0.4))
	ci.draw_rect(Rect2(x - 10, y - 12, 20, 12), Color(0.72, 0.6, 0.94, pulse * 0.15))
	ci.draw_rect(Rect2(x - 8, y - 9, 16, 9), Pal.FIOLET_2)
	ci.draw_rect(Rect2(x - 7, y - 8, 14, 7), Pal.FIOLET)
	ci.draw_rect(Rect2(x + 6, y - 8, 1, 7), Pal.KARTON_3)
	ci.draw_rect(Rect2(x - 7, y - 8, 2, 7), Pal.FIOLET_2)
	ci.draw_rect(Rect2(x - 2, y - 6, 5, 1), Pal.LILIA)


## Leczniczy kwiat w szparze peronu przy drzwiach (Prompt 6). Delikatny złoty blask, kołysze się.
func _draw_flower_at(ci: CanvasItem, pos: Vector2, seed_v: float) -> void:
	var pulse := 0.5 if reduced else 0.35 + 0.25 * (0.5 + 0.5 * sin(time * 2.0 + seed_v))
	ci.draw_rect(Rect2(roundf(pos.x) - 7, roundf(pos.y) - 1, 14, 2), Color(0.85, 0.7, 0.35, pulse * 0.35))
	ci.draw_rect(Rect2(roundf(pos.x) - 5, roundf(pos.y) - 12, 10, 8), Color(0.72, 0.6, 0.94, pulse * 0.2))
	var fr := 0
	if not reduced and fmod(time * 0.8 + seed_v * 0.31, 3.0) < 1.0:
		fr = 1
	ci.draw_texture(S.flower(fr), Vector2(roundf(pos.x) - 5, roundf(pos.y) - 13))


## Banknot na podłodze wagonu albo na peronie (autorka, 25 grudnia: sam się nie pokazuje, gracz musi go podnieść).
## Wyraźny na tle podłogi (ciemna obwódka, liliowa poświata), co ok. 2 s krótko błyska (bez błysku przy ograniczonym
## ruchu), żeby nie dało się go przeoczyć. Obrazek właściwego banknotu: Sprites.banknote_tex(bn, BN_W) (mały, 16×8: kształt,
## kolor, jasny środek, obwódka).
const BN_W := 16.0
const BN_H := 8.0
const BN_FX_DUR := 0.5
## Podniesione banknoty: unoszą się o kilka pikseli i znikają w miejscu kliknięcia. [{pos, t, bn}]
var bn_fx: Array = []


func _draw_banknote_at(ci: CanvasItem, pos: Vector2, seed_v: float, bn = {}) -> void:
	var x := roundf(pos.x)
	var y := roundf(pos.y)
	var pulse := 0.5 if reduced else 0.4 + 0.25 * (0.5 + 0.5 * sin(time * 2.6 + seed_v))
	# liliowa poświata i cień pod banknotem
	ci.draw_rect(Rect2(x - BN_W / 2.0 - 2.0, y - BN_H - 2.0, BN_W + 4.0, BN_H + 4.0), Color(Pal.LILIA, pulse * 0.2))
	ci.draw_rect(Rect2(x - BN_W / 2.0 + 1.0, y, BN_W, 1.0), Color(0, 0, 0, 0.45))
	var plain := _draw_bn_body(ci, x, y, bn, 1.0)
	if reduced:
		return
	# błysk: jasny pasek przechodzi po banknocie, nad rogiem miga gwiazdka
	var ph := fmod(time + seed_v * 0.53, 2.0)
	if ph >= 0.35:
		return
	var k := ph / 0.35
	var a := 1.0 - k
	if plain:
		var inner := Rect2(x - BN_W / 2.0 + 1.0, y - BN_H + 1.0, BN_W - 2.0, BN_H - 2.0)
		var band := Rect2(inner.position.x - 2.0 + roundf(k * (inner.size.x + 2.0)), inner.position.y, 2.0, inner.size.y).intersection(inner)
		if band.has_area():
			ci.draw_rect(band, Color(Pal.BIEL, 0.9 * a))
	var sx := x + BN_W / 2.0 - 1.0
	var sy := y - BN_H - 1.0
	var arm := 1.0 + roundf(2.0 * (1.0 - absf(k * 2.0 - 1.0)))
	ci.draw_rect(Rect2(sx - arm, sy, arm * 2.0 + 1.0, 1.0), Color(Pal.BIEL, a))
	ci.draw_rect(Rect2(sx, sy - arm, 1.0, arm * 2.0 + 1.0), Color(Pal.BIEL, a))


## Sam banknot (dół na y, środek na x), krycie a: mały obrazek z Sprites.banknote_tex. Zwraca true, gdy to zastępczy
## prostokąt w odcieniach Pal (banknot bez cech); tylko po nim przechodzi jasny pasek błysku.
func _draw_bn_body(ci: CanvasItem, x: float, y: float, bn, a: float) -> bool:
	var tex: Texture2D = null
	if typeof(bn) == TYPE_DICTIONARY and not bn.is_empty() and S.has_method("banknote_tex"):
		tex = S.call("banknote_tex", bn, int(BN_W))
	if tex != null:
		ci.draw_texture(tex, Vector2(x - floorf(tex.get_width() / 2.0), y - tex.get_height()), Color(1, 1, 1, a))
		return false
	var l := x - BN_W / 2.0
	var t := y - BN_H
	ci.draw_rect(Rect2(l, t, BN_W, BN_H), Color(Pal.TUSZ_2, a))
	ci.draw_rect(Rect2(l + 1.0, t + 1.0, BN_W - 2.0, BN_H - 2.0), Color(Pal.SNIEDZ, a))
	ci.draw_rect(Rect2(l + 2.0, t + 2.0, 2.0, 1.0), Color(Pal.FIOLET_2, a))
	ci.draw_rect(Rect2(l + BN_W - 4.0, t + BN_H - 3.0, 2.0, 1.0), Color(Pal.FIOLET_2, a))
	ci.draw_rect(Rect2(x - 2.0, t + 2.0, 4.0, 4.0), Color(Pal.FIOLET, a))
	ci.draw_rect(Rect2(x - 1.0, t + 3.0, 2.0, 2.0), Color(Pal.LILIA, a))
	return true


## Autorka (25 grudnia): po podniesieniu bez okienka i bez napisu; banknot unosi się o kilka pikseli i znika w ok. 0,5 s
## (przy ograniczonym ruchu bez animacji). stage_view woła to przy zdarzeniu "banknote" (u, v: miejsce na podłodze).
func banknote_taken(info: Dictionary) -> void:
	if reduced or Game.reduced_motion or still or loc != "wagon":
		return
	var bn = Cond.banknote_get(String(info.get("id", ""))) if Cond.has_method("banknote_get") else {}
	bn_fx.append({"pos": Vector2(map_u(float(info.get("u", 0.5))), map_v(float(info.get("v", 0.5)))), "t": 0.0, "bn": bn})


func _step_bn_fx(dt: float) -> void:
	for i in range(bn_fx.size() - 1, -1, -1):
		bn_fx[i].t = float(bn_fx[i].t) + dt
		if float(bn_fx[i].t) >= BN_FX_DUR:
			bn_fx.remove_at(i)


func _draw_bn_fx(ci: CanvasItem) -> void:
	for f in bn_fx:
		var k := clampf(float(f.t) / BN_FX_DUR, 0.0, 1.0)
		var p: Vector2 = f.pos
		_draw_bn_body(ci, roundf(p.x), roundf(p.y) - roundf(6.0 * k), f.bn, 1.0 - k)


func _pick_pickup(p: Vector2, in_room: bool) -> Dictionary:
	var list := _pickups(in_room)
	for i in range(list.size() - 1, -1, -1):
		var q := _pickup_pos(list[i], in_room)
		var kind := String(list[i].get("kind", ""))
		var wide := 14.0 if kind == "journal" else (BN_W / 2.0 + 6.0 if kind == "banknote" else 11.0)
		if absf(p.x - q.x) <= wide and p.y >= q.y - 14 and p.y <= q.y + 5:
			return {"type": "pickup", "id": list[i].get("id"), "kind": kind}
	return {}


## Nowe pomieszczenie (autorka, 30 grudnia): puste, od drugiego wejścia bilard, potem nagle pojawiają się rzeczy.
func _draw_new(ci: CanvasItem) -> void:
	ci.draw_texture(art.nowe, Vector2.ZERO)
	if Cond.new_room_pool():
		ci.draw_texture(art.bilard, Vector2.ZERO)
	if Cond.cell_open():
		ci.draw_texture(art.nowe_drzwi, Vector2.ZERO)
	if not Cond.wish().is_empty():
		_draw_paper(ci, Art.NEW_PAPER, 4)
	for pu in _pickups(false):
		var q := _pickup_pos(pu, false)
		if String(pu.get("kind", "")) == "photo":
			ci.draw_rect(Rect2(q.x - 8, q.y - 9, 16, 11), Color(0, 0, 0, 0.45))
			ci.draw_rect(Rect2(q.x - 8, q.y - 10, 15, 11), Color("#ece6d8"))
			ci.draw_rect(Rect2(q.x - 7, q.y - 9, 13, 8), Color("#3b3026"))
			ci.draw_rect(Rect2(q.x - 3, q.y - 6, 6, 3), Color("#a8967a"))
			continue
		ci.draw_rect(Rect2(q.x - 7, q.y - 1, 14, 2), Color(0, 0, 0, 0.4))
		ci.draw_texture(S.item_icon(String(pu.get("item", "")), 16), q - Vector2(8, 15))
	_draw_plaques(ci)
	_draw_hover(ci)


## Kartka na bilardzie: kilka linijek pisma.
func _draw_paper(ci: CanvasItem, q: Vector2, lines: int) -> void:
	ci.draw_rect(Rect2(q.x - 6, q.y - 9, 14, 13), Color(0, 0, 0, 0.35))
	ci.draw_rect(Rect2(q.x - 7, q.y - 10, 14, 13), Color("#d8d2c4"))
	for i in lines:
		ci.draw_rect(Rect2(q.x - 5, q.y - 8 + i * 3, 10 - (i * 3) % 5, 1), Color("#4a4552"))


## Cele: {id, name, look} albo {} (pusta). Tyle drzwi, ile miejsc w więzieniu.
func _cells() -> Array:
	var out: Array = (Game.run.x.get("prison", []) as Array).duplicate() if Game.run != null else []
	while out.size() < mini(Ext.prison_cap(), Art.CELL_X.size()):
		out.append({})
	return out.slice(0, Art.CELL_X.size())


func _cell_rect(i: int) -> Rect2:
	return Rect2(Art.CELL_X[i], Art.CELL_TOP, Art.CELL_W, 212 - Art.CELL_TOP)


func _draw_cell(ci: CanvasItem) -> void:
	ci.draw_texture(art.cela, Vector2.ZERO)
	var list := _cells()
	for i in list.size():
		var o: Vector2 = _cell_rect(i).position
		ci.draw_texture(art.cela_drzwi, o)
		var h := Rect2(o + Art.CELL_HATCH.position, Art.CELL_HATCH.size)
		if not list[i].is_empty() and typeof(list[i].get("look")) == TYPE_DICTIONARY:
			ci.draw_texture_rect(S.portrait(list[i].look, 64), h, false, Color(0.72, 0.7, 0.8))
		ci.draw_texture(art.cela_kraty, h.position)
	_draw_plaques(ci)
	_draw_hover(ci)


func _draw_toilet(ci: CanvasItem) -> void:
	ci.draw_texture(art.toilet, Vector2.ZERO)
	var g: Rect2i = Art.MIRROR_GLASS
	var base: Texture2D = S.reflection("")
	var at := Vector2(g.position.x + (g.size.x - base.get_width()) / 2, g.position.y + g.size.y - base.get_height())
	if ill_kind == "sick" and not reduced and not still:
		at.x += roundi(sin(time * 1.1) * 1.5 * ill_a)
	ci.draw_texture(base, at)
	if ill_kind != "" and ill_a > 0.01:
		ci.draw_texture(S.reflection(ill_kind), at, Color(1, 1, 1, minf(1.0, ill_a * 1.2)))
	ci.draw_texture(art.mirror_glare, Vector2(g.position))
	if Cond.cold_open():
		_draw_cold(ci)
	_draw_plaques(ci)


## Chłodnia: wysoka szafa z dociętymi drzwiami, pod nią sklepowa zamrażarka (niska, jak stolik), taśma i kable.
func _draw_cold(ci: CanvasItem) -> void:
	var r: Rect2 = Art.TOILET_COLD
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var h := r.size.y
	var fz := 34.0   # wysokość zamrażarki
	var wood := Color("#3b3140")
	var dark := Color("#241d2a")
	var white := Color("#cfcad8")
	var shade := Color("#9a94a8")
	# cień na ścianie
	ci.draw_rect(Rect2(x + 3, y + 3, w, h - 3), Color(0, 0, 0, 0.25))
	# szafa (węższa niż zamrażarka, stoi na niej)
	ci.draw_rect(Rect2(x + 3, y, w - 6, h - fz), wood)
	ci.draw_rect(Rect2(x + 3, y, w - 6, 3), dark)
	ci.draw_rect(Rect2(x + w / 2 - 0.5, y + 4, 1, h - fz - 6), dark)
	ci.draw_rect(Rect2(x + 6, y + 8, w / 2 - 9, h - fz - 16), Color("#43394a"))
	ci.draw_rect(Rect2(x + w / 2 + 3, y + 8, w / 2 - 9, h - fz - 16), Color("#43394a"))
	ci.draw_rect(Rect2(x + w / 2 - 4, y + (h - fz) / 2, 2, 6), shade)
	ci.draw_rect(Rect2(x + w / 2 + 2, y + (h - fz) / 2, 2, 6), shade)
	# docięty dół szafy, przykręcony blachą
	ci.draw_rect(Rect2(x + 3, y + h - fz - 6, w - 6, 6), Color("#6c6678"))
	for i in 4:
		ci.draw_rect(Rect2(x + 6 + i * (w - 14) / 3.0, y + h - fz - 4, 1, 1), dark)
	# zamrażarka sklepowa
	ci.draw_rect(Rect2(x, y + h - fz, w, fz), white)
	ci.draw_rect(Rect2(x, y + h - fz, w, 4), Color("#e6e3ee"))
	ci.draw_rect(Rect2(x + 3, y + h - fz + 6, w - 6, 8), Color("#b7c0cc"))
	ci.draw_rect(Rect2(x, y + h - 3, w, 3), shade)
	ci.draw_rect(Rect2(x + 2, y + h - fz + 18, w - 4, 1), shade)
	# taśma na łączeniu i kabel do ściany
	ci.draw_rect(Rect2(x + 8, y + h - fz - 3, 9, 4), Color("#8d869a"))
	ci.draw_rect(Rect2(x + w - 16, y + h - fz - 2, 7, 4), Color("#8d869a"))
	ci.draw_rect(Rect2(x + w, y + h - 12, 2, 1), dark)
	ci.draw_rect(Rect2(x + w + 1, y + 40, 1, h - 52), dark)


func _draw_place_lamps(ci: CanvasItem) -> void:
	var a: float = lamp_a[1]
	if loc == "pokoj":
		# zwykła kolejowa lampa sufitowa: matowy klosz w blaszanej obręczy
		ci.draw_rect(Rect2(228, 4, 24, 2), Color("#463f54"))
		ci.draw_rect(Rect2(230, 6, 20, 5), Color("#e9e4f2") if a > 0.4 else Color("#5f566e"))
		ci.draw_rect(Rect2(230, 6, 20, 1), Color("#faf7ff") if a > 0.4 else Color("#6e647f"))
		ci.draw_rect(Rect2(229, 11, 22, 1), Color("#7e7690"))
	else:
		# goła żarówka nad lustrem
		ci.draw_rect(Rect2(239, 0, 2, 16), Color("#2a2533"))
		ci.draw_rect(Rect2(237, 16, 6, 3), Color("#7e7690"))
		ci.draw_rect(Rect2(237, 19, 6, 5), Color("#f4efff") if a > 0.4 else Color("#5a4f6e"))
		ci.draw_rect(Rect2(238, 24, 4, 1), Color("#c3aef0") if a > 0.4 else Color("#3a3248"))


func _draw_place_glow(ci: CanvasItem) -> void:
	var a: float = minf(1.0, lamp_a[1] * 0.95 * (1.0 - demon_amt * 0.55))
	if loc == "pokoj":
		ci.draw_texture(art.glow, Vector2(240 - 75, 12), Color(1, 1, 1, a))
	else:
		ci.draw_texture(art.glow, Vector2(240 - 75, 22), Color(1, 1, 1, minf(1.0, a * 1.15)))


## Paski postępu kasowania nad głowami (view.v2.punching: [{pid, frac}]).
func _draw_punch(ci: CanvasItem) -> void:
	var list = v2.get("punching", [])
	if typeof(list) != TYPE_ARRAY:
		return
	for pr in list:
		if typeof(pr) != TYPE_DICTIONARY:
			continue
		var e = crowd.map.get(int(pr.get("pid", -1)))
		if e == null:
			continue
		var frac := clampf(float(pr.get("frac", 0.0)), 0.0, 1.0)
		var x := roundi(e.pos.x - 10.0)
		var y := roundi(e.pos.y - 43.0)
		ci.draw_rect(Rect2(x - 1, y - 1, 22, 5), Color("#0a090d"))
		ci.draw_rect(Rect2(x, y, 20, 3), Color("#2a2240"))
		var fw := roundi(20.0 * frac)
		if fw > 0:
			ci.draw_rect(Rect2(x, y, fw, 3), Color("#8f6fe0"))
			ci.draw_rect(Rect2(x, y, fw, 1), Color("#e4dcff"))
			if fw < 20 and not reduced:
				ci.draw_rect(Rect2(x + fw - 1, y - 1, 2, 5), Color("#f4efff"))
		# po rozebraniu maszynki ("led": "") kasuje się gołą ręką: sam pasek, bez kasownika i diody
		var led_id := String(pr.get("led", "green"))
		if led_id == "":
			continue
		# kasownik przy pasku
		ci.draw_rect(Rect2(x - 6, y - 1, 4, 5), Color("#0a090d"))
		ci.draw_rect(Rect2(x - 5, y, 2, 3), Color("#c9c6d6"))
		# Prompt 7: dioda kasownika (drobny detal, wyjątek od palety). Zapala się, gdy kasownik odczyta bilet.
		if frac > 0.35:
			var led: Color = LED.get(led_id, LED["green"])
			ci.draw_rect(Rect2(x - 5, y - 3, 2, 2), led)


## Choroba (delikatna winieta w barwie objawu) i omdlenie (ekran gaśnie od brzegów).
func _draw_condition(ci: CanvasItem) -> void:
	if ill_a > 0.01 and ill_kind != "":
		var pulse := 1.0 if reduced or still else 0.75 + 0.25 * sin(time * 1.7)
		var col: Color = ILL_TINT.get(ill_kind, ILL_TINT["pale"])
		col.a = clampf(ill_a * 0.5 * pulse, 0.0, 0.6)
		ci.draw_texture(art.vignette_w, Vector2.ZERO, col)
	if faint_a > 0.001:
		ci.draw_texture(art.vignette, Vector2.ZERO, Color(1, 1, 1, minf(1.0, faint_a * 1.8)))
		var beat := 0.0 if reduced else maxf(0.0, sin(time * 7.5)) * 0.08
		var a := clampf(faint_a * faint_a * 1.05 + beat * faint_a, 0.0, 0.97)
		ci.draw_rect(Rect2(-4, -4, W + 8, H + 8), Color(0.02, 0.012, 0.04, a))


# ---------- ludzie na peronie (Prompt 10) ----------

func _update_walkers(dt: float, phase: String) -> void:
	var fl = v.get("flow", {})
	if typeof(fl) == TYPE_DICTIONARY and phase == "stop" and not fl.is_empty() and int(fl.get("st", -1)) != flow_st:
		flow_st = int(fl.get("st", -1))
		_spawn_walkers(mini(10, int(fl.get("off", 0))), mini(10, int(fl.get("on", 0))))
	if phase == "travel" and plat_x < -480.0:
		walkers.clear()
	for wk in walkers:
		if float(wk.delay) > 0.0:
			wk.delay = float(wk.delay) - dt
			continue
		if bool(wk.gone):
			continue
		wk.t = float(wk.t) + dt
		wk.x = float(wk.x) + float(wk.dir) * float(wk.sp) * dt
		# wsiadający znikają w drzwiach wagonu; wysiadający w drzwiach na peronie
		# (lista autorki: każdy świat pasażera ma własne drzwi na peron), bez drzwi za prawym brzegiem
		if int(wk.dir) < 0 and float(wk.x) <= float(wk.goal):
			wk.gone = true
		elif int(wk.dir) > 0 and float(wk.x) >= float(wk.goal):
			wk.gone = true
			if wk.has("door"):
				door_open_t[int(wk.door)] = 0.6


func _spawn_walkers(off: int, on: int) -> void:
	walkers.clear()
	var dx := _door_xs()
	for i in off:
		var wk := _walker(1, rnd.randf_range(6.0, 34.0), 0.4 + i * 0.75 + rnd.randf() * 0.5)
		wk.goal = W + 12.0
		if not dx.is_empty():
			wk.door = rnd.randi() % dx.size()
			wk.goal = float(dx[wk.door]) + 2.0
		walkers.append(wk)
	for i in on:
		var wk := _walker(-1, W + 8.0 + rnd.randf() * 30.0, 0.2 + i * 0.85 + rnd.randf() * 0.6)
		wk.goal = rnd.randf_range(10.0, 30.0)
		if not dx.is_empty():
			wk.door = rnd.randi() % dx.size()
			wk.x = float(dx[wk.door]) + 2.0
		walkers.append(wk)
	walkers.sort_custom(func(a, b): return float(a.y) < float(b.y))


func _walker(dir: int, x: float, delay: float) -> Dictionary:
	return {
		"dir": dir, "x": x, "delay": delay, "t": rnd.randf() * 2.0, "sp": rnd.randf_range(30.0, 44.0), "gone": false, "goal": 0.0,
		"y": float(SY + SH - 7) - float(rnd.randi_range(0, 5)), "h": rnd.randi_range(15, 18),
		"coat": Color(WALK_COATS[rnd.randi() % WALK_COATS.size()]), "skin": Color(WALK_SKIN[rnd.randi() % WALK_SKIN.size()]),
		"hair": Color(WALK_HAIR[rnd.randi() % WALK_HAIR.size()]), "hat": rnd.randf() < 0.3, "bag": rnd.randf() < 0.35,
	}


func _draw_walkers(ci: CanvasItem) -> void:
	if walkers.is_empty():
		return
	var night := clampf(1.0 - bright, 0.0, 1.0)
	for wk in walkers:
		if float(wk.delay) > 0.0 or bool(wk.gone):
			continue
		var fx := roundf(float(wk.x) + plat_x)
		var fy := roundf(float(wk.y))
		if fx < -10.0 or fx > W + 10.0:
			continue
		var h := int(wk.h)
		var shade := Color(0.06, 0.05, 0.08)
		var coat: Color = (wk.coat as Color).lerp(shade, night * 0.55)
		var skin: Color = (wk.skin as Color).lerp(shade, night * 0.55)
		var hair: Color = (wk.hair as Color).lerp(shade, night * 0.5)
		var legs := Color("#1d1924").lerp(shade, night * 0.4)
		var step := 0 if reduced else int(float(wk.t) * 6.0) % 2
		var x0 := fx - 2.0
		# nogi (dwie klatki kroku)
		if step == 0:
			ci.draw_rect(Rect2(x0, fy - 5, 2, 5), legs)
			ci.draw_rect(Rect2(x0 + 3, fy - 5, 2, 5), legs)
		else:
			ci.draw_rect(Rect2(x0 - 1, fy - 5, 2, 5), legs)
			ci.draw_rect(Rect2(x0 + 4, fy - 5, 2, 5), legs)
		# płaszcz
		ci.draw_rect(Rect2(x0 - 1, fy - h + 5, 7, h - 10), coat)
		ci.draw_rect(Rect2(x0 - 1, fy - h + 5, 7, 1), coat.lightened(0.15))
		# ręka z torbą po stronie ruchu
		if bool(wk.bag):
			var bx := x0 + (6.0 if int(wk.dir) > 0 else -3.0)
			ci.draw_rect(Rect2(bx, fy - 8, 3, 3), Color("#2a2330").lerp(shade, night * 0.4))
		# głowa
		ci.draw_rect(Rect2(x0, fy - h, 5, 5), skin)
		ci.draw_rect(Rect2(x0, fy - h, 5, 2), hair)
		var face_x := x0 + (4.0 if int(wk.dir) > 0 else 0.0)
		ci.draw_rect(Rect2(face_x, fy - h + 2, 1, 1), shade)
		if bool(wk.hat):
			ci.draw_rect(Rect2(x0 - 1, fy - h - 1, 7, 1), hair.darkened(0.3))
			ci.draw_rect(Rect2(x0, fy - h - 3, 5, 2), hair.darkened(0.3))


# ---------- wygląd świata z list autorki (SWIATY.md) ----------


func _look_reset() -> void:
	flyers.clear()
	door_open_t.clear()
	wx.resize(WN)
	wy.resize(WN)
	for i in WN:
		wx[i] = rnd.randf() * W
		wy[i] = rnd.randf() * SH
	var n: int = {"ptaki": 6, "nietoperze": 5, "potwory": 1, "hybrydy": 2}.get(String(look.get("air", "")), 0)
	for i in n:
		flyers.append({"x": rnd.randf() * W, "y": float(SY + 10 + rnd.randi_range(0, 40)), "vx": rnd.randf_range(8.0, 22.0) * (1.0 if rnd.randf() < 0.5 else -1.0), "ph": rnd.randf() * TAU})


func _step_look(dt: float) -> void:
	if look.is_empty():
		return
	var drift := speed * 60.0 * dt
	var sky := String(look.get("sky", ""))
	for i in wx.size():
		match sky:
			"deszcz", "burza":
				wy[i] += 150.0 * dt
				wx[i] -= 30.0 * dt + drift
			"grad":
				wy[i] += 190.0 * dt
				wx[i] -= 10.0 * dt + drift
			"snieg":
				wy[i] += 12.0 * dt
				wx[i] += sin(time * 1.3 + i) * 6.0 * dt - drift * 0.5
		if wy[i] > SH:
			wy[i] -= SH
			wx[i] = rnd.randf() * W
		if wx[i] < -4.0:
			wx[i] += W + 8.0
	for f in flyers:
		f.ph = float(f.ph) + dt * (9.0 if String(look.get("air", "")) == "nietoperze" else 5.0)
		f.x = float(f.x) + float(f.vx) * dt - drift * 0.2
		if float(f.x) < -20.0:
			f.x = W + 18.0
		elif float(f.x) > W + 20.0:
			f.x = -18.0
	storm_flash = maxf(0.0, storm_flash - dt)
	if sky == "burza" and not reduced and rnd.randf() < dt * 0.07:
		storm_flash = 0.3
	for k in door_open_t.keys():
		door_open_t[k] = float(door_open_t[k]) - dt


func _draw_clouds(ci: CanvasItem) -> void:
	var sky := String(look.get("sky", ""))
	if not sky in ["chmury", "deszcz", "burza", "snieg", "grad"]:
		return
	var dark := sky in ["deszcz", "burza", "grad"]
	var c := Color("#8a8590") if not dark else Color("#3a3640")
	c.a = 0.55 if sky == "chmury" else 0.75
	for i in 6:
		var x := fmod(i * 97.0 - scroll * 0.05 + time * 2.0, W + 120.0) - 60.0
		var y := float(SY + 4 + (i * 11) % 22)
		var w := 46.0 + (i * 17) % 40
		ci.draw_rect(Rect2(x, y + 4, w, 9), c)
		ci.draw_rect(Rect2(x + 8, y, w - 18, 6), c)


func _draw_weather(ci: CanvasItem) -> void:
	var sky := String(look.get("sky", ""))
	if sky in ["deszcz", "burza", "grad", "snieg"]:
		for i in wx.size():
			var x := roundf(wx[i])
			var y := roundf(SY + wy[i])
			match sky:
				"deszcz", "burza":
					ci.draw_rect(Rect2(x, y, 1, 3), Color(0.85, 0.85, 0.9, 0.45))
					ci.draw_rect(Rect2(x - 1, y + 3, 1, 2), Color(0.85, 0.85, 0.9, 0.45))
				"grad":
					ci.draw_rect(Rect2(x, y, 2, 2), Color(0.95, 0.95, 0.97, 0.8))
				"snieg":
					ci.draw_rect(Rect2(x, y, 1, 1), Color(1, 1, 1, 0.85))
	if storm_flash > 0.0:
		ci.draw_rect(Rect2(0, SY, W, SH), Color(1, 1, 1, storm_flash))


func _draw_flyers(ci: CanvasItem) -> void:
	var air := String(look.get("air", ""))
	var c := Color("#1a171d")
	for f in flyers:
		var x := roundf(float(f.x))
		var y := roundf(float(f.y) + sin(float(f.ph) * 0.3) * 3.0)
		var up := sin(float(f.ph)) > 0.0 or reduced
		match air:
			"ptaki":
				ci.draw_rect(Rect2(x, y, 1, 1), c)
				ci.draw_rect(Rect2(x - 1, y - (1 if up else -1), 1, 1), c)
				ci.draw_rect(Rect2(x + 1, y - (1 if up else -1), 1, 1), c)
			"nietoperze":
				ci.draw_rect(Rect2(x, y, 2, 2), c)
				ci.draw_rect(Rect2(x - 2, y + (0 if up else 1), 2, 1), c)
				ci.draw_rect(Rect2(x + 2, y + (0 if up else 1), 2, 1), c)
				ci.draw_rect(Rect2(x - 3, y + (1 if up else 2), 1, 1), c)
				ci.draw_rect(Rect2(x + 4, y + (1 if up else 2), 1, 1), c)
			"potwory":
				ci.draw_rect(Rect2(x - 4, y, 9, 4), c)
				ci.draw_rect(Rect2(x + (5 if float(f.vx) > 0 else -7), y + 1, 3, 2), c)
				ci.draw_rect(Rect2(x - 12, y - (4 if up else -2), 8, 2), c)
				ci.draw_rect(Rect2(x + 5, y - (4 if up else -2), 8, 2), c)
			"hybrydy":
				ci.draw_rect(Rect2(x - 2, y, 5, 2), c)
				ci.draw_rect(Rect2(x - 5 if float(f.vx) > 0 else x + 3, y + 1, 3, 1), c)
				ci.draw_rect(Rect2(x - 3, y - (2 if up else -2), 2, 2), c)
				ci.draw_rect(Rect2(x + 2, y - (2 if up else -2), 2, 2), c)
				ci.draw_rect(Rect2(x, y + 2, 1, 2), c)


func _draw_sky_eyes(ci: CanvasItem) -> void:
	if v.is_empty() or String(v.phase) == "tunnel" or not bool(look.get("black", false)):
		return
	for i in 7:
		var o := 1.0 if reduced else clampf(sin(time * 0.7 + i * 2.3) * 3.0 + 1.5, 0.0, 1.0)
		if o <= 0.0:
			continue
		var x := float((i * 67 + 23) % (W - 40) + 12)
		var y := float(SY + 6 + (i * 13) % 34)
		var h := maxf(1.0, roundf(4.0 * o))
		var pc := Color("#9b45f0")
		var glow := Color(0.6, 0.27, 0.94, 0.25)
		for ex in [x, x + 12.0]:
			ci.draw_rect(Rect2(ex - 1, y + 2 - h * 0.5 - 1, 9, h + 2), glow)
			ci.draw_rect(Rect2(ex, y + 2 - h * 0.5, 7, h), pc)
			if h >= 3.0:
				ci.draw_rect(Rect2(ex + 3, y + 1, 2, 2), Color("#f1e2ff"))


## Drzwi na peronie (lista autorki): każdy świat pasażera ma własne drzwi, różne style i materiały.
func _door_xs() -> Array:
	var out := []
	var d: Array = look.get("doors", [])
	for i in d.size():
		out.append(196.0 + i * (240.0 / maxf(1.0, d.size())) + 10.0)
	return out


func _draw_doors(ci: CanvasItem) -> void:
	var d: Array = look.get("doors", [])
	if d.is_empty():
		return
	var xs := _door_xs()
	var base := float(SY + SH - 12)
	var night := clampf(1.0 - bright, 0.0, 1.0)
	for i in d.size():
		var e: Dictionary = d[i]
		var x := roundf(float(xs[i]) + plat_x)
		if x < -20.0 or x > W + 4.0:
			continue
		var tone := float(int(e.get("tone", 2))) / 4.0
		var mat := String(e.get("mat", "metal"))
		var body := Color(0.22 + tone * 0.45, 0.2 + tone * 0.42, 0.24 + tone * 0.45).lerp(Color(0.05, 0.05, 0.07), night * 0.5)
		var frame := body.darkened(0.45)
		var top := base - 24.0
		ci.draw_rect(Rect2(x - 1, top - 1, 14, 25), frame)
		if float(door_open_t.get(i, 0.0)) > 0.0:
			ci.draw_rect(Rect2(x, top, 12, 23), Color(0.92, 0.9, 0.95))
			continue
		ci.draw_rect(Rect2(x, top, 12, 23), body)
		match mat:
			"drewno":
				for k in [3, 6, 9]:
					ci.draw_rect(Rect2(x + k, top, 1, 23), body.darkened(0.25))
			"metal":
				for k in [2, 9]:
					ci.draw_rect(Rect2(x + k, top + 2, 1, 1), body.lightened(0.35))
					ci.draw_rect(Rect2(x + k, top + 19, 1, 1), body.lightened(0.35))
				ci.draw_rect(Rect2(x, top + 11, 12, 1), body.darkened(0.3))
			"szklo":
				ci.draw_rect(Rect2(x + 1, top + 1, 10, 21), body.lightened(0.45))
				ci.draw_rect(Rect2(x + 6, top + 1, 1, 21), frame)
				ci.draw_rect(Rect2(x + 1, top + 11, 10, 1), frame)
			"mieszane":
				ci.draw_rect(Rect2(x + 1, top + 1, 10, 9), body.lightened(0.45))
				for k in [4, 8]:
					ci.draw_rect(Rect2(x + k, top + 12, 1, 11), body.darkened(0.25))
		ci.draw_rect(Rect2(x + 9, top + 12, 2, 1), body.lightened(0.5))
		if bool(e.get("orn", false)):
			ci.draw_rect(Rect2(x + 2, top - 3, 8, 2), frame)
			ci.draw_rect(Rect2(x + 5, top - 5, 2, 2), frame)
