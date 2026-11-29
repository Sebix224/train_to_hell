extends Node2D
## Scena 480×270 rysowana w SubViewport (port scene.js). Warstwy z własnym trybem mieszania
## zastępują globalCompositeOperation: MIX, ADD (lighter) i MUL (multiply).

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
const PALL := ["#f3e6c4", "#c2ae84", "#f0b04a", "#fff4dc", "#c9493f", "#8e2320", "#ff6a50", "#3b1214", "#8fe0c8", "#6fae9c", "#05070a", "#31464a"]
const PIDX := {"item": 0, "crit": 2, "meat": 4, "bad": 6, "good": 8, "void": 10}
const PN := 200
const ON := 22

const VORTEX_SHADER := """
shader_type canvas_item;
uniform float T;
vec3 stop_c(int i) {
	if (i == 0) return vec3(6.0, 4.0, 14.0) / 255.0;
	if (i == 1) return vec3(38.0, 12.0, 70.0) / 255.0;
	if (i == 2) return vec3(20.0, 74.0, 92.0) / 255.0;
	if (i == 3) return vec3(111.0, 174.0, 156.0) / 255.0;
	if (i == 4) return vec3(216.0, 150.0, 62.0) / 255.0;
	return vec3(246.0, 206.0, 138.0) / 255.0;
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
	dt = clampf(dt, 0.0, 0.1)
	cur_dt = dt
	time += dt
	_update(dt)
	life.update(dt, v, cur_world)
	if life.shake_req > 0.0:
		shake(life.shake_req)
		life.shake_req = 0.0
	if life.flash_req:
		flash(Color("#2a0000"), 0.35)
		life.flash_req = false
	crowd.sync(v.get("passengers", []), String(v.phase), workers)
	var vx: Array = []
	for m in v.get("vermin", []):
		vx.append(map_u(float(m.u)))
	crowd.update(dt, {"phase": String(v.phase), "speed": speed, "beat_idx": beat_idx, "reduced": reduced, "demon": float(v.get("demon", 0.0)), "vermin_x": vx})
	_update_pet(dt)
	_step_outside_fx(dt)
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
	var kid: int = life.pick_kid(p)
	if kid >= 0:
		return {"type": "kid", "id": kid}
	var fl: int = life.pick_flyer(p)
	if fl >= 0:
		return {"type": "flyer", "id": fl}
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
	scroll += speed * dt * (45.0 if reduced else 150.0)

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

	var dim := bool(v.get("dim", false))
	for i in 4:
		if rnd.randf() < (0.08 if dim else 0.02):
			lamp_t[i] = (0.1 + rnd.randf() * 0.4) if dim else (0.55 + rnd.randf() * 0.3)
		elif rnd.randf() < 0.12:
			lamp_t[i] = 0.35 if dim else 0.9
		lamp_a[i] += (lamp_t[i] - lamp_a[i]) * minf(1.0, dt * (2.0 if reduced else 20.0))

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
	var b := 0.5 - 0.5 * cos(float(v.get("dayT", 0.0)) * TAU)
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
	ci.draw_rect(Rect2(0, 0, W, H), Color("#050606"))
	if v.is_empty() or String(v.phase) == "tunnel":
		return
	var w: Dictionary = art.world(cur_world)
	var b := bright
	ci.draw_texture_rect(w.skyN, Rect2(0, SY, W, SH), false)
	if b > 0.01:
		ci.draw_texture_rect(w.skyD, Rect2(0, SY, W, SH), false, Color(1, 1, 1, b))
	if b < 0.6:
		ci.draw_texture(w.stars, Vector2(0, SY), Color(1, 1, 1, 1.0 - b / 0.6))
	var day_t := float(v.get("dayT", 0.0))
	var sun_p := (day_t - 0.25) * 2.0
	if w.sun != null and sun_p > -0.1 and sun_p < 1.1:
		ci.draw_texture(w.sun, Vector2(int(30 + 410 * sun_p), int(SY + 76 - sin(clampf(sun_p, 0.0, 1.0) * PI) * 66)))
	var moon_p := (fmod(day_t + 0.5, 1.0) - 0.25) * 2.0
	if w.moon != null and moon_p > -0.1 and moon_p < 1.1:
		ci.draw_texture(w.moon, Vector2(int(30 + 410 * moon_p), int(SY + 70 - sin(clampf(moon_p, 0.0, 1.0) * PI) * 58)))
	_draw_world_layer(ci, w.far, scroll * 0.12)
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
		_draw_world_layer(ci, w.near, scroll * 1.4)
		if plat_shown:
			ci.draw_texture(w.platform, Vector2(roundf(plat_x), SY))
		life.draw_out2(ci)
	if fade > 0.0:
		ci.draw_rect(Rect2(0, SY, W, SH), Color(0.008, 0.012, 0.012, minf(1.0, fade)))


func _draw_outside_fx(ci: CanvasItem, kind: String) -> void:
	for i in ON:
		var x := int(ox[i])
		var y := int(SY + oy[i])
		match kind:
			"steam":
				var lift := 1.0 - oy[i] / 90.0
				var c := Color("#efe1c6")
				c.a = clampf(0.5 - lift * 0.3, 0.0, 1.0)
				var r := 2 + int(lift * 5.0)
				ci.draw_rect(Rect2(x - r, y - (r >> 1), r * 2, r), c)
				ci.draw_rect(Rect2(x - (r >> 1), y - r, r, r * 2), c)
			"eyes":
				if sin(ot[i] * 0.8 + i * 1.7) > 0.84 and i % 2 == 0:
					var ey := SY + 64 + (i * 7) % 34
					ci.draw_rect(Rect2(x, ey, 1, 1), Color("#e8efe9"))
					ci.draw_rect(Rect2(x + 4, ey, 1, 1), Color("#e8efe9"))
			"glint":
				if sin(ot[i] * 2.2 + i * 2.1) > 0.8:
					var gy := SY + (i * 13) % 80
					ci.draw_rect(Rect2(x, gy - 2, 1, 5), Color.WHITE)
					ci.draw_rect(Rect2(x - 2, gy, 5, 1), Color.WHITE)
			"ash":
				ci.draw_rect(Rect2(x, y, 1 + (i % 2), 1), Color("#26241f"))
			"embers":
				ci.draw_rect(Rect2(x, y, 1, 1 + (i % 2)), Color("#ff8a3a") if i % 3 else Color("#ffd06a"))


func _draw_in(ci: CanvasItem) -> void:
	if v.is_empty():
		return
	ci.draw_texture(art.interior, Vector2.ZERO)
	var off := floori(fmod(scroll * 1.8, 18.0))
	var x := -off
	while x < W:
		ci.draw_rect(Rect2(x, 264, 7, 5), Color("#2a2620"))
		x += 18
	ci.draw_rect(Rect2(0, 263, W, 1), Color("#5e5a50"))
	var open := roundi(door_open * 28.0)
	if open > 0:
		ci.draw_rect(Rect2(8, 38, 30, 174), Color("#050606"))
		var acc: Color = art.world(cur_world).accent
		acc.a = 0.28 + 0.32 * bright
		ci.draw_rect(Rect2(10, 42, open, 170), acc)
	var dw := 30 - open
	if dw > 0:
		ci.draw_texture_rect_region(art.door_tex, Rect2(8, 38, dw, 174), Rect2(open, 0, dw, 174))
	life.draw_in(ci)


func _draw_add1(ci: CanvasItem) -> void:
	if v.is_empty():
		return
	if bright > 0.05 and String(v.phase) != "tunnel":
		ci.draw_texture(art.spill, Vector2(0, 208), Color(1, 1, 1, bright * 0.09))
	if not (slit_dim > 0.0 and not reduced):
		var pulse := 0.65 + sin(time * 2.1) * 0.2 + float(v.get("tension", 0.0)) * 0.3
		ci.draw_texture(art.slit_glow, Vector2(425, 96), Color(1, 1, 1, minf(1.0, pulse)))


func _draw_in2(ci: CanvasItem) -> void:
	if v.is_empty():
		return
	if not (slit_dim > 0.0 and not reduced):
		ci.draw_rect(Rect2(438, 116, 1, 50), Color("#ffd98a"))
		ci.draw_rect(Rect2(438, 130, 1, 16), Color("#fff4dc"))
	else:
		ci.draw_rect(Rect2(438, 116, 1, 50), Color("#6a4a20"))
	for i in 4:
		var xc: int = Art.CENTERS[i]
		var a: float = lamp_a[i]
		ci.draw_rect(Rect2(xc - 13, 8, 26, 2), Color("#2b2a1e"))
		ci.draw_rect(Rect2(xc - 11, 10, 22, 4), Color("#ffd98a") if a > 0.4 else Color("#6a5a30"))
		ci.draw_rect(Rect2(xc - 9, 11, 18, 1), Color("#fff4dc") if a > 0.7 else Color("#a88a4a"))
	var ctx := _crowd_ctx()
	for e in crowd.seated():
		crowd.draw_pax(ci, e, ctx)
	crowd.draw_shimmer(ci)
	# aktorzy na podłodze posortowani po wysokości stóp
	var items: Array = []
	for l in v.get("loot", []):
		items.append([map_v(float(l.v)), 0, l])
	if v.get("pet") != null:
		items.append([PET_Y, 1, null])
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
	crowd.draw_bubbles(ci, art.need_bubble, reduced)
	crowd.draw_flags(ci, life.icons, reduced)
	life.draw_air(ci)


func _crowd_ctx() -> Dictionary:
	return {"phase": String(v.phase), "speed": speed, "beat_idx": beat_idx, "reduced": reduced, "demon": demon_amt}


func _draw_add2(ci: CanvasItem) -> void:
	if v.is_empty():
		return
	var base := 1.05 if String(v.phase) == "stop" else 0.92
	for i in 4:
		var a: float = minf(1.0, lamp_a[i] * base * (1.0 - demon_amt * 0.55))
		ci.draw_texture(art.glow, Vector2(Art.CENTERS[i] - 75, 12), Color(1, 1, 1, a))


func _draw_mul(ci: CanvasItem) -> void:
	if demon_amt < 0.01:
		return
	ci.draw_rect(Rect2(-4, -4, W + 8, H + 8), Color.WHITE.lerp(Color("#a8282a"), minf(1.0, demon_amt) * 0.82))


func _draw_top(ci: CanvasItem) -> void:
	if v.is_empty():
		return
	if demon_amt >= 0.01:
		var tension := float(v.get("tension", 0.0))
		var mood := "angry" if tension > 0.8 else ("grin" if tension > 0.45 else "calm")
		var spr: Texture2D = S.demon_full(mood)
		var slide := roundi((1.0 - demon_amt) * 24.0)
		var a := demon_amt if reduced else ceilf(demon_amt * 5.0) / 5.0
		ci.draw_texture(art.shadow_l, Vector2(DEMON_POS.x - 18, DEMON_POS.y - 3), Color(1, 1, 1, a))
		ci.draw_texture(spr, Vector2(DEMON_POS.x - (S.DEMON_W >> 1) + slide, DEMON_POS.y - S.DEMON_H), Color(1, 1, 1, a))
	life.draw_top(ci)
	var bo := float(v.get("blackout", 0.0))
	if bo >= 0.01:
		var lit := black_lit > 0.0
		var strength := bo * 0.34 if lit else bo * 0.9
		ci.draw_rect(Rect2(-4, -4, W + 8, H + 8), Color(0.024, 0.04, 0.055, strength))
		if bo > 0.55 and not lit:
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
	if flash_t > 0.0:
		flash_t -= dt
		var c := flash_color
		c.a = maxf(0.0, flash_t / flash_dur) * (0.2 if reduced else 0.75)
		ci.draw_rect(Rect2(0, 0, W, H), c)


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
		ci.draw_rect(Rect2(bx - 1, by - 1, bw + 2, 4), Color("#0b0d0c"))
		ci.draw_rect(Rect2(bx, by, bw, 2), Color("#5a1418"))
		var fw := roundi(bw * maxf(0.0, hp / mhp))
		if fw > 0:
			ci.draw_rect(Rect2(bx, by, fw, 2), Color("#e0645a"))


func _draw_loot(ci: CanvasItem, l: Dictionary) -> void:
	var r := float(l.ttl) / maxf(0.001, float(l.get("maxTtl", 1.0)))
	var lid := float(l.id)
	if r < 0.3 and not reduced and int(floor(time * (10.0 + (0.3 - r) * 40.0))) % 2 == 0:
		return
	var x := roundi(map_u(float(l.u)) - 8.0)
	var bob := 0 if reduced else roundi(sin(time * 3.5 + lid) * 1.5)
	var y := roundi(map_v(float(l.v)) - 16.0 + bob)
	ci.draw_texture(art.shadow_s, Vector2(x - 1, roundi(map_v(float(l.v)) - 2)))
	ci.draw_texture(S.icon_tex16(String(l.item)), Vector2(x, y))
	if not reduced:
		var t := fmod(time * 5.0 + lid * 2.3, 6.0)
		if t < 1.0:
			var sx := x + 2 + int(fmod(lid * 5.0, 12.0))
			var sy := y + int(fmod(lid * 3.0, 9.0))
			ci.draw_rect(Rect2(sx, sy - 1, 1, 3), Color("#fff4dc"))
			ci.draw_rect(Rect2(sx - 1, sy, 3, 1), Color("#fff4dc"))


func _draw_pet(ci: CanvasItem) -> void:
	var p = v.get("pet")
	var kind := String(p.get("kind", "cat"))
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
		ci.draw_rect(Rect2(face_x, y - 8, 2, 5), Color("#f0b04a"))
		ci.draw_rect(Rect2(face_x, y - 2, 2, 2), Color("#f0b04a"))
	if pet_state == "sleep" and not reduced:
		var k := fmod(time * 0.5, 1.0)
		ci.draw_texture(S.prop("z"), Vector2(face_x, y + 2 - roundi(k * 8.0)), Color(1, 1, 1, 1.0 - k))
	if pet_state == "happy":
		pet_heart += cur_dt
		if pet_heart > 0.55:
			pet_heart = 0.0
			spawn(pet_x, y - 2, 2, "meat", 22)
