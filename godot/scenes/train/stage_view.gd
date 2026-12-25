extends Control
## Okno sceny: SubViewport 480×270 skalowany całkowitą wielokrotnością z letterboxem,
## nad nim warstwa FX z ostrymi napisami. Sam pobiera Game.view() i reaguje na Bus.

signal clicked(hit: Dictionary, logical: Vector2)
signal hovered(passenger_id: int)

const LOGICAL := Vector2i(480, 270)
const TrainView = preload("res://scenes/train/train_view.gd")
const FL_COLORS := {"item": "#ece6f3", "crit": "#bc95f0", "meat": "#c08ce3", "bad": "#c98cf2", "good": "#c1c8e0", "energy": "#c3aef0"}
const FL_LIFE := 0.95
const FL_MAX := 40

var vp: SubViewport
var train: Node2D
var screen: TextureRect
var fx: Control
var scale_k := 1.0
var origin := Vector2.ZERO
var hover_id := -1
var override_view: Dictionary = {}   # widok podstawiony przez testy
var override_workers: Dictionary = {}
var frame_ms := 0.0

var _live: Array = []
var _pool: Array = []
var _settings := {}
var _attract: Array = []
var _attract_t := 0.0
var _rng := RandomNumberGenerator.new()
var _mouse_l := Vector2(-1, -1)   # ostatnia pozycja kursora (kasownika) w pikselach sceny


func _ready() -> void:
	_rng.randomize()
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	vp = SubViewport.new()
	vp.size = LOGICAL
	vp.disable_3d = true
	vp.transparent_bg = false
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.snap_2d_transforms_to_pixel = true
	add_child(vp)
	train = TrainView.new()
	vp.add_child(train)
	screen = TextureRect.new()
	screen.texture = vp.get_texture()
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_SCALE
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(screen)
	fx = Control.new()
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fx)
	resized.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	_layout()
	Bus.gain.connect(_on_gain)
	Bus.arrived.connect(_on_arrived)
	Bus.v2_event.connect(_on_v2_screen)
	Bus.v2_event.connect(_on_v2_banknote)


## Autorka (25 grudnia): podniesiony banknot tylko unosi się i znika w miejscu kliknięcia (bez okienka i napisu).
func _on_v2_banknote(kind: String, info: Dictionary) -> void:
	if kind == "banknote" and train != null and info.has("u"):
		train.banknote_taken(info)


## Odpowiedź autorki: ekranik przy stoliku kosztuje pasażera sekundę życia.
func _on_v2_screen(kind: String, info: Dictionary) -> void:
	if kind != "screen" or Cond.location() != "wagon" or train == null:
		return
	var e = train.crowd.map.get(int(info.get("pid", -1)))
	if e == null:
		return
	floater(e.pos + Vector2(0, -12), "−1 s", "item")


# ---------- układ ----------


func _layout() -> void:
	var vr := get_viewport_rect().size
	var win := get_window()
	var k := 1.0
	if win != null and vr.x > 0.0:
		k = float(win.size.x) / vr.x
	var phys := size * k
	# Odpowiedź autorki: pociąg na cały ekran (skala dopasowana, nie tylko całkowita)
	var s := maxf(1.0, minf(phys.x / LOGICAL.x, phys.y / LOGICAL.y))
	scale_k = s / k
	var disp := Vector2(LOGICAL) * scale_k
	origin = ((size - disp) / 2.0).floor()
	screen.position = origin
	screen.size = disp
	fx.position = origin
	fx.size = disp
	_settings.clear()


func to_logical(local: Vector2) -> Vector2:
	return (local - origin) / scale_k


func floor_to_logical(u: float, v: float) -> Vector2:
	return train.floor_to_logical(u, v)


# ---------- pętla ----------


func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	var view: Dictionary
	var workers := {}
	if not override_view.is_empty():
		view = override_view
		workers = override_workers
	elif _run_active():
		view = Game.view()
		for w in Game.run.get("workers", []):
			workers[int(w.id)] = true
	else:
		view = _attract_view(dt)
	train.frame(dt, view, workers)
	_step_floaters(dt, bool(view.get("reduced", false)))
	frame_ms = (Time.get_ticks_usec() - t0) / 1000.0


func _run_active() -> bool:
	if not Game.has_method("view"):
		return false
	var r = Game.get("run")
	return typeof(r) == TYPE_DICTIONARY and not bool(r.get("over", false))


func _attract_view(dt: float) -> Dictionary:
	_attract_t += dt
	if _attract.is_empty():
		for i in 11:
			_attract.append({"id": i + 1, "look": _make_look(), "seat": i, "need": false, "changedAt": 0})
	return {
		"phase": "travel", "stationKind": "safe", "worldId": "szklo", "travelT": fmod(_attract_t / 30.0, 1.0) * 0.8 + 0.1,
		"dayT": fmod(_attract_t / 18.0, 1.0), "blackout": 0.0, "demon": 0.0, "tension": 0.0,
		"passengers": _attract, "vermin": [], "loot": [], "pet": null, "dim": false, "reduced": false,
		"v2": {"location": "wagon", "wagon": 0, "wagons": 1, "sky": {
			"sun": {"x": 0.3 + 0.4 * fmod(_attract_t / 40.0, 1.0), "y": 0.25, "on": fmod(_attract_t, 60.0) < 34.0},
			"moon": {"x": 0.75, "y": 0.2, "on": fmod(_attract_t, 60.0) >= 34.0}}},
	}


func _make_look() -> Dictionary:
	if Game.has_method("make_look"):
		return Game.make_look()
	var r := _rng
	var gender := "f" if r.randf() < 0.5 else "m"
	return {
		"gender": gender, "age": [0, 1, 1, 2][r.randi_range(0, 3)], "skin": r.randi_range(0, 4), "hair": r.randi_range(0, 6),
		"hairStyle": r.randi_range(0, 5), "top": r.randi_range(0, 7), "topStyle": r.randi_range(0, 3), "pants": r.randi_range(0, 5),
		"hat": r.randi_range(0, 3) if r.randf() < 0.3 else -1, "glasses": 1 if r.randf() < 0.2 else 0,
		"beard": 1 if gender == "m" and r.randf() < 0.3 else 0,
	}


# ---------- wejście ----------


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var p := to_logical(event.position)
		if p.x < 0 or p.y < 0 or p.x >= LOGICAL.x or p.y >= LOGICAL.y:
			return
		var hit: Dictionary = train.pick(p)
		if String(hit.type) == "window":
			train.life.last_click = int(hit.id)
		clicked.emit(hit, p)
		accept_event()
	elif event is InputEventMouseMotion:
		var p2 := to_logical(event.position)
		var inside := p2.x >= 0 and p2.y >= 0 and p2.x < LOGICAL.x and p2.y < LOGICAL.y
		var hit: Dictionary = train.pick(p2) if inside else {"type": "car"}
		_mouse_l = p2 if inside else Vector2(-1, -1)
		# pusty wagon niczego nie daje: wskazujemy tylko to, co da się kliknąć
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if String(hit.type) != "car" else Control.CURSOR_ARROW
		train.hover_hit = hit if String(hit.type) != "car" else {}
		var hid: int = train.hover(p2) if inside else -1
		if hid != hover_id:
			hover_id = hid
			hovered.emit(hid)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_mouse_l = Vector2(-1, -1)
		if train != null:
			train.hover_hit = {}
		if hover_id != -1:
			hover_id = -1
			hovered.emit(-1)


# ---------- efekty ----------


func shake(mag: float) -> void:
	train.shake(mag)


func flash(color: Color, sec: float) -> void:
	train.flash(color, sec)


func burst(logical: Vector2, kind: String) -> void:
	train.burst(logical, kind)


func _label_settings(kind: String) -> LabelSettings:
	if _settings.has(kind):
		return _settings[kind]
	var ls := LabelSettings.new()
	ls.font = Pal.font("dane")
	ls.font_size = maxi(8, roundi((13.0 if kind == "crit" else (11.0 if kind == "energy" else 8.5)) * scale_k))
	ls.font_color = Color(FL_COLORS.get(kind, "#ece6f3"))
	ls.outline_size = maxi(2, roundi(scale_k * 1.2))
	ls.outline_color = Color("#0c0c0d")
	_settings[kind] = ls
	return ls


func floater(logical: Vector2, text: String, kind: String) -> void:
	if _live.size() >= FL_MAX:
		return
	var l: Label = _pool.pop_back() if not _pool.is_empty() else Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.label_settings = _label_settings(kind)
	l.text = text
	if l.get_parent() == null:
		fx.add_child(l)
	l.visible = true
	l.size = l.get_minimum_size()
	l.pivot_offset = l.size / 2.0
	var p := logical + Vector2(_rng.randf_range(-6.0, 6.0), _rng.randf_range(-2.5, 2.5))
	_live.append({"l": l, "t": 0.0, "base": p * scale_k - l.size / 2.0, "crit": kind == "crit"})
	_place_floater(_live[-1], false)


func _place_floater(f: Dictionary, reduced: bool) -> void:
	var l: Label = f.l
	var t: float = f.t
	var k := t / FL_LIFE
	var a := 1.0
	if reduced:
		a = 1.0 if k < 0.7 else 1.0 - (k - 0.7) / 0.3
		l.position = f.base
		l.scale = Vector2.ONE
	else:
		if k < 0.12:
			a = k / 0.12
		elif k > 0.7:
			a = 1.0 - (k - 0.7) / 0.3
		var rise := (26.0 if f.crit else 22.0) * scale_k * (1.0 - pow(1.0 - k, 2.0))
		l.position = f.base + Vector2(0, -rise)
		if f.crit:
			var sc := 1.0
			if k < 0.14:
				sc = lerpf(0.5, 1.25, k / 0.14)
			elif k < 0.28:
				sc = lerpf(1.25, 1.0, (k - 0.14) / 0.14)
			l.scale = Vector2(sc, sc)
		else:
			l.scale = Vector2.ONE
	l.modulate.a = clampf(a, 0.0, 1.0)


func _step_floaters(dt: float, reduced: bool) -> void:
	for i in range(_live.size() - 1, -1, -1):
		var f: Dictionary = _live[i]
		f.t += dt
		if f.t >= FL_LIFE:
			f.l.visible = false
			_pool.append(f.l)
			_live.remove_at(i)
		else:
			_place_floater(f, reduced)


func _label(item: String, n) -> String:
	var name := item
	if Data.has_method("item_name"):
		name = Data.item_name(item)
	elif Data.items.has(item):
		name = String(Data.items[item].name)
	return "+" + Pal.fmt(n) + " " + name


func _on_gain(g: Dictionary) -> void:
	# W pokoju i toalecie nie widać, co się dzieje w wagonie
	if Cond.location() != "wagon":
		return
	var pos := Vector2(-1, -1)
	if g.get("x") != null and g.get("y") != null:
		pos = Vector2(float(g.x), float(g.y))
	elif g.get("u") != null and g.get("v") != null:
		pos = floor_to_logical(float(g.u), float(g.v))
	var src := String(g.get("source", ""))
	var item := String(g.get("item", ""))
	var n = g.get("n", 0)
	if src == "energy":
		# bilet to sekunda życia pasażera: „+1 s” i iskra od pasażera do kasownika
		if pos.x < 0:
			return
		floater(pos + Vector2(0, -10), "+%s s" % Pal.fmt(n if n != null else 1), "energy")
		burst(pos + Vector2(0, -10), "energy")
		var to := _mouse_l if _mouse_l.x >= 0.0 else pos + Vector2(26, -44)
		train.energy_spark(pos + Vector2(0, -12), to)
		return
	if src == "click":
		if pos.x < 0:
			return
		if bool(g.get("crit", false)):
			floater(pos, "KRYTYK " + _label(item, n), "crit")
			burst(pos, "crit")
			shake(2.0)
			train.crowd.flinch_near(pos)
		else:
			floater(pos, _label(item, n), "item")
	elif src == "loot":
		if pos.x >= 0:
			floater(pos, _label(item, n), "item")
			burst(pos, "item")
	elif src == "kill":
		if pos.x >= 0:
			floater(pos, _label(item, n), "meat")
			burst(pos, "meat")
	elif pos.x >= 0 and item != "":
		# rozbudowa: ptaki, liście, bilety i inne źródła z Ext
		var k := "meat" if item == "mieso" else "item"
		floater(pos, _label(item, n), k)
		burst(pos, k)


func _on_arrived(info: Dictionary) -> void:
	if String(info.get("kind", "")) == "black":
		flash(Color.BLACK, 0.3)
